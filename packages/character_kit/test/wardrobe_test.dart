// The wardrobe (WARDROBE_CATALOG.md): garments cut from a body's form, so
// one definition dresses every body type.
import 'dart:convert';

import 'package:character_kit/facet.dart';

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/src/facet/accessories.dart' show chestSurface;
import 'package:character_kit/src/facet/body.dart' show buildTorso;
import 'package:character_kit/src/facet/wardrobe/boots.dart';
import 'package:character_kit/src/facet/wardrobe/chain.dart';
import 'package:character_kit/src/facet/wardrobe/fun_hats.dart';
import 'package:character_kit/src/facet/wardrobe/socks.dart';
import 'package:character_kit/src/facet/wardrobe/tee.dart';
import 'package:character_kit/src/facet/wardrobe/track_jacket.dart';
import 'package:character_kit/src/facet/wardrobe/windbreaker.dart';
import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;
import 'package:engine3d/engine3d.dart'
    show Matrix4, Node, Quaternion, Vector3, loadGltfModel, updateSkins;
import 'package:flutter_test/flutter_test.dart';

CharacterDesign _baseOf(String body) =>
    facetBaseDesigns.firstWhere((d) => d.body == body);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('big prints', bigPrintTests);
  group('jerseys', jerseyTests);
  group('hockey, pale cloth, the parody pack', p3Tests);
  group('sweats', sweatsTests);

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
      PartSlot.socks => d.copyWith(socks: part.id),
      _ => d.copyWith(accessories: {part.slot: part.id}),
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
              p.budget! +
                  (d.outer == null ? 0 : FacetBudget.shell) +
                  // (A jersey's name and number are a panel cut into it.)
                  (p.slot == PartSlot.top &&
                          printPanels(spec) &&
                          backArtOf(spec) != null
                      ? FacetBudget.backPrint
                      : 0),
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
          PartSlot.shoes => d.copyWith(shoes: p.id),
          PartSlot.socks => d.copyWith(socks: p.id),
          _ => d.copyWith(accessories: {p.slot: p.id}),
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
      // (Worn where it shows: socks under shorts, the windbreaker open.)
      final worn = switch (p.id) {
        'socks_crew_white' => junoDesign.copyWith(socks: p.id),
        'jacket_windbreaker_colourblock' => wardrobeOutfit(
          'windbreaker_jeans',
        )!.on(junoDesign),
        'shoe_work_boot_timber' => junoDesign.copyWith(shoes: p.id),
        // (Bottoms are worn: some colourways change only their trim.)
        _ when p is BottomPart => wardrobeOutfit(
          'crew_track_snapback',
        )!.on(junoDesign).copyWith(bottom: p.id),
        _ => wardrobeOutfit('crew_track_snapback')!.on(junoDesign),
      };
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

  group('accessories: hats and a chain', () {
    // (Hats proper: what the hair is pressed down under.)
    final hats = [
      for (final p in wardrobeParts)
        if (p is AccessoryPart && p.slot == PartSlot.head && p.hatLine != null)
          p,
    ];
    final hairs = [for (final h in FacetParts.inSlot(PartSlot.hair)) h.id];

    test('they are registered in their slots; hats say where they sit', () {
      expect(
        hats.map((h) => h.id),
        containsAll([
          'hat_bucket_soft',
          'hat_snapback_flat',
          'hat_snapback_flat_back',
          'hat_beanie_cuff',
          'hat_propeller_beanie',
          'hat_top',
          'hat_dunce_cone',
        ]),
      );
      for (final h in hats) {
        expect(h.hatLine, isNotNull, reason: h.id);
        expect(FacetParts.find(PartSlot.head, h.id), same(h));
      }
      expect(
        FacetParts.find(PartSlot.neck, 'neck_gold_medallion'),
        same(neckGoldMedallion),
      );
      expect(neckGoldMedallion.hatLine, isNull);
    });

    test('every hat goes over every hair, on every body', () {
      for (final base in facetBaseDesigns) {
        for (final hair in hairs) {
          for (final hat in hats) {
            final d = wardrobeOutfits.first
                .on(base)
                .copyWith(hair: hair, accessories: {PartSlot.head: hat.id});
            final why = '${hat.id} over $hair on ${base.name}';
            expect(d.validate(), isEmpty, reason: why);
            final spec = d.toSpec();
            final m = FacetModel.build(spec);
            // The hat piece is the accessory alone (a hair style's own hat
            // is left off), within its budget.
            final own = FacetBuilder(Tex.page.toDouble());
            hat.build?.call(own, spec);
            expect(m.parts['hat']?.mesh.triangleCount ?? 0, own.triangleCount);
            expect(
              FacetParts.spent(spec)[PartSlot.head]!,
              lessThanOrEqualTo(hat.budget!),
            );
            expect(FacetParts.triangleCount(spec), m.triangleCount);
            // No hair stands above the hat's edge: it is all under it.
            final line = hat.hatLine!, hh = spec.head.height;
            final hairMesh = m.parts['hair']!.mesh.positions;
            for (var i = 0; i < hairMesh.length; i += 3) {
              final edge =
                  spec.chinY + line.y * hh + line.tilt * hairMesh[i + 2];
              expect(hairMesh[i + 1], lessThan(edge), reason: why);
            }
            // The same hair without the hat stands as high or higher.
            final bare = FacetModel.build(d.copyWith(accessories: {}).toSpec());
            double top(FacetModel x) {
              var y = -1.0;
              final p = x.parts['hair']!.mesh.positions;
              for (var i = 1; i < p.length; i += 3) {
                if (p[i] > y) y = p[i];
              }
              return y;
            }

            expect(top(bare), greaterThanOrEqualTo(top(m)), reason: why);
            expect(
              bare.parts['hair']!.mesh.triangleCount,
              m.parts['hair']!.mesh.triangleCount,
            );
          }
        }
      }
    });

    test('a snapback worn backwards has its peak behind', () {
      double reach(String id, double sign) {
        final spec = junoDesign
            .copyWith(accessories: {PartSlot.head: id})
            .toSpec();
        final p = FacetModel.build(spec).parts['hat']!.mesh.positions;
        var far = 0.0;
        for (var i = 2; i < p.length; i += 3) {
          if (p[i] * sign > far) far = p[i] * sign;
        }
        return far;
      }

      final hh = juno.head.height;
      expect(reach('hat_snapback_flat', 1), greaterThan(0.7 * hh));
      expect(reach('hat_snapback_flat', -1), lessThan(0.62 * hh));
      expect(reach('hat_snapback_flat_back', -1), greaterThan(0.8 * hh));
      expect(reach('hat_snapback_flat_back', 1), lessThan(0.52 * hh));
    });

    test('the chain lies on whatever the torso wears', () {
      for (final look in ['bucket_tee', 'crew_track_snapback']) {
        for (final base in facetBaseDesigns) {
          for (final open in [true, false]) {
            final d = wardrobeOutfit(look)!.on(base).copyWith(outerOpen: open);
            expect(d.validate(), isEmpty);
            final spec = d.toSpec();
            final b = FacetBuilder(Tex.page.toDouble());
            neckGoldMedallion.build!(b, spec);
            expect(
              b.triangleCount,
              lessThanOrEqualTo(neckGoldMedallion.budget!),
            );
            final p = b.build().mesh.positions;
            var onChest = 0;
            for (var i = 0; i < p.length; i += 3) {
              // (Its two ends sit on the shoulders, beside the neck.)
              if (p[i + 1] > spec.neckY) continue;
              onChest++;
              expect(
                p[i + 2],
                greaterThan(chestSurface(spec, p[i], p[i + 1]) + 0.005),
                reason: '$look on ${base.name}, open $open',
              );
            }
            expect(onChest, greaterThan(12));
          }
        }
      }
    });

    test(
      'they follow their joints: a hat the head, a chain the chest',
      () async {
        final c = await buildFacet(
          wardrobeOutfit('crew_track_snapback')!.on(junoDesign).toSpec(),
        );
        Node piece(String n) =>
            c.root.children.firstWhere((x) => x.name == 'skin:$n');
        updateSkins(c.root);
        final hat0 = Float32List.fromList(piece('hat').mesh!.positions);
        final acc0 = Float32List.fromList(piece('acc').mesh!.positions);
        c.joints['head']!.rotation = Quaternion.axisAngle(
          Vector3(0, 1, 0),
          0.6,
        );
        updateSkins(c.root);
        expect(piece('hat').mesh!.positions, isNot(hat0));
        expect(piece('acc').mesh!.positions, acc0);
        c.joints['chest']!.rotation = Quaternion.axisAngle(
          Vector3(1, 0, 0),
          0.4,
        );
        updateSkins(c.root);
        expect(piece('acc').mesh!.positions, isNot(acc0));
        // Drawn over what they lie on.
        expect(piece('acc').depthBias, greaterThan(piece('body').depthBias));
        expect(piece('hat').depthBias, greaterThan(piece('hair').depthBias));
        c.dispose();
      },
    );

    test('designs with accessories survive JSON and export to .glb', () async {
      final d = wardrobeOutfit('crew_track_snapback')!.on(keiDesign);
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
      expect(back.accessories, d.accessories);
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      final model = FacetModel.build(back.toSpec());
      expect(model.parts.keys, containsAll(['hat', 'acc', 'outer', 'under']));
      final loaded = await loadGltfModel(exportFacetGlb(model), name: 'x');
      var tris = 0;
      loaded.node.visit(Matrix4.identity(), (n, _) {
        tris += n.mesh?.triangleCount ?? 0;
      });
      expect(tris, model.triangleCount);
      expect(model.triangleCount, lessThanOrEqualTo(FacetBudget.full));
      // Nothing worn: no pieces for it.
      expect(FacetModel.build(juno).parts.containsKey('acc'), isFalse);
      expect(
        junoDesign.copyWith(accessories: {PartSlot.neck: 'nope'}).validate(),
        isNotEmpty,
      );
    });
  });

  test('skate shoes: seven cuts from one last, five colours each', () {
    int spent(CharacterDesign d) =>
        FacetParts.spent(d.toSpec())[PartSlot.shoes]!;
    expect(skateShoes.map((p) => p.id), [
      'shoe_skate_puffy',
      'shoe_grind_plate',
      'shoe_heel_wheel',
      'shoe_skate_suede_low',
      'shoe_skate_mid',
      'shoe_runner_chunky_2k',
      'shoe_platform_hi_quilted',
    ]);
    for (final p in skateShoes) {
      expect(wardrobeParts, contains(p));
      expect(p.channels, containsAll(ColorChannel.shoeTrim), reason: p.id);
      expect(p.colorways, hasLength(4), reason: p.id);
      for (final base in facetBaseDesigns) {
        final bare = base.copyWith(shoes: p.id);
        final jeans = wardrobeOutfit('tee_and_jeans')!
            .on(base)
            .copyWith(shoes: p.id);
        expect(bare.validate(), isEmpty, reason: p.id);
        expect(jeans.validate(), isEmpty, reason: p.id);
        // Under baggy jeans: the sole and the toe only.
        expect(trousersCoverShoe(jeans.toSpec()), isTrue);
        // (Bare legs for Juno; Kei's own trousers cover as much.)
        expect(
          spent(jeans),
          base == junoDesign
              ? lessThan(spent(bare))
              : lessThanOrEqualTo(spent(bare)),
          reason: p.id,
        );
        expect(spent(bare), lessThanOrEqualTo(p.budget!), reason: p.id);
        expect(spent(bare), greaterThanOrEqualTo(70), reason: p.id);
      }
      // Each colourway is its own picture on bare legs; a panel, heel or
      // lace colour alone changes it, and they survive JSON.
      final pages = <String>{};
      for (final c in p.colorways) {
        final d = junoDesign.copyWith(shoes: p.id).withColorway(c);
        pages.add(FacetModel.build(d.toSpec()).bodyPage.join(','));
        for (final ch in ColorChannel.shoeTrim) {
          final other = d.copyWith(colors: {...d.colors, ch: 0xFF00FF7F});
          expect(
            FacetModel.build(other.toSpec()).bodyPage,
            isNot(FacetModel.build(d.toSpec()).bodyPage),
            reason: '${p.id} $ch',
          );
        }
        final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
        expect(
          FacetModel.build(back.toSpec()).bodyPage,
          FacetModel.build(d.toSpec()).bodyPage,
        );
      }
      expect(pages, hasLength(4), reason: p.id);
    }
    // A shaft stands taller than a low shoe; the platform is the
    // thickest sole; the wheel is twenty triangles a shoe.
    FacetSpec on(String id) => junoDesign.copyWith(shoes: id).toSpec();
    expect(
      on('shoe_skate_mid').shoeH,
      greaterThan(on('shoe_skate_suede_low').shoeH * 1.3),
    );
    for (final p in skateShoes) {
      expect(
        on('shoe_platform_hi_quilted').soleH,
        greaterThanOrEqualTo(on(p.id).soleH),
      );
    }
    final wheels = junoDesign.copyWith(shoes: 'shoe_heel_wheel');
    expect(spent(wheels), 152 + 40);
    // The wheel stands on the floor, under a heel that is clear of it.
    final b = FacetBuilder(Tex.page.toDouble());
    skateShoes[2].build!(b, wheels.toSpec(), 1);
    final pos = b.build().mesh.positions;
    var low = 1.0;
    for (var i = 1; i < pos.length; i += 3) {
      if (pos[i] < low) low = pos[i];
    }
    expect(low, closeTo(0, 1e-6));
    // Without their own colours set they still paint (defaults).
    expect(
      junoDesign.copyWith(shoes: 'shoe_grind_plate').toSpec().palette.gear,
      isEmpty,
    );
  });

  group('batch 4: windbreaker, boots, socks', () {
    int shoes(CharacterDesign d) =>
        FacetParts.spent(d.toSpec())[PartSlot.shoes]!;

    test('the windbreaker has its hood, zipped and open', () {
      for (final base in facetBaseDesigns) {
        final open = wardrobeOutfit('windbreaker_jeans')!.on(base);
        final zipped = open.copyWith(outerOpen: false);
        expect(open.validate(), isEmpty, reason: base.name);
        expect(zipped.validate(), isEmpty, reason: base.name);
        final hood = FacetBuilder(Tex.page.toDouble());
        jacketWindbreakerColourblock.buildExtra!(hood, zipped.toSpec());
        expect(hood.triangleCount, inInclusiveRange(16, 30));
        // Open: with the shell. Zipped: with the body.
        final o = FacetModel.build(open.toSpec());
        expect(
          o.parts['outer']!.mesh.triangleCount,
          (o.spec.outer.length - 1) * 20 + hood.triangleCount,
        );
        final z = FacetModel.build(zipped.toSpec());
        expect(z.parts.containsKey('outer'), isFalse);
        expect(FacetParts.triangleCount(z.spec), z.triangleCount);
        expect(FacetParts.triangleCount(o.spec), o.triangleCount);
        // It sits behind the neck, on the back.
        final b = hood.build().mesh.positions;
        for (var i = 0; i < b.length; i += 3) {
          expect(b[i + 2], lessThan(0.02), reason: base.name);
          expect(b[i + 1], greaterThan(z.spec.chestY));
        }
      }
    });

    test('boots build what shows: all, the foot, or the toe', () {
      final bare = junoDesign.copyWith(shoes: 'shoe_work_boot_timber');
      final track = wardrobeOutfit('windbreaker_track')!.on(junoDesign);
      final jeans = wardrobeOutfit('windbreaker_jeans')!.on(junoDesign);
      for (final d in [bare, track, jeans]) {
        expect(d.validate(), isEmpty);
      }
      // Under shorts the whole boot; under track pants no shaft; under
      // baggy jeans the sole and toe.
      expect(shoes(bare), greaterThan(shoes(track)));
      expect(shoes(track), greaterThan(shoes(jeans)));
      expect(shoes(bare), lessThanOrEqualTo(shoeWorkBootTimber.budget!));
      // A boot stands taller than a sneaker.
      expect(
        bare.toSpec().shoeH,
        greaterThan(
          junoDesign
              .copyWith(shoes: 'shoe_sneaker_white_chunky')
              .toSpec()
              .shoeH,
        ),
      );
    });

    test('socks are a part of their own where they show', () {
      final shorts = junoDesign.copyWith(socks: 'socks_crew_white');
      expect(shorts.validate(), isEmpty);
      final spec = shorts.toSpec();
      expect(spec.sockPart, 'socks_crew_white');
      final n = FacetParts.spent(spec)[PartSlot.socks]!;
      expect(n, inInclusiveRange(24, socksCrewWhite.budget!));
      expect(
        FacetModel.build(spec).triangleCount,
        FacetModel.build(juno).triangleCount + n,
      );
      // The plain pair builds nothing; nor do socks under trousers.
      expect(FacetParts.spent(juno)[PartSlot.socks], 0);
      final jeans = wardrobeOutfits.first
          .on(junoDesign)
          .copyWith(socks: 'socks_crew_white');
      expect(jeans.validate(), isEmpty);
      expect(FacetParts.spent(jeans.toSpec())[PartSlot.socks], 0);
      // The colour is the sock channel's.
      final red = shorts.copyWith(
        colors: {...shorts.colors, ColorChannel.sock: 0xFFC62828},
      );
      expect(
        FacetModel.build(red.toSpec()).bodyPage,
        isNot(FacetModel.build(spec).bodyPage),
      );
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(shorts)));
      expect(back.socks, 'socks_crew_white');
    });
  });

  group('cloth and metal finishes', () {
    final look = wardrobeOutfit('windbreaker_jeans')!.on(junoDesign);
    final chain = wardrobeOutfit('crew_track_snapback')!.on(junoDesign);

    test('each part has its own default finish; a design can override', () {
      const expected = {
        'tee_boxy_oversized': FabricFinish.painted,
        'jeans_baggy_wide': FabricFinish.redraw,
        'shoe_sneaker_white_chunky': FabricFinish.redraw,
        'jacket_track_stripe': FabricFinish.redraw,
        'pants_track_sidestripe': FabricFinish.redraw,
        'jacket_windbreaker_colourblock': FabricFinish.photo,
        'shoe_work_boot_timber': FabricFinish.redraw,
        'hat_beanie_cuff': FabricFinish.redraw,
        'hat_bucket_soft': FabricFinish.painted,
        'neck_gold_medallion': FabricFinish.painted,
      };
      for (final e in expected.entries) {
        final part = wardrobeParts.firstWhere((p) => p.id == e.key);
        expect(part.defaultFinish, e.value, reason: e.key);
      }
      // The base set's own parts are painted, as ever.
      for (final slot in [PartSlot.top, PartSlot.bottom, PartSlot.shoes]) {
        for (final p in FacetParts.inSlot(slot)) {
          if (!wardrobeParts.contains(p)) {
            expect(p.defaultFinish, FabricFinish.painted, reason: p.id);
          }
        }
      }
      expect(junoDesign.toSpec().finishes, isEmpty);
      // Nothing chosen: every slot takes its part's own.
      expect(look.finishes, isEmpty);
      expect(look.toJson().containsKey('finishes'), isFalse);
      expect(look.finishIn('outer'), FabricFinish.photo);
      expect(look.finishIn('bottom'), FabricFinish.redraw);
      expect(look.finishIn('top'), FabricFinish.painted);
      expect(look.toSpec().finishes, {
        'outer': 'photo',
        'bottom': 'redraw',
        'shoes': 'redraw',
        'head': 'redraw',
      });
      // A choice wins over the default, painted included.
      final chosen = look.copyWith(
        finishes: {'bottom': FabricFinish.painted, 'top': FabricFinish.photo},
      );
      expect(chosen.finishIn('bottom'), FabricFinish.painted);
      expect(chosen.toSpec().finishes['bottom'], isNull);
      expect(chosen.toSpec().finishes['top'], 'photo');
      expect(chosen.toSpec().finishes['outer'], 'photo');
      expect(look.withFinish(FabricFinish.painted).toSpec().finishes, isEmpty);
    });

    test('photo and redraw change the pictures, never the mesh', () {
      for (final d in [look, chain]) {
        final painted = FacetModel.build(
          d.withFinish(FabricFinish.painted).toSpec(),
        );
        final photo = FacetModel.build(
          d.withFinish(FabricFinish.photo).toSpec(),
        );
        final redraw = FacetModel.build(
          d.withFinish(FabricFinish.redraw).toSpec(),
        );
        expect(photo.bodyPage, isNot(painted.bodyPage));
        expect(redraw.bodyPage, isNot(painted.bodyPage));
        expect(redraw.bodyPage, isNot(photo.bodyPage));
        for (final m in [photo, redraw]) {
          expect(m.triangleCount, painted.triangleCount);
          expect(
            m.parts['body']!.mesh.positions,
            painted.parts['body']!.mesh.positions,
          );
          expect(m.parts['body']!.mesh.uvs, painted.parts['body']!.mesh.uvs);
          // The same page, the same size: tiles take no room of their own.
          expect(m.bodyPage.length, painted.bodyPage.length);
        }
      }
    });

    test('a finish goes on one slot at a time', () {
      final all = look.withFinish(FabricFinish.painted);
      final painted = FacetModel.build(all.toSpec()).bodyPage;
      final seen = <String>{};
      for (final slot in ['top', 'outer', 'bottom', 'shoes', 'head']) {
        final page = FacetModel.build(
          all
              .copyWith(finishes: {...all.finishes, slot: FabricFinish.photo})
              .toSpec(),
        ).bodyPage;
        expect(page, isNot(painted), reason: slot);
        expect(seen.add(page.join(',')), isTrue, reason: slot);
      }
      final plain = chain.withFinish(FabricFinish.painted);
      final neck = FacetModel.build(
        plain
            .copyWith(
              finishes: {...plain.finishes, 'neck': FabricFinish.redraw},
            )
            .toSpec(),
      );
      expect(neck.bodyPage, isNot(FacetModel.build(plain.toSpec()).bodyPage));
      expect(
        look.copyWith(finishes: {'hair': FabricFinish.photo}).validate().single,
        contains('No finish for "hair"'),
      );
    });

    test('cloth is coloured from the channels: colourways still work', () {
      for (final f in [FabricFinish.photo, FabricFinish.redraw]) {
        final d = look.withFinish(f);
        expect(d.validate(), isEmpty);
        for (final p in wardrobeParts.whereType<BottomPart>()) {
          final pages = {
            for (final c in p.colorways)
              FacetModel.build(
                d.copyWith(bottom: p.id).withColorway(c).toSpec(),
              ).bodyPage.join(','),
          };
          expect(pages.length, p.colorways.length, reason: '${p.id} $f');
        }
      }
    });

    test('finishes survive JSON; metals come from the nearest ramp', () {
      final d = look.copyWith(
        finishes: {'bottom': FabricFinish.redraw, 'outer': FabricFinish.photo},
      );
      final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
      expect(back.finishes, d.finishes);
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      expect(fabricMaterials, containsAll(['denim_blue', 'nylon_crinkle']));
      expect(metalLike(0xFFD8A83A).name, 'gold');
      expect(metalLike(0xFFC0C4CC).name, 'silver_chrome');
      expect(metalLike(0xFF3A3A40).name, 'gunmetal');
      final gold = metalLike(0xFFD8A83A);
      expect(gold.ramp.length, greaterThanOrEqualTo(4));
      expect(gold.medallion(8, 8), isNotNull);
      expect(gold.medallion(0, 0), isNull);
    });
  });

  group('fun hats and moving parts', () {
    CharacterDesign wearing(String hat, [CharacterDesign? on]) =>
        (on ?? junoDesign).copyWith(accessories: {PartSlot.head: hat});

    test('the fun hats are registered, with what moves on them', () {
      for (final (id, moving) in [
        ('hat_propeller_beanie', 1),
        ('hat_antennae', 2),
        ('hat_top', 0),
        ('hat_dunce_cone', 0),
        ('hat_hatter', 0),
        ('hat_fedora_band', 0),
        ('hat_wizard', 1),
        ('hat_ufo', 1),
        ('hat_halo', 1),
        ('hat_skull_cap', 0),
        ('hat_bandana_tied', 2),
        ('hat_beanie_cat_ears', 0),
        ('hat_rat_ears', 0),
        ('hat_crown_king', 0),
        ('hat_tiara_queen', 0),
        ('hat_cooking_pot', 0),
        ('hat_rice_cone', 0),
        ('hat_bow_big', 0),
        ('hat_horns', 0),
        ('hat_horns_ram', 0),
        ('hat_drinking', 0),
        ('hat_slime', 3),
        ('hat_squid', 6),
        ('hat_brain', 1),
      ]) {
        final part = FacetParts.find(PartSlot.head, id) as AccessoryPart;
        expect(wardrobeParts, contains(part));
        expect(part.colorways.length, greaterThanOrEqualTo(2), reason: id);
        for (final base in facetBaseDesigns) {
          final d = wearing(id, base);
          expect(d.validate(), isEmpty, reason: '$id on ${base.name}');
          final spec = d.toSpec();
          final m = FacetModel.build(spec);
          expect(m.movers.length, moving, reason: id);
          expect(FacetParts.moversOf(spec).length, moving);
          // Moving parts count toward the model and the hat's budget.
          expect(FacetParts.triangleCount(spec), m.triangleCount);
          expect(
            FacetParts.spent(spec)[PartSlot.head]!,
            lessThanOrEqualTo(part.budget!),
          );
          for (final (mover, mesh) in m.movers) {
            expect(mover.joint, FJ.head);
            expect(mesh.mesh.triangleCount, greaterThanOrEqualTo(2));
          }
        }
      }
      expect(FacetModel.build(juno).movers, isEmpty);
    });

    test('a band is not a hat: only hair that would come through it is '
        'tucked under; a halo touches none', () {
      final bare = FacetModel.build(junoDesign.toSpec());
      final halo = FacetModel.build(wearing('hat_halo').toSpec());
      expect(
        halo.parts['hair']!.mesh.positions,
        bare.parts['hair']!.mesh.positions,
      );
      for (final base in facetBaseDesigns) {
        for (final hair in ['bob', 'spikes', 'bucketHat']) {
          final d = wearing('hat_antennae', base).copyWith(hair: hair);
          final m = FacetModel.build(d.toSpec());
          final plain = FacetModel.build(d.copyWith(accessories: {}).toSpec());
          final a = m.parts['hair']!.mesh.positions,
              b = plain.parts['hair']!.mesh.positions;
          // Most of the hair is where it was (the fringe, the sides) ...
          var moved = 0;
          for (var i = 0; i < a.length; i += 3) {
            if ((a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() > 1e-6) {
              moved++;
            }
          }
          expect(moved, lessThan(a.length ~/ 3 * 0.6), reason: hair);
          // ... and none of it stands through the band: within the
          // band's width nothing is higher than the band's top.
          final hh = m.spec.head.height;
          final top = m.spec.chinY + (0.5 + 0.74) * hh;
          for (var i = 0; i < a.length; i += 3) {
            if ((a[i + 2] - 0.04 * hh).abs() < 0.1 * hh) {
              expect(a[i + 1], lessThanOrEqualTo(top), reason: hair);
            }
          }
        }
      }
      // Bo's hair comes with a hat of its own: it gives way.
      final bo = FacetModel.build(wearing('hat_antennae', boDesign).toSpec());
      final own = FacetBuilder(Tex.page.toDouble());
      hatAntennae.build!(own, bo.spec);
      expect(bo.parts['hat']!.mesh.triangleCount, own.triangleCount);
    });

    test('a propeller spins with the clock', () async {
      final c = await buildFacet(wearing('hat_propeller_beanie').toSpec());
      Node find(Node n, String name) {
        Node? out;
        n.visit(Matrix4.identity(), (x, _) {
          if (x.name == name) out = x;
        });
        return out!;
      }

      final prop = find(c.root, 'move:propeller');
      // It rides on the head.
      expect(c.joints['head']!.children, contains(prop));
      c.animate(0);
      final a = prop.rotation.clone();
      c.animate(0.1);
      final b = prop.rotation.clone();
      expect(
        (a.x - b.x).abs() + (a.y - b.y).abs() + (a.w - b.w).abs(),
        greaterThan(0.1),
      );
      // The same time gives the same turn; it turns about its own axis.
      c.animate(0);
      expect(prop.rotation.w, closeTo(a.w, 1e-9));
      expect(b.x.abs() + b.z.abs(), lessThan(1e-9));
      c.dispose();
    });

    test('antennae lag behind the head and swing back', () async {
      final c = await buildFacet(wearing('hat_antennae').toSpec());
      Node? left;
      c.root.visit(Matrix4.identity(), (n, _) {
        if (n.name == 'move:antennaL') left = n;
      });
      double bend() => 2 * math.acos(left!.rotation.w.abs().clamp(0.0, 1.0));
      var t = 0.0;
      void run(double seconds) {
        for (final end = t + seconds; t < end; t += 1 / 60) {
          c.animate(t);
        }
      }

      // Standing still: only a small idle sway.
      run(1);
      expect(bend(), lessThan(0.2));
      // The head snaps round: the antenna is left behind ...
      c.joints['head']!.rotation = Quaternion.axisAngle(Vector3(0, 0, 1), 0.6);
      run(1 / 30);
      final flung = bend();
      expect(flung, greaterThan(0.3));
      // ... and swings back to rest on the head's new slant.
      run(3);
      expect(bend(), lessThan(0.2));
      expect(bend(), lessThan(flung));
      // A jump in time starts it at rest again, without flying off.
      c.animate(100);
      expect(bend(), lessThan(0.2));
      for (final v in left!.rotation.storage) {
        expect(v.isFinite, isTrue);
      }
      c.dispose();
    });

    test('moving parts go into a .glb, at rest', () async {
      final model = FacetModel.build(wearing('hat_antennae').toSpec());
      expect(model.moversAtRest, isNotNull);
      final loaded = await loadGltfModel(exportFacetGlb(model), name: 'x');
      var tris = 0;
      loaded.node.visit(Matrix4.identity(), (n, _) {
        tris += n.mesh?.triangleCount ?? 0;
      });
      expect(tris, model.triangleCount);
    });
  });

  test("a hat's colours are its own: the clothes' accent is untouched", () {
    final base = wardrobeOutfit('tee_and_jeans')!.on(junoDesign);
    final plain = FacetModel.build(base.toSpec());
    for (final hat in wardrobeParts.whereType<AccessoryPart>()) {
      if (hat.slot != PartSlot.head && hat.slot != PartSlot.neck) continue;
      for (final way in hat.colorways) {
        expect(
          way.colors.keys,
          everyElement(
            isIn([
              ColorChannel.hat,
              ColorChannel.hatAccent,
              ColorChannel.hatTrim,
              ColorChannel.metal,
            ]),
          ),
          reason: '${hat.id} ${way.name}',
        );
      }
      for (final ch in hat.channels) {
        expect(
          [ColorChannel.accent, ColorChannel.trim],
          isNot(contains(ch)),
          reason: hat.id,
        );
      }
      // In any colourway the tee, its print and the sneakers stay as
      // they were: only the hat's own picture changes.
      final worn = base
          .copyWith(accessories: {hat.slot: hat.id})
          .withColorway(hat.colorways.last);
      final m = FacetModel.build(worn.toSpec());
      final n = m.pageSize;
      for (final r in [Tex.torso, Tex.shoe, Tex.arm, Tex.leg]) {
        for (var y = r.y.toInt(); y < r.y + r.h; y++) {
          for (var x = r.x.toInt(); x < r.x + r.w; x++) {
            expect(
              m.bodyPage[y * n + x],
              plain.bodyPage[y * n + x],
              reason: '${hat.id} at $x, $y',
            );
          }
        }
      }
    }
    // Not given its own, a hat's second colour is the clothes' accent
    // (the looks made before hats had their own keep theirs).
    final spec = base.toSpec();
    expect(spec.palette.hatAccent, spec.palette.accent);
    expect(
      base
          .copyWith(
            colors: {...base.colors, ColorChannel.hatAccent: 0xFF112233},
          )
          .toSpec()
          .palette
          .hatAccent,
      0xFF112233,
    );
  });
}

