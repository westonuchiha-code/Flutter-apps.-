import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../fit.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'patterns.dart';
import 'print_panel.dart';

const _white = 0xFFFFFFFF;

/// Sweats: `sweat_crewneck_raglan` (a crewneck sweatshirt with raglan
/// sleeves in a second colour) and `hoodie_pullover_kangaroo` (a pullover
/// hoodie: the hood lying down behind, drawcords, a pouch pocket). Both
/// are loose fleece to the hips with long sleeves, ribbed at the cuffs
/// and the hem, and take big prints on the chest and the back.
TopFit _fitOf(BodyForm f, {required double neck}) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.06 * u;
  final hip = f.hips, sh = f.shoulders;
  // The rib draws the hem in; the body blouses out over it.
  final hem = TorsoRing(
    hemY,
    math.max(hip.w * 1.2, b.legX + f.thighR),
    math.max(hip.front * 1.22, f.thighR * 1.1),
    math.max(hip.back * 1.22, f.thighR * 1.1),
    square: 0.45,
  );
  return (
    torso: [
      hem,
      TorsoRing(
        hemY + 0.1 * u,
        hem.w * 1.1,
        hem.front * 1.12,
        hem.back * 1.12,
        square: 0.45,
      ),
      f.ring(f.y(3.1), ease: 1.36, add: 0.014),
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * 1.18,
        sh.front * 1.2,
        sh.back * 1.2,
      ),
      TorsoRing(
        b.neckY + 0.035 * u,
        b.neckR * neck,
        b.neckR * (neck - 0.1),
        b.neckR * (neck - 0.15),
      ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.75, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.62),
      LimbRing(1, f.elbowR * 1.8),
      LimbRing(1.62, f.foreArmR * 1.85),
      LimbRing(_cuff, f.wristR * 1.75),
      LimbRing(_cuff + 0.02, f.wristR * 1.36),
      LimbRing(2, f.wristR * 1.28),
    ],
  );
}

TopFit _crewFit(BodyForm f) => _fitOf(f, neck: 1.85);
TopFit _hoodFit(BodyForm f) => _fitOf(f, neck: 2.05);

/// Where the sleeve gathers into its cuff along the arm (2: the wrist).
const _cuff = 1.8;

/// Rows of the hem's rib on the torso picture.
const _rib = 4.6;

bool _fleece(
  Painter p,
  FacetSpec s,
  double y0,
  double y1,
  int base,
  int shade, {
  bool Function(int tx, int ty)? where,
}) => clothOver(
  p,
  s,
  'top',
  'jersey_brushed_brown',
  0,
  y0,
  p.w,
  y1,
  base,
  shade,
  mixColor(base, _white, 0.4),
  strength: 0.4,
  where: where,
);

/// The body both share: fleece, folds, the ribbed hem. Returns the rows
/// of the hem and the chest.
(double, double) _body(
  Painter p,
  FacetSpec s,
  int ribColor,
  int ribShade, {
  void Function(double hem, double chest)? cloth,
}) {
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
  p.rect(0, 0, w, hem, c.top);
  // (Its own cloth, a knit's stitches and bands, or fleece.)
  if (cloth != null) {
    cloth(hem, chest);
  } else {
    _fleece(p, s, 0, hem, c.top, c.topShade);
  }
  paintSideShade(p, tf, 0, hem, c.topShade);
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      // Thick cloth: a few broad folds, bunching over the rib.
      paintFold(
        p,
        o + fx + d * 12.5,
        chest + 4,
        o + fx + d * 10.5,
        hem - _rib - 2,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 12,
        chest + 4,
        o + bx + d * 9.5,
        hem - _rib - 2,
        c.topShade,
        light,
      );
    }
    for (final dx in [-9.0, -4.0, 3.0, 8.0]) {
      paintFold(
        p,
        o + fx + dx,
        hem - _rib - 4.5,
        o + fx + dx + 1,
        hem - _rib - 0.8,
        c.topShade,
        light,
      );
    }
  });
  // The ribbed hem, its shadow above, dark beneath.
  paintCast(p, hem - _rib - 1.6, 1.6, c.topShade, max: 0.5);
  p.rect(0, hem - _rib, w, hem, ribColor);
  ribKnit(p, hem - _rib, hem, ribShade);
  p.rect(0, hem - _rib, w, hem - _rib + 0.6, ribShade);
  p.rect(0, hem, w, hem + 1.8, mixColor(ribShade, c.line, 0.6));
  return (hem, chest);
}

