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
  /// the world), [radii] metres thick at each: three-sided, turning
  /// [twist] radians about itself from point to point, its end closed.
  /// [lock]: which of the hair picture's eight ropes it takes; it hangs
  /// as [hangs] says at each point's height. [vTo]: how far down the
  /// hanging half of the picture it reaches (a short braid that must
  /// keep the plaits the size they are on the scalp takes less of it).
  void rope(
    List<Vector3> path,
    List<double> radii,
    int lock, {
    double twist = 0.5,
    double vTo = 0.92,
  }) {
    final rings = <List<int>>[];
    for (var i = 0; i < path.length; i++) {
      final axis =
          (path[math.min(i + 1, path.length - 1)] - path[math.max(i - 1, 0)])
              .normalized();
      final (tan, n) = _frame(path[i], axis);
      final wt = hangs((path[i].y - s.chinY) / hh);
      rings.add([
        for (final a in [90.0, 210.0, 330.0])
          () {
            final t = a * math.pi / 180 + twist * i;
            return b.vert(
              path[i] +
                  n * (math.sin(t) * radii[i]) +
                  tan * (math.cos(t) * radii[i]),
              wt,
            );
          }(),
      ]);
    }
    final u0 = 0.02 + 0.12 * (lock % 8);
    // (Round the rope: lit side, shaded side, and the side to the head.)
    const us = [0.0, 0.05, 0.115, 0.0];
    for (var i = 0; i + 1 < rings.length; i++) {
      final v0 = 0.48 + (vTo - 0.48) * i / (rings.length - 1),
          v1 = 0.48 + (vTo - 0.48) * (i + 1) / (rings.length - 1);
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
  /// about [r] metres thick. No two are alike: each has its own
  /// thickness and length, leans its own way on the way down, tapers to
  /// its end, and some lie over their neighbours.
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
    double wild = 1,
    double taper = 0.62,
    double? twist,
    List<double>? scalp,
  }) {
    // ([wild]: how unlike each other they are (braids: neater, 0.3);
    // [taper]: how thick the end is beside the middle; [scalp]: the
    // hairline of the cap they grow from, per step: a loc that would
    // begin below it, by the face, grows from it instead, and hangs.)
    final rnd = math.Random(count * 31 + lock * 7 + 5);
    final step = (to - from) / count;
    for (var i = 0; i < count; i++) {
      // (Gathered in twos and threes, not evenly spaced.)
      final a = from + step * (i + 0.5 + (rnd.nextDouble() - 0.5) * 0.7 * wild);
      final rr = r * (1 + (rnd.nextDouble() * 0.52 - 0.24) * wild);
      final over = rnd.nextInt(3) == 0;
      final last =
          (hem?.call(a) ?? ys.last) +
          (i.isOdd ? zig : 0) +
          (rnd.nextDouble() - 0.4) * zig * 2;
      final lean = (rnd.nextDouble() - 0.5) * step * 1.1 * wild;
      final bend = (rnd.nextDouble() - 0.5) * step * 0.7 * wild;
      final n = ys.length;
      final root = scalp == null ? null : rootOn(scalp, a, ys.first);
      rope(
        [
          ?root,
          for (var k = 0; k < n; k++)
            drape(
              a + (k == 0 ? 0 : (k == n - 1 ? lean : bend + lean * 0.4)),
              k == n - 1 ? last : math.max(ys[k], last + 0.1),
              pads[k] +
                  (over ? 0.03 * hh : 0) +
                  (k == 0 ? 0 : rnd.nextDouble() * 0.02 * hh),
            ),
        ],
        [
          if (root != null) rr * 0.8,
          for (var k = 0; k < n; k++)
            rr * (k == 0 ? 0.85 : (k == n - 1 ? taper : 1)),
        ],
        lock + i * 3,
        twist: twist ?? 0.4 + rnd.nextDouble() * 0.5,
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

  /// Where a rope of hair at [angle] that would begin [y] head heights up
  /// grows from on the scalp: just above the hairline [edgeY] of the cap
  /// over it, on the head, if [y] is below that (by the face: it would
  /// float there); else null (it already begins under the cap).
  Vector3? rootOn(List<double> edgeY, double angle, double y) {
    final k = (angle % _n + _n) % _n, i = k.floor();
    final edge =
        edgeY[i % _n] + (edgeY[(i + 1) % _n] - edgeY[i % _n]) * (k - i);
    if (y >= edge + 0.02) return null;
    return onHead(around(angle, edge + 0.06, 0), 0.01 * hh);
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
  /// their way down. [crown]: the cap they hang over (its pad, shoulder
  /// and shoulderY as given to [dome]): the locks' first row then lies on
  /// the cap's shoulder instead of at `ys.first`, so they fall from the
  /// crown in one line and no ledge stands open round the cap.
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
    (double, double, double)? crown,
  }) {
    // (Just clear of the cap's facets between its corners.)
    Vector3 onCrown(double a, double pad) {
      final (capPad, shoulder, y) = crown!;
      final p = around(a, 0.72, capPad + 0.014 * hh + pad);
      return Vector3(p.x * shoulder, s.chinY + y * hh, p.z * shoulder);
    }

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
        final top = crown != null && i == 0;
        final l = top ? onCrown(a0, 0) : drape(a0 + sway, y, pad),
            r = top ? onCrown(a1, 0) : drape(a1 + sway, y, pad);
        final m = top
            ? onCrown(am, ridge * 0.5 * hh)
            : drape(am + sway, y, pad + ridge * hh);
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
  // A puff: a fat lobe of hair swelling out from the head to a blunt
  // end, solid (three-sided, a ridge down its back and an under side in
  // shade), so it has body from every side and never shows as a flat
  // card seen on edge.
  void puff(Vector3 root, Vector3 tip, double w, {double out = 0.12}) {
    for (final m in [1.0, -1.0]) {
      if (m < 0 && root.x == 0 && tip.x == 0) continue;
      final a = Vector3(root.x * m, root.y, root.z);
      final t = Vector3(tip.x * m, tip.y, tip.z);
      final mid = a + (t - a) * 0.64;
      final push = Vector3(mid.x, (mid.y - 0.6) * 0.8, mid.z);
      if (push.length > 0.01) push.normalize();
      // (Its end drawn in toward its widest: blunt, not a spike.)
      final pa = h._at(a),
          pm = h._at(mid + push * out),
          pt = h._at(mid + push * out + (t - mid) * 0.75);
      List<int> ring(Vector3 p, Vector3 axis, double wide, double thick) {
        final (tan, n) = h._frame(p, axis, level: true);
        return [
          b.vert(p - tan * (wide * hh / 2) - n * (thick * 0.35 * hh), _w),
          b.vert(p + n * (thick * 0.65 * hh), _w),
          b.vert(p + tan * (wide * hh / 2) - n * (thick * 0.35 * hh), _w),
        ];
      }

      final r0 = ring(pa, (pm - pa).normalized(), w * 0.7, w * 0.3);
      final r1 = ring(pm, (pt - pa).normalized(), w * 1.25, w * 0.62);
      final ti = b.vert(pt, _w);
      final u = 0.02 + 0.12 * (lock++ % 8);
      // (Its two sides, then the under side: the lock's shaded half.)
      final us = [u, u + 0.0575, u + 0.115, u + 0.0575];
      for (var i = 0; i < 3; i++) {
        final j = (i + 1) % 3;
        const v0 = 0.08, v1 = 0.56, v2 = 0.97;
        b.polyFacing(
          [r0[i], r0[j], r1[j], r1[i]],
          [
            h.tx(us[i], v0),
            h.tx(us[i + 1], v0),
            h.tx(us[i + 1], v1),
            h.tx(us[i], v1),
          ],
          (pa + pm) * 0.5,
        );
        b.polyFacing(
          [r1[i], r1[j], ti],
          [
            h.tx(us[i], v1),
            h.tx(us[i + 1], v1),
            h.tx((us[i] + us[i + 1]) / 2, v2),
          ],
          pm,
        );
      }
    }
  }

  // Teased up and out from the crown.
  puff(Vector3(0, 1.04, 0.02), Vector3(0.0, 1.4, -0.06), 0.52);
  puff(Vector3(0.2, 1.02, 0.04), Vector3(0.56, 1.3, 0.04), 0.48);
  puff(Vector3(0.32, 0.96, -0.08), Vector3(0.9, 0.96, -0.16), 0.52, out: 0.14);
  puff(Vector3(0.16, 1.0, -0.22), Vector3(0.44, 1.2, -0.6), 0.54);
  puff(Vector3(0, 1.0, -0.34), Vector3(0, 1.0, -0.8), 0.56);
  // The sides: full, then flicked out above the shoulders.
  puff(Vector3(0.38, 0.9, -0.04), Vector3(0.94, 0.36, -0.06), 0.56, out: 0.16);
  puff(Vector3(0.42, 0.66, -0.1), Vector3(0.92, -0.18, -0.14), 0.5);
  // The back, down between the shoulder blades.
  puff(Vector3(0.24, 0.84, -0.4), Vector3(0.56, -0.38, -0.78), 0.56, out: 0.14);
  puff(Vector3(0, 0.8, -0.44), Vector3(0, -0.52, -0.84), 0.6, out: 0.14);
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
    [0.99, 0.32, 0.1],
    [0.045 * hh, 0.1 * hh, 0.075 * hh],
    zig: 0.025,
    ridge: 0.035,
    crown: (0.05 * hh, 0.9, 0.99),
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
    [0.99, 0.0, -0.98],
    [0.04 * hh, 0.07 * hh, 0.05 * hh],
    hem: (a) => a.abs() > 2.4 ? -0.02 : (a.abs() > 1.4 ? -0.9 : -0.98),
    zig: 0.03,
    ridge: 0.03,
    u: 1,
    crown: (0.045 * hh, 0.9, 0.99),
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
  // (Round to the cheeks: the locks by the face are the mane's own.)
  h.curtain(
    -4.3,
    4.3,
    7,
    [1.0, 0.28, -0.06, -0.42, -0.8],
    [0.05 * hh, 0.11 * hh, 0.08 * hh, 0.1 * hh, 0.05 * hh],
    hem: (a) => a.abs() > 2.4 ? -0.04 : -0.8,
    zig: 0.07,
    ridge: 0.05,
    wave: 0.24,
    linedFrom: 2,
    u: 2,
    crown: (0.055 * hh, 0.92, 1.0),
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
  /// heights) out and up over the crown to [topY]. [lumps]: how far its
  /// points stand in and out of the round, each its own way (a share of
  /// their distance from the head's axis): soft clumps, not a turned
  /// shape. [swell]: how far out each of its five rings stands, bottom
  /// to top, beside [pad] (less at the bottom: drawn in under itself, a
  /// ball rather than a bell).
  void ball(
    List<double> edgeY,
    double pad, {
    double topY = 1.3,
    double lumps = 0,
    List<double> swell = const [0.7, 1, 1, 1, 1],
  }) {
    // (Each ring: how far up from the edge to the top.)
    const levels = [0.0, 0.22, 0.5, 0.76, 0.93];
    final ringsAt = [
      for (final (i, t) in levels.indexed)
        [
          for (var k = 0; k < _n; k++)
            () {
              final y = edgeY[k] + (topY - edgeY[k]) * t;
              final p = around(k.toDouble(), math.min(y, 1.0), pad * swell[i]);
              // (Above the skull the ball closes in over the crown.)
              final up = y <= 0.9 ? 0.0 : (y - 0.9) / (topY - 0.9);
              final rnd = math.Random(k * 31 + (t * 100).round() * 7 + 3);
              final close =
                  math.sqrt(1 - up * up) *
                  (1 + lumps * (rnd.nextDouble() * 2 - 1));
              return Vector3(
                p.x * close,
                s.chinY + (y + lumps * 0.6 * (rnd.nextDouble() - 0.5)) * hh,
                p.z * close,
              );
            }(),
        ],
    ];
    final under = [
      for (var k = 0; k < _n; k++)
        b.vert(
          tuck(around(k.toDouble(), edgeY[k] + 0.05, 0.01 * hh), ringsAt[0][k]),
          _w,
        ),
    ];
    final rings = [
      for (final ring in ringsAt) [for (final p in ring) b.vert(p, _w)],
    ];
    seal(under, v: 0.94);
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

// The pompadour's roll in profile at [x] across the head ([e]: 0 in the
// middle to 1 at its sides, [m]: 1 - e): up off the hairline, forward
// and round over the top, back down onto the crown.
List<Vector3> _pompRoll(double x, double e, double m) => [
  Vector3(x, 0.84 - e * 0.02, 0.42 - e * 0.1),
  Vector3(x * 1.04, 1.01, 0.55 - e * 0.1),
  Vector3(x * 1.04, 1.17 + m * 0.05, 0.5 - e * 0.1),
  Vector3(x * 1.0, 1.24 + m * 0.08, 0.3 - e * 0.06),
  Vector3(x * 0.95, 1.2 + m * 0.05, 0.04),
  Vector3(x * 0.9, 1.07 - e * 0.05, -0.2),
];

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
        return _pompRoll(x, e, m);
      }(),
  ]);
  // (Its sides: the roll is solid, seen from beside.)
  for (final x in [-0.33, 0.33]) {
    h.wall([
      Vector3(x * 0.96, 0.94, 0.1),
      for (final p in _pompRoll(x, 1, 0)) Vector3(p.x * 1.02, p.y, p.z),
    ], u: x > 0 ? 0.38 : 0.62);
  }
  // Back over the crown.
  // (Lying on the cap: nothing shows through under it from the side.)
  h.strand(
    Vector3(0, 1.12, 0.0),
    Vector3(0, 1.03, -0.3),
    Vector3(0, 0.84, -0.5),
    0.5,
    0.56,
    0.44,
    ridge: 0.07,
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
    lumps: 0.055,
    swell: const [0.42, 0.9, 1.08, 1.0, 1.0],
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

extension _Shaped on _Hair {
  /// Hair cut to a shape standing on the head: from the hairline
  /// ([edgeY] per step) up through [levels] (each: head heights above
  /// the chin, and how wide beside the head's widest), closed over with
  /// a lid [cap] head heights higher at its middle (0: flat). [lean]:
  /// how far forward it goes for each head height it rises; [knots]:
  /// how far every other point of its outline stands out.
  void tower(
    List<double> edgeY,
    double pad,
    List<(double, double)> levels, {
    double cap = 0,
    double lean = 0,
    double square = 0.2,
    double knots = 0,
  }) {
    Vector3 at(int k, double y, double scale) {
      // ([knots]: every other point stands out, for an outline of
      // coils and not a smooth turned shape.)
      final p = around(
        k.toDouble(),
        0.74,
        pad + (k.isOdd ? knots * hh : 0),
        square: square,
      );
      return Vector3(
        p.x * scale,
        s.chinY + y * hh,
        p.z * scale + lean * (y - 0.8) * hh,
      );
    }

    final (y0, scale0) = levels.first;
    final rings = [
      [
        for (var k = 0; k < _n; k++)
          b.vert(
            tuck(around(k.toDouble(), edgeY[k], pad), at(k, y0, scale0)),
            _w,
          ),
      ],
      for (final (y, scale) in levels)
        [for (var k = 0; k < _n; k++) b.vert(at(k, y, scale), _w)],
    ];
    seal(rings.first, v: 0.86);
    final (topY, topScale) = levels.last;
    final mid = at(0, topY + cap, 0)..x = 0;
    final top = b.vert(mid + Vector3(0, 0, -0.03 * hh * topScale), _w);
    // (The picture: lit at its top, the lid; shade at the hairline.)
    double v(int i) => 0.9 - 0.76 * i / (rings.length - 1);
    for (var k = 0; k < _n; k++) {
      final k1 = (k + 1) % _n;
      final u0 = k / _n, u1 = (k + 1) / _n;
      for (var i = 0; i + 1 < rings.length; i++) {
        b.polyFacing(
          [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]],
          [tx(u0, v(i)), tx(u1, v(i)), tx(u1, v(i + 1)), tx(u0, v(i + 1))],
          centre + Vector3(0, 0.2 * hh, 0),
        );
      }
      b.polyFacing(
        [rings.last[k], rings.last[k1], top],
        [tx(u0, 0.12), tx(u1, 0.12), tx((u0 + u1) / 2, 0.02)],
        centre,
      );
    }
  }
}

// (Where a top on a fade begins: low enough at the sides and back to
// grow out of the clipped hair, not sit on it like a hat.)
const _fadeEdge = [
  0.6,
  0.6,
  0.63,
  0.69,
  0.77,
  0.82,
  0.83,
  0.82,
  0.77,
  0.69,
  0.63,
  0.6,
];

/// 360 waves: a close crop brushed into ripples round the crown, the
/// sides and back faded.
void buildWavesHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.4, 0.42, 0.5, 0.62, 0.76, 0.82, 0.83, 0.82, 0.76, 0.62, 0.5, 0.42],
    0.018 * hh,
    topY: 1.05,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
}

