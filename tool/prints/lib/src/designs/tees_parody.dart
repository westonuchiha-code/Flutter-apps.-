/// The Parody Pack: joke tees in the manner of the 70s gross-out parody
/// product stickers (the owner's decision: see "Parody Pack exception" in
/// CLAUDE.md). Each takes a well-known brand's colours and lettering
/// STYLE, is redrawn here from nothing (never traced), has a changed name
/// and a gag you can see at 32 pixels.
///
/// They are a group of their own (ids `parody_*`, catalogue
/// `parody_pack`): to take them out, delete this file and its line in
/// `prints.dart`, run `make_print_data.dart`, and delete
/// `wardrobe/parody_pack.dart` from character_kit.
library;

import 'dart:math' as m;
import 'dart:typed_data';

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesParody = <PrintDesign>[
  _starbugs,
  _spotifly,
  _appleWorm,
  _amazoff,
  _cringles,
  _nope,
  _roastBird,
  _roosterBraces,
];

const _black = Ink('black', 0x141418);

/// The die-cut sticker edge: black all round the picture.
void _dieCut(Pen p) => p.outlineAll(p.c('black'), px: p.by(1, 3), eight: true);

/// Letters of [text] (3x5) round a circle about ([cx], [cy]): over the
/// top, or ([top] false) along the bottom.
void _arch(
  Pen p,
  String text,
  double cx,
  double cy,
  double r,
  int colour, {
  bool top = true,
  double gap = 1.2,
}) {
  final gl = [for (final ch in text.split('')) font3.glyph(ch)];
  final total = gl.fold<double>(0, (a, g) => a + g.w) + gap * (gl.length - 1);
  var pos = -total / 2;
  for (final g in gl) {
    final a = (pos + g.w / 2) / r;
    pos += g.w + gap;
    final x = cx + m.sin(a) * r,
        y = top ? cy - m.cos(a) * r : cy + m.cos(a) * r;
    p.fill(
      p.bitsShape(
        g,
        x - g.w / 2,
        y - g.h / 2,
        angle: (top ? a : -a) * 180 / m.pi,
      ),
      colour,
    );
  }
}

// ------------------------------------------------------------- STARBUGS

final _starbugs = PrintDesign(
  id: 'parody_starbugs',
  title: 'STARBUGS (a bug in the coffee badge)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('green', 0x0A6B43),
    Ink('greenD', 0x064A30),
    Ink('white', 0xF7F5EC),
    Ink('grey', 0xC4D2C8),
    _black,
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Parody Pack. A green and white round coffee badge with a grinning '
      'beetle in the middle where a mermaid would be, a star over its '
      'head. The name STARBUGS COFFEE runs round the ring on the clean '
      'version only (too small for 32 pixels: the bug is the joke).',
  draw: (p) {
    final green = p.c('green'), white = p.c('white'), dark = p.c('greenD');
    p.fill(ellipse(16, 16, 14.6, 14.6), green);
    p.fill(ring(16, 16, 10.4, 10.4, p.by(1.0, .7)), white);
    p.fill(ellipse(16, 16, 9.4, 9.4), dark);
    if (p.hi) {
      _arch(p, 'STARBUGS', 16, 16, 12.3, white);
      _arch(p, 'COFFEE', 16, 16, 12.5, white, top: false);
    }
    for (final x in [3.4, 28.6]) {
      p.fill(star(x, 16, 1.5, .65), white);
    }
    // The bug: six legs, feelers, a round shell split down the middle.
    for (final (x0, y0, x1, y1) in [
      (12.0, 14.0, 8.6, 12.0),
      (11.4, 17.0, 7.8, 17.4),
      (12.0, 20.0, 8.8, 22.4),
    ]) {
      p.fill(capsule(x0, y0, x1, y1, .55), white);
      p.fill(capsule(32 - x0, y0, 32 - x1, y1, .55), white);
    }
    p.fill(capsule(14.6, 10.6, 12.6, 7.8, .5), white);
    p.fill(capsule(17.4, 10.6, 19.4, 7.8, .5), white);
    final shell = ellipse(16, 17.6, 4.9, 5.6);
    p.paint(
      shell,
      p.dome(16, 17.6, 5.2, 6, [p.c('grey'), white], hard: !p.hi, bias: .12),
    );
    p.fill(rectS(15.6, 13, 16.4, 23.4), dark);
    for (final (x, y) in [
      (13.6, 16.4),
      (18.4, 16.4),
      (13.8, 20.2),
      (18.2, 20.2),
    ]) {
      p.fill(ellipse(x, y, .9, .9), green);
    }
    p.fill(ellipse(16, 12.2, 3.5, 2.6), white);
    p.fill(ellipse(14.6, 12, .8, .9), dark);
    p.fill(ellipse(17.4, 12, .8, .9), dark);
    if (p.hi) p.fill(rectS(14.9, 13.3, 17.1, 13.7), dark);
    p.fill(star(16, 7.9, 1.5, .65), white);
    _dieCut(p);
  },
);

