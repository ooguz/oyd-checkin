import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../label/badge_template.dart';
import '../pretix/gateway.dart';
import '../pretix/models.dart';
import '../pretix/secret.dart';
import '../printer/b1_printer.dart';
import '../printer/printer_connection.dart';
import '../storage/print_log.dart';
import '../storage/settings.dart';
import 'checkin_state.dart';

/// Same secret within this window after its result is ignored.
const duplicateWindow = Duration(seconds: 3);

/// Context of the last label, for "print anyway", verification and reprint.
class _Job {
  const _Job({this.attendee, required this.source, this.lookup, this.requireAttention = false});
  final Attendee? attendee;
  final String source; // pretix | manual
  final String? lookup; // scan | search
  final bool requireAttention;
}

class _Pending {
  const _Pending(this.secret, this.nonce, this.lookup);
  final String secret;
  final String nonce;
  final String lookup;
}

String _newUuid() => const Uuid().v4();

/// Scan → redeem → print → log, independent of the UI (spec §7.2–§7.6).
class CheckinController extends ChangeNotifier {
  CheckinController({
    PretixGateway? gateway,
    required this.printer,
    required this.log,
    required this.settings,
    this.deviceName,
    DateTime Function()? now,
    String Function()? newNonce,
  })  : _gw = gateway,
        _now = now ?? DateTime.now,
        _newNonce = newNonce ?? _newUuid;

  PretixGateway? _gw;
  final LabelPrinter printer;
  final PrintLog log;
  final AppSettings Function() settings;
  String? deviceName;
  final DateTime Function() _now;
  final String Function() _newNonce;

  CheckinViewState _state = const CheckinViewState();
  CheckinViewState get state => _state;

  bool get hasPretix => _gw != null;

  String? _lastSecret;
  DateTime? _lastResultAt;
  _Pending? _pending;
  _Job? _job; // context for NeedsVerification / AlreadyRedeemed
  _Job? _lastJob; // context of lastLabel

  /// Swap the gateway after setup or device removal.
  void setGateway(PretixGateway? g, {String? deviceName}) {
    _gw = g;
    this.deviceName = deviceName;
    notifyListeners();
  }

  void _set({bool? busy, CheckinResult? result, String? lastLabel}) {
    _state = CheckinViewState(
      busy: busy ?? _state.busy,
      result: result ?? _state.result,
      lastLabel: lastLabel ?? _state.lastLabel,
    );
    if (result != null) _lastResultAt = _now();
    notifyListeners();
  }

  bool get _printerReady => printer.state.value == PrinterState.connected;

  /// A dialog is waiting for the operator; new scans must not replace it.
  bool get _decisionPending =>
      _state.result is NeedsVerification || _state.result is AlreadyRedeemed;

  Future<void> onScan(String raw) async {
    if (_state.busy || _decisionPending) return;
    if (parseSetupHandshake(raw) != null) {
      _set(result: const SetupCodeScanned());
      return;
    }
    final secret = normalizeSecret(raw);
    if (secret.isEmpty || _gw == null) return;
    final last = _lastResultAt;
    if (secret == _lastSecret && last != null && _now().difference(last) < duplicateWindow) return;
    if (!_printerReady) {
      _set(result: const PrinterNotReady());
      return;
    }
    _lastSecret = secret;
    await _redeem(_Pending(secret, _newNonce(), 'scan'));
  }

  Future<void> redeemFromSearch(Attendee a) async {
    if (_state.busy || _decisionPending || _gw == null) return;
    if (!_printerReady) {
      _set(result: const PrinterNotReady());
      return;
    }
    _lastSecret = a.secret;
    await _redeem(_Pending(a.secret, _newNonce(), 'search'));
  }

  Future<void> retry() async {
    final p = _pending;
    if (_state.busy || p == null || _state.result is! NetworkError) return;
    await _redeem(p);
  }

