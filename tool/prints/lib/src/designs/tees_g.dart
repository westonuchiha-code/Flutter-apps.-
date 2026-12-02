/// 90s tees, first four: a fighting-game select screen with our own cast,
/// a big-hat B-boy back print, a "cyberspace" keyboard surfer and
/// sticker-letter skaters. All our own characters and words.
library;

import 'dart:typed_data';

import '../design.dart';
import '../font.dart';
import '../pen.dart';
import 'tees_b.dart' show castFace, castInks;

final teesG = <PrintDesign>[_select, _noWorries, _cyber, _noRules];

/// [b] slanted to the right: marker lettering.
Bits _marker(Bits b) {
  final lean = (b.h - 1) ~/ 3;
  final o = Bits(b.w + lean, b.h, Uint8List((b.w + lean) * b.h));
  for (var y = 0; y < b.h; y++) {
    final dx = (b.h - 1 - y) ~/ 3;
    for (var x = 0; x < b.w; x++) {
      if (b.at(x, y)) o.d[y * o.w + x + dx] = 1;
    }
  }
  return o;
}

/// A little figure about 10 units tall with its feet at ([x], [y]): a
/// round head, a cap, a shirt, arms out for balance. [lean] tips it.
void _kid(
  Pen p,
  double x,
  double y, {
  required int skin,
  required int shirt,
  required int cap,
  required int legs,
  double lean = 0,
  bool armsUp = false,
}) {
  p.frame(x, y, angle: lean, () {
    p.fill(capsule(-1.2, -3.6, -1.6, -.4, .75), legs);
    p.fill(capsule(1.2, -3.6, 1.8, -.4, .75), legs);
    p.fill(rrect(-2, -7.2, 2, -3.2, .8), shirt);
    final ay = armsUp ? -9.2 : -5.6;
    p.fill(capsule(-1.8, -6.6, -4.2, ay, .65), skin);
    p.fill(capsule(1.8, -6.6, 4.2, ay + .6, .65), skin);
    p.fill(ellipse(0, -9, 1.9, 1.9), skin);
    p.fill(inter(ellipse(0, -9.4, 2.1, 2), rectS(-3, -12, 3, -9.4)), cap);
    p.fill(rectS(-3.2, -9.9, -1.2, -9.3), cap);
  });
}

/// A skateboard under ([x], [y]), [w] long.
void _board(
  Pen p,
  double x,
  double y,
  double w,
  int deck,
  int wheel, {
  double angle = 0,
}) {
  p.frame(x, y, angle: angle, () {
    p.fill(rrect(-w / 2, 0, w / 2, 1, .5), deck);
    p.fill(ellipse(-w / 2 + 1.4, 1.6, .8, .8), wheel);
    p.fill(ellipse(w / 2 - 1.4, 1.6, .8, .8), wheel);
  });
}

// ------------------------------------------------------------ select screen