// Big prints (print panels).
void bigPrintTests() {
  CharacterDesign tee({String? print, String? back, String? outfit}) =>
      CharacterDesign.fromJson({
        ...wardrobeOutfit(outfit ?? 'tee_and_jeans')!.on(junoDesign).toJson()
          ..remove('print'),
        'print': ?print,
        'backPrint': ?back,
      });

  test('every big print is read, at both sizes', () {
    expect(printArtIds.length, greaterThanOrEqualTo(20));
    for (final id in printArtIds) {
      final a = printArt(id)!;
      expect(a.ps1.length, a.w * a.h, reason: id);
      expect(a.clean.length, a.w * a.h * 16, reason: id);
      expect(a.roles.length, a.palette.length, reason: id);
      expect(a.ps1.any((i) => i != 255), isTrue, reason: id);
      for (final i in [...a.ps1, ...a.clean]) {
        expect(i == 255 || i < a.palette.length, isTrue, reason: id);
      }
      expect((a.w, a.h), a.kind == 'back' ? (40, 24) : (32, 32), reason: id);
    }
    expect(printArt('ringedPlanet'), isNull);
    expect(printArt(null), isNull);
  });

  test('a chest print and a back print get pictures of their own', () {
    final plain = FacetModel.build(tee().toSpec());
    final d = tee(print: 'bubble_word', back: 'back_number_23');
    expect(d.validate(), isEmpty);
    final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
    expect(back.backPrint, 'back_number_23');
    final spec = d.toSpec();
    expect(printPanels(spec), isTrue);
    for (final look in FacetLook.values) {
      final m = FacetModel.build(spec, look);
      final p0 = FacetModel.build(tee().toSpec(), look);
      final k = look.textureScale, n = m.pageSize;
      int differ(int x0, int y0, int w, int h) {
        var c = 0;
        for (var y = y0 * k; y < (y0 + h) * k; y++) {
          for (var x = x0 * k; x < (x0 + w) * k; x++) {
            if (m.bodyPage[y * n + x] != p0.bodyPage[y * n + x]) c++;
          }
        }
        return c;
      }

      // The chest print's room, and the back print's two pieces.
      expect(differ(0, 88, 32, 32), greaterThan(300 * k * k));
      expect(differ(32, 104, 32, 24), greaterThan(100 * k * k));
      expect(differ(120, 40, 8, 24), greaterThan(40 * k * k));
      // The torso's own picture is as it was.
      expect(differ(0, 0, 64, 48), 0);
    }
    // The torso is cut, not covered: more facets, the same outline.
    final m = FacetModel.build(spec);
    expect(m.parts.keys, plain.parts.keys);
    expect(
      m.parts['body']!.mesh.triangleCount,
      greaterThan(plain.parts['body']!.mesh.triangleCount),
    );
    (double, double) span(FacetMesh f, int axis) {
      var lo = double.infinity, hi = -double.infinity;
      for (var i = axis; i < f.mesh.positions.length; i += 3) {
        lo = math.min(lo, f.mesh.positions[i]);
        hi = math.max(hi, f.mesh.positions[i]);
      }
      return (lo, hi);
    }

    for (final axis in [0, 1, 2]) {
      final (a0, a1) = span(m.parts['body']!, axis);
      final (b0, b1) = span(plain.parts['body']!, axis);
      expect(a0, closeTo(b0, 1e-6));
      expect(a1, closeTo(b1, 1e-6));
    }
    // Every texel the panel's facets use is inside the print's rooms or
    // the body's own pictures (never outside the page).
    for (final uv in m.parts['body']!.mesh.uvs) {
      expect(uv, inInclusiveRange(0, 1));
    }
  });

  test('writing reads the right way round, front and back', () {
    // A print with all its ink in its left half lands on the figure's
    // right on the chest, and on its left on the back.
    final spec = tee(print: 'bubble_word', back: 'back_number_23').toSpec();
    final m = FacetModel.build(spec);
    final mesh = m.parts['body']!.mesh;
    var frontLeft = 0.0, backLeft = 0.0, nf = 0, nb = 0;
    for (var i = 0; i < mesh.vertexCount; i++) {
      final u = mesh.uvs[i * 2] * 128, v = mesh.uvs[i * 2 + 1] * 128;
      final x = mesh.positions[i * 3];
      // (The picture's left edge.)
      if (v >= 88 && v <= 120 && u < 1) {
        frontLeft += x;
        nf++;
      }
      if (v >= 104 && u >= 32 && u < 33) {
        backLeft += x;
        nb++;
      }
    }
    expect(nf, greaterThan(0));
    expect(nb, greaterThan(0));
    expect(frontLeft / nf, lessThan(0));
    expect(backLeft / nb, greaterThan(0));
  });

  test('a painting of its own is a print, chest and back', () {
    final chest = PaintedArt(32, 32), backArt = PaintedArt(40, 24);
    for (var y = 4; y < 28; y++) {
      for (var x = 2; x < 14; x++) {
        chest.pixels[y * 32 + x] = 0xFFE02020;
      }
    }
    for (var i = 0; i < backArt.pixels.length; i += 3) {
      backArt.pixels[i] = 0xFF2040E0;
    }
    final d = tee(
      print: ownPrint,
      back: ownPrint,
    ).copyWith(art: {ownChestArt: chest, ownBackArt: backArt});
    expect(d.validate(), isEmpty);
    final again = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
    expect(again.art[ownChestArt]!.pixels, chest.pixels);
    expect(again.art[ownBackArt]!.pixels, backArt.pixels);
    final spec = again.toSpec();
    final f = frontArtOf(spec)!, b = backArtOf(spec)!;
    expect((f.w, f.h, f.kind), (32, 32, 'front'));
    expect((b.w, b.h, b.kind), (40, 24, 'back'));
    expect(f.palette, [0xFFE02020]);
    expect(f.ps1[10 * 32 + 5], 0);
    expect(f.ps1[10 * 32 + 20], 255);
    expect(f.clean.length, 32 * 32 * 16);
    // (The same painting: the same print, not made again.)
    expect(frontArtOf(spec), same(f));
    final plain = FacetModel.build(tee().toSpec());
    final m = FacetModel.build(spec);
    var changed = 0;
    for (var y = 88; y < 120; y++) {
      for (var x = 0; x < 32; x++) {
        if (m.bodyPage[y * 128 + x] != plain.bodyPage[y * 128 + x]) changed++;
      }
    }
    expect(changed, greaterThan(200));

    // Without a painting (or with a blank one) "own" shows no print.
    for (final none in [
      tee(print: ownPrint, back: ownPrint),
      tee(print: ownPrint).copyWith(art: {ownChestArt: PaintedArt(32, 32)}),
    ]) {
      expect(none.validate(), isEmpty);
      expect(frontArtOf(none.toSpec()), isNull);
      expect(backArtOf(none.toSpec()), isNull);
    }
    // A design without paintings saves without them (old files are the
    // same).
    expect(junoDesign.toJson().containsKey('art'), isFalse);
    // Too many colours: the commonest are kept.
    final busy = PaintedArt(32, 32);
    for (var i = 0; i < busy.pixels.length; i++) {
      busy.pixels[i] = 0xFF000000 | (i * 2654435761 & 0xFFFFFF);
    }
    final many = frontArtOf(
      tee(print: ownPrint).copyWith(art: {ownChestArt: busy}).toSpec(),
    )!;
    expect(many.palette.length, lessThanOrEqualTo(ownPrintColors));
  });

  test('socks of their own move the back print; a jacket takes its room', () {
    final socks = CharacterDesign.fromJson({
      ...tee(print: 'oops', back: 'monster_lineup_back').toJson(),
      'socks': 'socks_crew_white',
    });
    expect(socks.validate(), isEmpty);
    final a = FacetModel.build(socks.toSpec());
    final b = FacetModel.build(
      CharacterDesign.fromJson(socks.toJson()..remove('backPrint')).toSpec(),
    );
    // The socks' picture is the socks' own either way.
    for (var y = 104; y < 116; y++) {
      for (var x = 32; x < 48; x++) {
        expect(a.bodyPage[y * 128 + x], b.bodyPage[y * 128 + x]);
      }
    }
    expect(a.bodyPage, isNot(b.bodyPage));
    // Under an open jacket: no panels, the same mesh as with a small
    // print, the chest print painted into the torso picture.
    final open = tee(
      print: 'bubble_word',
      back: 'back_number_23',
      outfit: 'crew_track',
    );
    expect(open.validate(), isEmpty);
    expect(printPanels(open.toSpec()), isFalse);
    final o = FacetModel.build(open.toSpec());
    final p = FacetModel.build(tee(outfit: 'crew_track').toSpec());
    expect(o.parts['under']!.mesh.positions, p.parts['under']!.mesh.positions);
    expect(o.bodyPage, isNot(p.bodyPage));
    for (var y = 88; y < 128; y++) {
      for (var x = 0; x < 32; x++) {
        expect(o.bodyPage[y * 128 + x], p.bodyPage[y * 128 + x]);
      }
    }
  });
}

