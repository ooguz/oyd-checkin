// ZPL II / SGD commands for the Zebra QLn320 (spec 2026-12-07 §5.2).

import '../raster.dart';

/// Label size on a 50×30 mm roll at 203 dpi (8 dots/mm).
const zplLabelWidth = 400;
const zplLabelHeight = 240;

const zplHostStatus = '~HS';
const zplCancelAll = '~JA';
const zplCalibrate = '~JC';

/// Gap/notch media, saved to the printer's configuration.
const zplSaveGapMedia = '^XA^MNY^JUS^XZ';

String sgdGet(String name) => '! U1 getvar "$name"\r\n';
String sgdSet(String name, String value) => '! U1 setvar "$name" "$value"\r\n';

/// App density 1..5 → `^MD` darkness offset −10..+10.
int zplDarkness(int density) => (density.clamp(1, 5) - 3) * 5;

/// One print job for all [copies]: [bmp] centred on the label, as `^GFA` hex.
String zplLabelJob(LabelBitmap bmp, {required int copies, required int density, required int shiftDots}) {
  final rowBytes = (bmp.width + 7) ~/ 8;
  final total = rowBytes * bmp.height;
  final hex = StringBuffer();
  for (final row in bmp.rows) {
    for (var i = 0; i < rowBytes; i++) {
      final v = i < row.length ? row[i] : 0;
      hex.write(v.toRadixString(16).padLeft(2, '0').toUpperCase());
    }
  }
  final x = ((zplLabelWidth - bmp.width) ~/ 2).clamp(0, zplLabelWidth);
  return '^XA^MNY^PW$zplLabelWidth^LL$zplLabelHeight^LS$shiftDots^MD${zplDarkness(density)}'
      '^PQ${copies.clamp(1, 99)}'
      '^FO$x,0^GFA,$total,$total,$rowBytes,$hex^FS^XZ';
}
