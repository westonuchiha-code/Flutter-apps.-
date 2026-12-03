part of 'hair.dart';

/// The hair library: styles for the creator beyond the base set's three,
/// in the manner of anime of several decades (our own, never a copy of
/// any character's). Each is chunky clumps over a cap of hair, all on the
/// head joint (it moves with the head), sized in head heights and laid
/// round the head's own outline, so it fits every head; whatever stands
/// above a hat's edge is pressed in under the hat like any hair.
///
/// They take the hair picture every style shares (lit and shaded halves
/// of each lock, streaks of shine, dark cut ends): a flat base, a hard
/// shadow and crisp highlights.

extension _Cut on _Hair {
  Vector3 _at(Vector3 p) => Vector3(0, s.chinY, 0) + p * hh;

  /// The directions across and out of a strand running along [axis] at
  /// [p] (out: away from the middle of the head).
  (Vector3, Vector3) _frame(Vector3 p, Vector3 axis, {bool level = false}) {
    // (Out from the middle of the head: sideways by the cheeks, up over
    // the crown.)
    // ([level]: straight out from the head's axis, for hair teased out
    // sideways all round.)
    var n = level ? Vector3(p.x, 0, p.z) : p - centre;
    if (n.length < 0.03 * hh) n = Vector3(0, 1, 0);
    n.normalize();
    n = n - axis * n.dot(axis);
    if (n.length < 0.05) n = Vector3(0, 1, 0) - axis * axis.y;
    n.normalize();
    return (axis.cross(n)..normalize(), n);
  }

  /// A strand cut straight across its end: from [root] by [mid] to
  /// [end] (head heights from the chin's centre), [w0], [w1] and [w2]
  /// wide there, a ridge down its middle. [lined]: with a dark inside,
  /// for strands that hang free of the head.
  void strand(
    Vector3 root,
    Vector3 mid,
    Vector3 end,
    double w0,
    double w1,
    double w2, {
    double ridge = 0.045,
    double u = 0,
    bool lined = false,
    bool level = false,
  }) {
    final pts = [_at(root), _at(mid), _at(end)];
    final ws = [w0, w1, w2];
    final rows = <List<int>>[];
    final outs = <Vector3>[];
    for (var i = 0; i < 3; i++) {
      final axis = (pts[math.min(i + 1, 2)] - pts[math.max(i - 1, 0)])
          .normalized();
      final (tan, n) = _frame(pts[i], axis, level: level);
      final w = ws[i] * hh / 2;
      outs.add(n);
      rows.add([
        b.vert(pts[i] - tan * w, _w),
        b.vert(pts[i] + n * (ridge * hh * (i == 0 ? 0.5 : 1)), _w),
        b.vert(pts[i] + tan * w, _w),
      ]);
    }
    final u1 = u + 0.115, uc = u + 0.0575;
    const vs = [0.08, 0.5, 0.97];
    for (var i = 0; i < 2; i++) {
      final a = rows[i], c = rows[i + 1];
      final inside = (pts[i] + pts[i + 1]) * 0.5 - outs[i] * (0.3 * hh);
      b.polyFacing(
        [a[0], a[1], c[1], c[0]],
        [tx(u, vs[i]), tx(uc, vs[i]), tx(uc, vs[i + 1]), tx(u, vs[i + 1])],
        inside,
      );
      b.polyFacing(
        [a[1], a[2], c[2], c[1]],
        [tx(uc, vs[i]), tx(u1, vs[i]), tx(u1, vs[i + 1]), tx(uc, vs[i + 1])],
        inside,
      );
      if (lined) {
        // (Seen from the other side: deep shade.)
        b.polyFacing(
          [a[0], a[2], c[2], c[0]],
          [tx(u, 0.84), tx(u1, 0.84), tx(u1, 0.9), tx(u, 0.9)],
          (pts[i] + pts[i + 1]) * 0.5 + outs[i] * (0.3 * hh),
        );
      }
    }
  }

  /// A flat piece of hair through [pts] (head heights from the chin's
  /// centre), facing away from the head: the side of a roll or a wedge.
  void wall(List<Vector3> pts, {double u = 0}) {
    final at = [for (final p in pts) _at(p)];
    var lo = at.first.y, hi = at.first.y;
    for (final p in at) {
      lo = math.min(lo, p.y);
      hi = math.max(hi, p.y);
    }
    b.polyFacing(
      [for (final p in at) b.vert(p, _w)],
      [
        for (final (i, p) in at.indexed)
          tx(
            u + 0.115 * i / (at.length - 1),
            0.15 + 0.5 * (hi - p.y) / math.max(hi - lo, 1e-6),
          ),
      ],
      centre,
    );
  }

  /// A smooth sheet of hair through [columns] of points side by side
  /// (head heights from the chin's centre), each from root to end: a
  /// roll, a quiff, a wave. The locks of the hair picture run along it.
  void sweep(List<List<Vector3>> columns) {
    final grid = [
      for (final col in columns) [for (final p in col) b.vert(_at(p), _w)],
    ];
    final rows = columns.first.length;
    for (var c = 0; c + 1 < grid.length; c++) {
      final u0 = 0.02 + 0.96 * c / (grid.length - 1),
          u1 = 0.02 + 0.96 * (c + 1) / (grid.length - 1);
      for (var r = 0; r + 1 < rows; r++) {
        final v0 = 0.08 + 0.56 * r / (rows - 1),
            v1 = 0.08 + 0.56 * (r + 1) / (rows - 1);
        b.polyFacing(
          [grid[c][r], grid[c + 1][r], grid[c + 1][r + 1], grid[c][r + 1]],
          [tx(u0, v0), tx(u1, v0), tx(u1, v1), tx(u0, v1)],
          centre,
        );
      }
    }
  }