/// A long sleeve in [color], ribbed at the cuff in [ribColor].
void _sleeve(
  Painter p,
  FacetSpec s,
  int color,
  int shade,
  int ribColor,
  int ribShade, {
  void Function(double cuff)? cloth,
}) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w, back = (af + 0.5) * w;
  final cuff = _cuff / 2 * h;
  final light = mixColor(color, _white, 0.42);
  p.fill(color);
  if (cloth != null) {
    cloth(cuff);
  } else {
    _fleece(p, s, 0, h, color, shade);
  }
  paintSleevePrint(p, s, 4, color);
  paintSideShade(p, af, 0, cuff, shade, inner: true, both: false);
  paintWrapped(p, (o) {
    p.rect(o + outer - 1.5, 5, o + outer + 0.5, h * 0.44, light, opacity: 0.5);
    paintFold(p, o + fx - 4, h * 0.46, o + fx + 3, h * 0.5, shade, light);
    paintFold(p, o + fx - 2, h * 0.55, o + fx + 5, h * 0.52, shade, light);
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, shade);
    for (final dx in [-5.0, 1.0, 6.0]) {
      paintFold(
        p,
        o + fx + dx,
        cuff - 5.5,
        o + fx + dx + 0.8,
        cuff - 1,
        shade,
        light,
      );
    }
  });
  // The cuff's rib, down to the hand.
  paintCast(p, cuff - 1.4, 1.4, shade, max: 0.5);
  p.rect(0, cuff, w, h, ribColor);
  ribKnit(p, cuff, h, ribShade);
  p.rect(0, cuff, w, cuff + 0.6, ribShade);
  p.rect(0, h - 1, w, h, mixColor(ribShade, c.line, 0.4));
}

// ---------------------------------------------------------------- crewneck

/// Where the raglan seam is at the row [y] of the torso picture: how far
/// round from the middle of the front (or back) it has got, in texels.
double _raglan(double y, double chest) =>
    5.2 + (y / (chest + 1)).clamp(0.0, 1.0) * 9.2;

void _crewTorso(Painter p, FacetSpec s) {
  final c = s.palette;
  final (_, chest) = _body(p, s, c.accent, c.accentShade);
  final w = p.w;
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  // Raglan sleeves: their cloth comes up over the shoulders to the
  // collar, a slanting seam each side of the chest and the back.
  bool sleeve(double x, double y) {
    if (y > chest + 1) return false;
    double from(double centre) {
      final d = ((x - centre) % w + w) % w;
      return math.min(d, w - d);
    }

    final r = _raglan(y, chest);
    return from(fx) > r && from(bx) > r;
  }

  p.shape(0, 0, w, chest + 1, sleeve, c.accent);
  _fleece(
    p,
    s,
    0,
    chest + 1,
    c.accent,
    c.accentShade,
    where: (tx, ty) => sleeve(tx + 0.5, ty + 0.5),
  );
  // The seam: a stitched line on the body's side of it.
  p.shape(
    0,
    0,
    w,
    chest + 1,
    (x, y) => !sleeve(x, y) && (sleeve(x + 0.9, y) || sleeve(x - 0.9, y)),
    c.topShade,
  );
  paintSideShade(p, tf, 0, chest + 1, c.accentShade, max: 0.6);
  // The crew collar: dark inside, a ribbed band, its shadow.
  p.rect(0, 0, w, 1.1, mixColor(c.accentShade, c.line, 0.4));
  p.rect(0, 1.1, w, 3.6, c.accent);
  ribKnit(p, 1.1, 3.6, c.accentShade);
  p.rect(0, 3.6, w, 4.2, c.accentShade);
  paintCast(p, 4.2, 1.8, c.topShade, max: 0.4);
  paintWrapped(p, (o) {
    // The little stitched V under the collar.
    p.poly([
      (o + fx - 1.8, 4.2),
      (o + fx + 1.8, 4.2),
      (o + fx, 6.6),
    ], c.topShade);
  });
}

