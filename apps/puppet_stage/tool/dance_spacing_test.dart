// Works out how far each measured dance must turn the shoulders and hips
// so that hands, fore arms, elbows and upper arms keep clear of the
// torso, the head, the thighs and each other, and a lifted leg clear of
// the other leg, on every figure of the base set (Juno, Kei and the kid,
// Bo: the same turns are played on all three). Writes
// lib/src/dance_spacing_data.dart; test/dance_spacing_test.dart checks
// the result.
//
//   flutter test tool/dance_spacing_test.dart [--dart-define=ONLY=creep]
//
// Run it again whenever the measured dances or their clean-up change
// (lib/src/dance_cleanup.dart): the turns are per key.
import 'dart:io';
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/dance_cleanup.dart' show applySpacing;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import 'self_collision.dart';

/// Room kept between parts (metres), on top of not overlapping.
const spacingPad = 0.013;

/// What a figure needs to be posed and checked.
class Figure {
  Figure(this.spec, this.b)
    : c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      ),
      shape = BodyShape.facet(spec, upperArms: true, restByDirection: true) {
    shape.calibrate(jointWorlds(b.root));
  }
  final FacetSpec spec;
  final FacetCharacter b;
  final Character c;
  final BodyShape shape;
}

/// The joint that moves a part out of the way, or null for the torso and
/// head (they stay).
String? moverOf(String part) {
  final side = part.substring(part.length - 1);
  if (side != 'L' && side != 'R') return null;
  final kind = part.substring(0, part.length - 1);
  return switch (kind) {
    'foreArm' || 'hand' || 'elbow' || 'upperArm' => 'upperArm$side',
    'knee' || 'shin' || 'foot' => 'upperLeg$side',
    _ => null, // thighs stay: the hips carry them
  };
}

/// Poses [f] at [t] of [clip] with [extra] turns (parent frame) on top.
Map<String, Matrix4> poseWith(
  Figure f,
  AnimationClip clip,
  double t,
  Map<String, Vector3> extra,
) {
  restPose(f.c);
  clip.apply(t);
  for (final e in extra.entries) {
    final v = e.value;
    final a = v.length;
    if (a < 1e-9) continue;
    final n = f.c.joints[e.key]!;
    n.rotation = Quaternion.axisAngle(v / a, a) * n.rotation;
  }
  return jointWorlds(f.b.root);
}

