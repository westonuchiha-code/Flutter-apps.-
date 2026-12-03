/// Flat-shaded pieces for rides: every face its own facet, with the
/// characters' baked light in its vertex colours.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart' show TexRect, facetShade;
import 'package:engine3d/engine3d.dart';

/// Builds a mesh face by face. Texture coordinates are in texels of a
/// [page] texels square.
class Facets {
  Facets(this.page);
  final double page;
  final _p = <double>[], _n = <double>[], _uv = <double>[];
  final _c = <int>[], _i = <int>[];

  int get triangleCount => _i.length ~/ 3;

  /// A flat face through [p] (any winding) with texels [uv], facing away
  /// from [inside]. Nothing is added for a face with no area.
  void face(
    List<Vector3> p,
    List<(double, double)> uv, {
    required Vector3 inside,
  }) {
    // Newell's normal: steady for a slightly bent quad.
    final n = Vector3.zero(), mid = Vector3.zero();
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      n.x += (a.y - b.y) * (a.z + b.z);
      n.y += (a.z - b.z) * (a.x + b.x);
      n.z += (a.x - b.x) * (a.y + b.y);
      mid.add(a);
    }
    if (n.length < 1e-9) return;
    n.normalize();
    mid.scale(1 / p.length);
    var order = [for (var i = 0; i < p.length; i++) i];
    if (n.dot(mid - inside) < 0) {
      n.negate();
      order = order.reversed.toList();
    }
    final first = _p.length ~/ 3;
    final shade = (facetShade(n).clamp(0.0, 1.0) * 255).round();
    for (final i in order) {
      _p.addAll([p[i].x, p[i].y, p[i].z]);
      _n.addAll([n.x, n.y, n.z]);
      _uv.addAll([uv[i].$1 / page, uv[i].$2 / page]);
      _c.add(0xFF000000 | (shade << 16) | (shade << 8) | shade);
    }
    for (var k = 1; k + 1 < p.length; k++) {
      _i.addAll([first, first + k, first + k + 1]);
    }
  }

  /// A quad whose texels are the whole of [r] (its first two points
  /// along the top).
  void quad(List<Vector3> p, TexRect r, {required Vector3 inside}) =>
      face(p, corners(r), inside: inside);

  /// A quad on a shine ramp [r] (shadow at its left, glint at its
  /// right): where on the ramp depends on how it faces the light.
  void shiny(List<Vector3> p, TexRect r, {required Vector3 inside}) {
    final n = (p[1] - p[0]).cross(p[2] - p[0]);
    if (n.length < 1e-12) return;
    n.normalize();
    final t = 0.25 + 0.62 * math.pow(n.dot(_light).abs(), 0.8);
    final u0 = (t - 0.2).clamp(0.0, 1.0), u1 = (t + 0.2).clamp(0.0, 1.0);
    face(p, [
      r.at(u0, 0),
      r.at(u1, 0),
      r.at(u1, 1),
      r.at(u0, 1),
    ], inside: inside);
  }

  /// A box from [min] to [max] on a shine ramp, without its top if
  /// [open].
  void box(Vector3 min, Vector3 max, TexRect r, {bool open = false}) {
    final c = (min + max) / 2;
    Vector3 v(int x, int y, int z) => Vector3(
      x == 0 ? min.x : max.x,
      y == 0 ? min.y : max.y,
      z == 0 ? min.z : max.z,
    );
    shiny([v(0, 1, 1), v(1, 1, 1), v(1, 0, 1), v(0, 0, 1)], r, inside: c);
    shiny([v(1, 1, 0), v(0, 1, 0), v(0, 0, 0), v(1, 0, 0)], r, inside: c);
    shiny([v(1, 1, 1), v(1, 1, 0), v(1, 0, 0), v(1, 0, 1)], r, inside: c);
    shiny([v(0, 1, 0), v(0, 1, 1), v(0, 0, 1), v(0, 0, 0)], r, inside: c);
    shiny([v(0, 0, 1), v(1, 0, 1), v(1, 0, 0), v(0, 0, 0)], r, inside: c);
    if (!open) {
      shiny([v(0, 1, 0), v(1, 1, 0), v(1, 1, 1), v(0, 1, 1)], r, inside: c);
    }
  }

  Mesh build() => Mesh(
    positions: Float32List.fromList(_p),
    normals: Float32List.fromList(_n),
    uvs: Float32List.fromList(_uv),
    indices: Uint32List.fromList(_i),
    colors: Uint32List.fromList(_c),
  );

  static List<(double, double)> corners(TexRect r) => [
    r.at(0, 0),
    r.at(1, 0),
    r.at(1, 1),
    r.at(0, 1),
  ];
}

final _light = Vector3(-0.28, 0.7, 0.66).normalized();

/// Bakes the light into [mesh]'s colours again, for a piece turned by
/// [turn] since it was built (a rolling wheel keeps its light side up).
void rebake(Mesh mesh, Quaternion turn) {
  final colors = mesh.colors;
  if (colors == null) return;
  final n = mesh.normals;
  for (var v = 0; v < colors.length; v++) {
    final w = turn.rotated(Vector3(n[v * 3], n[v * 3 + 1], n[v * 3 + 2]));
    final s = (facetShade(w).clamp(0.0, 1.0) * 255).round();
    colors[v] = 0xFF000000 | (s << 16) | (s << 8) | s;
  }
}
