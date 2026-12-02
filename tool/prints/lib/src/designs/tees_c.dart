/// Prints 11-15 (+ the monsters' back): checker race, monster lineup,
/// Oops, tiger Rawr, etched sailboat.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesC = <PrintDesign>[
  _checkerRace,
  _monsterLineup,
  _monsterBack,
  _oops,
  _tigerRawr,
  _etchedSailboat,
];

/// A shape leaning right by [k] per unit of height around the line y = [cy].
Shape slanted(Shape s, double k, double cy) =>
    (x, y) => s(x + (y - cy) * k, y);

// ------------------------------------------------------------ checker race

final _digit1 = Bits.rows(['.#.', '##.', '.#.', '.#.', '.#.', '.#.', '###']);

final _checkerRace = PrintDesign(
  id: 'checker_race',
  title: 'MOTOR CLUB checker race',
  catalog: 'print_checker_race',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1A1A22),
    Ink('white', 0xF8F6EE),
    Ink('grey', 0xB4B4C0),
    Ink('red', 0xDC3027),
    Ink('redD', 0x8E1C22),
    Ink('blue', 0x2B5BD2),
    Ink('blueD', 0x1B3A8C),
    Ink('yel', 0xFFD23A),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'Fixed ink. The waving flag\'s white squares are real white ink, so '
      'it survives on coloured cloth; the red numbers can be recoloured for '
      'a team by swapping red / redD.',
  draw: (p) {
    final ink = p.c('ink');
    // numbers 7 and 12, italic, red with ink outline and blue shadow
    final seven = font5.glyph('7'), two = font5.glyph('2');
    final num7 = p.bitsShape(seven, 0.0, 13, k: 2);
    final num1 = p.bitsShape(_digit1, 12.0, 13, k: 2);
    final num2 = p.bitsShape(two, 21.6, 13, k: 2);
    final nums = slanted(union([num7, num1, num2]), .16, 20);
    p.fill(nums, p.c('red'));
    p.edge(nums, ink, px: p.by(1, 2));
    p.fill(inter(nums, (x, y) => y > 24.2), p.c('redD'));
    p.dropShadow(p.c('blueD'), p.by(1.0, .75), p.by(1.0, .75));
    // header: MOTOR / CLUB, flag on the right
    for (final (t, x, y) in [
      (font3.text('MOTOR'), 1.0, 1.0),
      (font3.text('CLUB'), 1.0, 7.0),
    ]) {
      final sh = p.bitsShape(t, x, y);
      p.fill(sh, p.c('blue'));
      if (p.hi) p.fill(p.bitsShape(t, x + .25, y + .25), p.c('blueD'));
      p.fill(sh, p.c('blue'));
    }
    // waving checkered flag
    final cell = p.by(2.8, 1.4);
    final flag = (double x, double y) {
      final sy = y - m.sin((x - 23.2) * .9) * 1.2;
      return x >= 23.2 && x < 31.6 && sy >= .6 && sy < .6 + 9;
    };
    p.paint(flag, (x, y) {
      final sy = y - m.sin((x - 23.2) * .9) * 1.2;
      final i = ((x - 23.2) / cell).floor() + ((sy - .6) / cell).floor();
      final shade = m.cos((x - 23.2) * .9) < -.3;
      if (i.isEven) return shade ? p.c('grey') : p.c('white');
      return ink;
    });
    p.edge(flag, ink, px: p.by(1, 2), outside: false);
    p.pline(22.6, 0, 22.6, 12, ink, lo: 1, hi: 3);
    // checker band along the bottom
    for (var x = 0; x < 32; x += 2) {
      final odd = (x ~/ 2).isOdd;
      p.fill(rectS(x.toDouble(), 29, x + 2.0, 31), odd ? ink : p.c('white'));
      p.fill(rectS(x.toDouble(), 31, x + 2.0, 32), odd ? p.c('white') : ink);
    }
    p.fill(rectS(0, 29, 32, 29.0 + p.by(0.0, .0)), ink);
  },
);

// ------------------------------------------------------------ monsters

typedef _Mon = ({String id, String body, String shade, double h});

const _mons = <_Mon>[
  (id: 'blip', body: 'green', shade: 'greenD', h: 19),
  (id: 'spike', body: 'purple', shade: 'purpleD', h: 12),
  (id: 'bloop', body: 'orange', shade: 'orangeD', h: 14),
  (id: 'tent', body: 'teal', shade: 'tealD', h: 17),
  (id: 'fuzz', body: 'pink', shade: 'pinkD', h: 15),
];

