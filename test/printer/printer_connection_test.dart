import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/label/label_renderer.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
import 'package:oyd_checkin/printer/printer_driver.dart';
import 'package:oyd_checkin/printer/printer_ref.dart';
import 'package:oyd_checkin/printer/raster.dart';
import 'package:oyd_checkin/storage/settings.dart';

import 'package:oyd_checkin/printer/zebra/zebra_driver.dart';

import 'b1_printer_test.dart' show fast;
import 'zebra/fake_zebra.dart';
import 'zebra/zebra_driver_test.dart' show fastZ;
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
  late List<PrinterRef> refs;
  late PrinterConnectionManager m;

  PrinterConnectionManager make({Duration heartbeat = const Duration(seconds: 60), void Function(FakeB1)? tweak}) {
    made = [];
    refs = [];
    return PrinterConnectionManager(
      connector: (ref) async {
        refs.add(ref);
        final f = FakeB1();
        tweak?.call(f);
        made.add(f);
        return B1Driver(f, timings: fast);
      },
      heartbeatInterval: heartbeat,
      reconnectDelay: const Duration(milliseconds: 10),
      render: fakeRender,
    );
  }

  tearDown(() => m.forget());

  test('connects and reports connected', () async {
    m = make();
    await m.use(const PrinterRef(kind: PrinterKind.b1, id: 'AA:BB', name: 'B1-A3F2'));
    expect(m.state.value, PrinterState.connected);
    expect(m.printerName, 'B1-A3F2');
    expect(made.single.commands, contains(0xC1));
  });

  test('connector receives the PrinterRef passed to use', () async {
    m = make();
    const ref = PrinterRef(kind: PrinterKind.zebra, id: '00:11', name: 'QLN');
    await m.use(ref);
    expect(refs.single, ref);
    expect(m.current, ref);
  });

  test('a printer fault on open (Zebra not in ZPL mode) stops retrying and is kept as lastError', () async {
    var connects = 0;
    m = PrinterConnectionManager(
      connector: (ref) async {
        connects++;
        return ZebraDriver(FakeZebra()
          ..silentHs = true
          ..language = 'line_print', timings: fastZ);
      },
      reconnectDelay: const Duration(milliseconds: 10),
      render: fakeRender,
    );
    await m.use(const PrinterRef(kind: PrinterKind.zebra, id: '00:11', name: 'QLN'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(m.state.value, PrinterState.disconnected);
    expect(connects, 1);
    expect(m.lastError, isA<PrinterFault>());
  });

  test('a Zebra driver connects, prints and reconnects after a drop', () async {
    final fakes = <FakeZebra>[];
    m = PrinterConnectionManager(
      connector: (ref) async => ZebraDriver(fakes.last, timings: fastZ),
      reconnectDelay: const Duration(milliseconds: 10),
      render: fakeRender,
    );
    fakes.add(FakeZebra());
    await m.use(const PrinterRef(kind: PrinterKind.zebra, id: '00:11', name: 'QLN'));
    expect(m.state.value, PrinterState.connected);
    await m.printText('Ada', const AppSettings(copies: 2));
    expect(fakes.single.odometer, 1002);
    fakes.add(FakeZebra());
    fakes.first.dropLink();
    await until(() => m.state.value == PrinterState.connected && fakes.last.sent.isNotEmpty);
    expect(m.state.value, PrinterState.connected);
  });

  test('printText renders and prints with settings', () async {
    m = make();
    await m.use(const PrinterRef(kind: PrinterKind.b1, id: 'AA:BB', name: 'B1'));
    await m.printText('Ada', const AppSettings(copies: 2, density: 4));
    final byCmd = {for (final p in made.single.sent) p.command: p};
    expect(byCmd[0x21]!.data, [4]);
    expect(byCmd[0x01]!.data.sublist(0, 2), [0, 2]);
  });

  test('reconnects after transport drops', () async {
    m = make();
    await m.use(const PrinterRef(kind: PrinterKind.b1, id: 'AA:BB', name: 'B1'));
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
    await m.use(const PrinterRef(kind: PrinterKind.b1, id: 'AA:BB', name: 'B1'));
    await until(() => made.length >= 2);
  });

  test('forget stops reconnecting', () async {
    m = make();
    await m.use(const PrinterRef(kind: PrinterKind.b1, id: 'AA:BB', name: 'B1'));
    await m.forget();
    expect(m.state.value, PrinterState.none);
    made.single.dropConnection();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(made, hasLength(1));
  });
}