/// A flat top on a fade: picked out and cut level across the top,
/// square at the corners, the sides clipped.
void buildFlatTopHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.tower(
    _fadeEdge,
    0.018 * hh,
    [(0.92, 1.0), (1.2, 1.07)],
    square: 0.5,
    lean: 0.04,
  );
}

/// A high-top fade with a sponge-curl top: a tall rounded top of short
/// coils, fuller at the front, over clipped sides.
void buildSpongeTopHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.tower(
    _fadeEdge,
    0.02 * hh,
    [(0.92, 1.02), (1.14, 1.13), (1.32, 0.92)],
    cap: 0.07,
    lean: 0.16,
    knots: 0.035,
  );
}

/// A TWA (a teeny-weeny afro): tight curls a few centimetres long,
/// rounded close to the head all over.
void buildTwaHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.ball(
    [0.34, 0.34, 0.38, 0.5, 0.72, 0.81, 0.83, 0.81, 0.72, 0.5, 0.38, 0.34],
    0.09 * hh,
    topY: 1.15,
  );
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
/// round the back, one by each cheek; a few of them loose, swinging
/// from under the others ([longLocMovers]).
void buildLongLocsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_locScalp, 0.04 * hh, topY: 1.07, shoulder: 0.9, shoulderY: 0.99);
  h.locs(
    -4.5,
    4.5,
    9,
    [0.62, 0.0, -0.78],
    [0.035 * hh, 0.075 * hh, 0.055 * hh],
    0.078 * hh,
    hem: (a) => a.abs() > 2.6 ? -0.02 : (a.abs() > 1.6 ? -0.6 : -0.78),
    scalp: _locScalp,
  );
}

/// The loose locs of long hair: each hangs from behind the head, lags
/// when the head moves, swings and settles.
List<FacetMover> _looseLocs(
  FacetSpec s,
  List<(double angle, double end, double thick)> which, {
  double taper = 0.62,
  double twist = 0.7,
}) {
  final hh = s.head.height;
  return [
    for (final (i, (a, end, thick)) in which.indexed)
      () {
        final h0 = _Hair(FacetBuilder(Tex.page.toDouble()), s);
        final pivot = h0.around(a, 0.5, 0.05 * hh);
        final tip = h0.drape(a * 0.9, end, 0.1 * hh);
        final axis = tip - pivot;
        return FacetMover(
          name: 'loc$i',
          pivot: pivot,
          axis: axis.normalized(),
          kind: MoverKind.hang,
          rate: 0.8 + (i % 3) * 0.12,
          length: axis.length,
          phase: i * 0.27,
          build: (b) => _Hair(b, s).rope(
            [
              pivot,
              (pivot + tip) * 0.5 + Vector3(a.sign * 0.02 * hh, 0, -0.03 * hh),
              tip,
            ],
            [thick * hh * 0.9, thick * hh, thick * hh * taper],
            i * 3 + 1,
            twist: twist,
          ),
        );
      }(),
  ];
}

List<FacetMover> longLocMovers(FacetSpec s) => _looseLocs(s, const [
  (-1.7, -0.58, 0.068),
  (0.2, -0.84, 0.076),
  (1.8, -0.66, 0.07),
]);

List<FacetMover> goddessLocMovers(FacetSpec s) => _looseLocs(s, const [
  (-1.4, -0.7, 0.072),
  (0.2, -0.8, 0.066),
  (1.5, -0.62, 0.076),
]);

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
      [0.05 * hh, (0.052 + 0.006 * (i % 3)) * hh, 0.04 * hh],
      i * 3 + 1,
      twist: 0.5 + 0.15 * i,
    );
  }
}

/// Goddess locs: long locs parted to one side, their ends left out in
/// loose curls that kick out from the back and the shoulders.
void buildGoddessLocsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_locScalp, 0.04 * hh, topY: 1.07, shoulder: 0.9, shoulderY: 0.99);
  const n = 6;
  final rnd = math.Random(53);
  for (var i = 0; i < n; i++) {
    final a = -4.4 + 8.8 * (i + 0.5 + (rnd.nextDouble() - 0.5) * 0.6) / n;
    // (By the cheeks to the collar; behind, down the back.)
    final front = a.abs() > 2.6;
    final end =
        (front ? -0.04 : (a.abs() > 1.6 ? -0.5 : -0.66)) +
        (rnd.nextDouble() - 0.5) * 0.1;
    final kick = i.isOdd ? 0.5 : -0.5;
    final lift = rnd.nextDouble() * 0.03 * hh;
    final rr = (0.062 + rnd.nextDouble() * 0.022) * hh;
    final root = h.rootOn(_locScalp, a, 0.62);
    h.rope(
      [
        ?root,
        h.drape(a, 0.62, 0.035 * hh + lift),
        h.drape(
          a + (rnd.nextDouble() - 0.5) * 0.3,
          math.max(0.02, end + 0.3),
          0.078 * hh + lift,
        ),
        // The curl: out to one side, then back and off the body.
        h.drape(a + kick * 0.6, end + 0.12, 0.09 * hh + lift),
        h.drape(a - kick * 0.2, end - (i.isOdd ? 0.0 : 0.06), 0.13 * hh),
      ],
      [if (root != null) rr * 0.8, rr * 0.9, rr, rr * 1.2, rr * 0.8],
      i * 3,
      twist: 0.6,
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
      final len = (lock.isOdd ? 0.8 : 1.0) + (lock * 7 % 5) * 0.06;
      final thick = 0.058 + (lock * 5 % 4) * 0.007;
      final root = Vector3(sx * r0, y0, sz * r0 * 1.05 - 0.02);
      final tip = Vector3(
        sx * (r0 + (r1 - r0) * len) + sz * 0.04,
        y0 + (y1 - y0) * len,
        sz * (r0 + (r1 - r0) * len) * 1.05 - 0.02 - sx * 0.04,
      );
      h.rope(
        [o + root * hh, o + tip * hh],
        [thick * hh, thick * 0.72 * hh],
        lock * 3,
        twist: 0.9,
      );
      lock++;
    }
  }
}

extension _Braided on _Hair {
  /// Hair braided flat to the scalp in rows from the forehead back to
  /// the nape (cornrows): strips over the whole skull side by side,
  /// down to the hairline ([edgeY] per step), each taking one rope of
  /// the hair picture's cap (its top 0.44). Gives where each row ends
  /// at the hairline, for braids that hang on from them.
  List<_RowEnd> rows(List<double> edgeY, double pad, {double topY = 1.06}) {
    double edge(double a) {
      final k = (a % _n + _n) % _n, i = k.floor();
      return edgeY[i % _n] + (edgeY[(i + 1) % _n] - edgeY[i % _n]) * (k - i);
    }

    // A point of the skull by its direction from the head's middle: a
    // boxy dome over the widest ring, straight walls below it.
    (double, double) where(double phi, double theta) {
      final dx = math.sin(phi),
          dy = math.cos(phi) * math.cos(theta),
          dz = math.cos(phi) * math.sin(theta);
      final a = math.atan2(dx, -dz) * _n / (2 * math.pi);
      if (dy < 0) return (a, 0.72 + dy * 0.72);
      final rho = math.sqrt(1 - dy * dy);
      return (
        a,
        0.72 + (topY - 0.72) * math.pow(1 - math.pow(rho, 4), 0.25).toDouble(),
      );
    }

    Vector3 at(double a, double y) {
      if (y <= 0.72) return around(a, y, pad);
      final t = (y - 0.72) / (topY - 0.72);
      final rho = math.pow(1 - math.pow(t, 4), 0.25).toDouble();
      final p = around(a, 0.72, pad);
      return Vector3(p.x * rho, s.chinY + y * hh, p.z * rho - 0.02 * hh * t);
    }

    const steps = 6;
    const phis = [-82.0, -66, -44, -22, 0, 22, 44, 66, 82];
    final cols = <List<(double, double)>>[];
    for (final deg in phis) {
      final phi = deg * math.pi / 180;
      // From over the head, forward and back to the hairline.
      double reach(double dir) {
        var t = 0.0;
        while (t < 3.1) {
          final (a, y) = where(phi, (t + 0.04) * dir);
          if (y < edge(a)) break;
          t += 0.04;
        }
        return t * dir;
      }

      final t0 = reach(1), t1 = reach(-1);
      cols.add([
        for (var r = 0; r < steps; r++)
          where(phi, t0 + (t1 - t0) * r / (steps - 1)),
      ]);
    }
    // (The last strip each side: down to the hairline over the ear.)
    final pts = [
      [for (final (a, _) in cols.first) at(a, edge(a))],
      for (final col in cols) [for (final (a, y) in col) at(a, y)],
      [for (final (a, _) in cols.last) at(a, edge(a))],
    ];
    // (Its edge, the hairline all round, lies on the head.)
    final last = pts.length - 1;
    final grid = [
      for (var c = 0; c <= last; c++)
        [
          for (var r = 0; r < steps; r++)
            b.vert(
              c == 0 || c == last
                  ? tuck(pts[c][r], pts[c == 0 ? 1 : last - 1][r])
                  : (r == 0 || r == steps - 1
                        ? tuck(pts[c][r], pts[c][r == 0 ? 1 : steps - 2])
                        : pts[c][r]),
              _w,
            ),
        ],
    ];
    // (Under the bulge of the back of the skull the nape's edge cannot
    // come all the way down: closed beneath.)
    seal([for (final col in grid) col.last], v: 0.4, closed: false);
    final ends = <_RowEnd>[];
    for (var c = 0; c + 1 < grid.length; c++) {
      final lock = (c + 7) % 8;
      final u0 = 0.02 + 0.12 * lock, u1 = u0 + 0.12;
      // (The row's middle line: how long it is over the head, and where
      // it meets the hairline.)
      Vector3 mid(int r) => (pts[c][r] + pts[c + 1][r]) * 0.5;
      var length = 0.0;
      for (var r = 0; r + 1 < steps; r++) {
        length += (mid(r + 1) - mid(r)).length;
      }
      final end = mid(steps - 1);
      ends.add((
        at: end,
        before: mid(steps - 2),
        across: pts[c + 1][steps - 1] - pts[c][steps - 1],
        angle: math.atan2(end.x, -end.z) * _n / (2 * math.pi),
        lock: lock,
        length: length,
      ));
      for (var r = 0; r + 1 < steps; r++) {
        final v0 = 0.02 + 0.42 * r / (steps - 1),
            v1 = 0.02 + 0.42 * (r + 1) / (steps - 1);
        b.polyFacing(
          [grid[c][r], grid[c + 1][r], grid[c + 1][r + 1], grid[c][r + 1]],
          [tx(u0, v0), tx(u1, v0), tx(u1, v1), tx(u0, v1)],
          centre,
        );
      }
    }
    return ends;
  }
}

