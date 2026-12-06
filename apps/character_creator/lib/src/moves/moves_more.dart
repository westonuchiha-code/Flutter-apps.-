// Copied unchanged from apps/puppet_stage/lib/src/moves_more.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// More human moves (keyframed on the same skeleton as moves.dart): a long
// idle, fidgeting, push-ups, angry fists and a sad kneel. Written for a
// person whose hips stand 0.95 high ('lift' and 'slide' scale to others).
import 'dart:math' as math;

import 'moves.dart';

const _rad = math.pi / 180;
const _deg = 180 / math.pi;

// ---------------------------------------------------------------- idles

const standPose = {'upperArmL': (0.0, 0.0, 6.0), 'upperArmR': (0.0, 0.0, -6.0)};

/// Weight on the right leg: hips slid over it (the feet stay put: the legs
/// lean to match), the free knee soft.
Pose _onRight(double k) => {
  'slide': (-0.034 * k, 0, 0),
  'upperLegL': (-3 * k, 0, 2.2 * k),
  'upperLegR': (0, 0, 2.2 * k),
  'lowerLegL': (6 * k, 0, 0),
  'footL': (-3 * k, 0, -2.2 * k),
  'footR': (0, 0, -2.2 * k),
  'chest': (0, 0, 2.5 * k),
  'spine': (0, 0, 1.5 * k),
  'lift': (-0.004 * k, 0, 0),
};

Pose _onLeft(double k) => {
  'slide': (0.034 * k, 0, 0),
  'upperLegR': (-3 * k, 0, -2.2 * k),
  'upperLegL': (0, 0, -2.2 * k),
  'lowerLegR': (6 * k, 0, 0),
  'footR': (-3 * k, 0, 2.2 * k),
  'footL': (0, 0, 2.2 * k),
  'chest': (0, 0, -2.5 * k),
  'spine': (0, 0, -1.5 * k),
  'lift': (-0.004 * k, 0, 0),
};

Pose mixPose(Pose a, [Pose? b, Pose? c, Pose? d]) {
  final out = Map.of(a);
  for (final p in [b, c, d]) {
    if (p == null) continue;
    p.forEach((k, v) {
      final o = out[k];
      out[k] = o == null ? v : (o.$1 + v.$1, o.$2 + v.$2, o.$3 + v.$3);
    });
  }
  return out;
}

final _longIdle = Move('idleLong', 'Long idle', 14.0, levelFeet: true, [
  (0, standPose),
  (1.2, mixPose(standPose, {'chest': (-2, 0, 0), 'head': (2, 0, 0)})),
  (2.4, standPose),
  // Settles onto the right leg and looks left, then right.
  (
    3.2,
    mixPose(standPose, _onRight(1), {'head': (0, 8, 3), 'neck': (0, 12, 0)}),
  ),
  (
    4.0,
    mixPose(standPose, _onRight(1), {'head': (-2, 22, 3), 'neck': (0, 24, 0)}),
  ),
  (
    5.0,
    mixPose(standPose, _onRight(1), {
      'head': (-2, -20, 0),
      'neck': (0, -22, 0),
    }),
  ),
  // Scratches her head with the right hand.
  (
    5.9,
    mixPose(standPose, _onRight(1), {
      'upperArmR': (-120, 0, -14),
      'lowerArmR': (-125, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -6),
      'neck': (0, 0, -3),
    }),
  ),
  (
    6.25,
    mixPose(standPose, _onRight(1), {
      'upperArmR': (-124, 0, -8),
      'lowerArmR': (-112, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -8),
      'neck': (0, 0, -3),
    }),
  ),
  (
    6.6,
    mixPose(standPose, _onRight(1), {
      'upperArmR': (-120, 0, -14),
      'lowerArmR': (-126, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -6),
      'neck': (0, 0, -3),
    }),
  ),
  (
    6.95,
    mixPose(standPose, _onRight(1), {
      'upperArmR': (-124, 0, -8),
      'lowerArmR': (-112, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -8),
      'neck': (0, 0, -3),
    }),
  ),
  (7.7, mixPose(standPose, _onRight(0.4), {'head': (0, 0, 0)})),
  // Stretches: arms up, back arched, then lets go with a sigh.
  (
    8.7,
    mixPose(standPose, {
      'upperArmL': (-10, 0, 170),
      'upperArmR': (-10, 0, -170),
      'lowerArmL': (0, 0, 10),
      'lowerArmR': (0, 0, -10),
      'spine': (-7, 0, 0),
      'chest': (-9, 0, 0),
      'neck': (-8, 0, 0),
      'head': (-12, 0, 0),
    }),
  ),
  (
    9.5,
    mixPose(standPose, {
      'upperArmL': (-12, 0, 175),
      'upperArmR': (-12, 0, -175),
      'spine': (-8, 0, 0),
      'chest': (-10, 0, 0),
      'neck': (-9, 0, 0),
      'head': (-14, 0, 0),
      'lift': (0.012, 0, 0),
    }),
  ),
  (
    10.2,
    mixPose(standPose, {
      'upperArmL': (10, 0, 30),
      'upperArmR': (10, 0, -30),
      'spine': (8, 0, 0),
      'chest': (6, 0, 0),
      'head': (10, 0, 0),
      'lift': (-0.02, 0, 0),
    }),
  ),
  // Checks her nails: one hand up, head bowed, then a glance at the other.
  (
    11.1,
    mixPose(standPose, _onLeft(0.8), {
      'upperArmR': (-55, 0, -10),
      'lowerArmR': (-105, 0, 0),
      'handR': (0, 0, 0),
      'upperArmL': (-35, 0, 12),
      'lowerArmL': (-75, 0, 0),
      'chest': (6, 0, 0),
      'head': (20, 0, 0),
      'neck': (4, 0, 0),
    }),
  ),
  (
    12.0,
    mixPose(standPose, _onLeft(0.8), {
      'upperArmR': (-58, 0, -10),
      'lowerArmR': (-100, 0, 0),
      'upperArmL': (-35, 0, 12),
      'lowerArmL': (-75, 0, 0),
      'chest': (6, 0, 0),
      'head': (22, -8, 0),
      'neck': (4, -6, 0),
    }),
  ),
  (
    13.0,
    mixPose(standPose, _onLeft(0.3), {'chest': (-1, 0, 0), 'head': (-2, 6, 0)}),
  ),
  (14.0, standPose),
]);

