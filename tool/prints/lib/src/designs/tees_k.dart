/// All-over prints: tiles that repeat over a whole top (kind `tile`, 32 x 32,
/// joining at every edge), and the single prints worn with them: a swarm of
/// little bugs with one big beetle, and a loud neon ball-game set with a
/// giant word for the back.
library;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesK = <PrintDesign>[
  _bugTile,
  _heroBeetle,
  _sportTile,
  _ballpark,
  _baseballBack,
];

/// Draws [motif] nine times, a tile apart each way, so whatever crosses an
/// edge comes back in on the other side.
void _everyWay(void Function(double dx, double dy) motif) {
  for (final dy in [-32.0, 0.0, 32.0]) {
    for (final dx in [-32.0, 0.0, 32.0]) {
      motif(dx, dy);
    }
  }
}

// ------------------------------------------------------------ bug swarm

void _legs(Pen p, int c, List<(double, double, double, double)> legs) {
  final r = p.by(.45, .26);
  for (final sx in [-1.0, 1.0]) {
    for (final (x0, y0, x1, y1) in legs) {
      p.fill(capsule(sx * x0, y0, sx * x1, y1, r), c);
    }
  }
}

void _ant(Pen p, int c, int _) {
  _legs(p, c, [
    (.3, -.8, 2.2, -1.9),
    (.3, -.2, 2.4, .3),
    (.3, .4, 2.1, 2.3),
    (.3, -2.3, 1.5, -3.5),
  ]);
  p.fill(ellipse(0, -2, .95, .85), c);
  p.fill(ellipse(0, -.3, .7, .9), c);
  p.fill(ellipse(0, 1.8, 1.15, 1.55), c);
}

void _beetle(Pen p, int c, int _) {
  _legs(p, c, [
    (1, -.8, 2.6, -1.8),
    (1.2, .6, 2.9, .8),
    (1, 1.8, 2.5, 3.2),
    (.3, -2.4, 1.3, -3.5),
  ]);
  p.fill(ellipse(0, .7, 1.75, 2.3), c);
  p.fill(ellipse(0, -2, 1.1, .9), c);
  if (p.hi) {
    p.erase(rectS(-.13, -.6, .13, 3));
    p.erase(rectS(-1.5, -1.2, 1.5, -.95));
  }
}

void _fly(Pen p, int c, int wing) {
  for (final sx in [-1.0, 1.0]) {
    p.fill(poly([sx * .3, -.8, sx * 3.2, .9, sx * 1.3, 2.6]), wing);
  }
  _legs(p, c, [(.4, -1, 1.9, -2.2), (.4, 1.2, 1.4, 3)]);
  p.fill(ellipse(0, .2, .9, 1.9), c);
  p.fill(ellipse(0, -2, .85, .75), c);
}

void _moth(Pen p, int c, int wing) {
  for (final sx in [-1.0, 1.0]) {
    p.fill(poly([0, -1.2, sx * 3.5, -2.6, sx * 2.9, .6, 0, .6]), c);
    p.fill(poly([0, .4, sx * 2.5, .8, sx * 1.7, 2.9, 0, 1.8]), wing);
    if (p.hi) p.fill(ellipse(sx * 2.2, -1.2, .55, .55), wing);
  }
  _legs(p, c, [(.2, -1.6, 1, -3.3)]);
  p.fill(ellipse(0, .2, .6, 2), c);
}

void _spider(Pen p, int c, int _) {
  _legs(p, c, [
    (.4, -.6, 2.4, -2.6),
    (.4, -.2, 3.1, -.9),
    (.4, .3, 3.1, 1.3),
    (.4, .7, 2.3, 3),
  ]);
  p.fill(ellipse(0, .6, 1.35, 1.5), c);
  p.fill(ellipse(0, -1.1, .85, .8), c);
}

void _ladybird(Pen p, int c, int wing) {
  _legs(p, c, [(1, -1, 2.5, -1.7), (1.2, .4, 2.7, .7), (1, 1.4, 2.3, 2.6)]);
  p.fill(ellipse(0, .4, 1.9, 1.9), c);
  p.fill(ellipse(0, -1.7, 1, .8), c);
  if (p.hi) {
    p.erase(rectS(-.13, -.9, .13, 2.4));
    for (final (x, y) in [(-.9, 0.0), (.9, 0.0), (-.8, 1.3), (.8, 1.3)]) {
      p.fill(ellipse(x, y, .36, .36), wing);
    }
  }
}

