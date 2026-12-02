import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'body.dart';
import 'era.dart';
import 'geometry.dart';
import 'rig.dart';
import 'spec.dart';

/// Things held in the hands: each follows its hand joint, its grip on
/// [gripCentre] (the fist is built round the same spot).
void buildProps(
  SkinBuilder b,
  SkinBuilder hard,
  Proportions p,
  EraStyle era,
  Swatches sw,
) {
  final k = p.height / 1.75;
  final round = era.detail >= 2 ? 10 : (era.detail == 1 ? 8 : 6);
  for (final side in [1.0, -1.0]) {
    final prop = p.spec.held(side);
    if (prop == HeldProp.none) continue;
    final g = gripCentre(p, side);
    final w = {J.hand(side): 1.0};
    // A tube along [axis] through the grip: (distance along, radius).
    void tube(
      Vector3 axis,
      List<(double, double)> profile,
      int color, {
      Vector3? from,
      SkinBuilder? into,
      int? sides,
      bool caps = true,
    }) {
      final a = axis.normalized();
      var ref = Vector3(1, 0, 0);
      if (a.cross(ref).length2 < 1e-4) ref = Vector3(0, 1, 0);
      final sx = a.cross(ref).normalized();
      final fz = sx.cross(a).normalized();
      final uv = sw.uv(color);
      loft(
        into ?? b,
        [
          for (final (d, r) in profile)
            Station((from ?? g) + a * (d * k), r * k, r * k, w: w),
        ],
        sides: sides ?? round,
        rect: UvRect(uv.$1, uv.$2, uv.$1, uv.$2),
        side: sx,
        front: fz,
        capStart: caps,
        capEnd: caps,
      );
    }

    switch (prop) {
      case HeldProp.mic || HeldProp.micCable:
        // Head to the front (the thumb side), tipped up a little.
        final axis = Vector3(0, 0.3, 1);
        if (era.detail == 0) {
          tube(axis, const [(-0.085, 0.015), (0.07, 0.019)], 0xFF1C1C22);
        } else {
          tube(axis, const [
            (-0.085, 0.013),
            (-0.08, 0.0155),
            (0.05, 0.0175),
            (0.066, 0.02),
          ], 0xFF1C1C22);
          tube(axis, const [(0.066, 0.0215), (0.08, 0.0225)], 0xFFC8A040);
        }
        final head = g + axis.normalized() * (0.112 * k);
        final a = axis.normalized();
        final r = 0.034 * k;
        ballAlong(b, head, a, r, w, sw.uv(0xFFAEB4BE), round, era.detail);
        if (era.detail > 0) {
          tube(
            axis,
            const [(0.106, 0.0352), (0.118, 0.0352)],
            0xFF6E747E,
            caps: false,
          );
        }
        if (prop == HeldProp.micCable) {
          // A cable from the handle down and round to the hip: its far
          // end follows the hips, so it trails through every move.
          final end = Vector3(
            side * p.hipW * 0.75,
            p.hipsY + 0.02 * p.shoulderLine,
            -p.hipBack * 0.7,
          );
          final start = g + axis.normalized() * (-0.085 * k);
          final c = sw.uv(0xFF141418);
          const n = 7;
          final pts = <Vector3>[];
          for (var i = 0; i <= n; i++) {
            final t = i / n;
            final sag = math.sin(math.pi * t) * 0.22 * k;
            pts.add(
              start +
                  (end - start) * t +
                  Vector3(side * 0.03 * k * math.sin(math.pi * t), -sag, 0),
            );
          }
          final rings = <List<int>>[];
          const cs = 3;
          for (var i = 0; i <= n; i++) {
            final t = i / n;
            final dir = (pts[math.min(n, i + 1)] - pts[math.max(0, i - 1)])
                .normalized();
            var ref = Vector3(0, 0, 1);
            if (dir.cross(ref).length2 < 1e-4) ref = Vector3(1, 0, 0);
            final u = dir.cross(ref).normalized();
            final v = u.cross(dir).normalized();
            final hipK = (t * t * (3 - 2 * t)).clamp(0.0, 1.0);
            rings.add([
              for (var q = 0; q < cs; q++)
                b.vertex(
                  pts[i] +
                      u * (math.cos(2 * math.pi * q / cs) * 0.006 * k) +
                      v * (math.sin(2 * math.pi * q / cs) * 0.006 * k),
                  {J.hand(side): 1 - hipK, J.hips: hipK},
                ),
            ]);
          }
          for (var i = 0; i < n; i++) {
            final mid = (pts[i] + pts[i + 1]) / 2;
            for (var q = 0; q < cs; q++) {
              final a0 = rings[i][q], a1 = rings[i][(q + 1) % cs];
              final b0 = rings[i + 1][q], b1 = rings[i + 1][(q + 1) % cs];
              b.triangle(a0, a1, b1, c, c, c, inside: mid);
              b.triangle(a0, b1, b0, c, c, c, inside: mid);
            }
          }
          for (final (ring, inside) in [
            (rings.first, pts[1]),
            (rings.last, pts[n - 1]),
          ]) {
            b.triangle(ring[0], ring[1], ring[2], c, c, c, inside: inside);
          }
        }
      case HeldProp.sprayCan:
        final axis = Vector3(0, 0.25, 1);
        tube(axis, const [
          (-0.09, 0.027),
          (0.07, 0.027),
          (0.085, 0.02),
        ], p.spec.outfit.accent);
        tube(axis, const [(0.085, 0.012), (0.105, 0.012)], 0xFFE8E8EC);
      case HeldProp.record:
        // A 12-inch held by its edge, flat against the leg.
        final c = g + Vector3(0, -0.13 * k, 0.02 * k);
        tube(
          Vector3(1, 0, 0),
          const [(-0.002, 0.15), (0.002, 0.15)],
          0xFF121214,
          from: c,
          sides: era.detail >= 2 ? 16 : (era.detail == 1 ? 12 : 8),
        );
        // The label, on the side that shows.
        for (final s in [side]) {
          tube(
            Vector3(s, 0, 0),
            const [(0.002, 0.05), (0.0035, 0.05)],
            p.spec.outfit.accent,
            from: c,
            sides: era.detail >= 1 ? 8 : 6,
          );
        }
      case HeldProp.boombox:
        // Carried by its handle, hanging below the fist.
        final c = sw.uv(0xFF2A2C34), sp = sw.uv(0xFF0E0E12);
        final silver = sw.uv(0xFFB8BCC4);
        final box = g + Vector3(0, -0.2 * k, 0);
        bevelBox(
          hard,
          box,
          0.13 * k,
          0.26 * k,
          0.48 * k,
          w,
          uv: c,
          bevel: 0.12,
        );
        for (final z in [0.13, -0.13]) {
          // Speakers on the side away from the leg.
          for (final s in [side]) {
            tube(
              Vector3(s, 0, 0),
              const [(0.065, 0.085), (0.07, 0.07)],
              0xFF0E0E12,
              from: box + Vector3(0, -0.02 * k, z * k),
              into: hard,
              sides: 8,
            );
          }
        }
        bevelBox(
          hard,
          box + Vector3(0, 0.07 * k, 0),
          0.14 * k,
          0.07 * k,
          0.16 * k,
          w,
          uv: silver,
          bevel: 0.1,
        );
        // The handle: two posts and the bar in the fist.
        for (final z in [0.14, -0.14]) {
          bevelBox(
            hard,
            box + Vector3(0, 0.165 * k, z * k),
            0.02 * k,
            0.08 * k,
            0.02 * k,
            w,
            uv: sp,
            bevel: 0,
          );
        }
        tube(Vector3(0, 0, 1), const [
          (-0.15, 0.011),
          (0.15, 0.011),
        ], 0xFF0E0E12);
      case HeldProp.none:
    }
  }
}

/// A ball whose poles lie along [axis].
void ballAlong(
  SkinBuilder b,
  Vector3 c,
  Vector3 axis,
  double r,
  Weights w,
  (double, double) uv,
  int sides,
  int detail,
) {
  final a = axis.normalized();
  var ref = Vector3(1, 0, 0);
  if (a.cross(ref).length2 < 1e-4) ref = Vector3(0, 1, 0);
  final sx = a.cross(ref).normalized();
  final fz = sx.cross(a).normalized();
  final rings = detail >= 2 ? 6 : (detail == 1 ? 5 : 4);
  loft(
    b,
    [
      for (var i = 1; i < rings; i++)
        () {
          final t = -math.pi / 2 + math.pi * i / rings;
          return Station(
            c + a * (math.sin(t) * r),
            math.cos(t) * r,
            math.cos(t) * r,
            w: w,
          );
        }(),
    ],
    sides: sides,
    rect: UvRect(uv.$1, uv.$2, uv.$1, uv.$2),
    side: sx,
    front: fz,
    capStartBulge: r * (1 - math.cos(math.pi / rings)),
    capEndBulge: r * (1 - math.cos(math.pi / rings)),
  );
}
