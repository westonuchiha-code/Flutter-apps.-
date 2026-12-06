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

/// `shoe_sneaker_white_chunky`: big 90s trainers. A thick two-part sole
/// that flares past the upper and curls up at the toe, a tall round toe
/// box, a padded collar and a fat tongue.
ShoeFit _fit(BodyForm f) {
  final b = f.base;
  return (
    len: b.footLen,
    width: b.footW * 1.06,
    sole: b.ankleY * 0.56,
    height: b.ankleY * 1.5,
  );
}

void _build(FacetBuilder b, FacetSpec s, double side) {
  final len = s.footLen, hw = s.footW / 2;
  final heelZ = -len * 0.3, toeZ = len * 0.7;
  const w = Wt(FJ.footL);
  List<int> ring(double k, List<double> ys, {double toeBack = 0}) {
    final tz = toeZ - toeBack;
    final pts = [
      (0.0, heelZ * (0.92 + 0.08 * k)),
      (hw * 0.84 * k, heelZ * 0.8),
      (hw * 1.0 * k, len * 0.22),
      (hw * 0.76 * k, tz * 0.94),
      (0.0, tz),
      (-hw * 0.76 * k, tz * 0.94),
      (-hw * 0.92 * k, len * 0.22),
      (-hw * 0.8 * k, heelZ * 0.8),
    ];
    return [
      for (var i = 0; i < 8; i++)
        b.vert(
          Vector3((s.footX + pts[i].$1) * side, ys[i], pts[i].$2),
          side < 0 ? w.mirrored : w,
        ),
    ];
  }

  final sole = s.soleH, top = s.shoeH, up = top - sole;
  final toeH = sole + up * 0.48, midH = sole + up * 0.66;
  final heelH = sole + up * 0.8;
  // The sole curls up under the toe.
  final spring = [
    0.0,
    0.0,
    0.0,
    sole * 0.18,
    sole * 0.3,
    sole * 0.18,
    0.0,
    0.0,
  ];
  final r0 = ring(0.9, spring);
  final r1 = ring(1.07, [for (final y in spring) y * 0.6 + sole * 0.45]);
  final r2 = ring(1.0, List.filled(8, sole));
  final r3 = ring(0.86, [
    heelH,
    heelH,
    midH,
    toeH,
    toeH * 0.97,
    toeH,
    midH,
    heelH,
  ], toeBack: len * 0.04);
  // The collar: padded, the tongue standing up in front.
  final cr = hw * 0.84;
  final r4 = [
    for (var i = 0; i < 8; i++)
      () {
        final a = 2 * math.pi * i / 8;
        final front = -math.cos(a);
        return b.vert(
          Vector3(
            (s.footX + math.sin(a) * cr) * side,
            top + (front > 0 ? front * up * 0.24 : 0),
            -0.004 - math.cos(a) * cr * (front > 0 ? 1.3 : 1.08),
          ),
          side < 0 ? w.mirrored : w,
        );
      }(),
  ];
  (double, double) tx(int i) {
    final p = b.pos(i);
    return Tex.shoe.at(
      ((p.z - heelZ) / len).clamp(0.0, 1.0).toDouble(),
      (1 - p.y / (top * 1.18)).clamp(0.0, 1.0).toDouble(),
    );
  }

  final centre = Vector3(s.footX * side, sole + 0.01, len * 0.2);
  final dark = Tex.shoe.at(0.02, 0.02);
  b.polyFacing(r0, [for (final i in r0) tx(i)], centre);
  if (trousersCoverShoe(s)) {
    // Long trousers hide the collar and the heel: only the sole and the
    // toe box are built (what is inside the trouser leg would only fight
    // it for the same place on screen).
    for (final (lo, up) in [(r0, r1), (r1, r2)]) {
      for (var k = 0; k < 8; k++) {
        final q = [lo[k], lo[(k + 1) % 8], up[(k + 1) % 8], up[k]];
        b.polyFacing(q, [for (final i in q) tx(i)], centre);
      }
    }
    for (var k = 2; k < 6; k++) {
      final q = [r2[k], r2[k + 1], r3[k + 1], r3[k]];
      b.polyFacing(q, [for (final i in q) tx(i)], centre);
    }
    final lid = [for (var k = 2; k <= 6; k++) r3[k]];
    b.polyFacing(lid, [for (final i in lid) tx(i)], centre);
    // (Closed over with its own cloth: what shows of it under a hem
    // that lies on the instep is shoe, not a hole.)
    b.polyFacing(r2, [for (final i in r2) tx(i)], centre - Vector3(0, sole, 0));
    return;
  }
  final rings = [r0, r1, r2, r3, r4];
  for (var j = 0; j + 1 < rings.length; j++) {
    for (var k = 0; k < 8; k++) {
      final q = [
        rings[j][k],
        rings[j][(k + 1) % 8],
        rings[j + 1][(k + 1) % 8],
        rings[j + 1][k],
      ];
      b.polyFacing(q, [for (final i in q) tx(i)], centre);
    }
  }
  b.polyFacing(r4, [for (final _ in r4) dark], centre);
}

