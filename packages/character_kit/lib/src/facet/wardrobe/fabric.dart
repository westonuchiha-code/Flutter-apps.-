import 'dart:convert';
import 'dart:typed_data';

import '../painter.dart';
import '../spec.dart';
import 'fabric_tiles.g.dart';

/// Real cloth and metal in the wardrobe: tiles made by the Fabric Lab and
/// the Metal Lab (apps/texture_capture) from the owner's photos, brought
/// in as data by `tool/fabric_tiles.dart`.
///
/// They take no room of their own on the texture page: a garment that is
/// finished in cloth lays its tile over the same texels of its own
/// picture that it would have painted flat, one tile texel per PS1 texel,
/// and paints its shading, folds, seams and trim on top as before. Cloth
/// is stored as its grey structure only and coloured from the character's
/// own colour channels (dark threads toward the shade, light toward the
/// highlight), so every colourway still works.

/// How a slot's cloth is finished.
enum FabricFinish {
  /// Painted by hand, flat colour and drawn weave (the default).
  painted,

  /// The lab's tile cut straight from the photo.
  photo,

  /// The lab's pixel redraw of the photo.
  redraw;

  /// The slots a finish can be chosen for.
  static const slots = ['top', 'outer', 'bottom', 'shoes', 'head', 'neck'];