// The right hand rubbing the left upper arm: the hand high on the arm (A)
// and lower down (B), the arm crossing the chest.
const _rubA = {
  'upperArmR': (-30.0, 0.0, 40.0),
  'lowerArmR': (-20.0, 0.0, 45.0),
  'handR': (0.0, 0.0, -10.0),
};
const _rubB = {
  'upperArmR': (-20.0, 0.0, 40.0),
  'lowerArmR': (0.0, 0.0, 15.0),
  'handR': (0.0, 0.0, -10.0),
};
const _rubBody = {
  'chest': (5.0, 0.0, 0.0),
  'spine': (3.0, 0.0, 0.0),
  'head': (9.0, 10.0, 4.0),
  'neck': (3.0, 8.0, 0.0),
  'upperArmL': (3.0, 0.0, 4.0),
};

Pose _tap(bool up) => mixPose(standPose, {
  'footR': (up ? -36.0 : 6.0, 0.0, 0.0),
  'lowerLegR': (up ? 0.0 : 5.0, 0.0, 0.0),
  'head': (up ? 5.0 : 3.0, 0.0, 0.0),
  'lift': (up ? 0.004 : 0.0, 0.0, 0.0),
});

final _fidget = Move('fidget', 'Fidget', 9.0, levelFeet: true, [
  (0, standPose),
  // Taps the right foot: heel down, toes lifting well clear and slapping
  // back.
  (0.35, _tap(true)),
  (0.6, _tap(false)),
  (0.85, _tap(true)),
  (1.1, _tap(false)),
  (1.35, _tap(true)),
  (1.6, _tap(false)),
  (1.85, _tap(true)),
  (2.1, _tap(false)),
  (
    2.8,
    mixPose(standPose, _onLeft(0.6), {
      'neck': (0, -16, 0),
      'head': (2, -12, 0),
    }),
  ),
  // Rubs her left arm with the right hand, slowly, shoulders hunched.
  (3.4, mixPose(standPose, _onLeft(0.6), _rubBody, _rubA)),
  (4.3, mixPose(standPose, _onLeft(0.6), _rubBody, _rubB)),
  (5.2, mixPose(standPose, _onLeft(0.6), _rubBody, _rubA)),
  (6.1, mixPose(standPose, _onLeft(0.6), _rubBody, _rubB)),
  (7.0, mixPose(standPose, _onLeft(0.6), _rubBody, _rubA)),
  (7.6, mixPose(standPose, _onLeft(0.3), {'head': (0, 0, 0)})),
  // Swaps legs, rolls the shoulders, glances about.
  (
    8.2,
    mixPose(standPose, _onRight(0.8), {
      'upperArmL': (0, 0, 10),
      'upperArmR': (0, 0, -10),
      'neck': (0, 16, 0),
      'head': (0, 10, 0),
      'lift': (0.012, 0, 0),
    }),
  ),
  (9.0, standPose),
]);

// -------------------------------------------------------------- push-ups

// A person whose hips stand 0.95 high, in the units of the moves.
const _legLen = 0.835; // hip joint to ankle
const _trunk = 0.357; // hips to shoulder joints
const _upper = 0.231, _fore = 0.22; // arm bones
const _ankleY = 0.24; // ankle height with the ball of the foot down
const _wristY = 0.05; // wrist height with the palm flat
const _topTheta = 79.0, _bottomTheta = 87.5;
const _handZ =
    0.30; // where the hands are on the floor (forward of the feet's start)

/// Arm joint angles reaching [wy],[wz] from the shoulder at [sy],[sz] when
/// the trunk is pitched [tau] degrees forward. Returns (upperArm.x,
/// lowerArm.x, hand.x).
(double, double, double) _reach(
  double tau,
  double sy,
  double sz,
  double wy,
  double wz,
) {
  final dz = wz - sz, dy = wy - sy;
  final d = math.min(math.sqrt(dz * dz + dy * dy), _upper + _fore - 0.002);
  final sw = math.atan2(-dz, -dy);
  final beta = math.acos(
    ((_upper * _upper + d * d - _fore * _fore) / (2 * _upper * d)).clamp(
      -1.0,
      1.0,
    ),
  );
  final delta = math.acos(
    ((_fore * _fore + d * d - _upper * _upper) / (2 * _fore * d)).clamp(
      -1.0,
      1.0,
    ),
  );
  final pu = (sw + beta) * _deg, pf = (sw - delta) * _deg;
  return (pu - tau, pf - pu, -90 - pf);
}

/// The plank with the body pitched [theta] degrees (90: flat): toes fixed
/// at the back, hands fixed under the shoulders, elbows bending to match.
Pose _plank(double theta, {double headUp = 0}) {
  final t = theta * _rad;
  final za = _handZ - (_legLen + _trunk) * math.sin(_topTheta * _rad);
  final hy = _ankleY + _legLen * math.cos(t);
  final hz = za + _legLen * math.sin(t);
  final sy = hy + _trunk * math.cos(t), sz = hz + _trunk * math.sin(t);
  final (ux, lx, hx) = _reach(theta, sy, sz, _wristY, _handZ);
  const toes = 44.0; // the foot's pitch from level: heels up
  return {
    'hips': (theta, 0, 0),
    'lift': (hy - 0.95, 0, 0),
    'slide': (0, hz, 0),
    'upperArmL': (ux, 0, 4),
    'upperArmR': (ux, 0, -4),
    'lowerArmL': (lx, 0, 0),
    'lowerArmR': (lx, 0, 0),
    'handL': _flatHand(hx, 1, 1),
    'handR': _flatHand(hx, -1, 1),
    'footL': (toes - theta, 0, 0),
    'footR': (toes - theta, 0, 0),
    'neck': (-28 - headUp, 0, 0),
    'head': (-22 - headUp, 0, 0),
  };
}

/// A hand bent [bend] degrees at the wrist and, by [flat] (0 to 1),
/// turned about its own length so the palm of the hand on [side] (1 left,
/// -1 right) faces down instead of in: flat on the floor, fingers forward.
(double, double, double) _flatHand(double bend, double side, double flat) {
  final a = bend * _rad, b = -side * 90 * flat * _rad;
  final sa = math.sin(a), ca = math.cos(a);
  final sb = math.sin(b), cb = math.cos(b);
  return (
    math.asin((sa * cb).clamp(-1.0, 1.0)) * _deg,
    math.atan2(sb, ca * cb) * _deg,
    math.atan2(sa * sb, ca) * _deg,
  );
}

const _thighLen = 0.401, _shinLen = 0.39, _hipDrop = 0.044;
const _flatAnkle = 0.115;

