/// The contact sheet and the flat mock tee the prints are previewed on.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'design.dart';
import 'font.dart';
import 'pen.dart';

/// Cloth colours the prints are tried on.
const cloths = <String, int>{
  'white': 0xEFEEE8,
  'black': 0x2D2C31, // washed black
  'cream': 0xE8DDBF,
};

/// More cloth colours a print can name first in its `bestOn` (the big
/// preview only; the three small ones stay white, black and cream).
const moreCloths = <String, int>{
  'grey': 0xB9B9BD,
  'blue': 0x2F9ED8,
  'orange': 0xF08A3A,
  'navy': 0x232C4A,
  'red': 0xC8352E,
  'green': 0x2F8F5A,
  'pink': 0xF2A0BC,
  'chambray': 0x7C9CC2,
};

int _shade(int c, double t) => lerpC(c, 0xFF000000, t);
int _light(int c, double t) => lerpC(c, 0xFFFFFFFF, t);

/// Draws a flat boxy tee (front or back view) on a 104x92-unit pen.
void drawTee(Pen p, int cloth, {bool back = false}) {
  final shade = _shade(cloth, .16),
      deep = _shade(cloth, .3),
      rib = _shade(cloth, .08);
  final body = poly([
    38,
    6,
    22,
    13,
    3,
    34,
    13,
    46,
    23,
    39,
    23,
    90,
    81,
    90,
    81,
    39,
    91,
    46,
    101,
    34,
    82,
    13,
    66,
    6,
  ]);
  final neckY = back ? 0.0 : 3.0;
  final neck = ellipse(52, 5, 13, neckY + 3);
  p.paint(
    diff(body, neck),
    p.hi
        ? (x, y) {
            // soft shading toward the sides and under the arms
            final edge = ((x - 52).abs() / 50).clamp(0.0, 1.0);
            var c = lerpC(cloth, shade, edge * edge * .9);
            if (y > 38 && (x < 23 || x > 81)) c = lerpC(c, shade, .3);
            return c;
          }
        : (x, y) => (x < 7 || x > 97) ? shade : cloth,
  );
  // sleeve seams and hem
  p.pline(23, 14, 23, 39, shade);
  p.pline(81, 14, 81, 39, shade);
  p.pline(24, 88, 80, 88, shade, lo: 1, hi: 3);
  // collar rib
  p.fill(diff(ellipse(52, 5, 15.5, neckY + 5), neck), rib);
  p.edge(
    ellipse(52, 5, 13, neckY + 3),
    deep,
    px: 1,
    outside: true,
    emptyOnly: false,
  );
  if (!back) {
    // back of the neck visible inside the hole
    p.fill(inter(neck, ellipse(52, 3, 11, 3)), deep);
  }
  if (p.hi) {
    // a few fold lines
    p.ppath([30, 70, 38, 74, 47, 77], shade, hi: 2);
    p.ppath([76, 60, 70, 66, 66, 72], shade, hi: 2);
    p.ppath([10, 36, 17, 40], shade, hi: 2);
  }
}

class Img {
  Img(this.w, this.h, [int fill = 0xFF000000])
    : px = Uint32List(w * h)..fillRange(0, w * h, fill);
  final int w, h;
  final Uint32List px;

  void rect(int x0, int y0, int x1, int y1, int c) {
    for (var y = y0.clamp(0, h); y < y1.clamp(0, h); y++) {
      for (var x = x0.clamp(0, w); x < x1.clamp(0, w); x++) {
        px[y * w + x] = c;
      }
    }
  }

  void checker(int x0, int y0, int x1, int y1, int a, int b, {int cell = 8}) {
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        px[y * w + x] = (((x - x0) ~/ cell) + ((y - y0) ~/ cell)).isEven
            ? a
            : b;
      }
    }
  }

  /// Source over, with [scale] nearest-neighbour; [map] may recolour.
  void blit(
    Uint32List src,
    int sw,
    int sh,
    int dx,
    int dy, {
    int scale = 1,
    int Function(int)? map,
  }) {
    for (var y = 0; y < sh * scale; y++) {
      for (var x = 0; x < sw * scale; x++) {
        var c = src[(y ~/ scale) * sw + (x ~/ scale)];
        if ((c >> 24) == 0) continue;
        if (map != null) c = map(c);
        final X = dx + x, Y = dy + y;
        if (X < 0 || Y < 0 || X >= w || Y >= h) continue;
        px[Y * w + X] = c;
      }
    }
  }

  void text(String t, int x, int y, int c) {
    final b = font3.text(t.toUpperCase().replaceAll('_', ' '));
    for (var j = 0; j < b.h; j++) {
      for (var i = 0; i < b.w; i++) {
        if (b.at(i, j)) {
          rect(x + i * 2, y + j * 2, x + i * 2 + 2, y + j * 2 + 2, c);
        }
      }
    }
  }

  List<int> png() => img.encodePng(_toImage());

  img.Image _toImage() {
    final o = img.Image(width: w, height: h, numChannels: 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final c = px[y * w + x];
        o.setPixelRgba(
          x,
          y,
          (c >> 16) & 255,
          (c >> 8) & 255,
          c & 255,
          c >>> 24,
        );
      }
    }
    return o;
  }
}

