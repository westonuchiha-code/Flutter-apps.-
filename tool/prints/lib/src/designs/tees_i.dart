/// The rest of the rainforest souvenir set: a jungle cat in a jagged neon
/// frame, a pop-art grid of birds, a globe growing trees (back print) and
/// a parrot in a patterned border. Our own scenes and generic slogans.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesI = <PrintDesign>[_jungleCat, _birdGrid, _globeTrees, _borderParrot];

/// A square with saw teeth cut into its rim ([n] a side, [d] deep).
Shape _jagged(double x0, double y0, double x1, double y1, int n, double d) {
  final pts = <double>[];
  void side(double ax, double ay, double bx, double by, double nx, double ny) {
    for (var i = 0; i < n; i++) {
      final t0 = i / n, t1 = (i + .5) / n;
      pts
        ..add(ax + (bx - ax) * t0)
        ..add(ay + (by - ay) * t0)
        ..add(ax + (bx - ax) * t1 + nx * d)
        ..add(ay + (by - ay) * t1 + ny * d);
    }
  }

  side(x0, y0, x1, y0, 0, 1);
  side(x1, y0, x1, y1, -1, 0);
  side(x1, y1, x0, y1, 0, -1);
  side(x0, y1, x0, y0, 1, 0);
  return poly(pts);
}

// ------------------------------------------------------------ jungle cat

final _jungleCat = PrintDesign(
  id: 'jungle_cat_frame',
  title: 'Jungle cat in a jagged neon frame',
  catalog: 'print_rainforest',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1B1628),
    Ink('pink', 0xFF4FA0),
    Ink('lime', 0xB6F03A),
    Ink('night', 0x24307A),
    Ink('moon', 0xFFE66A),
    Ink('cat', 0xFF9A2E),
    Ink('catD', 0xD0641E),
    Ink('cream', 0xFFF3D6),
    Ink('leaf', 0x2FB86A),
    Ink('leafD', 0x157A54),
    Ink('branch', 0x7A4A2A),
    Ink('eye', 0x7CF0E0),
  ],
  bestOn: const ['grey', 'black', 'white'],
  notes:
      'A small square painting, hot colours on a night sky: a spotted '
      'jungle cat lying along a branch, looking straight out, a yellow '
      'moon, big leaves in the corners. Round it a frame with saw teeth, '
      'hot pink outside and lime inside. For washed grey cloth.',
  draw: (p) {
    final ink = p.c('ink');
    final pic = rectS(5, 5, 27, 27);
    p.fill(pic, p.c('night'));
    p.fill(ellipse(22.4, 9.4, 2.8, 2.8), p.c('moon'));
    // Leaves from the corners, behind the cat.
    for (final (x, y, a, c) in [
      (6.0, 12.0, -50.0, 'leafD'),
      (9.0, 7.0, -20.0, 'leaf'),
      (25.4, 15.0, 40.0, 'leafD'),
      (14.6, 6.6, 25.0, 'leafD'),
    ]) {
      p.frame(x, y, angle: a, () {
        p.fill(ellipse(0, 0, 2.2, 5.4), p.c(c));
      });
    }
    p.erase(diff(rectS(0, 0, 32, 32), pic));
    final inner = _jagged(2.6, 2.6, 29.4, 29.4, 6, -1.4);
    p.fill(diff(_jagged(0, 0, 32, 32, 8, 1.8), inner), p.c('pink'));
    p.fill(diff(inner, pic), p.c('lime'));
    // The branch, the body lying on it, a tail hanging down.
    p.fill(rectS(5, 22.6, 27, 24.6), p.c('branch'));
    p.fill(
      strokePath([24.6, 20, 26, 22.6, 25.2, 26, 23.6, 26.6], .8),
      p.c('cat'),
    );
    p.fill(ellipse(19.4, 19.6, 6, 3.6), p.c('cat'));
    p.fill(
      inter(ellipse(19.4, 19.6, 6, 3.6), rectS(0, 21, 32, 32)),
      p.c('catD'),
    );
    p.fill(rrect(13, 21.4, 16, 25.6, 1), p.c('cat'));
    p.fill(rrect(9.6, 21.4, 12.4, 25.6, 1), p.c('cat'));
    for (final (x, y) in [
      (18, 18),
      (20, 20),
      (22, 18),
      (23, 20),
      (17, 21),
      (21, 17),
    ]) {
      p.cell(x, y, ink);
    }
    // The head: ears, a cream muzzle, pale eyes.
    p.fill(poly([8, 12.4, 8.6, 9.4, 11.2, 11.4]), p.c('catD'));
    p.fill(poly([16.4, 12.4, 15.8, 9.4, 13.2, 11.4]), p.c('catD'));
    p.fill(ellipse(12.2, 15.6, 4.6, 4.4), p.c('cat'));
    p.fill(ellipse(12.2, 17.6, 2.6, 2), p.c('cream'));
    p.fill(ellipse(10.2, 14.6, 1.1, .9), p.c('eye'));
    p.fill(ellipse(14.2, 14.6, 1.1, .9), p.c('eye'));
    p.fill(rectS(10, 14, 10.6, 15.2), ink);
    p.fill(rectS(14, 14, 14.6, 15.2), ink);
    p.fill(poly([11.2, 16.4, 13.2, 16.4, 12.2, 17.6]), p.c('pink'));
    p.fill(rectS(12, 17.4, 12.5, 18.6), ink);
    for (final (x, y) in [(9, 12), (12, 11), (15, 12), (8, 16), (16, 16)]) {
      p.cell(x, y, ink);
    }
  },
);

