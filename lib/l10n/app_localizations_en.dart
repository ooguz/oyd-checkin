// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'OYD Check-in';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDone => 'Done';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionClose => 'Close';

  @override
  String get actionPrint => 'Print';

  @override
  String get actionSave => 'Save';

  @override
  String get zebraTitle => 'Zebra diagnostics';

  @override
  String get zebraPrepare => 'Prepare printer';

  @override
  String get zebraCalibrate => 'Calibrate labels';

  @override
  String get zebraStatus => 'Status';

  @override
  String get zebraTestPrint => 'Test print';

  @override
  String get zebraShift => 'Horizontal shift (dots, −100…100)';

  @override
  String get zebraReady => 'Printer ready';

  @override
  String get settingsZebraBuild => 'Zebra build';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionRemove => 'Remove';

  @override
  String get errorNetwork =>
      'Could not reach the server. Check the internet connection.';

  @override
  String errorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String get setupPretixTitle => 'Connect Pretix device';

  @override
  String get setupPretixHint =>
      'In the Pretix admin panel, create a device under Organizer → Devices and scan the setup QR code it shows.';

  @override
  String get setupManualEntry => 'Enter code manually';

  @override
  String get setupUrlLabel => 'Pretix address (https://…)';

  @override
  String get setupTokenLabel => 'Setup token';

  @override
  String get setupConnect => 'Connect';

  @override
  String get setupSkipPretix => 'Continue without Pretix';

  @override
  String get setupNotSetupCode => 'This is not a Pretix device setup code.';

  @override
  String setupInitRejected(int status) {
    return 'Pretix rejected the setup code (HTTP $status). Codes work only once; create a new device code in the panel.';
  }

  @override
  String get setupEventTitle => 'Event and check-in list';

  @override
  String get setupChooseEvent => 'Event';

  @override
  String get setupChooseLists => 'Check-in lists (at least one)';

  @override
  String get setupNoEvents => 'This device cannot access any events.';

  @override
  String get setupPrinterTitle => 'Pair the printer';

  @override
  String get setupPrinterHint =>
      'Turn on the B1 printer and pick it from the list.';

  @override
  String get setupScanAgain => 'Scan again';

  @override
  String get setupConnecting => 'Connecting…';

  @override
  String get setupPairedTitle => 'Paired Bluetooth devices';

  @override
  String get setupPairedEmpty =>
      'Pair the Zebra printer in Android Bluetooth settings first.';

  @override
  String setupPrinterFailed(String error) {
    return 'Could not connect to the printer: $error';
  }

  @override
  String get setupTestTitle => 'Test print';

  @override
  String get setupTestHint => 'All set. Print a test label if you like.';

  @override
  String get setupTestPrint => 'Print test label';

  @override
  String get setupTestLabel => 'Test';

  @override
  String printerConnected(String name) {
    return '$name connected';
  }

  @override
  String get printerConnecting => 'Connecting to printer…';

  @override
  String get printerDisconnected => 'Printer not connected — reconnecting…';

  @override
  String get printerNone => 'No printer selected';

  @override
  String get changePrinter => 'Change printer';

  @override
  String get noPretixHint =>
      'Pretix is not connected. Manual printing is available.';

  @override
  String get scannerReadyHint => 'Scanner ready — press the trigger';

  @override
  String get actionSearch => 'Search';

  @override
  String get actionManual => 'Manual';

  @override
  String get actionReprint => 'Reprint';

  @override
  String get actionSettings => 'Settings';

  @override
  String get actionReinstall => 'Set up again';

  @override
  String resultPrinted(int seq) {
    return 'Printed · #$seq';
  }

  @override
  String resultReprinted(int seq) {
    return 'Reprinted · #$seq';
  }

  @override
  String get resultAttention => 'Attention: special ticket';

  @override
  String get resultCheckedInNotPrinted => 'Checked in, printing skipped';

  @override
  String get resultPrintFailed => 'Checked in, label not printed';

  @override
  String get resultPrintFailedManual => 'Label not printed';

  @override
  String get resultIncomplete =>
      'This list asks check-in questions, which the app does not support yet.';

  @override
  String get resultNetwork => 'No connection';

  @override
  String get resultDeviceRevoked =>
      'Device access was revoked; set it up again.';

  @override
  String get resultSetupCode => 'This is a device setup code, not a ticket.';

  @override
  String get resultPrinterNotReady => 'Printer not connected.';

  @override
  String get reasonAlreadyRedeemed =>
      'This ticket has already been checked in.';

  @override
  String get reasonInvalid => 'Invalid or unknown ticket.';

  @override
  String get reasonCanceled => 'This order has been canceled.';

  @override
  String get reasonUnpaid => 'Order is not paid.';

  @override
  String get reasonRevoked => 'This ticket has been revoked.';

  @override
  String get reasonBlocked => 'This ticket is blocked.';

  @override
  String get reasonAmbiguous =>
      'Multiple matching tickets; narrow the check-in lists.';

  @override
  String get reasonRules => 'Check-in rules blocked this ticket.';

  @override
  String get reasonIncomplete => 'Order or attendee data is incomplete.';

  @override
  String get reasonProduct => 'Product rules prevent check-in.';

  @override
  String get reasonUnapproved => 'Order is not approved yet.';

  @override
  String get reasonInvalidTime => 'Check-in is not allowed at this time.';

  @override
  String reasonUnknown(String reason) {
    return 'Pretix error ($reason).';
  }

  @override
  String get verifyTitle => 'Confirm label';

  @override
  String get verifyEdit => 'Edit';

  @override
  String get alreadyTitle => 'Already checked in';

  @override
  String alreadyBody(String name, String time) {
    return '$name already checked in ($time). Print a label anyway?';
  }

  @override
  String alreadyBodyNoTime(String name) {
    return '$name already checked in. Print a label anyway?';
  }

  @override
  String get printAnyway => 'Print anyway';

  @override
  String get searchTitle => 'Find attendee';

  @override
  String get searchHint => 'Name, order code or e-mail';

  @override
  String get searchMinChars => 'Type at least 3 characters.';

  @override
  String get searchNoResults => 'No results.';

  @override
  String get searchForbidden =>
      'This device may not search (Pretix security profile).';

  @override
  String get checkedIn => 'Checked in';

  @override
  String get notCheckedIn => 'Not checked in';

  @override
  String get manualTitle => 'Manual print';

  @override
  String get manualHint => 'Text to print';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsPretixDevice => 'Pretix device';

  @override
  String get settingsNoPretix => 'Not connected';

  @override
  String get settingsConnectPretix => 'Connect Pretix device';

  @override
  String get settingsEvent => 'Event';

  @override
  String get settingsChangeEvent => 'Change event/lists';

  @override
  String get settingsPrinter => 'Printer';

  @override
  String get settingsDiagnostics => 'Printer diagnostics';

  @override
  String get settingsScanSource => 'Scan source';

  @override
  String get scanSourceCamera => 'Camera';

  @override
  String get scanSourceHardware => 'Built-in scanner';

  @override
  String get settingsBadge => 'Badge template';

  @override
  String settingsBadgeHelp(String fields) {
    return 'Fields: $fields. Type \\n for a line break.';
  }

  @override
  String get settingsFontSize => 'Font size';

  @override
  String get settingsBold => 'Bold text';

  @override
  String get settingsWidth => 'Label width (px)';

  @override
  String get settingsHeight => 'Label height (px)';

  @override
  String get settingsDensity => 'Density (1–5)';

  @override
  String get settingsLabelType => 'Label type (1–3)';

  @override
  String get settingsCopies => 'Copies';

  @override
  String get settingsVerify => 'Confirm before printing';

  @override
  String get settingsLogging => 'Keep print log';

  @override
  String get settingsLogShare => 'Share log';

  @override
  String get settingsLogClear => 'Clear log';

  @override
  String get settingsLogClearConfirm => 'Delete all print records?';

  @override
  String get settingsRemoveDevice => 'Remove device';

  @override
  String get settingsRemoveDeviceConfirm =>
      'Remove this phone\'s Pretix connection? A new setup code is needed to use it again.';
}
