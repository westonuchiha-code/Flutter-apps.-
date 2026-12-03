import '../jewel.dart';
import '../painter.dart';
import 'fabric.dart';

/// How the materials of small things catch the light.

const _white = 0xFFFFFFFF, _black = 0xFF101014;

int _steps(List<int> ramp, double t) =>
    ramp[(t.clamp(0.0, 1.0) * (ramp.length - 1)).round()];

/// [m] in [color] at [t] (0 in shadow .. 1 its glint): six steps, as the
/// Metal Lab's ramps are. A metal has a long bright ramp; glossy
/// plastic is flat with one hard glint; rubber barely changes; clear
/// acrylic is pale and glassy; enamel is deep with a glaze.
int materialShine(JewelMaterial m, int color, double t) {
  int dark(double k) => mixColor(color, _black, k);
  int light(double k) => mixColor(color, _white, k);
  switch (m) {
    case JewelMaterial.steel || JewelMaterial.gold:
      return metalLike(m.color).shine(t);
    case JewelMaterial.blackSteel:
      return _steps(const [
        0xFF121216, 0xFF1E1E24, 0xFF2E2E34, 0xFF3C3C44, 0xFF6A6A74, //
        0xFFB8B8C4,
      ], t);
    case JewelMaterial.roseGold || JewelMaterial.anodized:
      final c = m.tintable ? color : m.color;
      return _steps([
        mixColor(c, 0xFF200808, 0.68),
        mixColor(c, 0xFF200808, 0.4),
        mixColor(c, 0xFF200808, 0.15),
        c,
        mixColor(c, _white, 0.4),
        mixColor(c, _white, 0.75),
      ], t);
    case JewelMaterial.plastic:
      return _steps([
        dark(0.35),
        dark(0.12),
        color,
        color,
        light(0.25),
        _white,
      ], t);
    case JewelMaterial.rubber:
      return _steps([
        dark(0.25),
        dark(0.1),
        color,
        color,
        light(0.08),
        light(0.18),
      ], t);
    case JewelMaterial.acrylic:
      return _steps([
        dark(0.2),
        color,
        light(0.35),
        light(0.5),
        light(0.75),
        _white,
      ], t);
    case JewelMaterial.enamel:
      return _steps([
        dark(0.3),
        color,
        color,
        light(0.15),
        light(0.5),
        _white,
      ], t);
  }
}

/// A jewel's own shine.
int jewelShine(Jewel j, double t) => materialShine(j.material, j.color, t);
