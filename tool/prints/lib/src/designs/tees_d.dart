/// Jersey crests and numbers for our own teams: COMETS 23 (basketball
/// tank), RIVER RATS 7, a snarling walrus hockey crest, and a back number.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesD = <PrintDesign>[_comets, _riverRats, _walrus, _backNumber];

/// Letters of [text] (3x5 font) along a circle of radius [r] about (cx, cy).
/// [top] = true reads left to right over the top of the circle; false along
/// the bottom (letters upright, reading left to right). Returns each
/// letter's shape and the angle it sits at.
void _archText(
  Pen p,
  String text,
  double cx,
  double cy,
  double r,
  int colour, {
  bool top = true,
  double gap = 1.3,
  List<Shape>? shapes,
}) {
  final gl = [
    for (final ch in text.split('')) ch == ' ' ? null : font3.glyph(ch),
  ];
  final ws = [for (final g in gl) (g?.w ?? 2).toDouble()];
  final total = ws.fold<double>(0, (a, b) => a + b) + gap * (ws.length - 1);
  var pos = -total / 2;
  for (var i = 0; i < gl.length; i++) {
    final g = gl[i];
    final mid = pos + ws[i] / 2;
    pos += ws[i] + gap;
    if (g == null) continue;
    final a = mid / r; // radians from the vertical
    final x = cx + m.sin(a) * r,
        y = top ? cy - m.cos(a) * r : cy + m.cos(a) * r;
    final ang = (top ? a : -a) * 180 / m.pi;
    // glyph centred on (x, y)
    final shape = p.bitsShape(g, x - g.w / 2, y - g.h / 2, angle: ang);
    shapes?.add(shape);
    p.fill(shape, colour);
  }
}

// ------------------------------------------------------------ COMETS 23

final _comets = PrintDesign(
  id: 'crest_comets_23',
  title: 'COMETS 23 (basketball tank)',
  catalog: 'jersey_basketball_tank',
  kind: 'crest',
  width: 32,
  height: 32,
  inks: const [
    Ink('white', 0xF8F6EE, 'contrast'),
    Ink('gold', 0xFFB81C),
    Ink('goldD', 0xB87408),
    Ink('trim', 0x12183A, 'cloth_dark'),
  ],
  bestOn: const ['black'],
  notes:
      'Chest print for a dark-blue tank: white fill + gold outline are '
      'fixed ink; trim (the drop shadow) takes the jersey colour darkened '
      '(cloth_dark). On the front put it at the chest centre, the number '
      'reads upright; the arched word is already mirrored-safe (no flip needed '
      'on the back). Team colours: swap gold / goldD for the trim colour.',
  draw: (p) {
    final gold = p.c('gold');
    // arched word
    final letters = <Shape>[];
    _archText(p, 'COMETS', 16, 31, 27.5, p.c('white'), shapes: letters);
    if (p.hi) p.edge(union(letters), gold, px: 2, emptyOnly: true);
    // number 23
    final num = font5.text('23', gap: 1);
    final nx = ((32 - num.w * 2) / 2).floorToDouble();
    final sh = p.bitsShape(num, nx, 13.5, k: 2);
    p.fill(sh, p.c('white'));
    p.edge(sh, gold, px: p.by(1, 2));
    p.dropShadow(p.c('trim'), p.by(1.0, .75), p.by(1.0, .75));
    // a small comet below the word, tail trailing to the upper right
    p.fill(capsule(29.6, 11.0, 25.0, 11.0, p.by(.5, .45)), gold);
    p.fill(ellipse(29.8, 11.0, p.by(1.0, 1.4), p.by(1.0, 1.4)), p.c('white'));
    if (p.hi) {
      // star glints and an inner line on the number
      p.sparkle(4.2, 12, 1.3, p.c('white'));
      p.sparkle(27, 14.5, .9, gold);
      p.edge(sh, p.c('goldD'), px: 1, outside: false);
    } else {
      p.cell(4, 12, p.c('white'));
      p.cell(27, 14, gold);
    }
  },
);

// ------------------------------------------------------------ RIVER RATS 7

