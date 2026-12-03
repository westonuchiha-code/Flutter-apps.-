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
import 'prints.dart';
import 'treatments.dart';

const _white = 0xFFFFFFFF;

/// `tee_boxy_oversized`: a boxy crew-neck tee a size or two too big.
/// Dropped shoulders, wide sleeves hanging to the elbow's top, a straight
/// hem below the hips; a chest print if the design names one.
TopFit _fit(BodyForm f) => _fitOf(f, long: false);
TopFit _longFit(BodyForm f) => _fitOf(f, long: true);

TopFit _fitOf(BodyForm f, {required bool long}) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY - 0.18 * u;
  final chest = f.ring(f.y(3.1), ease: 1.3, add: 0.012);
  // It hangs straight from the chest, or clears the hips and the tops of
  // the legs (in loose trousers) if they are wider.
  final hip = f.hips, legs = f.thighR * 1.38;
  final hem = TorsoRing(
    hemY,
    [hip.w * 1.2, chest.w * 0.96, b.legX + legs].reduce(math.max),
    [hip.front * 1.2, chest.front * 0.96, legs].reduce(math.max),
    [hip.back * 1.2, chest.back * 0.98, legs].reduce(math.max),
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
        sh.w * 1.14,
        sh.front * 1.14,
        sh.back * 1.14,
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
      LimbRing(0.12, f.upperArmR * 1.5),
      if (long) ...[
        // Loose to the wrist, bunching a little over a plain cuff.
        LimbRing(1, f.elbowR * 1.72),
        LimbRing(1.6, f.foreArmR * 1.8),
        LimbRing(_cuff, f.wristR * 1.72),
        LimbRing(_cuff + 0.02, f.wristR * 1.4),
        LimbRing(2, f.wristR * 1.3),
      ] else ...[
        LimbRing(_sleeve, f.upperArmR * 1.95),
        ...bareArm(f, _sleeve),
      ],
    ],
  );
}

/// Where the sleeve ends along the arm (1: the elbow).
const _sleeve = 0.74;

/// Where the long sleeve's cuff starts (2: the wrist).
const _cuff = 1.84;

void _torso(Painter p, FacetSpec s) => _torsoOf(p, s, pocket: false);
void _pocketTorso(Painter p, FacetSpec s) => _torsoOf(p, s, pocket: true);

