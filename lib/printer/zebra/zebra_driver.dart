import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../b1_printer.dart' show PrinterDisconnected, PrinterFault, PrinterTimeout;
import '../printer_driver.dart';
import '../raster.dart';
import '../transport.dart';
import 'host_status.dart';
import 'zebra_reader.dart';
import 'zpl.dart';

class ZebraTimings {
  const ZebraTimings({
    this.responseTimeout = const Duration(seconds: 3),
    this.pollInterval = const Duration(milliseconds: 300),
    this.progressTimeout = const Duration(seconds: 10),
  });

  final Duration responseTimeout;
  final Duration pollInterval;

  /// Longest time a job may go without the odometer advancing or a
  /// peel-mode label waiting to be taken.
  final Duration progressTimeout;
}

const _notZpl = 'Zebra ZPL modunda değil — Ayarlar → Yazıcı tanı → Yazıcıyı hazırla';
const _unverified = 'Zebra baskıyı doğrulayamadı';
const _leftover = 'Zebra: önceki iş iptal edildi, tekrar basın';

enum _Kind { hs, sgd }

class _Pending {
  _Pending(this.kind, this.need);
  final _Kind kind;
  final int need;
  final lines = <String>[];
  final completer = Completer<List<String>>();
  DateTime? abandonedAt;
}

/// Zebra QLn320 (ZPL over a byte pipe), spec 2026-12-07 §5.3–5.4.
/// One operation at a time. Replies are matched to requests in order; a
/// request that timed out still consumes its late reply for a while, so the
/// late reply is never taken as the answer to a newer request.
class ZebraDriver implements PrinterDriver {
  ZebraDriver(this._t, {this.timings = const ZebraTimings(), this.checkLanguage = true}) {
    _subs.add(_t.incoming.listen(_reader.add));
    _subs.add(_reader.replies.listen(_onReply));
    _subs.add(_t.connected.listen((up) {
      if (!up) _onDown();
    }));
  }

  final NiimbotTransport _t;
  final ZebraTimings timings;

  /// When false, [open] does not talk to the printer (diagnostics connects
  /// to printers that are not in ZPL mode yet).
  final bool checkLanguage;

  final _reader = ZebraReader();
  final _subs = <StreamSubscription<dynamic>>[];
  final _queue = <_Pending>[];
  Future<void> _lock = Future.value();
  bool _down = false;

  @override
  Stream<bool> get connected => _t.connected;

