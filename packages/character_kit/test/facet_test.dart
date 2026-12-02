import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the base set is three different people', () {
    expect(facetBaseSet.length, 3);
    expect({for (final s in facetBaseSet) s.name}.length, 3);
    expect({for (final s in facetBaseSet) s.hair}.length, 3);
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
        final seen = <String>{};
        for (final f in FacetFace.values) {
          expect(seen.add(model.faces[f]!.join(',')), isTrue, reason: f.name);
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
        // Faces swap; the timeline blinks and talks.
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