void _torsoOf(Painter p, FacetSpec s, {required bool pocket}) {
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
  final deep = mixColor(c.topShade, c.line, 0.3);
  p.rect(0, 0, w, hem, c.top);
  _jersey(p, s, hem);
  paintAllOver(p, s, 0, hem, c.top, torso: true);
  paintTreatment(p, s, 0, hem, torso: true, hem: hem);
  paintSideShade(p, tf, 0, hem, c.topShade);
  // Heavy cotton hanging off the shoulders: a lit chest, long soft folds
  // falling to the hem, short ones gathering at it.
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      p.rect(
        o + fx + d * 8.5 - 1.6,
        chest - 3,
        o + fx + d * 8.5 + 1.6,
        chest - 1,
        light,
        opacity: 0.5,
      );
      paintFold(
        p,
        o + fx + d * 13,
        chest + 4,
        o + fx + d * 10.5,
        hem - 2,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 12,
        chest + 3,
        o + bx + d * 9,
        hem - 2,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + bx + d * 3,
        chest + 7,
        o + bx + d * 4.5,
        hem - 1.5,
        c.topShade,
        light,
      );
      // Pulling from the shoulder toward the chest.
      p.line(
        o + fx + d * 12,
        chest - 5,
        o + fx + d * 9,
        chest - 0.5,
        c.topShade,
      );
    }
    final span = hem - chest;
    for (final (dx, len) in [
      (-8.0, 0.36),
      (-3.5, 0.2),
      (5.0, 0.28),
      (9.0, 0.18),
    ]) {
      paintFold(
        p,
        o + fx + dx,
        hem - span * len - 1.2,
        o + fx + dx + 1.4,
        hem - 1.2,
        c.topShade,
        light,
      );
    }
    // The yoke seam across the back.
    p.rect(o + bx - 9, 5, o + bx + 9, 5.8, c.topShade, opacity: 0.5);
  });
  chestPrint(s.print)?.paint(p, c, fx, chest + 2.5, c.top);
  // The chest pocket (the wearer's left), unless a print has its place:
  // a stitched patch with a turned top, a point at the bottom.
  if (pocket && s.print == null) {
    final x0 = fx - 10.5, x1 = fx - 4.5, y0 = chest - 0.5, y1 = chest + 6;
    paintWrapped(p, (o) {
      p.poly([
        (o + x0, y0),
        (o + x1, y0),
        (o + x1, y1 - 1.2),
        (o + (x0 + x1) / 2, y1),
        (o + x0, y1 - 1.2),
      ], shadeColor(c.top, 1.06));
      // Its shadow on the shirt, the turned top, the stitching.
      p.line(o + x0, y1 - 0.7, o + (x0 + x1) / 2, y1 + 0.5, deep, width: 0.6);
      p.line(o + x1, y1 - 0.7, o + (x0 + x1) / 2, y1 + 0.5, deep, width: 0.6);
      p.rect(o + x0, y0, o + x1, y0 + 1.5, light, opacity: 0.35);
      p.rect(o + x0, y0 + 1.5, o + x1, y0 + 2, c.topShade);
      p.rect(o + x0 - 0.5, y0, o + x0, y1 - 1.2, c.topShade);
      p.rect(o + x1, y0, o + x1 + 0.5, y1 - 1.2, c.topShade);
      p.rect(o + x0, y0 - 0.5, o + x1, y0, c.topShade, opacity: 0.6);
    });
  }
  // (A big print is a panel of its own; under an open jacket there is
  // no page room for one, and it is painted here, small.)
  final big = frontArtOf(s);
  if (big != null && !printPanels(s)) {
    paintPrintSmall(p, big, fx, chest + 3, c.top);
  }
  // The crew neck: dark inside, a ribbed band, its shadow on the cloth.
  p.rect(0, 0, w, 1.1, deep);
  p.rect(0, 1.1, w, 3.2, shadeColor(c.top, 1.1));
  ribKnit(p, 1.1, 3.2, c.topShade);
  p.rect(0, 3.2, w, 3.8, c.topShade);
  paintCast(p, 3.8, 2.2, c.topShade, max: 0.5);
  // The hem: a stitched turn-up, dark beneath.
  p.rect(0, hem - 1.1, w, hem, c.topShade);
  paintStitch(p, 0, hem - 2.6, w, hem - 2.6, c.topShade, on: 1.5);
  p.rect(0, hem, w, hem + 1.8, mixColor(c.topShade, c.line, 0.6));
  paintTornHem(p, s, hem, c.bottom, torso: true);
}

/// Cotton jersey over the tee's own colour, down to the row [hem].
void _jersey(Painter p, FacetSpec s, double hem) => clothOver(
  p,
  s,
  'top',
  'jersey_dark_b',
  0,
  0,
  p.w,
  hem,
  s.palette.top,
  s.palette.topShade,
  mixColor(s.palette.top, _white, 0.42),
  strength: 0.35,
);

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w;
  final hem = _sleeve / 2 * h;
  final light = mixColor(c.top, _white, 0.42);
  paintArmSkin(p, s, hem);
  p.rect(0, 0, w, hem, c.top);
  _jersey(p, s, hem);
  paintAllOver(p, s, 0, hem, c.top);
  paintTreatment(p, s, 0, hem, torso: false, hem: hem);
  paintSideShade(p, af, 0, hem, c.topShade, inner: true, both: false);
  paintWrapped(p, (o) {
    // The dropped shoulder seam, light on the sleeve's top, a fold where
    // it hangs open.
    p.rect(o, 3.2, o + w, 4, c.topShade, opacity: 0.5);
    p.rect(o + outer - 1.5, 5, o + outer + 0.5, hem - 4, light, opacity: 0.5);
    p.rect(o + fx - 3, 5, o + fx - 1.8, hem - 5, light);
    paintFold(p, o + fx + 3, 4.5, o + fx + 5.5, hem - 3, c.topShade, light);
  });
  // The sleeve's hem, and its shadow on the arm.
  p.rect(0, hem - 2.6, w, hem, shadeColor(c.top, 1.08));
  p.rect(0, hem - 2.6, w, hem - 2, c.topShade);
  paintSideShade(
    p,
    af,
    hem - 2.6,
    hem,
    c.topShade,
    inner: true,
    both: false,
    max: 0.8,
  );
  p.rect(0, hem, w, hem + 1.8, mixColor(c.topShade, c.line, 0.6));
  paintCast(p, hem + 1.8, 4, c.skinShade, max: 1);
  paintTornHem(p, s, hem, c.skin, torso: false, depth: 2.4);
}

