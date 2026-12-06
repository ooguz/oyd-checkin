import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../label/label_renderer.dart';
import '../printer/printer_connection.dart' show Renderer;
import '../printer/zebra/zebra_driver.dart';
import '../storage/settings.dart';

/// Zebra QLn320 diagnostics (spec 2026-12-07 §3.4, §5.8): prepare (persistent
/// printer change, only from this button), calibrate, status, shift, test print.
class ZebraDebugScreen extends StatefulWidget {
  const ZebraDebugScreen({super.key, required this.store, required this.connect, this.render = renderLabel});

  final SettingsStore store;

  /// Opens the saved Zebra without the ZPL-mode check.
  final Future<ZebraDriver> Function() connect;
  final Renderer render;

  @override
  State<ZebraDebugScreen> createState() => _ZebraDebugScreenState();
}

class _ZebraDebugScreenState extends State<ZebraDebugScreen> {
  ZebraDriver? _driver;
  final _log = <String>[];
  bool _busy = false;
  String? _summary;
  late final _shift = TextEditingController(text: '${widget.store.value.zebraShiftDots}');

  @override
  void initState() {
    super.initState();
    unawaited(_run('connect', () async => _driver = await widget.connect()));
  }

  @override
  void dispose() {
    _shift.dispose();
    unawaited(_driver?.close());
    super.dispose();
  }

  void _add(String s) {
    final ts = DateTime.now().toIso8601String().substring(11, 23);
    if (mounted) setState(() => _log.insert(0, '$ts $s'));
  }

  Future<void> _run(String label, Future<void> Function() fn) async {
    setState(() => _busy = true);
    final sw = Stopwatch()..start();
    try {
      await fn();
      _add('$label OK (${sw.elapsedMilliseconds} ms)');
    } catch (e) {
      _add('$label FAILED (${sw.elapsedMilliseconds} ms): $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(String text) => setState(() => _summary = text);

  Future<void> _prepare(AppLocalizations l) => _run('prepare', () async {
        final s = await _driver!.prepare();
        _add('$s');
        _show(s.faultText ?? l.zebraReady);
      });

  Future<void> _status(AppLocalizations l) => _run('status', () async {
        final s = await _driver!.status();
        _add('$s');
        _show(s.faultText ?? l.zebraReady);
      });

  Future<void> _testPrint() => _run('test print', () async {
        final s = widget.store.value;
        final r = await widget.render('Test', s.labelSpec);
        await _driver!.print(r.bitmap, copies: 1, density: s.density, labelType: 1, shiftDots: s.zebraShiftDots);
      });

  Future<void> _saveShift() async {
    final v = (int.tryParse(_shift.text.trim()) ?? 0).clamp(-100, 100);
    await widget.store.save(widget.store.value.copyWith(zebraShiftDots: v));
    _shift.text = '$v';
    _add('shift = $v');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ready = _driver != null && !_busy;
    return Scaffold(
      appBar: AppBar(title: Text(l.zebraTitle), actions: [
        IconButton(
          icon: const Icon(Icons.share),
          onPressed: () => SharePlus.instance.share(ShareParams(text: _log.reversed.join('\n'))),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (_summary != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_summary!, style: Theme.of(context).textTheme.titleMedium),
          ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: ready ? () => _prepare(l) : null, child: Text(l.zebraPrepare)),
          OutlinedButton(
              onPressed: ready ? () => _run('calibrate', _driver!.calibrate) : null, child: Text(l.zebraCalibrate)),
          OutlinedButton(onPressed: ready ? () => _status(l) : null, child: Text(l.zebraStatus)),
          OutlinedButton(onPressed: ready ? _testPrint : null, child: Text(l.zebraTestPrint)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _shift,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: InputDecoration(labelText: l.zebraShift),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: _saveShift, child: Text(l.actionSave)),
        ]),
        const Divider(height: 32),
        for (final line in _log) Text(line, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
      ]),
    );
  }
}