void _monster(Pen p, int n, double cx, double base) {
  final ink = p.c('ink');
  final mo = _mons[n];
  final body = p.c(mo.body), shade = p.c(mo.shade);
  void eye(double x, double y, double r, {double look = 0}) {
    p.fill(ellipse(x, y, r, r * 1.05), p.c('white'));
    p.fill(
      ellipse(
        x + look,
        y + r * .15,
        p.by(r * .5, r * .5),
        p.by(r * .55, r * .55),
      ),
      ink,
    );
    p.edge(ellipse(x, y, r, r * 1.05), ink, px: p.by(0, 1), emptyOnly: false);
  }

  p.frame(cx, base, () {
    switch (n) {
      case 0: // blip: tall, one big eye
        final b = rrect(-3.1, -19, 3.1, -.6, 2.8);
        p.paint(b, (x, y) => x > 1.2 ? shade : body);
        p.edge(b, ink, px: p.by(1, 2));
        eye(0, -13.6, 2.35, look: .4);
        p.ppath([-1.8, -8.2, -.6, -6.8, .6, -8.2, 1.8, -6.8], ink);
        p.fill(rectS(-1.4, -4, 1.4, -3.4), p.c('white'));
        p.fill(ellipse(-1.8, -.6, 1.2, .7), shade);
        p.fill(ellipse(1.8, -.6, 1.2, .7), shade);
        if (p.hi) {
          for (final y in [-3.0, -1.6]) {
            p.fill(ellipse(-1.8, y - 2, .35, .35), shade);
            p.fill(ellipse(1.2, y - 4, .35, .35), shade);
          }
        }
      case 1: // spike: short, jagged
        final spikes = poly([
          -3.2,
          -9,
          -2.4,
          -13.4,
          -1.2,
          -9.6,
          0,
          -14,
          1.2,
          -9.6,
          2.4,
          -13.4,
          3.2,
          -9,
        ]);
        final b = union([rrect(-3.2, -10, 3.2, -.6, 2.6), spikes]);
        p.paint(b, (x, y) => x > 1.4 ? shade : body);
        p.edge(b, ink, px: p.by(1, 2));
        eye(-1.35, -6.4, 1.15);
        eye(1.35, -6.4, 1.15);
        p.fill(rectS(-2.4, -3.2, 2.4, -1.6), ink);
        for (final x in [-2.0, -.4, 1.2]) {
          p.fill(rectS(x, -3.2, x + .8, -2.4), p.c('white'));
        }
      case 2: // bloop: round, antennae, three eyes
        final b = ellipse(0, -6.4, 3.3, 6.0);
        p.paint(b, (x, y) => x > 1.2 ? shade : body);
        for (final sx in [-1.6, 1.6]) {
          p.fill(capsule(sx, -11.6, sx * 1.5, -14.4, .45), ink);
          p.fill(ellipse(sx * 1.5, -14.4, 1.0, 1.0), p.c('yel'));
          p.edge(ellipse(sx * 1.5, -14.4, 1.0, 1.0), ink, px: p.by(0, 1));
        }
        p.edge(b, ink, px: p.by(1, 2));
        eye(0, -9.6, 1.1);
        eye(-1.7, -6.8, 1.0);
        eye(1.7, -6.8, 1.0);
        p.fill(ellipse(0, -3.0, 1.2, .8), ink);
        p.fill(ellipse(-1.8, -.4, 1.0, .6), shade);
        p.fill(ellipse(1.8, -.4, 1.0, .6), shade);
      case 3: // tentacles
        final head = ellipse(0, -12.6, 3.2, 4.2);
        final legs = union([
          capsule(-2.0, -9, -2.4, -1.4, .85),
          capsule(0, -9, 0, -.8, .85),
          capsule(2.0, -9, 2.5, -1.8, .85),
        ]);
        final b = union([head, legs]);
        p.paint(b, (x, y) => x > 1.3 ? shade : body);
        p.edge(b, ink, px: p.by(1, 2));
        eye(-1.0, -13.2, 1.35, look: -.2);
        eye(1.5, -11.6, .8);
        p.ppath([-1.8, -9.6, -.4, -9.0, 1.2, -9.6], ink);
        for (final y in [-6.0, -3.4]) {
          p.fill(ellipse(-2.0, y, .35, .35), shade);
          p.fill(ellipse(2.0, y - .6, .35, .35), shade);
        }
      default: // fuzz: furry, horns, toothy grin
        final pts = <double>[];
        for (var i = 0; i < 24; i++) {
          final a = i / 24 * m.pi * 2;
          final r = i.isEven ? 3.9 : 3.0;
          pts
            ..add(m.cos(a) * r)
            ..add(-7.2 + m.sin(a) * (r * 1.7));
        }
        final b = poly(pts);
        p.paint(b, (x, y) => x > 1.4 ? shade : body);
        p.edge(b, ink, px: p.by(1, 2));
        for (final sg in [-1.0, 1.0]) {
          final horn = poly([
            sg * 2.0,
            -12.6,
            sg * 3.6,
            -15.4,
            sg * 3.2,
            -11.6,
          ]);
          p.fill(horn, p.c('white'));
          p.edge(horn, ink, px: p.by(1, 2), emptyOnly: true);
        }
        eye(-1.35, -9.4, 1.15);
        eye(1.35, -9.4, 1.15);
        final mouth = ellipse(0, -5.4, 2.6, 1.8);
        p.fill(mouth, ink);
        p.fill(rectS(-2, -6.7, 2, -5.7), p.c('white'));
        p.fill(rectS(-1.4, -4.4, 1.4, -3.9), p.c('white'));
        p.fill(ellipse(-1.8, -.5, 1.1, .6), shade);
        p.fill(ellipse(1.8, -.5, 1.1, .6), shade);
    }
  });
}

