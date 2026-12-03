import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/face.dart' show paintFaceState;
import 'package:flutter_test/flutter_test.dart';

CharacterDesign _face(CharacterDesign d, Map<String, Object?> over) =>
    d.copyWith(face: FaceDesign.fromJson({...d.face.toJson(), ...over}));

int _hash(Iterable<int> px) => Object.hashAll(px);

void main() {
  group('face placement', () {
    test('at rest it is not saved, and paints as before', () {
      for (final d in [junoDesign, keiDesign, boDesign]) {
        final j = d.face.toJson();
        for (final k in FaceDesign.placementRanges.keys) {
          expect(j.containsKey(k), isFalse, reason: k);
        }
        final same = _face(d, {
          'eyeTilt': 0,
          'browY': 0,
          'browGap': 0,
          'browSize': 1,
          'mouthSize': 1,
        });
        expect(same.toJson().toString(), d.toJson().toString());
        for (final scale in [1, 2]) {
          expect(
            _hash(paintFaceState(same.toSpec(), FaceState.neutral, scale)),
            _hash(paintFaceState(d.toSpec(), FaceState.neutral, scale)),
          );
        }
      }
    });

    test('each number moves the picture, survives JSON and is clamped', () {
      final base = _hash(
        paintFaceState(junoDesign.toSpec(), FaceState.neutral, 1),
      );
      final seen = {base};
      for (final e in FaceDesign.placementRanges.entries) {
        final (lo, hi) = e.value;
        for (final v in [lo, hi]) {
          final d = _face(junoDesign, {e.key: v});
          expect(d.validate(), isEmpty);
          final back = CharacterDesign.fromJson(d.toJson());
          expect(back.face.toJson()[e.key], v, reason: e.key);
          expect(
            seen.add(_hash(paintFaceState(d.toSpec(), FaceState.neutral, 1))),
            isTrue,
            reason: '${e.key} $v',
          );
        }
        final wild = _face(junoDesign, {e.key: 99.0});
        expect(wild.face.toJson()[e.key], hi);
        expect(_face(junoDesign, {e.key: -99.0}).face.toJson()[e.key], lo);
      }
    });

    test('placement holds through every mood, on every eye style', () {
      for (final eyes in FacetParts.inSlot(PartSlot.eyes)) {
        final plain = _face(junoDesign, {'eyes': eyes.id});
        final placed = _face(plain, {
          'eyeTilt': 0.8,
          'browY': 0.03,
          'browGap': 0.02,
          'browSize': 1.3,
          'mouthSize': 1.4,
        });
        for (final m in [Mood.joy, Mood.anger, Mood.cheer, Mood.aghast]) {
          expect(
            _hash(paintFaceState(placed.toSpec(), m.face.quantised, 1)),
            isNot(_hash(paintFaceState(plain.toSpec(), m.face.quantised, 1))),
            reason: '${eyes.id} ${m.name}',
          );
        }
      }
      expect(
        _face(junoDesign, {'eyeTilt': 0.5}).face.unplaced.toJson().toString(),
        junoDesign.face.toJson().toString(),
      );
    });
  });
}
