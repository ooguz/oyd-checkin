// Port of ooguz/niimbot-printer renderer.py (render_name_label): word wrap,
// centred lines, shrink-to-fit in 2 px steps down to 8, 32 px bottom guard band.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../printer/raster.dart';

/// Extra blank band at the bottom: printers often clip the last rows.
const int bottomSafePx = 32;

class LabelSpec {
  const LabelSpec({
    this.width = 384,
    this.height = 240,
    this.fontSize = 36,
    this.bold = false,
    this.margin = 8,
  });

  final int width;
  final int height;
  final double fontSize;
  final bool bold;
  final int margin;
}

class RenderedLabel {
  const RenderedLabel(this.bitmap, this.fontSize);
  final LabelBitmap bitmap;
  final double fontSize;
}

TextStyle _style(double size, bool bold) => TextStyle(
      fontFamily: 'Bitter',
      fontSize: size,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      fontVariations: [ui.FontVariation.weight(bold ? 800 : 600)],
      color: const Color(0xFF000000),
      height: 1.0,
    );

TextPainter _painter(String s, TextStyle st) =>
    TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr)..layout();

List<String> _wrap(String text, TextStyle st, double maxWidth) {
  final lines = <String>[];
  for (final raw in text.trim().split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      lines.add('');
      continue;
    }
    var current = <String>[];
    for (final word in line.split(RegExp(r'\s+'))) {
      final trial = [...current, word].join(' ');
      if (current.isEmpty || _painter(trial, st).width <= maxWidth) {
        current.add(word);
      } else {
        lines.add(current.join(' '));
        current = [word];
      }
    }
    if (current.isNotEmpty) lines.add(current.join(' '));
  }
  return lines.isEmpty ? [''] : lines;
}

class _Attempt {
  _Attempt(this.rgba, this.fits);
  final Uint8List rgba;
  final bool fits;
}

Future<_Attempt> _draw(String text, LabelSpec spec, double size, {bool force = false}) async {
  final w = spec.width, h = spec.height, m = spec.margin;
  final innerW = (w - 2 * m).toDouble();
  final usableH = math.max(1, h - 2 * m - bottomSafePx).toDouble();
  final st = _style(size, spec.bold);
  final lines = _wrap(text, st, innerW);
  final gap = math.max(2, size ~/ 12).toDouble();
  final painters = [for (final l in lines) l.isEmpty ? null : _painter(l, st)];
  final heights = [for (final p in painters) p?.height ?? gap];
  final widths = [for (final p in painters) p?.width ?? 0.0];
  final totalH = heights.fold<double>(0, (a, b) => a + b) + gap * (lines.length - 1);
  final maxW = widths.fold<double>(0, math.max);
  if (!force && (totalH > usableH || maxW > innerW)) {
    return _Attempt(Uint8List(0), false);
  }

  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF));
  var y = m + (usableH - math.min(totalH, usableH)) / 2;
  for (var i = 0; i < lines.length; i++) {
    final p = painters[i];
    if (p != null) p.paint(canvas, Offset(m + (innerW - widths[i]) / 2, y));
    y += heights[i] + gap;
  }
  final img = await rec.endRecording().toImage(w, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  img.dispose();
  final rgba = data!.buffer.asUint8List();
  if (force) return _Attempt(rgba, true);

  // Reject if ink reaches into the bottom guard band (descenders: g, j, ş, ğ).
  for (var yy = h - bottomSafePx; yy < h; yy++) {
    for (var xx = 0; xx < w; xx++) {
      if (_dark(rgba, (yy * w + xx) * 4)) return _Attempt(rgba, false);
    }
  }
  return _Attempt(rgba, true);
}

bool _dark(Uint8List rgba, int i) =>
    (rgba[i] * 299 + rgba[i + 1] * 587 + rgba[i + 2] * 114) ~/ 1000 < 128;

LabelBitmap _toBitmap(Uint8List rgba, int w, int h) {
  final rows = List.generate(h, (_) => Uint8List(w ~/ 8));
  for (var y = 0; y < h; y++) {
    final row = rows[y];
    for (var x = 0; x < w; x++) {
      if (_dark(rgba, (y * w + x) * 4)) row[x >> 3] |= 0x80 >> (x & 7);
    }
  }
  return LabelBitmap(w, h, rows);
}

/// White background, black centred text, 1-bit. See spec §7.8.
Future<RenderedLabel> renderLabel(String text, LabelSpec spec) async {
  if (spec.width % 8 != 0) throw ArgumentError('width must be a multiple of 8');
  var size = math.max(8.0, spec.fontSize);
  while (size >= 8) {
    final a = await _draw(text, spec, size);
    if (a.fits) return RenderedLabel(_toBitmap(a.rgba, spec.width, spec.height), size);
    size -= 2;
  }
  final a = await _draw(text, spec, 8, force: true);
  return RenderedLabel(_toBitmap(a.rgba, spec.width, spec.height), 8);
}

/// RGBA image of a bitmap for on-screen preview.
Future<ui.Image> labelPreviewImage(LabelBitmap bmp) {
  final rgba = Uint8List(bmp.width * bmp.height * 4);
  for (var y = 0; y < bmp.height; y++) {
    for (var x = 0; x < bmp.width; x++) {
      final on = (bmp.rows[y][x >> 3] & (0x80 >> (x & 7))) != 0;
      final i = (y * bmp.width + x) * 4;
      final v = on ? 0 : 255;
      rgba[i] = v;
      rgba[i + 1] = v;
      rgba[i + 2] = v;
      rgba[i + 3] = 255;
    }
  }
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, bmp.width, bmp.height, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}
