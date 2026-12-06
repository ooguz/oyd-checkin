import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/app/checkin_controller.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/search_screen.dart';

import '../app/fakes.dart';
import 'helpers.dart';

void main() {
  late FakeGateway gw;
  late FakeLabelPrinter printer;
  late CheckinController c;

  setUp(() {
    gw = FakeGateway();
    printer = FakeLabelPrinter();
    c = CheckinController(
        gateway: gw,
        printer: printer,
        log: MemoryPrintLog(),
        settings: () => const AppSettings(listIds: [44]));
  });

  /// Opens the search screen on top of a dummy home so pop is observable.
  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(wrap(Builder(
      builder: (ctx) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(ctx)
              .push(MaterialPageRoute<void>(builder: (_) => SearchScreen(controller: c))),
          child: const Text('home'),
        ),
      ),
    )));
    await t.tap(find.text('home'));
    await t.pumpAndSettle();
  }

  testWidgets('search under 3 chars does not query', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'ad');
    await t.pump(const Duration(milliseconds: 500));
    expect(gw.searchQueries, isEmpty);
    expect(find.text('En az 3 karakter yazın.'), findsOneWidget);
  });

  testWidgets('search debounces and shows results', (t) async {
    gw.searchResult = [ada];
    await open(t);
    await t.enterText(find.byType(TextField), 'ad');
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(TextField), 'ada');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(gw.searchQueries, ['ada']);
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.textContaining('ABC12'), findsOneWidget);
    expect(find.text('Girmedi'), findsOneWidget);
  });

  testWidgets('search result tap redeems and pops', (t) async {
    gw.searchResult = [ada];
    gw.queue.add(const RedeemOk(ada));
    await open(t);
    await t.enterText(find.byType(TextField), 'ada');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    await t.tap(find.text('Ada Lovelace'));
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(gw.redeemCalls.single.secret, 'secret-ada');
    expect(printer.printed, ['Ada Lovelace']);
  });

  testWidgets('search forbidden shows profile hint', (t) async {
    gw.searchError = const PretixSearchForbidden();
    await open(t);
    await t.enterText(find.byType(TextField), 'ada');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.text('Bu cihazın arama yetkisi yok (Pretix güvenlik profili).'), findsOneWidget);
  });

  testWidgets('no results message', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'zzz');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.text('Sonuç yok.'), findsOneWidget);
  });
}