// ------------------------------------------------------------ bird grid

final _birdGrid = PrintDesign(
  id: 'bird_pop_grid',
  title: 'SAVE THE BIRDS: a pop-art grid of one bird',
  catalog: 'print_rainforest',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1F1830),
    Ink('pink', 0xF45A9A),
    Ink('yellow', 0xFFD23A),
    Ink('teal', 0x1FB0A8),
    Ink('violet', 0x7A4FD0),
    Ink('orange', 0xFF7A2A),
    Ink('green', 0x4FC04A),
    Ink('cream', 0xFFF6DE),
    Ink('word', 0xFFF4E0, 'contrast'),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'The same perched bird six times, three across and two down, each '
      'square in a different pair of flat poster colours, like a screen '
      'print run through every ink in the shop. SAVE THE BIRDS under it '
      'in small capitals.',
  draw: (p) {
    final ink = p.c('ink');
    const cells = [
      ('pink', 'teal', 'yellow'),
      ('yellow', 'violet', 'pink'),
      ('teal', 'orange', 'cream'),
      ('violet', 'green', 'yellow'),
      ('orange', 'cream', 'teal'),
      ('green', 'pink', 'cream'),
    ];
    for (final (i, (bg, body, head)) in cells.indexed) {
      final x0 = (i % 3) * 11.0, y0 = (i ~/ 3) * 10.0;
      final sq = rectS(x0, y0, x0 + 10, y0 + 9);
      p.fill(sq, p.c(bg));
      p.fill(rectS(x0, y0 + 7, x0 + 10, y0 + 8), ink);
      // Tail, body, a breast of the head's colour, head, beak, eye.
      p.fill(
        inter(sq, poly([x0 + 6, y0 + 4, x0 + 10, y0 + 6.4, x0 + 7, y0 + 7])),
        p.c(body),
      );
      p.fill(ellipse(x0 + 5, y0 + 5, 2.6, 2.1), p.c(body));
      p.fill(ellipse(x0 + 4.2, y0 + 5.6, 1.3, 1.2), p.c(head));
      p.fill(ellipse(x0 + 3.4, y0 + 2.8, 1.8, 1.8), p.c(head));
      p.fill(poly([x0 + 2, y0 + 2.2, x0 + .2, y0 + 3.2, x0 + 2, y0 + 4]), ink);
      p.fill(ellipse(x0 + 3.5, y0 + 2.5, .55, .55), ink);
    }
    final a = font3.text('SAVE THE'), b = font3.text('BIRDS');
    p.fill(p.bitsShape(a, ((32 - a.w) / 2).floorToDouble(), 20), p.c('word'));
    p.fill(p.bitsShape(b, ((32 - b.w) / 2).floorToDouble(), 26), p.c('word'));
  },
);

