import 'dart:math' as math;

import 'painter.dart';
import 'spec.dart';

/// Hair pictures for the styles that are not locks (a [HairPart]'s
/// `paintHair`, on the hair region of the body page): flat base, hard
/// shadow, crisp lights, like the locks every other style shares.

const _white = 0xFFFFFFFF;

/// Tight curls: rows of little crescents of light over rings of shade,
/// lit from the top of the picture (the crown) to deep shade at the
/// bottom (the underside).
void paintCurlHair(Painter p, FacetSpec s) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final rnd = math.Random(41);
  final deep = mixColor(c.hairShade, c.line, 0.4);
  final glow = mixColor(c.hairLight, _white, 0.35);
  p.fill(c.hair);
  // Shade gathers toward the underside, in two hard steps.
  p.rect(0, h * 0.5, w, h, mixColor(c.hair, c.hairShade, 0.5));
  p.rect(0, h * 0.74, w, h, c.hairShade);
  p.rect(0, h * 0.9, w, h, deep);
  // The curls: every one a dark ring's lower half and a light crescent
  // on top, staggered row by row.
  const pitch = 5.0;
  for (var row = 0; row * pitch < h + pitch; row++) {
    for (var col = -1; col * pitch < w + pitch; col++) {
      final x =
          col * pitch + (row.isOdd ? pitch / 2 : 0) + rnd.nextDouble() * 1.4;
      final y = row * pitch * 0.82 + rnd.nextDouble() * 1.2;
      final f = y / h;
      final shade = f > 0.74 ? deep : c.hairShade;
      p.shape(x - 2.4, y, x + 2.4, y + 2.4, (px, py) {
        final dx = (px - x) / 2.2, dy = (py - y) / 2.0;
        final d = dx * dx + dy * dy;
        return d <= 1 && d > 0.3;
      }, shade);
      if (f < 0.8) {
        final light = f < 0.3 ? glow : (f < 0.55 ? c.hairLight : c.hair);
        p.shape(x - 2.2, y - 2.2, x + 2.2, y, (px, py) {
          final dx = (px - x) / 2.0, dy = (py - y) / 1.9;
          final d = dx * dx + dy * dy;
          return d <= 1 && d > 0.25;
        }, light);
        if (f < 0.3 && (row + col).isEven) {
          p.rect(
            x - 0.5,
            y - 1.9,
            x + 0.5,
            y - 0.9,
            mixColor(glow, _white, 0.5),
          );
        }
      }
    }
  }
}

/// Stubble: hair cut to the scalp. The hair's colour thinned over skin
/// in dots, a band of light over the crown, fading out to skin at the
/// hairline (the bottom edge a cap of hair takes: 0.42 down the picture).
void paintStubbleHair(Painter p, FacetSpec s) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final rnd = math.Random(17);
  final scalp = mixColor(c.skin, c.skinShade, 0.5);
  final base = mixColor(c.hair, scalp, 0.5);
  final fleck = mixColor(c.hairShade, scalp, 0.3);
  p.fill(base);
  // The crown's light: one crisp band, broken at its edges.
  final band = mixColor(base, mixColor(c.hairLight, _white, 0.3), 0.45);
  for (var x = 0.0; x < w; x += 2) {
    final y0 = h * 0.09 + rnd.nextDouble() * 1.6,
        y1 = h * 0.19 - rnd.nextDouble() * 1.6;
    p.rect(x, y0, x + 2, y1, band);
  }
  // Bristles: short dark flecks, thinning toward the hairline.
  for (var i = 0; i < 300; i++) {
    final y = rnd.nextDouble() * h * 0.44;
    if (y > h * 0.34 && i.isOdd) continue;
    final fx = (rnd.nextDouble() * w).floorToDouble(), fy = y.floorToDouble();
    p.rect(fx, fy, fx + 1, fy + 1, fleck);
  }
  // Fading to the skin at the hairline (the cap's edge: 0.42 down).
  p.rect(0, h * 0.385, w, h * 0.46, scalp, dither: 0.5);
  // (Below the cap's edge: what a shaved side or nape would take.)
  p.rect(0, h * 0.46, w, h, mixColor(base, scalp, 0.5));
  p.rect(0, h * 0.8, w, h, mixColor(c.hairShade, c.line, 0.3));
}
