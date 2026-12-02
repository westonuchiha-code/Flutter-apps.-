import 'dart:math' as math;
import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';

/// Joint weights for a vertex: joint number → weight (normalised when
/// built; the four largest are kept).
typedef Weights = Map<int, double>;

/// A texture rectangle (0..1 across the texture).
class UvRect {
  const UvRect(this.u0, this.v0, this.u1, this.v1);
  final double u0, v0, u1, v1;
  double get w => u1 - u0;
  double get h => v1 - v0;

  /// A point inside: [x], [y] in 0..1.
  (double, double) at(double x, double y) => (u0 + w * x, v0 + h * y);

  /// The same rectangle shrunk by [px] texels of a [size]-texel texture
  /// (keeps filtered samples from bleeding in from the neighbours).
  UvRect inset(double px, int size) {
    final d = px / size;
    return UvRect(u0 + d, v0 + d, u1 - d, v1 - d);
  }
}

/// Which texture a triangle uses.
enum Slot {
  /// The body texture page.
  atlas,

  /// The head texture (face, changes with the expression).
  head,

  /// The body page, both sides drawn (long hair, capes).
  atlasTwoSided,

  /// The body page, unlit (glowing visors, lights).
  glow,

  /// The head texture, unlit (a robot's face screen).
  headGlow,
}

/// A finished skinned mesh: geometry, weights (4 per vertex) and the
/// triangle range of each [Slot].
class SkinnedMesh {
  SkinnedMesh(this.mesh, this.joints, this.weights, this.ranges);
  final Mesh mesh;
  final Uint16List joints;
  final Float32List weights;
  final List<(int start, int count, Slot slot)> ranges;
}

/// Builds a mesh whose vertices follow joints. Vertices are shared between
/// triangles (smooth shading across them) but each triangle corner has its
/// own texture coordinates: corners with different coordinates become
/// separate vertices in the end.
class SkinBuilder {
  SkinBuilder({this.flat = false, this.detail = 2});

  /// Facets instead of smooth shading (hard-surface robots, armour).
  final bool flat;

  /// The era's detail level (0 PS1 .. 2 PS2): helpers use fewer
  /// triangles below 2.
  final int detail;

  final _p = <double>[];
  final _w = <Weights>[];
  final _shade = <double>[];
  final _corner = <int>[];
  final _uv = <double>[];
  final _slot = <Slot>[];

  int get vertexCount => _p.length ~/ 3;
  int get triangleCount => _slot.length;

  Vector3 position(int i) => Vector3(_p[i * 3], _p[i * 3 + 1], _p[i * 3 + 2]);

  /// Moves vertex [i] to [p] (sculpting a loft after it is built).
  void move(int i, Vector3 p) {
    _p[i * 3] = p.x;
    _p[i * 3 + 1] = p.y;
    _p[i * 3 + 2] = p.z;
  }

  /// Darkens vertex [i] to [shade] (baked occlusion).
  void setShade(int i, double shade) => _shade[i] = shade;

  /// A vertex at [p] following [w]; [shade] darkens it (baked occlusion).
  int vertex(Vector3 p, Weights w, {double shade = 1}) {
    _p.addAll([p.x, p.y, p.z]);
    _w.add(w);
    _shade.add(shade);
    return vertexCount - 1;
  }

  /// A triangle; it is turned so its front faces away from [inside] when
  /// given (lofts know their inside better than their winding).
  void triangle(
    int a,
    int b,
    int c,
    (double, double) ua,
    (double, double) ub,
    (double, double) uc, {
    Slot slot = Slot.atlas,
    Vector3? inside,
  }) {
    if (a == b || b == c || a == c) return;
    var flip = false;
    if (inside != null) {
      final pa = position(a), pb = position(b), pc = position(c);
      final n = (pb - pa).cross(pc - pa);
      final centre = (pa + pb + pc) / 3;
      flip = n.dot(centre - inside) < 0;
    }
    if (flip) {
      _corner.addAll([a, c, b]);
      _uv.addAll([ua.$1, ua.$2, uc.$1, uc.$2, ub.$1, ub.$2]);
    } else {
      _corner.addAll([a, b, c]);
      _uv.addAll([ua.$1, ua.$2, ub.$1, ub.$2, uc.$1, uc.$2]);
    }
    _slot.add(slot);
  }

