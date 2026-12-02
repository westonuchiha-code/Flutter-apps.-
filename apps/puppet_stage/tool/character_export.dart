// Bakes Puppet Stage's moves for a facet character (Juno, Kei, Bo) into
// glTF clips (character_kit's exportFacetGlb): each move is played by the
// same pose evaluator the app uses (buildClip + the engine's sampler), 30
// times a second, and every joint's turn (and the hips' position) is
// written as a key. Nothing about how a move looks is changed here.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';
import 'package:puppet_stage/src/moves_more.dart' show jumpTimings;

/// Keys per second in the baked clips.
const exportFps = 30;

/// A move plays under another name in the file when a game knows it so
/// (Puppet Stage's 'jump' is the small hop; 'jumpBig' is the big jump).
const clipNameOf = {'jump': 'hop'};

String clipName(String moveId) => clipNameOf[moveId] ?? moveId;

/// A facet character with Puppet Stage's view of it.
class FacetActor {
  FacetActor(this.facet, this.puppet);
  final FacetCharacter facet;
  final Character puppet;

  static Future<FacetActor> build(FacetSpec spec, FacetLook look) async {
    final b = await buildFacet(spec, look: look);
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    return FacetActor(b, c);
  }

  void dispose() => facet.dispose();
}

/// What baking found out about one clip.
class BakeStats {
  BakeStats(this.name, this.keys, this.maxStepDeg, this.seamDeg, this.seamM);
  final String name;
  final int keys;

  /// The biggest turn of any joint between two neighbouring keys (a
  /// linear in-between of keys further apart than 180 degrees would be
  /// ambiguous).
  final double maxStepDeg;

  /// How far the last key is from the first (a looping clip should be 0).
  final double seamDeg, seamM;
}

/// Bakes [m] for [actor] ([exportFps] keys a second, plus one at the very
/// end). Looping moves end on the pose their last key holds (not on their
/// first), as the app plays them.
(FacetClip, BakeStats) bakeMove(Move m, FacetActor actor) {
  final c = actor.puppet;
  final clip = buildClip(m, c);
  final d = m.duration;
  final times = <double>[];
  for (var k = 0; k / exportFps < d - 1e-6; k++) {
    times.add(k / exportFps);
  }
  times.add(d);
  final n = times.length;
  final rot = {for (final j in facetJoints) j: Float32List(n * 4)};
  final hips = Float32List(n * 3);
  final prev = <String, Quaternion>{};
  var maxStep = 0.0;
  for (var k = 0; k < n; k++) {
    restPose(c);
    // (A looping clip would wrap to its start at its end: stop just short.)
    clip.apply(k == n - 1 ? d - 1e-7 : times[k]);
    for (final j in facetJoints) {
      final q = Quaternion.copy(c.joints[j]!.rotation)..normalize();
      final p = prev[j];
      if (p != null) {
        final dot = p.x * q.x + p.y * q.y + p.z * q.z + p.w * q.w;
        if (dot < 0) {
          q
            ..x = -q.x
            ..y = -q.y
            ..z = -q.z
            ..w = -q.w;
        }
        maxStep = math.max(
          maxStep,
          2 * math.acos(dot.abs().clamp(0.0, 1.0)) * 180 / math.pi,
        );
      }
      prev[j] = q;
      rot[j]!.setAll(k * 4, [q.x, q.y, q.z, q.w]);
    }
    final h = c.joints['hips']!.position;
    hips.setAll(k * 3, [h.x, h.y, h.z]);
  }
  // How far the end is from the start.
  var seamDeg = 0.0;
  for (final j in facetJoints) {
    final r = rot[j]!;
    final dot =
        r[0] * r[(n - 1) * 4] +
        r[1] * r[(n - 1) * 4 + 1] +
        r[2] * r[(n - 1) * 4 + 2] +
        r[3] * r[(n - 1) * 4 + 3];
    seamDeg = math.max(
      seamDeg,
      2 * math.acos(dot.abs().clamp(0.0, 1.0)) * 180 / math.pi,
    );
  }
  final seamM = math.sqrt(
    math.pow(hips[0] - hips[(n - 1) * 3], 2) +
        math.pow(hips[1] - hips[(n - 1) * 3 + 1], 2) +
        math.pow(hips[2] - hips[(n - 1) * 3 + 2], 2),
  );
  final name = clipName(m.id);
  final dance = danceOrder.contains(m.id);
  final jt = jumpTimings[m.id];
  final size = c.hipsY / c.liftRef;
  final extras = <String, Object?>{
    'moveId': m.id,
    'label': m.label,
    'loop': m.loop,
    'duration': _r(d),
    'fps': exportFps,
    'category': dance ? 'dance' : (jt != null ? 'jump' : 'move'),
    if (dance) ...{
      'bpm': danceBpm,
      'beatSeconds': _r(danceBeat),
      'beats': danceBeats[m.id],
      'tempoNote':
          'plays on the beat at ${danceBpm.round()} BPM; for another song set '
          'the action timeScale to songBpm / ${danceBpm.round()}',
    },
    if (jt != null)
      'jump': {
        'takeOff': jt.takeOff,
        'apex': jt.apex,
        'land': jt.land,
        'end': jt.end,
        // Hips rise at the apex, for this character (scaled to its size).
        'height': _r(jt.height * size),
        // The clip stays on the spot: the game moves the character this far
        // (metres, forward = +Z) between takeOff and land.
        'distance': jt.distance,
        'rootMotion': jt.distance == 0 ? 'none' : 'in-place; game moves root',
      },
  };
  return (
    FacetClip(
      name: name,
      times: Float32List.fromList(times),
      rotations: rot,
      hips: hips,
      extras: extras,
    ),
    BakeStats(name, n, maxStep, seamDeg, seamM),
  );
}

double _r(double v) => (v * 10000).round() / 10000;

/// Every human move baked for [actor], in Puppet Stage's order.
({List<FacetClip> clips, List<BakeStats> stats}) bakeAll(FacetActor actor) {
  final clips = <FacetClip>[];
  final stats = <BakeStats>[];
  for (final m in moves) {
    final (clip, s) = bakeMove(m, actor);
    clips.add(clip);
    stats.add(s);
  }
  return (clips: clips, stats: stats);
}
