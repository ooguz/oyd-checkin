import 'dart:typed_data';

import 'b1_commands.dart';
import 'packet.dart';

/// A 1-bit label image: [rows] has [height] entries of `width / 8` bytes,
/// MSB-first, 1 = black.
class LabelBitmap {
  LabelBitmap(this.width, this.height, this.rows) {
    if (width <= 0 || width % 8 != 0 || width > 400) {
      throw ArgumentError('Label width must be a multiple of 8 and at most 400 (got $width)');
    }
    if (rows.length != height) {
      throw ArgumentError('Expected $height rows, got ${rows.length}');
    }
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].length != width ~/ 8) {
        throw ArgumentError('Row $i: expected ${width ~/ 8} bytes, got ${rows[i].length}');
      }
    }
  }

  final int width;
  final int height;
  final List<Uint8List> rows;

  static bool _blank(Uint8List r) => r.every((b) => b == 0);

  static bool _same(Uint8List a, Uint8List b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Encodes rows as 0x84 (blank run) and 0x85 (bitmap row + repeat) packets;
  /// runs are capped at 255 rows.
  List<NiimbotPacket> toRowPackets() {
    final out = <NiimbotPacket>[];
    var y = 0;
    while (y < height) {
      final r = rows[y];
      final blank = _blank(r);
      var n = 1;
      while (y + n < height && n < 255) {
        final next = rows[y + n];
        if (blank ? !_blank(next) : !_same(r, next)) break;
        n++;
      }
      out.add(blank ? B1Commands.emptyRows(y, n) : B1Commands.bitmapRow(y, n, r));
      y += n;
    }
    return out;
  }
}
