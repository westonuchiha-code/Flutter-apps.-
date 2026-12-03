/// What a deck painting is painted over: the deck's outline and what is
/// bolted through it, at the size of the PS1 texture.
library;

import 'dart:typed_data';

import '../design.dart';
import 'spec.dart';

/// The page a deck graphic is painted on: [width] by [height] texels,
/// nose at the top, seen as the underside shows it.
class DeckTemplate {
  DeckTemplate._(this.inside, this.bolts, this.trucks);

  static const width = 40, height = 128;

  /// 1 where the texel is on the deck, 0 where it is cut away.
  final Uint8List inside;

  /// The middles of the eight truck bolts (texels).
  final List<(double, double)> bolts;

  /// What each truck's base plate covers: left, top, right, bottom
  /// (texels; front truck first).
  final List<(double, double, double, double)> trucks;

  bool on(int x, int y) =>
      x >= 0 && y >= 0 && x < width && y < height && inside[y * width + x] != 0;

  /// The template of [d]'s deck shape.
  factory DeckTemplate.of(ItemDesign d) {
    final shape = BoardSpec(d).shape;
    final inside = Uint8List(width * height);
    for (var y = 0; y < height; y++) {
      final half = shape.halfWidthAt(1 - (y + 0.5) / height);
      for (var x = 0; x < width; x++) {
        final across = ((x + 0.5) / width * 2 - 1).abs();
        if (across <= half) inside[y * width + x] = 1;
      }
    }
    final (rear, front) = shape.trucks;
    return DeckTemplate._(
      inside,
      [
        for (final t in [front, rear])
          for (final ds in [1, -1])
            for (final dz in [-1, 1])
              (
                (0.5 + dz * 0.0205 / shape.width) * width,
                (1 - (t + ds * 0.027 / shape.length)) * height,
              ),
      ],
      [
        for (final t in [front, rear])
          (
            (0.5 - 0.032 / shape.width) * width,
            (1 - (t + 0.04 / shape.length)) * height,
            (0.5 + 0.032 / shape.width) * width,
            (1 - (t - 0.04 / shape.length)) * height,
          ),
      ],
    );
  }
}
