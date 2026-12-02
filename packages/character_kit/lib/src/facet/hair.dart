import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'mesh.dart';
import 'spec.dart';

const _n = 12;
const _w = Wt(FJ.head);

/// What hangs from one side of the hair's lower edge: a pointed clump
/// reaching [tipY] (head heights above the chin), flaring [flare] outward,
/// its point pushed [shift] along the edge.
class _Clump {
  const _Clump(this.tipY, {this.flare = 0, this.shift = 0});
  final double tipY, flare, shift;
}

class _Hair {
  _Hair(this.b, this.s);
  final FacetBuilder b;
  final FacetSpec s;
  double get hh => s.head.height;
  Vector3 get centre => Vector3(0, s.chinY + hh * 0.6, 0);

  /// A point round the head at [angle] steps of 12 from the back (by the
  /// figure's left to the front), [y] head heights up, [pad] metres off the
  /// skull. Below the eyes hair hangs straight instead of following the jaw.
  Vector3 around(double angle, double y, double pad, {double square = 0.2}) {
    final (w, f, bk) = headOutline(s, math.max(y, 0.5));
    final a = 2 * math.pi * angle / _n;
    var sx = math.sin(a), sz = -math.cos(a);
    final e = 1 - 0.7 * square;
    sx = sx.sign * math.pow(sx.abs(), e);
    sz = sz.sign * math.pow(sz.abs(), e);
    return Vector3(
      sx * (w + pad),
      s.chinY + y * hh,
      sz * ((sz > 0 ? f : bk) + pad),
    );
  }

  (double, double) tx(double u, double v) => Tex.hair.at(u, v);

  /// The cap of hair over the skull: its lower edge at [edgeY] per step,
  /// up to [topY]. Returns the lower edge's points.
  List<int> dome(
    List<double> edgeY,
    double pad, {
    double topY = 1.08,
    double shoulder = 0.8,
    double shoulderY = 0.95,
    Vector3? topShift,
    bool dark = false,
  }) {
    final edge = [
      for (var k = 0; k < _n; k++)
        b.vert(around(k.toDouble(), edgeY[k], pad), _w),
    ];
    final mid = [
      for (var k = 0; k < _n; k++)
        () {
          final p = around(k.toDouble(), 0.72, pad);
          return b.vert(
            Vector3(p.x * shoulder, s.chinY + shoulderY * hh, p.z * shoulder),
            _w,
          );
        }(),
    ];
    final top = b.vert(
      Vector3(0, s.chinY + topY * hh, -0.04 * hh) +
          (topShift ?? Vector3.zero()),
      _w,
    );
    // (A dark dome takes the bottom of the picture: deep shade.)
    final v0 = dark ? 0.9 : 0.42,
        v1 = dark ? 0.84 : 0.16,
        v2 = dark ? 0.8 : 0.0;
    for (var k = 0; k < _n; k++) {
      final k1 = (k + 1) % _n;
      final u0 = k / _n, u1 = (k + 1) / _n;
      b.polyFacing(
        [edge[k], edge[k1], mid[k1], mid[k]],
        [tx(u0, v0), tx(u1, v0), tx(u1, v1), tx(u0, v1)],
        centre,
      );
      b.polyFacing(
        [mid[k], mid[k1], top],
        [tx(u0, v1), tx(u1, v1), tx((u0 + u1) / 2, v2)],
        centre,
      );
    }
    return edge;
  }

  /// Hangs [clumps] (one per step, null: nothing) from [edge].
  void hang(List<int> edge, List<_Clump?> clumps, double pad) {
    for (var k = 0; k < _n; k++) {
      final c = clumps[k];
      if (c == null) continue;
      final k1 = (k + 1) % _n;
      final u0 = k / _n, u1 = (k + 1) / _n;
      final tipP = around(k + 0.5 + c.shift, c.tipY, pad * 0.7 + c.flare * hh);
      final tip = b.vert(tipP, _w);
      b.polyFacing(
        [edge[k], edge[k1], tip],
        [tx(u0, 0.42), tx(u1, 0.42), tx((u0 + u1) / 2, 0.72)],
        Vector3(0, tipP.y, 0),
      );
    }
  }

