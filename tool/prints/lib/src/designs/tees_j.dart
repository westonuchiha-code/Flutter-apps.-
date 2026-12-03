/// Kids' animal tees: a neon lizard skeleton, a shark at sunset, a roaring
/// tiger face and three tree frogs in a stack.
library;

import 'dart:math' as m;

import '../design.dart';
import '../pen.dart';

final teesJ = <PrintDesign>[_skeleton, _shark, _tigerFace, _frogs];

// ------------------------------------------------------------ neon skeleton

final _skeleton = PrintDesign(
  id: 'neon_iguana_bones',
  title: 'Neon iguana skeleton',
  catalog: 'print_kids_animals',
  width: 32,
  height: 32,
  inks: const [
    Ink('lime', 0xB6FF3A),
    Ink('cyan', 0x2FD0FF),
    Ink('pink', 0xFF4FA0),
  ],
  bestOn: const ['black'],
  notes:
      'A rearing iguana drawn as its skeleton in neon line on black '
      'cloth, like a glow-in-the-dark museum tee: a skull with a big eye '
      'socket and teeth, a curved spine with ribs and a crest of spines '
      'along the back, clawed feet, a long tail curling round under it. '
      'Lime bones, cyan for the crest and claws, a pink eye.',
  draw: (p) {
    final lime = p.c('lime'), cyan = p.c('cyan');
    // The spine: neck, back, pelvis, then the tail curling under.
    const spine = <double>[
      10.6, 8.6, 13, 10.4, 15, 13.4, 16.4, 17, 18.4, 20.4, 21.6, 22.6, //
      25, 23, 28, 24.4, 29.4, 27, 28, 29.6, 24.6, 30.4, 21, 29.4,
    ];
    // The crest: short spines standing off the back.
    for (var i = 2; i < 12; i += 2) {
      final x = spine[i], y = spine[i + 1];
      final dx = spine[i + 2] - spine[i - 2], dy = spine[i + 3] - spine[i - 1];
      final l = m.sqrt(dx * dx + dy * dy);
      p.ppath(
        [
          x + dy / l * 1.2,
          y - dx / l * 1.2,
          x + dy / l * 3.2,
          y - dx / l * 3.2,
        ],
        cyan,
        hi: 3,
      );
    }
    // Ribs: a cage hanging off the back.
    for (final (x, y, l) in [
      (13.6, 11.6, 3.4),
      (15.0, 14.2, 4.0),
      (16.0, 16.8, 3.4),
    ]) {
      p.ppath([x, y, x - l * .7, y + l * .5, x - l, y + l * 1.1], cyan, hi: 3);
    }
    // Vertebrae: a bead every step along the spine, smaller down the tail.
    var k = 0;
    for (var i = 0; i + 3 < spine.length; i += 2) {
      final x0 = spine[i], y0 = spine[i + 1];
      final dx = spine[i + 2] - x0, dy = spine[i + 3] - y0;
      final n = (m.sqrt(dx * dx + dy * dy) / 1.9).ceil();
      for (var j = 0; j < n; j++, k++) {
        final r = k > 14 ? p.by(.55, .7) : p.by(.85, 1.05);
        p.fill(ellipse(x0 + dx * j / n, y0 + dy * j / n, r, r), lime);
      }
    }
    // The skull: a solid head, an eye socket, a nostril, a loose jaw.
    p.fill(
      poly([1.4, 6.4, 5.6, 3.4, 10.4, 3, 12.2, 6, 10.6, 8.6, 2, 8.6]),
      lime,
    );
    p.erase(ellipse(8.6, 5.6, 1.6, 1.5));
    p.fill(ellipse(8.6, 5.6, .7, .7), p.c('pink'));
    p.erase(rectS(3, 6, 4, 7));
    for (final x in [3.0, 5.0, 7.0]) {
      p.erase(rectS(x, 8, x + 1, 9));
    }
    p.fill(
      poly([2.6, 10.4, 8.6, 10, 10.6, 8.8, 10.8, 10, 9, 11.4, 2.8, 11.6]),
      lime,
    );
    // Arms and legs: two bones each, a knuckle at the joints, three claws.
    void limb(List<double> pts) {
      p.fill(strokePath(pts, p.by(.5, .6)), lime);
      for (var i = 0; i < pts.length; i += 2) {
        p.fill(
          ellipse(pts[i], pts[i + 1], p.by(.85, 1.05), p.by(.85, 1.05)),
          lime,
        );
      }
      final x = pts[pts.length - 2], y = pts.last;
      for (final d in [-1.5, 0.0, 1.5]) {
        p.ppath([x - .6, y + d * .5, x - 2.6, y + d + .9], cyan, hi: 3);
      }
    }

    limb([13.2, 11, 10.4, 14.6, 7, 14.4]);
    limb([14.6, 13.6, 12.4, 18.4, 9, 19.4]);
    limb([18.4, 20.6, 14.6, 22.2, 16.2, 26, 13.4, 27]);
    limb([20.6, 22.4, 18.4, 25.4, 21, 28, 18.6, 29.4]);
  },
);

