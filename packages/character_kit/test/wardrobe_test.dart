// The wardrobe (WARDROBE_CATALOG.md): garments cut from a body's form, so
// one definition dresses every body type.
import 'dart:convert';

import 'package:character_kit/facet.dart';

import 'dart:typed_data';

import 'package:character_kit/src/facet/body.dart' show buildTorso;
import 'package:character_kit/src/facet/wardrobe/tee.dart';
import 'package:character_kit/src/facet/wardrobe/track_jacket.dart';
import 'package:engine3d/engine3d.dart'
    show Matrix4, Quaternion, Vector3, loadGltfModel, updateSkins;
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
      PartSlot.top when part is TopPart && part.isOuter => d.copyWith(
        outer: part.id,
      ),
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
          expect(
            spent,
            lessThanOrEqualTo(
              p.budget! + (d.outer == null ? 0 : FacetBudget.shell),
            ),
            reason: p.id,
          );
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
      final s = wearing(body, wardrobeParts.first);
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
          // (Zipped: the base set's tops cannot go under a jacket.)
          PartSlot.top when p is TopPart && p.isOuter => d.copyWith(
            outer: p.id,
            outerOpen: false,
          ),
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
      final worn = wardrobeOutfit('crew_track')!.on(junoDesign);
      final pages = {
        for (final c in p.colorways)
          FacetModel.build(worn.withColorway(c).toSpec()).bodyPage.join(','),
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

  group('layers: a jacket over a top', () {
    final open = wardrobeOutfit('crew_track')!.on(junoDesign);
    final zipped = wardrobeOutfit('crew_track_zipped')!.on(junoDesign);

    test('open, it is a shell clear of the top, with its own sleeves', () {
      for (final body in bodies()) {
        final d = wearing(body, jacketTrackStripe);
        expect(d.outer, jacketTrackStripe.id);
        expect(d.validate(), isEmpty, reason: body);
        final spec = d.toSpec();
        final form = FacetParts.body(body)!.form;
        final cut = jacketTrackStripe.fit!(form);
        expect(spec.outerPart, jacketTrackStripe.id);
        expect(spec.outer.length, cut.torso.length);
        // The torso under it is still the tee's; the arms are the jacket's.
        expect(spec.topPart, teeBoxyOversized.id);
        expect(spec.arm.map((r) => r.rx), cut.arm.map((r) => r.rx));
        // Everywhere the shell stands off the top (never inside it).
        final gap = 0.03 * form.unit;
        for (final r in spec.outer) {
          for (var i = 0; i + 1 < spec.torso.length; i++) {
            final a = spec.torso[i], c = spec.torso[i + 1];
            if (r.y < a.y || r.y > c.y || c.y - a.y < 1e-6) continue;
            final t = (r.y - a.y) / (c.y - a.y);
            expect(
              r.w,
              greaterThanOrEqualTo(a.w + (c.w - a.w) * t + gap - 1e-9),
              reason: '$body at ${r.y}',
            );
            expect(
              r.front,
              greaterThanOrEqualTo(
                a.front + (c.front - a.front) * t + gap - 1e-9,
              ),
            );
          }
        }
        // Under the shell the top has a ring at each of the shell's
        // levels (they bend alike), and none of its own between them.
        final hemY = spec.outer.first.y;
        final under = [
          for (final r in spec.torso)
            if (r.y >= hemY - 1e-9 && r != spec.torso.last) r.y,
        ];
        expect(under, isNotEmpty);
        for (final y in under) {
          expect(
            spec.outer.any((r) => (r.y - y).abs() < 1e-9),
            isTrue,
            reason: '$body: a ring of the top at $y',
          );
        }
        for (var i = 1; i < spec.torso.length; i++) {
          if (spec.torso[i].y < hemY) continue;
          expect(
            spec.torso[i].y - spec.torso[i - 1].y,
            greaterThan(0.012),
            reason: '$body: no false hems',
          );
        }
        // The top hangs out below the jacket's hem.
        expect(spec.torso.any((r) => r.y < spec.outer.first.y), isTrue);
        final m = FacetModel.build(spec);
        expect(
          m.parts['outer']!.mesh.triangleCount,
          (cut.torso.length - 1) * 20,
        );
        expect(
          m.parts['outer']!.mesh.triangleCount,
          lessThanOrEqualTo(FacetBudget.shell),
        );
        expect(m.triangleCount, lessThanOrEqualTo(FacetBudget.full));
      }
    });

    test('what the jacket covers of the top is not built', () {
      final tee = open.withoutOuter.toSpec(), layered = open.toSpec();
      int torso(FacetSpec s) {
        final b = FacetBuilder(Tex.page.toDouble());
        buildTorso(b, s);
        return b.triangleCount;
      }

      expect(torso(layered), lessThan(torso(tee) - 20));
      // Above the jacket's hem it is a piece of its own: the front only.
      final m = FacetModel.build(layered);
      final bands = layered.torso.where((r) => r.y >= layered.outer.first.y);
      expect(m.parts['under']!.mesh.triangleCount, (bands.length - 1) * 6 + 6);
      expect(FacetModel.build(tee).parts.containsKey('under'), isFalse);
    });

    test('what is under the shell is drawn before it and the body', () async {
      final c = await buildFacet(open.toSpec());
      double bias(String part) =>
          c.root.children.firstWhere((n) => n.name == 'skin:$part').depthBias;
      // The covered part of the top always loses to the jacket and its
      // sleeves (which sort together, as a zipped jacket's do).
      expect(bias('under'), lessThan(bias('body')));
      expect(bias('outer'), bias('body'));
      expect(bias('outer'), lessThan(bias('hair')));
      final shell = c.root.children.firstWhere((n) => n.name == 'skin:outer');
      expect(shell.material!.doubleSided, isTrue);
      // It follows the skeleton: bending the spine moves it.
      final before = Float32List.fromList(shell.mesh!.positions);
      c.joints['spine']!.rotation = Quaternion.axisAngle(Vector3(1, 0, 0), 0.5);
      updateSkins(c.root);
      expect(shell.mesh!.positions, isNot(before));
      c.dispose();
    });

    test('zipped, it is the whole top: no shell, nothing of the tee', () {
      expect(zipped.validate(), isEmpty);
      final spec = zipped.toSpec();
      expect(spec.outerPart, isNull);
      expect(spec.outer, isEmpty);
      expect(spec.topPart, jacketTrackStripe.id);
      final m = FacetModel.build(spec);
      expect(m.parts.containsKey('outer'), isFalse);
      // The tee's colour and print change nothing.
      final other = zipped.copyWith(
        print: 'pixelGhost',
        colors: {...zipped.colors, ColorChannel.top: 0xFF112233},
      );
      expect(FacetModel.build(other.toSpec()).bodyPage, m.bodyPage);
      // Open and zipped are different models of the same design.
      expect(FacetModel.build(open.toSpec()).bodyPage, isNot(m.bodyPage));
      expect(
        FacetParts.spent(spec)[PartSlot.top]!,
        lessThanOrEqualTo(jacketTrackStripe.budget!),
      );
    });

    test('designs with outerwear survive JSON; old ones are unchanged', () {
      for (final d in [open, zipped]) {
        final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
        expect(back.outer, d.outer);
        expect(back.outerOpen, d.outerOpen);
        expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      }
      expect(junoDesign.toJson().containsKey('outer'), isFalse);
      expect(junoDesign.toJson().containsKey('outerOpen'), isFalse);
      expect(open.withoutOuter.outer, isNull);
      expect(open.withoutOuter.top, open.top);
    });

    test('validation: what can be outerwear, and what can go under it', () {
      expect(
        open.copyWith(outer: 'tee_boxy_oversized').validate().single,
        contains('cannot be worn over a top'),
      );
      expect(
        open.copyWith(outer: 'nope').validate().single,
        contains('No outerwear'),
      );
      // The base set's tops are measured whole: zipped over them is fine,
      // open is not.
      final legacy = junoDesign.copyWith(outer: jacketTrackStripe.id);
      expect(legacy.validate().single, contains('under a jacket'));
      expect(legacy.copyWith(outerOpen: false).validate(), isEmpty);
    });

    test('a layered design exports to .glb with its shell', () async {
      final model = FacetModel.build(open.toSpec());
      final loaded = await loadGltfModel(exportFacetGlb(model), name: 'x');
      var tris = 0;
      loaded.node.visit(Matrix4.identity(), (n, _) {
        tris += n.mesh?.triangleCount ?? 0;
      });
      expect(tris, model.triangleCount);
    });
  });
}
