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

/// Where the leg gathers into its elastic cuff (2: the ankle).
const _cuff = 1.84;

/// `pants_track_sidestripe`: shiny track pants to match the jacket. An
/// elastic waist with a drawcord, an easy leg that blouses into an
/// elastic cuff on top of the shoe, and the jacket's stripe (a broad bar
/// and a narrow one) down the outside.
List<LimbRing> _fit(BodyForm f) {
  final b = f.base;
  LimbRing ring(double t, double rr, {double z = 0}) {
    final at = b.legX + b.stance * (t / 2).clamp(0.0, 1.0);
    return LimbRing(t, rr, z: z, x: t < 0 ? 0 : math.max(0.0, rr - at - 0.006));
  }

  final r = f.thighR;
  return [
    ring(-0.12, r * 0.95),
    ring(0.3, r * 1.24, z: -0.004),
    ring(1, r * 1.15, z: 0.008),
    ring(1.4, r * 1.1, z: -0.006),
    ring(_cuff - 0.08, r * 1.14),
    ring(_cuff, f.ankleR * 1.6),
    ring(2, f.ankleR * 1.5),
  ];
}

void _stripe(Painter p, double x, double y0, double y1, FacetPalette c) {
  p.rect(x - 2, y0, x + 0.3, y1, c.trim);
  p.rect(x + 1.3, y0, x + 2.2, y1, c.trim);
  p.rect(x - 2, y0, x - 1.5, y1, c.trimShade, opacity: 0.5);
}

void _leg(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, outer = (lf - 0.25) * w, back = (lf + 0.5) * w;
  final light = mixColor(c.bottom, _white, 0.45);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final knee = h * 0.5, cuff = _cuff / 2 * h;
  p.fill(c.bottom);
  clothOver(
    p,
    s,
    'bottom',
    'taffeta_smooth',
    0,
    0,
    w,
    h,
    c.bottom,
    c.bottomShade,
    light,
    strength: 0.6,
  );
  paintSideShade(p, lf, 0, h, c.bottomShade);
  nylonSheen(p, 3, cuff - 4, light, (x, y) {
    final d = ((x - fx + 1.5) / w) % 1;
    return 1 - (d > 0.5 ? 1 - d : d) / 0.035;
  });
  paintWrapped(p, (o) {
    _stripe(p, o + outer, 0, cuff, c);
    // The knee's bag and the fold under it; folds behind it.
    p.poly([
      (o + fx - 5.5, knee + 1),
      (o + fx, knee + 2.4),
      (o + fx + 5.5, knee + 0.6),
      (o + fx + 5.5, knee + 1.6),
      (o + fx, knee + 3.6),
      (o + fx - 5.5, knee + 2.2),
    ], c.bottomShade);
    for (final d in [-1.0, 1.0]) {
      p.line(o + back + d * 4, knee - 2, o + back, knee + 1.5, c.bottomShade);
      p.line(o + back + d * 4, knee + 2.5, o + back, knee + 5, c.bottomShade);
    }
    paintFold(p, o + fx + 3.5, 6, o + fx + 5, knee - 5, c.bottomShade, light);
    // Blousing into the cuff.
    for (final (dx, len) in [(-5.0, 4.0), (-1.0, 6.0), (4.0, 4.5)]) {
      paintFold(
        p,
        o + fx + dx,
        cuff - len - 1,
        o + fx + dx + 1.2,
        cuff - 1,
        c.bottomShade,
        light,
      );
      p.line(
        o + back + dx,
        cuff - len,
        o + back + dx + 1,
        cuff - 1,
        c.bottomShade,
      );
    }
  });
  p.tint(0, cuff - 4, w, cuff, c.bottomShade, (x, y) => (y - cuff + 4) / 4);
  // The elastic cuff.
  p.rect(0, cuff, w, h, shadeColor(c.bottom, 0.9));
  ribKnit(p, cuff, h, c.bottomShade);
  p.rect(0, cuff, w, cuff + 0.8, deep);
  paintSideShade(p, lf, cuff, h, c.bottomShade, max: 0.7);
  p.rect(0, h - 1.2, w, h, c.line);
  paintCast(p, 0, 5, deep, max: 0.7);
}

void _seat(Painter p, FacetSpec s, double from) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  final light = mixColor(c.bottom, _white, 0.45);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final u = s.neckY - s.hipsY;
  final band = math.max(from, row(s.spineY - 0.1 * u));
  p.rect(0, from, w, h, c.bottom);
  clothOver(
    p,
    s,
    'bottom',
    'taffeta_smooth',
    0,
    from,
    w,
    h,
    c.bottom,
    c.bottomShade,
    light,
    strength: 0.6,
  );
  paintSideShade(p, tf, from, h, c.bottomShade);
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      // The stripe runs up the hips; folds fan from the crotch.
      _stripe(p, o + fx + d * w * 0.25, band, h, c);
      paintFold(
        p,
        o + fx + d * 1.5,
        h - 2.5,
        o + fx + d * 8,
        h - 6.5,
        c.bottomShade,
        light,
      );
      // Pocket openings beside the stripe.
      p.line(
        o + fx + d * 9,
        band + 3.5,
        o + fx + d * 11.5,
        band + 8,
        c.bottomShade,
      );
    }
    p.line(o + fx, band + 3, o + fx, h, c.bottomShade);
    p.line(o + bx, band + 3, o + bx, h, c.bottomShade);
    // The drawcord.
    p.line(o + fx - 1, band + 2, o + fx - 2.2, band + 6, c.trim);
    p.line(o + fx + 1, band + 2, o + fx + 1.8, band + 5, c.trim);
  });
  // The elastic waist.
  p.rect(0, band, w, band + 2.6, shadeColor(c.bottom, 0.9));
  ribKnit(p, band, band + 2.6, c.bottomShade);
  p.rect(0, band + 2.6, w, band + 3.2, c.bottomShade);
  paintCast(p, from, 3.5, deep, max: 0.9);
}

const pantsTrackSidestripe = BottomPart(
  defaultFinish: FabricFinish.redraw,
  id: 'pants_track_sidestripe',
  label: 'Stripe track pants',
  fit: _fit,
  seatEase: 1.15,
  paintLeg: _leg,
  paintSeat: _seat,
  channels: [ColorChannel.bottom, ColorChannel.trim],
  colorways: [
    Colorway('Teal', {
      ColorChannel.bottom: 0xFF1F8F8F,
      ColorChannel.trim: 0xFFF1E6CF,
    }),
    Colorway('Navy', {
      ColorChannel.bottom: 0xFF1F2B5A,
      ColorChannel.trim: 0xFFF6F1E4,
    }),
    Colorway('Black and grey', {
      ColorChannel.bottom: 0xFF1E1E26,
      ColorChannel.trim: 0xFF9DA2AE,
    }),
  ],
);
