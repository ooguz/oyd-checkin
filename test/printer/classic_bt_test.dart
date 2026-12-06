import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/classic_bt.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('oyd/bt_classic');
  const events = EventChannel('oyd/bt_classic/events');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late MockStreamHandlerEventSink? sink;
  Object? Function(MethodCall)? answer;

  setUp(() {
    calls = [];
    sink = null;
    answer = null;
    messenger.setMockMethodCallHandler(methods, (c) async {
      calls.add(c);
      final a = answer?.call(c);
      if (a is PlatformException) throw a;
      return a;
    });
    messenger.setMockStreamHandler(
        events, MockStreamHandler.inline(onListen: (args, s) => sink = s, onCancel: (_) => sink = null));
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockStreamHandler(events, null);
  });

  test('bondedDevices maps the platform list and drops audio, phone and LE-only devices', () async {
    answer = (c) => [
          {'address': '00:11', 'name': 'XXQLN21-1', 'majorClass': 0x0600, 'type': 1},
          {'address': '00:22', 'name': 'Kulaklık', 'majorClass': 0x0400, 'type': 1},
          {'address': '00:33', 'name': 'Telefon', 'majorClass': 0x0200, 'type': 3},
          {'address': '00:44', 'name': 'B1-A3F2', 'majorClass': 0x1F00, 'type': 2},
          {'address': '00:55', 'name': null, 'majorClass': 0, 'type': 3},
        ];
    final l = await ClassicBt().bondedDevices();
    expect(l.map((d) => d.address), ['00:11', '00:55']);
    expect(l.first.name, 'XXQLN21-1');
    expect(l.last.name, '00:55');
  });

  test('connect then incoming data reaches only that transport', () async {
    final bt = ClassicBt();
    final t = await bt.connect('00:11');
    expect(calls.last.method, 'connect');
    expect(calls.last.arguments, {'address': '00:11'});
    final got = <Uint8List>[];
    t.incoming.listen(got.add);
    sink!.success({'address': '00:99', 'data': Uint8List.fromList([9])});
    sink!.success({'address': '00:11', 'data': Uint8List.fromList([1, 2])});
    await pumpEventQueue();
    expect(got, [
      [1, 2]
    ]);
  });

  test('connected:false event reports link down', () async {
    final t = await ClassicBt().connect('00:11');
    final ups = <bool>[];
    t.connected.listen(ups.add);
    sink!.success({'address': '00:11', 'connected': false});
    await pumpEventQueue();
    expect(ups, [false]);
  });

  test('connect failure surfaces the platform error code', () async {
    answer = (c) => c.method == 'connect' ? PlatformException(code: 'connect_failed', message: 'timeout') : null;
    await expectLater(
        ClassicBt().connect('00:11'), throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'connect_failed')));
  });

  test('write sends address and bytes; a failed write is a disconnect', () async {
    final t = await ClassicBt().connect('00:11');
    await t.write(Uint8List.fromList([0x7E, 0x48]));
    expect(calls.last.method, 'write');
    expect(calls.last.arguments['address'], '00:11');
    expect(calls.last.arguments['data'], [0x7E, 0x48]);
    answer = (c) => PlatformException(code: 'write_failed');
    await expectLater(t.write(Uint8List(1)), throwsA(isA<PrinterDisconnected>()));
  });

  test('close is idempotent and tells the platform once', () async {
    final t = await ClassicBt().connect('00:11');
    await t.close();
    await t.close();
    expect(calls.where((c) => c.method == 'close'), hasLength(1));
  });
}
