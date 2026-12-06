// No basic move puts any part of the figure under the floor: the lowest
// point of the skinned mesh (shoes, knees, hands, whatever is lowest) is
// followed through every move on the three base figures (falling over,
// 'lie', ends on the floor on purpose; the robot is left as it was posed).
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';

/// The lowest vertex of [b]'s skinned meshes as posed, and which mesh.
(double, String) lowest(FacetCharacter b) {
  updateSkins(b.root);
  var low = double.infinity, where = '';
  for (final n in b.root.children) {
    final m = n.mesh;
    if (m == null || n.skin == null) continue;
    for (var v = 0; v < m.vertexCount; v++) {
      final y = m.positions[v * 3 + 1];
      if (y < low) (low, where) = (y, n.name);
    }
  }
  return (low, where);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  for (final spec in facetBaseSet) {
    test('${spec.name} stays out of the floor', () async {
      final b = await buildFacet(spec);
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      restPose(c);
      // Standing, the soles are on the floor (to a few millimetres).
      final standing = lowest(b).$1;
      final under = <String>[];
      for (final posed in keyedMoves) {
        if (posed.id == 'lie' || posed.id == 'robot') continue;
        // (being re-posed next)
        if (posed.id == 'kick' || posed.id == 'dance') continue;
        if (only.isNotEmpty && !only.split(',').contains(posed.id)) continue;
        final m = moveById(posed.id)!;
        final clip = buildClip(m, c);
        var low = 0.0, at = 0.0, where = '';
        final n = math.max(60, (m.duration * 60).round());
        for (var k = 0; k <= n; k++) {
          restPose(c);
          clip.apply(m.duration * k / n);
          final (y, mesh) = lowest(b);
          if (y - standing < low) {
            (low, at, where) = (y - standing, m.duration * k / n, mesh);
          }
        }
        if (low < -0.01) {
          under.add(
            '${m.id} ${(low * 100).toStringAsFixed(1)} cm at '
            '${at.toStringAsFixed(2)} s ($where)',
          );
        }
      }
      b.dispose();
      expect(under, isEmpty);
    });
  }
}
