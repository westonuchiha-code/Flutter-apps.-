/// Street JP: tees of our own after ideas in the owner's street photos
/// from Japan (a figure peeking over a no-something sign, a marker
/// doodle on a faded notice, stickers on a pole, a round tag sticker, a
/// street cat on a wall, a sprayed demon face on concrete, a loud night
/// poster). The ideas only: every character, word, sign and sticker
/// here is made up and drawn with the pen. No real character, person,
/// sticker or text is copied, and the photos are not in the repo.
///
/// A group of its own: ids `street_*`, catalogue `street_jp`.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

typedef _Way = (String, String, List<Ink>);

List<PrintDesign> _ways(
  String id,
  String title,
  void Function(Pen p) draw,
  String notes,
  List<_Way> ways, {
  String kind = 'front',
  List<String> bestOn = const ['white', 'black', 'cream'],
}) => [
  for (final (end, name, inks) in ways)
    PrintDesign(
      id: end.isEmpty ? 'street_$id' : 'street_${id}_$end',
      title: '$title, $name',
      catalog: 'street_jp',
      kind: kind,
      width: switch (kind) {
        'back' => 40,
        'sleeve' => 12,
        _ => 32,
      },
      height: kind == 'back' ? 24 : 32,
      inks: inks,
      bestOn: bestOn,
      notes: 'Street JP. $notes',
      draw: draw,
    ),
];

final teesStreetJp = <PrintDesign>[
  ..._noNaps,
  ..._scrawl,
  ..._stickerBomb,
  ..._tagBadge,
  ..._wallCat,
  ..._oni,
  ..._poster,
  ..._stickerStrip,
  ..._wallCatBack,
  ..._stickerTile,
  ..._sleeveSigns,
];

// ------------------------------------------------------------------ kit

double _thin(Pen p, [double hi = .32]) => p.by(.52, hi);

Shape _lump(
  double cx,
  double cy,
  double rx,
  double ry, {
  double seed = 0,
  double amp = .1,
}) => (x, y) {
  final a = m.atan2(y - cy, x - cx);
  final k = 1 + amp * m.sin(3 * a + seed) + amp * .6 * m.sin(5 * a + seed * 2);
  final dx = (x - cx) / (rx * k), dy = (y - cy) / (ry * k);
  return dx * dx + dy * dy <= 1;
};

void _drip(Pen p, double x, double y0, double y1, int col, {double fat = 1}) {
  p.fill(capsule(x, y0, x, y1, _thin(p, .4)), col);
  p.fill(ellipse(x, y1, .95 * fat, 1.3 * fat), col);
}

/// [text] in the 3 x 5 letters, its middle at [cx], its top at [y].
void _say(Pen p, String text, double cx, double y, int col, {PixelFont? font}) {
  final b = (font ?? font3).text(text);
  p.fill(p.bitsShape(b, (cx - b.w / 2).roundToDouble(), y), col);
}

/// A made-up sign in the manner of kana: a few strokes on a grid of
/// three by three, [size] across, its corner at ([x], [y]). Not a real
/// character of any script.
void _fakeSign(Pen p, double x, double y, double size, int seed, int col) {
  const bars = [
    (0, 0, 2, 0),
    (0, 1, 2, 1),
    (0, 2, 2, 2),
    (0, 0, 0, 2),
    (1, 0, 1, 2),
    (2, 0, 2, 2),
    (0, 2, 2, 0),
    (1, 1, 2, 2),
    (0, 1, 1, 0),
  ];
  final k = size / 2;
  for (var i = 0; i < 4; i++) {
    final (x0, y0, x1, y1) = bars[(hash(seed, i, 17) * bars.length).floor()];
    p.fill(
      capsule(x + x0 * k, y + y0 * k, x + x1 * k, y + y1 * k, p.by(.55, .5)),
      col,
    );
  }
}

/// A sticker's die-cut edge round [shape]: white, then a dark line.
void _die(Pen p, Shape shape) {
  p.edge(shape, p.c('line'), px: p.by(2, 4));
  p.edge(shape, p.c('white'), px: p.by(1, 3));
}

// ------------------------------------------------------------ 1. NO NAP

