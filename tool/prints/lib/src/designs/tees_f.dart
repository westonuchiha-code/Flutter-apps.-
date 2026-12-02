/// Rainforest souvenir prints (early-90s "save the rainforest" tees and
/// sweatshirts): our own scenes and generic slogans, no organisation,
/// zoo or lodge names.
library;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesF = <PrintDesign>[_tree, _endangered];

// ------------------------------------------------------------ painted tree

final _tree = PrintDesign(
  id: 'rainforest_tree',
  title: 'SAVE THE JUNGLE: a painted tree in a doodled frame',
  catalog: 'print_rainforest',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x2A2238),
    Ink('trunk', 0x8A5630),
    Ink('trunkD', 0x5E3820),
    Ink('leaf', 0x2FA35A),
    Ink('leafD', 0x1B6E46),
    Ink('leafL', 0x8AD45E),
    Ink('sky', 0x7CCBF0),
    Ink('sun', 0xFF9A2E),
    Ink('red', 0xE2403A),
    Ink('purple', 0x8A4FC0),
  ],
  bestOn: const ['cream', 'white'],
  notes:
      'A chunky, naive painted tree: a fat trunk with roots, a canopy of '
      'round blobs in three greens, a red bird in it, an orange sun on a '
      'patch of sky; a wobbly doodled frame with purple corner marks. '
      'SAVE THE over it, JUNGLE under it. For a pastel yellow sweatshirt.',
  draw: (p) {
    final ink = p.c('ink');
    // The frame: a wobbly line, purple ticks at the corners.
    final frame = <double>[];
    for (var i = 0; i <= 40; i++) {
      final t = i / 40 * 4;
      final side = t.floor() % 4, f = t - t.floor();
      final wob = (i.isEven ? .35 : -.35);
      final (x, y) = switch (side) {
        0 => (1.5 + f * 29, 7 + wob),
        1 => (30.5 + wob, 7 + f * 16.4),
        2 => (30.5 - f * 29, 23.4 + wob),
        _ => (1.5 + wob, 23.4 - f * 16.4),
      };
      frame
        ..add(x)
        ..add(y);
    }
    p.fill(rectS(2, 7.4, 30, 23), p.c('sky'));
    p.fill(ellipse(25, 11, 2.6, 2.6), p.c('sun'));
    // The ground and the trunk with its roots.
    p.fill(rectS(2, 21, 30, 23), p.c('leafD'));
    p.fill(poly([13.4, 22.6, 14.6, 14, 17.6, 14, 18.8, 22.6]), p.c('trunk'));
    p.fill(poly([16.2, 22.6, 16.6, 14, 17.6, 14, 18.8, 22.6]), p.c('trunkD'));
    p.fill(poly([13.4, 22.6, 10.6, 22.9, 13.8, 20.4]), p.c('trunk'));
    p.fill(poly([18.8, 22.6, 21.6, 22.9, 18.4, 20.4]), p.c('trunkD'));
    // The canopy: blobs, dark behind, light on top.
    for (final (x, y, r, c) in [
      (10.6, 14.2, 3.6, 'leafD'),
      (21.2, 14.4, 3.6, 'leafD'),
      (16.0, 15.2, 3.4, 'leafD'),
      (12.4, 11.6, 3.6, 'leaf'),
      (19.6, 11.8, 3.6, 'leaf'),
      (16.0, 9.6, 3.6, 'leaf'),
      (14.2, 9.4, 1.9, 'leafL'),
      (10.8, 12.2, 1.5, 'leafL'),
      (19.2, 11.0, 1.6, 'leafL'),
    ]) {
      p.fill(ellipse(x, y, r, r * .92), p.c(c));
    }
    // A red bird, its beak the sun's colour.
    p.fill(ellipse(20.6, 15, 1.5, 1.2), p.c('red'));
    p.fill(ellipse(21.8, 14, .9, .9), p.c('red'));
    p.fill(poly([22.6, 13.8, 24, 14.2, 22.6, 14.6]), p.c('sun'));
    p.fill(strokePath(frame, p.by(.5, .42), closed: true), ink);
    for (final (x, y) in [(1.5, 7.0), (30.5, 7.0), (1.5, 23.4), (30.5, 23.4)]) {
      p.fill(star(x, y, 1.7, .7, n: 4), p.c('purple'));
    }
    final a = font3.text('SAVE THE'), b = font4.text('JUNGLE');
    p.fill(p.bitsShape(a, ((32 - a.w) / 2).floorToDouble(), 0), ink);
    p.fill(p.bitsShape(b, ((32 - b.w) / 2).floorToDouble(), 25), p.c('leafD'));
  },
);

// ------------------------------------------------------------ folk panel

