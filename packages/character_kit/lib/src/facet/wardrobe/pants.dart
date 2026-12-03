import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'legwear.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;

/// Trousers: cargo pants, parachute pants, flared and skinny jeans,
/// cuffed joggers and capris. One painter ([_paintLeg]) with each cut's
/// own hem, seams and extras.
enum _Kind { cargo, parachute, flared, skinny, joggers, capri }

/// How far along the leg each picture's bottom edge is (2: the ankle;
/// long ones go on past it, over the shoe).
double _span(_Kind k) => switch (k) {
  _Kind.cargo || _Kind.flared => 2.2,
  _ => 2.0,
};

/// Where the cloth ends: the hem (or the cuff's top).
double _hemT(_Kind k) => switch (k) {
  _Kind.cargo => 2.06,
  _Kind.parachute => 1.84,
  _Kind.flared => 2.1,
  _Kind.skinny => 2.0,
  _Kind.joggers => 1.78,
  _Kind.capri => 1.42,
};

Cloth _cloth(_Kind k) => switch (k) {
  _Kind.cargo => Cloth.twill,
  _Kind.parachute => Cloth.nylon,
  _Kind.flared || _Kind.skinny => Cloth.denim,
  _Kind.joggers => Cloth.fleece,
  _Kind.capri => Cloth.twill,
};

List<LimbRing> _fit(BodyForm f, _Kind k) {
  final r = f.thighR, a = f.ankleR;
  final span = _span(k);
  LimbRing ring(
    double t,
    double rr, {
    double z = 0,
    double x = 0,
    bool apart = false,
  }) => legRing(
    f,
    t,
    rr,
    z: z,
    x: x,
    apart: apart,
    v: (t / span).clamp(0.0, 1.0),
  );
  final u = f.unit;
  switch (k) {
    case _Kind.cargo:
      // Straight and roomy, the pockets standing out on the thighs, a
      // little stacking on the shoe.
      return [
        ring(-0.12, r * 0.95),
        ring(0.3, r * 1.3, z: -0.004, apart: true),
        ring(0.55, r * 1.34, x: 0.012 * u, apart: true),
        ring(0.9, r * 1.34, x: 0.012 * u, apart: true),
        ring(1.2, r * 1.3, z: 0.006, apart: true),
        ring(1.62, r * 1.3, z: -0.004, apart: true),
        ring(1.86, r * 1.38, apart: true),
        ring(_hemT(k), r * 1.34, apart: true),
        ring(_hemT(k) - 0.01, a * 1.4),
      ];
    case _Kind.parachute:
      // Huge and light, ballooning, gathered tight at the ankle.
      return [
        ring(-0.12, r * 0.98),
        ring(0.3, r * 1.5, z: -0.006, apart: true),
        ring(0.85, r * 1.62, z: 0.01, apart: true),
        ring(1.3, r * 1.55, z: -0.004, apart: true),
        ring(1.66, r * 1.42, apart: true),
        ring(_hemT(k), a * 1.75),
        ring(1.96, a * 1.6),
        ring(2.0, a * 1.5),
      ];
    case _Kind.flared:
      // Close on the thigh and knee, flaring out to a wide hem over the
      // shoe.
      return [
        ring(-0.12, r * 0.92),
        ring(0.3, r * 1.05),
        ring(1.0, f.kneeR * 1.34),
        ring(1.4, f.calfR * 1.3),
        ring(1.75, r * 1.18, apart: true),
        ring(2.0, r * 1.5, apart: true),
        ring(_hemT(k), r * 1.6, apart: true),
        ring(_hemT(k) - 0.01, a * 1.3),
      ];
    case _Kind.skinny:
      // Close all the way down, bunching a little at the ankle.
      return [
        ring(-0.12, r * 0.92),
        ring(0.3, r * 1.04),
        ring(1.0, f.kneeR * 1.14),
        ring(1.35, f.calfR * 1.1),
        ring(1.7, a * 1.42),
        ring(1.82, a * 1.52),
        ring(2.0, a * 1.3),
      ];
    case _Kind.joggers:
      // Easy through the thigh, tapering into a ribbed cuff above the
      // ankle.
      return [
        ring(-0.12, r * 0.95),
        ring(0.3, r * 1.2, z: -0.004),
        ring(1.0, r * 1.0, z: 0.006),
        ring(1.4, r * 0.92),
        ring(1.7, r * 0.84),
        ring(_hemT(k), a * 1.4),
        ring(1.93, a * 1.32),
        ring(1.93, a * 1.02),
        ring(2.0, a),
      ];
    case _Kind.capri:
      // Neat to the calf; bare below.
      return [
        ring(-0.12, r * 0.92),
        ring(0.3, r * 1.1),
        ring(1.0, f.kneeR * 1.32),
        ring(_hemT(k), f.calfR * 1.28),
        ring(_hemT(k), bareLegR(f, _hemT(k))),
        ring(1.7, bareLegR(f, 1.7)),
        ring(2.0, bareLegR(f, 2.0)),
      ];
  }
}