// ------------------------------------------------------------- SPOTIFLY

final _spotifly = PrintDesign(
  id: 'parody_spotifly',
  title: 'SPOTIFLY (a fly buzzing in the green circle)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('green', 0x1ED35E),
    Ink('greenD', 0x13A046),
    Ink('wing', 0xE9F7EE),
    Ink('eye', 0xE0362C),
    _black,
  ],
  bestOn: const ['black', 'white'],
  notes:
      'Parody Pack. A bright green app circle; where three sound arcs '
      'would be, a fat fly with three curved buzz lines behind it. The '
      'name under it in the same green.',
  draw: (p) {
    final black = p.c('black');
    final disc = ellipse(16, 13, 12.6, 12.6);
    p.paint(
      disc,
      p.dome(
        16,
        13,
        14,
        14,
        [p.c('greenD'), p.c('green')],
        hard: !p.hi,
        bias: .22,
      ),
    );
    // Three buzz lines, each shorter, curving the way the arcs would.
    for (final (y, half, r) in [
      (7.4, 7.6, .95),
      (11.6, 6.2, .8),
      (15.4, 4.8, .7),
    ]) {
      final pts = <double>[];
      for (var i = 0; i <= 8; i++) {
        final t = i / 8 * 2 - 1;
        pts
          ..add(12.2 + t * half)
          ..add(y - (1 - t * t) * 2.2);
      }
      p.fill(strokePath(pts, r), black);
    }
    // The fly, bottom right: wings, body, red eyes.
    p.fill(ellipse(16.6, 15.4, 3.6, 2.1), p.c('wing'));
    p.fill(ellipse(23.2, 13.8, 2.1, 3.5), p.c('wing'));
    p.fill(ellipse(19.6, 19, 4.3, 3.2), black);
    p.fill(ellipse(23.8, 21.4, 2.6, 2.3), black);
    p.fill(ellipse(25.1, 20.5, 1.05, 1.05), p.c('eye'));
    p.fill(ellipse(23.4, 22.7, 1.0, 1.0), p.c('eye'));
    for (final (x0, x1) in [(17.0, 15.4), (19.4, 18.6), (21.6, 21.6)]) {
      p.fill(capsule(x0, 21.4, x1, 24, .5), black);
    }
    _dieCut(p);
    final t = font3.text('SPOTIFLY');
    p.fill(p.bitsShape(t, ((32 - t.w) / 2).floorToDouble(), 27), p.c('green'));
  },
);

// ------------------------------------------------------------- apple worm