/// A value through (time, value) points, easing in and out of each.
double _through(List<(double, double)> points, double t) {
  if (t <= points.first.$1) return points.first.$2;
  for (var i = 1; i < points.length; i++) {
    final (t1, v1) = points[i];
    if (t <= t1) {
      final (t0, v0) = points[i - 1];
      return v0 + (v1 - v0) * _ease((t - t0) / (t1 - t0));
    }
  }
  return points.last.$2;
}

/// Where the feet stand in the plank (behind where they started).
final _plankFootZ = _handZ - (_legLen + _trunk) * math.sin(_topTheta * _rad);

/// Getting down to the plank, [t] seconds in (0 standing, [_downTime] in
/// the plank): the hips go back and down, the hands reach for the floor
/// and take the weight, then one foot steps back and the other after it.
/// Everything is placed: the hands stay where they land, each foot where
/// it stands, the knees and elbows bending to suit.
const _downTime = 2.6;
Pose _getDown(double t) {
  final za = _plankFootZ;
  final top = _ankleY + _legLen * math.cos(_topTheta * _rad);
  final topZ = za + _legLen * math.sin(_topTheta * _rad);
  final hy = _through([
    (0, 0.95),
    (0.5, 0.955),
    (1.35, 0.43),
    (1.6, 0.46),
    (2.0, 0.455),
    (2.42, top + 0.012),
    (2.6, top),
  ], t);
  final hz = _through([
    (0.5, 0),
    (1.35, -0.15),
    (1.6, -0.07),
    (2.0, -0.1),
    (2.42, topZ),
  ], t);
  final pelvis = _through([
    (0.5, 0),
    (1.35, 35),
    (1.6, 48),
    (2.0, 64),
    (2.42, _topTheta + 1.5),
    (2.6, _topTheta),
  ], t);
  final bend = _through([
    (0.5, 0),
    (1.35, 57),
    (1.6, 44),
    (2.0, 21),
    (2.42, 0),
  ], t);
  final trunk = pelvis + bend;
  // The feet: (ankle height, how far back, pitch).
  (double, double, double) foot(double off, double go) {
    final rise = _ease(((t - off) / 0.14).clamp(0.0, 1.0));
    final back = _ease(((t - go) / 0.38).clamp(0.0, 1.0));
    final up = _flatAnkle + (0.19 - _flatAnkle) * rise;
    return (
      up + (_ankleY - up) * back + 0.07 * math.sin(math.pi * back),
      za * back,
      28 * rise + (44 - 28) * back,
    );
  }

  final feet = {'L': foot(1.45, 1.6), 'R': foot(1.75, 2.02)};
  final p = pelvis * _rad;
  final jy = hy - _hipDrop * math.cos(p), jz = hz - _hipDrop * math.sin(p);
  final pose = <String, (double, double, double)>{
    'hips': (pelvis, 0, 0),
    'spine': (bend * 0.55, 0, 0),
    'chest': (bend * 0.45, 0, 0),
    'lift': (hy - 0.95, 0, 0),
    'slide': (0, hz, 0),
  };
  for (final side in ['L', 'R']) {
    final (ay, az, pitch) = feet[side]!;
    final wy = ay - jy, wz = az - jz;
    // (into the pelvis' own frame)
    final vy = wy * math.cos(p) + wz * math.sin(p);
    final vz = -wy * math.sin(p) + wz * math.cos(p);
    final d = math.min(
      math.sqrt(vy * vy + vz * vz),
      _thighLen + _shinLen - 0.002,
    );
    final to = math.atan2(-vz, -vy);
    final inside = math.acos(
      ((_thighLen * _thighLen + d * d - _shinLen * _shinLen) /
              (2 * _thighLen * d))
          .clamp(-1.0, 1.0),
    );
    final knee =
        math.pi -
        math.acos(
          ((_thighLen * _thighLen + _shinLen * _shinLen - d * d) /
                  (2 * _thighLen * _shinLen))
              .clamp(-1.0, 1.0),
        );
    pose['upperLeg$side'] = ((to - inside) * _deg, 0, 0);
    pose['lowerLeg$side'] = (knee * _deg, 0, 0);
    pose['foot$side'] = (pitch - pelvis, 0, 0);
  }
  // The arms hang, reach down and then stand on the floor.
  final tr = trunk * _rad;
  final sy = hy + _trunk * math.cos(tr), sz = hz + _trunk * math.sin(tr);
  final reach = _ease(((t - 0.6) / 0.75).clamp(0.0, 1.0));
  final hangY = sy - (_upper + _fore - 0.004);
  final wy = hangY + (_wristY - hangY) * reach;
  final wz = sz + (_handZ - sz) * reach;
  final (ux, lx, hx) = _reach(trunk, sy, sz, wy, wz);
  final flat = _ease(((t - 0.95) / 0.4).clamp(0.0, 1.0));
  final out = 6 - 2 * reach;
  final look = _ease((trunk / 80).clamp(0.0, 1.0));
  return {
    ...pose,
    'upperArmL': (ux, 0, out),
    'upperArmR': (ux, 0, -out),
    'lowerArmL': (lx, 0, 0),
    'lowerArmR': (lx, 0, 0),
    'handL': _flatHand(hx * flat, 1, flat),
    'handR': _flatHand(hx * flat, -1, flat),
    'neck': (-28 * look, 0, 0),
    'head': (
      -22 * look + 8 * math.sin(math.pi * (t / 1.2).clamp(0.0, 1.0)),
      0,
      0,
    ),
  };
}

double _ease(double x) => x * x * (3 - 2 * x);