const _monInks = [
  Ink('ink', 0x1D1B26),
  Ink('white', 0xFAF8EE),
  Ink('green', 0x5CC85A),
  Ink('greenD', 0x2F8F3C),
  Ink('purple', 0x9A5CD8),
  Ink('purpleD', 0x6030A0),
  Ink('orange', 0xF28A3A),
  Ink('orangeD', 0xB8541C),
  Ink('teal', 0x3CB8C8),
  Ink('tealD', 0x1F7D96),
  Ink('pink', 0xF062A0),
  Ink('pinkD', 0xB03672),
  Ink('yel', 0xFFD23A),
  Ink('grey', 0x8C8A9A),
];

final _monsterLineup = PrintDesign(
  id: 'monster_lineup',
  title: 'Monster lineup (front)',
  catalog: 'print_monster_lineup',
  width: 32,
  height: 32,
  inks: _monInks,
  bestOn: const ['cream', 'white'],
  notes:
      'Fixed full-colour ink; the five bodies (green, purple, orange, teal, '
      'pink) can each be recoloured on their own. Pairs with '
      'monster_lineup_back (GET READY).',
  draw: (p) {
    final base = 29.4;
    // ground shadow
    p.fill(ellipse(16, base + .6, 15.6, .9), p.c('grey'));
    for (var i = 0; i < 5; i++) {
      _monster(p, i, 3.9 + i * 6.05, base);
    }
    if (p.hi) {
      p.sparkle(2.2, 4, 1.4, p.c('yel'));
      p.sparkle(29.6, 8, 1.2, p.c('yel'));
    }
  },
);

