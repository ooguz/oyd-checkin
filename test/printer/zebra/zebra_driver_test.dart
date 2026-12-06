import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/raster.dart';
import 'package:oyd_checkin/printer/zebra/zebra_driver.dart';

import 'fake_zebra.dart';

const fastZ = ZebraTimings(
  responseTimeout: Duration(milliseconds: 100),
  pollInterval: Duration(milliseconds: 10),
  progressTimeout: Duration(milliseconds: 200),
);

final bmp = LabelBitmap(16, 2, [Uint8List(2), Uint8List(2)]);

void main() {
  late FakeZebra f;
  late ZebraDriver d;
  setUp(() {
    f = FakeZebra();
    d = ZebraDriver(f, timings: fastZ);
  });
  tearDown(() => d.close());

  Future<void> print(int copies) =>
      d.print(bmp, copies: copies, density: 3, labelType: 1, shiftDots: 0);

  test('open succeeds on a ZPL printer', () async {
    await d.open();
    expect(f.sent, ['~HS']);
  });

  test('open reports not-ZPL when ~HS is silent and language is line_print', () async {
    f
      ..silentHs = true
      ..language = 'line_print';
    await expectLater(
        d.open(), throwsA(isA<PrinterFault>().having((e) => e.message, 'message', contains('ZPL modunda değil'))));
  });

  test('open without language check does not query the printer', () async {
    final diag = ZebraDriver(f, timings: fastZ, checkLanguage: false);
    await diag.open();
    expect(f.sent, isEmpty);
  });

  test('print 3 copies completes when odometer reaches start+3', () async {
    await print(3);
    expect(f.odometer, 1003);
    expect(f.jobs.single, contains('^PQ3'));
    expect(f.cancels, 0);
  });

  test('paper out before print throws PrinterFault and sends nothing', () async {
    f.paperOut = true;
    await expectLater(print(1), throwsA(isA<PrinterFault>().having((e) => e.message, 'm', 'Zebra: kağıt bitti')));
    expect(f.jobs, isEmpty);
  });

  test('paper out during print sends ~JA and throws', () async {
    f.paperOutOnJob = true;
    await expectLater(print(1), throwsA(isA<PrinterFault>()));
    expect(f.cancels, 1);
  });

  test('no progress for progressTimeout sends ~JA and throws PrinterTimeout', () async {
    f.stuckOnJob = true;
    await expectLater(print(1), throwsA(isA<PrinterTimeout>()));
    expect(f.cancels, 1);
  });

  test('peel mode: labelWaiting resets the timer', () async {
    f.peel = true; // each later copy is held 300 ms > progressTimeout
    await print(3);
    expect(f.odometer, 1003);
    expect(f.cancels, 0);
  });

  test('a job still in the printer is cancelled and the new print fails', () async {
    f.remaining = 2; // labels of an earlier job the driver lost track of
    await expectLater(print(1), throwsA(isA<PrinterFault>()));
    expect(f.cancels, 1);
    expect(f.jobs, isEmpty);
  });

  test('unreadable odometer throws PrinterFault before sending the job', () async {
    f.odometerUnreadable = true;
    await expectLater(
        print(1), throwsA(isA<PrinterFault>().having((e) => e.message, 'm', 'Zebra baskıyı doğrulayamadı')));
    expect(f.jobs, isEmpty);
  });

  test('link drop during print throws PrinterDisconnected', () async {
    f.dropOnJob = true;
    await expectLater(print(1), throwsA(isA<PrinterDisconnected>()));
  });

  test('stale ~HS reply from a timed-out request is not used for the next request', () async {
    f
      ..paperOut = true
      ..replyDelays = [const Duration(milliseconds: 150)];
    await expectLater(d.status(), throwsA(isA<PrinterTimeout>()));
    f.paperOut = false;
    final s = await d.status();
    expect(s.paperOut, isFalse);
  });

  test('heartbeat true with paper out, false when silent', () async {
    f.paperOut = true;
    expect(await d.heartbeat(), isTrue);
    f.silentHs = true;
    expect(await d.heartbeat(), isFalse);
  });

  test('prepare sends setvar, ^JUS job and ~JC in order', () async {
    f.language = 'line_print';
    await d.prepare();
    expect(f.sent.take(3).toList(), ['! U1 setvar "device.languages" "zpl"\r\n', '^XA^MNY^JUS^XZ', '~JC']);
    expect(f.language, 'zpl');
    expect(f.sent.last, '~HS');
  });
}
