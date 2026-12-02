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
];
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
      for (final id in ['pushUp', 'jumpBig', 'jumpBigForward']) {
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

  test('hip hop steps: 16, on the beat, looping, in the catalogue', () {
    expect(danceMoves.length, 16);
    final c = buildCharacter(Kind.woman, defaultLooks[Kind.woman]!);
    final clips = clipsFor(c);
    for (final m in danceMoves) {
      expect(moveById(m.id), isNotNull, reason: m.id);
      expect(m.loop, isTrue, reason: m.id);
      final beats = m.duration / danceBeat;
      expect(beats, closeTo(beats.round(), 1e-6), reason: '${m.id} beats');
      expect(beats.round(), inInclusiveRange(1, 4), reason: m.id);
      for (var i = 0; i <= 24; i++) {
        restPose(c);
        clips[m.id]!.apply(m.duration * i / 24);
        for (final v in _state(c)) {
          expect(v.isFinite, isTrue, reason: m.id);
        }
      }
      // The loop closes: the last key is the first.
      restPose(c);
      clips[m.id]!.apply(0);
      final a = _state(c);
      restPose(c);
      clips[m.id]!.apply(m.duration * 0.999999);
      final z = _state(c);
      for (var i = 0; i < a.length; i++) {
        expect(z[i], closeTo(a[i], 2e-3), reason: '${m.id} closes its loop');
      }
    }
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