final _monsterBack = PrintDesign(
  id: 'monster_lineup_back',
  title: 'Monster lineup (back): GET READY',
  catalog: 'print_monster_lineup',
  kind: 'back',
  width: 40,
  height: 24,
  inks: _monInks,
  bestOn: const ['cream', 'white'],
  notes:
      'Back print for the same tee; place it high between the shoulder '
      'blades. Fixed ink. The five peeking monsters repeat the front.',
  draw: (p) {
    final ink = p.c('ink');
    const cols = ['green', 'purple', 'orange', 'teal', 'pink'];
    const shades = ['greenD', 'purpleD', 'orangeD', 'tealD', 'pinkD'];
    // GET
    final get = font5.text('GET', gap: 2);
    final gx = ((40 - get.w) / 2).floorToDouble();
    final getShape = p.bitsShape(get, gx, 1.5);
    p.paint(getShape, (x, y) => p.c('yel'));
    // READY, one colour per letter
    final ready = font5.text('READY', gap: 2);
    final rx = ((40 - ready.w) / 2).floorToDouble();
    final rs = p.bitsShape(ready, rx, 10.5);
    p.paint(rs, (x, y) {
      final i = ((x - rx) / 7).floor().clamp(0, 4);
      return p.c(cols[i]);
    });
    p.fill(inter(rs, (x, y) => y > 15.6), p.c('white'));
    p.paint(inter(rs, (x, y) => y > 15.6), (x, y) {
      final i = ((x - rx) / 7).floor().clamp(0, 4);
      return p.c(shades[i]);
    });
    p.outlineAll(ink, px: p.by(1, 2));
    p.dropShadow(p.c('grey'), p.by(1.0, .5), p.by(1.0, .5));
    // bolts either side of GET
    for (final sg in [0.0, 1.0]) {
      final x0 = 2.5 + sg * 28.0;
      final bolt = poly([
        x0 + 2,
        1,
        x0,
        5.2,
        x0 + 1.6,
        5.2,
        x0 + .4,
        9.6,
        x0 + 4.2,
        4,
        x0 + 2.6,
        4,
        x0 + 4.2,
        1,
      ]);
      p.fill(bolt, p.c('yel'));
      p.edge(bolt, ink, px: p.by(1, 2), emptyOnly: true);
    }
    // monsters peeking up from the bottom edge
    for (var i = 0; i < 5; i++) {
      final cx = 3.9 + i * 8.05;
      final dome = ellipse(cx, 24.6, 3.7, 5.2);
      p.paint(dome, (x, y) => x > cx + 1.3 ? p.c(shades[i]) : p.c(cols[i]));
      p.edge(dome, ink, px: p.by(1, 2), emptyOnly: false);
      p.fill(
        ellipse(cx - 1.2, 21.6, p.by(.6, .85), p.by(.7, .95)),
        p.c('white'),
      );
      p.fill(
        ellipse(cx + 1.2, 21.6, p.by(.6, .85), p.by(.7, .95)),
        p.c('white'),
      );
      if (p.hi) {
        p.fill(ellipse(cx - 1.1, 21.8, .4, .5), ink);
        p.fill(ellipse(cx + 1.3, 21.8, .4, .5), ink);
      } else {
        p.cell((cx - 1.2).floor(), 21, ink);
        p.cell((cx + 1.2).floor(), 21, ink);
      }
    }
  },
);

// ------------------------------------------------------------ Oops

/// A wobbly pencil loop / path: points with jitter.
List<double> _wob(List<double> pts, int seed, double amt) {
  return [
    for (var i = 0; i < pts.length; i++)
      pts[i] + (hash(i, seed, 77) - .5) * amt,
  ];
}

List<double> _loop(
  double cx,
  double cy,
  double rx,
  double ry,
  int n, {
  double a0 = -70,
  double turn = 400,
}) {
  final o = <double>[];
  for (var i = 0; i <= n; i++) {
    final a = (a0 + turn * i / n) * m.pi / 180;
    final grow = 1 + (i / n - .5) * .08;
    o
      ..add(cx + m.cos(a) * rx * grow)
      ..add(cy + m.sin(a) * ry * grow);
  }
  return o;
}

