import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../../l10n/app_localizations.dart';
import '../../build_flags.dart';
import '../../printer/b1_printer.dart' show PrinterException, PrinterFault;
import '../../printer/ble_transport.dart';
import '../../printer/classic_bt.dart';
import '../../printer/printer_ref.dart';
import 'setup_flow.dart';

class PrinterStep extends StatefulWidget {
  const PrinterStep({super.key, required this.services, required this.onNext, this.showPaired});
  final SetupServices services;
  final VoidCallback onNext;

  /// Show Android-bonded classic devices (Zebra). Null: Zebra build on Android.
  final bool? showPaired;

  @override
  State<PrinterStep> createState() => _PrinterStepState();
}

class _PrinterStepState extends State<PrinterStep> {
  StreamSubscription<List<DiscoveredPrinter>>? _sub;
  List<DiscoveredPrinter> _found = const [];
  List<PairedDevice> _paired = const [];
  String? _pairedError;
  String? _connectingId;
  String? _error;
  PrinterRef? _faultRef; // a Zebra that failed with a fault: offer "Yazıcıyı hazırla"
  bool _pairedRequested = false;

  bool get _showPaired => widget.showPaired ?? (zebraEnabled && Platform.isAndroid);

  Future<void> _loadPaired() async {
    try {
      final l = await widget.services.pairedPrinters();
      if (mounted) setState(() => _paired = l);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _pairedError = e.message ?? e.code);
    } on Object catch (e) {
      if (mounted) setState(() => _pairedError = e.toString());
    }
  }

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
      _pairedError = null;
      _faultRef = null;
    });
    _pairedRequested = false;
    _sub = widget.services.scanPrinters().listen(
      (l) {
        setState(() => _found = l);
        _afterScanStarted();
      },
      onError: (Object e) {
        setState(() => _error = AppLocalizations.of(context).errorGeneric(e.toString()));
        _afterScanStarted();
      },
    );
  }

  /// The BLE scan asks for the Bluetooth permissions first; the bonded list is
  /// read only after that, so the two never race for the permission dialog.
  void _afterScanStarted() {
    if (!_showPaired || _pairedRequested) return;
    _pairedRequested = true;
    _loadPaired();
  }

  Future<void> _prepare(PrinterRef p) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _connectingId = p.id;
      _error = null;
      _faultRef = null;
    });
    try {
      await widget.services.prepareZebra(p);
    } on Exception catch (e) {
      if (mounted) {
        setState(() {
          _connectingId = null;
          _faultRef = p;
          _error = l.setupPrinterFailed(e is PrinterException ? e.message : e.toString());
        });
      }
      return;
    }
    if (mounted) await _use(p);
  }

  Future<void> _use(PrinterRef p) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _connectingId = p.id;
      _error = null;
      _faultRef = null;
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
          if (e is PrinterFault && p.kind == PrinterKind.zebra) _faultRef = p;
          _error = l.setupPrinterFailed(e is PrinterException ? e.message : e.toString());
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
      if (_faultRef != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FilledButton(
            onPressed: _connectingId == null ? () => _prepare(_faultRef!) : null,
            child: Text(l.zebraPrepare),
          ),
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
              onTap: _connectingId == null
                  ? () => _use(PrinterRef(kind: PrinterKind.b1, id: p.id, name: p.name.isEmpty ? p.id : p.name))
                  : null,
            ),
          if (_showPaired) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(l.setupPairedTitle, style: Theme.of(context).textTheme.titleSmall),
            ),
            if (_pairedError != null)
              Text(l.errorGeneric(_pairedError!), style: TextStyle(color: Theme.of(context).colorScheme.error))
            else if (_paired.isEmpty)
              Text(l.setupPairedEmpty),
            for (final d in _paired)
              ListTile(
                leading: const Icon(Icons.print_outlined),
                title: Text(d.name),
                subtitle: Text(_connectingId == d.address ? l.setupConnecting : d.address),
                trailing: _connectingId == d.address
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
                onTap: _connectingId == null
                    ? () => _use(PrinterRef(kind: PrinterKind.zebra, id: d.address, name: d.name))
                    : null,
              ),
          ],
        ]),
      ),
      OutlinedButton(onPressed: _connectingId == null ? _scan : null, child: Text(l.setupScanAgain)),
    ]);
  }
}
