import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/zebra/zebra_reader.dart';

Uint8List b(String s) => Uint8List.fromList(latin1.encode(s));
const stx = '\x02', etx = '\x03';

void main() {
  late ZebraReader r;
  late List<ZebraReply> got;
  setUp(() {
    r = ZebraReader();
    got = [];
    r.replies.listen(got.add);
  });

  test('~HS reply split into chunks yields three frames in order', () async {
    final all = '${stx}030,0,0,0245,000,0,0,0,000,0,0,0$etx\r\n'
        '${stx}000,0,0,0,0,2,4,0,00000000,1,000$etx\r\n'
        '${stx}1234,0$etx\r\n';
    for (final part in [all.substring(0, 7), all.substring(7, 30), all.substring(30, 60), all.substring(60)]) {
      r.add(b(part));
    }
    await pumpEventQueue();
    expect(got.map((e) => (e as HsFrame).line).toList(), [
      '030,0,0,0245,000,0,0,0,000,0,0,0',
      '000,0,0,0,0,2,4,0,00000000,1,000',
      '1234,0',
    ]);
  });

  test('sgd value is unquoted', () async {
    r.add(b('"12'));
    r.add(b('34"\r\n'));
    await pumpEventQueue();
    expect((got.single as SgdValue).value, '1234');
  });

  test('mixed stream keeps order and skips garbage', () async {
    r.add(b('xx\r\n${stx}A$etx"zpl"${stx}B$etx'));
    await pumpEventQueue();
    expect(got.map((e) => e is HsFrame ? 'hs:${e.line}' : 'sgd:${(e as SgdValue).value}').toList(),
        ['hs:A', 'sgd:zpl', 'hs:B']);
  });
}
