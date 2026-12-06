// The newer human moves (long idle, fidget, push-ups, angry fists, sad
// kneel): they exist in the catalogue, play without trouble on Puppet
// Stage's people and on the facet characters, and the loops close.
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart';
import 'package:puppet_stage/src/movie.dart' show toEuler;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';
import 'package:puppet_stage/src/moves_more.dart' show jumpTimings;

const ids = [
  'idleLong',
  'fidget',
  'pushUp',
  'angryFists',
  'sadKneel',
  'jumpBig',
  'jumpBigForward',
  'selectIdle',
  'joyHop',
  'shyTwist',
  'startled',
  'taunt',
  'bigWave',
];
const reactions = ['joyHop', 'shyTwist', 'startled', 'taunt', 'bigWave'];
const loops = ['idleLong', 'fidget', 'angryFists', 'selectIdle'];

/// Every joint's rotation and the hips' position, flattened.
List<double> _state(Character c) => [
  for (final n in c.joints.values) ...[
    n.rotation.x,
    n.rotation.y,
    n.rotation.z,
    n.rotation.w,
  ],
  ...c.joints['hips']!.position.storage,
];

void _finite(Character c, String what) {
  for (final v in _state(c)) {
    expect(v.isFinite, isTrue, reason: what);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the moves are in the catalogue with sensible timing', () {
    for (final id in ids) {
      final m = moveById(id);
      expect(m, isNotNull, reason: id);
      expect(m!.keys.first.$1, 0, reason: id);
      expect(m.keys.last.$1, closeTo(m.duration, 1e-6), reason: id);
      var last = -1.0;
      for (final k in m.keys) {
        expect(k.$1, greaterThan(last), reason: '$id key times rise');
        last = k.$1;
      }
      expect(m.loop, loops.contains(id), reason: id);
    }
    expect(moveById('pushUp')!.duration, greaterThan(10));
    expect(moveById('idleLong')!.duration, greaterThanOrEqualTo(10));
  });

  for (final kind in [Kind.woman, Kind.man, Kind.oldMan]) {
    test('${kind.name} plays them, loops close', () {
      final c = buildCharacter(kind, defaultLooks[kind]!);
      final clips = clipsFor(c);
      for (final id in ids) {
        final m = moveById(id)!;
        for (var i = 0; i <= 20; i++) {
          restPose(c);
          clips[id]!.apply(m.duration * i / 20);
          _finite(c, id);
        }
        // Crossfade in from and out to another move.
        restPose(c);
        clips['walk']!.apply(0.2);
        clips[id]!.blend(0.3, 0.5);
        _finite(c, '$id blend');
      }
      for (final id in loops) {
        final m = moveById(id)!;
        restPose(c);
        clips[id]!.apply(0);
        final a = _state(c);
        restPose(c);
        clips[id]!.apply(m.duration * 0.999999);
        final b = _state(c);
        for (var i = 0; i < a.length; i++) {
          expect(b[i], closeTo(a[i], 1e-3), reason: '$id closes its loop');
        }
      }
      // A move that does not loop begins and ends standing.
      for (final id in ['pushUp', 'jumpBig', 'jumpBigForward', ...reactions]) {
        restPose(c);
        clips[id]!.apply(0);
        final a = _state(c);
        restPose(c);
        clips[id]!.apply(moveById(id)!.duration);
        final b = _state(c);
        for (var i = 0; i < a.length; i++) {
          expect(b[i], closeTo(a[i], 0.05), reason: '$id ends standing');
        }
      }
    });
  }

  test('hip hop steps: on the beat, looping, in the catalogue', () {
    expect(danceMoves.length, danceOrder.length);
    expect(danceMoves.length, 75);
    final c = buildCharacter(Kind.woman, defaultLooks[Kind.woman]!);
    final clips = clipsFor(c);
    for (final m in danceMoves) {
      expect(moveById(m.id), isNotNull, reason: m.id);
      expect(m.loop, isTrue, reason: m.id);
      final beats = m.duration / danceBeat;
      expect(beats, closeTo(beats.round(), 1e-6), reason: '${m.id} beats');
      expect(beats.round(), danceBeats[m.id], reason: m.id);
      // A step is at most 8 beats; a chain of steps can be longer.
      expect(
        beats.round(),
        inInclusiveRange(1, danceChains.containsKey(m.id) ? 24 : 8),
        reason: m.id,
      );
      var last = -1.0;
      for (final k in m.keys) {
        expect(k.$1, greaterThan(last), reason: '${m.id} key times rise');
        last = k.$1;
      }
      expect(m.keys.last.$1, closeTo(m.duration, 1e-9), reason: m.id);
      for (var i = 0; i <= 48; i++) {
        restPose(c);
        clips[m.id]!.apply(m.duration * i / 48);
        for (final v in _state(c)) {
          expect(v.isFinite, isTrue, reason: m.id);
        }
      }
      // The loop closes: the last key is the first (q and -q are the same
      // turn).
      restPose(c);
      clips[m.id]!.apply(0);
      final a = {
        for (final e in c.joints.entries)
          e.key: Quaternion.copy(e.value.rotation),
      };
      final ha = c.joints['hips']!.position.clone();
      restPose(c);
      clips[m.id]!.apply(m.duration * 0.999999);
      for (final e in c.joints.entries) {
        final p = a[e.key]!, q = e.value.rotation;
        final dot = (p.x * q.x + p.y * q.y + p.z * q.z + p.w * q.w).abs();
        expect(dot, greaterThan(1 - 1e-5), reason: '${m.id} closes its loop');
      }
      expect(
        (c.joints['hips']!.position - ha).length,
        lessThan(2e-3),
        reason: '${m.id} closes its loop',
      );
      // No jump from one key to the next either (round the loop).
      for (var i = 0; i + 1 < m.keys.length; i++) {
        final p = m.keys[i].$2, q = m.keys[i + 1].$2;
        expect(
          (p['lift']!.$1 - q['lift']!.$1).abs(),
          lessThan(0.08),
          reason: '${m.id} hips jump at key $i',
        );
      }
    }
  });

  test('hip hop steps move the whole body', () {
    // The first pass only moved the arms: these bend the knees, bounce,
    // shift and turn the hips and groove with the chest.
    var bouncy = 0, groovy = 0;
    for (final m in danceMoves) {
      double range(String joint, double Function((double, double, double)) f) {
        final v = [for (final k in m.keys) f(k.$2[joint]!)];
        return v.reduce(math.max) - v.reduce(math.min);
      }

      final knee = math.max(
        [for (final k in m.keys) k.$2['lowerLegL']!.$1].reduce(math.max),
        [for (final k in m.keys) k.$2['lowerLegR']!.$1].reduce(math.max),
      );
      expect(knee, greaterThan(18), reason: '${m.id} bends a knee');
      final hips =
          range('lift', (e) => e.$1) +
          range('slide', (e) => e.$1) +
          range('slide', (e) => e.$2);
      expect(hips, greaterThan(0.03), reason: '${m.id} moves the hips');
      if (range('lift', (e) => e.$1) > 0.03) bouncy++;
      final chest =
          range('chest', (e) => e.$1) +
          range('chest', (e) => e.$2) +
          range('chest', (e) => e.$3) +
          range('hips', (e) => e.$2);
      if (chest > 20) groovy++;
      final arms =
          range('upperArmL', (e) => e.$1) + range('upperArmR', (e) => e.$1);
      expect(arms, greaterThan(15), reason: '${m.id} moves the arms');
    }
    expect(bouncy, greaterThanOrEqualTo(15));
    expect(groovy, greaterThanOrEqualTo(15));
  });

  test('hip hop steps keep planted feet still (Juno)', () async {
    final b = await buildFacet(juno);
    final c = Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    );
    final clips = clipsFor(c);
    Map<String, Vector3> at(String id, double t) {
      restPose(c);
      clips[id]!.apply(t);
      final out = <String, Vector3>{};
      b.root.visit(Matrix4.identity(), (n, w) {
        if (n.name == 'footL' || n.name == 'footR') {
          out[n.name] = w.getTranslation();
        }
      });
      return out;
    }

    final ankle = b.model.bindJoints['footL']!.y;
    var checked = 0;
    for (final m in danceMoves) {
      final plants = dancePlants[m.id]!;
      final n = plants.length;
      expect(n, m.keys.length - 1, reason: m.id);
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % n;
        final t0 = m.keys[i].$1, t1 = m.keys[i + 1].$1;
        for (final (foot, on) in [
          ('footL', plants[i].$1 && plants[j].$1),
          ('footR', plants[i].$2 && plants[j].$2),
        ]) {
          if (!on) continue;
          final a = at(m.id, t0)[foot]!;
          for (final u in [0.5, 0.999]) {
            final p = at(m.id, t0 + (t1 - t0) * u)[foot]!;
            final slip = math.sqrt(
              math.pow(p.x - a.x, 2) + math.pow(p.z - a.z, 2),
            );
            expect(slip, lessThan(0.012), reason: '${m.id} $foot key $i');
            // On the floor (a raised heel lifts the ankle a little).
            expect(p.y, greaterThan(ankle - 0.012), reason: '${m.id} $foot');
            expect(p.y, lessThan(ankle + 0.09), reason: '${m.id} $foot');
            checked++;
          }
        }
      }
      // No foot under the floor at any time (ankle height).
      for (var i = 0; i < 64; i++) {
        final p = at(m.id, m.duration * i / 64);
        expect(p['footL']!.y, greaterThan(ankle - 0.02), reason: m.id);
        expect(p['footR']!.y, greaterThan(ankle - 0.02), reason: m.id);
      }
    }
    expect(checked, greaterThan(400));
    b.dispose();
  });

  test('big jumps: timing for a game matches the keys', () {
    for (final id in ['jumpBig', 'jumpBigForward']) {
      final jt = jumpTimings[id]!;
      final m = moveById(id)!;
      expect(m.duration, jt.end);
      expect(jt.takeOff, lessThan(jt.apex));
      expect(jt.apex, lessThan(jt.land));
      expect(jt.land, lessThan(jt.end));
      expect(jt.apex - jt.takeOff, closeTo(jt.airTime / 2, 0.03));
      final c = buildCharacter(Kind.woman, defaultLooks[Kind.woman]!);
      final clip = clipsFor(c)[id]!;
      double hipsAt(double t) {
        restPose(c);
        clip.apply(t);
        return c.joints['hips']!.position.y;
      }

      final size = c.hipsY / 0.95;
      final top = hipsAt(jt.apex);
      // The hips are highest at the apex, about `height` above standing.
      expect(top - c.hipsY, closeTo(jt.height * size, 0.12 * size), reason: id);
      for (final t in [jt.takeOff - 0.2, jt.takeOff + 0.1, jt.land - 0.1]) {
        expect(hipsAt(t), lessThan(top), reason: id);
      }
      // A crouch before take-off and after landing.
      expect(hipsAt(jt.takeOff - 0.17), lessThan(c.hipsY - 0.2), reason: id);
      expect(hipsAt(jt.land + 0.2), lessThan(c.hipsY - 0.2), reason: id);
    }
    expect(jumpTimings['jumpBig']!.distance, 0);
    expect(jumpTimings['jumpBigForward']!.distance, greaterThan(1));
    expect(moveById('jump')!.label, 'Hop');
  });

  test('the push-up plank has the hips low', () {
    final c = buildCharacter(Kind.woman, defaultLooks[Kind.woman]!);
    final clips = clipsFor(c);
    restPose(c);
    clips['pushUp']!.apply(3.0); // the plank
    final hips = c.joints['hips']!.position;
    expect(hips.y, inInclusiveRange(c.hipsY * 0.25, c.hipsY * 0.6));
  });

  test('levelled feet keep the soles flat when the knees bend', () {
    final c = buildCharacter(Kind.woman, defaultLooks[Kind.woman]!);
    final clips = clipsFor(c);
    // Two-step at a moment with a bent knee: the foot turns against it.
    final m = moveById('twoStep')!;
    restPose(c);
    clips['twoStep']!.apply(m.duration * 0.3);
    final leg =
        toEuler(c.joints['upperLegL']!.rotation).$1 +
        toEuler(c.joints['lowerLegL']!.rotation).$1;
    final foot = toEuler(c.joints['footL']!.rotation).$1;
    expect((leg + foot).abs(), lessThan(1.0));
  });

  for (final spec in [juno, kei, bo]) {
    test('${spec.name} (facet) plays them', () async {
      final b = await buildFacet(spec);
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      final clips = clipsFor(c);
      for (final id in ids) {
        final m = moveById(id)!;
        for (var i = 0; i <= 12; i++) {
          restPose(c);
          clips[id]!.apply(m.duration * i / 12);
          updateSkins(b.root);
          for (final n in b.root.children) {
            final mesh = n.mesh;
            if (n.skin == null || mesh == null) continue;
            for (final v in mesh.positions) {
              expect(v.isFinite, isTrue, reason: id);
            }
            for (final v in mesh.bounds) {
              expect(v.abs(), lessThan(4), reason: id);
            }
          }
        }
      }
      // Nothing sinks through the floor in the plank by more than a hair.
      restPose(c);
      clips['pushUp']!.apply(3.0);
      updateSkins(b.root);
      var low = 9.0;
      for (final n in b.root.children) {
        final mesh = n.mesh;
        if (n.skin == null || mesh == null) continue;
        for (var v = 0; v < mesh.vertexCount; v++) {
          low = math.min(low, mesh.positions[v * 3 + 1]);
        }
      }
      if (spec == juno) expect(low, greaterThan(-0.06));
      b.dispose();
    });
  }
}
