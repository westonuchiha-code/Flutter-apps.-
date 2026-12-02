import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'print_panel.dart';

const _white = 0xFFFFFFFF;

/// `shirt_shooting_warmup`: a 90s warm-up shooting shirt. A loose
/// short-sleeved pullover in two colour blocks: the body one colour, the
/// V-neck, the wide side panels and the sleeves they run into another,
/// piped between. The team's word goes on the chest (a `word:` print).
TopFit _fit(BodyForm f) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.2 * u;
  final chest = f.ring(f.y(3.1), ease: 1.36, add: 0.014);
  final hip = f.hips, legs = f.thighR * 1.38;
  final hem = TorsoRing(
    hemY,
    [hip.w * 1.24, chest.w * 0.97, b.legX + legs].reduce(math.max),
    [hip.front * 1.22, chest.front * 0.96, legs].reduce(math.max),
    [hip.back * 1.22, chest.back * 0.98, legs].reduce(math.max),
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
        sh.w * 1.17,
        sh.front * 1.15,
        sh.back * 1.15,
      ),
      TorsoRing(
        b.neckY + 0.035 * u,
        b.neckR * 1.85,
        b.neckR * 1.75,
        b.neckR * 1.65,
      ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.72, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.6),
      LimbRing(_sleeve, f.upperArmR * 2.1),
      ...bareArm(f, _sleeve),
    ],
  );
}

/// Where the sleeve ends along the arm (1: the elbow).
const _sleeve = 0.82;

/// How deep the V of the neck is, and how wide at the top (texels).
const _vDeep = 8.5, _vWide = 5.2;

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
  final panelLight = mixColor(c.accent, _white, 0.4);
  final deep = mixColor(c.accentShade, c.line, 0.3);
  // The side panels: wide at the hem, a little narrower under the arm,
  // opening out again into the sleeves.
  double half(double y) {
    final t = (y / hem).clamp(0.0, 1.0);
    return 4.2 + 1.6 * (2 * t - 1) * (2 * t - 1);
  }

  bool panel(double x, double y) {
    for (final d in [-1.0, 1.0]) {
      final dx = ((x - (fx + d * w / 4)) % w + w) % w;
      if (math.min(dx, w - dx) < half(y)) return true;
    }
    return false;
  }

  p.rect(0, 0, w, hem, c.top);
  _cloth(p, s, 0, hem, c.top, c.topShade, light, (x, y) => !panel(x, y));
  p.shape(0, 0, w, hem, panel, c.accent);
  _cloth(p, s, 0, hem, c.accent, c.accentShade, panelLight, panel);
  // (The sides are the panels: shaded in their own colour.)
  paintSideShade(p, tf, 0, hem, c.accentShade, max: 0.7);
  // Piping between the blocks.
  p.shape(
    0,
    0,
    w,
    hem,
    (x, y) =>
        panel(x, y) != panel(x + 0.8, y) || panel(x, y) != panel(x - 0.8, y),
    c.under,
  );
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      p.rect(
        o + fx + d * 8 - 1.4,
        chest - 2,
        o + fx + d * 8 + 1.4,
        chest - 0.4,
        light,
        opacity: 0.5,
      );
      paintFold(
        p,
        o + fx + d * 9.4,
        chest + 5,
        o + fx + d * 8.4,
        hem - 3,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 8.5,
        chest + 4,
        o + bx + d * 7,
        hem - 3,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 2.5,
        chest + 8,
        o + bx + d * 4,
        hem - 2,
        c.topShade,
        light,
      );
    }
    for (final (dx, len) in [(-6.0, 0.3), (-2.5, 0.18), (4.5, 0.24)]) {
      paintFold(
        p,
        o + fx + dx,
        hem - (hem - chest) * len - 4,
        o + fx + dx + 1.2,
        hem - 4,
        c.topShade,
        light,
      );
    }
  });
  // The hem: a band in the second colour, piped above.
  p.rect(0, hem - 3.4, w, hem, c.accent);
  p.rect(0, hem - 4.1, w, hem - 3.4, c.under);
  p.rect(0, hem - 1, w, hem, c.accentShade);
  p.rect(0, hem, w, hem + 1.8, mixColor(c.accentShade, c.line, 0.6));
  // The neck: a band round the back, a V down the front with skin in it.
  p.rect(0, 0, w, 1.1, deep);
  p.rect(0, 1.1, w, 3.3, c.accent);
  p.rect(0, 2.6, w, 3.3, c.accentShade);
  p.rect(0, 3.3, w, 3.9, c.under);
  paintWrapped(p, (o) {
    final x = o + fx;
    List<(double, double)> v(double grow) => [
      (x - _vWide - grow, 0),
      (x + _vWide + grow, 0),
      (x + _vWide + grow, 1.1),
      (x, _vDeep + grow * 1.6),
      (x - _vWide - grow, 1.1),
    ];
    p.poly(v(3.1), c.under);
    p.poly(v(2.5), c.accent);
    p.poly(v(0.5), c.accentShade);
    p.poly(v(0), c.skin);
    p.poly(
      [
        (x - _vWide, 0),
        (x + _vWide, 0),
        (x + _vWide * 0.7, 2.2),
        (x - _vWide * 0.7, 2.2),
      ],
      c.skinShade,
      opacity: 0.6,
    );
    p.rect(x - 2.6, 3, x - 0.8, 3.7, mixColor(c.skin, _white, 0.35));
  });
  paintCast(p, 3.9, 2, c.topShade, max: 0.4);
}