  static FabricFinish? named(Object? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// The finish of [slot] on [s].
FabricFinish finishOf(FacetSpec s, String slot) =>
    FabricFinish.named(s.finishes[slot]) ?? FabricFinish.painted;

class _Tile {
  _Tile(String data, this.size) : lum = base64Decode(data) {
    var sum = 0.0;
    for (final v in lum) {
      sum += v;
    }
    mean = sum / lum.length;
    var dev = 0.0;
    for (final v in lum) {
      dev += (v - mean) * (v - mean);
    }
    // (Twice the spread is "all the way" to the shade or the light.)
    spread = 2 * _sqrt(dev / lum.length).clamp(4.0, 80.0);
  }
  final Uint8List lum;
  final int size;
  late final double mean, spread;

  /// The column that is lightest on the whole (a seam's line of thread).
  late final int brightColumn = () {
    var best = 0, bestSum = -1;
    for (var x = 0; x < size; x++) {
      var sum = 0;
      for (var y = 0; y < size; y++) {
        sum += lum[y * size + x];
      }
      if (sum > bestSum) {
        bestSum = sum;
        best = x;
      }
    }
    return best;
  }();

  /// The thread at ([x], [y]): -1 (darkest) .. 1 (lightest).
  double at(int x, int y) =>
      ((lum[(y % size) * size + x % size] - mean) / spread).clamp(-1.0, 1.0);
}

double _sqrt(double v) {
  var r = v > 1 ? v / 2 : 1.0;
  for (var i = 0; i < 20; i++) {
    r = (r + v / r) / 2;
  }
  return r;
}

final _tiles = <String, _Tile>{};

/// Cloth drawn here, not cut from a photo: its redraw, as rows of text
/// ('0' darkest .. '9' lightest). (The lab's own rib runs on the slant;
/// a hat's ribs stand upright.)
const _drawn = {
  // Knit ribs: a raised column two stitches wide, lit on one side, a
  // dark furrow between; each stitch a shade darker at its foot.
  'rib_upright': ['7952', '6841', '7952', '5841'],
};

_Tile? _tile(String material, FabricFinish f) {
  final rows = _drawn[material];
  if (rows != null && f == FabricFinish.redraw) {
    return _tiles[material] ??= _Tile(
      base64Encode([
        for (final r in rows)
          for (final ch in r.codeUnits) (ch - 48) * 28,
      ]),
      rows.length,
    );
  }
  final d = fabricTileData[rows == null ? material : _photoOf[material]];
  if (d == null || f == FabricFinish.painted) return null;
  return _tiles['$material ${f.name}'] ??= f == FabricFinish.photo
      ? _Tile(d.$1, d.$2)
      : _Tile(d.$3, d.$4);
}

/// The lab's cloth a drawn one stands in for (its photo finish).
const _photoOf = {'rib_upright': 'rib_navy'};

/// The cloths there are tiles for.
Iterable<String> get fabricMaterials => fabricTileData.keys;

/// Lays [material] over the box in the colours [base] (the cloth),
/// [shade] and [light], if [slot] of [s] is finished in cloth. [where]
/// keeps it to part of the box; [strength] is how far the weave swings
/// toward shade and light. Returns whether it did (if not, nothing is
/// touched: the garment's own painting stands).
bool clothOver(
  Painter p,
  FacetSpec s,
  String slot,
  String material,
  double x0,
  double y0,
  double x1,
  double y1,
  int base,
  int shade,
  int light, {
  double strength = 0.75,
  bool Function(int tx, int ty)? where,
}) {
  final t = _tile(material, finishOf(s, slot));
  if (t == null) return false;
  p.texels(x0, y0, x1, y1, (tx, ty) {
    if (where != null && !where(tx, ty)) return null;
    final d = t.at(tx, ty) * strength;
    return d < 0 ? mixColor(base, shade, -d) : mixColor(base, light, d * 0.8);
  });
  return true;
}

/// A metal's look: its shine ramp, shadow to glint.
class MetalLook {
  MetalLook._(this.name, this.ramp, this._photo, this._medallion);
  final String name;
  final List<int> ramp;
  final Uint8List _photo, _medallion;

  /// The ramp at [t] (0 shadow .. 1 glint).
  int shine(double t) => ramp[(t.clamp(0.0, 1.0) * (ramp.length - 1)).round()];

  /// The photo tile's texel (16 x 16, repeating).
  int photo(int x, int y) => _argb(_photo, (y % 16) * 16 + x % 16)!;

  /// The lab's medallion (16 x 16), or null where it is clear.
  int? medallion(int x, int y) =>
      x < 0 || y < 0 || x > 15 || y > 15 ? null : _argb(_medallion, y * 16 + x);

  static int? _argb(Uint8List d, int i) => d[i * 4 + 3] < 128
      ? null
      : 0xFF000000 | d[i * 4] << 16 | d[i * 4 + 1] << 8 | d[i * 4 + 2];
}

final _metals = <String, MetalLook>{};

/// The lab's metal nearest in colour to [color] (a character's metal
/// channel: gold, brass, silver, gunmetal).
MetalLook metalLike(int color) {
  String? best;
  var bestD = 1 << 30;
  for (final e in metalTileData.entries) {
    final mid = e.value.$1[e.value.$1.length ~/ 2];
    var d = 0;
    for (final sh in [16, 8, 0]) {
      final q = ((mid >> sh) & 255) - ((color >> sh) & 255);
      d += q * q;
    }
    if (d < bestD) {
      bestD = d;
      best = e.key;
    }
  }
  final d = metalTileData[best]!;
  return _metals[best!] ??= MetalLook._(
    best,
    d.$1,
    base64Decode(d.$2),
    base64Decode(d.$3),
  );
}

/// Lays the seam of [material] (a tile of cloth with a sewn seam down
/// it) along the column [x] of the box's rows, [half] texels either
/// side, if [slot] of [s] is finished in cloth.
bool seamOver(
  Painter p,
  FacetSpec s,
  String slot,
  String material,
  double x,
  double y0,
  double y1,
  int base,
  int shade,
  int light, {
  int half = 3,
}) {
  final t = _tile(material, finishOf(s, slot));
  if (t == null) return false;
  final at = x.floor();
  p.texels(x - half, y0, x + half + 1, y1, (tx, ty) {
    final d = t.at(t.brightColumn + tx - at, ty);
    return d < 0 ? mixColor(base, shade, -d) : mixColor(base, light, d);
  });
  return true;
}

/// Whether [color] is dark (black denim, not blue).
bool isDark(int color) =>
    ((color >> 16) & 255) * 0.3 +
        ((color >> 8) & 255) * 0.59 +
        (color & 255) * 0.11 <
    70;
