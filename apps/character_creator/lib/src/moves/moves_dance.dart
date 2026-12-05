// Copied unchanged from apps/puppet_stage/lib/src/moves_dance.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// Hip hop dance steps as loops on the beat, shown as "Dance 1", "Dance 2",
// ... (owner's call: the motion capture isn't exact, so the steps don't
// carry real dance names; numbers are easier to refine and talk about).
// The ids below are internal only (saved projects use them).
//
// The motion was measured from reference videos of dancers (pose tracking
// on every frame) and fitted to our skeleton: hips that bounce, slide and
// turn, a chest and shoulders that groove, knees that bend, feet planted
// by leg IK. The keys live in moves_dance_data.dart, written by
// tool/mocap_retarget_test.dart (see tool/MOCAP.md); the hand polish on top
// is in [_polish] below.
//
// Every step is a whole number of beats at [danceBpm] (a beat is
// [danceBeat] seconds); play a move faster or slower with the action's
// rate to sit on another song's tempo (rate = songBpm / danceBpm).
import 'dart:math' as math;

import 'moves.dart';
import 'moves_dance_data.dart';

const danceBpm = 100.0;
const danceBeat = 60 / danceBpm;

/// The joints of a key line in moves_dance_data.dart, in order.
const _joints = [
  'hips', 'spine', 'chest', 'neck', 'head', //
  'upperArmL', 'lowerArmL', 'upperArmR', 'lowerArmR',
  'upperLegL', 'lowerLegL', 'footL', 'upperLegR', 'lowerLegR', 'footR',
];

/// The steps in the order of the reference videos.
const danceOrder = [
  'runningMan', 'rogerRabbit', 'tomAndJerry', 'flyGirls', 'bizMarkie', //
  'roboCop', 'rooftop', 'wop', 'baseballBat', 'houseParty', 'creep',
  'bartSimpson', 'cabbagePatch', 'fila', 'newSchoolShake', 'oldSchoolShake',
  'smurf', 'prep', 'reebok', 'happyFeet',
  'riverWave', 'riverSway', 'riverTwist', 'alleyCombo', 'alleyStrut',
  'alleyBounce', 'riverSweep', 'riverTurn', 'riverReach', 'riverBow',
  'riverSpell', 'riverKnees', 'partyMachine', 'butterfly', 'butterflyB',
  'bartTwo', 'pepperSeed', 'pepperSeedB', 'brooklyn', 'brooklynB',
  'chainAlley', 'chainRiver', 'chainBlock',
];

/// The name a step is shown by: "Dance n", n being its place in [danceOrder].
String danceLabel(String id) => 'Dance ${danceOrder.indexOf(id) + 1}';

/// A change to one key of a step, by hand: [phase] is 0..1 round the loop.
typedef Polish = Pose Function(double phase, Pose pose);

/// Hand polish per step, on top of the measured motion (none needed so
/// far: the steps are tuned by their settings in the retarget tool). Only
/// change the upper body here: the legs are solved for planted feet.
final _polish = <String, Polish>{};

/// Keys where the tracker slipped for one frame (every leg joint jerks
/// away and straight back): their legs are set halfway between the keys
/// on either side. Only keys where neither foot is planted.
const _trackerSlips = <String, List<int>>{
  'rogerRabbit': [2],
};

const _legJoints = [
  'upperLegL', 'lowerLegL', 'footL', 'upperLegR', 'lowerLegR', 'footR', //
];

typedef _Quat = (double, double, double, double);

/// The rotation of Euler angles in degrees (Y, then X, then Z: as cast.dart's
/// euler).
_Quat _quat((double, double, double) e) {
  const k = math.pi / 360;
  final (cx, sx) = (math.cos(e.$1 * k), math.sin(e.$1 * k));
  final (cy, sy) = (math.cos(e.$2 * k), math.sin(e.$2 * k));
  final (cz, sz) = (math.cos(e.$3 * k), math.sin(e.$3 * k));
  // (w, x, y, z) of Ry * Rx * Rz.
  return (
    cy * cx * cz + sy * sx * sz,
    cy * sx * cz + sy * cx * sz,
    sy * cx * cz - cy * sx * sz,
    cy * cx * sz - sy * sx * cz,
  );
}

/// Euler angles in degrees (as [_quat] takes them) of a rotation.
(double, double, double) _euler(_Quat q) {
  final (w, x, y, z) = q;
  const d = 180 / math.pi;
  final m12 = 2 * (y * z - w * x);
  final m02 = 2 * (x * z + w * y), m22 = 1 - 2 * (x * x + y * y);
  final m10 = 2 * (x * y + w * z), m11 = 1 - 2 * (x * x + z * z);
  return (
    math.asin((-m12).clamp(-1.0, 1.0)) * d,
    math.atan2(m02, m22) * d,
    math.atan2(m10, m11) * d,
  );
}

/// The rotation halfway between [a] and [b] (Euler angles in degrees).
(double, double, double) halfway(
  (double, double, double) a,
  (double, double, double) b,
) {
  final p = _quat(a);
  var q = _quat(b);
  if (p.$1 * q.$1 + p.$2 * q.$2 + p.$3 * q.$3 + p.$4 * q.$4 < 0) {
    q = (-q.$1, -q.$2, -q.$3, -q.$4);
  }
  final m = (p.$1 + q.$1, p.$2 + q.$2, p.$3 + q.$3, p.$4 + q.$4);
  final n = math.sqrt(m.$1 * m.$1 + m.$2 * m.$2 + m.$3 * m.$3 + m.$4 * m.$4);
  return _euler((m.$1 / n, m.$2 / n, m.$3 / n, m.$4 / n));
}

/// For each step, which feet (left, right) stand planted at each key.
final dancePlants = <String, List<(bool, bool)>>{};