void _paintLeg(Painter p, FacetSpec s, _Kind k) {
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, outer = (lf - 0.25) * w, back = (lf + 0.5) * w;
  final inner = (lf + 0.25) * w;
  final span = _span(k);
  double row(double t) => t / span * h;
  final cloth = _cloth(k);
  final light = clothLight(cloth, c.bottom);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final trim = bottomTrimOf(s, switch (k) {
    _Kind.cargo => shadeColor(c.bottom, 0.86),
    _Kind.parachute => 0xFF1C1C22,
    _Kind.joggers => shadeColor(c.bottom, 0.85),
    _Kind.capri => _white,
    _ => bottomThread(c),
  });
  final metal = bottomMetalOf(s);
  final denim = cloth == Cloth.denim;
  final thread = denim ? trim : bottomThread(c);
  final knee = row(1), hem = row(_hemT(k));
  p.fill(c.bottom);
  paintCloth(p, s, cloth, 0, 0, w, h);
  paintSideShade(p, lf, 0, h, c.bottomShade);
  if (cloth == Cloth.nylon) {
    nylonSheen(p, 3, hem - 4, light, (x, y) {
      final d = ((x - fx + 1.5) / w) % 1;
      return 1 - (d > 0.5 ? 1 - d : d) / 0.05;
    });
  }
  if (denim) {
    // Worn pale down the front of the thigh and over the knee; whiskers.
    final faded = mixColor(c.bottom, _white, 0.4);
    p.tint(
      0,
      row(0.15),
      w,
      row(1.6),
      faded,
      (x, y) {
        final d = ((x - fx) / w) % 1;
        final a = 1 - (d > 0.5 ? 1 - d : d) / 0.17;
        final along = y < knee
            ? (y - row(0.15)) / (knee - row(0.15))
            : 1 - (y - knee) / (row(1.6) - knee);
        return a * (0.3 + 0.6 * along);
      },
      max: 0.7,
      levels: 3,
    );
    paintWrapped(p, (o) {
      for (final (dx, y) in [(-4.0, 0.12), (-3.0, 0.22), (3.5, 0.16)]) {
        p.line(
          o + fx + dx,
          row(y),
          o + fx + dx + 3.5,
          row(y) + 1.4,
          faded,
          width: 0.9,
        );
      }
    });
  }
  paintWrapped(p, (o) {
    // Seams: outside and inside.
    if (denim) {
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
      paintStitch(p, o + outer + 1.2, 1, o + outer + 1.2, hem, thread, off: 2);
    } else if (k != _Kind.parachute) {
      p.rect(o + outer - 0.5, 0, o + outer + 0.5, hem, c.bottomShade);
    }
    p.rect(o + inner - 0.5, 0, o + inner + 0.5, hem, c.bottomShade);
    if (k != _Kind.skinny) {
      paintKnee(
        p,
        o,
        fx,
        back,
        knee,
        c.bottomShade,
        size: k == _Kind.parachute ? 1.2 : 1,
      );
    } else {
      // Skin tight: only small creases at the knee.
      for (final d in [-1.5, 1.5]) {
        p.line(o + fx - 3, knee + d, o + fx + 3, knee + d + 0.6, c.bottomShade);
      }
    }
  });
  switch (k) {
    case _Kind.cargo:
      paintWrapped(p, (o) {
        // The cargo pocket on the outside of the thigh: a patch with
        // pleated sides, its flap and a snap; a seam down the knee.
        final px = o + outer, top = row(0.55), bottom = row(0.92);
        p.rect(px - 5, top, px + 5, bottom, trim);
        paintCloth(
          p,
          s,
          Cloth.twill,
          px - 5,
          top,
          px + 5,
          bottom,
          base: trim,
          shade: shadeColor(trim, 0.75),
        );
        p.rect(px - 5, top, px - 4.2, bottom, shadeColor(trim, 0.7));
        p.rect(px + 4.2, top, px + 5, bottom, shadeColor(trim, 0.7));
        p.rect(px - 5, bottom - 0.8, px + 5, bottom, shadeColor(trim, 0.6));
        paintStitch(p, px - 3.8, top + 1, px - 3.8, bottom - 1.5, thread);
        paintStitch(p, px + 3.8, top + 1, px + 3.8, bottom - 1.5, thread);
        // A box pleat down its middle.
        p.line(px, top + 3, px, bottom - 1, shadeColor(trim, 0.72));
        // The flap, with the shadow it casts.
        p.rect(px - 5.4, top - 3.2, px + 5.4, top + 0.6, shadeColor(trim, 1.1));
        p.rect(px - 5.4, top + 0.6, px + 5.4, top + 1.4, shadeColor(trim, 0.6));
        paintStitch(p, px - 4.6, top - 0.6, px + 4.6, top - 0.6, thread);
        p.rect(px - 0.7, top - 1.4, px + 0.7, top, metal);
        // Knee darts.
        p.line(o + fx - 4, knee - 3, o + fx + 4, knee - 3, c.bottomShade);
        p.line(o + fx - 4, knee - 1.4, o + fx + 4, knee - 1.4, light);
      });
      _stack(p, s, [1.62, 1.86], row, fx, outer, back, light);
      _hemLine(p, s, hem, thread);
    case _Kind.parachute:
      paintWrapped(p, (o) {
        // Big soft folds, a zipped pocket slanting across the thigh, and
        // a zip down the outside of the shin.
        for (final (dx, t0, t1) in [
          (-6.0, 0.2, 0.8),
          (-1.0, 0.1, 0.95),
          (5.0, 0.3, 0.7),
          (-4.0, 1.1, 1.75),
          (3.0, 1.05, 1.8),
        ]) {
          paintFold(
            p,
            o + fx + dx,
            row(t0),
            o + fx + dx + 2,
            row(t1),
            c.bottomShade,
            light,
            width: 1.3,
          );
          paintFold(
            p,
            o + back + dx,
            row(t0 + 0.1),
            o + back + dx - 1.5,
            row(t1),
            c.bottomShade,
            light,
          );
        }
        p.line(
          o + outer - 4,
          row(0.45),
          o + outer + 4,
          row(0.68),
          trim,
          width: 1.2,
        );
        p.rect(
          o + outer + 3.4,
          row(0.68) - 0.8,
          o + outer + 4.6,
          row(0.68) + 1.4,
          metal,
        );
        p.rect(o + outer - 0.6, row(1.2), o + outer + 0.6, hem, trim);
        for (var y = row(1.2) + 0.5; y < hem; y += 1.5) {
          p.rect(o + outer - 0.3, y, o + outer + 0.3, y + 0.6, metal);
        }
      });
      // Gathered at the ankle: puckers into the elastic; a toggle on a
      // cord.
      p.tint(0, hem - 5, w, hem, c.bottomShade, (x, y) => (y - hem + 5) / 5);
      paintWrapped(p, (o) {
        for (var x = 0.0; x < w; x += 2.5) {
          p.line(o + x, hem - 3.5, o + x + 0.6, hem, c.bottomShade);
        }
        p.line(o + outer + 1, hem, o + outer + 2, hem + 4, trim);
        p.rect(o + outer + 1.2, hem + 3.6, o + outer + 3, hem + 5.4, metal);
      });
      p.rect(0, hem, w, h, shadeColor(c.bottom, 0.86));
      ribKnit(p, hem, h, c.bottomShade, max: 0.4);
      p.rect(0, hem, w, hem + 0.8, deep);
      p.rect(0, h - 1.2, w, h, c.line);
    case _Kind.flared:
      paintWrapped(p, (o) {
        // The flare's folds fanning to the hem.
        for (final dx in [-6.0, -1.5, 3.5, 8.0]) {
          paintFold(
            p,
            o + fx + dx * 0.3,
            row(1.55),
            o + fx + dx,
            hem - 2,
            c.bottomShade,
            light,
          );
        }
      });
      _hemLine(p, s, hem, thread);
      p.rect(0, hem, w, h, mixColor(c.bottomShade, c.line, 0.55));
    case _Kind.skinny:
      // Bunched at the ankle: a few short rings of crease.
      paintWrapped(p, (o) {
        for (final t in [1.68, 1.76, 1.86]) {
          p.line(o + fx - 5, row(t), o + fx + 4, row(t) + 0.8, c.bottomShade);
          p.line(
            o + back - 4,
            row(t) + 0.5,
            o + back + 4,
            row(t),
            c.bottomShade,
          );
        }
      });
      _hemLine(p, s, row(1.95), thread);
      p.rect(0, h - 1.2, w, h, c.line);
    case _Kind.joggers:
      paintWrapped(p, (o) {
        // A side pocket and soft folds gathering at the cuff.
        p.line(
          o + outer - 1,
          row(0.05),
          o + outer + 1.5,
          row(0.4),
          c.bottomShade,
        );
        for (final dx in [-4.0, 0.0, 4.0]) {
          paintFold(
            p,
            o + fx + dx,
            hem - 7,
            o + fx + dx + 1,
            hem - 1,
            c.bottomShade,
            light,
          );
        }
        paintFold(
          p,
          o + fx + 3,
          row(0.2),
          o + fx + 4.5,
          knee - 4,
          c.bottomShade,
          light,
        );
      });
      p.tint(0, hem - 3, w, hem, c.bottomShade, (x, y) => (y - hem + 3) / 3);
      // The ribbed cuff, and the ankle under it.
      final cuffEnd = row(1.93);
      p.rect(0, hem, w, cuffEnd, trim);
      ribKnit(p, hem, cuffEnd, shadeColor(trim, 0.75));
      p.rect(0, hem, w, hem + 0.7, mixColor(trim, c.line, 0.5));
      paintHemUnder(p, s, cuffEnd, trim);
      paintLegSkin(p, s, cuffEnd + 1.7, h, kneeRow: knee);
    case _Kind.capri:
      paintWrapped(p, (o) {
        // A little split at the outside of the hem, with two buttons.
        p.poly([
          (o + outer - 1, hem),
          (o + outer, hem - 4),
          (o + outer + 1, hem),
        ], mixColor(c.skinShade, c.line, 0.3));
        for (final y in [hem - 5.5, hem - 7.8]) {
          p.ellipse(o + outer + 1.6, y, 0.7, 0.7, trim);
        }
        paintFold(
          p,
          o + fx + 2,
          knee + 4,
          o + fx + 3,
          hem - 2,
          c.bottomShade,
          light,
        );
      });
      p.rect(0, hem - 2, w, hem, shadeColor(c.bottom, 1.08));
      paintStitch(p, 0, hem - 2.3, w, hem - 2.3, thread, on: 1.5);
      paintHemUnder(p, s, hem);
      paintLegSkin(p, s, hem + 1.7, h, kneeRow: knee);
  }
  // Under the top's hem.
  paintCast(p, 0, 5, deep, max: 0.7);
}

