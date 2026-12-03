import 'dart:convert';

import 'package:character_kit/facet.dart';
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
}
