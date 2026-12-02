import 'dart:math' as math;
import 'dart:typed_data';

import 'body.dart';
import 'mesh.dart';
import 'painter.dart';
import 'spec.dart';

/// Paints the body page of [s] ([scale] device pixels per PS1 texel).
Uint32List paintBody(FacetSpec s, int scale) {
  final p = Painter(Tex.page, scale);
  final c = s.palette;
  p
    ..region(const TexRect(0, 0, 128, 128))
    ..fill(c.skin);
  _torso(p, s);
  _arm(p, s);
  _leg(p, s);
  _shoe(p, s);
  _hand(p, s);
  _neck(p, s);
  _hair(p, s);
  if (s.hair == HairStyle.bucketHat) _hat(p, s);
  if (scale == 1) p.to15Bit();
  return p.px;
}

/// Shadow down the sides of a tube's picture: [front] is where the front's
/// middle is (0..1 across), the sides a quarter either way.
void _sideShade(
  Painter p,
  double front,
  double y0,
  double y1,
  int shade, {
  double width = 0.09,
  bool inner = false,
  bool both = true,
}) {
  final w = p.w;
  for (final side in [if (both || !inner) -0.25, 0.25]) {
    final cx = ((front + side) % 1) * w, hw = width * w;
    for (final o in [-w, 0.0, w]) {
      p.rect(cx - hw + o, y0, cx + hw + o, y1, shade);
    }
  }
}

