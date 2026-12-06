import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oyd_checkin/app/app_services.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
import 'package:oyd_checkin/printer/printer_driver.dart';
import 'package:oyd_checkin/storage/print_log.dart';
import 'package:oyd_checkin/storage/secure_store.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../printer/fake_transport.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('remove device clears credentials even if revoke fails', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final store = await SettingsStore.open();
    await store.save(store.value.copyWith(eventSlug: 'oyd2026', eventName: 'OYD', listIds: [44]));
    final creds = CredentialStore();
    const c = DeviceCredentials(
        baseUrl: 'https://k', organizer: 'oyd', apiToken: 't', deviceId: 1, deviceName: 'Kapı');
    await creds.write(c);
    final calls = <String>[];
    final s = AppServices.forTest(
      settingsStore: store,
      credentials: creds,
      log: PrintLog(Directory.systemTemp),
      printer: PrinterConnectionManager(connector: (_) async => B1Driver(FakeB1())),
      client: MockClient((r) async {
        calls.add(r.url.path);
        throw http.ClientException('offline');
      }),
      creds: c,
    );
    expect(s.checkin.hasPretix, isTrue);
    await s.removeDevice();
    expect(calls, ['/api/v1/device/revoke']);
    expect(await creds.read(), isNull);
    expect(s.hasPretix, isFalse);
    expect(s.checkin.hasPretix, isFalse);
    expect(store.value.eventSlug, isNull);
    expect(store.value.listIds, isEmpty);
  });
}
