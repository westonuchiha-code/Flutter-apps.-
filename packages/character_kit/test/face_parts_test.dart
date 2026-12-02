import 'dart:convert';
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/face.dart' show paintFaceState;
import 'package:flutter_test/flutter_test.dart';

CharacterDesign _face(CharacterDesign d, Map<String, Object?> over) =>
    d.copyWith(face: FaceDesign.fromJson({...d.face.toJson(), ...over}));

int _differ(Uint32List a, Uint32List b) {
  var n = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) n++;
  }
  return n;
}

void main() {
  group('face part library: eyes', () {
    final neutral = const FaceState().quantised;

    test('the library\'s eye styles are registered after the base three', () {
      final ids = [for (final p in FacetParts.inSlot(PartSlot.eyes)) p.id];
      expect(ids.sublist(3), [for (final e in faceEyeParts) e.id]);
      expect(ids.toSet().length, ids.length);
      expect(faceEyeParts.length, 6);
      for (final e in faceEyeParts) {
        expect(e.paint, isNotNull, reason: e.id);
      }
    });

    test('the default face asks for nothing new: its JSON is unchanged', () {
      for (final d in facetBaseDesigns) {
        final j = d.face.toJson();
        expect(j.containsKey('under'), isFalse);
        expect(j.containsKey('highlight'), isFalse);
        final h = d.toSpec().head;
        expect(h.eyePart, isNull);
        expect(h.underEye, 'none');
        expect(h.highlight, isNull);
      }
    });

    test('every style paints its own eyes, in every mood, at both sizes', () {
      for (final scale in [1, 4]) {
        final base = paintFaceState(junoDesign.toSpec(), neutral, scale);
        final seen = <String>{};
        for (final e in faceEyeParts) {
          final spec = _face(junoDesign, {'eyes': e.id}).toSpec();
          expect(spec.head.eyePart, e.id);
          final px = paintFaceState(spec, neutral, scale);
          // (Really different from Juno's own, and from each other.)
          expect(_differ(px, base), greaterThan(30 * scale * scale));
          expect(seen.add(base64Encode(px.buffer.asUint8List())), isTrue);
          for (final m in Mood.values) {
            final mood = paintFaceState(
              spec,
              FaceState.mood(m).quantised,
              scale,
            );
            expect(mood.length, px.length, reason: '${e.id} ${m.name}');
          }
          for (final f in FacetFace.values) {
            paintFaceState(spec, faceStateOf(f).quantised, scale);
          }
        }
      }
    });

    test('moods still show on every style: shut, wide and angry differ', () {
      for (final e in faceEyeParts) {
        final spec = _face(junoDesign, {'eyes': e.id}).toSpec();
        final rest = paintFaceState(spec, neutral, 1);
        for (final m in [
          Mood.joy,
          Mood.anger,
          Mood.surprise,
          Mood.sleepiness,
        ]) {
          final px = paintFaceState(spec, FaceState.mood(m).quantised, 1);
          expect(_differ(px, rest), greaterThan(20), reason: '${e.id} $m');
        }
      }
    });

    test('under-eye details and highlights draw on any eyes', () {
      for (final eyes in [
        'tall',
        'sharp',
        'round',
        ...faceEyeParts.map((e) => e.id),
      ]) {
        final plain = _face(junoDesign, {'eyes': eyes});
        final base = paintFaceState(plain.toSpec(), neutral, 1);
        for (final u in underEyeStyles.skip(1)) {
          final d = _face(plain, {'under': u.id});
          expect(d.validate(), isEmpty);
          expect(
            _differ(paintFaceState(d.toSpec(), neutral, 1), base),
            greaterThan(3),
            reason: '$eyes ${u.id}',
          );
        }
        // (A style's own lights may be one of the five: the five still
        // differ from each other.)
        final lights = <String>{};
        for (final h in highlightStyles) {
          final d = _face(plain, {'highlight': h.id});
          expect(d.validate(), isEmpty);
          lights.add(
            base64Encode(
              paintFaceState(d.toSpec(), neutral, 1).buffer.asUint8List(),
            ),
          );
        }
        expect(lights.length, highlightStyles.length, reason: eyes);
      }
    });

    test('a face style survives JSON; unknown ones are caught', () {
      final d = _face(junoDesign, {
        'eyes': 'catEye',
        'under': 'hatch',
        'highlight': 'star',
      });
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson())));
      expect(back.face.eyes, 'catEye');
      expect(back.face.under, 'hatch');
      expect(back.face.highlight, 'star');
      expect(back.toJson(), d.toJson());
      // (And back from the spec it makes.)
      final again = CharacterDesign.of(d.toSpec(), body: d.body);
      expect(again.face.eyes, 'catEye');
      expect(again.face.under, 'hatch');
      expect(again.face.highlight, 'star');
      expect(_face(junoDesign, {'under': 'nope'}).validate(), isNotEmpty);
      expect(_face(junoDesign, {'highlight': 'nope'}).validate(), isNotEmpty);
      expect(irisColors.length, greaterThanOrEqualTo(8));
    });
  });
}