final _appleWorm = PrintDesign(
  id: 'parody_apple_worm',
  title: 'Apple worm (a worm in the bitten apple)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('silver', 0xE6E7EC),
    Ink('silverD', 0xA7AAB6),
    Ink('worm', 0x93CC3C),
    Ink('wormD', 0x5C8E22),
    Ink('white', 0xFFFFFF),
    _black,
  ],
  bestOn: const ['black', 'white', 'cream'],
  notes:
      'Parody Pack. A plain silver apple with a bite out of its side and '
      'a leaf, and a cheerful green worm coming out of the bite. No name: '
      'the worm is the joke.',
  draw: (p) {
    final black = p.c('black');
    // The apple: two lobes, a dip at the top, a bite on the right.
    final apple = diff(
      union([
        ellipse(11.4, 19, 7.6, 9),
        ellipse(18.6, 19, 7.6, 9),
        ellipse(15, 21, 8, 8.6),
      ]),
      union([ellipse(15, 9.4, 2.6, 1.9), ellipse(27.2, 16.6, 5.2, 5)]),
    );
    p.paint(
      apple,
      p.dome(
        14,
        19,
        12,
        11,
        [p.c('silverD'), p.c('silver')],
        hard: !p.hi,
        bias: .16,
      ),
    );
    // The leaf.
    p.fill(
      inter(ellipse(18.8, 6.6, 3.6, 3.6), ellipse(15.6, 3.6, 3.8, 3.8)),
      p.c('silver'),
    );
    // The worm, out of the bite: three fat segments and a head.
    final worm = p.c('worm'), wormD = p.c('wormD');
    for (final (x, y, r) in [
      (22.6, 17.6, 2.3),
      (25.2, 15.4, 2.2),
      (27.2, 12.6, 2.1),
    ]) {
      p.fill(ellipse(x, y, r, r), wormD);
      p.fill(ellipse(x - .3, y - .4, r - .6, r - .6), worm);
    }
    p.fill(ellipse(28, 9.2, 2.9, 2.8), wormD);
    p.fill(ellipse(27.7, 8.8, 2.3, 2.2), worm);
    p.fill(ellipse(27, 8.4, .95, 1.05), p.c('white'));
    p.fill(ellipse(29.2, 8.4, .95, 1.05), p.c('white'));
    p.fill(ellipse(27.2, 8.6, .4, .5), black);
    p.fill(ellipse(29.4, 8.6, .4, .5), black);
    if (p.hi) {
      p.fill(strokePath([26.8, 10.2, 28, 10.9, 29.4, 10.2], .25), black);
    }
    _dieCut(p);
  },
);

// ------------------------------------------------------------- AMAZOFF

final _amazoff = PrintDesign(
  id: 'parody_amazoff',
  title: 'AMAZOFF (the smile arrow turned into a frown)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('card', 0xC9A06E),
    Ink('cardD', 0xA57C4C),
    Ink('tape', 0xE4CFA4),
    Ink('orange', 0xFF9A1F),
    Ink('ink', 0x20242C),
    _black,
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Parody Pack. A cardboard box front with a strip of tape, the name '
      'in dark letters, and the orange arrow under it bent the wrong way: '
      'a frown, its arrowhead pointing down.',
  draw: (p) {
    final box = rrect(1.5, 3, 30.5, 29, 1.2);
    if (p.hi) {
      p.paint(box, p.linear(0, 3, 0, 29, [p.c('card'), p.c('cardD')]));
    } else {
      p.fill(box, p.c('card'));
      p.fill(inter(box, rectS(0, 26, 32, 32)), p.c('cardD'));
    }
    p.fill(rectS(13, 3, 19, 9.4), p.c('tape'));
    if (p.hi) {
      // The corrugated edge along the bottom.
      for (var x = 2.5; x < 30; x += 1.5) {
        p.fill(rectS(x, 27.4, x + .5, 28.6), p.c('cardD'));
      }
    }
    final t = font3.text('AMAZOFF');
    final x = ((32 - t.w) / 2).floorToDouble();
    p.fill(p.bitsShape(t, x, 12), p.c('ink'));
    // The frown: ends down, middle up, an arrowhead at its right end.
    final pts = <double>[];
    for (var i = 0; i <= 10; i++) {
      final u = i / 10 * 2 - 1;
      pts
        ..add(16 + u * 9.5)
        ..add(19.4 + u * u * 4.6);
    }
    p.fill(strokePath(pts, 1.45), p.c('orange'));
    p.fill(poly([28.6, 19.6, 22.2, 24.2, 28.2, 27.8]), p.c('orange'));
    _dieCut(p);
  },
);

// ------------------------------------------------------------- CRINGLES