/// The warm-up's smooth cloth over the rows [y0]..[y1], where [where].
void _cloth(
  Painter p,
  FacetSpec s,
  double y0,
  double y1,
  int base,
  int shade,
  int light,
  bool Function(double x, double y) where,
) => clothOver(
  p,
  s,
  'top',
  'taffeta_smooth',
  0,
  y0,
  p.w,
  y1,
  base,
  shade,
  light,
  strength: 0.4,
  where: (tx, ty) => where(tx + 0.5, ty + 0.5),
);

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w;
  final hem = _sleeve / 2 * h;
  final light = mixColor(c.accent, _white, 0.4);
  paintArmSkin(p, s, hem);
  // The sleeve is the side panel's colour all round.
  p.rect(0, 0, w, hem, c.accent);
  _cloth(p, s, 0, hem, c.accent, c.accentShade, light, (x, y) => true);
  paintSideShade(p, af, 0, hem, c.accentShade, inner: true, both: false);
  paintWrapped(p, (o) {
    p.rect(o, 3.2, o + w, 4, c.accentShade, opacity: 0.5);
    p.rect(o + outer - 1.5, 5, o + outer + 0.5, hem - 5, light, opacity: 0.5);
    p.rect(o + fx - 3, 5, o + fx - 1.8, hem - 6, light);
    paintFold(p, o + fx + 3, 4.5, o + fx + 5.5, hem - 5, c.accentShade, light);
  });
  // The cuff: the body's colour between two lines of piping.
  p.rect(0, hem - 4.2, w, hem, c.top);
  p.rect(0, hem - 4.2, w, hem - 3.5, c.under);
  p.rect(0, hem - 1, w, hem, c.topShade);
  p.rect(0, hem, w, hem + 1.8, mixColor(c.topShade, c.line, 0.6));
  paintCast(p, hem + 1.8, 4, c.skinShade, max: 1);
}

const shirtShootingWarmup = TopPart(
  id: 'shirt_shooting_warmup',
  label: 'Shooting shirt',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  prints: PrintPlacement(frontY: -0.29, frontHalf: 0.5, backY: -0.08),
  channels: [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  defaultFinish: FabricFinish.redraw,
  colorways: [
    Colorway('Comets navy and gold', {
      ColorChannel.top: 0xFF1B2452,
      ColorChannel.accent: 0xFFFFB81C,
      ColorChannel.under: 0xFFF8F6EE,
    }),
    Colorway('River Rats teal and black', {
      ColorChannel.top: 0xFF16A6A0,
      ColorChannel.accent: 0xFF1A1C24,
      ColorChannel.under: 0xFFF8F6EE,
    }),
    Colorway('Grape and jade', {
      ColorChannel.top: 0xFF5A3B82,
      ColorChannel.accent: 0xFF2BA58A,
      ColorChannel.under: 0xFFF2C230,
    }),
    Colorway('White and red', {
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.accent: 0xFFC4302B,
      ColorChannel.under: 0xFF1B2452,
    }),
  ],
);
