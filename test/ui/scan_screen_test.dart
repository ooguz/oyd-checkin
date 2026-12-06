import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/app/checkin_controller.dart';
import 'package:oyd_checkin/app/checkin_state.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/result_banner.dart';
import 'package:oyd_checkin/ui/scan_screen.dart';

import '../app/fakes.dart';
import 'helpers.dart';

void main() {
  late FakeGateway gw;
  late FakeLabelPrinter printer;
  late AppSettings settings;
  late ValueChanged<String> emit;

  CheckinController controller({bool pretix = true}) => CheckinController(
        gateway: pretix ? gw : null,
        printer: printer,
        log: MemoryPrintLog(),
        settings: () => settings,
      );

  Widget screen(CheckinController c) => wrap(ScanScreen(
        controller: c,
        printer: printer,
        eventName: 'OYD 2026',
        scannerBuilder: (context, onCode) {
          emit = onCode;
          return const SizedBox(height: 100, key: Key('fake-scanner'));
        },
        setWakelock: (_) {},
        onSearch: () {},
        onManual: () {},
        onSettings: () {},
        onChangePrinter: () {},
        onReinstall: () {},
      ));

  setUp(() {
    gw = FakeGateway();
    printer = FakeLabelPrinter();
    settings = const AppSettings(eventSlug: 'oyd2026', listIds: [44]);
  });

  test('banner colors per result type', () {
    expect(ResultBanner.colorFor(const Printed('A', null, seq: 1)), ResultBanner.green);
    expect(ResultBanner.colorFor(const Printed('A', null, seq: 1, requireAttention: true)),
        ResultBanner.amber);
    expect(ResultBanner.colorFor(const AlreadyRedeemed(ada)), ResultBanner.amber);
    expect(ResultBanner.colorFor(const PrintFailed('A', 'x', checkedIn: true)), ResultBanner.orange);
    expect(ResultBanner.colorFor(const CheckedInNotPrinted(ada)), ResultBanner.orange);
    for (final r in const <CheckinResult>[
      Rejected('invalid', null),
      Incomplete(),
      NetworkError(),
      DeviceRevoked(),
      SetupCodeScanned(),
      PrinterNotReady(),
    ]) {
      expect(ResultBanner.colorFor(r), ResultBanner.red, reason: '$r');
    }
  });

  testWidgets('successful scan shows green banner with name', (t) async {
    gw.queue.add(const RedeemOk(ada));
    await t.pumpWidget(screen(controller()));
    emit('secret-ada');
    await t.pumpAndSettle();
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('Basıldı · #1'), findsOneWidget);
  });

  testWidgets('scanner hidden when printer disconnected', (t) async {
    printer.stateN.value = PrinterState.disconnected;
    await t.pumpWidget(screen(controller()));
    expect(find.byKey(const Key('fake-scanner')), findsNothing);
    expect(find.text('Yazıcı bağlı değil — yeniden bağlanıyor…'), findsOneWidget);
    printer.stateN.value = PrinterState.connected;
    await t.pump();
    expect(find.byKey(const Key('fake-scanner')), findsOneWidget);
  });

  testWidgets('verify dialog edit then print passes edited text', (t) async {
    settings = settings.copyWith(verifyBeforePrint: true);
    gw.queue.add(const RedeemOk(ada));
    await t.pumpWidget(screen(controller()));
    emit('secret-ada');
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Etiketi onayla')), findsOneWidget);
    await t.tap(find.text('Düzenle'));
    await t.pump();
    await t.enterText(find.byType(TextField), 'Ada K. Lovelace');
    await t.tap(find.widgetWithText(FilledButton, 'Bas'));
    await t.pumpAndSettle();
    expect(printer.printed, ['Ada K. Lovelace']);
  });

  testWidgets('verify dialog cancel prints nothing', (t) async {
    settings = settings.copyWith(verifyBeforePrint: true);
    gw.queue.add(const RedeemOk(ada));
    await t.pumpWidget(screen(controller()));
    emit('secret-ada');
    await t.pumpAndSettle();
    await t.tap(find.text('İptal'));
    await t.pumpAndSettle();
    expect(printer.printed, isEmpty);
    expect(find.text('Check-in yapıldı, baskı atlandı'), findsOneWidget);
  });

  testWidgets('already redeemed dialog prints on confirm', (t) async {
    gw.queue.add(const RedeemAlreadyRedeemed(ada));
    await t.pumpWidget(screen(controller()));
    emit('secret-ada');
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Zaten giriş yapmış')), findsOneWidget);
    await t.tap(find.text('Yine de bas'));
    await t.pumpAndSettle();
    expect(printer.printed, ['Ada Lovelace']);
  });

  testWidgets('network error offers retry', (t) async {
    gw.queue.addAll([const PretixNetworkException('timeout'), const RedeemOk(ada)]);
    await t.pumpWidget(screen(controller()));
    emit('secret-ada');
    await t.pumpAndSettle();
    expect(find.text('Bağlantı yok'), findsOneWidget);
    await t.tap(find.text('Tekrar dene'));
    await t.pumpAndSettle();
    expect(printer.printed, ['Ada Lovelace']);
  });

  testWidgets('rejection shows Turkish reason', (t) async {
    gw.queue.add(const RedeemRejected('canceled', null));
    await t.pumpWidget(screen(controller()));
    emit('x');
    await t.pumpAndSettle();
    expect(find.text('Sipariş iptal edilmiş.'), findsOneWidget);
  });

  testWidgets('camera codes are ignored while another screen is on top', (t) async {
    gw.queue.add(const RedeemOk(ada));
    await t.pumpWidget(screen(controller()));
    Navigator.of(t.element(find.byType(ScanScreen)))
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('search'))));
    await t.pumpAndSettle();
    emit('secret-ada');
    await t.pumpAndSettle();
    expect(gw.redeemCalls, isEmpty);
  });

  testWidgets('no pretix hides search and viewfinder', (t) async {
    await t.pumpWidget(screen(controller(pretix: false)));
    expect(find.byKey(const Key('fake-scanner')), findsNothing);
    expect(find.text('Ara'), findsNothing);
    expect(find.text('Elle'), findsOneWidget);
    expect(find.text('Pretix bağlı değil. Elle baskı kullanılabilir.'), findsOneWidget);
  });
}