/// Where a cornrow ends at the hairline ([at], with [before] the point
/// a step up the row), its width there ([across]: from its edge where
/// the picture's rope begins to the other), its angle round the head
/// (0 at the back, as `_Hair.around`), which of the picture's ropes it
/// takes and how long it runs over the head (metres).
typedef _RowEnd = ({
  Vector3 at,
  Vector3 before,
  Vector3 across,
  double angle,
  int lock,
  double length,
});

// (The hairline all round, for hair that lies on the scalp.)
const _scalpEdge = [
  0.4,
  0.42,
  0.5,
  0.62,
  0.76,
  0.82,
  0.83,
  0.82,
  0.76,
  0.62,
  0.5,
  0.42,
];

/// Cornrows: braided to the scalp in straight rows from the forehead
/// back, their ends hanging in short braids at the nape: each row round
/// the back goes on off the head as its own braid, the row's plait
/// carried on down it (the same strip of the picture at the same size,
/// as wide as the plait is on the scalp, the partings' width between
/// one braid and the next), hanging straight.
void buildCornrowsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  final rnd = math.Random(41);
  // (The plait's share of a row: the rest is the partings beside it.)
  const plait = 0.76;
  for (final row in h.rows(_scalpEdge, 0.022 * hh)) {
    // (The rows over the ears end there, braided in.)
    if (row.angle.abs() > 2.3) continue;
    // (The outer ones, behind the ears, a little shorter.)
    final endY =
        s.chinY +
        (0.02 + 0.05 * row.angle.abs() + (rnd.nextDouble() - 0.5) * 0.1) * hh;
    final out = Vector3(row.at.x, 0, row.at.z - s.headZ)..normalize();
    final half = row.across * (plait / 2);
    final rise = row.across.length * plait * 0.42;
    // Three corners across: the plait's edges and a ridge down its
    // middle, where its strands cross.
    List<int> ring(Vector3 p, double wide, double ridge) => [
      b.vert(p - half * wide, _w),
      b.vert(p + out * (rise * ridge), _w),
      b.vert(p + half * wide, _w),
    ];
    // From a little up the row, over the hairline, straight down and a
    // little out from the neck, narrowing to a blunt end: the gaps
    // between them open downward.
    final root = row.before + (row.at - row.before) * 0.5;
    final lip = row.at + out * (0.012 * hh);
    final low = Vector3(lip.x, endY + 0.07 * hh, lip.z) + out * (0.03 * hh);
    final tipAt = Vector3(low.x, endY, low.z) + out * (rise * 0.3);
    final rings = [ring(root, 1, 0.25), ring(lip, 1, 1), ring(low, 0.7, 0.8)];
    final tip = b.vert(tipAt, _w);
    // The picture: the row's own rope, on down from where the row ends
    // (0.44), as many plaits to the metre as on the scalp.
    final u0 = 0.02 + 0.12 * (row.lock + (1 - plait) / 2),
        u1 = u0 + 0.12 * plait,
        uc = (u0 + u1) / 2;
    final rate = 0.42 / row.length;
    double v(Vector3 p) =>
        math.min(0.44 + (row.at.y - p.y) * rate, 0.97).clamp(0.3, 0.97);
    final vs = [v(root), 0.44, v(low), v(tipAt)];
    final us = [u0, uc, u1];
    for (var i = 0; i < 2; i++) {
      final inside = (b.pos(rings[i][0]) + b.pos(rings[i + 1][2])) * 0.5;
      for (var k = 0; k < 2; k++) {
        b.polyFacing(
          [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]],
          [
            h.tx(us[k], vs[i]),
            h.tx(us[k + 1], vs[i]),
            h.tx(us[k + 1], vs[i + 1]),
            h.tx(us[k], vs[i + 1]),
          ],
          inside - out * (0.02 * hh),
        );
      }
    }
    for (var k = 0; k < 2; k++) {
      b.polyFacing(
        [rings[2][k], rings[2][k + 1], tip],
        [h.tx(us[k], vs[2]), h.tx(us[k + 1], vs[2]), h.tx(uc, vs[3])],
        low - out * (0.02 * hh),
      );
    }
    // (Its side to the neck: the deep shade between the ropes.)
    final gap = h.tx(0.02 + 0.12 * row.lock + 0.002, 0.7);
    b.polyFacing(
      [rings[1][0], rings[1][2], rings[2][2], tip, rings[2][0]],
      [gap, gap, gap, gap, gap],
      lip + out * hh,
    );
  }
}

/// Zigzag cornrows: the rows' partings cut in zigzags, braided to the
/// nape and tucked in there.
void buildZigzagRowsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  h.rows(_scalpEdge, 0.022 * s.head.height);
}

/// Box braids: the scalp parted into squares, a long even braid from
/// each, parted in the middle, to the middle of the back; a few of them
/// loose ([boxBraidMovers]).
void buildBoxBraidsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_locScalp, 0.035 * hh, topY: 1.065, shoulder: 0.9, shoulderY: 0.985);
  h.locs(
    -4.4,
    4.4,
    9,
    [0.62, 0.0, -0.95],
    [0.03 * hh, 0.07 * hh, 0.05 * hh],
    0.068 * hh,
    hem: (a) => a.abs() > 2.6 ? -0.1 : (a.abs() > 1.6 ? -0.8 : -0.98),
    zig: 0.03,
    wild: 0.4,
    taper: 0.85,
    twist: 0,
    scalp: _locScalp,
  );
}

List<FacetMover> boxBraidMovers(FacetSpec s) => _looseLocs(
  s,
  const [(-1.6, -0.84, 0.066), (0.1, -1.0, 0.066), (1.7, -0.9, 0.066)],
  taper: 0.85,
  twist: 0,
);

/// Two-strand twists on a fade: twists a hand long from the crown,
/// lying out over the top and hanging over the clipped sides all round.
void buildTwistFadeHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(_fadeEdge, 0.04 * hh, topY: 1.1, shoulder: 0.92, shoulderY: 1.0);
  final rnd = math.Random(87);
  const n = 20;
  for (var i = 0; i < n; i++) {
    final a = _n * (i + 0.5 + (rnd.nextDouble() - 0.5) * 0.5) / n;
    // (Longest over the forehead, shorter round the back.)
    final front = (1 - (a - 6).abs() / 6).clamp(0.0, 1.0);
    final end = 0.74 - 0.1 * front + (rnd.nextDouble() - 0.5) * 0.12;
    final r = (0.05 + rnd.nextDouble() * 0.014) * hh;
    final root = h.around(a, 0.74, 0.03 * hh);
    final lean = (rnd.nextDouble() - 0.5) * 0.5;
    h.rope(
      [
        Vector3(root.x * 0.86, s.chinY + 1.01 * hh, root.z * 0.86),
        h.around(a + lean, end, 0.075 * hh + rnd.nextDouble() * 0.03 * hh),
      ],
      [r, r * 0.8],
      i * 3,
      twist: 0.8,
    );
  }
}

/// Free-form twists: short ones standing out from the head every way,
/// no two the same length, each coming to a point.
void buildSpikyTwistsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.44, 0.46, 0.52, 0.64, 0.77, 0.82, 0.83, 0.82, 0.77, 0.64, 0.52, 0.46],
    0.04 * hh,
    topY: 1.09,
    shoulder: 0.9,
    shoulderY: 1.0,
  );
  final rnd = math.Random(23);
  var lock = 0;
  // Rings of them from the hairline to the crown.
  for (final (count, y, scale, up) in const [
    (9, 0.74, 1.0, 0.25),
    (8, 0.94, 0.88, 0.8),
    (5, 1.05, 0.45, 2.2),
  ]) {
    for (var i = 0; i < count; i++) {
      final a = _n * (i + 0.5 * (lock % 2) + rnd.nextDouble() * 0.5) / count;
      // (None over the face: the lowest ring keeps to the sides and
      // the back.)
      if (y < 0.8 && (a % _n - 6).abs() < 1.6) {
        lock++;
        continue;
      }
      final p = h.around(a, 0.74, 0.02 * hh);
      final root = Vector3(p.x * scale, s.chinY + y * hh, p.z * scale);
      final out = Vector3(
        p.x + (rnd.nextDouble() - 0.5) * 0.3 * hh,
        (up + (rnd.nextDouble() - 0.5) * 0.5) * p.length,
        p.z + (rnd.nextDouble() - 0.5) * 0.3 * hh,
      ).normalized();
      final len = (0.15 + rnd.nextDouble() * 0.13) * hh;
      final r = (0.07 + rnd.nextDouble() * 0.016) * hh;
      h.rope([root, root + out * len], [r, r * 0.55], lock * 3, twist: 1.0);
      lock++;
    }
  }
}

const _shortEdge = [
  0.4,
  0.42,
  0.52,
  0.62,
  0.74,
  0.8,
  0.82,
  0.8,
  0.74,
  0.62,
  0.52,
  0.42,
];

/// 90s curtains: short at the back and sides, the top grown long,
/// parted in the middle and falling in two flops either side of the
/// eyes.
void buildCurtainsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  final pad = 0.04 * hh;
  final edge = h.dome(
    _shortEdge,
    pad,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  h.hang(edge, const [
    _Clump(0.28, flare: 0.02),
    _Clump(0.32, flare: 0.03, shift: 0.2),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    _Clump(0.32, flare: 0.03, shift: -0.2),
  ], pad);
  // The curtains: from the parting out and down past the brows, the
  // ends swinging in toward the cheeks.
  h.strands(
    Vector3(0.03, 1.08, 0.16),
    Vector3(0.3, 0.9, 0.5),
    Vector3(0.4, 0.5, 0.46),
    0.2,
    0.34,
    0.2,
    ridge: 0.06,
    u: 0.02,
  );
  h.strands(
    Vector3(0.05, 1.085, 0.02),
    Vector3(0.44, 0.96, 0.28),
    Vector3(0.56, 0.52, 0.24),
    0.26,
    0.36,
    0.2,
    ridge: 0.06,
    u: 0.26,
  );
  // Over the crown and behind the ears.
  h.strands(
    Vector3(0.05, 1.08, -0.14),
    Vector3(0.42, 0.98, -0.2),
    Vector3(0.52, 0.62, -0.24),
    0.3,
    0.36,
    0.26,
    ridge: 0.04,
    u: 0.14,
  );
  h.leaf(Vector3(0, 1.07, -0.26), Vector3(0, 0.5, -0.62), 0.5, u: 0.38);
}

/// A man bun: everything pulled back smooth to a knot high on the back
/// of the head, a strand loose by each temple.
void buildManBunHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.6, 0.76, 0.83, 0.85, 0.83, 0.76, 0.6, 0.46, 0.38],
    0.035 * hh,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
  // The knot, and the band it is tied with.
  h.tail(
    [
      Vector3(0, 0.94, -0.36),
      Vector3(0, 1.02, -0.48),
      Vector3(0, 1.09, -0.6),
      Vector3(0, 1.1, -0.7),
    ],
    [0.09, 0.17, 0.165, 0.07],
    sides: 6,
  );
  h.tail(
    [Vector3(0, 0.95, -0.37), Vector3(0, 0.99, -0.43)],
    [0.115, 0.125],
    band: true,
  );
  h.strands(
    Vector3(0.36, 0.93, 0.16),
    Vector3(0.5, 0.66, 0.26),
    Vector3(0.46, 0.38, 0.28),
    0.08,
    0.1,
    0.05,
    ridge: 0.03,
    u: 0.38,
  );
}

/// A shaggy surfer mop: sun-bleached layers to the jaw and the collar,
/// salt-stiff and flicking out, a long fringe pushed to one side.
void buildSurferHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.6, 0.74, 0.8, 0.82, 0.8, 0.74, 0.6, 0.52, 0.5],
    0.05 * hh,
    topY: 1.09,
    shoulder: 0.9,
    shoulderY: 1.0,
  );
  h.curtain(
    -4.3,
    4.3,
    9,
    [1.0, 0.34, 0.0],
    [0.05 * hh, 0.1 * hh, 0.13 * hh],
    hem: (a) => a.abs() > 3.3 ? 0.2 : (a.abs() > 1.8 ? 0.06 : -0.1),
    zig: 0.12,
    ridge: 0.05,
    wave: 0.22,
    linedFrom: 1,
    crown: (0.05 * hh, 0.9, 1.0),
  );
  // The fringe: long, raked across the brow to his left.
  h.leaf(Vector3(-0.3, 1.04, 0.1), Vector3(-0.5, 0.56, 0.3), 0.26, u: 0.5);
  h.leaf(Vector3(-0.18, 1.07, 0.18), Vector3(0.1, 0.6, 0.54), 0.34, u: 0.14);
  h.leaf(Vector3(-0.02, 1.07, 0.18), Vector3(0.34, 0.58, 0.46), 0.32, u: 0.26);
  h.leaf(Vector3(0.2, 1.05, 0.12), Vector3(0.52, 0.5, 0.26), 0.28, u: 0.38);
  h.spike(Vector3(0.1, 1.04, -0.1), Vector3(0.36, 1.2, -0.02), 0.12, u: 0.2);
  h.spike(Vector3(-0.16, 1.03, -0.2), Vector3(-0.4, 1.15, -0.34), 0.11, u: 0.6);
}

