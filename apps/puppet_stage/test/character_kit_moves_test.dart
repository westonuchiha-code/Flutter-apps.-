// character_kit's characters share Puppet Stage's skeleton: every move (and
// the crossfades between them) plays on every body plan.
import 'dart:math' as math;

import 'package:character_kit/character_kit.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/movie.dart';
import 'package:puppet_stage/src/moves.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final all = [for (final c in castCategories.values) ...c];
  // One character per body plan, plus every plan in each era once.
  final plans = <BodyPlan, CharacterSpec>{};
  for (final s in all) {
    plans.putIfAbsent(s.plan, () => s);
  }

  test('there is a preset for every body plan', () {
    expect(plans.keys.toSet(), BodyPlan.values.toSet());
  });

  for (final era in Era.values) {
    for (final spec in plans.values) {
      test(
        '${spec.plan.name} (${spec.name}) plays every move, ${era.name}',
        () async {
          final b = await buildCharacter(spec, era);
          final c = Character(
            'human',
            b.root,
            b.joints,
            b.rest,
            b.hipsY,
            liftRef: BuiltCharacter.liftRef,
          );
          final clips = clipsFor(c);
          expect(clips.keys.toSet(), {for (final m in moves) m.id});
          final skins = [
            for (final n in b.root.children)
              if (n.skin != null) n,
          ];
          void check(String what) {
            updateSkins(b.root);
            for (final n in skins) {
              final p = n.mesh!.positions;
              for (var i = 0; i < p.length; i++) {
                expect(p[i].isFinite, isTrue, reason: what);
              }
              final bounds = n.mesh!.bounds;
              // Nothing flies off: everything stays within a few metres.
              for (final v in bounds) {
                expect(
                  v.abs(),
                  lessThan(spec.body.height * 2 + 1),
                  reason: what,
                );
              }
            }
          }

          for (final m in moves) {
            for (final t in [0.0, 0.33, 0.71]) {
              applyState(c, clips, ActorState(0, 0, 0, m.id, m.duration * t));
              check('${m.id} at $t');
            }
            // Crossfade from the previous move.
            applyState(
              c,
              clips,
              ActorState(
                0,
                0,
                0,
                m.id,
                0.1,
                previous: 'dance',
                previousTime: 0.4,
                blend: 0.5,
              ),
            );
            check('${m.id} blending');
          }
          // A stop-motion pose too.
          applyState(
            c,
            clips,
            ActorState(
              0,
              0,
              0,
              'idle',
              0,
              pose: {
                'lowerArmL': (-120.0, 0.0, 0.0),
                'upperLegR': (-90.0, 0.0, 0.0),
              },
            ),
          );
          check('pose');
          b.dispose();
        },
      );
    }
  }

  test(
    'elbows and knees bend without tearing (neighbours stay close)',
    () async {
      final b = await buildCharacter(streetFashion.first, Era.ps2);
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: BuiltCharacter.liftRef,
      );
      final clips = clipsFor(c);
      final body = b.root.children.firstWhere((n) => n.name == 'skin:body');
      final m = body.mesh!;
      // Longest edge at rest vs in a deep crouch with arms bent.
      double longest() {
        var best = 0.0;
        for (var t = 0; t < m.triangleCount; t++) {
          for (var k = 0; k < 3; k++) {
            final a = m.indices[t * 3 + k], d = m.indices[t * 3 + (k + 1) % 3];
            var s = 0.0;
            for (var q = 0; q < 3; q++) {
              s += math.pow(m.positions[a * 3 + q] - m.positions[d * 3 + q], 2);
            }
            best = math.max(best, math.sqrt(s));
          }
        }
        return best;
      }

      applyState(c, clips, ActorState(0, 0, 0, 'idle', 0));
      updateSkins(b.root);
      final rest = longest();
      for (final id in ['crouch', 'rapMic', 'run', 'clapHigh', 'kick']) {
        final mv = moveById(id)!;
        applyState(c, clips, ActorState(0, 0, 0, id, mv.duration * 0.5));
        updateSkins(b.root);
        expect(longest(), lessThan(rest * 1.6), reason: id);
      }
      b.dispose();
    },
  );
}
