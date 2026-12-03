import 'dart:math' as math;

import 'package:engine3d/engine3d.dart' show Vector3;

import '../body.dart';
import '../fit.dart';
import '../layer.dart' show hemShadeLight, torsoOutlineAt;
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'patterns.dart';

/// What the bottoms share (`pants.dart`, `shorts.dart`, `skirts.dart`,
/// `overalls.dart`, `leggings.dart`): legs cut from the body's own bare
/// leg, the cloths they are made of, the seat on the torso picture, and
/// the skirt: a tube of its own round the legs.

const _white = 0xFFFFFFFF;

/// The bare leg's radius at [t] along it (0 the top, 1 the knee, 2 the
/// ankle).
double bareLegR(BodyForm f, double t) {
  final pts = [
    (-0.12, f.thighR * 0.88),
    (0.3, f.thighR),
    (1.0, f.kneeR),
    (1.35, f.calfR),
    (1.7, (f.calfR + f.ankleR) / 2),
    (2.0, f.ankleR),
  ];
  if (t <= pts.first.$1) return pts.first.$2;
  for (var i = 0; i + 1 < pts.length; i++) {
    final (t0, r0) = pts[i];
    final (t1, r1) = pts[i + 1];
    if (t <= t1) return r0 + (r1 - r0) * (t - t0) / (t1 - t0);
  }
  return pts.last.$2;
}

/// A ring of a leg at [t], [r] round. [apart]: wide legs stand apart
/// instead of running into each other (as the baggy jeans do).
LimbRing legRing(
  BodyForm f,
  double t,
  double r, {
  double z = 0,
  double x = 0,
  double? v,
  bool apart = false,
}) {
  final b = f.base;
  final at = b.legX + b.stance * (t / 2).clamp(0.0, 1.0);
  final away = apart && t >= 0 ? math.max(0.0, r - at - 0.006) : 0.0;
  return LimbRing(t, r, z: z, x: x + away, v: v);
}

/// The bare leg from [from] (just under a hem) down to the ankle.
List<LimbRing> bareLegFrom(
  BodyForm f,
  double from, {
  double Function(double t)? v,
}) => [
  for (final t in [from, 0.7, 1.0, 1.32, 1.65, 2.0])
    if (t >= from && (t == from || t - from > 0.15))
      LimbRing(t, bareLegR(f, t), v: v?.call(t)),
];

/// What a bottom is made of.
enum Cloth { denim, twill, nylon, fleece, lycra }

/// The cloth's light (its highlight colour), from [base].
int clothLight(Cloth k, int base) => switch (k) {
  Cloth.nylon => mixColor(base, _white, 0.5),
  Cloth.lycra => mixColor(base, _white, 0.38),
  _ => shadeColor(base, 1.25),
};

/// Lays [k] over the box in [base] / [shade] (the bottom's own colours if
/// not given): the lab's cloth if the bottom is finished in it, or its
/// painted weave.
void paintCloth(
  Painter p,
  FacetSpec s,
  Cloth k,
  double x0,
  double y0,
  double x1,
  double y1, {
  int? base,
  int? shade,
}) {
  final c = s.palette;
  final b = base ?? c.bottom, sh = shade ?? c.bottomShade;
  final light = clothLight(k, b);
  bool over(String m, double strength) => clothOver(
    p,
    s,
    'bottom',
    m,
    x0,
    y0,
    x1,
    y1,
    b,
    sh,
    light,
    strength: strength,
  );
  switch (k) {
    case Cloth.denim:
      if (!over(isDark(b) ? 'denim_black' : 'denim_blue', 0.75)) {
        denimWeave(p, x0, y0, x1, y1, light, sh);
      }
    case Cloth.twill:
      if (!over('denim_blue', 0.32)) denimSpeckle(p, x0, y0, x1, y1, light);
    case Cloth.nylon:
      over('nylon_crinkle', 0.55);
    case Cloth.fleece:
      if (!over('jersey_brushed_brown', 0.45)) {
        denimSpeckle(p, x0, y0, x1, y1, shadeColor(b, 0.92));
      }
    case Cloth.lycra:
      over('jersey_dark_b', 0.25);
  }
}

