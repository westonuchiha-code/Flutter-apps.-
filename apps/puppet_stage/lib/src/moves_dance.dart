// Old-school hip hop steps (Running Man, Roger Rabbit, ...) as loops on the
// beat: loose, bouncy, knees soft, the groove in the chest and shoulders,
// big arm swings. Every step is one or two beats long at [danceBpm] (a beat
// is [danceBeat] seconds); play a move faster or slower with the action's
// rate to sit on another song's tempo (rate = songBpm / danceBpm).
import 'dart:math' as math;

import 'moves.dart';
import 'moves_more.dart';

const danceBpm = 100.0;
const danceBeat = 60 / danceBpm;

const _rad = math.pi / 180;

/// One leg: thigh [u], shin [l], the thigh swung out sideways by [z]
/// (degrees, outward positive), the foot flat unless [toe] turns it.
Pose _leg(String side, double u, double l, double z, double toe) {
  final out = side == 'L' ? z : -z;
  return {
    'upperLeg$side': (u, 0, out),
    'lowerLeg$side': (l, 0, 0),
    'foot$side': (-(u + l) + toe, 0, -out),
  };
}

double _drop(double u, double l, double z) =>
    0.79 -
    (0.4 * math.cos(u * _rad) + 0.39 * math.cos((u + l) * _rad)) +
    0.835 * (1 - math.cos(z * _rad));

/// Both legs; a leg in the air does not hold the hips up. The hips sit at
/// the height the lowest planted leg allows.
Pose legs({
  double uL = 0,
  double lL = 0,
  double zL = 0,
  double uR = 0,
  double lR = 0,
  double zR = 0,
  bool airL = false,
  bool airR = false,
  double toeL = 0,
  double toeR = 0,
}) {
  final drops = [if (!airL) _drop(uL, lL, zL), if (!airR) _drop(uR, lR, zR)];
  return {
    ..._leg('L', uL, lL, zL, airL ? 20 : toeL),
    ..._leg('R', uR, lR, zR, airR ? 20 : toeR),
    'lift': (drops.isEmpty ? 0 : -drops.reduce(math.min), 0, 0),
  };
}

/// Knees soft and even: [d] 0 (standing) .. 1 (a deep bend), feet [apart]
/// degrees wide.
Pose soft(double d, {double apart = 0}) => legs(
  uL: -40 * d,
  lL: 62 * d,
  zL: apart,
  uR: -40 * d,
  lR: 62 * d,
  zR: apart,
);

Pose armL(double x, double z, double l, [double lz = 0]) => {
  'upperArmL': (x, 0, z),
  'lowerArmL': (l, 0, lz),
};

/// The right arm with the same numbers as [armL] (outward positive).
Pose armR(double x, double z, double l, [double lz = 0]) => {
  'upperArmR': (x, 0, -z),
  'lowerArmR': (l, 0, -lz),
};

Pose body({
  double spine = 0,
  double chest = 0,
  double neck = 0,
  double head = 0,
  double twist = 0,
  double roll = 0,
  double tilt = 0,
  double slideX = 0,
  double slideZ = 0,
  double lift = 0,
}) => {
  'spine': (spine * 1.3, twist * 0.9, roll * 0.7),
  'chest': (chest * 1.3, twist * 0.9, roll * 1.1),
  'neck': (neck, -twist * 0.5, tilt * 0.7),
  'head': (head, -twist * 0.5, tilt * 1.0),
  'slide': (slideX, slideZ, 0),
  'lift': (lift, 0, 0),
};

Pose _p(Pose a, [Pose? b, Pose? c, Pose? d, Pose? e, Pose? f]) =>
    mixPose(mixPose(a, b, c, d), e, f);

/// A step that alternates sides: [a] on the first beat, its mirror on the
/// second, [mid] between (the passing position, usually both feet down).
Move _alt(String id, String label, Pose a, Pose mid, {double beats = 2}) {
  final b = danceBeat;
  final m = mirrorPose(a);
  final mm = mirrorPose(mid);
  final unit = beats / 2 * b;
  return Move(id, label, 2 * unit, [
    (0, a),
    (unit * 0.5, mid),
    (unit, m),
    (unit * 1.5, mm),
    (unit * 2, a),
  ]);
}

