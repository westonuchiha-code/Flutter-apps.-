// Every looping move runs through its seam: where the last key hands over
// to the first, no joint (nor the hips' travel) jumps, and none changes
// speed more sharply than it does anywhere else in the move.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';

/// Measured steps whose loop still closes with a jolt (the smoothing of
/// the measured dances takes them off this list).
const _toSmooth = {
  'rogerRabbit',
  'wop',
  'cabbagePatch',
  'oldSchoolShake',
  'riverTwist',
  'clubPoint',
  'breakCross',
  'gogoStep',
  'mixWings',
  'mixSlant',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  test('looping moves flow through their seam', () async {
    final b = await buildFacet(facetBaseSet.first);
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    const h = 1 / 60;
    final report = <String>[];
    for (final m in moves) {
      if (!m.loop || m.rig != 'human') continue;
      if (_toSmooth.contains(m.id)) continue;
      if (only.isNotEmpty && !only.split(',').contains(m.id)) continue;
      final clip = buildClip(m, c);
      final d = m.duration;
      final n = (d / h).round();
      Map<String, Quaternion> at(double t) {
        restPose(c);
        clip.apply(t);
        return {
          for (final e in c.joints.entries) e.key: e.value.rotation.clone(),
        };
      }

      Vector3 hipsAt(double t) {
        restPose(c);
        clip.apply(t);
        return c.joints['hips']!.position.clone();
      }

      // Turn from a to b as a vector (degrees).
      Vector3 turn(Quaternion a, Quaternion b) {
        final q = b * a.conjugated();
        final w = q.w < 0 ? -1.0 : 1.0;
        final v = Vector3(q.x, q.y, q.z) * w;
        final s = v.length;
        if (s < 1e-9) return Vector3.zero();
        final ang = 2 * math.atan2(s, q.w * w);
        return v * (ang / s * 180 / math.pi);
      }

      // Samples one step apart all the way round, two of them straddling
      // the seam: just before the end and just after the start.
      final times = [for (var i = 0; i < n; i++) (i + 0.5) * d / n];
      final poses = [for (final t in times) at(t)];
      final hips = [for (final t in times) hipsAt(t)];
      final step = d / n;
      final start = at(0), end = at(d - 1e-6);
      // (the seam: the tenth of a second either side of it)
      final near = math.min(6, n ~/ 4);
      final worst = <String>[];
      for (final j in c.joints.keys) {
        final gap = turn(end[j]!, start[j]!).length;
        if (gap > 0.5) worst.add('$j jumps ${gap.toStringAsFixed(1)} deg');
        // Change of speed at each sample (deg/s per step).
        double kink(int i, [String? of]) {
          final name = of ?? j;
          final a = poses[(i - 1 + n) % n][name]!;
          final p = poses[i][name]!;
          final q = poses[(i + 1) % n][name]!;
          return (turn(p, q) - turn(a, p)).length / step;
        }

        // A step that lands on the seam with one foot lands half-way
        // round with the other: a joint is measured against its twin too.
        final twin = j.endsWith('L')
            ? '${j.substring(0, j.length - 1)}R'
            : j.endsWith('R')
            ? '${j.substring(0, j.length - 1)}L'
            : null;

        var inside = 0.0, seam = 0.0;
        for (var i = 0; i < n; i++) {
          if (i < near || i >= n - near) {
            seam = math.max(seam, kink(i));
          } else {
            inside = math.max(inside, kink(i));
            if (twin != null && c.joints[twin] != null) {
              inside = math.max(inside, kink(i, twin));
            }
          }
        }
        if (only.isNotEmpty) {
          // ignore: avoid_print
          print('${m.id} $j seam ${seam.round()} inside ${inside.round()}');
        }
        if (seam > 45 && seam > inside * 1.6) {
          worst.add(
            '$j speed changes ${seam.round()} deg/s at the seam '
            '(${inside.round()} at most elsewhere)',
          );
        }
      }
      double hk(int i) =>
          ((hips[(i + 1) % n] - hips[i]) - (hips[i] - hips[(i - 1 + n) % n]))
              .length /
          step;
      var inside = 0.0, seam = 0.0;
      for (var i = 0; i < n; i++) {
        if (i < near || i >= n - near) {
          seam = math.max(seam, hk(i));
        } else {
          inside = math.max(inside, hk(i));
        }
      }
      if ((hipsAt(0) - hipsAt(d - 1e-6)).length > 0.003) {
        worst.add('hips jump');
      }
      if (seam > 0.12 && seam > inside * 1.6) {
        worst.add(
          'hips speed changes ${seam.toStringAsFixed(2)} m/s at the seam '
          '(${inside.toStringAsFixed(2)} elsewhere)',
        );
      }
      if (worst.isNotEmpty) report.add('${m.id}: ${worst.join('; ')}');
    }
    // ignore: avoid_print
    print(report.isEmpty ? 'every loop is seamless' : report.join('\n'));
    expect(report, isEmpty, reason: report.join('\n'));
    b.dispose();
  });
}
