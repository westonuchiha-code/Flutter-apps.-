import '../design.dart';
import '../parts.dart';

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
    this.outer,
    this.outerOpen = true,
    this.accessories = const {},
    this.colors = const {},
  });
  final String id, label, top, bottom, shoes;
  final String? print;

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
    socks: d.socks,
    accessories: {...d.accessories, ...accessories},
    colors: {
      for (final e in d.colors.entries)
        // (Shades are worked out again from the new colours.)
        if (!_shades.contains(e.key)) e.key: e.value,
      ...colors,
    },
    print: print,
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
  for (final o in wardrobeOutfits) {
    if (o.id == id) return o;
  }
  return null;
}