/// The thread of denim and twill topstitching: [own] if the bottom has
/// a trim colour of its own, or a warm gold over the cloth.
int bottomThread(FacetPalette c, [int? own]) =>
    own ?? mixColor(shadeColor(c.bottom, 1.3), 0xFFE0B060, 0.4);

/// The bottom's own second colour, or [orElse].
int bottomTrimOf(FacetSpec s, int orElse) =>
    s.palette.gearColor(ColorChannel.bottomTrim, orElse);

/// The bottom's own hardware colour, or [orElse].
int bottomMetalOf(FacetSpec s, [int orElse = 0xFFC8C8CC]) =>
    s.palette.gearColor(ColorChannel.bottomMetal, orElse);

/// How a waistband is made.
enum Waist {
  /// Belt loops, a button and a fly.
  jeans,

  /// An elastic band.
  elastic,

  /// An elastic band with a drawcord.
  cord,

  /// A skirt's plain band, buttoned at the front.
  skirt,

  /// A wide flat band (leggings, bike shorts).
  flat,
}

/// How a bottom's seat (on the torso picture) looks.
class SeatLook {
  const SeatLook({
    required this.cloth,
    this.waist = Waist.jeans,
    this.fly = true,
    this.pockets = true,
    this.backPockets = true,
    this.rise = 0,
    this.ridge = true,
  });
  final Cloth cloth;
  final Waist waist;
  final bool fly, pockets, backPockets;

  /// How much higher than usual the waistband sits (body units).
  final double rise;

  /// Folds fanning from the crotch (none on skin-tight cloth).
  final bool ridge;
}

/// The waistband's row on the torso picture of [s] for [k].
double seatBandRow(FacetSpec s, SeatLook k, double Function(double y) row) {
  final u = s.neckY - s.hipsY;
  return row(s.spineY - (0.1 - k.rise) * u);
}

/// The torso picture's row of height [y] on [s].
double Function(double y) torsoRowOf(FacetSpec s, double h) {
  final top = s.torso.last.y, bottom = s.torso.first.y;
  return (y) => (top - y) / (top - bottom) * h;
}