void _crewArm(Painter p, FacetSpec s) {
  final c = s.palette;
  _sleeve(p, s, c.accent, c.accentShade, c.accent, c.accentShade);
}

const sweatCrewneckRaglan = TopPart(
  id: 'sweat_crewneck_raglan',
  label: 'Raglan sweatshirt',
  fit: _crewFit,
  paintTorso: _crewTorso,
  paintArm: _crewArm,
  prints: PrintPlacement(frontY: -0.25, frontHalf: 0.56, backY: -0.06),
  channels: [ColorChannel.top, ColorChannel.accent],
  defaultFinish: FabricFinish.redraw,
  colorways: [
    Colorway('Pastel yellow', {
      ColorChannel.top: 0xFFF3E08A,
      ColorChannel.accent: 0xFFF3E08A,
    }),
    Colorway('Black', {
      ColorChannel.top: 0xFF23232C,
      ColorChannel.accent: 0xFF23232C,
    }),
    Colorway('Grey marl, navy sleeves', {
      ColorChannel.top: 0xFFB9BCC4,
      ColorChannel.accent: 0xFF1F2B5A,
    }),
    Colorway('Cream, forest sleeves', {
      ColorChannel.top: 0xFFF1E6CF,
      ColorChannel.accent: 0xFF2F5A41,
    }),
  ],
);

// ---------------------------------------------------------------- hoodie

/// Rows of the sleeve's picture (0..1) that are plain cloth at its top:
/// the hood is cut from them.
const _hoodRows = 0.1;

/// The hood (down), for other tops that have one: its picture is the
/// top [hoodRows] of the sleeve's, which they paint as plain cloth.
const buildHoodDown = _hood;
const hoodRows = _hoodRows;