void _drawNoNaps(Pen p) {
  final line = p.c('line'), paper = p.c('paper'), red = p.c('red');
  final skin = p.c('skin'), hair = p.c('hair'), shirt = p.c('shirt');
  // Our mascot stands behind the sign, head over its corner.
  final back = ellipse(8.5, 7.5, 6.4, 6);
  p.fill(back, hair);
  for (final x in const [5.0, 8.5, 12.0]) {
    p.fill(poly([x - 1.6, 3.4, x + .2, -.2, x + 1.8, 3.4]), hair);
  }
  final face = ellipse(8.5, 8.6, 4.8, 4.3);
  p.fill(face, skin);
  p.fill(inter(face, (x, y) => y < 6.6 + .5 * m.sin(x * 2.2)), hair);
  p.fill(ellipse(6.6, 9.3, .8, 1.2), line);
  p.fill(ellipse(10.4, 9.3, .8, 1.2), line);
  p.fill(rectS(8.1, 11.4, 9.1, 11.4 + p.by(.9, .5)), line);
  p.edge(union([back, face]), line, px: p.by(1, 2));
  // The sign.
  final sign = rrect(5.5, 11.5, 31.5, 31.5, 1.6);
  p.fill(sign, paper);
  p.edge(sign, line, px: p.by(1, 2));
  // What is not allowed: forty winks.
  p.fill(p.bitsShape(font3.glyph('Z'), 15, 15), line);
  p.fill(p.bitsShape(font3.glyph('Z'), 19, 18), line);
  p.fill(ring(19, 19, 6.6, 6.6, p.by(1.3, 1.25)), red);
  p.fill(capsule(14.6, 14.6, 23.4, 23.4, p.by(.7, .65)), red);
  _say(p, 'NO NAP', 18.5, 26.4, line);
  // Its arms crossed in an X in front.
  for (final (x0, x1) in const [(2.5, 12.5), (12.5, 2.5)]) {
    p.fill(capsule(x0, 13, x1, 19.5, 1.9), line);
  }
  for (final (x0, x1) in const [(2.5, 12.5), (12.5, 2.5)]) {
    p.fill(capsule(x0, 13, x1, 19.5, 1.2), shirt);
    p.fill(ellipse(x1, 19.5, 1.25, 1.25), skin);
  }
}

final _noNaps = _ways(
  'no_nap',
  'NO NAP sign',
  _drawNoNaps,
  'A prohibition sign of our own (two Zs struck out, NO NAP under them) '
      'and our own spiky-haired mascot peeking over its corner with its '
      'arms crossed in an X. For the chest.',
  const [
    (
      '',
      'street sign',
      [
        Ink('paper', 0xF4F2EA),
        Ink('red', 0xD8262E),
        Ink('line', 0x16141A),
        Ink('skin', 0xF2C8A0),
        Ink('hair', 0x2A2A6A),
        Ink('shirt', 0x2AB86A),
      ],
    ),
    (
      'pop',
      'bubblegum',
      [
        Ink('paper', 0xFFF27A),
        Ink('red', 0xFF3E9A),
        Ink('line', 0x1C1A5A),
        Ink('skin', 0xFFD8B8),
        Ink('hair', 0x2AD8E8),
        Ink('shirt', 0x7A4AE8),
      ],
    ),
    (
      'night',
      'night shift',
      [
        Ink('paper', 0x1C1A3A),
        Ink('red', 0xC8F03A),
        Ink('line', 0xF4F2EA),
        Ink('skin', 0xB8A0F2),
        Ink('hair', 0xFF7A1E),
        Ink('shirt', 0x2AD8E8),
      ],
    ),
  ],
);

// ------------------------------------------------- 2. the scrawled notice