void _paint(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.shoe);
  final w = p.w, h = p.h;
  final soleRow = h * (1 - s.soleH / (s.shoeH * 1.18));
  final midRow = h * (1 - s.soleH * 0.45 / (s.shoeH * 1.18));
  final panel = mixColor(c.shoe, c.shoeShade, 0.55);
  final deep = mixColor(c.shoeShade, c.line, 0.4);
  p.fill(c.shoe);
  // (In cloth: an airy mesh upper.)
  clothOver(
    p,
    s,
    'shoes',
    'mesh_white',
    0,
    0,
    w,
    soleRow,
    c.shoe,
    c.shoeShade,
    _white,
    strength: 0.5,
  );
  // The leather upper is round: shade pooling low and at the heel.
  p.tint(
    0,
    0,
    w,
    soleRow,
    c.shoeShade,
    (x, y) => (y - (soleRow - 4.5)) / 4.5,
    max: 0.7,
  );
  // Overlays: a heel counter and a wavy side panel in a greyer leather,
  // the toe cap's seam, holes punched over the toes.
  p.poly([
    (0, 3.5),
    (w * 0.16, 3.5),
    (w * 0.3, soleRow - 3.2),
    (w * 0.52, soleRow - 4.6),
    (w * 0.66, soleRow),
    (0, soleRow),
  ], panel);
  p.path([
    (w * 0.16, 3.5),
    (w * 0.3, soleRow - 3.2),
    (w * 0.52, soleRow - 4.6),
    (w * 0.66, soleRow),
  ], c.shoeShade);
  // A pull tab at the heel.
  p.rect(0, 3.5, w * 0.1, 7.2, c.accent);
  p.rect(0, 6.4, w * 0.1, 7.2, c.accentShade);
  // The flash: a bar and a dot on the side panel.
  p.poly([
    (w * 0.2, soleRow - 1.2),
    (w * 0.3, soleRow - 1.2),
    (w * 0.4, soleRow - 3.4),
    (w * 0.3, soleRow - 3.4),
  ], c.accent);
  p.rect(w * 0.44, soleRow - 3.2, w * 0.49, soleRow - 2, c.accent);
  p.path([
    (w * 0.74, soleRow),
    (w * 0.78, soleRow - 4),
    (w * 0.88, soleRow - 5.6),
    (w, soleRow - 5.8),
  ], c.shoeShade);
  for (final (x, y) in [(0.84, 2.6), (0.9, 2.2), (0.87, 1.2), (0.94, 3.2)]) {
    p.rect(w * x, soleRow - y - 0.6, w * x + 0.7, soleRow - y, c.shoeShade);
  }
  p.rect(w * 0.84, soleRow - 5.2, w * 0.93, soleRow - 4.4, _white);
  // Padded collar and tongue: a fat roll, lit on top.
  p.rect(0, 0, w * 0.5, 3.5, panel);
  p.rect(0, 0.8, w * 0.5, 1.8, mixColor(c.shoe, _white, 0.5));
  p.rect(0, 3, w * 0.5, 3.6, c.shoeShade);
  p.rect(w * 0.5, 0, w * 0.64, 2.2, c.shoe);
  p.rect(w * 0.52, 0.6, w * 0.62, 1.6, c.accent);
  // Laces: fat, with shadows.
  for (var i = 0; i < 4; i++) {
    final x = w * (0.47 + i * 0.07), y = 3.2 + i * 1.8;
    p.line(x, y + 0.8, x + 3.4, y + 2, c.shoeShade, width: 1);
    p.line(x, y, x + 3.4, y + 1.2, _white, width: 0.9);
  }
  // The sole: a pale midsole with a window at the heel and grooves, on a
  // coloured outsole with tread.
  final mid = mixColor(c.shoe, _white, 0.3);
  p.rect(0, soleRow, w, h, mid);
  p.rect(0, soleRow, w, soleRow + 0.8, deep);
  p.rect(0, soleRow + 0.8, w, soleRow + 1.5, _white, opacity: 0.5);
  p.tint(
    0,
    soleRow + 1.5,
    w,
    midRow,
    c.shoeShade,
    (x, y) => (y - soleRow - 1.5) / (midRow - soleRow - 1.5),
    max: 0.5,
    levels: 2,
  );
  p.rect(w * 0.06, soleRow + 1.6, w * 0.3, midRow - 0.5, c.accent);
  // (In cloth: the window shows speckled foam.)
  clothOver(
    p,
    s,
    'shoes',
    'foam_teal',
    w * 0.06,
    soleRow + 1.6,
    w * 0.3,
    midRow - 0.5,
    c.accent,
    c.accentShade,
    mixColor(c.accent, _white, 0.6),
    strength: 1,
  );
  p.rect(w * 0.06, soleRow + 1.6, w * 0.3, soleRow + 2.2, c.accentShade);
  for (final x in [0.4, 0.52, 0.64]) {
    p.line(w * x, soleRow + 1.4, w * x + 2, midRow - 0.4, c.shoeShade);
  }
  p.rect(0, midRow, w, h, c.sole);
  p.rect(0, midRow, w, midRow + 0.7, shadeColor(c.sole, 0.7));
  p.rect(0, h - 1.4, w, h, shadeColor(c.sole, 0.6));
  for (var x = 1.5; x < w; x += 3) {
    p.rect(x, midRow + 1, x + 0.9, h, shadeColor(c.sole, 0.6));
  }
  // Inside the collar.
  p.rect(0, 0, 1.6, 1.6, c.line);
}

const sneakerWhiteChunky = ShoePart(
  defaultFinish: FabricFinish.redraw,
  id: 'shoe_sneaker_white_chunky',
  label: 'Chunky sneakers',
  fit: _fit,
  build: _build,
  paintShoe: _paint,
  triangles: 160,
  channels: [ColorChannel.shoe, ColorChannel.sole, ColorChannel.accent],
  colorways: [
    Colorway('White / gum', {
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFC79A57,
      ColorChannel.accent: 0xFF2F5FC4,
    }),
    Colorway('White / signal red', {
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
      ColorChannel.accent: 0xFFD02A2A,
    }),
    Colorway('Cream / navy', {
      ColorChannel.shoe: 0xFFEFE6D0,
      ColorChannel.sole: 0xFF1F2B5A,
      ColorChannel.accent: 0xFFD8A83A,
    }),
  ],
);