/// The hood, down: a soft pouch from the neck over the back of the
/// shoulders.
void _hood(FacetBuilder b, FacetSpec s) {
  final r = s.torso;
  if (r.length < 4) return;
  final top = r.last, sh = r[r.length - 2], chest = r[r.length - 3];
  final u = s.neckY - s.hipsY;
  const angles = [90.0, 135.0, 180.0, 225.0, 270.0];
  Vector3 at(double deg, double y, double rx, double rz) {
    final a = deg * math.pi / 180;
    return Vector3(math.sin(a) * rx, y, math.cos(a) * rz);
  }

  int v(Vector3 p) => b.vert(p, torsoWeight(s, p.y));
  final neck = [
    for (final a in angles) v(at(a, top.y + 0.01 * u, top.w, top.back)),
  ];
  final rim = [
    for (final a in angles)
      v(at(a, top.y + 0.02 * u, top.w * 1.45, top.back * 1.9)),
  ];
  final midY = (top.y + sh.y) / 2;
  final mid = [
    for (final a in angles)
      v(
        at(a, midY, top.w * 1.8, sh.back * 0.95) +
            Vector3(0, 0, a == 90 || a == 270 ? 0 : -0.075 * u),
      ),
  ];
  // Its bottom lies on the back.
  final lowY = sh.y - 0.14 * u;
  final k = ((sh.y - lowY) / (sh.y - chest.y)).clamp(0.0, 1.0);
  final back = sh.back + (chest.back - sh.back) * k + 0.014;
  final low = [
    for (final a in [135.0, 180.0, 225.0])
      v(at(a, lowY, top.w * 1.75, back * 1.3)),
  ];
  (double, double) tx(int i, double row) =>
      Tex.arm.at(0.15 + 0.6 * i / 4, _hoodRows * row);
  final inside = Vector3(0, top.y, 0);
  for (var i = 0; i < 4; i++) {
    // The opening, dark inside; then the pouch.
    b.polyFacing(
      [neck[i], neck[i + 1], rim[i + 1], rim[i]],
      [for (var q = 0; q < 4; q++) Tex.arm.at(0.5, 0.0)],
      Vector3(0, sh.y - 0.3 * u, -sh.back),
    );
    b.polyFacing(
      [rim[i], rim[i + 1], mid[i + 1], mid[i]],
      [tx(i, 0.3), tx(i + 1, 0.3), tx(i + 1, 0.65), tx(i, 0.65)],
      inside,
    );
  }
  b.polyFacing(
    [mid[0], mid[1], low[0]],
    [tx(0, 0.65), tx(1, 0.65), tx(1, 0.95)],
    inside,
  );
  b.polyFacing(
    [mid[1], mid[2], low[1], low[0]],
    [tx(1, 0.65), tx(2, 0.65), tx(2, 0.95), tx(1, 0.95)],
    inside,
  );
  b.polyFacing(
    [mid[2], mid[3], low[2], low[1]],
    [tx(2, 0.65), tx(3, 0.65), tx(3, 0.95), tx(2, 0.95)],
    inside,
  );
  b.polyFacing(
    [mid[3], mid[4], low[2]],
    [tx(3, 0.65), tx(4, 0.65), tx(3, 0.95)],
    inside,
  );
}

void _hoodTorso(Painter p, FacetSpec s) =>
    _hoodTorsoIn(p, s, s.palette.top, s.palette.topShade);

/// The hoodie's torso, its hood (what shows of it at the neck) in
/// [hood] and [hoodShade].
void _hoodTorsoIn(Painter p, FacetSpec s, int hood, int hoodShade) {
  final c = s.palette;
  final (hem, chest) = _body(p, s, c.top, c.topShade);
  final w = p.w;
  const tf = Tex.torsoFront;
  final fx = tf * w;
  final light = mixColor(c.top, _white, 0.42);
  final deep = mixColor(hoodShade, c.line, 0.45);
  // The neck: the hood's lining shows inside, its edge crosses in front.
  p.rect(0, 0, w, 1.3, deep);
  p.rect(0, 1.3, w, 3.2, shadeColor(hood, 0.9));
  p.rect(0, 3.2, w, 3.8, hoodShade);
  paintCast(p, 3.8, 2, c.topShade, max: 0.4);
  paintWrapped(p, (o) {
    final x = o + fx;
    // The hood's two edges meeting in a V, an eyelet and a cord each.
    p.poly([(x - 5, 0), (x + 5, 0), (x, 6.4)], deep);
    p.poly([(x - 3.6, 0), (x + 3.6, 0), (x, 4.6)], c.skin);
    p.poly(
      [(x - 3.6, 0), (x + 3.6, 0), (x + 2.4, 1.6), (x - 2.4, 1.6)],
      c.skinShade,
      opacity: 0.6,
    );
    for (final d in [-1.0, 1.0]) {
      p.line(x + d * 5.4, 0.6, x + d * 0.6, 6.8, hoodShade, width: 1.2);
      // (Thin cords: they hang over the top of a chest print.)
      p.ellipse(x + d * 2.6, 5.6, 0.7, 0.7, c.accentShade);
      p.rect(x + d * 2.6 - 0.3, 5.8, x + d * 2.6 + 0.3, chest - 1, c.accent);
      p.rect(
        x + d * 2.6 - 0.5,
        chest - 1,
        x + d * 2.6 + 0.5,
        chest + 0.4,
        c.accentShade,
      );
    }
    // The pouch pocket: a wide patch above the rib, its two slanted
    // openings dark, stitched along the top.
    final top = hem - _rib - 9.5, bottom = hem - _rib - 0.6;
    final pocket = [
      (x - 6.2, top),
      (x + 6.2, top),
      (x + 9.4, top + 4.4),
      (x + 9.4, bottom),
      (x - 9.4, bottom),
      (x - 9.4, top + 4.4),
    ];
    p.poly(pocket, shadeColor(c.top, 1.05));
    for (final d in [-1.0, 1.0]) {
      p.line(x + d * 6.2, top, x + d * 9.4, top + 4.4, deep, width: 1.3);
      p.rect(
        x + d * 9.4 - 0.4,
        top + 4.4,
        x + d * 9.4 + 0.4,
        bottom,
        c.topShade,
      );
    }
    paintStitch(p, x - 5.6, top + 0.9, x + 5.6, top + 0.9, c.topShade, on: 1.4);
    p.rect(x - 6.2, top - 0.6, x + 6.2, top, c.topShade);
    p.rect(x - 5, top + 2.4, x + 5, top + 3.2, light, opacity: 0.5);
  });
}

