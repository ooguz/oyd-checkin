import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:oyd_checkin/printer/transport.dart';

/// Simulated Zebra QLn320 speaking ZPL `~HS` and SGD over a byte pipe.
/// Replies leave in the order requests arrived (like the real printer);
/// [replyDelays] adds a delay before the n-th reply.
class FakeZebra implements NiimbotTransport {
  final _incoming = StreamController<Uint8List>.broadcast();
  final _connected = StreamController<bool>.broadcast();
  Future<void>? _out; // started lazily in the caller's zone (fake async in widget tests)
  int _replyNo = 0;
  bool _closed = false;

  // Printer state.
  bool paperOut = false;
  bool headOpen = false;
  bool paused = false;
  bool labelWaiting = false;
  int odometer = 1000;
  int remaining = 0;
  String language = 'zpl';

  // Behaviour knobs.
  bool silentHs = false;
  bool odometerUnreadable = false;
  List<Duration> replyDelays = [];
  Duration perCopy = const Duration(milliseconds: 20);
  bool peel = false;
  Duration peelHold = const Duration(milliseconds: 300);
  bool paperOutOnJob = false;
  bool stuckOnJob = false;
  bool dropOnJob = false;

  /// Every command written, in order.
  final sent = <String>[];
  List<String> get jobs => [for (final s in sent) if (s.startsWith('^XA^MNY^PW')) s];
  int get cancels => sent.where((s) => s == '~JA').length;

  @override
  Stream<Uint8List> get incoming => _incoming.stream;

  @override
  Stream<bool> get connected => _connected.stream;

  @override
  Future<void> write(Uint8List bytes) async {
    if (_closed) throw StateError('closed');
    final cmd = latin1.decode(bytes);
    sent.add(cmd);
    if (cmd == '~HS') {
      if (silentHs) return;
      final snapshot = _hs();
      _reply(snapshot);
    } else if (cmd.startsWith('! U1 getvar')) {
      final name = RegExp(r'"([^"]+)"').firstMatch(cmd)!.group(1)!;
      final v = switch (name) {
        'odometer.total_label_count' => odometerUnreadable ? '?' : '$odometer',
        'device.languages' => language,
        _ => '?',
      };
      _reply(['"$v"\r\n']);
    } else if (cmd.startsWith('! U1 setvar "device.languages"')) {
      language = RegExp(r'"([^"]+)"\s*\r\n$').firstMatch(cmd)!.group(1)!;
    } else if (cmd.startsWith('^XA^MNY^PW')) {
      _job(int.parse(RegExp(r'\^PQ(\d+)').firstMatch(cmd)!.group(1)!));
    }
  }

  List<String> _hs() {
    final l1 = '030,${b(paperOut)},${b(paused)},0245,${remaining > 0 ? '001' : '000'},0,0,0,000,0,0,0';
    final l2 = '000,0,${b(headOpen)},0,0,2,4,${b(labelWaiting)},${remaining.toString().padLeft(8, '0')},1,000';
    final all = '\x02$l1\x03\r\n\x02$l2\x03\r\n\x021234,0\x03\r\n';
    return [all.substring(0, 20), all.substring(20)]; // fragmented on purpose
  }

  static String b(bool v) => v ? '1' : '0';

  void _reply(List<String> chunks) {
    final delay = _replyNo < replyDelays.length ? replyDelays[_replyNo] : Duration.zero;
    _replyNo++;
    _out = (_out ?? Future<void>.value()).then((_) async {
      await Future<void>.delayed(delay);
      for (final c in chunks) {
        if (!_closed) _incoming.add(Uint8List.fromList(latin1.encode(c)));
      }
    });
  }

  Future<void> _job(int copies) async {
    if (dropOnJob) {
      _closed = true;
      _connected.add(false);
      return;
    }
    remaining = copies;
    if (paperOutOnJob) {
      paperOut = true;
      return;
    }
    if (stuckOnJob) return;
    for (var i = 0; i < copies; i++) {
      if (peel && i > 0) {
        labelWaiting = true; // previous label not taken yet
        await Future<void>.delayed(peelHold);
        labelWaiting = false;
      }
      await Future<void>.delayed(perCopy);
      if (sent.contains('~JA') || _closed) return;
      odometer++;
      remaining--;
    }
  }

  /// Simulates the printer switching off.
  void dropLink() {
    _closed = true;
    _connected.add(false);
  }

  @override
  Future<void> close() async {
    _closed = true;
  }
}
