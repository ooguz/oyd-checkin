import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/ble_transport.dart';
import 'package:oyd_checkin/printer/classic_bt.dart';
import 'package:oyd_checkin/printer/printer_ref.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/setup/setup_flow.dart';

import 'helpers.dart';

class FakeSetup implements SetupServices {
  SetupHandshake? initialized;
  Object? initError;
  List<PretixEvent> evs = const [PretixEvent(slug: 'oyd2026', name: 'OYD 2026')];
  List<CheckinList> lists = const [CheckinList(id: 44, name: 'Giriş'), CheckinList(id: 45, name: 'Atölye')];
  (PretixEvent, List<int>)? savedEvent;
  PrinterRef? used;
  List<PairedDevice> paired = const [];
  Object? pairedError;
  int pairedCalls = 0;
  Object? useError;
  final prepared = <PrinterRef>[];
  final printers = StreamController<List<DiscoveredPrinter>>.broadcast();
  final testPrints = <String>[];

  @override
  bool get hasPretix => initialized != null;

  @override
  Future<DeviceCredentials> initializeDevice(SetupHandshake h) async {
    if (initError != null) throw initError!;
    initialized = h;
    return const DeviceCredentials(
        baseUrl: 'https://k', organizer: 'oyd', apiToken: 't', deviceId: 1, deviceName: 'Kapı');
  }

  @override
  Future<List<PretixEvent>> events() async => evs;

  @override
  Future<List<CheckinList>> checkinLists(String eventSlug) async => lists;

  @override
  Future<void> saveEvent(PretixEvent e, List<int> listIds) async => savedEvent = (e, listIds);

  @override
  Stream<List<DiscoveredPrinter>> scanPrinters() => printers.stream;

  @override
  Future<void> stopScan() async {}

  @override
  Future<void> usePrinter(PrinterRef p) async {
    final e = useError;
    if (e != null) throw e;
    used = p;
  }

  @override
  Future<void> prepareZebra(PrinterRef p) async {
    prepared.add(p);
    useError = null;
  }

  @override
  Future<List<PairedDevice>> pairedPrinters() async {
    pairedCalls++;
    if (pairedError != null) throw pairedError!;
    return paired;
  }

  @override
  Future<void> testPrint(String text) async => testPrints.add(text);
}

void main() {
  late FakeSetup svc;
  late ValueChanged<String> emit;
  var done = false;

  Widget flow({SetupStep startAt = SetupStep.pretix, bool single = false}) => wrap(SetupFlow(
        services: svc,
        onDone: () => done = true,
        startAt: startAt,
        single: single,
        scannerBuilder: (context, onCode) {
          emit = onCode;
          return const SizedBox(height: 50, key: Key('fake-scanner'));
        },
      ));

  setUp(() {
    svc = FakeSetup();
    done = false;
  });

  testWidgets('skip pretix leads to printer step', (t) async {
    await t.pumpWidget(flow());
    await t.tap(find.text('Pretix olmadan devam et'));
    await t.pumpAndSettle();
    expect(find.text('Yazıcıyı eşleştir'), findsOneWidget);
  });

  testWidgets('invalid handshake QR shows error and stays', (t) async {
    await t.pumpWidget(flow());
    emit('just-a-ticket-secret');
    await t.pumpAndSettle();
    expect(find.text('Bu bir Pretix cihaz kurulum kodu değil.'), findsOneWidget);
    expect(find.text('Pretix cihazını bağla'), findsOneWidget);
    expect(svc.initialized, isNull);
  });

  testWidgets('setup QR from a wedge scanner is accepted', (t) async {
    await t.pumpWidget(flow());
    const code = '{"handshake_version":1,"url":"https://k","token":"x"}';
    for (final ch in code.split('')) {
      // The scanner's character is what matters; the key itself is arbitrary.
      await t.sendKeyEvent(LogicalKeyboardKey.keyA, character: ch);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(svc.initialized?.token, 'x');
  });

  testWidgets('rejected setup code explains single use', (t) async {
    svc.initError = const PretixHttpException(400, 'unknown token');
    await t.pumpWidget(flow());
    emit('{"handshake_version":1,"url":"https://k","token":"x"}');
    await t.pumpAndSettle();
    expect(find.textContaining('HTTP 400'), findsOneWidget);
  });

  testWidgets('event step lists events from gateway and requires at least one list', (t) async {
    await t.pumpWidget(flow());
    emit('{"handshake_version":1,"url":"https://k","token":"x"}');
    await t.pumpAndSettle();
    expect(find.text('Etkinlik ve check-in listesi'), findsOneWidget);
    await t.tap(find.text('OYD 2026'));
    await t.pumpAndSettle();
    final cont = find.widgetWithText(FilledButton, 'Devam');
    expect(t.widget<FilledButton>(cont).onPressed, isNull);
    await t.tap(find.text('Atölye'));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(cont).onPressed, isNotNull);
    await t.tap(cont);
    await t.pumpAndSettle();
    expect(svc.savedEvent!.$1.slug, 'oyd2026');
    expect(svc.savedEvent!.$2, [45]);
    expect(find.text('Yazıcıyı eşleştir'), findsOneWidget);
  });

  testWidgets('picking a printer then finishing calls onDone', (t) async {
    await t.pumpWidget(flow(startAt: SetupStep.printer));
    svc.printers.add([const DiscoveredPrinter(id: 'AA', name: 'B1-A3F2', rssi: -50)]);
    await t.pumpAndSettle();
    await t.tap(find.text('B1-A3F2'));
    await t.pumpAndSettle();
    expect(svc.used!.id, 'AA');
    expect(find.text('Deneme baskısı'), findsOneWidget);
    await t.tap(find.text('Deneme etiketi bas'));
    await t.pumpAndSettle();
    expect(svc.testPrints, ['Deneme']);
    await t.tap(find.text('Bitir'));
    expect(done, isTrue);
  });

  test('setupStart: saved printer means no setup; zebra printer in default build reopens the printer step', () {
    const pretixReady = AppSettings(eventSlug: 'oyd2026', printerId: 'AA', printerName: 'QLN');
    final zebra = pretixReady.copyWith(printerKind: PrinterKind.zebra);
    expect(setupStart(pretixReady, hasPretix: true, zebraEnabled: false), isNull);
    expect(setupStart(zebra, hasPretix: true, zebraEnabled: true), isNull);
    expect(setupStart(zebra, hasPretix: true, zebraEnabled: false), SetupStep.printer);
    expect(setupStart(zebra, hasPretix: false, zebraEnabled: false), SetupStep.printer);
    expect(setupStart(const AppSettings(), hasPretix: false, zebraEnabled: false), SetupStep.pretix);
    expect(setupStart(const AppSettings(), hasPretix: true, zebraEnabled: false), SetupStep.pretix);
  });

  testWidgets('single step finishes after that step', (t) async {
    await t.pumpWidget(flow(startAt: SetupStep.printer, single: true));
    svc.printers.add([const DiscoveredPrinter(id: 'AA', name: 'B1-A3F2', rssi: -50)]);
    await t.pumpAndSettle();
    await t.tap(find.text('B1-A3F2'));
    await t.pumpAndSettle();
    expect(done, isTrue);
  });
}