final _bugTile = PrintDesign(
  id: 'bug_swarm_tile',
  title: 'Bug swarm (all-over)',
  catalog: 'print_allover_bugs',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [Ink('bug', 0xE9E7DD, 'contrast'), Ink('wing', 0x85858E)],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'An all-over tile: little bugs seen from above, crawling every '
      'which way: ants, beetles, flies, moths, spiders and ladybirds, as '
      'if a field guide had been shaken out over the shirt. One ink '
      '(dark on pale cloth, pale on dark cloth) and a grey for the wings. '
      'Worn with the big beetle on the chest.',
  draw: (p) {
    final c = p.c('bug'), wing = p.c('wing');
    const bugs = <(void Function(Pen, int, int), double, double, double)>[
      (_ant, 4, 4.6, 30),
      (_beetle, 13.6, 4, -24),
      (_fly, 24.6, 5.6, 140),
      (_moth, 7.6, 13.6, 78),
      (_spider, 18.6, 12.4, 12),
      (_ant, 28.4, 15.6, -62),
      (_beetle, 3.6, 23.6, 200),
      (_fly, 12.6, 21.6, -34),
      (_ladybird, 22, 22, 48),
      (_ant, 29.6, 26.6, 112),
      (_moth, 16.6, 29.6, -100),
      (_spider, 6.6, 30.4, 150),
      (_ladybird, 31, 8.6, -80),
      (_ant, 21.4, 30.6, 5),
    ];
    _everyWay((dx, dy) {
      for (final (bug, x, y, a) in bugs) {
        p.frame(x + dx, y + dy, angle: a, () => bug(p, c, wing));
      }
    });
  },
);

final _heroBeetle = PrintDesign(
  id: 'hero_beetle',
  title: 'The big beetle',
  catalog: 'print_allover_bugs',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x15131C),
    Ink('greenD', 0x0F6A4A),
    Ink('green', 0x1FB86A),
    Ink('greenL', 0x9AF08A),
    Ink('redD', 0x9A2418),
    Ink('red', 0xE2452A),
    Ink('gold', 0xFFC83A),
    Ink('white', 0xFFFDF4),
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'One huge shiny beetle crawling up the chest at a slant, over the '
      'swarm of little ones: metal-green wing cases with a gold line down '
      'the join and a light streak on each, a red shield and head, two '
      'curved horns, black jointed legs. Our own beetle (no species '
      'label).',
  draw: (p) {
    final ink = p.c('ink');
    p.frame(16, 16.6, angle: -22, () {
      // Legs: two bones each, a foot hooking back.
      final r = p.by(.75, .6);
      for (final sx in [-1.0, 1.0]) {
        for (final (y0, x1, y1, x2, y2) in [
          (-5.0, 9.0, -9.0, 11.6, -12.4),
          (0.0, 10.4, .6, 13.4, 3.6),
          (5.0, 9.4, 9.0, 10.6, 13.6),
        ]) {
          p.fill(strokePath([sx * 4, y0, sx * x1, y1, sx * x2, y2], r), ink);
          p.fill(ellipse(sx * x1, y1, 1, 1), ink);
        }
        // Horns.
        p.fill(
          strokePath([sx * 1.4, -11, sx * 3.4, -13.6, sx * 2.2, -15.4], r),
          ink,
        );
      }
      // Wing cases.
      final cases = ellipse(0, 3.4, 7.4, 9.6);
      p.paint(
        cases,
        p.dome(0, 3.4, 7.4, 9.6, [
          p.c('greenD'),
          p.c('green'),
          p.c('green'),
          p.c('greenL'),
        ], hard: !p.hi),
      );
      p.fill(inter(cases, rectS(-.4, -6, .4, 14)), p.c('gold'));
      for (final sx in [-1.0, 1.0]) {
        p.fill(
          inter(cases, capsule(sx * 3.4, -2, sx * 4, 6, p.by(.5, .45))),
          p.c('white'),
        );
      }
      p.edge(cases, ink, px: p.by(1, 2));
      // The shield and the head.
      final shield = ellipse(0, -6.6, 5.8, 3.6);
      p.paint(
        shield,
        p.dome(0, -6.6, 5.8, 3.6, [
          p.c('redD'),
          p.c('red'),
          p.c('red'),
        ], hard: !p.hi),
      );
      p.fill(inter(shield, ellipse(-2, -7.8, 1.6, .7)), p.c('gold'));
      p.edge(shield, ink, px: p.by(1, 2));
      final head = ellipse(0, -10.6, 2.8, 2.2);
      p.fill(head, p.c('redD'));
      for (final sx in [-1.0, 1.0]) {
        p.fill(ellipse(sx * 2, -10.8, .8, .9), ink);
      }
      p.edge(head, ink, px: p.by(1, 2));
    });
  },
);

