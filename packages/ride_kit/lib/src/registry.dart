/// What each ride type is made of: its slots and their options, colour
/// channels, decal surfaces and camera shots, for the creator to list;
/// and what makes a design buildable ([RideKit.validate], [repair],
/// [shuffle]).
library;

import 'dart:math' as math;

import 'design.dart';
import 'skateboard/parts.dart';

/// Which map of an [ItemDesign] a slot's choice is kept in.
enum RideSlotKind { part, style, material, addOn }

/// One choice in a slot.
class RideOption {
  const RideOption(
    this.id,
    this.label, {
    this.era = '',
    this.note = '',
    this.colorways = const [],
  });
  final String id, label;

  /// Ready-made colours that suit it (a deck graphic's colourways): the
  /// creator can offer them, and [RideKit.shuffle] picks from them.
  final List<RideColorway> colorways;

  /// The years it belongs to ('70s', '80s', '90s+'), if any.
  final String era;
  final String note;
}

/// A named set of colours by channel id.
class RideColorway {
  const RideColorway(this.label, this.colors);
  final String label;
  final Map<String, int> colors;

  /// [d] in these colours.
  ItemDesign applyTo(ItemDesign d) =>
      d.copyWith(colors: {...d.colors, ...colors});
}

/// A slot: one thing to choose ([RideSlotKind.addOn]: any number of).
/// Slots of different kinds may share an id (the trucks' part, material
/// and style).
class RideSlot {
  const RideSlot(
    this.kind,
    this.id,
    this.label,
    this.options, {
    required this.area,
    this.when,
  });
  final RideSlotKind kind;
  final String id, label;
  final List<RideOption> options;

  /// The category ([RideArea.id]) the creator shows it under.
  final String area;

  /// Whether it matters for a design (null: always). A slot that does
  /// not is still kept in the design; the creator can hide it.
  final bool Function(ItemDesign d)? when;

  /// What a design without a choice here is built with (an add-on:
  /// nothing).
  String get start => options.first.id;

  bool has(String id) => options.any((o) => o.id == id);

  RideOption? option(String id) {
    for (final o in options) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// The choice [d] makes here (its [start] if it makes none or one that
  /// does not exist). Not for add-ons: see [addOnsIn].
  String valueIn(ItemDesign d) {
    final v = switch (kind) {
      RideSlotKind.part => d.parts[id],
      RideSlotKind.style => d.styles[id],
      RideSlotKind.material => d.materials[id],
      RideSlotKind.addOn => null,
    };
    return v != null && has(v) ? v : start;
  }

  /// The add-ons of this slot that [d] has.
  List<String> addOnsIn(ItemDesign d) => [
    for (final a in d.addOns[id] ?? const <String>[])
      if (has(a)) a,
  ];

  /// [d] with [option] chosen here (an add-on: switched on or off).
  ItemDesign setIn(ItemDesign d, String option) => switch (kind) {
    RideSlotKind.part => d.copyWith(parts: {...d.parts, id: option}),
    RideSlotKind.style => d.copyWith(styles: {...d.styles, id: option}),
    RideSlotKind.material => d.copyWith(
      materials: {...d.materials, id: option},
    ),
    RideSlotKind.addOn => d.copyWith(
      addOns: {
        ...d.addOns,
        id: [
          for (final a in d.addOns[id] ?? const <String>[])
            if (a != option) a,
          if (!(d.addOns[id] ?? const <String>[]).contains(option)) option,
        ],
      },
    ),
  };
}

/// A colour of the ride the owner picks (opaque ARGB).
class RideChannel {
  const RideChannel(
    this.id,
    this.label,
    this.start,
    this.swatches, {
    required this.area,
    this.when,
  });
  final String id, label;
  final int start;

  /// Colours to offer first (any colour is allowed).
  final List<int> swatches;
  final String area;
  final bool Function(ItemDesign d)? when;

  int valueIn(ItemDesign d) => 0xFF000000 | (d.colors[id] ?? start);
}

/// A surface decals can be put on ([ItemDecal.part]).
class RideSurface {
  const RideSurface(this.id, this.label, this.shot);
  final String id, label, shot;
}

/// A category of the creator, and the camera shot that shows it.
class RideArea {
  const RideArea(this.id, this.label, this.shot);
  final String id, label, shot;
}

/// A kind of ride: everything the creator needs to list its choices.
class RideType {
  const RideType({
    required this.id,
    required this.label,
    required this.areas,
    required this.slots,
    required this.channels,
    required this.surfaces,
    required this.shots,
    required this.start,
    required this.presets,
    this.stickers = const [],
  });
  final String id, label;
  final List<RideArea> areas;
  final List<RideSlot> slots;
  final List<RideChannel> channels;
  final List<RideSurface> surfaces;

  /// The names of its camera shots (`Ride.shot`); 'full' is always one.
  final List<String> shots;

  /// What a new one starts as, and ready-made ones.
  final ItemDesign start;
  final List<ItemDesign> presets;

  /// The kit's own sticker pictures, (id, label): what [ItemDecal.art]
  /// can be besides a word label, a character print's id or a picture
  /// handed to the builder.
  final List<(String, String)> stickers;

  RideSlot? slot(RideSlotKind kind, String id) {
    for (final s in slots) {
      if (s.kind == kind && s.id == id) return s;
    }
    return null;
  }

