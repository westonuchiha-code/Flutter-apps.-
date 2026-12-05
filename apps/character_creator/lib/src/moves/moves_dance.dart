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
];

/// The name a step is shown by: "Dance n", n being its place in [danceOrder].
String danceLabel(String id) => 'Dance ${danceOrder.indexOf(id) + 1}';

/// A change to one key of a step, by hand: [phase] is 0..1 round the loop.
typedef Polish = Pose Function(double phase, Pose pose);

/// Hand polish per step, on top of the measured motion (none needed so
/// far: the steps are tuned by their settings in the retarget tool). Only
/// change the upper body here: the legs are solved for planted feet.
final _polish = <String, Polish>{};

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
  // The loop closes on its first key.
  keys.add((duration, keys.first.$2));
  dancePlants[id] = plants;
  return Move(id, label, duration, keys);
}

/// How many beats each hip hop step lasts.
final danceBeats = <String, int>{
  for (final e in danceData.entries) e.key: e.value.$2,
};

/// The hip hop steps.
final danceMoves = <Move>[
  for (final id in danceOrder)
    if (danceData.containsKey(id)) _decode(id),
];
