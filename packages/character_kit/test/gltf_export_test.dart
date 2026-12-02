// The glTF export: what goes into a .glb comes back out through
// engine3d's own glTF loader with the same skeleton, skin, pieces and
// animations.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

/// A made-up clip: the head nods, the hips rise and fall.
FacetClip _nod(String name, {int keys = 5}) {
  final times = Float32List.fromList([for (var k = 0; k < keys; k++) k * 0.1]);
  final rot = {
    for (final j in facetJoints)
      j: Float32List.fromList([
        for (var k = 0; k < keys; k++) ...[0, 0, 0, 1],
      ]),
  };
  for (var k = 0; k < keys; k++) {
    final a = math.sin(k * 0.8) * 0.4;
    rot['head']!.setAll(k * 4, [math.sin(a / 2), 0, 0, math.cos(a / 2)]);
  }
  return FacetClip(
    name: name,
    times: times,
    rotations: rot,
    hips: Float32List.fromList([
      for (var k = 0; k < keys; k++) ...[0, 0.865 + 0.02 * k, 0],
    ]),
    extras: {'loop': true, 'beats': 4},
  );
}

Node? _find(Node n, String name) {
  if (n.name == name) return n;
  for (final c in n.children) {
    final f = _find(c, name);
    if (f != null) return f;
  }
  return null;
}

/// The nodes from [n] down to the one called [name].
List<Node>? _path(Node n, String name) {
  if (n.name == name) return [n];
  for (final c in n.children) {
    final p = _path(c, name);
    if (p != null) return [n, ...p];
  }
  return null;
}

