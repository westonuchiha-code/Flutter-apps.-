import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'era.dart';
import 'geometry.dart';
import 'rig.dart';
import 'spec.dart';

/// The head texture: the face seen from the front fills the left three
/// quarters; the right quarter holds solid swatches.
abstract final class HeadTex {
  static const faceU = 0.75;
  static const skin = (0.875, 0.125);
  static const hair = (0.875, 0.375);
  static const light = (0.875, 0.625);
  static const dark = (0.875, 0.875);
}

/// One ring of the head: f (0 chin .. 1 crown), half width, front and back
/// reach, squareness, centre forward offset (all × head height), detail.
typedef HeadKey = (
  double f,
  double hw,
  double zf,
  double zb,
  double p,
  double zc,
  int min,
);

/// The head's shape for a body plan, in head-joint space (the joint sits
/// where the neck meets the skull; the chin is below it, the crown above).
class HeadShape {
  HeadShape(this.plan, this.hh, {this.fem = 0}) : keys = _keys(plan, fem);

  final BodyPlan plan;

  /// Chin to crown, metres.
  final double hh;
  final double fem;
  final List<HeadKey> keys;

  /// Chin position below the joint, as a fraction of [hh].
  static const chin = 0.24;

  bool get round => plan != BodyPlan.human && plan != BodyPlan.robot;

  static List<HeadKey> _keys(BodyPlan plan, double fem) {
    if (plan == BodyPlan.human || plan == BodyPlan.robot) {
      final j = 1 - 0.16 * fem; // softer, narrower jaw
      return [
        (0.0, 0.07 * j, 0.06, 0.05, 2.0, 0.31, 1),
        (0.035, 0.15 * j, 0.11, 0.12, 2.0, 0.27, 0),
        (0.12, 0.26 * j, 0.25, 0.25, 2.1, 0.13, 1),
        (0.22, 0.325 * j, 0.36, 0.33, 2.4, 0.06, 0),
        (0.33, 0.355, 0.415, 0.4, 2.6, 0.03, 0),
        (0.44, 0.372, 0.43, 0.44, 2.7, 0.02, 1),
        (0.55, 0.38, 0.425, 0.48, 2.8, 0.01, 0),
        (0.665, 0.386, 0.445, 0.5, 2.8, 0.0, 1),
        (0.8, 0.362, 0.4, 0.49, 2.5, -0.012, 0),
        (0.92, 0.262, 0.27, 0.38, 2.3, -0.03, 0),
      ];
    }
    // Cartoon and animal heads: a big round cranium, a small jaw.
    final bear = plan == BodyPlan.bear || plan == BodyPlan.dog;
    final w = bear ? 1.06 : 1.0;
    return [
      (0.0, 0.1 * w, 0.1, 0.08, 2.0, 0.18, 1),
      (0.05, 0.27 * w, 0.28, 0.24, 2.0, 0.1, 0),
      (0.17, 0.4 * w, 0.42, 0.38, 2.2, 0.05, 1),
      (0.32, 0.47 * w, 0.48, 0.46, 2.3, 0.02, 0),
      (0.5, 0.5 * w, 0.5, 0.5, 2.3, 0.0, 0),
      (0.66, 0.49 * w, 0.48, 0.5, 2.3, 0.0, 1),
      (0.8, 0.43 * w, 0.42, 0.45, 2.2, 0.0, 0),
      (0.93, 0.29 * w, 0.28, 0.31, 2.1, 0.0, 0),
    ];
  }

  /// Ring values at [f] (interpolated).
  (double hw, double zf, double zb, double p, double zc) at(double f) {
    final k = keys;
    if (f <= k.first.$1) {
      return (k.first.$2, k.first.$3, k.first.$4, k.first.$5, k.first.$6);
    }
    for (var i = 0; i + 1 < k.length; i++) {
      final a = k[i], b = k[i + 1];
      if (f <= b.$1) {
        final t = (f - a.$1) / (b.$1 - a.$1);
        double l(double x, double y) => x + (y - x) * t;
        return (
          l(a.$2, b.$2),
          l(a.$3, b.$3),
          l(a.$4, b.$4),
          l(a.$5, b.$5),
          l(a.$6, b.$6),
        );
      }
    }
    // Above the last ring: close towards the crown.
    final a = k.last;
    final t = ((f - a.$1) / (1 - a.$1)).clamp(0.0, 1.0);
    final r = math.sqrt(math.max(0, 1 - t * t));
    return (a.$2 * r, a.$3 * r, a.$4 * r, a.$5, a.$6);
  }

