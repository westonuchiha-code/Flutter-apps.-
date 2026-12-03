import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/face.dart' show paintFaceState;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final specs = [
    for (final d in [junoDesign, keiDesign, boDesign]) d.toSpec(),
  ];
  int hash(Iterable<int> px) => Object.hashAll(px);

  group('gag faces', () {
    test('the first faces keep their keys: nothing new in them', () {
      for (final m in Mood.values.take(Mood.deadpan.index)) {
        expect(m.face.key.contains(';'), isFalse, reason: m.name);
      }
      for (final f in FacetFace.values) {
        expect(faceStateOf(f).key.contains(';'), isFalse, reason: f.name);
      }
      expect(Mood.values.indexOf(Mood.sulk), Mood.deadpan.index - 1);
    });

    test('every eye swap is a drawing of its own, on every face', () {
      for (final s in specs) {
        final seen = <int>{};
        for (final swap in EyeSwap.values) {
          final state = FaceState.both(eyes: EyeState(swap: swap));
          expect(state.quantised.eyeL.swap, swap);
          expect(seen.add(hash(paintFaceState(s, state, 1))), isTrue);
          expect(state.key, state.quantised.key);
        }
        // One eye only: not the same as both.
        final one = FaceState(eyeL: EyeState(swap: EyeSwap.cross));
        expect(seen.add(hash(paintFaceState(s, one, 1))), isTrue);
      }
    });

    test('every gag mouth is a drawing of its own', () {
      for (final s in specs) {
        final seen = <int>{};
        for (final m in MouthShape.values) {
          final px = paintFaceState(s, FaceState(mouth: m), 1);
          if (m.index >= MouthShape.shark.index) {
            expect(seen.add(hash(px)), isTrue, reason: m.name);
          }
        }
      }
    });

    test('glossy eyes add light; a swap takes over half way to its mood', () {
      final s = specs.first;
      final plain = paintFaceState(s, FaceState.neutral, 1);
      final gloss = paintFaceState(
        s,
        const FaceState.both(eyes: EyeState(gloss: 1)),
        1,
      );
      expect(hash(gloss), isNot(hash(plain)));
      expect(FaceState.mood(Mood.deadpan, 0.4).eyeL.swap, EyeSwap.none);
      expect(FaceState.mood(Mood.deadpan, 0.6).eyeL.swap, EyeSwap.dot);
      expect(
        FaceState.mood(Mood.deadpan).distanceTo(FaceState.mood(Mood.wonder)),
        greaterThan(0),
      );
    });

    test('the gag moods are all different pictures', () {
      for (final s in specs) {
        final seen = <int>{};
        for (final m in Mood.values.skip(Mood.deadpan.index)) {
          expect(
            seen.add(hash(paintFaceState(s, m.face.quantised, 1))),
            isTrue,
            reason: m.name,
          );
        }
      }
    });

    test('every mark over the face changes the picture, level by level', () {
      const marks = <FaceState>[
        FaceState(hatch: 1),
        FaceState(hatch: 2),
        FaceState(bags: 1),
        FaceState(bags: 2),
        FaceState(grime: 1),
        FaceState(grime: 2),
        FaceState(chew: 1),
        FaceState(chew: -1),
        FaceState(shake: 1),
        FaceState(shake: 2),
        FaceState(cel: 1),
        FaceState(cel: 2),
        FaceState(tears: 2),
        FaceState(tears: 3),
      ];
      for (final s in specs) {
        final seen = {hash(paintFaceState(s, FaceState.neutral, 1))};
        for (final m in marks) {
          expect(m.key.contains(';') || m.tears > 0, isTrue);
          expect(m.quantised.key, m.key);
          expect(
            seen.add(hash(paintFaceState(s, m, 1))),
            isTrue,
            reason: m.key,
          );
        }
      }
      // They blend like every other number.
      final half = FaceState.neutral.lerp(
        const FaceState(cel: 2, chew: -1),
        0.5,
      );
      expect(half.cel, 1);
      expect(half.chew, -0.5);
      expect(const FaceState(bags: 2).copyWith(grime: 1).bags, 2);
    });
  });
}