// ----------------------------------------------------------- the steps

/// Running Man: one knee drives up while the other foot slides back, fists
/// pumping opposite to the legs, the body leaning back and bouncing.
final _runningMan = _alt(
  'runningMan',
  'Running Man',
  _p(
    legs(uL: -88, lL: 100, airL: true, uR: 14, lR: 34),
    armR(-85, 8, -100),
    armL(62, 8, -70),
    body(spine: -6, chest: 5, twist: 10, slideZ: -0.05, lift: 0.01),
  ),
  _p(
    soft(0.18),
    armL(-8, 10, -85),
    armR(-8, 10, -85),
    body(spine: 2, lift: -0.012),
  ),
);

/// Roger Rabbit: the knees knock and cross, one leg swinging over the
/// other, the arms swaying across the body, the head loose.
final _rogerRabbit = _alt(
  'rogerRabbit',
  'Roger Rabbit',
  _p(
    legs(uL: -30, lL: 36, zL: -26, uR: -14, lR: 30, zR: -8),
    armL(-52, -28, -40),
    armR(34, 14, -25),
    body(spine: 6, twist: 14, roll: 6, tilt: -6),
  ),
  _p(
    legs(uL: -18, lL: 30, zL: -8, uR: -18, lR: 30, zR: -8),
    armL(-20, 10, -70),
    armR(-20, 10, -70),
    body(spine: 4, lift: -0.01),
  ),
);

/// Tom & Jerry: jump the feet wide with the arms out, then hop on one leg
/// with the other knee thrown out sideways and the arms swinging.
final _tomAndJerry = () {
  final b = danceBeat;
  final wide = _p(
    soft(0.3, apart: 24),
    armL(0, 68, -10),
    armR(0, 68, -10),
    body(spine: 4, lift: 0.0),
  );
  final air = _p(
    legs(uL: -60, lL: 84, zL: 26, airL: true, uR: -10, lR: 26),
    armR(-40, 20, -90),
    armL(36, 55, -30),
    body(spine: 4, twist: -8, slideX: -0.03),
  );
  final together = _p(
    soft(0.2),
    armL(-10, 20, -100),
    armR(-10, 20, -100),
    body(lift: -0.01),
  );
  final hopUp = _p(
    legs(uL: -18, lL: 30, uR: -18, lR: 30, airL: true, airR: true),
    armL(0, 100, -10),
    armR(0, 100, -10),
    body(lift: 0.09),
  );
  return Move('tomAndJerry', 'Tom & Jerry', 4 * b, [
    (0, wide),
    (b * 0.5, hopUp),
    (b, air),
    (b * 1.5, together),
    (b * 2, wide),
    (b * 2.5, hopUp),
    (b * 3, mirrorPose(air)),
    (b * 3.5, together),
    (b * 4, wide),
  ]);
}();

/// Fly Girls: feet wide, knees bending, the arms punching out to the side
/// and pulling in with a twist, alternating.
final _flyGirls = _alt(
  'flyGirls',
  'Fly Girls',
  _p(
    soft(0.35, apart: 14),
    armR(-8, 84, -4),
    armL(-45, 26, -115),
    body(spine: 4, twist: -16, roll: -4, lift: -0.01),
  ),
  _p(
    soft(0.12, apart: 8),
    armL(-45, 24, -115),
    armR(-45, 24, -115),
    body(spine: 2),
  ),
);

/// Biz Markie: lean from side to side, one arm sweeping high and the other
/// low, the knees pumping, the whole body loose.
final _bizMarkie = _alt(
  'bizMarkie',
  'Biz Markie',
  _p(
    legs(uL: -12, lL: 22, zL: 12, uR: -34, lR: 54, zR: 16),
    armR(-12, 150, -8),
    armL(14, 28, -22),
    body(spine: 2, roll: -12, tilt: -8, slideX: -0.04, twist: 8),
  ),
  _p(
    soft(0.14, apart: 12),
    armR(-10, 60, -30),
    armL(-10, 60, -30),
    body(lift: -0.01),
  ),
);