void _drawScrawl(Pen p) {
  final line = p.c('line'), pink = p.c('pink');
  // A faded, speckled notice.
  final sign = rrect(2.5, 1.5, 29.5, 30.5, 1);
  p.paint(sign, (x, y) {
    if (hash((x * 1.0).floor(), (y * 1.0).floor(), 5) > .95)
      return p.c('grime');
    return vnoise(x, y, .3, 9) > .72 ? p.c('grime') : p.c('paper');
  });
  // Big made-up signs along the top and down the side, small rows of
  // them where the small print would be.
  for (final (i, (x, y)) in const [
    (4.5, 3.5),
    (12.5, 3.5),
    (20.5, 3.5),
    (4.5, 12.0),
    (4.5, 20.5),
  ].indexed) {
    _fakeSign(p, x, y, 5.5, i * 3 + 2, pink);
  }
  if (p.hi) {
    for (var row = 0; row < 3; row++) {
      for (var i = 0; i < 7; i++) {
        _fakeSign(
          p,
          12.5 + i * 2.2,
          25 + row * 1.8,
          1.2,
          row * 9 + i,
          p.c('grime'),
        );
      }
    }
  }
  // Somebody's marker over it all: a lumpy head with sleepy eyes, a
  // squiggle beside it, a made-up word.
  final head = _lump(18.5, 16, 7.4, 6.6, seed: .8, amp: .14);
  p.edge(head, line, px: p.by(1, 2), outside: false);
  for (final x in const [16.0, 21.0]) {
    p.fill(capsule(x - 1.2, 14.6, x + 1.2, 14.6, _thin(p, .35)), line);
    p.fill(ellipse(x, 15.6, .8, .8), line);
  }
  p.fill(
    strokePath([15.5, 19, 17, 20, 18.5, 19, 20, 20, 21.5, 19], _thin(p, .35)),
    line,
  );
  p.fill(
    strokePath([
      25.5,
      11,
      27.5,
      8.5,
      28,
      12,
      26.5,
      14,
      28,
      16.5,
    ], _thin(p, .35)),
    line,
  );
  p.fill(p.bitsShape(font3.text('ZUBO'), 12, 23.4, angle: -7), line);
}

final _scrawl = _ways(
  'scrawl',
  'Scrawled notice',
  _drawScrawl,
  'A faded, speckled notice in big made-up signs (strokes on a grid, no '
      'real script) with a marker doodle scrawled over it: a lumpy head '
      'with sleepy eyes, a squiggle, the made-up word ZUBO. For the '
      'chest.',
  const [
    (
      '',
      'faded pink',
      [
        Ink('paper', 0xE8E4D8),
        Ink('grime', 0xA29E92),
        Ink('pink', 0xF27AB0),
        Ink('line', 0x1A181C),
      ],
    ),
    (
      'blue',
      'blueprint',
      [
        Ink('paper', 0x2440D0),
        Ink('grime', 0x1A2E9E),
        Ink('pink', 0xF2E03A),
        Ink('line', 0xF8F6EE),
      ],
    ),
    (
      'lime',
      'highlighter',
      [
        Ink('paper', 0xD8F45A),
        Ink('grime', 0xA8C83A),
        Ink('pink', 0xFF5A2A),
        Ink('line', 0x5A1E9E),
      ],
    ),
  ],
);

// ------------------------------------------------------- 3. the stickers

/// Our own stickers, each about its own middle (about 12 across).
void _stBurst(Pen p) {
  final s = star(0, 0, 7, 4.6, n: 12);
  _die(p, s);
  p.fill(s, p.c('yellow'));
  p.fill(ellipse(0, 0, 3.2, 3.2), p.c('red'));
  p.fill(rectS(-.5, -2, .5, .6), p.c('white'));
  p.fill(rectS(-.5, 1.1, .5, 2.1), p.c('white'));
}

void _stWord(Pen p, String word) {
  final b = font3.text(word);
  final box = rrect(-b.w / 2 - 2, -4.5, b.w / 2 + 2, 4.5, 1.2);
  _die(p, box);
  p.fill(box, p.c('blue'));
  p.fill(p.bitsShape(b, -b.w / 2 + .01, -2.5), p.c('white'));
}

void _stEye(Pen p) {
  final s = ellipse(0, 0, 6.5, 6.5);
  _die(p, s);
  p.fill(s, p.c('pink'));
  p.fill(ellipse(0, -1, 3.2, 3.2), p.c('white'));
  p.fill(ellipse(.6, -.6, 1.5, 1.5), p.c('line'));
  p.fill(capsule(-2.4, 3.6, 2.4, 3.6, _thin(p, .4)), p.c('line'));
}

void _stGhost(Pen p) {
  final s = diff(
    union([ellipse(0, -1.5, 5, 5), rectS(-5, -1.5, 5, 6)]),
    union([ellipse(-2.5, 6, 1.3, 1.6), ellipse(2.5, 6, 1.3, 1.6)]),
  );
  _die(p, s);
  p.fill(s, p.c('green'));
  p.fill(ellipse(-1.8, -1.6, .9, 1.4), p.c('line'));
  p.fill(ellipse(1.8, -1.6, .9, 1.4), p.c('line'));
  p.fill(ellipse(0, 1.4, 1, .8), p.c('line'));
}

