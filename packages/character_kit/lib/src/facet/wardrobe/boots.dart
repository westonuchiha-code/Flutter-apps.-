import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../fit.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';

const _white = 0xFFFFFFFF;

/// `shoe_work_boot_timber`: six-inch work boots. Nubuck, laced up the
/// front over a tongue, a padded leather collar round the ankle, a
/// stitched welt and a heavy lug sole.
ShoeFit _fit(BodyForm f) {
  final b = f.base;
  return (
    len: b.footLen * 0.98,
    width: b.footW * 1.08,
    sole: b.ankleY * 0.62,
    height: b.ankleY * 2.15,
  );
}

void _build(FacetBuilder b, FacetSpec s, double side) {
  final len = s.footLen, hw = s.footW / 2;
  final heelZ = -len * 0.3, toeZ = len * 0.7;
  const w = Wt(FJ.footL);
  int vert(double x, double y, double z) =>
      b.vert(Vector3((s.footX + x) * side, y, z), side < 0 ? w.mirrored : w);
  List<int> ring(double k, List<double> ys, {double toeBack = 0}) {
    final tz = toeZ - toeBack;
    final pts = [
      (0.0, heelZ * (0.92 + 0.08 * k)),
      (hw * 0.84 * k, heelZ * 0.8),
      (hw * 1.0 * k, len * 0.22),
      (hw * 0.8 * k, tz * 0.93),
      (0.0, tz),
      (-hw * 0.8 * k, tz * 0.93),
      (-hw * 0.92 * k, len * 0.22),
      (-hw * 0.8 * k, heelZ * 0.8),
    ];
    return [for (var i = 0; i < 8; i++) vert(pts[i].$1, ys[i], pts[i].$2)];
  }

  final sole = s.soleH, top = s.shoeH, up = top - sole;
  final toeH = sole + up * 0.3, midH = sole + up * 0.4;
  final heelH = sole + up * 0.46;
  final spring = [
    0.0,
    0.0,
    0.0,
    sole * 0.12,
    sole * 0.2,
    sole * 0.12,
    0.0,
    0.0,
  ];
  final r0 = ring(0.95, spring);
  final r1 = ring(1.08, [for (final y in spring) y * 0.5 + sole * 0.5]);
  final r2 = ring(1.04, List.filled(8, sole));
  final r3 = ring(0.9, [
    heelH,
    heelH,
    midH,
    toeH,
    toeH * 0.97,
    toeH,
    midH,
    heelH,
  ], toeBack: len * 0.03);
  (double, double) tx(int i) {
    final p = b.pos(i);
    return Tex.shoe.at(
      ((p.z - heelZ) / len).clamp(0.0, 1.0).toDouble(),
      (1 - p.y / (top * 1.18)).clamp(0.0, 1.0).toDouble(),
    );
  }

  final centre = Vector3(s.footX * side, sole + 0.01, len * 0.2);
  final dark = Tex.shoe.at(0.02, 0.02);
  void band(List<int> lo, List<int> hi, [int from = 0, int to = 8]) {
    for (var k = from; k < to; k++) {
      final q = [lo[k], lo[(k + 1) % 8], hi[(k + 1) % 8], hi[k]];
      b.polyFacing(q, [for (final i in q) tx(i)], centre);
    }
  }

  b.polyFacing(r0, [for (final i in r0) tx(i)], centre);
  band(r0, r1);
  band(r1, r2);
  if (trousersCoverShoe(s)) {
    // Under long trousers: the sole and the toe (see the sneakers).
    band(r2, r3, 2, 6);
    final lid = [for (var k = 2; k <= 6; k++) r3[k]];
    b.polyFacing(lid, [for (final i in lid) tx(i)], centre);
    // (Closed over with its own cloth: what shows of it under a hem
    // that lies on the instep is shoe, not a hole.)
    b.polyFacing(r2, [for (final i in r2) tx(i)], centre - Vector3(0, sole, 0));
    return;
  }
  // The shaft: round the ankle, then the padded collar, the tongue
  // standing a little higher in front.
  List<int> round(double y, double r, double lift) => [
    for (var i = 0; i < 8; i++)
      () {
        final a = 2 * math.pi * i / 8;
        final front = -math.cos(a);
        return vert(
          math.sin(a) * r,
          y + (front > 0 ? front * lift : 0),
          -0.006 - math.cos(a) * r * (front > 0 ? 1.22 : 1.06),
        );
      }(),
  ];
  band(r2, r3);
  if (trousersOverShaft(s, hw * 0.86)) {
    // Trousers that taper into the boot (track pants) hide its shaft:
    // the foot alone, closed over where the leg goes in.
    b.polyFacing(r3, [for (final i in r3) tx(i)], centre);
    return;
  }
  final r4 = round(sole + up * 0.66, hw * 0.76, up * 0.04);
  final r5 = round(top, hw * 0.86, up * 0.1);
  band(r3, r4);
  band(r4, r5);
  b.polyFacing(r5, [for (final _ in r5) dark], centre);
}

