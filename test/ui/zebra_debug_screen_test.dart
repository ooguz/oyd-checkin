import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/label/label_renderer.dart';
import 'package:oyd_checkin/printer/raster.dart';
import 'package:oyd_checkin/printer/zebra/zebra_driver.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/zebra_debug_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../printer/zebra/fake_zebra.dart';
import '../printer/zebra/zebra_driver_test.dart' show fastZ;
import 'helpers.dart';

Future<RenderedLabel> fakeRender(String text, LabelSpec spec) async =>
    RenderedLabel(LabelBitmap(16, 2, [Uint8List(2), Uint8List(2)]), spec.fontSize);

void main() {
  late FakeZebra f;
  late SettingsStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await SettingsStore.open();
    f = FakeZebra();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(wrap(ZebraDebugScreen(
      store: store,
      connect: () async => ZebraDriver(f, timings: fastZ, checkLanguage: false),
      render: fakeRender,
    )));
    await settle(t);
  }

  Future<void> tapText(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text));
    await t.tap(find.text(text));
    await settle(t);
  }

  testWidgets('prepare button runs prepare and shows Yazıcı hazır', (t) async {
    f.language = 'line_print';
    await open(t);
    await tapText(t, 'Yazıcıyı hazırla');
    expect(f.language, 'zpl');
    expect(f.sent, contains('~JC'));
    expect(find.text('Yazıcı hazır'), findsOneWidget);
  });

  testWidgets('shift field saves clamped value', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), '250');
    await tapText(t, 'Kaydet');
    expect(store.value.zebraShiftDots, 100);
  });

  testWidgets('status shows paper out text', (t) async {
    f.paperOut = true;
    await open(t);
    await tapText(t, 'Durum');
    expect(find.text('Zebra: kağıt bitti'), findsOneWidget);
  });

  testWidgets('test print sends a label job with saved shift', (t) async {
    await store.save(store.value.copyWith(zebraShiftDots: -12, density: 4));
    await open(t);
    await tapText(t, 'Test baskısı');
    expect(f.jobs.single, contains('^LS-12'));
    expect(f.jobs.single, contains('^MD5'));
    expect(f.jobs.single, contains('^PQ1'));
  });
}
