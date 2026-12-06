// Planted feet in the basic moves, as posed and as played (see
// lib/src/moves_human.dart):
//   flutter test tool/base_feet_test.dart
// Walk and run are on the spot: the standing foot should go straight back
// under the body at a steady speed. Printed per foot on the floor: how far
// it wanders sideways, and how uneven its speed is (0 = steady). For the
// standing moves: how far each foot travels at all.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';

import 'self_collision.dart';

const only = String.fromEnvironment('ONLY', defaultValue: 'walk,run,idle');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('planted feet', () async {
    final b = await buildFacet(juno);
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    for (final id in only.split(',')) {
      for (final (what, m) in [
        ('posed', keyedMoves.firstWhere((m) => m.id == id)),
        ('played', moveById(id)!),
      ]) {
        final clip = buildClip(m, c);
        const n = 240;
        final at = <String, List<List<double>>>{'footL': [], 'footR': []};
        for (var k = 0; k < n; k++) {
          restPose(c);
          clip.apply(m.duration * k / n);
          final w = jointWorlds(b.root);
          for (final f in at.keys) {
            final p = w[f]!.getTranslation();
            at[f]!.add([p.x, p.y, p.z]);
          }
        }
        final dt = m.duration / n;
        final out = StringBuffer('$id $what:');
        for (final f in at.keys) {
          final p = at[f]!;
          final low = p.map((e) => e[1]).reduce(math.min);
          final high = p.map((e) => e[1]).reduce(math.max);
          if (high - low < 0.02) {
            // Never leaves the floor: how far does it travel?
            var far = 0.0;
            for (final e in p) {
              far = math.max(
                far,
                math.sqrt(
                  math.pow(e[0] - p[0][0], 2) + math.pow(e[2] - p[0][2], 2),
                ),
              );
            }
            out.write(' $f travels ${(far * 100).toStringAsFixed(2)} cm;');
            continue;
          }
          final xs = <double>[], speeds = <double>[];
          for (var k = 0; k < n; k++) {
            final q = p[(k + 1) % n];
            if (p[k][1] > low + 0.012 || q[1] > low + 0.012) continue;
            xs.add(p[k][0]);
            speeds.add((q[2] - p[k][2]) / dt);
          }
          final mean = speeds.reduce((a, b) => a + b) / speeds.length;
          final dev = math.sqrt(
            speeds.map((s) => (s - mean) * (s - mean)).reduce((a, b) => a + b) /
                speeds.length,
          );
          out.write(
            ' $f on the floor ${(xs.length * 100 / n).round()}% of the time,'
            ' sideways ${((xs.reduce(math.max) - xs.reduce(math.min)) * 100).toStringAsFixed(2)} cm,'
            ' speed ${mean.toStringAsFixed(2)} m/s'
            ' uneven ${(dev / mean.abs()).toStringAsFixed(2)};',
          );
        }
        // ignore: avoid_print
        print(out);
      }
    }
    b.dispose();
  });
}
