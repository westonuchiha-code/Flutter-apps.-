import '../design.dart';
import '../parts.dart';
import 'parody_pack.dart';

/// A whole look from the wardrobe: a part per slot with its colours, to
/// put on any character ([Outfit.on]); the character keeps its own body,
/// face, hair and skin.
class Outfit {
  const Outfit({
    required this.id,
    required this.label,
    required this.top,
    required this.bottom,
    required this.shoes,
    this.print,
    this.backPrint,
    this.number,
    this.outer,
    this.outerOpen = true,
    this.accessories = const {},
    this.socks,
    this.colors = const {},
  });
  final String id, label, top, bottom, shoes;
  final String? print, backPrint, number;

  /// Socks (a `SockPart` id); the character's own if not given.
  final String? socks;

  /// Outerwear over the top, and whether it is worn open.
  final String? outer;
  final bool outerOpen;

  /// What goes in the accessory slots (the character's own stay in the
  /// slots this leaves empty).
  final Map<PartSlot, String> accessories;

  /// Clothes colours by [ColorChannel].
  final Map<String, int> colors;

  /// [d] dressed in this look.
  CharacterDesign on(CharacterDesign d) => CharacterDesign(
    name: d.name,
    body: d.body,
    proportions: d.proportions,
    face: d.face,
    hair: d.hair,
    top: top,
    bottom: bottom,
    shoes: shoes,
    socks: socks ?? d.socks,
    accessories: {...d.accessories, ...accessories},
    finishes: d.finishes,
    colors: {
      for (final e in d.colors.entries)
        // (Shades are worked out again from the new colours.)
        if (!_shades.contains(e.key)) e.key: e.value,
      ...colors,
    },
    print: print,
    backPrint: backPrint,
    number: number,
    outer: outer,
    outerOpen: outerOpen,
  );

  static const _shades = [
    ColorChannel.topShade,
    ColorChannel.accentShade,
    ColorChannel.bottomShade,
    ColorChannel.shoeShade,
    ColorChannel.outerShade,
    ColorChannel.trimShade,
    ColorChannel.hatShade,
    ColorChannel.hatAccentShade,
    ColorChannel.metalShade,
  ];
}