// Jerseys: a team on the chest, the wearer's name and number behind.
void jerseyTests() {
  String rows(PrintArt a) => [
    for (var y = 0; y < a.h; y++)
      [for (var x = 0; x < a.w; x++) a.ps1[y * a.w + x] == 0 ? '#' : '.']
          .join(),
  ].join('\n');

  test('a jersey has its wearer\'s name and number on the back', () {
    for (final base in facetBaseDesigns) {
      final d = wardrobeOutfit('jersey_comets')!.on(base);
      expect(d.validate(), isEmpty, reason: base.name);
      expect(d.backPrint, isNull);
      final spec = d.toSpec();
      expect(spec.backPrint, jerseyBack);
      final a = backArtOf(spec)!;
      expect((a.w, a.h, a.kind), (40, 24, 'back'));
      // Its own name, and the number its crest ends in.
      final same = backArtOf(
        d.copyWith(backName: base.name.toUpperCase(), number: '23').toSpec(),
      )!;
      expect(rows(a), rows(same));
      expect(
        rows(a),
        isNot(rows(backArtOf(d.copyWith(number: '7').toSpec())!)),
      );
      expect(
        rows(a),
        isNot(rows(backArtOf(d.copyWith(backName: 'ACE').toSpec())!)),
      );
      // The clean picture is the same design, four times finer.
      var on = 0;
      for (var i = 0; i < a.clean.length; i++) {
        if (a.clean[i] == 0) on++;
      }
      final lo = a.ps1.where((i) => i == 0).length;
      expect(on / 16, closeTo(lo, lo * 0.15));
    }
    final named = wardrobeOutfit('jersey_river_rats')!
        .on(keiDesign)
        .copyWith(backName: 'Maxwell', number: '4');
    final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(named)));
    expect((back.backName, back.number), ('Maxwell', '4'));
    expect(
      FacetModel.build(back.toSpec()).bodyPage,
      FacetModel.build(named.toSpec()).bodyPage,
    );
    // Old designs save as they did.
    expect(junoDesign.toJson().keys, isNot(contains('backName')));
  });

  test('names fit: bold when short, plain when long, cut at the edge', () {
    FacetSpec named(String n) =>
        wardrobeOutfit('jersey_comets')!
            .on(junoDesign)
            .copyWith(backName: n)
            .toSpec();
    int width(String n) {
      final a = backArtOf(named(n))!;
      var lo = a.w, hi = 0;
      // (The name's rows only.)
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < a.w; x++) {
          if (a.ps1[y * a.w + x] == 0) {
            lo = math.min(lo, x);
            hi = math.max(hi, x + 1);
          }
        }
      }
      return hi - lo;
    }

    expect(width('BO'), 11);
    expect(width('JUNO'), 23);
    expect(width('MAXWELL'), lessThanOrEqualTo(40));
    expect(width('BARTHOLOMEW'), lessThanOrEqualTo(40));
    expect(width('BARTHOLOMEW'), width('BARTHOLO'));
    // Small letters and odd signs are read as capitals, or left out.
    expect(
      rows(backArtOf(named('j.u-n_o'))!),
      isNot(rows(backArtOf(named(''))!)),
    );
    expect(backArtOf(named('')), isNotNull);
  });

  test('a team word is written on the chest, in one or two lines', () {
    final one = wardrobeOutfit('shooting_comets')!.on(junoDesign);
    final two = wardrobeOutfit('shooting_river_rats')!.on(keiDesign);
    for (final d in [one, two]) {
      expect(d.validate(), isEmpty);
      final a = frontArtOf(d.toSpec())!;
      expect((a.w, a.h), (32, 32));
      expect(a.ps1.where((i) => i == 0).length, greaterThan(60));
    }
    // (The shooting shirt has no name on its back unless asked for.)
    expect(backArtOf(one.toSpec()), isNull);
    expect(backArtOf(two.toSpec()), isNotNull);
    expect(two.toSpec().number, '7');
    // On pale cloth the letters are dark.
    final pale = one.copyWith(
      colors: {...one.colors, ColorChannel.top: 0xFFF4F2EA}
        ..remove(ColorChannel.topShade),
    );
    expect(
      frontArtOf(pale.toSpec())!.palette.first,
      isNot(frontArtOf(one.toSpec())!.palette.first),
    );
  });

  test('the tank is sleeveless; both dress every body', () {
    for (final id in ['jersey_basketball_tank', 'shirt_shooting_warmup']) {
      final part = FacetParts.top(id)!;
      expect(part.defaultFinish, FabricFinish.redraw);
      expect(part.colorways.length, greaterThanOrEqualTo(4));
      for (final base in [...facetBaseDesigns, CharacterDesign.random(11)]) {
        for (final cw in part.colorways) {
          final d = wardrobeOutfit('tee_and_jeans')!
              .on(base)
              .copyWith(top: id, print: 'crest_comets_23')
              .withColorway(cw);
          expect(d.validate(), isEmpty, reason: '$id on ${base.name}');
          FacetModel.build(d.toSpec());
        }
      }
    }
    // The tank's arm picture is skin from the shoulder down.
    final spec = wardrobeOutfit('jersey_comets')!.on(junoDesign).toSpec();
    final m = FacetModel.build(spec);
    final skin = spec.palette.skin;
    var bare = 0;
    for (var y = 50; y < 86; y++) {
      for (var x = 2; x < 30; x++) {
        final c = m.bodyPage[y * 128 + x];
        final dr = ((c >> 16) & 255) - ((skin >> 16) & 255);
        if (dr.abs() < 70 && ((c >> 16) & 255) > (c & 255)) bare++;
      }
    }
    expect(bare, greaterThan(36 * 28 * 0.9));
  });
}

