// No hip hop step puts a foot through the other foot, a hand through the
// stomach and the like (on Juno, whose proportions the steps were fitted
// to): every step is scanned frame by frame with the self-collision check.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart';
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import '../tool/self_collision.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('nearest points of two segments', () {
    final (p, q) = closestOnSegments(
      Vector3(0, 0, 0),
      Vector3(2, 0, 0),
      Vector3(1, 1, -1),
      Vector3(1, 1, 1),
    );
    expect((p - Vector3(1, 0, 0)).length, lessThan(1e-9));
    expect((q - Vector3(1, 1, 0)).length, lessThan(1e-9));
  });

  test('the check finds a hand in the stomach and crossed feet', () async {
    final b = await buildFacet(juno);
    final shape = BodyShape.facet(juno)..calibrate(jointWorlds(b.root));
    expect(shape.check(jointWorlds(b.root)), isEmpty);
    // The fore arm bent across into the belly.
    b.joints['upperArmR']!.rotation = euler(-10, 0, 0);
    b.joints['lowerArmR']!.rotation = euler(-90, 0, 70);
    var hits = shape.check(jointWorlds(b.root), over: 0.01);
    expect(
      hits.any((h) => h.a.endsWith('R') && h.b.startsWith('torso')),
      isTrue,
    );
    b.restPose();
    // One leg swung across the other.
    b.joints['upperLegL']!.rotation = euler(0, 0, -16);
    hits = shape.check(jointWorlds(b.root), over: 0.01);
    expect(
      hits.any((h) => h.pair.contains('foot') || h.pair.contains('shin')),
      isTrue,
    );
    b.dispose();
  });

  test('no hip hop step goes through itself', () async {
    final b = await buildFacet(juno);
    final shape = BodyShape.facet(juno)..calibrate(jointWorlds(b.root));
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    final clips = clipsFor(c);
    final report = <String>[];
    var worstAll = 0.0;
    for (final m in danceMoves) {
      final worst = <String, double>{};
      final n = (m.duration * 60).round();
      for (var i = 0; i < n; i++) {
        restPose(c);
        clips[m.id]!.apply(m.duration * i / n);
        for (final h in shape.check(jointWorlds(b.root))) {
          worst[h.pair] = math.max(worst[h.pair] ?? 0, h.depth);
        }
      }
      final bad = worst.entries.where((e) => e.value > 0.005).toList()
        ..sort((p, q) => q.value.compareTo(p.value));
      if (bad.isNotEmpty) {
        report.add(
          '${m.id}: ${bad.map((e) => '${e.key} ${(e.value * 100).toStringAsFixed(1)} cm').join(', ')}',
        );
        worstAll = math.max(worstAll, bad.first.value);
      }
    }
    // ignore: avoid_print
    print(report.isEmpty ? 'no clipping over 0.5 cm' : report.join('\n'));
    // Tiny clipping is of the era; nothing that shows.
    expect(worstAll, lessThan(0.012), reason: report.join('\n'));
    b.dispose();
  });
}