final _cringles = PrintDesign(
  id: 'parody_cringles',
  title: 'CRINGLES (the chip-can man, cringing)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('red', 0xD3202A),
    Ink('redD', 0x9C1420),
    Ink('face', 0xF6E3BC),
    Ink('faceD', 0xD9BB86),
    Ink('hair', 0x5A3418),
    Ink('white', 0xFFFFFF),
    Ink('yellow', 0xFFD21F),
    Ink('sweat', 0x7FD0F0),
    _black,
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Parody Pack. A red can label; a round-headed man with parted hair '
      'and a big moustache, his eyes screwed shut and his teeth gritted, '
      'a drop of sweat on his brow. The name in yellow under him.',
  draw: (p) {
    final black = p.c('black'), hair = p.c('hair');
    final can = rrect(2, 1, 30, 31, 3);
    p.fill(can, p.c('red'));
    // (The can's round sides.)
    p.fill(inter(can, rectS(0, 0, p.by(4.0, 4.6), 32)), p.c('redD'));
    p.fill(inter(can, rectS(p.by(28.0, 27.4), 0, 32, 32)), p.c('redD'));
    final head = ellipse(16, 12, 8.4, 9);
    p.paint(
      head,
      p.dome(
        16,
        12,
        9,
        9.6,
        [p.c('faceD'), p.c('face')],
        hard: !p.hi,
        bias: .2,
      ),
    );
    // Hair parted in the middle: a swoop each side.
    p.fill(inter(ellipse(11.6, 5.2, 5, 2.6), head), hair);
    p.fill(inter(ellipse(20.4, 5.2, 5, 2.6), head), hair);
    // Eyes screwed shut: > <.
    for (final sx in [-1.0, 1.0]) {
      final ex = 16 + sx * 3.6;
      p.fill(capsule(ex - sx * 1.6, 8.6, ex + sx * 1.2, 10, .5), black);
      p.fill(capsule(ex - sx * 1.6, 11.4, ex + sx * 1.2, 10, .5), black);
    }
    // Gritted teeth under a wide moustache.
    p.fill(rrect(12.4, 15.6, 19.6, 18.6, .8), p.c('white'));
    for (final x in [14.2, 16.0, 17.8]) {
      p.fill(rectS(x - .25, 15.6, x + .25, 18.6), black);
    }
    p.fill(rectS(12.4, 17, 19.6, 17.4), black);
    for (final sx in [-1.0, 1.0]) {
      p.fill(ellipse(16 + sx * 3.6, 14.2, 4, 1.7), hair);
      p.fill(ellipse(16 + sx * 7.4, 13.2, 1.5, 1.2), hair);
    }
    // Sweat.
    p.fill(ellipse(23.6, 6, 1.2, 1.5), p.c('sweat'));
    p.fill(poly([22.6, 5.4, 23.6, 3, 24.6, 5.4]), p.c('sweat'));
    final t = font3.text('CRINGLES');
    p.fill(
      p.bitsShape(t, ((32 - t.w) / 2).floorToDouble(), 23.6),
      p.c('yellow'),
    );
    _dieCut(p);
  },
);

// ------------------------------------------------------------- NOPE

/// [b] slanted to the right (italic), a dot fatter (bold).
Bits _boldItalic(Bits b) {
  final lean = (b.h - 1) ~/ 2;
  final o = Bits(b.w + 1 + lean, b.h, Uint8List((b.w + 1 + lean) * b.h));
  for (var y = 0; y < b.h; y++) {
    final dx = (b.h - 1 - y) ~/ 2;
    for (var x = 0; x < b.w; x++) {
      if (!b.at(x, y)) continue;
      o.d[y * o.w + x + dx] = 1;
      o.d[y * o.w + x + dx + 1] = 1;
    }
  }
  return o;
}

final _nope = PrintDesign(
  id: 'parody_nope',
  title: 'NOPE (the tick gone limp)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [Ink('mark', 0xF6F4EC, 'contrast')],
  bestOn: const ['black', 'white'],
  notes:
      'Parody Pack. A sports tick that starts off sharp and then droops '
      'like a wet noodle; NOPE under it in bold '
      'italic capitals. One ink: white on dark cloth, dark on pale.',
  draw: (p) {
    final c = p.c('mark');
    // A fat hook on the left, thinning as it sags away to the right.
    final pts = <(double, double, double)>[
      // A proper tick: a short sharp stroke down to a point...
      (2.2, 9.0, .5),
      (5.0, 12.6, 1.5),
      (7.6, 15.4, 2.4),
      // ...a long one sweeping up...
      (11.6, 12.4, 2.3),
      (15.6, 8.6, 2.0),
      (19.0, 6.2, 1.7),
      // ...which gives up and hangs.
      (22.6, 6.0, 1.5),
      (25.4, 8.6, 1.3),
      (26.6, 12.4, 1.1),
      (26.0, 16.2, 1.0),
      (27.4, 19.4, .9),
      (26.8, 22.0, .7),
    ];
    for (var i = 0; i + 1 < pts.length; i++) {
      final (x0, y0, r0) = pts[i];
      final (x1, y1, r1) = pts[i + 1];
      for (var k = 0; k <= 6; k++) {
        final t = k / 6;
        final r = r0 + (r1 - r0) * t;
        p.fill(ellipse(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, r), c);
      }
    }
    final words = [
      for (final ch in 'NOPE'.split('')) _boldItalic(font5.glyph(ch)),
    ];
    var x = 2.0;
    for (final g in words) {
      p.fill(p.bitsShape(g, x, 25), c);
      x += g.w - 2;
    }
  },
);