// ------------------------------------------------------------ shark

final _shark = PrintDesign(
  id: 'sunset_shark',
  title: 'Shark at sunset',
  catalog: 'print_kids_animals',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x16203A),
    Ink('sky', 0xFF8A2A),
    Ink('skyL', 0xFFB84A),
    Ink('sun', 0xFFE66A),
    Ink('sea', 0x1F6FD0),
    Ink('seaL', 0x5AB4F0),
    Ink('shark', 0x6E8EA8),
    Ink('sharkD', 0x48627E),
    Ink('white', 0xFFFDF4),
    Ink('mouth', 0xC0283A),
    Ink('palm', 0x1F7A4A),
  ],
  bestOn: const ['blue', 'white', 'black'],
  notes:
      'A round badge of a sunset: an orange sky, a big yellow sun, a palm '
      'at each side, the sea across the bottom, and a cartoon shark '
      'bursting straight up out of it with its mouth wide open, all teeth, '
      'breaking the top of the badge. For a bright blue kids\' tee.',
  draw: (p) {
    final ink = p.c('ink'), white = p.c('white');
    final badge = ellipse(16, 17, 14, 14);
    p.fill(badge, p.c('sky'));
    p.fill(inter(badge, rectS(0, 15, 32, 32)), p.c('skyL'));
    p.fill(inter(badge, ellipse(16, 21.4, 9.6, 9.6)), p.c('sun'));
    // Palms leaning in from the sides.
    for (final sx in [-1.0, 1.0]) {
      p.frame(16, 0, sx: sx, sy: 1, () {
        p.fill(
          inter(
            (x, y) => badge(16 + x * sx, y),
            strokePath([11.6, 23, 10.6, 17, 9, 12.6], .6),
          ),
          p.c('palm'),
        );
        for (final (dx, dy) in [
          (-3.4, -1.0),
          (-3.0, 1.6),
          (2.8, -1.8),
          (3.0, 1.0),
          (-.6, -3.0),
        ]) {
          p.fill(
            inter(
              (x, y) => badge(16 + x * sx, y),
              capsule(9, 12.4, 9 + dx, 12.4 + dy, .75),
            ),
            p.c('palm'),
          );
        }
      });
    }
    p.fill(inter(badge, rectS(0, 23, 32, 32)), p.c('sea'));
    // The shark: a pointed head, pale underneath, fins out to the sides.
    final head = poly([
      16,
      1.6,
      20.4,
      8,
      22.6,
      16,
      23,
      26,
      9,
      26,
      9.4,
      16,
      11.6,
      8,
    ]);
    p.fill(poly([9.6, 18, 4.6, 23.6, 10, 23]), p.c('sharkD'));
    p.fill(poly([22.4, 18, 27.4, 23.6, 22, 23]), p.c('sharkD'));
    p.fill(head, p.c('shark'));
    p.fill(inter(head, rectS(19.6, 0, 32, 32)), p.c('sharkD'));
    p.fill(inter(head, ellipse(16, 23, 5.4, 12)), white);
    p.fill(ellipse(12.6, 10.6, .9, 1), ink);
    p.fill(ellipse(19.4, 10.6, .9, 1), ink);
    // The mouth and its teeth.
    final mouth = ellipse(16, 17, 4.6, 4.2);
    p.fill(mouth, p.c('mouth'));
    p.fill(inter(mouth, ellipse(16, 19.6, 2.6, 1.8)), p.c('sky'));
    for (var i = 0; i < 4; i++) {
      final x = 12.2 + i * 2;
      p.fill(inter(mouth, poly([x, 12.6, x + 2, 12.6, x + 1, 15.6])), white);
      p.fill(inter(mouth, poly([x, 21.4, x + 2, 21.4, x + 1, 18.8])), white);
    }
    p.edge(mouth, ink, px: p.by(1, 2));
    // The splash where it leaves the water.
    for (final (x, y, r) in [
      (8.6, 25.0, 1.9),
      (11.6, 26.0, 2.0),
      (16.0, 26.6, 2.2),
      (20.4, 26.0, 2.0),
      (23.4, 25.0, 1.9),
    ]) {
      p.fill(ellipse(x, y, r, r * .8), white);
    }
    p.fill(inter(badge, rectS(0, 26.4, 32, 32)), p.c('sea'));
    for (final (x, y) in [
      (6.0, 27.6),
      (18.0, 28.6),
      (10.0, 29.6),
      (22.0, 27.6),
    ]) {
      p.fill(inter(badge, rectS(x, y, x + 4, y + .7)), p.c('seaL'));
    }
    p.outlineAll(ink, px: p.by(1, 2));
  },
);