  /// A rope of hair (a loc, a braid, a twist) through [path] (points in
  /// the world), [radii] metres thick at each: three-sided, one edge
  /// turned out from the head, its end closed. [lock]: which of the hair
  /// picture's eight ropes it takes; it hangs as [hangs] says at each
  /// point's height.
  void rope(List<Vector3> path, List<double> radii, int lock) {
    final rings = <List<int>>[];
    for (var i = 0; i < path.length; i++) {
      final axis =
          (path[math.min(i + 1, path.length - 1)] - path[math.max(i - 1, 0)])
              .normalized();
      final (tan, n) = _frame(path[i], axis);
      final wt = hangs((path[i].y - s.chinY) / hh);
      rings.add([
        for (final a in [90.0, 210.0, 330.0])
          b.vert(
            path[i] +
                n * (math.sin(a * math.pi / 180) * radii[i]) +
                tan * (math.cos(a * math.pi / 180) * radii[i]),
            wt,
          ),
      ]);
    }
    final u0 = 0.02 + 0.12 * (lock % 8);
    // (Round the rope: lit side, shaded side, and the side to the head.)
    const us = [0.0, 0.05, 0.115, 0.0];
    for (var i = 0; i + 1 < rings.length; i++) {
      final v0 = 0.48 + 0.44 * i / (rings.length - 1),
          v1 = 0.48 + 0.44 * (i + 1) / (rings.length - 1);
      final inside = (path[i] + path[i + 1]) * 0.5;
      for (var k = 0; k < 3; k++) {
        final k1 = (k + 1) % 3;
        b.polyFacing(
          [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]],
          [
            tx(u0 + us[k], v0),
            tx(u0 + us[k + 1], v0),
            tx(u0 + us[k + 1], v1),
            tx(u0 + us[k], v1),
          ],
          inside,
        );
      }
    }
    b.polyFacing(rings.last, [
      tx(u0, 0.96),
      tx(u0 + 0.05, 0.96),
      tx(u0 + 0.1, 0.99),
    ], path[path.length - 2]);
  }

  /// Locs hanging round the head from angle [from] to [to], [count] of
  /// them, each through the heights [ys] (head heights; [hem]: a loc's
  /// own last height by its angle), [pads] metres off the head at each,
  /// [r] metres thick. Alternate locs hang a little shorter and prouder.
  void locs(
    double from,
    double to,
    int count,
    List<double> ys,
    List<double> pads,
    double r, {
    double Function(double angle)? hem,
    double zig = 0.06,
    int lock = 0,
  }) {
    for (var i = 0; i < count; i++) {
      final a = from + (to - from) * (i + 0.5) / count;
      final last = (hem?.call(a) ?? ys.last) + (i.isOdd ? zig : 0);
      rope(
        [
          for (var k = 0; k < ys.length; k++)
            drape(
              a + (k == ys.length - 1 ? (i.isOdd ? 0.08 : -0.08) : 0),
              k == ys.length - 1 ? last : math.max(ys[k], last),
              pads[k] + (i.isOdd ? 0.012 * hh : 0),
            ),
        ],
        [
          for (var k = 0; k < ys.length; k++)
            r * (k == ys.length - 1 ? 0.8 : 1),
        ],
        lock + i * 3,
      );
    }
  }

  /// [strand] on both sides of the head.
  void strands(
    Vector3 root,
    Vector3 mid,
    Vector3 end,
    double w0,
    double w1,
    double w2, {
    double ridge = 0.045,
    double u = 0,
    bool lined = false,
  }) {
    strand(root, mid, end, w0, w1, w2, ridge: ridge, u: u, lined: lined);
    Vector3 m(Vector3 p) => Vector3(-p.x, p.y, p.z);
    strand(
      m(root),
      m(mid),
      m(end),
      w0,
      w1,
      w2,
      ridge: ridge,
      u: u + 0.5,
      lined: lined,
    );
  }

  /// A point of hair hanging round the head at [angle], [y] head heights
  /// above the chin (below it: negative), [pad] metres out. Below the
  /// chin it keeps behind the back and inside the shoulders.
  Vector3 drape(double angle, double y, double pad) {
    final p = around(angle, y, pad);
    if (y >= 0) return p;
    final r = torsoOutlineAt(s.torso, p.y);
    if (r == null) return p;
    final back = r.z - r.back - pad * 0.6;
    // (Down the back the hair gathers in toward the spine.)
    final k = (1 + y * 0.18).clamp(0.7, 1.0);
    return Vector3(p.x * k, p.y, math.min(p.z, back));
  }

  /// What a point of hair [y] head heights above the chin hangs on: the
  /// head; below the chin more and more the chest, so long hair lies
  /// down the back when the head turns or tips instead of swinging out
  /// stiff.
  Wt hangs(double y) => y >= -0.05
      ? _w
      : Wt(FJ.head, FJ.chest, ((-y - 0.05) * 0.8).clamp(0.0, 0.7));

  /// A curtain of hair hanging round the head from angle [from] to [to]
  /// (steps of 12 from the back) in [columns] separate locks, through
  /// the heights [ys] (head heights, top to bottom; [hem] gives a lock
  /// its own last height), [pads] metres off the head at each. Each lock
  /// has a ridge and a dark inside (from the row [linedFrom] down);
  /// alternate locks are cut [zig] head heights shorter. [wave]: the
  /// locks swing that many steps from side to side and in and out on
  /// their way down.
  void curtain(
    double from,
    double to,
    int columns,
    List<double> ys,
    List<double> pads, {
    double Function(double angle)? hem,
    double zig = 0.03,
    double ridge = 0.03,
    double wave = 0,
    int linedFrom = 0,
    int u = 0,
  }) {
    final step = (to - from) / columns;
    for (var c = 0; c < columns; c++) {
      final a0 = from + c * step, a1 = a0 + step, am = (a0 + a1) / 2;
      final last = (hem?.call(am) ?? ys.last) + (c.isOdd ? zig : 0);
      final rows = <List<int>>[];
      final mids = <Vector3>[];
      for (var i = 0; i < ys.length; i++) {
        final y = i == ys.length - 1 ? last : math.max(ys[i], last);
        // (A wave: every other row out and to one side.)
        // (All the locks together, so no gap opens between them; every
        // other lock stands a little prouder.)
        final sway = i == 0 ? 0.0 : wave * (i.isOdd ? 1 : -1);
        final pad =
            pads[i] +
            (sway > 0 ? sway * 0.22 * hh : 0) +
            (wave > 0 && c.isOdd && i > 0 ? 0.025 * hh : 0);
        final l = drape(a0 + sway, y, pad), r = drape(a1 + sway, y, pad);
        final m = drape(am + sway, y, pad + ridge * hh);
        mids.add(m);
        final wt = hangs(y);
        rows.add([b.vert(l, wt), b.vert(m, wt), b.vert(r, wt)]);
      }
      final lock = (u + c) % 8;
      final u0 = 0.02 + 0.12 * lock, u1 = u0 + 0.115, uc = u0 + 0.0575;
      for (var i = 0; i + 1 < ys.length; i++) {
        final a = rows[i], d = rows[i + 1];
        final v0 = 0.3 + 0.67 * i / (ys.length - 1),
            v1 = 0.3 + 0.67 * (i + 1) / (ys.length - 1);
        final mid = (mids[i] + mids[i + 1]) * 0.5;
        final inside = Vector3(0, mid.y, mid.z > 0 ? 0 : mid.z + 0.3 * hh);
        b.polyFacing(
          [a[0], a[1], d[1], d[0]],
          [tx(u0, v0), tx(uc, v0), tx(uc, v1), tx(u0, v1)],
          inside,
        );
        b.polyFacing(
          [a[1], a[2], d[2], d[1]],
          [tx(uc, v0), tx(u1, v0), tx(u1, v1), tx(uc, v1)],
          inside,
        );
        if (i < linedFrom) continue;
        b.polyFacing(
          [a[0], a[2], d[2], d[0]],
          [tx(u0, 0.84), tx(u1, 0.84), tx(u1, 0.9), tx(u0, 0.9)],
          mid + (mid - inside) * 2,
        );
      }
    }
  }

  /// A tail of hair: a tube through [path] (head heights from the chin's
  /// centre), [radii] thick at each point, closed to a point at its end.
  void tail(
    List<Vector3> path,
    List<double> radii, {
    int sides = 5,
    bool band = false,
  }) {
    final pts = [for (final p in path) _at(p)];
    final rings = <List<int>>[];
    for (var i = 0; i < pts.length; i++) {
      final axis =
          (pts[math.min(i + 1, pts.length - 1)] - pts[math.max(i - 1, 0)])
              .normalized();
      var side = axis.cross(Vector3(1, 0, 0));
      if (side.length < 0.2) side = axis.cross(Vector3(0, 0, 1));
      side.normalize();
      final up = side.cross(axis)..normalize();
      final wt = hangs(path[i].y);
      rings.add([
        for (var k = 0; k < sides; k++)
          () {
            final an = 2 * math.pi * (k + 0.5) / sides;
            return b.vert(
              pts[i] +
                  side * (math.cos(an) * radii[i] * hh) +
                  up * (math.sin(an) * radii[i] * hh),
              wt,
            );
          }(),
      ]);
    }
    for (var i = 0; i + 1 < rings.length; i++) {
      // (A band: the deep shade at the bottom of the picture.)
      final v0 = band ? 0.93 : 0.1 + 0.8 * i / (rings.length - 1),
          v1 = band ? 0.99 : 0.1 + 0.8 * (i + 1) / (rings.length - 1);
      final inside = (pts[i] + pts[i + 1]) * 0.5;
      for (var k = 0; k < sides; k++) {
        final k1 = (k + 1) % sides;
        final u0 = 0.02 + 0.12 * (k % 8), u1 = u0 + 0.115;
        b.polyFacing(
          [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]],
          [tx(u0, v0), tx(u1, v0), tx(u1, v1), tx(u0, v1)],
          inside,
        );
      }
    }
    if (band) return;
    final last =
        pts.last +
        (pts.last - pts[pts.length - 2]).normalized() * (radii.last * 1.6 * hh);
    final tip = b.vert(last, hangs(path.last.y));
    for (var k = 0; k < sides; k++) {
      final k1 = (k + 1) % sides;
      final u0 = 0.02 + 0.12 * (k % 8), u1 = u0 + 0.115;
      b.polyFacing(
        [rings.last[k], rings.last[k1], tip],
        [tx(u0, 0.9), tx(u1, 0.9), tx((u0 + u1) / 2, 0.99)],
        pts.last,
      );
    }
  }

  /// A straight-cut fringe: [count] strands side by side across the
  /// forehead, from the crown down to [y] (head heights), covering
  /// [width] of the face.
  void bangs(double y, {int count = 4, double width = 0.74, double puff = 0}) {
    for (var i = 0; i < count; i++) {
      final f = (i + 0.5) / count - 0.5;
      final x = f * width;
      final wd = width / count * 1.12;
      // (The outer strands lie back round the temples.)
      final z = 0.5 - f.abs() * f.abs() * 0.5;
      strand(
        Vector3(x * 0.55, 1.04, 0.16),
        Vector3(x * 0.95, 0.86 + puff, z + 0.02 + puff),
        Vector3(x, y + (i.isOdd ? 0.015 : 0), z),
        wd * 0.7,
        wd,
        wd,
        ridge: 0.035,
        u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
      );
    }
  }
}

