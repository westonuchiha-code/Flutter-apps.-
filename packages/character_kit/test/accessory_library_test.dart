import 'dart:convert';
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/face.dart' show paintFaceState;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

CharacterDesign _wear(CharacterDesign d, AccessoryPart p, [int way = 0]) => d
    .copyWith(accessories: {...d.accessories, p.slot: p.id})
    .withColorway(p.colorways[way]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('glasses', () {
    test('are registered, in budget, and fit every body', () {
      expect(glassesParts.length, 12);
      for (final p in glassesParts) {
        expect(FacetParts.find(PartSlot.face, p.id), same(p));
        expect(p.gear, isTrue);
        expect(p.colorways.length, greaterThanOrEqualTo(2), reason: p.id);
        for (final c in p.colorways) {
          expect(c.colors.keys, everyElement(isIn(p.channels)), reason: p.id);
          expect(c.colors.keys, everyElement(isIn(ColorChannel.gear)));
        }
        for (final base in [...facetBaseDesigns, CharacterDesign.random(5)]) {
          final d = _wear(base, p);
          expect(d.validate(), isEmpty, reason: '${p.id} on ${base.name}');
          final spec = d.toSpec();
          final n = FacetParts.spent(spec)[PartSlot.face]!;
          expect(n, greaterThan(0));
          expect(n, lessThanOrEqualTo(p.budget!), reason: p.id);
          expect(n, lessThanOrEqualTo(FacetBudget.perSlot[PartSlot.face]!));
        }
      }
    });

    test('are on the gear page: the body and its page stay as they were', () {
      final plain = FacetModel.build(junoDesign.toSpec());
      expect(plain.gearPage, isNull);
      expect(plain.parts.containsKey('gear'), isFalse);
      for (final p in glassesParts) {
        final m = FacetModel.build(_wear(junoDesign, p).toSpec());
        expect(m.bodyPage, plain.bodyPage, reason: p.id);
        expect(m.faces[FacetFace.neutral], plain.faces[FacetFace.neutral]);
        for (final part in plain.parts.keys) {
          expect(
            m.parts[part]!.mesh.positions,
            plain.parts[part]!.mesh.positions,
            reason: '${p.id}: $part',
          );
        }
        expect(m.gearPage!.length, 64 * 64);
        expect(m.parts['gear']!.mesh.triangleCount, greaterThan(8));
        expect(
          FacetModel.build(
            _wear(junoDesign, p).toSpec(),
            FacetLook.clean,
          ).gearPage!.length,
          256 * 256,
        );
      }
    });

    test('colourways change the gear page, not the mesh', () {
      for (final p in glassesParts) {
        final pages = <String>{};
        final first = FacetModel.build(_wear(junoDesign, p).toSpec());
        for (var i = 0; i < p.colorways.length; i++) {
          final m = FacetModel.build(_wear(junoDesign, p, i).toSpec());
          pages.add(m.gearPage!.join(','));
          expect(
            m.parts['gear']!.mesh.positions,
            first.parts['gear']!.mesh.positions,
          );
        }
        expect(pages.length, p.colorways.length, reason: p.id);
      }
    });

    test('sit in front of the eyes, on the head, and reach the ears', () {
      for (final base in facetBaseDesigns) {
        for (final p in glassesParts) {
          final s = _wear(base, p).toSpec();
          final mesh = FacetModel.build(s).parts['gear']!;
          final hh = s.head.height;
          final face = headOutline(s, s.head.eyeY).$2;
          var front = -1.0, back = 1.0, wide = 0.0;
          final q = mesh.mesh.positions;
          for (var i = 0; i < q.length; i += 3) {
            if (q[i + 2] > front) front = q[i + 2];
            if (q[i + 2] < back) back = q[i + 2];
            if (q[i].abs() > wide) wide = q[i].abs();
            expect(mesh.joints[i ~/ 3 * 4], FJ.head);
          }
          // Off the face, not far; back past the ears; no wider than
          // the head and a little.
          expect(front, greaterThan(face), reason: p.id);
          expect(front, lessThan(face + 0.2 * hh), reason: p.id);
          expect(back, lessThan(s.headZ), reason: p.id);
          expect(wide, lessThan(headOutline(s, 0.46).$1 + 0.05 * hh));
        }
      }
    });

    test('are drawn over the face and under hair and hats', () async {
      final d = _wear(junoDesign, glassesParts.first).copyWith(
        accessories: {
          PartSlot.face: glassesParts.first.id,
          PartSlot.head: 'hat_bucket_soft',
        },
      );
      expect(d.validate(), isEmpty);
      final c = await buildFacet(d.toSpec());
      Node piece(String n) =>
          c.root.children.firstWhere((x) => x.name == 'skin:$n');
      expect(piece('gear').depthBias, greaterThan(piece('head').depthBias));
      expect(piece('gear').depthBias, lessThan(piece('hair').depthBias));
      expect(piece('gear').depthBias, lessThan(piece('hat').depthBias));
      // They turn with the head.
      updateSkins(c.root);
      final at = piece('gear').mesh!.positions.toList();
      c.joints['head']!.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), 0.5);
      updateSkins(c.root);
      expect(piece('gear').mesh!.positions, isNot(at));
      c.dispose();
    });

    test('survive JSON and export to .glb with their own page', () async {
      final d = _wear(keiDesign, glassesParts[5], 1);
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      final model = FacetModel.build(back.toSpec());
      expect(model.gearPage, FacetModel.build(d.toSpec()).gearPage);
      final glb = exportFacetGlbInfo(model);
      expect((glb.json['images'] as List).length, 3);
      expect(
        (glb.json['materials'] as List).last,
        containsPair('name', 'gear'),
      );
      final loaded = await loadGltfModel(glb.bytes, name: 'x');
      var tris = 0;
      loaded.node.visit(Matrix4.identity(), (n, _) {
        tris += n.mesh?.triangleCount ?? 0;
      });
      expect(tris, model.triangleCount);
      // Without glasses the file is as it was: two pictures.
      final plain = exportFacetGlbInfo(FacetModel.build(keiDesign.toSpec()));
      expect((plain.json['images'] as List).length, 2);
    });

    test('tortoiseshell is the same every time, and flecked', () {
      final a = [
        for (var y = 0; y < 16; y++)
          for (var x = 0; x < 16; x++)
            tortoiseshell(0xFF3A2416, 0xFFC8862E, x, y),
      ];
      expect(a.toSet().length, greaterThanOrEqualTo(3));
      expect(a.where((c) => c == 0xFFC8862E).length, inInclusiveRange(15, 110));
    });
  });

  group('necklaces', () {
    CharacterDesign own(CharacterDesign d, List<Necklace> list) =>
        d.copyWith(necklaces: list);

    test('the ready-made ones are registered, in budget, on every body', () {
      expect(necklaceParts.length, greaterThanOrEqualTo(24));
      for (final p in necklaceParts) {
        expect(FacetParts.find(PartSlot.neck, p.id), same(p));
        expect(p.gear, isTrue);
        if (p.id == necklacesPartId) continue;
        expect(p.colorways.length, greaterThanOrEqualTo(3), reason: p.id);
        for (final base in [...facetBaseDesigns, CharacterDesign.random(7)]) {
          for (var w = 0; w < p.colorways.length; w++) {
            final d = _wear(base, p, w);
            expect(d.validate(), isEmpty, reason: '${p.id} on ${base.name}');
            final spec = d.toSpec();
            final n = FacetParts.spent(spec)[PartSlot.neck]!;
            expect(n, inInclusiveRange(12, p.budget!), reason: p.id);
          }
        }
      }
    });

    test('every chain builds at every thickness and length', () {
      for (final base in facetBaseDesigns) {
        for (final chain in NecklaceChain.values) {
          var lastLow = double.infinity;
          for (final length in NecklaceLength.values) {
            var lastWide = 0.0;
            for (final t in [0.0, 0.5, 1.0]) {
              final n = Necklace(chain: chain, thickness: t, length: length);
              final d = own(base, [n]);
              expect(d.validate(), isEmpty, reason: '$chain $length $t');
              final s = d.toSpec();
              expect(s.accessories['neck'], necklacesPartId);
              final m = FacetModel.build(s);
              final mesh = m.parts['gear']!.mesh;
              expect(mesh.triangleCount, inInclusiveRange(16, 96));
              final wide = necklaceHalfWidth(s, n);
              expect(wide, greaterThan(lastWide));
              lastWide = wide;
              // It hangs between the chin and the hips, on the body.
              var low = double.infinity, high = -1.0, front = -1.0;
              final q = mesh.positions;
              for (var i = 0; i < q.length; i += 3) {
                low = math.min(low, q[i + 1]);
                high = math.max(high, q[i + 1]);
                front = math.max(front, q[i + 2]);
                expect(q[i].abs(), lessThan(s.shoulderX * 1.05));
              }
              expect(low, greaterThan(s.hipsY - 0.02), reason: '$length');
              // (Its back goes round the nape, behind the jaw.)
              expect(high, lessThan(s.chinY + 0.12 * s.head.height + wide));
              expect(front, lessThan(0.3));
              if (t == 0.5) {
                expect(low, lessThan(lastLow), reason: '$chain $length');
                lastLow = low;
              }
            }
          }
        }
      }
    });

    test('the metals and colours paint their own pictures', () {
      final pages = <String>{};
      for (final metal in NecklaceMetal.values) {
        final m = FacetModel.build(
          own(keiDesign, [Necklace(metal: metal, pendant: 'peace')]).toSpec(),
        );
        pages.add(m.gearPage!.join(','));
      }
      expect(pages.length, NecklaceMetal.values.length);
      expect(NecklaceMetal.nearest(0xFFD8A83A), NecklaceMetal.gold);
      expect(NecklaceMetal.nearest(0xFFBFC3CC), NecklaceMetal.silver);
      final red = FacetModel.build(
        own(keiDesign, [
          const Necklace(pendant: 'kanji_ai', color: 0xFFB01820),
        ]).toSpec(),
      );
      final plain = FacetModel.build(
        own(keiDesign, [const Necklace(pendant: 'kanji_ai')]).toSpec(),
      );
      expect(red.gearPage, isNot(plain.gearPage));
      expect(
        red.parts['gear']!.mesh.positions,
        plain.parts['gear']!.mesh.positions,
      );
    });

    test('every pendant hangs on any chain', () {
      expect(
        necklacePendants.keys,
        containsAll([
          'dog_tags', 'peace', 'kanji_ai', 'kanji_yume', 'kanji_chikara', //
          'kanji_ryu', 'kanji_samurai', 'big_star', 'smiley', 'heart_lock',
          'bat_heart', 'pacifier',
        ]),
      );
      for (final id in necklacePendants.keys) {
        for (final chain in NecklaceChain.values) {
          final with_ = own(junoDesign, [Necklace(chain: chain, pendant: id)]);
          final without = own(junoDesign, [Necklace(chain: chain)]);
          expect(with_.validate(), isEmpty, reason: '$id on $chain');
          expect(
            FacetModel.build(with_.toSpec()).parts['gear']!.mesh.triangleCount,
            greaterThan(
              FacetModel.build(without.toSpec())
                  .parts['gear']!
                  .mesh
                  .triangleCount,
            ),
          );
        }
      }
    });

    test('the kanji are drawn inside their plates', () {
      expect(kanjiStrokes.keys, ['ai', 'yume', 'chikara', 'ryu', 'samurai']);
      // (力 is two strokes; the others are many.)
      expect(kanjiStrokes['chikara']!.length, 2);
      for (final e in kanjiStrokes.entries) {
        if (e.key != 'chikara') expect(e.value.length, greaterThan(7));
        for (final stroke in e.value) {
          expect(stroke.length, greaterThanOrEqualTo(2));
          for (final (x, y) in stroke) {
            expect(x, inInclusiveRange(0, 14), reason: e.key);
            expect(y, inInclusiveRange(0, 14), reason: e.key);
          }
        }
      }
      // Each is its own picture.
      final pictures = {
        for (final id in kanjiStrokes.keys)
          FacetModel.build(
            own(keiDesign, [Necklace(pendant: 'kanji_$id')]).toSpec(),
          ).gearPage!.join(','),
      };
      expect(pictures.length, 5);
    });

    test('layers step down the chest; too many are refused', () {
      final s = junoDesign.toSpec();
      for (final l in NecklaceLength.values.skip(1)) {
        expect(necklaceLowY(s, l, 1), lessThan(necklaceLowY(s, l, 0)));
        expect(necklaceLowY(s, l, 2), lessThan(necklaceLowY(s, l, 1)));
      }
      const fine = Necklace(thickness: 0.02);
      final five = own(junoDesign, [for (var i = 0; i < 5; i++) fine]);
      expect(five.validate(), isEmpty);
      final one = FacetModel.build(own(junoDesign, [fine]).toSpec());
      final all = FacetModel.build(five.toSpec());
      expect(
        all.parts['gear']!.mesh.triangleCount,
        one.parts['gear']!.mesh.triangleCount * 5,
      );
      expect(
        own(junoDesign, [for (var i = 0; i < 6; i++) fine]).validate(),
        contains(contains('6 necklaces')),
      );
      expect(
        own(junoDesign, [
          for (final m in NecklaceMetal.values.take(4)) Necklace(metal: m),
        ]).validate(),
        contains(contains('different chains')),
      );
      expect(
        own(junoDesign, [const Necklace(pendant: 'nope')]).validate(),
        contains(contains('No pendant')),
      );
      expect(
        own(junoDesign, [const Necklace(thickness: 1.5)]).validate(),
        isNotEmpty,
      );
      expect(
        own(junoDesign, [fine])
            .copyWith(accessories: {PartSlot.neck: 'neck_gold_medallion'})
            .validate(),
        contains(contains('both for the neck')),
      );
    });

    test('leave the body as it was, and survive JSON and .glb', () async {
      final plain = FacetModel.build(junoDesign.toSpec());
      final d = own(junoDesign, const [
        Necklace(chain: NecklaceChain.tattoo, length: NecklaceLength.choker),
        Necklace(
          chain: NecklaceChain.ball,
          thickness: 0.5,
          length: NecklaceLength.collarbone,
          metal: NecklaceMetal.silver,
        ),
        Necklace(
          chain: NecklaceChain.rope,
          length: NecklaceLength.long,
          metal: NecklaceMetal.roseGold,
          pendant: 'heart_lock',
        ),
      ]);
      expect(d.validate(), isEmpty);
      final m = FacetModel.build(d.toSpec());
      expect(m.bodyPage, plain.bodyPage);
      for (final part in plain.parts.keys) {
        expect(
          m.parts[part]!.mesh.positions,
          plain.parts[part]!.mesh.positions,
        );
      }
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
      expect(back.necklaces, d.necklaces);
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      expect(junoDesign.toJson().containsKey('necklaces'), isFalse);
      expect(d.withoutOuter.necklaces, d.necklaces);
      final glb = exportFacetGlbInfo(m);
      final loaded = await loadGltfModel(glb.bytes, name: 'x');
      var tris = 0;
      loaded.node.visit(Matrix4.identity(), (n, _) {
        tris += n.mesh?.triangleCount ?? 0;
      });
      expect(tris, m.triangleCount);
      // With glasses too: both are on the gear page, apart.
      final both = d.copyWith(
        accessories: {PartSlot.face: glassesParts.first.id},
      );
      expect(both.validate(), isEmpty);
      final specs = FacetModel.build(
        junoDesign
            .copyWith(accessories: {PartSlot.face: glassesParts.first.id})
            .toSpec(),
      );
      final bm = FacetModel.build(both.toSpec());
      final size = bm.gearSize;
      for (var y = 0; y < 16; y++) {
        for (var x = 0; x < 48; x++) {
          expect(bm.gearPage![y * size + x], specs.gearPage![y * size + x]);
        }
      }
      for (var y = 16; y < 40; y++) {
        for (var x = 0; x < 48; x++) {
          expect(bm.gearPage![y * size + x], m.gearPage![y * size + x]);
        }
      }
    });
  });

  group('earrings', () {
    test('are registered, in budget, on every body, with bold colourways', () {
      expect(earringParts.length, 11);
      for (final p in earringParts) {
        expect(FacetParts.find(PartSlot.ears, p.id), same(p));
        expect(p.gear, isTrue);
        expect(p.colorways.length, greaterThanOrEqualTo(4), reason: p.id);
        for (final base in [...facetBaseDesigns, CharacterDesign.random(3)]) {
          for (var w = 0; w < p.colorways.length; w++) {
            final d = _wear(base, p, w);
            expect(d.validate(), isEmpty, reason: '${p.id} on ${base.name}');
            final n = FacetParts.spent(d.toSpec())[PartSlot.ears]!;
            expect(n, inInclusiveRange(8, p.budget!), reason: p.id);
          }
        }
        final pages = {
          for (var w = 0; w < p.colorways.length; w++)
            FacetModel.build(_wear(junoDesign, p, w).toSpec()).gearPage!.join(),
        };
        expect(pages.length, p.colorways.length, reason: p.id);
      }
    });

    test('hang at the lobes: the body and its page stay as they were', () {
      final plain = FacetModel.build(junoDesign.toSpec());
      for (final base in facetBaseDesigns) {
        final s = base.toSpec();
        for (final side in [1.0, -1.0]) {
          final lobe = earLobe(s, side);
          expect(lobe.x * side, greaterThan(0.6 * headOutline(s, 0.46).$1));
          expect(lobe.y, lessThan(s.chinY + s.head.eyeY * s.head.height));
          expect(lobe.y, greaterThan(s.chinY + 0.2 * s.head.height));
        }
      }
      for (final p in earringParts) {
        final m = FacetModel.build(_wear(junoDesign, p).toSpec());
        expect(m.bodyPage, plain.bodyPage, reason: p.id);
        for (final part in plain.parts.keys) {
          expect(
            m.parts[part]!.mesh.positions,
            plain.parts[part]!.mesh.positions,
          );
        }
        final s = m.spec;
        final meshes = [?m.parts['gear'], for (final (_, fm) in m.movers) fm];
        expect(meshes, isNotEmpty);
        for (final fm in meshes) {
          final q = fm.mesh.positions;
          for (var i = 0; i < q.length; i += 3) {
            // Beside the head, between the crown and the shoulders.
            expect(q[i].abs(), greaterThan(0.5 * headOutline(s, 0.46).$1));
            expect(q[i + 1], inInclusiveRange(s.chinY - 0.02, s.height));
          }
        }
      }
    });

    test('hoops and drops turn their front out: none cuts into the cheek', () {
      // In front of the ear (ahead of the lobe) nothing may sit inside the
      // head's outline: that is the cheek and jaw. Behind the ear the hair
      // covers what clips, so it may.
      FaceDesign f(CharacterDesign d, Map<String, Object?> m) =>
          FaceDesign.fromJson({...d.face.toJson(), ...m});
      final heads = [
        for (final base in facetBaseDesigns) ...[
          base,
          base.copyWith(face: f(base, {'width': 1.15, 'jaw': 1.15})),
          base.copyWith(face: f(base, {'width': 0.85, 'jaw': 0.85})),
          base.copyWith(face: f(base, {'ears': true, 'earSize': 1.3})),
        ],
      ];
      for (final p in earringParts) {
        for (final d in heads) {
          final m = FacetModel.build(_wear(d, p).toSpec());
          final s = m.spec, hh = s.head.height;
          final lobeZ = earLobe(s, 1).z;
          for (final fm in [
            ?m.parts['gear'],
            for (final (_, x) in m.movers) x,
          ]) {
            final q = fm.mesh.positions;
            for (var i = 0; i < q.length; i += 3) {
              final x = q[i].abs(), y = (q[i + 1] - s.chinY) / hh, z = q[i + 2];
              if (z <= lobeZ + 0.004 || y < 0.02) continue;
              final (w, _, _) = headOutline(s, y);
              expect(
                x,
                greaterThan(w - 0.002),
                reason:
                    '${p.id} on ${d.name}: (${q[i]}, ${q[i + 1]}, $z) '
                    'is inside the cheek (half width $w at $y)',
              );
            }
          }
        }
      }
    });

    test(
      'hoops and drops swing on springs; studs and cuffs are fixed',
      () async {
        const fixed = {'ear_huggie', 'ear_critter_stud', 'ear_cuff'};
        for (final p in earringParts) {
          final s = _wear(junoDesign, p).toSpec();
          final movers = FacetParts.moversOf(s);
          if (fixed.contains(p.id)) {
            expect(movers, isEmpty, reason: p.id);
            continue;
          }
          expect(movers.length, 2, reason: p.id);
          for (final m in movers) {
            expect(m.kind, MoverKind.spring);
            expect(m.gear, isTrue);
            expect(m.joint, FJ.head);
            expect(m.axis.y, -1);
            expect(m.length, greaterThan(0.02));
          }
          expect(movers[0].phase, isNot(movers[1].phase));
        }
        final c = await buildFacet(
          _wear(junoDesign, earringParts.first).toSpec(),
        );
        final nodes = <Node>[];
        c.root.visit(Matrix4.identity(), (n, _) {
          if (n.name.startsWith('move:earring')) nodes.add(n);
        });
        expect(nodes.length, 2);
        final gear = c.root.children.firstWhere((x) => x.name == 'skin:hair');
        expect(nodes.first.depthBias, lessThan(gear.depthBias));
        // The head whips round: the hoops lag behind, then settle.
        c.animate(0);
        var most = 0.0;
        for (var i = 1; i <= 120; i++) {
          final t = i / 60;
          c.joints['head']!.rotation = Quaternion.axisAngle(
            Vector3(0, 1, 0),
            t < 0.2 ? t * 5 : 1,
          );
          c.animate(t);
          final q = nodes.first.rotation;
          most = math.max(most, 1 - q.w.abs());
        }
        expect(most, greaterThan(0.001));
        for (var i = 121; i <= 900; i++) {
          c.animate(i / 60);
        }
        expect(1 - nodes.first.rotation.w.abs(), lessThan(most));
        c.dispose();
      },
    );

    test('go with glasses and necklaces, through JSON and .glb', () async {
      final d = _wear(
        _wear(keiDesign, glassesParts[3]),
        earringParts[6],
        1,
      ).copyWith(necklaces: const [Necklace(pendant: 'peace')]);
      expect(d.validate(), isEmpty);
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      final model = FacetModel.build(back.toSpec());
      expect(model.gearMoversAtRest!.mesh.triangleCount, greaterThan(8));
      expect(model.moversAtRest, isNull);
      final glb = exportFacetGlbInfo(model);
      final loaded = await loadGltfModel(glb.bytes, name: 'x');
      var tris = 0;
      loaded.node.visit(Matrix4.identity(), (n, _) {
        tris += n.mesh?.triangleCount ?? 0;
      });
      expect(tris, model.triangleCount);
      // A hat's moving parts stay on the body page.
      final hat = FacetModel.build(
        junoDesign
            .copyWith(accessories: {PartSlot.head: 'hat_propeller_beanie'})
            .toSpec(),
      );
      expect(hat.moversAtRest, isNotNull);
      expect(hat.gearMoversAtRest, isNull);
    });
  });

  group('bags and belts', () {
    test('are registered, in budget, on every body, with bold colourways', () {
      expect(bagParts.length, 5);
      expect(waistParts.length, 6);
      for (final p in [...bagParts, ...waistParts]) {
        expect(FacetParts.find(p.slot, p.id), same(p));
        expect(p.gear, isTrue);
        expect(p.colorways.length, 4, reason: p.id);
        for (final c in p.colorways) {
          expect(c.colors.keys, everyElement(isIn(ColorChannel.gear)));
        }
        for (final base in [...facetBaseDesigns, CharacterDesign.random(3)]) {
          final d = _wear(base, p);
          expect(d.validate(), isEmpty, reason: '${p.id} on ${base.name}');
          final n = FacetParts.spent(d.toSpec())[p.slot]!;
          expect(n, inInclusiveRange(10, p.budget!), reason: p.id);
          expect(n, lessThanOrEqualTo(FacetBudget.perSlot[p.slot]!));
        }
        final pages = {
          for (var w = 0; w < p.colorways.length; w++)
            FacetModel.build(_wear(junoDesign, p, w).toSpec()).gearPage!.join(),
        };
        expect(pages.length, p.colorways.length, reason: p.id);
      }
    });

    test('are worn outside the clothes; the body stays as it was', () {
      for (final base in facetBaseDesigns) {
        final plain = FacetModel.build(base.toSpec());
        final s = plain.spec;
        for (final p in [...bagParts, ...waistParts]) {
          final m = FacetModel.build(_wear(base, p).toSpec());
          expect(m.bodyPage, plain.bodyPage, reason: p.id);
          for (final part in plain.parts.keys) {
            expect(
              m.parts[part]!.mesh.positions,
              plain.parts[part]!.mesh.positions,
            );
          }
          final q = m.parts['gear']!.mesh.positions;
          for (var i = 0; i < q.length; i += 3) {
            // Between the knee and the shoulder, never inside the middle.
            expect(
              q[i + 1],
              inInclusiveRange(s.kneeY, s.shoulderY + 0.08),
              reason: '${p.id} on ${base.name}',
            );
          }
        }
      }
    });

    test('a bag and a belt share the gear page without touching', () {
      final bag = FacetModel.build(_wear(junoDesign, bagParts.first).toSpec());
      final both = FacetModel.build(
        _wear(_wear(junoDesign, bagParts.first), waistParts.first).toSpec(),
      );
      const size = Tex.gearPage;
      final a = bag.gearPage!, b = both.gearPage!;
      final scale = a.length ~/ (size * size);
      expect(scale, 1);
      for (var y = 40; y < 52; y++) {
        for (var x = 32; x < 64; x++) {
          expect(b[y * size + x], a[y * size + x]);
        }
      }
    });

    test('the dagger and the heart hang on springs', () {
      for (final id in ['chain_wallet_dagger', 'strap_leg_heart']) {
        final p = FacetParts.find(PartSlot.waist, id)! as AccessoryPart;
        final movers = p.movers!(junoDesign.toSpec());
        expect(movers.single.kind, MoverKind.spring);
        expect(movers.single.gear, isTrue);
      }
    });
  });

  group('wrists and rings', () {
    test('are registered, in budget, on every body, with bold colourways', () {
      expect(wristParts.length, 8);
      expect(ringParts.length, 7);
      for (final p in [...wristParts, ...ringParts]) {
        expect(FacetParts.find(p.slot, p.id), same(p));
        expect(p.gear, isTrue);
        expect(p.colorways.length, greaterThanOrEqualTo(4), reason: p.id);
        for (final c in p.colorways) {
          expect(c.colors.keys, everyElement(isIn(ColorChannel.gear)));
        }
        for (final base in [...facetBaseDesigns, CharacterDesign.random(3)]) {
          final d = _wear(base, p);
          expect(d.validate(), isEmpty, reason: '${p.id} on ${base.name}');
          final n = FacetParts.spent(d.toSpec())[p.slot]!;
          expect(n, inInclusiveRange(10, p.budget!), reason: p.id);
        }
        final pages = {
          for (var w = 0; w < p.colorways.length; w++)
            FacetModel.build(_wear(junoDesign, p, w).toSpec()).gearPage!.join(),
        };
        expect(pages.length, p.colorways.length, reason: p.id);
      }
    });

    test('sit on the wrist and the hand; the body stays as it was', () {
      for (final base in facetBaseDesigns) {
        final plain = FacetModel.build(base.toSpec());
        final s = plain.spec;
        final wristY = s.shoulderY - s.upperArm - s.foreArm;
        for (final p in [...wristParts, ...ringParts]) {
          final m = FacetModel.build(_wear(base, p).toSpec());
          expect(m.bodyPage, plain.bodyPage, reason: p.id);
          for (final part in plain.parts.keys) {
            expect(
              m.parts[part]!.mesh.positions,
              plain.parts[part]!.mesh.positions,
            );
          }
          final q = m.parts['gear']!.mesh.positions;
          final ring = p.slot == PartSlot.hands;
          for (var i = 0; i < q.length; i += 3) {
            // Out at the arm, not on the body.
            expect(q[i].abs(), greaterThan(s.shoulderX - 0.09), reason: p.id);
            expect(
              q[i + 1],
              ring
                  ? inInclusiveRange(wristY - s.handLen, wristY)
                  : inInclusiveRange(wristY - 0.012, wristY + 0.08),
              reason: '${p.id} on ${base.name}',
            );
          }
        }
      }
    });

    test('a watch and rings go with glasses, earrings and a necklace', () {
      final d = junoDesign.copyWith(
        accessories: {
          PartSlot.face: glassesParts.first.id,
          PartSlot.ears: earringParts.first.id,
          PartSlot.wrists: 'wrist_jelly_watch',
          PartSlot.hands: 'ring_chunky',
        },
      );
      expect(d.validate(), isEmpty);
      final back = CharacterDesign.fromJson(
        jsonDecode(jsonEncode(d.toJson())) as Map<String, Object?>,
      );
      expect(back.accessories, d.accessories);
      final m = FacetModel.build(d.toSpec());
      final only = FacetModel.build(
        junoDesign
            .copyWith(accessories: {PartSlot.wrists: 'wrist_jelly_watch'})
            .toSpec(),
      );
      // Each paints its own corner of the gear page.
      final size = m.gearSize;
      for (var y = 40; y < 64; y++) {
        for (var x = 0; x < 32; x++) {
          expect(m.gearPage![y * size + x], only.gearPage![y * size + x]);
        }
      }
    });
  });

  group('hair accessories', () {
    test('are registered, in budget, on every body, with bold colourways', () {
      expect(hairClipParts.length, 9);
      for (final p in hairClipParts) {
        expect(FacetParts.find(PartSlot.head, p.id), same(p));
        expect(p.hatLine, isNull);
        expect(p.colorways.length, greaterThanOrEqualTo(5), reason: p.id);
        for (final base in [...facetBaseDesigns, CharacterDesign.random(3)]) {
          final d = _wear(base, p);
          expect(d.validate(), isEmpty, reason: '${p.id} on ${base.name}');
          final n = FacetParts.spent(d.toSpec())[PartSlot.head]!;
          expect(n, inInclusiveRange(10, p.budget!), reason: p.id);
        }
        final pages = {
          for (var w = 0; w < p.colorways.length; w++)
            FacetModel.build(_wear(junoDesign, p, w).toSpec()).bodyPage.join(),
        };
        expect(pages.length, p.colorways.length, reason: p.id);
      }
    });

    test('sit on the hair, whatever the style', () {
      final styles = ['afro', 'buzzCut', 'himeCut', 'mane80s', 'highPonytail'];
      for (final p in hairClipParts) {
        for (final hair in [junoDesign.hair, ...styles]) {
          final d = _wear(junoDesign.copyWith(hair: hair), p);
          expect(d.validate(), isEmpty, reason: '${p.id} with $hair');
          final plain = FacetModel.build(
            junoDesign.copyWith(hair: hair).toSpec(),
          );
          final m = FacetModel.build(d.toSpec());
          final s = m.spec, hh = s.head.height;
          // On the head: above the chin, within the hair's own reach
          // (and a little, for what stands on it).
          final hb = plain.parts['hair']!.mesh.bounds;
          final q = m.parts['hat']!.mesh.positions;
          expect(q, isNotEmpty);
          for (var i = 0; i < q.length; i += 3) {
            expect(q[i + 1], greaterThan(s.chinY + 0.2 * hh), reason: p.id);
            expect(
              q[i].abs(),
              lessThan(math.max(hb[3], -hb[0]) + 0.2 * hh),
              reason: '${p.id} with $hair',
            );
            expect(q[i + 1], lessThan(hb[4] + 0.2 * hh), reason: p.id);
            expect(q[i + 2], greaterThan(hb[2] - 0.25 * hh), reason: p.id);
          }
          // The body is as it was; a clip leaves the hair as it was too.
          expect(
            m.parts['body']!.mesh.positions,
            plain.parts['body']!.mesh.positions,
          );
          if (p.pressHair == null) {
            expect(
              m.parts['hair']!.mesh.positions,
              plain.parts['hair']!.mesh.positions,
              reason: '${p.id} with $hair',
            );
          }
        }
      }
    });
  });

  group('piercings (face styles with one)', () {
    CharacterDesign face(CharacterDesign d, Map<String, Object?> f) =>
        d.copyWith(face: FaceDesign.fromJson({...d.face.toJson(), ...f}));
    final rest = const FaceState().quantised;
    final kinds = [
      ('mouthStyle', 'mouthJewel', mouthStyles, plainMouthStyles),
      ('noseStyle', 'noseJewel', noseStyles, plainNoseStyles),
      ('browStyle', 'browJewel', browStyles, plainBrowStyles),
    ];

    test(
      'are extra entries of the style lists; the plain ones are as before',
      () {
        expect(
          [for (final f in plainMouthStyles) f.id],
          ['small', 'cat', 'fang', 'flat'],
        );
        expect(plainNoseStyles.length, 7);
        expect(plainBrowStyles.length, 6);
        expect(mouthStyles.where((f) => f.piercing != null).length, 11);
        expect(noseStyles.where((f) => f.piercing != null).length, 9);
        expect(browStyles.where((f) => f.piercing != null).length, 6);
        expect(mouthPiercing('snakeBites'), 'snakeBites');
        expect(mouthPiercing('fang+lipRing'), 'lipRing');
        expect(mouthPiercing('fang'), isNull);
        expect(nosePiercing('button+septumRing'), 'septumRing');
        expect(browPiercing('thick+browBarbell'), 'browBarbell');
        // Any plain style with any piercing of its kind.
        expect(mouthStyle('cat+labret')!.label, 'Cat mouth, labret stud');
        expect(mouthStyle('labret+cat'), isNull);
        expect(mouthStyle('cat+nostrilStud'), isNull);
        expect(noseStyle('wedge+bridgeBar'), isNotNull);
        // A random character keeps to the plain styles.
        for (var seed = 0; seed < 60; seed++) {
          final f = CharacterDesign.random(seed).face;
          expect(mouthPiercing(f.mouthStyle), isNull);
          expect(nosePiercing(f.noseStyle), isNull);
          expect(browPiercing(f.browStyle), isNull);
        }
      },
    );

    test('each draws its piercing over its plain style, on every face', () {
      for (final d in facetBaseDesigns) {
        for (final (key, _, all, _) in kinds) {
          for (final f in all.where((f) => f.piercing != null)) {
            final v = face(d, {key: f.id});
            expect(v.validate(), isEmpty, reason: f.id);
            final plain = face(d, {key: f.base});
            for (final scale in [1, 4]) {
              final a = paintFaceState(v.toSpec(), rest, scale);
              final b = paintFaceState(plain.toSpec(), rest, scale);
              var changed = 0;
              for (var i = 0; i < a.length; i++) {
                if (a[i] != b[i]) changed++;
              }
              // A few texels of jewellery, no more.
              expect(
                changed,
                inInclusiveRange(scale * scale, 70 * scale * scale),
                reason: '${d.name} ${f.id} x$scale',
              );
            }
          }
        }
      }
      final combo = face(junoDesign, {'mouthStyle': 'small+medusa'});
      expect(combo.validate(), isEmpty);
      expect(
        paintFaceState(combo.toSpec(), rest, 1),
        isNot(
          paintFaceState(
            face(junoDesign, {'mouthStyle': 'small'}).toSpec(),
            rest,
            1,
          ),
        ),
      );
    });

    test('take a material and a colour; a plain style ignores them', () {
      for (final (key, jewel, all, _) in kinds) {
        final id = all.firstWhere((f) => f.piercing != null).id;
        final pictures = <String>{};
        for (final j in [
          null,
          for (final m in JewelMaterial.values) Jewel(m),
          const Jewel(JewelMaterial.rubber, 0xFFFF7A1E),
          const Jewel(JewelMaterial.enamel, 0xFFD0202A),
        ]) {
          final d = face(keiDesign, {key: id, jewel: j?.toJson()});
          expect(d.validate(), isEmpty);
          final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
          expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
          pictures.add(paintFaceState(back.toSpec(), rest, 4).join(','));
        }
        // (No jewel is surgical steel: the same picture as naming it.)
        expect(pictures.length, JewelMaterial.values.length + 2, reason: key);
        expect(
          paintFaceState(
            face(keiDesign, {
              jewel: const Jewel(JewelMaterial.gold).toJson(),
            }).toSpec(),
            rest,
            1,
          ),
          paintFaceState(keiDesign.toSpec(), rest, 1),
        );
      }
      expect(
        const Jewel(JewelMaterial.gold, 0xFF00FF00).color,
        JewelMaterial.gold.color,
      );
      expect(const Jewel(JewelMaterial.rubber, 0xFF00FF00).color, 0xFF00FF00);
      expect(junoDesign.face.toJson().keys, isNot(contains('mouthJewel')));
      for (final m in JewelMaterial.values) {
        final ramp = {
          for (var i = 0; i <= 5; i++) materialShine(m, m.color, i / 5),
        };
        expect(ramp.length, greaterThanOrEqualTo(4), reason: m.name);
      }
    });

    test('plastic, rubber, acrylic and enamel are tiles of their own', () {
      const tiled = [
        JewelMaterial.plastic,
        JewelMaterial.rubber,
        JewelMaterial.acrylic,
        JewelMaterial.enamel,
      ];
      for (final m in JewelMaterial.values) {
        expect(materialHasTile(m), tiled.contains(m), reason: m.name);
      }
      const colors = [0xFFFF7A1E, 0xFF8A3CF0, 0xFF16161A, 0xFFF4F0E4];
      final looks = <String>{};
      for (final m in tiled) {
        for (final c in colors) {
          final tile = [
            for (var y = 0; y < 16; y++)
              for (var x = 0; x < 16; x++) materialTexel(m, c, x, y),
          ];
          // It repeats (a tile), is opaque, and takes the colour asked for.
          expect(materialTexel(m, c, 19, 35), tile[3 * 16 + 3]);
          expect(tile.every((t) => t >> 24 == 0xFF), isTrue);
          var r = 0, g = 0, b = 0;
          for (final t in tile) {
            r += (t >> 16) & 0xFF;
            g += (t >> 8) & 0xFF;
            b += t & 0xFF;
          }
          expect(
            (r / 256 - ((c >> 16) & 0xFF)).abs(),
            lessThan(40),
            reason: m.name,
          );
          expect(
            (g / 256 - ((c >> 8) & 0xFF)).abs(),
            lessThan(40),
            reason: m.name,
          );
          expect((b / 256 - (c & 0xFF)).abs(), lessThan(40), reason: m.name);
          looks.add('$c ${tile.join(',')}');
          looks.add(
            '$c ${[for (var i = 0; i <= 5; i++) materialShine(m, c, i / 5)]}',
          );
        }
      }
      // No two materials are the same tile or the same shine, in any colour.
      expect(looks.length, tiled.length * colors.length * 2);
      // Glossy plastic glints hard, rubber not at all.
      const pink = 0xFFFF4FA3;
      expect(
        materialShine(JewelMaterial.plastic, pink, 1) & 0xFF,
        greaterThan(0xE0),
      );
      expect(
        materialShine(JewelMaterial.rubber, pink, 1) & 0xFF,
        lessThan(0xD0),
      );
    });

    test('a lip piercing follows the mouth; a brow one rides the brow', () {
      const gold = Jewel(JewelMaterial.gold);
      final glint = jewelShine(gold, 1);
      double height(CharacterDesign d, FaceState st) {
        final px = paintFaceState(d.toSpec(), st, 4);
        final size = math.sqrt(px.length).round();
        var sum = 0.0, n = 0;
        for (var i = 0; i < px.length; i++) {
          if (px[i] == glint) {
            sum += i ~/ size;
            n++;
          }
        }
        expect(n, greaterThan(0));
        return sum / n;
      }

      final lip = face(junoDesign, {
        'mouthStyle': 'labret',
        'mouthJewel': gold.toJson(),
      });
      // (An open mouth pushes the stud under it down the chin.)
      expect(
        height(lip, FaceState.mood(Mood.surprise)),
        greaterThan(height(lip, rest) + 2),
      );
      final brow = face(junoDesign, {
        'browStyle': 'browBarbell',
        'browJewel': gold.toJson(),
      });
      expect(
        height(brow, FaceState.mood(Mood.surprise)),
        lessThan(height(brow, rest) - 1),
      );
    });
  });
}