// ------------------------------------------------------------ tiger face

final _tigerFace = PrintDesign(
  id: 'tiger_roar_face',
  title: 'Roaring tiger face',
  catalog: 'print_kids_animals',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x17131C),
    Ink('fur', 0xF2A23A),
    Ink('furD', 0xC8701E),
    Ink('white', 0xFFF8E8),
    Ink('eye', 0xD8F03A),
    Ink('nose', 0xE8607A),
    Ink('mouth', 0x8A1C2A),
    Ink('tongue', 0xF07A8A),
  ],
  bestOn: const ['orange', 'black', 'white'],
  notes:
      'A tiger\'s face filling the chest, mid-roar: a wide head with '
      'white cheek ruffs and brows, black stripes cutting in from the '
      'rim and down the forehead, narrowed yellow eyes, the mouth open '
      'on four fangs and a pink tongue. Just the face, no words (the RAWR '
      'tee has the lettered one). For an orange kids\' tee.',
  draw: (p) {
    final ink = p.c('ink'), white = p.c('white');
    // Ears, then the head with its ruffs.
    for (final sx in [-1.0, 1.0]) {
      p.fill(ellipse(16 + sx * 9.4, 6.6, 3.4, 3.4), p.c('furD'));
      p.fill(ellipse(16 + sx * 9.4, 7, 1.7, 1.8), white);
    }
    final head = union([
      ellipse(16, 15, 11.6, 10.6),
      poly([
        4.6,
        15,
        1.6,
        21.6,
        8,
        23.6,
        12,
        28,
        20,
        28,
        24,
        23.6,
        30.4,
        21.6,
        27.4,
        15,
      ]),
    ]);
    p.paint(
      head,
      p.dome(16, 13, 13, 13, [
        p.c('furD'),
        p.c('fur'),
        p.c('fur'),
      ], hard: !p.hi),
    );
    p.fill(inter(head, ellipse(6, 21, 4.6, 4.4)), white);
    p.fill(inter(head, ellipse(26, 21, 4.6, 4.4)), white);
    // Stripes: down the forehead and in from the sides.
    for (final (x0, x1, y) in [(14.6, 17.4, 4.6), (13.8, 18.2, 6.8)]) {
      p.fill(poly([x0, y, x1, y, 16, y + 2]), ink);
    }
    for (final sx in [-1.0, 1.0]) {
      for (final (y, len) in [
        (10.0, 4.6),
        (13.6, 4.0),
        (17.6, 4.6),
        (21.6, 4.0),
      ]) {
        final edge = 16 + sx * (y < 15 ? 11.2 : 12.6);
        p.fill(
          inter(
            head,
            poly([edge, y - 1, edge, y + 1.2, edge - sx * len, y + .6]),
          ),
          ink,
        );
      }
      // Brows and narrowed eyes.
      p.fill(
        poly([16 + sx * 2.4, 11.4, 16 + sx * 8, 8.8, 16 + sx * 7.6, 10.8]),
        white,
      );
      final eye = poly([
        16 + sx * 2.6,
        13.6,
        16 + sx * 7.6,
        11.4,
        16 + sx * 7,
        14.4,
      ]);
      p.fill(eye, p.c('eye'));
      p.fill(inter(eye, ellipse(16 + sx * 5.2, 13.2, .8, 1.4)), ink);
      p.edge(eye, ink, px: p.by(1, 2));
    }
    // The muzzle, nose and the open mouth.
    p.fill(ellipse(16, 18.4, 5.4, 3.4), white);
    p.fill(poly([13.6, 15.4, 18.4, 15.4, 16, 18]), p.c('nose'));
    final mouth = poly([10.6, 19.6, 21.4, 19.6, 19.6, 27, 12.4, 27]);
    p.fill(mouth, p.c('mouth'));
    p.fill(inter(mouth, ellipse(16, 26.4, 3, 2.6)), p.c('tongue'));
    for (final sx in [-1.0, 1.0]) {
      p.fill(
        poly([16 + sx * 4.8, 19.6, 16 + sx * 2.8, 19.6, 16 + sx * 3.8, 23]),
        white,
      );
      p.fill(
        poly([16 + sx * 3.6, 27, 16 + sx * 2, 27, 16 + sx * 2.8, 24.6]),
        white,
      );
    }
    p.edge(mouth, ink, px: p.by(1, 2));
    p.outlineAll(ink, px: p.by(1, 2));
  },
);

