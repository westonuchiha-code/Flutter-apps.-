import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

const _junoGolden = <String, int>{
  'body': 1584840633,
  'neutral': 2676977683,
  'smile': 847790113,
  'blink': 2402817780,
  'talk': 174839675,
  'mesh body': 1539170175,
  'mesh head': 2998521648,
  'mesh hair': 2877468906,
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