void _stHeart(Pen p) {
  final s = union([
    ellipse(-2.1, -1.2, 2.5, 2.5),
    ellipse(2.1, -1.2, 2.5, 2.5),
    poly([-4.3, 0, 4.3, 0, 0, 4.8]),
  ]);
  _die(p, s);
  p.fill(s, p.c('red'));
  p.fill(ellipse(-2.4, -1.8, .8, .8), p.c('white'));
}

void _stNo(Pen p) {
  final s = ellipse(0, 0, 5.6, 5.6);
  _die(p, s);
  p.fill(s, p.c('white'));
  p.fill(p.bitsShape(font3.glyph('Z'), -1.5, -2.5), p.c('line'));
  p.fill(ring(0, 0, 5.6, 5.6, p.by(1.3, 1.2)), p.c('red'));
  p.fill(capsule(-3.5, -3.5, 3.5, 3.5, p.by(.6, .6)), p.c('red'));
}

void _stStripes(Pen p) {
  final s = rrect(-7, -2.6, 7, 2.6, 1);
  _die(p, s);
  p.paint(
    s,
    (x, y) => ((x + y) / 2.4).floor().isEven ? p.c('yellow') : p.c('line'),
  );
}

void _drawStickerBomb(Pen p) {
  p.frame(22.5, 26.5, angle: -8, () => _stStripes(p));
  p.frame(8.5, 8.5, () => _stBurst(p));
  p.frame(22, 7.5, angle: 12, () => _stWord(p, 'ZAP'));
  p.frame(9, 23, angle: -6, () => _stGhost(p));
  p.frame(23.5, 18.5, () => _stEye(p));
  p.frame(15.5, 15.5, angle: 14, () => _stHeart(p));
}

const _stickerInks = [
  Ink('white', 0xF8F6EE),
  Ink('line', 0x16141A),
  Ink('yellow', 0xF2D21E),
  Ink('red', 0xE0322E),
  Ink('blue', 0x2A5AE0),
  Ink('green', 0x2AB86A),
  Ink('pink', 0xFF6AB0),
];
const _stickerCandy = [
  Ink('white', 0xFFF6C8),
  Ink('line', 0x3A1458),
  Ink('yellow', 0xB8F02A),
  Ink('red', 0xFF5A2A),
  Ink('blue', 0x8A4AF0),
  Ink('green', 0x2AD8E8),
  Ink('pink', 0xFF3E9A),
];

final _stickerBomb = _ways(
  'sticker_bomb',
  'Sticker bomb',
  _drawStickerBomb,
  'A heap of our own die-cut stickers, one over the next: a burst with '
      'an exclamation mark, the made-up word ZAP, a little ghost, a '
      'one-eyed face, a heart, a strip of warning stripes. For the chest.',
  const [('', 'primary', _stickerInks), ('candy', 'candy', _stickerCandy)],
);

final _stickerStrip = _ways(
  'sticker_row',
  'Sticker row',
  (p) {
    p.frame(6.5, 14, angle: -6, () => _stGhost(p));
    p.frame(33, 7.5, angle: 8, () => _stWord(p, 'ZUBO'));
    p.frame(15, 9, () => _stBurst(p));
    p.frame(24, 16, () => _stEye(p));
    p.frame(34, 18, () => _stNo(p));
    p.frame(15.5, 19.5, angle: 10, () => _stHeart(p));
  },
  'The stickers in a row across the back, as on a pole: the ghost, the '
      'burst, the heart, the one-eyed face, the word ZUBO, a little '
      'no-naps sign. A back print.',
  const [('', 'primary', _stickerInks), ('candy', 'candy', _stickerCandy)],
  kind: 'back',
);

