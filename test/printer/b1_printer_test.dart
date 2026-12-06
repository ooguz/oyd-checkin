import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/raster.dart';

import 'fake_transport.dart';

const fast = PrinterTimings(
  packetInterval: Duration.zero,
  responseTimeout: Duration(milliseconds: 50),
  nakRetryDelay: Duration(milliseconds: 1),
  nakMaxAttempts: 5,
  statusPollInterval: Duration(milliseconds: 1),
  statusTimeout: Duration(milliseconds: 300),
  pageTimeout: Duration(milliseconds: 100),
);

LabelBitmap bmp() => LabelBitmap(384, 240, [
      for (var y = 0; y < 240; y++) y == 50 ? (Uint8List(48)..[10] = 0xFF) : Uint8List(48),
    ]);

void main() {
  test('print sends B1 sequence in order', () async {
    final fake = FakeB1();
    await B1Printer(fake, timings: fast).print(bmp());
    final c = fake.commands;
    expect(c.sublist(0, 5), [0x21, 0x23, 0x01, 0x03, 0x13]);
    final e3 = c.indexOf(0xE3);
    expect(c.sublist(5, e3).every((x) => x == 0x84 || x == 0x85), isTrue);
    expect(c.sublist(5, e3), [0x84, 0x85, 0x84]);
    expect(c.sublist(e3 + 1, c.length - 1).every((x) => x == 0xA3), isTrue);
    expect(c.last, 0xF3);
  });

  test('printStart and setPageSize carry copies', () async {
    final fake = FakeB1();
    await B1Printer(fake, timings: fast).print(bmp(), copies: 3, density: 4, labelType: 2);
    final byCmd = {for (final p in fake.sent) p.command: p};
    expect(byCmd[0x21]!.data, [4]);
    expect(byCmd[0x23]!.data, [2]);
    expect(byCmd[0x01]!.data.sublist(0, 2), [0, 3]);
    expect(byCmd[0x13]!.data, [0, 240, 1, 128, 0, 3]);
  });

  test('NAK on density is retried until ack', () async {
    final fake = FakeB1()..nakDensity = 3;
    await B1Printer(fake, timings: fast).print(bmp());
    expect(fake.commands.where((c) => c == 0x21), hasLength(4));
  });

  test('NAK beyond max attempts throws PrinterBusy', () async {
    final fake = FakeB1()..nakDensity = 100;
    await expectLater(B1Printer(fake, timings: fast).print(bmp()), throwsA(isA<PrinterBusy>()));
  });

  test('status poll waits until page == copies', () async {
    final fake = FakeB1();
    await B1Printer(fake, timings: fast).print(bmp(), copies: 3);
    expect(fake.commands.where((c) => c == 0xA3), hasLength(3));
  });

  test('print throws PrinterTimeout when printer stops answering', () async {
    final fake = FakeB1()..silentAfter = 0x13;
    final sw = Stopwatch()..start();
    await expectLater(B1Printer(fake, timings: fast).print(bmp()), throwsA(isA<PrinterTimeout>()));
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('printer silent from the first command times out after a few attempts', () async {
    final fake = FakeB1()..mute = true;
    const timings = PrinterTimings(
      packetInterval: Duration.zero,
      responseTimeout: Duration(milliseconds: 20),
      nakRetryDelay: Duration(milliseconds: 1),
      nakMaxAttempts: 80,
    );
    final sw = Stopwatch()..start();
    await expectLater(B1Printer(fake, timings: timings).print(bmp()), throwsA(isA<PrinterTimeout>()));
    expect(sw.elapsed, lessThan(const Duration(milliseconds: 500)));
    expect(fake.commands.where((c) => c == 0x21).length, lessThanOrEqualTo(3));
  });

  test('NAKs still get the full retry budget', () async {
    final fake = FakeB1()..nakDensity = 10;
    const timings = PrinterTimings(
      packetInterval: Duration.zero,
      responseTimeout: Duration(milliseconds: 50),
      nakRetryDelay: Duration(milliseconds: 1),
      nakMaxAttempts: 80,
      statusPollInterval: Duration(milliseconds: 1),
    );
    await B1Printer(fake, timings: timings).print(bmp());
    expect(fake.commands.where((c) => c == 0x21), hasLength(11));
  });

  test('disconnect during print throws PrinterDisconnected', () async {
    final fake = FakeB1()..disconnectOn = 0xE3;
    await expectLater(
        B1Printer(fake, timings: fast).print(bmp()), throwsA(isA<PrinterDisconnected>()));
  });

  test('negotiate returns connect result byte', () async {
    final fake = FakeB1()..connectResult = 1;
    expect(await B1Printer(fake, timings: fast).negotiate(), 1);
  });

  test('heartbeat reports whether printer answered', () async {
    final fake = FakeB1();
    final p = B1Printer(fake, timings: fast);
    expect(await p.heartbeat(), isTrue);
    fake.silentAfter = 0xDC;
    await p.heartbeat(); // this one still answered, then silent
    expect(await p.heartbeat(), isFalse);
  });
}
