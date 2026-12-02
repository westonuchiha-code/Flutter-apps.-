// A jacket worn open over a top does not let the top show through: the
// layered looks are scanned from all round, standing and through moves
// and hip hop steps, with the layer check (tool/layer_clip.dart).
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart';
import 'package:puppet_stage/src/moves.dart';

import '../tool/layer_clip.dart';

const _moves = [
  'walk', 'shimmy', 'cheer', 'kick', 'crouch', 'sit', //
  'runningMan', 'cabbagePatch',
];

Future<ClipReport> _scan(CharacterDesign d) async {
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
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  total.add(scanLayers(c));
  for (final m in _moves) {
    for (var k = 0; k < 6; k++) {
      restPose(pc);
      clips[m]!.apply(clips[m]!.duration * k / 6);
      total.add(scanLayers(c));
    }
  }
  c.dispose();
  return total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the check sees a top sorted over its jacket', () async {
    final c = await buildFacet(
      wardrobeOutfit('crew_track')!.on(junoDesign).toSpec(),
    );
    c.restPose();
    int through() => scanLayers(c).sort['torso over shell'] ?? 0;
    final right = through();
    // Drawn after the shell instead of before it, the top shows through.
    c.root.children.firstWhere((n) => n.name == 'skin:under').depthBias = 0.08;
    expect(through(), greaterThan(right + 200));
    c.dispose();
  });

  test('no shell, nothing to report', () async {
    final r = await _scan(wardrobeOutfit('crew_track_zipped')!.on(junoDesign));
    expect(r.pokes, 0);
    expect(r.shellSorts, 0);
    expect(r.pixels, greaterThan(100000));
  });

  test('an open jacket hides the top under it, in every move', () async {
    for (final base in facetBaseDesigns) {
      final open = await _scan(wardrobeOutfit('crew_track')!.on(base));
      final zipped = await _scan(wardrobeOutfit('crew_track_zipped')!.on(base));
      // The top never comes out through the shell ...
      expect(open.poke['torso'] ?? 0, 0, reason: '${base.name}: $open');
      // ... and is not sorted on top of it (a few pixels at edges).
      expect(
        (open.sort['torso over shell'] ?? 0) / open.pixels,
        lessThan(0.0005),
        reason: '${base.name}: $open',
      );
      // The shell and the sleeves sort no worse against each other than
      // a zipped jacket's body and sleeves do.
      int n(ClipReport r, String a, String b) =>
          (r.sort['$a over $b'] ?? 0) + (r.sort['$b over $a'] ?? 0);
      expect(
        n(open, 'shell', 'arm'),
        lessThan(n(zipped, 'torso', 'arm') * 1.5),
        reason: '${base.name}: $open',
      );
      expect(open.shellSorts / open.pixels, lessThan(0.006));
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