  /// Gives triangles [from]..[to] new texture coordinates and slots, from
  /// their corners' positions and their outward normal.
  void retexture(
    int from,
    int to,
    (List<(double, double)>, Slot) Function(
      List<Vector3> corners,
      Vector3 normal,
    )
    f,
  ) {
    for (var t = from; t < to; t++) {
      final cs = [for (var k = 0; k < 3; k++) position(_corner[t * 3 + k])];
      final n = (cs[1] - cs[0]).cross(cs[2] - cs[0])..normalize();
      final (uv, slot) = f(cs, n);
      for (var k = 0; k < 3; k++) {
        _uv[(t * 3 + k) * 2] = uv[k].$1;
        _uv[(t * 3 + k) * 2 + 1] = uv[k].$2;
      }
      _slot[t] = slot;
    }
  }

  /// Adds everything [other] holds (its vertices keep their weights).
  void addAll(SkinBuilder other) {
    final base = vertexCount;
    _p.addAll(other._p);
    _w.addAll(other._w);
    _shade.addAll(other._shade);
    for (final c in other._corner) {
      _corner.add(c + base);
    }
    _uv.addAll(other._uv);
    _slot.addAll(other._slot);
  }

  /// Bakes everything into a mesh: smooth normals per shared vertex (or
  /// per facet), vertices split where texture coordinates differ, and
  /// triangles grouped by slot.
  SkinnedMesh build() {
    final n = vertexCount;
    final nrm = Float64List(n * 3);
    final tris = _slot.length;
    final faceN = Float64List(tris * 3);
    for (var t = 0; t < tris; t++) {
      final a = _corner[t * 3], b = _corner[t * 3 + 1], c = _corner[t * 3 + 2];
      final pa = position(a), pb = position(b), pc = position(c);
      final fn = (pb - pa).cross(pc - pa); // length = 2 × area
      faceN[t * 3] = fn.x;
      faceN[t * 3 + 1] = fn.y;
      faceN[t * 3 + 2] = fn.z;
      for (final v in [a, b, c]) {
        nrm[v * 3] += fn.x;
        nrm[v * 3 + 1] += fn.y;
        nrm[v * 3 + 2] += fn.z;
      }
    }
    final order = List.generate(tris, (i) => i)
      ..sort((x, y) {
        final s = _slot[x].index.compareTo(_slot[y].index);
        return s != 0 ? s : x.compareTo(y);
      });
    final pos = <double>[], nor = <double>[], uvs = <double>[];
    final cols = <int>[];
    final jn = <int>[], wt = <double>[];
    final idx = <int>[];
    final seen = <int, List<(double, double, int)>>{};
    for (final t in order) {
      for (var k = 0; k < 3; k++) {
        final v = _corner[t * 3 + k];
        final u = _uv[(t * 3 + k) * 2], vv = _uv[(t * 3 + k) * 2 + 1];
        int? found;
        if (!flat) {
          for (final e in seen[v] ?? const <(double, double, int)>[]) {
            if ((e.$1 - u).abs() < 1e-6 && (e.$2 - vv).abs() < 1e-6) {
              found = e.$3;
              break;
            }
          }
        }
        if (found != null) {
          idx.add(found);
          continue;
        }
        final out = pos.length ~/ 3;
        pos.addAll([_p[v * 3], _p[v * 3 + 1], _p[v * 3 + 2]]);
        var nx = flat ? faceN[t * 3] : nrm[v * 3],
            ny = flat ? faceN[t * 3 + 1] : nrm[v * 3 + 1],
            nz = flat ? faceN[t * 3 + 2] : nrm[v * 3 + 2];
        final l = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (l > 1e-12) {
          nx /= l;
          ny /= l;
          nz /= l;
        } else {
          nx = 0;
          ny = 1;
          nz = 0;
        }
        nor.addAll([nx, ny, nz]);
        uvs.addAll([u, vv]);
        final g = (_shade[v].clamp(0.0, 1.0) * 255).round();
        cols.add(0xFF000000 | (g << 16) | (g << 8) | g);
        final top = _w[v].entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final keep = top.take(4).toList();
        final sum = keep.fold<double>(0, (s, e) => s + e.value);
        for (var q = 0; q < 4; q++) {
          if (q < keep.length && sum > 0) {
            jn.add(keep[q].key);
            wt.add(keep[q].value / sum);
          } else {
            jn.add(0);
            wt.add(0);
          }
        }
        if (!flat) (seen[v] ??= []).add((u, vv, out));
        idx.add(out);
      }
    }
    final ranges = <(int, int, Slot)>[];
    var start = 0;
    while (start < order.length) {
      final s = _slot[order[start]];
      var end = start;
      while (end < order.length && _slot[order[end]] == s) {
        end++;
      }
      ranges.add((start, end - start, s));
      start = end;
    }
    return SkinnedMesh(
      Mesh(
        positions: Float32List.fromList(pos),
        normals: Float32List.fromList(nor),
        uvs: Float32List.fromList(uvs),
        indices: Uint32List.fromList(idx),
        colors: Uint32List.fromList(cols),
      ),
      Uint16List.fromList(jn),
      Float32List.fromList(wt),
      ranges,
    );
  }
}

