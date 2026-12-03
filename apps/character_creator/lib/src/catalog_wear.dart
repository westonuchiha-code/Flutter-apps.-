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
  if (metalsOnly(part, ch)) {
    return ch == ColorChannel.metal ? 'Metal' : 'Second metal';
  }
  return channelLabel(ch);
}

/// Whether the colour [ch] of [part] is one of the necklace metals (a
/// ready-made necklace set takes the metal nearest the colour chosen,
/// so only those are offered: see [NecklaceMetal]).
bool metalsOnly(FacetPart part, String ch) =>
    (ch == ColorChannel.metal || ch == ColorChannel.pendant) &&
    part.id != necklacesPartId &&
    necklaceParts.contains(part);

/// The necklace metals, by name.
final necklaceMetalPalette = <(String, int)>[
  for (final m in NecklaceMetal.values) (m.label, m.color),
];

bool _isMetal(String ch) => ch.toLowerCase().contains('metal');

/// The colours of [part] a person chooses (not its skin).
List<String> partChannels(FacetPart part) => [
  for (final ch in part.channels)
    if (ch != ColorChannel.skin) ch,
];

/// The channels every design must have a colour for (as
/// [CharacterDesign.validate] checks): a part can't go back to "its own"
/// colour in these, there is none.
const requiredChannels = {
  ColorChannel.skin,
  ColorChannel.hair,
  ColorChannel.eye,
  ColorChannel.top,
  ColorChannel.accent,
  ColorChannel.under,
  ColorChannel.bottom,
  ColorChannel.shoe,
  ColorChannel.sole,
};

/// Whether any colour of [part] has been chosen (it is not all its own).
bool hasOwnColours(CharacterDesign d, FacetPart part) => partChannels(part)
    .any((ch) => !requiredChannels.contains(ch) && d.colors.containsKey(ch));

/// [d] with [part] back in its own colours (the required ones stay).
CharacterDesign resetColours(CharacterDesign d, FacetPart part) => withColors(
  d,
  const {},
  clear: [
    for (final ch in partChannels(part))
      if (!requiredChannels.contains(ch)) ch,
  ],
);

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

/// The accessories that look exactly like their first colourway while no
/// colours of their own are set (their painter starts from it): their
/// colourway row shows that colourway as chosen, so the first press
/// right never "changes" to what is already on show. (test/wear_test.dart
/// checks the list against the painted pages.)
const ownLooksLikeFirstColourway = {
  'face_round_wood',
  'face_flip_shades',
  'face_spiral_nerd',
  'face_tiny_oval',
  'face_chunky_gold_arm',
  'face_soft_square_fade',
  'face_hex_tortoise',
  'face_3d_paper',
  'face_3d_paper_stripe',
  'face_3d_paper_stars',
  'face_3d_rainbow',
  'face_3d_shutter',
  'mask_face_pleated',
  'neck_cuban_chain',
  'neck_rope_chain',
  'neck_box_chain',
  'neck_fine_five',
  'neck_layered_trio',
  'neck_big_star',
  'wrist_slap',
  'wrist_beads',
  'wrist_spiked_cuff',
  'wrist_pyramid_cuff',
  'wrist_jelly_watch',
  'wrist_bangles',
  'wrist_jelly_bands',
  'wrist_friendship',
  'bag_bum_colourblock',
  'bag_mini_backpack_suede',
  'bag_mini_backpack_patent',
  'bag_round_studded',
  'bag_crossbody_pouch',
  'jewels_cuffs',
  'jewels_rings',
  'jewels_beads',
  'jewels_shells',
  'ear_bamboo_hoop',
  'ear_bamboo_triangle',
  'ear_big_hoop',
  'ear_huggie',
  'ear_drop_cassette',
  'ear_drop_cube',
  'ear_drop_bolt',
  'ear_drop_skate',
  'ear_drop_peace',
  'ear_critter_stud',
  'ear_cuff',
  'ring_mood',
  'ring_swirl',
  'ring_eyeball',
  'ring_smiley',
  'ring_signet',
  'ring_chunky',
  'ring_smiley_eyeball',
  'belt_studded',
  'belt_star_buckle',
  'chain_wallet_double',
  'chain_wallet_dagger',
  'strap_leg_heart',
  'strap_thigh_holster',
};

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

