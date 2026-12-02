// The wardrobe (WARDROBE_CATALOG.md): garments cut from a body's form, so
// one definition dresses every body type.
import 'dart:convert';

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' show Matrix4, loadGltfModel;
import 'package:flutter_test/flutter_test.dart';

CharacterDesign _baseOf(String body) =>
    facetBaseDesigns.firstWhere((d) => d.body == body);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A body type no garment was ever looked at on: its form is estimated
  // from its joints.
  setUpAll(() {
    FacetParts.register(
      BodyPart(
        id: 'test-stocky',
        label: 'Stocky',
        base: CharacterDesign.of(kei, body: 'lean')
            .copyWith(
              proportions: const Proportions(
                height: 0.9,
                build: 1.15,
                legs: 0.88,
              ),
            )
            .toSpec(),
      ),
    );
  });

  List<String> bodies() => [
    for (final b in FacetParts.inSlot(PartSlot.body)) b.id,
  ];

  CharacterDesign wearing(String body, FacetPart part) {
    final base = body == 'test-stocky'
        ? _baseOf('lean').copyWith(body: body)
        : _baseOf(body);
    // The rest of the look is the wardrobe's too (the base set's own
    // clothes only fit the body they were measured on).
    final d = wardrobeOutfits.first.on(base);
    return switch (part.slot) {
      PartSlot.top => d.copyWith(top: part.id),
      PartSlot.bottom => d.copyWith(bottom: part.id),
      PartSlot.shoes => d.copyWith(shoes: part.id),
      _ => d,
    };
  }

  test('every garment is registered, with channels and colourways', () {
    expect(wardrobeParts, isNotEmpty);
    for (final p in wardrobeParts) {
      expect(FacetParts.find(p.slot, p.id), same(p), reason: p.id);
      expect(p.fits, isEmpty, reason: '${p.id} fits every body');
      expect(p.channels, isNotEmpty, reason: p.id);
      expect(p.colorways.length, inInclusiveRange(2, 4), reason: p.id);
      for (final c in p.colorways) {
        for (final e in c.colors.entries) {
          expect(p.channels, contains(e.key), reason: '${p.id} ${c.name}');
          expect(e.value >> 24, 0xFF);
        }
      }
    }
  });

  test('every garment builds on every body type, within its budget', () {
    for (final body in bodies()) {
      for (final p in wardrobeParts) {
        final d = wearing(body, p);
        expect(d.validate(), isEmpty, reason: '${p.id} on $body');
        final spec = d.toSpec();
        final m = FacetModel.build(spec);
        expect(
          m.triangleCount,
          inInclusiveRange(FacetBudget.min, FacetBudget.full),
          reason: '${p.id} on $body',
        );
        expect(FacetParts.triangleCount(spec), m.triangleCount);
        final spent = FacetParts.spent(spec)[p.slot];
        if (spent != null) {
          expect(spent, lessThanOrEqualTo(p.budget!), reason: p.id);
        }
        for (final v in m.parts['body']!.mesh.positions) {
          expect(v.isFinite, isTrue);
        }
      }
    }
  });

  test('clothes are cut from the body: ease over its own form', () {
    for (final body in bodies()) {
      final form = FacetParts.body(body)!.form;
      final s = wardrobeOutfits.first.on(wearing(body, wardrobeParts.first));
      final spec = s.toSpec();
      // The torso runs from the crotch up to the neck, never inside the
      // bare body; the hem covers the tops of the legs.
      expect(spec.torso.first.y, closeTo(form.crotchY, 1e-9));
      for (var i = 1; i < spec.torso.length; i++) {
        final r = spec.torso[i];
        if (r.y > spec.hipsY && r.y < spec.shoulderY - 0.02) {
          expect(r.w, greaterThan(form.outline(r.y).w), reason: '$body $i');
        }
      }
      final hem = spec.torso.reduce((a, b) => a.w > b.w ? a : b);
      expect(hem.w, greaterThanOrEqualTo(spec.legX + form.thighR));
      // The seat stays under the hem.
      final hemAt = spec.torso.indexOf(hem);
      expect(spec.torso[hemAt - 1].w, lessThan(hem.w));
      // Baggy legs are wider than the body's and reach over the shoe.
      expect(spec.leg[1].rx, greaterThan(form.thighR));
      expect(trousersCoverShoe(spec), isTrue, reason: body);
    }
    // Bigger bodies get bigger clothes from the same cut.
    double chest(String body) => wardrobeOutfits.first
        .on(_baseOf(body))
        .toSpec()
        .torso
        .map((r) => r.w)
        .reduce((a, b) => a > b ? a : b);
    expect(chest('lean'), greaterThan(chest('slim')));
  });

  test('shoes under long trousers leave out what is hidden', () {
    final covered = wardrobeOutfits.first.on(junoDesign).toSpec();
    final shown = junoDesign.copyWith(shoes: covered.shoePart).toSpec();
    expect(trousersCoverShoe(shown), isFalse);
    expect(
      FacetParts.spent(covered)[PartSlot.shoes]!,
      lessThan(FacetParts.spent(shown)[PartSlot.shoes]!),
    );
    expect(junoDesign.copyWith(shoes: covered.shoePart).validate(), isEmpty);
  });

  test('wardrobe and base-set parts mix on the body the old ones fit', () {
    for (final (d, body) in [
      (junoDesign, 'slim'),
      (keiDesign, 'lean'),
      (boDesign, 'kid'),
    ]) {
      for (final p in wardrobeParts) {
        final mixed = switch (p.slot) {
          PartSlot.top => d.copyWith(top: p.id),
          PartSlot.bottom => d.copyWith(bottom: p.id),
          _ => d.copyWith(shoes: p.id),
        };
        expect(mixed.validate(), isEmpty, reason: '${p.id} on $body');
        FacetModel.build(mixed.toSpec());
      }
    }
  });

  test('outfits dress anyone, and survive JSON', () {
    for (final o in wardrobeOutfits) {
      expect(chestPrint(o.print), isNotNull, reason: o.id);
      for (final base in [...facetBaseDesigns, CharacterDesign.random(7)]) {
        final d = o.on(base);
        expect(d.validate(), isEmpty, reason: '${o.id} on ${base.name}');
        expect(d.hair, base.hair);
        expect(d.colors[ColorChannel.skin], base.colors[ColorChannel.skin]);
        final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
        expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
        expect(back.print, o.print);
        final a = FacetModel.build(d.toSpec()),
            b = FacetModel.build(back.toSpec());
        expect(b.bodyPage, a.bodyPage);
        expect(
          b.parts['body']!.mesh.positions,
          a.parts['body']!.mesh.positions,
        );
      }
    }
    // A design without a print saves without one (old files are the same).
    expect(junoDesign.toJson().containsKey('print'), isFalse);
  });

  test('prints and colourways change the picture, not the mesh', () {
    final base = wardrobeOutfits.first.on(junoDesign);
    final a = FacetModel.build(base.toSpec());
    for (final pr in chestPrints) {
      if (pr.id == base.print) continue;
      final b = FacetModel.build(base.copyWith(print: pr.id).toSpec());
      expect(b.bodyPage, isNot(a.bodyPage), reason: pr.id);
      expect(b.parts['body']!.mesh.positions, a.parts['body']!.mesh.positions);
    }
    for (final p in wardrobeParts) {
      final pages = {
        for (final c in p.colorways)
          FacetModel.build(base.withColorway(c).toSpec()).bodyPage.join(','),
      };
      expect(pages.length, p.colorways.length, reason: p.id);
    }
  });

  test('a clothed design exports to .glb and loads back', () async {
    final model = FacetModel.build(
      wardrobeOutfits.first.on(keiDesign).toSpec(),
    );
    final glb = exportFacetGlb(model);
    final loaded = await loadGltfModel(glb, name: 'x');
    var tris = 0;
    loaded.node.visit(Matrix4.identity(), (n, _) {
      tris += n.mesh?.triangleCount ?? 0;
    });
    expect(tris, model.triangleCount);
  });
}