/// A big teased 80s mane: hair backcombed into a cloud, up and out from
/// the crown and full round the sides in fat blunt puffs, flicked out
/// over the shoulders, a feathered fringe puffed off the forehead.
void buildManeHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.16, 0.18, 0.22, 0.34, 0.74, 0.8, 0.82, 0.8, 0.74, 0.34, 0.22, 0.18],
    0.06 * hh,
    topY: 1.1,
    shoulder: 0.9,
    shoulderY: 1.0,
    dark: true,
  );
  var lock = 0;
  // A puff: a fat strand swelling out from the head, its end rounded
  // off rather than pointed.
  void puff(Vector3 root, Vector3 tip, double w, {double out = 0.12}) {
    for (final m in [1.0, -1.0]) {
      if (m < 0 && root.x == 0 && tip.x == 0) continue;
      final a = Vector3(root.x * m, root.y, root.z);
      final t = Vector3(tip.x * m, tip.y, tip.z);
      final mid = (a + t) * 0.5;
      final push = Vector3(mid.x, (mid.y - 0.6) * 0.8, mid.z);
      if (push.length > 0.01) push.normalize();
      h.strand(
        a,
        mid + push * out,
        t,
        w * 0.95,
        w * 1.4,
        w * 0.95,
        ridge: 0.12,
        u: 0.02 + 0.12 * (lock++ % 8),
        level: true,
      );
    }
  }

  // Teased up and out from the crown.
  puff(Vector3(0, 1.04, 0.02), Vector3(0.0, 1.4, -0.06), 0.52);
  puff(Vector3(0.2, 1.02, 0.04), Vector3(0.56, 1.3, 0.04), 0.48);
  puff(Vector3(0.32, 0.96, -0.08), Vector3(0.9, 0.96, -0.16), 0.52, out: 0.14);
  puff(Vector3(0.16, 1.0, -0.22), Vector3(0.46, 1.22, -0.66), 0.54);
  puff(Vector3(0, 1.0, -0.34), Vector3(0, 0.96, -0.9), 0.56);
  // The sides: full, then flicked out above the shoulders.
  puff(Vector3(0.38, 0.9, -0.04), Vector3(0.94, 0.36, -0.06), 0.56, out: 0.16);
  puff(Vector3(0.44, 0.62, -0.02), Vector3(0.94, 0.0, 0.1), 0.42, out: 0.08);
  puff(Vector3(0.4, 0.64, -0.24), Vector3(0.84, -0.06, -0.42), 0.5);
  // The back, down between the shoulder blades.
  puff(Vector3(0.24, 0.84, -0.4), Vector3(0.54, -0.28, -0.76), 0.56, out: 0.14);
  puff(Vector3(0, 0.8, -0.44), Vector3(0, -0.4, -0.82), 0.6, out: 0.14);
  // The fringe: feathered, standing off the forehead before it falls.
  h.leaf(
    Vector3(-0.06, 1.06, 0.2),
    Vector3(-0.2, 0.62, 0.54),
    0.34,
    bow: 0.12,
    u: 0.14,
  );
  h.leaf(
    Vector3(0.14, 1.06, 0.2),
    Vector3(0.12, 0.66, 0.56),
    0.3,
    bow: 0.12,
    u: 0.26,
  );
  h.leaf(
    Vector3(0.3, 1.0, 0.14),
    Vector3(0.44, 0.58, 0.4),
    0.28,
    bow: 0.1,
    u: 0.38,
  );
  h.leaf(
    Vector3(-0.26, 1.0, 0.14),
    Vector3(-0.46, 0.56, 0.38),
    0.28,
    bow: 0.1,
    u: 0.5,
  );
}

