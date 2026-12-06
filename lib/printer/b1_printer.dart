import 'dart:async';

import 'b1_commands.dart';
import 'packet.dart';
import 'raster.dart';
import 'transport.dart';

class PrinterException implements Exception {
  PrinterException(this.message);
  final String message;
  @override
  String toString() => '$runtimeType: $message';
}

class PrinterTimeout extends PrinterException {
  PrinterTimeout(super.message);
}

class PrinterBusy extends PrinterException {
  PrinterBusy(super.message);
}

/// The printer reported a condition that prevents printing (paper out,
/// cover open, …) or the job could not be confirmed. [message] is shown to
/// the operator as is.
class PrinterFault extends PrinterException {
  PrinterFault(super.message);
}

class PrinterDisconnected extends PrinterException {
  PrinterDisconnected([super.message = 'Printer disconnected']);
}

/// Protocol timings. Defaults follow niimbluelib (packet interval, status
/// polling, timeouts) and the desktop app (NAK retry); tune on hardware.
class PrinterTimings {
  const PrinterTimings({
    this.packetInterval = const Duration(milliseconds: 10),
    this.responseTimeout = const Duration(seconds: 1),
    this.nakRetryDelay = const Duration(milliseconds: 120),
    this.nakMaxAttempts = 80,
    this.statusPollInterval = const Duration(milliseconds: 300),
    this.statusTimeout = const Duration(seconds: 5),
    this.pageTimeout = const Duration(seconds: 10),
  });

  final Duration packetInterval;
  final Duration responseTimeout;
  final Duration nakRetryDelay;
  final int nakMaxAttempts;
  final Duration statusPollInterval;
  final Duration statusTimeout;
  final Duration pageTimeout;
}

class _Waiter {
  _Waiter(this.responseId);
  final int? responseId; // null = any packet
  final completer = Completer<NiimbotPacket>();
}

/// Drives one B1 over a [NiimbotTransport]. One operation at a time.
class B1Printer {
  B1Printer(this._t, {this.timings = const PrinterTimings()}) {
    _t.incoming.listen(_reader.add);
    _reader.packets.listen(_onPacket);
    _t.connected.listen((up) {
      if (!up) _onDisconnect();
    });
  }

  final NiimbotTransport _t;
  final PrinterTimings timings;
  final _reader = PacketReader();
  final _waiters = <_Waiter>[];
  Future<void> _lock = Future.value();
  bool _down = false;

  /// Optional hook for the debug screen: (outgoing?, packet).
  void Function(bool outgoing, NiimbotPacket p)? onTraffic;

  void _onPacket(NiimbotPacket p) {
    onTraffic?.call(false, p);
    for (final w in List.of(_waiters)) {
      if (w.responseId == null || w.responseId == p.command) {
        _waiters.remove(w);
        w.completer.complete(p);
        return;
      }
    }
    // Unsolicited packet (heartbeat, status push…): ignore.
  }

  void _onDisconnect() {
    _down = true;
    for (final w in _waiters) {
      w.completer.completeError(PrinterDisconnected());
    }
    _waiters.clear();
  }

  Future<T> _exclusive<T>(Future<T> Function() fn) {
    final prev = _lock;
    final done = Completer<void>();
    _lock = done.future;
    return prev.then((_) => fn()).whenComplete(done.complete);
  }

  Future<void> _send(NiimbotPacket p) async {
    if (_down) throw PrinterDisconnected();
    if (timings.packetInterval > Duration.zero) {
      await Future<void>.delayed(timings.packetInterval);
    }
    onTraffic?.call(true, p);
    try {
      await _t.write(p.toBytes());
    } catch (e) {
      if (_down) throw PrinterDisconnected();
      throw PrinterException('Write failed: $e');
    }
  }

  /// Sends [p] and waits for its response; throws [PrinterTimeout].
  Future<NiimbotPacket> _request(NiimbotPacket p, {Duration? timeout}) async {
    final w = _Waiter(B1Commands.responseFor[p.command]);
    _waiters.add(w);
    try {
      await _send(p);
      return await w.completer.future.timeout(timeout ?? timings.responseTimeout);
    } on TimeoutException {
      throw PrinterTimeout('No reply to 0x${p.command.toRadixString(16)}');
    } finally {
      _waiters.remove(w);
    }
  }

  /// After this many consecutive unanswered attempts the printer is
  /// considered gone (a busy printer answers `[0x00]` instead).
  static const maxSilentAttempts = 3;

  /// Retries while the printer answers `[0x00]` (busy); gives up with
  /// [PrinterTimeout] after [maxSilentAttempts] attempts in a row without any
  /// reply, so an unresponsive printer fails in seconds, not minutes.
  Future<void> _untilAck(NiimbotPacket p) async {
    var silent = 0;
    for (var i = 0; i < timings.nakMaxAttempts; i++) {
      try {
        final r = await _request(p);
        silent = 0;
        if (!(r.data.length == 1 && r.data[0] == 0) && r.data.isNotEmpty) return;
      } on PrinterTimeout {
        if (++silent >= maxSilentAttempts) rethrow;
      }
      await Future<void>.delayed(timings.nakRetryDelay);
    }
    throw PrinterBusy(
        'Printer busy (0x${p.command.toRadixString(16)}) after ${timings.nakMaxAttempts} attempts');
  }

  /// Sends the connect handshake; returns the printer's connect result byte.
  Future<int> negotiate() => _exclusive(() async {
        final r = await _request(B1Commands.connect());
        return r.data.isEmpty ? 0 : r.data[0];
      });

  /// True if the printer answered a heartbeat in time.
  Future<bool> heartbeat() => _exclusive(() async {
        try {
          await _request(B1Commands.heartbeat());
          return true;
        } on PrinterTimeout {
          return false;
        }
      });

  Future<void> print(LabelBitmap bmp, {int copies = 1, int density = 3, int labelType = 1}) =>
      _exclusive(() async {
        final n = copies.clamp(1, 99);
        await _untilAck(B1Commands.setDensity(density.clamp(1, 5)));
        await _untilAck(B1Commands.setLabelType(labelType.clamp(1, 3)));
        await _untilAck(B1Commands.printStart(n));
        await _request(B1Commands.pageStart());
        await _request(B1Commands.setPageSize(bmp.height, bmp.width, n));
        for (final p in bmp.toRowPackets()) {
          await _send(p);
        }
        await _request(B1Commands.pageEnd(), timeout: timings.pageTimeout);

        final deadline = DateTime.now().add(timings.statusTimeout * n);
        while (true) {
          try {
            final r = await _request(B1Commands.printStatus());
            final page = r.data.length >= 2 ? (r.data[0] << 8) | r.data[1] : 0;
            if (page >= n) break;
          } on PrinterTimeout {
            // keep polling until the deadline
          }
          if (DateTime.now().isAfter(deadline)) {
            throw PrinterTimeout('Print did not finish in time');
          }
          await Future<void>.delayed(timings.statusPollInterval);
        }

        try {
          await _request(B1Commands.printEnd());
        } on PrinterTimeout {
          // Desktop app ignores a missing 0xF4; the label is already out.
        }
      });
}