/// One ring of a loft.
class Station {
  Station(
    this.centre,
    this.rx,
    this.zf, {
    double? zb,
    this.p = 2,
    required this.w,
    this.v = 0,
    this.v2,
    this.shade = 1,
    this.minDetail = 0,
    this.weightAt,
    this.radial,
  }) : zb = zb ?? zf;

  /// Centre of the ring (bind pose, character space).
  Vector3 centre;

  /// Half width along the ring's side axis.
  double rx;

  /// Reach to the front / back along the ring's front axis.
  double zf, zb;

  /// Squareness: 2 is an ellipse, higher is boxier, lower is pointier.
  double p;

  /// Joint weights for the whole ring ([weightAt] can vary them around it).
  Weights w;

  /// Texture v (0..1 inside the loft's rectangle).
  double v;

  /// Texture v for the segment that starts at this ring, when it differs
  /// (a hem: the step takes the garment's colour, the skin below its own).
  double? v2;

  /// Baked darkening (1: none).
  double shade;

  /// Left out below this era detail level.
  int minDetail;

  /// Weights by position around the ring (side: -1 right .. 1 left).
  Weights Function(double side, double front)? weightAt;

  /// Metres added outward at angle a around the ring (0 front, π/2 the
  /// ring's +side): shapes a plain superellipse can't make.
  double Function(double a)? radial;

  Station scaled(double k) => Station(
    centre,
    rx * k,
    zf * k,
    zb: zb * k,
    p: p,
    w: w,
    v: v,
    v2: v2,
    shade: shade,
    minDetail: minDetail,
    weightAt: weightAt,
    radial: radial,
  );
}

/// The point at angle [a] (0 = front, π/2 = side) of a superellipse ring.
(double, double) ringPoint(
  double a,
  double rx,
  double zf,
  double zb,
  double p,
) {
  final s = math.sin(a), c = math.cos(a);
  final e = 2 / p;
  final x = rx * s.sign * math.pow(s.abs(), e);
  final z = (c >= 0 ? zf : zb) * c.sign * math.pow(c.abs(), e);
  return (x, z);
}

/// Lofts [stations] into a tube. Rings lie across [side] (x) and [front]
/// (z) axes. Texture u runs around (front in the middle of [rect]), v along.
/// Returns the vertex numbers of each ring.
List<List<int>> loft(
  SkinBuilder b,
  List<Station> stations, {
  required int sides,
  required UvRect rect,
  Vector3? side,
  Vector3? front,
  double phase = 0,
  bool capStart = true,
  bool capEnd = true,
  double capStartBulge = 0,
  double capEndBulge = 0,
  Slot slot = Slot.atlas,
  int detail = 2,
  bool mirrorU = false,
  (double, double) Function(Vector3 p, int ring, int k)? uvAt,
}) {
  final sx = side ?? Vector3(1, 0, 0), fz = front ?? Vector3(0, 0, 1);
  final st = [
    for (final s in stations)
      if (s.minDetail <= detail) s,
  ];
  final rings = <List<int>>[];
  for (final s in st) {
    final ring = <int>[];
    for (var k = 0; k < sides; k++) {
      final a = -math.pi + phase + 2 * math.pi * k / sides;
      var (x, z) = ringPoint(a, s.rx, s.zf, s.zb, s.p);
      final extra = s.radial?.call(a) ?? 0;
      if (extra != 0) {
        final l = math.sqrt(x * x + z * z);
        if (l > 1e-9) {
          x += x / l * extra;
          z += z / l * extra;
        }
      }
      final p = s.centre + sx * x + fz * z;
      final w =
          s.weightAt?.call(
            s.rx == 0 ? 0 : (x / s.rx).clamp(-1, 1).toDouble(),
            math.cos(a),
          ) ??
          s.w;
      ring.add(b.vertex(p, w, shade: s.shade));
    }
    rings.add(ring);
  }
  (double, double) uv(int r, int k, {bool first = false}) {
    if (uvAt != null) return uvAt(b.position(rings[r][k % sides]), r, k);
    final u = k / sides;
    return rect.at(mirrorU ? 1 - u : u, first ? st[r].v2 ?? st[r].v : st[r].v);
  }

  for (var r = 0; r + 1 < rings.length; r++) {
    final mid = (st[r].centre + st[r + 1].centre) / 2;
    for (var k = 0; k < sides; k++) {
      final a = rings[r][k], c = rings[r][(k + 1) % sides];
      final d = rings[r + 1][k], e = rings[r + 1][(k + 1) % sides];
      b.triangle(
        a,
        c,
        e,
        uv(r, k, first: true),
        uv(r, k + 1, first: true),
        uv(r + 1, k + 1),
        slot: slot,
        inside: mid,
      );
      b.triangle(
        a,
        e,
        d,
        uv(r, k, first: true),
        uv(r + 1, k + 1),
        uv(r + 1, k),
        slot: slot,
        inside: mid,
      );
    }
  }
  void cap(int r, double bulge, int dir) {
    final s = st[r];
    final along = (st[r].centre - st[r - dir].centre)..normalize();
    final pole = b.vertex(s.centre + along * bulge, s.w, shade: s.shade);
    final inside = s.centre - along * 0.01;
    for (var k = 0; k < sides; k++) {
      final (pu, pv) = uvAt != null
          ? uvAt(b.position(pole), r, -1)
          : rect.at(0.5, s.v);
      b.triangle(
        pole,
        rings[r][k],
        rings[r][(k + 1) % sides],
        (pu, pv),
        uv(r, k),
        uv(r, k + 1),
        slot: slot,
        inside: inside,
      );
    }
  }

  if (st.length >= 2) {
    if (capStart) cap(0, capStartBulge, -1);
    if (capEnd) cap(st.length - 1, capEndBulge, 1);
  }
  return rings;
}

