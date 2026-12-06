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
import 'fabric.dart';
import 'jacket_paint.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;

/// `jacket_windbreaker_colourblock`: a boxy nylon shell to the hips. A
/// chevron yoke in a second colour over the shoulders, chest and back
/// (and the tops of the sleeves), piped in a third; a funnel collar with
/// drawcords and the hood lying down behind it; a full zip, slanted zip
/// pockets, and elastic at the hem and cuffs. Zipped it is a top of its
/// own; open, a shell over another top.
TopFit _fit(BodyForm f) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.03 * u;
  final hip = f.hips, sh = f.shoulders;
  final hem = TorsoRing(
    hemY,
    math.max(hip.w * 1.26, b.legX + f.thighR * 1.12),
    math.max(hip.front * 1.28, f.thighR * 1.2),
    math.max(hip.back * 1.28, f.thighR * 1.2),
    square: 0.5,
  );
  return (
    torso: [
      hem,
      TorsoRing(
        hemY + 0.11 * u,
        hem.w * 1.1,
        hem.front * 1.1,
        hem.back * 1.1,
        square: 0.5,
      ),
      f.ring(f.y(3.1), ease: 1.46, add: 0.014, square: 0.45),
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * 1.26,
        sh.front * 1.3,
        sh.back * 1.3,
      ),
      TorsoRing(
        b.neckY + 0.03 * u,
        b.neckR * 2.3,
        b.neckR * 2.15,
        b.neckR * 2.05,
      ),
      // The funnel collar, up to the chin.
      TorsoRing(
        math.max(
          b.neckY + 0.085 * u,
          math.min(b.neckY + 0.14 * u, b.chinY + 0.008),
        ),
        b.neckR * 2.45,
        b.neckR * 2.3,
        b.neckR * 2.2,
      ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.78, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.75),
      LimbRing(1, f.elbowR * 1.95),
      LimbRing(1.62, f.foreArmR * 2.05),
      LimbRing(_cuff, f.wristR * 1.9),
      LimbRing(_cuff + 0.02, f.wristR * 1.34),
      LimbRing(2, f.wristR * 1.28),
    ],
  );
}

const _cuff = 1.82;

/// Rows of the sleeve's picture (0..1): the yoke's colour comes down to
/// here (the hood is cut from the same cloth: it takes these rows).
const _sleeveYoke = 0.24;

/// The hood, down: a soft pouch from the collar's top over the back of
/// the shoulders.
void _hood(FacetBuilder b, FacetSpec s) {
  final r = jacketRings(s);
  if (r.length < 6) return;
  final chest = r[2], sh = r[3], base = r[4], top = r[5];
  final u = s.neckY - s.hipsY;
  // Round the back from one side of the neck to the other.
  const angles = [90.0, 135.0, 180.0, 225.0, 270.0];
  Vector3 at(double deg, double y, double rx, double rz) {
    final a = deg * math.pi / 180;
    return Vector3(math.sin(a) * rx, y, math.cos(a) * rz);
  }

  int v(Vector3 p) => b.vert(p, torsoWeight(s, p.y));
  final neck = [for (final a in angles) v(at(a, top.y, top.w, top.back))];
  final rim = [
    for (final a in angles)
      v(at(a, top.y - 0.012 * u, top.w * 1.4, top.back * 1.75)),
  ];
  final midY = (base.y + sh.y) / 2;
  final mid = [
    for (final a in angles)
      v(
        at(a, midY, top.w * 1.75, sh.back * 0.9) +
            Vector3(0, 0, a == 90 || a == 270 ? 0 : -0.07 * u),
      ),
  ];
  // Its bottom lies on the back.
  final lowY = sh.y - 0.12 * u;
  final k = ((sh.y - lowY) / (sh.y - chest.y)).clamp(0.0, 1.0);
  final back = sh.back + (chest.back - sh.back) * k + 0.012;
  final low = [
    for (final a in [135.0, 180.0, 225.0])
      v(at(a, lowY, top.w * 1.7, back * 1.35)),
  ];
  (double, double) tx(int i, double row) =>
      Tex.arm.at(0.15 + 0.6 * i / 4, _sleeveYoke * row);
  final inside = Vector3(0, base.y, 0);
  for (var i = 0; i < 4; i++) {
    // The opening, dark inside; then the pouch.
    b.polyFacing(
      [neck[i], neck[i + 1], rim[i + 1], rim[i]],
      [for (var q = 0; q < 4; q++) Tex.arm.at(0.5, 0.0)],
      Vector3(0, sh.y - 0.3 * u, -sh.back),
    );
    b.polyFacing(
      [rim[i], rim[i + 1], mid[i + 1], mid[i]],
      [tx(i, 0.2), tx(i + 1, 0.2), tx(i + 1, 0.6), tx(i, 0.6)],
      inside,
    );
  }
  b.polyFacing(
    [mid[0], mid[1], low[0]],
    [tx(0, 0.6), tx(1, 0.6), tx(1, 0.95)],
    inside,
  );
  b.polyFacing(
    [mid[1], mid[2], low[1], low[0]],
    [tx(1, 0.6), tx(2, 0.6), tx(2, 0.95), tx(1, 0.95)],
    inside,
  );
  b.polyFacing(
    [mid[2], mid[3], low[2], low[1]],
    [tx(2, 0.6), tx(3, 0.6), tx(3, 0.95), tx(2, 0.95)],
    inside,
  );
  b.polyFacing(
    [mid[3], mid[4], low[2]],
    [tx(3, 0.6), tx(4, 0.6), tx(3, 0.95)],
    inside,
  );
}

