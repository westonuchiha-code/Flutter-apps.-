/// A skateboard design worked out into sizes and colours.
library;

import '../design.dart';
import '../registry.dart';
import 'graphics.dart';
import 'parts.dart';
import 'shapes.dart';

/// Everything the builder and the painter need to know about a board.
/// The board lies along X (nose at +X), its wheels on y = 0.
class BoardSpec {
  BoardSpec(ItemDesign d)
    : shape = deckShape(_v(d, RideSlotKind.part, 'shape')),
      deck = _v(d, RideSlotKind.material, 'deck'),
      edge = _v(d, RideSlotKind.style, 'edge'),
      grip = _v(d, RideSlotKind.part, 'grip'),
      marked = _v(d, RideSlotKind.style, 'bolts') == 'marked',
      truck = _v(d, RideSlotKind.part, 'trucks'),
      truckWidth = _v(d, RideSlotKind.style, 'trucks'),
      truckFinish = _v(d, RideSlotKind.material, 'trucks'),
      risers = _v(d, RideSlotKind.part, 'risers'),
      wheel = _v(d, RideSlotKind.part, 'wheels'),
      wheelSize = _v(d, RideSlotKind.style, 'wheels'),
      compound = _v(d, RideSlotKind.material, 'wheels'),
      graphic = deckGraphic(_v(d, RideSlotKind.part, 'graphic')),
      graphicTop = _v(d, RideSlotKind.style, 'graphicTop') == 'on',
      word = _v(d, RideSlotKind.style, 'word'),
      wear = const [
        'new',
        'scuffed',
        'thrashed',
      ].indexOf(_v(d, RideSlotKind.style, 'wear')),
      extras = {
        for (final s in skateboardType.slots)
          if (s.kind == RideSlotKind.addOn) ...s.addOnsIn(d),
      },
      decals = d.decals,
      colors = {for (final c in skateboardType.channels) c.id: c.valueIn(d)};

  static String _v(ItemDesign d, RideSlotKind kind, String id) =>
      skateboardType.slot(kind, id)!.valueIn(d);

  final DeckShape shape;
  final String deck, edge, grip, truck, truckWidth, truckFinish, risers;
  final String wheel, wheelSize, compound;
  final bool marked;

  /// The deck's graphic (null: none), whether the top has it too, and
  /// the word of the big type one.
  final DeckGraphic? graphic;
  final bool graphicTop;
  final String word;

  /// 0 new, 1 scuffed, 2 thrashed.
  final int wear;

  /// The add-ons it has ('rails', 'skid', 'noseGuard', 'copers').
  final Set<String> extras;
  final List<ItemDecal> decals;
  final Map<String, int> colors;

  int color(String channel) => colors[channel]!;

  bool get wood => !const {'plastic', 'clear'}.contains(deck);

  /// (Thicker than life, so the plies still read at PS1 sizes.)
  double get thickness => switch (deck) {
    'plastic' => 0.02,
    'clear' => 0.016,
    _ => 0.015,
  };

  /// A wheel's radius, width and how much of its side is core.
  (double, double, double) get _wheel => switch (wheel) {
    'cruiser' => (0.03, 0.042, 0.42),
    'vintage' => (0.03, 0.05, 0.36),
    'rollerSkate' => (0.024, 0.028, 0.5),
    'conical' => (0.031, 0.044, 0.5),
    'longboard' => (0.035, 0.05, 0.6),
    _ => (0.026, 0.032, 0.46),
  };
  double get _size => switch (wheelSize) {
    'small' => 0.88,
    'large' => 1.14,
    _ => 1,
  };
  double get wheelRadius => _wheel.$1 * _size;
  double get wheelWidth => _wheel.$2 * (0.5 + _size / 2);
  double get coreShare => _wheel.$3;

  double get riserHeight => switch (risers) {
    'thin' => 0.006,
    'thick' => 0.013,
    _ => 0,
  };

  /// Axle centre to the truck's top.
  double get truckHeight => switch (truck) {
    'vintage' => 0.05,
    'longboard' => 0.06,
    _ => 0.05,
  };

  /// Heights of the flat of the deck.
  double get deckBottomY => wheelRadius + truckHeight + riserHeight;
  double get deckTopY => deckBottomY + thickness;

  /// Outside of one wheel to the outside of the other.
  double get axleWidth =>
      shape.width *
      switch (truckWidth) {
        'narrow' => 0.78,
        'wide' => 1.16,
        _ => 0.98,
      } *
      (truck == 'vintage' ? 0.92 : 1);

  /// x of the rear and front trucks, and of an axle given its truck's.
  double xAt(double s) => (s - 0.5) * shape.length;
  double get rearX => xAt(shape.trucks.$1);
  double get frontX => xAt(shape.trucks.$2);
}