  double y(double f) => (f - chin) * hh;

  /// A point on the head's surface at angle [phi] (0 front, π/2 its left)
  /// and height [f], pushed [out] metres outward.
  Vector3 surface(double phi, double f, {double out = 0}) {
    final (hw, zf, zb, p, zc) = at(f);
    final (x, z) = ringPoint(
      phi,
      hw * hh + out,
      zf * hh + out,
      zb * hh + out,
      p,
    );
    return Vector3(x, y(f), z + zc * hh);
  }

  /// Half width of the face picture (the front projection's reach).
  double get faceHalf => (round ? 0.52 : 0.42) * hh;

  /// Texture coordinates of a head-space point in the front projection.
  (double, double) faceUv(Vector3 p) {
    final u = (0.5 + p.x / faceHalf * 0.5).clamp(0.0, 1.0) * HeadTex.faceU;
    final f = p.y / hh + chin;
    return (u, (1 - f).clamp(0.0, 1.0));
  }

  /// Where the hair starts at angle [phi] (as f), for [style].
  static double hairline(HairStyle style, double phi) {
    if (style == HairStyle.none) return 2;
    final a = phi.abs(); // 0 front .. π back
    final front = switch (style) {
      HairStyle.fade => 0.82,
      HairStyle.mohawk => 0.9,
      HairStyle.swept => 0.85,
      _ => 0.8,
    };
    final back = switch (style) {
      HairStyle.fade || HairStyle.mohawk => 0.36,
      _ => 0.3,
    };
    if (a < 0.9) return front + (a / 0.9) * -0.08; // temples a bit lower
    if (a < 1.75) {
      return lerp(front - 0.08, 0.58, (a - 0.9) / 0.85); // above the ears
    }
    return lerp(0.58, back, ((a - 1.75) / (math.pi - 1.75)).clamp(0, 1));
  }
}

/// The head: a loft with its face projected from the front, a nose and
/// ears (or a muzzle and animal ears). All follows the head joint.
void buildHead(
  SkinBuilder b,
  Proportions p,
  HeadShape shape,
  EraStyle era,
  Swatches sw,
) {
  final hh = shape.hh;
  final at = Vector3(0, p.headY, 0);
  final w = {J.head: 1.0};
  final keys = [
    for (final k in shape.keys)
      if (k.$7 <= era.rings) k,
  ];
  final st = <Station>[
    for (final k in keys)
      () {
        final f = k.$1;
        final weights = f < 0.1 ? {J.head: 0.92, J.neck: 0.08} : w;
        return Station(
          at + Vector3(0, shape.y(f), k.$6 * hh),
          k.$2 * hh,
          k.$3 * hh,
          zb: k.$4 * hh,
          p: k.$5,
          w: weights,
          v: 1 - f,
        );
      }(),
  ];
  final from = b.triangleCount;
  final topF = keys.last.$1;
  loft(
    b,
    st,
    sides: era.headSides,
    rect: const UvRect(0, 0, 0.75, 1),
    capStartBulge: -0.02 * hh,
    capEndBulge: (1 - topF) * hh * 0.9,
  );
  final hairStyle = p.spec.hair;
  final animal = p.plan.animal;
  final mascot = p.plan == BodyPlan.mascot;
  b.retexture(from, b.triangleCount, (cs, n) {
    final c = (cs[0] + cs[1] + cs[2]) / 3 - at;
    final phi = math.atan2(c.x, c.z - 0.02 * hh);
    final f = c.y / hh + HeadShape.chin;
    final front = n.z > 0.2 && c.z > -0.02 * hh;
    if (front && c.x.abs() < shape.faceHalf * 0.98 && f > -0.05) {
      return ([for (final q in cs) shape.faceUv(q - at)], Slot.head);
    }
    final hairy =
        !animal && !mascot && f > HeadShape.hairline(hairStyle, phi) - 0.02;
    return (List.filled(3, hairy ? HeadTex.hair : HeadTex.skin), Slot.head);
  });

  if (p.plan == BodyPlan.human) {
    _nose(b, at, shape, era);
    _ears(b, at, shape, era, w);
  } else if (mascot) {
    // A round button nose.
    final tip = shape.surface(0, 0.42) + Vector3(0, 0, 0.02 * hh);
    ball(
      b,
      at + tip,
      Vector3.all(0.075 * hh),
      w,
      sides: math.max(6, era.limbSides),
      rings: era.detail >= 1 ? 4 : 3,
      uv: HeadTex.dark,
      slot: Slot.head,
    );
    _ears(b, at, shape, era, w, size: 1.2);
  } else if (animal) {
    _muzzle(b, at, shape, era, p.plan);
    _animalEars(b, at, shape, era, p.plan, sw);
  }
}