/// The body, collar to hem, on either picture.
void _body(JacketLay l, FacetSpec s, List<TorsoRing> rings) {
  final c = s.palette, p = l.p;
  final hem = l.row(rings[0].y), blouse = l.row(rings[1].y);
  final chest = l.row(rings[2].y);
  final base = l.row(rings[4].y), top = l.row(rings[5].y);
  final light = mixColor(c.outer, _white, 0.5);
  final deep = mixColor(c.outerShade, c.line, 0.4);
  // Where the yoke ends: a chevron, low at the middle of the front and
  // of the back, high under the arms.
  double yoke(double a) =>
      chest + 0.5 + 5.5 * (1 - math.min(a, 0.5 - a) / 0.25);
  p.rect(0, top, p.w, hem, c.outer);
  p.shape(0, top, p.w, hem, (x, y) => y < yoke(l.around(x)), c.trim);
  // (In cloth: crinkled nylon in each block's own colour.)
  bool inYoke(int tx, int ty) => ty + 0.5 < yoke(l.around(tx + 0.5));
  clothOver(
    p,
    s,
    'outer',
    'nylon_crinkle',
    0,
    top,
    p.w,
    hem,
    c.outer,
    c.outerShade,
    light,
    where: (tx, ty) => !inYoke(tx, ty),
  );
  clothOver(
    p,
    s,
    'outer',
    'nylon_crinkle',
    0,
    top,
    p.w,
    hem,
    c.trim,
    c.trimShade,
    mixColor(c.trim, _white, 0.5),
    where: inYoke,
  );
  p.shape(0, top, p.w, hem, (x, y) {
    final d = y - yoke(l.around(x));
    return d >= 0 && d < 1.3;
  }, c.accent);
  p.shape(0, top, p.w, hem, (x, y) {
    final d = y - yoke(l.around(x));
    return d >= 1.3 && d < 2;
  }, c.outerShade);
  l.backPrint(s, (chest + 8.5 + blouse) / 2 + 1, c.outer);
  // Shade down the sides (over both colours), and the nylon's shine.
  l.tint(
    top,
    hem,
    c.line,
    (a, y) => 1 - ((a - 0.25).abs() - 0.035) / 0.09,
    max: 0.3,
  );
  nylonSheen(p, base + 2, hem - 5, _white, (x, y) {
    final a = l.around(x);
    return math.max(1 - (a - 0.115).abs() / 0.022, 1 - (a - 0.4).abs() / 0.03);
  }, max: 0.35);
  // Pulled across from the arms; gathered into the elastic.
  l.line(0.2, yoke(0.2) + 4, 0.15, yoke(0.2) + 8, c.outerShade);
  l.line(0.3, yoke(0.3) + 4, 0.36, yoke(0.3) + 8, c.outerShade);
  for (final (a, len) in [
    (0.06, 4.0),
    (0.13, 6.0),
    (0.2, 4.5),
    (0.33, 6.0),
    (0.41, 4.0),
    (0.455, 6.0),
  ]) {
    l.line(a, hem - 3.5 - len, a, hem - 3.8, c.outerShade, width: 0.8);
  }
  l.tint(
    blouse - 1,
    hem - 3.5,
    c.outerShade,
    (a, y) => (y - blouse) / (hem - 3.5 - blouse),
    max: 0.45,
    levels: 2,
  );
  // Slanted pockets with zips.
  l.line(0.1, blouse - 7, 0.15, blouse - 1, deep, width: 1.2);
  l.line(0.113, blouse - 7, 0.163, blouse - 1, light);
  l.band(0.146, 0.16, blouse - 1.4, blouse - 0.2, c.accent);
  // The elastic hem: a gathered channel, its cord's toggle at the side.
  p.rect(0, hem - 3.5, p.w, hem, shadeColor(c.outer, 0.9));
  for (var x = 0.5; x < p.w; x += 3) {
    p.rect(x, hem - 3.5, x + 1, hem, c.outerShade, opacity: 0.6);
  }
  p.rect(0, hem - 3.5, p.w, hem - 2.9, c.outerShade);
  l.band(0.2, 0.225, hem - 2.6, hem - 0.6, c.accent);
  l.tint(
    hem - 3.5,
    hem,
    c.line,
    (a, y) => 1 - ((a - 0.25).abs() - 0.03) / 0.08,
    max: 0.25,
  );
  // The funnel collar: a seam where it joins, drawcords hanging from it.
  p.rect(0, base - 0.4, p.w, base + 0.4, c.trimShade);
  paintCast(p, base + 0.4, 2, c.trimShade, max: 0.5);
  p.rect(0, top, p.w, top + 1, mixColor(c.trim, _white, 0.4), opacity: 0.5);
  for (final (a, len) in [(0.028, 8.0), (0.045, 6.5)]) {
    l.line(a, base - 1, a + 0.004, base + len, _white, width: 0.9);
    l.band(a - 0.006, a + 0.012, base + len, base + len + 1.4, c.accent);
  }
}

