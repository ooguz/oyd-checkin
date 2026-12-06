import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/b1_commands.dart';

import 'test_util.dart';

void main() {
  test('printStart(1) is 7-byte payload', () {
    expect(hex(B1Commands.printStart(1).toBytes()), '555501070001000000000007aaaa');
  });

  test('printStart(1) matches desktop golden', () {
    expect(hex(B1Commands.printStart(1).toBytes()), loadGolden()['printStart1']);
  });

  test('simple commands match desktop golden frames', () {
    final g = loadGolden();
    expect(hex(B1Commands.setDensity(3).toBytes()), g['density3']);
    expect(hex(B1Commands.setLabelType(1).toBytes()), g['labelType1']);
    expect(hex(B1Commands.setPageSize(240, 384, 1).toBytes()), g['pageSize240x384x1']);
    expect(hex(B1Commands.emptyRows(10, 5).toBytes()), g['emptyRows10x5']);
  });

  test('one-byte-payload commands use [1]', () {
    expect(B1Commands.connect().command, 0xC1);
    expect(B1Commands.heartbeat().command, 0xDC);
    expect(B1Commands.pageStart().command, 0x03);
    expect(B1Commands.pageEnd().command, 0xE3);
    expect(B1Commands.printStatus().command, 0xA3);
    expect(B1Commands.printEnd().command, 0xF3);
    for (final p in [
      B1Commands.connect(),
      B1Commands.heartbeat(),
      B1Commands.pageStart(),
      B1Commands.pageEnd(),
      B1Commands.printStatus(),
      B1Commands.printEnd(),
    ]) {
      expect(p.data, [1]);
    }
  });

  test('bitmapRow split counts, single byte in chunk 0', () {
    final d = Uint8List(48)..[0] = 0xFF;
    final b = B1Commands.bitmapRow(5, 1, d).toBytes();
    expect(b.sublist(2, 10), [0x85, 0x36, 0x00, 0x05, 0x08, 0x00, 0x00, 0x01]);
    expect(b[b.length - 3], 0x40);
  });

  test('bitmapRow counts spread across chunks', () {
    final d = Uint8List(48)
      ..[16] = 0x0F
      ..[47] = 0x01;
    expect(B1Commands.bitmapRow(256, 3, d).data.sublist(0, 6), [0x01, 0x00, 0, 4, 1, 3]);
  });

  test('responseFor maps request to response ids', () {
    expect(B1Commands.responseFor[0x21], 0x31);
    expect(B1Commands.responseFor[0xA3], 0xB3);
    expect(B1Commands.responseFor[0xF3], 0xF4);
    expect(B1Commands.responseFor.containsKey(0x85), isFalse);
  });
}