// ------------------------------------------------------------- roast bird

final _roastBird = PrintDesign(
  id: 'parody_roast_bird',
  title: 'Roast bird (the blue bird, served)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('blue', 0x2AA4F0),
    Ink('blueD', 0x1877B8),
    Ink('blueL', 0x8AD0FA),
    Ink('beak', 0xF6A21E),
    Ink('plate', 0xF2F2EE),
    Ink('plateD', 0xB9BCC4),
    Ink('white', 0xFFFFFF),
    _black,
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Parody Pack. The little blue bird on its back on a plate, plump '
      'as a roast, both legs in the air with paper frills, steam rising, '
      'and a cocktail stick in its belly flying a small black flag with '
      'a white X.',
  draw: (p) {
    final black = p.c('black'), blue = p.c('blue'), blueD = p.c('blueD');
    // The plate.
    p.fill(ellipse(16, 26, 14.4, 4.6), p.c('plateD'));
    p.fill(ellipse(16, 25.2, 14.4, 4.2), p.c('plate'));
    p.fill(ellipse(16, 25.4, 10.6, 2.6), p.c('plateD'));
    // Legs up, with frills.
    for (final (x0, x1) in [(19.6, 21.6), (23.6, 26.4)]) {
      p.fill(capsule(x0, 17.4, x1, 10.4, 1.1), blueD);
      p.fill(ellipse(x1, 9.4, 1.9, 1.6), p.c('white'));
    }
    // The body, on its back; the head at the left with its beak up.
    final body = ellipse(16.4, 19.8, 9.6, 5.8);
    p.paint(
      body,
      p.dome(
        16.4,
        19.8,
        10,
        6.4,
        [blueD, blue, p.c('blueL')],
        hard: !p.hi,
        bias: .06,
      ),
    );
    final head = ellipse(7.4, 16.4, 4.2, 4);
    p.paint(
      head,
      p.dome(7.4, 16.4, 4.6, 4.4, [blueD, blue], hard: !p.hi, bias: .2),
    );
    p.fill(poly([3.6, 13.8, 1, 10.6, 6, 12.6]), p.c('beak'));
    // An X for an eye.
    p.fill(capsule(6.4, 15.4, 8.2, 17.2, .4), black);
    p.fill(capsule(8.2, 15.4, 6.4, 17.2, .4), black);
    // A wing, tucked.
    p.fill(ellipse(14.6, 20.6, 4.4, 2.4), blueD);
    // The flag on its stick.
    p.fill(capsule(14.4, 15.4, 12.6, 3.4, .4), p.c('plateD'));
    final flag = poly([12.8, 3, 20.2, 4.2, 19.6, 9.2, 13.4, 8.2]);
    p.fill(flag, black);
    p.fill(inter(flag, capsule(14.6, 4.6, 18.4, 7.8, .5)), p.c('white'));
    p.fill(inter(flag, capsule(18.2, 4.8, 14.8, 7.6, .5)), p.c('white'));
    // Steam.
    for (final x in [25.8, 29.0]) {
      p.fill(
        strokePath([x, 6, x + 1, 4.4, x - .6, 2.8, x + .4, 1.2], .4),
        p.c('plate'),
      );
    }
    _dieCut(p);
  },
);

