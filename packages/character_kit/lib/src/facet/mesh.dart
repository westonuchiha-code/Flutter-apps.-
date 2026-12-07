import 'dart:math' as math;
import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';

/// Joint names, the same as Puppet Stage's people (every move plays).
const facetJoints = [
  'hips', 'spine', 'chest', 'neck', 'head', //
  'upperArmL', 'lowerArmL', 'handL', 'upperArmR', 'lowerArmR', 'handR',
  'upperLegL', 'lowerLegL', 'footL', 'upperLegR', 'lowerLegR', 'footR',
];

/// Joint numbers (indices into [facetJoints]).
abstract final class FJ {
  static const hips = 0, spine = 1, chest = 2, neck = 3, head = 4;
  static const upperArmL = 5, lowerArmL = 6, handL = 7;
  static const upperLegL = 11, lowerLegL = 12, footL = 13;

  /// The right-side joint of a left-side one (and back).
  static int mirror(int j) => switch (j) {
    >= 5 && <= 7 => j + 3,
    >= 8 && <= 10 => j - 3,
    >= 11 && <= 13 => j + 3,
    >= 14 => j - 3,
    _ => j,
  };
}

/// Which joints a vertex follows: [a], and [b] by [t] (0..1).
class Wt {
  const Wt(this.a, [this.b = 0, this.t = 0]);
  final int a, b;
  final double t;

  Wt get mirrored => Wt(FJ.mirror(a), FJ.mirror(b), t);
}

/// A rectangle of a texture page in texels of the PS1 page (the clean page
/// is the same layout, finer).
class TexRect {
  const TexRect(this.x, this.y, this.w, this.h);
  final double x, y, w, h;

  /// Texel at ([u], [v]) of the rectangle (0..1 across and down).
  /// (kept a little inside, so filtering never reaches the neighbours).
  (double, double) at(double u, double v) =>
      (x + 0.3 + u * (w - 0.6), y + 0.3 + v * (h - 0.6));
}

/// The light painted into the facets themselves (vertex colours, as PS1
/// models were pre-lit): from the front, above and a little to the
/// figure's right, never darker than [facetShadeFloor].
double facetShade(Vector3 n) {
  final d = n.dot(_bakeLight);
  return d >= 0 ? 0.8 + 0.2 * d : math.max(facetShadeFloor, 0.8 + 0.22 * d);
}

const facetShadeFloor = 0.72;
final _bakeLight = Vector3(-0.28, 0.7, 0.66).normalized();

/// One finished piece: flat-shaded triangles with skin weights. The mesh's
/// colours hold the baked light ([facetShade]) for drawing it unlit.
class FacetMesh {
  FacetMesh(this.mesh, this.joints, this.weights);
  final Mesh mesh;

  /// 4 joint numbers and 4 weights per vertex.
  final Uint16List joints;
  final Float32List weights;
}

class _Poly {
  _Poly(this.idx, this.uv, this.normals);
  final List<int> idx;
  final List<double> uv;
  final List<Vector3>? normals;
}

/// Builds a faceted mesh from flat polygons: every polygon keeps its own
/// normal (hard planes), corners carry their own texture coordinates.
class FacetBuilder {
  FacetBuilder(this.pageSize);

  /// Where a part puts its see-through pieces (glasses' lenses) while it
  /// is built, when they are to be see-through (`FacetSpec.clear`): a
  /// builder of their own, drawn with a clear surface. Null: into this
  /// one.
  FacetBuilder? clearInto;

  /// Size of the texture page the texel coordinates are in.
  final double pageSize;
  final _pos = <Vector3>[];
  final _wt = <Wt>[];
  final _shade = <double>[];
  final _polys = <_Poly>[];

  int get triangleCount => _polys.fold(0, (n, p) => n + p.idx.length - 2);

  /// A corner point following [w], its baked brightness [shade] (1: none).
  int vert(Vector3 p, Wt w, {double shade = 1}) {
    _pos.add(p.clone());
    _wt.add(w);
    _shade.add(shade);
    return _pos.length - 1;
  }

  Vector3 pos(int i) => _pos[i];

  /// How many corner points there are so far.
  int get vertCount => _pos.length;

