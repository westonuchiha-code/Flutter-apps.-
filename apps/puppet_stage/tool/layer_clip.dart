// Do a character's layers show through each other? Two things go wrong
// with a jacket worn over a top on a renderer that sorts triangles and
// has no depth buffer:
//
//  * poke: something worn under the shell (the top, the seat, a leg)
//    really is outside it: the nearest surface is the inner one, with
//    the shell's outside just behind it;
//  * sort: the surfaces are in the right places, but the renderer's
//    far-to-near order (the mean depth of each triangle plus its piece's
//    depthBias) paints the wrong one on top.
//
// [layerClips] finds both by drawing the posed character twice at low
// resolution, once in the renderer's order and once with a real depth
// test, from one camera; [scanLayers] does it from all round.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
// (The builders, to know which of the body's triangles are which.)
// ignore: implementation_imports
import 'package:character_kit/src/facet/body.dart';
// ignore: implementation_imports
import 'package:character_kit/src/facet/layer.dart' show buildTopExtras;
import 'package:engine3d/engine3d.dart';

/// What was found in one view: pixels by kind. [poke] is keyed by what
/// pokes through the shell ('torso', 'leg'); [sort] by 'drawn over
/// nearest' ('shell over arm', 'torso over shell').
class ClipReport {
  final poke = <String, int>{}, sort = <String, int>{};

  /// Pixels the character covers.
  int pixels = 0;

  /// Where the faults are, row by row on the grid that was checked (1: a
  /// poke, 2: a sorting fault with the shell); from one view only.
  Uint8List? marks;

  int get pokes => poke.values.fold(0, (a, b) => a + b);

  /// Sorting faults that show: the shell against something else.
  int get shellSorts => [
    for (final e in sort.entries)
      if (e.key.contains('shell')) e.value,
  ].fold(0, (a, b) => a + b);

  void add(ClipReport o) {
    pixels += o.pixels;
    for (final e in o.poke.entries) {
      poke[e.key] = (poke[e.key] ?? 0) + e.value;
    }
    for (final e in o.sort.entries) {
      sort[e.key] = (sort[e.key] ?? 0) + e.value;
    }
  }

  @override
  String toString() =>
      'poke $poke, sort ${{for (final e in sort.entries)
        if (e.value > 0) e.key: e.value}} of $pixels px';
}

const _classes = [
  'torso',
  'arm',
  'leg',
  'hand',
  'shoe',
  'head',
  'hair',
  'shell',
];

/// The kind of each triangle of the body piece of [s], in build order.
List<int> _bodyClasses(FacetSpec s) {
  final out = <int>[];
  final b = FacetBuilder(Tex.page.toDouble());
  void step(int kind, void Function() build) {
    final before = b.triangleCount;
    build();
    out.addAll(List.filled(b.triangleCount - before, kind));
  }

  // (What an open jacket covers of the top is a piece of its own.)
  step(0, () => buildTorso(b, s, FacetBuilder(Tex.page.toDouble())));
  // (A zipped jacket's hood is part of the body piece.)
  step(0, () => buildTopExtras(b, FacetBuilder(Tex.page.toDouble()), s));
  for (final side in [1.0, -1.0]) {
    step(1, () => buildArm(b, s, side));
    step(2, () => buildLeg(b, s, side));
    step(3, () => buildHand(b, s, side));
    step(4, () => buildShoe(b, s, side));
    step(2, () => FacetParts.sockOf(s)?.build?.call(b, s, side));
  }
  return out;
}