final _stickerTile = _ways(
  'sticker_tile',
  'Stickers (all-over)',
  (p) {
    for (final oy in const [-32.0, 0.0, 32.0]) {
      for (final ox in const [-32.0, 0.0, 32.0]) {
        p.frame(ox + 7, oy + 7, () => _stBurst(p));
        p.frame(ox + 23, oy + 9, angle: 10, () => _stHeart(p));
        p.frame(ox + 24, oy + 24, () => _stEye(p));
        p.frame(ox + 8, oy + 23, angle: -6, () => _stGhost(p));
        p.frame(ox + 16, oy + 16, () => _stNo(p));
      }
    }
  },
  'The stickers scattered all over. An all-over tile.',
  const [('', 'primary', _stickerInks), ('candy', 'candy', _stickerCandy)],
  kind: 'tile',
);

// ------------------------------------------------------ 4. the tag badge

void _drawTagBadge(Pen p) {
  final line = p.c('line'), white = p.c('white');
  final disc = ellipse(16, 16, 13.5, 13.5);
  _die(p, disc);
  p.fill(disc, p.c('green'));
  p.halftone(disc, (x, y) => (y - 12) / 22, p.c('greenD'), pitch: 2, angle: 0);
  p.fill(ring(16, 16, 12.4, 12.4, p.by(1, .45)), white);
  // The tag: a made-up word slung across, its shadow, an underline in
  // one sweep, paint running from it.
  final tag = font5.text('YOMO');
  final x = 16 - tag.w / 2;
  if (p.hi) {
    p.fill(p.bitsShape(tag, x + .6, 13, angle: -8), white);
  }
  p.fill(p.bitsShape(tag, x, 12.4, angle: -8), line);
  p.fill(strokePath([5.5, 23.5, 13, 22.2, 26.5, 20.5], p.by(.6, .55)), line);
  _drip(p, 9.5, 23, 26, line, fat: .7);
  _drip(p, 21.5, 21.5, 25, line, fat: .7);
  final crown = star(22.5, 7.5, 3, 1.3);
  p.fill(crown, p.c('yellow'));
  p.edge(crown, line, px: p.by(1, 1));
}

final _tagBadge = _ways(
  'tag_badge',
  'YOMO tag sticker',
  _drawTagBadge,
  'A round sticker with a made-up tag, YOMO, slung across it in marker, '
      'underlined in one sweep with paint running, a star over it. No '
      'face on it. For the chest.',
  const [
    (
      '',
      'park green',
      [
        Ink('green', 0x2AB86A),
        Ink('greenD', 0x157A44),
        Ink('line', 0x16141A),
        Ink('white', 0xF8F6EE),
        Ink('yellow', 0xF2D21E),
      ],
    ),
    (
      'grape',
      'grape soda',
      [
        Ink('green', 0x8A4AF0),
        Ink('greenD', 0x4A1E9E),
        Ink('line', 0x16102E),
        Ink('white', 0xF2E86A),
        Ink('yellow', 0xFF3E9A),
      ],
    ),
    (
      'fire',
      'tangerine',
      [
        Ink('green', 0xFF7A1E),
        Ink('greenD', 0xD83A1E),
        Ink('line', 0x1C1A5A),
        Ink('white', 0xF8F6EE),
        Ink('yellow', 0x2AD8E8),
      ],
    ),
  ],
);

// ----------------------------------------------------- 5. the wall cat

/// A one-eyed calico sitting, looking round at us (a 32 x 26 picture,
/// the ground at 25).
void _cat(Pen p) {
  final line = p.c('line'), white = p.c('fur');
  final orange = p.c('orange'), black = p.c('black');
  // Its tail along the wall, in rings.
  final tail = strokePath([23, 23.2, 27.5, 23.8, 31, 22.6], 1.25);
  p.paint(tail, (x, y) => (x / 2).floor().isEven ? orange : black);
  final body = union([
    ellipse(18.5, 18.5, 6.8, 6.5),
    ellipse(13, 17, 4.4, 7),
    rectS(9.6, 19, 14.6, 25),
  ]);
  final head = union([
    ellipse(11.5, 9.6, 5, 4.4),
    poly([7, 8, 7.6, 3.2, 10.8, 6]),
    poly([12.2, 6, 15.4, 3.2, 16, 8]),
  ]);
  final cat = union([body, head]);
  p.paint(cat, (x, y) {
    if (ellipse(20.5, 15, 5, 4)(x, y) || ellipse(9, 6.6, 3.4, 3)(x, y)) {
      return orange;
    }
    if (ellipse(21.5, 20.5, 4.4, 3.6)(x, y) ||
        ellipse(14.6, 6.8, 2.6, 3)(x, y)) {
      return black;
    }
    return white;
  });
  p.edge(union([cat, tail]), line, px: p.by(1, 2));
  // One good eye, one shut for good; a nose, a small mouth.
  p.fill(ellipse(9.5, 10, 1.2, 1.2), p.c('eye'));
  p.fill(ellipse(9.5, 10, p.by(.5, .45), p.by(.5, .9)), line);
  p.fill(capsule(12.6, 10.2, 14.8, 10.2, _thin(p, .35)), line);
  p.fill(rectS(11.1, 11.6, 12.1, 11.6 + p.by(.9, .7)), orange);
  if (p.hi) {
    p.fill(strokePath([10.6, 12.8, 11.6, 13.2, 12.6, 12.8], .2), line);
    p.fill(capsule(12, 20, 12, 24.6, .2), line);
  }
}

