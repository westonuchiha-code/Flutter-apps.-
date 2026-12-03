/// An item as the Character Creator makes one (a ride: skateboard, bike,
/// motor scooter): plain data, saved as its own Asset Locker kind.
///
/// (apps/character_creator uses these: its subject.dart exports them.)
library;

import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;

/// The option of a slot that means "my own painting" (a deck graphic),
/// and where a skateboard's is kept in [ItemDesign.art].
const ownArt = 'own', deckArt = 'deck';

/// A decal or sticker placed on an item: a print ([art]) on a [part] (one
/// of the ride type's decal surfaces), where ([u], [v], 0..1 across the
/// surface: u left to right and v nose to tail, seen facing the surface
/// with the nose up), how big ([size]: its longer side as a share of the
/// surface's width), turned ([turn]: radians clockwise) and mirrored.
class ItemDecal {
  const ItemDecal({
    required this.part,
    required this.art,
    this.u = 0.5,
    this.v = 0.5,
    this.size = 0.3,
    this.turn = 0,
    this.mirror = false,
  });
  final String part, art;
  final double u, v, size, turn;
  final bool mirror;

  ItemDecal copyWith({
    String? part,
    String? art,
    double? u,
    double? v,
    double? size,
    double? turn,
    bool? mirror,
  }) => ItemDecal(
    part: part ?? this.part,
    art: art ?? this.art,
    u: u ?? this.u,
    v: v ?? this.v,
    size: size ?? this.size,
    turn: turn ?? this.turn,
    mirror: mirror ?? this.mirror,
  );

  Map<String, Object?> toJson() => {
    'part': part,
    'art': art,
    'u': u,
    'v': v,
    'size': size,
    'turn': turn,
    if (mirror) 'mirror': true,
  };

  factory ItemDecal.fromJson(Map j) => ItemDecal(
    part: j['part'] as String? ?? '',
    art: j['art'] as String? ?? '',
    u: (j['u'] as num?)?.toDouble() ?? 0.5,
    v: (j['v'] as num?)?.toDouble() ?? 0.5,
    size: (j['size'] as num?)?.toDouble() ?? 0.3,
    turn: (j['turn'] as num?)?.toDouble() ?? 0,
    mirror: j['mirror'] == true,
  );
}

/// A ride's design. What each map may hold is listed by the ride type's
/// registry (`RideKit.of(type)`): [parts], [styles] and [materials] by
/// slot id, [colors] (opaque ARGB) by channel id, [decals] on its decal
/// surfaces, [addOns] by slot id (any number each).
class ItemDesign {
  const ItemDesign({
    required this.type,
    this.name = 'Ride',
    this.parts = const {},
    this.styles = const {},
    this.materials = const {},
    this.colors = const {},
    this.decals = const [],
    this.addOns = const {},
    this.art = const {},
  });

  static const kind = 'ride';
  static const version = 1;

  /// 'skateboard' (later 'bike', 'scooter').
  final String type;
  final String name;
  final Map<String, String> parts, styles, materials;
  final Map<String, int> colors;
  final List<ItemDecal> decals;
  final Map<String, List<String>> addOns;

  /// Pictures painted for this ride, by what wears them (a skateboard's
  /// 'deck': its own graphic). They travel inside the design, so a saved
  /// ride needs nothing else to look the same anywhere.
  final Map<String, PaintedArt> art;

  ItemDesign copyWith({
    String? type,
    String? name,
    Map<String, String>? parts,
    Map<String, String>? styles,
    Map<String, String>? materials,
    Map<String, int>? colors,
    List<ItemDecal>? decals,
    Map<String, List<String>>? addOns,
    Map<String, PaintedArt>? art,
  }) => ItemDesign(
    type: type ?? this.type,
    name: name ?? this.name,
    parts: parts ?? this.parts,
    styles: styles ?? this.styles,
    materials: materials ?? this.materials,
    colors: colors ?? this.colors,
    decals: decals ?? this.decals,
    addOns: addOns ?? this.addOns,
    art: art ?? this.art,
  );

  Map<String, Object?> toJson() => {
    'kind': kind,
    'version': version,
    'type': type,
    'name': name,
    'parts': parts,
    if (styles.isNotEmpty) 'styles': styles,
    if (materials.isNotEmpty) 'materials': materials,
    'colors': colors,
    if (decals.isNotEmpty) 'decals': [for (final d in decals) d.toJson()],
    if (addOns.isNotEmpty) 'addOns': addOns,
    if (art.isNotEmpty)
      'art': {for (final e in art.entries) e.key: e.value.toJson()},
  };

  factory ItemDesign.fromJson(Object? j) {
    if (j is! Map || j['kind'] != kind) {
      throw const FormatException('Not a ride');
    }
    Map<String, String> strings(Object? m) => {
      if (m is Map)
        for (final e in m.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
    };
    return ItemDesign(
      type: j['type'] as String? ?? 'skateboard',
      name: j['name'] as String? ?? 'Ride',
      parts: strings(j['parts']),
      styles: strings(j['styles']),
      materials: strings(j['materials']),
      colors: {
        if (j['colors'] case final Map m)
          for (final e in m.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toInt(),
      },
      decals: [
        if (j['decals'] case final List l)
          for (final d in l)
            if (d is Map) ItemDecal.fromJson(d),
      ],
      addOns: {
        if (j['addOns'] case final Map m)
          for (final e in m.entries)
            if (e.key is String && e.value is List)
              e.key as String: [
                for (final x in e.value as List)
                  if (x is String) x,
              ],
      },
      art: {
        if (j['art'] case final Map m)
          for (final e in m.entries)
            if (e.key is String) e.key as String: ?PaintedArt.fromJson(e.value),
      },
    );
  }
}