Move _pushUps() {
  final keys = <(double, Pose)>[];
  void at(double t, Pose p) => keys.add((t, p));
  final top = _plank(_topTheta), bottom = _plank(_bottomTheta, headUp: 6);
  // Down to the floor: hands first, then a foot at a time.
  const step = 1 / 30;
  for (var t = 0.0; t < _downTime - 1e-6; t += step) {
    // (out of the standing pose over the first third of a second)
    final p = _getDown(t);
    at(t, t < 0.33 ? lerpPose(standPose, p, _ease(t / 0.33)) : p);
  }
  at(_downTime, top);
  // Four push-ups: down, a beat at the bottom, up.
  var t = 3.0;
  for (var rep = 0; rep < 4; rep++) {
    for (var i = 1; i <= 8; i++) {
      final k = _ease(i / 8);
      at(t + 0.75 * i / 8, _lerpPlank(_topTheta, _bottomTheta, k, 6 * k));
    }
    at(t + 0.9, bottom);
    for (var i = 1; i <= 8; i++) {
      final k = _ease(i / 8);
      at(
        t + 0.9 + 0.7 * i / 8,
        _lerpPlank(_bottomTheta, _topTheta, k, 6 * (1 - k)),
      );
    }
    t += 1.6 + 0.0;
  }
  at(t + 0.4, top);
  // Up again the way down: a foot at a time back under the hips, the
  // weight rocked onto them, the hands off the floor, and up.
  const upTime = 2.2;
  for (var u = step; u < upTime - 1e-6; u += step) {
    at(t + 0.4 + u, _getDown(_downTime - (_downTime - 0.5) * u / upTime));
  }
  t += 0.4 + upTime - 1.55;
  at(t + 1.55, _getDown(0.5));
  at(
    t + 2.2,
    mixPose(standPose, {
      'spine': (6, 0, 0),
      'chest': (-4, 0, 0),
      'head': (-4, 0, 0),
      'upperArmL': (0, 0, 14),
      'upperArmR': (0, 0, -14),
      'lift': (0.01, 0, 0),
    }),
  );
  at(t + 3.2, standPose);
  return Move(
    'pushUp',
    'Push-ups',
    keys.last.$1,
    loop: false,
    levelFeet: true,
    keys,
  );
}

Pose _lerpPlank(double from, double to, double k, double headUp) =>
    _plank(from + (to - from) * k, headUp: headUp);

// ----------------------------------------------------------------- angry

Pose _fists({
  double up = 0,
  double out = 0,
  double lean = 0,
  double lift = 0,
  double twist = 0,
}) => {
  'upperArmL': (-12 + up, 0, 105 + out),
  'upperArmR': (-12 + up, 0, -105 - out),
  'lowerArmL': (0, 0, 75 - out),
  'lowerArmR': (0, 0, -75 + out),
  'spine': (8 + lean, twist, 0),
  'chest': (4 + lean, 0, 0),
  'neck': (10, 0, 0),
  'head': (8, 0, 0),
  // Feet wide and planted: the legs spread, the hips drop to match.
  'upperLegL': (0, 0, 9),
  'upperLegR': (0, 0, -9),
  'footL': (0, 0, -9),
  'footR': (0, 0, 9),
  'lift': (-0.026 + lift, 0, 0),
};

final _angry = Move('angryFists', 'Angry fists', 2.4, levelFeet: true, [
  (0, _fists()),
  (0.12, _fists(up: 20, out: 20, lean: 4, lift: 0.025)),
  (0.24, _fists(up: -10, out: -16, lean: 10, lift: -0.016)),
  (0.36, _fists(up: 20, out: 20, lean: 4, lift: 0.025)),
  (0.48, _fists(up: -10, out: -16, lean: 10, lift: -0.016)),
  (0.6, _fists(up: 20, out: 20, lean: 4, lift: 0.025)),
  (0.72, _fists(up: -10, out: -16, lean: 10, lift: -0.016)),
  // A breath, chest heaving, fists held high and trembling.
  (1.1, _fists(up: 4, lean: -4, lift: 0.01, twist: 6)),
  (1.5, _fists(up: 8, out: 6, lean: 2, twist: -6)),
  (1.62, _fists(up: -6, out: -10, lean: 9, lift: -0.012, twist: -6)),
  (1.74, _fists(up: 14, out: 14, lean: 4, lift: 0.02, twist: -3)),
  (1.86, _fists(up: -6, out: -10, lean: 9, lift: -0.012, twist: 0)),
  (1.98, _fists(up: 20, out: 20, lean: 4, lift: 0.025)),
  (2.4, _fists()),
]);

// ------------------------------------------------------------------- sad

/// Upright on the knees: thighs vertical, shins flat behind, insteps down.
Pose _knees(double lift) => {
  'lift': (lift, 0, 0),
  'lowerLegL': (90, 0, 0),
  'lowerLegR': (90, 0, 0),
  'footL': (90, 0, 0),
  'footR': (90, 0, 0),
  'upperLegL': (0, 0, -4),
  'upperLegR': (0, 0, 4),
};

/// On the knees with the body limp: head hanging, arms dangling.
Pose _limp({double slump = 0}) => mixPose(_knees(-0.46), {
  'spine': (14 + 14 * slump, 0, 0),
  'chest': (10 + 14 * slump, 0, 0),
  'neck': (14 + 8 * slump, 0, 0),
  'head': (20 + 10 * slump, 0, 0),
  'upperArmL': (6 + 6 * slump, 0, 6),
  'upperArmR': (6 + 6 * slump, 0, -6),
  'lowerArmL': (-8, 0, 0),
  'lowerArmR': (-8, 0, 0),
});

/// On the knees, face to the sky, arms open and the hands turned up.
Pose _skyward({double tremble = 0}) => mixPose(_knees(-0.46), {
  'slide': (0, 0.02, 0),
  'spine': (-6 + tremble, 0, 0),
  'chest': (-14 + tremble, 0, 0),
  'neck': (-26, 0, 0),
  'head': (-34, 0, 0),
  'upperArmL': (-6, 0, 34),
  'upperArmR': (-6, 0, -34),
  'lowerArmL': (-30, 0, -8),
  'lowerArmR': (-30, 0, 8),
  'handL': (0, 0, -20),
  'handR': (0, 0, 20),
});

/// Hands and knees: the torso pitched [tau] degrees forward over the knees,
/// the hands reaching the floor in front ([tau] near 95: flat on it).
Pose _fours(
  double tau, {
  double neck = 20,
  double head = 25,
  double lift = -0.46,
}) {
  final hy = 0.95 + lift;
  final t = tau * _rad;
  final sy = hy + _trunk * math.cos(t), sz = _trunk * math.sin(t);
  final (ux, lx, hx) = _reach(tau, sy, sz, _wristY, 0.40);
  return mixPose(_knees(lift), {
    'spine': (tau * 0.55, 0, 0),
    'chest': (tau * 0.45, 0, 0),
    'neck': (neck, 0, 0),
    'head': (head, 0, 0),
    'upperArmL': (ux, 0, 5),
    'upperArmR': (ux, 0, -5),
    'lowerArmL': (lx, 0, 0),
    'lowerArmR': (lx, 0, 0),
    'handL': (hx, 0, 0),
    'handR': (hx, 0, 0),
  });
}