/// A concrete wall from [x0] to [x1], its top at [y].
void _wall(Pen p, double x0, double x1, double y, double bottom) {
  p.paint(
    rectS(x0, y, x1, bottom),
    (x, yy) =>
        yy < y + 1 || vnoise(x, yy, .9, 31) > .7 ? p.c('wallD') : p.c('wall'),
  );
}

void _twigs(Pen p, double x, double y) {
  final line = p.c('line'), leaf = p.c('leaf');
  for (final (dx, dy, len) in const [
    (0.0, 0.0, 13.0),
    (-2.5, -5.0, 6.0),
    (2.0, -8.0, 5.0),
  ]) {
    p.fill(
      capsule(
        x + dx,
        y + dy,
        x + dx * 1.6 + (dx == 0 ? 1.5 : 0),
        y + dy - len,
        _thin(p, .3),
      ),
      line,
    );
  }
  for (final (dx, dy) in const [
    (1.5, -13.5),
    (-4.5, -11.0),
    (3.5, -13.0),
    (-1.0, -7.0),
    (2.5, -4.0),
  ]) {
    p.fill(ellipse(x + dx, y + dy, p.by(.8, .7), p.by(.8, .5)), leaf);
  }
}

const _catInks = [
  Ink('fur', 0xF4F2EA),
  Ink('orange', 0xE8862A),
  Ink('black', 0x2E2830),
  Ink('wall', 0x8E8E96),
  Ink('wallD', 0x64646E),
  Ink('line', 0x16141A),
  Ink('eye', 0xF2C81E),
  Ink('leaf', 0x6AA84A),
];
const _catDusk = [
  Ink('fur', 0xFFE8C8),
  Ink('orange', 0xFF5A8A),
  Ink('black', 0x4A2AB0),
  Ink('wall', 0x2A2A6A),
  Ink('wallD', 0x1C1A4A),
  Ink('line', 0x14122E),
  Ink('eye', 0xC8F03A),
  Ink('leaf', 0xFF9A3A),
];
const _catMint = [
  Ink('fur', 0xF8F6EE),
  Ink('orange', 0xFF8A2A),
  Ink('black', 0x1E6A6A),
  Ink('wall', 0x7AE8C4),
  Ink('wallD', 0x4AC8A0),
  Ink('line', 0x1A3A4A),
  Ink('eye', 0xFF3E9A),
  Ink('leaf', 0xF2E03A),
];

final _wallCat = _ways(
  'wall_cat',
  'Wall cat',
  (p) {
    _twigs(p, 26.5, 25);
    _wall(p, 0, 32, 25, 32);
    _cat(p);
  },
  'A one-eyed calico street cat sitting on a concrete wall, looking '
      'round at us, bare twigs behind. Our own drawing of the owner\'s '
      'own photo. For the chest.',
  const [
    ('', 'calico', _catInks),
    ('dusk', 'dusk', _catDusk),
    ('mint', 'mint wall', _catMint),
  ],
);

final _wallCatBack = _ways(
  'wall_cat_long',
  'Wall cat, long wall',
  (p) {
    _twigs(p, 30, 19);
    _twigs(p, 36, 19);
    _wall(p, 0, 40, 19, 24);
    p.frame(1, .2, sx: .74, () => _cat(p));
    // Where it walked.
    for (final (x, y) in const [
      (27.0, 21.0),
      (30.5, 22.2),
      (34.0, 21.0),
      (37.5, 22.2),
    ]) {
      p.fill(ellipse(x, y, .8, .6), p.c('line'));
    }
  },
  'The cat at one end of a long wall, its paw prints along the rest. A '
      'back print.',
  const [('', 'calico', _catInks), ('dusk', 'dusk', _catDusk)],
  kind: 'back',
);