final _select = PrintDesign(
  id: 'select_fighter',
  title: 'SELECT FIGHTER: a character-select screen of our cast',
  catalog: 'print_select_fighter',
  width: 32,
  height: 32,
  inks: castInks,
  bestOn: const ['black', 'white'],
  notes:
      'A fighting game\'s character-select screen: six of our own cast '
      '(Juno, Kei, Bo and three more) in a grid, a gold cursor on Kei, '
      'SELECT over it and FIGHTER under it ("YOUR" does not fit 32 '
      'texels in letters that read).',
  draw: (p) {
    final ink = p.c('ink'), gold = p.c('goldS');
    p.fill(rectS(0, 0, 32, 32), ink);
    for (var n = 0; n < 6; n++) {
      castFace(p, n, (n % 3) * 11.0, 8.0 + (n ~/ 3) * 8.0);
    }
    for (var n = 0; n < 6; n++) {
      final cx = (n % 3) * 11.0, cy = 8.0 + (n ~/ 3) * 8.0;
      p.fill(rectS(cx - 1, cy + 7, cx + 11, cy + 8), ink);
      p.fill(rectS(cx + 10, cy, cx + 11, cy + 8), ink);
    }
    // The cursor, on Kei.
    p.fill(diff(rectS(10, 7, 22, 16), rectS(11, 8, 21, 15)), gold);
    p.fill(rectS(0, 0, 32, 8), ink);
    p.fill(rectS(0, 24, 32, 32), ink);
    p.fill(rectS(10, 7, 22, 8), gold);
    final a = font4.text('SELECT'), b = font4.text('FIGHTER');
    p.fill(p.bitsShape(a, ((32 - a.w) / 2).floorToDouble(), 0), gold);
    p.fill(p.bitsShape(b, ((32 - b.w) / 2).floorToDouble(), 25), p.c('hot'));
    // (The screen's cut corners.)
    for (final (x, y, sx, sy) in [
      (0.0, 0.0, 1.0, 1.0),
      (31.0, 0.0, -1.0, 1.0),
      (0.0, 31.0, 1.0, -1.0),
      (31.0, 31.0, -1.0, -1.0),
    ]) {
      p.erase(rectS(x, y, x + 1, y + 1));
      p.erase(rectS(x + sx, y, x + sx + 1, y + 1));
      p.erase(rectS(x, y + sy, x + 1, y + sy + 1));
    }
  },
);

// ------------------------------------------------------------ NO WORRIES

