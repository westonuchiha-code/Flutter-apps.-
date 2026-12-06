import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/character_kit.dart' show CharacterSpec;
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

const _junoGolden = <String, int>{
  'body': 3899832402,
  'neutral': 2676977683,
  'smile': 847790113,
  'blink': 2402817780,
  'talk': 174839675,
  'mesh body': 4237158423,
  'mesh head': 2998521648,
  'mesh hair': 2457567246,
  // (2026-12-03: the dark shade under her jacket's hem, a piece of its own;
  // her body is as it was.)
  'mesh shade': 741314997,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the base set is three different people', () {
    expect(facetBaseSet.length, 3);
    expect({for (final s in facetBaseSet) s.name}.length, 3);
    expect({for (final s in facetBaseSet) s.hair}.length, 3);
  });

  test('faces: the base four first, then emotions and mouth shapes', () {
    // Timelines and saved scenes number the faces: new ones go at the end.
    expect(FacetFace.values.take(4), [
      FacetFace.neutral,
      FacetFace.smile,
      FacetFace.blink,
      FacetFace.talk,
    ]);
    expect(FacetFace.values.length, greaterThanOrEqualTo(25));
    expect(FacetFace.expressions.toSet().length, FacetFace.expressions.length);
    // Every face is an emotion, a mouth shape or the blink.
    expect({
      ...FacetFace.expressions,
      ...FacetFace.visemes,
      FacetFace.blink,
    }, FacetFace.values.toSet());
    expect(FacetFace.visemes.first, FacetFace.mouthClosed);
    expect(FacetFace.visemes.last, FacetFace.mouthA);
    expect(FacetFace.named('crying'), FacetFace.crying);
    expect(FacetFace.named('nope'), isNull);
  });

  test('Juno is approved: her model and base pictures stay as they are', () {
    int hash(Iterable<num> v) {
      var h = 0x811C9DC5;
      for (final x in v) {
        h =
            ((h ^ (x is int ? x : (x * 100000).round())) * 0x01000193) &
            0xFFFFFFFF;
      }
      return h;
    }

    final m = FacetModel.build(juno);
    final got = {
      'body': hash(m.bodyPage),
      for (final f in FacetFace.values.take(4)) f.name: hash(m.faces[f]!),
      for (final e in m.parts.entries)
        'mesh ${e.key}': hash([...e.value.mesh.positions, ...e.value.mesh.uvs]),
    };
    expect(got, _junoGolden);
  });

  group('emotions', () {
    test('about fifty moods, each its own face, and the named faces', () {
      expect(Mood.values.length, greaterThanOrEqualTo(50));
      expect(
        {for (final m in Mood.values) m.face.key}.length,
        Mood.values.length,
      );
      expect(Mood.named('rage'), Mood.rage);
      expect(Mood.named('nope'), isNull);
      // The old named faces are presets of the same system.
      expect(faceStateOf(FacetFace.neutral), FaceState.neutral);
      expect(
        {for (final f in FacetFace.values) faceStateOf(f).key}.length,
        FacetFace.values.length,
      );
      expect(faceStateOf(FacetFace.winkLeft).eyeL.open, 0);
      expect(faceStateOf(FacetFace.winkLeft).eyeR.open, 1);
    });

    test('blends run evenly from one face to the other', () {
      const a = FaceState.neutral;
      final b = Mood.rage.face;
      expect(a.lerp(b, 0), a);
      expect(a.lerp(b, 1), b);
      expect(a.lerp(b, -3), a);
      expect(a.lerp(b, 9), b);
      // Half way is half of every number; the mouth drawing swaps there.
      final half = a.lerp(b, 0.5);
      expect(half.browL.tilt, closeTo(b.browL.tilt / 2, 1e-9));
      expect(half.anger, closeTo(b.anger / 2, 1e-9));
      expect(a.lerp(b, 0.49).mouth, a.mouth);
      expect(half.mouth, b.mouth);
      // No jumps: small steps stay close, and the way there is monotonic.
      var last = a;
      var travelled = 0.0;
      for (var i = 1; i <= 40; i++) {
        final f = a.lerp(b, i / 40);
        final step = last.distanceTo(f);
        expect(step, lessThan(a.distanceTo(b) / 40 + 2.01));
        expect(
          a.distanceTo(f),
          greaterThanOrEqualTo(a.distanceTo(last) - 1e-9),
        );
        travelled += step;
        last = f;
      }
      expect(travelled, closeTo(a.distanceTo(b), 1e-6));
      // Strength and the wheel are blends too.
      expect(FaceState.mood(Mood.joy, 0), a);
      expect(FaceState.mood(Mood.joy), Mood.joy.face);
      expect(FaceState.onWheel(3), Mood.values[3].face);
      expect(
        FaceState.onWheel(3.5),
        Mood.values[3].face.lerp(Mood.values[4].face, 0.5),
      );
      expect(FaceState.onWheel(-1), Mood.values.first.face);
      expect(FaceState.onWheel(999), Mood.values.last.face);
    });

    test('nearby faces share a picture; the key says which', () {
      final a = FaceState.mood(Mood.anger, 0.5);
      final near = a.copyWith(gazeX: a.gazeX + 0.01, anger: a.anger + 0.02);
      final far = a.copyWith(gazeX: a.gazeX + 0.5);
      expect(near.key, a.key);
      expect(near, a);
      expect(far.key, isNot(a.key));
      expect(a.quantised.key, a.key);
      expect(a.quantised.quantised.key, a.key);
      // Lip sync keeps the emotion and takes only the mouth.
      final say = Mood.anger.face.withMouthOf(faceStateOf(FacetFace.mouthA));
      expect(say.mouth, MouthShape.wide);
      expect(say.browL.tilt, Mood.anger.face.browL.tilt);
      expect(say.anger, Mood.anger.face.anger);
    });

    for (final spec in facetBaseSet) {
      test('${spec.name}: every mood and mouth paints its own picture', () {
        final model = FacetModel.build(spec);
        final seen = <String, String>{};
        final states = {
          for (final m in Mood.values) m.name: m.face,
          for (final v in FacetFace.visemes)
            'anger+${v.name}': Mood.anger.face.withMouthOf(faceStateOf(v)),
          for (final m in MouthShape.values)
            'mouth ${m.name}': FaceState(mouth: m, mouthOpen: 0.6, teeth: 1),
        };
        for (final e in states.entries) {
          final px = model.paintState(e.value);
          expect(px.length, 64 * 64);
          for (final c in px) {
            expect(c >> 24, 0xFF, reason: e.key);
          }
          final was = seen.putIfAbsent(px.join(','), () => e.key);
          expect(was, e.key, reason: '${e.key} looks like $was');
        }
        // The same state always paints the same pixels, and a state in
        // the same rounding step paints them too.
        final a = FaceState.mood(Mood.grief, 0.6);
        expect(model.paintState(a), model.paintState(a));
        expect(
          model.paintState(a.copyWith(gazeY: a.gazeY + 0.01)),
          model.paintState(a),
        );
        // A named face is the same picture either way.
        expect(
          model.paintState(faceStateOf(FacetFace.angry)),
          model.faces[FacetFace.angry],
        );
        // A blend changes the picture step by step, never all at once.
        int diff(Uint32List x, Uint32List y) {
          var n = 0;
          for (var i = 0; i < x.length; i++) {
            if (x[i] != y[i]) n++;
          }
          return n;
        }

        final from = model.paintState(FaceState.neutral);
        final to = model.paintState(Mood.sadness.face);
        var last = from;
        for (var i = 1; i <= 8; i++) {
          final px = model.paintState(FaceState.mood(Mood.sadness, i / 8));
          expect(diff(last, px), lessThan(diff(from, to)), reason: 'step $i');
          last = px;
        }
        expect(last, to);
      });
    }

    test('a face painted elsewhere is taken as it is', () async {
      final c = await buildFacet(juno);
      final head = c.root.children.firstWhere((n) => n.name == 'skin:head');
      final state = Mood.rage.face;
      // (As a background isolate would: the model paints, not the
      // character.)
      final pixels = c.model.paintState(state);
      expect(c.hasFace(state), isFalse);
      await c.adoptFace(state, pixels);
      expect(c.hasFace(state), isTrue);
      expect(c.showFace(state), isTrue);
      final adopted = head.material!.texture;
      // The same picture as one painted here.
      final d = await buildFacet(juno);
      await d.setFaceState(state);
      final own = d.root.children
          .firstWhere((n) => n.name == 'skin:head')
          .material!
          .texture!;
      final a = (await adopted!.toByteData())!.buffer.asUint8List();
      final b = (await own.toByteData())!.buffer.asUint8List();
      expect(a, b);
      c.dispose();
      d.dispose();
    });

    test('faces are painted once and then kept', () async {
      final c = await buildFacet(juno);
      final head = c.root.children.firstWhere((n) => n.name == 'skin:head');
      Object? shown() => head.material!.texture;
      expect(c.bakedFaces, 0);
      await c.setFaceState(Mood.joy.face);
      final joy = shown();
      expect(c.bakedFaces, 1);
      expect(c.faceState, Mood.joy.face);
      // Again, and a state in the same rounding step: nothing new painted.
      await c.setFaceState(Mood.joy.face);
      await c.setFaceState(Mood.joy.face.copyWith(gazeX: 0.01));
      expect(c.bakedFaces, 1);
      expect(shown(), same(joy));
      // Ready faces show at once.
      await c.prepareMoods(moods: [Mood.rage], steps: 4);
      expect(c.bakedFaces, 5);
      expect(c.setMood(Mood.rage, 0.5), isTrue);
      final half = shown();
      expect(c.setMood(Mood.rage), isTrue);
      expect(shown(), isNot(same(half)));
      expect(c.bakedFaces, 5);
      // A face not painted yet: the nearest ready one shows meanwhile
      // (rage at 3/4 is nearer than rage in full), then its own.
      final want = FaceState.mood(Mood.rage, 0.8);
      expect(c.hasFace(want), isFalse);
      expect(c.showFace(want), isFalse);
      expect(shown(), isNot(same(joy)));
      await c.prepareFaces([want]);
      await Future<void>.delayed(Duration.zero);
      expect(c.hasFace(want), isTrue);
      expect(c.bakedFaces, 6);
      expect(c.showFace(want), isTrue);
      // The named faces still work, and say what they are made of.
      c.setFace(FacetFace.smile);
      expect(c.face, FacetFace.smile);
      expect(c.faceState, faceStateOf(FacetFace.smile));
      c.dispose();
    });
  });

  group('creator', () {
    int hash(Iterable<num> v) {
      var h = 0x811C9DC5;
      for (final x in v) {
        h =
            ((h ^ (x is int ? x : (x * 100000).round())) * 0x01000193) &
            0xFFFFFFFF;
      }
      return h;
    }

    Map<String, int> fingerprint(FacetSpec s) {
      final m = FacetModel.build(s);
      return {
        'body': hash(m.bodyPage),
        'face': hash(m.faces[FacetFace.neutral]!),
        for (final e in m.parts.entries)
          e.key: hash([
            ...e.value.mesh.positions,
            ...e.value.mesh.uvs,
            ...e.value.weights,
          ]),
      };
    }

    test('the base set, as designs, is the base set exactly', () {
      for (final (i, d) in facetBaseDesigns.indexed) {
        expect(d.validate(), isEmpty, reason: d.name);
        expect(fingerprint(d.toSpec()), fingerprint(facetBaseSet[i]));
        expect(d.toSpec().name, facetBaseSet[i].name);
      }
    });

    test('designs go to JSON and back unchanged', () {
      for (final d in [...facetBaseDesigns, CharacterDesign.random(7)]) {
        final j = jsonDecode(jsonEncode(d.toJson()));
        expect(j['kind'], 'character');
        expect(j['version'], 2);
        expect(j['model'], 'facet');
        final back = CharacterDesign.fromJson(j);
        expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
        expect(fingerprint(back.toSpec()), fingerprint(d.toSpec()));
      }
    });

    test('reading is forgiving, and says what it will not read', () {
      // Missing things take defaults; unknown ones are ignored; a later
      // version is read for what is known.
      final d = CharacterDesign.fromJson({
        'kind': 'character',
        'version': 3,
        'model': 'facet',
        'name': 'Sparse',
        'someday': {'tail': 'fluffy'},
        'accessories': {'head': 'crown', 'nowhere': 'x'},
        'colors': {'skin': 0xFFF6CDA8, 'glow': 'no'},
      });
      expect(d.name, 'Sparse');
      expect(d.body, 'slim');
      expect(d.proportions.isIdentity, isTrue);
      expect(d.accessories, {PartSlot.head: 'crown'});
      expect(d.colors, {'skin': 0xFFF6CDA8});
      expect(
        () => CharacterDesign.fromJson({'kind': 'sound'}),
        throwsFormatException,
      );
      // The lofted characters' files (version 1) are not these.
      expect(
        () => CharacterDesign.fromJson(const CharacterSpec().toJson()),
        throwsFormatException,
      );
    });

    test('validation names what is wrong', () {
      bool says(CharacterDesign d, String what) =>
          d.validate().any((m) => m.contains(what));
      expect(says(junoDesign.copyWith(body: 'giant'), 'No body type'), isTrue);
      expect(
        says(junoDesign.copyWith(hair: 'noSuchHair'), 'No hair part'),
        isTrue,
      );
      // Kei's tee was measured on his body, not hers.
      expect(
        says(junoDesign.copyWith(top: 'layeredTee'), 'does not fit'),
        isTrue,
      );
      expect(
        says(
          junoDesign.copyWith(proportions: const Proportions(legs: 1.6)),
          'Proportion legs',
        ),
        isTrue,
      );
      expect(
        says(
          junoDesign.copyWith(colors: {'skin': 0xFFF6CDA8}),
          'No colour for hair',
        ),
        isTrue,
      );
      expect(
        says(
          junoDesign.copyWith(accessories: {PartSlot.head: 'crown'}),
          'No head part',
        ),
        isTrue,
      );
      expect(
        says(
          junoDesign.copyWith(accessories: {PartSlot.hair: 'bob'}),
          'not an accessory',
        ),
        isTrue,
      );
      expect(
        () => junoDesign.copyWith(hair: 'noSuchHair').toSpec(),
        throwsStateError,
      );
    });

    test('parts are registered by slot, and say what they fit and use', () {
      expect(FacetParts.inSlot(PartSlot.body).map((p) => p.id), [
        'slim',
        'lean',
        'kid',
      ]);
      // (The base set's three, then the hair library's.)
      expect(FacetParts.inSlot(PartSlot.hair).take(3).map((p) => p.id), [
        'bob',
        'spikes',
        'bucketHat',
      ]);
      // (The base set's three eyes, then the face part library's.)
      expect(FacetParts.inSlot(PartSlot.eyes).take(3).map((p) => p.id), [
        'tall',
        'sharp',
        'round',
      ]);
      // Hair and eyes fit every head; the base set's clothes the body they
      // were measured on; the wardrobe's (cut from the body's form) all.
      expect(
        FacetParts.fitting(PartSlot.hair, 'kid').length,
        FacetParts.inSlot(PartSlot.hair).length,
      );
      expect(FacetParts.fitting(PartSlot.top, 'kid').map((p) => p.id), [
        'pufferVest',
        for (final p in wardrobeParts)
          if (p.slot == PartSlot.top) p.id,
      ]);
      for (final slot in PartSlot.values) {
        for (final p in FacetParts.inSlot(slot)) {
          expect(p.slot, slot);
          expect(p.label, isNotEmpty);
          for (final ch in p.channels) {
            expect(ColorChannel.all, contains(ch), reason: p.id);
          }
        }
      }
      // Each part of the base set is within its slot's share of the
      // triangles.
      for (final s in facetBaseSet) {
        final spent = FacetParts.spent(s);
        for (final e in spent.entries) {
          expect(
            e.value,
            lessThanOrEqualTo(FacetBudget.perSlot[e.key]!),
            reason: '${s.name} ${e.key.name}',
          );
        }
        expect(FacetParts.triangleCount(s), FacetModel.build(s).triangleCount);
      }
    });

    test('a new part is one registration: a hair of its own', () {
      var built = 0;
      FacetParts.register(
        HairPart(
          id: 'test-crop',
          label: 'Test crop',
          hairline: 0.86,
          build: (hair, hat, s) {
            built++;
            buildSpikesHair(hair, hat, s);
          },
        ),
      );
      final d = keiDesign.copyWith(hair: 'test-crop');
      expect(d.validate(), isEmpty);
      final spec = d.toSpec();
      expect(spec.hairPart, 'test-crop');
      final m = FacetModel.build(spec);
      expect(built, greaterThan(0));
      expect(m.parts['hair']!.mesh.triangleCount, greaterThan(0));
      // Its hairline is on the face picture: not Kei's own.
      expect(
        hash(m.faces[FacetFace.neutral]!),
        isNot(hash(FacetModel.build(kei).faces[FacetFace.neutral]!)),
      );
    });

    test('sliders reshape the body', () {
      final tall = junoDesign
          .copyWith(proportions: const Proportions(legs: 1.1, head: 0.9))
          .toSpec();
      expect(
        tall.legTopY - tall.ankleY,
        closeTo((juno.legTopY - juno.ankleY) * 1.1, 1e-9),
      );
      expect(tall.head.height, closeTo(juno.head.height * 0.9, 1e-9));
      expect(tall.kneeY, greaterThan(juno.kneeY));
      // (The neck keeps its length: the head rides up with the body.)
      expect(tall.chinY - tall.neckY, closeTo(juno.chinY - juno.neckY, 1e-9));
      final wide = junoDesign
          .copyWith(proportions: const Proportions(shoulders: 1.1, build: 1.1))
          .toSpec();
      expect(wide.shoulderX, closeTo(juno.shoulderX * 1.1, 1e-9));
      expect(wide.leg.first.rx, closeTo(juno.leg.first.rx * 1.1, 1e-9));
      expect(wide.height, juno.height);
    });

    test('random characters are always valid, and the same for a seed', () {
      final seen = <String>{};
      for (var seed = 0; seed < 60; seed++) {
        final d = CharacterDesign.random(seed);
        expect(d.validate(), isEmpty, reason: 'seed $seed');
        expect(
          jsonEncode(CharacterDesign.random(seed).toJson()),
          jsonEncode(d.toJson()),
        );
        seen.add('${d.body} ${d.hair} ${d.face.eyes}');
      }
      // The combinations get around.
      expect(seen.length, greaterThan(15));
      final spec = CharacterDesign.random(3).toSpec();
      final m = FacetModel.build(spec);
      expect(
        m.triangleCount,
        inInclusiveRange(
          FacetBudget.min,
          // (Whatever the creator draws is inside the full budget, as
          // validate() says; which parts seed 3 gets changes with every
          // part added, and long locs under a hoodie come to 904.)
          FacetBudget.full,
        ),
      );
    });
  });

  for (final spec in facetBaseSet) {
    group(spec.name, () {
      final model = FacetModel.build(spec);

      test('is within the PS1 triangle budget', () {
        expect(model.triangleCount, inInclusiveRange(500, 900));
      });

      test('meshes are valid', () {
        for (final entry in model.parts.entries) {
          final m = entry.value.mesh;
          final name = entry.key;
          for (final v in [...m.positions, ...m.normals, ...m.uvs]) {
            expect(v.isFinite, isTrue, reason: name);
          }
          for (final i in m.indices) {
            expect(i, lessThan(m.vertexCount), reason: name);
          }
          for (final v in m.uvs) {
            expect(v, inInclusiveRange(0, 1), reason: name);
          }
          for (var i = 0; i < m.vertexCount; i++) {
            final l = math.sqrt(
              m.normals[i * 3] * m.normals[i * 3] +
                  m.normals[i * 3 + 1] * m.normals[i * 3 + 1] +
                  m.normals[i * 3 + 2] * m.normals[i * 3 + 2],
            );
            expect(l, closeTo(1, 1e-3), reason: name);
          }
          // No triangle is a sliver of nothing.
          Vector3 p(int i) => Vector3(
            m.positions[i * 3],
            m.positions[i * 3 + 1],
            m.positions[i * 3 + 2],
          );
          for (var t = 0; t < m.triangleCount; t++) {
            final a = p(m.indices[t * 3]),
                b = p(m.indices[t * 3 + 1]),
                c = p(m.indices[t * 3 + 2]);
            expect(
              (b - a).cross(c - a).length,
              greaterThan(1e-9),
              reason: '$name triangle $t',
            );
          }
          // Everything is inside the character's own space.
          final bounds = m.bounds;
          expect(bounds[1], greaterThan(-0.01), reason: name);
          expect(bounds[4], lessThan(spec.height * 1.25), reason: name);
        }
      });

      test('the body faces outward', () {
        // Signed volume of the closed tubes (torso, limbs, hands, shoes).
        final m = model.parts['body']!.mesh;
        var volume = 0.0;
        Vector3 p(int i) => Vector3(
          m.positions[i * 3],
          m.positions[i * 3 + 1],
          m.positions[i * 3 + 2],
        );
        for (var t = 0; t < m.triangleCount; t++) {
          volume += p(m.indices[t * 3])
              .dot(p(m.indices[t * 3 + 1]).cross(p(m.indices[t * 3 + 2])));
        }
        expect(volume / 6, greaterThan(0.005));
      });

      test('the profile has a nose, and ears where they show', () {
        final m = model.parts['head']!.mesh;
        final hh = spec.head.height;
        final (half, front, _) = headOutline(spec, spec.head.noseY);
        var tip = -double.infinity, widest = 0.0;
        for (var i = 0; i < m.vertexCount; i++) {
          final x = m.positions[i * 3],
              y = (m.positions[i * 3 + 1] - spec.chinY) / hh,
              z = m.positions[i * 3 + 2];
          if (x.abs() < 0.01 * hh && (y - spec.head.noseY).abs() < 0.03) {
            tip = math.max(tip, z);
          }
          if (y > 0.3 && y < 0.6) widest = math.max(widest, x.abs());
        }
        // The tip stands off the face; the bigger the nose, the further.
        expect(tip - front, greaterThan(0.025 * hh * spec.head.nose));
        expect(tip - front, lessThan(0.09 * hh));
        final skull = headOutline(spec, 0.5).$1;
        if (spec.head.ears) {
          expect(widest, greaterThan(skull + 0.02 * hh));
        } else {
          expect(widest, closeTo(skull, 0.02 * hh));
        }
        expect(half, greaterThan(0));
      });

      test('bare legs have a knee, a calf and an ankle', () {
        if (spec.legs == LegStyle.baggyPants) return;
        // The bare part: from under the hem (two rings at one place) to
        // the ankle, its thinnest ring (the sock comes after).
        var hem = 0;
        for (var i = 1; i < spec.leg.length; i++) {
          if (spec.leg[i].t == spec.leg[i - 1].t) hem = i;
        }
        var bare = spec.leg.sublist(hem);
        final ankle = bare.reduce((a, b) => a.rz <= b.rz ? a : b);
        bare = bare.sublist(0, bare.indexOf(ankle));
        // Below the knee the leg swells behind (the calf) before it
        // narrows to the ankle.
        final calf = bare
            .where((r) => r.t > 1)
            .reduce((a, b) => a.rz > b.rz ? a : b);
        expect(calf.rz, greaterThan(ankle.rz * 1.3));
        expect(calf.z, lessThan(0));
        expect(ankle.t, inInclusiveRange(1.5, 1.7));
        final knees = bare.where((r) => r.t == 1);
        if (knees.isNotEmpty) {
          // A bare knee: narrower than the thigh and the calf, its cap
          // forward.
          final knee = knees.single;
          expect(knee.z, greaterThan(0));
          expect(calf.rz, greaterThan(knee.rz * 1.08));
          expect(bare.first.rz, greaterThan(knee.rz * 1.3));
        }
      });

      test('the facets carry their own light', () {
        for (final entry in model.parts.entries) {
          // (The shade under a hem is dark on purpose, and faces one way.)
          if (entry.key == 'shade') continue;
          final colors = entry.value.mesh.colors!;
          final seen = <int>{};
          for (final c in colors) {
            final v = c & 255;
            expect(c, 0xFF000000 | (v << 16) | (v << 8) | v);
            expect(v / 255, greaterThanOrEqualTo(facetShadeFloor - 0.01));
            seen.add(v);
          }
          // Planes facing different ways are lit differently.
          expect(seen.length, greaterThan(3), reason: entry.key);
        }
        // Up-facing planes are lighter than down-facing ones.
        expect(
          facetShade(Vector3(0, 1, 0)),
          greaterThan(facetShade(Vector3(0, -1, 0)) + 0.1),
        );
      });

      test('skin weights add up to one, on real joints', () {
        for (final part in model.parts.values) {
          for (var i = 0; i < part.mesh.vertexCount; i++) {
            var sum = 0.0;
            for (var k = 0; k < 4; k++) {
              final w = part.weights[i * 4 + k];
              expect(w, inInclusiveRange(0, 1));
              sum += w;
              expect(part.joints[i * 4 + k], lessThan(facetJoints.length));
            }
            expect(sum, closeTo(1, 1e-5));
          }
        }
      });

      test('left and right sides mirror each other', () {
        final b = model.parts['body']!.mesh.bounds;
        expect(b[0], closeTo(-b[3], 1e-4));
      });

      test('building is deterministic', () {
        for (final look in FacetLook.values) {
          final a = FacetModel.build(spec, look);
          final b = FacetModel.build(spec, look);
          expect(a.bodyPage, b.bodyPage);
          for (final f in FacetFace.values) {
            expect(a.faces[f], b.faces[f]);
          }
          for (final name in a.parts.keys) {
            expect(
              a.parts[name]!.mesh.positions,
              b.parts[name]!.mesh.positions,
            );
            expect(a.parts[name]!.mesh.uvs, b.parts[name]!.mesh.uvs);
            expect(a.parts[name]!.weights, b.parts[name]!.weights);
          }
        }
      });

      test('every face is its own picture', () {
        final seen = <String, FacetFace>{};
        for (final f in FacetFace.values) {
          final was = seen.putIfAbsent(model.faces[f]!.join(','), () => f);
          expect(was, f, reason: '${f.name} is the same as ${was.name}');
        }
      });

      test('PS1 and clean share the mesh; only the pages differ', () {
        final clean = FacetModel.build(spec, FacetLook.clean);
        expect(clean.triangleCount, model.triangleCount);
        for (final name in model.parts.keys) {
          expect(
            clean.parts[name]!.mesh.positions,
            model.parts[name]!.mesh.positions,
          );
          expect(clean.parts[name]!.mesh.uvs, model.parts[name]!.mesh.uvs);
        }
        expect(model.pageSize, 128);
        expect(model.faceSize, 64);
        expect(model.bodyPage.length, 128 * 128);
        expect(clean.pageSize, 512);
        expect(clean.bodyPage.length, 512 * 512);
        expect(clean.faces[FacetFace.neutral]!.length, 256 * 256);
        // The PS1 pages are 15-bit colour and fully opaque.
        for (final c in [...model.bodyPage, ...model.faces.values.first]) {
          expect(c >> 24, 0xFF);
          for (final shift in [0, 8, 16]) {
            final v = (c >> shift) & 255;
            expect(v, ((v >> 3) << 3) | (v >> 5));
          }
        }
      });

      test('instantiates with the Puppet Stage skeleton', () async {
        final c = await buildFacet(spec);
        expect(c.joints.keys.toSet(), facetJoints.toSet());
        expect(c.joints['handL']!.parentOf(c), 'lowerArmL');
        expect(
          c.root.children.where((n) => n.skin != null).length,
          model.parts.length,
        );
        // The bind pose leaves the mesh where it was built.
        final before = [
          for (final n in c.root.children)
            if (n.skin != null) n.mesh!.positions.toList(),
        ];
        updateSkins(c.root);
        final after = [
          for (final n in c.root.children)
            if (n.skin != null) n.mesh!.positions.toList(),
        ];
        for (var i = 0; i < before.length; i++) {
          for (var k = 0; k < before[i].length; k++) {
            expect(after[i][k], closeTo(before[i][k], 1e-4));
          }
        }
        // Unlit by default (paint and baked light); or lit by the scene,
        // without the baked light on top.
        final lit = await buildFacet(spec, lit: true);
        for (final (x, own) in [(c, true), (lit, false)]) {
          for (final n in x.root.children.where((n) => n.skin != null)) {
            expect(n.material!.lit, !own);
            expect(n.mesh!.colors != null, own);
          }
        }
        lit.dispose();
        // Faces swap (every one of them); the timeline blinks and talks.
        final head = c.root.children.firstWhere((n) => n.name == 'skin:head');
        final seen = <Object?>{};
        for (final f in FacetFace.values) {
          c.setFace(f);
          expect(c.face, f);
          expect(seen.add(head.material!.texture), isTrue, reason: f.name);
        }
        c.setFace(FacetFace.smile);
        expect(c.face, FacetFace.smile);
        final faces = {
          for (var t = 0.0; t < 8; t += 0.05) c.faceAt(t, talking: true),
        };
        expect(faces, containsAll([FacetFace.blink, FacetFace.talk]));
        c.dispose();
      });
    });
  }

  group('proportions', () {
    test('keep per-slot colours and own necklaces', () {
      final d = junoDesign.copyWith(
        proportions: const Proportions(legs: 1.1, shoulders: 0.9),
        colors: {
          ...junoDesign.colors,
          '${ColorScope.bottom}:${ColorChannel.bottom}': 0xFF20C040,
        },
        necklaces: const [Necklace(pendant: 'peace')],
      );
      final s = d.toSpec();
      expect(s.scopes.keys, contains(ColorScope.bottom));
      expect(s.necklaces, hasLength(1));
      // (A changed body is also kept by the parts it wears.)
      expect(s.inScope(ColorScope.bottom).scopes, s.scopes);
      final plain = d.copyWith(colors: junoDesign.colors);
      expect(
        FacetModel.build(s).bodyPage,
        isNot(equals(FacetModel.build(plain.toSpec()).bodyPage)),
      );
    });
  });

  test('a lash style shows only with the lashes on', () {
    Uint32List face(bool on) {
      final f = FaceDesign.fromJson({
        ...junoDesign.face.toJson(),
        'lashes': on,
        'lashStyle': lashStyles.firstWhere((l) => l.id != 'none').id,
      });
      final m = FacetModel.build(junoDesign.copyWith(face: f).toSpec());
      return m.faces.values.first;
    }

    Uint32List none() {
      final f = FaceDesign.fromJson({
        ...junoDesign.face.toJson(),
        'lashes': true,
        'lashStyle': 'none',
      });
      return FacetModel.build(junoDesign.copyWith(face: f).toSpec())
          .faces
          .values
          .first;
    }

    expect(face(true), isNot(equals(none())));
    expect(face(false), equals(none()));
  });
}

extension on Node {
  /// The name of the joint this one hangs from in [c].
  String? parentOf(FacetCharacter c) {
    for (final j in c.joints.values) {
      if (j.children.contains(this)) return j.name;
    }
    return null;
  }
}