void _torso(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  final rings = jacketTopRings(s);
  final hem = row(rings.first.y);
  paintSeatOf(p, s, hem + 1.8);
  final l = JacketLay(p, false, row);
  _body(l, s, rings);
  // The zip under a narrow storm flap, its pull below the collar.
  final base = row(rings[4].y);
  l.band(0, 0.02, 0, hem, mixColor(c.line, c.outerShade, 0.5), opacity: 0.5);
  l.each((x) {
    for (var y = 0.5; y < hem; y += 2) {
      p.rect(x(0) - 0.5, y, x(0) + 0.5, y + 1, mixColor(c.accent, _white, 0.4));
    }
  });
  l.band(0, 0.02, base + 1, base + 3.6, c.accent);
  final dark = mixColor(c.outerShade, c.line, 0.6);
  p.rect(0, 0, w, 0.9, dark);
  p.rect(0, hem, w, hem + 1.8, dark);
}

void _shell(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.outer);
  final rings = s.outer;
  final top = rings.last.y, bottom = rings.first.y;
  final l = JacketLay(p, true, (y) => (top - y) / (top - bottom) * p.h);
  _body(l, s, rings);
  final edge = shellEdgeU * p.w;
  p.rect(edge, 0, p.w, p.h, mixColor(c.outerShade, c.line, 0.3));
  p.rect(edge - 1.4, 0, edge + 0.4, p.h, mixColor(c.line, c.outerShade, 0.5));
  for (var y = 0.5; y < p.h; y += 2) {
    p.rect(edge - 0.2, y, edge + 0.8, y + 1, mixColor(c.accent, _white, 0.4));
  }
}

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, back = (af + 0.5) * w;
  final light = mixColor(c.outer, _white, 0.5);
  final cuff = _cuff / 2 * h, yoke = _sleeveYoke * h;
  p.fill(c.outer);
  // The yoke comes down over the top of the sleeve, piped the same.
  p.rect(0, 0, w, yoke, c.trim);
  clothOver(
    p,
    s,
    'outer',
    'nylon_crinkle',
    0,
    yoke,
    w,
    h,
    c.outer,
    c.outerShade,
    light,
  );
  clothOver(
    p,
    s,
    'outer',
    'nylon_crinkle',
    0,
    0,
    w,
    yoke,
    c.trim,
    c.trimShade,
    mixColor(c.trim, _white, 0.5),
  );
  p.rect(0, yoke, w, yoke + 1.3, c.accent);
  p.rect(0, yoke + 1.3, w, yoke + 2, c.outerShade);
  _band(p, af, 0, h, c.line);
  nylonSheen(p, 3, cuff - 3, _white, (x, y) {
    final d = ((x - fx + 2.4) / w) % 1;
    return 1 - (d > 0.5 ? 1 - d : d) / 0.03;
  }, max: 0.35);
  paintWrapped(p, (o) {
    paintFold(
      p,
      o + fx - 4,
      h * 0.46,
      o + fx + 3,
      h * 0.5,
      c.outerShade,
      light,
    );
    paintFold(
      p,
      o + fx - 2,
      h * 0.56,
      o + fx + 5,
      h * 0.53,
      c.outerShade,
      light,
    );
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, c.outerShade);
    for (final (dx, y) in [(-5.0, 0.73), (1.0, 0.77), (6.0, 0.72)]) {
      paintFold(
        p,
        o + fx + dx,
        h * y,
        o + fx + dx + 4.5,
        h * y + 1.6,
        c.outerShade,
        light,
      );
    }
  });
  // (Inside the hood's opening.)
  p.rect(0, 0, w, 1, mixColor(c.trimShade, c.line, 0.5));
  // The elastic cuff.
  final y0 = cuff + 1.8;
  p.rect(0, cuff, w, y0, mixColor(c.outerShade, c.line, 0.5));
  p.rect(0, y0, w, h, shadeColor(c.outer, 0.9));
  for (var x = 0.5; x < w; x += 3) {
    p.rect(x, y0, x + 1, h, c.outerShade, opacity: 0.6);
  }
  p.tint(0, cuff - 3, w, cuff, c.outerShade, (x, y) => (y - cuff + 3) / 3);
}

