// Copied unchanged from apps/puppet_stage/lib/src/moves_human.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// Human timing for the hand-keyed moves. A move is written as a few poses;
// played straight from one to the next it looks like a machine: every joint
// starts and stops on the same frame, at a constant speed. [humanMove]
// turns those poses into the motion of a body:
//
//  * eases: each joint slows into a pose and out of it, and flows through
//    the poses it only passes (a curve through the keys that never
//    overshoots them, so feet stay where they were keyed);
//  * overlap: the body leads and the far ends follow. The chest moves a
//    moment after the hips, the head after the chest, the fore arm after
//    the upper arm, the hand last;
//  * breath in the loops long enough to hold one;
//  * a layer per move where the keys leave the body stiff ([_layers]): the
//    pelvis turning against the shoulders in a walk, weight shifting from
//    foot to foot while standing.
//
// The move keeps its id, length and loop; only the keys between change.
import 'dart:math' as math;

import 'moves.dart';

/// How long after the hips each joint follows, in seconds (at full length;
/// shorter in quick moves). Legs, feet and the hips' own travel do not lag:
/// the keys place the feet.
const _lag = <String, double>{
  'spine': 0.012,
  'chest': 0.03,
  'neck': 0.05,
  'head': 0.07,
  'upperArmL': 0.035,
  'upperArmR': 0.035,
  'lowerArmL': 0.085,
  'lowerArmR': 0.085,
  'handL': 0.13,
  'handR': 0.13,
};

/// Moves left exactly as keyed (a robot should move like one).
const _asKeyed = {'robot'};

typedef _Layer = Pose Function(double phase);

const _tau = 2 * math.pi;

/// Breathing: the chest rises, the shoulders with it, the head stays level.
Pose _breath(double phase, [double size = 1]) {
  final s = math.sin(_tau * phase) * size;
  return {
    'spine': (-0.5 * s, 0, 0),
    'chest': (-1.3 * s, 0, 0),
    'neck': (0.9 * s, 0, 0),
    'head': (0.6 * s, 0, 0),
    'upperArmL': (0, 0, 0.8 * s),
    'upperArmR': (0, 0, -0.8 * s),
    'lift': (0.002 * s, 0, 0),
  };
}

/// A gait: the pelvis turns with the leading leg and the chest against it,
/// the weight rides over the standing foot, the head stays on its line.
/// [turn] in degrees, [ride] in metres; phase 0 = left foot forward.
_Layer _gait(double turn, double ride, double nod) => (p) {
  final c = math.cos(_tau * p), s = math.sin(_tau * p);
  final twice = math.cos(2 * _tau * p);
  return {
    'hips': (0, -turn * c, 0),
    'spine': (0, turn * c, 0),
    'chest': (nod * twice, turn * 0.5 * c, 0),
    'neck': (-nod * 0.6 * twice, -turn * 0.45 * c, 0),
    'head': (0, -turn * 0.35 * c, 0),
    'slide': (ride * s, 0, 0),
  };
};

/// What each move's body does on top of its keys.
final _layers = <String, _Layer>{
  // Standing: breathing, and the weight drifting to one foot and back.
  'idle': (p) {
    final c = math.cos(_tau * p);
    return {
      ..._add(_breath(p), {
        'spine': (0, 0, -0.8 * c),
        'chest': (0, 1.2 * c, -0.6 * c),
        'head': (0, -0.8 * c, 0.7 * c),
      }),
      'slide': (0.005 * c, 0, 0),
    };
  },
  'walk': _gait(4.5, 0.008, 0.9),
  'run': _gait(7, 0.006, 1.6),
};

Pose _add(Pose a, Pose b) => {
  ...a,
  for (final e in b.entries)
    e.key: a[e.key] == null
        ? e.value
        : (
            a[e.key]!.$1 + e.value.$1,
            a[e.key]!.$2 + e.value.$2,
            a[e.key]!.$3 + e.value.$3,
          ),
};