void _torso(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  final fx = Tex.torsoFront * w;
  // The hem: the widest ring that has a narrower one just under it.
  var hemY = s.hipsY;
  for (var i = 1; i < s.torso.length; i++) {
    if ((s.torso[i].y - s.torso[i - 1].y).abs() < 0.012) hemY = s.torso[i].y;
  }
  final hem = row(hemY);
  switch (s.top) {
    case TopStyle.cropJacket:
      final waist = row(s.spineY - 0.02);
      // Shorts with a belt, a dark top tucked in.
      p.rect(0, hem, w, h, c.bottom);
      _sideShade(p, Tex.torsoFront, hem, h, c.bottomShade);
      p.rect(0, hem, w, waist, c.under);
      _sideShade(p, Tex.torsoFront, hem, waist, shadeColor(c.under, 0.7));
      p.rect(0, waist, w, waist + 2.2, c.sock);
      p.rect(0, waist + 1.6, w, waist + 2.2, c.sockShade);
      p.rect(fx - 2, waist - 0.3, fx + 2, waist + 2.5, c.accent);
      p.rect(fx - 1, waist + 0.5, fx + 1, waist + 1.7, c.sock);
      // Fly and pockets.
      p.line(fx, waist + 2.5, fx, waist + 8, c.bottomShade);
      for (final d in [-1.0, 1.0]) {
        p.path([
          (fx + d * 5, waist + 2.6),
          (fx + d * 8, waist + 4),
          (fx + d * 10, waist + 7),
        ], c.bottomShade);
      }
      // The jacket: cream, an orange yoke and ribbing, a zip.
      p.rect(0, 0, w, hem, c.top);
      _sideShade(p, Tex.torsoFront, 0, hem, c.topShade);
      final yoke = row(s.chestY + 0.035);
      for (final o in [-w, 0.0, w]) {
        p.poly([
          (o + fx - w * 0.5, 0),
          (o + fx + w * 0.5, 0),
          (o + fx + w * 0.5, yoke - 2),
          (o + fx + w * 0.16, yoke - 1),
          (o + fx, yoke + 2.5),
          (o + fx - w * 0.16, yoke - 1),
          (o + fx - w * 0.5, yoke - 2),
        ], c.accent);
      }
      _sideShade(p, Tex.torsoFront, 0, yoke - 2, c.accentShade);
      p.rect(0, yoke + 3.2, w, yoke + 4.2, c.topShade, dither: 0.5);
      // Collar and hem ribbing.
      p.rect(0, 0, w, 3.4, c.under);
      p.rect(0, hem - 3.4, w, hem, c.under);
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, 0, x + 1, 3.4, shadeColor(c.under, 1.6));
        p.rect(x, hem - 3.4, x + 1, hem, shadeColor(c.under, 1.6));
      }
      p.rect(0, hem - 4.2, w, hem - 3.4, c.topShade);
      // Zip and pull.
      p.rect(fx - 0.6, 0, fx + 0.6, hem, c.line);
      p.rect(fx - 1.4, yoke + 3, fx + 1.4, yoke + 5.4, c.sock);
      // A badge on her left chest.
      p.rect(fx + 5.5, yoke + 2.6, fx + 9.5, yoke + 6.6, c.accent);
      p.rect(fx + 6.5, yoke + 3.6, fx + 8.5, yoke + 5.6, c.sock);
      // On the back: two bold chevrons.
      final bx = ((Tex.torsoFront + 0.5) % 1) * w;
      for (final o in [-w, 0.0, w]) {
        for (final (dy, col) in [(0.0, c.accent), (4.0, c.under)]) {
          p.poly([
            (o + bx - 9, yoke + 1 + dy),
            (o + bx, yoke + 5 + dy),
            (o + bx + 9, yoke + 1 + dy),
            (o + bx + 9, yoke + 3.4 + dy),
            (o + bx, yoke + 7.4 + dy),
            (o + bx - 9, yoke + 3.4 + dy),
          ], col);
        }
      }
      // Shade under the collar.
      p.rect(0, 3.4, w, 4.6, c.accentShade);
      // Under the hem: dark.
      p.rect(0, hem, w, hem + 1.6, c.line);
    case TopStyle.layeredTee:
      // Trousers with a belt under a long, boxy tee.
      p.rect(0, hem, w, h, c.bottom);
      _sideShade(p, Tex.torsoFront, hem, h, c.bottomShade);
      p.line(fx, hem + 2, fx, h, c.bottomShade);
      p.rect(0, 0, w, hem, c.top);
      _sideShade(p, Tex.torsoFront, 0, hem, c.topShade);
      // Folds toward the hem.
      for (final (dx, len) in [
        (-9.0, 7.0),
        (-4.0, 4.0),
        (6.0, 6.0),
        (11.0, 4.0),
      ]) {
        p.line(fx + dx, hem - len - 1, fx + dx + 1.2, hem - 1, c.topShade);
      }
      // A bold chest band and a block on the front.
      final chest = row(s.chestY + 0.01);
      p.rect(0, chest - 3, w, chest + 3.5, c.accent);
      _sideShade(p, Tex.torsoFront, chest - 3, chest + 3.5, c.accentShade);
      p.rect(0, chest + 3.5, w, chest + 4.8, c.sock);
      p.rect(0, chest - 4.3, w, chest - 3, c.sock);
      p.poly([
        (fx - 4.5, chest - 2),
        (fx - 0.5, chest - 2),
        (fx - 2.5, chest + 2.5),
      ], c.sock);
      p.rect(fx + 0.6, chest - 2, fx + 4.6, chest + 2.5, c.sock);
      p.rect(fx + 1.8, chest - 0.8, fx + 3.4, chest + 1.3, c.accent);
      // The under layer at the neck, and the collar rib.
      p.rect(0, 0, w, 2.6, c.under);
      p.rect(0, 2.6, w, 4.2, shadeColor(c.top, 1.12));
      p.rect(0, 4.2, w, 4.9, c.topShade);
      p.rect(0, hem - 1.2, w, hem, c.topShade);
      p.rect(0, hem, w, hem + 1.8, c.line);
      // Belt just under the tee.
      p.rect(0, hem + 1.8, w, hem + 3.6, c.line);
      p.rect(fx - 1.6, hem + 1.6, fx + 1.6, hem + 3.8, c.sockShade);
    case TopStyle.pufferVest:
      p.rect(0, hem, w, h, c.bottom);
      _sideShade(p, Tex.torsoFront, hem, h, c.bottomShade);
      p.line(fx, hem + 2, fx, h, c.bottomShade);
      p.rect(0, 0, w, hem, c.top);
      // Quilted rolls: a dark seam, a light roll under it.
      for (var y = 9.0; y < hem - 2; y += 6.4) {
        p.rect(0, y, w, y + 1, c.topShade);
        p.rect(0, y + 1, w, y + 2.2, shadeColor(c.top, 1.18));
        p.rect(0, y + 4.6, w, y + 6.4, c.topShade, dither: 0.5);
      }
      _sideShade(p, Tex.torsoFront, 6, hem, c.topShade, width: 0.07);
      // The striped sleeves' shirt shows at the arm holes.
      // Collar: tall, with the zip.
      p.rect(0, 0, w, 7, shadeColor(c.top, 1.1));
      p.rect(0, 6.2, w, 7.2, c.topShade);
      p.rect(0, 0, w, 1.4, c.topShade);
      p.rect(fx - 0.7, 0, fx + 0.7, hem, c.line);
      p.rect(fx + 0.7, 0, fx + 1.6, hem, c.sockShade);
      p.rect(fx - 1.6, 8, fx + 1.2, 11, c.accent);
      // A patch.
      p.rect(fx + 5, 14.5, fx + 10, 18.5, c.accent);
      p.rect(fx + 6, 15.5, fx + 9, 17.5, c.line);
      p.rect(0, hem - 1.4, w, hem, c.topShade);
      p.rect(0, hem, w, hem + 1.8, c.line);
  }
  // The very bottom (between the legs) stays dark.
  p.rect(0, h - 1.5, w, h, shadeColor(c.bottomShade, 0.8));
}

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  final fx = Tex.armFront * w, outer = (Tex.armFront - 0.25) * w;
  switch (s.top) {
    case TopStyle.cropJacket:
      p.fill(c.top);
      _sideShade(p, Tex.armFront, 0, h, c.topShade, inner: true, both: false);
      // Orange shoulder, two stripes down the outside.
      p.rect(0, 0, w, 5, c.accent);
      p.rect(0, 5, w, 6, c.topShade);
      for (final o in [-w, 0.0, w]) {
        p.rect(outer - 2.6 + o, 6, outer - 0.9 + o, h, c.accent);
        p.rect(outer + 0.9 + o, 6, outer + 2.6 + o, h, c.accent);
      }
      // Folds at the elbow.
      p.line(fx - 3, h * 0.47, fx + 3, h * 0.5, c.topShade);
      p.line(fx - 2, h * 0.54, fx + 4, h * 0.52, c.topShade);
      // Ribbed cuff.
      p.rect(0, h - 6.5, w, h, c.under);
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, h - 6.5, x + 1, h, shadeColor(c.under, 1.6));
      }
      p.rect(0, h - 7.5, w, h - 6.5, c.topShade);
    case TopStyle.layeredTee:
      // Long striped sleeves under the tee's short ones.
      p.fill(c.under);
      for (var y = 0.0; y < h; y += 4) {
        p.rect(0, y, w, y + 1.6, c.line);
      }
      _sideShade(
        p,
        Tex.armFront,
        0,
        h,
        shadeColor(c.under, 0.72),
        inner: true,
        both: false,
        width: 0.07,
      );
      final sleeve = h * 0.31;
      p.rect(0, 0, w, sleeve, c.top);
      _sideShade(
        p,
        Tex.armFront,
        0,
        sleeve,
        c.topShade,
        inner: true,
        both: false,
      );
      p.rect(0, sleeve - 3.4, w, sleeve - 1.2, c.accent);
      p.rect(0, sleeve - 1.2, w, sleeve, c.sock);
      p.rect(0, sleeve, w, sleeve + 1.8, c.line);
      p.rect(0, h - 3, w, h, c.line);
    case TopStyle.pufferVest:
      // A striped long-sleeve shirt.
      p.fill(c.under);
      for (var y = 2.0; y < h - 4; y += 7) {
        p.rect(0, y, w, y + 3, c.sock);
      }
      _sideShade(
        p,
        Tex.armFront,
        0,
        h,
        shadeColor(c.under, 0.7),
        inner: true,
        both: false,
        width: 0.07,
      );
      p.rect(0, h - 4.5, w, h, shadeColor(c.under, 0.72));
      p.rect(0, h - 5.3, w, h - 4.5, c.line);
  }
  p.rect(0, h - 1.2, w, h, c.line);
}