void _nose(SkinBuilder b, Vector3 at, HeadShape s, EraStyle era) {
  final hh = s.hh;
  final w = {J.head: 1.0};
  Vector3 face(double x, double f, double out) {
    final sp = s.surface(0, f);
    return at + Vector3(x, sp.y, sp.z + out);
  }

  final top = b.vertex(face(0, 0.6, -0.006 * hh), w);
  final tip = b.vertex(face(0, 0.43, 0.085 * hh), w);
  final l = b.vertex(face(0.068 * hh, 0.415, 0.006 * hh), w);
  final r = b.vertex(face(-0.068 * hh, 0.415, 0.006 * hh), w);
  final u = b.vertex(face(0, 0.395, 0.03 * hh), w);
  final inside = face(0, 0.47, -0.05 * hh);
  final from = b.triangleCount;
  const z = (0.0, 0.0);
  final tris = era.detail >= 2
      ? [
          [top, l, tip],
          [top, tip, r],
          [l, u, tip],
          [tip, u, r],
        ]
      : [
          [top, l, tip],
          [top, tip, r],
          [l, r, tip],
        ];
  for (final t in tris) {
    b.triangle(t[0], t[1], t[2], z, z, z, slot: Slot.head, inside: inside);
  }
  b.retexture(from, b.triangleCount, (cs, n) {
    return ([for (final q in cs) s.faceUv(q - at)], Slot.head);
  });
}

void _ears(
  SkinBuilder b,
  Vector3 at,
  HeadShape s,
  EraStyle era,
  Weights w, {
  double size = 1,
}) {
  final hh = s.hh;
  for (final side in [1.0, -1.0]) {
    final sp = s.surface(side * math.pi / 2, 0.48);
    ball(
      b,
      at + sp + Vector3(side * 0.012 * hh, 0, -0.06 * hh),
      Vector3(0.035 * hh, 0.12 * hh, 0.07 * hh) * size,
      w,
      sides: era.detail >= 2 ? 6 : 4,
      rings: era.detail >= 1 ? 3 : 2,
      uv: HeadTex.skin,
      slot: Slot.head,
      shade: 0.9,
    );
  }
}

void _muzzle(
  SkinBuilder b,
  Vector3 at,
  HeadShape s,
  EraStyle era,
  BodyPlan plan,
) {
  final hh = s.hh;
  final w = {J.head: 1.0};
  final (len, wide, high, f0) = switch (plan) {
    BodyPlan.fox => (0.42, 0.2, 0.17, 0.33),
    BodyPlan.cat => (0.12, 0.2, 0.15, 0.33),
    BodyPlan.dog => (0.3, 0.24, 0.2, 0.3),
    _ => (0.2, 0.25, 0.2, 0.3), // bear
  };
  final base = s.surface(0, f0);
  final sides = math.max(6, era.limbSides);
  final st = <Station>[
    Station(
      at + Vector3(0, base.y, base.z - 0.12 * hh),
      wide * hh,
      high * hh,
      w: w,
      v: 0,
    ),
    Station(
      at + Vector3(0, base.y - 0.01 * hh, base.z + len * 0.45 * hh),
      wide * 0.82 * hh,
      high * 0.85 * hh,
      zb: high * 0.8 * hh,
      w: w,
      v: 0.5,
      minDetail: 1,
    ),
    Station(
      at + Vector3(0, base.y - 0.015 * hh, base.z + len * hh),
      wide * 0.55 * hh,
      high * 0.6 * hh,
      zb: high * 0.55 * hh,
      w: w,
      v: 1,
    ),
  ];
  loft(
    b,
    st,
    sides: sides,
    rect: const UvRect(0, 0, 0, 0),
    side: Vector3(1, 0, 0),
    front: Vector3(0, 1, 0),
    uvAt: (pp, ring, k) => HeadTex.light,
    slot: Slot.head,
    capStart: false,
    capEndBulge: 0.03 * hh,
  );
  // The nose on the tip.
  ball(
    b,
    at + Vector3(0, base.y + high * 0.42 * hh, base.z + len * hh + 0.02 * hh),
    Vector3(wide * 0.42, high * 0.32, high * 0.3) * hh,
    w,
    sides: era.detail >= 2 ? 8 : 5,
    rings: 3,
    uv: HeadTex.dark,
    slot: Slot.head,
  );
}