// ---------------------------------------------------- 6. the sprayed oni

void _drawOni(Pen p) {
  final line = p.c('line'), tooth = p.c('tooth');
  // Concrete, streaked where the rain runs down it.
  final slab = rrect(1, 1, 31, 31, 1);
  p.paint(slab, (x, y) {
    if (vnoise(x, y * .16, .8, 4) > .7) return p.c('wallD');
    return hash((x * 1.0).floor(), (y * 1.0).floor(), 3) > .93
        ? p.c('wallD')
        : p.c('wall');
  });
  // A demon's glare in fat spray lines: brows that curl, eyes under
  // them, a broad nose, a grimace full of teeth with two fangs.
  for (final s in const [-1.0, 1.0]) {
    double x(double v) => 16 + s * v;
    p.fill(
      strokePath([
        x(12.5),
        9.5,
        x(7.5),
        6.2,
        x(2.5),
        9.6,
        x(1),
        12.2,
      ], p.by(.9, .95)),
      line,
    );
    p.fill(
      strokePath([x(12), 5.5, x(8), 3.2, x(3.5), 5.4], _thin(p, .45)),
      line,
    );
    p.fill(
      strokePath([x(13.5), 13, x(14.2), 17, x(12), 19.5], _thin(p, .45)),
      line,
    );
    final eye = ellipse(x(6), 12.2, 2.6, 1.3);
    p.fill(eye, p.c('eye'));
    p.edge(eye, line, px: p.by(1, 1));
    p.fill(ellipse(x(5.4), 12.2, .8, .8), line);
    p.fill(
      strokePath([
        x(.6),
        15,
        x(2.8),
        18.4,
        x(1.6),
        20,
        x(.2),
        18.8,
      ], _thin(p, .45)),
      line,
    );
    p.fill(strokePath([x(9.5), 24.5, x(12), 27.5], p.by(.8, .7)), line);
  }
  final mouth = rrect(6.5, 22, 25.5, 27.6, 2);
  p.fill(mouth, line);
  for (var x = 8.1; x < 24; x += 2.3) {
    p.fill(inter(mouth, rectS(x, 23.2, x + 1.5, 26.4)), tooth);
  }
  for (final x in const [9.0, 23.0]) {
    final fang = poly([x - 1.4, 26.6, x, 20.4, x + 1.4, 26.6]);
    p.fill(fang, tooth);
    p.edge(fang, line, px: p.by(1, 1));
  }
  _drip(p, 6.5, 27, 30.2, line, fat: .7);
  _drip(p, 15.5, 27.4, 29.4, line, fat: .6);
  _drip(p, 25.5, 27, 30.6, line, fat: .7);
  _drip(p, 3.5, 12, 16.5, line, fat: .6);
}

final _oni = _ways(
  'oni_spray',
  'Sprayed oni',
  _drawOni,
  'A demon\'s glare sprayed on a streaked concrete slab in fat lines: '
      'curling brows, a broad nose, a grimace full of teeth with two '
      'fangs, paint running. Our own face. For the chest.',
  const [
    (
      '',
      'concrete',
      [
        Ink('wall', 0xB8B4AA),
        Ink('wallD', 0x8E8A82),
        Ink('line', 0x1E1C20),
        Ink('tooth', 0xDEDAD0),
        Ink('eye', 0xDEDAD1),
      ],
    ),
    (
      'ember',
      'ember',
      [
        Ink('wall', 0x221C26),
        Ink('wallD', 0x34283A),
        Ink('line', 0xF0322E),
        Ink('tooth', 0xF8F6EE),
        Ink('eye', 0xF2E03A),
      ],
    ),
    (
      'mint',
      'mint on violet',
      [
        Ink('wall', 0x5A2AC8),
        Ink('wallD', 0x4A1EA8),
        Ink('line', 0x7AF0C8),
        Ink('tooth', 0xFFF6C8),
        Ink('eye', 0xFF3E9A),
      ],
    ),
  ],
);

// ---------------------------------------------------- 7. the night poster

