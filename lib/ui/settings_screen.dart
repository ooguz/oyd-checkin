import 'package:flutter/material.dart';

import '../build_flags.dart';
import '../l10n/app_localizations.dart';
import '../storage/settings.dart';

/// Settings (spec §7.9). Every change is saved immediately (and clamped).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.store,
    required this.hasPretix,
    required this.deviceName,
    required this.logExists,
    required this.onChangeEvent,
    required this.onChangePrinter,
    required this.onConnectPretix,
    required this.onDiagnostics,
    required this.onShareLog,
    required this.onClearLog,
    required this.onRemoveDevice,
    this.zebraBuild = zebraEnabled,
  });

  final SettingsStore store;
  final bool hasPretix;
  final String? deviceName;
  final bool Function() logExists;
  final VoidCallback onChangeEvent;
  final VoidCallback onChangePrinter;
  final VoidCallback onConnectPretix;
  final VoidCallback onDiagnostics;
  final VoidCallback onShareLog;
  final Future<void> Function() onClearLog;
  final Future<void> Function() onRemoveDevice;

  /// Shows the "Zebra build" line (spec §5.9).
  final bool zebraBuild;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppSettings get s => widget.store.value;

  Future<void> _save(AppSettings v) async {
    await widget.store.save(v);
    if (mounted) setState(() {});
  }

  Future<bool> _confirm(String text, String action) async {
    final l = AppLocalizations.of(context);
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.actionCancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    );
    return r ?? false;
  }

  Widget _number(String label, int value, AppSettings Function(int v) apply) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextFormField(
          initialValue: '$value',
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          onChanged: (t) {
            final v = int.tryParse(t.trim());
            if (v != null) _save(apply(v));
          },
        ),
      );

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(children: [
        _header(l.settingsPretixDevice),
        if (widget.hasPretix) ...[
          ListTile(leading: const Icon(Icons.badge), title: Text(widget.deviceName ?? '')),
          ListTile(
            leading: const Icon(Icons.event),
            title: Text(s.eventName ?? '—'),
            subtitle: Text(l.settingsChangeEvent),
            onTap: widget.onChangeEvent,
          ),
        ] else
          ListTile(
            leading: const Icon(Icons.qr_code),
            title: Text(l.settingsConnectPretix),
            subtitle: Text(l.settingsNoPretix),
            onTap: widget.onConnectPretix,
          ),
        _header(l.settingsPrinter),
        ListTile(
          leading: const Icon(Icons.print),
          title: Text(s.printerName ?? '—'),
          subtitle: Text(l.changePrinter),
          onTap: widget.onChangePrinter,
        ),
        ListTile(
            leading: const Icon(Icons.bug_report),
            title: Text(l.settingsDiagnostics),
            onTap: widget.onDiagnostics),
        _header(l.settingsScanSource),
        RadioGroup<ScanSource>(
          groupValue: s.scanSource,
          onChanged: (v) => _save(s.copyWith(scanSource: v)),
          child: Column(children: [
            RadioListTile<ScanSource>(value: ScanSource.camera, title: Text(l.scanSourceCamera)),
            RadioListTile<ScanSource>(value: ScanSource.hardware, title: Text(l.scanSourceHardware)),
          ]),
        ),
        _header(l.settingsBadge),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextFormField(
            initialValue: s.badgeTemplate,
            decoration: InputDecoration(
              labelText: l.settingsBadge,
              helperText: l.settingsBadgeHelp('{attendee_name}, {company}, {order}, {item}'),
              helperMaxLines: 3,
            ),
            onChanged: (t) => _save(s.copyWith(badgeTemplate: t)),
          ),
        ),
        _number(l.settingsFontSize, s.fontSize, (v) => s.copyWith(fontSize: v)),
        SwitchListTile(
            title: Text(l.settingsBold), value: s.bold, onChanged: (v) => _save(s.copyWith(bold: v))),
        _number(l.settingsCopies, s.copies, (v) => s.copyWith(copies: v)),
        _number(l.settingsDensity, s.density, (v) => s.copyWith(density: v)),
        _number(l.settingsLabelType, s.labelType, (v) => s.copyWith(labelType: v)),
        _number(l.settingsWidth, s.labelWidth, (v) => s.copyWith(labelWidth: v)),
        _number(l.settingsHeight, s.labelHeight, (v) => s.copyWith(labelHeight: v)),
        SwitchListTile(
          title: Text(l.settingsVerify),
          value: s.verifyBeforePrint,
          onChanged: (v) => _save(s.copyWith(verifyBeforePrint: v)),
        ),
        SwitchListTile(
          title: Text(l.settingsLogging),
          value: s.loggingEnabled,
          onChanged: (v) => _save(s.copyWith(loggingEnabled: v)),
        ),
        ListTile(
          leading: const Icon(Icons.share),
          title: Text(l.settingsLogShare),
          enabled: widget.logExists(),
          onTap: widget.onShareLog,
        ),
        ListTile(
          leading: const Icon(Icons.delete_outline),
          title: Text(l.settingsLogClear),
          onTap: () async {
            if (await _confirm(l.settingsLogClearConfirm, l.actionDelete)) {
              await widget.onClearLog();
              if (mounted) setState(() {});
            }
          },
        ),
        if (widget.hasPretix)
          ListTile(
            leading: Icon(Icons.link_off, color: Theme.of(context).colorScheme.error),
            title: Text(l.settingsRemoveDevice),
            onTap: () async {
              if (await _confirm(l.settingsRemoveDeviceConfirm, l.actionRemove)) {
                await widget.onRemoveDevice();
                if (context.mounted) Navigator.of(context).maybePop();
              }
            },
          ),
        if (widget.zebraBuild)
          ListTile(leading: const Icon(Icons.info_outline), title: Text(l.settingsZebraBuild)),
        const SizedBox(height: 24),
      ]),
    );
  }
}