void _animalEars(
  SkinBuilder b,
  Vector3 at,
  HeadShape s,
  EraStyle era,
  BodyPlan plan,
  Swatches sw,
) {
  final hh = s.hh;
  final w = {J.head: 1.0};
  for (final side in [1.0, -1.0]) {
    switch (plan) {
      case BodyPlan.fox || BodyPlan.cat:
        final big = plan == BodyPlan.fox ? 1.25 : 1.0;
        final root = s.surface(side * 0.62, 0.86, out: -0.02 * hh);
        final tip =
            root + Vector3(side * 0.13 * hh, 0.42 * hh * big, -0.02 * hh);
        strand(
          b,
          [
            (at + root, 0.15 * hh * big),
            (at + root + (tip - root) * 0.55, 0.1 * hh * big),
            (at + tip, 0.01 * hh),
          ],
          w,
          sides: 4,
          uv: HeadTex.skin,
          slot: Slot.head,
          flatten: 0.4,
          up: Vector3(0, 0, 1),
        );
      case BodyPlan.dog:
        // Floppy ears down the sides.
        final root = s.surface(side * 1.45, 0.82, out: 0.0);
        strand(
          b,
          [
            (at + root, 0.12 * hh),
            (
              at + root + Vector3(side * 0.1 * hh, -0.18 * hh, 0.02 * hh),
              0.13 * hh,
            ),
            (
              at + root + Vector3(side * 0.12 * hh, -0.4 * hh, 0.04 * hh),
              0.08 * hh,
            ),
          ],
          w,
          sides: 4,
          uv: HeadTex.hair,
          slot: Slot.head,
          flatten: 0.35,
          pointed: false,
          up: Vector3(1, 0, 0),
        );
      case _:
        // Bear: round ears on top.
        final root = s.surface(side * 0.75, 0.88, out: 0.0);
        ball(
          b,
          at + root + Vector3(side * 0.04 * hh, 0.06 * hh, -0.02 * hh),
          Vector3(0.13 * hh, 0.13 * hh, 0.06 * hh),
          w,
          sides: era.detail >= 1 ? 8 : 6,
          rings: 3,
          uv: HeadTex.skin,
          slot: Slot.head,
        );
    }
  }
}

/// A tail on the hips (animals).
void buildTail(SkinBuilder b, Proportions p, EraStyle era, Swatches sw) {
  final bb = p.shoulderLine;
  final root = Vector3(0, p.legTopY + 0.02 * bb, -p.hipBack * 0.85);
  final (len, r, curl) = switch (p.plan) {
    BodyPlan.fox => (0.5 * bb, 0.06 * bb, 0.25),
    BodyPlan.cat => (0.55 * bb, 0.022 * bb, 0.7),
    BodyPlan.dog => (0.3 * bb, 0.03 * bb, 0.9),
    _ => (0.06 * bb, 0.04 * bb, 0.0),
  };
  final pts = <(Vector3, double)>[];
  const n = 6;
  for (var i = 0; i <= n; i++) {
    final t = i / n;
    final a = t * (0.6 + curl);
    final pos =
        root +
        Vector3(
          0,
          -0.05 * bb * t + math.sin(a) * len * 0.5 * curl,
          -math.cos(a * 0.5) * len * t,
        );
    final fluff = p.plan == BodyPlan.fox
        ? math.sin(math.pi * math.min(1, t * 1.2)) * 0.9 + 0.35
        : 1 - t * 0.5;
    pts.add((pos, r * fluff + 0.004));
  }
  strand(
    b,
    pts,
    {J.hips: 1},
    sides: math.max(5, era.limbSides - 2),
    uv: HeadTex.skin,
    rect: Atlas.hair,
    slot: Slot.atlas,
  );
}