/// A blunt bob with a heavy fringe: a smooth cap, cut straight at the
/// jaw all the way round and straight across the brows.
void buildBluntBobHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.5, 0.5, 0.56, 0.8, 0.82, 0.8, 0.56, 0.5, 0.5, 0.5],
    0.05 * hh,
    topY: 1.08,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  // The bob: locks side by side from cheek to cheek round the back,
  // swelling out, then turning under at the cut.
  h.curtain(
    -4.6,
    4.6,
    9,
    [0.58, 0.32, 0.1],
    [0.045 * hh, 0.1 * hh, 0.075 * hh],
    zig: 0.025,
    ridge: 0.035,
  );
  h.bangs(0.585, count: 4, width: 0.78);
}

/// A long hime cut: straight bangs, a blunt lock by each cheek, and
/// straight hair down the back.
void buildHimeHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.5, 0.5, 0.6, 0.8, 0.82, 0.8, 0.6, 0.5, 0.5, 0.5],
    0.045 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  // Down the back: the middle locks long, the ones behind the ears to
  // the shoulders.
  h.curtain(
    -3.5,
    3.5,
    7,
    [0.58, 0.0, -0.98],
    [0.04 * hh, 0.07 * hh, 0.05 * hh],
    hem: (a) => a.abs() > 2.4 ? -0.02 : (a.abs() > 1.4 ? -0.9 : -0.98),
    zig: 0.03,
    ridge: 0.03,
    u: 1,
  );
  // The side locks: in front of the ears, cut at the jaw.
  h.strands(
    Vector3(0.36, 0.98, 0.02),
    Vector3(0.52, 0.56, 0.2),
    Vector3(0.5, 0.14, 0.2),
    0.2,
    0.27,
    0.27,
    ridge: 0.05,
    u: 0.02,
    lined: true,
  );
  h.bangs(0.59, count: 4, width: 0.72);
}

