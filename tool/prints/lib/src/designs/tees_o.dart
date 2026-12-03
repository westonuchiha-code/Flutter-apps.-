/// Punk and DIY tees, part 2: a screaming skeleton punk in one halftone
/// ink, a worn red star under a band's name, a spray-stencil butterfly
/// and a hand-painted firecracker.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesO = <PrintDesign>[_skeletonPunk, _redStar, _butterfly, _firecracker];

// ------------------------------------------------------------ skeleton punk

final _skeletonPunk = PrintDesign(
  id: 'skeleton_punk_burst',
  title: 'Screaming skeleton punk (one halftone ink)',
  catalog: 'print_punk_diy',
  width: 32,
  height: 32,
  inks: const [Ink('ink', 0xF4F2EA, 'contrast')],
  bestOn: const ['black', 'white'],
  notes:
      'One ink, like a photocopied gig poster: a skeleton in profile, '
      'jaw dropped in a scream, a fan of liberty spikes standing off its '
      'skull, the collar of a studded jacket under it, on a ragged block '
      'of halftone dots with a few solid stars in its corner. Pale on '
      'dark cloth, dark on pale. Our own punk.',
  draw: (p) {
    final c = p.c('ink');
    // The block of dots behind, torn at its edges, thinner to the right.
    final block = inter(
      rectS(1, 2.5, 31, 31),
      (x, y) =>
          hash((x * 1.3).floor(), (y * 1.3).floor(), 7) > .12 ||
          (x > 3 && x < 29 && y > 4.5 && y < 29.5),
    );
    p.halftone(block, (x, y) => .42 - x * .008, c, pitch: p.by(2.0, 1.5));
    for (final (x, y, r) in [
      (4.6, 6.2, 1.9),
      (9.6, 4.8, 1.3),
      (4.4, 12.0, 1.2),
    ]) {
      p.erase(ellipse(x, y, r + .9, r + .9));
      p.fill(star(x, y, r, r * .45), c);
    }
    // Liberty spikes: a fan standing off the top and back of the skull.
    const cx = 16.0, cy = 14.0;
    for (var i = 0; i < 9; i++) {
      final a = (-222 + i * 20.0) * m.pi / 180;
      final len = 9.6 + (i.isEven ? 1.6 : 0);
      final bx = cx + m.cos(a) * 4.2, by = cy + m.sin(a) * 4.2;
      final nx = -m.sin(a) * 1.3, ny = m.cos(a) * 1.3;
      final spike = poly([
        bx + nx,
        by + ny,
        cx + m.cos(a) * (4.2 + len),
        cy + m.sin(a) * (4.2 + len),
        bx - nx,
        by - ny,
      ]);
      p.erase(
        strokePath([
          bx,
          by,
          cx + m.cos(a) * (4 + len),
          cy + m.sin(a) * (4 + len),
        ], 1.5),
      );
      p.fill(spike, c);
    }
    // The skull in profile, facing right; the jaw hanging open.
    final skull = union([
      ellipse(cx, cy, 5.4, 5),
      poly([17, 12.6, 23.4, 13.6, 23.2, 17.2, 16, 18.4]),
    ]);
    final jaw = poly([15.4, 19.8, 22.4, 21.6, 21.8, 23.8, 14.6, 22.6]);
    p.erase(
      union([
        ellipse(cx, cy, 6.3, 5.9),
        poly([16, 11.6, 24.6, 12.8, 24.4, 24.8, 13.4, 23.8]),
      ]),
    );
    p.fill(skull, c);
    p.fill(jaw, c);
    p.erase(ellipse(19, 13.4, 1.6, 1.8));
    p.erase(poly([22.2, 14.4, 23.4, 15.8, 22, 15.8]));
    for (var x = 18.0; x < 23; x += p.by(2.0, 1.3)) {
      p.erase(rectS(x, 16.8, x + p.by(1.0, .35), 18.6));
      p.erase(rectS(x - .4, 20.4, x - .4 + p.by(1.0, .35), 21.8));
    }
    if (p.hi) p.erase(strokePath([12.6, 10.6, 14, 12.6, 13.4, 14.4], .2));
    // The neck's bones, the jacket's collar and its studs.
    for (var i = 0; i < 3; i++) {
      p.erase(
        rectS(11.6 - i * .5, 19.6 + i * 1.9, 15.6 - i * .5, 21.6 + i * 1.9),
      );
      p.fill(
        rectS(12.2 - i * .5, 19.9 + i * 1.9, 15 - i * .5, 21.1 + i * 1.9),
        c,
      );
    }
    final jacket = poly([1, 31, 3.4, 26.4, 11.6, 24.6, 19.6, 26.4, 25, 31]);
    p.erase(poly([0, 31, 2.6, 25.4, 11.6, 23.4, 20.4, 25.4, 26.4, 31]));
    p.fill(jacket, c);
    p.erase(poly([10.2, 25.4, 13.4, 25.6, 12.4, 31, 11, 31]));
    for (final (x, y) in [
      (5.0, 28.4),
      (7.6, 27.2),
      (16.4, 27.2),
      (19.6, 28.6),
      (17.6, 29.8),
    ]) {
      p.erase(ellipse(x, y, p.by(.6, .55), p.by(.6, .55)));
    }
  },
);

