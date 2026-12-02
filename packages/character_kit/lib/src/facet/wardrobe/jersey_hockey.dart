import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'patterns.dart';
import 'print_panel.dart';

const _white = 0xFFFFFFFF;

/// `jersey_hockey`: a hockey jersey, very wide in the body and the
/// sleeves, down past the hips and to the wrists. A laced V collar, a
/// yoke over the shoulders, three stripes round each sleeve and the hem;
/// a big crest on the chest (a print), the wearer's name and number on
/// the back.
TopFit _fit(BodyForm f) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.3 * u;
  final chest = f.ring(f.y(3.05), ease: 1.5, add: 0.016, square: 0.45);
  final hip = f.hips, legs = f.thighR * 1.45;
  final hem = TorsoRing(
    hemY,
    [hip.w * 1.34, chest.w, b.legX + legs].reduce(math.max),
    [hip.front * 1.3, chest.front * 0.98, legs].reduce(math.max),
    [hip.back * 1.3, chest.back, legs].reduce(math.max),
    square: 0.55,
  );
  final sh = f.shoulders;
  return (
    torso: [
      hem,
      TorsoRing(
        f.y(1.9),
        (hem.w + chest.w) / 2,
        (hem.front + chest.front) / 2 * 0.98,
        (hem.back + chest.back) / 2 * 0.98,
        square: 0.5,
      ),
      chest,
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * 1.28,
        sh.front * 1.24,
        sh.back * 1.24,
      ),
      TorsoRing(b.neckY + 0.035 * u, b.neckR * 2, b.neckR * 1.9, b.neckR * 1.8),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.78, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.9),
      LimbRing(1, f.elbowR * 2.1),
      LimbRing(1.66, f.foreArmR * 2.05),
      LimbRing(_cuff, f.wristR * 1.9),
      LimbRing(_cuff + 0.02, f.wristR * 1.3),
      LimbRing(2, f.wristR * 1.22),
    ],
  );
}

/// Where the sleeve ends along the arm (2: the wrist).
const _cuff = 1.86;

/// How deep the collar's V is (texels).
const _vDeep = 8.0, _vWide = 4.4;

/// Three stripes: the trim's broad one between two fine ones of the
/// third colour, from the row [y] down.
void _stripes(Painter p, FacetSpec s, double y) {
  final c = s.palette;
  p.rect(0, y, p.w, y + 1, c.under);
  p.rect(0, y + 1, p.w, y + 4, c.accent);
  p.rect(0, y + 3.2, p.w, y + 4, c.accentShade);
  p.rect(0, y + 4, p.w, y + 5, c.under);
}

