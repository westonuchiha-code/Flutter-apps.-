import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../fit.dart';
import '../layer.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'patterns.dart';
import 'print_panel.dart';

const _white = 0xFFFFFFFF;

/// `shirt_chambray_button`: a boxy chambray button shirt, a size up. A
/// point collar (two leaves folded down round the neck), a buttoned
/// placket down the front, long sleeves into buttoned cuffs, shirt
/// tails cut up at the side seams, a yoke behind. A chest pocket on the
/// wearer's left unless a print brings its own (the embroidered patches:
/// `crash_patches`, whose pocket has the word on it).
TopFit _fit(BodyForm f) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.24 * u;
  final chest = f.ring(f.y(3.1), ease: 1.3, add: 0.012);
  final hip = f.hips, legs = f.thighR * 1.38;
  final hem = TorsoRing(
    hemY,
    [hip.w * 1.2, chest.w * 0.96, b.legX + legs].reduce(math.max),
    [hip.front * 1.2, chest.front * 0.96, legs].reduce(math.max),
    [hip.back * 1.2, chest.back * 0.98, legs].reduce(math.max),
    square: 0.5,
  );
  double mid(double a, double c) => (a + c) / 2;
  final sh = f.shoulders;
  return (
    torso: [
      hem,
      TorsoRing(
        f.y(1.9),
        mid(hem.w, chest.w) * 0.98,
        mid(hem.front, chest.front) * 0.97,
        mid(hem.back, chest.back) * 0.97,
        square: 0.45,
      ),
      chest,
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * 1.14,
        sh.front * 1.14,
        sh.back * 1.14,
      ),
      TorsoRing(
        b.neckY + 0.035 * u,
        b.neckR * 1.7,
        b.neckR * 1.6,
        b.neckR * 1.55,
      ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.72, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.5),
      LimbRing(1, f.elbowR * 1.7),
      LimbRing(1.56, f.foreArmR * 1.85),
      LimbRing(_cuff, f.wristR * 1.8),
      LimbRing(_cuff + 0.02, f.wristR * 1.5),
      LimbRing(2, f.wristR * 1.42),
    ],
  );
}

/// Where the sleeve gathers into its cuff along the arm (2: the wrist).
const _cuff = 1.76;

/// Rows of the sleeve's picture (0..1) that are plain cloth at its top:
/// the collar is cut from them.
const _collarRows = 0.1;

/// Chambray: a pale weave over the cloth's colour (white threads across
/// blue ones), finer than denim.
void _chambray(Painter p, FacetSpec s, double y0, double y1) {
  final c = s.palette;
  p.shape(
    0,
    y0,
    p.w,
    y1,
    (x, y) => (x.floor() + y.floor() * 2) % 3 == 0,
    mixColor(c.top, _white, 0.5),
    opacity: 0.12,
  );
  denimSpeckle(p, 0, y0, p.w, y1, c.topShade);
}

/// The collar: two leaves folded down from the neck, round the back to
/// a point each side of the top button.
void _collar(FacetBuilder b, FacetSpec s) {
  final r = s.torso;
  if (r.length < 4) return;
  final top = r.last, sh = r[r.length - 2];
  final u = s.neckY - s.hipsY;
  final drop = top.y - sh.y;
  Vector3 at(double deg, double y, double rx, double front, double back) {
    final a = deg * math.pi / 180;
    final cz = math.cos(a);
    return Vector3(math.sin(a) * rx, y, cz * (cz > 0 ? front : back));
  }

  // A point on the torso's own outline at the height [y], [out] clear.
  Vector3 on(double deg, double y, double out) {
    final o = torsoOutlineAt(r, y) ?? top;
    return at(
          deg,
          y,
          o.w * 1.05 + out,
          o.front * 1.07 + out,
          o.back * 1.05 + out,
        ) +
        Vector3(0, 0, o.z);
  }

  int v(Vector3 p) => b.vert(p, torsoWeight(s, p.y));
  const angles = [24.0, 70.0, 125.0, 180.0, 235.0, 290.0, 336.0];
  final fold = [
    for (final a in angles)
      v(
        at(
              a,
              top.y + 0.022 * u,
              top.w * 1.08,
              top.front * 1.08,
              top.back * 1.1,
            ) +
            Vector3(0, 0, top.z),
      ),
  ];
  final edge = [
    for (final (i, a) in angles.indexed)
      i == 0 || i == angles.length - 1
          // The points: down onto the chest, toward the middle.
          ? v(on(a < 180 ? 15 : 345, top.y - drop * 0.92, 0.012))
          : v(on(a, top.y - drop * 0.5, 0.012)),
  ];
  final inside = Vector3(0, top.y - 0.4 * u, top.z);
  (double, double) tx(int i, double row) =>
      Tex.arm.at(0.08 + 0.84 * i / (angles.length - 1), _collarRows * row);
  for (var i = 0; i + 1 < angles.length; i++) {
    b.polyFacing(
      [fold[i], fold[i + 1], edge[i + 1], edge[i]],
      [tx(i, 0.12), tx(i + 1, 0.12), tx(i + 1, 0.9), tx(i, 0.9)],
      inside,
    );
  }
}

