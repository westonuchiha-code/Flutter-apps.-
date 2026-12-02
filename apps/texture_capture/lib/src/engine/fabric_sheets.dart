// Sheets and garment previews for the Fabric Lab (pure Dart).
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pixel_kit/pixel_kit.dart' as pk;

import 'fabric_lab.dart';
import 'pic.dart';

const skin = 0xFFD9A07A;

/// A flat garment: a mask drawn with pixel_kit (1 = cloth, 3 = rib trim).
class Garment {
  Garment(this.name, this.w, this.h, this.mask);
  final String name;
  final int w, h;
  final Uint32List mask;

  /// Front of a tee, 46×40 texels (about the size of a character's torso
  /// seen at 40–60 px tall).
  static Garment tee() {
    const w = 46, h = 40;
    final m = Uint32List(w * h);
    final c = pk.Canvas(m, w, h);
    c.rect(11, 8, 34, 39, 1, filled: true);
    for (var y = 7; y <= 18; y++) {
      final xl = 2 + ((y - 7) * 0.55).floor();
      c.line(xl, y, 11, y, 1);
      c.line(45 - xl, y, 34, y, 1);
    }
    c.line(10, 7, 35, 7, 1);
    c.ellipse(16, 2, 29, 13, 3, filled: true);
    c.ellipse(18, 3, 27, 10, 0, filled: true);
    return Garment('tee', w, h, m);
  }

  /// Trousers, 30×50 texels.
  static Garment trousers() {
    const w = 30, h = 50;
    final m = Uint32List(w * h);
    final c = pk.Canvas(m, w, h);
    c.rect(2, 4, 27, 17, 1, filled: true);
    c.rect(2, 17, 13, 49, 1, filled: true);
    c.rect(16, 17, 27, 49, 1, filled: true);
    c.rect(2, 1, 27, 4, 3, filled: true);
    return Garment('trousers', w, h, m);
  }
}

/// [tile] laid over [g] 1 texel to 1 pixel, lightly shaded, outlined.
/// [panel] centres the tile on the garment (for tiles with a seam/stripe).
/// Holes (alpha 0 in the tile) show skin.
Pic dress(Garment g, Pic tile, {bool panel = false}) {
  final out = Pic(g.w, g.h);
  final n = tile.width;
  final ox = panel ? (g.w ~/ 2 - n ~/ 2) : 0;
  for (var y = 0; y < g.h; y++) {
    for (var x = 0; x < g.w; x++) {
      final k = g.mask[y * g.w + x];
      if (k == 0) continue;
      var c = tile.px[(y % n) * n + (((x - ox) % n) + n) % n];
      if ((c >> 24) == 0) c = skin;
      var f = 1.0 - 0.1 * (x / g.w - 0.35).abs() * 2 + 0.05 * (1 - y / g.h);
      if (k == 3) f *= 0.82;
      final edge =
          x == 0 ||
          y == 0 ||
          x == g.w - 1 ||
          y == g.h - 1 ||
          g.mask[y * g.w + x - 1] == 0 ||
          g.mask[y * g.w + x + 1] == 0 ||
          g.mask[(y - 1) * g.w + x] == 0 ||
          g.mask[(y + 1) * g.w + x] == 0;
      out.px[y * g.w + x] = mulC(c, edge ? f * 0.5 : f);
    }
  }
  return out;
}

/// Drop the alpha-0 pixels of [p] over [bg].
Pic flatten(Pic p, int bg) {
  final o = Pic(p.width, p.height);
  for (var i = 0; i < p.px.length; i++) {
    o.px[i] = (p.px[i] >> 24) == 0 ? bg : p.px[i];
  }
  return o;
}

Pic scaleNearest(Pic p, int k) {
  if (k == 1) return p;
  final o = Pic(p.width * k, p.height * k);
  for (var y = 0; y < o.height; y++) {
    for (var x = 0; x < o.width; x++) {
      o.px[y * o.width + x] = p.px[(y ~/ k) * p.width + x ~/ k];
    }
  }
  return o;
}

