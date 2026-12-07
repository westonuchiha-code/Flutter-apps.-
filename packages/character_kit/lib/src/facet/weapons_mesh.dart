part of 'weapons.dart';

// The page and the pieces every weapon is built from.

/// Paints a weapon's face: the colour at (x, y), each -1 to 1 across the
/// face it is laid on (x to the right as it is seen, y up).
typedef _Paint = int Function(double x, double y, WeaponColors c);

/// Where a point lies on the painted face (each -1 to 1).
typedef _Project = (double, double) Function(Vector3 p);

// Page slots (columns of two texels, lighter at the top): the
// colourway's, then the materials any part can be made of
// ([weaponMaterials]), then the see-through ones ([clearTints]) from
// [_clearBase].
const _main = 0, _second = 1, _metal = 2, _wrap = 3, _gem = 4, _dark = 5;
const _black = 7;

/// The fixed materials' colours, in slots 8 on.
const _materialColors = <int>[
  0xFFC9D2DC, // steel
  0xFFE8B730, // gold
  0xFFB8743A, // bronze
  0xFFEFE6CC, // bone
  0xFF2B2235, // obsidian
  0xFF8C5A30, // wood
  0xFFBDF0FF, // glass
  0xFF3DAA7A, // jade
];

/// The colour columns' width on the page; the painted face is the
/// square to their right.
const _colsW = 64, _face = 64;

/// Texels across a slot's column.
const _slotW = 2;

/// The first see-through slot: [clearTints] in order.
const _clearBase = 16;

/// The see-through material drawn in page slot [slot], if it is one.
ClearTint? _clearOf(int slot) =>
    slot >= _clearBase && slot < _clearBase + clearTints.length
    ? clearTints[slot - _clearBase]
    : null;

/// The colour of page slot [slot] in colourway [c].
int _slotColor(WeaponColors c, int slot) => switch (slot) {
  _main => c.main,
  _second => c.second,
  _metal => c.metal,
  _wrap => c.wrap,
  _gem => c.gem,
  _dark => mixColor(c.wrap, 0xFF101014, 0.55),
  6 => 0xFFFFFFFF,
  _black => 0xFF101014,
  _ when _clearOf(slot) != null => _clearOf(slot)!.color,
  _ => _materialColors[(slot - 8).clamp(0, _materialColors.length - 1)],
};

Uint32List _page(WeaponColors c, _Paint? paint) {
  const w = WeaponModel.pageW, h = WeaponModel.pageH;
  final slots = [for (var k = 0; k < _colsW ~/ _slotW; k++) _slotColor(c, k)];
  final out = Uint32List(w * h);
  for (var y = 0; y < h; y++) {
    final t = y / (h - 1);
    for (var x = 0; x < _colsW; x++) {
      final k = x ~/ _slotW, base = slots[k];
      // (A see-through tint shades less: its dark rows would be a much
      // darker filter.)
      final f = _clearOf(k) == null ? 0.7 : 0.25;
      out[y * w + x] = t < 0.5
          ? mixColor(base, 0xFFFFFFFF, (0.5 - t) * f)
          : mixColor(base, 0xFF14101E, (t - 0.5) * f);
    }
    for (var x = 0; x < _face; x++) {
      final fx = (x + 0.5) / (_face / 2) - 1, fy = 1 - (y + 0.5) / (h / 2);
      out[y * w + _colsW + x] = paint == null
          ? c.main
          : 0xFF000000 | paint(fx, fy, c);
    }
  }
  return out;
}

final _light = Vector3(-0.28, 0.7, 0.66).normalized();

class _Builder {
  final _p = <double>[], _n = <double>[], _uv = <double>[];
  final _c = <int>[], _i = <int>[];

  /// The see-through faces' indices, by kind (drawn after the solid ones
  /// with their own surface).
  final _ci = {for (final k in ClearKind.values) k: <int>[]};

  /// Slots swapped while a part is built (its material).
  Map<int, int> remap = const {};

  /// While a part is built: its painted faces drawn plain in this slot
  /// instead (a shield's body made of one material).
  int? plain;

  /// Moves every point while a part is built (its size, a blade's length
  /// and curve). The painted face follows the points as they were.
  Vector3 Function(Vector3 p)? warp;

  /// Builds [part] with [remap] and [warp] set, then puts them back.
  void with_(
    void Function() part, {
    Map<int, int>? remap,
    Vector3 Function(Vector3)? warp,
  }) {
    final r = this.remap, w = this.warp;
    if (remap != null) this.remap = {...r, ...remap};
    if (warp != null) {
      this.warp = w == null ? warp : (p) => w(warp(p));
    }
    try {
      part();
    } finally {
      this.remap = r;
      this.warp = w;
    }
  }