/// Robo Cop: a wide low stance, bouncing, one fist swung up and out while
/// the other sits at the hip, the torso twisting with each swing.
final _roboCop = _alt(
  'roboCop',
  'Robo Cop',
  _p(
    soft(0.42, apart: 20),
    armR(-30, 125, -60, 10),
    armL(10, 34, -105),
    body(spine: 8, twist: 18, roll: -4, lift: -0.012),
  ),
  _p(
    soft(0.55, apart: 20),
    armR(-24, 40, -105),
    armL(-24, 40, -105),
    body(spine: 12, lift: -0.02),
  ),
);

/// The Rooftop: knee up and a kick out to the side, weight over the other
/// foot, one hand up by the head and the other swinging back.
final _rooftop = _alt(
  'rooftop',
  'The Rooftop',
  _p(
    legs(uR: -80, lR: 100, zR: 14, airR: true, uL: 6, lL: 28),
    armL(-118, 24, -100),
    armR(34, 20, -40),
    body(spine: -2, twist: -12, slideX: 0.03, roll: 5),
  ),
  _p(
    soft(0.2, apart: 8),
    armL(-40, 40, -90),
    armR(-40, 40, -90),
    body(lift: -0.01),
  ),
);

/// The Wop: low and loose, a knee crossing in front, shoulders and hips
/// swivelling, the elbows swinging.
final _wop = _alt(
  'wop',
  'The Wop',
  _p(
    legs(uL: -58, lL: 92, zL: -14, airL: true, uR: -16, lR: 34),
    armL(-50, 16, -100),
    armR(24, 20, -80),
    body(spine: 8, twist: -14, roll: 5, tilt: 6),
  ),
  _p(
    soft(0.5, apart: 6),
    armL(-34, 20, -95),
    armR(-34, 20, -95),
    body(spine: 10, lift: -0.012),
  ),
);

/// Baseball Bat: wind back over one leg and swing through, the arms
/// together like holding a bat, the weight crossing from foot to foot.
final _baseballBat = _alt(
  'baseballBat',
  'Baseball Bat',
  _p(
    legs(uL: -12, lL: 22, zL: 10, uR: -32, lR: 50, zR: 12),
    armL(-34, -8, -85),
    armR(-44, -10, -90),
    body(spine: 6, twist: 32, slideX: -0.04, roll: 4),
  ),
  _p(
    soft(0.3, apart: 12),
    armL(-70, 8, -30),
    armR(-70, 8, -30),
    body(spine: 8, twist: -4, lift: -0.012),
  ),
);

/// House Party: hop on one foot and kick the other leg out in front,
/// the arms bent and punching the other way.
final _houseParty = _alt(
  'houseParty',
  'House Party',
  _p(
    legs(uL: -72, lL: 6, airL: true, uR: 10, lR: 28),
    armR(-70, 10, -70),
    armL(40, 12, -80),
    body(spine: -8, lift: 0.01, slideZ: -0.03),
  ),
  _p(
    soft(0.22),
    armL(-24, 14, -100),
    armR(-24, 14, -100),
    body(lift: -0.012, spine: 4),
  ),
);

/// The Creep: a low slouch, the hips rolling side to side, a loose arm
/// sweeping, the head bobbing.
final _creep = _alt(
  'creep',
  'The Creep',
  _p(
    legs(uL: -22, lL: 42, zL: 8, uR: -8, lR: 16, zR: 10),
    armL(-34, 14, -60),
    armR(8, 22, -20),
    body(
      spine: 12,
      chest: 6,
      head: 10,
      roll: -9,
      tilt: 5,
      slideX: -0.05,
      twist: 6,
    ),
  ),
  _p(
    soft(0.42, apart: 8),
    armL(-10, 20, -50),
    armR(-10, 20, -50),
    body(spine: 14, chest: 6, head: 12, lift: -0.01),
  ),
);

/// Bart Simpson: the legs cross and hop, the knees pushing in and out,
/// the hands swinging in front.
final _bartSimpson = _alt(
  'bartSimpson',
  'Bart Simpson',
  _p(
    legs(uL: -18, lL: 38, zL: -22, uR: -24, lR: 42, zR: -6),
    armL(-44, 6, -60),
    armR(-44, 6, -60),
    body(spine: 10, slideX: -0.02, twist: 8),
  ),
  _p(
    soft(0.4, apart: 16),
    armL(-20, 24, -70),
    armR(-20, 24, -70),
    body(spine: 10, lift: -0.012),
  ),
);

