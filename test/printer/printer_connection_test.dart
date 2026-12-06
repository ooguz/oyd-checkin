import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/label/label_renderer.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
import 'package:oyd_checkin/printer/raster.dart';
import 'package:oyd_checkin/printer/transport.dart';
import 'package:oyd_checkin/storage/settings.dart';

import 'b1_printer_test.dart' show fast;
import 'fake_transport.dart';

Future<RenderedLabel> fakeRender(String text, LabelSpec spec) async => RenderedLabel(
    LabelBitmap(spec.width, spec.height,
        List.generate(spec.height, (y) => y == 10 ? (Uint8List(spec.width ~/ 8)..[0] = 1) : Uint8List(spec.width ~/ 8))),
    spec.fontSize);

Future<void> until(bool Function() cond, {Duration max = const Duration(seconds: 2)}) async {
  final end = DateTime.now().add(max);
  while (!cond()) {
    if (DateTime.now().isAfter(end)) fail('condition not met in $max');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  late List<FakeB1> made;
  late PrinterConnectionManager m;

  PrinterConnectionManager make({Duration heartbeat = const Duration(seconds: 60), void Function(FakeB1)? tweak}) {
    made = [];
    return PrinterConnectionManager(
      connector: (id) async {
        final f = FakeB1();
        tweak?.call(f);
        made.add(f);
        return f as NiimbotTransport;
      },
      heartbeatInterval: heartbeat,
      reconnectDelay: const Duration(milliseconds: 10),
      timings: fast,
      render: fakeRender,
    );
  }

  tearDown(() => m.forget());

  test('connects and reports connected', () async {
    m = make();
    await m.use('AA:BB', 'B1-A3F2');
    expect(m.state.value, PrinterState.connected);
    expect(m.printerName, 'B1-A3F2');
    expect(made.single.commands, contains(0xC1));
  });

  test('printText renders and prints with settings', () async {
    m = make();
    await m.use('AA:BB', 'B1');
    await m.printText('Ada', const AppSettings(copies: 2, density: 4));
    final byCmd = {for (final p in made.single.sent) p.command: p};
    expect(byCmd[0x21]!.data, [4]);
    expect(byCmd[0x01]!.data.sublist(0, 2), [0, 2]);
  });

  test('reconnects after transport drops', () async {
    m = make();
    await m.use('AA:BB', 'B1');
    made.single.dropConnection();
    await until(() => m.state.value != PrinterState.connected);
    await until(() => made.length == 2 && m.state.value == PrinterState.connected);
  });

  test('printText while disconnected throws PrinterDisconnected', () async {
    m = make();
    expect(m.printText('Ada', const AppSettings()), throwsA(isA<PrinterDisconnected>()));
  });

  test('three failed heartbeats trigger reconnect', () async {
    m = make(
        heartbeat: const Duration(milliseconds: 10),
        tweak: (f) => f.silentAfter = 0xC1); // answers connect, then silent
    await m.use('AA:BB', 'B1');
    await until(() => made.length >= 2);
  });

  test('forget stops reconnecting', () async {
    m = make();
    await m.use('AA:BB', 'B1');
    await m.forget();
    expect(m.state.value, PrinterState.none);
    made.single.dropConnection();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(made, hasLength(1));
  });
}
