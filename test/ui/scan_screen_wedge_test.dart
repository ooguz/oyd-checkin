import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/app/checkin_controller.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/scan_screen.dart';

import '../app/fakes.dart';
import 'helpers.dart';

void main() {
  late FakeGateway gw;
  late FakeLabelPrinter printer;
  late CheckinController c;
  var cameraBuilt = 0;

  Widget screen({ScanSource source = ScanSource.hardware}) => wrap(ScanScreen(
        controller: c,
        printer: printer,
        eventName: 'OYD',
        scanSource: source,
        scannerBuilder: (context, onCode) {
          cameraBuilt++;
          return const SizedBox(key: Key('fake-scanner'));
        },
        setWakelock: (_) {},
        onSearch: () {},
        onManual: () {},
        onSettings: () {},
        onChangePrinter: () {},
        onReinstall: () {},
      ));

  Future<void> typeCode(WidgetTester t, String s) async {
    for (final ch in s.split('')) {
      // The scanner's character is what matters; the key itself is arbitrary.
      await t.sendKeyEvent(LogicalKeyboardKey.keyA, character: ch);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
  }

  setUp(() {
    gw = FakeGateway();
    printer = FakeLabelPrinter();
    cameraBuilt = 0;
    c = CheckinController(
        gateway: gw,
        printer: printer,
        log: MemoryPrintLog(),
        settings: () => const AppSettings(listIds: [44]));
  });

  testWidgets('hardware mode forwards wedge code to controller', (t) async {
    gw.queue.add(const RedeemOk(ada));
    await t.pumpWidget(screen());
    expect(find.text('Okuyucu hazır — tetiğe basın'), findsOneWidget);
    await typeCode(t, 'abcd');
    await t.pumpAndSettle();
    expect(gw.redeemCalls.single.secret, 'abcd');
    expect(printer.printed, ['Ada Lovelace']);
  });

  testWidgets('wedge inactive while dialog open', (t) async {
    gw.queue.add(const RedeemAlreadyRedeemed(ada));
    await t.pumpWidget(screen());
    await typeCode(t, 'abcd');
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await typeCode(t, 'efgh');
    await t.pumpAndSettle();
    expect(gw.redeemCalls, hasLength(1));
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('hardware mode does not build camera', (t) async {
    await t.pumpWidget(screen());
    expect(find.byKey(const Key('fake-scanner')), findsNothing);
    expect(cameraBuilt, 0);
  });

  testWidgets('camera mode ignores key events', (t) async {
    await t.pumpWidget(screen(source: ScanSource.camera));
    await typeCode(t, 'abcd');
    await t.pumpAndSettle();
    expect(gw.redeemCalls, isEmpty);
  });
}