  /// Makes corner point [i] follow [w].
  void setWeight(int i, Wt w) => _wt[i] = w;

  /// Adds everything in [o] (built for the same page).
  void addAll(FacetBuilder o) {
    final at = _pos.length;
    _pos.addAll(o._pos);
    _wt.addAll(o._wt);
    _shade.addAll(o._shade);
    for (final p in o._polys) {
      _polys.add(_Poly([for (final i in p.idx) i + at], p.uv, p.normals));
    }
  }

  /// Makes every corner point so far follow [w].
  void follow(Wt w) {
    for (var i = 0; i < _wt.length; i++) {
      _wt[i] = w;
    }
  }

  /// Moves every corner point so far to where [f] puts it (hair pressed
  /// down under a hat).
  void reshape(Vector3 Function(Vector3 p) f) {
    for (var i = 0; i < _pos.length; i++) {
      _pos[i] = f(_pos[i]).clone();
    }
  }

  /// A flat polygon (3 or more corners, counter-clockwise from outside)
  /// with a texel per corner. [normals] replace the flat normal (faces
  /// that must not show a lighting crease).
  void poly(List<int> idx, List<(double, double)> texels, {List<Vector3>? n}) {
    assert(idx.length == texels.length && idx.length >= 3);
    _polys.add(
      _Poly(List.of(idx), [
        for (final t in texels) ...[t.$1 / pageSize, t.$2 / pageSize],
      ], n),
    );
  }

  /// Like [poly], turned to face away from [inside] (so callers need not
  /// think about winding).
  void polyFacing(
    List<int> idx,
    List<(double, double)> texels,
    Vector3 inside, {
    List<Vector3>? n,
  }) {
    final c = Vector3.zero();
    for (final i in idx) {
      c.add(_pos[i]);
    }
    c.scale(1 / idx.length);
    if (_normal(idx).dot(c - inside) < 0) {
      poly(
        idx.reversed.toList(),
        texels.reversed.toList(),
        n: n?.reversed.toList(),
      );
    } else {
      poly(idx, texels, n: n);
    }
  }

  Vector3 _normal(List<int> idx) {
    // Newell's method: right for bent quads too.
    final n = Vector3.zero();
    for (var i = 0; i < idx.length; i++) {
      final a = _pos[idx[i]], b = _pos[idx[(i + 1) % idx.length]];
      n.x += (a.y - b.y) * (a.z + b.z);
      n.y += (a.z - b.z) * (a.x + b.x);
      n.z += (a.x - b.x) * (a.y + b.y);
    }
    final l = n.length;
    return l < 1e-12 ? Vector3(0, 1, 0) : n / l;
  }

  /// A tube through [rings] (each the same number of points, going round
  /// the same way), textured from [rect]: u round the tube, v per ring
  /// from [vs]. [uShift] turns the texture round the tube (0..1).
  void tube(
    List<List<int>> rings,
    TexRect rect,
    List<double> vs, {
    double uShift = 0,
    bool capStart = false,
    bool capEnd = false,
    bool Function(int band, int side)? skip,
  }) {
    final n = rings.first.length;
    Vector3 centre(List<int> r) {
      final c = Vector3.zero();
      for (final i in r) {
        c.add(_pos[i]);
      }
      return c / r.length.toDouble();
    }

    for (var j = 0; j + 1 < rings.length; j++) {
      final lo = rings[j], up = rings[j + 1];
      final inside = (centre(lo) + centre(up)) / 2.0;
      for (var k = 0; k < n; k++) {
        // ([skip] leaves out sides nobody will see.)
        if (skip != null && skip(j, k)) continue;
        final k1 = (k + 1) % n;
        final u0 = uShift + k / n, u1 = uShift + (k + 1) / n;
        final idx = [lo[k1], lo[k], up[k], up[k1]];
        final tx = [
          rect.at(u1, vs[j]),
          rect.at(u0, vs[j]),
          rect.at(u0, vs[j + 1]),
          rect.at(u1, vs[j + 1]),
        ];
        // Collapsed edges (a ring pinched to a point) make triangles.
        final keep = <int>[];
        for (var q = 0; q < 4; q++) {
          final p = _pos[idx[q]], prev = _pos[idx[(q + 3) % 4]];
          if ((p - prev).length2 > 1e-10) keep.add(q);
        }
        if (keep.length < 3) continue;
        polyFacing(
          [for (final q in keep) idx[q]],
          [for (final q in keep) tx[q]],
          inside,
        );
      }
    }
    if (capStart) cap(rings.first, rect, vs.first, centre(rings.last));
    if (capEnd) cap(rings.last, rect, vs.last, centre(rings.first));
  }