Move _sadKneel() {
  final keys = <(double, Pose)>[];
  void at(double t, Pose p) => keys.add((t, p));
  at(0, standPose);
  // The head drops, the shoulders sag.
  at(
    0.8,
    mixPose(standPose, {
      'chest': (6, 0, 0),
      'spine': (4, 0, 0),
      'head': (14, 0, 0),
      'neck': (6, 0, 0),
      'upperArmL': (2, 0, 3),
      'upperArmR': (2, 0, -3),
      'lift': (-0.012, 0, 0),
    }),
  );
  // The knees give way.
  at(
    1.4,
    mixPose(standPose, {
      'lift': (-0.2, 0, 0),
      'upperLegL': (-22, 0, 0),
      'upperLegR': (-22, 0, 0),
      'lowerLegL': (50, 0, 0),
      'lowerLegR': (50, 0, 0),
      'spine': (14, 0, 0),
      'chest': (10, 0, 0),
      'head': (22, 0, 0),
      'neck': (10, 0, 0),
      'upperArmL': (10, 0, 6),
      'upperArmR': (10, 0, -6),
      'footL': (-28, 0, 0),
      'footR': (-28, 0, 0),
    }),
  );
  // Feet pointed back as the knees come down.
  at(
    1.75,
    mixPose(standPose, {
      'lift': (-0.36, 0, 0),
      'upperLegL': (-6, 0, 0),
      'upperLegR': (-6, 0, 0),
      'lowerLegL': (82, 0, 0),
      'lowerLegR': (82, 0, 0),
      'footL': (75, 0, 0),
      'footR': (75, 0, 0),
      'spine': (16, 0, 0),
      'chest': (10, 0, 0),
      'head': (24, 0, 0),
      'neck': (10, 0, 0),
      'upperArmL': (12, 0, 6),
      'upperArmR': (12, 0, -6),
    }),
  );
  // Lands on the knees hard; the arms and head swing on with the fall.
  at(
    2.05,
    mixPose(_limp(), {
      'lift': (-0.04, 0, 0),
      'spine': (8, 0, 0),
      'upperArmL': (18, 0, 2),
      'upperArmR': (18, 0, -2),
      'head': (6, 0, 0),
    }),
  );
  at(2.5, _limp());
  // Something makes her look up: slowly, the head going back.
  at(3.0, mixPose(_limp(), {'head': (14, 0, 0), 'neck': (6, 0, 0)}));
  at(3.7, _skyward());
  // Held there, trembling, the arms open.
  at(4.2, _skyward(tremble: 1.5));
  at(4.6, _skyward(tremble: -0.5));
  at(5.0, _skyward(tremble: 1.8));
  at(5.4, _skyward());
  // It breaks: the head falls, the arms drop, the body gives.
  at(5.9, mixPose(_limp(), {'head': (-8, 0, 0), 'neck': (-4, 0, 0)}));
  at(6.4, _limp(slump: 1));
  // Collapses forward and catches herself on her hands.
  at(6.8, _fours(40, neck: 18, head: 22));
  at(7.15, _fours(72, neck: 20, head: 26));
  at(7.4, _fours(98, neck: 20, head: 28, lift: -0.48));
  at(7.7, _fours(95));
  // Sobbing: the shoulders shake with the breath, the hands stay put.
  const sobs = [4.0, -1.0, 4.5, -1.5, 3.5, -1.0, 4.0, -1.0, 3.0, -0.5, 2.5];
  var t = 8.1;
  for (final (i, s) in sobs.indexed) {
    at(t, _fours(95 + s, neck: 20 + s, head: 25 + s * 1.5));
    t += i.isEven ? 0.3 : 0.45;
  }
  at(t + 0.6, _fours(95));
  at(t + 1.4, _fours(95));
  return Move('sadKneel', 'Grief (sad kneel)', keys.last.$1, loop: false, keys);
}

// ------------------------------------------------------------- big jumps

/// When things happen in a big jump (seconds into the move), for a game to
/// sync its physics to. The move keeps the character on the spot: the game
/// moves her [distance] metres forward between [takeOff] and [land]. The
/// hips rise [height] metres at [apex] for a person whose hips stand 0.95 m
/// high (others scale with their size).
class JumpTiming {
  const JumpTiming({
    required this.takeOff,
    required this.apex,
    required this.land,
    required this.end,
    required this.height,
    this.distance = 0,
  });
  final double takeOff, apex, land, end, height, distance;

  /// Seconds in the air.
  double get airTime => land - takeOff;

  /// How far along the travel she is at [t] seconds into the move (0..1).
  double travelAt(double t) => ((t - takeOff) / airTime).clamp(0.0, 1.0);
}

const jumpTimings = <String, JumpTiming>{
  'jumpBig': JumpTiming(
    takeOff: 0.55,
    apex: 1.05,
    land: 1.55,
    end: 2.45,
    height: 1.2,
  ),
  'jumpBigForward': JumpTiming(
    takeOff: 0.5,
    apex: 0.98,
    land: 1.46,
    end: 2.3,
    height: 0.95,
    distance: 1.8,
  ),
};

double _smoothstep(double a, double b, double x) =>
    _ease(((x - a) / (b - a)).clamp(0.0, 1.0));

/// Feet flat on the floor with the knees bent: the hips come down by as
/// much as the legs shorten, and the feet turn against the bend.
Pose crouchLegs(double upper, double lower) {
  final drop =
      0.79 -
      (0.4 * math.cos(upper * _rad) + 0.39 * math.cos((upper + lower) * _rad));
  return {
    'lift': (-drop, 0, 0),
    'upperLegL': (upper, 0, 0),
    'upperLegR': (upper, 0, 0),
    'lowerLegL': (lower, 0, 0),
    'lowerLegR': (lower, 0, 0),
    'footL': (-(upper + lower), 0, 0),
    'footR': (-(upper + lower), 0, 0),
  };
}

/// [a] blended into [b] by [k] (a joint missing from one counts as 0).
Pose lerpPose(Pose a, Pose b, double k) {
  const zero = (0.0, 0.0, 0.0);
  return {
    for (final key in {...a.keys, ...b.keys})
      key: (
        (a[key] ?? zero).$1 + ((b[key] ?? zero).$1 - (a[key] ?? zero).$1) * k,
        (a[key] ?? zero).$2 + ((b[key] ?? zero).$2 - (a[key] ?? zero).$2) * k,
        (a[key] ?? zero).$3 + ((b[key] ?? zero).$3 - (a[key] ?? zero).$3) * k,
      ),
  };
}

/// A point on the way into or out of a crouch: how far the thigh and shin
/// are bent and the rest of the body.
typedef _Crouch = (double time, double upper, double lower, Pose body);

