/// What a small piece of jewellery is made of, and its colour: the choice
/// a face style with a piercing offers (and, in time, other small
/// accessories). Plain data; `wardrobe/materials.dart` has each
/// material's shine.
library;

/// A material small things are made of.
enum JewelMaterial {
  steel('Surgical steel', 0xFFC0C4CC),
  gold('Gold', 0xFFD8A83A),
  roseGold('Rose gold', 0xFFE0A08C),
  blackSteel('Black steel', 0xFF2E2E34),

  /// Anodised titanium: any colour, with a metal's shine.
  anodized('Anodised titanium', 0xFF6A4FD0, tintable: true),

  /// Glossy plastic: flat colour, one hard glint.
  plastic('Glossy plastic', 0xFFFF4FA0, tintable: true),

  /// Matte rubber or silicone: no glint at all (bright neon is just a
  /// colour).
  rubber('Matte rubber', 0xFFA6E22E, tintable: true),

  /// Clear acrylic or glass: the skin shows through its colour.
  acrylic('Clear acrylic', 0xFF7FD8F0, tintable: true, clear: true),

  /// Enamel: deep colour under a glaze.
  enamel('Enamel', 0xFF17171B, tintable: true);

  const JewelMaterial(
    this.label,
    this.color, {
    this.tintable = false,
    this.clear = false,
  });
  final String label;

  /// Its own colour (ARGB): what it is, or what it is until one is
  /// chosen for it.
  final int color;

  /// Whether it can be any colour.
  final bool tintable;

  /// Whether what is behind it shows through.
  final bool clear;

  static JewelMaterial? named(Object? n) {
    for (final v in values) {
      if (v.name == n) return v;
    }
    return null;
  }
}

/// A piece of jewellery's material and colour.
class Jewel {
  const Jewel([this.material = JewelMaterial.steel, int? color])
    : _color = color;
  final JewelMaterial material;
  final int? _color;

  /// Its colour: the one chosen, if its material takes one; else the
  /// material's own.
  int get color =>
      material.tintable ? _color ?? material.color : material.color;

  Map<String, Object?> toJson() => {
    'material': material.name,
    if (material.tintable && _color != null) 'color': _color,
  };

  /// Reads [toJson]'s map (null for anything else).
  static Jewel? fromJson(Object? j) {
    if (j is! Map) return null;
    return Jewel(
      JewelMaterial.named(j['material']) ?? JewelMaterial.steel,
      j['color'] is num ? (j['color'] as num).toInt() : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Jewel && other.material == material && other.color == color;

  @override
  int get hashCode => Object.hash(material, color);
}