  Future<T> _exclusive<T>(Future<T> Function() body) {
    final result = _lock.then((_) => body());
    _lock = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  void _onDown() {
    _down = true;
    for (final p in _queue) {
      if (p.abandonedAt == null && !p.completer.isCompleted) {
        p.completer.completeError(PrinterDisconnected('Zebra disconnected'));
      }
    }
    _queue.clear();
  }

  void _onReply(ZebraReply r) {
    final now = DateTime.now();
    _queue.removeWhere((p) => p.abandonedAt != null && now.difference(p.abandonedAt!) > timings.responseTimeout);
    final kind = r is HsFrame ? _Kind.hs : _Kind.sgd;
    final i = _queue.indexWhere((p) => p.kind == kind);
    if (i < 0) return; // unsolicited
    final p = _queue[i];
    p.lines.add(switch (r) {
      HsFrame(:final line) => line,
      SgdValue(:final value) => value,
    });
    if (p.lines.length < p.need) return;
    _queue.removeAt(i);
    if (p.abandonedAt == null) p.completer.complete(p.lines);
  }

  Future<void> _send(String text) async {
    if (_down) throw PrinterDisconnected('Zebra disconnected');
    await _t.write(Uint8List.fromList(latin1.encode(text)));
  }

  Future<List<String>> _request(String cmd, _Kind kind, int need) async {
    if (_down) throw PrinterDisconnected('Zebra disconnected');
    final p = _Pending(kind, need);
    _queue.add(p);
    await _send(cmd);
    try {
      return await p.completer.future.timeout(timings.responseTimeout);
    } on TimeoutException {
      p.abandonedAt = DateTime.now();
      throw PrinterTimeout('Zebra did not answer ${cmd.trim()}');
    }
  }

  Future<HostStatus> _status() async => HostStatus.parse(await _request(zplHostStatus, _Kind.hs, 3));

  Future<String> _getVar(String name) async => (await _request(sgdGet(name), _Kind.sgd, 1)).single;

  /// Odometer value, or null when it cannot be read.
  Future<int?> _odometer() async {
    try {
      return int.tryParse((await _getVar('odometer.total_label_count')).trim());
    } on PrinterTimeout {
      return null;
    }
  }

  Future<void> _cancel() async {
    try {
      await _send(zplCancelAll);
    } on Object {
      // best effort: the link may already be gone
    }
  }

  /// Current `~HS` status.
  Future<HostStatus> status() => _exclusive(_status);

  /// An SGD variable's value.
  Future<String> getVar(String name) => _exclusive(() => _getVar(name));

  @override
  Future<void> open() => _exclusive(() async {
        if (!checkLanguage) return;
        try {
          await _status();
        } on PrinterTimeout {
          // SGD answers in every language mode; ~HS only in ZPL.
          final lang = await _getVar('device.languages');
          if (!lang.toLowerCase().contains('zpl')) throw PrinterFault(_notZpl);
          rethrow;
        }
      });

  @override
  Future<bool> heartbeat() => _exclusive(() async {
        try {
          await _status();
          return true;
        } on PrinterTimeout {
          return false;
        } on PrinterDisconnected {
          return false;
        }
      });

  @override
  Future<void> print(LabelBitmap bmp,
          {required int copies, required int density, required int labelType, required int shiftDots}) =>
      _exclusive(() async {
        final n = copies.clamp(1, 99);
        final before = await _status();
        final fault = before.faultText;
        if (fault != null) throw PrinterFault(fault);
        if (before.formatsInBuffer > 0 || before.labelsRemaining > 0) {
          // An earlier job is still in the printer (e.g. the link dropped
          // mid-job). Its labels would advance the odometer and be credited
          // to this print, so cancel it and let the operator print again.
          await _cancel();
          throw PrinterFault(_leftover);
        }
        final start = await _odometer();
        if (start == null) throw PrinterFault(_unverified);

        await _send(zplLabelJob(bmp, copies: n, density: density, shiftDots: shiftDots));

        final target = start + n;
        var last = start;
        var lastProgress = DateTime.now();
        var lastRead = DateTime.now();
        while (true) {
          await Future<void>.delayed(timings.pollInterval);
          if (_down) throw PrinterDisconnected('Zebra disconnected');
          HostStatus? s;
          try {
            s = await _status();
          } on PrinterTimeout {
            s = null;
          }
          final f = s?.faultText;
          if (f != null) {
            await _cancel();
            throw PrinterFault(f);
          }
          final now = DateTime.now();
          final odo = await _odometer();
          if (odo != null) {
            lastRead = now;
            if (odo >= target) return;
            if (odo > last) {
              last = odo;
              lastProgress = now;
            }
          }
          if (s?.labelWaiting ?? false) lastProgress = now;
          if (now.difference(lastRead) > timings.progressTimeout) {
            await _cancel();
            throw PrinterFault(_unverified);
          }
          if (now.difference(lastProgress) > timings.progressTimeout) {
            await _cancel();
            throw PrinterTimeout('Zebra: baskı zaman aşımı');
          }
        }
      });

  /// Puts the printer in ZPL mode, saves gap media, calibrates, then checks
  /// the status (spec §5.8). Persistent printer change: only from a button.
  Future<HostStatus> prepare() => _exclusive(() async {
        await _send(sgdSet('device.languages', 'zpl'));
        await _send(zplSaveGapMedia);
        await _send(zplCalibrate);
        PrinterTimeout? last;
        for (var i = 0; i < 3; i++) {
          try {
            return await _status();
          } on PrinterTimeout catch (e) {
            last = e;
          }
        }
        throw last!;
      });

  /// Media sensor calibration (`~JC`).
  Future<void> calibrate() => _exclusive(() => _send(zplCalibrate));

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _t.close();
  }
}