  /// A big flat clump with a ridge down its middle (two planes that catch
  /// the light differently): from [root] to the point [tip] (head heights
  /// from the chin's centre), [width] across at its widest, the ridge
  /// standing [ridge] off it; [bow] pushes the middle out from the head.
  void leaf(
    Vector3 root,
    Vector3 tip,
    double width, {
    double ridge = 0.05,
    double mid = 0.45,
    double rootW = 0.7,
    double bow = 0.03,
    double u = 0,
  }) {
    final o = Vector3(0, s.chinY, 0);
    final a = o + root * hh, t = o + tip * hh;
    final m0 = a + (t - a) * mid;
    var n = Vector3(m0.x, 0, m0.z);
    if (n.length < 0.02 * hh) n = Vector3(0, 1, 0);
    n.normalize();
    final axis = (t - a).normalized();
    // Lean the outward direction off the leaf's own line.
    n = (n - axis * n.dot(axis));
    if (n.length < 0.05) n = Vector3(0, 1, 0) - axis * axis.y;
    n.normalize();
    final tan = axis.cross(n)..normalize();
    final m = m0 + n * (bow * hh);
    final w = width * hh / 2;
    final aL = b.vert(a - tan * (w * rootW), _w),
        aC = b.vert(a + n * (ridge * 0.5 * hh), _w),
        aR = b.vert(a + tan * (w * rootW), _w),
        mL = b.vert(m - tan * w, _w),
        mC = b.vert(m + n * (ridge * hh), _w),
        mR = b.vert(m + tan * w, _w),
        ti = b.vert(t, _w);
    final inside = m - n * (0.3 * hh);
    final u1 = u + 0.115, uc = u + 0.0575;
    b.polyFacing(
      [aL, aC, mC, mL],
      [tx(u, 0.06), tx(uc, 0.06), tx(uc, 0.55), tx(u, 0.55)],
      inside,
    );
    b.polyFacing(
      [aC, aR, mR, mC],
      [tx(uc, 0.06), tx(u1, 0.06), tx(u1, 0.55), tx(uc, 0.55)],
      inside,
    );
    b.polyFacing([mL, mC, ti], [tx(u, 0.55), tx(uc, 0.55), tx(uc, 1)], inside);
    b.polyFacing([mC, mR, ti], [tx(uc, 0.55), tx(u1, 0.55), tx(uc, 1)], inside);
  }

  /// [leaf] on both sides of the head.
  void leaves(
    Vector3 root,
    Vector3 tip,
    double width, {
    double ridge = 0.05,
    double bow = 0.03,
    double u = 0,
  }) {
    leaf(root, tip, width, ridge: ridge, bow: bow, u: u);
    leaf(
      Vector3(-root.x, root.y, root.z),
      Vector3(-tip.x, tip.y, tip.z),
      width,
      ridge: ridge,
      bow: bow,
      u: u + 0.5,
    );
  }

  /// A pointed chunk: [base] and [tip] in head heights from the chin's
  /// centre, [r] its half thickness at the base.
  void spike(
    Vector3 base,
    Vector3 tip,
    double r, {
    int sides = 4,
    double u = 0,
    double flat = 1,
  }) {
    final o = Vector3(0, s.chinY, 0);
    final a = o + base * hh, t = o + tip * hh;
    final axis = (t - a).normalized();
    var side = axis.cross(Vector3(0, 0, 1));
    if (side.length < 0.2) side = axis.cross(Vector3(1, 0, 0));
    side.normalize();
    final up = side.cross(axis)..normalize();
    final ring = [
      for (var k = 0; k < sides; k++)
        () {
          final an = 2 * math.pi * (k + 0.5) / sides;
          return b.vert(
            a +
                side * (math.cos(an) * r * hh) +
                up * (math.sin(an) * r * hh * flat),
            _w,
          );
        }(),
    ];
    final ti = b.vert(t, _w);
    for (var k = 0; k < sides; k++) {
      final k1 = (k + 1) % sides;
      final u0 = u + 0.16 * k / sides, u1 = u + 0.16 * (k + 1) / sides;
      b.polyFacing(
        [ring[k], ring[k1], ti],
        [tx(u0, 0.3), tx(u1, 0.3), tx((u0 + u1) / 2, 0.95)],
        a,
      );
    }
  }
}

