/// More 90s tees: a cereal-club mascot, a cartoon city corner (back
/// print), a retro drink label and a one-ink collage. All our own: the
/// cereal, its mascot and the drink are invented.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesH = <PrintDesign>[_cereal, _cityCorner, _drinkLabel, _collage];

// ------------------------------------------------------------ BONKOS club

final _cereal = PrintDesign(
  id: 'cereal_club',
  title: 'BONKOS CLUB: our own cereal mascot',
  catalog: 'print_cereal_club',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1F1830),
    Ink('teal', 0x26B8B0),
    Ink('tealD', 0x14807E),
    Ink('tealL', 0x8AE6DC),
    Ink('white', 0xFFFDF4),
    Ink('pink', 0xF46A9A),
    Ink('yellow', 0xFFD23A),
    Ink('orange', 0xFF8A2A),
    Ink('red', 0xE2403A),
    Ink('violet', 0x8A4FD0),
    Ink('spoon', 0xC8CCD8),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'A kids\' cereal club tee for an invented cereal, BONKOS. The '
      'mascot is Bonko, a round teal beast with stubby horns, crossed '
      'eyes and a huge grin, a spoon in one paw; cereal rings in four '
      'colours fly round him. The name on a yellow banner, CLUB in a red '
      'burst.',
  draw: (p) {
    final ink = p.c('ink');
    // Cereal rings flying about.
    for (final (x, y, c) in [
      (3.4, 12.0, 'pink'),
      (28.6, 11.4, 'orange'),
      (4.6, 21.6, 'yellow'),
      (27.6, 20.2, 'violet'),
      (7.8, 16.6, 'orange'),
      (24.6, 15.6, 'pink'),
    ]) {
      p.fill(ring(x, y, 2, 2, p.by(1.0, .95)), p.c(c));
    }
    // Bonko: horns, a round body that is mostly head.
    p.fill(poly([9.4, 11.4, 9, 7.4, 12.4, 9.8]), p.c('white'));
    p.fill(poly([22.6, 11.4, 23, 7.4, 19.6, 9.8]), p.c('white'));
    final body = ellipse(16, 17.4, 8, 7.6);
    p.paint(
      body,
      p.dome(
        16,
        17.4,
        8.6,
        8.2,
        [p.c('tealD'), p.c('teal'), p.c('tealL')],
        hard: !p.hi,
        bias: .06,
      ),
    );
    // Crossed eyes.
    for (final sx in [-1.0, 1.0]) {
      p.fill(ellipse(16 + sx * 2.9, 14, 2.3, 2.5), p.c('white'));
      p.fill(ellipse(16 + sx * 2.1, 14.4, .95, 1.05), ink);
    }
    // The grin, teeth and tongue.
    final mouth = inter(ellipse(16, 18.2, 5.6, 4.6), rectS(0, 18.4, 32, 32));
    p.fill(mouth, ink);
    p.fill(inter(mouth, rectS(0, 18.4, 32, 19.6)), p.c('white'));
    p.fill(inter(mouth, ellipse(16.6, 22.6, 2.6, 1.8)), p.c('pink'));
    // A paw holding a spoon.
    p.fill(capsule(24.4, 22.6, 27.2, 14.6, .6), p.c('spoon'));
    p.fill(ellipse(27.6, 13.4, 1.6, 2), p.c('spoon'));
    p.fill(ellipse(24, 22.4, 1.9, 1.7), p.c('teal'));
    p.fill(ellipse(8, 22, 1.9, 1.7), p.c('teal'));
    // Feet.
    p.fill(ellipse(12.4, 25, 2.4, 1.3), p.c('tealD'));
    p.fill(ellipse(19.6, 25, 2.4, 1.3), p.c('tealD'));
    p.outlineAll(ink, px: p.by(1, 2));
    // The name on its banner, and the club's burst.
    final t = font4.text('BONKOS');
    final x = ((32 - t.w) / 2).floorToDouble();
    p.fill(rrect(x - 1.5, 0, x + t.w + 1.5, 8, 1.2), p.c('yellow'));
    p.fill(p.bitsShape(t, x, 0.5), p.c('red'));
    // (A flat burst: a round one stabs up through his face.)
    p.frame(
      16,
      28.8,
      sy: .27,
      () => p.fill(star(0, 0, 14.5, 10.5, n: 16), p.c('red')),
    );
    p.fill(rectS(7, 26.4, 25, 31), p.c('red'));
    final c = font3.text('CLUB');
    p.fill(
      p.bitsShape(c, ((32 - c.w) / 2).floorToDouble(), 26.6),
      p.c('white'),
    );
  },
);

