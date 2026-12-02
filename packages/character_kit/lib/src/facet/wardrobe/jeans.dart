import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;

/// How far along the leg the picture's bottom edge is (2: the ankle; the
/// jeans go on past it, over the shoe).
const _span = 2.2;

/// Where the cloth stacks above the shoe, and the hem.
const _stack = [1.76, 1.9, 2.03], _hem = 2.1;

/// `jeans_baggy_wide`: wide-leg jeans riding on the hips, falling
/// straight and too long, so they stack in folds on top of the shoe.
List<LimbRing> _fit(BodyForm f) {
  final b = f.base;
  final r = f.thighR;
  double v(double t) => (t / _span).clamp(0.0, 1.0);
  // Wide legs stand apart instead of running into each other.
  LimbRing ring(double t, double k, {double z = 0}) {
    final rr = r * k;
    final at = b.legX + b.stance * (t / 2).clamp(0.0, 1.0);
    return LimbRing(
      t,
      rr,
      z: z,
      x: t < 0 ? 0 : math.max(0.0, rr - at - 0.006),
      v: v(t),
    );
  }

  return [
    ring(-0.12, 0.95),
    ring(0.3, 1.3, z: -0.004),
    ring(1, 1.36, z: 0.01),
    ring(1.42, 1.42, z: -0.006),
    ring(_stack[0], 1.53),
    ring(_stack[1], 1.4, z: 0.004),
    ring(_stack[2], 1.57),
    ring(_hem, 1.52),
    LimbRing(_hem - 0.01, f.ankleR * 1.4, v: v(_hem)),
  ];
}

int _thread(FacetPalette c) =>
    mixColor(shadeColor(c.bottom, 1.3), 0xFFE0B060, 0.4);

void _leg(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, outer = (lf - 0.25) * w, back = (lf + 0.5) * w;
  final inner = (lf + 0.25) * w;
  double row(double t) => t / _span * h;
  final light = shadeColor(c.bottom, 1.25);
  final faded = mixColor(c.bottom, _white, 0.42);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final thread = _thread(c);
  final knee = row(1), hem = row(_hem);
  p.fill(c.bottom);
  final denim = isDark(c.bottom) ? 'denim_black' : 'denim_blue';
  final cloth = clothOver(
    p,
    s,
    'bottom',
    denim,
    0,
    0,
    w,
    h,
    c.bottom,
    c.bottomShade,
    light,
  );
  // Worn pale down the front of the thigh and over the knee.
  p.tint(
    0,
    row(0.2),
    w,
    row(1.5),
    faded,
    (x, y) {
      final a = 1 - _around(x, fx, w) / 0.17;
      final along = y < knee
          ? (y - row(0.2)) / (knee - row(0.2))
          : 1 - (y - knee) / (row(1.5) - knee);
      return a * (0.35 + 0.65 * along);
    },
    max: 0.75,
    levels: 3,
  );
  if (!cloth) denimWeave(p, 0, 0, w, h, light, c.bottomShade);
  paintSideShade(p, lf, 0, h, c.bottomShade);
  paintWrapped(p, (o) {
    // Whiskers at the hip, the knee's bag and the fold under it.
    for (final (dx, y) in [(-4.0, 0.14), (-3.0, 0.24), (3.5, 0.18)]) {
      p.line(
        o + fx + dx,
        row(y),
        o + fx + dx + 3.5,
        row(y) + 1.4,
        faded,
        width: 0.9,
      );
    }
    p.ellipse(o + fx - 0.4, knee - 1.4, 2.6, 1.3, faded);
    p.poly([
      (o + fx - 6, knee + 1),
      (o + fx, knee + 2.6),
      (o + fx + 6, knee + 0.6),
      (o + fx + 6, knee + 1.8),
      (o + fx, knee + 4),
      (o + fx - 6, knee + 2.4),
    ], c.bottomShade);
    // The outside seam: felled, with two rows of thread; the inside one.
    // (In cloth: the lab's own sewn seam, under the drawn one.)
    seamOver(
      p,
      s,
      'bottom',
      'denim_seam',
      o + outer,
      0,
      hem,
      c.bottom,
      c.bottomShade,
      light,
    );
    p.rect(o + outer - 0.5, 0, o + outer + 0.5, h, c.bottomShade);
    p.rect(o + outer - 1.5, 1, o + outer - 0.5, hem, light, opacity: 0.5);
    paintStitch(
      p,
      o + outer + 1.2,
      1,
      o + outer + 1.2,
      hem,
      mixColor(c.bottom, thread, 0.55),
      off: 2,
    );
    p.rect(o + inner - 0.5, 0, o + inner + 0.5, h, c.bottomShade);
    // Behind the knee.
    for (final d in [-1.0, 1.0]) {
      p.line(o + back + d * 4, knee - 2, o + back, knee + 1.5, c.bottomShade);
      p.line(o + back + d * 4, knee + 2.5, o + back, knee + 5, c.bottomShade);
    }
    // A long fold down the shin.
    paintFold(
      p,
      o + fx + 3.5,
      knee + 6,
      o + fx + 2,
      row(_stack[0]) - 2,
      c.bottomShade,
      light,
    );
  });
  // Stacking on the shoe: each fold lit on top, dark in its crease.
  for (final (i, t) in _stack.indexed) {
    final y = row(t);
    if (i == 1) {
      p.rect(0, y - 0.9, w, y + 0.9, deep);
      p.rect(0, y + 0.9, w, y + 1.6, c.bottomShade, opacity: 0.5);
    } else {
      p.rect(0, y - 1.2, w, y - 0.2, faded, opacity: 0.5);
      paintWrapped(p, (o) {
        p.rect(o + fx - 5, y - 1.2, o + fx + 2, y - 0.2, faded);
        p.line(o + outer - 3, y + 1.4, o + outer + 3, y + 2.2, c.bottomShade);
        p.line(o + back - 4, y + 1.8, o + back + 3, y + 1, c.bottomShade);
      });
    }
  }
  // The hem: stitched, scuffed pale where it drags.
  p.rect(0, hem - 2.2, w, hem, shadeColor(c.bottom, 1.12));
  paintStitch(p, 0, hem - 2.4, w, hem - 2.4, thread, on: 1.5);
  p.shape(0, hem - 1, w, hem, (x, y) => (x.floor() * 7) % 5 < 2, faded);
  p.rect(0, hem, w, h, c.line);
  // Under the top's hem.
  paintCast(p, 0, 5, deep, max: 0.7);
}

