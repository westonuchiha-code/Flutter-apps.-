import 'dart:math' as math;

import '../painter.dart';
import '../spec.dart';

/// A picture printed on the chest of a top (all original designs; see
/// WARDROBE_CATALOG.md, section 3). It is painted about 14 texels wide
/// and 12 high round ([cx], [cy]) on the torso picture, in the
/// character's accent and under colours over the cloth ([ground]).
class ChestPrint {
  const ChestPrint(this.id, this.label, this.paint);
  final String id, label;
  final void Function(
    Painter p,
    FacetPalette c,
    double cx,
    double cy,
    int ground,
  )
  paint;
}

const chestPrints = [
  ChestPrint('ringedPlanet', 'Ringed planet', _planet),
  ChestPrint('pixelGhost', 'Pixel ghost', _ghost),
  ChestPrint('bigNumber', 'Big number 23', _number),
];

ChestPrint? chestPrint(String? id) {
  for (final c in chestPrints) {
    if (c.id == id) return c;
  }
  return null;
}

/// An ink that shows on [ground]: [want], pushed toward white or dark if
/// it is too close to the cloth's own colour.
int _ink(int want, int ground) {
  double lum(int c) =>
      (((c >> 16) & 255) * 0.3 + ((c >> 8) & 255) * 0.59 + (c & 255) * 0.11) /
      255;
  int d(int s) => (((want >> s) & 255) - ((ground >> s) & 255)).abs();
  if (d(16) + d(8) + d(0) > 110) return want;
  return lum(ground) > 0.5
      ? mixColor(want, 0xFF1A1A28, 0.7)
      : mixColor(want, 0xFFFFFFFF, 0.75);
}

void _planet(Painter p, FacetPalette c, double cx, double cy, int ground) {
  final a = _ink(c.accent, ground), u = _ink(c.under, ground);
  final hi = mixColor(a, 0xFFFFFFFF, 0.55);
  // The ring's far half, the planet, the near half over it.
  List<(double, double)> arc(double from, double to) => [
    for (var i = 0; i <= 8; i++)
      () {
        final t = from + (to - from) * i / 8;
        final x = math.cos(t) * 6.6, y = math.sin(t) * 1.9;
        return (cx + x * 0.94 + y * 0.34, cy + 0.3 - x * 0.34 + y * 0.94);
      }(),
  ];
  p.path(arc(math.pi, 2 * math.pi), u);
  p.ellipse(cx, cy + 0.3, 3.7, 3.7, a);
  p.ellipse(cx - 1.1, cy - 0.9, 1.5, 1.2, hi);
  p.rect(cx - 2.6, cy + 1.3, cx + 3, cy + 2.1, shadeColor(a, 0.72));
  p.path(arc(0, math.pi), u, width: 1.3);
  for (final (x, y) in [(-5.5, -4.2), (5.2, -3.4), (4.2, 4.6), (-4.6, 3.8)]) {
    p.rect(cx + x, cy + y, cx + x + 1, cy + y + 1, u);
  }
  p.rect(cx + 5.2, cy - 4.4, cx + 6.2, cy - 1.4, hi, opacity: 0.5);
}

void _ghost(Painter p, FacetPalette c, double cx, double cy, int ground) {
  final a = _ink(c.accent, ground), u = _ink(c.under, a);
  p.ellipse(cx, cy - 1.6, 4.5, 4, a);
  p.rect(cx - 4.5, cy - 1.6, cx + 4.5, cy + 4, a);
  // A scalloped hem.
  for (final x in [-4.5, -1.5, 1.5]) {
    p.rect(cx + x, cy + 4, cx + x + 2, cy + 5.4, a);
  }
  p.rect(cx - 2.4, cy - 2.4, cx - 0.8, cy, u);
  p.rect(cx + 0.8, cy - 2.4, cx + 2.4, cy, u);
  p.rect(cx - 1, cy + 1.2, cx + 1, cy + 2.2, u);
  p.rect(cx - 3.6, cy - 4, cx - 2.2, cy - 3, mixColor(a, 0xFFFFFFFF, 0.6));
}

void _number(Painter p, FacetPalette c, double cx, double cy, int ground) {
  final a = _ink(c.accent, ground), u = _ink(c.under, a);
  // Block digits, 5 wide and 10 high, with a drop shade. (The torso
  // picture runs from the figure's right to its left: drawn mirrored, it
  // reads the right way round on the chest.)
  void seg(double x, double y, double x1, double y1) {
    final m0 = 2 * cx - x1, m1 = 2 * cx - x;
    p.rect(m0 - 0.8, y + 0.8, m1 - 0.8, y1 + 0.8, u);
    p.rect(m0, y, m1, y1, a);
  }

  final t = cy - 5, l2 = cx - 6.2, l3 = cx + 0.6;
  // 2
  seg(l2, t, l2 + 5, t + 2);
  seg(l2 + 3, t, l2 + 5, t + 5);
  seg(l2, t + 4, l2 + 5, t + 6);
  seg(l2, t + 4, l2 + 2, t + 10);
  seg(l2, t + 8, l2 + 5, t + 10);
  // 3
  seg(l3, t, l3 + 5, t + 2);
  seg(l3 + 3, t, l3 + 5, t + 10);
  seg(l3 + 1, t + 4, l3 + 5, t + 6);
  seg(l3, t + 8, l3 + 5, t + 10);
}