/// Folds stacked on the shoe at [ts]: lit on top, dark in the crease.
void _stack(
  Painter p,
  FacetSpec s,
  List<double> ts,
  double Function(double t) row,
  double fx,
  double outer,
  double back,
  int light,
) {
  final c = s.palette;
  for (final t in ts) {
    final y = row(t);
    p.rect(0, y - 1.2, p.w, y - 0.2, light, opacity: 0.4);
    paintWrapped(p, (o) {
      p.line(o + outer - 3, y + 1.4, o + outer + 3, y + 2.2, c.bottomShade);
      p.line(o + back - 4, y + 1.8, o + back + 3, y + 1, c.bottomShade);
      p.line(o + fx - 4, y + 0.6, o + fx + 3, y + 1.4, c.bottomShade);
    });
  }
}

/// A stitched hem ending at the row [hem], the dark of its underside
/// under it.
void _hemLine(Painter p, FacetSpec s, double hem, int thread) {
  final c = s.palette;
  p.rect(0, hem - 2.2, p.w, hem, shadeColor(c.bottom, 1.1));
  paintStitch(p, 0, hem - 2.4, p.w, hem - 2.4, thread, on: 1.5);
  if (hem < p.h - 1) paintHemUnder(p, s, hem);
}

SeatLook _seatLook(_Kind k) => switch (k) {
  _Kind.cargo => const SeatLook(cloth: Cloth.twill),
  _Kind.parachute => const SeatLook(
    cloth: Cloth.nylon,
    waist: Waist.cord,
    fly: false,
    pockets: false,
  ),
  _Kind.flared => const SeatLook(cloth: Cloth.denim, rise: -0.03),
  _Kind.skinny => const SeatLook(cloth: Cloth.denim, ridge: false),
  _Kind.joggers => const SeatLook(
    cloth: Cloth.fleece,
    waist: Waist.cord,
    fly: false,
    backPockets: false,
  ),
  _Kind.capri => const SeatLook(cloth: Cloth.twill, backPockets: false),
};

