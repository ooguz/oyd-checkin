import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'OYD Check-in'**
  String get appTitle;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionPrint.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get actionPrint;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @zebraTitle.
  ///
  /// In en, this message translates to:
  /// **'Zebra diagnostics'**
  String get zebraTitle;

  /// No description provided for @zebraPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare printer'**
  String get zebraPrepare;

  /// No description provided for @zebraCalibrate.
  ///
  /// In en, this message translates to:
  /// **'Calibrate labels'**
  String get zebraCalibrate;

  /// No description provided for @zebraStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get zebraStatus;

  /// No description provided for @zebraTestPrint.
  ///
  /// In en, this message translates to:
  /// **'Test print'**
  String get zebraTestPrint;

  /// No description provided for @zebraShift.
  ///
  /// In en, this message translates to:
  /// **'Horizontal shift (dots, −100…100)'**
  String get zebraShift;

  /// No description provided for @zebraReady.
  ///
  /// In en, this message translates to:
  /// **'Printer ready'**
  String get zebraReady;

  /// No description provided for @settingsZebraBuild.
  ///
  /// In en, this message translates to:
  /// **'Zebra build'**
  String get settingsZebraBuild;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get actionRemove;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check the internet connection.'**
  String get errorNetwork;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorGeneric(String error);

  /// No description provided for @setupPretixTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect Pretix device'**
  String get setupPretixTitle;

  /// No description provided for @setupPretixHint.
  ///
  /// In en, this message translates to:
  /// **'In the Pretix admin panel, create a device under Organizer → Devices and scan the setup QR code it shows.'**
  String get setupPretixHint;

  /// No description provided for @setupManualEntry.
  ///
  /// In en, this message translates to:
  /// **'Enter code manually'**
  String get setupManualEntry;

  /// No description provided for @setupUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Pretix address (https://…)'**
  String get setupUrlLabel;

  /// No description provided for @setupTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Setup token'**
  String get setupTokenLabel;

  /// No description provided for @setupConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get setupConnect;

  /// No description provided for @setupSkipPretix.
  ///
  /// In en, this message translates to:
  /// **'Continue without Pretix'**
  String get setupSkipPretix;

  /// No description provided for @setupNotSetupCode.
  ///
  /// In en, this message translates to:
  /// **'This is not a Pretix device setup code.'**
  String get setupNotSetupCode;

  /// No description provided for @setupInitRejected.
  ///
  /// In en, this message translates to:
  /// **'Pretix rejected the setup code (HTTP {status}). Codes work only once; create a new device code in the panel.'**
  String setupInitRejected(int status);

  /// No description provided for @setupEventTitle.
  ///
  /// In en, this message translates to:
  /// **'Event and check-in list'**
  String get setupEventTitle;

  /// No description provided for @setupChooseEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get setupChooseEvent;

  /// No description provided for @setupChooseLists.
  ///
  /// In en, this message translates to:
  /// **'Check-in lists (at least one)'**
  String get setupChooseLists;

  /// No description provided for @setupNoEvents.
  ///
  /// In en, this message translates to:
  /// **'This device cannot access any events.'**
  String get setupNoEvents;

  /// No description provided for @setupPrinterTitle.
  ///
  /// In en, this message translates to:
  /// **'Pair the printer'**
  String get setupPrinterTitle;

  /// No description provided for @setupPrinterHint.
  ///
  /// In en, this message translates to:
  /// **'Turn on the B1 printer and pick it from the list.'**
  String get setupPrinterHint;

  /// No description provided for @setupScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get setupScanAgain;

  /// No description provided for @setupConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get setupConnecting;

  /// No description provided for @setupPairedTitle.
  ///
  /// In en, this message translates to:
  /// **'Paired Bluetooth devices'**
  String get setupPairedTitle;

  /// No description provided for @setupPairedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Pair the Zebra printer in Android Bluetooth settings first.'**
  String get setupPairedEmpty;

  /// No description provided for @setupPrinterFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the printer: {error}'**
  String setupPrinterFailed(String error);

  /// No description provided for @setupTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test print'**
  String get setupTestTitle;

  /// No description provided for @setupTestHint.
  ///
  /// In en, this message translates to:
  /// **'All set. Print a test label if you like.'**
  String get setupTestHint;

  /// No description provided for @setupTestPrint.
  ///
  /// In en, this message translates to:
  /// **'Print test label'**
  String get setupTestPrint;

  /// No description provided for @setupTestLabel.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get setupTestLabel;

  /// No description provided for @printerConnected.
  ///
  /// In en, this message translates to:
  /// **'{name} connected'**
  String printerConnected(String name);

  /// No description provided for @printerConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to printer…'**
  String get printerConnecting;

  /// No description provided for @printerDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Printer not connected — reconnecting…'**
  String get printerDisconnected;

  /// No description provided for @printerNone.
  ///
  /// In en, this message translates to:
  /// **'No printer selected'**
  String get printerNone;

  /// No description provided for @changePrinter.
  ///
  /// In en, this message translates to:
  /// **'Change printer'**
  String get changePrinter;

  /// No description provided for @noPretixHint.
  ///
  /// In en, this message translates to:
  /// **'Pretix is not connected. Manual printing is available.'**
  String get noPretixHint;

  /// No description provided for @scannerReadyHint.
  ///
  /// In en, this message translates to:
  /// **'Scanner ready — press the trigger'**
  String get scannerReadyHint;

  /// No description provided for @actionSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get actionSearch;

  /// No description provided for @actionManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get actionManual;

  /// No description provided for @actionReprint.
  ///
  /// In en, this message translates to:
  /// **'Reprint'**
  String get actionReprint;

  /// No description provided for @actionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get actionSettings;

  /// No description provided for @actionReinstall.
  ///
  /// In en, this message translates to:
  /// **'Set up again'**
  String get actionReinstall;

  /// No description provided for @resultPrinted.
  ///
  /// In en, this message translates to:
  /// **'Printed · #{seq}'**
  String resultPrinted(int seq);

  /// No description provided for @resultReprinted.
  ///
  /// In en, this message translates to:
  /// **'Reprinted · #{seq}'**
  String resultReprinted(int seq);

  /// No description provided for @resultAttention.
  ///
  /// In en, this message translates to:
  /// **'Attention: special ticket'**
  String get resultAttention;

  /// No description provided for @resultCheckedInNotPrinted.
  ///
  /// In en, this message translates to:
  /// **'Checked in, printing skipped'**
  String get resultCheckedInNotPrinted;

  /// No description provided for @resultPrintFailed.
  ///
  /// In en, this message translates to:
  /// **'Checked in, label not printed'**
  String get resultPrintFailed;

  /// No description provided for @resultPrintFailedManual.
  ///
  /// In en, this message translates to:
  /// **'Label not printed'**
  String get resultPrintFailedManual;

  /// No description provided for @resultIncomplete.
  ///
  /// In en, this message translates to:
  /// **'This list asks check-in questions, which the app does not support yet.'**
  String get resultIncomplete;

  /// No description provided for @resultNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get resultNetwork;

  /// No description provided for @resultDeviceRevoked.
  ///
  /// In en, this message translates to:
  /// **'Device access was revoked; set it up again.'**
  String get resultDeviceRevoked;

  /// No description provided for @resultSetupCode.
  ///
  /// In en, this message translates to:
  /// **'This is a device setup code, not a ticket.'**
  String get resultSetupCode;

  /// No description provided for @resultPrinterNotReady.
  ///
  /// In en, this message translates to:
  /// **'Printer not connected.'**
  String get resultPrinterNotReady;

  /// No description provided for @reasonAlreadyRedeemed.
  ///
  /// In en, this message translates to:
  /// **'This ticket has already been checked in.'**
  String get reasonAlreadyRedeemed;

  /// No description provided for @reasonInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid or unknown ticket.'**
  String get reasonInvalid;

  /// No description provided for @reasonCanceled.
  ///
  /// In en, this message translates to:
  /// **'This order has been canceled.'**
  String get reasonCanceled;

  /// No description provided for @reasonUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Order is not paid.'**
  String get reasonUnpaid;

  /// No description provided for @reasonRevoked.
  ///
  /// In en, this message translates to:
  /// **'This ticket has been revoked.'**
  String get reasonRevoked;

  /// No description provided for @reasonBlocked.
  ///
  /// In en, this message translates to:
  /// **'This ticket is blocked.'**
  String get reasonBlocked;

  /// No description provided for @reasonAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'Multiple matching tickets; narrow the check-in lists.'**
  String get reasonAmbiguous;

  /// No description provided for @reasonRules.
  ///
  /// In en, this message translates to:
  /// **'Check-in rules blocked this ticket.'**
  String get reasonRules;

  /// No description provided for @reasonIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Order or attendee data is incomplete.'**
  String get reasonIncomplete;

  /// No description provided for @reasonProduct.
  ///
  /// In en, this message translates to:
  /// **'Product rules prevent check-in.'**
  String get reasonProduct;

  /// No description provided for @reasonUnapproved.
  ///
  /// In en, this message translates to:
  /// **'Order is not approved yet.'**
  String get reasonUnapproved;

  /// No description provided for @reasonInvalidTime.
  ///
  /// In en, this message translates to:
  /// **'Check-in is not allowed at this time.'**
  String get reasonInvalidTime;

  /// No description provided for @reasonUnknown.
  ///
  /// In en, this message translates to:
  /// **'Pretix error ({reason}).'**
  String reasonUnknown(String reason);

  /// No description provided for @verifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm label'**
  String get verifyTitle;

  /// No description provided for @verifyEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get verifyEdit;

  /// No description provided for @alreadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Already checked in'**
  String get alreadyTitle;

  /// No description provided for @alreadyBody.
  ///
  /// In en, this message translates to:
  /// **'{name} already checked in ({time}). Print a label anyway?'**
  String alreadyBody(String name, String time);

  /// No description provided for @alreadyBodyNoTime.
  ///
  /// In en, this message translates to:
  /// **'{name} already checked in. Print a label anyway?'**
  String alreadyBodyNoTime(String name);

  /// No description provided for @printAnyway.
  ///
  /// In en, this message translates to:
  /// **'Print anyway'**
  String get printAnyway;

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Find attendee'**
  String get searchTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Name, order code or e-mail'**
  String get searchHint;

  /// No description provided for @searchMinChars.
  ///
  /// In en, this message translates to:
  /// **'Type at least 3 characters.'**
  String get searchMinChars;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results.'**
  String get searchNoResults;

  /// No description provided for @searchForbidden.
  ///
  /// In en, this message translates to:
  /// **'This device may not search (Pretix security profile).'**
  String get searchForbidden;

  /// No description provided for @checkedIn.
  ///
  /// In en, this message translates to:
  /// **'Checked in'**
  String get checkedIn;

  /// No description provided for @notCheckedIn.
  ///
  /// In en, this message translates to:
  /// **'Not checked in'**
  String get notCheckedIn;

  /// No description provided for @manualTitle.
  ///
  /// In en, this message translates to:
  /// **'Manual print'**
  String get manualTitle;

  /// No description provided for @manualHint.
  ///
  /// In en, this message translates to:
  /// **'Text to print'**
  String get manualHint;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsPretixDevice.
  ///
  /// In en, this message translates to:
  /// **'Pretix device'**
  String get settingsPretixDevice;

  /// No description provided for @settingsNoPretix.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get settingsNoPretix;

  /// No description provided for @settingsConnectPretix.
  ///
  /// In en, this message translates to:
  /// **'Connect Pretix device'**
  String get settingsConnectPretix;

  /// No description provided for @settingsEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get settingsEvent;

  /// No description provided for @settingsChangeEvent.
  ///
  /// In en, this message translates to:
  /// **'Change event/lists'**
  String get settingsChangeEvent;

  /// No description provided for @settingsPrinter.
  ///
  /// In en, this message translates to:
  /// **'Printer'**
  String get settingsPrinter;

  /// No description provided for @settingsDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Printer diagnostics'**
  String get settingsDiagnostics;

  /// No description provided for @settingsScanSource.
  ///
  /// In en, this message translates to:
  /// **'Scan source'**
  String get settingsScanSource;

  /// No description provided for @scanSourceCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get scanSourceCamera;

  /// No description provided for @scanSourceHardware.
  ///
  /// In en, this message translates to:
  /// **'Built-in scanner'**
  String get scanSourceHardware;

  /// No description provided for @settingsBadge.
  ///
  /// In en, this message translates to:
  /// **'Badge template'**
  String get settingsBadge;

  /// No description provided for @settingsBadgeHelp.
  ///
  /// In en, this message translates to:
  /// **'Fields: {fields}. Type \\n for a line break.'**
  String settingsBadgeHelp(String fields);

  /// No description provided for @settingsFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get settingsFontSize;

  /// No description provided for @settingsBold.
  ///
  /// In en, this message translates to:
  /// **'Bold text'**
  String get settingsBold;

  /// No description provided for @settingsWidth.
  ///
  /// In en, this message translates to:
  /// **'Label width (px)'**
  String get settingsWidth;

  /// No description provided for @settingsHeight.
  ///
  /// In en, this message translates to:
  /// **'Label height (px)'**
  String get settingsHeight;

  /// No description provided for @settingsDensity.
  ///
  /// In en, this message translates to:
  /// **'Density (1–5)'**
  String get settingsDensity;

  /// No description provided for @settingsLabelType.
  ///
  /// In en, this message translates to:
  /// **'Label type (1–3)'**
  String get settingsLabelType;

  /// No description provided for @settingsCopies.
  ///
  /// In en, this message translates to:
  /// **'Copies'**
  String get settingsCopies;

  /// No description provided for @settingsVerify.
  ///
  /// In en, this message translates to:
  /// **'Confirm before printing'**
  String get settingsVerify;

  /// No description provided for @settingsLogging.
  ///
  /// In en, this message translates to:
  /// **'Keep print log'**
  String get settingsLogging;

  /// No description provided for @settingsLogShare.
  ///
  /// In en, this message translates to:
  /// **'Share log'**
  String get settingsLogShare;

  /// No description provided for @settingsLogClear.
  ///
  /// In en, this message translates to:
  /// **'Clear log'**
  String get settingsLogClear;

  /// No description provided for @settingsLogClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all print records?'**
  String get settingsLogClearConfirm;

  /// No description provided for @settingsRemoveDevice.
  ///
  /// In en, this message translates to:
  /// **'Remove device'**
  String get settingsRemoveDevice;

  /// No description provided for @settingsRemoveDeviceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this phone\'s Pretix connection? A new setup code is needed to use it again.'**
  String get settingsRemoveDeviceConfirm;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
