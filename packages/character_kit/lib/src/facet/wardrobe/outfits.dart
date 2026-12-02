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
    this.colors = const {},
  });
  final String id, label, top, bottom, shoes;
  final String? print;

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
    accessories: d.accessories,
    colors: {
      for (final e in d.colors.entries)
        // (Shades are worked out again from the new colours.)
        if (!_shades.contains(e.key)) e.key: e.value,
      ...colors,
    },
    print: print,
  );

  static const _shades = [
    ColorChannel.topShade,
    ColorChannel.accentShade,
    ColorChannel.bottomShade,
    ColorChannel.shoeShade,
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
];