/// Checks [c] as posed, seen by [camera], on a [w] by [h] grid.
/// [behind]: how far behind an inner surface the shell's outside may be
/// and still count as poked through.
ClipReport layerClips(
  FacetCharacter c,
  Camera camera, {
  int w = 120,
  int h = 160,
  double behind = 0.05,
}) {
  updateSkins(c.root);
  final bodyKinds = _bodyClasses(c.model.spec);
  // (The shell's own triangles come first in its piece; a hood after.)
  final shellRings = c.model.spec.outer.length;
  final shellTriangles = shellRings < 2 ? 0 : (shellRings - 1) * 20;
  final f = 1 / math.tan(camera.fov * math.pi / 360);
  final view = camera.view;
  // Per triangle: screen corners, view depths, kind, sort key, facing.
  final xy = <Float64List>[], zs = <Float64List>[];
  final kind = <int>[], front = <bool>[];
  final key = <double>[];
  c.root.visit(Matrix4.identity(), (n, world) {
    final m = n.mesh;
    if (m == null || !n.name.startsWith('skin:')) return;
    final piece = n.name.substring(5);
    final twoSided = n.material?.doubleSided ?? false;
    final mv = view * world;
    for (var t = 0; t < m.triangleCount; t++) {
      final p = Float64List(6), z = Float64List(3);
      var ok = true;
      for (var k = 0; k < 3; k++) {
        final i = m.indices[t * 3 + k];
        final v = mv.transformed3(
          Vector3(
            m.positions[i * 3],
            m.positions[i * 3 + 1],
            m.positions[i * 3 + 2],
          ),
        );
        if (v.z > -camera.near) ok = false;
        p[k * 2] = w / 2 + v.x * f / -v.z * h / 2;
        p[k * 2 + 1] = h / 2 - v.y * f / -v.z * h / 2;
        z[k] = v.z;
      }
      if (!ok) continue;
      final area =
          (p[2] - p[0]) * (p[5] - p[1]) - (p[4] - p[0]) * (p[3] - p[1]);
      // (As the renderer: back faces of one-sided pieces are not drawn.)
      if (area == 0 || (area > 0 && !twoSided)) continue;
      xy.add(p);
      zs.add(z);
      // (The facing inside the shell's front edge is not its outside.)
      front.add(
        area < 0 && !(piece == 'outer' && t < shellTriangles && t % 10 >= 8),
      );
      key.add((z[0] + z[1] + z[2]) / 3 + n.depthBias);
      kind.add(switch (piece) {
        'body' => bodyKinds[t],
        'under' => 0,
        'outer' => 7,
        'hair' || 'hat' || 'acc' => 6,
        _ => 5,
      });
    }
  });
  final n = xy.length;
  final order = List.generate(n, (i) => i)
    ..sort((a, b) => key[a].compareTo(key[b]));
  final drawn = Int16List(w * h)..fillRange(0, w * h, -1);
  final nearest = Int16List(w * h)..fillRange(0, w * h, -1);
  final depth = Float64List(w * h)..fillRange(0, w * h, -1e9);
  // The nearest outside face of the shell at each pixel.
  final shell = Float64List(w * h)..fillRange(0, w * h, -1e9);
  void raster(int t, void Function(int at, double z) plot) {
    final p = xy[t], z = zs[t];
    final x0 = math.max(0, [p[0], p[2], p[4]].reduce(math.min).floor()),
        x1 = math.min(w - 1, [p[0], p[2], p[4]].reduce(math.max).ceil()),
        y0 = math.max(0, [p[1], p[3], p[5]].reduce(math.min).floor()),
        y1 = math.min(h - 1, [p[1], p[3], p[5]].reduce(math.max).ceil());
    final area = (p[2] - p[0]) * (p[5] - p[1]) - (p[4] - p[0]) * (p[3] - p[1]);
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final px = x + 0.5, py = y + 0.5;
        final a =
                ((p[2] - px) * (p[5] - py) - (p[4] - px) * (p[3] - py)) / area,
            b = ((p[4] - px) * (p[1] - py) - (p[0] - px) * (p[5] - py)) / area;
        final g = 1 - a - b;
        if (a < 0 || b < 0 || g < 0) continue;
        // (1/z is what is linear across the screen.)
        plot(y * w + x, 1 / (a / z[0] + b / z[1] + g / z[2]));
      }
    }
  }

  for (final t in order) {
    raster(t, (at, _) => drawn[at] = kind[t]);
  }
  for (var t = 0; t < n; t++) {
    raster(t, (at, z) {
      if (z > depth[at]) {
        depth[at] = z;
        nearest[at] = kind[t];
      }
      if (kind[t] == 7 && front[t] && z > shell[at]) shell[at] = z;
    });
  }
  final r = ClipReport()..marks = Uint8List(w * h);
  for (var i = 0; i < w * h; i++) {
    final near = nearest[i], top = drawn[i];
    if (near < 0) continue;
    r.pixels++;
    if ((near == 0 || near == 2) &&
        shell[i] > -1e8 &&
        depth[i] - shell[i] < behind) {
      r.poke[_classes[near]] = (r.poke[_classes[near]] ?? 0) + 1;
      r.marks![i] = 1;
    } else if (top != near) {
      final k = '${_classes[top]} over ${_classes[near]}';
      r.sort[k] = (r.sort[k] ?? 0) + 1;
      if (top == 7 || near == 7) r.marks![i] = 2;
    }
  }
  return r;
}

/// A camera looking at [target] from [degrees] round the character (0:
/// the front), [lift] metres above it.
Camera orbitCamera(
  Vector3 target,
  double degrees,
  double distance, {
  double lift = 0.15,
  double fov = 30,
}) {
  final a = degrees * math.pi / 180;
  return Camera(
    position:
        target + Vector3(math.sin(a) * distance, lift, math.cos(a) * distance),
    yaw: a,
    pitch: -math.atan2(lift, distance),
    fov: fov,
  );
}

/// [layerClips] from [views] directions all round [c] as posed.
ClipReport scanLayers(
  FacetCharacter c, {
  int views = 8,
  void Function(double degrees, ClipReport r)? each,
}) {
  final s = c.model.spec;
  final target = Vector3(0, s.height * 0.52, 0);
  final total = ClipReport();
  for (var v = 0; v < views; v++) {
    final deg = v * 360 / views;
    final r = layerClips(c, orbitCamera(target, deg, s.height * 2.1 + 0.5));
    each?.call(deg, r);
    total.add(r);
  }
  return total;
}