// ------------------------------------------------------------ red star

final _redStar = PrintDesign(
  id: 'red_star_dents',
  title: 'THE DENTS (a worn red star)',
  catalog: 'print_punk_diy',
  width: 32,
  height: 32,
  inks: const [
    Ink('red', 0xD8322A),
    Ink('redD', 0x9A1C1C),
    Ink('word', 0xF4F0E4, 'contrast'),
  ],
  bestOn: const ['black', 'white'],
  notes:
      'A big five-point star in red, worn and cracked as if it had been '
      'through a hundred washes, and across it the name of a band that '
      'never was, THE DENTS, in rough brush capitals that lean and have '
      'flaked. Our own name and lettering.',
  draw: (p) {
    final s = star(16, 17, 14.5, 5.8);
    p.paint(s, (x, y) => y > 20 + (x - 16) * .3 ? p.c('redD') : p.c('red'));
    // Wear on the star: flakes gone, worn patches.
    final f = p.by(1.0, 2.2);
    p.erase((x, y) => hash((x * f).floor(), (y * f).floor(), 3) > .9);
    p.erase(
      (x, y) =>
          vnoise(x, y, .22, 5) > .72 &&
          hash((x * f).floor(), (y * f).floor(), 9) > .4,
    );
    // The name over it, each letter at its own height, flaking a little.
    final the = p.bitsShape(font3.text('THE'), 3, 7);
    p.fill(the, p.c('word'));
    var x = 1.5;
    for (final (i, ch) in 'DENTS'.split('').indexed) {
      final g = font5.glyph(ch);
      final y = 14.0 - (i.isOdd ? 1 : 0) - (i > 2 ? 1 : 0);
      p.fill(p.bitsShape(g, x, y, angle: i.isOdd ? -6 : 5), p.c('word'));
      x += g.w + 1;
    }
    if (p.hi) {
      p.erase((x, y) => hash((x * 2.2).floor(), (y * 2.2).floor(), 13) > .93);
    }
    if (p.hi) {
      p.erase(strokePath([4, 22, 9.6, 19.4, 13, 21.6, 19, 18.6], .22));
      p.erase(strokePath([14.6, 4, 16.6, 9, 15.4, 12.6], .22));
      p.erase(strokePath([20, 25.6, 23, 21.4, 27.6, 20.4], .22));
    }
  },
);

// ------------------------------------------------------------ butterfly