/// The seat of a bottom on the torso picture, from the row [from] down:
/// the cloth, its waistband, fly, pockets and the folds from the crotch.
/// [trim] colours an elastic band's drawcord and a skirt's button.
void paintBottomSeat(
  Painter p,
  FacetSpec s,
  double from,
  SeatLook k, {
  int? thread,
  int? band,
}) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final row = torsoRowOf(s, h);
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  final light = clothLight(k.cloth, c.bottom);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final st = thread ?? bottomThread(c);
  final bandRow = math.max(from, seatBandRow(s, k, row));
  final bandColor = band ?? shadeColor(c.bottom, 1.08);
  p.rect(0, from, w, h, c.bottom);
  paintCloth(p, s, k.cloth, 0, from, w, h);
  paintSideShade(p, tf, from, h, c.bottomShade);
  if (k.cloth == Cloth.nylon || k.cloth == Cloth.lycra) {
    nylonSheen(p, bandRow + 3, h - 2, light, (x, y) {
      final d = ((x - fx + 3) / w) % 1;
      return 1 - (d > 0.5 ? 1 - d : d) / 0.05;
    }, max: k.cloth == Cloth.lycra ? 0.35 : 0.5);
  }
  final hipRow = row(s.hipsY - 0.04 * (s.neckY - s.hipsY));
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      if (k.ridge) {
        paintFold(
          p,
          o + fx + d * 1.5,
          h - 2.5,
          o + fx + d * 8.5,
          h - 7,
          c.bottomShade,
          light,
        );
      }
      if (k.pockets) {
        p.path([
          (o + fx + d * 5, bandRow + 2.2),
          (o + fx + d * 8.5, bandRow + 4),
          (o + fx + d * 11, bandRow + 7.5),
        ], c.bottomShade);
        paintStitch(
          p,
          o + fx + d * 4.6,
          bandRow + 3.4,
          o + fx + d * 9.8,
          bandRow + 8,
          st,
        );
      }
      if (k.backPockets) {
        final px = o + bx + d * 6.5;
        p.poly([
          (px - 3.5, bandRow + 5),
          (px + 3.5, bandRow + 5),
          (px + 3.5, bandRow + 10.5),
          (px, bandRow + 12),
          (px - 3.5, bandRow + 10.5),
        ], shadeColor(c.bottom, 1.1));
        p.path([
          (px - 3.5, bandRow + 5),
          (px - 3.5, bandRow + 10.5),
          (px, bandRow + 12),
          (px + 3.5, bandRow + 10.5),
          (px + 3.5, bandRow + 5),
        ], c.bottomShade);
        paintStitch(p, px - 2.5, bandRow + 6.2, px + 2.5, bandRow + 6.2, st);
      }
      if (k.waist == Waist.jeans) {
        for (final lx in [fx + d * 7, bx + d * 6]) {
          p.rect(
            o + lx - 0.6,
            bandRow - 0.3,
            o + lx + 0.6,
            bandRow + 2.2,
            light,
          );
        }
      }
    }
    // The seams down the middle, front and back.
    if (k.fly) {
      p.line(o + fx, bandRow + 2, o + fx, h, c.bottomShade);
      paintStitch(
        p,
        o + fx + 2,
        bandRow + 2.5,
        o + fx + 2,
        math.max(bandRow + 4, hipRow + 1),
        st,
      );
    } else if (k.waist != Waist.skirt) {
      p.line(o + fx, math.max(bandRow + 2, hipRow), o + fx, h, c.bottomShade);
    }
    if (k.waist != Waist.skirt) {
      p.line(o + bx, bandRow + 3, o + bx, h, c.bottomShade);
    }
  });
  if (bandRow > from + 0.5) p.rect(0, from, w, bandRow, c.bottom);
  switch (k.waist) {
    case Waist.jeans:
      p.rect(0, bandRow, w, bandRow + 2, bandColor);
      p.rect(0, bandRow + 2, w, bandRow + 2.6, c.bottomShade);
      paintStitch(p, 0, bandRow + 0.5, w, bandRow + 0.5, st, on: 1.5);
      p.rect(
        fx - 0.8,
        bandRow + 0.4,
        fx + 0.8,
        bandRow + 1.8,
        bottomMetalOf(s, st),
      );
    case Waist.elastic || Waist.cord:
      p.rect(0, bandRow, w, bandRow + 2.6, shadeColor(c.bottom, 0.92));
      ribKnit(p, bandRow, bandRow + 2.6, c.bottomShade);
      p.rect(0, bandRow + 2.6, w, bandRow + 3.2, c.bottomShade);
      if (k.waist == Waist.cord) {
        final cord = bottomTrimOf(s, mixColor(c.bottom, _white, 0.7));
        paintWrapped(p, (o) {
          p.line(o + fx - 1, bandRow + 2, o + fx - 2.2, bandRow + 6.5, cord);
          p.line(o + fx + 1, bandRow + 2, o + fx + 1.8, bandRow + 5.5, cord);
        });
      }
    case Waist.skirt:
      p.rect(0, bandRow, w, bandRow + 2.2, bandColor);
      p.rect(0, bandRow + 2.2, w, bandRow + 2.8, c.bottomShade);
      p.ellipse(fx, bandRow + 1.1, 0.8, 0.8, bottomMetalOf(s, st));
    case Waist.flat:
      p.rect(0, bandRow, w, bandRow + 3.4, shadeColor(c.bottom, 0.94));
      p.rect(0, bandRow + 3.4, w, bandRow + 3.9, c.bottomShade);
      p.rect(0, bandRow, w, bandRow + 0.6, light, opacity: 0.5);
  }
  paintCast(p, from, 3.5, deep, max: 0.9);
}