/// Shade on the inner side of a sleeve, in a colour that suits both of
/// its cloths.
void _band(Painter p, double front, double y0, double y1, int shade) =>
    paintBand(p, front + 0.3, y0, y1, shade, half: 0.08, soft: 0.14, max: 0.3);

const jacketWindbreakerColourblock = TopPart(
  defaultFinish: FabricFinish.photo,
  id: 'jacket_windbreaker_colourblock',
  label: 'Colour-block windbreaker',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  paintShell: _shell,
  buildExtra: _hood,
  triangles: 320,
  channels: [ColorChannel.outer, ColorChannel.trim, ColorChannel.accent],
  colorways: [
    Colorway('Grey under red', {
      ColorChannel.outer: 0xFFA9ABB2,
      ColorChannel.trim: 0xFFD23B2E,
      ColorChannel.accent: 0xFFF4F2EA,
    }),
    Colorway('Forest, navy and gold', {
      ColorChannel.outer: 0xFF1F6B52,
      ColorChannel.trim: 0xFF1B2A4A,
      ColorChannel.accent: 0xFFD8A83A,
    }),
    Colorway('Red, white and blue', {
      ColorChannel.outer: 0xFFD02A2A,
      ColorChannel.trim: 0xFFF4F2EA,
      ColorChannel.accent: 0xFF2F5FC4,
    }),
    Colorway('Rain yellow', {
      ColorChannel.outer: 0xFFF2D130,
      ColorChannel.trim: 0xFF1F2B5A,
      ColorChannel.accent: 0xFFF4F2EA,
    }),
  ],
);
