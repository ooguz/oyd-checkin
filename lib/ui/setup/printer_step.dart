import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../printer/ble_transport.dart';
import 'setup_flow.dart';

class PrinterStep extends StatefulWidget {
  const PrinterStep({super.key, required this.services, required this.onNext});
  final SetupServices services;
  final VoidCallback onNext;

  @override
  State<PrinterStep> createState() => _PrinterStepState();
}

class _PrinterStepState extends State<PrinterStep> {
  StreamSubscription<List<DiscoveredPrinter>>? _sub;
  List<DiscoveredPrinter> _found = const [];
  String? _connectingId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  void _scan() {
    _sub?.cancel();
    setState(() {
      _found = const [];
      _error = null;
    });
    _sub = widget.services.scanPrinters().listen(
          (l) => setState(() => _found = l),
          onError: (Object e) =>
              setState(() => _error = AppLocalizations.of(context).errorGeneric(e.toString())),
        );
  }

  Future<void> _use(DiscoveredPrinter p) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _connectingId = p.id;
      _error = null;
    });
    unawaited(_sub?.cancel());
    _sub = null;
    await widget.services.stopScan();
    try {
      await widget.services.usePrinter(p);
    } on Exception catch (e) {
      if (mounted) {
        setState(() {
          _connectingId = null;
          _error = l.setupPrinterFailed(e.toString());
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _connectingId = null);
    widget.onNext();
  }

  @override
  void dispose() {
    _sub?.cancel();
    widget.services.stopScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.setupPrinterHint),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      Expanded(
        child: ListView(children: [
          for (final p in _found)
            ListTile(
              leading: const Icon(Icons.print),
              title: Text(p.name.isEmpty ? p.id : p.name),
              subtitle: Text(_connectingId == p.id ? l.setupConnecting : p.id),
              trailing: _connectingId == p.id
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: _connectingId == null ? () => _use(p) : null,
            ),
        ]),
      ),
      OutlinedButton(onPressed: _connectingId == null ? _scan : null, child: Text(l.setupScanAgain)),
    ]);
  }
}