/// Folds behind the knee at [knee] and the knee's bag in front; [fx] is
/// the front's column, [back] the back's.
void paintKnee(
  Painter p,
  double o,
  double fx,
  double back,
  double knee,
  int shade, {
  double size = 1,
}) {
  p.poly([
    (o + fx - 5 * size, knee + 1),
    (o + fx, knee + 2.4),
    (o + fx + 5 * size, knee + 0.6),
    (o + fx + 5 * size, knee + 1.6),
    (o + fx, knee + 3.6),
    (o + fx - 5 * size, knee + 2.2),
  ], shade);
  for (final d in [-1.0, 1.0]) {
    p.line(o + back + d * 4 * size, knee - 2, o + back, knee + 1.5, shade);
    p.line(o + back + d * 4 * size, knee + 2.5, o + back, knee + 5, shade);
  }
}

/// The dark underside of a hem at row [hem] (the narrower ring under it
/// is moved 1.6 texels down the picture: see `buildLeg`).
void paintHemUnder(Painter p, FacetSpec s, double hem, [int? cloth]) {
  final c = s.palette;
  p.rect(
    0,
    hem,
    p.w,
    hem + 1.7,
    mixColor(cloth ?? c.bottomShade, c.line, 0.55),
  );
}

// ---------------------------------------------------------------------------
// Skirts.

/// How a skirt is cut: a tube of its own ([skirtSides] round) from the
/// seat at the hips down to its hem, sorted with the legs inside it; its
/// picture is the top of the leg picture (one half of the skirt, the
/// middle of the back at the left edge and of the front at the right,
/// mirrored onto the other half), the bare legs under the rest.
class SkirtCut {
  const SkirtCut({
    required this.hemT,
    required this.flare,
    this.mid = const [],
    this.rows = 18,
    this.follow = 0.5,
  });

  /// Where the hem is, along the leg (0 the top, 1 the knee).
  final double hemT;

  /// How much wider than the hips the hem is.
  final double flare;

  /// Rings between the hips and the hem: (fraction of the way down, how
  /// much of [flare] they have).
  final List<(double, double)> mid;

  /// Rows of the leg picture the skirt takes (the rest is the legs).
  final int rows;

  /// How much the hem goes with the legs as they move (0: with the hips).
  final double follow;

  /// The leg picture's row (0..1) where the dark under the skirt is, and
  /// where the bare legs below it begin.
  double get underV => rows / Tex.leg.h;
  double get skinV => (rows + 2) / Tex.leg.h;
}

const skirtSides = 16;

/// Height of the leg's point [t] on [s].
double legY(FacetSpec s, double t) => t <= 1
    ? s.legTopY - t * (s.legTopY - s.kneeY)
    : s.kneeY - (t - 1) * (s.kneeY - s.ankleY);

/// The legs under a skirt [k]: thinner than bare at the top (they must
/// stay inside it), in the dark under it, bare from its hem down.
List<LimbRing> skirtLegs(BodyForm f, SkirtCut k) {
  final span = 2 - k.hemT;
  double v(double t) =>
      t < k.hemT ? k.underV : k.skinV + (1 - k.skinV) * (t - k.hemT) / span;
  return [
    LimbRing(-0.04, f.thighR * 0.7, v: k.underV),
    if (k.hemT > 1.25) LimbRing(1.0, f.kneeR, v: k.underV),
    // (Dark inside the skirt right down to just above its hem.)
    LimbRing(k.hemT - 0.1, bareLegR(f, k.hemT - 0.1) * 0.97, v: k.underV),
    LimbRing(k.hemT, bareLegR(f, k.hemT), v: v(k.hemT)),
    for (final t in [0.7, 1.0, 1.45, 2.0])
      if (t - k.hemT > 0.15) LimbRing(t, bareLegR(f, t), v: v(t)),
  ];
}