/// A rigid low-poly box with chamfered corners ([bevel] 0..0.45 of the
/// smaller side), centred on [c], all following [w].
void bevelBox(
  SkinBuilder b,
  Vector3 c,
  double sx,
  double sy,
  double sz,
  Weights w, {
  required (double, double) uv,
  double bevel = 0.15,
  Slot slot = Slot.atlas,
  double shade = 1,
}) {
  final hx = sx / 2, hy = sy / 2, hz = sz / 2;
  final bx = math.min(hx, hz) * bevel * 2;
  final by = math.min(hy, math.min(hx, hz)) * bevel * 2;
  // PS2: an octagonal prism with chamfered ends; N64: octagonal, flat
  // ends; PS1: a plain box.
  final levels = b.detail >= 2
      ? [(-hy, by), (-hy + by, 0.0), (hy - by, 0.0), (hy, by)]
      : [(-hy, 0.0), (hy, 0.0)];
  final corners = b.detail >= 1 && bevel > 0
      ? [
          (-hx + bx, hz),
          (hx - bx, hz),
          (hx, hz - bx),
          (hx, -hz + bx),
          (hx - bx, -hz),
          (-hx + bx, -hz),
          (-hx, -hz + bx),
          (-hx, hz - bx),
        ]
      : [(-hx, hz), (hx, hz), (hx, -hz), (-hx, -hz)];
  final k = corners.length;
  final rings = <List<int>>[];
  for (final (y, inset) in levels) {
    final ring = <int>[];
    for (final (x, z) in corners) {
      final kx = hx > 0 ? (hx - inset) / hx : 1.0;
      final kz = hz > 0 ? (hz - inset) / hz : 1.0;
      ring.add(b.vertex(c + Vector3(x * kx, y, z * kz), w, shade: shade));
    }
    rings.add(ring);
  }
  for (var r = 0; r + 1 < rings.length; r++) {
    for (var q = 0; q < k; q++) {
      final a = rings[r][q], d = rings[r][(q + 1) % k];
      final e = rings[r + 1][(q + 1) % k], f = rings[r + 1][q];
      b.triangle(a, d, e, uv, uv, uv, slot: slot, inside: c);
      b.triangle(a, e, f, uv, uv, uv, slot: slot, inside: c);
    }
  }
  for (final r in [0, rings.length - 1]) {
    for (var q = 1; q + 1 < k; q++) {
      b.triangle(
        rings[r][0],
        rings[r][q],
        rings[r][q + 1],
        uv,
        uv,
        uv,
        slot: slot,
        inside: c,
      );
    }
  }
}