  /// Closes [ring] with one flat polygon, coloured by the texture row [v]
  /// of [rect] (its middle texel), facing away from [inside].
  void cap(List<int> ring, TexRect rect, double v, Vector3 inside) {
    final n = ring.length;
    polyFacing(ring, [
      for (var k = 0; k < n; k++)
        rect.at(0.5 + 0.02 * math.cos(k * 2 * math.pi / n), v),
    ], inside);
  }

  /// The finished mesh: three corners of its own per triangle.
  FacetMesh build() {
    var corners = 0, tris = 0;
    for (final p in _polys) {
      corners += p.idx.length;
      tris += p.idx.length - 2;
    }
    final positions = Float32List(corners * 3),
        normals = Float32List(corners * 3),
        uvs = Float32List(corners * 2);
    final colors = Uint32List(corners);
    final joints = Uint16List(corners * 4);
    final weights = Float32List(corners * 4);
    final indices = Uint32List(tris * 3);
    var v = 0, t = 0;
    for (final p in _polys) {
      final n = _normal(p.idx);
      final base = v;
      for (var k = 0; k < p.idx.length; k++) {
        final i = p.idx[k];
        final q = _pos[i];
        final nn = p.normals?[k] ?? n;
        positions
          ..[v * 3] = q.x
          ..[v * 3 + 1] = q.y
          ..[v * 3 + 2] = q.z;
        normals
          ..[v * 3] = nn.x
          ..[v * 3 + 1] = nn.y
          ..[v * 3 + 2] = nn.z;
        uvs
          ..[v * 2] = p.uv[k * 2]
          ..[v * 2 + 1] = p.uv[k * 2 + 1];
        final s = ((_shade[i] * facetShade(nn)).clamp(0.0, 1.0) * 255).round();
        colors[v] = 0xFF000000 | (s << 16) | (s << 8) | s;
        final w = _wt[i];
        joints
          ..[v * 4] = w.a
          ..[v * 4 + 1] = w.b;
        weights
          ..[v * 4] = 1 - w.t
          ..[v * 4 + 1] = w.t;
        v++;
      }
      for (var k = 1; k + 1 < p.idx.length; k++) {
        indices
          ..[t * 3] = base
          ..[t * 3 + 1] = base + k
          ..[t * 3 + 2] = base + k + 1;
        t++;
      }
    }
    return FacetMesh(
      Mesh(
        positions: positions,
        normals: normals,
        uvs: uvs,
        indices: indices,
        colors: colors,
      ),
      joints,
      weights,
    );
  }
}

/// Points of an [n]-sided ring round [c] (level), starting at the back and
/// going round by the figure's left (+X) to the front (+Z). [turn] turns it
/// by part of a step (0.5: the front and back are flat planes). [square]
/// (0..1)
/// pushes the corners out toward a box.
List<Vector3> ringPoints(
  Vector3 c,
  int n,
  double rx,
  double rzFront,
  double rzBack, {
  double turn = 0.5,
  double square = 0,
}) {
  final out = <Vector3>[];
  for (var k = 0; k < n; k++) {
    final a = 2 * math.pi * (k + turn) / n;
    var sx = math.sin(a), sz = -math.cos(a);
    if (square > 0) {
      // Superellipse: exponent below 1 squares the ring.
      final e = 1 - 0.7 * square;
      sx = sx.sign * math.pow(sx.abs(), e);
      sz = sz.sign * math.pow(sz.abs(), e);
    }
    out.add(
      Vector3(c.x + sx * rx, c.y, c.z + sz * (sz > 0 ? rzFront : rzBack)),
    );
  }
  return out;
}
