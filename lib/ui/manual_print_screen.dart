import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/checkin_controller.dart';
import '../l10n/app_localizations.dart';
import 'dialogs.dart';

/// Print a label without Pretix (spec §7.5).
class ManualPrintScreen extends StatefulWidget {
  const ManualPrintScreen({super.key, required this.controller, this.previewer});
  final CheckinController controller;
  final LabelPreviewer? previewer;

  @override
  State<ManualPrintScreen> createState() => _ManualPrintScreenState();
}

class _ManualPrintScreenState extends State<ManualPrintScreen> {
  final _text = TextEditingController();
  Timer? _timer;
  Future<ui.Image>? _preview;
  bool _busy = false;

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    setState(() {});
    final p = widget.previewer;
    if (p == null) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _preview = _text.text.trim().isEmpty ? null : p(_text.text));
    });
  }

  Future<void> _print() async {
    setState(() => _busy = true);
    await widget.controller.printManual(_text.text);
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.manualTitle)),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            onChanged: _onChanged,
            decoration: InputDecoration(labelText: l.manualHint, border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          if (_preview != null)
            FutureBuilder<ui.Image>(
              future: _preview,
              builder: (_, s) => s.hasData
                  ? DecoratedBox(
                      decoration: BoxDecoration(border: Border.all(color: Colors.black26)),
                      child: RawImage(image: s.data, fit: BoxFit.contain),
                    )
                  : const SizedBox(height: 150),
            ),
          const Spacer(),
          FilledButton(
            onPressed: _busy || _text.text.trim().isEmpty ? null : _print,
            child: Text(l.actionPrint),
          ),
        ]),
      ),
    );
  }
}