  RideChannel? channel(String id) {
    for (final c in channels) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// The ride types, and the rules their designs follow.
abstract final class RideKit {
  static final Map<String, RideType> types = {
    skateboardType.id: skateboardType,
  };

  static RideType? of(String type) => types[type];

  /// What is wrong with [d] in words (empty: it can be built). A slot or
  /// colour left out is fine (it is built with the slot's start); one
  /// that does not exist is not.
  static List<String> validate(ItemDesign d) {
    final t = of(d.type);
    if (t == null) return ['Unknown kind of ride: ${d.type}'];
    final out = <String>[];
    void check(RideSlotKind kind, Map<String, String> chosen) {
      for (final e in chosen.entries) {
        final s = t.slot(kind, e.key);
        if (s == null) {
          out.add('A ${t.label.toLowerCase()} has no ${kind.name} "${e.key}"');
        } else if (!s.has(e.value)) {
          out.add('Unknown ${s.label.toLowerCase()}: ${e.value}');
        }
      }
    }

    check(RideSlotKind.part, d.parts);
    check(RideSlotKind.style, d.styles);
    check(RideSlotKind.material, d.materials);
    for (final e in d.addOns.entries) {
      final s = t.slot(RideSlotKind.addOn, e.key);
      if (s == null) {
        out.add('A ${t.label.toLowerCase()} has no add-on "${e.key}"');
        continue;
      }
      for (final a in e.value) {
        if (!s.has(a)) out.add('Unknown ${s.label.toLowerCase()}: $a');
      }
    }
    for (final e in d.colors.entries) {
      if (t.channel(e.key) == null) {
        out.add('A ${t.label.toLowerCase()} has no colour "${e.key}"');
      } else if ((e.value >> 24) & 255 != 255) {
        out.add('The colour "${e.key}" must be solid');
      }
    }
    for (final c in d.decals) {
      if (!t.surfaces.any((s) => s.id == c.part)) {
        out.add('Decals cannot go on "${c.part}"');
      } else if (!_decalFits(c)) {
        out.add('A decal on "${c.part}" is off its surface');
      }
    }
    return out;
  }

  static bool _decalFits(ItemDecal c) =>
      c.u >= 0 &&
      c.u <= 1 &&
      c.v >= 0 &&
      c.v <= 1 &&
      c.size > 0 &&
      c.size <= 2 &&
      c.turn.isFinite;

  /// [d] made buildable and complete: every slot and colour filled in,
  /// anything that does not exist swapped for the slot's start or
  /// dropped. An unknown type becomes the skateboard's start.
  static ItemDesign repair(ItemDesign d) {
    final t = of(d.type);
    if (t == null) return skateboardType.start.copyWith(name: d.name);
    Map<String, String> fill(RideSlotKind kind) => {
      for (final s in t.slots)
        if (s.kind == kind) s.id: s.valueIn(d),
    };
    return ItemDesign(
      type: d.type,
      name: d.name,
      parts: fill(RideSlotKind.part),
      styles: fill(RideSlotKind.style),
      materials: fill(RideSlotKind.material),
      colors: {for (final c in t.channels) c.id: c.valueIn(d)},
      decals: [
        for (final c in d.decals)
          if (t.surfaces.any((s) => s.id == c.part) && c.size > 0)
            ItemDecal(
              part: c.part,
              art: c.art,
              u: c.u.clamp(0.0, 1.0),
              v: c.v.clamp(0.0, 1.0),
              size: c.size.clamp(0.02, 2.0),
              turn: c.turn.isFinite ? c.turn : 0,
              mirror: c.mirror,
            ),
      ],
      addOns: {
        for (final s in t.slots)
          if (s.kind == RideSlotKind.addOn && s.addOnsIn(d).isNotEmpty)
            s.id: s.addOnsIn(d).toSet().toList(),
      },
      art: d.art,
    );
  }

  /// [d] with the choices and colours of [area] (a [RideArea.id], or
  /// null: everything) picked at random; the same for the same [seed].
  /// Stickers placed on the shuffled surfaces (all of them when [area] is
  /// null) are removed: they belonged to the old look.
  static ItemDesign shuffle(ItemDesign d, String? area, int seed) {
    final t = of(d.type);
    if (t == null) return repair(d);
    final r = math.Random(seed);
    var out = repair(d);
    final shot = area == null
        ? null
        : t.areas.where((a) => a.id == area).firstOrNull?.shot;
    out = out.copyWith(
      decals: [
        for (final c in out.decals)
          if (area != null &&
              t.surfaces.any((u) => u.id == c.part && u.shot != shot))
            c,
      ],
    );
    for (final s in t.slots) {
      if (area != null && s.area != area) continue;
      if (s.kind == RideSlotKind.addOn) {
        out = out.copyWith(
          addOns: {
            ...out.addOns,
            s.id: [
              for (final o in s.options)
                if (r.nextInt(4) == 0) o.id,
            ],
          },
        );
      } else {
        // (Never "paint your own": that is the owner's to pick.)
        final pool = [
          for (final o in s.options)
            if (o.id != ownArt) o,
        ];
        out = s.setIn(out, pool[r.nextInt(pool.length)].id);
      }
    }
    final colors = {...out.colors};
    for (final c in t.channels) {
      if (area != null && c.area != area) continue;
      colors[c.id] = c.swatches[r.nextInt(c.swatches.length)];
    }
    out = out.copyWith(colors: colors);
    // What was picked may bring its own colours (a graphic's colourway).
    for (final s in t.slots) {
      if (area != null && s.area != area) continue;
      if (s.kind == RideSlotKind.addOn) continue;
      final ways = s.option(s.valueIn(out))?.colorways ?? const [];
      if (ways.isNotEmpty) out = ways[r.nextInt(ways.length)].applyTo(out);
    }
    return repair(out);
  }
}