void _seat(Painter p, FacetSpec s, double from, _Kind k) {
  final c = s.palette;
  final denim = _cloth(k) == Cloth.denim;
  paintBottomSeat(
    p,
    s,
    from,
    _seatLook(k),
    thread: denim ? bottomTrimOf(s, bottomThread(c)) : null,
    band: k == _Kind.joggers
        ? bottomTrimOf(s, shadeColor(c.bottom, 0.85))
        : null,
  );
  if (k == _Kind.joggers) {
    // The waist's rib in the cuffs' colour.
    final row = torsoRowOf(s, p.h);
    final band = seatBandRow(s, _seatLook(k), row);
    final trim = bottomTrimOf(s, shadeColor(c.bottom, 0.85));
    p.rect(0, band, p.w, band + 2.6, trim);
    ribKnit(p, band, band + 2.6, shadeColor(trim, 0.75));
    final cord = mixColor(trim, _white, 0.6);
    final fx = Tex.torsoFront * p.w;
    p.line(fx - 1, band + 2, fx - 2.2, band + 6.5, cord);
    p.line(fx + 1, band + 2, fx + 1.8, band + 5.5, cord);
  }
  if (k == _Kind.parachute) {
    // Seamed panels and a sheen over the hips.
    final fx = Tex.torsoFront * p.w;
    final row = torsoRowOf(s, p.h);
    final hip = math.max(from + 1, row(s.hipsY) - 2);
    paintWrapped(p, (o) {
      for (final d in [-1.0, 1.0]) {
        p.line(
          o + fx + d * 8,
          hip,
          o + fx + d * 10,
          p.h,
          bottomTrimOf(s, 0xFF1C1C22),
        );
      }
    });
  }
}