/// Keys through [pts] with the legs bent and the hips lowered together at
/// every step (blending the angles key to key would let the feet sink: the
/// hips drop in a straight line while the legs shorten along a curve).
void _crouchPath(List<_Crouch> pts, void Function(double, Pose) at) {
  for (var i = 1; i < pts.length; i++) {
    final (t0, u0, l0, b0) = pts[i - 1];
    final (t1, u1, l1, b1) = pts[i];
    final n = math.max(1, ((t1 - t0) / 0.05).ceil());
    for (var j = 1; j <= n; j++) {
      final k = j / n;
      at(
        t0 + (t1 - t0) * k,
        mixPose(
          crouchLegs(u0 + (u1 - u0) * k, l0 + (l1 - l0) * k),
          lerpPose(b0, b1, k),
        ),
      );
    }
  }
}

Move _bigJump(String id, String label, {required bool forward}) {
  final jt = jumpTimings[id]!;
  final keys = <(double, Pose)>[];
  void at(double t, Pose p) => keys.add((t, p));
  final lean = forward ? 12.0 : 0.0;
  const stand = <String, (double, double, double)>{
    'upperArmL': (0, 0, 6),
    'upperArmR': (0, 0, -6),
  };
  final wound = <String, (double, double, double)>{
    'spine': (30 + lean, 0, 0),
    'chest': (8, 0, 0),
    'neck': (-12, 0, 0),
    'head': (-14, 0, 0),
    'upperArmL': (58, 0, 10),
    'upperArmR': (58, 0, -10),
    'lowerArmL': (-10, 0, 0),
    'lowerArmR': (-10, 0, 0),
  };
  final driven = <String, (double, double, double)>{
    'spine': (-4 + lean, 0, 0),
    'chest': (-6, 0, 0),
    'upperArmL': (forward ? -70 : -20, 0, forward ? 40 : 150),
    'upperArmR': (forward ? -70 : -20, 0, forward ? -40 : -150),
    'head': (-12, 0, 0),
  };
  at(0, standPose);
  // Anticipation: a small rise, then down into a deep crouch, arms swung
  // back like a spring being wound.
  _crouchPath([
    (0.0, 0, 0, stand),
    (
      jt.takeOff - 0.42,
      0,
      0,
      {'upperArmL': (-10, 0, 12), 'upperArmR': (-10, 0, -12)},
    ),
    (jt.takeOff - 0.17, -78, 118, wound),
  ], at);
  // The push: the legs drive straight, toes last off the ground, the arms
  // swung up.
  _crouchPath(
    [
      (jt.takeOff - 0.17, -78, 118, wound),
      (
        jt.takeOff - 0.06,
        0,
        0,
        {
          ...driven,
          'footL': (30, 0, 0),
          'footR': (30, 0, 0),
          'lift': (0.05, 0, 0),
        },
      ),
    ],
    (t, p) {
      final k = (t - (jt.takeOff - 0.17)) / 0.11;
      at(t, mixPose(p, {'footL': (30 * k, 0, 0), 'footR': (30 * k, 0, 0)}));
    },
  );
  // In the air: a parabola, the legs tucking toward the top and reaching
  // down again for the landing.
  const steps = 20;
  final stride = forward ? 1.0 : 0.0;
  for (var i = 0; i <= steps; i++) {
    final a = i / steps;
    final up = 4 * a * (1 - a);
    final tuck = _smoothstep(0.12, 0.42, a) * (1 - _smoothstep(0.62, 0.9, a));
    final reach = _smoothstep(0.55, 1.0, a);
    final h = 0.05 + jt.height * up;
    at(jt.takeOff + a * jt.airTime, {
      'lift': (h, 0, 0),
      'upperLegL': (-88 * tuck - 8 - 38 * stride * (1 - tuck * 0.4), 0, 0),
      'upperLegR': (-88 * tuck + 6 + 20 * stride * (1 - tuck * 0.5), 0, 0),
      'lowerLegL': (100 * tuck + 12 * stride * (1 - tuck), 0, 0),
      'lowerLegR': (104 * tuck + 40 * stride * (1 - tuck), 0, 0),
      'footL': (30 * (1 - tuck) + 8 * tuck, 0, 0),
      'footR': (30 * (1 - tuck) + 8 * tuck, 0, 0),
      'spine': (-4 + (14 + lean) * tuck - 6 * reach, 0, 0),
      'chest': (-6 + 10 * tuck, 0, 0),
      'head': (-12 + 14 * reach, 0, 0),
      'upperArmL': (
        forward ? -70 + 50 * a : -20 + 10 * tuck,
        0,
        forward ? 40 + 40 * a : 150 - 60 * a - 30 * tuck,
      ),
      'upperArmR': (
        forward ? -70 + 50 * a : -20 + 10 * tuck,
        0,
        forward ? -40 - 40 * a : -150 + 60 * a + 30 * tuck,
      ),
      'lowerArmL': (-20 * tuck, 0, 10),
      'lowerArmR': (-20 * tuck, 0, -10),
    });
  }
  // Landing: the knees take it, then a recovery through a little overshoot.
  final land = <String, (double, double, double)>{
    'spine': (20 + lean, 0, 0),
    'upperArmL': (-30, 0, 40),
    'upperArmR': (-30, 0, -40),
    'head': (6, 0, 0),
  };
  final deep = <String, (double, double, double)>{
    'spine': (34 + lean, 0, 0),
    'chest': (10, 0, 0),
    'upperArmL': (-45, 0, 30),
    'upperArmR': (-45, 0, -30),
    'lowerArmL': (-25, 0, 0),
    'lowerArmR': (-25, 0, 0),
    'head': (-6, 0, 0),
  };
  _crouchPath([
    (
      jt.land,
      0,
      0,
      {
        ...driven,
        'footL': (30, 0, 0),
        'footR': (30, 0, 0),
        'lift': (0.05, 0, 0),
      },
    ),
    (jt.land + 0.07, -46, 66, land),
    (jt.land + 0.2, -84, 124, deep),
    (
      jt.land + 0.5,
      -16,
      22,
      {
        'spine': (10, 0, 0),
        'upperArmL': (-6, 0, 16),
        'upperArmR': (-6, 0, -16),
      },
    ),
    (
      jt.end - 0.25,
      0,
      0,
      {'spine': (-2, 0, 0), 'upperArmL': (0, 0, 10), 'upperArmR': (0, 0, -10)},
    ),
    (jt.end, 0, 0, stand),
  ], at);
  return Move(id, label, jt.end, loop: false, keys);
}