final _riverRats = PrintDesign(
  id: 'crest_river_rats_7',
  title: 'RIVER RATS 7',
  catalog: 'jersey_basketball_tank',
  kind: 'crest',
  width: 32,
  height: 32,
  inks: const [
    Ink('white', 0xF8F6EE, 'contrast'),
    Ink('teal', 0x16A6A0),
    Ink('tealD', 0x0B6670),
    Ink('wave', 0x7FE0D8),
    Ink('trim', 0x0B2A32, 'cloth_dark'),
  ],
  bestOn: const ['black'],
  notes:
      'Arched top word, big 7, arched bottom word, two river lines. '
      'White and teal are fixed ink, trim (shadow) follows the jersey colour '
      'darkened, wave is a light accent.',
  draw: (p) {
    final teal = p.c('teal');
    final top = <Shape>[], bot = <Shape>[];
    _archText(p, 'RIVER', 16, 29, 26.5, p.c('white'), shapes: top);
    if (p.hi) {
      _archText(
        p,
        'RATS',
        16,
        3.2,
        25.4,
        p.c('white'),
        top: false,
        shapes: bot,
      );
    } else {
      // (At PS1 size an arch of 3x5 letters broke up: straight 4x7 ones.)
      final rats = font4.text('RATS');
      p.fill(
        p.bitsShape(rats, ((32 - rats.w) / 2).floorToDouble(), 25),
        p.c('white'),
      );
    }
    if (p.hi) p.edge(union([...top, ...bot]), teal, px: 2, emptyOnly: true);
    final seven = font5.glyph('7');
    final sh = p.bitsShape(seven, 11, 8.2, k: 2);
    p.fill(sh, p.c('white'));
    p.edge(sh, teal, px: p.by(1, 2));
    p.dropShadow(p.c('trim'), p.by(1.0, .75), p.by(1.0, .75));
    // two river lines
    for (final (y, c) in [(p.by(23.2, 23.9), 'wave')]) {
      final pts = <double>[];
      for (var i = 0; i <= 12; i++) {
        pts
          ..add(3.0 + i * 2.2)
          ..add(y + (i.isEven ? -.7 : .7));
      }
      p.ppath(pts, p.c(c), lo: 1, hi: 3);
    }
    if (p.hi) {
      p.fill(
        inter(sh, (x, y) => (x - 11 - y * .0).abs() < 100 && y < 10.4),
        p.c('wave'),
      );
      p.edge(sh, p.c('tealD'), px: 1, outside: false);
    }
  },
);

// ------------------------------------------------------------ walrus crest

