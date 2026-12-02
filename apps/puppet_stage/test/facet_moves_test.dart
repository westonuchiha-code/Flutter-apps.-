// The base set (character_kit's facet library) shares Puppet Stage's
// skeleton: every move, and the crossfades between them, plays on all
// three, in both looks, without the skin flying apart or tearing.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/movie.dart';
import 'package:puppet_stage/src/moves.dart';

Character _puppet(FacetCharacter b) => Character(
  'human',
  b.root,
  b.joints,
  b.rest,
  b.hipsY,
  liftRef: FacetCharacter.liftRef,
);

/// The longest triangle edge of every skinned piece of [b].
double _longestEdge(FacetCharacter b) {
  var best = 0.0;
  for (final n in b.root.children) {
    final m = n.mesh;
    if (n.skin == null || m == null) continue;
    for (var t = 0; t < m.triangleCount; t++) {
      for (var k = 0; k < 3; k++) {
        final a = m.indices[t * 3 + k], d = m.indices[t * 3 + (k + 1) % 3];
        var s = 0.0;
        for (var q = 0; q < 3; q++) {
          s += math.pow(m.positions[a * 3 + q] - m.positions[d * 3 + q], 2);
        }
        best = math.max(best, math.sqrt(s));
      }
    }
  }
  return best;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final spec in facetBaseSet) {
    for (final look in FacetLook.values) {
      test('${spec.name} plays every move, ${look.name}', () async {
        final b = await buildFacet(spec, look: look);
        final c = _puppet(b);
        final clips = clipsFor(c);
        expect(clips.keys.toSet(), {for (final m in moves) m.id});
        final skins = [
          for (final n in b.root.children)
            if (n.skin != null) n,
        ];
        void check(String what) {
          updateSkins(b.root);
          for (final n in skins) {
            for (final v in n.mesh!.positions) {
              expect(v.isFinite, isTrue, reason: what);
            }
            for (final v in n.mesh!.normals) {
              expect(v.isFinite, isTrue, reason: what);
            }
            // Nothing flies off: everything stays within a few metres.
            for (final v in n.mesh!.bounds) {
              expect(v.abs(), lessThan(spec.height * 2 + 1), reason: what);
            }
          }
        }

        for (final m in moves) {
          for (final t in [0.0, 0.33, 0.71]) {
            applyState(c, clips, ActorState(0, 0, 0, m.id, m.duration * t));
            check('${m.id} at $t');
          }
          applyState(
            c,
            clips,
            ActorState(
              0,
              0,
              0,
              m.id,
              0.1,
              previous: 'dance',
              previousTime: 0.4,
              blend: 0.5,
            ),
          );
          check('${m.id} blending');
        }
        applyState(
          c,
          clips,
          ActorState(
            0,
            0,
            0,
            'idle',
            0,
            pose: {
              'lowerArmL': (-120.0, 0.0, 0.0),
              'upperLegR': (-90.0, 0.0, 0.0),
            },
          ),
        );
        check('pose');
        b.dispose();
      });
    }

    test('${spec.name} bends without tearing', () async {
      final b = await buildFacet(spec);
      final c = _puppet(b);
      final clips = clipsFor(c);
      applyState(c, clips, ActorState(0, 0, 0, 'idle', 0));
      updateSkins(b.root);
      final rest = _longestEdge(b);
      for (final m in moves) {
        for (final t in [0.25, 0.5, 0.8]) {
          applyState(c, clips, ActorState(0, 0, 0, m.id, m.duration * t));
          updateSkins(b.root);
          expect(_longestEdge(b), lessThan(rest * 1.6), reason: m.id);
        }
      }
      b.dispose();
    });

    test('${spec.name}: deep bends keep the kneecap and the elbow', () async {
      // The outside of a bend stays with the upper bone, so the joint
      // does not pinch thin when it folds.
      final b = await buildFacet(spec);
      final body = b.root.children.firstWhere((n) => n.name == 'skin:body');
      final fm = b.model.parts['body']!;
      final at = b.model.bindJoints;
      for (final (upper, lower, angle, outsideFront) in [
        ('upperLegL', 'lowerLegL', 110.0, true),
        ('upperArmL', 'lowerArmL', -125.0, false),
      ]) {
        final ju = facetJoints.indexOf(upper), jl = facetJoints.indexOf(lower);
        final joint = at[lower]!;
        double dist(int i) {
          final p = body.mesh!.positions;
          return (Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]) - joint).length;
        }

        // The ring at the joint: shared by both bones, on its outside.
        final ring = <int>[];
        for (var i = 0; i < fm.mesh.vertexCount; i++) {
          if (fm.joints[i * 4] != ju || fm.joints[i * 4 + 1] != jl) continue;
          if (fm.weights[i * 4 + 1] <= 0) continue;
          final z = fm.mesh.positions[i * 3 + 2] - joint.z;
          final y = (fm.mesh.positions[i * 3 + 1] - joint.y).abs();
          if (y < 0.01 && (outsideFront ? z > 0.02 : z < -0.02)) ring.add(i);
        }
        expect(ring, isNotEmpty, reason: lower);
        b.restPose();
        updateSkins(b.root);
        final before = [for (final i in ring) dist(i)];
        b.joints[lower]!.rotation = euler(angle, 0, 0);
        updateSkins(b.root);
        for (final (k, i) in ring.indexed) {
          expect(dist(i), greaterThan(before[k] * 0.8), reason: lower);
        }
      }
      b.dispose();
    });

    test('${spec.name}: the same pose gives the same skin', () async {
      final a = await buildFacet(spec), b = await buildFacet(spec);
      for (final x in [a, b]) {
        final c = _puppet(x);
        applyState(c, clipsFor(c), ActorState(0, 0, 0, 'run', 0.2));
        updateSkins(x.root);
      }
      for (var i = 0; i < a.root.children.length; i++) {
        expect(
          a.root.children[i].mesh?.positions,
          b.root.children[i].mesh?.positions,
        );
      }
      a.dispose();
      b.dispose();
    });
  }
}