/// Recolours a print for [cloth] by each ink's role.
int Function(int) clothMapper(PrintDesign d, int cloth) {
  final cache = <int, int>{};
  return (c) => cache.putIfAbsent(c, () {
    Ink? best;
    var bd = 1 << 30;
    for (final i in d.inks) {
      final a = i.argb;
      final dr = ((a >> 16) & 255) - ((c >> 16) & 255);
      final dg = ((a >> 8) & 255) - ((c >> 8) & 255);
      final db = (a & 255) - (c & 255);
      final dist = dr * dr + dg * dg + db * db;
      if (dist < bd) {
        bd = dist;
        best = i;
      }
    }
    switch (best?.role) {
      case 'cloth':
        return rgbC(cloth);
      case 'cloth_dark':
        return _shade(rgbC(cloth), .22);
      case 'cloth_light':
        return _light(rgbC(cloth), .3);
      case 'contrast':
        final k = rgbC(cloth);
        final lum =
            ((k >> 16) & 255) * .3 + ((k >> 8) & 255) * .59 + (k & 255) * .11;
        return lum > 153 ? 0xFF16182C : c;
      default:
        return c;
    }
  });
}

/// The tee mock at [scale] (1 = PS1 size, 4 = clean) with [print] on it.
Img teeWithPrint(PrintDesign d, Pen print, String cloth, int scale) {
  final cl = rgbC(cloths[cloth] ?? moreCloths[cloth] ?? cloths['white']!);
  final tee = Pen(104 * scale, 92 * scale, scale, {});
  drawTee(tee, cl, back: d.kind == 'back');
  final img = Img(tee.w, tee.h, 0);
  img.blit(tee.buf, tee.w, tee.h, 0, 0);
  if (d.kind == 'tile') {
    // An all-over print: the tile repeated over the whole shirt.
    final map = clothMapper(d, cl);
    for (var y = 0; y < tee.h; y++) {
      for (var x = 0; x < tee.w; x++) {
        if (tee.buf[y * tee.w + x] >> 24 == 0) continue;
        final c = print.buf[(y % print.h) * print.w + x % print.w];
        if (c >> 24 != 0) img.px[y * tee.w + x] = map(c);
      }
    }
    return img;
  }
  final ox = d.kind == 'back' ? 32 : 36, oy = d.kind == 'back' ? 14 : 22;
  img.blit(
    print.buf,
    print.w,
    print.h,
    ox * scale,
    oy * scale,
    map: clothMapper(d, cl),
  );
  return img;
}

/// The whole contact sheet.
Img contactSheet(List<PrintDesign> designs) {
  const colW = 1176, rowH = 392, pad = 12;
  final rows = (designs.length + 1) ~/ 2;
  final sheet = Img(colW * 2 + pad * 3, rows * rowH + pad, 0xFF55555E);
  for (var n = 0; n < designs.length; n++) {
    final d = designs[n];
    final x0 = pad + (n % 2) * (colW + pad), y0 = pad + (n ~/ 2) * rowH;
    sheet.rect(x0 - 4, y0 - 4, x0 + colW + 4, y0 + rowH - 4, 0xFF4A4A52);
    sheet.text('${d.id}  ${d.width}X${d.height}', x0, y0, 0xFFFFFFFF);
    final lo = d.render(clean: false), hi = d.render(clean: true);
    final n1 = lo.pixels().where((c) => c >> 24 != 0).toSet().length;
    final n2 = hi.pixels().where((c) => c >> 24 != 0).toSet().length;
    sheet.text(
      'PS1 $n1 COL  CLEAN $n2 COL  BEST ON ${d.bestOn.join(" ")}',
      x0 + 330,
      y0,
      0xFFC8D8FF,
    );
    final ty = y0 + 20;
    // palette swatches
    var sx = x0;
    for (final i in d.inks) {
      sheet.rect(sx, ty + 372 - 24, sx + 8, ty + 372 - 16, i.argb);
      if (i.role != 'ink')
        sheet.rect(sx, ty + 372 - 14, sx + 8, ty + 372 - 12, 0xFFFFFF00);
      sx += 10;
    }
    var x = x0;
    // 1:1 and 4x and clean on a checker
    sheet.checker(x, ty, x + 40, ty + 40, 0xFF8C8C94, 0xFF7C7C84, cell: 4);
    sheet.blit(lo.buf, lo.w, lo.h, x, ty);
    x += 52;
    sheet.checker(x, ty, x + 160, ty + 160, 0xFF8C8C94, 0xFF7C7C84, cell: 16);
    sheet.blit(lo.buf, lo.w, lo.h, x, ty, scale: 4);
    x += 172;
    sheet.checker(x, ty, x + 160, ty + 160, 0xFF8C8C94, 0xFF7C7C84, cell: 16);
    sheet.blit(hi.buf, hi.w, hi.h, x, ty);
    x += 172;
    // the three tees at 1:1
    var ty2 = ty;
    for (final c in cloths.keys) {
      final t = teeWithPrint(d, lo, c, 1);
      sheet.blit(t.px, t.w, t.h, x, ty2);
      x += 108;
    }
    // the clean tee at 4x on the cloth it was drawn for
    final t4 = teeWithPrint(d, hi, d.bestOn.first, 4);
    // shrink: the sheet shows it at 4x, so it needs 416x368
    sheet.blit(t4.px, t4.w, t4.h, x0 + colW - 416, ty);
  }
  return sheet;
}
