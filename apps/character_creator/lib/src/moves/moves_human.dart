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
//  * overlap and follow-through: the body leads and the far ends follow
//    as if on springs. The chest moves a moment after the hips, the head
//    after the chest, the fore arm after the upper arm, the hand last, and
//    each swings a little past its pose and settles;
//  * a wind-up: a one-off action first goes a little the other way;
//  * breath in the loops long enough to hold one;
//  * a layer per move where the keys leave the body stiff ([_layers]).
//
// Walk and run are not posed at all: see moves_gait.dart.
//
// The move keeps its id, length and loop; only the keys between change.
import 'dart:math' as math;

import 'moves.dart';
import 'moves_dance.dart';
import 'moves_gait.dart';
import 'moves_more.dart';

/// How stiffly each joint follows where its keys send it (a spring's rate,
/// 1/s: lower is looser and later). Legs, feet and the hips' own travel are
/// not sprung: the keys place the feet.
const _spring = <String, double>{
  'spine': 60,
  'chest': 38,
  'neck': 30,
  'head': 24,
  'upperArmL': 26,
  'upperArmR': 26,
  'lowerArmL': 19,
  'lowerArmR': 19,
  'handL': 15,
  'handR': 15,
};

/// Moves where the hands hold each other or something: the arms follow
/// stiffly and without swinging past.
const _together = {'swordStance', 'swordCut', 'clap', 'clapHigh', 'stance'};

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

/// Where the weight goes in each move that leaves the legs alone: (hips up,
/// to the side, forward) in a pose's 'lift' and 'slide' units, from the
/// phase and the pose so far. The legs then bend to keep the feet standing
/// ([plantedLegs]).
final _weight = <String, (double, double, double) Function(double, Pose)>{
  // Standing: the weight drifts to one foot and back.
  'idle': (p, _) =>
      (-0.004 - 0.002 * math.cos(2 * _tau * p), 0.013 * math.cos(_tau * p), 0),
  'talk': (p, _) => (
    -0.007 * math.pow(math.sin(_tau * p), 2),
    0.009 * math.sin(_tau * p),
    0.004 * math.sin(2 * _tau * p),
  ),
  // Thinking: settled on one leg.
  'think': (p, _) => (-0.006, 0.016 + 0.003 * math.sin(_tau * p), 0),
  'nod': (p, _) => (-0.005 * (0.5 - 0.5 * math.cos(_tau * p)), 0, 0),
  'shake': (p, _) => (-0.002, 0.004 * math.sin(_tau * p), 0),
  'shrug': (p, _) => (0.01 * math.pow(math.sin(math.pi * p), 2), 0, 0),
  // A little dip of the knees with each clap.
  'clap': (p, _) => (-0.009 * (0.5 - 0.5 * math.cos(_tau * (p - 0.1))), 0, 0),
  'clapHigh': (p, _) => (
    -0.012 * (0.5 - 0.5 * math.cos(2 * _tau * p)),
    0.008 * math.sin(_tau * p),
    0,
  ),
  // Cheering: the knees give between each throw of the arms.
  'cheer': (p, _) => (-0.035 * (0.5 + 0.5 * math.cos(_tau * p)), 0, 0),
  'wave': (p, _) => (-0.004, -0.012 + 0.003 * math.sin(_tau * p), 0),
  // The hips go back as the body goes forward.
  'bow': (_, pose) {
    final e = ((pose['spine']?.$1 ?? 0) / 35).clamp(0.0, 1.0);
    return (-0.012 * e, 0, -0.04 * e);
  },
  // The weight goes in behind the arm.
  'punch': (_, pose) {
    final e = _armOut(pose);
    return (-0.014 * e, 0, 0.022 * e);
  },
  'point': (_, pose) {
    final e = _armOut(pose);
    return (-0.004 * e, 0, 0.014 * e);
  },
};

/// How far forward the further arm is (0 down, 1 straight out).
double _armOut(Pose pose) =>
    (math.max(-(pose['upperArmL']?.$1 ?? 0), -(pose['upperArmR']?.$1 ?? 0)) /
            90)
        .clamp(0.0, 1.0);

/// Moves whose upper body comes from a person: a measured clip of someone
/// standing, or waving (moves_dance_data.dart, reference only), mirrored,
/// and mixed this far (0 to 1) into our own keys. The legs and the weight
/// stay ours.
const _measured = <String, (String, double)>{
  'idle': ('ref6Idle', 0.85),
  'wave': ('ref6Wave', 0.5),
};

