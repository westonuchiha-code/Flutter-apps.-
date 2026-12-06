// The spacing rule: in no move does an arm go into the body it belongs
// to (hips, belly, chest, head, legs), on the two grown-up bodies or the
// kid, beyond a small tolerance. Moves whose hands are placed where they
// touch on purpose (a clap, folded arms, a mic at the mouth) and moves
// left as posed are not measured; a hand that belongs at the head or on
// the legs is allowed there (handAtHead, handOnLegs in moves.dart).
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/spacing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  test('arms keep clear of the body in every move', () async {
    final report = <String>[];
    for (final spec in facetBaseSet) {
      final b = await buildFacet(spec);
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      for (final m in moves) {
        if (m.rig != 'human' || !armsSpaced(m.id)) continue;
        if (only.isNotEmpty && !only.split(',').contains(m.id)) continue;
        final clip = buildClip(m, c);
        final n = (m.duration * 30).ceil();
        var worst = 0.0, where = '', at = 0.0;
        for (var i = 0; i < n; i++) {
          final t = m.duration * i / n;
          restPose(c);
          clip.apply(t);
          final (depth, part) = armOverlap(
            b.root,
            head: !handAtHead.contains(m.id),
            legs: !handOnLegs.contains(m.id),
          );
          if (depth > worst) (worst, where, at) = (depth, part, t);
        }
        if (worst > 0.02) {
          report.add(
            '${spec.name} ${m.id}: ${(worst * 100).toStringAsFixed(1)} cm '
            '($where at ${at.toStringAsFixed(2)} s)',
          );
        }
      }
      b.dispose();
    }
    // ignore: avoid_print
    print(report.isEmpty ? 'every arm is clear' : report.join('\n'));
    expect(report, isEmpty, reason: report.join('\n'));
  });
}
