import '../pretix/models.dart';

/// Outcome shown in the result banner on the scan screen.
sealed class CheckinResult {
  const CheckinResult();
}

/// Label printed. Green; amber when [requireAttention].
class Printed extends CheckinResult {
  const Printed(this.label, this.attendee,
      {this.requireAttention = false, this.reprint = false, required this.seq});
  final String label;
  final Attendee? attendee;
  final bool requireAttention;
  final bool reprint;
  final int seq;
}

/// Checked in; waiting for the operator to confirm (or edit) the label text.
class NeedsVerification extends CheckinResult {
  const NeedsVerification(this.label, this.attendee);
  final String label;
  final Attendee attendee;
}

/// Ticket was already used; ask whether to print anyway.
class AlreadyRedeemed extends CheckinResult {
  const AlreadyRedeemed(this.attendee);
  final Attendee attendee;
}

/// Checked in, printing skipped by the operator.
class CheckedInNotPrinted extends CheckinResult {
  const CheckedInNotPrinted(this.attendee);
  final Attendee attendee;
}

/// Printing failed. When [checkedIn] the Pretix check-in is already recorded.
class PrintFailed extends CheckinResult {
  const PrintFailed(this.label, this.error, {required this.checkedIn});
  final String label;
  final String error;
  final bool checkedIn;
}

/// Pretix refused the ticket ([reason] as in the API, or `http_<status>`).
class Rejected extends CheckinResult {
  const Rejected(this.reason, this.explanation);
  final String reason;
  final String? explanation;
}

class Incomplete extends CheckinResult {
  const Incomplete();
}

class NetworkError extends CheckinResult {
  const NetworkError();
}

class DeviceRevoked extends CheckinResult {
  const DeviceRevoked();
}

class SetupCodeScanned extends CheckinResult {
  const SetupCodeScanned();
}

class PrinterNotReady extends CheckinResult {
  const PrinterNotReady();
}

class CheckinViewState {
  const CheckinViewState({this.busy = false, this.result, this.lastLabel});
  final bool busy;
  final CheckinResult? result;
  final String? lastLabel;
}