final _oops = PrintDesign(
  id: 'oops',
  title: 'Oops (pencil + ink blot)',
  catalog: 'print_oops',
  width: 32,
  height: 32,
  inks: const [
    Ink('lead', 0x3B3B46),
    Ink('leadL', 0x8F8F9C),
    Ink('blot', 0x14142A),
    Ink('blotL', 0x4A4F8A),
    Ink('blotS', 0x2B2E5C),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'Pencil (lead / leadL) and ink blot are all fixed ink. The blot '
      'could be a team colour: swap blot / blotS / blotL together.',
  draw: (p) {
    final w1 = p.by(2, 5), w2 = p.by(1, 2);
    void stroke(List<double> pts, int seed, {bool second = true}) {
      final a = _wob(pts, seed, p.by(.45, 1.0));
      p.ppath(a, p.c('lead'), lo: w1, hi: w1);
      if (second) {
        final b = [
          for (var i = 0; i < pts.length; i++)
            pts[i] +
                (i.isEven ? .7 : -.6) +
                (hash(i, seed, 5) - .5) * p.by(.3, .9),
        ];
        p.ppath(b, p.c('leadL'), lo: w2, hi: w2);
      }
    }

    // O o p s (second light pass only in the clean version)
    final two = p.hi;
    stroke(_loop(5.8, 11.4, 4.4, 5.6, 22, a0: -60, turn: 410), 1, second: two);
    stroke(_loop(13.6, 13.4, 2.9, 3.6, 16, a0: -40, turn: 400), 2, second: two);
    stroke([18.6, 10.2, 18.4, 20.8], 3, second: two);
    stroke(
      _loop(21.4, 13.4, 2.9, 3.6, 16, a0: 130, turn: -400),
      4,
      second: two,
    );
    stroke(
      [
        28.2,
        10.8,
        27.0,
        10.0,
        25.8,
        11.2,
        26.6,
        13.0,
        28.2,
        14.2,
        28.0,
        16.0,
        26.6,
        16.8,
        25.0,
        16.0,
      ],
      5,
      second: false,
    );
    // underline scribble
    p.ppath(
      _wob([3, 24.6, 10, 23.6, 17, 24.4, 24, 23.4, 30, 24.2], 8, .8),
      p.c('leadL'),
      lo: 1,
      hi: 3,
    );
    // the spilt-ink blot
    final blot = union([
      ellipse(15.5, 27.4, 6.6, 3.0),
      ellipse(11.0, 27.8, 3.4, 2.2),
      ellipse(20.5, 26.6, 3.6, 2.4),
      ellipse(16, 29.2, 4.4, 1.8),
      capsule(12.5, 28.5, 12.0, 31.6, .6),
      capsule(18.5, 29, 18.8, 31.2, .5),
    ]);
    p.paint(
      blot,
      p.dome(
        15.5,
        27.4,
        8,
        4,
        [p.c('blotS'), p.c('blot')],
        lx: .3,
        ly: .4,
        hard: !p.hi,
      ),
    );
    // shine
    p.fill(ellipse(13, 26.4, p.by(1.3, 1.5), .5), p.c('blotL'));
    // splatter dots
    for (final (x, y, r) in [
      (5.0, 28.2, .8),
      (26.0, 28.6, .9),
      (28.8, 26.0, .6),
      (23.8, 30.4, .6),
      (7.4, 30.6, .5),
      (3.2, 25.6, .5),
    ]) {
      p.fill(ellipse(x, y, r, r), p.c('blot'));
    }
    p.cell(1, 29, p.c('blot'));
    // little tilted "!" marks
    p.ppath([27, 2, 26.4, 6], p.c('lead'), lo: 1, hi: 3);
    p.fill(ellipse(26.2, 7.8, .6, .6), p.c('lead'));
    p.ppath([3, 3.4, 4.2, 6.6], p.c('lead'), lo: 1, hi: 3);
  },
);

// ------------------------------------------------------------ tiger Rawr

final _bitR = Bits.rows([
  '#####..',
  '##..##.',
  '##..##.',
  '#####..',
  '##.##..',
  '##..##.',
  '##..##.',
  '##...##',
  '#.....#',
]);
final _bita = Bits.rows(['.###.', '...##', '.####', '##.##', '##.##', '.####']);
final _bitw = Bits.rows([
  '##...##',
  '##...##',
  '##.#.##',
  '##.#.##',
  '.#####.',
  '..#.#..',
]);
final _bitr = Bits.rows(['#.##.', '##..#', '##...', '##...', '##...', '##...']);

final _tigerRawr = PrintDesign(
  id: 'tiger_rawr',
  title: 'Tiger with Rawr and lightning',
  catalog: 'print_tiger_rawr',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x15131A),
    Ink('orange', 0xF28A1E),
    Ink('orangeD', 0xB8540F),
    Ink('white', 0xF8F2E2),
    Ink('mouth', 0xB82A2A),
    Ink('tongue', 0xF0788C),
    Ink('yel', 0xFFD83A),
    Ink('bone', 0xE8DEC2),
  ],
  bestOn: const ['black', 'cream'],
  notes:
      'Fixed ink. The blackletter word is bone (a light ink) so it needs a '
      'dark garment; on cream swap bone for ink.',
  draw: (p) {
    final ink = p.c('ink');
    p.frame(0, 1.3, () {
      // lightning bolts behind the head (left one points right, right one left)
      for (final sg in [1.0, -1.0]) {
        final x = sg > 0 ? 1.0 : 31.0;
        final bolt = poly([
          x,
          2,
          x + sg * 3.6,
          2,
          x + sg * 2.2,
          7,
          x + sg * 4.4,
          7,
          x + sg * 1.0,
          15,
          x + sg * 2.0,
          9,
          x,
          9,
        ]);
        p.fill(bolt, p.c('yel'));
        p.edge(bolt, ink, px: p.by(1, 2));
      }
      // ears
      for (final sg in [-1.0, 1.0]) {
        final e = ellipse(16 + sg * 8.6, 3.6, 3.2, 3.0);
        p.fill(e, p.c('orange'));
        p.fill(ellipse(16 + sg * 8.6, 3.9, 1.6, 1.5), ink);
        p.edge(e, ink, px: p.by(1, 2));
      }
      // head
      final head = ellipse(16, 10.4, 10.6, 8.6);
      p.paint(
        head,
        p.dome(
          16,
          10.4,
          11,
          9,
          [p.c('orangeD'), p.c('orange')],
          hard: !p.hi,
          bias: .25,
        ),
      );
      // white cheeks and muzzle
      p.fill(ellipse(8.2, 13, 3.6, 3.0), p.c('white'));
      p.fill(ellipse(23.8, 13, 3.6, 3.0), p.c('white'));
      p.edge(head, ink, px: p.by(1, 2));
      // stripes
      for (final (x0, y0, x1, y1, x2, y2) in [
        (16.0, 2.0, 14.6, 6.8, 17.4, 6.8),
        (11.4, 3.2, 10.6, 7.0, 13.4, 6.2),
        (20.6, 3.2, 21.4, 7.0, 18.6, 6.2),
        (6.0, 8.4, 9.4, 9.2, 6.6, 11.0),
        (26.0, 8.4, 22.6, 9.2, 25.4, 11.0),
      ]) {
        p.fill(poly([x0, y0, x1, y1, x2, y2]), ink);
      }
      // eyes: angry wedges with a yellow glint
      for (final sg in [-1.0, 1.0]) {
        final ex = 16 + sg * 5.0;
        p.fill(
          poly([
            ex - 2.4 * sg - 0,
            7.2,
            ex + 2.6 * sg,
            8.2,
            ex + 2.4 * sg,
            9.6,
            ex - 2.2 * sg,
            9.4,
          ]),
          ink,
        );
        p.fill(ellipse(ex, 8.8, p.by(.65, .8), p.by(.65, .8)), p.c('yel'));
      }
      // roaring mouth
      final mouth = ellipse(16, 15.4, 5.6, 4.2);
      p.fill(mouth, p.c('mouth'));
      p.fill(ellipse(16, 17.4, 3.2, 1.8), p.c('tongue'));
      p.fill(
        rectS(10.4, 11.6, 21.6, 13.2),
        p.c('orange'),
      ); // upper lip over mouth
      p.edge(mouth, ink, px: p.by(1, 2), emptyOnly: false);
      p.fill(poly([11.4, 13.0, 12.6, 16.0, 13.8, 13.0]), p.c('white'));
      p.fill(poly([18.2, 13.0, 19.4, 16.0, 20.6, 13.0]), p.c('white'));
      p.fill(poly([13, 18.4, 14, 16.8, 15, 18.4]), p.c('white'));
      p.fill(poly([17, 18.4, 18, 16.8, 19, 18.4]), p.c('white'));
      // nose
      final nose = poly([14.2, 11.0, 17.8, 11.0, 16, 13.0]);
      p.fill(nose, p.c('tongue'));
      p.edge(nose, ink, px: p.by(1, 2), emptyOnly: true);
      if (p.hi) {
        for (final sg in [-1.0, 1.0]) {
          for (var k = 0; k < 3; k++) {
            p.ppath(
              [16 + sg * 6.6, 12.6 + k * .8, 16 + sg * 10.4, 11.4 + k * 1.2],
              ink,
              hi: 2,
            );
          }
        }
      }
    });
    // blackletter RAWR
    // lowercase letters sit on the baseline: lift the short ones by padding
    final tall = _bitR,
        shortA = _padTop(_bita, 9),
        shortW = _padTop(_bitw, 9),
        shortR = _padTop(_bitr, 9);
    final w2 = Bits.join([tall, shortA, shortW, shortR], gap: 1);
    final wx = ((32 - w2.w) / 2).floorToDouble();
    final sh = p.bitsShape(w2, wx, 22.2);
    p.edge(sh, ink, px: p.by(1, 3));
    p.fill(sh, p.c('bone'));
    p.fill(inter(sh, (x, y) => y > 28.4), p.c('white'));
  },
);