/// An emo side fringe: dyed flat, a long fringe swept right across one
/// eye from a deep side parting, choppy layers by the cheeks, the crown
/// teased up at the back.
void buildEmoHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  final pad = 0.045 * hh;
  final edge = h.dome(
    [0.36, 0.38, 0.44, 0.52, 0.7, 0.8, 0.82, 0.8, 0.7, 0.52, 0.44, 0.38],
    pad,
    topY: 1.08,
    shoulder: 0.9,
    shoulderY: 0.995,
    dark: true,
  );
  h.hang(edge, const [
    _Clump(0.16, flare: 0.04),
    _Clump(0.14, flare: 0.06, shift: 0.2),
    _Clump(0.2, flare: 0.05),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    _Clump(0.2, flare: 0.05),
    _Clump(0.14, flare: 0.06, shift: -0.2),
  ], pad);
  // The fringe: from the parting over his right brow, across the face
  // and down over the left eye to the cheek.
  h.strand(
    Vector3(-0.3, 1.05, 0.12),
    Vector3(-0.08, 0.78, 0.53),
    Vector3(0.22, 0.4, 0.53),
    0.22,
    0.3,
    0.2,
    ridge: 0.04,
    u: 0.02,
  );
  h.strand(
    Vector3(-0.2, 1.07, 0.1),
    Vector3(0.14, 0.76, 0.52),
    Vector3(0.4, 0.34, 0.45),
    0.24,
    0.32,
    0.18,
    ridge: 0.05,
    u: 0.26,
  );
  h.strand(
    Vector3(-0.06, 1.08, 0.04),
    Vector3(0.36, 0.8, 0.4),
    Vector3(0.56, 0.28, 0.24),
    0.24,
    0.3,
    0.16,
    ridge: 0.05,
    u: 0.5,
  );
  // The short side, and choppy layers down to the jaw.
  h.leaf(Vector3(-0.32, 1.03, 0.1), Vector3(-0.5, 0.5, 0.28), 0.26, u: 0.14);
  h.leaves(
    Vector3(0.36, 0.98, -0.06),
    Vector3(0.6, 0.14, -0.1),
    0.3,
    ridge: 0.05,
    bow: 0.05,
    u: 0.38,
  );
  // Teased up at the crown.
  h.spike(Vector3(0.1, 1.02, -0.2), Vector3(0.3, 1.24, -0.36), 0.15, u: 0.2);
  h.spike(
    Vector3(-0.14, 1.02, -0.22),
    Vector3(-0.36, 1.2, -0.42),
    0.14,
    u: 0.4,
  );
  h.spike(Vector3(0.0, 0.98, -0.34), Vector3(0.02, 1.12, -0.7), 0.15, u: 0.6);
}

extension _Crest on _Hair {
  /// A strip of hair along the middle of the head from the forehead
  /// back to the nape, and [count] spikes standing on it: [thin] how
  /// flat each is from side to side (1: round), [tall] how high, [fan]
  /// how far their feet run into each other.
  void crest(int count, double thin, double tall, double fan) {
    // The strip, lying on the scalp.
    const half = 0.13;
    final path = [
      for (final t in const [0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
        () {
          final a = (62 - 172 * t) * math.pi / 180;
          return Vector3(
            0,
            0.6 + 0.475 * math.cos(a),
            0.47 * math.sin(a) - 0.03,
          );
        }(),
    ];
    sweep([
      for (final x in [-half, 0.0, half])
        [for (final p in path) Vector3(x, p.y - (x == 0 ? 0 : 0.012), p.z)],
    ]);
    for (var i = 0; i < count; i++) {
      final t = (i + 0.5) / count;
      final a = (56 - 150 * t) * math.pi / 180;
      final dir = Vector3(0, math.cos(a), math.sin(a));
      final base = Vector3(0, 0.6 + 0.44 * dir.y, 0.44 * dir.z - 0.03);
      // (Tallest over the crown.)
      final len = tall * (0.7 + 0.3 * math.sin(math.pi * t));
      spike(base, base + dir * len, fan, u: 0.2 * (i % 4), flat: 1, thin: thin);
    }
  }
}

/// A mohawk: the sides shaved to stubble, a tall fan of hair down the
/// middle from the forehead to the nape.
void buildMohawkHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  _Hair(b, s).crest(8, 0.3, 0.46, 0.27);
}

/// Liberty spikes: the mohawk set into separate tall points.
void buildLibertySpikesHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  _Hair(b, s).crest(6, 0.7, 0.66, 0.1);
}

/// Bald, with the shadow of where the hair would grow.
void buildBaldHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  // (On the skull itself, round over the crown: a bald head, not the
  // block a cap of hair would be.)
  _Hair(b, s).skull(
    [0.3, 0.32, 0.46, 0.62, 0.76, 0.82, 0.83, 0.82, 0.76, 0.62, 0.46, 0.32],
    0.008 * s.head.height,
    topY: 1.04,
  );
}

/// A mop over the eyes: a thick bowl of hair, its fringe cut straight
/// across below the eyes, the sides and back to the jaw.
void buildMopHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.54, 0.6, 0.72, 0.8, 0.82, 0.8, 0.72, 0.6, 0.54, 0.5],
    0.07 * hh,
    topY: 1.12,
    shoulder: 0.92,
    shoulderY: 1.02,
  );
  h.curtain(
    -4.1,
    4.1,
    8,
    [0.74, 0.44, 0.16],
    [0.07 * hh, 0.13 * hh, 0.12 * hh],
    hem: (a) => a.abs() > 3.2 ? 0.24 : 0.14,
    zig: 0.05,
    ridge: 0.05,
    linedFrom: 1,
  );
  h.bangs(0.3, count: 5, width: 0.92, puff: 0.05);
}

/// 40s victory rolls: two big rolls of hair standing on the front of
/// the head either side of the parting, the rest waved to the
/// shoulders.
void buildVictoryRollsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.4, 0.4, 0.44, 0.56, 0.74, 0.82, 0.84, 0.82, 0.74, 0.56, 0.44, 0.4],
    0.045 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  for (final side in [1.0, -1.0]) {
    // (Each rolled in toward the parting, its coil facing forward.)
    // The coil is open at the front: a ring of hair, dark inside.
    // (Short: a roll on the front of the head, not a log along it.)
    final mouth = Vector3(side * 0.25, 1.06, 0.38);
    final next = Vector3(side * 0.27, 1.14, 0.24);
    h.tail(
      [
        mouth,
        next,
        Vector3(side * 0.28, 1.13, 0.08),
        Vector3(side * 0.25, 1.04, -0.06),
      ],
      [0.18, 0.205, 0.17, 0.08],
      sides: 6,
    );
    h.hollow(mouth, next, 0.18);
  }
  h.curtain(
    -4.0,
    4.0,
    6,
    [0.99, 0.24, -0.12],
    [0.05 * hh, 0.12 * hh, 0.16 * hh],
    hem: (a) => a.abs() > 3.0 ? 0.0 : -0.14,
    zig: 0.04,
    ridge: 0.05,
    wave: 0.3,
    linedFrom: 1,
    crown: (0.045 * hh, 0.9, 0.99),
  );
}

/// An XL high ponytail: tied on the very top of the head, the tail
/// standing up out of the tie and falling in a great arc to the hips;
/// a straight fringe.
void buildXlPonytailHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.72, 0.8, 0.82, 0.8, 0.72, 0.58, 0.46, 0.38],
    0.035 * hh,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
  h.tail(
    [
      Vector3(0, 1.02, -0.2),
      Vector3(0, 1.34, -0.34),
      Vector3(0, 1.42, -0.7),
      Vector3(0, 0.9, -1.0),
      Vector3(0, 0.1, -0.98),
      Vector3(0, -0.7, -0.86),
      Vector3(0, -1.25, -0.8),
    ],
    [0.1, 0.18, 0.27, 0.3, 0.27, 0.2, 0.09],
    sides: 6,
  );
  h.tail(
    [Vector3(0, 1.03, -0.2), Vector3(0, 1.16, -0.26)],
    [0.13, 0.14],
    band: true,
  );
  h.bangs(0.62, count: 4, width: 0.74);
  h.strands(
    Vector3(0.38, 0.92, 0.04),
    Vector3(0.52, 0.5, 0.16),
    Vector3(0.5, 0.06, 0.16),
    0.1,
    0.13,
    0.07,
    ridge: 0.03,
    u: 0.38,
  );
}

/// Blocky stepped hair: cut in hard tiers like a stack of boxes, widest
/// at the jaw, a block of fringe over the brow.
void buildSteppedHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  const levels = [
    (0.12, 1.46),
    (0.44, 1.46),
    (0.44, 1.28),
    (0.78, 1.28),
    (0.78, 1.13),
    (1.05, 1.13),
    (1.05, 0.82),
    (1.15, 0.82),
  ];
  // (Open over the face: there the tiers start at the brow, and keep
  // close.)
  double floor(int k) => switch ((k - 6).abs()) {
    0 || 1 => 0.8,
    2 => 0.52,
    _ => 0.0,
  };
  final rings = [
    for (final (y, scale) in levels)
      [
        for (var k = 0; k < _n; k++)
          () {
            final front = (k - 6).abs() <= 1;
            final p = h.around(k.toDouble(), 0.74, 0.03 * hh, square: 0.6);
            final sc = front ? math.min(scale, 1.16) : scale;
            return b.vert(
              Vector3(p.x * sc, s.chinY + math.max(y, floor(k)) * hh, p.z * sc),
              _w,
            );
          }(),
      ],
  ];
  final top = b.vert(Vector3(0, s.chinY + 1.15 * hh, -0.03 * hh), _w);
  // (The blocks are solid: an under side from the lowest edge in to the
  // head, in deep shade.)
  // (Beside the face it meets the head at the temples, not on the
  // cheeks.)
  final under = [
    for (final (k, i) in rings.first.indexed)
      () {
        final p = b.pos(i);
        final beside = (k - 6).abs() == 2;
        return b.vert(
          h.onHead(
            beside ? Vector3(p.x, p.y, s.headZ + (p.z - s.headZ) * 0.3) : p,
            0.006 * hh,
          ),
          _w,
        );
      }(),
  ];
  for (var k = 0; k < _n; k++) {
    final k1 = (k + 1) % _n;
    final u0 = k / _n, u1 = (k + 1) / _n;
    b.polyFacing(
      [rings.first[k], rings.first[k1], under[k1], under[k]],
      [h.tx(u0, 0.88), h.tx(u1, 0.88), h.tx(u1, 0.96), h.tx(u0, 0.96)],
      Vector3(0, (b.pos(rings.first[k]).y + b.pos(rings.first[k1]).y) / 2, 0) +
          Vector3(0, 0.6 * hh, s.headZ),
    );
    for (var i = 0; i + 1 < rings.length; i++) {
      // (Each tier's wall: lit at its top, shaded below; each ledge the
      // light on top of the next block.)
      final ledge = i.isOdd;
      final v0 = ledge ? 0.1 : 0.62, v1 = ledge ? 0.04 : 0.14;
      b.polyFacing(
        [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]],
        [h.tx(u0, v0), h.tx(u1, v0), h.tx(u1, v1), h.tx(u0, v1)],
        h.centre + Vector3(0, ledge ? -0.6 * hh : 0, 0),
      );
    }
    b.polyFacing(
      [rings.last[k], rings.last[k1], top],
      [h.tx(u0, 0.1), h.tx(u1, 0.1), h.tx((u0 + u1) / 2, 0.02)],
      h.centre,
    );
  }
}

/// Twin drills: two great ringlets wound tight as drills, hanging from
/// ribbons either side of the head; a straight fringe.
void buildTwinDrillsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.34, 0.36, 0.44, 0.56, 0.72, 0.8, 0.82, 0.8, 0.72, 0.56, 0.44, 0.36],
    0.04 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  for (final side in [1.0, -1.0]) {
    // (Each turn of the drill a bulge, narrowing to the point.)
    h.tail(
      [
        Vector3(side * 0.5, 0.82, -0.1),
        Vector3(side * 0.66, 0.6, -0.1),
        Vector3(side * 0.7, 0.3, -0.08),
        Vector3(side * 0.71, 0.02, -0.06),
        Vector3(side * 0.71, -0.26, -0.04),
        Vector3(side * 0.7, -0.52, -0.02),
      ],
      [0.09, 0.22, 0.13, 0.19, 0.11, 0.15],
    );
    h.tail(
      [Vector3(side * 0.48, 0.84, -0.1), Vector3(side * 0.56, 0.74, -0.1)],
      [0.11, 0.12],
      sides: 4,
      band: true,
    );
  }
  h.bangs(0.62, count: 4, width: 0.76);
}

extension _Trims on _Hair {
  /// The dark inside of a roll of hair open at [mouth] (head heights
  /// from the chin's centre; [next]: the roll's next point, [r] its
  /// radius there): a hollow going back into it.
  void hollow(Vector3 mouth, Vector3 next, double r, {int sides = 6}) {
    final a = _at(mouth), n = _at(next);
    final axis = (n - a).normalized();
    var side = axis.cross(Vector3(1, 0, 0));
    if (side.length < 0.2) side = axis.cross(Vector3(0, 0, 1));
    side.normalize();
    final up = side.cross(axis)..normalize();
    final ring = [
      for (var k = 0; k < sides; k++)
        () {
          final an = 2 * math.pi * (k + 0.5) / sides;
          return b.vert(
            a + side * (math.cos(an) * r * hh) + up * (math.sin(an) * r * hh),
            _w,
          );
        }(),
    ];
    final deep = b.vert(a + axis * (r * 1.1 * hh), _w);
    for (var k = 0; k < sides; k++) {
      // (The deep shade at the bottom of the picture.)
      b.polyFacing(
        [ring[k], ring[(k + 1) % sides], deep],
        [tx(0.3, 0.86), tx(0.4, 0.86), tx(0.35, 0.9)],
        a + axis * (3 * hh),
      );
    }
  }

  /// Where the picture keeps the three trim colours (clips, bobbles,
  /// scrunchies: [paintTrimHair]).
  (double, double) trim(int colour) => tx(0.008, 0.575 + 0.15 * (colour % 3));

