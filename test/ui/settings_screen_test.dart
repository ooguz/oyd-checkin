import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  late SettingsStore store;
  var removed = 0;
  var cleared = 0;

  Future<void> open(WidgetTester t, {bool hasPretix = true, bool zebraBuild = false}) async {
    await t.pumpWidget(wrap(SettingsScreen(
      zebraBuild: zebraBuild,
      store: store,
      hasPretix: hasPretix,
      deviceName: hasPretix ? 'Kapı 1' : null,
      logExists: () => true,
      onChangeEvent: () {},
      onChangePrinter: () {},
      onConnectPretix: () {},
      onDiagnostics: () {},
      onShareLog: () {},
      onClearLog: () async => cleared++,
      onRemoveDevice: () async => removed++,
    )));
    await t.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await SettingsStore.open();
    await store.save(store.value.copyWith(eventName: 'OYD 2026', printerName: 'B1-A3F2'));
    removed = 0;
    cleared = 0;
  });

  testWidgets('shows device, event and printer', (t) async {
    await open(t);
    expect(find.text('Kapı 1'), findsOneWidget);
    expect(find.text('OYD 2026'), findsOneWidget);
    expect(find.text('B1-A3F2'), findsOneWidget);
  });

  testWidgets('settings clamps copies and persists', (t) async {
    await open(t);
    final field = find.widgetWithText(TextField, 'Kopya sayısı');
    await t.scrollUntilVisible(field, 200, scrollable: find.byType(Scrollable).first);
    await t.enterText(field, '150');
    await t.pump();
    expect(store.value.copies, 99);
    final again = await SettingsStore.open();
    expect(again.value.copies, 99);
  });

  testWidgets('toggles verify before print', (t) async {
    await open(t);
    final tile = find.widgetWithText(SwitchListTile, 'Basmadan önce onayla');
    await t.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pump();
    expect(store.value.verifyBeforePrint, isTrue);
  });

  testWidgets('badge template is saved', (t) async {
    await open(t);
    await t.enterText(find.widgetWithText(TextField, 'Rozet şablonu'), '{attendee_name}\\n{company}');
    await t.pump();
    expect(store.value.badgeTemplate, '{attendee_name}\\n{company}');
  });

  testWidgets('remove device asks for confirmation', (t) async {
    await open(t);
    final tile = find.text('Cihaz bağlantısını kaldır');
    await t.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Kaldır'));
    await t.pumpAndSettle();
    expect(removed, 1);
  });

  testWidgets('clear log asks for confirmation', (t) async {
    await open(t);
    final tile = find.text('Logu temizle');
    await t.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'İptal'));
    await t.pumpAndSettle();
    expect(cleared, 0);
  });

  testWidgets('scan source can be switched to hardware', (t) async {
    await open(t);
    final tile = find.text('Dahili okuyucu');
    await t.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pump();
    expect(store.value.scanSource, ScanSource.hardware);
  });

  testWidgets('without pretix offers to connect', (t) async {
    await open(t, hasPretix: false);
    expect(find.text('Pretix cihazı bağla'), findsOneWidget);
    expect(find.text('Cihaz bağlantısını kaldır'), findsNothing);
  });

  testWidgets('zebra build is labelled only in the zebra build', (t) async {
    await open(t);
    expect(find.text('Zebra derlemesi'), findsNothing);
    await open(t, zebraBuild: true);
    await t.scrollUntilVisible(find.text('Zebra derlemesi'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Zebra derlemesi'), findsOneWidget);
  });
}