/// The turns of one key that take every figure out of itself.
Map<String, Vector3> solveKey(
  List<Figure> figs,
  List<AnimationClip> clips,
  List<double> times,
  (bool, bool) planted, [
  Map<String, Vector3> start = const {},
]) {
  final extra = <String, Vector3>{
    for (final e in start.entries) e.key: e.value.clone(),
  };
  for (var round = 0; round < 20; round++) {
    final best = <String, Vector3>{};
    for (final (k, f) in [
      for (final t in times)
        for (final (k, f) in figs.indexed) (k, (f, t)),
    ]) {
      final (fig, t) = f;
      final w = poseWith(fig, clips[k], t, extra);
      final push = <String, Vector3>{};
      for (final h in fig.shape.check(w, pad: spacingPad, over: 0.001)) {
        final movers = <(String, double)>[];
        final ja = moverOf(h.a), jb = moverOf(h.b);
        bool free(String? j) =>
            j != null &&
            (!j.startsWith('upperLeg') ||
                !(j.endsWith('L') ? planted.$1 : planted.$2));
        if (free(ja)) movers.add((ja!, 1));
        if (free(jb) && jb != ja) movers.add((jb!, -1));
        if (movers.isEmpty || h.at == null) continue;
        final share = 1 / movers.length;
        for (final (j, sign) in movers) {
          final pivot = w[j]!.getTranslation();
          final r = h.at! - pivot;
          final n = h.normal * sign;
          final axis = r.cross(n);
          final l = axis.length;
          if (l < 0.02) continue;
          final angle = math.min(0.12, h.depth * share / l * 1.1);
          final parent = j.startsWith('upperArm') ? 'chest' : 'hips';
          final local = w[parent]!
              .getRotation()
              .transposed()
              .transformed(axis / l * angle);
          push[j] = (push[j] ?? Vector3.zero()) + local;
        }
      }
      for (final e in push.entries) {
        final had = best[e.key];
        if (had == null || e.value.length > had.length) best[e.key] = e.value;
      }
    }
    if (best.isEmpty) break;
    for (final e in best.entries) {
      extra[e.key] = (extra[e.key] ?? Vector3.zero()) + e.value;
    }
  }
  return extra;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('ONLY');
  test('work out the spacing', () async {
    final figs = [
      for (final s in [juno, kei, bo]) Figure(s, await buildFacet(s)),
    ];
    final moves = buildDanceMoves(spacing: false);
    final file = File('lib/src/dance_spacing_data.dart');
    // Keep what is not made again.
    final kept = <String, String>{};
    final old = file.readAsStringSync();
    for (final m in RegExp(r"'(\w+)': r'''([^']*)'''").allMatches(old)) {
      kept[m.group(1)!] = m.group(2)!;
    }
    for (final m in moves) {
      if (!(danceCleanup(m.id)?.spacing ?? false)) continue;
      if (only.isNotEmpty && !only.split(',').contains(m.id)) continue;
      kept.remove(m.id);
      final clips = [for (final f in figs) buildClip(m, f.c)];
      final plants = dancePlants[m.id]!;
      final n = m.keys.length - 1;
      // A key and the moments half way to its neighbours: a limb swinging
      // fast can pass through the body between two keys.
      final step = m.duration / n;
      List<double> around(int i) => [
        for (final d in [-0.5, -0.25, 0.0, 0.25, 0.5])
          (m.keys[i].$1 + d * step) % m.duration,
      ];
      final keys = [
        for (var i = 0; i < n; i++)
          solveKey(figs, clips, around(i), plants[i]),
      ];
      // Each push eases in and out over the keys beside it; then every
      // key is solved again from the eased turns (a neighbour's push can
      // point another way when a limb swings fast).
      // A planted foot never moves: its leg takes no push, not even one
      // eased in from a key beside it.
      Map<String, Vector3> unplanted(int i, Map<String, Vector3> t) => t
        ..remove(plants[i].$1 ? 'upperLegL' : '')
        ..remove(plants[i].$2 ? 'upperLegR' : '');
      var eased = [
        for (final (i, t) in _ease(keys).indexed) unplanted(i, t),
      ];
      for (var pass = 0; pass < 2; pass++) {
        eased = [
          for (var i = 0; i < n; i++)
            unplanted(
              i,
              solveKey(figs, clips, around(i), plants[i], eased[i]),
            ),
        ];
      }
      String linesOf(List<Map<String, Vector3>> turns) {
        final lines = <String>[];
        for (var i = 0; i < n; i++) {
          for (final e in turns[i].entries) {
            final v = e.value * (180 / math.pi);
            if (v.length < 0.1) continue;
            String f(double x) => x.toStringAsFixed(1);
            lines.add('$i ${e.key} ${f(v.x)} ${f(v.y)} ${f(v.z)}');
          }
        }
        return lines.join('\n');
      }

      // Last, the turns as they are really played (eased from key to key):
      // wherever a figure still overlaps between keys, the push found
      // there goes to the two keys beside it.
      final poses = [for (final k in m.keys.take(n)) k.$2];
      for (var pass = 0; pass < 6; pass++) {
        final spaced = applySpacing(poses, linesOf(eased));
        final sm = Move(m.id, m.label, m.duration, [
          for (final (i, p) in spaced.indexed) (i * step, p),
          (m.duration, spaced.first),
        ]);
        final played = [for (final f in figs) buildClip(sm, f.c)];
        final adds = [for (var i = 0; i < n; i++) <String, Vector3>{}];
        final frames = (m.duration * 60).round();
        for (var k = 0; k < frames; k++) {
          final t = m.duration * k / frames;
          final hit = figs.indexed.any(
            (e) => e.$2.shape
                .check(poseWith(e.$2, played[e.$1], t, {}), over: 0.006)
                .isNotEmpty,
          );
          if (!hit) continue;
          final i0 = (t / step).floor() % n, i1 = (i0 + 1) % n;
          final frac = t / step - (t / step).floor();
          final both = (
            plants[i0].$1 || plants[i1].$1,
            plants[i0].$2 || plants[i1].$2,
          );
          final more = solveKey(figs, played, [t], both);
          for (final (i, wgt) in [(i0, 1 - frac), (i1, frac)]) {
            for (final e in more.entries) {
              final add = e.value * math.min(1.0, 0.3 + wgt);
              final had = adds[i][e.key];
              if (had == null || add.length > had.length) adds[i][e.key] = add;
            }
          }
        }
        if (adds.every((a) => a.isEmpty)) break;
        for (var i = 0; i < n; i++) {
          for (final e in adds[i].entries) {
            eased[i][e.key] = (eased[i][e.key] ?? Vector3.zero()) + e.value;
          }
          unplanted(i, eased[i]);
        }
      }
      final lines = linesOf(eased).split('\n')..removeWhere((l) => l.isEmpty);
      // ignore: avoid_print
      print('${danceLabel(m.id)} ${m.id}: ${lines.length} turns');
      if (lines.isNotEmpty) kept[m.id] = lines.join('\n');
    }
    final out = StringBuffer()
      ..writeln(
        '// GENERATED by tool/dance_spacing_test.dart: per dance, the turns '
        'at the',
      )
      ..writeln(
        '// shoulders and hips that keep the arms and legs clear of the '
        'body on',
      )
      ..writeln(
        "// every figure (see dance_cleanup.dart's applySpacing). Do not "
        'edit by',
      )
      ..writeln('// hand: run the tool again.')
      ..writeln('const danceSpacing = <String, String>{');
    for (final id in danceOrder) {
      final t = kept[id];
      if (t == null || !(danceCleanup(id)?.spacing ?? false)) continue;
      out
        ..writeln("  '$id': r'''")
        ..writeln(t)
        ..writeln("''',");
    }
    out.writeln('};');
    file.writeAsStringSync(out.toString());
    for (final f in figs) {
      f.b.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 60)));
}

/// Per key, the strongest of its own and its neighbours' pushes, faded by
/// how far away they are.
List<Map<String, Vector3>> _ease(List<Map<String, Vector3>> keys) {
  final n = keys.length;
  return [
    for (var i = 0; i < n; i++)
      <String, Vector3>{
        for (final j in {
          for (var d = -3; d <= 3; d++) ...keys[(i + d + n) % n].keys,
        })
          j: () {
            var v = Vector3.zero();
            for (final (d, k) in [
              (0, 1.0),
              (1, 0.75),
              (-1, 0.75),
              (2, 0.45),
              (-2, 0.45),
              (3, 0.2),
              (-3, 0.2),
            ]) {
              final o = keys[(i + d + n) % n][j];
              if (o != null && o.length * k > v.length) v = o * k;
            }
            return v;
          }(),
      },
  ];
}