void _hoodArm(Painter p, FacetSpec s) =>
    _hoodArmIn(p, s, s.palette.top, s.palette.topShade);

/// The hoodie's sleeve (and the hood, cut from its top rows) in [color].
void _hoodArmIn(Painter p, FacetSpec s, int color, int shade) {
  final c = s.palette;
  _sleeve(p, s, color, shade, color, shade);
  // (The hood is cut from the sleeve's top rows: plain cloth, shaded
  // toward its foot.)
  p.region(Tex.arm);
  final rows = _hoodRows * p.h;
  p.rect(0, 0, p.w, rows, color);
  _fleece(p, s, 0, rows, color, shade);
  p.rect(0, rows * 0.7, p.w, rows, shade, opacity: 0.5);
  p.rect(0, 0, p.w, 0.8, mixColor(shade, c.line, 0.5));
}

int _underShade(FacetSpec s) =>
    mixColor(shadeColor(s.palette.under, 0.8), s.palette.line, 0.12);

void _twoToneTorso(Painter p, FacetSpec s) =>
    _hoodTorsoIn(p, s, s.palette.under, _underShade(s));

void _twoToneArm(Painter p, FacetSpec s) =>
    _hoodArmIn(p, s, s.palette.under, _underShade(s));

/// `hoodie_two_tone`: the pullover hoodie with its hood and sleeves in
/// a second colour (the under channel), like band and anime merch: a
/// small mark on the chest, a big panel on the back, a print down the
/// sleeves.
const hoodieTwoTone = TopPart(
  id: 'hoodie_two_tone',
  label: 'Two-tone hoodie',
  fit: _hoodFit,
  paintTorso: _twoToneTorso,
  paintArm: _twoToneArm,
  buildExtra: _hood,
  prints: PrintPlacement(
    frontY: -0.14,
    frontHalf: 0.5,
    backY: -0.34,
    backHalf: 0.66,
  ),
  channels: [ColorChannel.top, ColorChannel.under, ColorChannel.accent],
  defaultFinish: FabricFinish.redraw,
  colorways: [
    Colorway('Forest, cream sleeves', {
      ColorChannel.top: 0xFF1F4A38,
      ColorChannel.under: 0xFFEFE6CC,
      ColorChannel.accent: 0xFFEFE6CC,
    }),
    Colorway('Grape, lemon sleeves', {
      ColorChannel.top: 0xFF5A2AC8,
      ColorChannel.under: 0xFFF2E03A,
      ColorChannel.accent: 0xFFFF3E9A,
    }),
    Colorway('Hot pink, black sleeves', {
      ColorChannel.top: 0xFFFF3E9A,
      ColorChannel.under: 0xFF1C1C22,
      ColorChannel.accent: 0xFF7CFF3A,
    }),
    Colorway('Tangerine, teal sleeves', {
      ColorChannel.top: 0xFFFF8A2A,
      ColorChannel.under: 0xFF14787A,
      ColorChannel.accent: 0xFFF4F2EA,
    }),
  ],
);

