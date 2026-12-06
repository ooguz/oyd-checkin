import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/app/checkin_controller.dart';
import 'package:oyd_checkin/storage/settings.dart';
import 'package:oyd_checkin/ui/manual_print_screen.dart';

import '../app/fakes.dart';
import 'helpers.dart';

void main() {
  testWidgets('manual print disabled when empty and prints text', (t) async {
    final printer = FakeLabelPrinter();
    final log = MemoryPrintLog();
    final c = CheckinController(printer: printer, log: log, settings: () => const AppSettings());
    await t.pumpWidget(wrap(ManualPrintScreen(controller: c)));
    final btn = find.widgetWithText(FilledButton, 'Bas');
    expect(t.widget<FilledButton>(btn).onPressed, isNull);
    await t.enterText(find.byType(TextField), 'Şule Yılmaz');
    await t.pump();
    expect(t.widget<FilledButton>(btn).onPressed, isNotNull);
    await t.tap(btn);
    await t.pumpAndSettle();
    expect(printer.printed, ['Şule Yılmaz']);
    expect(log.entries.single.source, 'manual');
  });
}
