/// Pixel fonts as plain bitmaps (pure Dart, so pages render in a background
/// isolate). fonts.dart samples the shipped OFL pixel fonts into these.
library;

import 'dart:typed_data';

/// One character: [width]×[height] bits (1 = ink), drawn from the line's
/// top; [advance] is how far the pen moves.
class Glyph {
  const Glyph(this.width, this.height, this.advance, this.bits);
  final int width, height, advance;
  final Uint8List bits;

  bool at(int x, int y) => bits[y * width + x] == 1;
}

/// A pixel font at its native size (1 font pixel = 1 page pixel).
class GlyphFont {
  GlyphFont({
    required this.id,
    required this.lineHeight,
    required this.spaceAdvance,
    Map<int, Glyph>? glyphs,
  }) : glyphs = glyphs ?? {};

  final String id;

  /// Distance between lines (font pixels).
  final int lineHeight;
  final int spaceAdvance;
  final Map<int, Glyph> glyphs;

  int advanceOf(int rune) =>
      rune == 0x20 ? spaceAdvance : (glyphs[rune]?.advance ?? spaceAdvance);

  /// Width of [text] in font pixels (without the trailing gap).
  int measure(String text) {
    var w = 0, last = 0;
    for (final r in text.runes) {
      final g = glyphs[r];
      final a = advanceOf(r);
      last = g == null ? 0 : a - g.width;
      w += a;
    }
    return w == 0 ? 0 : w - last.clamp(0, w);
  }
}

/// Lines of [text] wrapped at [maxWidth] page pixels for [font] drawn
/// [scale] times bigger. Words longer than a line are split. Line breaks
/// the user typed are kept.
List<String> wrapText(String text, GlyphFont font, int scale, int maxWidth) {
  final limit = (maxWidth / scale).floor().clamp(1, 1 << 30);
  final out = <String>[];
  for (final para in text.split('\n')) {
    var line = '';
    for (final word in para.split(' ')) {
      if (word.isEmpty) {
        if (line.isNotEmpty) line += ' ';
        continue;
      }
      final cand = line.isEmpty ? word : '$line $word';
      if (font.measure(cand) <= limit) {
        line = cand;
        continue;
      }
      if (line.isNotEmpty) out.add(line.trimRight());
      // A word wider than the line: break it by letters.
      var w = word;
      while (font.measure(w) > limit && w.runes.length > 1) {
        var cut = w.runes.length - 1;
        while (cut > 1 &&
            font.measure(String.fromCharCodes(w.runes.take(cut))) > limit) {
          cut--;
        }
        out.add(String.fromCharCodes(w.runes.take(cut)));
        w = String.fromCharCodes(w.runes.skip(cut));
      }
      line = w;
    }
    out.add(line.trimRight());
  }
  return out;
}

/// Size of wrapped [lines] in page pixels.
(int, int) textBlockSize(List<String> lines, GlyphFont font, int scale) {
  var w = 0;
  for (final l in lines) {
    final m = font.measure(l);
    if (m > w) w = m;
  }
  return (w * scale, lines.length * font.lineHeight * scale);
}

/// Width of [line] in font pixels when drawn bold: every letter is one
/// pixel wider and one pixel further along, so letters set one pixel apart
/// (most pixel fonts) never run together.
int boldWidth(GlyphFont font, String line) {
  final n = line.runes.length;
  return n == 0 ? 0 : font.measure(line) + n;
}

/// Size of wrapped [lines] drawn bold, in page pixels.
(int, int) boldBlockSize(List<String> lines, GlyphFont font, int scale) {
  var w = 0;
  for (final l in lines) {
    final m = boldWidth(font, l);
    if (m > w) w = m;
  }
  return (w * scale, lines.length * font.lineHeight * scale);
}

/// Calls [plot] for every ink pixel of [lines] laid out centred inside a
/// block whose top-left is ([x0], [y0]) and width [blockW] (page pixels).
/// [bold] thickens strokes by one font pixel (and spaces letters one
/// pixel further apart, see [boldWidth]).
void forEachInkPixel(
  List<String> lines,
  GlyphFont font,
  int scale,
  int x0,
  int y0,
  int blockW,
  void Function(int x, int y) plot, {
  bool bold = false,
}) {
  for (var li = 0; li < lines.length; li++) {
    final line = lines[li];
    final lw = (bold ? boldWidth(font, line) : font.measure(line)) * scale;
    var pen = x0 + (blockW - lw) ~/ 2;
    final top = y0 + li * font.lineHeight * scale;
    for (final r in line.runes) {
      final g = font.glyphs[r];
      if (g != null) {
        for (var gy = 0; gy < g.height; gy++) {
          for (var gx = 0; gx < g.width + (bold ? 1 : 0); gx++) {
            final on =
                (gx < g.width && g.at(gx, gy)) ||
                (bold && gx > 0 && g.at(gx - 1, gy));
            if (!on) continue;
            for (var sy = 0; sy < scale; sy++) {
              for (var sx = 0; sx < scale; sx++) {
                plot(pen + gx * scale + sx, top + gy * scale + sy);
              }
            }
          }
        }
      }
      pen += (font.advanceOf(r) + (bold ? 1 : 0)) * scale;
    }
  }
}

/// A plain blocky font for tests and as a stand-in before the real fonts
/// are ready: every letter is a filled box with a gap.
GlyphFont boxFont({
  String id = 'box',
  int w = 4,
  int h = 6,
  String chars = '',
}) {
  final f = GlyphFont(id: id, lineHeight: h + 2, spaceAdvance: w ~/ 2 + 1);
  final set = chars.isEmpty
      ? [for (var c = 0x21; c < 0x7F; c++) c]
      : chars.runes.toList();
  for (final c in set) {
    final bits = Uint8List(w * h)..fillRange(0, w * h, 1);
    f.glyphs[c] = Glyph(w, h, w + 1, bits);
  }
  return f;
}