Move _decode(String id) {
  final (_, beats, text) = danceData[id]!;
  final label = danceLabel(id);
  final lines = [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim().split(' '),
  ];
  final n = lines.length;
  final duration = beats * danceBeat;
  final polish = _polish[id];
  final keys = <(double, Pose)>[];
  final plants = <(bool, bool)>[];
  for (final (i, l) in lines.indexed) {
    final v = [for (final s in l.take(3 + _joints.length * 3)) double.parse(s)];
    var pose = <String, (double, double, double)>{
      'lift': (v[0], 0, 0),
      'slide': (v[1], v[2], 0),
      for (final (j, name) in _joints.indexed)
        name: (v[3 + j * 3], v[4 + j * 3], v[5 + j * 3]),
    };
    if (polish != null) pose = polish(i / n, pose);
    keys.add((duration * i / n, pose));
    plants.add((l.last[0] == '1', l.last[1] == '1'));
  }
  for (final i in _trackerSlips[id] ?? const <int>[]) {
    final before = keys[(i + n - 1) % n].$2, after = keys[(i + 1) % n].$2;
    final pose = Map.of(keys[i].$2);
    for (final j in _legJoints) {
      pose[j] = halfway(before[j]!, after[j]!);
    }
    keys[i] = (keys[i].$1, pose);
  }
  // The loop closes on its first key.
  keys.add((duration, keys.first.$2));
  dancePlants[id] = plants;
  return Move(id, label, duration, keys);
}

/// Our own dances: steps played one after another as one loop. Each step
/// is crossfaded into the next over [_chainFade] keys either side of the
/// join (both steps keep playing as loops while one fades into the other),
/// and no foot counts as planted during a fade.
const danceChains = <String, List<String>>{
  'chainAlley': ['alleyCombo', 'alleyBounce', 'alleyBounce'],
  'chainRiver': ['riverKnees', 'riverWave'],
  'chainBlock': ['bartTwo', 'pepperSeed', 'brooklyn', 'alleyBounce'],
};

const _chainFade = 3;

/// The pose [t] of the way from [a] to [b].
Pose _mix(Pose a, Pose b, double t) => {
  for (final e in a.entries)
    e.key: e.key == 'lift' || e.key == 'slide'
        ? (
            e.value.$1 + (b[e.key]!.$1 - e.value.$1) * t,
            e.value.$2 + (b[e.key]!.$2 - e.value.$2) * t,
            0.0,
          )
        : _slerp(e.value, b[e.key]!, t),
};

(double, double, double) _slerp(
  (double, double, double) a,
  (double, double, double) b,
  double t,
) {
  final p = _quat(a);
  var q = _quat(b);
  var dot = p.$1 * q.$1 + p.$2 * q.$2 + p.$3 * q.$3 + p.$4 * q.$4;
  if (dot < 0) {
    q = (-q.$1, -q.$2, -q.$3, -q.$4);
    dot = -dot;
  }
  var (u, v) = (1 - t, t);
  if (dot < 0.9995) {
    final w = math.acos(dot), k = math.sin(w);
    u = math.sin((1 - t) * w) / k;
    v = math.sin(t * w) / k;
  }
  final m = (
    p.$1 * u + q.$1 * v,
    p.$2 * u + q.$2 * v,
    p.$3 * u + q.$3 * v,
    p.$4 * u + q.$4 * v,
  );
  final n = math.sqrt(m.$1 * m.$1 + m.$2 * m.$2 + m.$3 * m.$3 + m.$4 * m.$4);
  return _euler((m.$1 / n, m.$2 / n, m.$3 / n, m.$4 / n));
}

Move _chain(String id, Map<String, Move> steps) {
  final parts = [for (final p in danceChains[id]!) steps[p]!];
  final poses = <Pose>[];
  final plants = <(bool, bool)>[];
  final starts = <int>[];
  for (final m in parts) {
    starts.add(poses.length);
    poses.addAll([for (final k in m.keys.take(m.keys.length - 1)) k.$2]);
    plants.addAll(dancePlants[m.id]!);
  }
  final n = poses.length;
  for (var s = 0; s < parts.length; s++) {
    final a = parts[(s + parts.length - 1) % parts.length], b = parts[s];
    if (a.id == b.id) continue;
    final na = a.keys.length - 1, nb = b.keys.length - 1;
    for (var j = -_chainFade; j < _chainFade; j++) {
      final w = (j + _chainFade + 0.5) / (2 * _chainFade);
      poses[(starts[s] + j + n) % n] = _mix(
        a.keys[(j + na) % na].$2,
        b.keys[(j + nb) % nb].$2,
        w * w * (3 - 2 * w),
      );
    }
    for (var j = -_chainFade - 1; j <= _chainFade; j++) {
      plants[(starts[s] + j + n) % n] = (false, false);
    }
  }
  final step = danceBeat / 8;
  dancePlants[id] = plants;
  return Move(id, danceLabel(id), n * step, [
    for (final (i, p) in poses.indexed) (i * step, p),
    (n * step, poses.first),
  ]);
}

/// How many beats each hip hop step lasts.
final danceBeats = <String, int>{
  for (final e in danceData.entries) e.key: e.value.$2,
  for (final e in danceChains.entries)
    e.key: [for (final p in e.value) danceData[p]!.$2].reduce((a, b) => a + b),
};

/// The hip hop steps.
final danceMoves = () {
  final steps = {
    for (final id in danceOrder)
      if (danceData.containsKey(id)) id: _decode(id),
  };
  return <Move>[
    for (final id in danceOrder)
      if (steps.containsKey(id))
        steps[id]!
      else if (danceChains.containsKey(id))
        _chain(id, steps),
  ];
}();