  /// A flat face of colour [slot] facing away from [inside]; [tone] 0
  /// (light) to 1 (dark) picks the row of the page. With [paint] it shows
  /// the page's painted face instead, each corner where [paint] puts it.
  void face(
    List<Vector3> pts,
    int slot, {
    required Vector3 inside,
    double tone = 0.5,
    _Project? paint,
  }) {
    if (paint != null && plain != null) {
      paint = null;
      slot = plain!;
    }
    slot = remap[slot] ?? slot;
    final wp = warp;
    final o = <Vector3>[], p = <Vector3>[];
    for (final v in pts) {
      final q = wp == null ? v : wp(v.clone());
      if (p.isEmpty ||
          ((q - p.last).length2 > 1e-12 && (q - p.first).length2 > 1e-12)) {
        o.add(v);
        p.add(q);
      }
    }
    if (p.length < 3) return;
    if (wp != null) inside = wp(inside.clone());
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
    final shade = ((0.78 + 0.22 * n.dot(_light)).clamp(0.6, 1.0) * 255).round();
    final u = (slot * _slotW + _slotW / 2) / WeaponModel.pageW;
    final v =
        (0.5 + tone.clamp(0.0, 1.0) * (WeaponModel.pageH - 1)) /
        WeaponModel.pageH;
    for (final i in order) {
      _p.addAll([p[i].x, p[i].y, p[i].z]);
      _n.addAll([n.x, n.y, n.z]);
      if (paint == null) {
        _uv.addAll([u, v]);
      } else {
        final (fx, fy) = paint(o[i]);
        _uv.addAll([
          (_colsW + (fx.clamp(-0.97, 0.97) + 1) / 2 * _face) /
              WeaponModel.pageW,
          (1 - fy.clamp(-0.97, 0.97)) / 2,
        ]);
      }
      _c.add(0xFF000000 | (shade << 16) | (shade << 8) | shade);
    }
    final into = paint == null ? _ci[_clearOf(slot)?.kind] ?? _i : _i;
    for (var k = 1; k + 1 < p.length; k++) {
      into.addAll([first, first + k, first + k + 1]);
    }
  }

  /// A convex outline [poly] pushed from [lo] to [hi]; [at] places a
  /// point of the outline at a depth. [paint]: the caps show the page's
  /// painted face.
  void prism(
    List<(double, double)> poly,
    double lo,
    double hi,
    Vector3 Function(double a, double b, double d) at,
    int slot, {
    double tone = 0.5,
    bool capLo = true,
    bool capHi = true,
    _Project? paint,
  }) {
    var ca = 0.0, cb = 0.0;
    for (final (a, b) in poly) {
      ca += a / poly.length;
      cb += b / poly.length;
    }
    final inside = at(ca, cb, (lo + hi) / 2);
    for (var k = 0; k < poly.length; k++) {
      final (a0, b0) = poly[k];
      final (a1, b1) = poly[(k + 1) % poly.length];
      face(
        [at(a0, b0, hi), at(a1, b1, hi), at(a1, b1, lo), at(a0, b0, lo)],
        slot,
        inside: inside,
        tone: tone,
      );
    }
    for (final (on, d) in [(capLo, lo), (capHi, hi)]) {
      if (!on) continue;
      face(
        [for (final (a, b) in poly) at(a, b, d)],
        slot,
        inside: inside,
        tone: tone,
        paint: paint,
      );
    }
  }

  /// Two pyramids base to base round [c]: tips at c +- [tip], the ring
  /// through c +- [u] and c +- [v].
  void jewel(Vector3 c, Vector3 tip, Vector3 u, Vector3 v, int slot) {
    final ring = [c + u, c + v, c - u, c - v];
    for (var k = 0; k < 4; k++) {
      final a = ring[k], b = ring[(k + 1) % 4];
      face([a, b, c + tip], slot, inside: c, tone: k.isEven ? 0.1 : 0.45);
      face([a, b, c - tip], slot, inside: c, tone: k.isEven ? 0.55 : 0.9);
    }
  }

  /// A cut ball of radius [r] round [c].
  void ball(Vector3 c, double r, int slot) =>
      jewel(c, Vector3(r, 0, 0), Vector3(0, r, 0), Vector3(0, 0, r), slot);