  Future<void> _redeem(_Pending p) async {
    final g = _gw!;
    _set(busy: true);
    CheckinResult result;
    try {
      final s = settings();
      final outcome = await g.redeem(secret: p.secret, lists: s.listIds, nonce: p.nonce);
      _pending = null;
      switch (outcome) {
        case RedeemOk(:final attendee, :final requireAttention):
          final job = _Job(
              attendee: attendee, source: 'pretix', lookup: p.lookup, requireAttention: requireAttention);
          final label = buildBadgeText(attendee, s.badgeTemplate);
          if (s.verifyBeforePrint) {
            _job = job;
            result = NeedsVerification(label, attendee);
          } else {
            result = await _print(label, job, checkedIn: true);
          }
        case RedeemAlreadyRedeemed(:final attendee):
          if (attendee == null) {
            result = const Rejected('already_redeemed', null);
          } else {
            _job = _Job(attendee: attendee, source: 'pretix', lookup: p.lookup);
            result = AlreadyRedeemed(attendee);
          }
        case RedeemRejected(:final reason, :final explanation):
          result = Rejected(reason, explanation);
        case RedeemIncomplete():
          result = const Incomplete();
      }
    } on PretixNetworkException {
      _pending = p;
      result = const NetworkError();
    } on PretixAuthException {
      result = const DeviceRevoked();
    } on PretixHttpException catch (e) {
      result = Rejected('http_${e.status}', null);
    } on Object catch (e) {
      // Never leave the screen stuck in "busy" on an unexpected error.
      debugPrint('redeem failed unexpectedly: $e');
      result = Rejected('error', e.toString());
    }
    _set(busy: false, result: result);
  }

  /// Prints and logs; never throws.
  Future<CheckinResult> _print(String label, _Job job,
      {required bool checkedIn, bool reprint = false}) async {
    final s = settings();
    _lastJob = job;
    _state = CheckinViewState(busy: _state.busy, result: _state.result, lastLabel: label);
    try {
      await printer.printText(label, s);
    } on PrinterException catch (e) {
      return PrintFailed(label, e.message, checkedIn: checkedIn);
    } on Object catch (e) {
      return PrintFailed(label, e.toString(), checkedIn: checkedIn);
    }
    final a = job.attendee;
    final pretix = job.source == 'pretix';
    var seq = 0;
    try {
      seq = await log.nextSeq();
      await log.append(
        PrintLogEntry(
          name: label,
          seq: seq,
          source: job.source,
          eventSlug: pretix ? s.eventSlug : null,
          orderCode: pretix ? a?.orderCode : null,
          positionId: pretix ? a?.positionId : null,
          copies: s.copies,
          reprint: reprint,
          lookup: job.lookup,
          deviceName: pretix ? deviceName : null,
          printerName: printer.printerName,
        ),
        enabled: s.loggingEnabled,
      );
    } on Object catch (e) {
      debugPrint('print log write failed: $e');
    }
    return Printed(label, a, requireAttention: job.requireAttention, reprint: reprint, seq: seq);
  }

  Future<void> _printNow(String label, _Job job, {required bool checkedIn, bool reprint = false}) async {
    _set(busy: true);
    final r = await _print(label, job, checkedIn: checkedIn, reprint: reprint);
    _set(busy: false, result: r);
  }

  Future<void> confirmVerified(String text) async {
    final job = _job;
    if (_state.busy || job == null || _state.result is! NeedsVerification) return;
    final label = text.trim().isEmpty ? (_state.result as NeedsVerification).label : text.trim();
    _job = null;
    await _printNow(label, job, checkedIn: true);
  }

  void cancelVerification() {
    final r = _state.result;
    if (r is! NeedsVerification) return;
    // "Tekrar bas" on the resulting banner must print *this* attendee.
    final job = _job;
    if (job != null) _lastJob = job;
    _job = null;
    _set(result: CheckedInNotPrinted(r.attendee), lastLabel: r.label);
  }

  Future<void> confirmPrintAlreadyRedeemed() async {
    final job = _job;
    final r = _state.result;
    if (_state.busy || job == null || r is! AlreadyRedeemed) return;
    _job = null;
    await _printNow(buildBadgeText(r.attendee, settings().badgeTemplate), job,
        checkedIn: true, reprint: true);
  }

  /// Dismiss the "already redeemed" question without printing.
  void declinePrintAlreadyRedeemed() {
    if (_state.result is! AlreadyRedeemed) return;
    _job = null;
    _set(result: Rejected('already_redeemed', null));
  }

  Future<void> reprintLast() async {
    final label = _state.lastLabel;
    final job = _lastJob;
    if (_state.busy || label == null || job == null) return;
    await _printNow(label, job, checkedIn: job.source == 'pretix', reprint: true);
  }

  Future<void> printManual(String text) async {
    final t = text.trim();
    if (_state.busy || t.isEmpty) return;
    await _printNow(t, const _Job(source: 'manual'), checkedIn: false);
  }

  Future<List<Attendee>> search(String q) async {
    final g = _gw;
    if (g == null) return const [];
    return g.search(query: q, lists: settings().listIds);
  }
}
