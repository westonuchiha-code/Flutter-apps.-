import 'dart:convert';
import 'dart:math' as math;

import 'package:character_kit/character_kit.dart';
import 'package:character_kit/src/body.dart';
import 'package:character_kit/src/geometry.dart';
import 'package:character_kit/src/rig.dart' show J;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

final allCast = [for (final c in castCategories.values) ...c];

/// Every edge of [m] (positions welded) is shared by exactly two triangles.
bool watertight(SkinnedMesh sm) {
  final m = sm.mesh;
  String key(int i) =>
      [for (var k = 0; k < 3; k++) (m.positions[i * 3 + k] * 1e5).round()]
          .join(',');
  final edges = <String, int>{};
  for (var t = 0; t < m.triangleCount; t++) {
    final v = [for (var k = 0; k < 3; k++) key(m.indices[t * 3 + k])];
    for (var k = 0; k < 3; k++) {
      final a = v[k], b = v[(k + 1) % 3];
      if (a == b) continue;
      final e = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
      edges[e] = (edges[e] ?? 0) + 1;
    }
  }
  return edges.values.every((n) => n == 2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('meshes', () {
    for (final spec in allCast) {
      for (final era in Era.values) {
        test('${spec.name} ${era.name} is valid and within budget', () {
          final model = CharacterModel.build(spec, era);
          expect(
            model.triangleCount,
            lessThanOrEqualTo(era.style.triangleBudget),
          );
          for (final part in model.parts) {
            final m = part.mesh.mesh;
            for (final v in [...m.positions, ...m.normals, ...m.uvs]) {
              expect(v.isFinite, isTrue, reason: part.name);
            }
            for (final i in m.indices) {
              expect(i, lessThan(m.vertexCount));
            }
            for (var i = 0; i < m.uvs.length; i++) {
              expect(m.uvs[i], inInclusiveRange(-0.001, 1.001));
            }
            // Normals have unit length.
            for (var i = 0; i < m.vertexCount; i++) {
              final l = math.sqrt(
                m.normals[i * 3] * m.normals[i * 3] +
                    m.normals[i * 3 + 1] * m.normals[i * 3 + 1] +
                    m.normals[i * 3 + 2] * m.normals[i * 3 + 2],
              );
              expect(l, closeTo(1, 1e-3));
            }
            // Skin weights: four per vertex, summing to 1, valid joints.
            final w = part.mesh.weights, j = part.mesh.joints;
            expect(w.length, m.vertexCount * 4);
            for (var i = 0; i < m.vertexCount; i++) {
              var sum = 0.0;
              for (var k = 0; k < 4; k++) {
                expect(w[i * 4 + k], greaterThanOrEqualTo(0));
                expect(j[i * 4 + k], lessThan(jointNames.length));
                sum += w[i * 4 + k];
              }
              expect(sum, closeTo(1, 1e-4));
            }
          }
          // Stands on the ground, about as tall as asked.
          final body = model.parts.first.mesh.mesh.bounds;
          expect(body[1], closeTo(0, 0.02));
          expect(
            model.parts.map((p) => p.mesh.mesh.bounds[4]).reduce(math.max),
            closeTo(spec.body.height, spec.body.height * 0.25),
          );
        });
      }
    }

    test('budgets grow with the era (PS1 < N64 < PS2)', () {
      for (final spec in allCast) {
        final n = [
          for (final e in Era.values)
            CharacterModel.build(spec, e).triangleCount,
        ];
        expect(n[0], lessThan(n[1]), reason: spec.name);
        expect(n[1], lessThan(n[2]), reason: spec.name);
      }
    });

    test('lofted parts are closed', () {
      final spec = streetFashion.first;
      final p = Proportions.of(spec);
      final wd = Wardrobe(spec, p);
      for (final build in [buildTorso, buildArms, buildLegs]) {
        final b = SkinBuilder();
        build(b, p, wd, EraStyle.ps2);
        expect(watertight(b.build()), isTrue);
      }
      for (final detail in [0, 1, 2]) {
        final b = SkinBuilder(detail: detail);
        ball(b, Vector3.zero(), Vector3.all(1), {0: 1}, sides: 8, uv: (0, 0));
        bevelBox(b, Vector3(3, 0, 0), 1, 2, 1, {0: 1}, uv: (0, 0));
        expect(watertight(b.build()), isTrue);
      }
    });

    test('the same spec builds the same character every time', () {
      for (final spec in [allCast.first, allCast[7], allCast.last]) {
        final a = CharacterModel.build(spec, Era.ps2);
        final b = CharacterModel.build(spec, Era.ps2);
        expect(a.parts.length, b.parts.length);
        for (var i = 0; i < a.parts.length; i++) {
          expect(
            a.parts[i].mesh.mesh.positions,
            b.parts[i].mesh.mesh.positions,
          );
          expect(a.parts[i].mesh.weights, b.parts[i].mesh.weights);
        }
        expect(a.atlas, b.atlas);
        for (final e in Expression.values) {
          expect(a.heads[e], b.heads[e]);
        }
      }
    });

    test('expressions paint different faces', () {
      for (final spec in [
        streetFashion.first,
        mascots.first,
        mascots[2],
        mascots[1],
      ]) {
        final m = CharacterModel.build(spec, Era.ps2);
        final faces = {
          for (final e in Expression.values) m.heads[e]!.join(','),
        };
        expect(faces.length, Expression.values.length, reason: spec.name);
      }
    });

    test('a held prop adds its mesh, closes the fist and follows the hand', () {
      const empty = CharacterSpec(name: 'Hands');
      for (final prop in HeldProp.values.skip(1)) {
        final held = empty.copyWith(rightHand: prop);
        for (final era in Era.values) {
          final a = CharacterModel.build(empty, era);
          final b = CharacterModel.build(held, era);
          expect(
            b.triangleCount,
            greaterThan(a.triangleCount),
            reason: '$prop',
          );
          // Everything the prop adds follows the right hand (a cable's
          // far end follows the hips).
          final acc = b.parts
              .firstWhere(
                (p) =>
                    p.name ==
                    (prop == HeldProp.boombox ? 'hard' : 'accessories'),
              )
              .mesh;
          expect(acc.joints.toSet(), contains(J.handR));
        }
      }
      // The grip sits just inside the palm of the hand that holds.
      final p = Proportions.of(empty.copyWith(leftHand: HeldProp.mic));
      final g = gripCentre(p, 1);
      expect(g.x, lessThan(p.joints()['handL']!.x));
      expect(g.y, lessThan(p.joints()['handL']!.y));
    });

    test('people have shoulders, a waist and wrists (not tubes)', () {
      for (final shape in [0.0, 1.0]) {
        final p = Proportions.of(CharacterSpec(body: BodyShape(shape: shape)));
        expect(p.waistW, lessThan(p.chestW * 0.86));
        expect(p.elbowR, lessThan(p.bicepR));
        expect(p.forearmR, greaterThan(p.elbowR));
        expect(p.wristR, lessThan(p.forearmR * 0.7));
        // Shoulders: wider than the hips for the broad shape, not by
        // more than a head each side.
        final across = p.shoulderX + p.deltoidR;
        expect(across, lessThan(p.headH * 1.05));
        if (shape == 0) expect(across, greaterThan(p.hipW * 1.3));
        if (shape == 1) expect(p.hipW, greaterThan(p.chestW * 0.98));
      }
    });

    test('faces: every expression differs in every era', () {
      for (final spec in hipHopCrew) {
        for (final era in Era.values) {
          final m = CharacterModel.build(spec, era);
          final faces = {
            for (final e in Expression.values) m.heads[e]!.join(','),
          };
          expect(faces.length, Expression.values.length, reason: spec.name);
        }
      }
    });

    test('sliders change the body', () {
      const base = CharacterSpec();
      double height(CharacterSpec s) =>
          CharacterModel.build(s, Era.ps1).parts.first.mesh.mesh.bounds[4];
      double width(CharacterSpec s) {
        final b = CharacterModel.build(s, Era.ps1).parts.first.mesh.mesh.bounds;
        return b[5] - b[2];
      }

      expect(
        height(base.copyWith(body: const BodyShape(height: 2))),
        greaterThan(height(base)),
      );
      expect(
        width(base.copyWith(body: const BodyShape(build: 1))),
        greaterThan(width(base)),
      );
      final chibi = Proportions.of(
        base.copyWith(body: const BodyShape(headSize: 1)),
      );
      final real = Proportions.of(base);
      expect(
        chibi.headH / chibi.height,
        greaterThan(real.headH / real.height * 1.6),
      );
    });
  });

  group('json', () {
    test('every preset round-trips', () {
      for (final spec in allCast) {
        final text = jsonEncode(spec.toJson());
        final back = CharacterSpec.fromJson(jsonDecode(text));
        expect(jsonEncode(back.toJson()), text);
      }
    });

    test('rejects other kinds, tolerates unknown names', () {
      expect(
        () => CharacterSpec.fromJson({'kind': 'pixel_sprite'}),
        throwsFormatException,
      );
      final s = CharacterSpec.fromJson({
        'kind': 'character',
        'hair': 'beehive',
        'accessories': ['chain', 'jetpack'],
        'body': {'height': 9},
      });
      expect(s.hair, const CharacterSpec().hair);
      expect(s.accessories, [Accessory.chain]);
      expect(s.body.height, BodyShape.ranges['height']!.$2);
    });
  });

  group('skinning', () {
    test(
      'the rest pose reproduces the bind pose; bending moves only the limb',
      () async {
        final b = await buildCharacter(actionHeroes.first, Era.n64);
        final body = b.root.children.firstWhere((n) => n.name == 'skin:body');
        final bind = body.mesh!.positions.toList();
        b.restPose();
        updateSkins(b.root);
        final now = body.mesh!.positions;
        for (var i = 0; i < bind.length; i++) {
          expect(now[i], closeTo(bind[i], 1e-4));
        }
        // Bend the left elbow 90 degrees: the left hand moves, the right
        // side and the head don't.
        b.joints['lowerArmL']!.rotation = Quaternion.axisAngle(
          Vector3(1, 0, 0),
          -math.pi / 2,
        );
        updateSkins(b.root);
        final hand = b.model.bindJoints['handL']!;
        var movedLeft = 0, movedRight = 0;
        for (var i = 0; i < bind.length; i += 3) {
          final d = math.sqrt(
            math.pow(now[i] - bind[i], 2) +
                math.pow(now[i + 1] - bind[i + 1], 2) +
                math.pow(now[i + 2] - bind[i + 2], 2),
          );
          expect(d.isFinite, isTrue);
          if (bind[i] > 0.02 &&
              (bind[i + 1] - hand.y).abs() < 0.05 &&
              d > 0.05) {
            movedLeft++;
          }
          if (bind[i] < -0.02 && d > 1e-4) movedRight++;
        }
        expect(movedLeft, greaterThan(0));
        expect(movedRight, 0);
        b.dispose();
      },
    );

    test('joints are named as Puppet Stage\'s people', () async {
      final b = await buildCharacter(hipHopCrew.first, Era.ps1);
      expect(b.joints.keys.toSet(), jointNames.toSet());
      expect(b.joints['hips']!.position.y, closeTo(b.hipsY, 1e-9));
      b.setExpression(Expression.blink);
      expect(b.expression, Expression.blink);
      final phase = hipHopCrew.first.name.length * 0.37 % 3.7;
      expect(b.faceAt(3.7 - phase + 0.05), Expression.blink);
      expect(b.faceAt(3.7 - phase + 1.0), hipHopCrew.first.expression);
      b.dispose();
    });
  });
}
