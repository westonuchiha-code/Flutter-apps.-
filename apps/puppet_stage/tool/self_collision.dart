// Does a pose put one part of a character through another? A simple body
// of capsules and balls on the joints (sizes from the character's own
// measurements, a little inside the surface so that only what would show
// counts), checked pair by pair: feet and shins against each other, knees,
// hands and fore arms against the torso, hips, head and thighs, elbows
// against the chest.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';

/// A ball swept from [a] to [b] in the frame of [joint]. With [rx] it is an
/// oval: [radius] deep (front to back) and [rx] wide.
class Part {
  const Part(
    this.name,
    this.joint,
    this.a,
    this.b,
    this.radius, {
    this.rx,
    this.group = '',
  });
  final String name, joint, group;
  final Vector3 a, b;
  final double radius;
  final double? rx;
}

/// One part inside another: [depth] metres; moving [a] along [normal]
/// (or [b] the other way) takes it out.
class Hit {
  Hit(this.a, this.b, this.depth, this.normal, [this.at, this.local]);
  final String a, b;
  final double depth;
  final Vector3 normal;

  /// [normal] in the frame of [b]'s joint.
  final Vector3? local;

  /// Where in the world the two meet (halfway between their nearest
  /// points).
  final Vector3? at;
  String get pair => '$a-$b';
  @override
  String toString() => '$pair ${(depth * 100).toStringAsFixed(1)} cm';
}

/// World position and turn of every joint under [root].
Map<String, Matrix4> jointWorlds(Node root) {
  final out = <String, Matrix4>{};
  root.visit(Matrix4.identity(), (n, w) {
    if (n.name.isNotEmpty && n.mesh == null) out[n.name] = w.clone();
  });
  return out;
}

class BodyShape {
  BodyShape(this.parts, this.pairs, {this.restByDirection = false});

  /// Whether a resting overlap is forgiven only in its own direction: a
  /// chunky body's fore arm touches its sides at rest, which must not
  /// hide the same fore arm pushed into its stomach.
  final bool restByDirection;