// ------------------------------------------------------------ ball game

const _neon = [
  Ink('pink', 0xFF3E9A),
  Ink('yellow', 0xFFE83A),
  Ink('lime', 0xA8F03A),
  Ink('white', 0xFFFDF4),
];

final _sportTile = PrintDesign(
  id: 'ball_game_tile',
  title: 'Ball game confetti (all-over)',
  catalog: 'print_allover_sports',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: _neon,
  bestOn: const ['orange', 'black', 'white'],
  notes:
      'An all-over tile, loud and flat: baseballs with pink stitching, '
      'pink stars, yellow bolts, lime triangles and bats, white dashes, '
      'thrown about on bright orange cloth with no outlines, like early '
      '90s kids\' sportswear. Worn with the ballpark on the chest and the '
      'giant word across the back.',
  draw: (p) {
    final pink = p.c('pink'), yellow = p.c('yellow');
    final lime = p.c('lime'), white = p.c('white');
    void ball(double x, double y) {
      final b = ellipse(x, y, 2.6, 2.6);
      p.fill(b, white);
      final t = p.by(1.0, .5);
      p.fill(inter(b, ring(x - 3.3, y, 2.6, 2.6, t)), pink);
      p.fill(inter(b, ring(x + 3.3, y, 2.6, 2.6, t)), pink);
    }

    void bolt(double x, double y, int c) => p.fill(
      poly([
        x + 1.6,
        y - 3.4,
        x - 1.6,
        y + .4,
        x,
        y + .4,
        x - 1.4,
        y + 3.4,
        x + 1.8,
        y - .6,
        x + .2,
        y - .6,
      ]),
      c,
    );

    void bat(double x, double y, double a) => p.frame(x, y, angle: a, () {
      p.fill(poly([-.5, -4, .5, -4, 1.1, 2.6, 0, 4, -1.1, 2.6]), lime);
      p.fill(ellipse(0, -4.2, .9, .6), lime);
    });

    void dashes(double x, double y, double a, int c) =>
        p.frame(x, y, angle: a, () {
          for (final d in [-2.4, 0.0, 2.4]) {
            p.fill(capsule(d - .7, d.abs() * .3, d + .7, d.abs() * .3, .5), c);
          }
        });

    _everyWay((dx, dy) {
      ball(5 + dx, 5 + dy);
      ball(21.6 + dx, 19 + dy);
      p.fill(star(15 + dx, 5.6 + dy, 3, 1.25), pink);
      p.fill(star(4.6 + dx, 22.6 + dy, 2.6, 1.1, a0: -70), pink);
      p.fill(star(29 + dx, 28.6 + dy, 2.4, 1), yellow);
      bolt(25.6 + dx, 6.6 + dy, yellow);
      bolt(12.6 + dx, 26.6 + dy, yellow);
      bat(11 + dx, 14.6 + dy, 40);
      bat(29.6 + dx, 16 + dy, -30);
      p.fill(
        poly(<double>[17, 11.6, 21, 12.6, 18, 15.6].shifted(dx, dy)),
        lime,
      );
      p.fill(
        poly(<double>[19.6, 27, 23.4, 26, 22.6, 30].shifted(dx, dy)),
        pink,
      );
      dashes(4 + dx, 13.4 + dy, 20, white);
      dashes(15.6 + dx, 20.6 + dy, -40, white);
      dashes(24 + dx, 12.6 + dy, 70, pink);
      dashes(8 + dx, 30.6 + dy, -10, lime);
    });
  },
);

extension on List<double> {
  /// These points moved by ([dx], [dy]).
  List<double> shifted(double dx, double dy) => [
    for (var i = 0; i < length; i++) this[i] + (i.isEven ? dx : dy),
  ];
}

