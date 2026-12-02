import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'mesh.dart';
import 'spec.dart';

/// The layer system: a jacket worn open over a top.
///
/// There is no depth buffer, so layers are solved in the geometry. The
/// top underneath keeps only what shows (its front, and what hangs out
/// below the jacket: see [buildTorso]); the arms are the jacket's sleeves
/// alone; and the jacket's body is this shell, a piece of its own that
/// stands clear of the top ([clearShell]), is drawn just after the body
/// (`depthBias`) and has no front panel. It is two-sided: through the
/// opening its inside shows behind the neck.
///
/// The shell's picture ([Tex.outer]) is one half of the jacket, mirrored
/// onto the other.

/// Columns of [Tex.outer] (0..1): the front edge of the shell, and from
/// there to 1 the facing that turns in toward the body.
const shellEdgeU = 3.5 / 4;

/// Adds the shell of the jacket [s] wears open (nothing if it wears none).
void buildOuterShell(FacetBuilder b, FacetSpec s) {
  if (s.outer.length < 2) return;
  final top = s.outer.last.y, bottom = s.outer.first.y;
  // Per ring and side: the middle of the back, the four corners round to
  // the front edge, and the facing's inner edge.
  final rings = <List<List<int>>>[];
  final vs = <double>[];
  for (final r in s.outer) {
    final w = torsoWeight(s, r.y);
    final pts = ringPoints(
      Vector3(0, r.y, r.z),
      Tex.torsoSides,
      r.w,
      r.front,
      r.back,
      square: r.square,
    );
    final backMid = (pts[0] + pts[7]) / 2.0;
    final sides = <List<int>>[];
    for (final side in [1.0, -1.0]) {
      final edge = pts[3];
      // The facing turns in toward the chest.
      final inner = Vector3(edge.x * 0.82, edge.y, edge.z - r.front * 0.2);
      sides.add([
        for (final p in [backMid, pts[0], pts[1], pts[2], edge, inner])
          b.vert(Vector3(p.x * side, p.y, p.z), w),
      ]);
    }
    rings.add(sides);
    vs.add((top - r.y) / (top - bottom));
  }
  const us = [0.0, 0.5 / 4, 1.5 / 4, 2.5 / 4, shellEdgeU, 1.0];
  for (var j = 0; j + 1 < rings.length; j++) {
    final y = (s.outer[j].y + s.outer[j + 1].y) / 2;
    final inside = Vector3(0, y, 0);
    for (var side = 0; side < 2; side++) {
      final lo = rings[j][side], up = rings[j + 1][side];
      for (var k = 0; k < 5; k++) {
        final q = [lo[k], lo[k + 1], up[k + 1], up[k]];
        final tx = [
          Tex.outer.at(us[k], vs[j]),
          Tex.outer.at(us[k + 1], vs[j]),
          Tex.outer.at(us[k + 1], vs[j + 1]),
          Tex.outer.at(us[k], vs[j + 1]),
        ];
        // (The facing looks forward and inward; the rest outward.)
        b.polyFacing(q, tx, k == 4 ? inside + Vector3(0, 0, -1) : inside);
      }
    }
  }
}

/// [shell] (a jacket's rings, hem to collar) let out wherever it would
/// come within [gap] of [inner] (the torso under it, bottom to top).
List<TorsoRing> clearShell(
  List<TorsoRing> shell,
  List<TorsoRing> inner,
  double gap,
) {
  ({double w, double front, double back})? at(double y) {
    // The widest the torso is at this height (hems double back).
    ({double w, double front, double back})? best;
    for (var i = 0; i + 1 < inner.length; i++) {
      final a = inner[i], c = inner[i + 1];
      final lo = a.y < c.y ? a : c, hi = a.y < c.y ? c : a;
      if (y < lo.y - 1e-9 || y > hi.y + 1e-9) continue;
      final t = hi.y - lo.y < 1e-9 ? 0.0 : (y - lo.y) / (hi.y - lo.y);
      final o = (
        w: lo.w + (hi.w - lo.w) * t,
        front: lo.front + (hi.front - lo.front) * t,
        back: lo.back + (hi.back - lo.back) * t,
      );
      if (best == null || o.w > best.w) best = o;
    }
    return best;
  }

  double most(double a, double b) => a > b ? a : b;
  return [
    for (final r in shell)
      () {
        final o = at(r.y);
        if (o == null) return r;
        return TorsoRing(
          r.y,
          most(r.w, o.w + gap),
          most(r.front, o.front + gap),
          most(r.back, o.back + gap),
          square: r.square,
          z: r.z,
          v: r.v,
        );
      }(),
  ];
}
