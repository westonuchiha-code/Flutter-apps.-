/// Merch hoodie prints, in the manner of anime and game merchandise but
/// with our own cast, words and monsters: a small chest mark, a framed
/// back panel of Juno over a collage of comic panels, a monster in a
/// burst, and a print for the sleeves (kind `sleeve`, 12 x 32).
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesP = <PrintDesign>[_junoMark, _junoPanel, _monsterBurst, _sleeveKana];

/// Katakana drawn here, six dots tall: ジュノ (JUNO) and ガオ (GAO, a
/// roar).
final _kana = <String, Bits>{
  'ji': Bits.rows(const [
    '#....#.#',
    '....#...',
    '#...#...',
    '...#....',
    '..#.....',
    '##......',
  ]),
  'yu': Bits.rows(const ['....', '....', '###.', '..#.', '..#.', '####']),
  'no': Bits.rows(const ['....#', '....#', '...#.', '...#.', '..#..', '##...']),
  'ga': Bits.rows(const [
    '..#..#.#',
    '#####...',
    '..#.#...',
    '.#..#...',
    '.#..#...',
    '#..#....',
  ]),
  'o': Bits.rows(const ['...#.', '#####', '...#.', '..##.', '.#.#.', '#..#.']),
};

/// The kana [names] in a row, as one picture.
Bits _row(List<String> names) =>
    Bits.join([for (final n in names) _kana[n]!], gap: 1);

/// [word] reading down the page (a quarter turn clockwise), its top
/// right corner at ([x] + its height, [y]).
Shape _turned(Pen p, Bits word, double x, double y) {
  final b = p.hi ? word.smooth(2) : word;
  final per = p.hi ? 4.0 : 1.0;
  return (wx, wy) {
    final lx = wy - y, ly = x + word.h - wx;
    if (lx < 0 || ly < 0 || lx >= word.w || ly >= word.h) return false;
    return b.at((lx * per).floor(), (ly * per).floor());
  };
}

const _ink = Ink('ink', 0x17131C);

// ------------------------------------------------------------ chest mark

final _junoMark = PrintDesign(
  id: 'juno_kana_mark',
  title: 'JUNO chest mark (a star and the name in katakana)',
  catalog: 'print_merch_hoodie',
  width: 32,
  height: 32,
  inks: const [Ink('mark', 0xF4F2EA, 'contrast'), Ink('star', 0xFFD83A)],
  bestOn: const ['black', 'white'],
  notes:
      'A small mark for the wearer\'s left chest, the rest of the chest '
      'left bare: a four-point star and the name JUNO in katakana, a fine '
      'rule under them. The front of the merch hoodie, whose picture is on '
      'the back.',
  draw: (p) {
    final c = p.c('mark');
    p.fill(star(8.6, 8, 3.2, 1.1, n: 4), p.c('star'));
    p.fill(p.bitsShape(_row(['ji', 'yu', 'no']), 12.6, 5), c);
    p.fill(rectS(5, 12.6, 31.6, 12.6 + p.by(1.0, .5)), c);
    final t = font3.text('JUNO');
    p.fill(p.bitsShape(t, 31 - t.w.toDouble(), 14.6), c);
  },
);

// ------------------------------------------------------------ Juno's panel