/// A tile repeated [reps]×[reps].
Pic repeatTile(Pic p, int reps) {
  final o = Pic(p.width * reps, p.height * reps);
  for (var y = 0; y < o.height; y++) {
    for (var x = 0; x < o.width; x++) {
      o.px[y * o.width + x] = p.px[(y % p.height) * p.width + x % p.width];
    }
  }
  return o;
}

Uint8List encodePng(Pic p) {
  final im = img.Image.fromBytes(
    width: p.width,
    height: p.height,
    bytes: Uint8List.fromList(p.bgraBytes).buffer,
    numChannels: 4,
    order: img.ChannelOrder.bgra,
  );
  return Uint8List.fromList(img.encodePng(im));
}

/// A canvas to lay sheets out on.
class Sheet {
  Sheet(int w, int h, {this.bg = 0xFF1D1F24}) : pic = Pic(w, h) {
    pic.px.fillRange(0, pic.px.length, bg);
  }

  final Pic pic;
  final int bg;
  int get width => pic.width;
  int get height => pic.height;

  /// Draws [p] at (x, y), nearest-scaled by [k]. Transparent pixels show
  /// a checker unless [flat].
  void blit(Pic p, int x, int y, {int k = 1, bool checker = true}) {
    for (var yy = 0; yy < p.height * k; yy++) {
      final py = y + yy;
      if (py < 0 || py >= height) continue;
      for (var xx = 0; xx < p.width * k; xx++) {
        final px = x + xx;
        if (px < 0 || px >= width) continue;
        var c = p.px[(yy ~/ k) * p.width + xx ~/ k];
        if ((c >> 24) == 0) {
          if (!checker) continue;
          c = ((xx ~/ 4 + yy ~/ 4) & 1) == 0 ? 0xFF5A5C64 : 0xFF484A52;
        }
        pic.px[py * width + px] = c;
      }
    }
  }

  void frame(int x, int y, int w, int h, int c) {
    for (var i = 0; i < w; i++) {
      for (final yy in [y, y + h - 1]) {
        if (yy >= 0 && yy < height && x + i < width) {
          pic.px[yy * width + x + i] = c;
        }
      }
    }
    for (var j = 0; j < h; j++) {
      for (final xx in [x, x + w - 1]) {
        if (xx >= 0 && xx < width && y + j < height) {
          pic.px[(y + j) * width + xx] = c;
        }
      }
    }
  }

  void fillRect(int x, int y, int w, int h, int c) {
    for (var j = math.max(0, y); j < math.min(height, y + h); j++) {
      for (var i = math.max(0, x); i < math.min(width, x + w); i++) {
        pic.px[j * width + i] = c;
      }
    }
  }

  void text(
    String s,
    int x,
    int y, {
    int color = 0xFFE8E8EC,
    bool big = false,
  }) {
    final font = big ? img.arial24 : img.arial14;
    final w = s.length * (big ? 14 : 8) + 8, h = big ? 30 : 18;
    final t = img.Image(width: w, height: h, numChannels: 4);
    img.drawString(
      t,
      s,
      font: font,
      x: 0,
      y: 0,
      color: img.ColorRgba8(rOf(color), gOf(color), bOf(color), 255),
    );
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        final p = t.getPixel(i, j);
        final a = p.a / 255;
        if (a <= 0) continue;
        final px = x + i, py = y + j;
        if (px < 0 || py < 0 || px >= width || py >= height) continue;
        final o = pic.px[py * width + px];
        pic.px[py * width + px] = rgbD(
          rOf(o) + (rOf(color) - rOf(o)) * a,
          gOf(o) + (gOf(color) - gOf(o)) * a,
          bOf(o) + (bOf(color) - bOf(o)) * a,
        );
      }
    }
  }

  /// A row of palette swatches.
  void swatches(List<int> cs, int x, int y, int w, int h) {
    for (var i = 0; i < cs.length; i++) {
      fillRect(x + i * w, y, w, h, cs[i]);
    }
  }
}
