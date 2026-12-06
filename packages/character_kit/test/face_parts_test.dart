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

  group('face part library: noses and brows', () {
    final neutral = const FaceState().quantised;

    test('every nose and brow style draws its own, on every eye family', () {
      for (final d in facetBaseDesigns) {
        final base = paintFaceState(d.toSpec(), neutral, 1);
        for (final (key, styles) in [
          ('noseStyle', noseStyles),
          ('browStyle', browStyles),
        ]) {
          final seen = <String>{base64Encode(base.buffer.asUint8List())};
          for (final f in styles) {
            final v = _face(d, {key: f.id});
            expect(v.validate(), isEmpty);
            final px = paintFaceState(v.toSpec(), neutral, 1);
            expect(
              seen.add(base64Encode(px.buffer.asUint8List())),
              isTrue,
              reason: '${d.name} ${f.id}',
            );
          }
        }
      }
    });

    test('brows of every style still move with a mood', () {
      for (final b in browStyles) {
        final spec = _face(junoDesign, {'browStyle': b.id}).toSpec();
        final pictures = {
          for (final m in [null, Mood.anger, Mood.sadness, Mood.surprise])
            base64Encode(
              paintFaceState(
                // (Only the brows: the rest of the face as at rest.)
                spec,
                m == null
                    ? neutral
                    : FaceState(
                        browL: FaceState.mood(m).browL,
                        browR: FaceState.mood(m).browR,
                      ).quantised,
                1,
              ).buffer.asUint8List(),
            ),
        };
        expect(pictures.length, 4, reason: b.id);
      }
    });

    test('nose and brow styles survive JSON; unknown ones are caught', () {
      expect(junoDesign.face.toJson().containsKey('noseStyle'), isFalse);
      expect(junoDesign.face.toJson().containsKey('browStyle'), isFalse);
      final d = _face(keiDesign, {'noseStyle': 'bridge', 'browStyle': 'thick'});
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson())));
      expect(back.face.noseStyle, 'bridge');
      expect(back.face.browStyle, 'thick');
      final again = CharacterDesign.of(d.toSpec(), body: d.body);
      expect(again.face.noseStyle, 'bridge');
      expect(again.face.browStyle, 'thick');
      expect(_face(junoDesign, {'noseStyle': 'x'}).validate(), isNotEmpty);
      expect(_face(junoDesign, {'browStyle': 'x'}).validate(), isNotEmpty);
    });

    test('random characters pick face styles too, and are valid', () {
      final under = <String>{}, lights = <String?>{};
      final noses = <String?>{}, brows = <String?>{};
      for (var seed = 1; seed <= 80; seed++) {
        final d = CharacterDesign.random(seed);
        expect(d.validate(), isEmpty, reason: 'seed $seed');
        expect(CharacterDesign.random(seed).toJson(), d.toJson());
        under.add(d.face.under);
        lights.add(d.face.highlight);
        noses.add(d.face.noseStyle);
        brows.add(d.face.browStyle);
      }
      expect(under.length, greaterThan(3));
      expect(lights.length, greaterThan(3));
      expect(noses.length, greaterThan(4));
      expect(brows.length, greaterThan(4));
    });
  });

  group('face part library: mouths and lips', () {
    String key(Uint32List px) => base64Encode(px.buffer.asUint8List());

    test('every mouth and lip style shows in every mood, on every family', () {
      final states = [
        const FaceState().quantised,
        for (final m in Mood.values) FaceState.mood(m).quantised,
        for (final f in FacetFace.values) faceStateOf(f).quantised,
      ];
      for (final d in facetBaseDesigns) {
        final spec = d.toSpec();
        final plain = [
          for (final st in states) key(paintFaceState(spec, st, 1)),
        ];
        for (final (k, styles) in [
          ('mouthStyle', mouthStyles),
          ('lips', lipStyles),
        ]) {
          for (final f in styles) {
            final v = _face(d, {k: f.id});
            expect(v.validate(), isEmpty);
            final vs = v.toSpec();
            var changed = 0;
            for (final (i, st) in states.indexed) {
              if (key(paintFaceState(vs, st, 1)) != plain[i]) changed++;
            }
            // (Lips change nearly every face; a small or a cat's mouth
            // and a fang all but a few; a flat mouth is the one at rest.)
            expect(
              changed,
              f.id == 'flat'
                  ? greaterThan(0)
                  : greaterThan(states.length * 0.4),
              reason: '${d.name} ${f.id}',
            );
          }
        }
      }
    });

    test('an emotion still shapes a styled mouth', () {
      for (final f in [...mouthStyles, ...lipStyles]) {
        final spec = _face(junoDesign, {
          mouthStyles.contains(f) ? 'mouthStyle' : 'lips': f.id,
        }).toSpec();
        final pictures = {
          for (final m in [
            null,
            Mood.joy,
            Mood.sadness,
            Mood.surprise,
            Mood.anger,
            Mood.pout,
          ])
            key(
              paintFaceState(
                spec,
                (m == null ? const FaceState() : FaceState.mood(m)).quantised,
                1,
              ),
            ),
        };
        expect(pictures.length, 6, reason: f.id);
      }
    });

    test(
      'lips take a colour; styles survive JSON; unknown ones are caught',
      () {
        final neutral = const FaceState().quantised;
        final d = _face(junoDesign, {
          'mouthStyle': 'cat',
          'lips': 'gloss',
          'lipColor': 0xFFC02840,
        });
        expect(junoDesign.face.toJson().keys, isNot(contains('lips')));
        final back = CharacterDesign.fromJson(
          jsonDecode(jsonEncode(d.toJson())),
        );
        expect(back.toJson(), d.toJson());
        final again = CharacterDesign.of(d.toSpec(), body: d.body);
        expect(again.face.mouthStyle, 'cat');
        expect(again.face.lips, 'gloss');
        expect(again.face.lipColor, 0xFFC02840);
        expect(
          key(paintFaceState(d.toSpec(), neutral, 1)),
          isNot(
            key(
              paintFaceState(
                _face(d, {'lipColor': 0xFF7E3A6C}).toSpec(),
                neutral,
                1,
              ),
            ),
          ),
        );
        expect(_face(junoDesign, {'mouthStyle': 'x'}).validate(), isNotEmpty);
        expect(_face(junoDesign, {'lips': 'x'}).validate(), isNotEmpty);
        expect(lipColors.length, greaterThanOrEqualTo(5));
      },
    );
  });

  group('face part library: extras, blush, brow colour', () {
    String key(Uint32List px) => base64Encode(px.buffer.asUint8List());
    final neutral = const FaceState().quantised;

    test('every extra and blush style draws, alone and together', () {
      for (final d in facetBaseDesigns) {
        final seen = {key(paintFaceState(d.toSpec(), neutral, 1))};
        for (final m in faceMarks) {
          final v = _face(d, {
            'marks': [m.id],
          });
          expect(v.validate(), isEmpty);
          expect(
            seen.add(key(paintFaceState(v.toSpec(), neutral, 1))),
            isTrue,
            reason: '${d.name} ${m.id}',
          );
        }
        for (final b in blushStyles) {
          final v = _face(d, {'blushStyle': b.id});
          expect(v.validate(), isEmpty);
          expect(
            seen.add(key(paintFaceState(v.toSpec(), neutral, 1))),
            isTrue,
            reason: '${d.name} ${b.id}',
          );
        }
        final all = _face(d, {
          'marks': [for (final m in faceMarks.take(maxFaceMarks)) m.id],
        });
        expect(all.validate(), isEmpty);
        for (final m in Mood.values) {
          paintFaceState(all.toSpec(), FaceState.mood(m).quantised, 1);
        }
      }
    });

    test('a face that never blushes at rest still blushes in a mood', () {
      final off = _face(junoDesign, {'blushStyle': 'none'}).toSpec();
      final shy = FaceState.mood(Mood.embarrassment).quantised;
      expect(
        key(paintFaceState(off, shy, 1)),
        key(paintFaceState(junoDesign.toSpec(), shy, 1)),
      );
      expect(
        key(paintFaceState(off, neutral, 1)),
        isNot(key(paintFaceState(junoDesign.toSpec(), neutral, 1))),
      );
    });

    test('brows and paint take a colour; all of it survives JSON', () {
      final d = _face(keiDesign, {
        'blushStyle': 'hatch',
        'browColor': 0xFFE86AA0,
        'marks': ['stripes', 'moleEye', 'wings'],
        'markColor': 0xFF3A6AD8,
      });
      expect(d.validate(), isEmpty);
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson())));
      expect(back.toJson(), d.toJson());
      final again = CharacterDesign.of(d.toSpec(), body: d.body);
      expect(again.face.marks, ['stripes', 'moleEye', 'wings']);
      expect(again.face.browColor, 0xFFE86AA0);
      expect(again.face.markColor, 0xFF3A6AD8);
      expect(again.face.blushStyle, 'hatch');
      final px = key(paintFaceState(d.toSpec(), neutral, 1));
      for (final change in [
        {'browColor': 0xFF2A2430},
        {'markColor': 0xFFE8C030},
      ]) {
        expect(
          key(paintFaceState(_face(d, change).toSpec(), neutral, 1)),
          isNot(px),
        );
      }
      expect(keiDesign.face.toJson().keys, isNot(contains('marks')));
      expect(
        _face(junoDesign, {
          'marks': ['x'],
        }).validate(),
        isNotEmpty,
      );
      expect(
        _face(junoDesign, {
          'marks': ['star', 'star'],
        }).validate(),
        isNotEmpty,
      );
      expect(
        _face(junoDesign, {
          'marks': [for (final m in faceMarks.take(maxFaceMarks + 1)) m.id],
        }).validate(),
        isNotEmpty,
      );
      expect(_face(junoDesign, {'blushStyle': 'x'}).validate(), isNotEmpty);
    });
  });

  group('lash styles', () {
    final eyes = FacetParts.inSlot(PartSlot.eyes).map((e) => e.id).toList();

    test('old designs load and paint as they did', () {
      final old = junoDesign.face.toJson();
      expect(old.containsKey('lashStyle'), isFalse);
      final f = FaceDesign.fromJson(old);
      expect(f.lashStyle, isNull);
      expect(f.lashColor, isNull);
      final h = junoDesign.toSpec().head;
      expect(h.ownLashes, h.lashes);
      // An unknown style is dropped. A colour alone tints the eyes' own
      // lashes (and nothing where the eyes have none).
      expect(FaceDesign.fromJson({...old, 'lashStyle': 'x'}).lashStyle, isNull);
      // A dropped style loads as the kept one nearest to it.
      for (final (was, now) in [
        ('wispy', 'natural'),
        ('bottom60s', 'natural'),
        ('doll', 'natural'),
        ('long', 'natural'),
        ('clumpy', 'spiky'),
      ]) {
        expect(FaceDesign.fromJson({...old, 'lashStyle': was}).lashStyle, now);
      }
      for (final e in eyes) {
        final plain = paintFaceState(
          _face(junoDesign, {'eyes': e}).toSpec(),
          FaceState.neutral,
          1,
        );
        final tinted = paintFaceState(
          _face(junoDesign, {'eyes': e, 'lashColor': 0xFF2A6AF0}).toSpec(),
          FaceState.neutral,
          1,
        );
        final own = _differ(
          plain,
          paintFaceState(
            _face(junoDesign, {'eyes': e, 'lashes': false}).toSpec(),
            FaceState.neutral,
            1,
          ),
        );
        if (own == 0) {
          expect(_differ(plain, tinted), 0, reason: e);
        } else {
          expect(_differ(plain, tinted), greaterThan(0), reason: e);
        }
        // 'None' is the same as switching the eye's own lashes off.
        expect(
          _differ(
            paintFaceState(
              _face(junoDesign, {'eyes': e, 'lashes': false}).toSpec(),
              FaceState.neutral,
              1,
            ),
            paintFaceState(
              _face(junoDesign, {'eyes': e, 'lashStyle': 'none'}).toSpec(),
              FaceState.neutral,
              1,
            ),
          ),
          0,
          reason: e,
        );
      }
    });

    test(
      'round-trip, and every style shows on every eye through every face',
      () {
        expect(lashStyles.map((l) => l.id).toSet().length, lashStyles.length);
        final looks = [
          for (final f in FacetFace.values) faceStateOf(f),
          for (final m in Mood.values) FaceState.mood(m),
        ];
        for (final e in eyes) {
          final none = _face(junoDesign, {'eyes': e, 'lashStyle': 'none'});
          final bare = paintFaceState(none.toSpec(), FaceState.neutral, 1);
          final wink = paintFaceState(
            none.toSpec(),
            faceStateOf(FacetFace.winkLeft),
            1,
          );
          for (final l in lashStyles.skip(1)) {
            final d = _face(junoDesign, {
              'eyes': e,
              'lashStyle': l.id,
              'lashColor': 0xFFFF4FA0,
            });
            final back = CharacterDesign.fromJson(
              jsonDecode(jsonEncode(d.toJson())),
            );
            expect(back.face.lashStyle, l.id);
            expect(back.face.lashColor, 0xFFFF4FA0);
            final s = d.toSpec();
            expect(s.head.ownLashes, isFalse);
            final rest = paintFaceState(s, FaceState.neutral, 1);
            expect(_differ(bare, rest), greaterThan(3), reason: '$e ${l.id}');
            // (In its own colour, not the line's.)
            final lined = paintFaceState(
              _face(junoDesign, {'eyes': e, 'lashStyle': l.id}).toSpec(),
              FaceState.neutral,
              1,
            );
            expect(_differ(lined, rest), greaterThan(3), reason: '$e ${l.id}');
            // A wink: the shut eye keeps its lashes too.
            expect(
              _differ(
                wink,
                paintFaceState(s, faceStateOf(FacetFace.winkLeft), 1),
              ),
              greaterThan(3),
              reason: '$e ${l.id} wink',
            );
            for (final look in looks) {
              paintFaceState(s, look, 1);
            }
          }
        }
      },
    );
  });
}