void _torso(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  var hemY = s.hipsY;
  for (var i = 1; i < s.torso.length; i++) {
    if ((s.torso[i].y - s.torso[i - 1].y).abs() < 0.012) hemY = s.torso[i].y;
  }
  final hem = row(hemY), chest = row(s.chestY);
  paintSeatOf(p, s, hem + 1.8);
  final light = mixColor(c.top, _white, 0.42);
  final deep = mixColor(c.topShade, c.line, 0.3);
  p.rect(0, 0, w, hem, c.top);
  _chambray(p, s, 0, hem);
  paintSideShade(p, tf, 0, hem, c.topShade);
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      // Crisp woven cloth: long straight folds, a few at the hem.
      paintFold(
        p,
        o + fx + d * 12.5,
        chest + 4,
        o + fx + d * 10.5,
        hem - 2,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 11,
        chest + 3,
        o + bx + d * 8.5,
        hem - 2,
        c.topShade,
        light,
      );
      p.line(
        o + fx + d * 12,
        chest - 5,
        o + fx + d * 9,
        chest - 0.5,
        c.topShade,
      );
      // Shirt tails: the hem is cut up at the side seams, what is worn
      // below showing in the notch.
      final side = o + fx + d * w / 4;
      p.poly([
        (side - 3.4, hem),
        (side + 3.4, hem),
        (side, hem - 4.2),
      ], s.inScope(ColorScope.bottom).palette.bottom);
      p.line(side - 3.4, hem, side, hem - 4.2, deep, width: 0.7);
      p.line(side + 3.4, hem, side, hem - 4.2, deep, width: 0.7);
    }
    for (final (dx, len) in [(-7.5, 0.3), (6.0, 0.24)]) {
      final span = hem - chest;
      paintFold(
        p,
        o + fx + dx,
        hem - span * len - 1.2,
        o + fx + dx + 1.2,
        hem - 1.2,
        c.topShade,
        light,
      );
    }
    // The yoke: a seam across the shoulder blades, a box pleat under it.
    p.rect(o + bx - 11, 7.4, o + bx + 11, 8.1, c.topShade, opacity: 0.7);
    paintStitch(p, o + bx - 11, 6.6, o + bx + 11, 6.6, light, on: 1.5);
    p.rect(
      o + bx - 0.9,
      8.1,
      o + bx - 0.3,
      chest + 6,
      c.topShade,
      opacity: 0.6,
    );
    p.rect(
      o + bx + 0.3,
      8.1,
      o + bx + 0.9,
      chest + 6,
      c.topShade,
      opacity: 0.6,
    );
    // The placket: a stitched band down the front, a button every few
    // rows (the top one under the collar). (The chest's texels are about
    // three times as wide as they are tall: the band is two of them, a
    // button one, so it sits half a texel off the middle, as a placket
    // does.)
    final x = o + fx;
    p.rect(x - 0.5, 3.4, x + 1.5, hem, shadeColor(c.top, 1.07));
    p.rect(x - 0.75, 3.4, x - 0.5, hem, c.topShade, opacity: 0.8);
    p.rect(x + 1.5, 3.4, x + 1.75, hem, c.topShade, opacity: 0.5);
    for (var y = 5.5; y < hem - 2; y += 6.3) {
      p.ellipse(x + 0.5, y + 0.4, 0.46, 1.1, deep);
      p.ellipse(x + 0.5, y, 0.42, 1, c.accent);
      p.rect(x + 0.3, y - 0.5, x + 0.5, y, mixColor(c.accent, _white, 0.5));
    }
  });
  // (A big print is a panel of its own; under an open jacket it is
  // painted here, small.)
  final big = frontArtOf(s);
  if (big != null && !printPanels(s)) {
    paintPrintSmall(p, big, fx, chest + 3, c.top);
  }
  // The plain chest pocket (the wearer's left), if no print has its own.
  if (big == null) {
    final x0 = fx - 11, x1 = fx - 4.4, y0 = chest - 0.5, y1 = chest + 6.4;
    paintWrapped(p, (o) {
      p.poly([
        (o + x0, y0),
        (o + x1, y0),
        (o + x1, y1 - 1.3),
        (o + (x0 + x1) / 2, y1),
        (o + x0, y1 - 1.3),
      ], shadeColor(c.top, 1.06));
      p.line(o + x0, y1 - 0.8, o + (x0 + x1) / 2, y1 + 0.5, deep, width: 0.6);
      p.line(o + x1, y1 - 0.8, o + (x0 + x1) / 2, y1 + 0.5, deep, width: 0.6);
      p.rect(o + x0, y0 + 1.5, o + x1, y0 + 2, c.topShade);
      p.rect(o + x0 - 0.5, y0, o + x0, y1 - 1.3, c.topShade);
      p.rect(o + x1, y0, o + x1 + 0.5, y1 - 1.3, c.topShade);
      p.rect(o + x0, y0 - 0.5, o + x1, y0, c.topShade, opacity: 0.6);
    });
  }
  // The neck: dark inside the collar stand, the stand itself, open in a
  // small V over the top button.
  p.rect(0, 0, w, 1.1, deep);
  p.rect(0, 1.1, w, 3.4, shadeColor(c.top, 0.94));
  p.rect(0, 3.4, w, 4, c.topShade);
  paintCast(p, 4, 2.6, c.topShade, max: 0.55);
  paintWrapped(p, (o) {
    final x = o + fx;
    p.poly([(x - 3.2, 0), (x + 3.2, 0), (x, 4.6)], c.skin);
    p.poly(
      [(x - 3.2, 0), (x + 3.2, 0), (x + 2, 1.6), (x - 2, 1.6)],
      c.skinShade,
      opacity: 0.6,
    );
    p.line(x - 3.4, 0, x - 0.2, 4.8, deep, width: 0.7);
    p.line(x + 3.4, 0, x + 0.2, 4.8, deep, width: 0.7);
  });
  // The hem: a narrow stitched turn-up, dark beneath.
  paintStitch(p, 0, hem - 1.8, w, hem - 1.8, c.topShade, on: 1.5);
  p.rect(0, hem - 0.7, w, hem, c.topShade);
  p.rect(0, hem, w, hem + 1.8, mixColor(c.topShade, c.line, 0.6));
}

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w, back = (af + 0.5) * w;
  final cuff = _cuff / 2 * h;
  final light = mixColor(c.top, _white, 0.42);
  final deep = mixColor(c.topShade, c.line, 0.3);
  p.fill(c.top);
  _chambray(p, s, 0, h);
  paintSideShade(p, af, 0, cuff, c.topShade, inner: true, both: false);
  paintWrapped(p, (o) {
    p.rect(o + outer - 1.5, 6, o + outer + 0.5, h * 0.42, light, opacity: 0.5);
    paintFold(p, o + fx + 3, 5.5, o + fx + 5.5, h * 0.3, c.topShade, light);
    paintFold(p, o + fx - 4, h * 0.46, o + fx + 3, h * 0.5, c.topShade, light);
    paintFold(p, o + fx - 2, h * 0.56, o + fx + 5, h * 0.53, c.topShade, light);
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, c.topShade);
    // Pleats gathering into the cuff, the slit above it at the back.
    for (final dx in [-5.0, 1.0, 6.0]) {
      paintFold(
        p,
        o + fx + dx,
        cuff - 5,
        o + fx + dx + 0.8,
        cuff - 0.6,
        c.topShade,
        light,
      );
    }
    p.rect(o + back - 0.4, cuff - 6, o + back + 0.4, cuff, deep);
    // The cuff's button, on the outside of the wrist.
    p.ellipse(o + outer, (cuff + h) / 2 + 0.2, 1.1, 1, c.accent);
    p.rect(
      o + outer - 0.4,
      (cuff + h) / 2 - 0.3,
      o + outer + 0.1,
      (cuff + h) / 2 + 0.2,
      mixColor(c.accent, _white, 0.5),
    );
  });
  // The cuff: a stiff band, stitched round both edges.
  paintCast(p, cuff - 1.4, 1.4, c.topShade, max: 0.55);
  p.rect(0, cuff, w, cuff + 0.6, c.topShade);
  paintStitch(p, 0, cuff + 1.3, w, cuff + 1.3, light, on: 1.5);
  paintStitch(p, 0, h - 1.6, w, h - 1.6, light, on: 1.5);
  p.rect(0, h - 0.8, w, h, mixColor(c.topShade, c.line, 0.5));
  // (The collar is cut from the sleeve's top rows: plain cloth, its
  // fold dark at the top, stitched along its edge.)
  final rows = _collarRows * h;
  p.rect(0, 0, w, rows, shadeColor(c.top, 1.05));
  _chambray(p, s, 0, rows);
  p.rect(0, 0, w, 0.7, c.topShade);
  paintStitch(p, 0, rows - 1.3, w, rows - 1.3, c.topShade, on: 1.5);
  p.rect(0, rows - 0.5, w, rows, deep);
}

const shirtChambrayButton = TopPart(
  id: 'shirt_chambray_button',
  label: 'Chambray button shirt',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  buildExtra: _collar,
  prints: PrintPlacement(frontY: -0.16, frontHalf: 0.84, backY: -0.06),
  channels: [ColorChannel.top, ColorChannel.accent],
  colorways: [
    Colorway('Chambray blue', {
      ColorChannel.top: 0xFF8EA8D2,
      ColorChannel.accent: 0xFF6A4A2A,
    }),
    Colorway('Bubblegum, lime buttons', {
      ColorChannel.top: 0xFFF28AC0,
      ColorChannel.accent: 0xFFB6FF3A,
    }),
    Colorway('Acid yellow, violet buttons', {
      ColorChannel.top: 0xFFE8E03A,
      ColorChannel.accent: 0xFF6A3AD0,
    }),
    Colorway('Teal, tangerine buttons', {
      ColorChannel.top: 0xFF1FA6A0,
      ColorChannel.accent: 0xFFFF8A2A,
    }),
  ],
);
