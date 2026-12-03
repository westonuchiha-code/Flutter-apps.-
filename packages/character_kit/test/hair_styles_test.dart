import 'dart:convert';
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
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
      for (final id in ['buzzCut', 'locsHighTop']) {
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
