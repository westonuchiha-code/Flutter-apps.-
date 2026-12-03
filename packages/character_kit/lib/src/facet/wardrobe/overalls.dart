import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'legwear.dart';

const _white = 0xFFFFFFFF;

/// Baggy denim overalls: roomy straight legs with a rolled cuff, and
/// the bib and straps painted over the top worn under them (no extra
/// triangles: the bib lies on the top's own front). One strap can hang
/// down, unbuckled. Under a zipped jacket the bib does not show.

/// Where the rolled cuff is, along the leg.
const _cuff = 1.8, _cuffEnd = 1.93;

List<LimbRing> _fit(BodyForm f) {
  final r = f.thighR, a = f.ankleR;
  LimbRing ring(double t, double rr, {double z = 0, bool apart = false}) =>
      legRing(f, t, rr, z: z, apart: apart, v: (t / 2).clamp(0.0, 1.0));
  return [
    ring(-0.12, r * 0.95),
    ring(0.3, r * 1.26, z: -0.004, apart: true),
    ring(1.0, r * 1.26, z: 0.008, apart: true),
    ring(1.5, r * 1.22, z: -0.004, apart: true),
    ring(_cuff, r * 1.24, apart: true),
    ring(_cuffEnd, r * 1.32, apart: true),
    ring(_cuffEnd, a * 1.12),
    ring(2.0, a),
  ];
}

void _leg(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, outer = (lf - 0.25) * w, back = (lf + 0.5) * w;
  final inner = (lf + 0.25) * w;
  double row(double t) => t / 2 * h;
  final light = clothLight(Cloth.denim, c.bottom);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final thread = bottomTrimOf(s, bottomThread(c));
  final knee = row(1), cuff = row(_cuff), end = row(_cuffEnd);
  paintLegSkin(p, s, end + 1.7, h, kneeRow: knee);
  p.rect(0, 0, w, end, c.bottom);
  paintCloth(p, s, Cloth.denim, 0, 0, w, end);
  paintSideShade(p, lf, 0, end, c.bottomShade);
  paintWrapped(p, (o) {
    seamOver(
      p,
      s,
      'bottom',
      'denim_seam',
      o + outer,
      0,
      cuff,
      c.bottom,
      c.bottomShade,
      light,
    );
    p.rect(o + outer - 0.5, 0, o + outer + 0.5, cuff, c.bottomShade);
    paintStitch(p, o + outer + 1.2, 1, o + outer + 1.2, cuff, thread, off: 2);
    p.rect(o + inner - 0.5, 0, o + inner + 0.5, cuff, c.bottomShade);
    paintKnee(p, o, fx, back, knee, c.bottomShade);
    // A hammer loop on one side, a long fold down the shin.
    p.rect(
      o + outer + 2.5,
      row(0.25),
      o + outer + 4,
      row(0.55),
      shadeColor(c.bottom, 1.12),
    );
    paintStitch(
      p,
      o + outer + 2.6,
      row(0.27),
      o + outer + 2.6,
      row(0.53),
      thread,
    );
    paintFold(
      p,
      o + fx + 3.5,
      knee + 6,
      o + fx + 2,
      cuff - 3,
      c.bottomShade,
      light,
    );
  });
  // The rolled cuff: the cloth's paler wrong side turned up.
  final inside = mixColor(c.bottom, _white, 0.45);
  p.tint(
    0,
    cuff - 3,
    w,
    cuff,
    c.bottomShade,
    (x, y) => (y - cuff + 3) / 3,
    max: 0.6,
  );
  p.rect(0, cuff, w, end, inside);
  p.rect(0, cuff, w, cuff + 0.8, mixColor(inside, c.line, 0.3));
  paintStitch(p, 0, end - 1.5, w, end - 1.5, thread, on: 1.5);
  paintHemUnder(p, s, end);
  paintCast(p, 0, 5, deep, max: 0.7);
}

const _look = SeatLook(cloth: Cloth.denim, waist: Waist.flat, pockets: false);