  /// The collision body of a facet character (Juno, Kei, Bo ...). With
  /// [upperArms] the upper arms are in it too (against the torso, the
  /// head and the other arm; see tool/kid_clipping_test.dart).
  ///
  /// With [restByDirection] a pair's resting overlap is only forgiven
  /// where it meets the same way it does at rest (see [check]).
  factory BodyShape.facet(
    FacetSpec s, {
    bool upperArms = false,
    bool restByDirection = false,
  }) {
    final parts = <Part>[];
    // The torso: an oval slice between each two rings of its outline, on
    // the joint that carries it.
    for (var i = 0; i + 2 < s.torso.length; i++) {
      final lo = s.torso[i], hi = s.torso[i + 1];
      if ((hi.y - lo.y).abs() < 0.02) continue;
      final mid = (lo.y + hi.y) / 2;
      final (joint, jy) = mid < s.spineY
          ? ('hips', s.hipsY)
          : mid < s.chestY
          ? ('spine', s.spineY)
          : ('chest', s.chestY);
      final rz = (lo.front + lo.back + hi.front + hi.back) / 4 * 0.88;
      final rx = (lo.w + hi.w) / 2 * 0.88;
      parts.add(
        Part(
          'torso$i',
          joint,
          Vector3(0, lo.y - jy + rz * 0.5, 0),
          Vector3(0, hi.y - jy - rz * 0.5, 0),
          rz,
          rx: math.max(rx, rz),
          group: 'torso',
        ),
      );
    }
    final headY = s.chinY + s.head.height * 0.08;
    parts.add(
      Part(
        'head',
        'head',
        Vector3(0, s.chinY + s.head.height * 0.5 - headY, s.headZ),
        Vector3(0, s.chinY + s.head.height * 0.55 - headY, s.headZ),
        s.head.height * 0.37 * s.head.width,
        group: 'head',
      ),
    );
    for (final n in ['L', 'R']) {
      final side = n == 'L' ? 1.0 : -1.0;
      if (upperArms) {
        // From below the shoulder (which is always inside the torso) to
        // short of the elbow (the elbow ball has that).
        parts.add(
          Part(
            'upperArm$n',
            'upperArm$n',
            Vector3(0, -s.upperArm * 0.4, 0),
            Vector3(0, -s.upperArm * 0.8, 0),
            0.04,
            group: 'upper$n',
          ),
        );
      }
      parts.addAll([
        Part(
          'foreArm$n',
          'lowerArm$n',
          Vector3(0, -s.foreArm * 0.25, 0),
          Vector3(0, -s.foreArm, 0),
          0.04,
          group: 'arm$n',
        ),
        Part(
          'elbow$n',
          'lowerArm$n',
          Vector3.zero(),
          Vector3.zero(),
          0.04,
          group: 'elbow$n',
        ),
        Part(
          'hand$n',
          'hand$n',
          Vector3(0, -s.handLen * 0.3, 0),
          Vector3(0, -s.handLen * 0.7, 0),
          0.032,
          group: 'arm$n',
        ),
        Part(
          'thigh$n',
          'upperLeg$n',
          Vector3(0, -0.1, 0),
          Vector3(side * s.stance / 2, s.kneeY - s.legTopY, 0),
          0.05,
          group: 'thigh$n',
        ),
        Part(
          'knee$n',
          'lowerLeg$n',
          Vector3.zero(),
          Vector3.zero(),
          0.046,
          group: 'knee$n',
        ),
        Part(
          'shin$n',
          'lowerLeg$n',
          Vector3(0, -0.06, 0),
          Vector3(side * s.stance / 2, s.ankleY - s.kneeY, 0),
          0.048,
          group: 'leg$n',
        ),
        Part(
          'foot$n',
          'foot$n',
          Vector3(0, s.shoeH * 0.45 - s.ankleY, -s.footLen * 0.3 + 0.07),
          Vector3(0, s.shoeH * 0.45 - s.ankleY, s.footLen * 0.7 - 0.075),
          s.footW * 0.44,
          group: 'leg$n',
        ),
      ]);
    }
    return BodyShape(parts, restByDirection: restByDirection, [
      if (upperArms) ...const [
        ('upperL', 'torso'),
        ('upperR', 'torso'),
        ('upperL', 'head'),
        ('upperR', 'head'),
        ('armL', 'upperR'),
        ('armR', 'upperL'),
        ('upperL', 'upperR'),
      ],
      ('legL', 'legR'),
      ('kneeL', 'kneeR'),
      ('kneeL', 'legR'),
      ('kneeR', 'legL'),
      ('armL', 'torso'),
      ('armR', 'torso'),
      ('armL', 'head'),
      ('armR', 'head'),
      ('armL', 'thighL'),
      ('armL', 'thighR'),
      ('armR', 'thighL'),
      ('armR', 'thighR'),
      ('elbowL', 'torso'),
      ('elbowR', 'torso'),
      ('armL', 'armR'),
    ]);
  }

  final List<Part> parts;

  /// Which groups of parts are checked against which.
  final List<(String, String)> pairs;

  /// Overlap of each pair standing at rest (the body as it was made is
  /// not a fault): taken off what [check] finds.
  final rest = <String, double>{};

  /// Which way each resting overlap meets (in the second part's frame).
  final restWay = <String, Vector3>{};

  /// Measures the resting overlaps from [worlds] (the bind pose).
  void calibrate(Map<String, Matrix4> worlds) {
    rest.clear();
    restWay.clear();
    for (final h in _raw(worlds)) {
      if (h.depth > (rest[h.pair] ?? 0)) {
        rest[h.pair] = h.depth;
        if (h.local != null) restWay[h.pair] = h.local!;
      }
    }
  }

  /// The resting overlap of [h]'s pair forgiven in its pose.
  double _allowed(Hit h) {
    final r = rest[h.pair] ?? 0;
    if (!restByDirection || r == 0) return r;
    final w = restWay[h.pair];
    if (w == null || h.local == null) return r;
    return r * w.dot(h.local!).clamp(0.0, 1.0);
  }

