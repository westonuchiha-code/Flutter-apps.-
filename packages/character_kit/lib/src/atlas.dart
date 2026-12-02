import 'geometry.dart';

/// The body texture page: where each part's picture lives (fractions of
/// the page, the same at every era's resolution), and a grid of solid
/// colour swatches for small things (chains, buckles, lenses).
abstract final class Atlas {
  /// Torso and neck: u around (front in the middle), v from the top of
  /// the neck (0) to the crotch (1).
  static const torso = UvRect(0, 0, 0.5, 0.5);

  /// Arms: u around (front in the middle), v shoulder (0) .. elbow (0.5) ..
  /// wrist (1).
  static const arm = UvRect(0.5, 0, 0.75, 0.5);

  /// Legs: hip (0) .. knee (0.5) .. ankle (1).
  static const leg = UvRect(0.75, 0, 1, 0.5);

  /// Hands: u around, v wrist .. fingertips.
  static const hand = UvRect(0, 0.5, 0.125, 0.625);

  /// Shoes: u around (top in the middle, sole at the edges), v heel .. toe.
  static const shoe = UvRect(0.125, 0.5, 0.375, 0.625);

  /// Hair strands (u across, v root .. tip).
  static const hair = UvRect(0.375, 0.5, 0.5, 0.625);

  /// Garment pieces: hoods, skirts, collars, scarves.
  static const cloth = UvRect(0.5, 0.5, 0.75, 0.625);

  /// Armour plates, robot panels.
  static const plate = UvRect(0.75, 0.5, 1, 0.625);

  static const swatchCols = 16, swatchRows = 6;
  static const swatchTop = 0.625;
}

/// Solid colours used by small parts, each given a cell of the page.
class Swatches {
  final colors = <int>[];

  /// Texture coordinates of a cell holding [color].
  (double, double) uv(int color) {
    var i = colors.indexOf(color);
    if (i < 0) {
      if (colors.length >= Atlas.swatchCols * Atlas.swatchRows) {
        i = colors.length - 1;
      } else {
        colors.add(color);
        i = colors.length - 1;
      }
    }
    final cx = i % Atlas.swatchCols, cy = i ~/ Atlas.swatchCols;
    final cw = 1 / Atlas.swatchCols;
    final ch = (1 - Atlas.swatchTop) / Atlas.swatchRows;
    return (cw * (cx + 0.5), Atlas.swatchTop + ch * (cy + 0.5));
  }
}