// ------------------------------------------------------------ globe + trees

final _globeTrees = PrintDesign(
  id: 'globe_trees',
  title: 'GO GREEN: a globe growing trees',
  catalog: 'print_rainforest',
  width: 32,
  height: 32,
  inks: const [
    Ink('sea', 0x2F6FD0),
    Ink('seaD', 0x1F4A9A),
    Ink('seaL', 0x6AA8F0),
    Ink('land', 0x4FB85A),
    Ink('trunk', 0x8A5630),
    Ink('leaf', 0x2FA35A),
    Ink('leafD', 0x1B6E46),
    Ink('leafL', 0x8AD45E),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'A blue globe with green land, five trees growing out of the top of '
      'it, their crowns joined into one canopy; GO GREEN under it. No '
      'lodge or organisation name. (The reference curves its words round '
      'the globe: at this size they only read set straight.)',
  draw: (p) {
    const cx = 16.0, cy = 17.0, r = 8.0;
    // Trunks fanning out of the top, then the crowns over them.
    final trees = [-62.0, -31.0, 0.0, 31.0, 62.0];
    for (final a in trees) {
      final s = m.sin(a * m.pi / 180), c = -m.cos(a * m.pi / 180);
      p.fill(
        capsule(cx + s * 7, cy + c * 7, cx + s * 11.4, cy + c * 11.4, .7),
        p.c('trunk'),
      );
    }
    for (final (dr, rr, off, col) in [
      (12.6, 3.7, 0.0, 'leafD'),
      (13.4, 2.9, -3.0, 'leaf'),
      (14.2, 1.5, -8.0, 'leafL'),
    ]) {
      for (final a in trees) {
        final s = m.sin((a + off) * m.pi / 180),
            c = -m.cos((a + off) * m.pi / 180);
        p.fill(ellipse(cx + s * dr, cy + c * dr, rr, rr * .9), p.c(col));
      }
    }
    // The globe.
    final globe = ellipse(cx, cy, r, r);
    p.paint(
      globe,
      p.dome(
        cx,
        cy,
        r + .8,
        r + .8,
        [p.c('seaD'), p.c('sea'), p.c('seaL')],
        hard: !p.hi,
        bias: .04,
      ),
    );
    for (final land in [
      poly([
        9.6,
        12.4,
        14,
        10.6,
        15.6,
        13.6,
        13.4,
        15.4,
        14.2,
        18.8,
        11.6,
        21.4,
        10,
        17.6,
      ]),
      poly([18, 11.8, 22, 12.8, 23.4, 17, 20.8, 18, 18.6, 15.4]),
      poly([17.8, 19.6, 20.6, 20.2, 19.8, 23.6, 17.8, 23.2]),
    ]) {
      p.fill(inter(globe, land), p.c('land'));
    }
    final t = font3.text('GO GREEN');
    p.fill(p.bitsShape(t, ((32 - t.w) / 2).floorToDouble(), 27), p.c('leafD'));
  },
);

// ------------------------------------------------------------ border parrot

final _borderParrot = PrintDesign(
  id: 'border_parrot',
  title: 'Parrot in a patterned border',
  catalog: 'print_rainforest',
  width: 32,
  height: 32,
  inks: const [
    Ink('black', 0x15131C),
    Ink('red', 0xE2362E),
    Ink('yellow', 0xFFD23A),
    Ink('teal', 0x16A6A0),
    Ink('blue', 0x2F5BD0),
    Ink('cream', 0xFFF6DE),
    Ink('leaf', 0x2FA35A),
    Ink('leafD', 0x1B6E46),
    Ink('violet', 0x8A4FD0),
    Ink('orange', 0xFF8A2A),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'A zoo-shop souvenir print without the zoo: a red parrot on a '
      'branch against an orange sun and a violet hill, leaves at the '
      'sides, inside a wide black border of bright triangles, dots and '
      'zigzags, the corners left open round a small square. (The reference repeats the '
      'border as a band at the hem; that needs a hem print panel.)',
  draw: (p) {
    final black = p.c('black');
    // The picture.
    final pic = rectS(4, 4, 28, 28);
    p.fill(pic, p.c('yellow'));
    p.fill(ellipse(20.6, 11, 4.4, 4.4), p.c('orange'));
    p.fill(inter(pic, ellipse(10.6, 29, 8.6, 5.6)), p.c('violet'));
    p.fill(inter(pic, ellipse(23, 30, 8, 4.4)), p.c('teal'));
    for (final (x, y, a, c) in [
      (5.6, 9.0, -30.0, 'leafD'),
      (6.4, 15.0, -55.0, 'leaf'),
      (26.6, 19.0, 35.0, 'leafD'),
      (26.0, 8.0, 150.0, 'leaf'),
    ]) {
      p.frame(x, y, angle: a, () {
        p.fill(ellipse(0, 0, 1.9, 5), p.c(c));
      });
    }
    p.fill(diff(rectS(0, 0, 32, 32), pic), black);
    // The border: triangles along the top and bottom, a zigzag down the
    // sides, a square with a dot at each corner.
    const cols = ['red', 'yellow', 'teal', 'cream'];
    for (var i = 0; i < 6; i++) {
      final x = 4.0 + i * 4, c = p.c(cols[i % 4]), c2 = p.c(cols[(i + 2) % 4]);
      p.fill(poly([x, 4, x + 2, 0, x + 4, 4]), c);
      p.fill(poly([x, 28, x + 2, 32, x + 4, 28]), c2);
      p.fill(poly([0, x, 4, x + 2, 0, x + 4]), c2);
      p.fill(poly([32, x, 28, x + 2, 32, x + 4]), c);
    }
    for (final (x, y, c) in [
      (0.0, 0.0, 'yellow'),
      (28.0, 0.0, 'teal'),
      (0.0, 28.0, 'teal'),
      (28.0, 28.0, 'yellow'),
    ]) {
      // (Open corners: the cloth shows round a small square.)
      p.erase(rectS(x, y, x + 4, y + 4));
      p.fill(rectS(x + 1, y + 1, x + 3, y + 3), p.c(c));
    }
    // The branch and the parrot: a long tail, a blue wing, a cream face.
    p.fill(rectS(4, 21, 28, 22.4), black);
    p.fill(poly([15, 18, 18.6, 18, 20.6, 27.4, 18.6, 27.4]), p.c('red'));
    p.fill(poly([17.4, 20, 19, 20, 20.6, 27.4, 19.6, 27.4]), p.c('blue'));
    p.frame(15.4, 15.6, angle: 14, () {
      p.fill(ellipse(0, 0, 3.3, 5.2), p.c('red'));
      p.fill(ellipse(1.5, 1, 1.8, 3.9), p.c('blue'));
      p.fill(ellipse(1.1, -.8, 1.5, 1.6), p.c('yellow'));
    });
    p.fill(ellipse(13.4, 9.6, 3, 2.9), p.c('red'));
    p.fill(ellipse(12.4, 9.8, 1.7, 1.6), p.c('cream'));
    p.fill(ellipse(12.6, 9.4, .6, .6), black);
    p.fill(poly([11, 8.8, 8.6, 10.4, 10, 13, 11.6, 11.4]), black);
    p.fill(rectS(13.4, 21, 14.4, 22.4), p.c('cream'));
    p.fill(rectS(15.4, 21, 16.4, 22.4), p.c('cream'));
  },
);