bool _knit(Painter p, FacetSpec s, double y0, double y1, int base) => clothOver(
  p,
  s,
  'top',
  'jersey_dark_b',
  0,
  y0,
  p.w,
  y1,
  base,
  shadeColor(base, 0.8),
  mixColor(base, _white, 0.35),
  strength: 0.45,
);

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
  final yoke = row(s.shoulderY) + 2.6;
  paintSeatOf(p, s, hem + 1.8);
  final light = mixColor(c.top, _white, 0.42);
  final deep = mixColor(c.accentShade, c.line, 0.4);
  p.rect(0, 0, w, hem, c.top);
  _knit(p, s, 0, hem, c.top);
  // The yoke over the shoulders, piped below.
  p.rect(0, 0, w, yoke, c.accent);
  _knit(p, s, 0, yoke, c.accent);
  p.rect(0, yoke, w, yoke + 0.8, c.under);
  paintSideShade(p, tf, 0, hem, c.topShade);
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      // Heavy cloth hanging wide: a few long, soft folds.
      paintFold(
        p,
        o + fx + d * 13,
        chest + 4,
        o + fx + d * 11,
        hem - 7,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 12.5,
        chest + 5,
        o + bx + d * 10,
        hem - 7,
        c.topShade,
        light,
      );
    }
  });
  // The hem: three stripes, a stitched turn-up, dark beneath.
  _stripes(p, s, hem - 8);
  p.rect(0, hem - 1.1, w, hem, c.topShade);
  p.rect(0, hem, w, hem + 1.8, mixColor(c.topShade, c.line, 0.6));
  // The collar: a ribbed band in the trim, a V in front laced across.
  final accentLum =
      ((c.accent >> 16) & 255) * 0.3 +
      ((c.accent >> 8) & 255) * 0.59 +
      (c.accent & 255) * 0.11;
  final lace = accentLum > 150 ? mixColor(c.line, c.accent, 0.2) : 0xFFF4F2EA;
  final band = shadeColor(c.accent, 0.88);
  p.rect(0, 0, w, 1.1, deep);
  p.rect(0, 1.1, w, 3.4, band);
  ribKnit(p, 1.1, 3.4, c.accentShade);
  p.rect(0, 3.4, w, 4.1, c.under);
  paintWrapped(p, (o) {
    final x = o + fx;
    List<(double, double)> v(double grow) => [
      (x - _vWide - grow, 0),
      (x + _vWide + grow, 0),
      (x + _vWide + grow, 1.1),
      (x, _vDeep + grow * 1.7),
      (x - _vWide - grow, 1.1),
    ];
    p.poly(v(2.9), c.under);
    p.poly(v(2.2), band);
    p.poly(v(0.5), c.accentShade);
    // Inside the V: a dark placket, the lace crossing it and hanging in
    // two ends; the neck at the very top.
    p.poly(v(0), deep);
    p.rect(x - _vWide, 0, x + _vWide, 1.3, c.skinShade);
    for (final y in [1.9, 3.6, 5.3]) {
      final half = math.max(0.9, _vWide * (1 - y / _vDeep) + 0.4);
      p.line(x - half, y, x + half, y + 1.4, lace, width: 0.8);
      p.line(x + half, y, x - half, y + 1.4, lace, width: 0.8);
    }
    p.line(x, _vDeep - 0.6, x - 1.8, _vDeep + 3.6, lace, width: 0.8);
    p.line(x, _vDeep - 0.6, x + 1.4, _vDeep + 3, lace, width: 0.8);
  });
}

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w, back = (af + 0.5) * w;
  final cuff = _cuff / 2 * h;
  final light = mixColor(c.top, _white, 0.42);
  paintArmSkin(p, s, cuff);
  p.rect(0, 0, w, cuff, c.top);
  _knit(p, s, 0, cuff, c.top);
  // The yoke comes down over the shoulder.
  p.rect(0, 0, w, 4.2, c.accent);
  _knit(p, s, 0, 4.2, c.accent);
  p.rect(0, 4.2, w, 5, c.under);
  // Three stripes round the forearm.
  _stripes(p, s, h * 0.6);
  paintSideShade(p, af, 0, cuff, c.topShade, inner: true, both: false);
  paintWrapped(p, (o) {
    p.rect(o + outer - 1.5, 6, o + outer + 0.5, h * 0.44, light, opacity: 0.5);
    // The wide sleeve creasing at the elbow, bunching at the cuff.
    paintFold(p, o + fx - 4, h * 0.46, o + fx + 3, h * 0.5, c.topShade, light);
    paintFold(p, o + fx - 2, h * 0.55, o + fx + 5, h * 0.52, c.topShade, light);
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, c.topShade);
    for (final dx in [-5.0, 1.0, 6.0]) {
      paintFold(
        p,
        o + fx + dx,
        cuff - 6,
        o + fx + dx + 0.8,
        cuff - 3,
        c.topShade,
        light,
      );
    }
  });
  // The cuff: a ribbed band in the trim, its shadow on the wrist.
  p.rect(0, cuff - 3, w, cuff, c.accent);
  ribKnit(p, cuff - 3, cuff, c.accentShade);
  p.rect(0, cuff, w, cuff + 1.8, mixColor(c.accentShade, c.line, 0.6));
  paintCast(p, cuff + 1.8, 3, c.skinShade, max: 1);
}

const jerseyHockey = TopPart(
  id: 'jersey_hockey',
  label: 'Hockey jersey',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  prints: PrintPlacement(
    frontY: -0.29,
    frontHalf: 0.56,
    backY: -0.06,
    backHalf: 0.62,
    defaultBack: jerseyBack,
  ),
  channels: [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  defaultFinish: FabricFinish.redraw,
  colorways: [
    Colorway('Walrus white', {
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.accent: 0xFF1F3A7A,
      ColorChannel.under: 0xFFD0283A,
    }),
    Colorway('Walrus navy', {
      ColorChannel.top: 0xFF1F3A7A,
      ColorChannel.accent: 0xFFD0283A,
      ColorChannel.under: 0xFFF4F2EA,
    }),
    Colorway('Black and gold', {
      ColorChannel.top: 0xFF1A1C24,
      ColorChannel.accent: 0xFFF2B21C,
      ColorChannel.under: 0xFFF4F2EA,
    }),
    Colorway('Forest and cream', {
      ColorChannel.top: 0xFF2F5A41,
      ColorChannel.accent: 0xFFF1E6CF,
      ColorChannel.under: 0xFFC4302B,
    }),
  ],
);
