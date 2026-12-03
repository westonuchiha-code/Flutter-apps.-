import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/catalog_wear.dart';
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
}
