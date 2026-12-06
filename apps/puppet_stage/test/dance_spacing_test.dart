// The spacing rule for the measured dances: on every figure of the base
// set (Juno, Kei and the kid, Bo), played at 60 frames a second, a hand,
// fore arm, elbow or upper arm never comes into the torso, the head, a
// thigh or the other arm, and a foot, shin or knee never into the other
// leg (past what the figure already touches standing). The turns that
// keep them apart are worked out by tool/dance_spacing_test.dart.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import '../tool/self_collision.dart';

/// The most two parts may overlap (metres): they are drawn a little
/// inside the surface, so this much only shows as touching.
const allowed = 0.01;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  test('arms and legs keep clear of the body on every figure', () async {
    final report = <String>[];
    var worst = 0.0;
    for (final spec in facetBaseSet) {
      final b = await buildFacet(spec);
      final shape = BodyShape.facet(
        spec,
        upperArms: true,
        restByDirection: true,
      )..calibrate(jointWorlds(b.root));
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      for (final m in danceMoves) {
        if (!(danceCleanup(m.id)?.spacing ?? false)) continue;
        if (only.isNotEmpty && !only.split(',').contains(m.id)) continue;
        final clip = buildClip(m, c);
        final n = (m.duration * 60).round();
        final deep = <String, (double, double)>{};
        for (var i = 0; i < n; i++) {
          final t = m.duration * i / n;
          restPose(c);
          clip.apply(t);
          for (final h in shape.check(jointWorlds(b.root), over: allowed)) {
            if (h.depth > (deep[h.pair]?.$1 ?? 0)) deep[h.pair] = (h.depth, t);
          }
        }
        if (deep.isEmpty) continue;
        final list = deep.entries.toList()
          ..sort((p, q) => q.value.$1.compareTo(p.value.$1));
        worst = math.max(worst, list.first.value.$1);
        report.add(
          '${spec.name} ${danceLabel(m.id)} (${m.id}): '
          '${list.take(3).map((e) => '${e.key} ${(e.value.$1 * 100).toStringAsFixed(1)} cm at ${e.value.$2.toStringAsFixed(2)} s').join(', ')}',
        );
      }
      b.dispose();
    }
    // ignore: avoid_print
    print(report.isEmpty ? 'every dance keeps its room' : report.join('\n'));
    expect(report, isEmpty, reason: report.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 20)));
}
