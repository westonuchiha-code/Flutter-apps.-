import 'dart:math' as math;

import 'painter.dart';
import 'spec.dart';

/// Hair pictures for the styles that are not locks (a [HairPart]'s
/// `paintHair`, on the hair region of the body page): flat base, hard
/// shadow, crisp lights, like the locks every other style shares.

const _white = 0xFFFFFFFF;

/// The colour of hair clipped to the scalp: darker and nearer neutral
/// than the hair's own colour (a dyed crop reads dark at this length),
/// thinned over the skin.
int stubbleColor(FacetPalette c) => mixColor(
  mixColor(c.hairShade, 0xFF2A2630, 0.5),
  mixColor(c.skin, c.skinShade, 0.5),
  0.35,
);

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
  final base = stubbleColor(c);
  final fleck = mixColor(mixColor(c.hairShade, 0xFF2A2630, 0.6), scalp, 0.12);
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

/// Locs: eight ropes side by side down the whole picture (over a cap of
/// hair they lie on the head, falling from the crown; below it they are
/// the hanging ropes), each lit down one side and shaded down the other,
/// notched all the way down by the turns of the loc, its end rounded
/// off dark.
void paintLocHair(Painter p, FacetSpec s) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final rnd = math.Random(29);
  final deep = mixColor(c.hairShade, c.line, 0.45);
  final dim = mixColor(c.hair, c.hairShade, 0.5);
  final glow = mixColor(c.hairLight, _white, 0.25);
  const lock = 0.12, first = 0.02;
  p.fill(deep);
  for (var k = -1; k < 9; k++) {
    final x0 = (first + lock * k) * w, lw = lock * w, x1 = x0 + lw;
    p.rect(x0 + 0.5, 0, x1 - 0.5, h, c.hair);
    p.rect(x0 + lw * 0.6, 0, x1 - 0.5, h, dim);
    p.rect(x0 + lw * 0.82, 0, x1 - 0.5, h, c.hairShade);
    // Lit down one side: a crisp strip, broken where the loc turns.
    p.rect(x0 + lw * 0.18, 0, x0 + lw * 0.4, h - 3, c.hairLight);
    var y = rnd.nextDouble() * 2;
    var i = 0;
    while (y < h - 3) {
      final step = 3.4 + rnd.nextDouble() * 1.6;
      // A turn: a thin slanted notch of shade.
      p.line(x0 + 0.5, y + 0.8, x1 - 0.5, y - 0.6, dim, width: 0.9);
      p.rect(x0 + lw * 0.18, y - 0.2, x0 + lw * 0.4, y + 0.8, c.hair);
      // (The crown catches the most light.)
      if (i % 3 == 0 || y < h * 0.14) {
        p.rect(x0 + lw * 0.18, y + 1.2, x0 + lw * 0.4, y + 2.4, glow);
      }
      y += step;
      i++;
    }
    p.rect(x0, h - 2.5, x1, h, deep);
  }
}

/// Goddess locs: [paintLocHair], the last stretch of every rope let out
/// into a loose curl (S-turns of light on shade in place of the rings).
void paintGoddessLocHair(Painter p, FacetSpec s) {
  paintLocHair(p, s);
  final c = s.palette;
  final w = p.w, h = p.h;
  final deep = mixColor(c.hairShade, c.line, 0.45);
  final glow = mixColor(c.hairLight, _white, 0.25);
  final y0 = h * 0.8;
  p.rect(0, y0, w, h, deep);
  for (var k = -1; k < 9; k++) {
    final x0 = (0.02 + 0.12 * k) * w, lw = 0.12 * w;
    var y = y0;
    var i = 0;
    while (y < h - 1) {
      // One turn of the curl: a slanted bar of hair, its top edge lit.
      final l = i.isEven;
      final xa = x0 + (l ? 0.5 : lw - 0.5), xb = x0 + (l ? lw - 0.5 : 0.5);
      p.line(xa, y + 0.5, xb, y + 2.5, c.hair, width: 2.2);
      p.line(xa, y, xb, y + 2, i % 4 < 2 ? c.hairLight : glow, width: 1);
      y += 3;
      i++;
    }
  }
}
