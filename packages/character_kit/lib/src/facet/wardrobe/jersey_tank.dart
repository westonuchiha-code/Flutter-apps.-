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

/// `jersey_basketball_tank`: a sleeveless basketball jersey, long and
/// loose, with deep armholes and a scoop neck bound in the team's trim, a
/// stripe down each side. The team's word and number go on the chest (a
/// crest print), the wearer's name and number on the back.
TopFit _fit(BodyForm f) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.24 * u;
  final chest = f.ring(f.y(3.0), ease: 1.24, add: 0.012);
  final hip = f.hips, legs = f.thighR * 1.38;
  final hem = TorsoRing(
    hemY,
    [hip.w * 1.2, chest.w * 0.98, b.legX + legs].reduce(math.max),
    [hip.front * 1.2, chest.front * 0.98, legs].reduce(math.max),
    [hip.back * 1.2, chest.back, legs].reduce(math.max),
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
      // Under the arms it closes in on the body: the armholes are bare.
      f.ring(f.y(_armhole), ease: 1.1, add: 0.006),
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * 1.03,
        sh.front * 1.08,
        sh.back * 1.08,
      ),
      TorsoRing(
        b.neckY + 0.035 * u,
        b.neckR * 1.8,
        b.neckR * 1.7,
        b.neckR * 1.65,
      ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.72, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.06),
      ...bareArm(f, 0.3),
    ],
  );
}

/// Where the armholes' lowest point is (see [BodyForm.y]: 3 the chest, 4
/// the shoulders).
const _armhole = 3.42;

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
  final arm = row(s.chestY + (_armhole - 3) * (s.shoulderY - s.chestY));
  paintSeatOf(p, s, hem + 1.8);
  final light = mixColor(c.top, _white, 0.42);
  final skinLight = mixColor(c.skin, _white, 0.35);
  // (Mesh hangs in soft folds: no bright ridge.)
  final soft = mixColor(c.top, _white, 0.16);
  p.rect(0, 0, w, hem, c.top);
  // Mesh, if the cloth is finished; else a painted dot mesh.
  if (!clothOver(
    p,
    s,
    'top',
    'mesh_white',
    0,
    0,
    w,
    hem,
    c.top,
    c.topShade,
    light,
    strength: 0.5,
  )) {
    p.rect(0, 0, w, hem, c.topShade, dither: 0.25, opacity: 0.5);
  }
  paintSideShade(p, tf, 0, hem, c.topShade);
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      // Long loose folds from the chest to the hem.
      paintFold(
        p,
        o + fx + d * 12.5,
        chest + 5,
        o + fx + d * 10.5,
        hem - 3,
        c.topShade,
        soft,
      );
      paintFold(
        p,
        o + bx + d * 11.5,
        chest + 6,
        o + bx + d * 9,
        hem - 3,
        c.topShade,
        soft,
      );
      // The side stripe, armhole to hem: trim between two fine lines.
      final sx = o + fx + d * w / 4;
      p.rect(sx - 2.2, arm - 1, sx + 2.2, hem, c.under);
      p.rect(sx - 1.5, arm - 1, sx + 1.5, hem, c.accent);
      p.rect(sx + 0.6, arm - 1, sx + 1.5, hem, c.accentShade);
    }
  });
  // The hem: two trim lines above a stitched turn-up.
  p.rect(0, hem - 4.4, w, hem - 3.2, c.accent);
  p.rect(0, hem - 2.6, w, hem - 2, c.under);
  p.rect(0, hem - 1.1, w, hem, c.topShade);
  p.rect(0, hem, w, hem + 1.8, mixColor(c.topShade, c.line, 0.6));
  // Armholes and the neck: bare skin, bound in trim.
  void hole(double cx, double rx, double ry) {
    paintWrapped(p, (o) {
      p.ellipse(o + cx, 0, rx + 2.6, ry + 2.6, c.under);
      p.ellipse(o + cx, 0, rx + 1.6, ry + 1.6, c.accent);
      p.ellipse(o + cx, 0, rx + 0.4, ry + 0.4, c.accentShade);
      p.ellipse(o + cx, 0, rx, ry, c.skin);
    });
  }

  for (final d in [-1.0, 1.0]) {
    hole(fx + d * w / 4, 4.6, arm);
  }
  hole(fx, 5, 7.2);
  hole(bx, 4.6, 3.6);
  // Skin: shade inside the armholes, the collar bones' light in front.
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      final sx = o + fx + d * w / 4;
      p.ellipse(sx, arm * 0.62, 2.6, arm * 0.3, c.skinShade, opacity: 0.6);
    }
    p.rect(o + fx - 3.4, 2.6, o + fx - 1, 3.4, skinLight);
    p.rect(o + fx + 1, 2.6, o + fx + 3.4, 3.4, skinLight);
    p.ellipse(o + fx, 6.4, 3.4, 1, c.skinShade, opacity: 0.6);
  });
  // The neck's own shadow at the very top.
  paintCast(p, 0, 1.6, c.skinShade, max: 0.6);
}

void _arm(Painter p, FacetSpec s) {
  p.region(Tex.arm);
  paintArmSkin(p, s, 0);
  // The shoulder's round, lit from above.
  p.rect(0, 0, p.w, 2.2, mixColor(s.palette.skin, _white, 0.35), opacity: 0.5);
}

const jerseyBasketballTank = TopPart(
  id: 'jersey_basketball_tank',
  label: 'Basketball jersey',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  prints: PrintPlacement(
    frontY: -0.16,
    frontHalf: 0.56,
    backY: -0.1,
    backHalf: 0.62,
    defaultBack: jerseyBack,
  ),
  channels: [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  defaultFinish: FabricFinish.redraw,
  colorways: [
    Colorway('Comets navy', {
      ColorChannel.top: 0xFF1B2452,
      ColorChannel.accent: 0xFFFFB81C,
      ColorChannel.under: 0xFFF8F6EE,
    }),
    Colorway('River Rats black', {
      ColorChannel.top: 0xFF1A1C24,
      ColorChannel.accent: 0xFF16A6A0,
      ColorChannel.under: 0xFFF8F6EE,
    }),
    Colorway('Away white', {
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.accent: 0xFF1B2452,
      ColorChannel.under: 0xFFFFB81C,
    }),
    Colorway('Street red', {
      ColorChannel.top: 0xFFC4302B,
      ColorChannel.accent: 0xFFF8F6EE,
      ColorChannel.under: 0xFF1A1C24,
    }),
  ],
);
