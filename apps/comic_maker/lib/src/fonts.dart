/// The pixel fonts (SIL OFL 1.1, copied with their licences from
/// packages/pokeville: Pixelify Sans and DotGothic16) turned into crisp
/// bitmaps. Both are drawn on a pixel grid inside the font; drawing each
/// letter big and sampling the middle of every grid square gives exactly
/// the designer's pixels, with no blur.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'glyphs.dart';

class PixelFontSpec {
  const PixelFontSpec({
    required this.id,
    required this.label,
    required this.family,
    required this.unitsPerPixel,
    required this.originX,
    required this.originY,
    required this.above,
    required this.below,
    required this.lineHeight,
  });

  final String id, label, family;

  /// Font units (of 1000 per em) per design pixel, and where the grid
  /// starts (x from the pen, y from the baseline, in font units).
  final double unitsPerPixel, originX, originY;

  /// Rows above / below the baseline that are sampled.
  final int above, below;
  final int lineHeight;
}

const pixelFonts = [
  PixelFontSpec(
    id: 'pixelify',
    label: 'Pixelify Sans',
    family: 'PixelifySans',
    unitsPerPixel: 1000 / 11,
    originX: 60,
    originY: -12,
    above: 8,
    below: 2,
    lineHeight: 11,
  ),
  PixelFontSpec(
    id: 'dotgothic',
    label: 'DotGothic16',
    family: 'DotGothic16',
    unitsPerPixel: 62.5,
    originX: 28,
    originY: -28,
    above: 14,
    below: 3,
    lineHeight: 17,
  ),
];

PixelFontSpec fontSpec(String id) =>
    pixelFonts.firstWhere((f) => f.id == id, orElse: () => pixelFonts.first);

/// Printable ASCII and Latin-1 letters: drawn up front.
final _starter = [
  for (var c = 0x21; c < 0x7F; c++) c,
  for (var c = 0xC0; c <= 0xFF; c++) c,
  0x2026,
  0x2019,
  0x201C,
  0x201D,
  0x2014,
  0x2665,
  0x266A,
];

/// Every pixel font, sampled on demand. Listeners hear when new letters
/// are ready.
class FontBank extends ChangeNotifier {
  final Map<String, GlyphFont> fonts = {
    for (final s in pixelFonts)
      s.id: GlyphFont(id: s.id, lineHeight: s.lineHeight, spaceAdvance: 4),
  };
  final _busy = <String, Set<int>>{};

  /// Draws the usual letters of every font.
  Future<void> warmUp() async {
    for (final s in pixelFonts) {
      await ensure(s.id, _starter);
    }
  }

  /// Makes sure [runes] of font [id] exist (async; notifies when done).
  Future<void> ensure(String id, Iterable<int> runes) async {
    final font = fonts[id];
    if (font == null) return;
    final busy = _busy.putIfAbsent(id, () => {});
    final missing = {
      for (final r in runes)
        if (r > 0x20 && !font.glyphs.containsKey(r) && !busy.contains(r)) r,
    };
    if (missing.isEmpty) return;
    busy.addAll(missing);
    try {
      final spec = fontSpec(id);
      final made = await sampleGlyphs(spec, missing.toList());
      fonts[id] = GlyphFont(
        id: id,
        lineHeight: spec.lineHeight,
        spaceAdvance: made.space,
        glyphs: {...fonts[id]!.glyphs, ...made.glyphs},
      );
    } finally {
      busy.removeAll(missing);
    }
    notifyListeners();
  }

  /// Letters of every lettering in use, so typing new ones draws them.
  void need(Iterable<(String, String)> texts) {
    final by = <String, Set<int>>{};
    for (final (id, t) in texts) {
      by.putIfAbsent(id, () => {}).addAll(t.runes);
    }
    for (final e in by.entries) {
      final f = fonts[e.key];
      if (f == null) continue;
      if (e.value.any((r) => r > 0x20 && !f.glyphs.containsKey(r))) {
        unawaited(ensure(e.key, e.value));
      }
    }
  }
}

/// Samples [runes] of [spec]'s font. Needs the font registered with the
/// engine (pubspec fonts, or FontLoader in tests).
Future<({Map<int, Glyph> glyphs, int space})> sampleGlyphs(
  PixelFontSpec spec,
  List<int> runes,
) async {
  const k = 8; // screen pixels per font pixel while sampling
  final size = k * 1000 / spec.unitsPerPixel;
  final unit = size / 1000; // screen pixels per font unit
  final rows = spec.above + spec.below;
  final cellH = ((rows + 4) * k).ceil();

  ui.Paragraph para(String t) {
    final b =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontFamily: spec.family,
              fontSize: size,
              height: 1,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: const ui.Color(0xFF000000),
              fontFamily: spec.family,
              fontSize: size,
            ),
          )
          ..addText(t);
    return b.build()..layout(const ui.ParagraphConstraints(width: 1e6));
  }

  final space = (para(' ').maxIntrinsicWidth / k).round().clamp(1, 32);
  final paras = <ui.Paragraph>[];
  final advances = <int>[];
  for (final r in runes) {
    final p = para(String.fromCharCode(r));
    paras.add(p);
    advances.add((p.maxIntrinsicWidth / k).round().clamp(1, 64));
  }
  final out = <int, Glyph>{};
  // Draw in batches on one picture: each letter in its own cell.
  const perRow = 16, batch = 128;
  for (var b0 = 0; b0 < runes.length; b0 += batch) {
    final n = (runes.length - b0).clamp(0, batch);
    var cellW = 0;
    for (var i = 0; i < n; i++) {
      final w = paras[b0 + i].maxIntrinsicWidth.ceil() + 2 * k;
      if (w > cellW) cellW = w;
    }
    final gridRows = (n / perRow).ceil();
    final w = cellW * perRow, h = cellH * gridRows;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    // Baseline of each cell sits spec.above + 2 rows down.
    final baseY = (spec.above + 2) * k.toDouble();
    for (var i = 0; i < n; i++) {
      final p = paras[b0 + i];
      final ox = (i % perRow) * cellW.toDouble();
      final oy = (i ~/ perRow) * cellH.toDouble();
      canvas.drawParagraph(p, ui.Offset(ox, oy + baseY - p.alphabeticBaseline));
    }
    final image = await rec.endRecording().toImage(w, h);
    final data = await image.toByteData();
    image.dispose();
    if (data == null) continue;
    for (var i = 0; i < n; i++) {
      final adv = advances[b0 + i];
      final gw = adv;
      final bits = Uint8List(gw * rows);
      final ox = (i % perRow) * cellW, oy = (i ~/ perRow) * cellH;
      for (var row = 0; row < rows; row++) {
        // Grid row counted up from the baseline.
        final j = spec.above - 1 - row;
        final sy =
            (oy +
                    baseY -
                    (spec.originY + spec.unitsPerPixel * (j + 0.5)) * unit)
                .floor();
        for (var col = 0; col < gw; col++) {
          final sx =
              (ox + (spec.originX + spec.unitsPerPixel * (col + 0.5)) * unit)
                  .floor();
          if (sx < 0 || sy < 0 || sx >= w || sy >= h) continue;
          final a = data.getUint8((sy * w + sx) * 4 + 3);
          if (a >= 128) bits[row * gw + col] = 1;
        }
      }
      out[runes[b0 + i]] = Glyph(gw, rows, adv, bits);
    }
  }
  return (glyphs: out, space: space);
}