void _leg(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  final fx = Tex.legFront * w, outer = (Tex.legFront - 0.25) * w;
  // The hem is where two rings share a place along the leg.
  var hemT = 2.0;
  for (var i = 1; i < s.leg.length; i++) {
    if ((s.leg[i].t - s.leg[i - 1].t).abs() < 0.03 && hemT == 2.0) {
      hemT = s.leg[i].t;
    }
  }
  final hem = hemT / 2 * h;
  void skin(double from) {
    p.rect(0, from, w, h, c.skin);
    _sideShade(p, Tex.legFront, from, h, c.skinShade, inner: true, both: false);
    // Knees: a soft mark.
    final knee = h * 0.5;
    if (knee > from + 2) {
      p.rect(fx - 2, knee + 0.6, fx + 2, knee + 1.4, c.skinShade);
    }
  }

  switch (s.legs) {
    case LegStyle.shortsAndSlouchSocks:
      skin(0);
      p.rect(0, 0, w, hem, c.bottom);
      _sideShade(p, Tex.legFront, 0, hem, c.bottomShade);
      p.rect(0, hem - 2.2, w, hem - 1.2, shadeColor(c.bottom, 1.5));
      p.rect(0, hem, w, hem + 1.8, c.line);
      p.rect(0, hem + 1.8, w, hem + 3, c.skinShade);
      // Slouch socks: fat folds.
      final sock = h * 0.76;
      p.rect(0, sock, w, h, c.sock);
      for (var y = sock + 2.2; y < h; y += 3.2) {
        p.rect(0, y, w, y + 1, c.sockShade);
        p.rect(0, y + 1, w, y + 1.6, c.sockShade, dither: 0.5);
      }
      _sideShade(
        p,
        Tex.legFront,
        sock,
        h,
        c.sockShade,
        inner: true,
        both: false,
        width: 0.06,
      );
      p.rect(0, sock - 1, w, sock, c.skinShade);
      p.rect(0, sock, w, sock + 1.8, c.accent);
    case LegStyle.baggyPants:
      p.fill(c.bottom);
      _sideShade(p, Tex.legFront, 0, h, c.bottomShade);
      for (final o in [-w, 0.0, w]) {
        // Side seam and a cargo pocket on the outside.
        p.rect(outer - 0.5 + o, 0, outer + 0.5 + o, h, c.bottomShade);
        p.rect(
          outer - 4.5 + o,
          h * 0.3,
          outer + 4.5 + o,
          h * 0.47,
          shadeColor(c.bottom, 1.16),
        );
        p.rect(
          outer - 4.5 + o,
          h * 0.3,
          outer + 4.5 + o,
          h * 0.34,
          shadeColor(c.bottom, 1.3),
        );
        p.rect(
          outer - 4.5 + o,
          h * 0.34,
          outer + 4.5 + o,
          h * 0.355,
          c.bottomShade,
        );
        p.rect(
          outer - 4.5 + o,
          h * 0.47,
          outer + 4.5 + o,
          h * 0.485,
          c.bottomShade,
        );
      }
      // Folds: behind the knee, stacking at the hem.
      for (final (y, dx) in [
        (0.5, -3.0),
        (0.54, 2.0),
        (0.84, -2.0),
        (0.9, 1.5),
        (0.95, -1.0),
      ]) {
        p.line(fx - 5 + dx, h * y, fx + 5 + dx, h * y + 1.4, c.bottomShade);
        p.line(
          fx - 4 + dx,
          h * y + 1.3,
          fx + 4 + dx,
          h * y + 2.4,
          shadeColor(c.bottom, 1.14),
        );
      }
      p.rect(0, h - 2.6, w, h - 1.8, shadeColor(c.bottom, 1.3));
    case LegStyle.longShorts:
      skin(0);
      p.rect(0, 0, w, hem, c.bottom);
      _sideShade(p, Tex.legFront, 0, hem, c.bottomShade);
      for (final o in [-w, 0.0, w]) {
        p.rect(outer - 2 + o, 0, outer + 2 + o, hem, c.accent);
        p.rect(outer - 0.5 + o, 0, outer + 0.5 + o, hem, c.sock);
      }
      p.rect(0, hem - 3, w, hem - 2, shadeColor(c.bottom, 1.35));
      p.rect(0, hem, w, hem + 2, c.line);
      p.rect(0, hem + 2, w, hem + 3.4, c.skinShade);
      // A plaster on the shin.
      p.rect(fx - 2.6, hem + 6, fx + 2.6, hem + 8.4, 0xFFF2DCC0);
      p.rect(fx - 0.9, hem + 6, fx + 0.9, hem + 8.4, 0xFFD9B894);
      // Sports socks with two stripes.
      final sock = h * 0.8;
      p.rect(0, sock, w, h, c.sock);
      p.rect(0, sock + 1.6, w, sock + 3, c.top);
      p.rect(0, sock + 4.2, w, sock + 5.4, c.under);
      _sideShade(
        p,
        Tex.legFront,
        sock,
        h,
        c.sockShade,
        inner: true,
        both: false,
        width: 0.06,
      );
      p.rect(0, sock - 1, w, sock, c.skinShade);
  }
  p.rect(0, h - 1.2, w, h, c.line);
}