final _roosterBraces = PrintDesign(
  id: 'parody_rooster_braces',
  title: 'ROOSTER BRACES (the rooster badge, at the orthodontist)',
  catalog: 'parody_pack',
  width: 32,
  height: 32,
  inks: const [
    Ink('yellow', 0xF6C81E),
    Ink('yellowD', 0xD09A14),
    Ink('rust', 0xB8402A),
    Ink('rustD', 0x7E2418),
    Ink('red', 0xE2362E),
    Ink('beak', 0xF6921E),
    Ink('white', 0xFFFFFF),
    Ink('wire', 0x8A93A6),
    _black,
    Ink('word', 0xF4F2EA, 'contrast'),
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Parody Pack (the widened exception: more little parodies, our own '
      'drawing, a changed name, a gag). A yellow badge with a rooster\'s '
      'head on it, our own rooster, looking the other way with its beak '
      'wide open in a grin: a full row of teeth in metal braces, one '
      'glinting. ROOSTER BRACES under it.',
  draw: (p) {
    final black = p.c('black'), white = p.c('white'), rust = p.c('rust');
    // The badge.
    final badge = rrect(4.6, .8, 27.4, 19.6, 3.2);
    p.fill(badge, p.c('yellow'));
    p.fill(inter(badge, rectS(0, 16.4, 32, 32)), p.c('yellowD'));
    // Neck feathers, the comb, the head.
    final neck = inter(
      badge,
      poly([13.6, 12, 23.6, 10, 27.4, 19.6, 11.6, 19.6]),
    );
    p.fill(neck, p.c('rustD'));
    for (final x in [14.6, 18.2, 21.8]) {
      p.fill(inter(neck, poly([x, 14.6, x + 2.6, 14.6, x + 1.3, 18.4])), rust);
    }
    for (final (x, y, r) in [
      (15.2, 4.6, 1.8),
      (18.2, 3.6, 2.1),
      (21.2, 4.8, 1.8),
    ]) {
      p.fill(ellipse(x, y, r, r * 1.15), p.c('red'));
    }
    final head = ellipse(18.2, 9.6, 5.2, 5);
    p.paint(
      head,
      p.dome(18.2, 9.6, 5.6, 5.4, [p.c('rustD'), rust, rust], hard: !p.hi),
    );
    p.fill(ellipse(13, 16, 1.5, 2.1), p.c('red'));
    // The beak, wide open in a grin: the dark of the mouth, a row of
    // top teeth, the wire across them with a bracket on each.
    final upper = poly([14.6, 7.4, 5.6, 10.6, 14.6, 11.2]);
    final lower = poly([14.6, 13.8, 7.2, 14.4, 14.6, 16.2]);
    p.fill(poly([14.6, 10.8, 6.6, 10.8, 7.6, 14.4, 14.6, 14.2]), p.c('rustD'));
    final teeth = rectS(7.4, 10.8, 14.4, 12.8);
    p.fill(teeth, white);
    p.fill(upper, p.c('beak'));
    p.fill(lower, p.c('beak'));
    p.fill(rectS(7.4, 11.6, 14.4, 11.6 + p.by(1.0, .45)), p.c('wire'));
    if (p.hi) {
      for (var x = 7.9; x < 14; x += 1.4) {
        p.fill(rectS(x, 11.3, x + .6, 12.35), p.c('wire'));
        p.fill(rectS(x + .95, 10.8, x + 1.1, 12.8), p.c('wire'));
      }
    }
    // The eye, pleased with itself.
    p.fill(ellipse(18, 8.2, 1.7, 1.7), white);
    p.fill(ellipse(17.6, 8.4, .8, .85), black);
    p.fill(capsule(16.2, 5.8, 19.8, 5.6, p.by(.45, .3)), black);
    p.edge(badge, black, px: p.by(1, 2), outside: false);
    p.edge(head, black, px: p.by(1, 2), emptyOnly: false);
    if (p.hi) {
      p.edge(upper, black, px: 2, outside: false);
      p.edge(lower, black, px: 2, outside: false);
      p.sparkle(8, 12.2, 1.2, white, core: white);
    }
    // The name.
    final word = p.c('word');
    final a = font3.text('ROOSTER'), b = font3.text('BRACES');
    p.fill(p.bitsShape(a, (32 - a.w) / 2, 21), word);
    p.fill(p.bitsShape(b, (32 - b.w) / 2, 27), word);
  },
);
