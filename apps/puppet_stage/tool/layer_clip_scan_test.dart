// Scans the wardrobe's layered looks for clipping (tool/layer_clip.dart)
// in the sheet poses and through moves, and prints what it finds: per
// look and body, the worst frames and what shows through what.
//
//   flutter test tool/layer_clip_scan_test.dart
//       (--dart-define=LOOKS=crew_track,crew_track_zipped; a look with
//       another top under it: crew_track^jersey_basketball_tank)
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, restPose;

import 'layer_clip.dart';

const scanMoves = [
  'walk', 'shimmy', 'cheer', 'kick', 'crouch', 'sit', //
  'runningMan', 'cabbagePatch', 'wop',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const looks = String.fromEnvironment(
    'LOOKS',
    defaultValue: 'crew_track,crew_track_zipped',
  );
  test('scan', () async {
    for (final id in looks.split(',')) {
      for (final base in facetBaseDesigns) {
        final at = id.indexOf('^');
        var d = wardrobeOutfit(at < 0 ? id : id.substring(0, at))!.on(base);
        if (at >= 0) d = d.copyWith(top: id.substring(at + 1));
        final c = await buildFacet(d.toSpec());
        final pc = Character(
          'human',
          c.root,
          c.joints,
          c.rest,
          c.hipsY,
          liftRef: FacetCharacter.liftRef,
        );
        final clips = clipsFor(pc);
        final total = ClipReport();
        final worst = <(int, String)>[];
        void frame(String what) {
          final r = scanLayers(
            c,
            each: (deg, v) {
              final bad = v.pokes + v.shellSorts;
              if (bad > 0) worst.add((bad, '$what @${deg.round()}°: $v'));
            },
          );
          total.add(r);
        }

        c.restPose();
        c.joints['upperArmL']!.rotation = euler(0, 0, 24);
        c.joints['upperArmR']!.rotation = euler(0, 0, -24);
        frame('a-pose');
        for (final m in scanMoves) {
          final clip = clips[m]!;
          for (var k = 0; k < 8; k++) {
            restPose(pc);
            clip.apply(clip.duration * k / 8);
            frame('$m ${k / 8}');
          }
        }
        worst.sort((a, b) => b.$1.compareTo(a.$1));
        // ignore: avoid_print
        print(
          '== $id on ${base.name}: pokes ${total.pokes}, shell sorts '
          '${total.shellSorts} of ${total.pixels} px\n   $total\n'
          '${worst.take(6).map((e) => '   ${e.$1}: ${e.$2}').join('\n')}',
        );
        c.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