BottomPart _part(
  _Kind k,
  String id,
  String label,
  double ease,
  List<String> channels,
  List<Colorway> colorways,
) => BottomPart(
  defaultFinish: FabricFinish.redraw,
  id: id,
  label: label,
  fit: (f) => _fit(f, k),
  seatEase: ease,
  paintLeg: (p, s) => _paintLeg(p, s, k),
  paintSeat: (p, s, from) => _seat(p, s, from, k),
  channels: channels,
  colorways: colorways,
);

const _trimMetal = [
  ColorChannel.bottom,
  ColorChannel.bottomTrim,
  ColorChannel.bottomMetal,
];

/// The trousers, in the order the creator lists them.
final List<BottomPart> pants = [
  _part(
    _Kind.cargo,
    'pants_cargo_baggy',
    'Cargo pants',
    1.18,
    _trimMetal,
    const [
      Colorway('Lilac, moss pockets', {
        ColorChannel.bottom: 0xFFB8A4E0,
        ColorChannel.bottomTrim: 0xFF5E6E2A,
        ColorChannel.bottomMetal: 0xFFE8E4D8,
      }),
      Colorway('Safety orange, slate pockets', {
        ColorChannel.bottom: 0xFFF2702A,
        ColorChannel.bottomTrim: 0xFF3E4A5A,
        ColorChannel.bottomMetal: 0xFF2A2A30,
      }),
      Colorway('Teal, mustard pockets', {
        ColorChannel.bottom: 0xFF1E7A7E,
        ColorChannel.bottomTrim: 0xFFE0A82A,
        ColorChannel.bottomMetal: 0xFFD8D8DC,
      }),
      Colorway('Khaki', {
        ColorChannel.bottom: 0xFFA98A4B,
        ColorChannel.bottomTrim: 0xFF94783E,
        ColorChannel.bottomMetal: 0xFF6A5A3A,
      }),
    ],
  ),
  _part(
    _Kind.parachute,
    'pants_parachute_shiny',
    'Parachute pants',
    1.2,
    _trimMetal,
    const [
      Colorway('Ultraviolet, lime zips', {
        ColorChannel.bottom: 0xFF6A3AD8,
        ColorChannel.bottomTrim: 0xFFB8F03A,
        ColorChannel.bottomMetal: 0xFFE8E8F0,
      }),
      Colorway('Bubblegum, chrome', {
        ColorChannel.bottom: 0xFFFF9AC8,
        ColorChannel.bottomTrim: 0xFF3A3A48,
        ColorChannel.bottomMetal: 0xFFE8ECF4,
      }),
      Colorway('Tangerine, cobalt zips', {
        ColorChannel.bottom: 0xFFF06A1C,
        ColorChannel.bottomTrim: 0xFF1E3AC8,
        ColorChannel.bottomMetal: 0xFFDADDE6,
      }),
      Colorway('Silver, black', {
        ColorChannel.bottom: 0xFFC6CAD4,
        ColorChannel.bottomTrim: 0xFF1C1C22,
        ColorChannel.bottomMetal: 0xFF8A8E98,
      }),
    ],
  ),
  _part(
    _Kind.flared,
    'jeans_flared',
    'Flared jeans',
    1.1,
    [ColorChannel.bottom, ColorChannel.bottomTrim, ColorChannel.bottomMetal],
    const [
      Colorway('Bottle green denim, pink stitch', {
        ColorChannel.bottom: 0xFF1E5A44,
        ColorChannel.bottomTrim: 0xFFFF7AB0,
        ColorChannel.bottomMetal: 0xFFE0B04A,
      }),
      Colorway('Ice lilac denim', {
        ColorChannel.bottom: 0xFFC2B4E8,
        ColorChannel.bottomTrim: 0xFF6A4AB8,
        ColorChannel.bottomMetal: 0xFFD8D8E0,
      }),
      Colorway('Rust denim, cream stitch', {
        ColorChannel.bottom: 0xFFB0522A,
        ColorChannel.bottomTrim: 0xFFF2E6C8,
        ColorChannel.bottomMetal: 0xFFC89A4A,
      }),
      Colorway('Mid wash', {
        ColorChannel.bottom: 0xFF4F78B5,
        ColorChannel.bottomTrim: 0xFFE0B060,
        ColorChannel.bottomMetal: 0xFFC89A4A,
      }),
    ],
  ),
  _part(
    _Kind.skinny,
    'jeans_skinny',
    'Skinny jeans',
    1.04,
    [ColorChannel.bottom, ColorChannel.bottomTrim, ColorChannel.bottomMetal],
    const [
      Colorway('Acid pink', {
        ColorChannel.bottom: 0xFFE86AA8,
        ColorChannel.bottomTrim: 0xFFFFE0F0,
        ColorChannel.bottomMetal: 0xFFE8E8EE,
      }),
      Colorway('Cobalt, yellow stitch', {
        ColorChannel.bottom: 0xFF2A48C8,
        ColorChannel.bottomTrim: 0xFFF5D82A,
        ColorChannel.bottomMetal: 0xFFDADCE4,
      }),
      Colorway('White, black stitch', {
        ColorChannel.bottom: 0xFFEDEBE4,
        ColorChannel.bottomTrim: 0xFF2A2A30,
        ColorChannel.bottomMetal: 0xFF3A3A40,
      }),
      Colorway('Black', {
        ColorChannel.bottom: 0xFF24242C,
        ColorChannel.bottomTrim: 0xFF6A6A74,
        ColorChannel.bottomMetal: 0xFFB8BCC4,
      }),
    ],
  ),
  _part(
    _Kind.joggers,
    'pants_jogger_cuffed',
    'Cuffed joggers',
    1.12,
    [ColorChannel.bottom, ColorChannel.bottomTrim],
    const [
      Colorway('Mint, grape cuffs', {
        ColorChannel.bottom: 0xFF9EE8C4,
        ColorChannel.bottomTrim: 0xFF5A2A8A,
      }),
      Colorway('Mustard, navy cuffs', {
        ColorChannel.bottom: 0xFFE0B02A,
        ColorChannel.bottomTrim: 0xFF1E2A5A,
      }),
      Colorway('Hot pink, black cuffs', {
        ColorChannel.bottom: 0xFFFF4A9A,
        ColorChannel.bottomTrim: 0xFF1C1C22,
      }),
      Colorway('Heather grey', {
        ColorChannel.bottom: 0xFFA4A6AE,
        ColorChannel.bottomTrim: 0xFF8C8E96,
      }),
    ],
  ),
  _part(
    _Kind.capri,
    'pants_capri',
    'Capri pants',
    1.06,
    [ColorChannel.bottom, ColorChannel.bottomTrim, ColorChannel.bottomMetal],
    const [
      Colorway('Seafoam, coral buttons', {
        ColorChannel.bottom: 0xFF8ED8C0,
        ColorChannel.bottomTrim: 0xFFFF6A5A,
        ColorChannel.bottomMetal: 0xFFE8E8EE,
      }),
      Colorway('Tomato, navy buttons', {
        ColorChannel.bottom: 0xFFE0442E,
        ColorChannel.bottomTrim: 0xFF1E2A5A,
        ColorChannel.bottomMetal: 0xFFE8E8EE,
      }),
      Colorway('Periwinkle, lemon buttons', {
        ColorChannel.bottom: 0xFF8A9AF0,
        ColorChannel.bottomTrim: 0xFFF5E03A,
        ColorChannel.bottomMetal: 0xFFE8E8EE,
      }),
      Colorway('Stone', {
        ColorChannel.bottom: 0xFFD8CCB4,
        ColorChannel.bottomTrim: 0xFF8A7A5A,
        ColorChannel.bottomMetal: 0xFFB8A06A,
      }),
    ],
  ),
];