/// The long sleeve: loose cotton to the wrist, creased at the elbow,
/// gathering over a plain stitched cuff.
void _longArm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w, back = (af + 0.5) * w;
  final cuff = _cuff / 2 * h;
  final light = mixColor(c.top, _white, 0.42);
  p.fill(c.top);
  _jersey(p, s, h);
  paintAllOver(p, s, 0, h, c.top);
  paintTreatment(p, s, 0, cuff, torso: false, hem: cuff);
  paintSleevePrint(p, s, 4, c.top);
  paintSideShade(p, af, 0, cuff, c.topShade, inner: true, both: false);
  paintWrapped(p, (o) {
    p.rect(o, 3.2, o + w, 4, c.topShade, opacity: 0.5);
    p.rect(o + outer - 1.5, 5, o + outer + 0.5, h * 0.42, light, opacity: 0.5);
    paintFold(p, o + fx + 3, 4.5, o + fx + 5.5, h * 0.3, c.topShade, light);
    // Creases at the elbow, then long folds down the forearm.
    paintFold(p, o + fx - 4, h * 0.46, o + fx + 3, h * 0.5, c.topShade, light);
    paintFold(p, o + fx - 2, h * 0.56, o + fx + 5, h * 0.53, c.topShade, light);
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, c.topShade);
    paintFold(p, o + fx - 3, h * 0.62, o + fx - 1, cuff - 3, c.topShade, light);
    for (final dx in [-6.0, 0.5, 5.5]) {
      paintFold(
        p,
        o + fx + dx,
        cuff - 4.5,
        o + fx + dx + 0.8,
        cuff - 0.8,
        c.topShade,
        light,
      );
    }
  });
  // The cuff: a plain band, stitched, down to the hand.
  paintCast(p, cuff - 1.2, 1.2, c.topShade, max: 0.5);
  p.rect(0, cuff, w, h, shadeColor(c.top, 1.08));
  p.rect(0, cuff, w, cuff + 0.6, c.topShade);
  paintStitch(p, 0, cuff + 1.6, w, cuff + 1.6, c.topShade, on: 1.5);
  p.rect(0, h - 0.8, w, h, mixColor(c.topShade, c.line, 0.5));
}

/// `tee_long_pocket`: the oversized tee's body with long loose sleeves
/// and a chest pocket: heavy garment-dyed cotton, worn a size up.
const teeLongPocket = TopPart(
  id: 'tee_long_pocket',
  label: 'Pocket long-sleeve tee',
  fit: _longFit,
  paintTorso: _pocketTorso,
  paintArm: _longArm,
  prints: PrintPlacement(),
  channels: [ColorChannel.top],
  colorways: [
    Colorway('Washed charcoal', {ColorChannel.top: 0xFF4A4A4E}),
    Colorway('Tangerine', {ColorChannel.top: 0xFFFF8A2A}),
    Colorway('Grape soda', {ColorChannel.top: 0xFF7A4FD0}),
    Colorway('Mint chip', {ColorChannel.top: 0xFF7FE0B8}),
  ],
);

const teeBoxyOversized = TopPart(
  id: 'tee_boxy_oversized',
  label: 'Oversized tee',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  prints: PrintPlacement(),
  channels: [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
  colorways: [
    Colorway('Cream', {
      ColorChannel.top: 0xFFF1E6CF,
      ColorChannel.accent: 0xFFF07A25,
      ColorChannel.under: 0xFF1F2B5A,
    }),
    Colorway('Butter yellow', {
      ColorChannel.top: 0xFFF2C230,
      ColorChannel.accent: 0xFF1F2B5A,
      ColorChannel.under: 0xFFF1E6CF,
    }),
    Colorway('Washed lavender', {
      ColorChannel.top: 0xFF9AA0D6,
      ColorChannel.accent: 0xFFF1E6CF,
      ColorChannel.under: 0xFF5A3B82,
    }),
    Colorway('Night', {
      ColorChannel.top: 0xFF23232C,
      ColorChannel.accent: 0xFFD8A83A,
      ColorChannel.under: 0xFFD02A2A,
    }),
  ],
);
