import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app/checkin_controller.dart';
import '../app/checkin_state.dart';
import '../l10n/app_localizations.dart';
import '../printer/printer_connection.dart';
import '../scan/wedge_listener.dart';
import '../storage/settings.dart';
import 'code_scanner.dart';
import 'dialogs.dart';
import 'result_banner.dart';

void _defaultWakelock(bool on) => WakelockPlus.toggle(enable: on);

/// Main screen (spec §7.2): printer status, viewfinder, last result, actions.
class ScanScreen extends StatefulWidget {
  const ScanScreen({
    super.key,
    required this.controller,
    required this.printer,
    required this.eventName,
    required this.onSearch,
    required this.onManual,
    required this.onSettings,
    required this.onChangePrinter,
    required this.onReinstall,
    this.scannerBuilder = cameraScannerBuilder,
    this.setWakelock = _defaultWakelock,
    this.previewer,
    this.scanSource = ScanSource.camera,
  });

  final CheckinController controller;
  final LabelPrinter printer;
  final String? eventName;
  final VoidCallback onSearch;
  final VoidCallback onManual;
  final VoidCallback onSettings;
  final VoidCallback onChangePrinter;
  final VoidCallback onReinstall;
  final ScannerBuilder scannerBuilder;
  final void Function(bool on) setWakelock;
  final LabelPreviewer? previewer;
  final ScanSource scanSource;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  CheckinResult? _handled;

  CheckinController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    widget.setWakelock(true);
    _c.addListener(_onChange);
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    widget.setWakelock(false);
    super.dispose();
  }

  Future<void> _onChange() async {
    final r = _c.state.result;
    if (r == null || identical(r, _handled) || _c.state.busy) return;
    _handled = r;
    if (ResultBanner.isAlert(r)) {
      HapticFeedback.vibrate(); // longer than an impact: "look up"
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    if (!mounted) return;
    switch (r) {
      case NeedsVerification(:final label):
        final text = await showVerifyDialog(
          context,
          label,
          previewer: widget.previewer,
        );
        text == null ? _c.cancelVerification() : await _c.confirmVerified(text);
      case AlreadyRedeemed(:final attendee):
        final yes = await showAlreadyRedeemedDialog(context, attendee);
        yes
            ? await _c.confirmPrintAlreadyRedeemed()
            : _c.declinePrintAlreadyRedeemed();
      default:
        break;
    }
  }

  Widget _statusBar(AppLocalizations l, PrinterState ps) {
    final (IconData icon, Color color, String text) = switch (ps) {
      PrinterState.connected => (
        Icons.print,
        ResultBanner.green,
        l.printerConnected(widget.printer.printerName ?? ''),
      ),
      PrinterState.connecting => (
        Icons.print_disabled,
        ResultBanner.amber,
        l.printerConnecting,
      ),
      PrinterState.disconnected => (
        Icons.print_disabled,
        ResultBanner.red,
        l.printerDisconnected,
      ),
      PrinterState.none => (
        Icons.print_disabled,
        ResultBanner.red,
        l.printerNone,
      ),
    };
    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, overflow: TextOverflow.ellipsis)),
        if (widget.eventName != null)
          Flexible(
            child: Text(
              widget.eventName!,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }

  Widget _viewfinder(AppLocalizations l, PrinterState ps) {
    if (!_c.hasPretix) {
      return Center(child: Text(l.noPretixHint, textAlign: TextAlign.center));
    }
    final hardware = widget.scanSource == ScanSource.hardware;
    if (ps != PrinterState.connected) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.print_disabled, size: 48),
            const SizedBox(height: 8),
            Text(l.resultPrinterNotReady, textAlign: TextAlign.center),
            TextButton(
              onPressed: widget.onChangePrinter,
              child: Text(l.changePrinter),
            ),
          ],
        ),
      );
    }
    if (hardware) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.qr_code_scanner, size: 64),
            const SizedBox(height: 8),
            Text(
              l.scannerReadyHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      );
    }
    // The camera keeps running under dialogs and pushed screens: only accept
    // codes while this screen is on top.
    return widget.scannerBuilder(context, (code) {
      if (ModalRoute.of(context)?.isCurrent ?? true) _c.onScan(code);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final wedgeActive =
        widget.scanSource == ScanSource.hardware &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    return WedgeListener(
      active: wedgeActive,
      onCode: _c.onScan,
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([_c, widget.printer.state]),
            builder: (context, _) {
              final ps = widget.printer.state.value;
              final st = _c.state;
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _statusBar(l, ps),
                    const SizedBox(height: 12),
                    Expanded(flex: 3, child: _viewfinder(l, ps)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 110,
                      child: st.busy
                          ? const Center(child: CircularProgressIndicator())
                          : st.result == null
                          ? const SizedBox.shrink()
                          : ResultBanner(
                              result: st.result!,
                              onRetry: _c.retry,
                              onReprint: _c.reprintLast,
                              onReinstall: widget.onReinstall,
                            ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (_c.hasPretix)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: widget.onSearch,
                              icon: const Icon(Icons.search),
                              label: Text(l.actionSearch),
                            ),
                          ),
                        if (_c.hasPretix) const SizedBox(width: 8),
                        Expanded(
                          child:
                              (_c.hasPretix
                              ? OutlinedButton.icon
                              : FilledButton.icon)(
                                onPressed: widget.onManual,
                                icon: const Icon(Icons.edit),
                                label: Text(l.actionManual),
                              ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: st.lastLabel == null || st.busy
                                ? null
                                : _c.reprintLast,
                            icon: const Icon(Icons.replay),
                            label: Text(l.actionReprint),
                          ),
                        ),
                        IconButton(
                          tooltip: l.actionSettings,
                          onPressed: widget.onSettings,
                          icon: const Icon(Icons.settings),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