final _noWorries = PrintDesign(
  id: 'no_worries_back',
  title: 'NO WORRIES: a big-hat B-boy (back print)',
  catalog: 'print_no_worries',
  kind: 'back',
  width: 40,
  height: 24,
  inks: const [
    Ink('ink', 0x1B1A22),
    Ink('skin', 0xC98A5A),
    Ink('skinD', 0x9A6238),
    Ink('hat', 0xE2403A),
    Ink('hatD', 0xA82A30),
    Ink('white', 0xFAFAF5),
    Ink('pink', 0xF07AA0),
    Ink('yellow', 0xFFD23A),
    Ink('violet', 0x7A3FC0),
    Ink('teal', 0x22B8B0),
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'Back print: a cartoon B-boy, his huge floppy hat down over his '
      'eyes, grinning with his tongue out; NO beside him and WORRIES '
      'under him in slanted marker letters, yellow on a violet shadow, a '
      'teal splat behind.',
  draw: (p) {
    final ink = p.c('ink');
    // A splat behind the head.
    for (final (x, y, r) in [
      (9.0, 8.0, 7.6),
      (15.0, 5.0, 3.0),
      (3.0, 12.0, 2.4),
      (15.6, 12.6, 2.2),
    ]) {
      p.fill(ellipse(x, y, r, r * .9), p.c('teal'));
    }
    // The face under the hat.
    final face = ellipse(9, 10.6, 5.2, 5);
    p.paint(
      face,
      p.dome(
        9,
        10.6,
        5.6,
        5.4,
        [p.c('skinD'), p.c('skin')],
        hard: !p.hi,
        bias: .2,
      ),
    );
    p.fill(ellipse(3.6, 10.6, 1.2, 1.5), p.c('skin'));
    p.fill(ellipse(14.4, 10.6, 1.2, 1.5), p.c('skin'));
    // The grin and the tongue.
    p.fill(rrect(5.6, 11.4, 12.4, 14, 1.2), ink);
    p.fill(rectS(6.2, 11.4, 11.8, 12.3), p.c('white'));
    p.fill(rrect(8.4, 12.6, 11.2, 16, 1.2), p.c('pink'));
    // The hat: a wide soft brim and a tall floppy crown.
    final crown = ellipse(9, 4.4, 6, 4.6);
    p.paint(
      crown,
      p.dome(9, 4.4, 6.4, 5, [p.c('hatD'), p.c('hat')], hard: !p.hi, bias: .15),
    );
    p.fill(rrect(.6, 6.6, 17.4, 9.6, 1.4), p.c('hat'));
    p.fill(rectS(1.6, 8.8, 16.4, 9.6), p.c('hatD'));
    p.fill(rectS(4.4, 6, 13.6, 6.7), p.c('white'));
    p.outlineAll(ink, px: p.by(1, 2));
    // The words.
    void word(Bits b, double x, double y, {double k = 1}) {
      p.fill(
        p.bitsShape(b, x + p.by(1.0, .75), y + p.by(1.0, .75), k: k),
        p.c('violet'),
      );
      p.fill(p.bitsShape(b, x, y, k: k), p.c('yellow'));
    }

    var x = 18.0;
    for (final ch in 'NO'.split('')) {
      final g = _marker(font4.glyph(ch));
      word(g, x, 0, k: 2);
      x += (g.w - 1) * 2;
    }
    x = 1.0;
    for (final ch in 'WORRIES'.split('')) {
      final g = _marker(font4.glyph(ch));
      word(g, x, 16.6);
      x += g.w - 1;
    }
    p.fill(star(37.6, 13.6, 1.8, .8), p.c('pink'));
  },
);

// ------------------------------------------------------------ CYBERSPACE

final _cyber = PrintDesign(
  id: 'cyber_surfer',
  title: 'CYBER SPACE: a kid surfing a keyboard over the globe',
  catalog: 'print_cyber_surfer',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x16142A),
    Ink('violet', 0x5A2FA8),
    Ink('magenta', 0xE23AA6),
    Ink('sea', 0x2A7BE0),
    Ink('seaD', 0x1B4FA8),
    Ink('land', 0x3FC06A),
    Ink('key', 0xD8D8E0),
    Ink('keyD', 0x8E8EA0),
    Ink('skin', 0xF0C8A0),
    Ink('shirt', 0xFFD23A),
    Ink('cyan', 0x5AE8F0),
    Ink('white', 0xFFFFFF),
  ],
  bestOn: const ['black', 'white'],
  notes:
      'A 90s "information highway" airbrush print: a violet to magenta '
      'sky in a rounded panel, the globe with a cyan grid, a kid in a '
      'backwards cap riding a computer keyboard like a surfboard across '
      'it, speed streaks and stars. CYBER above, SPACE below.',
  draw: (p) {
    final panel = rrect(0, 4, 32, 28, 3);
    p.paint(panel, p.linear(0, 4, 0, 28, [p.c('violet'), p.c('magenta')]));
    // Stars.
    for (final (x, y) in [
      (4.0, 7.0),
      (27.0, 8.0),
      (29.0, 15.0),
      (3.0, 16.0),
      (22.0, 6.0),
    ]) {
      p.cell(x.floor(), y.floor(), p.c('white'));
    }
    // The globe, low on the left.
    final globe = inter(ellipse(11, 24, 9, 9), panel);
    p.paint(
      globe,
      p.dome(
        11,
        24,
        9.6,
        9.6,
        [p.c('seaD'), p.c('sea')],
        hard: !p.hi,
        bias: .18,
      ),
    );
    p.fill(inter(globe, ellipse(8, 20.6, 3.2, 2.2)), p.c('land'));
    p.fill(inter(globe, ellipse(14.4, 25, 2.4, 3)), p.c('land'));
    if (p.hi) {
      for (final ry in [3.0, 6.0, 9.0]) {
        p.fill(inter(globe, ring(11, 24, 9, ry, .35)), p.c('cyan'));
      }
    }
    // The keyboard, a surfboard: a slab with rows of keys, tipped up.
    p.frame(18.5, 17.5, angle: -18, () {
      p.fill(rrect(-10, -1.6, 10, 1.8, 1), p.c('keyD'));
      p.fill(rrect(-10, -2.2, 10, 1, 1), p.c('key'));
      for (var x = -8.5; x < 9; x += 2) {
        p.fill(rectS(x, -1.6, x + 1, -.8), p.c('keyD'));
        if (p.hi) p.fill(rectS(x + .6, -.2, x + 1.6, .5), p.c('keyD'));
      }
    });
    // Speed streaks behind it.
    for (final (x, y, l) in [
      (1.0, 13.0, 5.0),
      (2.0, 10.6, 3.6),
      (0.0, 15.4, 4.0),
    ]) {
      p.fill(rectS(x, y, x + l, y + p.by(1.0, .5)), p.c('cyan'));
    }
    _kid(
      p,
      19.5,
      15.6,
      skin: p.c('skin'),
      shirt: p.c('shirt'),
      cap: p.c('cyan'),
      legs: p.c('ink'),
      lean: -14,
    );
    final a = font4.text('CYBER'), b = font4.text('SPACE');
    p.fill(rectS(0, 0, a.w + 2.0, 8), p.c('ink'));
    p.fill(p.bitsShape(a, 1, 0.5), p.c('cyan'));
    p.fill(rectS(30.0 - b.w, 24, 32, 32), p.c('ink'));
    p.fill(p.bitsShape(b, 31.0 - b.w, 24.5), p.c('shirt'));
  },
);