void _seat(Painter p, FacetSpec s, double from) {
  final c = s.palette;
  paintBottomSeat(p, s, from, _look, thread: bottomTrimOf(s, bottomThread(c)));
  final w = p.w, h = p.h;
  final row = torsoRowOf(s, h);
  final band = seatBandRow(s, _look, row);
  final metal = bottomMetalOf(s, 0xFFC8A050);
  // The side openings, buttoned, and slanting front pockets.
  final fx = Tex.torsoFront * w;
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      final x = o + fx + d * w * 0.25;
      p.line(x, math.max(from, band - 1), x, band + 6, c.line);
      p.ellipse(x + d * 1.2, band + 1.6, 0.9, 0.9, metal);
      p.path([
        (o + fx + d * 4, band + 4),
        (o + fx + d * 7, band + 5),
        (o + fx + d * 9, band + 9),
      ], c.bottomShade);
    }
  });
}

/// Whether the top [s] wears goes under the overalls' bib (not a jacket
/// worn zipped, nor the base set's jacket and vest).
bool _bibShows(FacetSpec s) {
  final top = FacetParts.topOf(s);
  if (top != null) return !top.isOuter;
  return s.top == TopStyle.layeredTee;
}

/// The bib, the straps and what of the overalls covers the top's hem.
void _over(Painter p, FacetSpec s, bool strapDown) {
  if (!_bibShows(s)) return;
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final row = torsoRowOf(s, h);
  final u = s.neckY - s.hipsY;
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final thread = bottomTrimOf(s, bottomThread(c));
  final metal = bottomMetalOf(s, 0xFFC8A050);
  final band = seatBandRow(s, _look, row);
  // The top's hem, if it hangs below the band: the overalls cover it.
  var hemY = double.negativeInfinity;
  for (var i = 1; i < s.torso.length; i++) {
    if (s.torso[i].y <= s.torso[i - 1].y) hemY = s.torso[i - 1].y;
  }
  final hem = hemY.isFinite ? row(hemY) : band;
  if (hem > band) {
    p.rect(0, band, w, hem, c.bottom);
    paintCloth(p, s, Cloth.denim, 0, band, w, hem);
    paintSideShade(p, tf, band, hem, c.bottomShade);
    p.rect(0, band, w, band + 3.4, shadeColor(c.bottom, 0.94));
    p.rect(0, band + 3.4, w, band + 3.9, c.bottomShade);
    p.rect(0, hem, w, hem + 1.7, deep);
  }
  // The bib, to half way up the chest.
  final top = row(s.spineY + (s.chestY - s.spineY) * 0.7 + 0.02 * u);
  const half = 6.0;
  p.poly([
    (fx - half, top),
    (fx + half, top),
    (fx + half + 0.8, band + 1),
    (fx - half - 0.8, band + 1),
  ], c.bottom);
  paintCloth(
    p,
    s,
    Cloth.denim,
    fx - half - 1,
    top,
    fx + half + 1,
    band + 1,
    base: c.bottom,
  );
  p.poly([
    (fx - half - 1, top),
    (fx - half, top),
    (fx - half - 0.2, band + 1),
    (fx - half - 1.8, band + 1),
  ], c.bottomShade);
  paintStitch(
    p,
    fx - half + 0.8,
    top + 0.8,
    fx + half - 0.8,
    top + 0.8,
    thread,
  );
  paintStitch(p, fx - half + 0.8, top + 1, fx - half + 1.4, band, thread);
  paintStitch(p, fx + half - 0.8, top + 1, fx + half - 1.4, band, thread);
  // The bib pocket, with a pen slot.
  final py = top + 2.5;
  p.rect(fx - 3.5, py, fx + 3.5, py + 5, shadeColor(c.bottom, 1.08));
  p.path([
    (fx - 3.5, py),
    (fx - 3.5, py + 5),
    (fx + 3.5, py + 5),
    (fx + 3.5, py),
  ], c.bottomShade);
  paintStitch(p, fx - 2.8, py + 0.8, fx + 2.8, py + 0.8, thread);
  p.line(fx + 1.2, py, fx + 1.2, py + 5, c.bottomShade);
  // Under the bib's top edge, its shadow on the top.
  p.tint(fx - half, top - 1.2, fx + half, top, c.line, (x, y) => 0.4);
  // The straps: over the shoulders to the back, crossing to the band.
  for (final d in [-1.0, 1.0]) {
    final down = strapDown && d > 0;
    final fxs = fx + d * (half - 1.5);
    if (down) {
      // Unbuckled, hanging down the front from the back of the bib.
      p.poly([
        (fxs - 1, top + 1),
        (fxs + 1.2, top + 1),
        (fxs + d * 3 + 1.2, band + 7),
        (fxs + d * 3 - 1, band + 7),
      ], shadeColor(c.bottom, 1.05));
      p.line(fxs + 1.2, top + 1, fxs + d * 3 + 1.2, band + 7, c.bottomShade);
      p.rect(fxs + d * 3 - 1.4, band + 6, fxs + d * 3 + 1.6, band + 8.4, metal);
      p.rect(
        fxs + d * 3 - 0.4,
        band + 6.8,
        fxs + d * 3 + 0.6,
        band + 7.6,
        mixColor(metal, c.line, 0.5),
      );
      continue;
    }
    // Up from the bib to the shoulder.
    p.poly([
      (fxs - 1.1, 0),
      (fxs + 1.1, 0),
      (fxs + 1.3, top + 0.5),
      (fxs - 1.3, top + 0.5),
    ], shadeColor(c.bottom, 1.04));
    p.line(fxs + d * 1.2, 0, fxs + d * 1.3, top, c.bottomShade);
    // The buckle.
    p.rect(fxs - 1.6, top - 1, fxs + 1.6, top + 1.6, metal);
    p.rect(
      fxs - 0.6,
      top - 0.2,
      fxs + 0.6,
      top + 0.8,
      mixColor(metal, c.line, 0.5),
    );
    // Down the back, crossing to the other side.
    final bxs = bx + d * 3;
    final bend = bx - d * 6;
    p.poly([
      (bxs - 1.1, 0),
      (bxs + 1.1, 0),
      (bend + 1.2, band),
      (bend - 1.2, band),
    ], shadeColor(c.bottom, 1.04));
    p.line(bxs + 1.1, 0, bend + 1.2, band, c.bottomShade);
  }
  // A patch on the back where the straps cross.
  p.rect(
    bx - 1.6,
    row(s.chestY) - 1,
    bx + 1.6,
    row(s.chestY) + 2,
    shadeColor(c.bottom, 1.1),
  );
  paintStitch(p, bx - 1.2, row(s.chestY), bx + 1.2, row(s.chestY), thread);
}

