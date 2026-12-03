import 'dart:convert';
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/face.dart' show paintFace;
import 'package:character_kit/src/facet/layer.dart' show torsoOutlineAt;
import 'package:engine3d/engine3d.dart' hide Channel;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const library = [
    'mane80s',
    'bluntBob',
    'himeCut',
    'heroSpikes',
    'wavyMane',
    'tomboyCrop',
    'mullet',
    'highPonytail',
    'pompadour',
    'afro',
    'buzzCut',
    'slickedBack',
    'locsLong',
    'locsShort',
    'locsGoddess',
    'locsHighTop',
    'waves360',
    'flatTop',
    'spongeHighTop',
    'twa',
    'cornrows',
    'cornrowsZigzag',
    'boxBraids',
    'twistsFade',
    'twistsSpiky',
    'curtains90s',
    'manBun',
    'shaggySurfer',
    'emoFringe',
    'mohawk',
    'libertySpikes',
    'baldShadow',
    'mopTop',
    'victoryRolls',
    'ponytailXL',
    'steppedBlocks',
    'twinDrills',
    'spaceBuns',
    'pigtailsClips',
    'ringlets',
    'wildMane',
    'puffCrop80s',
    'longHeadband',
    'bigPerm',
    'pageboyBob',
    'sideTail',
    'undercutSweep',
    'drillTails',
    'spikyPigtails',
    'catMane',
    'braidAntenna',
    'bowSideTail',
    'flippedBob',
    'bandSpikes',
    'pointBob',
    'bowWaves',
    'choppyBob',
    'twoToneShag',
    'choppyPixie',
    'heavyBangsLong',
    'spikyLong',
    'shaggyLayers',
    'wavyBobLocks',
    'softSidePart',
  ];
  CharacterDesign on(CharacterDesign d, String hair) => d.copyWith(hair: hair);

  group('hair library', () {
    test('its styles are registered, each within the hair budget', () {
      final ids = [for (final p in FacetParts.inSlot(PartSlot.hair)) p.id];
      expect(ids, containsAll(library));
      expect(ids.toSet().length, ids.length);
      for (final id in library) {
        for (final d in facetBaseDesigns) {
          final v = on(d, id);
          expect(v.validate(), isEmpty, reason: '$id on ${d.name}');
          final m = FacetModel.build(v.toSpec());
          final n = m.parts['hair']!.mesh.triangleCount;
          expect(n, greaterThan(30), reason: id);
          expect(
            n,
            lessThanOrEqualTo(FacetBudget.perSlot[PartSlot.hair]!),
            reason: id,
          );
          expect(
            m.triangleCount,
            lessThanOrEqualTo(FacetBudget.full),
            reason: id,
          );
        }
      }
    });

    test('a new style leaves the base set as it was', () {
      // (The base three still come first; Juno still wears her bob.)
      expect(junoDesign.hair, 'bob');
      final a = FacetModel.build(junoDesign.toSpec());
      final b = FacetModel.build(on(junoDesign, 'bob').toSpec());
      expect(a.bodyPage, b.bodyPage);
      expect(a.parts['hair']!.mesh.positions, b.parts['hair']!.mesh.positions);
    });

    test('each fits every head: it scales and sits with the head', () {
      for (final id in library) {
        double top(CharacterDesign d) {
          final spec = on(d, id).toSpec();
          final p = FacetModel.build(spec).parts['hair']!.mesh.positions;
          var y = -1e9;
          for (var i = 1; i < p.length; i += 3) {
            if (p[i] > y) y = p[i];
          }
          // (In head heights above the chin.)
          return (y - spec.chinY) / spec.head.height;
        }

        final tops = [for (final d in facetBaseDesigns) top(d)];
        for (final t in tops) {
          expect(t, closeTo(tops.first, 0.02), reason: id);
          expect(t, greaterThan(1.0), reason: id);
        }
      }
    });

    test('long hair hangs behind the back on every body', () {
      for (final d in facetBaseDesigns) {
        final spec = on(d, 'himeCut').toSpec();
        final p = FacetModel.build(spec).parts['hair']!.mesh.positions;
        // (No wider than the shoulders it hangs between.)
        final widest = spec.torso
            .map((r) => r.w)
            .reduce((a, b) => a > b ? a : b);
        var below = 0;
        for (var i = 0; i < p.length; i += 3) {
          final y = p[i + 1];
          if (y > spec.chinY - 0.2 * spec.head.height) continue;
          final r = torsoOutlineAt(spec.torso, y);
          if (r == null) continue;
          below++;
          expect(
            p[i + 2],
            lessThanOrEqualTo(r.z - r.back + 1e-6),
            reason: d.name,
          );
          expect(p[i].abs(), lessThan(widest), reason: d.name);
        }
        expect(below, greaterThan(20), reason: d.name);
      }
    });

    test('each moves with the head, and only the head', () async {
      for (final id in library) {
        final c = await buildFacet(on(junoDesign, id).toSpec());
        final hair = c.root.children.firstWhere((x) => x.name == 'skin:hair');
        updateSkins(c.root);
        final at = Float32List.fromList(hair.mesh!.positions);
        c.joints['chest']!.rotation = Quaternion.axisAngle(
          Vector3(0, 0, 1),
          0.0,
        );
        c.joints['upperArmL']!.rotation = Quaternion.axisAngle(
          Vector3(0, 0, 1),
          0.7,
        );
        updateSkins(c.root);
        expect(hair.mesh!.positions, at, reason: id);
        c.joints['head']!.rotation = Quaternion.axisAngle(
          Vector3(0, 1, 0),
          0.6,
        );
        updateSkins(c.root);
        var moved = 0;
        for (var i = 0; i < at.length; i++) {
          if ((hair.mesh!.positions[i] - at[i]).abs() > 1e-4) moved++;
        }
        expect(moved, greaterThan(at.length ~/ 3), reason: id);
        c.dispose();
      }
    });

    test('long hair lies down the back: its ends follow the chest', () async {
      // (How many of the hair's points a turn of the chest alone moves
      // differently from a turn of the whole head with it.)
      Future<int> held(String id) async {
        final c = await buildFacet(on(junoDesign, id).toSpec());
        final hair = c.root.children.firstWhere((x) => x.name == 'skin:hair');
        updateSkins(c.root);
        final at = Float32List.fromList(hair.mesh!.positions);
        c.joints['head']!.rotation = Quaternion.axisAngle(
          Vector3(1, 0, 0),
          0.5,
        );
        updateSkins(c.root);
        final p = hair.mesh!.positions;
        // A point all on the head swings by the head's whole turn; one
        // partly on the chest by less.
        final spec = c.model.spec;
        var n = 0;
        for (var i = 0; i < at.length; i += 3) {
          if (at[i + 1] > spec.chinY - 0.3 * spec.head.height) continue;
          final dz = (p[i + 2] - at[i + 2]).abs();
          final full = (spec.neckY - at[i + 1]).abs() * 0.479; // sin(0.5)
          if (dz < full * 0.8) n++;
        }
        c.dispose();
        return n;
      }

      for (final id in ['himeCut', 'wavyMane', 'highPonytail', 'locsLong']) {
        expect(await held(id), greaterThan(8), reason: id);
      }
      expect(await held('bluntBob'), 0);
    });

    test('curls and stubble are pictures of their own; the rest share one', () {
      Uint32List page(String id) =>
          FacetModel.build(on(junoDesign, id).toSpec()).bodyPage;
      final locks = page('bluntBob');
      expect(page('himeCut'), locks);
      expect(page('afro'), isNot(locks));
      expect(page('buzzCut'), isNot(locks));
      expect(page('afro'), isNot(page('buzzCut')));
      // (Only the hair's own region differs.)
      final afro = page('afro');
      for (var y = 48; y < 128; y++) {
        for (var x = 0; x < 64; x++) {
          expect(afro[y * 128 + x], locks[y * 128 + x]);
        }
      }
    });

    test('locs are ropes with a picture of their own', () {
      Uint32List page(String id) =>
          FacetModel.build(on(junoDesign, id).toSpec()).bodyPage;
      expect(page('locsLong'), isNot(page('bluntBob')));
      expect(page('locsLong'), isNot(page('afro')));
      expect(page('locsShort'), page('locsLong'));
      // (Goddess locs: the same ropes, their ends let out in curls.)
      expect(page('locsGoddess'), isNot(page('locsLong')));
    });

    test('clipped sides: a fade on the side picture, stubble not hair', () {
      for (final id in [
        'buzzCut',
        'locsHighTop',
        'waves360',
        'flatTop',
        'spongeHighTop',
        'twistsFade',
        'mohawk',
        'libertySpikes',
      ]) {
        final part = FacetParts.hair(id)!;
        expect(part.sideCut, 'fade', reason: id);
        expect(part.sidePaint, isTrue, reason: id);
        // (The side picture is not the short ragged hair other styles
        // have under their clumps.)
        final r = Tex.side;
        List<int> side(String hair) {
          final page = FacetModel.build(on(junoDesign, hair).toSpec()).bodyPage;
          return [
            for (var y = r.y.round(); y < (r.y + r.h).round(); y++)
              for (var x = r.x.round(); x < (r.x + r.w).round(); x++)
                page[y * 128 + x],
          ];
        }

        expect(side(id), isNot(side('slickedBack')), reason: id);
        expect(side(id), side('buzzCut'), reason: id);
      }
    });

    test('long locs have loose ones that hang, lag and settle', () async {
      for (final id in ['locsLong', 'locsGoddess', 'boxBraids']) {
        final spec = on(junoDesign, id).toSpec();
        final model = FacetModel.build(spec);
        expect(model.movers.length, greaterThanOrEqualTo(3), reason: id);
        expect(model.triangleCount, lessThanOrEqualTo(FacetBudget.full));
        // (What hangs loose is hair too: it comes out of the hair's share.)
        expect(
          model.parts['hair']!.mesh.triangleCount +
              [for (final (_, mesh) in model.movers) mesh.mesh.triangleCount]
                  .reduce((a, b) => a + b),
          lessThanOrEqualTo(FacetBudget.perSlot[PartSlot.hair]!),
          reason: id,
        );
        for (final (m, mesh) in model.movers) {
          expect(m.kind, MoverKind.hang);
          expect(m.joint, FJ.head);
          // (Hanging down, behind the head.)
          expect(m.axis.y, lessThan(-0.8));
          expect(m.pivot.z, lessThan(0));
          expect(mesh.mesh.triangleCount, greaterThan(8));
        }
        final c = await buildFacet(spec);
        Node? loc0;
        c.root.visit(Matrix4.identity(), (n, w) {
          if (n.name == 'move:loc0') loc0 = n;
        });
        final loc = loc0!;
        final axis = model.movers.first.$1.axis;
        c.animate(0);
        final rest = loc.rotation.clone();
        // The head tips: the loc is left behind, then comes to hang as
        // the body stands, not as the head lies.
        final tip = Quaternion.axisAngle(Vector3(1, 0, 0), 0.5);
        c.joints['head']!.rotation = tip;
        var swung = 0.0;
        for (var t = 1 / 60; t < 6; t += 1 / 60) {
          c.animate(t);
          swung = [
            swung,
            (loc.rotation.w - rest.w).abs(),
          ].reduce((a, b) => a > b ? a : b);
        }
        expect(swung, greaterThan(0.005), reason: id);
        // (Settled: turned back against most of the head's tip.)
        final hangs = (tip * loc.rotation).rotated(axis.clone());
        expect(hangs.dot(axis), greaterThan(0.98), reason: id);
        expect(tip.rotated(axis.clone()).dot(axis), lessThan(0.95));
        c.dispose();
      }
      expect(
        FacetModel.build(on(junoDesign, 'locsShort').toSpec()).movers,
        isEmpty,
      );
    });

    test('braids: rows on the scalp, a weave picture of their own', () {
      Uint32List hair(String id) {
        final px = FacetModel.build(on(junoDesign, id).toSpec()).bodyPage;
        const r = Tex.hair;
        return Uint32List.fromList([
          for (var y = r.y.round(); y < (r.y + r.h).round(); y++)
            for (var x = r.x.round(); x < (r.x + r.w).round(); x++)
              px[y * 128 + x],
        ]);
      }

      final plain = hair('mane80s'), locs = hair('locsLong');
      final seen = <String, Uint32List>{};
      for (final id in [
        'cornrows',
        'cornrowsZigzag',
        'boxBraids',
        'twistsFade',
      ]) {
        final px = hair(id);
        expect(px, isNot(plain), reason: id);
        expect(px, isNot(locs), reason: id);
        for (final e in seen.entries) {
          expect(px, isNot(e.value), reason: '$id / ${e.key}');
        }
        seen[id] = px;
      }
      // Cornrows cover the scalp to the hairline and no further: nothing
      // of the cap comes below the ears' tops in front, or off the head.
      for (final d in facetBaseDesigns) {
        final spec = on(d, 'cornrowsZigzag').toSpec();
        final mesh = FacetModel.build(spec).parts['hair']!.mesh;
        final p = mesh.positions;
        final hh = spec.head.height;
        for (var i = 0; i < p.length; i += 3) {
          final y = (p[i + 1] - spec.chinY) / hh;
          expect(y, greaterThan(0.38), reason: d.name);
          expect(y, lessThan(1.1), reason: d.name);
          if (p[i + 2] > 0.25 * hh) {
            expect(y, greaterThan(0.74), reason: d.name);
          }
        }
      }
    });

    test('skin tones: the natural range and the others, each with its '
        'own blush', () {
      expect(skinTones.where((t) => t.human).length, greaterThanOrEqualTo(8));
      expect(
        [
          for (final t in skinTones)
            if (!t.human) t.id,
        ],
        [
          'zombieTeal',
          'mint',
          'slate',
          'lavender',
          'sky',
          'ash',
          'devil',
          'gold',
        ],
      );
      expect({for (final t in skinTones) t.color}.length, skinTones.length);
      const rose = FacetPalette(
        skin: 0,
        skinShade: 0,
        hair: 0,
        hairShade: 0,
        hairLight: 0,
        eye: 0,
        top: 0,
        topShade: 0,
        accent: 0,
        accentShade: 0,
        under: 0,
        bottom: 0,
        bottomShade: 0,
        shoe: 0,
        shoeShade: 0,
        sole: 0,
      );
      for (final t in skinTones) {
        final d = junoDesign.copyWith(
          colors: {
            for (final e in junoDesign.colors.entries)
              if (e.key != ColorChannel.skinShade &&
                  e.key != ColorChannel.blush)
                e.key: e.value,
            ColorChannel.skin: t.color,
          },
        );
        expect(d.validate(), isEmpty, reason: t.id);
        final c = d.toSpec().palette;
        // A shadow darker than the skin, never black.
        int sum(int v) => ((v >> 16) & 255) + ((v >> 8) & 255) + (v & 255);
        expect(sum(c.skinShade), lessThan(sum(c.skin)), reason: t.id);
        expect(sum(c.skinShade), greaterThan(60), reason: t.id);
        if (t.human) {
          expect(c.blush, rose.blush, reason: t.id);
          expect(c.lip, isNull, reason: t.id);
        } else {
          expect(c.blush, t.blush, reason: t.id);
          expect(c.lip, t.lip, reason: t.id);
        }
      }
      // Any other unnatural skin gets a blush of its own kind too; a
      // design's own blush always wins.
      expect(unnaturalSkinColors(0xFF70C060), isNotNull);
      expect(unnaturalSkinColors(0xFF909090), isNotNull);
      expect(unnaturalSkinColors(0xFFC08860), isNull);
      // The randomiser: mostly people, now and then something else.
      var odd = 0;
      final seen = <int>{};
      for (var seed = 0; seed < 600; seed++) {
        final skin = CharacterDesign.random(seed).colors[ColorChannel.skin]!;
        final tone = skinTones.firstWhere((t) => t.color == skin);
        seen.add(skin);
        if (!tone.human) odd++;
      }
      expect(odd, inInclusiveRange(20, 65));
      expect(seen.length, skinTones.length);
    });

    test('facial hair: painted on the face in the hair\'s colour', () {
      expect(
        [for (final f in beardStyles) f.id],
        ['stubble', 'moustache', 'goatee', 'chinStrap', 'fullBeard'],
      );
      CharacterDesign bearded(CharacterDesign d, String? kind) => d.copyWith(
        face: FaceDesign.fromJson({...d.face.toJson(), 'beard': ?kind}),
      );
      Uint32List face(CharacterDesign d) =>
          paintFace(d.toSpec(), FacetFace.neutral, 1);
      for (final base in facetBaseDesigns) {
        final plain = face(bearded(base, null));
        expect(plain, face(base), reason: base.name);
        final seen = <Uint32List>[plain];
        for (final f in beardStyles) {
          final d = bearded(base, f.id);
          expect(d.validate(), isEmpty, reason: f.id);
          expect(
            CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson())))
                .face
                .beard,
            f.id,
          );
          final px = face(d);
          for (final other in seen) {
            expect(px, isNot(other), reason: '${f.id} on ${base.name}');
          }
          seen.add(px);
          // Nothing of it above the eyes; the mesh is untouched.
          final eyeRow = ((1 - d.toSpec().head.eyeY) * 64).floor();
          for (var i = 4; i < eyeRow * 64; i++) {
            if (i % 64 >= 4) expect(px[i], plain[i], reason: f.id);
          }
          expect(
            FacetModel.build(d.toSpec()).triangleCount,
            FacetModel.build(base.toSpec()).triangleCount,
          );
        }
      }
      expect(
        bearded(keiDesign, 'handlebar').validate(),
        contains(contains('facial hair')),
      );
      // A tint of its own: every one offered paints differently.
      expect(beardColors.length, greaterThanOrEqualTo(10));
      final tinted = <int>{};
      for (final (_, tint) in beardColors) {
        final d = bearded(boDesign, 'fullBeard');
        final v = d.copyWith(
          face: FaceDesign.fromJson({...d.face.toJson(), 'beardColor': tint}),
        );
        expect(v.validate(), isEmpty);
        expect(
          CharacterDesign.fromJson(jsonDecode(jsonEncode(v.toJson())))
              .face
              .beardColor,
          tint,
        );
        expect(face(v), isNot(face(d)));
        tinted.add(Object.hashAll(face(v)));
      }
      expect(tinted.length, beardColors.length);
      // Hair colours: the natural range and bold ones, some two-tone.
      expect(hairColorways.length, greaterThanOrEqualTo(20));
      expect(
        {for (final w in hairColorways) w.name}.length,
        hairColorways.length,
      );
      expect(
        hairColorways.where(
          (w) => w.colors.containsKey(ColorChannel.hairRoots),
        ),
        hasLength(greaterThanOrEqualTo(4)),
      );
      for (final w in hairColorways) {
        final d = on(
          junoDesign,
          'spongeHighTop',
        ).copyWith(colors: {...junoDesign.colors, ...w.colors});
        expect(d.validate(), isEmpty, reason: w.name);
        expect(d.toSpec().palette.hair, w.colors[ColorChannel.hair]);
      }
      // Under a dyed top it grows in the roots' colour.
      final dyed = bearded(on(keiDesign, 'spongeHighTop'), 'fullBeard');
      final roots = dyed.copyWith(
        colors: {...dyed.colors, ColorChannel.hairRoots: 0xFF2A2226},
      );
      expect(face(roots), isNot(face(dyed)));
    });

    test('hair jewellery: painted on the ropes of locs, braids, twists', () {
      final parts = FacetParts.inSlot(PartSlot.locks);
      expect(
        [for (final p in parts) p.id],
        ['jewels_cuffs', 'jewels_rings', 'jewels_beads', 'jewels_shells'],
      );
      Uint32List hair(CharacterDesign d) {
        final px = FacetModel.build(d.toSpec()).bodyPage;
        const r = Tex.hair;
        return Uint32List.fromList([
          for (var y = r.y.round(); y < (r.y + r.h).round(); y++)
            for (var x = r.x.round(); x < (r.x + r.w).round(); x++)
              px[y * 128 + x],
        ]);
      }

      for (final id in ['locsLong', 'boxBraids', 'twistsFade', 'cornrows']) {
        final bare = on(junoDesign, id);
        final seen = <int>{Object.hashAll(hair(bare))};
        for (final p in parts) {
          expect(p.colorways.length, greaterThanOrEqualTo(6), reason: p.id);
          final d = bare.copyWith(
            accessories: {
              PartSlot.locks: p.id,
              PartSlot.head: 'hat_beanie_cuff',
            },
          );
          expect(d.validate(), isEmpty, reason: '${p.id} on $id');
          expect(
            CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson())))
                .toJson(),
            d.toJson(),
          );
          final worn = bare.copyWith(accessories: {PartSlot.locks: p.id});
          // Paint only: the cap of the hair untouched, not a triangle more.
          final a = hair(bare), b = hair(worn);
          expect(b.sublist(0, 64 * 18), a.sublist(0, 64 * 18), reason: p.id);
          expect(
            FacetModel.build(worn.toSpec()).triangleCount,
            FacetModel.build(bare.toSpec()).triangleCount,
          );
          for (final w in p.colorways) {
            final px = hair(
              worn.copyWith(colors: {...worn.colors, ...w.colors}),
            );
            expect(
              seen.add(Object.hashAll(px)),
              isTrue,
              reason: '${p.id} ${w.name}',
            );
          }
        }
      }
      // Hair that is not ropes takes none.
      final mane = on(junoDesign, 'mane80s');
      expect(
        hair(mane.copyWith(accessories: {PartSlot.locks: 'jewels_cuffs'})),
        hair(mane),
      );
    });

    test('two-tone hair: a dyed top over roots of another colour', () {
      Uint32List page(Map<String, int> more) => FacetModel.build(
        on(
          junoDesign,
          'spongeHighTop',
        ).copyWith(colors: {...junoDesign.colors, ...more}).toSpec(),
      ).bodyPage;
      final part = FacetParts.hair('spongeHighTop')!;
      expect(part.colorways.single.colors, contains(ColorChannel.hairRoots));
      final plain = page({});
      final roots = page({ColorChannel.hairRoots: 0xFF2A2226});
      // The fade (the head's side picture) changes; the top does not.
      List<int> cut(Uint32List px, TexRect r) => [
        for (var y = r.y.round(); y < (r.y + r.h).round(); y++)
          for (var x = r.x.round(); x < (r.x + r.w).round(); x++)
            px[y * 128 + x],
      ];
      expect(cut(roots, Tex.side), isNot(cut(plain, Tex.side)));
      expect(cut(roots, Tex.hair), cut(plain, Tex.hair));
      final d = on(junoDesign, 'spongeHighTop').copyWith(
        colors: {...junoDesign.colors, ...part.colorways.single.colors},
      );
      expect(d.validate(), isEmpty);
      expect(
        CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson()))).toJson(),
        d.toJson(),
      );
    });

    test('roots show at the crown of a style that is not a fade', () {
      Uint32List page(Map<String, int> more) => FacetModel.build(
        on(
          junoDesign,
          'bob',
        ).copyWith(colors: {...junoDesign.colors, ...more}).toSpec(),
      ).bodyPage;
      List<int> crown(Uint32List px) => [
        for (var y = Tex.hair.y.round(); y < Tex.hair.y + 2; y++)
          for (var x = Tex.hair.x.round(); x < Tex.hair.x + Tex.hair.w; x++)
            px[y * 128 + x],
      ];
      final plain = crown(page({ColorChannel.hair: 0xFFF4E6B0}));
      final roots = crown(
        page({
          ColorChannel.hair: 0xFFF4E6B0,
          ColorChannel.hairRoots: 0xFF40281C,
        }),
      );
      expect(roots, isNot(plain));
    });

    test('each tucks under a hat: nothing of it stands above the edge', () {
      final hat =
          FacetParts.find(PartSlot.head, 'hat_beanie_cuff') as AccessoryPart;
      final line = hat.hatLine!;
      for (final id in library) {
        for (final d in facetBaseDesigns) {
          final spec = on(
            d,
            id,
          ).copyWith(accessories: {PartSlot.head: hat.id}).toSpec();
          final p = FacetModel.build(spec).parts['hair']!.mesh.positions;
          for (var i = 0; i < p.length; i += 3) {
            final edge =
                spec.chinY + line.y * spec.head.height + line.tilt * p[i + 2];
            expect(p[i + 1], lessThanOrEqualTo(edge + 1e-6), reason: id);
          }
        }
      }
    });

    test('designs with them survive JSON and export to .glb', () async {
      for (final id in library) {
        final d = on(keiDesign, id);
        final back = CharacterDesign.fromJson(
          jsonDecode(jsonEncode(d.toJson())),
        );
        expect(back.toJson(), d.toJson());
        expect(back.hair, id);
        final glb = exportFacetGlb(FacetModel.build(d.toSpec()));
        expect(glb.length, greaterThan(1000));
      }
    });
  });
}
