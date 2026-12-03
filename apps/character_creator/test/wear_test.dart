import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/catalog_wear.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every colour a part takes has a name', () {
    for (final slot in PartSlot.values) {
      for (final p in FacetParts.inSlot(slot)) {
        for (final ch in p.channels) {
          final name = channelLabel(ch);
          expect(name, isNot(ch), reason: '${p.id}: $ch');
          expect(name[0], name[0].toUpperCase());
        }
      }
    }
    expect(wearChannelLabel('hatBand2'), 'Hat band 2');
  });

  test('every extra and jewel can be worn', () {
    for (final base in facetBaseDesigns) {
      for (final slot in [...shuffledWear, ...shuffledJewels]) {
        for (final p in FacetParts.fitting(slot, base.body)) {
          if (p.id == necklacesPartId) continue;
          final d = wearing(base, slot, p.id);
          expect(d.validate(), isEmpty, reason: '${base.name} ${p.id}');
          expect(d.accessories[slot], p.id);
          expect(wearing(d, slot, null).accessories[slot], isNull);
        }
      }
    }
  });

  test('a set and your own necklaces take turns at the neck', () {
    final own = withNecklaces(
      wearing(junoDesign, PartSlot.neck, 'neck_peace'),
      [
        const Necklace(),
        const Necklace(chain: NecklaceChain.rope, pendant: 'peace'),
      ],
    );
    expect(own.accessories[PartSlot.neck], isNull);
    expect(own.validate(), isEmpty);
    expect(necklaceName(own.necklaces[1]), 'Rope chain, Peace sign');
    final set = wearing(own, PartSlot.neck, 'neck_dog_tags');
    expect(set.necklaces, isEmpty);
    expect(set.validate(), isEmpty);
    expect(
      neckSets(junoDesign).map((p) => p.id),
      isNot(contains(necklacesPartId)),
    );
  });

  test('a part\'s colours reset, and go across the outfit', () {
    final hat = FacetParts.find(PartSlot.head, 'hat_bucket_soft')!;
    var d = wearing(junoDesign, PartSlot.head, hat.id);
    d = withColorway(d, hat.colorways.first);
    expect(colourwayOf(d, hat), hat.colorways.first);
    expect(hasOwnColours(d, hat), isTrue);
    final (main, _) = mainColours(d, hat);
    final all = copyColoursAcross(d, hat);
    expect(all.validate(), isEmpty);
    expect(all.colors[ColorChannel.top], main);
    expect(all.colors[ColorChannel.bottom], main);
    expect(all.colors[ColorChannel.skin], d.colors[ColorChannel.skin]);
    expect(all.colors[ColorChannel.hair], d.colors[ColorChannel.hair]);
    expect(colourwayOf(all, hat), hat.colorways.first);
    final back = resetColours(d, hat);
    expect(hasOwnColours(back, hat), isFalse);
    expect(back.validate(), isEmpty);
    final mask = FacetParts.find(PartSlot.face, 'mask_face_pleated')!;
    expect(partChannelLabel(mask, ColorChannel.frame), 'Cloth');
  });

  test('glasses and masks split the face parts between them', () {
    final face = FacetParts.inSlot(PartSlot.face);
    expect(face.where(isMask), isNotEmpty);
    expect(face.where((p) => !isMask(p)), isNotEmpty);
  });

  test('shuffling the extras keeps the clothes', () {
    var worn = 0;
    for (var seed = 1; seed <= 20; seed++) {
      final d = shuffle(keiDesign, Shuffle.extras, seed);
      expect(d.validate(), isEmpty, reason: '$seed');
      expect(d.top, keiDesign.top);
      expect(d.hair, keiDesign.hair);
      worn += d.accessories.length;
    }
    expect(worn, greaterThan(10));
  });

  test('shuffling the jewels keeps hats and clothes', () {
    final start = wearing(keiDesign, PartSlot.head, 'hat_bucket_soft');
    final slots = <PartSlot>{};
    for (var seed = 1; seed <= 30; seed++) {
      final d = shuffle(start, Shuffle.jewels, seed);
      expect(d.validate(), isEmpty, reason: '$seed');
      expect(d.top, start.top);
      expect(d.accessories[PartSlot.head], 'hat_bucket_soft');
      slots.addAll(d.accessories.keys);
      if (!takesHairJewels(d)) {
        expect(d.accessories[PartSlot.locks], isNull);
      }
    }
    expect(
      slots,
      containsAll([PartSlot.ears, PartSlot.wrists, PartSlot.hands]),
    );
  });

  test('some hair takes hair jewels, some does not', () {
    final hairs = FacetParts.inSlot(PartSlot.hair);
    bool takes(FacetPart h) => takesHairJewels(junoDesign.copyWith(hair: h.id));
    expect(hairs.where(takes), isNotEmpty);
    expect(hairs.where((h) => !takes(h)), isNotEmpty);
  });

  test('the Extras and Jewels categories are in the bar, once', () {
    expect(categories.where((c) => c.id == 'extras'), hasLength(1));
    expect(categories.where((c) => c.id == 'jewels'), hasLength(1));
    expect(categories.map((c) => c.id).toSet(), hasLength(categories.length));
  });

  test('prints go only where the top shows them', () {
    final tee = repair(junoDesign.copyWith(top: 'tee_boxy_oversized'));
    expect(topTakesAllOver(tee.top), isTrue);
    expect(topTakesTreatment(tee.top), isTrue);
    expect(topTakesSleevePrint(tee.top), isFalse);
    expect(topTakesSleevePrint('tee_long_pocket'), isTrue);
    expect(topTakesSleevePrint('knit_crewneck_chunky'), isTrue);
    expect(topTakesAllOver('jersey_hockey'), isFalse);
    for (final id in frontPrintsFor(tee)) {
      expect(printGroups.map((g) => g.$1), contains(printGroup(id)));
    }
    expect(printGroup('parody_starbugs'), 'parody');
    expect(printGroup(chestPrints.first.id), 'small');
    expect(allOverIds.where(isKnitPattern), isNotEmpty);
    expect(treatmentLabel(Treatment.tieDye), 'Tie-dye');
  });

  test('a word goes on the chest in letters there are', () {
    final tee = repair(junoDesign.copyWith(top: 'tee_boxy_oversized'));
    final d = withWord(tee, 'river ~rats');
    expect(wordOf(d.print), 'RIVER RATS');
    expect(d.validate(), isEmpty);
    expect(d.toSpec, returnsNormally);
    expect(withWord(d, '  ').print, isNull);
    expect(wordOf('grin_skull'), isNull);
  });

  test('a jacket goes over any top, zipped over a bulky one', () {
    for (final base in facetBaseDesigns) {
      for (final top in partsFor(base, PartSlot.top)) {
        final d = repair(base.withoutOuter.copyWith(top: top.id));
        for (final j in outerwearFor(d)) {
          final worn = withJacket(d, j.id);
          expect(worn.validate(), isEmpty, reason: '${top.id} ${j.id}');
          expect(worn.top, top.id);
          if (!topGoesUnderOpen(d)) expect(worn.outerOpen, isFalse);
        }
      }
    }
    expect(withJacket(junoDesign, null).outer, isNull);
  });

  test('shuffled prints can be built, and keep the clothes', () {
    for (final base in facetBaseDesigns) {
      for (final top in partsFor(base, PartSlot.top)) {
        final start = repair(base.copyWith(top: top.id));
        for (var seed = 1; seed <= 6; seed++) {
          final d = shuffle(start, Shuffle.prints, seed);
          expect(d.validate(), isEmpty, reason: '${top.id} $seed');
          expect(d.top, start.top);
          expect(d.toSpec, returnsNormally);
        }
      }
    }
  });

  test('the accessories listed as looking like their first colourway do, '
      'and no others', () async {
    final f = ModelFactory(inline: true);
    int h(Iterable<int> xs) {
      var a = 0x811C9DC5;
      for (final x in xs) {
        a = ((a ^ x) * 0x01000193) & 0xFFFFFFFF;
      }
      return a;
    }

    String pages(FacetModel m) =>
        '${h(m.bodyPage)} ${m.gearPage == null ? 0 : h(m.gearPage!)}';
    final same = <String>{};
    for (final slot in [
      ...shuffledWear,
      ...shuffledJewels,
      PartSlot.back,
      PartSlot.waist,
    ]) {
      for (final p in partsFor(junoDesign, slot)) {
        if (p.colorways.isEmpty) continue;
        final worn = wearing(junoDesign, slot, p.id);
        final own = await f.build(worn, FacetLook.ps1);
        final first = await f.build(
          withColorway(worn, p.colorways.first),
          FacetLook.ps1,
        );
        if (pages(own) == pages(first)) same.add(p.id);
      }
    }
    expect(same, ownLooksLikeFirstColourway);
  });

  test('the Finish row is offered only where the finish shows', () {
    final none = <String>{};
    for (final (slot, key) in [
      (PartSlot.top, 'top'),
      (PartSlot.bottom, 'bottom'),
      (PartSlot.shoes, 'shoes'),
    ]) {
      for (final part in FacetParts.inSlot(slot)) {
        if (!wardrobeParts.contains(part) &&
            part.defaultFinish == FabricFinish.painted) {
          continue;
        }
        final base = [
          junoDesign,
          keiDesign,
          boDesign,
        ].firstWhere((b) => partsFor(b, slot).contains(part));
        final d = switch (slot) {
          PartSlot.top => base.copyWith(top: part.id),
          PartSlot.bottom => base.copyWith(bottom: part.id),
          _ => base.copyWith(shoes: part.id),
        };
        final looks = {
          for (final f in FabricFinish.values)
            FacetModel.build(d.copyWith(finishes: {key: f}).toSpec()).bodyPage
                .join(','),
        };
        if (looks.length == 1) none.add(part.id);
      }
    }
    expect(none, paintedOnly);
  });
}