void p3Tests() {
  test('the hockey jersey: long sleeves, a name and number behind', () {
    for (final id in ['jersey_walrus', 'jersey_walrus_navy']) {
      for (final base in [...facetBaseDesigns, CharacterDesign.random(5)]) {
        final d = wardrobeOutfit(id)!.on(base);
        expect(d.validate(), isEmpty, reason: '$id on ${base.name}');
        final spec = d.toSpec();
        expect(spec.backPrint, jerseyBack);
        expect(frontArtOf(spec)!.id, 'crest_walrus');
        // The sleeve reaches the wrist: wider than the bare arm there.
        final form = FacetParts.body(d.body)!.form;
        final low = spec.arm.where((r) => r.t > 1.5 && r.t < 1.9);
        expect(low, isNotEmpty);
        expect(low.first.rx, greaterThan(form.wristR * 1.5));
        FacetModel.build(spec);
      }
    }
    final part = FacetParts.top('jersey_hockey')!;
    expect(part.defaultFinish, FabricFinish.redraw);
    expect(part.colorways.length, greaterThanOrEqualTo(4));
  });

  test('white letters turn dark on pale cloth', () {
    final a = printArt('crest_comets_23')!;
    final white = a.roles.indexOf('k');
    expect(white, greaterThanOrEqualTo(0));
    expect(a.colorOn(white, 0xFF1B2452), a.palette[white]);
    final onWhite = a.colorOn(white, 0xFFF4F2EA);
    expect(onWhite, isNot(a.palette[white]));
    expect((onWhite >> 16) & 255, lessThan(80));
    // Plain inks never change.
    final ink = a.roles.indexOf('i');
    expect(a.colorOn(ink, 0xFFF4F2EA), a.palette[ink]);
  });

  test('Owner Art is a group of its own, worn on tees, hoodies, jackets', () {
    final ids = [
      ...printArtIds,
      ...allOverIds,
      ...sleevePrintIds,
    ].where(isOwnerArtPrint).toSet();
    expect(ids.length, greaterThan(50));
    expect(allOverIds.where(isOwnerArtPrint).length, 8);
    expect(sleevePrintIds.where(isOwnerArtPrint).length, 6);
    for (final o in wardrobeOutfits) {
      for (final p in [o.print, o.backPrint, o.allOver, o.sleevePrint]) {
        expect(isOwnerArtPrint(p), isFalse, reason: o.id);
      }
    }
    final tops = <String>{}, outers = <String>{};
    for (final o in ownerArtOutfits) {
      expect(o.id, startsWith('owner_art_'));
      for (final p in [o.print, o.backPrint, o.allOver, o.sleevePrint]) {
        if (p != null) expect(ids, contains(p), reason: o.id);
      }
      tops.add(o.top);
      if (o.outer != null) outers.add(o.outer!);
      for (final who in [junoDesign, keiDesign, boDesign]) {
        final d = wardrobeOutfit(o.id)!.on(who);
        expect(d.validate(), isEmpty, reason: o.id);
        FacetModel.build(d.toSpec());
      }
    }
    expect(tops.length, 4);
    expect(outers.length, 2);
    // The hat and the mask.
    for (final (slot, id) in [
      (PartSlot.head, 'hat_bucket_x_eyes'),
      (PartSlot.face, 'mask_face_grin'),
    ]) {
      final part = FacetParts.find(slot, id) as AccessoryPart;
      expect(part.colorways.length, 4);
      expect(part.label, contains('Owner Art'));
    }
  });

  test('Street JP is a group of its own', () {
    final ids = [
      ...printArtIds,
      ...allOverIds,
      ...sleevePrintIds,
    ].where(isStreetJpPrint).toSet();
    expect(ids.length, 28);
    expect(allOverIds.where(isStreetJpPrint).length, 2);
    expect(sleevePrintIds.where(isStreetJpPrint).length, 2);
    for (final o in [...wardrobeOutfits, ...ownerArtOutfits]) {
      for (final p in [o.print, o.backPrint, o.allOver, o.sleevePrint]) {
        expect(isStreetJpPrint(p), isFalse, reason: o.id);
      }
    }
    final worn = <String>{};
    for (final o in streetJpOutfits) {
      expect(o.id, startsWith('street_jp_'));
      expect(o.label, contains('Street JP'));
      for (final p in [o.print, o.backPrint, o.allOver, o.sleevePrint]) {
        if (p == null) continue;
        expect(ids, contains(p), reason: o.id);
        worn.add(p);
      }
      for (final who in [junoDesign, keiDesign, boDesign]) {
        final d = wardrobeOutfit(o.id)!.on(who);
        expect(d.validate(), isEmpty, reason: o.id);
        FacetModel.build(d.toSpec());
      }
    }
    expect(worn, ids);
  });

  test('a jacket wears a mirrored back print on its own back', () {
    // Only prints that are the same either way round: an open jacket's
    // shell is one half and its mirror image.
    expect(printArt('owner_x_eyes_wide')!.mirrored, isTrue);
    expect(printArt('owner_marble_stare')!.mirrored, isTrue);
    expect(printArt('owner_stitch_skull_twins')!.mirrored, isTrue);
    expect(printArt('owner_spring_head_pet')!.mirrored, isFalse);
    expect(printArt('monster_lineup_back')!.mirrored, isFalse);
    final look = wardrobeOutfit('owner_art_wind_x_eyes')!.on(junoDesign);
    expect(jacketBackArtOf(look.toSpec()), isNotNull);
    expect(
      jacketBackArtOf(
        look.copyWith(backPrint: 'owner_spring_head_pet').toSpec(),
      ),
      isNull,
    );
    Uint32List page(CharacterDesign d) => FacetModel.build(d.toSpec()).bodyPage;
    final plain = wardrobeOutfit('track_heel_wheels')!.on(junoDesign);
    final printed = plain.copyWith(backPrint: 'owner_marble_stare');
    final other = plain.copyWith(backPrint: 'owner_spring_head_pet');
    expect(page(printed), isNot(page(plain)));
    expect(page(other), page(plain));
  });

  test('the parody pack is a group of its own', () {
    expect(parodyPrints.length, 8);
    for (final id in parodyPrints) {
      expect(isParodyPrint(id), isTrue);
      expect(printArt(id), isNotNull, reason: id);
    }
    // Every parody print is in the pack, and nothing else is.
    expect(printArtIds.where(isParodyPrint).toSet(), parodyPrints.toSet());
    expect(parodyOutfits.map((o) => o.print).toSet(), parodyPrints.toSet());
    for (final o in wardrobeOutfits) {
      expect(isParodyPrint(o.print), isFalse, reason: o.id);
      expect(isParodyPrint(o.backPrint), isFalse, reason: o.id);
    }
    for (final o in parodyOutfits) {
      final d = wardrobeOutfit(o.id)!.on(junoDesign);
      expect(d.validate(), isEmpty, reason: o.id);
      FacetModel.build(d.toSpec());
    }
  });
}