/// Looks put together from the wardrobe (WARDROBE_CATALOG.md, section 6).
const wardrobeOutfits = [
  Outfit(
    id: 'tee_and_jeans',
    label: 'Planet tee, baggy jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'ringedPlanet',
    colors: {
      ColorChannel.top: 0xFFF1E6CF,
      ColorChannel.accent: 0xFFF46A2C,
      ColorChannel.under: 0xFF1F2B5A,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'tee_and_jeans_night',
    label: 'Number tee, indigo jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'bigNumber',
    colors: {
      ColorChannel.top: 0xFF23232C,
      ColorChannel.accent: 0xFFD8A83A,
      ColorChannel.under: 0xFFD02A2A,
      ColorChannel.bottom: 0xFF2C3C70,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFC79A57,
    },
  ),
  Outfit(
    id: 'tee_and_jeans_butter',
    label: 'Ghost tee, black jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'pixelGhost',
    colors: {
      ColorChannel.top: 0xFFF2C230,
      ColorChannel.accent: 0xFF1F2B5A,
      ColorChannel.under: 0xFFF1E6CF,
      ColorChannel.bottom: 0xFF26262E,
      ColorChannel.shoe: 0xFFEFE6D0,
      ColorChannel.sole: 0xFF1F2B5A,
    },
  ),
  // Big prints (print panels: see `print_panel.dart`).
  Outfit(
    id: 'tee_monsters',
    label: 'Monsters tee (GET READY on the back), baggy jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'monster_lineup',
    backPrint: 'monster_lineup_back',
    colors: {
      ColorChannel.top: 0xFFF1E6CF,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'tee_tiger_night',
    label: 'Tiger tee, indigo jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'tiger_rawr',
    colors: {
      ColorChannel.top: 0xFF23232C,
      ColorChannel.bottom: 0xFF2C3C70,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFC79A57,
    },
  ),
  Outfit(
    id: 'tee_zoot',
    label: 'ZOOT tee, black jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'bubble_word',
    colors: {
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.bottom: 0xFF26262E,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  // SLACKR: our own attitude-tee brand, in faded colours.
  Outfit(
    id: 'slackr_purple',
    label: 'SLACKR logo tee (skate fall on the back), washed purple',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'slackr_logo',
    backPrint: 'slackr_skate_back',
    colors: {
      ColorChannel.top: 0xFF7A5C93,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'slackr_forest',
    label: 'SLACKR "BRB NEVER" tee, forest green',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'slackr_brb_never',
    colors: {
      ColorChannel.top: 0xFF2F5A41,
      ColorChannel.bottom: 0xFF26262E,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFC79A57,
    },
  ),
  Outfit(
    id: 'slackr_charcoal',
    label: 'SLACKR "TOTALLY NOT TRYING" tee, charcoal',
    top: 'tee_boxy_oversized',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'slackr_not_trying',
    backPrint: 'slackr_skate_back',
    colors: {
      ColorChannel.top: 0xFF3A3A42,
      ColorChannel.bottom: 0xFF2F5A41,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  // Jerseys: the team on the chest, the wearer's name and number behind.
  Outfit(
    id: 'jersey_comets',
    label: 'COMETS 23 basketball jersey, baggy jeans',
    top: 'jersey_basketball_tank',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'crest_comets_23',
    colors: {
      ColorChannel.top: 0xFF1B2452,
      ColorChannel.accent: 0xFFFFB81C,
      ColorChannel.under: 0xFFF8F6EE,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'jersey_river_rats',
    label: 'RIVER RATS 7 basketball jersey, track pants',
    top: 'jersey_basketball_tank',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'crest_river_rats_7',
    colors: {
      ColorChannel.top: 0xFF1A1C24,
      ColorChannel.accent: 0xFF16A6A0,
      ColorChannel.under: 0xFFF8F6EE,
      ColorChannel.bottom: 0xFF1A1C24,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'jersey_walrus',
    label: 'Walrus hockey jersey (name and 31 behind), baggy jeans',
    top: 'jersey_hockey',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'crest_walrus',
    number: '31',
    colors: {
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.accent: 0xFF1F3A7A,
      ColorChannel.under: 0xFFD0283A,
      ColorChannel.bottom: 0xFF2C3C70,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'jersey_walrus_navy',
    label: 'Walrus hockey jersey, navy, track pants',
    top: 'jersey_hockey',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'crest_walrus',
    number: '8',
    colors: {
      ColorChannel.top: 0xFF1F3A7A,
      ColorChannel.accent: 0xFFD0283A,
      ColorChannel.under: 0xFFF4F2EA,
      ColorChannel.bottom: 0xFF1A1C24,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'shooting_comets',
    label: 'COMETS shooting shirt, track pants',
    top: 'shirt_shooting_warmup',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'word:COMETS',
    colors: {
      ColorChannel.top: 0xFF1B2452,
      ColorChannel.accent: 0xFFFFB81C,
      ColorChannel.under: 0xFFF8F6EE,
      ColorChannel.bottom: 0xFF1B2452,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  Outfit(
    id: 'shooting_river_rats',
    label: 'RIVER RATS shooting shirt (name and 7 behind), baggy jeans',
    top: 'shirt_shooting_warmup',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'word:RIVER RATS',
    backPrint: 'name_number',
    number: '7',
    colors: {
      ColorChannel.top: 0xFF16A6A0,
      ColorChannel.accent: 0xFF1A1C24,
      ColorChannel.under: 0xFFF8F6EE,
      ColorChannel.bottom: 0xFF2C3C70,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
    },
  ),
  // `look_crew_track`: the track suit, open over a tee.
  Outfit(
    id: 'crew_track',
    label: 'Track suit, open over a tee',
    top: 'tee_boxy_oversized',
    outer: 'jacket_track_stripe',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'ringedPlanet',
    colors: _tealSuit,
  ),
  Outfit(
    id: 'crew_track_zipped',
    label: 'Track suit, zipped up',
    top: 'tee_boxy_oversized',
    outer: 'jacket_track_stripe',
    outerOpen: false,
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'ringedPlanet',
    colors: _tealSuit,
  ),
  Outfit(
    id: 'crew_track_tangerine',
    label: 'Tangerine track top, navy pants',
    top: 'tee_boxy_oversized',
    outer: 'jacket_track_stripe',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'bigNumber',
    colors: {
      ColorChannel.outer: 0xFFF37B28,
      ColorChannel.trim: 0xFFF6F1E4,
      ColorChannel.top: 0xFFF6F1E4,
      ColorChannel.accent: 0xFF1F2B5A,
      ColorChannel.under: 0xFFD02A2A,
      ColorChannel.bottom: 0xFF1F2B5A,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFF1F2B5A,
    },
  ),
  Outfit(
    id: 'crew_track_night',
    label: 'Black and grey track suit over jeans',
    top: 'tee_boxy_oversized',
    outer: 'jacket_track_stripe',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'pixelGhost',
    colors: {
      ColorChannel.outer: 0xFF1E1E26,
      ColorChannel.trim: 0xFF9DA2AE,
      ColorChannel.top: 0xFFD02A2A,
      ColorChannel.accent: 0xFFF6F1E4,
      ColorChannel.under: 0xFF1E1E26,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFC79A57,
    },
  ),
  // The hats and the chain (`look_crew_track` with its snapback and
  // medallion; the bucket-hat tee and jeans; the beanie).
  Outfit(
    id: 'bucket_tee',
    label: 'Bucket hat, medallion, tee and jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    accessories: {
      PartSlot.head: 'hat_bucket_soft',
      PartSlot.neck: 'neck_gold_medallion',
    },
    colors: {
      ColorChannel.top: 0xFFF2C230,
      ColorChannel.accent: 0xFFF46A2C,
      ColorChannel.under: 0xFF1F2B5A,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
      ColorChannel.hat: 0xFF6C8EBF,
      ColorChannel.metal: 0xFFD8A83A,
    },
  ),
  Outfit(
    id: 'crew_track_snapback',
    label: 'Track suit, snapback and medallion',
    top: 'tee_boxy_oversized',
    outer: 'jacket_track_stripe',
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    accessories: {
      PartSlot.head: 'hat_snapback_flat',
      PartSlot.neck: 'neck_gold_medallion',
    },
    colors: {
      ColorChannel.outer: 0xFF1F8F8F,
      ColorChannel.trim: 0xFFF1E6CF,
      ColorChannel.top: 0xFFF1E6CF,
      ColorChannel.accent: 0xFFF1E6CF,
      ColorChannel.under: 0xFF1F2B5A,
      ColorChannel.bottom: 0xFF1F8F8F,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFE9E5DA,
      ColorChannel.hat: 0xFFCF3030,
      ColorChannel.metal: 0xFFD8A83A,
    },
  ),
  Outfit(
    id: 'crew_track_snapback_back',
    label: 'Tangerine track top, snapback backwards',
    top: 'tee_boxy_oversized',
    outer: 'jacket_track_stripe',
    outerOpen: false,
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_sneaker_white_chunky',
    accessories: {
      PartSlot.head: 'hat_snapback_flat_back',
      PartSlot.neck: 'neck_gold_medallion',
    },
    colors: {
      ColorChannel.outer: 0xFFF37B28,
      ColorChannel.trim: 0xFFF6F1E4,
      ColorChannel.top: 0xFFF6F1E4,
      ColorChannel.accent: 0xFFD8A83A,
      ColorChannel.under: 0xFFD02A2A,
      ColorChannel.bottom: 0xFF1F2B5A,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFF1F2B5A,
      ColorChannel.hat: 0xFF1D2A4F,
      ColorChannel.metal: 0xFFD8A83A,
    },
  ),
  Outfit(
    id: 'beanie_tee',
    label: 'Beanie, number tee and jeans',
    top: 'tee_boxy_oversized',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'bigNumber',
    accessories: {PartSlot.head: 'hat_beanie_cuff'},
    colors: {
      ColorChannel.top: 0xFF23232C,
      ColorChannel.accent: 0xFFD8A83A,
      ColorChannel.under: 0xFFD02A2A,
      ColorChannel.bottom: 0xFF2C3C70,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFC79A57,
      ColorChannel.hat: 0xFF7E1F2E,
    },
  ),
  // `look_windbreaker_boy`: windbreaker, tee, baggy jeans, beanie; and
  // the same shell zipped over track pants and work boots.
  Outfit(
    id: 'windbreaker_jeans',
    label: 'Windbreaker open, jeans, beanie, boots',
    top: 'tee_boxy_oversized',
    outer: 'jacket_windbreaker_colourblock',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_work_boot_timber',
    print: 'pixelGhost',
    accessories: {PartSlot.head: 'hat_beanie_cuff'},
    colors: {
      ColorChannel.outer: 0xFFA9ABB2,
      ColorChannel.trim: 0xFFD23B2E,
      ColorChannel.accent: 0xFFF4F2EA,
      ColorChannel.top: 0xFF23232C,
      ColorChannel.under: 0xFFD23B2E,
      ColorChannel.bottom: 0xFF7C9CC2,
      ColorChannel.shoe: 0xFFC79A57,
      ColorChannel.sole: 0xFFD8B070,
      ColorChannel.hat: 0xFFEDEDEA,
    },
  ),
  Outfit(
    id: 'windbreaker_track',
    label: 'Windbreaker zipped, track pants, boots',
    top: 'tee_boxy_oversized',
    outer: 'jacket_windbreaker_colourblock',
    outerOpen: false,
    bottom: 'pants_track_sidestripe',
    shoes: 'shoe_work_boot_timber',
    accessories: {PartSlot.head: 'hat_snapback_flat'},
    colors: {
      ColorChannel.outer: 0xFF1F6B52,
      ColorChannel.trim: 0xFF1B2A4A,
      ColorChannel.accent: 0xFFD8A83A,
      ColorChannel.top: 0xFFF1E6CF,
      ColorChannel.under: 0xFF1B2A4A,
      ColorChannel.bottom: 0xFF1B2A4A,
      ColorChannel.shoe: 0xFFC79A57,
      ColorChannel.sole: 0xFFD8B070,
      ColorChannel.hat: 0xFF1B2A4A,
    },
  ),
  Outfit(
    id: 'windbreaker_rwb',
    label: 'Red, white and blue windbreaker, black jeans',
    top: 'tee_boxy_oversized',
    outer: 'jacket_windbreaker_colourblock',
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_sneaker_white_chunky',
    print: 'ringedPlanet',
    colors: {
      ColorChannel.outer: 0xFFD02A2A,
      ColorChannel.trim: 0xFFF4F2EA,
      ColorChannel.accent: 0xFF2F5FC4,
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.under: 0xFF1F2B5A,
      ColorChannel.bottom: 0xFF26262E,
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.sole: 0xFF1F2B5A,
    },
  ),
  Outfit(
    id: 'windbreaker_rain',
    label: 'Rain-yellow windbreaker zipped, jeans, black boots',
    top: 'tee_boxy_oversized',
    outer: 'jacket_windbreaker_colourblock',
    outerOpen: false,
    bottom: 'jeans_baggy_wide',
    shoes: 'shoe_work_boot_timber',
    accessories: {PartSlot.head: 'hat_bucket_soft'},
    colors: {
      ColorChannel.outer: 0xFFF2D130,
      ColorChannel.trim: 0xFF1F2B5A,
      ColorChannel.accent: 0xFFF4F2EA,
      ColorChannel.top: 0xFFF4F2EA,
      ColorChannel.under: 0xFF1F2B5A,
      ColorChannel.bottom: 0xFF2C3C70,
      ColorChannel.shoe: 0xFF2C2C32,
      ColorChannel.sole: 0xFF4A4A52,
      ColorChannel.hat: 0xFF22222A,
    },
  ),
];

const _tealSuit = {
  ColorChannel.outer: 0xFF1F8F8F,
  ColorChannel.trim: 0xFFF1E6CF,
  ColorChannel.top: 0xFFF1E6CF,
  ColorChannel.accent: 0xFFF46A2C,
  ColorChannel.under: 0xFF1F2B5A,
  ColorChannel.bottom: 0xFF1F8F8F,
  ColorChannel.shoe: 0xFFF4F4F0,
  ColorChannel.sole: 0xFFE9E5DA,
};

/// The look called [id].
Outfit? wardrobeOutfit(String id) {
  // (The Parody Pack is a list of its own: see `parody_pack.dart`.)
  for (final o in [...wardrobeOutfits, ...parodyOutfits]) {
    if (o.id == id) return o;
  }
  return null;
}