/// Cabbage Patch: feet wide, the hips twisting, the fists stirring in
/// circles in front of the chest.
final _cabbagePatch = () {
  final b = danceBeat;
  Pose frame(double hipTwist, double lx, double rx, double lz, double rz) => _p(
    soft(0.3, apart: 12),
    armL(lx, lz, -105),
    armR(rx, rz, -105),
    body(spine: 4, twist: hipTwist, lift: -0.006 * hipTwist.abs() / 12),
  );
  // The fists circle: forward, in, back, out (a quarter beat each way).
  final k = <(double, Pose)>[];
  final steps = [
    (-14.0, -62.0, -30.0, 10.0, 18.0),
    (0.0, -46.0, -46.0, 26.0, 26.0),
    (14.0, -30.0, -62.0, 18.0, 10.0),
    (0.0, -46.0, -46.0, 4.0, 4.0),
  ];
  for (var i = 0; i < 8; i++) {
    final s = steps[i % 4];
    k.add((b * 0.5 * i, frame(s.$1, s.$2, s.$3, s.$4, s.$5)));
  }
  k.add((b * 4, k.first.$2));
  return Move('cabbagePatch', 'Cabbage Patch', 4 * b, k);
}();

/// The Fila: stepping to the side with a kick back, the fists chopping
/// forward in turn, the chest bouncing.
final _fila = _alt(
  'fila',
  'The Fila',
  _p(
    legs(uL: 8, lL: 84, airL: true, uR: -14, lR: 30),
    armR(-56, 10, -85),
    armL(-16, 12, -100),
    body(spine: 8, chest: 4, twist: 10, slideX: -0.03, lift: 0.0),
  ),
  _p(
    soft(0.26, apart: 4),
    armL(-34, 12, -95),
    armR(-34, 12, -95),
    body(spine: 8, lift: -0.012),
  ),
  beats: 2,
);

/// New School Shake: quick: the arms shaking, the shoulders and knees
/// pumping on every half beat.
final _newSchoolShake = () {
  final b = danceBeat;
  Pose shake(bool up) => _p(
    soft(up ? 0.15 : 0.4, apart: 10),
    armL(up ? -30 : -60, 40, up ? -110 : -60),
    armR(up ? -60 : -30, 40, up ? -60 : -110),
    body(spine: up ? 2 : 10, chest: up ? -3 : 5, roll: up ? 6 : -6, head: 4),
  );
  return Move('newSchoolShake', 'New School Shake', b, [
    (0, shake(true)),
    (b * 0.25, shake(false)),
    (b * 0.5, shake(true)),
    (b * 0.75, shake(false)),
    (b, shake(true)),
  ]);
}();

/// Old School Shake: the chest and shoulders shaking from side to side
/// with the hands up and out, the knees swaying under it.
final _oldSchoolShake = () {
  final b = danceBeat;
  Pose shake(double s) => _p(
    legs(
      uL: -14 - 6 * s,
      lL: 24 + 10 * s,
      zL: 8,
      uR: -14 + 6 * s,
      lR: 24 - 10 * s,
      zR: 8,
    ),
    armL(-30, 46, -95),
    armR(-30, 46, -95),
    body(
      spine: 4,
      roll: 12 * s,
      twist: 10 * s,
      slideX: -0.02 * s,
      tilt: -4 * s,
    ),
  );
  return Move('oldSchoolShake', 'Old School Shake', 2 * b, [
    (0, shake(1)),
    (b * 0.5, shake(-1)),
    (b, shake(1)),
    (b * 1.5, shake(-1)),
    (b * 2, shake(1)),
  ]);
}();

/// The hip hop steps, in the order of the reference video.
final danceMoves = <Move>[
  _runningMan,
  _rogerRabbit,
  _tomAndJerry,
  _flyGirls,
  _bizMarkie,
  _roboCop,
  _rooftop,
  _wop,
  _baseballBat,
  _houseParty,
  _creep,
  _bartSimpson,
  _cabbagePatch,
  _fila,
  _newSchoolShake,
  _oldSchoolShake,
];