// ------------------------------------------------------------ NO RULES

final _noRules = PrintDesign(
  id: 'no_rules_skaters',
  title: 'NO RULES: sticker letters and three skaters',
  catalog: 'print_no_rules',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1B1A22),
    Ink('white', 0xFAFAF5),
    Ink('red', 0xE2403A),
    Ink('yellow', 0xFFD23A),
    Ink('teal', 0x22B8B0),
    Ink('violet', 0x7A4FD0),
    Ink('orange', 0xFF8A2A),
    Ink('skinA', 0xF0C8A0),
    Ink('skinB', 0xB97A58),
    Ink('grey', 0xB9BCC4),
  ],
  bestOn: const ['white', 'cream', 'black'],
  notes:
      'NO RULES spelt in letters cut from stickers, each on its own '
      'crooked coloured square; under it three cartoon skaters in a row: '
      'one cruising, one in the air off his board, one arms up.',
  draw: (p) {
    final ink = p.c('ink'), white = p.c('white');
    // The letters, each a sticker.
    void sticker(
      String ch,
      double x,
      double y,
      String c,
      double tilt,
      bool dark,
    ) {
      p.frame(x + 3, y + 4.5, angle: tilt, () {
        p.fill(rectS(-3, -4.5, 3, 4.5), p.c(c));
      });
      final g = font4.glyph(ch);
      p.fill(p.bitsShape(g, x + 3 - g.w / 2, y + 1), dark ? ink : white);
    }

    const colours = [
      'red',
      'yellow',
      'teal',
      'violet',
      'orange',
      'white',
      'red',
    ];
    var n = 0;
    for (final (word, x0, y) in [('NO', 9.5, 0.0), ('RULES', 0.5, 9.5)]) {
      var x = x0;
      for (final ch in word.split('')) {
        final c = colours[n % colours.length];
        sticker(ch, x, y, c, n.isEven ? -6 : 5, c == 'yellow' || c == 'white');
        x += 6.3;
        n++;
      }
    }
    // The ground line and the three skaters.
    p.fill(rectS(0, 31, 32, 32), p.c('grey'));
    _board(p, 5.5, 29, 8, p.c('teal'), ink);
    _kid(
      p,
      5.5,
      29,
      skin: p.c('skinA'),
      shirt: p.c('red'),
      cap: p.c('violet'),
      legs: ink,
    );
    _board(p, 16, 28.4, 8, p.c('orange'), ink, angle: -24);
    _kid(
      p,
      16.5,
      25.6,
      skin: p.c('skinB'),
      shirt: p.c('yellow'),
      cap: p.c('red'),
      legs: p.c('violet'),
      lean: 12,
    );
    _board(p, 26.5, 29, 8, p.c('violet'), ink);
    _kid(
      p,
      26.5,
      29,
      skin: p.c('skinA'),
      shirt: p.c('teal'),
      cap: p.c('orange'),
      legs: ink,
      armsUp: true,
    );
  },
);