  /// A rod of [sides] sides and radius [r] from [a] to [b].
  void rod(
    Vector3 a,
    Vector3 b,
    double r,
    int slot, {
    int sides = 4,
    double tone = 0.4,
    double? r2,
    bool caps = true,
  }) {
    final d = b - a;
    final len = d.length;
    if (len < 1e-9) return;
    d.scale(1 / len);
    final ref = d.x.abs() < 0.9 ? Vector3(1, 0, 0) : Vector3(0, 1, 0);
    final u = d.cross(ref)..normalize();
    final v = d.cross(u)..normalize();
    final rb = r2 ?? r;
    final inside = (a + b)..scale(0.5);
    List<Vector3> ring(Vector3 o, double rr) => [
      for (var k = 0; k < sides; k++)
        o +
            u * (rr * math.cos((k + 0.5) * 2 * math.pi / sides)) +
            v * (rr * math.sin((k + 0.5) * 2 * math.pi / sides)),
    ];
    final ra = ring(a, r), rbb = ring(b, rb);
    for (var k = 0; k < sides; k++) {
      final n = (k + 1) % sides;
      face(
        [ra[k], ra[n], rbb[n], rbb[k]],
        slot,
        inside: inside,
        tone: tone + 0.25 * math.sin(k * 2 * math.pi / sides),
      );
    }
    if (caps) {
      face(ra, slot, inside: inside, tone: tone);
      if (rb > 0) face(rbb, slot, inside: inside, tone: tone);
    }
  }

  /// Rods joining [pts] one to the next (a bent bar: a knuckle bow, a
  /// hooked pommel).
  void bar(
    List<Vector3> pts,
    double r,
    int slot, {
    int sides = 4,
    double tone = 0.4,
  }) {
    for (var k = 0; k + 1 < pts.length; k++) {
      rod(pts[k], pts[k + 1], r, slot, sides: sides, tone: tone);
    }
  }

  /// A small four-sided stud on a face at [p], looking out along [n].
  void stud(Vector3 p, Vector3 n, double r, int slot) {
    final ref = n.x.abs() < 0.9 ? Vector3(1, 0, 0) : Vector3(0, 1, 0);
    final u = n.cross(ref)..normalize();
    final v = n.cross(u)..normalize();
    final tip = p + n * (r * 0.9);
    final ring = [p + u * r, p + v * r, p - u * r, p - v * r];
    for (var k = 0; k < 4; k++) {
      face(
        [ring[k], ring[(k + 1) % 4], tip],
        slot,
        inside: p - n * r,
        tone: k < 2 ? 0.15 : 0.55,
      );
    }
  }

  /// The mesh: the solid triangles, then the see-through ones by kind.
  Mesh build() => Mesh(
    positions: Float32List.fromList(_p),
    normals: Float32List.fromList(_n),
    uvs: Float32List.fromList(_uv),
    indices: Uint32List.fromList([
      ..._i,
      for (final k in ClearKind.values) ..._ci[k]!,
    ]),
    colors: Uint32List.fromList(_c),
  );

  /// [build]'s triangles of each kind of see-through material (start,
  /// count), after the solid ones.
  List<(int, int, ClearKind)> get clearRanges {
    final out = <(int, int, ClearKind)>[];
    var at = _i.length ~/ 3;
    for (final k in ClearKind.values) {
      final n = _ci[k]!.length ~/ 3;
      if (n > 0) out.add((at, n, k));
      at += n;
    }
    return out;
  }
}

// ---- painting helpers (in the painted face's -1..1 square)

int _mix(int a, int b, double t) => mixColor(a, b, t) & 0xFFFFFF;
int _rgb(int c) => c & 0xFFFFFF;
int _darker(int c, [double k = 0.35]) => _mix(c, 0xFF14101E, k);
int _lighter(int c, [double k = 0.35]) => _mix(c, 0xFFFFFFFF, k);

/// Whether (x, y) is inside the polygon [p].
bool _inPoly(double x, double y, List<(double, double)> p) {
  var inside = false;
  for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
    final (xi, yi) = p[i];
    final (xj, yj) = p[j];
    if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

/// How far (x, y) is from the segment a-b.
double _toSeg(double x, double y, double ax, double ay, double bx, double by) {
  final dx = bx - ax, dy = by - ay;
  final l2 = dx * dx + dy * dy;
  final t = l2 == 0
      ? 0.0
      : (((x - ax) * dx + (y - ay) * dy) / l2).clamp(0.0, 1.0);
  final px = ax + dx * t - x, py = ay + dy * t - y;
  return math.sqrt(px * px + py * py);
}

/// How far (x, y) is from the line through [pts].
double _toLine(double x, double y, List<(double, double)> pts) {
  var best = double.infinity;
  for (var k = 0; k + 1 < pts.length; k++) {
    final (ax, ay) = pts[k];
    final (bx, by) = pts[k + 1];
    best = math.min(best, _toSeg(x, y, ax, ay, bx, by));
  }
  return best;
}

/// A four-pointed star of radius [r] round (cx, cy).
bool _star(double x, double y, double cx, double cy, double r) {
  final dx = (x - cx).abs() / r, dy = (y - cy).abs() / r;
  return math.sqrt(dx) + math.sqrt(dy) < 1;
}

/// A little hash of a cell, 0 to 1 (a mosaic's tiles).
double _hash(int i, int j) {
  var h = (i * 73856093) ^ (j * 19349663);
  h = (h ^ (h >> 13)) * 1274126177;
  return ((h ^ (h >> 16)) & 0xFFFF) / 0xFFFF;
}