void _shoe(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.shoe);
  final w = p.w, h = p.h;
  final soleRow = h * (1 - s.soleH / (s.shoeH * 1.18));
  p.fill(c.shoe);
  // Shade low on the upper, a lighter toe cap.
  p.rect(0, soleRow - 3, w, soleRow, c.shoeShade);
  p.poly([
    (w * 0.74, soleRow),
    (w * 0.8, soleRow - 5.5),
    (w, soleRow - 6.5),
    (w, soleRow),
  ], shadeColor(c.shoe, 1.12));
  p.line(w * 0.74, soleRow, w * 0.8, soleRow - 5.5, c.shoeShade);
  switch (s.shoes) {
    case ShoeStyle.platform:
      // A bold side flash and heel block.
      p.poly([
        (w * 0.2, soleRow - 1),
        (w * 0.42, soleRow - 9),
        (w * 0.52, soleRow - 9),
        (w * 0.36, soleRow - 1),
      ], c.accent);
      p.poly([
        (w * 0.44, soleRow - 1),
        (w * 0.58, soleRow - 6.5),
        (w * 0.64, soleRow - 6.5),
        (w * 0.54, soleRow - 1),
      ], c.under);
      p.rect(0, 2, w * 0.13, soleRow, c.accent);
    case ShoeStyle.skate:
      p.rect(0, 0, w * 0.5, 5, c.shoeShade);
      p.poly([
        (w * 0.14, soleRow - 2),
        (w * 0.5, soleRow - 7.5),
        (w * 0.7, soleRow - 5),
        (w * 0.7, soleRow - 3.4),
        (w * 0.5, soleRow - 5.4),
        (w * 0.18, soleRow - 0.6),
      ], c.sock);
      p.rect(0, 2, w * 0.1, soleRow, c.under);
    case ShoeStyle.highTop:
      p.rect(0, 0, w * 0.55, 4, c.top);
      p.ellipse(w * 0.3, 8.2, 3.3, 3.3, c.top);
      p.ellipse(w * 0.3, 8.2, 1.7, 1.7, c.shoe);
      p.rect(w * 0.74, soleRow - 6.4, w, soleRow, c.sock);
      p.line(w * 0.74, soleRow, w * 0.8, soleRow - 5.5, c.shoeShade);
  }
  // Laces up the front.
  for (var i = 0; i < 3; i++) {
    final x = w * (0.5 + i * 0.075), y = 3.5 + i * 2.6;
    p.line(x, y, x + 3.2, y + 1.6, c.line, width: 0.9);
  }
  // The sole: a thick slab with a stripe and tread.
  p.rect(0, soleRow, w, h, c.sole);
  p.rect(0, soleRow, w, soleRow + 0.9, c.line);
  p.rect(0, h - 2.2, w, h, shadeColor(c.sole, 0.7));
  if (s.shoes == ShoeStyle.platform) {
    p.rect(0, soleRow + 2.2, w, soleRow + 3.6, c.sock);
  }
  for (var x = 2.0; x < w; x += 4) {
    p.rect(x, h - 2.2, x + 1, h, c.line);
  }
  // Inside the collar.
  p.rect(0, 0, 1.6, 1.6, c.line);
}

