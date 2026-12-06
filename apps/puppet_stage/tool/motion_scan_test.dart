// Prints the mechanical faults of every dance (tool/motion_scan.dart).
//   flutter test tool/motion_scan_test.dart [--dart-define=ALL=true]
//     [--dart-define=ONLY=creep,Dance 30]
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import 'motion_scan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  const all = bool.fromEnvironment('ALL');
  const figure = String.fromEnvironment('FIGURE', defaultValue: 'Juno');
  test('scan', () async {
    final b = await buildFacet(
      facetBaseSet.firstWhere((s) => s.name == figure),
    );
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    final clips = clipsFor(c);
    for (final m in danceMoves) {
      final label = danceLabel(m.id);
      if (only.isNotEmpty &&
          !only.split(',').any((o) => o == m.id || o == label)) {
        continue;
      }
      final f = scanClip(m, clips[m.id]!, c, all: all);
      // ignore: avoid_print
      print('$label ${m.id}: ${f.isEmpty ? 'clean' : f.join('; ')}');
    }
    b.dispose();
  }, timeout: const Timeout(Duration(minutes: 20)));
}