final _walrus = PrintDesign(
  id: 'crest_walrus',
  title: 'Snarling walrus hockey crest',
  catalog: 'jersey_hockey',
  kind: 'crest',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x14172A),
    Ink('navy', 0x1F3A7A),
    Ink('navyD', 0x142654),
    Ink('white', 0xF6F4EC),
    Ink('red', 0xD0283A),
    Ink('skin', 0xB67E56),
    Ink('skinD', 0x7E4F32),
    Ink('skinL', 0xDDAC82),
    Ink('tusk', 0xF8F2DC),
    Ink('mouth', 0x3A1018),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'A round crest, all fixed ink: navy ring, white inner line, red '
      'accent. Put it on the chest of the hockey jersey (wide body) on white '
      'or a light colour; for a dark jersey ring the outside with white.',
  draw: (p) {
    final ink = p.c('ink');
    final outer = ellipse(16, 16, 15.6, 15.6);
    p.paint(
      outer,
      p.dome(
        16,
        16,
        16,
        16,
        [p.c('navyD'), p.c('navy')],
        lx: -.4,
        ly: -.5,
        hard: !p.hi,
      ),
    );
    p.edge(outer, ink, px: p.by(1, 3), outside: false);
    // inner field
    final inner = ellipse(16, 16, 12.0, 12.0);
    p.fill(inner, p.c('white'));
    p.edge(inner, p.c('red'), px: p.by(1, 2), outside: false);
    p.edge(inner, ink, px: p.by(1, 1), outside: true, emptyOnly: false);
    // ring stars
    for (final (x, y) in [
      (16.0, 1.9),
      (16.0, 30.1),
      (1.9, 16.0),
      (30.1, 16.0),
    ]) {
      p.fill(star(x, y, p.by(1.3, 1.6), p.by(.6, .7)), p.c('white'));
    }
    // walrus head
    final head = ellipse(16, 15.2, 10.2, 8.8);
    p.paint(
      head,
      p.dome(
        16,
        15.2,
        10.4,
        9,
        [p.c('skinD'), p.c('skin'), p.c('skinL')],
        hard: !p.hi,
        bias: .05,
      ),
    );
    p.edge(head, ink, px: p.by(1, 2), outside: true, emptyOnly: false);
    // muzzle pads with whisker dots
    for (final sx in [-1.0, 1.0]) {
      final cx = 16 + sx * 3.5;
      final pad = ellipse(cx, 19.2, 3.7, 3.0);
      p.paint(
        pad,
        p.dome(
          cx,
          19.2,
          4,
          3.2,
          [p.c('skin'), p.c('skinL')],
          hard: !p.hi,
          bias: .25,
        ),
      );
      p.edge(pad, ink, px: p.by(1, 1), outside: false);
      for (final (dx, dy) in [
        (1.8, 18.0),
        (3.6, 17.8),
        (2.6, 19.8),
        (4.6, 19.4),
      ]) {
        p.fill(
          ellipse(16 + sx * dx, dy, p.by(.42, .32), p.by(.42, .32)),
          p.c('skinD'),
        );
      }
    }
    // eyes under heavy angry brows
    for (final sx in [-1.0, 1.0]) {
      final ex = 16 + sx * 4.6;
      p.fill(ellipse(ex, 12.6, 1.7, 1.45), p.c('white'));
      p.fill(ellipse(ex - sx * .5, 12.9, p.by(.7, .7), p.by(.75, .75)), ink);
      p.fill(
        poly([
          ex + sx * 3.0,
          9.4,
          ex - sx * 2.4,
          11.6,
          ex - sx * 2.4,
          10.6,
          ex + sx * 2.4,
          8.4,
        ]),
        ink,
      );
    }
    // nose
    p.fill(poly([14.3, 15.2, 17.7, 15.2, 16, 17.2]), ink);
    // snarl: wide dark mouth under the pads with two fangs
    final mouth = ellipse(16, 23.2, 4.2, 1.7);
    p.fill(mouth, p.c('mouth'));
    p.fill(rectS(14.0, 22.0, 15.0, 23.4), p.c('tusk'));
    p.fill(rectS(17.0, 22.0, 18.0, 23.4), p.c('tusk'));
    // tusks
    for (final sx in [-1.0, 1.0]) {
      final t = capsule(16 + sx * 5.6, 20.2, 16 + sx * 5.9, 27.8, 1.1);
      p.fill(t, p.c('tusk'));
      p.edge(t, ink, px: p.by(1, 2), emptyOnly: true);
      p.cell((16 + sx * 5.6 - (sx > 0 ? 0.0 : 1.0)).floor(), 22, p.c('skinL'));
    }
    if (p.hi) {
      // forehead wrinkles and cheek hairs
      for (final sx in [-1.0, 1.0]) {
        p.ppath([16 + sx * 2, 8.2, 16 + sx * 5.4, 8.6], p.c('skinD'), hi: 2);
        p.ppath([16 + sx * 3, 9.2, 16 + sx * 6.4, 9.8], p.c('skinD'), hi: 2);
        p.ppath([16 + sx * 9.2, 17, 16 + sx * 11.2, 18], ink, hi: 2);
      }
    }
  },
);

// ------------------------------------------------------------ back number

final _backNumber = PrintDesign(
  id: 'back_number_23',
  title: 'Jersey back number 23',
  catalog: 'jersey_basketball_tank',
  kind: 'back',
  width: 40,
  height: 24,
  inks: const [
    Ink('white', 0xF8F6EE, 'contrast'),
    Ink('gold', 0xFFB81C),
    Ink('goldD', 0xB87408),
    Ink('trim', 0x12183A, 'cloth_dark'),
  ],
  bestOn: const ['black'],
  notes:
      'The back number for the COMETS tank (use any digits: font5 x3). '
      'White fill, gold outline fixed; trim is the jersey colour darkened.',
  draw: (p) {
    final num = font5.text('23', gap: 1);
    final nx = ((40 - num.w * 3) / 2).floorToDouble();
    final sh = p.bitsShape(num, nx, 1.5, k: 3);
    p.fill(sh, p.c('white'));
    p.edge(sh, p.c('gold'), px: p.by(1, 2));
    p.dropShadow(p.c('trim'), p.by(1.0, .75), p.by(1.0, .75));
    if (p.hi) {
      p.edge(sh, p.c('goldD'), px: 1, outside: false);
      p.fill(inter(sh, (x, y) => y > 18.5), p.c('white'));
    }
  },
);