  /// A bobble or scrunchie round a tail of hair from [from] to [to]
  /// (head heights from the chin's centre), [r] thick, in trim colour
  /// [colour].
  void bobble(Vector3 from, Vector3 to, double r, int colour) {
    final a = _at(from), z = _at(to);
    final axis = (z - a).normalized();
    var side = axis.cross(Vector3(1, 0, 0));
    if (side.length < 0.2) side = axis.cross(Vector3(0, 0, 1));
    side.normalize();
    final up = side.cross(axis)..normalize();
    final wt = hangs(from.y);
    List<int> ring(Vector3 c, double k) => [
      for (var i = 0; i < 5; i++)
        b.vert(
          c +
              side * (math.cos(2 * math.pi * i / 5) * r * k * hh) +
              up * (math.sin(2 * math.pi * i / 5) * r * k * hh),
          wt,
        ),
    ];
    final mid = (a + z) * 0.5;
    final rings = [ring(a, 1), ring(z, 1)];
    final t = trim(colour);
    for (var j = 0; j < 1; j++) {
      for (var i = 0; i < 5; i++) {
        final i1 = (i + 1) % 5;
        b.polyFacing(
          [rings[j][i], rings[j][i1], rings[j + 1][i1], rings[j + 1][i]],
          [t, t, t, t],
          mid,
        );
      }
    }
  }

  /// A hair clip lying on the hair at [at] (head heights from the chin's
  /// centre): a little bar [w] long and [h] across, in trim colour
  /// [colour], turned [turn] radians.
  void clip(Vector3 at, double w, double h, int colour, {double turn = 0}) {
    final p = _at(at);
    var n = p - centre;
    n.normalize();
    var across = Vector3(0, 1, 0).cross(n);
    if (across.length < 0.1) across = Vector3(1, 0, 0);
    across.normalize();
    final up = n.cross(across)..normalize();
    final u = across * math.cos(turn) + up * math.sin(turn),
        v = up * math.cos(turn) - across * math.sin(turn);
    final o = p + n * (0.012 * hh);
    final t = trim(colour);
    b.polyFacing(
      [
        b.vert(o - u * (w * hh / 2) - v * (h * hh / 2), _w),
        b.vert(o + u * (w * hh / 2) - v * (h * hh / 2), _w),
        b.vert(o + u * (w * hh / 2) + v * (h * hh / 2), _w),
        b.vert(o - u * (w * hh / 2) + v * (h * hh / 2), _w),
      ],
      [t, t, t, t],
      centre,
    );
  }
}

/// Space buns: two buns high on the head with their ends left spiking
/// out, bobbles round them, a choppy fringe and a long tendril by each
/// cheek.
void buildSpaceBunsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.74, 0.82, 0.84, 0.82, 0.74, 0.58, 0.46, 0.38],
    0.035 * hh,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    h.tail(
      [
        Vector3(side * 0.3, 1.0, -0.06),
        Vector3(side * 0.35, 1.09, -0.07),
        Vector3(side * 0.41, 1.21, -0.09),
        Vector3(side * 0.45, 1.29, -0.1),
      ],
      [0.1, 0.2, 0.2, 0.09],
      sides: 6,
    );
    h.bobble(
      Vector3(side * 0.3, 1.0, -0.06),
      Vector3(side * 0.33, 1.06, -0.07),
      0.13,
      i,
    );
    // The ends, spiking out of the bun.
    for (final (j, (dx, dy, dz)) in const [
      (0.32, 0.12, 0.08),
      (0.22, 0.2, -0.24),
    ].indexed) {
      h.spike(
        Vector3(side * 0.4, 1.2, -0.1),
        Vector3(side * (0.4 + dx), 1.2 + dy, -0.1 + dz),
        0.07,
        sides: 3,
        u: 0.2 * j,
      );
    }
  }
  h.leaf(Vector3(-0.2, 1.03, 0.16), Vector3(-0.38, 0.66, 0.42), 0.26, u: 0.5);
  h.leaf(Vector3(-0.04, 1.05, 0.2), Vector3(-0.12, 0.66, 0.52), 0.28, u: 0.14);
  h.leaf(Vector3(0.14, 1.05, 0.2), Vector3(0.16, 0.68, 0.52), 0.28, u: 0.26);
  h.leaf(Vector3(0.28, 1.02, 0.14), Vector3(0.4, 0.66, 0.4), 0.24, u: 0.38);
  h.strands(
    Vector3(0.38, 0.92, 0.08),
    Vector3(0.52, 0.5, 0.2),
    Vector3(0.5, 0.02, 0.2),
    0.09,
    0.11,
    0.05,
    ridge: 0.03,
    u: 0.02,
  );
  h.clip(Vector3(0.3, 0.9, 0.36), 0.16, 0.05, 2, turn: -0.5);
  h.clip(Vector3(-0.3, 0.9, 0.36), 0.16, 0.05, 2, turn: 0.5);
}

/// Pigtails with clips: parted in the middle, two bunches tied with
/// scrunchies behind the ears, the fringe pinned back each side with
/// a row of bright clips.
void buildPigtailsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.74, 0.82, 0.84, 0.82, 0.74, 0.58, 0.46, 0.38],
    0.035 * hh,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    h.tail(
      [
        Vector3(side * 0.46, 0.72, -0.2),
        Vector3(side * 0.64, 0.6, -0.22),
        Vector3(side * 0.72, 0.3, -0.2),
        Vector3(side * 0.7, -0.06, -0.16),
        Vector3(side * 0.64, -0.34, -0.12),
      ],
      [0.1, 0.17, 0.19, 0.15, 0.08],
    );
    h.bobble(
      Vector3(side * 0.47, 0.72, -0.2),
      Vector3(side * 0.56, 0.66, -0.21),
      0.15,
      i,
    );
    // The fringe, swept to the side and clipped down.
    h.leaf(
      Vector3(side * 0.04, 1.05, 0.2),
      Vector3(side * 0.4, 0.7, 0.42),
      0.3,
      u: 0.14 + 0.36 * i,
    );
    h.leaf(
      Vector3(side * 0.2, 1.03, 0.12),
      Vector3(side * 0.5, 0.6, 0.24),
      0.26,
      u: 0.26 + 0.24 * i,
    );
    h.clip(Vector3(side * 0.3, 0.86, 0.4), 0.15, 0.045, 2, turn: side * -0.6);
    h.clip(
      Vector3(side * 0.37, 0.78, 0.36),
      0.15,
      0.045,
      1 - i,
      turn: side * -0.6,
    );
  }
}

/// Ringlets: long corkscrew curls hanging all round to the shoulder
/// blades, a soft fringe.
void buildRingletsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  // (The cap comes down over the nape, behind the curls.)
  h.dome(
    [0.16, 0.18, 0.3, 0.52, 0.74, 0.82, 0.84, 0.82, 0.74, 0.52, 0.3, 0.18],
    0.045 * hh,
    topY: 1.08,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  final o = Vector3(0, s.chinY, 0);
  for (final (i, a) in const [-3.5, -1.9, -0.2, 1.6, 3.4].indexed) {
    final end = a.abs() > 3 ? -0.1 : -0.5 + 0.08 * (i % 2);
    const n = 5;
    h.tail(
      [
        for (var k = 0; k < n; k++)
          () {
            final y = 0.62 + (end - 0.62) * k / (n - 1);
            // (A corkscrew: a third of a turn at each point, round and
            // in and out; every other curl winds the other way.)
            final turn = 2 * math.pi * k / 3 * (i.isEven ? 1 : -1) + i;
            final p = h.drape(
              a + 0.2 * math.cos(turn),
              y,
              (0.1 + 0.02 * k + 0.07 * math.sin(turn)) * hh,
            );
            return (p - o) / hh;
          }(),
      ],
      [0.1, 0.12, 0.12, 0.12, 0.09],
      sides: 3,
    );
  }
  h.leaf(Vector3(-0.12, 1.05, 0.18), Vector3(-0.36, 0.64, 0.44), 0.3, u: 0.5);
  h.leaf(Vector3(0.1, 1.05, 0.18), Vector3(0.34, 0.64, 0.44), 0.3, u: 0.14);
  h.leaf(Vector3(0.0, 1.06, 0.2), Vector3(0.02, 0.72, 0.53), 0.22, u: 0.26);
}

/// A wild mane: long hair in ragged layers to the middle of the back,
/// thrown up in spikes at the crown, a jagged fringe into the eyes.
void buildWildManeHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.6, 0.74, 0.8, 0.82, 0.8, 0.74, 0.6, 0.52, 0.5],
    0.05 * hh,
    topY: 1.08,
    shoulder: 0.9,
    shoulderY: 1.0,
    dark: true,
  );
  h.curtain(
    -4.3,
    4.3,
    8,
    [0.72, 0.1, -0.72],
    [0.06 * hh, 0.15 * hh, 0.1 * hh],
    hem: (a) => a.abs() > 3.2 ? -0.06 : (a.abs() > 1.8 ? -0.5 : -0.78),
    zig: 0.2,
    ridge: 0.06,
    wave: 0.16,
    linedFrom: 1,
  );
  h.leaf(Vector3(-0.2, 1.04, 0.14), Vector3(-0.44, 0.5, 0.36), 0.24, u: 0.5);
  h.leaf(Vector3(-0.04, 1.06, 0.2), Vector3(-0.16, 0.46, 0.52), 0.26, u: 0.14);
  h.leaf(Vector3(0.12, 1.06, 0.2), Vector3(0.1, 0.56, 0.53), 0.24, u: 0.26);
  h.leaf(Vector3(0.26, 1.03, 0.14), Vector3(0.42, 0.44, 0.38), 0.26, u: 0.38);
  h.spike(Vector3(0.06, 1.0, 0.0), Vector3(0.3, 1.36, 0.1), 0.17);
  h.spike(
    Vector3(-0.2, 0.98, -0.06),
    Vector3(-0.54, 1.28, -0.12),
    0.17,
    u: 0.4,
  );
  h.spike(Vector3(0.1, 0.98, -0.24), Vector3(0.22, 1.32, -0.54), 0.18, u: 0.6);
  h.spike(Vector3(0.3, 0.92, -0.14), Vector3(0.74, 1.12, -0.26), 0.15, u: 0.2);
}

extension _Band on _Hair {
  /// A headband over the top of the head from ear to ear, [w] head
  /// heights wide, its middle [z] head heights forward of the crown, in
  /// trim colour [colour].
  void headband(double w, double z, int colour, {double pad = 0.03}) {
    const n = 8;
    final side = around(3, 0.72, 0).x + pad * hh;
    final t = trim(colour);
    // (It leans forward: from behind the ears up to [z] in front of the
    // crown. Its width runs across that lean, so it shows from the front.)
    final rise = Vector3(0, 0.42, z + 0.06);
    final across = Vector3(0, -rise.z * 0.8, rise.y).normalized();
    final rows = [
      for (var i = 0; i <= n; i++)
        () {
          final th = math.pi * 0.96 * (i / n - 0.5);
          final sx = math.sin(th), up = math.pow(math.cos(th), 0.5);
          final c = Vector3(
            sx.sign * math.pow(sx.abs(), 0.5) * side,
            s.chinY + (0.6 + rise.y * up + pad) * hh,
            (-0.06 + rise.z * up) * hh,
          );
          return [
            b.vert(c + across * (w * hh / 2), _w),
            b.vert(c - across * (w * hh / 2), _w),
          ];
        }(),
    ];
    for (var i = 0; i < n; i++) {
      b.polyFacing(
        [rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]],
        [t, t, t, t],
        centre,
      );
    }
  }
}

/// A short puffy 80s crop: blow-dried up and out into a soft round
/// helmet, cut close at the nape, the fringe feathered to one side.
void buildPuffCropHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.ball(
    [0.46, 0.46, 0.48, 0.52, 0.68, 0.84, 0.88, 0.84, 0.68, 0.52, 0.48, 0.46],
    0.13 * hh,
    topY: 1.25,
  );
  // The feathered fringe, flicked to the figure's left.
  h.leaf(Vector3(-0.2, 1.1, 0.3), Vector3(0.46, 0.74, 0.44), 0.34, u: 0.14);
  h.leaf(Vector3(-0.3, 1.04, 0.3), Vector3(0.14, 0.7, 0.58), 0.3, u: 0.38);
  h.leaf(Vector3(-0.34, 1.0, 0.26), Vector3(-0.44, 0.68, 0.42), 0.24, u: 0.62);
  // Wisps flicked out at the nape.
  h.leaf(Vector3(0.2, 0.52, -0.5), Vector3(0.34, 0.3, -0.66), 0.2, u: 0.26);
  h.leaf(Vector3(-0.2, 0.52, -0.5), Vector3(-0.34, 0.3, -0.66), 0.2, u: 0.5);
}

/// Long straight hair under a headband: combed back off the forehead,
/// falling flat and even to the middle of the back.
void buildHeadbandHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.6, 0.78, 0.88, 0.9, 0.88, 0.78, 0.6, 0.52, 0.5],
    0.04 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  h.curtain(
    -4.4,
    4.4,
    9,
    [0.74, 0.1, -0.7],
    [0.045 * hh, 0.1 * hh, 0.08 * hh],
    hem: (a) => a.abs() > 3 ? -0.34 : -0.72,
    zig: 0.02,
    ridge: 0.03,
    linedFrom: 1,
  );
  h.headband(0.17, 0.24, 0);
}

