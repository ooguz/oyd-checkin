import 'dart:async';

import 'package:flutter/foundation.dart';

import '../label/label_renderer.dart';
import '../storage/settings.dart';
import 'b1_printer.dart';
import 'printer_driver.dart';
import 'printer_ref.dart';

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
    this.render = renderLabel,
  });

  final Future<PrinterDriver> Function(PrinterRef ref) connector;
  final Duration heartbeatInterval;
  final Duration reconnectDelay;
  final Renderer render;

  final _state = ValueNotifier<PrinterState>(PrinterState.none);
  PrinterRef? _ref;
  Object? _lastError;
  int _generation = 0; // bumps on use/forget so stale callbacks are ignored
  PrinterDriver? _printer;
  StreamSubscription<bool>? _linkSub;
  Timer? _heartbeat;
  Timer? _retry;
  bool _printing = false;
  int _missed = 0;

  @override
  ValueListenable<PrinterState> get state => _state;

  @override
  String? get printerName => _ref?.name;

  /// The remembered printer, if any.
  PrinterRef? get current => _ref;

  /// Why the last connection attempt failed (null after a success).
  Object? get lastError => _lastError;

  /// Remembers [ref] and connects; returns after the first attempt.
  Future<void> use(PrinterRef ref) async {
    await _teardown();
    final gen = ++_generation;
    _ref = ref;
    _lastError = null;
    await _connect(gen);
  }

  Future<void> forget() async {
    _generation++;
    _ref = null;
    await _teardown();
    _state.value = PrinterState.none;
  }

  Future<void> _teardown() async {
    _retry?.cancel();
    _heartbeat?.cancel();
    await _linkSub?.cancel();
    _linkSub = null;
    final t = _printer;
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
    final ref = _ref;
    if (ref == null || gen != _generation) return;
    _state.value = PrinterState.connecting;
    try {
      final p = await connector(ref);
      if (gen != _generation) {
        await p.close();
        return;
      }
      _printer = p;
      _linkSub = p.connected.listen((up) {
        if (!up) _onDrop(gen);
      });
      await p.open();
      if (gen != _generation) return;
      _lastError = null;
      _missed = 0;
      _state.value = PrinterState.connected;
      _heartbeat = Timer.periodic(heartbeatInterval, (_) => _beat(gen));
    } on Object catch (e) {
      if (gen != _generation) return;
      _lastError = e;
      await _teardown();
      _state.value = PrinterState.disconnected;
      // A fault (e.g. a Zebra not in ZPL mode) needs the operator; retrying
      // would only repeat it.
      if (e is! PrinterFault) _scheduleRetry(gen);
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
      await p.print(r.bitmap,
          copies: s.copies, density: s.density, labelType: s.labelType, shiftDots: s.zebraShiftDots);
    } finally {
      _printing = false;
    }
  }
}
