// No measured dance flips: on Juno and the kid (Bo), played at 60 frames
// a second, no arm or leg turns round its own length in a moment, no
// elbow or knee swaps the way it points, no knee bends backwards, no
// upper arm swings round behind the back, and no joint jumps
// (tool/motion_scan.dart has the limits). The dances that are played as
// measured or only smoothed (danceCleanup) are left to their own tests.
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import '../tool/motion_scan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('no measured dance flips, twists or jumps', () async {
    final report = <String>[];
    var checked = 0;
    for (final spec in [juno, bo]) {
      final b = await buildFacet(spec);
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      for (final m in danceMoves) {
        if (!(danceCleanup(m.id)?.flips ?? false)) continue;
        checked++;
        final faults = scanClip(m, buildClip(m, c), c);
        if (faults.isNotEmpty) {
          report.add(
            '${spec.name} ${danceLabel(m.id)} (${m.id}): '
            '${faults.join('; ')}',
          );
        }
      }
      b.dispose();
    }
    // ignore: avoid_print
    print(report.isEmpty ? 'no flips' : report.join('\n'));
    expect(checked, greaterThan(100));
    expect(report, isEmpty, reason: report.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