void _hand(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.hand);
  final w = p.w, h = p.h;
  p.fill(c.skin);
  // Fingers: three lines, shaded tips.
  p.rect(0, h - 2.4, w, h, c.skinShade);
  for (final x in [w * 0.34, w * 0.5, w * 0.66]) {
    p.rect(x - 0.45, h * 0.52, x + 0.45, h, c.skinShade);
  }
  p.rect(0, h * 0.44, w * 0.8, h * 0.5, c.skinShade, dither: 0.5);
  p.rect(w * 0.84, 0, w, h, c.skinShade, dither: 0.5);
  p.rect(0, 0, w, 1.2, c.skinShade);
}

void _neck(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.neck);
  p.fill(c.skin);
  p.rect(0, 0, p.w, p.h * 0.55, c.skinShade);
  p.rect(0, p.h * 0.55, p.w, p.h * 0.75, c.skinShade, dither: 0.5);
}

void _hair(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.hair);
  final w = p.w, h = p.h;
  p.fill(c.hair);
  final rnd = math.Random(s.name.length * 7 + 3);
  // Toward the tips: deep shade, starting in ragged teeth.
  for (var x = 0.0; x < w; x += 4) {
    final y = h * (0.6 + rnd.nextDouble() * 0.16);
    p.poly([
      (x, y + 3),
      (x + 2, y),
      (x + 4, y + 3),
      (x + 4, h),
      (x, h),
    ], c.hairShade);
  }
  // The shine: a zigzag band.
  final shine = <(double, double)>[];
  final under = <(double, double)>[];
  for (var x = 0.0; x <= w; x += 4) {
    final up = (x / 4).round().isEven;
    shine.add((x, h * (up ? 0.2 : 0.28)));
    under.add((x, h * (up ? 0.3 : 0.36)));
  }
  p.poly([...shine, ...under.reversed], c.hairLight);
  // Strands: a few thin dark and light lines down the length.
  for (var i = 0; i < 8; i++) {
    final x = (i + 0.3 + rnd.nextDouble() * 0.4) * w / 8;
    p.line(
      x,
      h * (0.38 + rnd.nextDouble() * 0.1),
      x,
      h * 0.7,
      c.hairShade,
      width: 0.9,
    );
    p.line(
      x + 3.6,
      h * (0.42 + rnd.nextDouble() * 0.06),
      x + 3.6,
      h * (0.56 + rnd.nextDouble() * 0.08),
      c.hairLight,
      width: 0.9,
    );
  }
  // The roots.
  p.rect(0, 0, w, h * 0.07, c.hairShade);
}

void _hat(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  p.fill(c.accent);
  // Crown panels with seams, a band, a stitched brim, the dark under side.
  for (var k = 0; k < 8; k++) {
    final x = k * w / 8;
    p.rect(x - 0.4, 0, x + 0.4, h * 0.62, c.accentShade);
    p.rect(x + 0.4, h * 0.3, x + w / 16, h * 0.62, c.accentShade, dither: 0.25);
  }
  p.rect(0, h * 0.2, w, h * 0.24, c.accentShade, dither: 0.5);
  p.rect(0, h * 0.52, w, h * 0.63, c.line);
  p.rect(0, h * 0.54, w, h * 0.565, c.sock);
  p.rect(0, h * 0.63, w, h * 0.86, shadeColor(c.accent, 1.06));
  for (final y in [0.69, 0.75, 0.81]) {
    p.rect(0, h * y, w, h * y + 0.8, c.accentShade);
  }
  p.rect(0, h * 0.86, w, h, shadeColor(c.accentShade, 0.6));
}