/// A big curly perm to the shoulders: tight curls widening all the way
/// down into a triangle, a curly fringe tumbling over the forehead.
void buildPermHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.6, 0.74, 0.8, 0.82, 0.8, 0.74, 0.6, 0.52, 0.5],
    0.12 * hh,
    topY: 1.3,
    shoulder: 0.8,
    shoulderY: 1.14,
  );
  h.curtain(
    -4.5,
    4.5,
    8,
    [0.8, 0.34, -0.1],
    [0.12 * hh, 0.3 * hh, 0.2 * hh],
    hem: (a) => a.abs() > 3.2 ? 0.02 : -0.14,
    zig: 0.05,
    ridge: 0.1,
    wave: 0.08,
    linedFrom: 1,
  );
  // The fringe: fat curls.
  for (final (i, (x, y)) in const [
    (-0.3, 0.7),
    (-0.1, 0.62),
    (0.12, 0.66),
    (0.32, 0.72),
  ].indexed) {
    h.spike(
      Vector3(x * 0.7, 1.04, 0.24),
      Vector3(x, y, 0.56 - x.abs() * 0.3),
      0.15,
      sides: 4,
      u: 0.14 + 0.24 * i,
    );
  }
}

/// A pageboy bob: cut short at the nape and sloping down to a point by
/// each cheek, under a heavy fringe to the eyes.
void buildPageboyHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.52, 0.52, 0.52, 0.52, 0.58, 0.8, 0.82, 0.8, 0.58, 0.52, 0.52, 0.52],
    0.06 * hh,
    topY: 1.12,
    shoulder: 0.84,
    shoulderY: 1.03,
  );
  h.curtain(
    -4.7,
    4.7,
    8,
    [0.6, 0.36, 0.3],
    [0.06 * hh, 0.11 * hh, 0.05 * hh],
    // (Short behind, long in front.)
    hem: (a) => 0.42 - 0.52 * (a / 4.7) * (a / 4.7),
    zig: 0.0,
    ridge: 0.03,
  );
  h.bangs(0.5, count: 5, width: 0.86, puff: 0.05);
}

/// A side ponytail: all the hair pulled up to one side of the crown in
/// a scrunchie and falling past the shoulder, a wispy fringe.
void buildSideTailHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.74, 0.82, 0.84, 0.82, 0.74, 0.58, 0.46, 0.38],
    0.035 * hh,
    topY: 1.06,
    shoulder: 0.9,
    shoulderY: 0.98,
  );
  h.tail(
    [
      Vector3(0.36, 0.98, -0.04),
      Vector3(0.58, 1.1, -0.04),
      Vector3(0.8, 0.9, 0.0),
      Vector3(0.84, 0.46, 0.06),
      Vector3(0.78, 0.02, 0.12),
      Vector3(0.7, -0.34, 0.14),
    ],
    [0.1, 0.19, 0.22, 0.2, 0.16, 0.08],
    sides: 6,
  );
  h.bobble(Vector3(0.37, 0.98, -0.04), Vector3(0.47, 1.04, -0.04), 0.15, 0);
  h.leaf(Vector3(-0.1, 1.04, 0.2), Vector3(-0.4, 0.66, 0.42), 0.28, u: 0.5);
  h.leaf(Vector3(0.0, 1.05, 0.2), Vector3(-0.1, 0.7, 0.53), 0.22, u: 0.14);
  h.leaf(Vector3(0.14, 1.04, 0.18), Vector3(0.3, 0.72, 0.46), 0.22, u: 0.26);
  // A loose strand by the other cheek.
  h.strands(
    Vector3(-0.38, 0.92, 0.08),
    Vector3(-0.52, 0.5, 0.2),
    Vector3(-0.5, 0.1, 0.2),
    0.09,
    0.1,
    0.04,
    ridge: 0.03,
    u: 0.02,
  );
}

extension _Ribbon on _Hair {
  /// A ribbon tied in a bow at [at] (head heights from the chin's
  /// centre): [w] across both loops and [h] tall, in trim colour
  /// [colour], facing [out] (away from the head if not given). [tails]:
  /// how far its two ends hang (0: none).
  void ribbon(
    Vector3 at,
    double w,
    double h,
    int colour, {
    Vector3? out,
    double tails = 0,
  }) {
    final c = _at(at);
    final n = (out ?? (c - centre)).normalized();
    var across = Vector3(0, 1, 0).cross(n);
    if (across.length < 0.1) across = Vector3(1, 0, 0);
    across.normalize();
    final up = n.cross(across)..normalize();
    final wt = hangs(at.y);
    final t = trim(colour);
    void face(List<Vector3> pts) {
      // (Seen from both sides.)
      for (final inside in [c - n * hh, c + n * hh]) {
        b.polyFacing(
          [for (final p in pts) b.vert(p, wt)],
          [for (final _ in pts) t],
          inside,
        );
      }
    }

    final hw = w * hh / 2, hv = h * hh / 2;
    for (final sgn in [1.0, -1.0]) {
      // A loop: pinched at the knot, wide at its end, standing a
      // little proud there.
      final end = c + across * (sgn * hw) + n * (0.04 * hh);
      face([
        c + up * (hv * 0.22),
        end + up * hv,
        end - up * (hv * 0.8),
        c - up * (hv * 0.22),
      ]);
      if (tails > 0) {
        final foot = c + across * (sgn * hw * 0.55) - up * (tails * hh);
        face([
          c,
          foot + across * (sgn * hv * 0.5),
          foot - across * (sgn * hv * 0.2) - up * (hv * 0.4),
        ]);
      }
    }
    // The knot (seen from the front only).
    final k = hv * 0.36, o = c + n * (0.03 * hh);
    b.polyFacing(
      [
        for (final p in [
          o - across * k + up * k,
          o + across * k + up * k,
          o + across * k - up * k,
          o - across * k - up * k,
        ])
          b.vert(p, wt),
      ],
      [t, t, t, t],
      c - n * hh,
    );
  }
}

/// Long hair swept over to one side, the other side shaved: an undercut.
/// All of it falls from a low parting over the figure's left eye and
/// cheek to the collarbone.
void buildUndercutSweepHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  // (The cap stops high on the shaved side, above the ear: below it the
  // head's own side picture shows the stubble.)
  h.dome(
    [0.42, 0.38, 0.38, 0.44, 0.66, 0.8, 0.84, 0.86, 0.84, 0.82, 0.74, 0.56],
    0.05 * hh,
    topY: 1.11,
    shoulder: 0.88,
    shoulderY: 1.02,
    topShift: Vector3(0.1 * hh, 0, 0),
  );
  // The long side: a curtain from the back round to the left cheek.
  h.curtain(
    -0.6,
    4.3,
    5,
    [0.7, 0.2, -0.3],
    [0.05 * hh, 0.1 * hh, 0.07 * hh],
    hem: (a) => a < 0.6 ? -0.06 : (a > 3.4 ? -0.22 : -0.36),
    zig: 0.05,
    ridge: 0.04,
    linedFrom: 1,
  );
  // The sweep: from the parting across the forehead and down over the
  // eye.
  h.leaf(Vector3(-0.3, 1.02, 0.16), Vector3(0.2, 0.62, 0.54), 0.36, u: 0.14);
  h.leaf(
    Vector3(-0.28, 1.05, 0.08),
    Vector3(0.44, 0.34, 0.46),
    0.42,
    bow: 0.06,
    u: 0.26,
  );
  h.leaf(
    Vector3(-0.2, 1.07, -0.02),
    Vector3(0.6, 0.08, 0.3),
    0.4,
    bow: 0.08,
    u: 0.38,
  );
  h.strand(
    Vector3(0.36, 0.96, 0.06),
    Vector3(0.58, 0.4, 0.22),
    Vector3(0.52, -0.26, 0.24),
    0.16,
    0.2,
    0.08,
    u: 0.5,
    lined: true,
  );
  // The parting's edge, standing up off the shaved side.
  h.leaf(
    Vector3(-0.3, 1.0, -0.2),
    Vector3(-0.36, 0.84, 0.3),
    0.16,
    ridge: 0.06,
    u: 0.62,
  );
}

/// Giant drill twin-tails: two enormous ringlets wound like drills,
/// tied high with ribbon bows and reaching the waist; a parted fringe
/// and a lock by each cheek.
void buildDrillTailsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.34, 0.36, 0.44, 0.56, 0.72, 0.8, 0.82, 0.8, 0.72, 0.56, 0.44, 0.36],
    0.04 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    // (A corkscrew: each turn a fat bulge swung out round the tail's
    // line, a waist after it; the turns get smaller down to the point.)
    const turns = [0.3, 0.15, 0.27, 0.13, 0.22, 0.1];
    h.tail(
      [
        Vector3(side * 0.44, 0.98, -0.12),
        for (final (k, _) in turns.indexed)
          () {
            final a = k * math.pi * 0.5 * side;
            final swing = k.isEven ? 0.1 : 0.03;
            return Vector3(
              side * 0.76 + swing * math.cos(a),
              0.82 - 0.26 * k,
              -0.08 + swing * math.sin(a),
            );
          }(),
      ],
      [0.1, ...turns],
      sides: 4,
    );
    h.ribbon(
      Vector3(side * 0.52, 1.06, -0.04),
      0.62,
      0.36,
      i,
      out: Vector3(side * 0.3, 0.1, 1),
      tails: 0.3,
    );
  }
  // A parted fringe, and a lock in front of each ear.
  h.leaf(Vector3(-0.06, 1.05, 0.2), Vector3(-0.4, 0.62, 0.44), 0.34, u: 0.5);
  h.leaf(Vector3(0.06, 1.05, 0.2), Vector3(0.4, 0.62, 0.44), 0.34, u: 0.14);
  h.strands(
    Vector3(0.38, 0.92, 0.1),
    Vector3(0.5, 0.52, 0.24),
    Vector3(0.48, 0.16, 0.24),
    0.1,
    0.12,
    0.04,
    ridge: 0.03,
    u: 0.02,
  );
}

/// Giant spiky pigtails: two great bursts of spikes tied high on the
/// head, a jagged fringe.
void buildSpikyPigtailsHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.74, 0.82, 0.84, 0.82, 0.74, 0.58, 0.46, 0.38],
    0.04 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    final root = Vector3(side * 0.46, 1.04, -0.1);
    // (A fan: spikes from straight up round to drooping, the longest
    // out sideways; alternate ones lean to the front and the back.)
    for (final (k, (deg, len, r)) in const [
      (100.0, 0.5, 0.15),
      (62.0, 0.72, 0.19),
      (28.0, 0.86, 0.21),
      (-6.0, 0.8, 0.2),
      (-38.0, 0.62, 0.17),
    ].indexed) {
      final a = deg * math.pi / 180;
      h.spike(
        root + Vector3(side * 0.06, 0.02, 0),
        root +
            Vector3(
              side * math.cos(a) * len,
              math.sin(a) * len,
              k.isOdd ? 0.14 : -0.12,
            ),
        r,
        sides: 4,
        flat: 0.75,
        u: 0.14 * k + 0.1 * i,
      );
    }
    h.bobble(root, root + Vector3(side * 0.1, 0.03, 0), 0.17, i);
  }
  // A jagged fringe.
  for (final (i, (x, y, w)) in const [
    (-0.4, 0.6, 0.24),
    (-0.2, 0.7, 0.24),
    (0.0, 0.58, 0.26),
    (0.2, 0.7, 0.24),
    (0.4, 0.6, 0.24),
  ].indexed) {
    h.leaf(
      Vector3(x * 0.5, 1.05, 0.18),
      Vector3(x, y, 0.54 - x.abs() * 0.32),
      w,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// A cat-ear mane: a big spiky mane with two tufts standing up like a
/// cat's ears, spikes flaring out by the cheeks and long ragged hair
/// down the back.
void buildCatManeHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.6, 0.72, 0.8, 0.82, 0.8, 0.72, 0.6, 0.52, 0.5],
    0.07 * hh,
    topY: 1.12,
    shoulder: 0.88,
    shoulderY: 1.03,
  );
  h.curtain(
    -3.6,
    3.6,
    6,
    [0.7, 0.14, -0.6],
    [0.07 * hh, 0.16 * hh, 0.1 * hh],
    hem: (a) => a.abs() > 2.6 ? -0.2 : -0.66,
    zig: 0.16,
    ridge: 0.06,
    linedFrom: 1,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    // The ears: broad at the root, flat from the front.
    h.spike(
      Vector3(side * 0.34, 0.96, 0.02),
      Vector3(side * 0.56, 1.56, 0.04),
      0.3,
      sides: 4,
      flat: 0.45,
      u: 0.3 + 0.4 * i,
    );
    // Spikes out by the cheeks.
    for (final (k, (bx, by, tx, ty, tz, r)) in const [
      (0.46, 0.78, 1.0, 0.74, -0.04, 0.17),
      (0.46, 0.58, 0.96, 0.4, 0.0, 0.18),
      (0.44, 0.42, 0.8, 0.06, 0.06, 0.16),
    ].indexed) {
      h.spike(
        Vector3(side * bx, by, -0.04),
        Vector3(side * tx, ty, tz),
        r,
        sides: 4,
        flat: 0.7,
        u: 0.12 * k + 0.5 * i,
      );
    }
  }
  // A fringe in three points, the middle one down between the eyes.
  h.leaf(Vector3(-0.2, 1.06, 0.18), Vector3(-0.34, 0.58, 0.46), 0.3, u: 0.5);
  h.leaf(Vector3(0.0, 1.08, 0.22), Vector3(0.0, 0.5, 0.56), 0.3, u: 0.14);
  h.leaf(Vector3(0.2, 1.06, 0.18), Vector3(0.34, 0.58, 0.46), 0.3, u: 0.26);
}

