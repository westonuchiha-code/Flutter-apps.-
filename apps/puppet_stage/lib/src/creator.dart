// People and rides made in the Character Creator, on Puppet Stage: their
// designs (character_kit's CharacterDesign, ride_kit's ItemDesign) are
// kept in the movie, built off the UI thread, and driven like the stage's
// own people (they share its skeleton, so every move plays).
import 'dart:convert';
import 'dart:math' as math;

import 'package:app_shell/app_shell.dart' show runInBackground;
import 'package:character_kit/facet.dart' as ck;
import 'package:engine3d/engine3d.dart';
import 'package:ride_kit/ride_kit.dart' as rk;

import 'cast.dart';
import 'figure.dart';
import 'movie.dart';
import 'moves.dart';

/// A design to build off the UI thread: its JSON (so it can be sent) and
/// the look's index.
typedef CreatorJob = (Map<String, Object?>, int);

/// Builds a Creator person's model (meshes and painted pages): the slow
/// part, run in the background.
ck.FacetModel facetModelJob(CreatorJob job) => ck.FacetModel.build(
  ck.CharacterDesign.fromJson(job.$1).toSpec(),
  ck.FacetLook.values[job.$2],
);

/// Builds a ride's model, in the background.
rk.RideModel rideModelJob(CreatorJob job) => rk.buildRideModel(
  rk.RideKit.repair(rk.ItemDesign.fromJson(job.$1)),
  ck.FacetLook.values[job.$2],
);

/// What a preset from the Asset Locker is, for Puppet Stage.
enum CreatorKind { character, ride }

