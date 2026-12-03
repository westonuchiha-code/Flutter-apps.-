import 'dart:convert';
import 'dart:typed_data';

import '../jewel.dart';
import '../painter.dart';
import 'fabric.dart';
import 'material_tiles.g.dart';

/// How the materials of small things catch the light.

const _white = 0xFFFFFFFF, _black = 0xFF101014;

int _steps(List<int> ramp, double t) =>
    ramp[(t.clamp(0.0, 1.0) * (ramp.length - 1)).round()];

/// A material that came in as a tile from the owner's photo textures
/// (`tool/material_tiles.dart`): its grey grain and its own ramp, and
/// how it glints, which a flat photo does not show: [gain] is how much
/// of the ramp's light and dark it keeps ([grain]: of the tile's),
/// [shade] how dark its under side goes, [glintAt] where on the ramp
/// its highlight begins (above 1: never) and [glint] how white that
/// goes, [soft] whether the highlight spreads (a glaze) or is one hard
/// spot (moulded plastic).
class _Tiled {
  _Tiled(
    String id,
    this.gain,
    this.grain,
    this.glintAt,
    this.glint, {
    this.soft = false,
    this.shade = 0,
  }) : ramp = materialTileData[id]!.$1,
       tile = base64Decode(materialTileData[id]!.$2);
  final List<int> ramp;
  final Uint8List tile;
  final double gain, grain, glintAt, glint, shade;
  final bool soft;

  /// [color] at the brightness [level] (128: as it is).
  int at(int color, double level, [double? by]) {
    final k = ((level - 128) / 128 * (by ?? gain)).clamp(-1.0, 1.0);
    return k < 0
        ? mixColor(color, mixColor(color, _black, 0.75), -k)
        : mixColor(color, _white, k);
  }

  int shine(int color, double t) {
    final q = (t.clamp(0.0, 1.0) * 5).round();
    final u = q / 5;
    // (Its under side, which a photo taken flat on does not have.)
    final base = mixColor(
      at(color, ramp[q].toDouble()),
      _black,
      u < 0.3 ? shade * (1 - u / 0.3) : 0,
    );
    if (u < glintAt) return base;
    final over = glintAt >= 1 ? 1.0 : (u - glintAt) / (1 - glintAt);
    return mixColor(base, _white, glint * (soft ? 0.45 + 0.55 * over : 1));
  }
}

final _tiled = <JewelMaterial, _Tiled>{
  // Moulded plastic: even colour, deep under-side, one hard white spot.
  JewelMaterial.plastic: _Tiled('plastic', 4.5, 0.35, 0.9, 0.92, shade: 0.3),
  // Rubber: its grain and nothing else. No glint at all.
  JewelMaterial.rubber: _Tiled('rubber', 1.6, 0.5, 2, 0, shade: 0.2),
  // Clear glass or acrylic: pale and wide-ranging, bright along its
  // edges.
  JewelMaterial.acrylic: _Tiled('acrylic', 3.2, 2.2, 0.6, 0.8, soft: true),
  // Enamel: flat deep colour under a glaze that catches a broad light.
  JewelMaterial.enamel: _Tiled(
    'enamel',
    6,
    4,
    0.7,
    0.7,
    soft: true,
    shade: 0.35,
  ),
};

/// [m] in [color] at [t] (0 in shadow .. 1 its glint): six steps, as the
/// Metal Lab's ramps are. A metal has a long bright ramp. Plastic,
/// rubber, clear acrylic and enamel are measured from the owner's photo
/// textures (their tiles' own ramps), each with its own kind of glint:
/// one hard spot on plastic, none on rubber, bright edges on acrylic, a
/// broad glaze on enamel.
int materialShine(JewelMaterial m, int color, double t) {
  final tiled = _tiled[m];
  if (tiled != null) return tiled.shine(color, t);
  switch (m) {
    case JewelMaterial.steel || JewelMaterial.gold:
      return metalLike(m.color).shine(t);
    case JewelMaterial.blackSteel:
      return _steps(const [
        0xFF121216, 0xFF1E1E24, 0xFF2E2E34, 0xFF3C3C44, 0xFF6A6A74, //
        0xFFB8B8C4,
      ], t);
    default:
      final c = m.tintable ? color : m.color;
      return _steps([
        mixColor(c, 0xFF200808, 0.68),
        mixColor(c, 0xFF200808, 0.4),
        mixColor(c, 0xFF200808, 0.15),
        c,
        mixColor(c, _white, 0.4),
        mixColor(c, _white, 0.75),
      ], t);
  }
}

/// The texel ([x], [y]) of [m]'s own tile in [color] (16 x 16,
/// repeating): the grain of the photo it came from. A metal, which has
/// no tile here, is its middle shine.
int materialTexel(JewelMaterial m, int color, int x, int y) {
  final tiled = _tiled[m];
  if (tiled == null) return materialShine(m, color, 0.55);
  return tiled.at(
    color,
    tiled.tile[(y % 16) * 16 + x % 16].toDouble(),
    tiled.grain,
  );
}

/// Whether [m] is one of the materials with a tile from the photos.
bool materialHasTile(JewelMaterial m) => _tiled.containsKey(m);

/// A jewel's own shine.
int jewelShine(Jewel j, double t) => materialShine(j.material, j.color, t);