// ------------------------------------------------------- character select

/// The same pose the other way round (left and right swapped).
Pose mirrorPose(Pose p) {
  String flip(String k) {
    if (k.endsWith('L')) return '${k.substring(0, k.length - 1)}R';
    if (k.endsWith('R')) return '${k.substring(0, k.length - 1)}L';
    return k;
  }

  return {
    for (final e in p.entries)
      if (e.key == 'slide')
        'slide': (-e.value.$1, e.value.$2, e.value.$3)
      else if (e.key == 'lift' || e.key == 'rise')
        e.key: e.value
      else
        flip(e.key): (e.value.$1, -e.value.$2, -e.value.$3),
  };
}

/// Weight on the right leg, right hand on the hip, chin up, the left arm
/// loose: a confident stance.
Pose _selA([double breath = 0]) => mixPose(standPose, _onRight(1), {
  'upperArmR': (20, 0, -40),
  'lowerArmR': (-80, 0, 45),
  'upperArmL': (-6, 0, 16),
  'lowerArmL': (-14, 0, 0),
  'head': (-5 + breath, 0, -5),
  'neck': (-2, 0, 0),
  'chest': (-1.5 - breath * 1.5, 0, 0),
  'lift': (0.005 * breath, 0, 0),
});

/// Mid-flip: the free hand up in the hair, the head tossed.
Pose _flip(double reach, Map<String, (double, double, double)> head) =>
    mixPose(_selA(), {
      'upperArmL': (-60 - 60 * reach, 0, 12 - 6 * reach),
      'lowerArmL': (-70 - 55 * reach, 0, 0),
      'handL': (0, 0, -10 * reach),
    }, head);

final _selectIdle = Move(
  'selectIdle',
  'Character select idle',
  10.0,
  levelFeet: true,
  [
    (0, _selA()),
    (1.7, _selA(1)),
    (3.2, _selA()),
    // The left hand goes to her hair, the head tosses, the weight crosses
    // over and the hand lands on the other hip.
    (3.65, _flip(0.5, {'head': (0, 0, -8), 'neck': (0, -4, 0)})),
    (3.95, _flip(1, {'head': (-4, -14, 12), 'neck': (0, -8, 4)})),
    (
      4.3,
      mixPose(mirrorPose(_selA()), _flip(0.5, {'head': (-6, 8, -4)}), {
        'slide': (0.02, 0, 0),
      }),
    ),
    (5.0, mirrorPose(_selA())),
    (6.7, mirrorPose(_selA(1))),
    (8.2, mirrorPose(_selA())),
    // And back: the right hand this time.
    (8.65, mirrorPose(_flip(0.5, {'head': (0, 0, -8), 'neck': (0, -4, 0)}))),
    (8.95, mirrorPose(_flip(1, {'head': (-4, -14, 12), 'neck': (0, -8, 4)}))),
    (
      9.3,
      mixPose(_selA(), mirrorPose(_flip(0.5, {'head': (-6, 8, -4)})), {
        'slide': (-0.02, 0, 0),
      }),
    ),
    (10.0, _selA()),
  ],
);

// ------------------------------------------------------------ reactions
//
// Big, readable reactions for low-poly characters, in the manner of a
// cartoon: each begins and ends standing.

const _handsUp = <String, (double, double, double)>{
  'upperArmL': (-10, 0, 150),
  'upperArmR': (-10, 0, -150),
  'lowerArmL': (0, 0, 12),
  'lowerArmR': (0, 0, -12),
};

/// A jump for joy: fists pulled in, a hop with the heels kicked up and the
/// arms thrown high, then two little bounces.
Move _joyHop() {
  final keys = <(double, Pose)>[];
  void at(double t, Pose p) => keys.add((t, p));
  const tucked = <String, (double, double, double)>{
    'spine': (14, 0, 0),
    'head': (8, 0, 0),
    'upperArmL': (-28, 0, 14),
    'upperArmR': (-28, 0, -14),
    'lowerArmL': (-118, 0, 0),
    'lowerArmR': (-118, 0, 0),
  };
  const pump = <String, (double, double, double)>{
    'spine': (4, 0, 0),
    'upperArmL': (-20, 0, 96),
    'upperArmR': (-20, 0, -96),
    'lowerArmL': (0, 0, 84),
    'lowerArmR': (0, 0, -84),
  };
  at(0, standPose);
  _crouchPath([
    (0.0, 0, 0, standPose),
    (0.26, -40, 74, tucked),
    (
      0.4,
      0,
      0,
      {
        ..._handsUp,
        'spine': (-6, 0, 0),
        'head': (-10, 0, 0),
        'footL': (30, 0, 0),
        'footR': (30, 0, 0),
        'lift': (0.1, 0, 0),
      },
    ),
  ], at);
  const air = 0.42;
  for (var i = 1; i < 10; i++) {
    final a = i / 10, up = 4 * a * (1 - a);
    at(0.4 + air * a, {
      ..._handsUp,
      'lift': (0.1 + 0.2 * up, 0, 0),
      'upperLegL': (8 * up, 0, 6 * up),
      'upperLegR': (8 * up, 0, -6 * up),
      'lowerLegL': (82 * up, 0, 0),
      'lowerLegR': (70 * up, 0, 0),
      'footL': (30, 0, 0),
      'footR': (30, 0, 0),
      'spine': (-6 - 6 * up, 0, 0),
      'head': (-10 - 6 * up, 0, 0),
    });
  }
  _crouchPath([
    (
      0.4 + air,
      0,
      0,
      {
        ..._handsUp,
        'spine': (-6, 0, 0),
        'head': (-10, 0, 0),
        'footL': (30, 0, 0),
        'footR': (30, 0, 0),
        'lift': (0.1, 0, 0),
      },
    ),
    (0.96, -32, 60, {...pump, 'spine': (10, 0, 0)}),
    (1.14, 0, 0, {..._handsUp, 'head': (-8, 0, 0)}),
    (1.3, -16, 30, pump),
    (1.46, 0, 0, {..._handsUp, 'head': (-8, 0, 0)}),
    (1.62, -16, 30, pump),
    (1.78, 0, 0, {..._handsUp, 'head': (-6, 0, 0)}),
    (2.2, 0, 0, standPose),
  ], at);
  return Move('joyHop', 'Jump for joy', 2.2, loop: false, keys);
}