/// A spiky hero cut: fat spikes thrown out in every direction, bangs in
/// points between the eyes.
void buildHeroHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.34, 0.36, 0.5, 0.6, 0.74, 0.8, 0.82, 0.8, 0.74, 0.6, 0.5, 0.36],
    0.055 * hh,
    topY: 1.08,
    shoulder: 0.88,
    shoulderY: 0.99,
    dark: true,
  );
  var u = 0.0;
  void spike(Vector3 a, Vector3 t, double r, {double flat = 1}) {
    h.spike(a, t, r, u: u, flat: flat);
    u = (u + 0.2) % 0.8;
  }

  // The crown.
  spike(Vector3(0, 0.98, -0.02), Vector3(0.06, 1.52, -0.12), 0.22);
  spike(Vector3(0.22, 0.98, 0.0), Vector3(0.64, 1.38, 0.04), 0.2);
  spike(Vector3(-0.22, 0.98, -0.02), Vector3(-0.62, 1.34, -0.08), 0.2);
  spike(Vector3(0.14, 0.98, -0.24), Vector3(0.42, 1.34, -0.66), 0.2);
  spike(Vector3(-0.14, 0.98, -0.26), Vector3(-0.44, 1.28, -0.7), 0.2);
  // Swept back over the ears, and out at the nape.
  spike(Vector3(0.36, 0.84, -0.1), Vector3(0.88, 1.0, -0.42), 0.18);
  spike(Vector3(-0.36, 0.84, -0.1), Vector3(-0.88, 0.96, -0.44), 0.18);
  spike(Vector3(0.22, 0.7, -0.38), Vector3(0.46, 0.5, -0.98), 0.18);
  spike(Vector3(-0.22, 0.7, -0.38), Vector3(-0.46, 0.52, -0.98), 0.18);
  spike(Vector3(0, 0.82, -0.42), Vector3(0, 0.78, -1.04), 0.2);
  // Up off the forehead.
  spike(Vector3(0.12, 1.0, 0.2), Vector3(0.34, 1.4, 0.48), 0.18);
  spike(Vector3(-0.14, 1.0, 0.18), Vector3(-0.34, 1.3, 0.44), 0.17);
  // The bangs: three points, the middle one down between the eyes.
  spike(Vector3(0.02, 1.0, 0.3), Vector3(0.06, 0.5, 0.56), 0.17, flat: 0.5);
  spike(Vector3(0.24, 0.98, 0.26), Vector3(0.4, 0.6, 0.46), 0.15, flat: 0.5);
  spike(
    Vector3(-0.24, 0.98, 0.26),
    Vector3(-0.38, 0.62, 0.46),
    0.15,
    flat: 0.5,
  );
  h.leaves(
    Vector3(0.38, 0.94, 0.0),
    Vector3(0.5, 0.46, 0.12),
    0.2,
    ridge: 0.04,
    bow: 0.03,
    u: 0.02,
  );
}

/// A long wavy mane: a side-swept fringe, a wavy lock by each cheek,
/// and big waves tumbling down the back.
void buildWavyHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.5, 0.5, 0.66, 0.8, 0.82, 0.8, 0.66, 0.5, 0.5, 0.5],
    0.055 * hh,
    topY: 1.09,
    shoulder: 0.92,
    shoulderY: 1.0,
  );
  h.curtain(
    -3.6,
    3.6,
    6,
    [0.6, 0.28, -0.06, -0.42, -0.8],
    [0.05 * hh, 0.11 * hh, 0.08 * hh, 0.1 * hh, 0.05 * hh],
    hem: (a) => a.abs() > 2.4 ? -0.04 : -0.8,
    zig: 0.07,
    ridge: 0.05,
    wave: 0.3,
    linedFrom: 2,
    u: 2,
  );
  // By the cheeks: a lock that swells out and curls in at the jaw.
  h.strands(
    Vector3(0.34, 1.0, 0.04),
    Vector3(0.62, 0.52, 0.2),
    Vector3(0.46, 0.06, 0.24),
    0.22,
    0.32,
    0.2,
    ridge: 0.07,
    u: 0.02,
  );
  // The fringe: swept from a parting to one side, a wave in it.
  h.leaf(
    Vector3(0.16, 1.05, 0.18),
    Vector3(-0.2, 0.6, 0.54),
    0.4,
    bow: 0.1,
    u: 0.14,
  );
  h.leaf(
    Vector3(0.24, 1.03, 0.16),
    Vector3(0.36, 0.56, 0.44),
    0.3,
    bow: 0.09,
    u: 0.26,
  );
  h.leaf(
    Vector3(-0.1, 1.04, 0.16),
    Vector3(-0.46, 0.5, 0.36),
    0.32,
    bow: 0.09,
    u: 0.5,
  );
}

/// A tomboy crop: short all over, the ears and nape bare, a choppy
/// fringe and a tousled top.
void buildCropHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  final pad = 0.04 * hh;
  final edge = h.dome(
    [0.4, 0.42, 0.52, 0.62, 0.74, 0.8, 0.82, 0.8, 0.74, 0.62, 0.52, 0.42],
    pad,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  // Short points round the nape and behind the ears.
  h.hang(edge, const [
    _Clump(0.26, flare: 0.02),
    _Clump(0.3, flare: 0.03, shift: 0.2),
    _Clump(0.42, flare: 0.03),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    _Clump(0.42, flare: 0.03),
    _Clump(0.3, flare: 0.03, shift: -0.2),
  ], pad);
  // The fringe: short and choppy, well clear of the brows.
  h.leaf(Vector3(-0.22, 1.02, 0.14), Vector3(-0.42, 0.68, 0.36), 0.26, u: 0.5);
  h.leaf(Vector3(-0.06, 1.05, 0.2), Vector3(-0.2, 0.7, 0.5), 0.28, u: 0.14);
  h.leaf(Vector3(0.1, 1.05, 0.2), Vector3(0.04, 0.66, 0.53), 0.26, u: 0.26);
  h.leaf(Vector3(0.24, 1.03, 0.16), Vector3(0.3, 0.72, 0.46), 0.26, u: 0.38);
  h.leaf(Vector3(0.32, 1.0, 0.1), Vector3(0.46, 0.7, 0.3), 0.22, u: 0.02);
  // A little in front of each ear.
  h.leaves(
    Vector3(0.38, 0.92, 0.02),
    Vector3(0.48, 0.52, 0.14),
    0.18,
    ridge: 0.03,
    bow: 0.02,
    u: 0.02,
  );
  // Tousled on top.
  h.spike(Vector3(0.08, 1.02, -0.02), Vector3(0.3, 1.2, 0.1), 0.12, u: 0.2);
  h.spike(
    Vector3(-0.14, 1.02, -0.08),
    Vector3(-0.34, 1.16, -0.2),
    0.11,
    u: 0.4,
  );
  h.spike(Vector3(0.04, 1.0, -0.24), Vector3(0.12, 1.14, -0.48), 0.11, u: 0.6);
}