final _endangered = PrintDesign(
  id: 'rainforest_endangered_back',
  title: 'RAINFOREST / IN DANGER: a folk-art jungle panel',
  catalog: 'print_rainforest',
  kind: 'back',
  width: 40,
  height: 24,
  inks: const [
    Ink('night', 0x15202C),
    Ink('leaf', 0x2FA35A),
    Ink('leafL', 0x8AD45E),
    Ink('yellow', 0xFFD23A),
    Ink('orange', 0xFF8A2A),
    Ink('red', 0xE2403A),
    Ink('cream', 0xF6EED8),
    Ink('black', 0x101014),
    Ink('pink', 0xF07AB0),
  ],
  bestOn: const ['black'],
  notes:
      'A folk-art panel for a black raglan sweatshirt: flat, bright '
      'shapes on a night ground. A yellow banner RAINFOREST above, a red '
      'one IN DANGER below (the reference said ENDANGERED: it is a texel '
      'too wide for 40); between them a toucan, a jaguar face among '
      'leaves, a tree frog and two flowers.',
  draw: (p) {
    final black = p.c('black'), cream = p.c('cream');
    p.fill(rectS(0, 0, 40, 24), p.c('night'));
    // Leaves fanning up behind everything.
    for (final (x, lean, c) in [
      (2.0, -1.5, 'leaf'),
      (9.0, 1.2, 'leafL'),
      (15.0, -1.0, 'leaf'),
      (25.0, 1.0, 'leaf'),
      (31.0, -1.2, 'leafL'),
      (38.0, 1.5, 'leaf'),
    ]) {
      p.fill(poly([x - 2.2, 17, x + lean, 7, x + 2.2, 17]), p.c(c));
    }
    // The toucan: black, a cream bib, a big beak.
    p.fill(ellipse(6.4, 12.6, 2.6, 3.4), black);
    p.fill(ellipse(6.6, 9.4, 2, 1.9), black);
    p.fill(ellipse(7, 11.8, 1.3, 1.6), cream);
    p.fill(poly([8, 8.4, 13, 9.4, 12.4, 10.8, 8, 10.4]), p.c('yellow'));
    p.fill(poly([11.2, 9.1, 13, 9.4, 12.4, 10.8, 10.8, 10.6]), p.c('orange'));
    p.cell(6, 9, cream);
    // The jaguar's face: ears, spots, a pink nose.
    p.fill(ellipse(16.6, 8.6, 1.5, 1.5), p.c('orange'));
    p.fill(ellipse(23.4, 8.6, 1.5, 1.5), p.c('orange'));
    p.fill(ellipse(20, 12, 4.6, 4.4), p.c('orange'));
    p.fill(ellipse(20, 13.8, 2.4, 1.9), cream);
    for (final (x, y) in [
      (17.0, 10.0),
      (23.0, 10.0),
      (20.0, 8.4),
      (16.4, 13.0),
      (23.6, 13.0),
    ]) {
      p.cell(x.floor(), y.floor(), black);
    }
    p.fill(ellipse(18.4, 11.2, .7, .8), black);
    p.fill(ellipse(21.6, 11.2, .7, .8), black);
    p.fill(poly([19.2, 12.8, 20.8, 12.8, 20, 13.8]), p.c('pink'));
    // The tree frog, red-eyed, and two flowers.
    p.fill(ellipse(29.6, 13.6, 2.8, 2), p.c('leafL'));
    p.fill(ellipse(28.2, 11.6, 1.2, 1.2), p.c('leafL'));
    p.fill(ellipse(31, 11.6, 1.2, 1.2), p.c('leafL'));
    p.fill(ellipse(28.2, 11.6, .6, .6), p.c('red'));
    p.fill(ellipse(31, 11.6, .6, .6), p.c('red'));
    p.fill(rectS(26.4, 15, 28, 16), p.c('orange'));
    p.fill(rectS(31.2, 15, 32.8, 16), p.c('orange'));
    for (final (x, y, c) in [(36.0, 12.0, 'red'), (12.8, 14.6, 'pink')]) {
      p.fill(star(x, y, 2.3, 1.1, n: 5), p.c(c));
      p.fill(ellipse(x, y, .8, .8), p.c('yellow'));
    }
    // The banners.
    p.fill(rectS(0, 0, 40, 6.4), p.c('yellow'));
    final a = font3.text('RAINFOREST');
    p.fill(p.bitsShape(a, ((40 - a.w) / 2).floorToDouble(), 1), black);
    p.fill(rectS(0, 17.6, 40, 24), p.c('red'));
    final b = font3.text('IN DANGER');
    p.fill(p.bitsShape(b, ((40 - b.w) / 2).floorToDouble(), 18.6), cream);
    // The panel's cut corners.
    for (final (x, y, sx, sy) in [
      (0.0, 0.0, 1.0, 1.0),
      (39.0, 0.0, -1.0, 1.0),
      (0.0, 23.0, 1.0, -1.0),
      (39.0, 23.0, -1.0, -1.0),
    ]) {
      p.erase(rectS(x, y, x + 1, y + 1));
      p.erase(rectS(x + sx, y, x + sx + 1, y + 1));
      p.erase(rectS(x, y + sy, x + 1, y + sy + 1));
    }
  },
);