void _drawPoster(Pen p) {
  final white = p.c('white'), yellow = p.c('yellow'), red = p.c('red');
  final panel = rectS(3, 1, 29, 31);
  p.paint(panel, p.linear(0, 14, 0, 31, [p.c('blue'), p.c('blueD')]));
  // A night town along the bottom, its windows lit.
  for (var i = 0; i < 9; i++) {
    final x = 3 + i * 3.0, top = 25.5 - hash(i, 4, 51) * 4;
    p.fill(rectS(x, top, x + 2.6, 31), p.c('blueD'));
    if (hash(i, 6, 53) > .4) {
      p.fill(rectS(x + 1, top + 1, x + 1 + p.by(1, .5), top + 2), yellow);
    }
  }
  // The banner, the headline (a star in its first O), sparkles.
  p.fill(rectS(3, 1, 29, 7.6), red);
  _say(p, 'UP LATE', 16, 2, white);
  final head = font5.text('MOON');
  final hx = (16 - head.w / 2).roundToDouble();
  p.fill(p.bitsShape(head, hx, 9.5), yellow);
  p.fill(rectS(hx + 7, 10.5, hx + 10, 15.5), yellow);
  p.fill(
    p.hi
        ? star(hx + 8.5, 13, 2.1, .9)
        : union([
            rectS(hx + 8, 11.5, hx + 9, 14.5),
            rectS(hx + 7, 12.5, hx + 10, 13.5),
          ]),
    red,
  );
  _say(p, 'SNAX', 16, 18, yellow, font: font5);
  p.sparkle(26.5, 10, 1.7, white);
  p.sparkle(5.5, 17, 1.3, white);
  // A price in a burst.
  final burst = star(22.5, 26, 5.4, 3.9, n: 11);
  p.fill(burst, white);
  p.fill(star(22.5, 26, 4.4, 3.2, n: 11), red);
  _say(p, '88', 22.5, 23.6, white);
  p.edge(panel, white, px: p.by(1, 2));
}

final _poster = _ways(
  'moon_snax',
  'MOON SNAX poster',
  _drawPoster,
  'A loud all-night poster of our own: a banner (UP LATE), a fat '
      'headline with a star in its first O (MOON SNAX, made up), '
      'sparkles, a price in a burst, a night town along the bottom. No '
      'person on it. For the chest.',
  const [
    (
      '',
      'neon blue',
      [
        Ink('blue', 0x1E4AD8),
        Ink('blueD', 0x12288A),
        Ink('red', 0xE0282E),
        Ink('yellow', 0xF8E02A),
        Ink('white', 0xF8F6EE),
      ],
    ),
    (
      'pink',
      'hot pink',
      [
        Ink('blue', 0xFF3E9A),
        Ink('blueD', 0x9E1E8A),
        Ink('red', 0x2440D0),
        Ink('yellow', 0xC8F03A),
        Ink('white', 0xFFF6C8),
      ],
    ),
    (
      'mono',
      'late bus',
      [
        Ink('blue', 0x1C1A22),
        Ink('blueD', 0x0E0C12),
        Ink('red', 0xFF7A1E),
        Ink('yellow', 0x2AD8E8),
        Ink('white', 0xF8F6EE),
      ],
    ),
  ],
);

// -------------------------------------------------------------- a sleeve

final _sleeveSigns = _ways(
  'sleeve_signs',
  'Sleeve: signs down the arm',
  (p) {
    p.frame(6, 6, () => _stNo(p));
    for (var i = 0; i < 3; i++) {
      _fakeSign(p, 3.5, 14.5 + i * 6, 4.5, i * 5 + 1, p.c('mark'));
    }
  },
  'A little no-naps sign at the shoulder, three made-up signs down the '
      'arm under it.',
  const [
    (
      '',
      'street sign',
      [
        Ink('white', 0xF8F6EE),
        Ink('line', 0x16141A),
        Ink('red', 0xE0322E),
        Ink('mark', 0xF4F2EA, 'contrast'),
      ],
    ),
    (
      'pink',
      'pink',
      [
        Ink('white', 0xFFF6C8),
        Ink('line', 0x3A1458),
        Ink('red', 0xFF3E9A),
        Ink('mark', 0x2AD8E8),
      ],
    ),
  ],
  kind: 'sleeve',
  bestOn: const ['white', 'black'],
);
