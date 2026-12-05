// Every move baked into a facet character's .glb plays back through
// engine3d's glTF loader like the app's own clip: the same joint positions
// at the same times (30 keys a second), loops that close, no flipping
// quaternions, jump timings and dance beats in the extras.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import '../tool/character_export.dart';

Map<String, Vector3> _worlds(Node root) {
  final out = <String, Vector3>{};
  root.visit(Matrix4.identity(), (n, w) {
    if (n.name.isNotEmpty && n.mesh == null) out[n.name] = w.getTranslation();
  });
  return out;
}

Node? _find(Node n, String name) {
  if (n.name == name) return n;
  for (final c in n.children) {
    final f = _find(c, name);
    if (f != null) return f;
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final spec in [juno, bo]) {
    test('${spec.name}: every move survives the trip through a .glb', () async {
      final actor = await FacetActor.build(spec, FacetLook.ps1);
      final baked = bakeAll(actor);
      final clips = baked.clips;

      // Every human move is there once, 'jump' as 'hop'.
      expect(clips.length, moves.length);
      final names = [for (final c in clips) c.name];
      expect(names.toSet().length, names.length);
      expect(names, containsAll(['hop', 'jumpBig', 'jumpBigForward']));
      expect(names, isNot(contains('jump')));
      expect(
        names,
        containsAll([
          'walk',
          'run',
          'idle',
          'idleLong',
          'fidget',
          'pushUp',
          'angryFists',
          'sadKneel',
          'selectIdle',
          ...danceOrder,
        ]),
      );
      expect(danceOrder.length, 40);

      // Keys: 30 a second, from 0 to the move's length; unit quaternions
      // that never flip sign between neighbours.
      for (final (i, c) in clips.indexed) {
        final m = moves[i];
        expect(c.duration, closeTo(m.duration, 1e-4), reason: c.name);
        expect(c.times.first, 0);
        for (var k = 1; k < c.times.length; k++) {
          expect(c.times[k], greaterThan(c.times[k - 1]), reason: c.name);
          expect(
            c.times[k] - c.times[k - 1],
            lessThanOrEqualTo(1 / exportFps + 1e-5),
            reason: c.name,
          );
        }
        for (final j in facetJoints) {
          final r = c.rotations[j]!;
          expect(r.length, c.times.length * 4);
          for (var k = 0; k < c.times.length; k++) {
            final l = math.sqrt(
              r[k * 4] * r[k * 4] +
                  r[k * 4 + 1] * r[k * 4 + 1] +
                  r[k * 4 + 2] * r[k * 4 + 2] +
                  r[k * 4 + 3] * r[k * 4 + 3],
            );
            expect(l, closeTo(1, 1e-5), reason: '${c.name} $j');
            if (k > 0) {
              final dot =
                  r[k * 4] * r[k * 4 - 4] +
                  r[k * 4 + 1] * r[k * 4 - 3] +
                  r[k * 4 + 2] * r[k * 4 - 2] +
                  r[k * 4 + 3] * r[k * 4 - 1];
              expect(dot, greaterThanOrEqualTo(0), reason: '${c.name} $j $k');
            }
          }
        }
        for (final v in c.hips) {
          expect(v.isFinite, isTrue, reason: c.name);
        }
      }
      for (final s in baked.stats) {
        // No joint turns more than a quarter turn between two keys.
        expect(s.maxStepDeg, lessThan(90), reason: s.name);
      }

      // Extras.
      final byName = {for (final c in clips) c.name: c};
      expect(byName['walk']!.extras['loop'], isTrue);
      expect(byName['hop']!.extras['loop'], isFalse);
      expect(byName['runningMan']!.extras['category'], 'dance');
      expect(byName['runningMan']!.extras['bpm'], 100);
      expect(byName['runningMan']!.extras['beats'], danceBeats['runningMan']);
      final big = byName['jumpBigForward']!.extras['jump'] as Map;
      expect(big['takeOff'], 0.5);
      expect(big['land'], 1.46);
      expect(big['distance'], 1.8);
      expect((byName['jumpBig']!.extras['jump'] as Map)['distance'], 0);

      // The file, read back.
      final model = FacetModel.build(spec);
      final glb = exportFacetGlb(model, clips: clips);
      final back = await loadGltfModel(glb);
      expect(back.animations.length, clips.length);
      expect(back.animations.keys.toList(), names);
      final root = _find(back.node, spec.name)!;

      // Same joint positions as the app's own clip at the same times
      // (poses in the middle of a move, and the ends).
      final original = clipsFor(actor.puppet);
      for (final c in clips) {
        final id = moves[names.indexOf(c.name)].id;
        final mine = original[id]!;
        final theirs = back.animations[c.name]!;
        for (final f in [0.0, 0.31, 0.5, 0.77, 0.999]) {
          final t = (f * c.duration * exportFps).floorToDouble() / exportFps;
          restPose(actor.puppet);
          mine.apply(t);
          final a = _worlds(actor.facet.root);
          for (final n in root.children) {
            if (n.name.isNotEmpty) n.rotation = Quaternion.identity();
          }
          theirs.apply(t);
          final b = _worlds(root);
          if (c.name == 'walk' && f == 0.5) {
            // (it does move: the test would pass for two still figures too)
            final rest = actor.facet.model.bindJoints['handL']!;
            expect(b['handL']!.distanceTo(rest), greaterThan(0.02));
          }
          for (final j in facetJoints) {
            expect(
              b[j]!.distanceTo(a[j]!),
              lessThan(2e-4),
              reason: '${c.name} $j at $t',
            );
          }
        }
      }
      actor.dispose();
    });
  }
}
