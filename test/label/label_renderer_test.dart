import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/label/label_renderer.dart';
import 'package:oyd_checkin/printer/raster.dart';

Future<void> loadBitter() async {
  final bytes = File('assets/fonts/Bitter-wght.ttf').readAsBytesSync();
  final loader = FontLoader('Bitter')..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

bool ink(LabelBitmap b, int x, int y) => (b.rows[y][x >> 3] & (0x80 >> (x & 7))) != 0;

/// [minX, minY, maxX, maxY] of black pixels, or null.
List<int>? extents(LabelBitmap b) {
  int minX = b.width, minY = b.height, maxX = -1, maxY = -1;
  for (var y = 0; y < b.height; y++) {
    for (var x = 0; x < b.width; x++) {
      if (ink(b, x, y)) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  return maxX < 0 ? null : [minX, minY, maxX, maxY];
}

List<bool> inkRows(LabelBitmap b) => [for (final r in b.rows) r.any((v) => v != 0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBitter);

  test('bitmap has spec size and 48-byte rows', () async {
    final r = await renderLabel('Ada Lovelace', const LabelSpec());
    expect(r.bitmap.width, 384);
    expect(r.bitmap.height, 240);
    expect(r.bitmap.rows, hasLength(240));
    expect(r.bitmap.rows.every((row) => row.length == 48), isTrue);
  });

  test('short name renders at requested size and is centered', () async {
    final r = await renderLabel('Ada', const LabelSpec());
    expect(r.fontSize, 36);
    final e = extents(r.bitmap)!;
    final left = e[0];
    final right = 383 - e[2];
    expect((left - right).abs(), lessThanOrEqualTo(2));
  });

  test('long name shrinks and keeps bottom safe band blank', () async {
    final r = await renderLabel(
        'Ünal Çağlar Şişmanoğlu-Yılmazgüllerbaşoğlu Kemalpaşazade Ünal Çağlar Şişmanoğlu',
        const LabelSpec());
    expect(r.fontSize, lessThan(36));
    final rows = inkRows(r.bitmap);
    expect(rows.sublist(240 - 32).any((x) => x), isFalse);
    final e = extents(r.bitmap)!;
    expect(e[0], greaterThanOrEqualTo(8));
    expect(e[2], lessThanOrEqualTo(383 - 8));
  });

  test('multi-line text keeps both lines', () async {
    final r = await renderLabel('Ada\nLovelace', const LabelSpec());
    final rows = inkRows(r.bitmap);
    var bands = 0;
    for (var y = 0; y < rows.length; y++) {
      if (rows[y] && (y == 0 || !rows[y - 1])) bands++;
    }
    expect(bands, 2);
  });

  test('turkish glyphs produce ink', () async {
    final r = await renderLabel('ŞĞİı', const LabelSpec());
    expect(extents(r.bitmap), isNotNull);
  });

  test('bold renders heavier than regular', () async {
    int count(LabelBitmap b) =>
        b.rows.fold(0, (s, r) => s + r.fold(0, (t, v) => t + v.toRadixString(2).replaceAll('0', '').length));
    final reg = await renderLabel('Ada Lovelace', const LabelSpec());
    final bold = await renderLabel('Ada Lovelace', const LabelSpec(bold: true));
    expect(count(bold.bitmap), greaterThan(count(reg.bitmap)));
  });

  testWidgets('golden: Ada Lovelace', (tester) async {
    final img = await tester.runAsync(() async {
      final r = await renderLabel('Ada Lovelace', const LabelSpec());
      return labelPreviewImage(r.bitmap);
    });
    await expectLater(img!, matchesGoldenFile('goldens/ada.png'));
  },
      // The golden is generated on Linux (CI); macOS rasterizes glyph edges
      // slightly differently (~0.5% pixel diff), so compare only on Linux.
      skip: !Platform.isLinux);
}
