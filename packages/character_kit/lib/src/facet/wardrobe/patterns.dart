import '../painter.dart';

/// Painted cloth, shared by every garment (the wardrobe's pattern
/// library). Each paints over a box of the current region, in PS1 texels.

/// Denim: the twill's diagonal ribs as a fine broken weave of [light]
/// over the cloth already there, and darker slubs of [deep].
void denimWeave(
  Painter p,
  double x0,
  double y0,
  double x1,
  double y1,
  int light,
  int deep,
) {
  p.shape(
    x0,
    y0,
    x1,
    y1,
    (x, y) => (x.floor() + y.floor()) % 4 == 0,
    light,
    opacity: 0.3,
  );
  p.shape(
    x0,
    y0,
    x1,
    y1,
    (x, y) => (x.floor() * 3 + y.floor() * 5) % 11 == 0,
    deep,
    opacity: 0.35,
  );
}

/// Rib knit (collars, cuffs, hems): upright ribs of [shade] every other
/// texel.
void ribKnit(Painter p, double y0, double y1, int shade, {double max = 0.6}) {
  for (var x = 0.5; x < p.w; x += 2) {
    p.rect(x, y0, x + 1, y1, shade, opacity: max);
  }
}

/// Nylon sheen: a hard, crinkled streak of [light] down a tube's picture
/// where [amount] (0..1 by texel) says the cloth catches the light.
void nylonSheen(
  Painter p,
  double y0,
  double y1,
  int light,
  double Function(double x, double y) amount, {
  double max = 0.55,
}) {
  p.tint(
    0,
    y0,
    p.w,
    y1,
    light,
    // (Crinkles break the streak every few texels.)
    (x, y) => amount(x, y) * ((y * 0.9 + x * 0.3).floor() % 4 == 0 ? 0.3 : 1),
    max: max,
    levels: 2,
  );
}

/// A cotton twill's slubs: scattered single texels of [light].
void denimSpeckle(
  Painter p,
  double x0,
  double y0,
  double x1,
  double y1,
  int light,
) => p.shape(
  x0,
  y0,
  x1,
  y1,
  (x, y) => (x.floor() * 5 + y.floor() * 3) % 7 == 0,
  light,
  opacity: 0.3,
);
