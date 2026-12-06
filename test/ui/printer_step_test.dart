import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/ble_transport.dart';
import 'package:oyd_checkin/printer/classic_bt.dart';
import 'package:oyd_checkin/printer/printer_ref.dart';
import 'package:oyd_checkin/ui/setup/printer_step.dart';

import 'helpers.dart';
import 'setup_flow_test.dart' show FakeSetup;

const qln = PairedDevice(address: '00:11', name: 'XXQLN21-1', majorClass: 0x0600);

void main() {
  late FakeSetup svc;
  var next = 0;
  setUp(() {
    svc = FakeSetup();
    next = 0;
  });

  Future<void> pump(WidgetTester t, {required bool showPaired}) async {
    await t.pumpWidget(wrap(Scaffold(
        body: PrinterStep(
            key: ValueKey(showPaired), services: svc, onNext: () => next++, showPaired: showPaired))));
    await t.pump();
    svc.printers.add(const []); // the BLE scan started (its permission request is settled)
    await t.pumpAndSettle();
  }

  testWidgets('printer step shows paired section only when showPaired', (t) async {
    svc.paired = [qln];
    await pump(t, showPaired: false);
    expect(find.text('Eşleşmiş Bluetooth cihazları'), findsNothing);
    expect(find.text('XXQLN21-1'), findsNothing);
    await pump(t, showPaired: true);
    expect(find.text('Eşleşmiş Bluetooth cihazları'), findsOneWidget);
    expect(find.text('XXQLN21-1'), findsOneWidget);
  });

  testWidgets('tapping a paired device calls usePrinter with kind zebra', (t) async {
    svc.paired = [qln];
    await pump(t, showPaired: true);
    await t.tap(find.text('XXQLN21-1'));
    await t.pumpAndSettle();
    expect(svc.used, const PrinterRef(kind: PrinterKind.zebra, id: '00:11', name: 'XXQLN21-1'));
    expect(next, 1);
  });

  testWidgets('paired list error shows text and B1 list still works', (t) async {
    svc.pairedError = PlatformException(code: 'bt_off', message: 'bt_off');
    await pump(t, showPaired: true);
    expect(find.textContaining('bt_off'), findsOneWidget);
    svc.printers.add([const DiscoveredPrinter(id: 'AA', name: 'B1-A3F2', rssi: -50)]);
    await t.pumpAndSettle();
    await t.tap(find.text('B1-A3F2'));
    await t.pumpAndSettle();
    expect(svc.used, const PrinterRef(kind: PrinterKind.b1, id: 'AA', name: 'B1-A3F2'));
  });

  testWidgets('paired list loads only after the BLE scan has started', (t) async {
    await t.pumpWidget(wrap(Scaffold(body: PrinterStep(services: svc, onNext: () {}, showPaired: true))));
    await t.pump();
    expect(svc.pairedCalls, 0);
    svc.printers.add(const []);
    await t.pumpAndSettle();
    expect(svc.pairedCalls, 1);
  });

  testWidgets('a Zebra fault offers Yazıcıyı hazırla and retries after preparing', (t) async {
    svc
      ..paired = [qln]
      ..useError = PrinterFault('Zebra ZPL modunda değil');
    await pump(t, showPaired: true);
    await t.tap(find.text('XXQLN21-1'));
    await t.pumpAndSettle();
    expect(find.textContaining('ZPL modunda değil'), findsOneWidget);
    expect(next, 0);
    await t.tap(find.text('Yazıcıyı hazırla'));
    await t.pumpAndSettle();
    const ref = PrinterRef(kind: PrinterKind.zebra, id: '00:11', name: 'XXQLN21-1');
    expect(svc.prepared, [ref]);
    expect(svc.used, ref);
    expect(next, 1);
  });

  testWidgets('empty paired list shows hint', (t) async {
    await pump(t, showPaired: true);
    expect(find.text('Zebra yazıcıyı önce Android Bluetooth ayarlarından eşleştirin.'), findsOneWidget);
  });
}
