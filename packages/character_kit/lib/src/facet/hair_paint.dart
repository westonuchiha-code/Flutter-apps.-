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
  mixColor(
    c.hairRoots == null ? c.hairShade : mixColor(c.hairRoots!, c.line, 0.3),
    0xFF2A2630,
    0.5,
  ),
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
  final glow = mixColor(c.hairLight, _white, 0.15);
  final soft = mixColor(c.hair, c.hairLight, 0.5);
  const lock = 0.12, first = 0.02;
  p.fill(deep);
  for (var k = -1; k < 9; k++) {
    final x0 = (first + lock * k) * w, lw = lock * w;
    // Stretch by stretch down the rope: no loc is ruler-straight, so
    // each stretch sits a little to one side and is a little thicker
    // or thinner than the last.
    var y = 0.0;
    var i = 0;
    while (y < h - 2.5) {
      final step = 3.2 + rnd.nextDouble() * 2.2;
      final y1 = math.min(y + step, h - 2.5);
      final off = (rnd.nextDouble() - 0.5) * 1.3;
      final thin = rnd.nextDouble() * 0.9;
      final l = x0 + 0.5 + off + thin / 2, r = x0 + lw - 0.5 + off - thin / 2;
      final rw = r - l;
      p.rect(l, y, r, y1, c.hair);
      p.rect(l + rw * 0.58, y, r, y1, dim);
      p.rect(l + rw * 0.8, y, r, y1, c.hairShade);
      // Lit down one side: a crisp fleck on each turn (the crown
      // catches the most light).
      if (y1 - y > 2.4 && y1 < h - 4) {
        p.rect(
          l + rw * 0.16,
          y + 1,
          l + rw * 0.4,
          y1 - 0.8,
          // (Matte, like felted hair: a soft light, bright only on the
          // crown.)
          y < h * 0.14 ? glow : (i % 3 == 0 ? c.hairLight : soft),
        );
      }
      // A turn: a thin slanted notch of shade.
      p.line(l, y + 0.7, r, y - 0.5, dim, width: 0.9);
      y = y1;
      i++;
    }
    p.rect(x0, h - 2.5, x0 + lw, h, deep);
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

/// 360 waves: a close crop brushed into ripples that ring the crown
/// (rows across the picture, rising and falling as they go round), their
/// crests lit; fading to the skin at the hairline like stubble.
void paintWaveHair(Painter p, FacetSpec s) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final scalp = mixColor(c.skin, c.skinShade, 0.5);
  final base = mixColor(c.hairShade, c.line, 0.35);
  final crest = mixColor(c.hair, c.hairShade, 0.25);
  final glow = mixColor(c.hairLight, _white, 0.2);
  p.fill(base);
  double wave(double x, double y) =>
      math.sin(y * 2 * math.pi / 3.4 + 1.1 * math.sin(x * 2 * math.pi * 9 / w));
  p.shape(0, 0, w, h * 0.5, (x, y) => wave(x, y) > 0.2, crest);
  // The light catches each crest's top edge, most on the crown.
  p.shape(
    0,
    0,
    w,
    h * 0.3,
    (x, y) => wave(x, y) > 0.2 && wave(x, y - 1) <= 0.2,
    c.hairLight,
  );
  p.shape(
    0,
    h * 0.07,
    w,
    h * 0.17,
    (x, y) => wave(x, y) > 0.2 && wave(x, y - 1) <= 0.2,
    glow,
  );
  // Fading to the skin at the hairline (the cap's edge: 0.42 down).
  p.rect(0, h * 0.34, w, h * 0.46, stubbleColor(c), opacity: 0.45);
  p.rect(0, h * 0.39, w, h * 0.46, scalp, opacity: 0.45);
  p.rect(0, h * 0.46, w, h, mixColor(stubbleColor(c), scalp, 0.5));
  p.rect(0, h * 0.8, w, h, mixColor(c.hairShade, c.line, 0.3));
}

/// A tight nap: hair picked out and cut to shape (a flat top), too fine
/// for curls to show one by one. Specks of light and shade, the top of
/// the picture (the top of the cut) lit, shade gathering below.
void paintNapHair(Painter p, FacetSpec s) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final rnd = math.Random(73);
  final deep = mixColor(c.hairShade, c.line, 0.4);
  final dim = mixColor(c.hair, c.hairShade, 0.5);
  final glow = mixColor(c.hairLight, _white, 0.3);
  p.fill(c.hair);
  p.rect(0, 0, w, h * 0.13, mixColor(c.hair, c.hairLight, 0.45));
  p.rect(0, h * 0.5, w, h, dim);
  p.rect(0, h * 0.74, w, h, c.hairShade);
  p.rect(0, h * 0.9, w, h, deep);
  for (var y = 0.0; y < h; y += 2) {
    for (var x = (y / 2).round().isOdd ? 1.0 : 0.0; x < w; x += 3) {
      final px = x + rnd.nextInt(2), py = y + rnd.nextInt(2), f = py / h;
      final light = f < 0.13
          ? glow
          : (f < 0.5 ? c.hairLight : (f < 0.74 ? c.hair : dim));
      final shade = f < 0.5 ? dim : (f < 0.74 ? c.hairShade : deep);
      if (rnd.nextInt(3) > 0) p.rect(px, py, px + 1, py + 1, light);
      p.rect(px + 1, py + 1, px + 2, py + 2, shade);
    }
  }
  // (One crisp edge of light where the top turns to the sides.)
  p.rect(0, h * 0.13, w, h * 0.13 + 1, glow, dither: 0.5);
}