Bits _padTop(Bits b, int h) {
  final r = [
    for (var i = 0; i < h - b.h; i++) '.' * b.w,
    for (var y = 0; y < b.h; y++)
      [for (var x = 0; x < b.w; x++) b.at(x, y) ? '#' : '.'].join(),
  ];
  return Bits.rows(r);
}

// ------------------------------------------------------------ etched sailboat

final _etchedSailboat = PrintDesign(
  id: 'etched_sailboat',
  title: 'Etched sailboat on swells',
  catalog: 'print_etched_sailboat',
  width: 32,
  height: 32,
  inks: const [Ink('ink', 0x232B48), Ink('inkL', 0x7A84A8)],
  bestOn: const ['cream', 'white'],
  notes:
      'Two inks only (navy + a lighter slate for the far hatching), both '
      'fixed. One-colour screen print: on cream it looks engraved. Not for '
      'dark cloth.',
  draw: (p) {
    final ink = p.c('ink'), light = p.c('inkL');
    final disc = ellipse(16, 16, 15.2, 15.2);
    // sky: faint hatching high up
    p.hatch(
      inter(disc, (x, y) => y < 14),
      (x, y) => .22 * (1 - y / 14) + (y < 6 ? .1 : 0),
      light,
      period: p.by(2.0, 1.0),
      angle: -35,
    );
    // sea: curved swell lines, dense at the bottom
    final sea = inter(disc, (x, y) => y > 18.5 + m.sin(x * .55) * 1.1);
    p.hatch(
      sea,
      (x, y) => (.3 + (y - 18) / 14 * .55),
      ink,
      period: p.by(2.0, 1.0),
      angle: 8,
    );
    // hull
    final hull = poly([6, 19.0, 26.6, 19.0, 23.6, 23.2, 9.8, 23.2]);
    p.fill(hull, p.c('inkL'));
    p.hatch(
      hull,
      (x, y) => .55 + (y - 19) / 6,
      ink,
      period: p.by(2.0, 1.0),
      angle: -50,
    );
    p.pline(6, 19, 26.6, 19, ink, lo: 1, hi: 3);
    p.pline(6, 19, 9.8, 23.2, ink, lo: 1, hi: 3);
    p.pline(26.6, 19, 23.6, 23.2, ink, lo: 1, hi: 3);
    p.pline(9.8, 23.2, 23.6, 23.2, ink, lo: 1, hi: 3);
    // mast and sails
    p.pline(15.4, 3.4, 15.4, 19, ink, lo: 1, hi: 3);
    final main = poly([16.4, 4.4, 24.8, 17.6, 16.4, 17.6]);
    final jib = poly([14.4, 6.6, 14.4, 17.6, 7.2, 17.6]);
    p.hatch(
      main,
      (x, y) => .12 + (x - 16.4) / 9 * .55,
      ink,
      period: p.by(2.0, 1.0),
      angle: 90,
    );
    p.hatch(
      jib,
      (x, y) => .55 - (x - 7.2) / 8 * .45,
      ink,
      period: p.by(2.0, 1.0),
      angle: 90,
    );
    for (final s in [main, jib]) {
      p.edge(s, ink, px: p.by(1, 2), outside: false);
    }
    // flag
    p.fill(poly([15.4, 2.4, 19.4, 3.4, 15.4, 4.6]), ink);
    // birds
    p.ppath([6, 6, 7.4, 4.8, 8.8, 6], ink);
    p.ppath([21, 8.6, 22, 7.8, 23, 8.6], ink);
    // frame ring
    p.edge(disc, ink, px: p.by(1, 3), outside: false);
    if (p.hi) {
      p.edge(ellipse(16, 16, 13.8, 13.8), ink, px: 1, outside: false);
      // rigging and water glints
      p.ppath([15.4, 4, 25.2, 17.8], ink, hi: 1);
      p.ppath([15.4, 4, 6.8, 17.8], ink, hi: 1);
      for (final (x, y) in [(10.0, 27.0), (21.0, 26.0), (14.0, 29.4)]) {
        p.ppath([x, y, x + 2.4, y], p.c('inkL'), hi: 2);
      }
    }
  },
);