void sweatsTests() {
  test('the sweatshirt and the hoodie: long sleeves, ribs, a hood', () {
    for (final id in ['sweat_crewneck_raglan', 'hoodie_pullover_kangaroo']) {
      final part = FacetParts.top(id)!;
      expect(part.defaultFinish, FabricFinish.redraw);
      expect(part.prints, isNotNull);
      for (final base in [...facetBaseDesigns, CharacterDesign.random(9)]) {
        for (final cw in part.colorways) {
          final d = wardrobeOutfit('tee_and_jeans')!
              .on(base)
              .copyWith(
                top: id,
                print: 'slackr_logo',
                backPrint: 'slackr_skate_back',
              )
              .withColorway(cw);
          expect(d.validate(), isEmpty, reason: '$id on ${base.name}');
          final spec = d.toSpec();
          expect(spec.arm.last.t, 2);
          expect(
            spec.arm.where((r) => r.t > 1.5).first.rx,
            greaterThan(FacetParts.body(d.body)!.form.wristR * 1.4),
          );
          FacetModel.build(spec);
        }
      }
    }
    // The hood is built behind the neck, and only on the hoodie.
    double backMost(String top) {
      final m = FacetModel.build(
        wardrobeOutfit('tee_and_jeans')!
            .on(junoDesign)
            .copyWith(top: top)
            .toSpec(),
      );
      var z = 0.0;
      final p = m.parts['body']!.mesh.positions;
      final neck = juno.neckY;
      for (var i = 0; i < p.length; i += 3) {
        if (p[i + 1] > neck - 0.12 && p[i + 1] < neck + 0.05) {
          z = math.min(z, p[i + 2]);
        }
      }
      return z;
    }

    expect(
      backMost('hoodie_pullover_kangaroo'),
      lessThan(backMost('sweat_crewneck_raglan') - 0.03),
    );
    // The raglan's sleeves are the second colour, over the shoulders too.
    final two = wardrobeOutfit('sweat_raglan_grey')!.on(junoDesign).toSpec();
    final page = FacetModel.build(two).bodyPage;
    int near(int c, int want) =>
        (((c >> 16) & 255) - ((want >> 16) & 255)).abs() +
        (((c >> 8) & 255) - ((want >> 8) & 255)).abs() +
        ((c & 255) - (want & 255)).abs();
    // (Beside the collar at the side of the torso picture: sleeve cloth;
    // in the middle of the chest: the body's.)
    expect(near(page[8 * 128 + 12], two.palette.accent), lessThan(120));
    expect(near(page[16 * 128 + 28], two.palette.top), lessThan(120));
  });

  test('the rainforest prints have their sweatshirts', () {
    for (final id in ['sweat_rainforest_tree', 'sweat_rainforest_night']) {
      final d = wardrobeOutfit(id)!.on(keiDesign);
      expect(d.validate(), isEmpty, reason: id);
      FacetModel.build(d.toSpec());
    }
    for (final id in [
      'tee_select_fighter',
      'tee_no_rules',
      'tee_cyber',
      'tee_bonkos',
      'tee_city_corner',
      'tee_momo_sage',
      'tee_momo_pink',
      'tee_collage',
      'tee_iguana_bones',
      'tee_sunset_shark',
      'tee_tiger_face',
      'tee_frog_stack',
      'tee_jungle_cat',
      'tee_bird_grid',
      'tee_globe_trees',
      'tee_border_parrot',
      'tee_skull_distressed',
      'tee_dragons_tie_dye',
      'tee_skeleton_punk_cobalt',
      'tee_red_star_dents',
      'tee_butterfly_stencil_mint',
      'tee_firecracker_sky',
      'knit_praise_the_beat',
      'knit_dragon_crest_black',
    ]) {
      final d = wardrobeOutfit(id)!.on(boDesign);
      expect(d.validate(), isEmpty, reason: id);
      expect(frontArtOf(d.toSpec()), isNotNull, reason: id);
      FacetModel.build(d.toSpec());
    }
    expect(printArt('no_worries_back')!.kind, 'back');
  });

  test('the pocket long-sleeve tee: sleeves to the wrist, a pocket', () {
    final d = wardrobeOutfit('tee_long_pocket_charcoal')!.on(keiDesign);
    expect(d.validate(), isEmpty);
    final long = FacetModel.build(d.toSpec());
    final short = FacetModel.build(
      d.copyWith(top: 'tee_boxy_oversized').toSpec(),
    );
    // The arm's picture is cloth to the cuff (the short tee's is skin).
    int at(FacetModel m, int x, int y) => m.bodyPage[y * 128 + x];
    expect(at(long, 16, 48 + 30), isNot(at(short, 16, 48 + 30)));
    // The pocket is painted (and gives way to a chest print).
    final printed = FacetModel.build(d.copyWith(print: 'frog_stack').toSpec());
    var changed = 0;
    for (var y = 0; y < 48; y++) {
      for (var x = 0; x < 64; x++) {
        if (at(long, x, y) != at(printed, x, y)) changed++;
      }
    }
    expect(changed, inInclusiveRange(8, 80));
  });

  test('the chambray shirt: a collar, a pocket or the patches', () {
    for (final who in [junoDesign, keiDesign, boDesign]) {
      final plain = wardrobeOutfit('shirt_chambray_indigo')!.on(who);
      final patched = wardrobeOutfit('shirt_chambray_crash')!.on(who);
      expect(plain.validate(), isEmpty);
      expect(patched.validate(), isEmpty);
      expect(frontArtOf(patched.toSpec())!.id, 'crash_patches');
      // The collar is more than the rings: the tee has none.
      final shirt = FacetModel.build(plain.toSpec());
      final tee = FacetModel.build(
        plain.copyWith(top: 'tee_long_pocket').toSpec(),
      );
      expect(shirt.triangleCount - tee.triangleCount, 12);
      FacetModel.build(patched.toSpec());
    }
  });

  test('tee finishes: distressed and tie-dye change the cloth only', () {
    for (final id in [
      'tee_skull_distressed',
      'tee_dragons_tie_dye_lemon',
      'tee_long_tie_dye_aqua',
    ]) {
      final o = wardrobeOutfit(id)!;
      expect(Treatment.all, contains(o.treatment));
      final d = o.on(keiDesign);
      expect(d.validate(), isEmpty, reason: id);
      expect(CharacterDesign.fromJson(d.toJson()).treatment, o.treatment);
      final m = FacetModel.build(d.toSpec());
      final plain = FacetModel.build(
        CharacterDesign.fromJson(d.toJson()..remove('treatment')).toSpec(),
      );
      expect(m.triangleCount, plain.triangleCount);
      var torso = 0, arm = 0;
      for (var y = 0; y < 88; y++) {
        for (var x = 0; x < 64; x++) {
          if (m.bodyPage[y * 128 + x] == plain.bodyPage[y * 128 + x]) continue;
          if (y < 48) {
            torso++;
          } else if (x < 32) {
            arm++;
          }
        }
      }
      expect(torso, greaterThan(200), reason: id);
      expect(arm, greaterThan(40), reason: id);
    }
    // A treatment nobody knows is no treatment.
    final odd = keiDesign.copyWith(treatment: 'starched');
    expect(
      FacetModel.build(odd.toSpec()).bodyPage,
      FacetModel.build(keiDesign.toSpec()).bodyPage,
    );
  });

  test('merch hoodies: two tones, a sleeve print, back panels', () {
    expect(sleevePrintIds, contains('sleeve_juno_kana'));
    for (final id in sleevePrintIds) {
      expect(printArtIds, isNot(contains(id)));
      expect(frontArtOf(keiDesign.copyWith(print: id).toSpec()), isNull);
    }
    final o = wardrobeOutfit('hoodie_merch_juno')!;
    for (final who in [junoDesign, keiDesign, boDesign]) {
      final d = o.on(who);
      expect(d.validate(), isEmpty);
      expect(CharacterDesign.fromJson(d.toJson()).sleevePrint, o.sleevePrint);
      final spec = d.toSpec();
      expect(sleeveArtOf(spec), isNotNull);
      expect(backArtOf(spec)!.id, 'juno_panel_back');
      final m = FacetModel.build(spec);
      final plain = FacetModel.build(
        CharacterDesign.fromJson(d.toJson()..remove('sleevePrint')).toSpec(),
      );
      // The sleeve print is on the arm's picture and nowhere else.
      var arm = 0, other = 0;
      for (var y = 0; y < 128; y++) {
        for (var x = 0; x < 128; x++) {
          if (m.bodyPage[y * 128 + x] == plain.bodyPage[y * 128 + x]) continue;
          x < 32 && y >= 48 && y < 88 ? arm++ : other++;
        }
      }
      expect(arm, greaterThan(40));
      expect(other, 0);
      // Sleeves and hood are the second colour: the sleeve's picture is
      // not the body's colour.
      final sleeve = m.bodyPage[(48 + 20) * 128 + 4];
      final chest = m.bodyPage[20 * 128 + 28];
      expect(sleeve, isNot(chest));
    }
    for (final id in ['hoodie_merch_gao', 'hoodie_merch_gao_grape']) {
      final d = wardrobeOutfit(id)!.on(boDesign);
      expect(d.validate(), isEmpty, reason: id);
      expect(backArtOf(d.toSpec())!.id, 'monster_burst_back');
      FacetModel.build(d.toSpec());
    }
  });

  test('the tee look: a pocket patch, an embroidered hat, a face mask', () {
    for (final id in ['look_white_tee_bucket', 'look_lilac_tee_bucket']) {
      final o = wardrobeOutfit(id)!;
      for (final who in [junoDesign, keiDesign, boDesign]) {
        final d = o.on(who);
        expect(d.validate(), isEmpty, reason: id);
        expect(d.accessories[PartSlot.head], 'hat_bucket_script');
        expect(d.accessories[PartSlot.face], 'mask_face_pleated');
        final m = FacetModel.build(d.toSpec());
        // The mask is 24 triangles more than going without it.
        final bare = FacetModel.build(
          d
              .copyWith(accessories: {PartSlot.head: 'hat_bucket_script'})
              .toSpec(),
        );
        expect(m.triangleCount - bare.triangleCount, 24);
      }
    }
    // The mask stands clear of every face: each corner of it is in front
    // of the head's own facets there (and of the nose).
    for (final base in [
      ...facetBaseDesigns,
      for (var seed = 1; seed <= 12; seed++) CharacterDesign.random(seed),
    ]) {
      final s = base.toSpec();
      final b = FacetBuilder(Tex.gearPage.toDouble());
      faceMaskParts.first.build!(b, s);
      final p = b.build().mesh.positions;
      final hh = s.head.height;
      var front = -1.0;
      for (var i = 0; i < p.length; i += 3) {
        final y = (p[i + 1] - s.chinY) / hh;
        // (The loops run back to the ears.)
        if (p[i + 2] < s.headZ + 0.05 * hh) continue;
        expect(
          p[i + 2] - faceSurface(s, p[i], y.clamp(0.0, 1.0).toDouble()),
          greaterThan(0.02 * hh),
          reason: base.name,
        );
        if (p[i + 2] > front) front = p[i + 2];
      }
      final tip = faceSurface(s, 0, s.head.noseY) + 0.052 * s.head.nose * hh;
      expect(front, greaterThan(tip + 0.03 * hh), reason: base.name);
    }
    // The embroidery is on the hat's picture: it differs from the plain
    // bucket hat's.
    final d = wardrobeOutfit('look_white_tee_bucket')!.on(keiDesign);
    final plain = d.copyWith(
      accessories: {...d.accessories, PartSlot.head: 'hat_bucket_soft'},
    );
    expect(
      FacetModel.build(d.toSpec()).bodyPage,
      isNot(FacetModel.build(plain.toSpec()).bodyPage),
    );
  });

  test('knit tiles: seven patterns knitted through the chunky knit', () {
    const tiles = [
      'knit_patchwork_ridge',
      'knit_shard_intarsia',
      'knit_diamond_grey',
      'knit_fairisle_southwest',
      'knit_jacquard_drift',
      'knit_chevron_mono',
      'knit_burst',
    ];
    expect(allOverIds, containsAll(tiles));
    final plain = wardrobeOutfit('knit_praise_the_beat')!
        .on(junoDesign)
        .copyWith(print: null);
    final bare = FacetModel.build(plain.toSpec());
    final pages = <String>{};
    for (final id in tiles) {
      final o = wardrobeOutfit(id)!;
      expect(o.top, 'knit_crewneck_chunky');
      expect(o.allOver, id);
      for (final base in facetBaseDesigns) {
        expect(o.on(base).validate(), isEmpty, reason: id);
      }
      // The pattern is on the picture, not the mesh.
      final d = plain.copyWith(allOver: id);
      final m = FacetModel.build(d.toSpec());
      expect(m.bodyPage, isNot(bare.bodyPage), reason: id);
      expect(m.triangleCount, bare.triangleCount, reason: id);
      pages.add(m.bodyPage.join(','));
      // Its yarns are the sweater's own: another accent or third colour
      // recolours it (the chevron has two yarns: no third).
      for (final ch in [ColorChannel.accent, ColorChannel.under]) {
        if (id == 'knit_chevron_mono' && ch == ColorChannel.under) continue;
        final other = d.copyWith(colors: {...d.colors, ch: 0xFF00FF7F});
        final a = FacetModel.build(other.toSpec()).bodyPage;
        final b = FacetModel.build(
          plain.copyWith(colors: {...plain.colors, ch: 0xFF00FF7F}).toSpec(),
        ).bodyPage;
        var changed = 0, plainChanged = 0;
        for (var i = 0; i < a.length; i++) {
          if (a[i] != m.bodyPage[i]) changed++;
          if (b[i] != bare.bodyPage[i]) plainChanged++;
        }
        expect(changed, greaterThan(40), reason: '$id $ch');
        expect(plainChanged, greaterThan(0));
      }
    }
    expect(pages, hasLength(tiles.length));
    // A tile's accent and under inks keep their own colours on a tee.
    final art = printArt('knit_burst')!;
    expect(art.roles, contains('a'));
    final i = art.roles.indexOf('a');
    expect(art.colorOn(i, 0xFF000000), art.palette[i]);
    expect(art.colorOn(i, 0xFF000000, accent: 0xFF123456), 0xFF123456);
  });

  test('all-over prints: a tile over the torso and the sleeves', () {
    expect(allOverIds, containsAll(['bug_swarm_tile', 'ball_game_tile']));
    for (final id in allOverIds) {
      expect(printArtIds, isNot(contains(id)));
      // (A tile is not a chest or a back print.)
      final wrong = keiDesign.copyWith(print: id, backPrint: id).toSpec();
      expect(frontArtOf(wrong), isNull);
      expect(backArtOf(wrong), isNull);
    }
    for (final id in ['tee_bug_swarm', 'tee_long_bug_swarm', 'tee_ball_game']) {
      final o = wardrobeOutfit(id)!;
      for (final who in [junoDesign, keiDesign, boDesign]) {
        final d = o.on(who);
        expect(d.validate(), isEmpty, reason: id);
        expect(CharacterDesign.fromJson(d.toJson()).allOver, o.allOver);
        final spec = d.toSpec();
        expect(allOverArtOf(spec), isNotNull);
        final m = FacetModel.build(spec);
        final plain = FacetModel.build(
          CharacterDesign.fromJson(d.toJson()..remove('allOver')).toSpec(),
        );
        // Ink on the torso's picture and on the arm's, nowhere else.
        var torso = 0, arm = 0, other = 0;
        for (var y = 0; y < 128; y++) {
          for (var x = 0; x < 128; x++) {
            if (m.bodyPage[y * 128 + x] == plain.bodyPage[y * 128 + x]) {
              continue;
            }
            if (x < 64 && y < 48) {
              torso++;
            } else if (x < 32 && y < 88) {
              arm++;
            } else if (!(y >= 88 && x < 32) && !(y >= 104 && x < 64)) {
              // (The print panels' own pictures show it as their ground.)
              if (!(x >= 120 && y >= 40 && y < 64)) other++;
            }
          }
        }
        expect(torso, greaterThan(150), reason: id);
        expect(arm, greaterThan(30), reason: id);
        expect(other, 0, reason: id);
      }
    }
    expect(printArt('rainforest_tree')!.kind, 'front');
    expect(printArt('rainforest_endangered_back')!.kind, 'back');
  });
}