final _butterfly = PrintDesign(
  id: 'stencil_butterfly_halo',
  title: 'Spray-stencil butterfly in a pink halo',
  catalog: 'print_punk_diy',
  width: 32,
  height: 32,
  inks: const [Ink('pink', 0xFF4F9A), Ink('line', 0x17131C, 'contrast')],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Home-made: a butterfly cut from card was laid on the shirt and '
      'pink paint sprayed round it, so the butterfly is the bare cloth in '
      'a soft pink cloud, heaviest at its edge; then its wings were drawn '
      'in by hand in a dark line, long cells like flames, with curled '
      'feelers and a few flicked spots.',
  draw: (p) {
    final pink = p.c('pink'), line = p.c('line');
    // The wings' cells, as (angle, length, width) off the body.
    const cells = <(double, double, double)>[
      (-60, 11.6, 2.5),
      (-36, 13.2, 2.9),
      (-13, 10.4, 2.2),
      (36, 6.6, 2.1),
      (62, 5.4, 1.6),
    ];
    void wings(void Function(Shape cell) each) {
      for (final sx in [-1.0, 1.0]) {
        for (final (a, len, wid) in cells) {
          p.frame(
            16,
            15.4,
            angle: sx * a + (sx < 0 ? 180 : 0),
            () => each(ellipse(len / 2 + 1.4, 0, len / 2, wid)),
          );
        }
      }
    }

    // The spray: a cloud of fine dots, thick near the butterfly.
    p.halftone(
      ellipse(16, 15.6, 15.6, 14.6),
      (x, y) {
        final dx = (x - 16) / 15.6, dy = (y - 15.6) / 14.6;
        final r = m.sqrt(dx * dx + dy * dy);
        return (1.05 - r * 1.05) * (.75 + .5 * vnoise(x, y, .3, 2));
      },
      pink,
      pitch: p.by(1.5, .8),
    );
    // The card: bare cloth where it lay.
    wings((cell) => p.erase(cell));
    p.erase(ellipse(16, 15.6, 1.5, 4.6));
    // Drawn in by hand.
    wings((cell) => p.edge(cell, line, px: p.by(1, 2), outside: false));
    p.fill(ellipse(16, 15.6, .8, 3.8), line);
    for (final sx in [-1.0, 1.0]) {
      p.fill(
        strokePath([
          16 + sx * .5,
          12,
          16 + sx * 2.2,
          8.4,
          16 + sx * 4.4,
          7.4,
          16 + sx * 4.6,
          9,
        ], p.by(.45, .22)),
        line,
      );
    }
    for (final (x, y) in [
      (3.6, 24.6),
      (27.6, 26.0),
      (25.4, 3.6),
      (6.0, 4.6),
      (16.0, 28.6),
    ]) {
      p.fill(ellipse(x, y, p.by(.5, .4), p.by(.5, .4)), line);
    }
  },
);

// ------------------------------------------------------------ firecracker

final _firecracker = PrintDesign(
  id: 'firecracker_kaboom',
  title: 'Hand-painted firecracker (KABOOM in a doodled ring)',
  catalog: 'print_punk_diy',
  width: 32,
  height: 32,
  inks: const [
    Ink('red', 0xC8322E),
    Ink('redD', 0x8A1C22),
    Ink('redL', 0xE8605A),
    Ink('orange', 0xFF8A2A),
    Ink('yellow', 0xFFD83A),
    Ink('word', 0x1C1820, 'contrast'),
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Painted on by hand with a small brush: a fat red firecracker '
      'standing at a slant, streaky where the paint ran thin, its fuse '
      'curling up and spitting orange and yellow sparks; over it the word '
      'KABOOM in small type inside a loose ring drawn twice round in '
      'orange, like a doodle in a schoolbook. Our own word.',
  draw: (p) {
    final orange = p.c('orange'), word = p.c('word');
    // The ring, drawn round twice, not quite closed; the word in it.
    p.fill(
      diff(ring(15.4, 6.6, 14, 5.6, p.by(1.0, .45)), rectS(23, 9, 32, 14)),
      orange,
    );
    p.fill(
      diff(ring(16.2, 7, 13.2, 5, p.by(1.0, .4)), rectS(0, 0, 8, 5)),
      p.c('yellow'),
    );
    final t = font3.text('KABOOM');
    p.fill(p.bitsShape(t, (32 - t.w) / 2, 4.4), word);
    // The firecracker.
    p.frame(20.6, 23.6, angle: 14, () {
      final stick = rrect(-2.8, -7.4, 2.8, 7.4, .9);
      p.fill(stick, p.c('red'));
      p.fill(inter(stick, rectS(1, -8, 3, 8)), p.c('redD'));
      for (final (x, y0, y1) in [
        (-1.6, -5.6, 2.0),
        (-.2, -2.0, 6.0),
        (-2.0, 3.6, 6.4),
      ]) {
        p.fill(capsule(x, y0, x, y1, p.by(.45, .3)), p.c('redL'));
      }
      p.fill(inter(stick, rectS(-3, -7.4, 3, -6.2)), p.c('redD'));
    });
    // The fuse and its sparks.
    p.fill(
      strokePath([
        18.8,
        16.2,
        17.6,
        13.6,
        15.2,
        13.2,
        14,
        15,
        12,
        15.4,
      ], p.by(.5, .35)),
      word,
    );
    for (var i = 0; i < 8; i++) {
      final a = i * m.pi / 4 + .3;
      final r0 = 1.4, r1 = i.isEven ? 4.2 : 2.8;
      p.fill(
        capsule(
          11.4 + m.cos(a) * r0,
          15.6 + m.sin(a) * r0,
          11.4 + m.cos(a) * r1,
          15.6 + m.sin(a) * r1,
          p.by(.45, .28),
        ),
        i.isEven ? orange : p.c('yellow'),
      );
    }
    p.fill(ellipse(11.4, 15.6, 1.1, 1.1), p.c('yellow'));
  },
);