BottomPart _part(String id, String label, bool strapDown) => BottomPart(
  defaultFinish: FabricFinish.redraw,
  id: id,
  label: label,
  fit: _fit,
  seatEase: 1.16,
  paintLeg: _leg,
  paintSeat: _seat,
  paintOver: (p, s) => _over(p, s, strapDown),
  channels: const [
    ColorChannel.bottom,
    ColorChannel.bottomTrim,
    ColorChannel.bottomMetal,
  ],
  colorways: const [
    Colorway('Pistachio, red stitch', {
      ColorChannel.bottom: 0xFFA8D890,
      ColorChannel.bottomTrim: 0xFFD8202E,
      ColorChannel.bottomMetal: 0xFFE8E8EE,
    }),
    Colorway('Plum denim, gold', {
      ColorChannel.bottom: 0xFF6A2A6A,
      ColorChannel.bottomTrim: 0xFFF2C24A,
      ColorChannel.bottomMetal: 0xFFE0B04A,
    }),
    Colorway('Cream, cobalt stitch', {
      ColorChannel.bottom: 0xFFE9DDC0,
      ColorChannel.bottomTrim: 0xFF1E3AC8,
      ColorChannel.bottomMetal: 0xFF8A8E98,
    }),
    Colorway('Mid-blue denim', {
      ColorChannel.bottom: 0xFF4F78B5,
      ColorChannel.bottomTrim: 0xFFE0B060,
      ColorChannel.bottomMetal: 0xFFC89A4A,
    }),
  ],
);

/// The overalls: both straps up, and one strap down.
final List<BottomPart> overalls = [
  _part('overalls_denim_baggy', 'Baggy overalls', false),
  _part('overalls_denim_strap_down', 'Overalls, one strap down', true),
];