  /// Every pair of parts that overlap by more than [over] in the pose
  /// [worlds] ([jointWorlds]), deepest first.
  ///
  /// With [pad] every pair must also keep that much room between them
  /// (metres): what comes closer counts as overlapping by the missing
  /// room.
  List<Hit> check(
    Map<String, Matrix4> worlds, {
    double over = 0,
    double pad = 0,
  }) {
    final out = <Hit>[];
    for (final h in _raw(worlds, pad)) {
      final d = h.depth - _allowed(h);
      if (d > over) out.add(Hit(h.a, h.b, d, h.normal, h.at, h.local));
    }
    out.sort((p, q) => q.depth.compareTo(p.depth));
    return out;
  }

  List<Hit> _raw(Map<String, Matrix4> worlds, [double pad = 0]) {
    final out = <Hit>[];
    for (final (ga, gb) in pairs) {
      for (final a in parts) {
        if (a.group != ga) continue;
        final wa = worlds[a.joint];
        if (wa == null) continue;
        for (final b in parts) {
          if (b.group != gb) continue;
          final wb = worlds[b.joint];
          if (wb == null) continue;
          final h = b.rx != null
              ? _oval(a, wa, b, wb, pad)
              : _round(a, wa, b, wb, pad);
          if (h != null) out.add(h);
        }
      }
    }
    return out;
  }

  static Hit? _round(Part a, Matrix4 wa, Part b, Matrix4 wb, double pad) {
    final a0 = wa.transformed3(a.a), a1 = wa.transformed3(a.b);
    final b0 = wb.transformed3(b.a), b1 = wb.transformed3(b.b);
    final (p, q) = closestOnSegments(a0, a1, b0, b1);
    final d = p - q;
    final dist = d.length;
    final depth = a.radius + b.radius + pad - dist;
    if (depth <= 0) return null;
    final n = dist < 1e-6 ? Vector3(1, 0, 0) : d / dist;
    return Hit(
      a.name,
      b.name,
      depth,
      n,
      (p + q) * 0.5,
      wb.getRotation().transposed().transformed(n),
    );
  }

  /// [a] (round) against the oval [b], in b's own frame with the width
  /// squeezed to a circle.
  static Hit? _oval(Part a, Matrix4 wa, Part b, Matrix4 wb, double pad) {
    final inv = Matrix4.inverted(wb);
    final k = b.radius / b.rx!;
    Vector3 local(Vector3 v) {
      final l = inv.transformed3(wa.transformed3(v));
      return Vector3(l.x * k, l.y, l.z);
    }

    final (p, q) = closestOnSegments(local(a.a), local(a.b), b.a, b.b);
    final d = p - q;
    final dist = d.length;
    final depth = a.radius + b.radius + pad - dist;
    if (depth <= 0) return null;
    // Back out of the squeeze: the way out is steeper across the width.
    final nl = dist < 1e-6 ? Vector3(0, 0, 1) : Vector3(d.x * k, d.y, d.z);
    nl.normalize();
    final n = wb.getRotation().transformed(nl);
    final m = (p + q) * 0.5;
    return Hit(
      a.name,
      b.name,
      depth,
      n,
      wb.transformed3(Vector3(m.x / k, m.y, m.z)),
      nl,
    );
  }
}

/// The nearest points of the segments [a0]-[a1] and [b0]-[b1].
(Vector3, Vector3) closestOnSegments(
  Vector3 a0,
  Vector3 a1,
  Vector3 b0,
  Vector3 b1,
) {
  final d1 = a1 - a0, d2 = b1 - b0, r = a0 - b0;
  final a = d1.dot(d1), e = d2.dot(d2), f = d2.dot(r);
  double s, t;
  if (a < 1e-12 && e < 1e-12) {
    return (a0, b0);
  }
  if (a < 1e-12) {
    s = 0;
    t = (f / e).clamp(0.0, 1.0);
  } else {
    final c = d1.dot(r);
    if (e < 1e-12) {
      t = 0;
      s = (-c / a).clamp(0.0, 1.0);
    } else {
      final b = d1.dot(d2);
      final den = a * e - b * b;
      s = den > 1e-12 ? ((b * f - c * e) / den).clamp(0.0, 1.0) : 0.0;
      t = (b * s + f) / e;
      if (t < 0) {
        t = 0;
        s = (-c / a).clamp(0.0, 1.0);
      } else if (t > 1) {
        t = 1;
        s = ((b - c) / a).clamp(0.0, 1.0);
      }
    }
  }
  return (a0 + d1 * s, b0 + d2 * t);
}