String _parentOf(Node root, String name) {
  final p = _path(root, name)!;
  return p[p.length - 2].name;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final spec in facetBaseSet) {
    for (final look in FacetLook.values) {
      test('${spec.name} ${look.name}: reads back as it was written', () async {
        final model = FacetModel.build(spec, look);
        final info = exportFacetGlbInfo(
          model,
          clips: [_nod('nod'), _nod('nod2', keys: 8)],
        );
        final bytes = info.bytes;
        final bd = ByteData.sublistView(bytes);
        expect(bd.getUint32(0, Endian.little), 0x46546C67);
        expect(bd.getUint32(8, Endian.little), bytes.length);
        expect(bytes.length % 4, 0);

        final json = info.json;
        expect((json['asset'] as Map)['version'], '2.0');
        final model3 = await loadGltfModel(bytes, name: 'x');
        final root = _find(model3.node, spec.name)!;

        // The skeleton: 17 joints with Puppet Stage's names and parents.
        for (final j in facetJoints) {
          expect(_find(root, j), isNotNull, reason: j);
        }
        expect(_parentOf(root, 'hips'), spec.name);
        expect(_parentOf(root, 'head'), 'neck');
        expect(_parentOf(root, 'handR'), 'lowerArmR');
        expect(_parentOf(root, 'footL'), 'lowerLegL');
        final at = model.bindJoints;
        for (final j in facetJoints) {
          final p = Vector3.zero();
          for (final q in _path(root, j)!.skip(1)) {
            p.add(q.position);
          }
          expect(p.distanceTo(at[j]!), lessThan(1e-5), reason: j);
        }

        // The pieces: skinned, 17 joints each, same triangles, one white
        // weight per vertex.
        final skinned = <Node>[];
        void walk(Node n) {
          if (n.skin != null) skinned.add(n);
          n.children.forEach(walk);
        }

        walk(model3.node);
        expect(skinned.length, model.parts.length);
        var tris = 0;
        for (final n in skinned) {
          final s = n.skin!;
          expect(s.joints.length, 17);
          expect([for (final j in s.joints) j.name], facetJoints);
          for (var k = 0; k < s.inverseBind.length; k++) {
            final p = at[facetJoints[k]]!;
            expect(s.inverseBind[k].getTranslation().x, closeTo(-p.x, 1e-6));
            expect(s.inverseBind[k].getTranslation().y, closeTo(-p.y, 1e-6));
          }
          final m = n.mesh!;
          tris += m.triangleCount;
          for (var v = 0; v < m.vertexCount; v++) {
            var sum = 0.0;
            for (var k = 0; k < 4; k++) {
              sum += s.weights[v * 4 + k];
              expect(s.jointIndices[v * 4 + k], lessThan(17));
            }
            expect(sum, closeTo(1, 1e-5));
          }
        }
        expect(tris, model.triangleCount);

        // The face has a material of its own, with the neutral face.
        final face = skinned.firstWhere((n) => n.material!.name == 'face');
        expect(face.material!.texture, isNotNull);
        expect(face.material!.texture!.width, model.faceSize);
        expect(face.material!.lit, isFalse);
        final bodyMat = skinned
            .firstWhere((n) => n.material!.name == 'body')
            .material!;
        expect(bodyMat.texture!.width, model.pageSize);
        final hairMat = skinned
            .firstWhere((n) => n.material!.name == 'hair')
            .material!;
        expect(hairMat.doubleSided, isTrue);

        // The animations: both there, every joint animated.
        expect(model3.animations.keys, ['nod', 'nod2']);
        final nod = model3.animations['nod']!;
        expect(nod.channels.length, 18);
        expect(nod.duration, closeTo(0.4, 1e-6));
        final hipsPos = nod.channels.firstWhere(
          (c) => c.target.name == 'hips' && c.path == AnimPath.translation,
        );
        expect(hipsPos.times.length, 5);
        // A joint that stands still has two keys, not a copy per frame.
        final still = nod.channels.firstWhere(
          (c) => c.target.name == 'footL' && c.path == AnimPath.rotation,
        );
        expect(still.times.length, 2);
        nod.apply(0.2);
        expect(_find(root, 'head')!.rotation.x, isNot(0));

        // Extras travel with the file.
        final ex = json['extras']! as Map;
        expect(ex['character'], spec.name);
        expect((ex['clips'] as Map)['nod'], {'loop': true, 'beats': 4});
        expect((ex['joints'] as List).length, 17);
        final anim0 = (json['animations'] as List).first as Map;
        expect(anim0['extras'], {'loop': true, 'beats': 4});
        // And the JSON is plain JSON.
        expect(() => jsonDecode(jsonEncode(json)), returnsNormally);
      });
    }
  }

  test('standing: Y up, metres, on the floor, facing +Z', () {
    for (final spec in facetBaseSet) {
      final model = FacetModel.build(spec);
      var minY = double.infinity, maxY = -double.infinity, noseZ = 0.0;
      for (final p in model.parts.values) {
        final pos = p.mesh.positions;
        for (var i = 0; i < pos.length; i += 3) {
          minY = math.min(minY, pos[i + 1]);
          maxY = math.max(maxY, pos[i + 1]);
        }
      }
      for (final p in [model.parts['head']!]) {
        final pos = p.mesh.positions;
        for (var i = 0; i < pos.length; i += 3) {
          noseZ = math.max(noseZ, pos[i + 2]);
        }
      }
      expect(minY, closeTo(0, 0.01), reason: spec.name);
      expect(maxY, inInclusiveRange(1.0, 2.2), reason: spec.name);
      expect(noseZ, greaterThan(0.05), reason: '${spec.name} faces +Z');
    }
  });

  test('face pictures: every face and every mood, as PNGs', () {
    for (final look in FacetLook.values) {
      final model = FacetModel.build(juno, look);
      final pngs = facePngs(model);
      expect(pngs.length, FacetFace.values.length + Mood.values.length);
      expect(pngs['face_neutral.png'], isNotNull);
      expect(pngs['mood_joy.png'], isNotNull);
      for (final e in pngs.entries) {
        expect(e.value.sublist(1, 4), [0x50, 0x4E, 0x47], reason: e.key);
      }
      // A mood is not the neutral face.
      expect(pngs['mood_joy.png'], isNot(pngs['face_neutral.png']));
    }
  });
}