/// Sponge curls: short coils standing apart, each a round knot with a
/// light on its shoulder and a dark heart, deep shade between them.
void paintSpongeHair(Painter p, FacetSpec s) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final rnd = math.Random(61);
  final deep = mixColor(c.hairShade, c.line, 0.3);
  final dim = mixColor(c.hair, c.hairShade, 0.5);
  final glow = mixColor(c.hairLight, _white, 0.35);
  p.fill(c.hairShade);
  p.rect(0, h * 0.78, w, h, deep);
  // (The picture is stretched round the head: a coil is drawn narrow
  // to come out round.)
  const px = 3.6, py = 5.4;
  for (var row = -1; row * py * 0.86 < h + py; row++) {
    for (var col = -1; col * px < w + px; col++) {
      final x = col * px + (row.isOdd ? px / 2 : 0) + rnd.nextDouble() * 0.8;
      final y = row * py * 0.86 + rnd.nextDouble() * 1.2;
      final f = y / h;
      final r = 2.1 + rnd.nextDouble() * 0.5, rx = r * 0.62;
      p.ellipse(x, y, rx, r, f > 0.78 ? c.hairShade : (f > 0.5 ? dim : c.hair));
      if (f < 0.78) {
        // The coil's turn: a crescent of light up one side, a dark heart.
        p.shape(x - rx, y - r, x + rx, y + r, (qx, qy) {
          final dx = (qx - x) / 0.62, dy = qy - y, d = dx * dx + dy * dy;
          return d <= r * r && d > r * r * 0.3 && dx + dy * 1.4 < -r * 0.4;
        }, f < 0.28 ? glow : c.hairLight);
        p.rect(x - 0.2, y, x + 0.8, y + 1.2, c.hairShade);
      }
    }
  }
}

/// Braided or twisted ropes: eight side by side down the whole picture,
/// like [paintLocHair]'s. On the cap (the top 0.46) they lie on the
/// scalp with skin showing in the partings between them ([zig]: the
/// partings zigzag that many pixels; [boxes]: partings across too, the
/// scalp in squares); below they hang, deep shade between them.
/// [twist]: two strands wound (slanted bands) in place of a plait
/// (chevrons).
void _weave(
  Painter p,
  FacetSpec s, {
  bool twist = false,
  double zig = 0,
  bool boxes = false,
  bool partings = true,
}) {
  final c = s.palette;
  final w = p.w, h = p.h;
  final scalp = mixColor(mixColor(c.skin, c.skinShade, 0.6), c.hairShade, 0.25);
  final deep = mixColor(c.hairShade, c.line, 0.45);
  final dim = mixColor(c.hair, c.hairShade, 0.5);
  final soft = mixColor(c.hair, c.hairLight, 0.5);
  // (Squares all over the scalp: fine lines, or it reads as a net.)
  final line = boxes ? mixColor(scalp, c.hairShade, 0.55) : scalp;
  final cap = h * 0.46;
  const lw = 0.12 * 64, first = 0.02 * 64;
  // What a pixel is: 0 parting, 1 gap, 2 notch, 3 lit, 4 hair, 5 shade,
  // 6 bright (the crown's light).
  int ink(double x, double y) {
    final onCap = y < cap;
    if (y > h - 2) return 1;
    var off = 0.0;
    if (onCap && zig > 0) {
      final t = (y / 7) % 1;
      off = zig * (t < 0.5 ? 4 * t - 1 : 3 - 4 * t);
    }
    final q = (x - first - off) / lw;
    final f = q - q.floorToDouble();
    final px = f * lw;
    final edge = onCap && !boxes ? 0.9 : 0.6;
    if (px < edge || px > lw - edge) return onCap && partings ? 0 : 1;
    if (onCap && boxes && y % 6 < 1) return 0;
    final g = (px - edge) / (lw - 2 * edge);
    if (twist) {
      final t = (px + y * 0.9) % 4.2;
      if (t < 1) return 2;
      if (g > 0.68) return 5;
      return t < 2.6 ? (y < h * 0.13 ? 6 : 3) : 4;
    }
    // A plait: strands crossing to the middle, a chevron each.
    final t = ((g - 0.5).abs() * lw * 0.9 + y) % 3.4;
    if (t < 1) return 2;
    if (g > 0.72) return 5;
    if (g < 0.42 && t > 1.6) return y < h * 0.13 ? 6 : 3;
    return 4;
  }

  p.fill(c.hair);
  for (final (i, color) in [
    line,
    deep,
    dim,
    soft,
    c.hair,
    c.hairShade,
    c.hairLight,
  ].indexed) {
    p.shape(0, 0, w, h, (x, y) => ink(x, y) == i, color);
  }
}

/// Cornrows: plaits lying on the scalp, skin in the straight partings
/// between them.
void paintCornrowHair(Painter p, FacetSpec s) => _weave(p, s);

/// Cornrows with their partings cut in zigzags.
void paintZigzagRowHair(Painter p, FacetSpec s) => _weave(p, s, zig: 2.2);

/// Box braids: the scalp parted in squares, a plait from each.
void paintBoxBraidHair(Painter p, FacetSpec s) => _weave(p, s, boxes: true);

/// Two-strand twists: ropes of slanted bands, close together on the
/// head.
void paintTwistHair(Painter p, FacetSpec s) =>
    _weave(p, s, twist: true, partings: false);
