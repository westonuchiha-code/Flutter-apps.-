import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'mesh.dart';
import 'parts.dart';
import 'spec.dart';

/// The layer system: a jacket worn open over a top.
///
/// There is no depth buffer, so layers are solved in the geometry. The
/// top underneath keeps only what shows (its front, and what hangs out
/// below the jacket: see [buildTorso]); the arms are the jacket's sleeves
/// alone; and the jacket's body is this shell, a piece of its own with no
/// front panel. It is two-sided: through the opening its inside shows
/// behind the neck.
///
/// Three things keep the top from showing through the shell:
///  * the shell stands clear of the top all round ([clearShell]);
///  * under the shell the top has its rings at the shell's own heights
///    ([underShell]), so both bend the same way at every level (a ring of
///    one between two of the other would cut across it in a deep bend);
///  * what is left of the top under the shell is a piece of its own
///    ('under') that is drawn before the body and the shell (`depthBias`),
///    so sorting never puts it on top of the jacket or its sleeves.
///
/// The shell's picture ([Tex.outer]) is one half of the jacket, mirrored
/// onto the other.

/// Columns of [Tex.outer] (0..1): the front edge of the shell, and from
/// there to 1 the facing that turns in toward the body.
const shellEdgeU = 3.5 / 4;

/// Adds what the top or jacket of [s] builds besides its rings (a hood):
/// into [outer] when it is worn open, into [body] when it is the top.
void buildTopExtras(FacetBuilder body, FacetBuilder outer, FacetSpec s) {
  final part = FacetParts.outerOf(s) ?? FacetParts.topOf(s);
  part?.buildExtra?.call(s.outer.isEmpty ? body : outer, s);
}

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
      // The facing turns in and lies down on the top underneath (almost:
      // it stays just clear of it), closing the gap at the front edge.
      final under = _outlineAt(s.torso, r.y);
      final Vector3 inner;
      if (under == null) {
        inner = Vector3(edge.x * 0.82, edge.y, edge.z - r.front * 0.2);
      } else {
        final on = ringPoints(
          Vector3(0, r.y, under.z),
          Tex.torsoSides,
          under.w,
          under.front,
          under.back,
          square: under.square,
        )[3];
        inner = Vector3(
          (edge.x + (on.x - edge.x) * 0.7) * 0.9,
          edge.y,
          edge.z + (on.z - edge.z) * 0.7 + (edge.x - on.x).abs() * 0.3,
        );
      }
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

/// [inner] (a torso, bottom to top) with its rings under [shell] moved to
/// the shell's heights: what is below the shell's hem stays as it is, then
/// a ring at each of the shell's levels (on the torso's own outline), then
/// the torso's top.
List<TorsoRing> underShell(List<TorsoRing> inner, List<TorsoRing> shell) {
  if (shell.isEmpty) return inner;
  final hem = shell.first.y, top = inner.last;
  TorsoRing at(double y) => _outlineAt(inner, y) ?? top;

  // (Rings closer together than this would read as a hem.)
  const apart = 0.016;
  final out = [
    for (final r in inner)
      if (r.y < hem - apart) r,
  ];
  for (final r in shell) {
    if (r.y > top.y - apart) break;
    if (out.isNotEmpty && r.y - out.last.y < apart) continue;
    out.add(at(r.y));
  }
  return out..add(top);
}

/// The outline of [torso] at height [y] (the widest, where a hem doubles
/// back), or null above and below it.
TorsoRing? torsoOutlineAt(List<TorsoRing> torso, double y) =>
    _outlineAt(torso, y);

TorsoRing? _outlineAt(List<TorsoRing> torso, double y) {
  TorsoRing? best;
  for (var i = 0; i + 1 < torso.length; i++) {
    final lo = torso[i], hi = torso[i + 1];
    if (hi.y - lo.y < 1e-9 || y < lo.y - 1e-9 || y > hi.y + 1e-9) continue;
    final t = (y - lo.y) / (hi.y - lo.y);
    double l(double a, double c) => a + (c - a) * t;
    final r = TorsoRing(
      y,
      l(lo.w, hi.w),
      l(lo.front, hi.front),
      l(lo.back, hi.back),
      square: l(lo.square, hi.square),
      z: l(lo.z, hi.z),
    );
    if (best == null || r.w > best.w) best = r;
  }
  return best;
}