/// The joints of those moves that stay as we keyed them (the waving arm is
/// ours: up high, not by the shoulder; the other hangs at the side).
const _oursStill = <String, Set<String>>{
  'wave': {'upperArmR', 'lowerArmR', 'upperArmL', 'lowerArmL'},
};

const _upperBody = [
  'spine', 'chest', 'neck', 'head', //
  'upperArmL', 'lowerArmL', 'upperArmR', 'lowerArmR',
];

/// What each move's body does on top of its keys.
final _layers = <String, _Layer>{
  // Waving: the whole arm goes with the hand, the shoulders tip towards
  // it, the head tilts, the other arm hangs loose and sways.
  'wave': (p) {
    final wag = math.sin(2 * _tau * p), late = math.sin(2 * _tau * p - 0.9);
    final slow = math.sin(_tau * p);
    return {
      'upperArmR': (-12, 0, 16 + 6 * wag),
      'lowerArmR': (-14, 0, 6 * late),
      'spine': (0, 0, 2.5 + 0.8 * slow),
      'chest': (-1.5, -3, 2 + 1.2 * late),
      'neck': (0, 0, -1.5),
      'head': (-2, 0, -4 + 1.5 * late),
      'upperArmL': (2 * slow, 0, 2 + 1.5 * late),
      'lowerArmL': (-8 - 2 * slow, 0, 0),
    };
  },
  // Pointing (one go, phase 0 to 1): the body leans in behind the arm and
  // eases back a little once it is out.
  'point': (p) {
    final go = _rise(p / 0.45), back = _rise((p - 0.45) / 0.4);
    final lean = go - 0.35 * back;
    // A nod as the finger lands: down, and settling back up.
    final n = ((p - 0.17) / 0.3).clamp(0.0, 1.0);
    final nod = math.sin(math.pi * n) * math.sin(math.pi * n) * (1 - 0.4 * n);
    // The other arm: thrown back a little as the body turns in behind the
    // point, the elbow giving, then swinging forward and settling.
    final q = ((p - 0.04) / 0.62).clamp(0.0, 1.0);
    final swing = math.sin(_tau * q) * (1 - q) * _rise(q / 0.15);
    return {
      'spine': (4 * lean, -3 * lean, -1.5 * lean),
      'neck': (-2 * lean + 3 * nod, 0, 0),
      'head': (8 * nod, 0, 0),
      'upperArmL': (6 * lean + 13 * swing, 0, 3 * lean + 3 * swing.abs()),
      'lowerArmL': (-10 * lean - 9 * go - 14 * swing.abs(), 0, 0),
    };
  },
  // Standing: breathing, and the weight drifting to one foot and back.
  'idle': (p) {
    final c = math.cos(_tau * p);
    return {
      ..._add(_breath(p), {
        'spine': (0, 0, -0.8 * c),
        'chest': (0, 1.2 * c, -0.6 * c),
        'head': (0, -0.8 * c, 0.7 * c),
      }),
    };
  },
};

