import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../pretix/models.dart';
import '../../printer/ble_transport.dart';
import '../../printer/classic_bt.dart';
import '../../printer/printer_ref.dart';
import '../../storage/settings.dart';
import '../code_scanner.dart';
import 'event_list_step.dart';
import 'pretix_device_step.dart';
import 'printer_step.dart';

/// What the setup screens need; implemented by AppServices in main.dart.
abstract interface class SetupServices {
  bool get hasPretix;

  /// Runs `device/initialize`, stores the credentials and builds the gateway.
  Future<DeviceCredentials> initializeDevice(SetupHandshake h);
  Future<List<PretixEvent>> events();
  Future<List<CheckinList>> checkinLists(String eventSlug);
  Future<void> saveEvent(PretixEvent e, List<int> listIds);
  Stream<List<DiscoveredPrinter>> scanPrinters();
  Future<void> stopScan();

  /// Connects to and remembers [p].
  Future<void> usePrinter(PrinterRef p);

  /// Classic Bluetooth devices bonded in Android settings (Zebra build).
  Future<List<PairedDevice>> pairedPrinters();

  /// "Yazıcıyı hazırla" for a Zebra that is not in ZPL mode (spec §5.8).
  Future<void> prepareZebra(PrinterRef p);
  Future<void> testPrint(String text);
}

enum SetupStep { pretix, event, printer, test }

/// Where first-run setup starts, or null when it is not needed. A printer
/// saved by another build that this build cannot use (a Zebra in the default
/// build) sends the user back to the printer step.
SetupStep? setupStart(AppSettings s, {required bool hasPretix, required bool zebraEnabled}) {
  if (s.printerRef(zebraEnabled: zebraEnabled) != null) return null;
  final hadSetup = s.printerId != null && (!hasPretix || s.eventSlug != null);
  return hadSetup ? SetupStep.printer : SetupStep.pretix;
}

/// First-run setup (spec §7.1). With [single], only [startAt] is shown —
/// used by settings for "change event" / "change printer".
class SetupFlow extends StatefulWidget {
  const SetupFlow({
    super.key,
    required this.services,
    required this.onDone,
    this.startAt = SetupStep.pretix,
    this.single = false,
    this.scannerBuilder = cameraScannerBuilder,
  });

  final SetupServices services;
  final VoidCallback onDone;
  final SetupStep startAt;
  final bool single;
  final ScannerBuilder scannerBuilder;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  late SetupStep _step = widget.startAt;

  void _next() {
    if (widget.single) return widget.onDone();
    setState(() {
      _step = switch (_step) {
        SetupStep.pretix => widget.services.hasPretix ? SetupStep.event : SetupStep.printer,
        SetupStep.event => SetupStep.printer,
        SetupStep.printer => SetupStep.test,
        SetupStep.test => SetupStep.test,
      };
    });
    if (_step == SetupStep.test && widget.single) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (title, body) = switch (_step) {
      SetupStep.pretix => (
          l.setupPretixTitle,
          PretixDeviceStep(
              services: widget.services, scannerBuilder: widget.scannerBuilder, onNext: _next),
        ),
      SetupStep.event => (l.setupEventTitle, EventListStep(services: widget.services, onNext: _next)),
      SetupStep.printer => (l.setupPrinterTitle, PrinterStep(services: widget.services, onNext: _next)),
      SetupStep.test => (
          l.setupTestTitle,
          _TestStep(services: widget.services, onDone: widget.onDone),
        ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: body)),
    );
  }
}

class _TestStep extends StatefulWidget {
  const _TestStep({required this.services, required this.onDone});
  final SetupServices services;
  final VoidCallback onDone;

  @override
  State<_TestStep> createState() => _TestStepState();
}

class _TestStepState extends State<_TestStep> {
  bool _busy = false;
  String? _error;

  Future<void> _print() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.services.testPrint(l.setupTestLabel);
    } on Exception catch (e) {
      _error = l.errorGeneric(e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.setupTestHint),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: _busy ? null : _print, child: Text(l.setupTestPrint)),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      const Spacer(),
      FilledButton(onPressed: _busy ? null : widget.onDone, child: Text(l.actionDone)),
    ]);
  }
}