final _junoPanel = PrintDesign(
  id: 'juno_panel_back',
  title: 'Juno over a comic-panel collage (framed back panel)',
  catalog: 'print_merch_hoodie',
  kind: 'back',
  width: 40,
  height: 24,
  inks: const [
    _ink,
    Ink('hair', 0x2440D0),
    Ink('hairL', 0x5A86F4),
    Ink('skin', 0xF6C8A0),
    Ink('eye', 0xF2A01E),
    Ink('teal', 0x1FB0A8),
    Ink('yellow', 0xFFD83A),
    Ink('pink', 0xFF4F9A),
    Ink('white', 0xFFFDF4),
  ],
  bestOn: const ['black', 'white'],
  notes:
      'Back panel: a black frame holding three comic panels (speed lines '
      'on teal, dots on yellow, a burst on pink) with Juno, blue spiked '
      'hair and amber eyes, drawn big across them; under them a white '
      'title bar with JUNO in capitals and in katakana. Our own cast '
      'member, as merch.',
  draw: (p) {
    final ink = p.c('ink'), white = p.c('white'), pink = p.c('pink');
    // (The frame's corners are cut off.)
    p.fill(poly([3, 0, 37, 0, 40, 3, 40, 21, 37, 24, 3, 24, 0, 21, 0, 3]), ink);
    // Three panels.
    final a = rectS(1, 1, 13, 17), b = rectS(13.6, 1, 26.4, 17);
    final c = rectS(27, 1, 39, 17);
    p.fill(a, p.c('teal'));
    for (var i = 0; i < 7; i++) {
      p.fill(
        inter(a, capsule(1, 3 + i * 2.6, 13, i * 2.6 - 1, p.by(.4, .22))),
        white,
      );
    }
    p.fill(b, p.c('yellow'));
    p.halftone(b, (x, y) => .2 + (17 - y) * .03, pink, pitch: p.by(2.0, 1.4));
    p.fill(c, pink);
    for (var i = 0; i < 10; i++) {
      final t = i * m.pi / 5;
      p.fill(
        inter(
          c,
          poly([
            33,
            9,
            33 + m.cos(t) * 12,
            9 + m.sin(t) * 12,
            33 + m.cos(t + .26) * 12,
            9 + m.sin(t + .26) * 12,
          ]),
        ),
        p.c('yellow'),
      );
    }
    p.fill(inter(c, star(33, 9, 4.4, 2)), white);
    // The title bar.
    p.fill(rectS(1, 17.6, 39, 23.2), white);
    p.fill(p.bitsShape(font3.text('JUNO'), 2.6, 18), ink);
    p.fill(
      p.bitsShape(_row(['ji', 'yu', 'no']), 20.4, 17.6 + p.by(0.0, .2)),
      pink,
    );
    // Juno: hair behind, shoulders, neck, face, fringe, eyes.
    final hair = p.c('hair');
    final mass = union([
      ellipse(20, 8.4, 5.9, 5.6),
      capsule(14.8, 8.4, 14.2, 15.4, 1.1),
      capsule(25.2, 8.4, 25.8, 15.4, 1.1),
      poly([15.6, 5, 16.4, 0.6, 18.4, 3.6]),
      poly([18.6, 3.6, 20.4, 0, 21.6, 3.4]),
      poly([21.8, 3.6, 24, 0.8, 24.4, 5.2]),
    ]);
    final shoulders = poly([12.6, 17.6, 15, 14.4, 25, 14.4, 27.4, 17.6]);
    final face = ellipse(20, 9.4, 4.2, 4.6);
    p.edge(
      union([mass, shoulders, face]),
      ink,
      px: p.by(1, 2),
      emptyOnly: false,
    );
    p.fill(mass, hair);
    p.fill(shoulders, white);
    p.fill(inter(shoulders, rectS(18, 14, 22, 18)), p.c('teal'));
    p.fill(rectS(18.6, 12.6, 21.4, 15.2), p.c('skin'));
    p.fill(face, p.c('skin'));
    p.fill(
      poly([
        15.6,
        9.4,
        16,
        5,
        20,
        3.6,
        24,
        5,
        24.4,
        9.4,
        23,
        6.2,
        21.6,
        8.6,
        20.2,
        6,
        18.6,
        8.6,
        17.2,
        6.2,
      ]),
      hair,
    );
    p.fill(capsule(17, 4.6, 19, 3.8, p.by(.5, .3)), p.c('hairL'));
    for (final x in [17.2, 21.2]) {
      p.fill(rectS(x, 9.4, x + 1.6, 11.4), p.c('eye'));
      p.fill(rectS(x, 9.2, x + 1.6, 9.2 + p.by(1.0, .5)), ink);
      if (p.hi) p.fill(rectS(x + .5, 9.9, x + 1.1, 10.9), ink);
    }
    if (p.hi) p.fill(capsule(19.4, 12.6, 20.6, 12.6, .2), ink);
  },
);

// ------------------------------------------------------------ monster burst