/// The Creator thing in a Locker preset's [bytes] (its kind and its
/// design JSON, checked by reading it), or null if it is something else.
(CreatorKind, Map<String, Object?>)? readCreatorPreset(List<int> bytes) {
  Object? j;
  try {
    j = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    return null;
  }
  if (j is! Map) return null;
  try {
    if (j['kind'] == ck.CharacterDesign.kind) {
      return (CreatorKind.character, ck.CharacterDesign.fromJson(j).toJson());
    }
    if (j['kind'] == rk.ItemDesign.kind) {
      final d = rk.RideKit.repair(rk.ItemDesign.fromJson(j));
      return (CreatorKind.ride, d.toJson());
    }
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
  return null;
}

/// A new actor for a Creator preset (a person or a ride) at [x], [z].
Actor creatorActor(
  CreatorKind kind,
  Map<String, Object?> design, {
  double x = 0,
  double z = 0,
}) {
  final name = '${design['name'] ?? ''}'.trim();
  return switch (kind) {
    CreatorKind.character => Actor(
      kind: Kind.man,
      name: name.isEmpty ? 'Creator person' : name,
      facet: design,
      x: x,
      z: z,
    ),
    // (Side on to the camera: a board shows its length.)
    CreatorKind.ride => Actor(
      kind: Kind.man,
      name: name.isEmpty ? 'Ride' : name,
      ride: design,
      x: x,
      z: z,
      facing: 90,
    ),
  };
}

/// Builds Creator models in the background ([inline]: on this thread, for
/// tools and tests), keeping the recent ones: the same person twice, or a
/// rebuild after a change elsewhere, builds once.
class CreatorFactory {
  CreatorFactory({this.inline = false, this.keep = 12});
  final bool inline;
  final int keep;
  final _recent = <String, Future<Object>>{};

  Future<T> _build<T extends Object>(
    String what,
    Map<String, Object?> json,
    ck.FacetLook look,
    T Function(CreatorJob) job,
  ) {
    final key = '$what|${look.name}|${jsonEncode(json)}';
    final have = _recent.remove(key);
    if (have != null) return (_recent[key] = have).then((m) => m as T);
    final j = (json, look.index);
    final f = inline ? Future.sync(() => job(j)) : runInBackground(job, j);
    _recent[key] = f;
    f.catchError((Object _) {
      _recent.remove(key);
      return Future<T>.error('');
    }).ignore();
    while (_recent.length > keep) {
      _recent.remove(_recent.keys.first);
    }
    return f;
  }

  Future<ck.FacetModel> facet(Map<String, Object?> design, ck.FacetLook look) =>
      _build('c', design, look, facetModelJob);

  Future<rk.RideModel> ride(Map<String, Object?> design, ck.FacetLook look) =>
      _build('r', design, look, rideModelJob);
}

/// The lip-sync shapes a talking mouth runs through, 6.5 a second (as
/// the Character Creator's mood preview).
const talkCycle = [
  ck.FacetFace.mouthA,
  ck.FacetFace.mouthClosed,
  ck.FacetFace.mouthE,
  ck.FacetFace.mouthO,
  ck.FacetFace.talk,
  ck.FacetFace.mouthClosed,
];

/// Mouth shapes a second while talking.
const talkRate = 6.5;

/// How long a blink lasts, and how often one comes (seconds).
const blinkLength = 0.12, blinkEvery = 3.7;

/// character_kit's mood called [name] (null if none is).
ck.Mood? moodNamed(String? name) => name == null
    ? null
    : ck.Mood.values.where((m) => m.name == name).firstOrNull;

/// The names of character_kit's moods, in its order (round the wheel of
/// feelings).
final moodNames = [for (final m in ck.Mood.values) m.name];

/// A mood's name for people ('surprise' → 'Surprise').
String moodLabel(String? name) {
  if (name == null || name.isEmpty) return 'Neutral';
  final spaced = name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => ' ${m[0]!.toLowerCase()}',
  );
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// The face for [mood] at [amount], [time] seconds in ([offset] staggers
/// blinks between people): talking runs the mouth through [talkCycle],
/// and open eyes blink every [blinkEvery] seconds.
ck.FaceState faceAt(
  String? mood,
  double amount,
  double time, {
  bool talking = false,
  double offset = 0,
}) {
  final m = moodNamed(mood);
  var f = m == null
      ? ck.FaceState.neutral
      : ck.FaceState.mood(m, amount.clamp(0.0, 1.0).toDouble());
  if (talking) {
    final shape = talkCycle[(time * talkRate).floor() % talkCycle.length];
    f = f.withMouthOf(ck.faceStateOf(shape));
  }
  if ((time + offset) % blinkEvery < blinkLength) f = _blink(f);
  return f;
}

ck.FaceState _blink(ck.FaceState f) {
  // (Drawn-on eyes and eyes already squeezed shut are left alone.)
  ck.EyeState shut(ck.EyeState e) =>
      e.swap == ck.EyeSwap.none && e.open > 0.25 && e.happy < 0.5
      ? e.copyWith(open: 0)
      : e;
  return f.copyWith(eyeL: shut(f.eyeL), eyeR: shut(f.eyeR));
}

/// Every face [a] can show in the movie (to paint them all before a
/// video is made, so each frame has its own exact face).
Set<ck.FaceState> facesOf(Actor a) {
  final moods = <(String?, double, bool)>{(a.mood, a.moodAmount, false)};
  for (final act in a.actions) {
    final m = act.mood ?? a.mood;
    final k = act.mood != null ? act.moodAmount : a.moodAmount;
    moods.add((m, k, act.talking));
  }
  final out = <ck.FaceState>{};
  for (final (m, k, talking) in moods) {
    final mood = moodNamed(m);
    final base = mood == null
        ? ck.FaceState.neutral
        : ck.FaceState.mood(mood, k.clamp(0.0, 1.0).toDouble());
    out
      ..add(base)
      ..add(_blink(base));
    if (talking) {
      for (final s in talkCycle) {
        final f = base.withMouthOf(ck.faceStateOf(s));
        out
          ..add(f)
          ..add(_blink(f));
      }
    }
  }
  return out;
}

/// A Character Creator person: clothes, hair and a painted face that
/// shows moods and talks.
class FacetFigure extends Figure {
  FacetFigure(this.facet)
    : character = Character(
        'human',
        facet.root,
        facet.joints,
        facet.rest,
        facet.hipsY,
        liftRef: ck.FacetCharacter.liftRef,
      ) {
    clips = clipsFor(character);
  }

  final ck.FacetCharacter facet;
  final Character character;
  late final Map<String, AnimationClip> clips;

  /// Staggers blinks between people.
  late final double _blinkOffset = facet.model.spec.name.length * 0.37;

  @override
  Node get root => facet.root;
  @override
  Character get rig => character;
  @override
  List<MoveChoice> get moves => [
    for (final m in movesFor('human'))
      if (m.id != 'walk' && m.id != 'run') (id: m.id, label: m.label),
  ];

  @override
  void apply(ActorState st) => applyState(character, clips, st);

  @override
  void show(ActorState st, {double groundY = 0, double now = 0}) {
    super.show(st, groundY: groundY, now: now);
    // (Hanging things swing after the body.)
    facet.animate(now);
    final f = faceAt(
      st.mood,
      st.moodAmount,
      now,
      talking: st.talking,
      offset: _blinkOffset,
    );
    if (facet.faceState.key != f.key) facet.showFace(f);
  }

  /// Paints [faces] now (before a video: every frame then has its face).
  Future<void> prepare(Iterable<ck.FaceState> faces) =>
      facet.prepareFaces(faces);

  void dispose() => facet.dispose();
}

/// A ride on its own (a skateboard left on the set): it rolls along when
/// it moves, front first.
class RideFigure extends Figure {
  RideFigure(this.ride)
    : root = Node(name: 'actor')
        ..add(
          Node(
            name: 'turn',
            // (A ride's front is +X; the actor's facing is +Z.)
            rotation: Quaternion.axisAngle(Vector3(0, 1, 0), -math.pi / 2),
          )..add(ride.root),
        );

  final rk.Ride ride;
  @override
  final Node root;
  @override
  Character? get rig => null;
  @override
  List<MoveChoice> get moves => const [];

  @override
  void apply(ActorState st) {
    _placeRide(st);
    final moving = st.move == 'walk' || st.move == 'run';
    final speed = st.move == 'run' ? Movie.runSpeed : Movie.walkSpeed;
    ride.travel(moving ? st.moveTime * speed : 0);
  }

  void _placeRide(ActorState st) => root
    ..position = Vector3(st.x, 0, st.z)
    ..rotation = Quaternion.axisAngle(
      Vector3(0, 1, 0),
      st.facing * math.pi / 180,
    );
}

/// The look Creator models are built in for the stage's look.
ck.FacetLook creatorLook({bool clean = false}) =>
    clean ? ck.FacetLook.clean : ck.FacetLook.ps1;

/// The figure for a Creator actor (a person or a ride), or null if [a] is
/// not one. A person's board is put under their feet (or in a hand).
Future<Figure?> creatorFigure(
  Actor a,
  CreatorFactory factory, {
  bool clean = false,
}) async {
  final look = creatorLook(clean: clean);
  final Figure fig;
  final design = a.facet, ride = a.ride;
  if (design != null) {
    final model = await factory.facet(design, look);
    fig = FacetFigure(await ck.instantiateFacet(model));
  } else if (ride != null) {
    fig = RideFigure(await rk.instantiateRide(await factory.ride(ride, look)));
  } else {
    return null;
  }
  fig.root.scale.setValues(a.scale, a.scale, a.scale);
  await fitBoard(fig, a, factory, clean: clean);
  fig.hold(a.holds);
  return fig;
}

/// Puts [a]'s board (if any) on [fig].
Future<void> fitBoard(
  Figure fig,
  Actor a,
  CreatorFactory factory, {
  bool clean = false,
}) async {
  final b = a.board;
  if (b == null || fig.rig == null || !a.isPerson) {
    fig.setBoard(null);
    return;
  }
  final model = await factory.ride(b, creatorLook(clean: clean));
  fig.setBoard(await rk.instantiateRide(model), held: a.boardHeld);
}