const hoodiePulloverKangaroo = TopPart(
  id: 'hoodie_pullover_kangaroo',
  label: 'Pullover hoodie',
  fit: _hoodFit,
  paintTorso: _hoodTorso,
  paintArm: _hoodArm,
  buildExtra: _hood,
  prints: PrintPlacement(
    frontY: -0.14,
    frontHalf: 0.5,
    backY: -0.34,
    backHalf: 0.6,
  ),
  channels: [ColorChannel.top, ColorChannel.accent],
  defaultFinish: FabricFinish.redraw,
  colorways: [
    Colorway('Washed purple', {
      ColorChannel.top: 0xFF7A5C93,
      ColorChannel.accent: 0xFFE9E3CF,
    }),
    Colorway('Forest green', {
      ColorChannel.top: 0xFF2F5A41,
      ColorChannel.accent: 0xFFE9E3CF,
    }),
    Colorway('Charcoal', {
      ColorChannel.top: 0xFF3A3A42,
      ColorChannel.accent: 0xFFB7D36A,
    }),
    Colorway('Heather grey', {
      ColorChannel.top: 0xFFB9BCC4,
      ColorChannel.accent: 0xFFF4F2EA,
    }),
  ],
);

// ---------------------------------------------------------------- knit

/// Plain knitting over the rows [y0] to [y1]: each stitch a small V, a
/// shade darker at its foot, lit on one side.
void _stitches(Painter p, double y0, double y1, int shade, int light) {
  p.shape(
    0,
    y0,
    p.w,
    y1,
    (x, y) => (x.floor() + y.floor()).isEven,
    shade,
    opacity: 0.2,
  );
  p.shape(
    0,
    y0,
    p.w,
    y1,
    (x, y) => x.floor().isEven && y.floor().isOdd,
    light,
    opacity: 0.16,
  );
}

/// A knitted band over the rows [y0] to [y1] of the current region: a
/// ground of [ground] with a zigzag ([diamonds]: a row of diamonds) of
/// [figure] worked into it, a line of [figure] along each edge. It is
/// laid by the cloth's measure, so the teeth are the same width all the
/// way round the body ([teeth] to a span).
void _band(
  Painter p,
  FacetSpec s,
  double y0,
  double y1,
  int ground,
  int figure, {
  required bool torso,
  bool diamonds = false,
  int teeth = 4,
}) {
  final m = clothMeasure(p, s, torso: torso);
  p.plotEach(0, y0, p.w, y1, (x, y) {
    final r = (y - y0) / (y1 - y0);
    if (r < 0.14 || r > 0.86) return figure;
    final u = m.at(x, y).$1 * teeth;
    final t = ((u - u.floorToDouble()) - 0.5).abs() * 2;
    final q = (r - 0.14) / 0.72;
    if (diamonds) {
      final d = t + (q - 0.5).abs() * 2;
      return d < 0.3 ? ground : (d < 0.82 ? figure : ground);
    }
    return (q - (0.18 + t * 0.64)).abs() < 0.2 ? figure : ground;
  });
}

