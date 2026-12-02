// More human moves (keyframed on the same skeleton as moves.dart): a long
// idle, fidgeting, push-ups, angry fists and a sad kneel. Written for a
// person whose hips stand 0.95 high ('lift' and 'slide' scale to others).
import 'dart:math' as math;

import 'moves.dart';

const _rad = math.pi / 180;
const _deg = 180 / math.pi;

// ---------------------------------------------------------------- idles

const _stand = {'upperArmL': (0.0, 0.0, 6.0), 'upperArmR': (0.0, 0.0, -6.0)};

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

Pose _mix(Pose a, [Pose? b, Pose? c]) {
  final out = Map.of(a);
  for (final p in [b, c]) {
    if (p == null) continue;
    p.forEach((k, v) {
      final o = out[k];
      out[k] = o == null ? v : (o.$1 + v.$1, o.$2 + v.$2, o.$3 + v.$3);
    });
  }
  return out;
}

final _longIdle = Move('idleLong', 'Long idle', 14.0, levelFeet: true, [
  (0, _stand),
  (1.2, _mix(_stand, {'chest': (-2, 0, 0), 'head': (2, 0, 0)})),
  (2.4, _stand),
  // Settles onto the right leg and looks left, then right.
  (3.2, _mix(_stand, _onRight(1), {'head': (0, 8, 3), 'neck': (0, 12, 0)})),
  (4.0, _mix(_stand, _onRight(1), {'head': (-2, 22, 3), 'neck': (0, 24, 0)})),
  (5.0, _mix(_stand, _onRight(1), {'head': (-2, -20, 0), 'neck': (0, -22, 0)})),
  // Scratches her head with the right hand.
  (
    5.9,
    _mix(_stand, _onRight(1), {
      'upperArmR': (-120, 0, -14),
      'lowerArmR': (-125, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -6),
      'neck': (0, 0, -3),
    }),
  ),
  (
    6.25,
    _mix(_stand, _onRight(1), {
      'upperArmR': (-124, 0, -8),
      'lowerArmR': (-112, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -8),
      'neck': (0, 0, -3),
    }),
  ),
  (
    6.6,
    _mix(_stand, _onRight(1), {
      'upperArmR': (-120, 0, -14),
      'lowerArmR': (-126, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -6),
      'neck': (0, 0, -3),
    }),
  ),
  (
    6.95,
    _mix(_stand, _onRight(1), {
      'upperArmR': (-124, 0, -8),
      'lowerArmR': (-112, 0, 0),
      'handR': (0, 0, 10),
      'head': (4, 0, -8),
      'neck': (0, 0, -3),
    }),
  ),
  (7.7, _mix(_stand, _onRight(0.4), {'head': (0, 0, 0)})),
  // Stretches: arms up, back arched, then lets go with a sigh.
  (
    8.7,
    _mix(_stand, {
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
    _mix(_stand, {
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
    _mix(_stand, {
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
    _mix(_stand, _onLeft(0.8), {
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
    _mix(_stand, _onLeft(0.8), {
      'upperArmR': (-58, 0, -10),
      'lowerArmR': (-100, 0, 0),
      'upperArmL': (-35, 0, 12),
      'lowerArmL': (-75, 0, 0),
      'chest': (6, 0, 0),
      'head': (22, -8, 0),
      'neck': (4, -6, 0),
    }),
  ),
  (13.0, _mix(_stand, _onLeft(0.3), {'chest': (-1, 0, 0), 'head': (-2, 6, 0)})),
  (14.0, _stand),
]);

final _fidget = Move('fidget', 'Fidget', 8.0, levelFeet: true, [
  (0, _stand),
  // Taps the right foot (the heel stays down, the toes go up and down).
  (0.4, _mix(_stand, {'footR': (-22, 0, 0), 'head': (4, 0, 0)})),
  (0.65, _mix(_stand, {'footR': (2, 0, 0), 'head': (3, 0, 0)})),
  (0.9, _mix(_stand, {'footR': (-22, 0, 0), 'head': (4, 0, 0)})),
  (1.15, _mix(_stand, {'footR': (2, 0, 0), 'head': (3, 0, 0)})),
  (
    1.4,
    _mix(_stand, {
      'footR': (-22, 0, 0),
      'head': (4, 0, 0),
      'lift': (0.004, 0, 0),
    }),
  ),
  (1.65, _mix(_stand, {'footR': (2, 0, 0), 'head': (3, 0, 0)})),
  (
    2.2,
    _mix(_stand, _onLeft(0.6), {
      'neck': (0, -18, 0),
      'head': (2, -14, 0),
      'upperArmL': (3, 0, 4),
    }),
  ),
  // Rubs her left arm with the right hand, shoulders hunched.
  (
    3.0,
    _mix(_stand, _onLeft(0.6), {
      'upperArmR': (-42, 0, 42),
      'lowerArmR': (-95, 0, 0),
      'handR': (0, 0, -10),
      'chest': (3, 0, 0),
      'head': (6, 12, 4),
    }),
  ),
  (
    3.35,
    _mix(_stand, _onLeft(0.6), {
      'upperArmR': (-42, 0, 32),
      'lowerArmR': (-105, 0, 0),
      'handR': (0, 0, -10),
      'chest': (3, 0, 0),
      'head': (6, 12, 4),
    }),
  ),
  (
    3.7,
    _mix(_stand, _onLeft(0.6), {
      'upperArmR': (-42, 0, 42),
      'lowerArmR': (-95, 0, 0),
      'handR': (0, 0, -10),
      'chest': (3, 0, 0),
      'head': (6, 12, 4),
    }),
  ),
  (
    4.05,
    _mix(_stand, _onLeft(0.6), {
      'upperArmR': (-42, 0, 32),
      'lowerArmR': (-105, 0, 0),
      'handR': (0, 0, -10),
      'chest': (3, 0, 0),
      'head': (6, 12, 4),
    }),
  ),
  (4.7, _mix(_stand, _onLeft(0.3), {'head': (0, 0, 0)})),
  // Swaps legs, rolls the shoulders, glances about.
  (
    5.4,
    _mix(_stand, _onRight(0.8), {
      'chest': (0, 0, 0),
      'upperArmL': (0, 0, 8),
      'upperArmR': (0, 0, -8),
      'neck': (0, 20, 0),
      'head': (0, 12, 0),
    }),
  ),
  (
    6.0,
    _mix(_stand, _onRight(0.8), {
      'neck': (0, -10, 0),
      'head': (-4, -10, 4),
      'upperArmL': (0, 0, 14),
      'upperArmR': (0, 0, -14),
      'chest': (-3, 0, 0),
      'lift': (0.012, 0, 0),
    }),
  ),
  (
    6.5,
    _mix(_stand, _onRight(0.8), {
      'upperArmL': (0, 0, 4),
      'upperArmR': (0, 0, -4),
      'chest': (3, 0, 0),
      'head': (5, 0, 0),
      'lift': (-0.012, 0, 0),
    }),
  ),
  // Rocks back on her heels and forward again.
  (
    7.1,
    _mix(_stand, {
      'footL': (-10, 0, 0),
      'footR': (-10, 0, 0),
      'hips': (-3, 0, 0),
      'spine': (3, 0, 0),
      'chest': (-1, 0, 0),
    }),
  ),
  (8.0, _stand),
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
    'handL': (hx, 0, 0),
    'handR': (hx, 0, 0),
    'footL': (toes - theta, 0, 0),
    'footR': (toes - theta, 0, 0),
    'neck': (-28 - headUp, 0, 0),
    'head': (-22 - headUp, 0, 0),
  };
}

/// Crouched with the hands flat on the floor in front of the feet.
Pose _squatHands() {
  // Thighs forward and shins back so the hips sit behind and low.
  const ut = -100.0, ls = 125.0;
  final thigh = ut * _rad, shin = (ut + ls) * _rad;
  final hz = -(-math.sin(thigh) * 0.4) - (-math.sin(shin) * 0.39);
  final hy = _ankleY - (-math.cos(thigh) * 0.4) - (-math.cos(shin) * 0.39);
  const tau = 92.0;
  final sy = hy + _trunk * math.cos(tau * _rad);
  final sz = hz + _trunk * math.sin(tau * _rad);
  final (ux, lx, hx) = _reach(tau, sy, sz, _wristY, _handZ);
  return {
    'lift': (hy - 0.95, 0, 0),
    'slide': (0, hz, 0),
    'upperLegL': (ut, 0, 0),
    'upperLegR': (ut, 0, 0),
    'lowerLegL': (ls, 0, 0),
    'lowerLegR': (ls, 0, 0),
    'spine': (50, 0, 0),
    'chest': (tau - 50, 0, 0),
    'upperArmL': (ux, 0, 4),
    'upperArmR': (ux, 0, -4),
    'lowerArmL': (lx, 0, 0),
    'lowerArmR': (lx, 0, 0),
    'handL': (hx, 0, 0),
    'handR': (hx, 0, 0),
    'neck': (-30, 0, 0),
    'head': (-20, 0, 0),
  };
}

double _ease(double x) => x * x * (3 - 2 * x);

Move _pushUps() {
  final keys = <(double, Pose)>[];
  void at(double t, Pose p) => keys.add((t, p));
  final top = _plank(_topTheta), bottom = _plank(_bottomTheta, headUp: 6);
  at(0, _stand);
  // A breath and a glance down.
  at(
    0.5,
    _mix(_stand, {'chest': (4, 0, 0), 'head': (8, 0, 0), 'lift': (0.01, 0, 0)}),
  );
  // Drops into a squat, hands to the floor.
  at(
    1.1,
    _mix(_stand, {
      'lift': (-0.1, 0, 0),
      'upperLegL': (-30, 0, 0),
      'upperLegR': (-30, 0, 0),
      'lowerLegL': (45, 0, 0),
      'lowerLegR': (45, 0, 0),
      'spine': (35, 0, 0),
      'chest': (25, 0, 0),
      'upperArmL': (-10, 0, 6),
      'upperArmR': (-10, 0, -6),
    }),
  );
  at(1.7, _squatHands());
  at(2.0, _squatHands());
  // Kicks both feet back into the plank.
  at(2.1, _mix(_plank(60), {'lift': (0.26, 0, 0), 'slide': (0, 0.1, 0)}));
  at(2.3, _mix(top, {'lift': (0.06, 0, 0)}));
  at(2.6, top);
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
  // Hops the feet in, rises, shakes out the arms.
  at(t + 0.52, _mix(top, {'lift': (0.06, 0, 0)}));
  at(t + 0.7, _mix(_plank(60), {'lift': (0.26, 0, 0), 'slide': (0, 0.1, 0)}));
  at(t + 0.95, _squatHands());
  at(
    t + 1.55,
    _mix(_stand, {
      'lift': (-0.12, 0, 0),
      'upperLegL': (-35, 0, 0),
      'upperLegR': (-35, 0, 0),
      'lowerLegL': (50, 0, 0),
      'lowerLegR': (50, 0, 0),
      'spine': (30, 0, 0),
      'chest': (20, 0, 0),
      'upperArmL': (10, 0, 12),
      'upperArmR': (10, 0, -12),
    }),
  );
  at(
    t + 2.2,
    _mix(_stand, {
      'spine': (6, 0, 0),
      'chest': (-4, 0, 0),
      'head': (-4, 0, 0),
      'upperArmL': (0, 0, 14),
      'upperArmR': (0, 0, -14),
      'lift': (0.01, 0, 0),
    }),
  );
  at(t + 3.2, _stand);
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

Pose _kneelBase({double slump = 0, double sob = 0}) => {
  // Thighs upright, shins flat on the floor behind, insteps down.
  'lift': (-0.45, 0, 0),
  'slide': (0, -0.02 - 0.03 * slump, 0),
  'lowerLegL': (90, 0, 0),
  'lowerLegR': (90, 0, 0),
  'footL': (90, 0, 0),
  'footR': (90, 0, 0),
  'upperLegL': (0, 0, -4),
  'upperLegR': (0, 0, 4),
  'spine': (14 + 12 * slump + sob, 0, 0),
  'chest': (10 + 14 * slump + sob, 0, 0),
  'neck': (14 + 6 * slump, 0, 0),
  'head': (20 + 8 * slump + sob, 0, 0),
  'upperArmL': (6 + 6 * slump, 0, 6),
  'upperArmR': (6 + 6 * slump, 0, -6),
  'lowerArmL': (-8, 0, 0),
  'lowerArmR': (-8, 0, 0),
};

final _sadKneel = Move('sadKneel', 'Sad kneel', 9.0, loop: false, [
  (0, _stand),
  // The head drops, the shoulders sag.
  (
    0.8,
    _mix(_stand, {
      'chest': (6, 0, 0),
      'spine': (4, 0, 0),
      'head': (14, 0, 0),
      'neck': (6, 0, 0),
      'upperArmL': (2, 0, 3),
      'upperArmR': (2, 0, -3),
      'lift': (-0.012, 0, 0),
    }),
  ),
  // The knees give way.
  (
    1.5,
    _mix(_stand, {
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
  ),
  // Feet pointed back as the knees come down.
  (
    1.85,
    _mix(_stand, {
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
  ),
  // Lands on the knees, the body still falling forward.
  (
    2.1,
    _mix(_kneelBase(), {
      'spine': (18, 0, 0),
      'upperArmL': (14, 0, 6),
      'upperArmR': (14, 0, -6),
      'lift': (0.02, 0, 0),
    }),
  ),
  (2.4, _kneelBase()),
  // Slumps, shoulders rounded, head hanging.
  (3.4, _kneelBase(slump: 1)),
  // Quiet sobs: the shoulders shake, the head bobs.
  (3.9, _kneelBase(slump: 1, sob: 3)),
  (4.3, _kneelBase(slump: 1, sob: -1)),
  (4.7, _kneelBase(slump: 1, sob: 3)),
  (5.1, _kneelBase(slump: 1, sob: -1)),
  (6.3, _kneelBase(slump: 1)),
  (6.8, _kneelBase(slump: 1, sob: 3)),
  (7.2, _kneelBase(slump: 1, sob: -1)),
  (9.0, _kneelBase(slump: 1)),
]);

/// The human moves added after the first set.
final moreMoves = <Move>[_longIdle, _fidget, _pushUps(), _angry, _sadKneel];
