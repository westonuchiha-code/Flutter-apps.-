// Character Creator people and rides on Puppet Stage: read from Locker
// presets, kept in the movie (they open without the Locker), built and
// driven like the stage's own people, with moods, lip sync and boards.
import 'dart:convert';

import 'package:character_kit/facet.dart' as ck;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/creator.dart';
import 'package:puppet_stage/src/movie.dart';
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/staging.dart';
import 'package:ride_kit/ride_kit.dart' as rk;

List<int> _bytes(Object j) => utf8.encode(jsonEncode(j));

Map<Node, Matrix4> _worlds(Node root) {
  final out = <Node, Matrix4>{};
  root.visit(Matrix4.identity(), (n, w) => out[n] = w.clone());
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final juno = ck.junoDesign.toJson();
  final board = rk.skateboardPresets.first.toJson();

  group('Locker presets', () {
    test('a character and a ride are read; anything else is not', () {
      final c = readCreatorPreset(_bytes(juno))!;
      expect(c.$1, CreatorKind.character);
      expect(c.$2['name'], ck.junoDesign.name);
      final r = readCreatorPreset(_bytes(board))!;
      expect(r.$1, CreatorKind.ride);
      expect(readCreatorPreset(_bytes({'kind': 'puppet_template'})), isNull);
      expect(readCreatorPreset(utf8.encode('not json')), isNull);
      expect(readCreatorPreset(_bytes([1, 2])), isNull);
    });

    test('a new actor carries the design', () {
      final a = creatorActor(CreatorKind.character, juno, x: 1, z: 2);
      expect(a.facet, isNotNull);
      expect(a.isPerson, isTrue);
      expect(a.what, 'Character Creator');
      final r = creatorActor(CreatorKind.ride, board);
      expect(r.isPerson, isFalse);
      expect(r.facing, 90);
    });
  });

  test('a movie keeps Creator people, boards, moods and lip sync', () {
    final m = Movie(
      actors: [
        Actor(
          kind: creatorActor(CreatorKind.character, juno).kind,
          name: 'Juno',
          facet: juno,
          board: board,
          boardHeld: true,
          mood: 'joy',
          moodAmount: 0.6,
          actions: [
            Action(ActionType.move, move: 'talk', seconds: 2),
            Action(
              ActionType.wait,
              seconds: 1,
              mood: 'anger',
              moodAmount: 0.5,
              talk: true,
            ),
          ],
        ),
        creatorActor(CreatorKind.ride, board, x: 2),
      ],
    );
    final text = jsonEncode(m.toJson());
    final back = Movie.fromJson(jsonDecode(text));
    expect(jsonEncode(back.toJson()), text);
    final a = back.actors.first;
    expect(ck.CharacterDesign.fromJson(a.facet).toJson(), juno);
    expect(a.board, board);
    expect(a.boardHeld, isTrue);
    expect(a.mood, 'joy');
    expect(a.actions[1].mood, 'anger');
    expect(a.actions[1].talk, isTrue);
    expect(back.actors[1].ride, board);
    // (An old movie, without any of it, still reads.)
    final old = Movie.fromJson({
      'kind': Movie.kind,
      'actors': [
        {'kind': 'man', 'name': 'Ben'},
      ],
    });
    expect(old.actors.first.facet, isNull);
    expect(old.actors.first.actions, isEmpty);
  });

  test('the timeline sets the face and the talking', () {
    final a = Actor(
      kind: creatorActor(CreatorKind.character, juno).kind,
      name: 'Juno',
      facet: juno,
      mood: 'joy',
      actions: [
        Action(ActionType.move, move: 'talk', seconds: 2),
        Action(ActionType.wait, seconds: 1, mood: 'sadness', moodAmount: 0.5),
        Action(ActionType.move, move: 'wave', seconds: 1, talk: true),
      ],
    );
    final s0 = stateAt(a, 1);
    expect(s0.mood, 'joy');
    expect(s0.talking, isTrue);
    final s1 = stateAt(a, 2.5);
    expect(s1.mood, 'sadness');
    expect(s1.moodAmount, 0.5);
    expect(s1.talking, isFalse);
    expect(stateAt(a, 3.5).talking, isTrue);
    // After the last action: their own mood, quiet.
    final end = stateAt(a, 9);
    expect(end.talking, isFalse);
    expect(end.mood, 'joy');
  });

  test('faces: moods, talking mouths and blinks', () {
    expect(moodNamed('joy'), ck.Mood.joy);
    expect(moodNamed('nope'), isNull);
    expect(moodLabel(null), 'Neutral');
    expect(moodLabel('joy'), 'Joy');
    final still = faceAt('joy', 1, 1);
    expect(still.key, ck.FaceState.mood(ck.Mood.joy).key);
    final mouths = {
      for (var t = 0.5; t < 1.5; t += 1 / talkRate)
        faceAt('joy', 1, t, talking: true).key,
    };
    expect(mouths.length, greaterThan(2));
    expect(faceAt(null, 1, 0.05).key, isNot(ck.FaceState.neutral.key));
    // Every face a movie shows is among those painted before a video.
    final a = Actor(
      kind: creatorActor(CreatorKind.character, juno).kind,
      name: 'Juno',
      facet: juno,
      actions: [Action(ActionType.move, move: 'talk', seconds: 3)],
    );
    final ready = {for (final f in facesOf(a)) f.key};
    for (var t = 0.0; t < 3; t += 1 / 30) {
      final st = stateAt(a, t);
      expect(
        ready,
        contains(faceAt(st.mood, st.moodAmount, t, talking: st.talking).key),
        reason: 'at $t',
      );
    }
  });

  test(
    'a Creator person does every move, stands on a board and rides it',
    () async {
      final factory = CreatorFactory(inline: true);
      final a = creatorActor(CreatorKind.character, juno)..board = board;
      final fig = (await creatorFigure(a, factory))! as FacetFigure;
      expect(
        fig.moves.map((m) => m.id),
        containsAll(['wave', 'dance', 'talk']),
      );
      for (final m in moves) {
        fig.show(ActorState(0, 0, 90, m.id, m.duration * 0.4), now: 1);
        updateSkins(fig.root);
        for (final n in fig.root.children) {
          for (final v in n.mesh?.positions ?? const <double>[]) {
            expect(v.isFinite, isTrue, reason: m.id);
          }
        }
      }
      // Standing on it: the soles on the deck, over the bolts.
      final ride = fig.board!;
      fig.show(const ActorState(0, 0, 0, 'idle', 0));
      final w = _worlds(fig.root);
      final deck = w[ride.root]!;
      final front = deck.transformed3(ride.attach.frontFoot.clone());
      final back = deck.transformed3(ride.attach.backFoot.clone());
      final feet = [
        for (final f in ['footL', 'footR'])
          w[fig.facet.joints[f]]!.getTranslation(),
      ];
      // (The feet stand along the board, over its bolts, above the deck.)
      for (final foot in feet) {
        final dFront = (foot.xz - front.xz).length;
        final dBack = (foot.xz - back.xz).length;
        expect(
          [dFront, dBack].reduce((p, q) => p < q ? p : q),
          lessThan(0.12),
          reason: 'foot $foot, bolts $front $back',
        );
        expect(foot.y, greaterThan(front.y - 0.02));
        expect(foot.y, lessThan(front.y + 0.25));
      }
      // Walking rolls the board and keeps the rider's legs still.
      fig.show(const ActorState(0, 0, 0, 'walk', 1));
      expect(ride.wheels.first.rotation.w, isNot(closeTo(1, 1e-6)));
      // Carried instead: it hangs from the left hand.
      fig.setBoard(ride, held: true);
      fig.show(const ActorState(0, 0, 0, 'idle', 0));
      final hw = _worlds(fig.root);
      final hand = hw[fig.facet.joints['handL']]!.getTranslation();
      final held = hw[ride.root]!.transformed3(ride.attach.frontFoot.clone());
      expect((held - hand).length, lessThan(0.6));
      fig.dispose();
    },
  );

  test('a movie with a Creator person and a ride stages and poses', () async {
    final m = Movie(
      actors: [
        creatorActor(CreatorKind.character, juno)
          ..mood = 'joy'
          ..actions.addAll([
            Action(ActionType.move, move: 'talk', seconds: 1),
            Action(ActionType.walk, x: 1, z: 1),
          ]),
        creatorActor(CreatorKind.ride, board, x: 1)
          ..actions.add(Action(ActionType.run, x: 3, z: 0)),
      ],
    );
    final s = await Staging.build(m);
    final person = s.figures[m.actors[0].id]! as FacetFigure;
    expect(s.figures[m.actors[1].id], isA<RideFigure>());
    expect(
      person.facet.cachedFaces,
      greaterThanOrEqualTo(facesOf(m.actors[0]).length),
    );
    for (var t = 0.0; t < m.duration; t += 0.25) {
      s.pose(t);
    }
    final st = stateAt(m.actors[0], 0.5);
    s.pose(0.5);
    expect(
      person.facet.faceState.key,
      faceAt(
        st.mood,
        st.moodAmount,
        0.5,
        talking: true,
        offset: ck.junoDesign.toSpec().name.length * 0.37,
      ).key,
    );
    person.dispose();
  });
}
