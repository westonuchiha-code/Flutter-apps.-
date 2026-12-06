// No basic move puts a foot or a knee under the floor (falling over, 'lie',
// ends on the floor on purpose; the robot is left as it was posed).
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('feet and knees stay out of the floor', () async {
    final b = await buildFacet(juno);
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    Map<String, Vector3> at() {
      final out = <String, Vector3>{};
      b.root.visit(Matrix4.identity(), (n, w) {
        if (n.name.isNotEmpty) out[n.name] = w.getTranslation();
      });
      return out;
    }

    restPose(c);
    final ankle = at()['footL']!.y;
    final under = <String>[];
    for (final posed in keyedMoves) {
      if (posed.id == 'lie' || posed.id == 'robot') continue;
      final m = moveById(posed.id)!;
      final clip = buildClip(m, c);
      var low = 0.0;
      for (var k = 0; k <= 60; k++) {
        restPose(c);
        clip.apply(m.duration * k / 60);
        final w = at();
        for (final side in ['L', 'R']) {
          // An ankle can come down to the sole's thickness when the foot
          // is pitched; a knee to its own thickness.
          low = math.min(low, w['foot$side']!.y - ankle * 0.35);
          low = math.min(low, w['lowerLeg$side']!.y - ankle * 0.4);
        }
      }
      if (low < -0.01) {
        under.add('${m.id} ${(low * 100).toStringAsFixed(1)} cm');
      }
    }
    b.dispose();
    expect(under, isEmpty);
  });
}
