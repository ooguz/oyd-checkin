import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../printer/b1_printer.dart';
import '../printer/ble_transport.dart';
import '../printer/packet.dart';
import '../printer/raster.dart';

/// 384×240 frame with a diagonal cross: shows clipping and skew at a glance.
LabelBitmap testPatternBitmap({int width = 384, int height = 240}) {
  final rows = List.generate(height, (_) => Uint8List(width ~/ 8));
  void set(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) return;
    rows[y][x >> 3] |= 0x80 >> (x & 7);
  }

  for (var x = 0; x < width; x++) {
    for (var t = 0; t < 3; t++) {
      set(x, t);
      set(x, height - 1 - t);
    }
  }
  for (var y = 0; y < height; y++) {
    for (var t = 0; t < 3; t++) {
      set(t, y);
      set(width - 1 - t, y);
    }
    final x = y * width ~/ height;
    set(x, y);
    set(x + 1, y);
    set(width - 1 - x, y);
    set(width - 2 - x, y);
  }
  return LabelBitmap(width, height, rows);
}

/// Diagnostic screen for the BLE link (Task 4 spike; reachable from settings).
/// Developer-facing, so its strings are not localized.
class DebugPrinterScreen extends StatefulWidget {
  const DebugPrinterScreen({super.key});

  @override
  State<DebugPrinterScreen> createState() => _DebugPrinterScreenState();
}

class _DebugPrinterScreenState extends State<DebugPrinterScreen> {
  final _scanner = BleScanner();
  List<DiscoveredPrinter> _found = [];
  StreamSubscription<List<DiscoveredPrinter>>? _scanSub;
  BleNiimbotTransport? _transport;
  B1Printer? _printer;
  final _log = <String>[];
  bool _busy = false;

  final _interval = TextEditingController(text: '10');
  final _respTimeout = TextEditingController(text: '1000');
  final _copies = TextEditingController(text: '1');
  final _density = TextEditingController(text: '3');

  void _add(String s) {
    final ts = DateTime.now().toIso8601String().substring(11, 23);
    setState(() => _log.insert(0, '$ts $s'));
  }

  String _hex(NiimbotPacket p) => p.toBytes().map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

  Future<void> _scan() async {
    await _scanSub?.cancel();
    setState(() => _found = []);
    _scanSub = _scanner.scan().listen((l) => setState(() => _found = l),
        onError: (Object e) => _add('scan error: $e'));
  }

  PrinterTimings get _timings => PrinterTimings(
        packetInterval: Duration(milliseconds: int.tryParse(_interval.text) ?? 10),
        responseTimeout: Duration(milliseconds: int.tryParse(_respTimeout.text) ?? 1000),
      );

  Future<void> _run(String label, Future<void> Function() fn) async {
    setState(() => _busy = true);
    final sw = Stopwatch()..start();
    try {
      await fn();
      _add('$label OK (${sw.elapsedMilliseconds} ms)');
    } catch (e) {
      _add('$label FAILED (${sw.elapsedMilliseconds} ms): $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _connect(DiscoveredPrinter p) => _run('connect ${p.name}', () async {
        await _scanner.stop();
        await _transport?.close();
        final t = await BleNiimbotTransport.connect(p.id);
        _transport = t;
        _add('char ${t.characteristicUuid}, mtu ${t.mtu}');
        t.connected.listen((up) => _add(up ? 'link up' : 'link DOWN'));
        _printer = B1Printer(t, timings: _timings)
          ..onTraffic = (out, pk) => _add('${out ? '>>' : '<<'} ${_hex(pk)}');
      });

  Future<void> _negotiate() => _run('negotiate', () async {
        final r = await _printer!.negotiate();
        _add('connect result: $r');
      });

  Future<void> _print() => _run('print', () async {
        final t = _transport!;
        _printer = B1Printer(t, timings: _timings)
          ..onTraffic = (out, pk) {
            if (pk.command != 0x85 && pk.command != 0x84) {
              _add('${out ? '>>' : '<<'} ${_hex(pk)}');
            }
          };
        await _printer!.print(testPatternBitmap(),
            copies: int.tryParse(_copies.text) ?? 1, density: int.tryParse(_density.text) ?? 3);
      });

  @override
  void dispose() {
    _scanSub?.cancel();
    _transport?.close();
    super.dispose();
  }

  Widget _num(String label, TextEditingController c) => SizedBox(
        width: 90,
        child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: label, isDense: true)),
      );

  @override
  Widget build(BuildContext context) {
    final connected = _printer != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Printer diagnostics'), actions: [
        IconButton(
          icon: const Icon(Icons.share),
          onPressed: () => SharePlus.instance.share(ShareParams(text: _log.reversed.join('\n'))),
        ),
      ]),
      body: Column(children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: _busy ? null : _scan, child: const Text('Scan')),
          FilledButton(
              onPressed: _busy || !connected ? null : _negotiate, child: const Text('Negotiate')),
          FilledButton(
              onPressed: _busy || !connected ? null : _print, child: const Text('Print test')),
          _num('interval ms', _interval),
          _num('timeout ms', _respTimeout),
          _num('copies', _copies),
          _num('density', _density),
        ]),
        for (final p in _found)
          ListTile(
            dense: true,
            title: Text(p.name.isEmpty ? p.id : p.name),
            subtitle: Text('${p.id}  RSSI ${p.rssi}'),
            onTap: _busy ? null : () => _connect(p),
          ),
        const Divider(),
        Expanded(
          child: ListView(
            children: [
              for (final l in _log)
                Text(l, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
            ],
          ),
        ),
      ]),
    );
  }
}