/// A long side braid with an antenna strand: the hair plaited into one
/// thick braid over the figure's left shoulder, tied at its end; one
/// strand stands up from the crown, over a spiky fringe.
void buildBraidAntennaHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.34, 0.34, 0.4, 0.54, 0.72, 0.8, 0.82, 0.8, 0.72, 0.56, 0.44, 0.36],
    0.045 * hh,
    topY: 1.08,
    shoulder: 0.9,
    shoulderY: 1.0,
  );
  // The braid: from the nape forward over the shoulder, each plait a
  // bulge.
  const n = 9;
  h.tail(
    [
      for (var k = 0; k < n; k++)
        () {
          final t = k / (n - 1);
          return Vector3(
            0.26 + 0.26 * math.sin(t * math.pi * 0.7) - 0.04 * t,
            0.46 - 1.36 * t,
            -0.42 + 0.72 * math.min(1, t * 1.9),
          );
        }(),
    ],
    [
      for (var k = 0; k < n; k++)
        (k.isEven ? 0.19 : 0.11) * (1 - 0.3 * k / (n - 1)),
    ],
    sides: 4,
  );
  // Tied near its end, a tuft below.
  h.bobble(Vector3(0.4, -0.74, 0.3), Vector3(0.4, -0.84, 0.3), 0.13, 0);
  h.spike(
    Vector3(0.4, -0.84, 0.3),
    Vector3(0.44, -1.12, 0.34),
    0.12,
    sides: 3,
    u: 0.5,
  );
  // The antenna: one strand up from the crown, nodding forward.
  // (Solid, so it reads from every side: a stalk, then the nodding tip.)
  h.tail(
    [
      Vector3(0.02, 1.04, 0.06),
      Vector3(0.06, 1.3, 0.07),
      Vector3(0.16, 1.47, 0.12),
      Vector3(0.3, 1.46, 0.2),
    ],
    [0.06, 0.05, 0.045, 0.035],
    sides: 3,
  );
  h.spike(
    Vector3(0.3, 1.46, 0.2),
    Vector3(0.46, 1.3, 0.3),
    0.035,
    sides: 3,
    u: 0.38,
  );
  // A spiky fringe, and a lock by each cheek.
  for (final (i, (x, y, w)) in const [
    (-0.42, 0.56, 0.22),
    (-0.22, 0.66, 0.24),
    (-0.02, 0.56, 0.24),
    (0.2, 0.68, 0.24),
    (0.42, 0.58, 0.22),
  ].indexed) {
    h.leaf(
      Vector3(x * 0.5, 1.05, 0.18),
      Vector3(x, y, 0.54 - x.abs() * 0.32),
      w,
      u: 0.02 + 0.12 * ((i * 3 + 2) % 8),
    );
  }
  h.strands(
    Vector3(0.38, 0.92, 0.08),
    Vector3(0.5, 0.52, 0.22),
    Vector3(0.47, 0.22, 0.22),
    0.09,
    0.1,
    0.03,
    ridge: 0.03,
    u: 0.02,
  );
}

/// A high side ponytail under a big bow: the hair pulled up to the
/// figure's right, a short thick tail flicking out and up at its end, a
/// ribbon bow as wide as the tail; a swept fringe.
void buildBowSideTailHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.36, 0.38, 0.46, 0.58, 0.74, 0.82, 0.84, 0.82, 0.74, 0.58, 0.46, 0.38],
    0.04 * hh,
    topY: 1.07,
    shoulder: 0.9,
    shoulderY: 0.99,
  );
  // (Up out of the tie, over, down, and the end kicks out.)
  h.tail(
    [
      Vector3(-0.38, 1.0, -0.02),
      Vector3(-0.62, 1.2, -0.02),
      Vector3(-0.9, 1.06, 0.0),
      Vector3(-0.98, 0.66, 0.04),
      Vector3(-0.92, 0.3, 0.08),
      Vector3(-1.12, 0.12, 0.1),
    ],
    [0.11, 0.2, 0.25, 0.23, 0.16, 0.03],
    sides: 5,
  );
  h.ribbon(
    Vector3(-0.42, 1.14, 0.2),
    0.96,
    0.54,
    0,
    out: Vector3(-0.2, 0.25, 1),
    tails: 0.3,
  );
  // The fringe, swept away from the tail.
  h.leaf(Vector3(-0.16, 1.05, 0.2), Vector3(0.06, 0.64, 0.54), 0.3, u: 0.14);
  h.leaf(
    Vector3(-0.1, 1.06, 0.16),
    Vector3(0.36, 0.56, 0.46),
    0.32,
    bow: 0.05,
    u: 0.26,
  );
  h.leaf(Vector3(-0.2, 1.04, 0.2), Vector3(-0.36, 0.68, 0.44), 0.22, u: 0.5);
  h.strands(
    Vector3(0.38, 0.92, 0.08),
    Vector3(0.52, 0.5, 0.2),
    Vector3(0.5, 0.14, 0.2),
    0.09,
    0.1,
    0.04,
    ridge: 0.03,
    u: 0.02,
  );
}

/// A flipped bob: smooth to the jaw, then every end kicks out and up in
/// a ring of points; a side-swept fringe.
void buildFlippedBobHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.5, 0.52, 0.66, 0.8, 0.82, 0.8, 0.66, 0.52, 0.5, 0.5],
    0.055 * hh,
    topY: 1.11,
    shoulder: 0.86,
    shoulderY: 1.02,
  );
  h.curtain(
    -4.4,
    4.4,
    8,
    [0.6, 0.36, 0.2],
    [0.055 * hh, 0.08 * hh, 0.07 * hh],
    hem: (a) => 0.2,
    zig: 0.0,
    ridge: 0.03,
  );
  // The flip: a point out and up from the hem, all the way round.
  const flips = [-4.2, -3.2, -2.1, -1.0, 0.0, 1.0, 2.1, 3.2, 4.2];
  for (final (i, a) in flips.indexed) {
    final t = 2 * math.pi * a / 12;
    final sx = math.sin(t), sz = -math.cos(t);
    final side = a.abs() > 2.6;
    h.spike(
      Vector3(sx * 0.44, 0.2, sz * 0.44 - 0.04),
      Vector3(
        sx * (side ? 0.72 : 0.68),
        side ? 0.5 : 0.42,
        sz * 0.7 - 0.04 + (a.abs() > 3.8 ? 0.08 : 0),
      ),
      0.2,
      sides: 3,
      flat: 0.6,
      u: 0.09 * i,
    );
  }
  h.leaf(Vector3(-0.22, 1.06, 0.18), Vector3(-0.4, 0.62, 0.44), 0.26, u: 0.5);
  h.leaf(
    Vector3(-0.16, 1.07, 0.18),
    Vector3(0.12, 0.6, 0.55),
    0.36,
    bow: 0.05,
    u: 0.14,
  );
  h.leaf(
    Vector3(-0.08, 1.07, 0.14),
    Vector3(0.42, 0.6, 0.42),
    0.32,
    bow: 0.05,
    u: 0.26,
  );
}

/// Huge swept-up spikes over a forehead band: the hair stands straight
/// up and back in great blades, a cloth band tied round the brow with
/// its two ends hanging behind.
void buildBandSpikesHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.4, 0.42, 0.5, 0.6, 0.76, 0.88, 0.9, 0.88, 0.76, 0.6, 0.5, 0.42],
    0.05 * hh,
    topY: 1.1,
    shoulder: 0.9,
    shoulderY: 1.02,
  );
  for (final (k, (bx, bz, tx, ty, tz, r)) in const [
    (0.0, 0.26, 0.04, 1.74, 0.36, 0.26),
    (-0.26, 0.2, -0.5, 1.62, 0.2, 0.24),
    (0.26, 0.2, 0.52, 1.66, 0.16, 0.24),
    (-0.4, 0.0, -0.84, 1.36, -0.1, 0.22),
    (0.4, 0.0, 0.86, 1.4, -0.06, 0.22),
    (-0.14, -0.14, -0.22, 1.7, -0.3, 0.24),
    (0.16, -0.16, 0.26, 1.58, -0.5, 0.24),
    (-0.3, -0.34, -0.5, 1.2, -0.8, 0.22),
    (0.3, -0.34, 0.5, 1.14, -0.84, 0.22),
    (0.0, -0.4, 0.0, 0.84, -0.96, 0.22),
  ].indexed) {
    h.spike(
      Vector3(bx, 0.92, bz),
      Vector3(tx, ty, tz),
      r,
      sides: 4,
      flat: 0.7,
      u: 0.06 + 0.08 * k,
    );
  }
  // The band, round the brow.
  final t = h.trim(0);
  const lo = 0.8, hi = 0.93;
  for (var i = 0; i < 12; i++) {
    final wt0 = h.hangs(lo), wt1 = h.hangs(hi);
    final a0 = h.around(i.toDouble(), lo, 0.06 * hh);
    final a1 = h.around(i + 1.0, lo, 0.06 * hh);
    final b1 = h.around(i + 1.0, hi, 0.065 * hh);
    final b0 = h.around(i.toDouble(), hi, 0.065 * hh);
    b.polyFacing(
      [b.vert(a0, wt0), b.vert(a1, wt0), b.vert(b1, wt1), b.vert(b0, wt1)],
      [t, t, t, t],
      h.centre,
    );
  }
  // Its knot and two ends, behind.
  h.ribbon(
    Vector3(0.1, 0.86, -0.6),
    0.22,
    0.2,
    0,
    out: Vector3(0, 0, -1),
    tails: 0.5,
  );
}

/// A sharp angular bob: short and square at the nape, sloping down to a
/// long point in front of each shoulder, a blunt fringe cut at a slant.
void buildPointBobHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.5, 0.52, 0.6, 0.8, 0.82, 0.8, 0.6, 0.52, 0.5, 0.5],
    0.05 * hh,
    topY: 1.1,
    shoulder: 0.86,
    shoulderY: 1.02,
  );
  h.curtain(
    -4.2,
    4.2,
    6,
    [0.6, 0.4, 0.3],
    [0.05 * hh, 0.07 * hh, 0.05 * hh],
    hem: (a) => 0.36 - 0.3 * (a.abs() / 4.2),
    zig: 0.0,
    ridge: 0.02,
  );
  // The points: blades from the cheek down past the chin, tipping in.
  for (final (i, side) in [1.0, -1.0].indexed) {
    h.spike(
      Vector3(side * 0.5, 0.5, 0.12),
      Vector3(side * 0.44, -0.3, 0.34),
      0.24,
      sides: 4,
      flat: 0.4,
      u: 0.3 + 0.4 * i,
    );
    h.spike(
      Vector3(side * 0.52, 0.5, -0.1),
      Vector3(side * 0.56, -0.06, 0.06),
      0.22,
      sides: 3,
      flat: 0.4,
      u: 0.1 + 0.4 * i,
    );
  }
  // The fringe: blunt, cut on a slant from high on one side.
  for (final (i, (x, y)) in const [
    (-0.36, 0.72),
    (-0.18, 0.66),
    (0.0, 0.6),
    (0.18, 0.54),
    (0.36, 0.5),
  ].indexed) {
    h.strand(
      Vector3(x * 0.55, 1.05, 0.16),
      Vector3(x * 0.95, 0.88, 0.5 - x * x * 0.5),
      Vector3(x, y, 0.5 - x * x * 0.5),
      0.14,
      0.2,
      0.2,
      ridge: 0.025,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// Long loose waves with little bow clips: hair to the waist in broad
/// waves, a centre parting, a small bow clipped at each temple.
void buildBowWavesHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.56, 0.7, 0.84, 0.9, 0.84, 0.7, 0.56, 0.52, 0.5],
    0.05 * hh,
    topY: 1.09,
    shoulder: 0.88,
    shoulderY: 1.01,
  );
  h.curtain(
    -4.0,
    4.0,
    7,
    [0.66, 0.2, -0.3, -0.8],
    [0.05 * hh, 0.12 * hh, 0.08 * hh, 0.14 * hh],
    hem: (a) => a.abs() > 3.0 ? -0.5 : -0.86,
    zig: 0.06,
    ridge: 0.04,
    wave: 0.07,
    linedFrom: 1,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    // The parted fringe, tucked under its clip.
    h.leaf(
      Vector3(side * 0.04, 1.06, 0.2),
      Vector3(side * 0.44, 0.7, 0.4),
      0.34,
      bow: 0.05,
      u: 0.14 + 0.36 * i,
    );
    h.ribbon(
      Vector3(side * 0.46, 0.82, 0.3),
      0.3,
      0.2,
      i,
      out: Vector3(side * 0.7, 0, 1),
    );
  }
}

extension _Streak on _Hair {
  /// A flat blade of dyed hair from [root] to [tip] (head heights from
  /// the chin's centre), [w] wide at its root, in trim colour [colour]:
  /// a streak laid just over a lock.
  void streak(Vector3 root, Vector3 tip, double w, int colour) {
    final a = _at(root), z = _at(tip);
    var across = (z - a).cross(a - centre);
    if (across.length < 1e-6) across = Vector3(1, 0, 0);
    across = across.normalized() * (w * hh / 2);
    final t = trim(colour);
    final wa = hangs(root.y), wz = hangs(tip.y);
    b.polyFacing(
      [b.vert(a - across, wa), b.vert(a + across, wa), b.vert(z, wz)],
      [t, t, t],
      centre,
    );
  }
}

