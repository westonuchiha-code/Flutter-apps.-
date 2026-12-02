import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../accessories.dart';
import '../body.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';

const _white = 0xFFFFFFFF;

/// How big the medallion is (its radius, in head heights), and where the
/// chain's picture and the medallion's are in [Tex.neckwear] (0..1).
const _disc = 0.14, _chainU = 0.26;

/// `neck_gold_medallion`: a fat chain from the sides of the neck down the
/// chest to a big round medallion (an original: a sun with a face). It
/// lies on whatever the torso wears (a tee, a zipped jacket; under an
/// open jacket, on the top inside it) and follows the chest.
void _build(FacetBuilder b, FacetSpec s) {
  final u = s.neckY - s.hipsY, hh = s.head.height;
  final r = _disc * hh;
  // Off the cloth, so it sorts over it.
  const off = 0.012;
  final neckY = math.min(s.torso.last.y, s.neckY + 0.04 * u);
  final my = s.chestY - 0.03 * u;
  Vector3 on(double x, double y, [double lift = off]) =>
      Vector3(x, y, chestSurface(s, x, y) + lift);
  final centre = on(0, my, off + 0.006);
  // Each side: from behind the collar bone, over the collar, down the
  // chest to the medallion's top.
  final wide = s.neckR * 1.35, half = 0.03 * u;
  for (final side in [1.0, -1.0]) {
    final path = [
      Vector3(side * wide, neckY + 0.004, s.neckR * 0.2),
      on(side * wide * 0.96, neckY - 0.02 * u),
      on(side * wide * 0.62, (neckY + my) / 2 + r * 0.4),
      on(side * r * 0.3, my + r * 0.86),
    ];
    final rows = <List<int>>[];
    for (final p in path) {
      final w = torsoWeight(s, p.y);
      rows.add([
        b.vert(p + Vector3(-half, 0, 0), w),
        b.vert(p + Vector3(half, 0, 0), w),
      ]);
    }
    for (var i = 0; i + 1 < rows.length; i++) {
      // (The links repeat down the chain.)
      final v0 = i / 3, v1 = (i + 1) / 3;
      b.polyFacing(
        [rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]],
        [
          Tex.neckwear.at(0.02, v0),
          Tex.neckwear.at(_chainU - 0.04, v0),
          Tex.neckwear.at(_chainU - 0.04, v1),
          Tex.neckwear.at(0.02, v1),
        ],
        Vector3(0, path[i].y, 0),
      );
    }
  }
  // The medallion: eight sides, tipped a little to face up.
  final w = torsoWeight(s, my);
  final rim = [
    for (var k = 0; k < 8; k++)
      () {
        final a = 2 * math.pi * (k + 0.5) / 8;
        return b.vert(
          centre +
              Vector3(math.sin(a) * r, math.cos(a) * r, math.cos(a) * r * 0.12),
          w,
        );
      }(),
  ];
  const mu = (_chainU + 1) / 2, mr = (1 - _chainU) / 2;
  b.polyFacing(rim, [
    for (var k = 0; k < 8; k++)
      () {
        final a = 2 * math.pi * (k + 0.5) / 8;
        return Tex.neckwear.at(
          mu + math.sin(a) * mr * 0.96,
          0.5 - math.cos(a) * 0.48,
        );
      }(),
  ], Vector3(0, my, 0));
}

void _paint(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.neckwear);
  final w = p.w, h = p.h;
  final light = mixColor(c.metal, _white, 0.6);
  final deep = mixColor(c.metalShade, c.line, 0.45);
  final cw = _chainU * w;
  final finish = finishOf(s, 'neck');
  if (finish != FabricFinish.painted) {
    // In metal: the Metal Lab's tile or shine ramp for the links, and
    // its own medallion (or a disc of the photo tile).
    final m = metalLike(c.metal);
    final photo = finish == FabricFinish.photo;
    p.texels(0, 0, cw, h, (tx, ty) => photo ? m.photo(tx, ty) : m.shine(0.55));
    for (var y = 0.0; y < h; y += 4) {
      p.rect(0, y + 3, cw, y + 4, m.shine(0));
      p.rect(0.8, y + 0.4, cw - 2.2, y + 1.3, m.shine(1));
      p.rect(cw - 2, y, cw, y + 3, m.shine(0.25));
    }
    final cx = (cw + w) / 2, cy = h / 2, r = (w - cw) / 2;
    p.rect(cw, 0, w, h, m.shine(0.2));
    final ox = (cx - 8).round(), oy = (cy - 8).round();
    p.texels(cw, 0, w, h, (tx, ty) {
      if (!photo) return m.medallion(tx - ox, ty - oy);
      final dx = tx + 0.5 - cx, dy = ty + 0.5 - cy;
      final d2 = dx * dx + dy * dy;
      if (d2 > r * r) return null;
      return d2 > (r - 1.3) * (r - 1.3) ? m.shine(0.15) : m.photo(tx, ty);
    });
    if (photo) p.rect(cx - 4, cy - 5, cx - 2, cy - 4, m.shine(1));
    return;
  }
  // The chain: fat links, each lit on top, dark between.
  p.rect(0, 0, cw, h, c.metal);
  for (var y = 0.0; y < h; y += 4) {
    p.rect(0, y + 3, cw, y + 4, deep);
    p.rect(0.8, y + 0.4, cw - 2.2, y + 1.3, light);
    p.rect(cw - 2, y, cw, y + 3, c.metalShade);
  }
  // The medallion: a rim, and a sun with a sleepy face.
  final cx = (cw + w) / 2, cy = h / 2, r = (w - cw) / 2;
  p.rect(cw, 0, w, h, c.metalShade);
  p.ellipse(cx, cy, r, r, c.metalShade);
  p.ellipse(cx, cy, r - 1, r - 1, c.metal);
  for (var k = 0; k < 8; k++) {
    final a = 2 * math.pi * k / 8;
    p.line(
      cx + math.sin(a) * (r - 4.2),
      cy - math.cos(a) * (r - 4.2),
      cx + math.sin(a) * (r - 1.6),
      cy - math.cos(a) * (r - 1.6),
      c.metalShade,
      width: 1.2,
    );
  }
  p.ellipse(cx, cy, r - 4.4, r - 4.4, light);
  p.ellipse(cx + 0.5, cy + 0.5, r - 5, r - 5, mixColor(c.metal, _white, 0.25));
  p.rect(cx - 2.6, cy - 1.2, cx - 1, cy - 0.3, deep);
  p.rect(cx + 1, cy - 1.2, cx + 2.6, cy - 0.3, deep);
  p.path([(cx - 1.8, cy + 1.6), (cx, cy + 2.6), (cx + 1.8, cy + 1.6)], deep);
  p.rect(cx - 5, cy - 6, cx - 3, cy - 5, _white);
}

const neckGoldMedallion = AccessoryPart(
  id: 'neck_gold_medallion',
  slot: PartSlot.neck,
  label: 'Medallion chain',
  build: _build,
  paint: _paint,
  channels: [ColorChannel.metal],
  colorways: [
    Colorway('Gold', {ColorChannel.metal: 0xFFD8A83A}),
    Colorway('Silver', {ColorChannel.metal: 0xFFC0C4CC}),
  ],
);
