import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/raster.dart';
import 'package:oyd_checkin/printer/zebra/zpl.dart';

void main() {
  test('label job for a small bitmap', () {
    final bmp = LabelBitmap(16, 2, [Uint8List.fromList([0xFF, 0x00]), Uint8List.fromList([0x0F, 0xF0])]);
    final z = zplLabelJob(bmp, copies: 3, density: 5, shiftDots: -8);
    expect(z, startsWith('^XA^MNY^PW400^LL240^LS-8^MD10^PQ3'));
    expect(z, contains('^FO192,0^GFA,4,4,2,FF000FF0^FS'));
    expect(z, endsWith('^XZ'));
  });

  test('384-wide bitmap is centred at x=8', () {
    final bmp = LabelBitmap(384, 1, [Uint8List(48)]);
    expect(zplLabelJob(bmp, copies: 1, density: 3, shiftDots: 0), contains('^FO8,0^GFA,48,48,48,'));
  });

  test('density maps to darkness', () {
    expect([for (var d = 0; d <= 6; d++) zplDarkness(d)], [-10, -10, -5, 0, 5, 10, 10]);
  });

  test('sgd helpers', () {
    expect(sgdGet('odometer.total_label_count'), '! U1 getvar "odometer.total_label_count"\r\n');
    expect(sgdSet('device.languages', 'zpl'), '! U1 setvar "device.languages" "zpl"\r\n');
  });
}