// ------------------------------------------------------------ city corner

final _cityCorner = PrintDesign(
  id: 'city_corner_back',
  title: 'City corner (back print)',
  catalog: 'print_city_corner',
  kind: 'back',
  width: 40,
  height: 24,
  inks: const [
    Ink('ink', 0x1F1830),
    Ink('sky', 0x7CCBF0),
    Ink('sun', 0xFFD23A),
    Ink('brick', 0xD8553A),
    Ink('brickD', 0xA83A2C),
    Ink('wall', 0xF4C86A),
    Ink('wallD', 0xD09A3A),
    Ink('awning', 0x2FA35A),
    Ink('white', 0xFFFDF4),
    Ink('glass', 0x3A5BC8),
    Ink('road', 0x4A4A5E),
    Ink('pink', 0xF46A9A),
    Ink('violet', 0x8A4FD0),
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'A bright cartoon street corner for the back of a tee: a brick '
      'building and a yellow one meeting at a corner shop with a striped '
      'green awning, lit windows, a lamp post, a fire hydrant, a pink car '
      'at the kerb and a zebra crossing, under a big sun.',
  draw: (p) {
    final ink = p.c('ink');
    final sky = rrect(0, 0, 40, 24, 3.4);
    p.fill(sky, p.c('sky'));
    p.fill(inter(sky, ellipse(24.6, 5.4, 3.8, 3.8)), p.c('sun'));
    // The street.
    p.fill(inter(sky, rectS(0, 18.6, 40, 24)), p.c('road'));
    for (var x = 13.0; x < 28; x += 3) {
      p.fill(rectS(x, 20.4, x + 1.6, 23.4), p.c('white'));
    }
    p.fill(inter(sky, rectS(0, 17.6, 40, 18.8)), p.c('white'));
    // Two buildings meeting at the corner.
    p.fill(rectS(2, 3, 16, 18), p.c('brick'));
    p.fill(rectS(2, 3, 16, 4.4), p.c('brickD'));
    p.fill(rectS(16, 6, 30, 18), p.c('wall'));
    p.fill(rectS(16, 6, 30, 7.4), p.c('wallD'));
    p.fill(rectS(15.4, 3, 16.6, 18), p.c('brickD'));
    for (final (x, y, lit) in [
      (4.0, 6.0, true),
      (8.2, 6.0, false),
      (12.2, 6.0, true),
      (18.4, 9.0, false),
      (22.6, 9.0, true),
      (26.6, 9.0, false),
    ]) {
      p.fill(rectS(x, y, x + 2.6, y + 3.4), ink);
      p.fill(
        rectS(x + .5, y + .5, x + 2.1, y + 2.9),
        p.c(lit ? 'sun' : 'glass'),
      );
    }
    // The shop on the corner: a striped awning over a window and a door.
    p.fill(rectS(3.4, 13.4, 14.6, 18), p.c('glass'));
    p.fill(rectS(10.6, 13.4, 13.6, 18), p.c('violet'));
    for (var i = 0; i < 6; i++) {
      p.fill(
        rectS(2.6 + i * 2.2, 11.4, 4.8 + i * 2.2, 13.6),
        p.c(i.isEven ? 'awning' : 'white'),
      );
    }
    p.fill(rectS(18, 13, 28, 18), p.c('wallD'));
    p.fill(rectS(19, 14, 23, 17), p.c('glass'));
    // A lamp post, a hydrant, a car at the kerb.
    p.fill(rectS(32, 8, 33, 18), ink);
    p.fill(rectS(32, 8, 35, 9), ink);
    p.fill(rectS(34, 9, 36, 11), p.c('white'));
    p.fill(rrect(35.2, 15.2, 37.2, 18, .6), p.c('brick'));
    p.fill(rectS(34.6, 16, 37.8, 16.8), p.c('brick'));
    p.fill(rrect(20.6, 15.4, 30, 18.2, 1), p.c('pink'));
    p.fill(rrect(22.6, 13.6, 27.6, 15.8, .9), p.c('pink'));
    p.fill(rectS(23.4, 14.2, 26.8, 15.6), p.c('white'));
    p.fill(ellipse(22.8, 18.4, 1.3, 1.3), ink);
    p.fill(ellipse(27.8, 18.4, 1.3, 1.3), ink);
    if (p.hi) {
      // Brick courses and a cloud.
      for (var y = 5.2; y < 13; y += 1.6) {
        p.fill(rectS(2, y, 15.4, y + .25), p.c('brickD'));
      }
      p.fill(ellipse(33, 3.4, 3, 1.3), p.c('white'));
      p.fill(ellipse(35.4, 2.8, 2, 1.2), p.c('white'));
    }
  },
);

// ------------------------------------------------------------ drink label

final _drinkLabel = PrintDesign(
  id: 'drink_label',
  title: 'MOMO FIZZ: a retro drink label',
  catalog: 'print_drink_label',
  width: 32,
  height: 32,
  inks: const [
    Ink('red', 0xD8362E),
    Ink('cream', 0xF6EED8),
    Ink('ink', 0x2A2238),
    Ink('peach', 0xF6A27A),
    Ink('peachD', 0xD0704A),
    Ink('glass', 0xBFE6DC),
    Ink('glassD', 0x7CB8AE),
    Ink('leaf', 0x4FA35A),
  ],
  bestOn: const ['cream', 'white'],
  notes:
      'An old drink label for an invented peach soda: a red rising sun '
      'with rays on a cream panel in a red frame, a glass jar of the drink in front of '
      'it with a peach slice and a leaf, the name down both sides in '
      'stacked capitals (MOMO, FIZZ) printed on the cloth. For pastel cloth: '
      'sage, pink, slate.',
  draw: (p) {
    final red = p.c('red'), ink = p.c('ink');
    // (The name is printed straight on the cloth; the sun has the panel.)
    // The rising sun and its rays.
    final field = rectS(6, 0, 26, 32);
    p.fill(field, p.c('cream'));
    for (var i = 0; i < 12; i++) {
      final a0 = (i * 30 - 7) * m.pi / 180, a1 = (i * 30 + 7) * m.pi / 180;
      p.fill(
        inter(
          field,
          poly([
            16,
            14,
            16 + m.cos(a0) * 30,
            14 + m.sin(a0) * 30,
            16 + m.cos(a1) * 30,
            14 + m.sin(a1) * 30,
          ]),
        ),
        red,
      );
    }
    p.fill(ellipse(16, 14, 7.6, 7.6), p.c('cream'));
    p.fill(ellipse(16, 14, 6.6, 6.6), red);
    // The jar: a lid, glass, the drink, a slice of peach.
    final jar = rrect(11, 13, 21, 27.6, 2);
    p.fill(jar, p.c('glass'));
    p.fill(inter(jar, rectS(0, 16.4, 32, 32)), p.c('peach'));
    p.fill(inter(jar, rectS(18.4, 13, 32, 32)), p.c('glassD'));
    p.fill(inter(jar, rectS(18.4, 16.4, 32, 32)), p.c('peachD'));
    p.fill(rectS(12, 14, 13, 16), p.c('cream'));
    p.fill(rrect(10.4, 10.6, 21.6, 13.4, .8), ink);
    // (Half a peach: the flesh, the stone.)
    p.fill(ellipse(15.6, 21.4, 2.8, 2.8), p.c('cream'));
    p.fill(ellipse(15.6, 21.4, 1.2, 1.2), p.c('red'));
    p.fill(ellipse(18.2, 9.6, 2.2, 1), p.c('leaf'));
    p.edge(jar, ink, px: p.by(1, 2));
    // The name, down both sides.
    for (final (word, x) in [('MOMO', 1.0), ('FIZZ', 27.0)]) {
      var y = 0.0;
      for (final ch in word.split('')) {
        final g = font4.glyph(ch);
        p.fill(p.bitsShape(g, x + (4 - g.w) / 2, y), ink);
        y += 8;
      }
    }
    p.edge(field, red, px: p.by(1, 3), outside: false);
  },
);

// ------------------------------------------------------------ collage

final _collage = PrintDesign(
  id: 'collage_one_ink',
  title: 'One-ink collage',
  catalog: 'print_collage',
  width: 32,
  height: 32,
  inks: const [Ink('ink', 0xD9D5C8)],
  bestOn: const ['black'],
  notes:
      'A cut-and-paste collage in one pale ink for black cloth: torn '
      'rectangles at odd angles, each a scrap of a picture in halftone '
      'dots or engraving lines (an eye, a moon over rooftops, a hand, a '
      'bird, a tower), with a scatter of stars and tape marks.',
  draw: (p) {
    final c = p.c('ink');
    // A scrap: a tilted rectangle with a toned picture in it.
    void scrap(
      double cx,
      double cy,
      double w,
      double h,
      double tilt,
      void Function(Shape paper) picture,
    ) {
      p.frame(cx, cy, angle: tilt, () {
        final paper = rectS(-w / 2, -h / 2, w / 2, h / 2);
        picture(paper);
        p.edge(paper, c, px: p.by(1, 3), outside: false);
      });
    }

    // An eye, in dots.
    scrap(9, 8, 15, 11, -8, (paper) {
      if (p.hi) p.halftone(paper, (x, y) => .28, c, pitch: 1.6);
      final eye = inter(ellipse(0, -1.4, 5.4, 5), ellipse(0, 1.4, 5.4, 5));
      p.erase(eye);
      p.fill(ring(0, 0, 2.4, 2.4, p.by(1.0, .9)), c);
      p.fill(ellipse(0, 0, 1, 1), c);
      p.edge(eye, c, px: 1, outside: false);
    });
    // A moon over rooftops, in lines.
    scrap(23.4, 8.6, 13, 13, 7, (paper) {
      final moon = diff(
        ellipse(2, -2.4, 3.2, 3.2),
        ellipse(3.4, -3.2, 2.8, 2.8),
      );
      if (p.hi) {
        p.hatch(paper, (x, y) => .7, c, period: 1.5, angle: 0);
        p.erase(ellipse(2, -2.4, 3.4, 3.4));
        p.fill(moon, c);
      } else {
        // (PS1 size: a solid scrap with the moon cut out of it.)
        p.fill(paper, c);
        p.erase(moon);
      }
      (p.hi ? (Shape s) => p.fill(s, c) : p.erase)(
        inter(
          paper,
          poly([
            -6.5,
            6.5,
            -6.5,
            2,
            -3.5,
            -.4,
            -1,
            2,
            1,
            .6,
            3.6,
            3,
            6.5,
            1.4,
            6.5,
            6.5,
          ]),
        ),
      );
    });
    // A hand, solid on a clear scrap.
    scrap(8.6, 22.6, 13, 13, 5, (paper) {
      p.fill(rrect(-3, -1, 3, 5.4, 1.4), c);
      for (final (x, top) in [
        (-2.4, -5.0),
        (-.8, -6.0),
        (.8, -5.6),
        (2.4, -4.4),
      ]) {
        p.fill(capsule(x, 0, x, top, .7), c);
      }
      p.fill(capsule(-3, 2, -5.2, -.4, .7), c);
    });
    // A bird on a wire and a tower, in dots.
    scrap(23.6, 23.4, 14, 12, -6, (paper) {
      if (p.hi) {
        p.halftone(paper, (x, y) => .16 + (y + 6) / 40, c, pitch: 1.5);
      }
      p.fill(rectS(-7, 1.4, 7, 1.9), c);
      p.fill(ellipse(-2, -.2, 2.3, 1.6), c);
      p.fill(ellipse(-.2, -1.8, 1.1, 1.1), c);
      p.fill(poly([.6, -2, 2.2, -1.6, .7, -1.2]), c);
      p.fill(poly([3.4, 6, 4.4, -5, 5.4, 6]), c);
    });
    // Tape and stars.
    p.frame(16, 15.4, angle: 30, () => p.fill(rectS(-2.6, -.8, 2.6, .8), c));
    for (final (x, y) in [
      (16.0, 2.0),
      (1.6, 15.6),
      (30.4, 16.4),
      (16.4, 30.2),
    ]) {
      p.fill(star(x, y, 1.5, .6, n: 4), c);
    }
  },
);
