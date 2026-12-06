import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../pretix/models.dart';

typedef LabelPreviewer = Future<ui.Image> Function(String text);

/// Desktop-style confirmation: read-only text (optionally editable) with a
/// preview. Returns the text to print, or null to skip printing.
Future<String?> showVerifyDialog(BuildContext context, String label, {LabelPreviewer? previewer}) =>
    showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _VerifyDialog(label: label, previewer: previewer),
    );

class _VerifyDialog extends StatefulWidget {
  const _VerifyDialog({required this.label, this.previewer});
  final String label;
  final LabelPreviewer? previewer;

  @override
  State<_VerifyDialog> createState() => _VerifyDialogState();
}

class _VerifyDialogState extends State<_VerifyDialog> {
  late final _text = TextEditingController(text: widget.label);
  bool _editing = false;
  Future<ui.Image>? _preview;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final p = widget.previewer;
    if (p != null) setState(() => _preview = p(_text.text));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.verifyTitle),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_preview != null)
          FutureBuilder<ui.Image>(
            future: _preview,
            builder: (_, s) => s.hasData
                ? DecoratedBox(
                    decoration: BoxDecoration(border: Border.all(color: Colors.black26)),
                    child: RawImage(image: s.data, width: 240),
                  )
                : const SizedBox(height: 150),
          ),
        TextField(
          controller: _text,
          readOnly: !_editing,
          maxLines: null,
          autofocus: true,
          onChanged: (_) => _refresh(),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.actionCancel)),
        if (!_editing)
          TextButton(onPressed: () => setState(() => _editing = true), child: Text(l.verifyEdit)),
        FilledButton(onPressed: () => Navigator.pop(context, _text.text), child: Text(l.actionPrint)),
      ],
    );
  }
}

/// "Already checked in — print anyway?" Returns true to print.
Future<bool> showAlreadyRedeemedDialog(BuildContext context, Attendee a) async {
  final l = AppLocalizations.of(context);
  final t = a.lastCheckin;
  final body = t == null
      ? l.alreadyBodyNoTime(a.name)
      : l.alreadyBody(a.name, MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(t.toLocal())));
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text(l.alreadyTitle),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.actionCancel)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.printAnyway)),
      ],
    ),
  );
  return r ?? false;
}