// ------------------------------------------------------------ stacked frogs

final _frogs = PrintDesign(
  id: 'frog_stack',
  title: 'Three tree frogs in a stack',
  catalog: 'print_kids_animals',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x14121C),
    Ink('orange', 0xFF9A2A),
    Ink('orangeD', 0xD0641E),
    Ink('green', 0x5FCB3A),
    Ink('greenD', 0x2F8F3A),
    Ink('blue', 0x3A9AF0),
    Ink('blueD', 0x1F5FC0),
    Ink('belly', 0xFFF2B8),
    Ink('white', 0xFFFDF4),
    Ink('red', 0xE2362E),
  ],
  bestOn: const ['black', 'white'],
  notes:
      'Three fat tree frogs sitting on each other, facing out: a blue one '
      'at the bottom, a green one with red eyes on it, a small orange one '
      'on top. Each has big round eyes on top of its head, a wide flat '
      'smile, a pale throat and sticky-toed hands gripping the frog '
      'below. For black cloth.',
  draw: (p) {
    final ink = p.c('ink');
    const cx = 16.0;
    const frogs = [
      (25.4, 10.4, 5.2, 'blue', 'blueD', 'white'),
      (16.6, 8.6, 4.6, 'green', 'greenD', 'red'),
      (8.4, 6.6, 3.9, 'orange', 'orangeD', 'white'),
    ];
    // Bodies from the bottom up, then every face: the eyes of the frog
    // underneath stand up either side of the one sitting on it.
    for (final (cy, rx, ry, body, dark, _) in frogs) {
      for (final sx in [-1.0, 1.0]) {
        p.fill(
          ellipse(cx + sx * (rx - .4), cy + ry * .35, 2.2, ry * .62),
          p.c(dark),
        );
      }
      final b = ellipse(cx, cy, rx, ry);
      p.paint(
        b,
        p.dome(cx, cy, rx, ry, [p.c(dark), p.c(body), p.c(body)], hard: !p.hi),
      );
      p.fill(
        inter(b, ellipse(cx, cy + ry * .9, rx * .62, ry * .7)),
        p.c('belly'),
      );
    }
    for (final (cy, rx, ry, body, _, iris) in frogs) {
      for (final sx in [-1.0, 1.0]) {
        final ex = cx + sx * rx * .7, ey = cy - ry * .8;
        p.fill(ellipse(ex, ey, 2.5, 2.4), p.c(body));
        p.fill(ellipse(ex, ey, 1.8, 1.7), p.c(iris));
        p.fill(ellipse(ex, ey + .1, .8, 1), ink);
      }
      // A wide smile, turned up at the ends, and the hands.
      final mw = rx * .5;
      p.fill(rectS(cx - mw, cy, cx + mw, cy + p.by(.8, .3)), ink);
      for (final sx in [-1.0, 1.0]) {
        p.fill(
          rectS(cx + sx * mw - .5, cy - .9, cx + sx * mw + .5, cy + .1),
          ink,
        );
        final hx = cx + sx * (rx * .34), hy = cy + ry + .2;
        for (final d in [-1.5, 0.0, 1.5]) {
          p.fill(ellipse(hx + d, hy, .8, .9), p.c(body));
        }
      }
    }
    p.outlineAll(ink, px: p.by(1, 2));
  },
);
