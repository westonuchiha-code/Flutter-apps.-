import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'character.dart';
import 'mesh.dart' show TexRect;

/// Measures how much a character's trouser legs and shoes cut through
/// each other as it is posed: with sorted triangles and no depth buffer,
/// every such cut shows as shards of one poking through the other.
///
/// The length in metres of the lines along which the shoes' triangles
/// pass through the cloth of the legs (both feet), with the skins as
/// they stand ([updateSkins] is run first).
double hemShoeCrossing(FacetCharacter c) {
  updateSkins(c.root);
  final legs = <_Tri>[], shoes = <_Tri>[];
  bool within(TexRect r, double u, double v) =>
      u >= r.x && u <= r.x + r.w && v >= r.y && v <= r.y + r.h;
  for (final node in c.root.children) {
    if (node.name != 'skin:body' && node.name != 'skin:hem') continue;
    final mesh = node.mesh!;
    final p = mesh.positions, uv = mesh.uvs, idx = mesh.indices;
    final bind = c.model.parts[node.name.substring(5)]!.mesh.positions;
    for (var t = 0; t + 2 < idx.length; t += 3) {
      var u = 0.0, v = 0.0;
      final q = <Vector3>[];
      for (var k = 0; k < 3; k++) {
        final i = idx[t + k];
        u += uv[i * 2] * Tex.page / 3;
        v += uv[i * 2 + 1] * Tex.page / 3;
        q.add(Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]));
      }
      if (within(Tex.shoe, u, v)) {
        shoes.add(_Tri(q));
      } else if (within(Tex.leg, u, v)) {
        // (Not the underside of a hem or the end of a leg: they face
        // down as the figure stands, into the shoe, and are not seen.)
        Vector3 at(int k) {
          final i = idx[t + k] * 3;
          return Vector3(bind[i], bind[i + 1], bind[i + 2]);
        }

        final n = (at(1) - at(0)).cross(at(2) - at(0));
        if (n.y < -0.5 * n.length) continue;
        legs.add(_Tri(q));
      }
    }
  }
  var total = 0.0;
  for (final a in shoes) {
    for (final b in legs) {
      if (!a.near(b)) continue;
      total += _cut(a, b);
    }
  }
  return total;
}

class _Tri {
  _Tri(this.p) {
    for (final q in p) {
      lo = Vector3(
        math.min(lo.x, q.x),
        math.min(lo.y, q.y),
        math.min(lo.z, q.z),
      );
      hi = Vector3(
        math.max(hi.x, q.x),
        math.max(hi.y, q.y),
        math.max(hi.z, q.z),
      );
    }
    n = (p[1] - p[0]).cross(p[2] - p[0]);
  }
  final List<Vector3> p;
  Vector3 lo = Vector3(1e9, 1e9, 1e9), hi = Vector3(-1e9, -1e9, -1e9);
  late final Vector3 n;

  bool near(_Tri o) =>
      lo.x <= o.hi.x &&
      hi.x >= o.lo.x &&
      lo.y <= o.hi.y &&
      hi.y >= o.lo.y &&
      lo.z <= o.hi.z &&
      hi.z >= o.lo.z;

  /// Where the segment [a]..[b] goes through this triangle, if it does.
  Vector3? hit(Vector3 a, Vector3 b) {
    final da = (a - p[0]).dot(n), db = (b - p[0]).dot(n);
    if ((da > 0) == (db > 0) || (da - db).abs() < 1e-15) return null;
    final x = a + (b - a) * (da / (da - db));
    for (var k = 0; k < 3; k++) {
      final e = p[(k + 1) % 3] - p[k];
      if (e.cross(x - p[k]).dot(n) < 0) return null;
    }
    return x;
  }
}

/// The length of the line two triangles cut each other along (0 if they
/// do not meet).
double _cut(_Tri a, _Tri b) {
  final pts = <Vector3>[];
  for (var k = 0; k < 3; k++) {
    final x = b.hit(a.p[k], a.p[(k + 1) % 3]);
    if (x != null) pts.add(x);
    final y = a.hit(b.p[k], b.p[(k + 1) % 3]);
    if (y != null) pts.add(y);
  }
  var best = 0.0;
  for (var i = 0; i < pts.length; i++) {
    for (var j = i + 1; j < pts.length; j++) {
      best = math.max(best, (pts[i] - pts[j]).length);
    }
  }
  return best;
}

/// The middle of the shoes of [c] as it is posed (to aim a camera at);
/// of its left shoe alone ([side] 1) or its right (-1).
Vector3 shoesCentre(FacetCharacter c, {double side = 0}) {
  updateSkins(c.root);
  final bind = c.model.parts['body']!.mesh.positions;
  final mesh = c.root.children.firstWhere((n) => n.name == 'skin:body').mesh!;
  final p = mesh.positions, uv = mesh.uvs;
  final sum = Vector3.zero();
  var n = 0;
  for (var i = 0; i * 3 < p.length; i++) {
    final u = uv[i * 2] * Tex.page, v = uv[i * 2 + 1] * Tex.page;
    const r = Tex.shoe;
    if (u < r.x || u > r.x + r.w || v < r.y || v > r.y + r.h) continue;
    if (bind[i * 3] * side < 0) continue;
    sum.x += p[i * 3];
    sum.y += p[i * 3 + 1];
    sum.z += p[i * 3 + 2];
    n++;
  }
  return n == 0 ? sum : sum * (1 / n);
}