/// Hair for [s]: big angular chunks, all on the head joint. A hat goes
/// into [hat] (it is drawn one-sided, so its brim can have a dark under
/// side).
void buildHair(FacetBuilder b, FacetBuilder hat, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = s.head.height;
  switch (s.hair) {
    case HairStyle.bob:
      // An under layer in deep shade, then big clumps over it: a fringe
      // swept from a parting on her left, long locks by the cheeks, a bob
      // that flips out at the back.
      h.dome(
        [0.3, 0.3, 0.34, 0.5, 0.74, 0.8, 0.82, 0.8, 0.74, 0.5, 0.34, 0.3],
        0.045 * hh,
        topY: 1.07,
        shoulder: 0.86,
        shoulderY: 0.98,
        dark: true,
      );
      h.leaf(Vector3(-0.2, 1.02, 0.1), Vector3(-0.47, 0.42, 0.3), 0.28, u: 0.5);
      h.leaf(
        Vector3(-0.05, 1.05, 0.17),
        Vector3(-0.36, 0.5, 0.42),
        0.34,
        u: 0.14,
      );
      h.leaf(
        Vector3(0.28, 1.02, 0.14),
        Vector3(0.42, 0.48, 0.38),
        0.3,
        u: 0.38,
      );
      h.leaf(Vector3(0.2, 1.04, 0.18), Vector3(0.17, 0.6, 0.5), 0.26, u: 0.26);
      h.leaf(Vector3(0.12, 1.05, 0.2), Vector3(-0.1, 0.56, 0.5), 0.36, u: 0.02);
      // Locks in front of the ears.
      h.leaves(
        Vector3(0.36, 0.98, -0.03),
        Vector3(0.53, 0.0, 0.07),
        0.27,
        ridge: 0.06,
        bow: 0.06,
        u: 0.02,
      );
      // The bob.
      h.leaves(
        Vector3(0.34, 0.98, -0.16),
        Vector3(0.66, 0.06, -0.26),
        0.4,
        ridge: 0.07,
        bow: 0.07,
        u: 0.14,
      );
      h.leaves(
        Vector3(0.18, 1.0, -0.3),
        Vector3(0.4, 0.0, -0.66),
        0.42,
        ridge: 0.07,
        bow: 0.08,
        u: 0.26,
      );
      h.leaf(
        Vector3(0, 1.02, -0.34),
        Vector3(0, -0.04, -0.72),
        0.42,
        ridge: 0.07,
        bow: 0.08,
        u: 0.38,
      );
      // A cowlick.
      h.spike(Vector3(0.1, 1.04, 0.0), Vector3(0.26, 1.2, 0.1), 0.07, sides: 3);
    case HairStyle.spikes:
      // Cut short round the ears and the nape (the head's own side
      // picture); on top big clumps: a long fringe falling to his right
      // eye, wings swept back over the ears, a few fat spikes thrown up
      // and back.
      h.dome(
        [0.34, 0.36, 0.5, 0.6, 0.74, 0.8, 0.82, 0.8, 0.74, 0.6, 0.5, 0.36],
        0.05 * hh,
        topY: 1.07,
        shoulder: 0.86,
        shoulderY: 0.98,
        dark: true,
      );
      h.leaf(
        Vector3(-0.2, 1.03, 0.12),
        Vector3(-0.46, 0.52, 0.34),
        0.3,
        u: 0.5,
      );
      h.leaf(
        Vector3(-0.02, 1.05, 0.2),
        Vector3(-0.14, 0.5, 0.5),
        0.36,
        u: 0.14,
      );
      h.leaf(Vector3(0.16, 1.04, 0.2), Vector3(0.2, 0.64, 0.5), 0.3, u: 0.26);
      h.leaf(Vector3(0.3, 1.0, 0.1), Vector3(0.47, 0.6, 0.32), 0.26, u: 0.38);
      // Wings over the ears.
      h.leaves(
        Vector3(0.36, 0.98, -0.04),
        Vector3(0.64, 0.58, -0.3),
        0.34,
        ridge: 0.06,
        bow: 0.07,
        u: 0.02,
      );
      // The back, to the nape.
      h.leaves(
        Vector3(0.2, 1.0, -0.3),
        Vector3(0.42, 0.3, -0.62),
        0.42,
        ridge: 0.07,
        bow: 0.08,
        u: 0.26,
      );
      h.leaf(
        Vector3(0, 1.02, -0.34),
        Vector3(0, 0.2, -0.66),
        0.42,
        ridge: 0.07,
        bow: 0.08,
        u: 0.38,
      );
      h.spike(Vector3(0.06, 0.98, 0.14), Vector3(0.34, 1.34, 0.3), 0.19);
      h.spike(
        Vector3(-0.2, 0.98, -0.02),
        Vector3(-0.52, 1.3, -0.16),
        0.19,
        u: 0.4,
      );
      h.spike(Vector3(0.1, 0.98, -0.2), Vector3(0.26, 1.36, -0.5), 0.2, u: 0.6);
      h.spike(
        Vector3(0.3, 0.92, -0.14),
        Vector3(0.74, 1.14, -0.3),
        0.17,
        u: 0.2,
      );
      h.spike(
        Vector3(-0.28, 0.9, -0.22),
        Vector3(-0.66, 1.06, -0.48),
        0.17,
        u: 0.7,
      );
    case HairStyle.bucketHat:
      // Hair showing under the hat: a fringe and tufts.
      final pad = 0.035 * hh;
      final edge = [
        for (var k = 0; k < _n; k++)
          b.vert(h.around(k.toDouble(), 0.72, pad), _w),
      ];
      h.hang(edge, const [
        _Clump(0.3, flare: 0.06),
        _Clump(0.26, flare: 0.08),
        null,
        _Clump(0.44, flare: 0.02, shift: 0.3),
        _Clump(0.5, shift: 0.1),
        null,
        null,
        _Clump(0.52, shift: -0.1),
        _Clump(0.44, flare: 0.02, shift: -0.3),
        null,
        _Clump(0.26, flare: 0.08),
        _Clump(0.3, flare: 0.06),
      ], pad);
      // The brim is turned up at the front: a chunky fringe shows.
      h.leaf(
        Vector3(-0.16, 0.86, 0.3),
        Vector3(-0.32, 0.58, 0.42),
        0.26,
        u: 0.5,
      );
      h.leaf(
        Vector3(0.02, 0.88, 0.34),
        Vector3(-0.05, 0.54, 0.48),
        0.3,
        u: 0.14,
      );
      h.leaf(Vector3(0.2, 0.86, 0.3), Vector3(0.3, 0.6, 0.42), 0.26, u: 0.26);
      _bucketHat(hat, s);
  }
}