/// A mullet: short and spiky on top and at the front, cut close over
/// the ears, long and ragged down the neck.
void buildMulletHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.4, 0.42, 0.52, 0.62, 0.74, 0.8, 0.82, 0.8, 0.74, 0.62, 0.52, 0.42],
    0.05 * hh,
    topY: 1.07,
    shoulder: 0.88,
    shoulderY: 0.99,
    dark: true,
  );
  // The long back: ragged locks to the shoulder blades.
  h.curtain(
    -2.3,
    2.3,
    5,
    [0.6, 0.08, -0.5],
    [0.05 * hh, 0.1 * hh, 0.05 * hh],
    hem: (a) => a.abs() > 1.4 ? -0.3 : -0.52,
    zig: 0.12,
    ridge: 0.05,
    linedFrom: 1,
    u: 3,
  );
  // Short on top: spikes thrown up and forward.
  h.spike(Vector3(0.02, 0.98, 0.06), Vector3(0.1, 1.34, 0.26), 0.19);
  h.spike(Vector3(0.24, 0.96, 0.0), Vector3(0.52, 1.24, 0.1), 0.17, u: 0.2);
  h.spike(Vector3(-0.22, 0.96, 0.0), Vector3(-0.5, 1.22, 0.04), 0.17, u: 0.4);
  h.spike(Vector3(0.06, 0.98, -0.2), Vector3(0.14, 1.3, -0.4), 0.19, u: 0.6);
  h.spike(Vector3(-0.1, 0.94, -0.34), Vector3(-0.2, 1.1, -0.72), 0.17, u: 0.2);
  // The fringe, and a wing over each ear.
  h.leaf(Vector3(-0.16, 1.03, 0.16), Vector3(-0.4, 0.62, 0.4), 0.28, u: 0.5);
  h.leaf(Vector3(0.0, 1.05, 0.2), Vector3(-0.08, 0.6, 0.52), 0.3, u: 0.14);
  h.leaf(Vector3(0.18, 1.04, 0.18), Vector3(0.26, 0.64, 0.48), 0.28, u: 0.26);
  h.leaves(
    Vector3(0.36, 0.96, -0.02),
    Vector3(0.56, 0.6, -0.2),
    0.28,
    ridge: 0.05,
    bow: 0.05,
    u: 0.02,
  );
}

/// A high ponytail: hair pulled smooth up to a tie on the crown, the
/// tail arching out behind and down; a light fringe, a wisp by each ear.
void buildPonytailHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.72, 0.8, 0.82, 0.8, 0.72, 0.58, 0.46, 0.38],
    0.035 * hh,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
  // The tail: up from the tie, over, and down behind the shoulders.
  h.tail(
    [
      Vector3(0, 0.98, -0.34),
      Vector3(0, 1.15, -0.52),
      Vector3(0, 1.04, -0.76),
      Vector3(0, 0.52, -0.84),
      Vector3(0, -0.08, -0.76),
      Vector3(0, -0.46, -0.7),
    ],
    [0.08, 0.13, 0.19, 0.2, 0.15, 0.07],
  );
  // The tie: a dark band round the root of the tail.
  h.tail(
    [Vector3(0, 0.99, -0.35), Vector3(0, 1.07, -0.44)],
    [0.115, 0.125],
    band: true,
  );
  // The fringe: light, parted in the middle.
  h.leaf(Vector3(-0.1, 1.04, 0.18), Vector3(-0.34, 0.62, 0.44), 0.3, u: 0.5);
  h.leaf(Vector3(0.1, 1.04, 0.18), Vector3(0.34, 0.62, 0.44), 0.3, u: 0.14);
  h.leaf(Vector3(0.0, 1.05, 0.2), Vector3(0.04, 0.7, 0.53), 0.22, u: 0.26);
  // A wisp in front of each ear.
  h.strands(
    Vector3(0.38, 0.92, 0.04),
    Vector3(0.5, 0.6, 0.16),
    Vector3(0.48, 0.3, 0.16),
    0.1,
    0.12,
    0.07,
    ridge: 0.03,
    u: 0.38,
  );
}

