import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../pretix/gateway.dart';
import '../pretix/models.dart';
import '../pretix/online_gateway.dart';
import '../printer/b1_printer.dart';
import '../printer/ble_transport.dart';
import '../printer/classic_bt.dart';
import '../build_flags.dart';
import '../printer/printer_connection.dart';
import '../printer/printer_driver.dart';
import '../printer/printer_ref.dart';
import '../printer/zebra/zebra_driver.dart';
import '../storage/print_log.dart';
import '../storage/secure_store.dart';
import '../storage/settings.dart';
import '../ui/setup/setup_flow.dart';
import 'checkin_controller.dart';

/// Wires storage, printer, Pretix and the check-in controller together.
class AppServices implements SetupServices {
  AppServices._({
    required this.settingsStore,
    required this.credentials,
    required this.log,
    required this.printer,
    required this.client,
    required this.creds,
    ClassicBt? classicBt,
  }) : classicBt = classicBt ?? ClassicBt() {
    checkin = CheckinController(
      printer: printer,
      log: log,
      settings: () => settingsStore.value,
    );
    reloadGateway();
  }

  @visibleForTesting
  factory AppServices.forTest({
    required SettingsStore settingsStore,
    required CredentialStore credentials,
    required PrintLog log,
    required PrinterConnectionManager printer,
    required http.Client client,
    DeviceCredentials? creds,
    ClassicBt? classicBt,
  }) =>
      AppServices._(
          settingsStore: settingsStore,
          credentials: credentials,
          log: log,
          printer: printer,
          client: client,
          creds: creds,
          classicBt: classicBt);

  final SettingsStore settingsStore;
  final CredentialStore credentials;
  final PrintLog log;
  final PrinterConnectionManager printer;
  final http.Client client;
  final BleScanner scanner = BleScanner();

  /// Classic Bluetooth bridge (Zebra build, Android); one per app.
  final ClassicBt classicBt;
  DeviceCredentials? creds;
  late final CheckinController checkin;

  AppSettings get settings => settingsStore.value;
  String get locale => PlatformDispatcher.instance.locale.languageCode;

  static Future<AppServices> create() async {
    final settings = await SettingsStore.open();
    final credentials = CredentialStore();
    final dir = await getApplicationSupportDirectory();
    final bt = ClassicBt();
    final s = AppServices._(
      settingsStore: settings,
      credentials: credentials,
      log: PrintLog(dir),
      printer: PrinterConnectionManager(connector: (ref) => _connect(ref, bt)),
      client: http.Client(),
      creds: await credentials.read(),
      classicBt: bt,
    );
    final ref = settings.value.printerRef(zebraEnabled: zebraEnabled);
    if (ref != null) s.printer.use(ref);
    return s;
  }

  static Future<PrinterDriver> _connect(PrinterRef ref, ClassicBt bt) async => switch (ref.kind) {
        PrinterKind.b1 => B1Driver(await BleNiimbotTransport.connect(ref.id)),
        PrinterKind.zebra => ZebraDriver(await bt.connect(ref.id)),
      };

  @override
  bool get hasPretix => creds != null;

  /// Rebuilds the gateway after credentials or event changed.
  void reloadGateway() {
    final c = creds;
    final ev = settings.eventSlug;
    final PretixGateway? g = c != null && ev != null
        ? OnlinePretixGateway(client: client, creds: c, eventSlug: ev, locale: locale)
        : null;
    checkin.setGateway(g, deviceName: c?.deviceName);
  }

  OnlinePretixGateway _orgGateway() =>
      OnlinePretixGateway(client: client, creds: creds!, eventSlug: '', locale: locale);

  Future<DeviceIdentity> _identity() async {
    final info = DeviceInfoPlugin();
    final pkg = await PackageInfo.fromPlatform();
    if (Platform.isAndroid) {
      final a = await info.androidInfo;
      return DeviceIdentity(
          hardwareBrand: a.manufacturer,
          hardwareModel: a.model,
          osName: 'Android',
          osVersion: a.version.release,
          softwareVersion: pkg.version);
    }
    final i = await info.iosInfo;
    return DeviceIdentity(
        hardwareBrand: 'Apple',
        hardwareModel: i.utsname.machine,
        osName: i.systemName,
        osVersion: i.systemVersion,
        softwareVersion: pkg.version);
  }

  @override
  Future<DeviceCredentials> initializeDevice(SetupHandshake h) async {
    final c = await PretixDeviceSetup(client).initialize(h, await _identity());
    await credentials.write(c);
    creds = c;
    reloadGateway();
    return c;
  }

  /// Forgets the device locally without contacting Pretix (it was revoked).
  Future<void> forgetDevice() async {
    await credentials.clear();
    creds = null;
    reloadGateway();
  }

  /// Revokes the device in Pretix (best effort) and forgets it locally.
  Future<void> removeDevice() async {
    final c = creds;
    if (c != null) {
      try {
        await PretixDeviceSetup(client).revoke(c);
      } on Exception {
        // Local removal must succeed even when Pretix is unreachable.
      }
    }
    await credentials.clear();
    creds = null;
    await settingsStore.save(settings.copyWith(eventSlug: null, eventName: null, listIds: const []));
    reloadGateway();
  }

  @override
  Future<List<PretixEvent>> events() => _orgGateway().events();

  @override
  Future<List<CheckinList>> checkinLists(String eventSlug) => _orgGateway().checkinLists(eventSlug);

  @override
  Future<void> saveEvent(PretixEvent e, List<int> listIds) async {
    await settingsStore.save(settings.copyWith(eventSlug: e.slug, eventName: e.name, listIds: listIds));
    reloadGateway();
  }

  @override
  Stream<List<DiscoveredPrinter>> scanPrinters() => scanner.scan();

  @override
  Future<void> stopScan() => scanner.stop();

  @override
  Future<List<PairedDevice>> pairedPrinters() async =>
      zebraEnabled && Platform.isAndroid ? classicBt.bondedDevices() : const <PairedDevice>[];

  @override
  Future<void> usePrinter(PrinterRef p) async {
    await printer.use(p);
    if (printer.state.value != PrinterState.connected) {
      final err = printer.lastError;
      await printer.forget();
      if (err is PrinterFault) throw err;
      throw PrinterDisconnected('Could not connect to ${p.name}');
    }
    await settingsStore.save(settings.copyWith(printerId: p.id, printerName: p.name, printerKind: p.kind));
  }

  @override
  Future<void> prepareZebra(PrinterRef p) async {
    await printer.forget(); // the printer accepts one link
    final d = ZebraDriver(await classicBt.connect(p.id), checkLanguage: false);
    try {
      await d.prepare();
    } finally {
      await d.close();
    }
  }

  @override
  Future<void> testPrint(String text) => printer.printText(text, settings);
}