// ------------------------------------------------------------ prints

/// The top [d] wears.
TopPart? topOf(CharacterDesign d) => FacetParts.top(d.top);

bool _family(String id, List<String> families) =>
    families.any((f) => id.startsWith('${f}_'));

/// Whether the top [id] shows an all-over pattern (tees and knits paint
/// one; the kit keeps no flag for it, so this goes by the family in the
/// id).
bool topTakesAllOver(String id) => _family(id, const ['tee', 'knit']);

/// Whether the top [id] shows a print down its sleeves (the long-sleeved
/// tee, sweats, hoodies and knits).
bool topTakesSleevePrint(String id) =>
    id.startsWith('tee_long') || _family(id, const ['sweat', 'hoodie', 'knit']);

/// Whether the top [id] takes a treatment (the tees so far).
bool topTakesTreatment(String id) => _family(id, const ['tee']);

/// Whether [id] is a pattern knitted in, not printed on.
bool isKnitPattern(String id) => id.startsWith('knit_');

/// The groups the chest prints come in, by the family in their ids.
const printGroups = <(String, String)>[
  ('small', 'Small marks'),
  ('graphic', 'Graphics'),
  ('crest', 'Team crests'),
  ('knit', 'Knitted in'),
  ('owner', 'Owner art'),
  ('parody', 'Parody'),
];

/// The group of [printGroups] the chest print [id] is in.
String printGroup(String id) {
  if (chestPrint(id) != null) return 'small';
  for (final g in const ['crest', 'knit', 'owner', 'parody']) {
    if (id.startsWith('${g}_')) return g;
  }
  return 'graphic';
}

/// What a treatment is called.
String treatmentLabel(String id) => switch (id) {
  Treatment.distressed => 'Distressed',
  Treatment.tieDye => 'Tie-dye',
  _ => wearChannelLabel(id.replaceAll('_', ' ')),
};

/// The word of a word print ("COMETS" of `word:COMETS`), or null.
String? wordOf(String? print) => print != null && print.startsWith(wordPrint)
    ? print.substring(wordPrint.length)
    : null;

/// [d] with [text] across the chest (what there are letters for, in
/// capitals; nothing left: no print).
CharacterDesign withWord(CharacterDesign d, String text) {
  final t = pixelText(text);
  return withField(d, 'print', t.isEmpty ? null : '$wordPrint$t');
}

/// Whether [d]'s top can show under an open jacket (bulky ones cannot:
/// a jacket over them is zipped).
bool topGoesUnderOpen(CharacterDesign d) => topOf(d)?.fit != null;

/// [d] with the jacket [id] over its top (null: none), zipped where the
/// top cannot show under an open one.
CharacterDesign withJacket(CharacterDesign d, String? id) => id == null
    ? d.withoutOuter
    : d.copyWith(outer: id, outerOpen: d.outerOpen && topGoesUnderOpen(d));

/// [d] with other prints (the same for the same [seed]), where its top
/// takes them.
CharacterDesign shufflePrints(CharacterDesign d, int seed) {
  final rnd = math.Random(seed);
  String? pick(List<String> ids, int noneIn) =>
      ids.isEmpty || rnd.nextInt(noneIn) == 0
      ? null
      : ids[rnd.nextInt(ids.length)];
  final prints = takesPrints(d);
  var out = withPrints(
    d,
    print: prints ? pick(frontPrintsFor(d), 6) : d.print,
    backPrint: prints && !isJersey(d)
        ? pick([
            for (final id in backPrintIds())
              if (id != jerseyBack) id,
          ], 2)
        : d.backPrint,
    allOver: topTakesAllOver(d.top) && rnd.nextInt(4) == 0
        ? pick(allOverIds, 99)
        : null,
    treatment: topTakesTreatment(d.top) ? pick(Treatment.all, 2) : null,
  );
  out = withField(
    out,
    'sleevePrint',
    topTakesSleevePrint(d.top) ? pick(sleevePrintIds, 2) : null,
  );
  return out;
}