extension _Round on _Hair {
  /// A rounded mass of hair standing [pad] metres off the head all
  /// round: from an under side tucked in at [edgeY] (per step, head
  /// heights) out and up over the crown to [topY].
  void ball(List<double> edgeY, double pad, {double topY = 1.3}) {
    // (Each ring: how far up from the edge to the top, how far out.)
    const levels = [
      (0.0, 0.7),
      (0.22, 1.0),
      (0.5, 1.0),
      (0.76, 1.0),
      (0.93, 1.0),
    ];
    final under = [
      for (var k = 0; k < _n; k++)
        b.vert(around(k.toDouble(), edgeY[k] + 0.05, 0.01 * hh), _w),
    ];
    final rings = [
      for (final (t, out) in levels)
        [
          for (var k = 0; k < _n; k++)
            () {
              final y = edgeY[k] + (topY - edgeY[k]) * t;
              final p = around(k.toDouble(), math.min(y, 1.0), pad * out);
              // (Above the skull the ball closes in over the crown.)
              final up = y <= 0.9 ? 0.0 : (y - 0.9) / (topY - 0.9);
              final close = math.sqrt(1 - up * up);
              return b.vert(
                Vector3(p.x * close, s.chinY + y * hh, p.z * close),
                _w,
              );
            }(),
        ],
    ];
    final top = b.vert(Vector3(0, s.chinY + topY * hh, -0.03 * hh), _w);
    const vs = [0.86, 0.66, 0.46, 0.28, 0.12];
    for (var k = 0; k < _n; k++) {
      final k1 = (k + 1) % _n;
      final u0 = k / _n, u1 = (k + 1) / _n;
      b.polyFacing(
        [under[k], under[k1], rings[0][k1], rings[0][k]],
        [tx(u0, 0.98), tx(u1, 0.98), tx(u1, 0.9), tx(u0, 0.9)],
        centre + Vector3(0, 0.4 * hh, 0),
      );
      for (var i = 0; i + 1 < rings.length; i++) {
        b.polyFacing(
          [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]],
          [tx(u0, vs[i]), tx(u1, vs[i]), tx(u1, vs[i + 1]), tx(u0, vs[i + 1])],
          centre,
        );
      }
      b.polyFacing(
        [rings.last[k], rings.last[k1], top],
        [tx(u0, vs.last), tx(u1, vs.last), tx((u0 + u1) / 2, 0.02)],
        centre,
      );
    }
  }
}

/// A pompadour: the front combed up into a big roll and back over the
/// crown, the sides slicked back to a point at the nape.
void buildPompadourHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.5, 0.6, 0.76, 0.82, 0.84, 0.82, 0.76, 0.6, 0.5, 0.38],
    0.045 * hh,
    topY: 1.07,
    shoulder: 0.88,
    shoulderY: 0.99,
    dark: true,
  );
  // The roll: one smooth sweep up off the forehead, over, and back;
  // highest in the middle, rounding down to the temples.
  h.sweep([
    for (final x in [-0.33, -0.18, 0.0, 0.18, 0.33])
      () {
        final e = (x / 0.33) * (x / 0.33), m = 1 - e;
        return [
          Vector3(x, 0.84 - e * 0.02, 0.42 - e * 0.1),
          Vector3(x * 1.04, 1.1 + m * 0.06, 0.55 - e * 0.1),
          Vector3(x * 1.02, 1.26 + m * 0.08, 0.36 - e * 0.06),
          Vector3(x * 0.95, 1.2 + m * 0.04, 0.02),
          Vector3(x * 0.9, 1.08, -0.2),
        ];
      }(),
  ]);
  // (Its sides: the roll is solid, seen from beside.)
  for (final x in [-0.31, 0.31]) {
    h.wall([
      Vector3(x * 1.06, 0.82, 0.32),
      Vector3(x * 1.08, 1.1, 0.45),
      Vector3(x * 1.06, 1.26, 0.3),
      Vector3(x, 1.2, 0.02),
      Vector3(x * 0.95, 1.08, -0.2),
      Vector3(x, 0.96, 0.02),
    ], u: x > 0 ? 0.38 : 0.62);
  }
  // Back over the crown.
  h.strand(
    Vector3(0, 1.15, 0.0),
    Vector3(0, 1.13, -0.3),
    Vector3(0, 0.86, -0.52),
    0.5,
    0.56,
    0.44,
    ridge: 0.08,
    u: 0.26,
  );
  // The sides, slicked back over the ears; the back, to a point.
  h.leaves(
    Vector3(0.38, 0.98, 0.12),
    Vector3(0.5, 0.62, -0.42),
    0.36,
    ridge: 0.05,
    bow: 0.04,
    u: 0.38,
  );
  h.leaves(
    Vector3(0.24, 1.02, -0.26),
    Vector3(0.3, 0.36, -0.62),
    0.4,
    ridge: 0.06,
    bow: 0.07,
    u: 0.26,
  );
  h.leaf(
    Vector3(0, 0.96, -0.4),
    Vector3(0, 0.22, -0.7),
    0.4,
    ridge: 0.07,
    bow: 0.07,
    u: 0.38,
  );
}

/// A round afro: a ball of tight curls standing off the head all round.
void buildAfroHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.ball(
    [0.24, 0.24, 0.26, 0.34, 0.66, 0.8, 0.82, 0.8, 0.66, 0.34, 0.26, 0.24],
    0.27 * hh,
    topY: 1.34,
  );
}

/// A buzz cut: hair cut to a few millimetres all over, the hairline
/// square at the temples.
void buildBuzzHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.3, 0.32, 0.46, 0.62, 0.76, 0.82, 0.83, 0.82, 0.76, 0.62, 0.46, 0.32],
    0.014 * hh,
    topY: 1.045,
    shoulder: 0.9,
    shoulderY: 0.975,
  );
}