final _ballpark = PrintDesign(
  id: 'ballpark_kids',
  title: 'Ballpark (four kids on the diamond)',
  catalog: 'print_allover_sports',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x2A1F5A),
    ..._neon,
    Ink('skin', 0xF2B48A),
    Ink('skinD', 0xB8764E),
    Ink('blue', 0x3A6AE8),
  ],
  bestOn: const ['orange', 'white', 'black'],
  notes:
      'A ball diamond seen from above and tipped up like a playing card: '
      'a pink infield edged in lime, white bases, a pitcher\'s spot, and '
      'four cartoon kids in pink caps at the bases: one at bat, one '
      'pitching, two waiting. Flat neon with a violet outline. Our own '
      'kids, no team.',
  draw: (p) {
    final ink = p.c('ink'), white = p.c('white'), pink = p.c('pink');
    p.fill(poly([16, 1.6, 30.4, 16, 16, 30.4, 1.6, 16]), p.c('lime'));
    p.fill(poly([16, 4.4, 27.6, 16, 16, 27.6, 4.4, 16]), pink);
    p.fill(poly([16, 9.6, 22.4, 16, 16, 22.4, 9.6, 16]), p.c('lime'));
    p.fill(ellipse(16, 16, 1.7, 1.2), white);
    for (final (x, y) in [
      (16.0, 5.6),
      (26.4, 16.0),
      (16.0, 26.4),
      (5.6, 16.0),
    ]) {
      p.fill(poly([x, y - 1.5, x + 1.5, y, x, y + 1.5, x - 1.5, y]), white);
    }
    // A kid: cap, face, shirt, shorts; [bat] holds one up.
    void kid(double x, double y, String shirt, String skin, {int bat = 0}) {
      p.fill(rectS(x - 1.5, y + 1.6, x + 1.5, y + 4.6), p.c(shirt));
      p.fill(rectS(x - 1.5, y + 4.6, x + 1.5, y + 6), p.c('blue'));
      p.fill(rectS(x - 1.5, y + 6, x - .3, y + 7.4), p.c(skin));
      p.fill(rectS(x + .3, y + 6, x + 1.5, y + 7.4), p.c(skin));
      p.fill(ellipse(x, y, 1.9, 1.8), p.c(skin));
      p.fill(inter(ellipse(x, y, 1.9, 1.8), rectS(0, 0, 32, y - .3)), pink);
      p.fill(rectS(x - 2.6, y - .7, x + .4, y - .1), pink);
      if (p.hi) {
        p.fill(ellipse(x - .7, y + .5, .26, .3), ink);
        p.fill(ellipse(x + .7, y + .5, .26, .3), ink);
      }
      if (bat != 0) {
        p.fill(
          capsule(x + bat * 1.6, y + 3, x + bat * 3.6, y - 2.4, p.by(.55, .5)),
          p.c('yellow'),
        );
      } else {
        p.fill(rectS(x - 2.5, y + 1.8, x - 1.5, y + 4), p.c(skin));
        p.fill(rectS(x + 1.5, y + 1.8, x + 2.5, y + 4), p.c(skin));
      }
    }

    kid(16, 2.4, 'white', 'skin');
    kid(5.4, 11.6, 'yellow', 'skinD');
    kid(26.6, 11.6, 'white', 'skinD');
    kid(16, 22.4, 'yellow', 'skin', bat: 1);
    p.fill(ellipse(16, 12.6, .9, .9), white);
    p.outlineAll(ink, px: p.by(1, 2));
  },
);

final _baseballBack = PrintDesign(
  id: 'baseball_word_back',
  title: 'BASEBALL (the giant word, back)',
  catalog: 'print_allover_sports',
  kind: 'back',
  width: 40,
  height: 24,
  inks: _neon,
  bestOn: const ['orange', 'black'],
  notes:
      'Back print: the one word BASEBALL in tall yellow capitals from '
      'edge to edge, a hard pink shadow behind every letter, a lime '
      'zigzag under it with a ball at each end. No outline, like the '
      'tile it sits on.',
  draw: (p) {
    // The condensed capitals, square-cut and stretched to more than
    // twice their height.
    final word = font4.text('BASEBALL');
    p.fill(
      (x, y) => y >= 1 && word.at(x.floor(), ((y - 1) * 7 / 16).floor()),
      p.c('yellow'),
    );
    p.dropShadow(p.c('pink'), 1, 1);
    final zig = <double>[
      for (var i = 0; i <= 12; i++) ...[6 + i * 2.4, i.isEven ? 22.2 : 19.8],
    ];
    p.fill(strokePath(zig, p.by(.55, .5)), p.c('lime'));
    for (final x in [2.6, 37.4]) {
      final b = ellipse(x, 21, 2.2, 2.2);
      p.fill(b, p.c('white'));
      p.fill(inter(b, ring(x - 2.8, 21, 2.2, 2.2, p.by(1.0, .5))), p.c('pink'));
    }
  },
);
