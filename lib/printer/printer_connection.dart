import 'dart:async';

import 'package:flutter/foundation.dart';

import '../label/label_renderer.dart';
import '../storage/settings.dart';
import 'b1_printer.dart';
import 'transport.dart';

enum PrinterState { none, connecting, connected, disconnected }

/// What the check-in flow needs from "the printer".
abstract interface class LabelPrinter {
  ValueListenable<PrinterState> get state;
  String? get printerName;
  Future<void> printText(String text, AppSettings s);
}

typedef Renderer = Future<RenderedLabel> Function(String text, LabelSpec spec);

/// Keeps one remembered printer connected: reconnects on drop, sends a
/// heartbeat when idle and reconnects after three missed heartbeats.
class PrinterConnectionManager implements LabelPrinter {
  PrinterConnectionManager({
    required this.connector,
    this.heartbeatInterval = const Duration(seconds: 5),
    this.reconnectDelay = const Duration(seconds: 2),
    this.timings = const PrinterTimings(),
    this.render = renderLabel,
  });

  final Future<NiimbotTransport> Function(String id) connector;
  final Duration heartbeatInterval;
  final Duration reconnectDelay;
  final PrinterTimings timings;
  final Renderer render;

  final _state = ValueNotifier<PrinterState>(PrinterState.none);
  String? _id;
  String? _name;
  int _generation = 0; // bumps on use/forget so stale callbacks are ignored
  NiimbotTransport? _transport;
  B1Printer? _printer;
  StreamSubscription<bool>? _linkSub;
  Timer? _heartbeat;
  Timer? _retry;
  bool _printing = false;
  int _missed = 0;

  @override
  ValueListenable<PrinterState> get state => _state;

  @override
  String? get printerName => _name;

  /// Remembers [deviceId] and connects; returns after the first attempt.
  Future<void> use(String deviceId, String name) async {
    await _teardown();
    final gen = ++_generation;
    _id = deviceId;
    _name = name;
    await _connect(gen);
  }

  Future<void> forget() async {
    _generation++;
    _id = null;
    _name = null;
    await _teardown();
    _state.value = PrinterState.none;
  }

  Future<void> _teardown() async {
    _retry?.cancel();
    _heartbeat?.cancel();
    await _linkSub?.cancel();
    _linkSub = null;
    final t = _transport;
    _transport = null;
    _printer = null;
    if (t != null) {
      try {
        await t.close();
      } on Object {
        // already gone
      }
    }
  }

  Future<void> _connect(int gen) async {
    final id = _id;
    if (id == null || gen != _generation) return;
    _state.value = PrinterState.connecting;
    try {
      final t = await connector(id);
      if (gen != _generation) {
        await t.close();
        return;
      }
      _transport = t;
      final p = B1Printer(t, timings: timings);
      _printer = p;
      _linkSub = t.connected.listen((up) {
        if (!up) _onDrop(gen);
      });
      try {
        await p.negotiate();
      } on PrinterTimeout {
        // Some firmware may not answer 0xC1; printing still works.
      }
      if (gen != _generation) return;
      _missed = 0;
      _state.value = PrinterState.connected;
      _heartbeat = Timer.periodic(heartbeatInterval, (_) => _beat(gen));
    } on Object {
      if (gen != _generation) return;
      await _teardown();
      _state.value = PrinterState.disconnected;
      _scheduleRetry(gen);
    }
  }

  void _scheduleRetry(int gen) {
    _retry?.cancel();
    _retry = Timer(reconnectDelay, () => _connect(gen));
  }

  Future<void> _onDrop(int gen) async {
    if (gen != _generation) return;
    await _teardown();
    _state.value = PrinterState.disconnected;
    _scheduleRetry(gen);
  }

  Future<void> _beat(int gen) async {
    final p = _printer;
    if (p == null || _printing || gen != _generation) return;
    final ok = await p.heartbeat().catchError((Object _) => false);
    if (gen != _generation) return;
    _missed = ok ? 0 : _missed + 1;
    if (_missed >= 3) await _onDrop(gen);
  }

  @override
  Future<void> printText(String text, AppSettings s) async {
    final p = _printer;
    if (p == null || _state.value != PrinterState.connected) throw PrinterDisconnected();
    _printing = true;
    try {
      final r = await render(text, s.labelSpec);
      await p.print(r.bitmap, copies: s.copies, density: s.density, labelType: s.labelType);
    } finally {
      _printing = false;
    }
  }
}