/// Slicked back: combed straight back off the forehead in broad
/// strands, flicking out at the nape.
void buildSlickHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  final pad = 0.04 * hh;
  final edge = h.dome(
    [0.36, 0.38, 0.48, 0.6, 0.78, 0.84, 0.86, 0.84, 0.78, 0.6, 0.48, 0.38],
    pad,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.985,
  );
  for (final (i, x) in [-0.3, -0.15, 0.0, 0.15, 0.3].indexed) {
    final side = x.abs() / 0.3;
    h.strand(
      Vector3(x * 1.1, 0.86 - side * 0.06, 0.44 - side * 0.1),
      Vector3(x * 1.1, 1.085 - side * 0.07, 0.04),
      Vector3(x * 0.95, 0.74, -0.5 + side * 0.08),
      0.2,
      0.24,
      0.22,
      ridge: 0.025,
      u: 0.02 + 0.12 * ((i * 3) % 8),
    );
  }
  h.leaves(
    Vector3(0.38, 0.96, 0.1),
    Vector3(0.5, 0.6, -0.4),
    0.32,
    ridge: 0.05,
    bow: 0.04,
    u: 0.38,
  );
  // The ends, flicking out at the nape.
  h.hang(edge, const [
    _Clump(0.22, flare: 0.04),
    _Clump(0.24, flare: 0.05, shift: 0.2),
    _Clump(0.36, flare: 0.03),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    _Clump(0.36, flare: 0.03),
    _Clump(0.24, flare: 0.05, shift: -0.2),
  ], pad);
}

const _locScalp = [
  0.5,
  0.5,
  0.52,
  0.56,
  0.7,
  0.8,
  0.82,
  0.8,
  0.7,
  0.56,
  0.52,
  0.5,
];

/// Long locs: parted in the middle, hanging past the shoulders all
/// round the back, one by each cheek.
void buildLongLocsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_locScalp, 0.04 * hh, topY: 1.07, shoulder: 0.9, shoulderY: 0.99);
  h.locs(
    -4.5,
    4.5,
    12,
    [0.62, 0.0, -0.78],
    [0.035 * hh, 0.075 * hh, 0.055 * hh],
    0.058 * hh,
    hem: (a) => a.abs() > 2.6 ? -0.02 : (a.abs() > 1.6 ? -0.62 : -0.8),
  );
}

/// Short locs: a mop of them to the ears and the nape, a few falling
/// over the forehead.
void buildShortLocsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_locScalp, 0.045 * hh, topY: 1.08, shoulder: 0.9, shoulderY: 0.99);
  h.locs(
    -4.6,
    4.6,
    11,
    [0.74, 0.3],
    [0.05 * hh, 0.1 * hh],
    0.06 * hh,
    hem: (a) => a.abs() > 3.4 ? 0.36 : 0.26,
    zig: 0.08,
  );
  // From the crown: falling forward over the forehead, and out to the
  // sides.
  final o = Vector3(0, s.chinY, 0);
  for (final (i, (x, y, z)) in const [
    (-0.2, 0.62, 0.5),
    (0.02, 0.58, 0.55),
    (0.24, 0.64, 0.48),
    (-0.42, 0.66, 0.34),
    (0.44, 0.7, 0.3),
  ].indexed) {
    h.rope(
      [
        o + Vector3(x * 0.4, 1.05, 0.12) * hh,
        o + Vector3(x * 0.9, 0.92, z * 0.92) * hh,
        o + Vector3(x, y, z) * hh,
      ],
      [0.05 * hh, 0.06 * hh, 0.05 * hh],
      i * 3 + 1,
    );
  }
}

/// Goddess locs: long locs parted to one side, their ends left out in
/// loose curls that kick out from the back and the shoulders.
void buildGoddessLocsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_locScalp, 0.04 * hh, topY: 1.07, shoulder: 0.9, shoulderY: 0.99);
  const n = 8;
  for (var i = 0; i < n; i++) {
    final a = -4.4 + 8.8 * (i + 0.5) / n;
    // (By the cheeks to the collar; behind, down the back.)
    final front = a.abs() > 2.6;
    final end = front ? -0.04 : (a.abs() > 1.6 ? -0.5 : -0.66);
    final kick = i.isOdd ? 0.5 : -0.5;
    final lift = i.isOdd ? 0.012 * hh : 0.0;
    h.rope(
      [
        h.drape(a, 0.62, 0.035 * hh + lift),
        h.drape(a, math.max(0.02, end + 0.3), 0.078 * hh + lift),
        // The curl: out to one side, then back and off the body.
        h.drape(a + kick * 0.6, end + 0.12, 0.09 * hh + lift),
        h.drape(a - kick * 0.2, end - (i.isOdd ? 0.0 : 0.06), 0.13 * hh),
      ],
      [0.062 * hh, 0.064 * hh, 0.078 * hh, 0.062 * hh],
      i * 3,
    );
  }
}

/// A loc high-top: the sides and back clipped to a fade, a thick top of
/// short locs standing up and flopping out over it all round.
void buildLocTopHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.76, 0.76, 0.78, 0.8, 0.82, 0.83, 0.84, 0.83, 0.82, 0.8, 0.78, 0.76],
    0.035 * hh,
    topY: 1.2,
    shoulder: 0.96,
    shoulderY: 1.1,
  );
  final o = Vector3(0, s.chinY, 0);
  var lock = 0;
  // Rings of them, from the edge (flopping out and down) to the crown
  // (standing).
  for (final (count, r0, y0, r1, y1, turn) in const [
    (9, 0.36, 0.98, 0.56, 0.86, 0.0),
    (8, 0.3, 1.1, 0.5, 1.2, 0.4),
    (5, 0.14, 1.16, 0.24, 1.38, 0.2),
  ]) {
    for (var i = 0; i < count; i++) {
      final a = 2 * math.pi * (i + turn) / count;
      final sx = math.sin(a), sz = math.cos(a);
      // (Alternate ones shorter, each a little off its line.)
      final len = lock.isOdd ? 0.86 : 1.0;
      final root = Vector3(sx * r0, y0, sz * r0 * 1.05 - 0.02);
      final tip = Vector3(
        sx * (r0 + (r1 - r0) * len) + sz * 0.04,
        y0 + (y1 - y0) * len,
        sz * (r0 + (r1 - r0) * len) * 1.05 - 0.02 - sx * 0.04,
      );
      h.rope([o + root * hh, o + tip * hh], [0.07 * hh, 0.058 * hh], lock * 3);
      lock++;
    }
  }
}
