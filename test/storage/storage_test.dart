import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/printer_ref.dart';
import 'package:oyd_checkin/storage/print_log.dart';
import 'package:oyd_checkin/storage/secure_store.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('settings', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('defaults match spec', () async {
      final s = (await SettingsStore.open()).value;
      expect(s.badgeTemplate, '{attendee_name}');
      expect(s.fontSize, 36);
      expect(s.labelWidth, 384);
      expect(s.labelHeight, 240);
      expect(s.density, 3);
      expect(s.labelType, 1);
      expect(s.copies, 1);
      expect(s.verifyBeforePrint, isFalse);
      expect(s.loggingEnabled, isTrue);
      expect(s.listIds, isEmpty);
      expect(s.printerId, isNull);
    });

    test('settings round-trip', () async {
      final store = await SettingsStore.open();
      await store.save(store.value.copyWith(
        eventSlug: 'oyd2026',
        eventName: 'OYD 2026',
        listIds: [44, 45],
        badgeTemplate: '{attendee_name}\\n{company}',
        bold: true,
        copies: 2,
        verifyBeforePrint: true,
        printerId: 'AA:BB',
        printerName: 'B1-A3F2',
      ));
      final again = (await SettingsStore.open()).value;
      expect(again.eventSlug, 'oyd2026');
      expect(again.listIds, [44, 45]);
      expect(again.bold, isTrue);
      expect(again.copies, 2);
      expect(again.printerName, 'B1-A3F2');
      expect(again.labelSpec.bold, isTrue);
      expect(again.labelSpec.width, 384);
    });

    test('out-of-range values are clamped on load', () async {
      SharedPreferences.setMockInitialValues({
        'settings_v1': jsonEncode({'density': 9, 'labelWidth': 390, 'copies': 0, 'labelType': 7, 'fontSize': 2}),
      });
      final s = (await SettingsStore.open()).value;
      expect(s.density, 5);
      expect(s.labelWidth, 384);
      expect(s.copies, 1);
      expect(s.labelType, 3);
      expect(s.fontSize, 8);
    });

    test('settings scanSource round-trip and unknown falls back to camera', () async {
      final store = await SettingsStore.open();
      expect(store.value.scanSource, ScanSource.camera);
      await store.save(store.value.copyWith(scanSource: ScanSource.hardware));
      expect((await SettingsStore.open()).value.scanSource, ScanSource.hardware);
      SharedPreferences.setMockInitialValues({'settings_v1': jsonEncode({'scanSource': 'laser'})});
      expect((await SettingsStore.open()).value.scanSource, ScanSource.camera);
    });

    test('old settings json without printerKind reads as b1', () {
      final s = AppSettings.fromJson({'printerId': 'AA', 'printerName': 'B1'});
      expect(s.printerKind, PrinterKind.b1);
      expect(s.zebraShiftDots, 0);
    });

    test('printerKind and zebraShiftDots round-trip', () {
      final s = const AppSettings().copyWith(printerKind: PrinterKind.zebra, zebraShiftDots: -12);
      final back = AppSettings.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.printerKind, PrinterKind.zebra);
      expect(back.zebraShiftDots, -12);
    });

    test('zebraShiftDots clamps to ±100', () {
      expect(AppSettings.fromJson({'zebraShiftDots': 500}).zebraShiftDots, 100);
      expect(AppSettings.fromJson({'zebraShiftDots': -500}).zebraShiftDots, -100);
      expect(AppSettings.fromJson({'printerKind': 'laser'}).printerKind, PrinterKind.b1);
    });

    test('printerRef hides zebra when flag off', () {
      final z = const AppSettings(printerId: 'AA', printerName: 'QLN').copyWith(printerKind: PrinterKind.zebra);
      expect(z.printerRef(zebraEnabled: false), isNull);
      expect(z.printerRef(zebraEnabled: true),
          const PrinterRef(kind: PrinterKind.zebra, id: 'AA', name: 'QLN'));
      const b = AppSettings(printerId: 'BB', printerName: 'B1');
      const ref = PrinterRef(kind: PrinterKind.b1, id: 'BB', name: 'B1');
      expect(b.printerRef(zebraEnabled: false), ref);
      expect(b.printerRef(zebraEnabled: true), ref);
      expect(const AppSettings().printerRef(zebraEnabled: true), isNull);
    });

    test('corrupt json falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'settings_v1': '{nope'});
      expect((await SettingsStore.open()).value.density, 3);
    });
  });

  group('credentials', () {
    test('write, read and clear', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = CredentialStore();
      expect(await store.read(), isNull);
      await store.write(const DeviceCredentials(
          baseUrl: 'https://k', organizer: 'oyd', apiToken: 't', deviceId: 1, deviceName: 'Kapı'));
      expect((await store.read())!.apiToken, 't');
      await store.clear();
      expect(await store.read(), isNull);
    });
  });

  group('print log', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('oydlog'));
    tearDown(() => dir.deleteSync(recursive: true));

    PrintLogEntry entry(int seq) => PrintLogEntry(
          name: 'Ada Lovelace',
          seq: seq,
          source: 'pretix',
          eventSlug: 'oyd2026',
          orderCode: 'ABC12',
          positionId: 23442,
          copies: 1,
          reprint: false,
          lookup: 'scan',
          deviceName: 'Kapı 1',
          printerName: 'B1-A3F2',
        );

    test('log line matches desktop schema', () async {
      final log = PrintLog(dir);
      await log.append(entry(1), enabled: true, now: DateTime.utc(2026, 4, 18, 14, 30));
      final line = log.file.readAsLinesSync().single;
      final j = jsonDecode(line) as Map<String, dynamic>;
      expect(j.keys.toSet(), {
        'ts', 'name', 'seq', 'source', 'pretix_event_slug', 'pretix_order_code', 'pretix_position_id',
        'label_copies', 'reprint', 'lookup', 'device_name', 'printer_name',
      });
      expect(j['ts'], '2026-04-18T14:30:00Z');
      expect(j['name'], 'Ada Lovelace');
      expect(line, contains('Ada Lovelace')); // ensure_ascii=False equivalent
    });

    test('manual entry has null pretix fields', () async {
      final log = PrintLog(dir);
      await log.append(
          const PrintLogEntry(name: 'Şule', seq: 3, source: 'manual', copies: 2, reprint: false),
          enabled: true);
      final j = jsonDecode(log.file.readAsLinesSync().single) as Map<String, dynamic>;
      expect(j['pretix_event_slug'], isNull);
      expect(j['lookup'], isNull);
      expect(j['label_copies'], 2);
      expect(j['name'], 'Şule');
    });

    test('seq increments and persists across instances', () async {
      final a = PrintLog(dir);
      expect(await a.nextSeq(), 1);
      expect(await a.nextSeq(), 2);
      expect(await PrintLog(dir).nextSeq(), 3);
    });

    test('logging disabled writes nothing but still increments seq', () async {
      final log = PrintLog(dir);
      final s = await log.nextSeq();
      await log.append(entry(s), enabled: false);
      expect(log.file.existsSync(), isFalse);
      expect(await log.nextSeq(), 2);
    });

    test('clear removes log file', () async {
      final log = PrintLog(dir);
      await log.append(entry(1), enabled: true);
      await log.clear();
      expect(log.file.existsSync(), isFalse);
    });
  });
}