/// The leg picture's row (texels) of [t] under the skirt [k].
double skirtLegRow(SkirtCut k, double t, double h) {
  if (t < k.hemT) return k.underV * h;
  return (k.skinV + (1 - k.skinV) * (t - k.hemT) / (2 - k.hemT)) * h;
}

/// The seat's top ring on [s] (the last before the top's hem folds over
/// it) and the rings up to it.
List<TorsoRing> _seat(FacetSpec s) {
  final t = s.torso;
  for (var i = 0; i + 1 < t.length; i++) {
    if (t[i + 1].y <= t[i].y) return t.sublist(0, i + 1);
  }
  return t;
}

/// Where the skirt of [s] starts: the hips, or higher up under a short top
/// (the top's hem, or a little under it).
double skirtTopY(FacetSpec s) {
  final seat = _seat(s);
  final hipY = s.hipsY - 0.04 * (s.neckY - s.hipsY);
  return math.min(hipY, seat.last.y);
}

/// The torso picture's row (0..1) at the skirt's top on [s], from the
/// rows the seat's rings really have.
double skirtTopRow(FacetSpec s) {
  final seat = _seat(s);
  final vs = torsoRows(s);
  final y = skirtTopY(s);
  for (var i = 0; i + 1 < seat.length; i++) {
    final lo = seat[i], hi = seat[i + 1];
    if (y < lo.y || y > hi.y || hi.y - lo.y < 1e-9) continue;
    return vs[i] + (vs[i + 1] - vs[i]) * (y - lo.y) / (hi.y - lo.y);
  }
  return y <= seat.first.y ? vs.first : vs[seat.length - 1];
}

/// The skirt's rings, top to bottom: each [skirtSides] points.
List<(List<Vector3>, double)> _skirtRings(FacetSpec s, SkirtCut k) {
  final seat = _seat(s);
  final topY = skirtTopY(s);
  final at = torsoOutlineAt(seat, topY) ?? seat.last;
  // The legs at the top must be inside it.
  final legR = s.leg.first.rx;
  final reach = s.legX + legR + 0.008;
  final sx = math.max(1.0, reach / at.w);
  final sf = math.max(1.0, (legR + 0.008) / at.front);
  final sb = math.max(1.0, (legR + 0.008) / at.back);
  // The top: the seat's own outline (eight corners, and the middle of
  // each side between them), so the two meet without a step.
  final eight = ringPoints(
    Vector3(0, topY, at.z),
    Tex.torsoSides,
    at.w * sx,
    at.front * sf,
    at.back * sb,
    square: at.square,
  );
  final top = <Vector3>[
    for (var i = 0; i < skirtSides; i++)
      i.isOdd
          ? eight[i ~/ 2]
          : (eight[(i ~/ 2 - 1) % 8] + eight[(i ~/ 2) % 8]) / 2.0,
  ];
  final hemY = legY(s, k.hemT);
  final out = [(top, topY)];
  for (final (f, g) in [...k.mid, (1.0, 1.0)]) {
    final y = topY + (hemY - topY) * f;
    final grow = 1 + (k.flare - 1) * g;
    out.add((
      ringPoints(
        Vector3(0, y, at.z),
        skirtSides,
        at.w * sx * grow,
        at.front * sf * grow,
        at.back * sb * grow,
        turn: 0,
        square: 0.15,
      ),
      y,
    ));
  }
  return out;
}

/// The joints a skirt's point follows: the hips at the top, toward the
/// legs further down (the side over each leg goes with it).
Wt _skirtWeight(double f, double xn, double follow) {
  final k = follow * f * f;
  if (k <= 0.01) return const Wt(FJ.hips);
  final right = FJ.mirror(FJ.upperLegL);
  if (f >= 1 && follow >= 0.6) {
    return Wt(FJ.upperLegL, right, ((1 - xn) / 2).clamp(0.0, 1.0));
  }
  if (xn.abs() < 0.05) return const Wt(FJ.hips);
  return Wt(FJ.hips, xn > 0 ? FJ.upperLegL : right, k * xn.abs());
}