final _monsterBurst = PrintDesign(
  id: 'monster_burst_back',
  title: 'GAO (a monster in a burst, framed back panel)',
  catalog: 'print_merch_hoodie',
  kind: 'back',
  width: 40,
  height: 24,
  inks: const [
    _ink,
    Ink('cream', 0xFFF2D0),
    Ink('orange', 0xFF8A2A),
    Ink('yellow', 0xFFD83A),
    Ink('violet', 0x8A4FE8),
    Ink('violetD', 0x5A2AB0),
    Ink('red', 0xE2362E),
    Ink('white', 0xFFFDF4),
  ],
  bestOn: const ['green', 'black'],
  notes:
      'Back panel: a framed box with a round burst of orange and yellow '
      'rays in it and our own monster in the middle of the burst, a round '
      'violet thing with two horns, one big eye, a wide fanged grin and '
      'its claws up. Its name GAO stands down the left of the box in '
      'katakana; ROAR runs down the right, on its side.',
  draw: (p) {
    final ink = p.c('ink'), cream = p.c('cream');
    final box = rectS(9, .5, 31, 23.5);
    p.fill(box, p.c('orange'));
    for (var i = 0; i < 12; i++) {
      final t = i * m.pi / 6 + .1;
      p.fill(
        inter(
          box,
          poly([
            20,
            12,
            20 + m.cos(t) * 20,
            12 + m.sin(t) * 20,
            20 + m.cos(t + .27) * 20,
            12 + m.sin(t + .27) * 20,
          ]),
        ),
        p.c('yellow'),
      );
    }
    p.fill(ring(20, 12, 10.4, 10.4, p.by(1.0, .8)), p.c('red'));
    p.edge(box, cream, px: p.by(1, 2), outside: false);
    // The monster.
    final body = ellipse(20, 13.4, 5.8, 5.4);
    final parts = union([
      body,
      poly([15.6, 10.4, 14.2, 5.4, 18, 8.6]),
      poly([24.4, 10.4, 25.8, 5.4, 22, 8.6]),
      capsule(14.8, 14, 12.4, 10.6, 1.1),
      capsule(25.2, 14, 27.6, 10.6, 1.1),
    ]);
    p.edge(parts, ink, px: p.by(1, 2), emptyOnly: false);
    p.fill(parts, p.c('violet'));
    p.fill(inter(body, rectS(22.4, 0, 40, 24)), p.c('violetD'));
    p.fill(poly([15.6, 10.4, 14.2, 5.4, 18, 8.6]), cream);
    p.fill(poly([24.4, 10.4, 25.8, 5.4, 22, 8.6]), cream);
    for (final sx in [-1.0, 1.0]) {
      for (final d in [-1.0, 0.0, 1.0]) {
        p.fill(
          capsule(
            20 + sx * 7.5,
            10.4,
            20 + sx * 7.5 + d * .9,
            8.8,
            p.by(.45, .3),
          ),
          cream,
        );
      }
    }
    p.fill(ellipse(20, 11.6, 2.4, 2.2), p.c('white'));
    p.fill(ellipse(20.3, 11.8, 1, 1.1), ink);
    final mouth = inter(body, rrect(16.4, 14.6, 23.6, 17.6, 1));
    p.fill(mouth, ink);
    for (final x in [17.0, 19.4, 21.8]) {
      p.fill(
        inter(mouth, poly([x, 14.6, x + 1.4, 14.6, x + .7, 16.4])),
        p.c('white'),
      );
    }
    // Its name down the left, ROAR down the right.
    p.fill(p.bitsShape(_kana['ga']!, .4, 4.4), cream);
    p.fill(p.bitsShape(_kana['o']!, 2, 12.4), cream);
    p.fill(_turned(p, font3.text('ROAR'), 33.4, 4), cream);
    p.fill(star(35.8, 20.6, 1.9, .7, n: 4), p.c('yellow'));
  },
);

// ------------------------------------------------------------ sleeve print

final _sleeveKana = PrintDesign(
  id: 'sleeve_juno_kana',
  title: 'Sleeve print: a mascot, JUNO down the arm in katakana, a barcode',
  catalog: 'print_merch_hoodie',
  kind: 'sleeve',
  width: 12,
  height: 32,
  inks: const [Ink('mark', 0xF4F2EA, 'contrast'), Ink('star', 0xFFD83A), _ink],
  bestOn: const ['black', 'white'],
  notes:
      'For the outside of a long sleeve: at the shoulder a little star '
      'mascot with a face, under it the name JUNO in big katakana one '
      'letter above the next, and at the cuff a strip of barcode. The two '
      'sleeves share a picture, so it is backwards on one arm.',
  draw: (p) {
    final c = p.c('mark');
    final face = star(6, 4.4, 4.2, 2.4, n: 5);
    p.fill(face, p.c('star'));
    p.edge(face, p.c('ink'), px: p.by(1, 1));
    p.fill(ellipse(4.9, 4.4, .55, .7), p.c('ink'));
    p.fill(ellipse(7.1, 4.4, .55, .7), p.c('ink'));
    p.fill(p.bitsShape(_kana['ji']!, 2, 10), c);
    p.fill(p.bitsShape(_kana['yu']!, 4, 16.6), c);
    p.fill(p.bitsShape(_kana['no']!, 3.6, 23.6), c);
    var x = 1.0;
    for (final wdt in [1.0, .5, .5, 1.0, .5, 1.5, .5, .5, 1.0]) {
      p.fill(
        rectS(x, 30, x + p.by(wdt.ceilToDouble() * .5 + .5, wdt * .5), 32),
        c,
      );
      x += wdt + .5;
    }
  },
);