double _around(double x, double centre, double w) {
  final d = ((x - centre) / w) % 1;
  return d > 0.5 ? 1 - d : d;
}

/// The seat: waistband with loops and a button, fly, front pockets with
/// rivets, a yoke and two stitched pockets behind.
void _seat(Painter p, FacetSpec s, double from) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  final light = shadeColor(c.bottom, 1.25);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final thread = _thread(c);
  final u = s.neckY - s.hipsY;
  // The waistband sits on the hips.
  final band = math.max(from, row(s.spineY - 0.1 * u));
  final hip = row(s.hipsY - 0.04 * u);
  p.rect(0, from, w, h, c.bottom);
  if (!clothOver(
    p,
    s,
    'bottom',
    isDark(c.bottom) ? 'denim_black' : 'denim_blue',
    0,
    from,
    w,
    h,
    c.bottom,
    c.bottomShade,
    light,
  )) {
    denimWeave(p, 0, from, w, h, light, c.bottomShade);
  }
  paintSideShade(p, tf, from, h, c.bottomShade);
  paintWrapped(p, (o) {
    // Fly and the folds fanning from the crotch.
    p.line(o + fx, band + 2, o + fx, h, c.bottomShade);
    paintStitch(p, o + fx + 2, band + 2.5, o + fx + 2, hip + 1, thread);
    for (final d in [-1.0, 1.0]) {
      paintFold(
        p,
        o + fx + d * 1.5,
        h - 2.5,
        o + fx + d * 9,
        h - 7,
        c.bottomShade,
        light,
      );
      // Front pockets and their rivets.
      p.path([
        (o + fx + d * 5, band + 2.2),
        (o + fx + d * 8.5, band + 4),
        (o + fx + d * 11, band + 7.5),
      ], c.bottomShade);
      paintStitch(
        p,
        o + fx + d * 4.6,
        band + 3.4,
        o + fx + d * 9.8,
        band + 8,
        thread,
      );
      p.rect(
        o + fx + d * 5 - 0.5,
        band + 2,
        o + fx + d * 5 + 0.5,
        band + 3,
        thread,
      );
      // Behind: a pocket each side under the yoke.
      final px = o + bx + d * 6.5;
      p.poly([
        (px - 3.5, band + 5),
        (px + 3.5, band + 5),
        (px + 3.5, band + 10.5),
        (px, band + 12),
        (px - 3.5, band + 10.5),
      ], shadeColor(c.bottom, 1.1));
      p.path([
        (px - 3.5, band + 5),
        (px - 3.5, band + 10.5),
        (px, band + 12),
        (px + 3.5, band + 10.5),
        (px + 3.5, band + 5),
      ], c.bottomShade);
      paintStitch(p, px - 2.5, band + 6.2, px + 2.5, band + 6.2, thread);
      p.path([
        (px - 2.4, band + 8.6),
        (px, band + 7.6),
        (px + 2.4, band + 8.6),
      ], thread);
      p.line(o + bx + d * 12, band + 2, o + bx, band + 4.2, c.bottomShade);
      // Belt loops.
      for (final lx in [fx + d * 7, bx + d * 6]) {
        p.rect(o + lx - 0.6, band - 0.3, o + lx + 0.6, band + 2.2, light);
      }
    }
    p.line(o + bx, band + 4, o + bx, h, c.bottomShade);
  });
  if (band > from + 0.5) {
    // (Bare waist above the band is the top's to paint.)
    p.rect(0, from, w, band, c.bottom);
  }
  p.rect(0, band, w, band + 2, shadeColor(c.bottom, 1.1));
  p.rect(0, band + 2, w, band + 2.6, c.bottomShade);
  paintStitch(p, 0, band + 0.5, w, band + 0.5, thread, on: 1.5);
  p.rect(fx - 0.8, band + 0.4, fx + 0.8, band + 1.8, thread);
  paintCast(p, from, 3.5, deep, max: 0.9);
}

const jeansBaggyWide = BottomPart(
  defaultFinish: FabricFinish.redraw,
  id: 'jeans_baggy_wide',
  label: 'Baggy wide jeans',
  fit: _fit,
  seatEase: 1.2,
  paintLeg: _leg,
  paintSeat: _seat,
  channels: [ColorChannel.bottom],
  colorways: [
    Colorway('Wash blue', {ColorChannel.bottom: 0xFF7C9CC2}),
    Colorway('Indigo', {ColorChannel.bottom: 0xFF2C3C70}),
    Colorway('Black', {ColorChannel.bottom: 0xFF26262E}),
  ],
);