/// A choppy chin bob: hacked off unevenly at the jaw, long ragged bangs
/// of different lengths, one right down over an eye.
void buildChoppyBobHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.5, 0.52, 0.64, 0.82, 0.84, 0.82, 0.64, 0.52, 0.5, 0.5],
    0.055 * hh,
    topY: 1.11,
    shoulder: 0.86,
    shoulderY: 1.02,
  );
  h.curtain(
    -4.4,
    4.4,
    8,
    [0.6, 0.34, 0.1],
    [0.055 * hh, 0.1 * hh, 0.09 * hh],
    // (Each lock its own length.)
    hem: (a) => 0.1 + 0.12 * math.sin(a * 2.3 + 0.6),
    zig: 0.12,
    ridge: 0.04,
  );
  for (final (i, (x, y, w)) in const [
    (-0.42, 0.52, 0.22),
    (-0.26, 0.7, 0.2),
    (-0.1, 0.4, 0.24),
    (0.08, 0.62, 0.2),
    (0.24, 0.3, 0.26),
    (0.42, 0.56, 0.22),
  ].indexed) {
    h.leaf(
      Vector3(x * 0.5, 1.06, 0.18),
      Vector3(x, y, 0.55 - x.abs() * 0.34),
      w,
      bow: 0.05,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// A two-tone shag: choppy layers flicking out down to the collar, the
/// bangs and a few locks streaked in a second colour.
void buildTwoToneShagHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.46, 0.46, 0.5, 0.56, 0.7, 0.82, 0.84, 0.82, 0.7, 0.56, 0.5, 0.46],
    0.065 * hh,
    topY: 1.13,
    shoulder: 0.86,
    shoulderY: 1.03,
  );
  h.curtain(
    -3.8,
    3.8,
    6,
    [0.62, 0.3, -0.06],
    [0.065 * hh, 0.13 * hh, 0.1 * hh],
    hem: (a) => -0.1 + 0.08 * math.sin(a * 3),
    zig: 0.14,
    ridge: 0.05,
  );
  // Layers: locks flicking out over the ears and at the collar.
  for (final (i, side) in [1.0, -1.0].indexed) {
    for (final (k, (by, tx, ty, tz)) in const [
      (0.7, 0.84, 0.5, 0.06),
      (0.42, 0.8, 0.14, 0.1),
      (0.2, 0.7, -0.2, -0.16),
    ].indexed) {
      h.spike(
        Vector3(side * 0.46, by, tz - 0.04),
        Vector3(side * tx, ty, tz),
        0.16,
        sides: 3,
        flat: 0.6,
        u: 0.1 + 0.12 * k + 0.4 * i,
      );
    }
    // A streaked lock by the cheek.
    h.streak(
      Vector3(side * 0.5, 0.86, 0.2),
      Vector3(side * 0.56, 0.2, 0.32),
      0.22,
      0,
    );
  }
  for (final (i, (x, y, w)) in const [
    (-0.4, 0.58, 0.24),
    (-0.2, 0.66, 0.24),
    (0.0, 0.56, 0.24),
    (0.2, 0.66, 0.24),
    (0.4, 0.58, 0.24),
  ].indexed) {
    final root = Vector3(x * 0.5, 1.07, 0.18);
    final tip = Vector3(x, y, 0.56 - x.abs() * 0.34);
    h.leaf(root, tip, w, u: 0.14 + 0.12 * ((i * 3 + 1) % 6));
    // (Every other bang is dyed.)
    if (i.isEven) {
      h.streak(
        root + Vector3(0, -0.1, 0.2),
        tip + Vector3(0, -0.03, 0.1),
        w * 0.7,
        0,
      );
    }
  }
}

/// A short choppy pixie: cropped close, little tufts sticking out at the
/// crown and nape, a short ragged fringe pushed to one side.
void buildChoppyPixieHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.42, 0.44, 0.5, 0.6, 0.76, 0.86, 0.88, 0.86, 0.76, 0.6, 0.5, 0.44],
    0.045 * hh,
    topY: 1.09,
    shoulder: 0.9,
    shoulderY: 1.01,
  );
  for (final (k, (bx, by, bz, tx, ty, tz)) in const [
    (0.0, 1.04, -0.1, 0.1, 1.3, -0.2),
    (-0.2, 1.0, 0.0, -0.4, 1.24, 0.06),
    (0.24, 1.0, -0.04, 0.46, 1.22, -0.02),
    (-0.4, 0.8, -0.2, -0.68, 0.84, -0.3),
    (0.4, 0.8, -0.2, 0.68, 0.8, -0.32),
    (-0.24, 0.56, -0.4, -0.36, 0.36, -0.64),
    (0.0, 0.54, -0.44, 0.02, 0.3, -0.7),
    (0.24, 0.56, -0.4, 0.38, 0.38, -0.62),
    (-0.44, 0.7, 0.1, -0.6, 0.48, 0.2),
    (0.44, 0.7, 0.1, 0.6, 0.48, 0.2),
  ].indexed) {
    h.spike(
      Vector3(bx, by, bz),
      Vector3(tx, ty, tz),
      0.15,
      sides: 3,
      flat: 0.6,
      u: 0.06 + 0.08 * k,
    );
  }
  for (final (i, (x, y, w)) in const [
    (-0.36, 0.78, 0.2),
    (-0.16, 0.72, 0.22),
    (0.06, 0.76, 0.22),
    (0.28, 0.68, 0.24),
    (0.44, 0.74, 0.18),
  ].indexed) {
    h.leaf(
      Vector3(x * 0.5 - 0.1, 1.05, 0.18),
      Vector3(x, y, 0.54 - x.abs() * 0.34),
      w,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// Long straight hair with heavy bangs: a sheet of hair to the hips,
/// cut dead level, and a thick blunt fringe right down to the lashes.
void buildHeavyBangsLongHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.56, 0.66, 0.8, 0.82, 0.8, 0.66, 0.56, 0.52, 0.5],
    0.05 * hh,
    topY: 1.1,
    shoulder: 0.88,
    shoulderY: 1.02,
  );
  h.curtain(
    -4.3,
    4.3,
    8,
    [0.66, -0.2, -1.3],
    [0.05 * hh, 0.08 * hh, 0.06 * hh],
    hem: (a) => -1.3,
    zig: 0.0,
    ridge: 0.025,
    linedFrom: 1,
  );
  h.bangs(0.46, count: 6, width: 0.92, puff: 0.07);
}

/// Long spiky hair: a mane of long blades down past the shoulders, all
/// ending in points, with spikes standing off the crown and a fringe of
/// long points between the eyes.
void buildSpikyLongHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.58, 0.72, 0.84, 0.86, 0.84, 0.72, 0.58, 0.52, 0.5],
    0.06 * hh,
    topY: 1.12,
    shoulder: 0.88,
    shoulderY: 1.03,
  );
  // The mane: blades fanning down the back and over the shoulders.
  for (final (k, (a, len, out)) in const [
    (-3.4, 0.9, 0.3),
    (-2.4, 1.3, 0.34),
    (-1.2, 1.6, 0.2),
    (0.0, 1.8, 0.1),
    (1.2, 1.6, 0.2),
    (2.4, 1.3, 0.34),
    (3.4, 0.9, 0.3),
  ].indexed) {
    final t = 2 * math.pi * a / 12;
    final sx = math.sin(t), sz = -math.cos(t);
    h.spike(
      Vector3(sx * 0.4, 0.62, sz * 0.4 - 0.04),
      Vector3(sx * (0.5 + out), 0.62 - len, sz * (0.5 + out * 0.6) - 0.06),
      0.26,
      sides: 4,
      flat: 0.55,
      u: 0.06 + 0.1 * k,
    );
  }
  // Off the crown, swept back.
  for (final (k, (bx, tx, ty, tz)) in const [
    (-0.2, -0.44, 1.38, -0.4),
    (0.04, 0.06, 1.46, -0.5),
    (0.26, 0.5, 1.34, -0.36),
  ].indexed) {
    h.spike(
      Vector3(bx, 1.0, -0.1),
      Vector3(tx, ty, tz),
      0.2,
      sides: 4,
      flat: 0.7,
      u: 0.3 + 0.14 * k,
    );
  }
  // The fringe: long points, the longest between the eyes.
  for (final (i, (x, y, w)) in const [
    (-0.44, 0.34, 0.24),
    (-0.22, 0.62, 0.22),
    (0.0, 0.4, 0.24),
    (0.22, 0.62, 0.22),
    (0.44, 0.34, 0.24),
  ].indexed) {
    h.leaf(
      Vector3(x * 0.5, 1.07, 0.18),
      Vector3(x, y, 0.56 - x.abs() * 0.36),
      w,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// Shaggy layers under heavy bangs: thick layers to the shoulders, each
/// one ending in loose points, and a deep heavy fringe over the brows.
void buildShaggyLayersHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.56, 0.68, 0.8, 0.82, 0.8, 0.68, 0.56, 0.52, 0.5],
    0.07 * hh,
    topY: 1.14,
    shoulder: 0.86,
    shoulderY: 1.04,
  );
  // Two layers: a short one to the jaw, a longer one under it.
  h.curtain(
    -4.0,
    4.0,
    5,
    [0.5, 0.1, -0.34],
    [0.06 * hh, 0.1 * hh, 0.09 * hh],
    hem: (a) => -0.34 + 0.1 * math.sin(a * 2.6),
    zig: 0.14,
    ridge: 0.04,
  );
  h.curtain(
    -4.3,
    4.3,
    5,
    [0.7, 0.44, 0.22],
    [0.07 * hh, 0.15 * hh, 0.17 * hh],
    hem: (a) => 0.22 + 0.06 * math.sin(a * 3.1 + 1),
    zig: 0.12,
    ridge: 0.05,
    u: 3,
  );
  // The fringe: thick, down to the lashes, its ends ragged.
  for (final (i, (x, y, w)) in const [
    (-0.44, 0.52, 0.24),
    (-0.27, 0.5, 0.24),
    (-0.09, 0.47, 0.24),
    (0.09, 0.5, 0.24),
    (0.27, 0.46, 0.24),
    (0.44, 0.52, 0.24),
  ].indexed) {
    h.leaf(
      Vector3(x * 0.55, 1.09, 0.2),
      Vector3(x, y, 0.58 - x.abs() * 0.36),
      w,
      rootW: 0.9,
      bow: 0.07,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// A messy wavy bob with long side locks: a tousled bob to the jaw, and
/// one long wavy lock left hanging in front of each shoulder.
void buildWavyBobLocksHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.5, 0.5, 0.52, 0.56, 0.7, 0.82, 0.86, 0.82, 0.7, 0.56, 0.52, 0.5],
    0.065 * hh,
    topY: 1.12,
    shoulder: 0.86,
    shoulderY: 1.03,
  );
  h.curtain(
    -3.9,
    3.9,
    5,
    [0.62, 0.4, 0.16],
    [0.065 * hh, 0.15 * hh, 0.1 * hh],
    hem: (a) => 0.16 + 0.07 * math.sin(a * 2.9),
    zig: 0.1,
    ridge: 0.05,
    wave: 0.08,
  );
  for (final (i, side) in [1.0, -1.0].indexed) {
    // The side lock: a wavy tail from the temple to the chest.
    h.tail(
      [
        Vector3(side * 0.46, 0.8, 0.14),
        Vector3(side * 0.58, 0.46, 0.24),
        Vector3(side * 0.46, 0.12, 0.3),
        Vector3(side * 0.6, -0.2, 0.3),
        Vector3(side * 0.5, -0.6, 0.3),
      ],
      [0.08, 0.11, 0.1, 0.1, 0.02],
      sides: 3,
    );
    // A stray tuft off the top.
    h.spike(
      Vector3(side * 0.2, 1.04, -0.06),
      Vector3(side * (0.36 + 0.1 * i), 1.17 - 0.03 * i, -0.02 - 0.16 * i),
      0.09,
      sides: 3,
      flat: 0.6,
      u: 0.2 + 0.4 * i,
    );
  }
  // A tousled fringe, parted off-centre.
  for (final (i, (rx, x, y, w)) in const [
    (0.1, -0.42, 0.64, 0.26),
    (0.1, -0.18, 0.58, 0.28),
    (0.1, 0.04, 0.7, 0.2),
    (0.1, 0.26, 0.6, 0.24),
    (0.1, 0.44, 0.66, 0.2),
  ].indexed) {
    h.leaf(
      Vector3(rx, 1.07, 0.18),
      Vector3(x, y, 0.56 - x.abs() * 0.34),
      w,
      bow: 0.07,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
}

/// A soft side part: a boy's short cut, neat round the ears, the top
/// combed over from a low parting into a full soft fringe.
void buildSoftSidePartHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  h.dome(
    [0.4, 0.42, 0.5, 0.62, 0.78, 0.86, 0.88, 0.86, 0.78, 0.62, 0.5, 0.42],
    0.05 * hh,
    topY: 1.11,
    shoulder: 0.9,
    shoulderY: 1.02,
    topShift: Vector3(0.05 * hh, 0, 0),
  );
  // The comb-over: broad soft locks from the parting across the brow.
  for (final (i, (x, y, z, w)) in const [
    (-0.44, 0.74, 0.38, 0.2),
    (-0.14, 0.72, 0.56, 0.32),
    (0.12, 0.66, 0.56, 0.34),
    (0.36, 0.6, 0.46, 0.32),
    (0.52, 0.56, 0.28, 0.26),
  ].indexed) {
    h.leaf(
      Vector3(-0.26, 1.07, 0.16),
      Vector3(x, y, z),
      w,
      rootW: 0.8,
      bow: 0.08,
      ridge: 0.06,
      u: 0.02 + 0.12 * ((i * 3 + 1) % 8),
    );
  }
  // Soft ends over each ear and a few at the nape.
  for (final (k, (bx, by, bz, tx, ty, tz)) in const [
    (0.46, 0.74, 0.0, 0.56, 0.5, 0.08),
    (-0.46, 0.74, 0.0, -0.56, 0.52, 0.08),
    (-0.2, 0.52, -0.42, -0.24, 0.34, -0.5),
    (0.0, 0.5, -0.46, 0.0, 0.3, -0.54),
    (0.2, 0.52, -0.42, 0.24, 0.34, -0.5),
  ].indexed) {
    h.spike(
      Vector3(bx, by, bz),
      Vector3(tx, ty, tz),
      0.14,
      sides: 3,
      flat: 0.5,
      u: 0.1 + 0.12 * k,
    );
  }
}