void _bucketHat(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  final (w, f, bk) = headOutline(s, 0.6);
  const rect = Tex.extra;
  List<int> ring(double y, double k, double extra, {double tilt = 0}) => [
    for (final p in ringPoints(
      Vector3(0, s.chinY + y * hh, 0),
      8,
      (w + extra) * k,
      (f + extra) * k,
      (bk + extra) * k,
      square: 0.15,
    ))
      b.vert(Vector3(p.x, p.y + tilt * p.z, p.z), _w),
  ];
  // Pushed back on the head, the brim flipped up at the front.
  final band = ring(0.72, 1, 0.05 * hh, tilt: 0.14);
  final crown = ring(1.02, 0.86, 0.05 * hh, tilt: 0.12);
  final top = ring(1.1, 0.6, 0.05 * hh, tilt: 0.12);
  final brim = ring(0.7, 1.4, 0.05 * hh, tilt: 0.3);
  b.tube([band, crown, top], rect, [0.62, 0.22, 0.04], capEnd: true);
  final c = Vector3(0, s.chinY + 0.75 * hh, 0);
  for (var k = 0; k < 8; k++) {
    final k1 = (k + 1) % 8;
    final u0 = k / 8, u1 = (k + 1) / 8;
    // Top of the brim, and its dark under side.
    b.polyFacing(
      [band[k], band[k1], brim[k1], brim[k]],
      [
        rect.at(u0, 0.64),
        rect.at(u1, 0.64),
        rect.at(u1, 0.84),
        rect.at(u0, 0.84),
      ],
      c - Vector3(0, 0.5 * hh, 0),
    );
    b.polyFacing(
      [band[k], band[k1], brim[k1], brim[k]],
      [
        rect.at(u0, 0.9),
        rect.at(u1, 0.9),
        rect.at(u1, 0.98),
        rect.at(u0, 0.98),
      ],
      c + Vector3(0, 0.6 * hh, 0),
    );
  }
}