double _rise(double u) {
  final v = u.clamp(0.0, 1.0);
  return v * v * (3 - 2 * v);
}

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
class EaseCurve {
  EaseCurve(this.t, this.v, {required bool wrap})
    : m = List.filled(t.length, 0) {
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
  final curves = <String, List<EaseCurve>>{
    for (final name in names)
      name: [
        for (var axis = 0; axis < 3; axis++)
          EaseCurve(times, [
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
  final measured = wrap ? _measured[m.id] : null;
  final layer = _layers[m.id];
  final ours = measured == null ? null : _oursStill[m.id] ?? const {};
  final breathes = wrap && layer == null && d >= 2;
  final steps = math.max(m.keys.length - 1, (d * 20).ceil());
  // The far ends follow the body as if on springs: they start late, swing
  // a little past where they are going and settle. Worked out on a fine
  // time step, then read off at the keys.
  const fine = 8;
  final n = steps * fine;
  final h = d / n;
  final firstStop = times.length > 1 ? times[1] : d;
  final wind = math.min(0.2, firstStop * 0.4);
  final track = <String, List<List<double>>>{};
  for (final name in names) {
    final spring = _spring[name];
    final c = curves[name]!;
    track[name] = [
      for (var axis = 0; axis < 3; axis++)
        () {
          double target(int k) {
            final t = k * h;
            var v = c[axis].at(wrap ? t % d : t);
            if (!wrap && spring != null && t < wind) {
              // Wind up: a little the other way before it goes.
              final b = math.sin(math.pi * t / wind);
              v -= 0.1 * (c[axis].at(firstStop) - c[axis].at(0)) * b * b;
            }
            return v;
          }

          if (spring == null) return [for (var k = 0; k <= n; k++) target(k)];
          final w = spring * (_together.contains(m.id) ? 1.25 : 1.0);
          final damp = _together.contains(m.id) ? 1.0 : 0.68;
          var x = target(0), v = 0.0;
          final out = <double>[];
          final rounds = wrap ? 3 : 1;
          for (var r = 0; r < rounds; r++) {
            out.clear();
            for (var k = 0; k <= n; k++) {
              out.add(x);
              final a = w * w * (target(k) - x) - 2 * damp * w * v;
              v += a * h;
              x += v * h;
            }
            if (wrap) x = out.last;
          }
          if (wrap) {
            out[n] = out[0];
          } else {
            // It ends in the keyed pose: what is left of the swing fades.
            final tail = math.min(n, (0.25 / h).round());
            for (var k = n - tail; k <= n; k++) {
              final u = (k - (n - tail)) / tail;
              out[k] += (target(k) - out[k]) * u * u * (3 - 2 * u);
            }
          }
          return out;
        }(),
    ];
  }
  final keys = <(double, Pose)>[];
  // The legs carry the weight through the whole move if they do anywhere.
  final carried =
      _weight[m.id] != null ||
      m.keys.any(
        (k) =>
            (k.$2['lift']?.$1 ?? 0) != 0 ||
            (k.$2['slide']?.$1 ?? 0) != 0 ||
            (k.$2['slide']?.$2 ?? 0) != 0,
      );
  for (var i = 0; i <= steps; i++) {
    final t = i == steps ? d : d * i / steps;
    final k = (wrap && i == steps) ? 0 : i * fine;
    var pose = <String, (double, double, double)>{
      for (final name in names)
        name: (track[name]![0][k], track[name]![1][k], track[name]![2][k]),
    };
    final phase = wrap && i == steps ? 0.0 : i / steps;
    if (measured != null) {
      final person = mirrorPose(clipPose(measured.$1, phase));
      pose = {
        ...pose,
        for (final j in _upperBody)
          if (!ours!.contains(j))
            j: turnBetween(pose[j] ?? (0.0, 0.0, 0.0), person[j]!, measured.$2),
      };
    }
    if (layer != null) {
      final extra = layer(phase);
      // With a person's upper body, the layer only moves what stays ours.
      if (ours != null) extra.removeWhere((j, _) => !ours.contains(j));
      pose = _add(pose, extra);
    }
    if (breathes) {
      final breath = _breath(phase, 0.8);
      if (_together.contains(m.id)) {
        // Hands that hold something do not drift apart with the breath.
        breath
          ..remove('upperArmL')
          ..remove('upperArmR');
      }
      pose = _add(pose, breath);
    }
    // Legs the keys leave alone carry the weight: they bend and lean so
    // the feet stay standing while the hips move.
    // (not when the whole body tips over: 'hips' turns it, feet and all).
    if (!names.contains('upperLegL') &&
        !names.contains('upperLegR') &&
        !names.contains('hips')) {
      final w = _weight[m.id]?.call(phase, pose) ?? (0.0, 0.0, 0.0);
      final lift = (pose['lift']?.$1 ?? 0) + w.$1;
      final slide = pose['slide'] ?? (0.0, 0.0, 0.0);
      final (x, z) = (slide.$1 + w.$2, slide.$2 + w.$3);
      // (in every key or in none: a weight that passes through nothing
      // on a key must not let go of the knees for that one key)
      if (carried || lift != 0 || x != 0 || z != 0) {
        pose = {
          ...pose,
          'lift': (lift, 0, 0),
          'slide': (x, z, 0),
          ...plantedLegs(lift, x, z, level: m.levelFeet),
        };
      }
    }
    // Bent legs keyed without their feet: the soles stay flat on the floor.
    if (!m.levelFeet &&
        !names.contains('hips') &&
        !names.contains('footL') &&
        !names.contains('footR') &&
        names.contains('upperLegL')) {
      for (final side in ['L', 'R']) {
        final u = pose['upperLeg$side'] ?? (0.0, 0.0, 0.0);
        final l = pose['lowerLeg$side'] ?? (0.0, 0.0, 0.0);
        pose['foot$side'] = (-(u.$1 + l.$1), 0, -u.$3);
      }
    }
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
    // (falling over ends on the floor on purpose)
    grounded: m.id != 'lie',
  );
}