/// A low-poly ball (latitude rings) around [c] with radii [r].
void ball(
  SkinBuilder b,
  Vector3 c,
  Vector3 r,
  Weights w, {
  required int sides,
  int rings = 4,
  required (double, double) uv,
  UvRect? rect,
  Slot slot = Slot.atlas,
  double shade = 1,
}) {
  final st = <Station>[
    for (var i = 1; i < rings; i++)
      () {
        final t = -math.pi / 2 + math.pi * i / rings;
        return Station(
          c + Vector3(0, math.sin(t) * r.y, 0),
          math.cos(t) * r.x,
          math.cos(t) * r.z,
          w: w,
          v: i / rings,
          shade: shade,
        );
      }(),
  ];
  loft(
    b,
    st,
    sides: sides,
    rect: rect ?? UvRect(uv.$1, uv.$2, uv.$1, uv.$2),
    side: Vector3(1, 0, 0),
    front: Vector3(0, 0, 1),
    capStartBulge: r.y * (1 - math.cos(math.pi / rings)),
    capEndBulge: r.y * (1 - math.cos(math.pi / rings)),
    slot: slot,
  );
}

/// A tapered tube along a polyline ([path] points with radii), e.g. a
/// spike, a braid or a tail.
void strand(
  SkinBuilder b,
  List<(Vector3, double)> path,
  Weights w, {
  required int sides,
  required (double, double) uv,
  UvRect? rect,
  Slot slot = Slot.atlas,
  double flatten = 1,
  bool pointed = true,
  Vector3? up,
}) {
  if (path.length < 2) return;
  final st = <Station>[];
  final sideAxes = <Vector3>[], frontAxes = <Vector3>[];
  for (var i = 0; i < path.length; i++) {
    final a = path[math.max(0, i - 1)].$1,
        c = path[math.min(path.length - 1, i + 1)].$1;
    final dir = (c - a)..normalize();
    var ref = up ?? Vector3(0, 1, 0);
    if (dir.cross(ref).length2 < 1e-4) ref = Vector3(1, 0, 0);
    final sx = dir.cross(ref)..normalize();
    final fz = sx.cross(dir)..normalize();
    sideAxes.add(sx);
    frontAxes.add(fz);
    st.add(
      Station(
        path[i].$1,
        path[i].$2,
        path[i].$2 * flatten,
        w: w,
        v: i / (path.length - 1),
      ),
    );
  }
  // Loft each ring in its own frame: build rings by hand.
  final rings = <List<int>>[];
  for (var i = 0; i < st.length; i++) {
    final ring = <int>[];
    final last = pointed && i == st.length - 1;
    for (var k = 0; k < (last ? 1 : sides); k++) {
      final a = -math.pi + 2 * math.pi * k / sides;
      final p = last
          ? st[i].centre
          : st[i].centre +
                sideAxes[i] * (math.sin(a) * st[i].rx) +
                frontAxes[i] * (math.cos(a) * st[i].zf);
      ring.add(b.vertex(p, w));
    }
    rings.add(ring);
  }
  final r0 = rect;
  (double, double) uvAt(int k, int i) =>
      r0 == null ? uv : r0.at(k / sides, i / (path.length - 1));
  for (var i = 0; i + 1 < rings.length; i++) {
    final mid = (st[i].centre + st[i + 1].centre) / 2;
    final nxt = rings[i + 1];
    for (var k = 0; k < sides; k++) {
      final a = rings[i][k], c = rings[i][(k + 1) % sides];
      if (nxt.length == 1) {
        b.triangle(
          a,
          c,
          nxt[0],
          uvAt(k, i),
          uvAt(k + 1, i),
          uvAt(k, i + 1),
          slot: slot,
          inside: mid,
        );
        continue;
      }
      final d = nxt[k], e = nxt[(k + 1) % sides];
      b.triangle(
        a,
        c,
        e,
        uvAt(k, i),
        uvAt(k + 1, i),
        uvAt(k + 1, i + 1),
        slot: slot,
        inside: mid,
      );
      b.triangle(
        a,
        e,
        d,
        uvAt(k, i),
        uvAt(k + 1, i + 1),
        uvAt(k, i + 1),
        slot: slot,
        inside: mid,
      );
    }
  }
  // Close the root (it usually sits inside something, but keep it shut).
  final first = rings.first;
  for (var k = 1; k + 1 < first.length; k++) {
    b.triangle(
      first[0],
      first[k],
      first[k + 1],
      uvAt(0, 0),
      uvAt(k, 0),
      uvAt(k + 1, 0),
      slot: slot,
      inside: st[1].centre,
    );
  }
  if (!pointed && rings.last.length > 2) {
    final last = rings.last;
    for (var k = 1; k + 1 < last.length; k++) {
      b.triangle(
        last[0],
        last[k],
        last[k + 1],
        uvAt(0, path.length - 1),
        uvAt(k, path.length - 1),
        uvAt(k + 1, path.length - 1),
        slot: slot,
        inside: st[st.length - 2].centre,
      );
    }
  }
}