/// Shy: hands behind the back, the body twisting from side to side with
/// the head turned down and away, then a peek up.
Pose _shy(double side) => mixPose(
  {
    'upperArmL': (26, 0, 4),
    'upperArmR': (26, 0, -4),
    'lowerArmL': (-12, 0, -22),
    'lowerArmR': (-12, 0, 22),
    'spine': (4, 0, 0),
  },
  side > 0 ? _onRight(side) : _onLeft(-side),
  {
    'chest': (0, 16 * side, 0),
    'hips': (0, -8 * side, 0),
    'neck': (6, -10 * side, 0),
    'head': (12, -16 * side, 7 * side),
  },
);

final _shyTwist = Move('shyTwist', 'Shy', 3.0, loop: false, levelFeet: true, [
  (0, standPose),
  (0.5, _shy(1)),
  (0.75, _shy(0.9)),
  (1.2, _shy(-1)),
  (1.45, _shy(-0.9)),
  (1.9, _shy(1)),
  (2.15, mixPose(_shy(0.8), {'head': (-18, 10, 0), 'neck': (-6, 4, 0)})),
  (2.5, mixPose(_shy(0.8), {'head': (-16, 12, 0), 'neck': (-6, 4, 0)})),
  (3.0, standPose),
]);

/// Startled: a little hop on the spot with the arms flung out, landing in
/// a guarded crouch that leans away, then straightening up.
Move _startled() {
  final keys = <(double, Pose)>[];
  void at(double t, Pose p) => keys.add((t, p));
  const flung = <String, (double, double, double)>{
    'spine': (-14, 0, 0),
    'chest': (-6, 0, 0),
    'head': (-8, 0, 0),
    'upperArmL': (-24, 0, 112),
    'upperArmR': (-24, 0, -112),
    'lowerArmL': (0, 0, 48),
    'lowerArmR': (0, 0, -48),
  };
  const guard = <String, (double, double, double)>{
    'spine': (-8, 0, 0),
    'head': (4, 0, 0),
    'upperArmL': (-46, 0, 34),
    'upperArmR': (-52, 0, -30),
    'lowerArmL': (-112, 0, 0),
    'lowerArmR': (-106, 0, 0),
  };
  at(0, standPose);
  _crouchPath([
    (0.0, 0, 0, standPose),
    (0.07, -10, 20, standPose),
    (
      0.14,
      0,
      0,
      {
        ...flung,
        'footL': (26, 0, 0),
        'footR': (26, 0, 0),
        'lift': (0.085, 0, 0),
      },
    ),
  ], at);
  for (var i = 1; i < 5; i++) {
    final a = i / 5, up = 4 * a * (1 - a);
    at(0.14 + 0.2 * a, {
      ...flung,
      'lift': (0.085 + 0.06 * up, 0, 0),
      'upperLegL': (-10 * up, 0, 9 * up),
      'upperLegR': (-10 * up, 0, -9 * up),
      'lowerLegL': (24 * up, 0, 0),
      'lowerLegR': (24 * up, 0, 0),
      'footL': (26, 0, 0),
      'footR': (26, 0, 0),
    });
  }
  _crouchPath([
    (
      0.34,
      0,
      0,
      {
        ...flung,
        'footL': (26, 0, 0),
        'footR': (26, 0, 0),
        'lift': (0.085, 0, 0),
      },
    ),
    (0.5, -34, 66, guard),
    (0.62, -28, 54, mixPose(guard, {'head': (0, 10, 0)})),
    (0.9, -30, 58, mixPose(guard, {'head': (0, -12, 0)})),
    (1.2, -26, 50, mixPose(guard, {'head': (0, 6, 0)})),
    (
      1.5,
      -8,
      16,
      {
        'upperArmL': (-20, 0, 16),
        'upperArmR': (-20, 0, -16),
        'lowerArmL': (-50, 0, 0),
        'lowerArmR': (-50, 0, 0),
      },
    ),
    (1.8, 0, 0, standPose),
  ], at);
  return Move('startled', 'Startled', 1.8, loop: false, keys);
}

/// A taunt: weight on one leg, a hand on the hip, chin up, the other hand
/// held out and beckoning twice.
Pose _tauntPose(double curl, [double nod = 0]) => mixPose(_onLeft(1), {
  'upperArmL': (20, 0, 40),
  'lowerArmL': (-80, 0, -45),
  'upperArmR': (-62, 0, -14),
  'lowerArmR': (-24 - 84 * curl, 0, 0),
  'spine': (10, 0, 0),
  'chest': (0, -12, 0),
  'neck': (-4, 6, 0),
  'head': (-10 + 8 * nod, 8, -6),
});

final _taunt = Move('taunt', 'Taunt', 2.6, loop: false, levelFeet: true, [
  (0, standPose),
  (0.45, _tauntPose(0)),
  (0.7, _tauntPose(0)),
  (0.9, _tauntPose(1, 1)),
  (1.15, _tauntPose(0)),
  (1.35, _tauntPose(1, 1)),
  (1.6, _tauntPose(0)),
  (2.1, _tauntPose(0.1)),
  (2.6, standPose),
]);

/// A big wave: one arm high, the whole arm and the body swinging with it.
Pose _wavePose(double swing) => mixPose(_onRight(0.6), {
  'upperArmR': (-6, 0, -158 + 16 * swing),
  'lowerArmR': (0, 0, -6 + 26 * swing),
  'upperArmL': (0, 0, 24),
  'lowerArmL': (-10, 0, 0),
  'spine': (0, 0, -3 * swing),
  'chest': (-4, 0, -4 * swing),
  'head': (-8, -6, -6 * swing),
});

final _bigWave = Move(
  'bigWave',
  'Big wave',
  2.8,
  loop: false,
  levelFeet: true,
  [
    (0, standPose),
    (0.4, _wavePose(-1)),
    (0.7, _wavePose(1)),
    (1.0, _wavePose(-1)),
    (1.3, _wavePose(1)),
    (1.6, _wavePose(-1)),
    (1.9, _wavePose(1)),
    (2.2, _wavePose(0)),
    (2.8, standPose),
  ],
);

/// The human moves added after the first set.
final moreMoves = <Move>[
  _longIdle,
  _fidget,
  _pushUps(),
  _angry,
  _sadKneel(),
  _selectIdle,
  _bigJump('jumpBig', 'Big jump', forward: false),
  _bigJump('jumpBigForward', 'Big jump (forward)', forward: true),
  _joyHop(),
  _shyTwist,
  _startled(),
  _taunt,
  _bigWave,
];