void _paint(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.shoe);
  final w = p.w, h = p.h;
  final full = s.shoeH * 1.18;
  double row(double y) => h * (1 - y / full);
  final soleRow = row(s.soleH), midRow = row(s.soleH * 0.5);
  final up = s.shoeH - s.soleH;
  final ankle = row(s.soleH + up * 0.66);
  final light = mixColor(c.shoe, _white, 0.4);
  final leather = mixColor(c.shoeShade, 0xFF2E1C10, 0.6);
  final deep = mixColor(c.shoeShade, c.line, 0.45);
  p.fill(c.shoe);
  final cloth = clothOver(
    p,
    s,
    'shoes',
    'jersey_brushed_brown',
    0,
    0,
    w,
    soleRow,
    c.shoe,
    c.shoeShade,
    light,
    strength: 0.55,
  );
  // Nubuck: soft shade low on the foot and at the heel, a nap of specks.
  p.tint(
    0,
    0,
    w,
    soleRow,
    c.shoeShade,
    (x, y) => (y - (soleRow - 4)) / 4,
    max: 0.7,
  );
  p.tint(
    0,
    0,
    w * 0.3,
    soleRow,
    c.shoeShade,
    (x, y) => 1 - x / (w * 0.2),
    max: 0.6,
  );
  if (!cloth) {
    p.shape(
      0,
      0,
      w,
      soleRow,
      (x, y) => (x.floor() * 3 + y.floor() * 7) % 11 == 0,
      light,
      opacity: 0.4,
    );
  }
  // The heel counter and the quarter's seam, double stitched.
  p.poly([
    (0, ankle + 1),
    (w * 0.13, ankle + 1),
    (w * 0.2, soleRow),
    (0, soleRow),
  ], mixColor(c.shoe, c.shoeShade, 0.6));
  p.path([
    (w * 0.22, soleRow),
    (w * 0.3, ankle + 1.5),
    (w * 0.44, ankle - 3),
  ], c.shoeShade);
  p.path([
    (w * 0.25, soleRow),
    (w * 0.33, ankle + 1.5),
    (w * 0.47, ankle - 3),
  ], light);
  // The moc toe: a seam round the top of the toe box.
  p.path([
    (w * 0.66, soleRow - 0.5),
    (w * 0.72, soleRow - 3.2),
    (w * 0.86, soleRow - 4.4),
    (w, soleRow - 4.6),
  ], c.shoeShade);
  p.rect(w * 0.84, soleRow - 3.6, w * 0.94, soleRow - 2.8, light);
  // The padded collar: dark leather in fat rolls.
  final collar = row(s.shoeH) + 3.2;
  p.rect(0, 0, w * 0.52, collar, leather);
  p.rect(
    0,
    row(s.shoeH) - 0.2,
    w * 0.52,
    row(s.shoeH) + 0.8,
    mixColor(leather, _white, 0.3),
  );
  for (final x in [0.12, 0.26, 0.4]) {
    p.rect(
      w * x,
      row(s.shoeH) - 1,
      w * x + 0.8,
      collar,
      shadeColor(leather, 0.7),
    );
  }
  p.rect(0, collar, w * 0.52, collar + 0.7, c.shoeShade);
  // The tongue, and laces through brass eyelets up the front.
  p.rect(w * 0.52, 0, w * 0.7, ankle - 2, mixColor(c.shoe, c.shoeShade, 0.4));
  for (var i = 0; i < 5; i++) {
    final x = w * (0.47 + i * 0.045), y = collar + 0.4 + i * 1.7;
    p.line(x, y + 0.9, x + 3.6, y + 1.6, c.shoeShade);
    p.line(x, y, x + 3.6, y + 0.7, mixColor(c.shoe, _white, 0.65));
    p.rect(
      x - 0.9,
      y - 0.3,
      x + 0.1,
      y + 0.7,
      // (In cloth: the Metal Lab's brass.)
      cloth ? metalLike(0xFFB08040).shine(0.7) : 0xFF8A6A2A,
    );
  }
  // The welt: a ledge with a row of pale stitches; then the sole, a
  // midsole line and deep lugs.
  p.rect(0, soleRow - 1, w, soleRow, c.shoeShade);
  for (var x = 0.5; x < w; x += 2) {
    p.rect(
      x,
      soleRow - 0.9,
      x + 1,
      soleRow - 0.2,
      mixColor(c.shoe, _white, 0.7),
    );
  }
  p.rect(0, soleRow, w, h, c.sole);
  p.rect(0, soleRow, w, soleRow + 0.7, deep);
  p.rect(
    0,
    soleRow + 0.7,
    w,
    soleRow + 1.4,
    mixColor(c.sole, _white, 0.4),
    opacity: 0.5,
  );
  p.rect(0, midRow, w, h, shadeColor(c.sole, 0.82));
  p.rect(0, midRow, w, midRow + 0.6, shadeColor(c.sole, 0.6));
  for (var x = 1.0; x < w; x += 3.2) {
    p.rect(x, midRow + 1.1, x + 1.3, h, shadeColor(c.sole, 0.42));
  }
  // (The heel stands apart from the forefoot.)
  p.rect(w * 0.3, h - 1.6, w * 0.38, h, shadeColor(c.sole, 0.42));
  p.rect(0, 0, 1.6, 1.6, c.line);
}

const shoeWorkBootTimber = ShoePart(
  defaultFinish: FabricFinish.redraw,
  id: 'shoe_work_boot_timber',
  label: 'Work boots',
  fit: _fit,
  build: _build,
  paintShoe: _paint,
  triangles: 190,
  channels: [ColorChannel.shoe, ColorChannel.sole],
  colorways: [
    Colorway('Wheat', {
      ColorChannel.shoe: 0xFFC79A57,
      ColorChannel.sole: 0xFFD8B070,
    }),
    Colorway('Black', {
      ColorChannel.shoe: 0xFF2C2C32,
      ColorChannel.sole: 0xFF4A4A52,
    }),
    Colorway('Chestnut', {
      ColorChannel.shoe: 0xFF7A4A2A,
      ColorChannel.sole: 0xFF3A2C24,
    }),
  ],
);