void _knitTorso(Painter p, FacetSpec s) {
  final c = s.palette;
  final light = mixColor(c.top, _white, 0.4);
  final (_, chest) = _body(
    p,
    s,
    c.accent,
    c.accentShade,
    cloth: (hem, chest) {
      // An all-over pattern is knitted through the whole body, in the
      // sweater's own three yarns, in place of the bands.
      if (paintAllOver(
        p,
        s,
        4.4,
        hem - _rib,
        c.top,
        torso: true,
        accent: c.accent,
        under: c.under,
      )) {
        _stitches(p, 0, hem, c.topShade, light);
        return;
      }
      _stitches(p, 0, hem, c.topShade, light);
      // Bands: a zigzag yoke under the collar, diamonds above the rib.
      _band(p, s, 5, 10.5, c.under, c.accent, torso: true);
      _band(
        p,
        s,
        hem - _rib - 8.5,
        hem - _rib - 2,
        c.accent,
        c.under,
        torso: true,
        diamonds: true,
      );
      _stitches(p, 5, 10.5, c.topShade, light);
      _stitches(p, hem - _rib - 8.5, hem - _rib - 2, c.topShade, light);
    },
  );
  final w = p.w;
  // The crew collar: dark inside, a ribbed band, its shadow.
  p.rect(0, 0, w, 1.1, mixColor(c.accentShade, c.line, 0.4));
  p.rect(0, 1.1, w, 3.8, c.accent);
  ribKnit(p, 1.1, 3.8, c.accentShade);
  p.rect(0, 3.8, w, 4.4, c.accentShade);
  paintCast(p, 4.4, 1.6, c.topShade, max: 0.4);
  // (A big print is knitted in: a panel of its own, or under an open
  // jacket painted here, small.)
  final big = frontArtOf(s);
  if (big != null && !printPanels(s)) {
    paintPrintSmall(p, big, Tex.torsoFront * w, chest + 3, c.top);
  }
}

void _knitArm(Painter p, FacetSpec s) {
  final c = s.palette;
  final light = mixColor(c.top, _white, 0.4);
  _sleeve(
    p,
    s,
    c.top,
    c.topShade,
    c.accent,
    c.accentShade,
    cloth: (cuff) {
      if (paintAllOver(
        p,
        s,
        0,
        cuff,
        c.top,
        accent: c.accent,
        under: c.under,
      )) {
        _stitches(p, 0, cuff, c.topShade, light);
        return;
      }
      _stitches(p, 0, cuff, c.topShade, light);
      _band(p, s, 7, 12.5, c.under, c.accent, torso: false);
      _band(
        p,
        s,
        cuff - 8.5,
        cuff - 2.5,
        c.accent,
        c.under,
        torso: false,
        diamonds: true,
      );
      _stitches(p, 7, 12.5, c.topShade, light);
      _stitches(p, cuff - 8.5, cuff - 2.5, c.topShade, light);
    },
  );
}

/// `knit_crewneck_chunky`: a boxy hand-knit crewneck, the "ugly
/// sweater": plain stitches in the body colour, a zigzag yoke and a row
/// of diamonds above the rib in two more colours (round the sleeves
/// too), a ribbed collar, cuffs and hem, and room on the chest for a
/// big knitted-in picture (a chest print).
const knitCrewneckChunky = TopPart(
  id: 'knit_crewneck_chunky',
  label: 'Chunky patterned knit',
  fit: _crewFit,
  paintTorso: _knitTorso,
  paintArm: _knitArm,
  prints: PrintPlacement(frontY: -0.1, frontHalf: 0.52, backY: -0.06),
  channels: [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  colorways: [
    Colorway('Cranberry, cream and forest', {
      ColorChannel.top: 0xFFB0283A,
      ColorChannel.accent: 0xFFF4EBD2,
      ColorChannel.under: 0xFF1F5A41,
    }),
    Colorway('Cobalt, lemon and hot pink', {
      ColorChannel.top: 0xFF2440D0,
      ColorChannel.accent: 0xFFF2E03A,
      ColorChannel.under: 0xFFFF3E9A,
    }),
    Colorway('Mint, grape and tangerine', {
      ColorChannel.top: 0xFF8FE8C4,
      ColorChannel.accent: 0xFF5A2AC8,
      ColorChannel.under: 0xFFFF8A2A,
    }),
    Colorway('Black, lime and magenta', {
      ColorChannel.top: 0xFF1C1C22,
      ColorChannel.accent: 0xFFB6FF3A,
      ColorChannel.under: 0xFFE83AC0,
    }),
  ],
);