/// A curve through (t, v) points that never overshoots them: flat at each
/// turning point, so a value eases into and out of every pose it stops at
/// and flows through the ones it passes. [wrap]: the points are one round
/// of a loop (the last equals the first).
class _Curve {
  _Curve(this.t, this.v, {required bool wrap}) : m = List.filled(t.length, 0) {
    final n = t.length;
    if (n < 2) return;
    double slope(int i) => (v[i + 1] - v[i]) / (t[i + 1] - t[i]);
    for (var i = 0; i < n; i++) {
      double before, after, hb, ha;
      if (i > 0 && i < n - 1) {
        (before, after) = (slope(i - 1), slope(i));
        (hb, ha) = (t[i] - t[i - 1], t[i + 1] - t[i]);
      } else if (wrap && n > 2) {
        (before, after) = (slope(n - 2), slope(0));
        (hb, ha) = (t[n - 1] - t[n - 2], t[1] - t[0]);
      } else {
        continue; // starts from rest, ends at rest
      }
      if (before * after <= 0) continue;
      // The weighted harmonic mean of the slopes either side.
      final (w1, w2) = (2 * ha + hb, ha + 2 * hb);
      m[i] = (w1 + w2) / (w1 / before + w2 / after);
    }
  }
  final List<double> t, v, m;

  double at(double x) {
    if (t.length == 1 || x <= t.first) return v.first;
    if (x >= t.last) return v.last;
    var i = 0;
    while (t[i + 1] < x) {
      i++;
    }
    final h = t[i + 1] - t[i], u = (x - t[i]) / h;
    final u2 = u * u, u3 = u2 * u;
    return (2 * u3 - 3 * u2 + 1) * v[i] +
        (u3 - 2 * u2 + u) * h * m[i] +
        (-2 * u3 + 3 * u2) * v[i + 1] +
        (u3 - u2) * h * m[i + 1];
  }
}

bool _same(Pose a, Pose b) {
  for (final k in {...a.keys, ...b.keys}) {
    final (p, q) = (a[k] ?? (0.0, 0.0, 0.0), b[k] ?? (0.0, 0.0, 0.0));
    if ((p.$1 - q.$1).abs() + (p.$2 - q.$2).abs() + (p.$3 - q.$3).abs() >
        1e-9) {
      return false;
    }
  }
  return true;
}

/// [m] with the timing of a body (see the top of this file).
Move humanMove(Move m) {
  if (_asKeyed.contains(m.id) || m.keys.length < 2 || m.rig != 'human') {
    return m;
  }
  final d = m.duration;
  final wrap = m.loop && _same(m.keys.first.$2, m.keys.last.$2);
  final times = [for (final k in m.keys) k.$1];
  final names = <String>{for (final k in m.keys) ...k.$2.keys};
  final curves = <String, List<_Curve>>{
    for (final name in names)
      name: [
        for (var axis = 0; axis < 3; axis++)
          _Curve(times, [
            for (final k in m.keys)
              switch (k.$2[name] ?? (0.0, 0.0, 0.0)) {
                final e =>
                  axis == 0
                      ? e.$1
                      : axis == 1
                      ? e.$2
                      : e.$3,
              },
          ], wrap: wrap),
      ],
  };
  // Quick moves overlap less: a clap's hands still have to meet.
  final quick = (d / 1.4).clamp(0.35, 1.0);
  final layer = wrap ? _layers[m.id] : null;
  final breathes = wrap && layer == null && d >= 2;
  final steps = math.max(m.keys.length - 1, (d * 20).ceil());
  final keys = <(double, Pose)>[];
  for (var i = 0; i <= steps; i++) {
    final t = i == steps ? d : d * i / steps;
    var pose = <String, (double, double, double)>{};
    for (final name in names) {
      var at = t - (_lag[name] ?? 0) * quick;
      if (wrap) {
        at = (at % d + d) % d;
      } else {
        // Nothing lags at the very start or end: it starts and settles
        // in the keyed poses.
        final edge = math.min(t, d - t);
        final lag = math.min((_lag[name] ?? 0) * quick, edge * 0.5);
        at = t - lag;
      }
      final c = curves[name]!;
      pose[name] = (c[0].at(at), c[1].at(at), c[2].at(at));
    }
    final phase = i == steps ? 0.0 : i / steps;
    if (layer != null) pose = _add(pose, layer(phase));
    if (breathes) pose = _add(pose, _breath(phase, 0.8));
    keys.add((t, pose));
  }
  return Move(
    m.id,
    m.label,
    m.duration,
    keys,
    loop: m.loop,
    rig: m.rig,
    levelFeet: m.levelFeet,
  );
}
