import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../pretix/models.dart';
import '../../pretix/secret.dart';
import '../../scan/wedge_listener.dart';
import '../code_scanner.dart';
import 'setup_flow.dart';

class PretixDeviceStep extends StatefulWidget {
  const PretixDeviceStep(
      {super.key, required this.services, required this.scannerBuilder, required this.onNext});

  final SetupServices services;
  final ScannerBuilder scannerBuilder;
  final VoidCallback onNext;

  @override
  State<PretixDeviceStep> createState() => _PretixDeviceStepState();
}

class _PretixDeviceStepState extends State<PretixDeviceStep> {
  bool _busy = false;
  bool _manual = false;
  String? _error;
  final _url = TextEditingController(text: 'https://');
  final _token = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _onCode(String raw) async {
    if (_busy) return;
    final h = parseSetupHandshake(raw);
    if (h == null) {
      setState(() => _error = AppLocalizations.of(context).setupNotSetupCode);
      return;
    }
    await _initialize(h);
  }

  Future<void> _initialize(SetupHandshake h) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    String? err;
    try {
      await widget.services.initializeDevice(h);
    } on PretixNetworkException {
      err = l.errorNetwork;
    } on PretixHttpException catch (e) {
      err = l.setupInitRejected(e.status);
    } on Exception catch (e) {
      err = l.errorGeneric(e.toString());
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) widget.onNext();
  }

  void _submitManual() {
    final raw = '{"handshake_version":1,"url":${_json(_url.text.trim())},"token":${_json(_token.text.trim())}}';
    _onCode(raw);
  }

  static String _json(String s) => '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // A built-in (keyboard-wedge) scanner can read the setup QR as well.
    return WedgeListener(
      active: !_manual && (ModalRoute.of(context)?.isCurrent ?? true),
      onCode: _onCode,
      child: ListView(children: [
      Text(l.setupPretixHint),
      const SizedBox(height: 12),
      if (!_manual) SizedBox(height: 260, child: widget.scannerBuilder(context, _onCode)),
      if (_busy) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      TextButton(
        onPressed: () => setState(() => _manual = !_manual),
        child: Text(l.setupManualEntry),
      ),
      if (_manual) ...[
        TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: l.setupUrlLabel)),
        TextField(controller: _token, decoration: InputDecoration(labelText: l.setupTokenLabel)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _submitManual, child: Text(l.setupConnect)),
      ],
      const SizedBox(height: 24),
      OutlinedButton(onPressed: _busy ? null : widget.onNext, child: Text(l.setupSkipPretix)),
    ]),
    );
  }
}