/// Builds the skirt [k] of [s] into [b], and the dark plate across its
/// hem into [shade]: seen from below there is shade up inside it, never
/// the background (the legs and the seat are drawn over the plate: it is
/// sorted behind everything).
void buildSkirt(FacetBuilder b, FacetBuilder shade, FacetSpec s, SkirtCut k) {
  final rings = _skirtRings(s, k);
  final topY = rings.first.$2, hemY = rings.last.$2;
  final half = skirtSides ~/ 2;
  final idx = <List<int>>[];
  final ws = <List<Wt>>[];
  for (final (pts, y) in rings) {
    final f = (topY - y) / (topY - hemY);
    final w = pts.map((p) => p.x.abs()).reduce(math.max);
    final row = <int>[], wr = <Wt>[];
    for (final p in pts) {
      final wt = _skirtWeight(f, p.x / w, k.follow);
      row.add(b.vert(p, wt));
      wr.add(wt);
    }
    idx.add(row);
    ws.add(wr);
  }
  double u(int i) => 1 - (i - half).abs() / half;
  final vHem = (k.rows - 0.6) / Tex.leg.h;
  for (var j = 0; j + 1 < rings.length; j++) {
    final v0 = vHem * j / (rings.length - 1);
    final v1 = vHem * (j + 1) / (rings.length - 1);
    final inside = Vector3(0, (rings[j].$2 + rings[j + 1].$2) / 2, 0);
    for (var i = 0; i < skirtSides; i++) {
      final i1 = (i + 1) % skirtSides;
      b.polyFacing(
        [idx[j][i], idx[j][i1], idx[j + 1][i1], idx[j + 1][i]],
        [
          Tex.leg.at(u(i), v0),
          Tex.leg.at(u(i1), v0),
          Tex.leg.at(u(i1), v1),
          Tex.leg.at(u(i), v1),
        ],
        inside,
      );
    }
  }
  // The plate under the hem, facing down: one flat polygon (it is
  // sorted behind everything, so its long triangles never matter).
  final hem = rings.last.$1;
  final texel = Tex.leg.at(0.5, (k.rows + 1) / Tex.leg.h);
  final rim = [
    for (var i = 0; i < skirtSides; i++)
      shade.vert(hem[i], ws.last[i], shade: hemShadeLight),
  ];
  shade.polyFacing(rim, [for (final _ in rim) texel], Vector3(0, hemY + 1, 0));
}

/// The skirt's picture's rows: (row of its top, row of its hem) on the
/// leg picture, in texels.
(double, double) skirtRows(SkirtCut k, double h) =>
    (0, (k.rows - 0.6) / Tex.leg.h * h);

/// The dark under a skirt and the bare legs below it, on the leg picture.
void paintSkirtLegs(Painter p, FacetSpec s, SkirtCut k) {
  final c = s.palette;
  final h = p.h;
  final skin = k.skinV * h;
  paintLegSkin(p, s, skin, h, kneeRow: skirtLegRow(k, 1, h));
  p.rect(0, k.underV * h, p.w, skin, mixColor(c.bottomShade, c.line, 0.6));
  // In the skirt's shade just under its hem.
  p.tint(
    0,
    skin,
    p.w,
    skin + 3,
    c.skinShade,
    (x, y) => 1 - (y - skin) / 3,
    max: 0.7,
  );
}

/// [s]'s skirt's lining: the seat below where the skirt starts is inside
/// it (seen only from below), a plain dark shade of the cloth.
void paintSkirtLining(Painter p, FacetSpec s) {
  final c = s.palette;
  // (Its cloth for a few rows first: where the skirt's top meets the
  // seat they may sort either way.)
  final from = skirtTopRow(s) * p.h + 3;
  if (from < p.h) {
    final dark = mixColor(c.bottomShade, c.line, 0.6);
    p.tint(0, from - 2, p.w, from, dark, (x, y) => (y - from + 2) / 2);
    p.rect(0, from, p.w, p.h, dark);
  }
}
