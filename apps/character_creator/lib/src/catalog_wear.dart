/// What the creator knows about the things worn on top of the clothes
/// (hats, glasses, masks, necklaces...): all of it read from the kit's
/// registry, so a part added there shows up here by itself.
library;

import 'dart:math' as math;

import 'package:character_kit/facet.dart';

import 'catalog.dart';

/// Names of the colour channels the wearables have (the clothes' own are
/// in `channelLabels`).
const wearChannelLabels = <String, String>{
  ColorChannel.shoePanel: 'Panel',
  ColorChannel.shoeHeel: 'Heel',
  ColorChannel.lace: 'Laces',
  ColorChannel.jewel: 'Jewel',
  ColorChannel.jewel2: 'Jewel 2',
  ColorChannel.jewel3: 'Jewel 3',
  ColorChannel.earring: 'Earring',
  ColorChannel.earring2: 'Earring 2',
  ColorChannel.earMetal: 'Ear metal',
  ColorChannel.wrist: 'Band',
  ColorChannel.wrist2: 'Band 2',
  ColorChannel.wristMetal: 'Band metal',
  ColorChannel.ring: 'Ring',
  ColorChannel.ring2: 'Ring 2',
  ColorChannel.ringMetal: 'Ring metal',
};

/// A name for the channel [ch]: its own, or one made from its id
/// ("hatBand2" reads "Hat band 2"), so a channel the kit adds later
/// never shows as a raw id.
String wearChannelLabel(String ch) {
  final known = wearChannelLabels[ch];
  if (known != null) return known;
  final words = ch
      .replaceAllMapped(RegExp('([a-z])([A-Z0-9])'), (m) => '${m[1]} ${m[2]}')
      .toLowerCase();
  return words.isEmpty ? ch : words[0].toUpperCase() + words.substring(1);
}

/// What [part] calls its channel [ch]: a mask's cloth is not a "frame".
String partChannelLabel(FacetPart part, String ch) {
  if (isMask(part)) {
    if (ch == ColorChannel.frame) return 'Cloth';
    if (ch == ColorChannel.frame2) return 'Binding';
  }
  return channelLabel(ch);
}

bool _isMetal(String ch) => ch.toLowerCase().contains('metal');

/// The colours of [part] a person chooses (not its skin).
List<String> partChannels(FacetPart part) => [
  for (final ch in part.channels)
    if (ch != ColorChannel.skin) ch,
];

/// Whether any colour of [part] has been chosen (it is not all its own).
bool hasOwnColours(CharacterDesign d, FacetPart part) =>
    partChannels(part).any(d.colors.containsKey);

/// [d] with [part] back in its own colours.
CharacterDesign resetColours(CharacterDesign d, FacetPart part) =>
    withColors(d, const {}, clear: partChannels(part));

/// The colourway of [part] that [d] wears (null: none of them).
Colorway? colourwayOf(CharacterDesign d, FacetPart part) {
  for (final c in part.colorways) {
    if (c.colors.entries.every((e) => d.colors[e.key] == e.value)) return c;
  }
  return null;
}

/// The main and second colour chosen for [part] (not its metal), or
/// null where it wears its own.
(int?, int?) mainColours(CharacterDesign d, FacetPart part) {
  final chs = [
    for (final ch in partChannels(part))
      if (!_isMetal(ch)) ch,
  ];
  return (
    chs.isEmpty ? null : d.colors[chs[0]],
    chs.length < 2 ? null : d.colors[chs[1]],
  );
}

/// [d] with the colours chosen for [part] on everything else it wears:
/// the main colour on each piece's main colour, the second on its
/// second. Skin, hair and metals stay.
CharacterDesign copyColoursAcross(CharacterDesign d, FacetPart part) {
  final (main, second) = mainColours(d, part);
  if (main == null) return d;
  final set = <String, int>{};
  for (final other in <FacetPart?>[
    FacetParts.top(d.top),
    FacetParts.bottom(d.bottom),
    FacetParts.shoes(d.shoes),
    FacetParts.find(PartSlot.socks, d.socks),
    for (final e in d.accessories.entries) FacetParts.find(e.key, e.value),
  ]) {
    if (other == null || other.id == part.id) continue;
    final chs = [
      for (final ch in partChannels(other))
        if (!_isMetal(ch)) ch,
    ];
    if (chs.isNotEmpty) set.putIfAbsent(chs[0], () => main);
    if (chs.length > 1 && second != null) {
      set.putIfAbsent(chs[1], () => second);
    }
  }
  if (d.outer != null) set[ColorChannel.outer] = main;
  for (final ch in partChannels(part)) {
    set.remove(ch);
  }
  return withColors(d, set);
}

/// Whether the face part [p] is a mask (the rest are glasses).
bool isMask(FacetPart p) => p.id.startsWith('mask_');

/// [d] wearing [id] in [slot] (null: nothing there). The neck holds
/// either a ready-made set or the character's own necklaces, so choosing
/// a set takes the own ones off.
CharacterDesign wearing(CharacterDesign d, PartSlot slot, String? id) =>
    d.copyWith(
      accessories: {
        for (final e in d.accessories.entries)
          if (e.key != slot) e.key: e.value,
        slot: ?id,
      },
      necklaces: slot == PartSlot.neck ? const [] : null,
    );

/// [d] wearing its own necklaces [list] (they take the neck).
CharacterDesign withNecklaces(CharacterDesign d, List<Necklace> list) =>
    d.copyWith(
      accessories: {
        for (final e in d.accessories.entries)
          if (e.key != PartSlot.neck) e.key: e.value,
      },
      necklaces: list,
    );

/// The ready-made sets for the neck (not the part that stands for the
/// character's own necklaces).
List<FacetPart> neckSets(CharacterDesign d) => [
  for (final p in FacetParts.fitting(PartSlot.neck, d.body))
    if (p.id != necklacesPartId) p,
];

/// A short name for the necklace [n] ("Cuban links, peace sign").
String necklaceName(Necklace n) {
  final p = necklacePendants[n.pendant];
  return p == null ? n.chain.label : '${n.chain.label}, ${p.label}';
}

/// The slots the "randomise" of the Extras category changes.
const shuffledWear = [PartSlot.head, PartSlot.face];

/// The slots the "randomise" of the Jewels category changes.
const shuffledJewels = [
  PartSlot.neck,
  PartSlot.ears,
  PartSlot.wrists,
  PartSlot.hands,
  PartSlot.locks,
];

/// Whether the hair [d] wears shows hair jewellery (locs and braids do).
bool takesHairJewels(CharacterDesign d) =>
    FacetParts.hair(d.hair)?.channels.contains(ColorChannel.jewel) ?? false;

/// [d] with other things worn in [slots] (the same for the same [seed]):
/// each slot is empty about half the time, and a part comes in one of
/// its colourways.
CharacterDesign shuffleWear(
  CharacterDesign d,
  int seed, {
  List<PartSlot> slots = shuffledWear,
}) {
  final rnd = math.Random(seed);
  var out = d;
  for (final slot in slots) {
    final parts = slot == PartSlot.neck
        ? neckSets(d)
        : FacetParts.fitting(slot, d.body);
    final skip = slot == PartSlot.locks && !takesHairJewels(d);
    if (parts.isEmpty || skip || rnd.nextInt(5) < 2) {
      out = wearing(out, slot, null);
      continue;
    }
    final p = parts[rnd.nextInt(parts.length)];
    out = wearing(out, slot, p.id);
    if (p.colorways.isNotEmpty) {
      final c = p.colorways[rnd.nextInt(p.colorways.length)];
      out = withColorway(out, c);
    }
  }
  return out;
}
