import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/raster.dart';

Uint8List row({int fill = 0, int at = 0}) => Uint8List(48)..[at] = fill;

void main() {
  test('toRowPackets merges blank and identical rows', () {
    final rows = <Uint8List>[
      for (var i = 0; i < 10; i++) row(),
      for (var i = 0; i < 5; i++) row(fill: 0xF0, at: 3),
      row(fill: 0x01, at: 40),
      for (var i = 16; i < 240; i++) row(),
    ];
    final pk = LabelBitmap(384, 240, rows).toRowPackets();
    expect(pk.map((p) => p.command), [0x84, 0x85, 0x85, 0x84]);
    expect(pk[0].data, [0, 0, 10]);
    expect(pk[1].data.sublist(0, 2), [0, 10]);
    expect(pk[1].data[5], 5); // repeat
    expect(pk[2].data.sublist(0, 2), [0, 15]);
    expect(pk[2].data[5], 1);
    expect(pk[3].data, [0, 16, 224]);
  });

  test('toRowPackets splits blank runs over 255', () {
    final pk = LabelBitmap(384, 300, [for (var i = 0; i < 300; i++) row()]).toRowPackets();
    expect(pk.map((p) => p.data), [
      [0, 0, 255],
      [0, 255, 45],
    ]);
  });

  test('LabelBitmap rejects width not multiple of 8 or > 400', () {
    expect(() => LabelBitmap(380, 1, [Uint8List(48)]), throwsArgumentError);
    expect(() => LabelBitmap(408, 1, [Uint8List(51)]), throwsArgumentError);
  });

  test('LabelBitmap rejects wrong row count or row length', () {
    expect(() => LabelBitmap(384, 2, [Uint8List(48)]), throwsArgumentError);
    expect(() => LabelBitmap(384, 1, [Uint8List(47)]), throwsArgumentError);
  });
}
