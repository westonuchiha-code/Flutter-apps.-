/// Owner Art: prints redrawn here, by hand with the pen, after seven of
/// the owner's own pictures (a crayon head with a crown, a stitched skull
/// in profile under a scribble cloud, a marbled paint face, a watercolour
/// confetti, an ink bust in a striped cone hat, a sprayed frowning face
/// and a red marker head on a spring with a ladybug robot on a string).
/// Nothing is sampled or traced from the photos, and the photos are not
/// in the repo: these are our drawings of the owner's ideas.
///
/// Whole pictures, crops and remixes (just the eyes, the teeth, the
/// cloud; mirrored, halftoned, glitched, in two inks), all-over tiles
/// and sleeve hits. Every picture has one colourway near its original
/// and the rest are new (the owner's colour rule).
///
/// A group of its own: ids `owner_*`, catalogue `owner_art`.
library;

import 'dart:math' as m;

import '../design.dart';
import '../pen.dart';

/// One colourway: the id's ending ('' for the first), its name, its inks.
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
      id: end.isEmpty ? 'owner_$id' : 'owner_${id}_$end',
      title: '$title, $name',
      catalog: 'owner_art',
      kind: kind,
      width: switch (kind) {
        'back' => 40,
        'sleeve' => 12,
        _ => 32,
      },
      height: kind == 'back' ? 24 : 32,
      inks: inks,
      bestOn: bestOn,
      notes: 'Owner Art. $notes',
      draw: draw,
    ),
];

final teesOwnerArt = <PrintDesign>[
  ..._crownHead,
  ..._skullFront,
  ..._skullBack,
  ..._skullTone,
  ..._marbleFront,
  ..._marbleBack,
  ..._coneHat,
  ..._sprayFrown,
  ..._blobHead,
  ..._blobBack,
  ..._xEyes,
  ..._xEyesBack,
  ..._teeth,
  ..._cloud,
  ..._ziggurat,
  ..._zigguratGlitch,
  ..._confettiTile,
  ..._xTile,
  ..._teethTile,
  ..._scribbleTile,
  ..._splatTile,
  ..._sleeveDrips,
  ..._sleeveBug,
  ..._sleeveStitch,
  ..._sleeveTag,
];

// ------------------------------------------------------------------ kit

/// A thin line's half width that never falls between the texels.
double _thin(Pen p, [double hi = .32]) => p.by(.52, hi);

/// A lumpy round shape.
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

/// A cross with arms [r] long.
void _cross(Pen p, double cx, double cy, double r, double th, int col) {
  p.fill(capsule(cx - r, cy - r, cx + r, cy + r, th), col);
  p.fill(capsule(cx - r, cy + r, cx + r, cy - r, th), col);
}

/// A tiny x about the texel ([ux], [uy]): five texels, or fine strokes.
void _tick(Pen p, int ux, int uy, int col) {
  if (p.hi) {
    _cross(p, ux + .5, uy + .5, 1.05, .26, col);
    return;
  }
  for (final (dx, dy) in const [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)]) {
    p.cell(ux + dx, uy + dy, col);
  }
}

/// A run of paint down from ([x], [y0]) to a blob at [y1].
void _drip(Pen p, double x, double y0, double y1, int col, {double fat = 1}) {
  p.fill(capsule(x, y0, x, y1, _thin(p, .4)), col);
  p.fill(ellipse(x, y1, .95 * fat, 1.3 * fat), col);
}

/// A loop of line.
Shape _loop(double cx, double cy, double rx, double ry, double th) =>
    diff(ellipse(cx, cy, rx, ry), ellipse(cx, cy, rx - th, ry - th));

/// The scribble cloud: loops of line tumbling along, [w] by [h] about
/// ([cx], [cy]).
void _scribble(
  Pen p,
  double cx,
  double cy,
  double w,
  double h,
  List<int> cols, {
  int n = 8,
  int seed = 1,
}) {
  for (var i = 0; i < n; i++) {
    final t = n == 1 ? .5 : i / (n - 1);
    final x = cx + (t - .5) * w * .78;
    final y = cy + m.sin(i * 2.1 + seed) * h * .16;
    final rx = w * (.13 + .05 * hash(i, seed, 3));
    final ry = h * (.3 + .14 * hash(i, seed, 5));
    p.frame(x, y, angle: -30 + 60 * hash(i, seed, 9), () {
      p.fill(_loop(0, 0, rx, ry, p.by(1.0, .5)), cols[i % cols.length]);
    });
  }
}

/// Runs [draw] nine times, the picture moved by a tile each way: what
/// goes over an edge comes back in at the other.
void _wrapped(Pen p, void Function() draw) {
  for (final oy in const [-32.0, 0.0, 32.0]) {
    for (final ox in const [-32.0, 0.0, 32.0]) {
      p.frame(ox, oy, draw);
    }
  }
}

/// A broken signal: rows of the picture slid sideways in bands.
void _glitch(Pen p, int seed) {
  final s = p.s, w = p.w;
  final row = List<int>.filled(w, 0);
  for (var uy = 0; uy < p.h ~/ s; uy++) {
    final band = uy ~/ 2;
    if (hash(band, seed, 1) < .5) continue;
    final shift = ((hash(band, seed, 2) * 9).floor() - 4) * s;
    if (shift == 0) continue;
    for (var j = 0; j < s; j++) {
      final at = (uy * s + j) * w;
      for (var x = 0; x < w; x++) {
        row[x] = p.buf[at + (x - shift) % w];
      }
      p.buf.setRange(at, at + w, row);
    }
  }
}

const _ink = Ink('line', 0x16141A);
const _bone = Ink('bone', 0xF4F2EA);

// ------------------------------------------------- 1. the crayon crown head

void _drawCrown(Pen p) {
  final line = p.c('line'), fill = p.c('fill');
  final head = _lump(15, 18, 11.5, 11.5, seed: 1.3, amp: .07);
  // Crayon scribbled across the head, then its wobbly outline.
  p.hatch(head, (x, y) => .34 + .3 * vnoise(x, y, .3, 4), fill, period: 2.4);
  p.edge(head, line, px: p.by(1, 3), outside: false);
  // A crown of three blocks, top right.
  for (final (x, tip) in const [(16.0, 3.4), (20.0, 2.0), (24.0, 4.2)]) {
    final spike = poly([x - 1.6, 9.5, x - 1, tip, x + 1.6, tip + .8, x + 2, 9]);
    p.fill(spike, fill);
    p.edge(spike, line, px: p.by(1, 2), outside: false);
  }
  // Two slanted almond eyes, scribbled dark, each struck out.
  for (final (x, y, a) in const [(9.5, 15.0, 24.0), (18.5, 13.5, 16.0)]) {
    p.frame(x, y, angle: a, () => p.fill(ellipse(0, 0, 3.3, 1.9), line));
    _cross(p, x, y, 2.9, p.by(.45, .3), fill);
    _cross(p, x, y, 2.9, p.by(0, .12), line);
  }
  // The nose: a big curling loop, a ringed dot beside it.
  p.fill(
    strokePath([
      14,
      16.5,
      12.6,
      20,
      14.4,
      23,
      17,
      21.6,
      16,
      19.2,
    ], p.by(.6, .5)),
    line,
  );
  p.fill(_loop(21.5, 19.5, 1.7, 1.7, p.by(1, .45)), line);
  // Block teeth in a grid, lower right.
  final mouth = rrect(15.5, 24, 24.5, 28, .6);
  p.fill(mouth, fill);
  p.edge(mouth, line, px: p.by(1, 2), outside: false);
  for (final x in const [18.1, 20.1, 22.1]) {
    p.fill(rectS(x, 24, x + p.by(.9, .5), 28), line);
  }
  p.fill(rectS(15.5, 25.6, 24.5, 25.6 + p.by(.9, .45)), line);
  // The hook and the bar under it.
  p.fill(strokePath([5.5, 27.5, 4, 29, 5.5, 30.5, 8, 30], _thin(p, .4)), line);
  p.fill(rectS(10.1, 29.1, 10.1 + p.by(.9, .7), 32), line);
}

final _crownHead = _ways(
  'crown_head',
  'Crown head',
  _drawCrown,
  'A lumpy head in crayon with struck-out almond eyes, a looping nose, '
      'block teeth and a three-block crown. For the chest.',
  const [
    ('', 'chalk', [Ink('line', 0xF4F2EA, 'contrast'), Ink('fill', 0x8E8E94)]),
    (
      'hot',
      'hot pink and lemon',
      [Ink('line', 0xFF2E88), Ink('fill', 0xF2E03A)],
    ),
    (
      'riso',
      'cobalt and tangerine',
      [Ink('line', 0x2440D0), Ink('fill', 0xFF8A2A)],
    ),
  ],
);

// --------------------------------------------- 2. the stitched skull profile

/// The skull's outline (a 32 x 32 picture, looking right).
Shape _skullShape({bool neck = true}) => union([
  ellipse(14.5, 12, 10, 8.6),
  rrect(15, 14, 25.5, 24.5, 2.5),
  if (neck) poly([6, 16, 16, 22, 12.5, 32, 2, 32]),
]);

/// The skull's markings over its shape: the stitched eye band with its
/// lashes, two runs of paint, the zigzag nose, the barred teeth.
void _skullMarks(Pen p, int line, int bone) {
  p.fill(capsule(11, 11.5, 24.5, 11.5, 1.5), line);
  for (var x = 11.5; x < 24; x += 2.4) {
    p.fill(poly([x, 10.2, x + 1.5, 10.2, x + .75, 7]), line);
  }
  for (var x = 12.1; x < 20; x += 2) {
    p.fill(rectS(x, 10.9, x + p.by(.9, .45), 12.1), bone);
  }
  _tick(p, 22, 11, bone);
  _drip(p, 13.5, 12, 21.5, line);
  _drip(p, 17.5, 12, 17.6, line, fat: .8);
  p.fill(
    strokePath([25.6, 13.4, 27.2, 15, 25.6, 16.4, 27.2, 18], _thin(p, .42)),
    line,
  );
  for (var x = 18.1; x < 25; x += 2) {
    p.fill(rectS(x, 20.2, x + p.by(.9, .8), 24.5), line);
  }
  p.fill(rectS(17.2, 19.6, 25.5, 19.6 + p.by(.9, .45)), line);
}

/// Paint thrown over the bone in four colours.
Tint _splatter(Pen p) {
  final bone = p.c('bone');
  final s1 = p.c('s1'), s2 = p.c('s2'), s3 = p.c('s3'), s4 = p.c('s4');
  return (x, y) {
    if (vnoise(x, y, .5, 3) > .7) return s1;
    if (vnoise(x + 9, y, .55, 5) > .72) return s2;
    if (vnoise(x, y + 7, .6, 8) > .74) return s3;
    if (vnoise(x, y, 1.1, 13) > .8) return s4;
    return bone;
  };
}

void _drawSkull(Pen p) {
  final line = p.c('line'), bone = p.c('bone');
  final head = _skullShape();
  p.paint(head, _splatter(p));
  p.edge(head, line, px: p.by(1, 4));
  if (p.hi) {
    // White dots and a thin gold line in the thick outline.
    final outer = p.maskOf(head);
    p.edge(head, p.c('s4'), px: 1);
    for (var i = 0; i < outer.length; i++) {
      final x = i % p.w, y = i ~/ p.w;
      if (x % 9 == 4 && y % 9 == 4 && p.buf[i] == line) {
        p.fill(ellipse((x + .5) / 4, (y + .5) / 4, .3, .3), bone);
      }
    }
  }
  _skullMarks(p, line, bone);
}

const _skullInks = [
  _bone,
  _ink,
  Ink('s1', 0xD8322E),
  Ink('s2', 0x7A3A9E),
  Ink('s3', 0x2AA6A0),
  Ink('s4', 0xE0B43A),
];
const _skullAcid = [
  Ink('bone', 0xC8F03A),
  Ink('line', 0x141A4A),
  Ink('s1', 0xFF3E9A),
  Ink('s2', 0x2440D0),
  Ink('s3', 0xFF8A2A),
  Ink('s4', 0xF8F6EE),
];
const _skullIce = [
  Ink('bone', 0xD8F4FF),
  Ink('line', 0x3A1A6E),
  Ink('s1', 0x8A6AF0),
  Ink('s2', 0x3AC8E8),
  Ink('s3', 0xFF7AC0),
  Ink('s4', 0x6A3AC8),
];

final _skullFront = _ways(
  'stitch_skull',
  'Stitched skull',
  _drawSkull,
  'A skull in profile with one long stitched eye band, lashes like '
      'spikes, two runs of paint, a zigzag nose and barred teeth, paint '
      'thrown all over the bone. For the chest.',
  const [
    ('', 'paint-splashed', _skullInks),
    ('acid', 'acid lime', _skullAcid),
    ('ice', 'ice and violet', _skullIce),
  ],
);

void _drawSkullBack(Pen p) {
  final line = p.c('line'), bone = p.c('bone');
  // Two skulls nose to nose (one picture and its mirror image), the
  // scribble cloud over the gap, runs of paint below.
  void one() {
    final head = _skullShape(neck: false);
    p.paint(head, _splatter(p));
    p.edge(head, line, px: p.by(1, 3));
    _skullMarks(p, line, bone);
  }

  p.frame(-3.4, 1.6, sx: .78, one);
  p.frame(43.4, 1.6, sx: -.78, sy: .78, one);
  for (final side in const [-1.0, 1.0]) {
    for (var i = 0; i < 3; i++) {
      p.fill(
        _loop(
          20 + side * (1.6 + i * 1.5),
          4.5 + (i.isOdd ? 1.2 : 0),
          2,
          3,
          p.by(1.0, .5),
        ),
        bone,
      );
    }
    _drip(p, 20 + side * 1.5, 14, 19 + side, line, fat: .8);
  }
  _tick(p, 19, 11, p.c('s1'));
  _tick(p, 20, 11, p.c('s1'));
}

final _skullBack = _ways(
  'stitch_skull_twins',
  'Stitched skull twins',
  _drawSkullBack,
  'Two of the stitched skulls nose to nose, mirror images, the scribble '
      'cloud between their brows. A back print, the same either way '
      'round: it also goes on the back of a jacket.',
  const [('', 'paint-splashed', _skullInks), ('acid', 'acid lime', _skullAcid)],
  kind: 'back',
);

void _drawSkullTone(Pen p) {
  final a = p.c('a'), b = p.c('b');
  final head = _skullShape();
  // Two inks only: the head in dots that thin out downwards, a hard
  // shadow of the second ink behind it, the marks knocked out.
  p.halftone(head, (x, y) => 1.02 - y / 40, a, pitch: 2, angle: 0);
  p.edge(head, a, px: p.by(1, 2), outside: false);
  p.dropShadow(b, 1.5, 1.5);
  final keep = p.pixels();
  _skullMarks(p, 1, 2);
  for (var i = 0; i < p.buf.length; i++) {
    if (p.buf[i] == 1) p.buf[i] = b;
    if (p.buf[i] == 2) p.buf[i] = keep[i] == 0 ? 0 : a;
  }
}

final _skullTone = _ways(
  'stitch_skull_dots',
  'Stitched skull in dots',
  _drawSkullTone,
  'The stitched skull put through a halftone screen in two inks: dots '
      'thinning down the head, a hard shadow behind, the marks in the '
      'second ink. For the chest.',
  const [
    ('', 'cyan and magenta', [Ink('a', 0x1EC8E0), Ink('b', 0xE0207A)]),
    ('gold', 'gold and violet', [Ink('a', 0xF2C21E), Ink('b', 0x5A2AC8)]),
  ],
);

// ------------------------------------------------- 3. the marbled paint face

/// The marbled face about the middle [mx]: the same on both sides.
void _marble(
  Pen p,
  double mx,
  Shape face,
  double eyeDx,
  double eyeY,
  double eyeR,
  double gx,
  double gy0,
  double gy1,
) {
  final blue = p.c('blue'), teal = p.c('teal'), cream = p.c('cream');
  final yellow = p.c('yellow'), line = p.c('line'), white = p.c('white');
  // Thick paint combed into bands.
  p.paint(face, (x, y) {
    final ax = (x - mx).abs();
    final v = m.sin(ax * .8 + y * .38 + vnoise(ax, y, .3, 7) * 6);
    return v > .5 ? blue : (v < -.62 ? teal : cream);
  });
  // Two big round eyes, paint swirled into them.
  for (final side in const [-1.0, 1.0]) {
    final ex = mx + side * eyeDx;
    final eye = ellipse(ex, eyeY, eyeR, eyeR);
    p.paint(eye, (x, y) {
      final dx = (x - ex) * side, dy = y - eyeY;
      final r = m.sqrt(dx * dx + dy * dy);
      if (r < eyeR * .24) return line;
      final t = r * (2.2 / eyeR) * 1.6 + m.atan2(dy, dx) / (2 * m.pi);
      return (t - t.floor()) < .5 ? blue : white;
    });
    p.edge(eye, line, px: p.by(1, 3));
  }
  // The mouth: a yellow grille, a lattice over it.
  final grille = rrect(mx - gx, gy0, mx + gx, gy1, 1.4);
  p.fill(grille, yellow);
  for (var x = 2.5; x < gx - 1; x += 3) {
    for (final side in const [-1.0, 1.0]) {
      p.fill(
        inter(grille, rectS(mx + side * x - .5, gy0, mx + side * x + .5, gy1)),
        teal,
      );
    }
  }
  final gm = (gy0 + gy1) / 2;
  p.fill(inter(grille, rectS(mx - gx, gm - .5, mx + gx, gm + .5)), teal);
  p.edge(grille, line, px: p.by(1, 2));
}

const _marbleInks = [
  Ink('blue', 0x1E3FC0),
  Ink('teal', 0x1FA79A),
  Ink('cream', 0xF2E6C4),
  Ink('yellow', 0xF2C81E),
  Ink('line', 0x15141C),
  Ink('white', 0xF8F6EE),
];
const _marbleSherbet = [
  Ink('blue', 0xFF3E9A),
  Ink('teal', 0xFF8A2A),
  Ink('cream', 0xBFF2D8),
  Ink('yellow', 0xB9A2F2),
  Ink('line', 0x3A1448),
  Ink('white', 0xFFF6C8),
];
const _marbleToxic = [
  Ink('blue', 0x6A2AD8),
  Ink('teal', 0x16141A),
  Ink('cream', 0xB8F02A),
  Ink('yellow', 0xFF5A2A),
  Ink('line', 0x16141C),
  Ink('white', 0xE8FFB0),
];

final _marbleFront = _ways(
  'marble_face',
  'Marbled face',
  (p) => _marble(
    p,
    16,
    _lump(16, 16.5, 14, 14, seed: m.pi / 2, amp: 0),
    6.6,
    11.5,
    5.2,
    7.5,
    21.5,
    28,
  ),
  'A face of thick combed paint: two big swirled eyes ringed in black '
      'and a yellow grille for a mouth. The same on both sides. For the '
      'chest.',
  const [
    ('', 'cobalt and teal', _marbleInks),
    ('sherbet', 'sherbet', _marbleSherbet),
    ('toxic', 'toxic lime', _marbleToxic),
  ],
);

final _marbleBack = _ways(
  'marble_stare',
  'Marbled stare',
  (p) =>
      _marble(p, 20, rrect(1, 1, 39, 23, 6), 10.5, 9.5, 7.2, 6.5, 17.5, 22.5),
  'The marbled face cut down to its eyes and its grille, wide. A back '
      'print, the same either way round: it also goes on the back of a '
      'jacket.',
  const [
    ('', 'cobalt and teal', _marbleInks),
    ('sherbet', 'sherbet', _marbleSherbet),
  ],
  kind: 'back',
);

// ----------------------------------------------------- 4. the cone hat bust

void _drawCone(Pen p) {
  final line = p.c('line'), face = p.c('face'), dark = p.c('faceD');
  final hatA = p.c('hatA'), hatB = p.c('hatB');
  // A wash of colour behind, blots in it.
  final ground = _lump(16, 18.5, 14.5, 13, seed: .4, amp: .06);
  p.paint(
    ground,
    (x, y) => vnoise(x, y, .4, 21) > .68 ? p.c('blot') : p.c('ground'),
  );
  // Shoulders, the head, big ears.
  final bust = poly([6, 32, 9.5, 27.5, 22.5, 27.5, 26, 32]);
  final head = union([
    ellipse(16, 19.5, 6.2, 7.6),
    ellipse(9.6, 19.5, 1.9, 2.8),
    ellipse(22.4, 19.5, 1.9, 2.8),
  ]);
  p.fill(bust, dark);
  p.edge(bust, line, px: p.by(1, 2), outside: false);
  p.paint(head, (x, y) => x > 18.5 && y > 16 ? dark : face);
  p.edge(head, line, px: p.by(1, 2));
  // The cone hat in stripes, its brim, ink hatched down one side.
  final cone = poly([16, 1, 23.5, 12, 8.5, 12]);
  p.paint(cone, (x, y) => ((y - 1) / 2.2).floor().isEven ? hatA : hatB);
  p.hatch(
    inter(cone, (x, y) => x > 17),
    (x, y) => .3,
    line,
    period: p.by(3, 1.6),
    angle: 60,
  );
  p.edge(cone, line, px: p.by(1, 2));
  final brim = capsule(6.5, 12.6, 25.5, 12.6, 1.1);
  p.fill(brim, hatA);
  p.edge(brim, line, px: p.by(1, 2));
  // Heavy angled brows, tiny struck-out eyes.
  p.fill(poly([10.4, 15.4, 15.2, 16.9, 15.2, 18.1, 10.4, 16.8]), line);
  p.fill(poly([21.6, 15.4, 16.8, 16.9, 16.8, 18.1, 21.6, 16.8]), line);
  _tick(p, 12, 19, line);
  _tick(p, 19, 19, line);
  // A long nose, freckles, parted lips.
  p.fill(rectS(15.6, 18.4, 15.6 + p.by(.9, .5), 23), line);
  p.fill(rectS(15.6, 22.3, 17.6, 22.3 + p.by(.8, .5)), line);
  for (final (x, y) in const [
    (11, 22),
    (13, 23),
    (19, 22),
    (21, 23),
    (12, 24),
  ]) {
    p.fill(ellipse(x + .5, y + .5, p.by(.5, .3), p.by(.5, .3)), dark);
  }
  p.fill(rectS(13.6, 24.6, 15.6, 24.6 + p.by(.9, .6)), line);
  p.fill(rectS(16.6, 24.6, 18.6, 24.6 + p.by(.9, .6)), line);
}

final _coneHat = _ways(
  'cone_hat',
  'Cone hat',
  _drawCone,
  'A bust in ink and wash: big ears, heavy brows, struck-out eyes, a '
      'long nose and freckles under a striped cone hat. For the chest.',
  const [
    (
      '',
      'moss and ochre',
      [
        Ink('face', 0xA0948A),
        Ink('faceD', 0x6E645E),
        Ink('hatA', 0x4E8C4A),
        Ink('hatB', 0xD9A23A),
        Ink('ground', 0xF2D23A),
        Ink('blot', 0xE8782A),
        Ink('line', 0x1C1A1E),
      ],
    ),
    (
      'pop',
      'party pop',
      [
        Ink('face', 0xC8B4FA),
        Ink('faceD', 0x7C5AD8),
        Ink('hatA', 0xFF3E9A),
        Ink('hatB', 0x3AD8F0),
        Ink('ground', 0x2440D0),
        Ink('blot', 0x16B8A6),
        Ink('line', 0x14122E),
      ],
    ),
    (
      'melon',
      'melon',
      [
        Ink('face', 0xFFE0B8),
        Ink('faceD', 0xF08A5A),
        Ink('hatA', 0x16A66A),
        Ink('hatB', 0xF8F6EE),
        Ink('ground', 0xFF6A7A),
        Ink('blot', 0xC8F03A),
        Ink('line', 0x3A1228),
      ],
    ),
  ],
);

// -------------------------------------------------- 5. the sprayed frown

void _drawSpray(Pen p) {
  final line = p.c('line'), grit = p.c('grit');
  // A haze of spray behind.
  p.halftone(
    ellipse(16, 14.5, 15, 14),
    (x, y) {
      final dx = (x - 16) / 15, dy = (y - 14.5) / 14;
      return 1.15 - 1.25 * (dx * dx + dy * dy);
    },
    p.c('haze'),
    pitch: 2,
    angle: 0,
  );
  // The cap of a brow in one stroke, hair ticks over it.
  p.fill(
    strokePath([5.5, 9.5, 10, 7.2, 18, 6.4, 26.5, 8.2], p.by(.9, 1)),
    line,
  );
  for (final (x, y) in const [
    (11.5, 2.5),
    (15.5, 1.5),
    (19.5, 2.5),
    (23.5, 3.5),
  ]) {
    p.fill(capsule(x, y, x - .6, y + 2.4, _thin(p, .35)), line);
  }
  // Struck-out eyes in sprayed blots.
  for (final x in const [10.5, 21.5]) {
    p.halftone(ellipse(x, 13.5, 4, 4), (_, _) => .5, grit, pitch: 2, angle: 0);
    _cross(p, x, 13.5, 2.3, p.by(.62, .6), line);
    _drip(p, x, 15, x < 16 ? 27.5 : 23.5, line, fat: .7);
  }
  // A w for a nose; the frown and what ran off its ends.
  p.fill(
    strokePath([
      13.5,
      16.5,
      14.6,
      18.6,
      16,
      17,
      17.4,
      18.6,
      18.5,
      16.5,
    ], _thin(p, .4)),
    line,
  );
  p.fill(
    strokePath([
      7.5,
      26,
      11,
      22.6,
      16,
      21.6,
      21,
      22.6,
      24.5,
      26,
    ], p.by(.8, .85)),
    line,
  );
  _drip(p, 24.5, 26, 31, line, fat: .6);
  // A scrape of another colour; grit.
  p.fill(rectS(24, 17.2, 29, 18.8), p.c('scrape'));
  for (var i = 0; i < 16; i++) {
    final x = (hash(i, 3, 41) * 30).floor() + 1,
        y = (hash(i, 5, 43) * 30).floor() + 1;
    p.fill(ellipse(x + .5, y + .5, p.by(.5, .35), p.by(.5, .35)), grit);
  }
}

final _sprayFrown = _ways(
  'spray_frown',
  'Sprayed frown',
  _drawSpray,
  'A face in brush and spray paint: a cap of a brow, struck-out eyes in '
      'sprayed blots, a w for a nose and a wide frown, paint running '
      'down, over a haze of spray dots. For the chest.',
  const [
    (
      '',
      'black on yellow',
      [
        Ink('haze', 0xF2DC3A),
        Ink('line', 0x16141A),
        Ink('grit', 0x8A8A90),
        Ink('scrape', 0x3A6AD8),
      ],
    ),
    (
      'gum',
      'cobalt on bubblegum',
      [
        Ink('haze', 0xFF7AC0),
        Ink('line', 0x1C2FB0),
        Ink('grit', 0xB9A2F2),
        Ink('scrape', 0xF2E03A),
      ],
    ),
    (
      'mint',
      'plum on mint',
      [
        Ink('haze', 0x7AE8C4),
        Ink('line', 0x4A1458),
        Ink('grit', 0xFF8A2A),
        Ink('scrape', 0xFF3E6A),
      ],
    ),
  ],
);

// ---------------------------------------- 6. the blob head and the ladybug

/// Eyes like steps cut downwards under bar brows, about ([cx], [cy]),
/// [k] texels a step.
void _stepEye(Pen p, double cx, double cy, double k, int line, int white) {
  p.fill(rectS(cx - 2.5 * k, cy - 1.2 * k, cx + 2.5 * k, cy), line);
  for (var i = 0; i < 3; i++) {
    final half = (2 - i * .75) * k;
    p.fill(
      rectS(cx - half, cy + (.2 + i) * k, cx + half, cy + (1.2 + i) * k),
      i == 2 ? line : white,
    );
  }
}

/// The blob head (a 32 x 32 picture): a spring on a stalk on top.
void _blob(Pen p) {
  final red = p.c('red'), dark = p.c('redD'), line = p.c('line');
  final white = p.c('white');
  final head = _lump(16, 20, 11.5, 10, seed: 2.2, amp: .06);
  p.paint(
    head,
    (x, y) =>
        (x - 12) * (x - 12) / 150 + (y - 16) * (y - 16) / 110 > 1 ? dark : red,
  );
  p.edge(head, line, px: p.by(1, 4));
  // The spring.
  p.fill(rectS(15.6, 5.5, 15.6 + p.by(.9, .8), 10), line);
  for (final (y, rx) in const [(5.5, 3.4), (3.6, 2.8), (1.8, 2.2)]) {
    p.fill(_loop(16, y, rx, 1.3, p.by(1.0, .5)), line);
  }
  // Drops along the brow.
  for (var x = 9; x <= 23; x += 2) {
    p.fill(ellipse(x + .5, 13.5, p.by(.5, .4), p.by(.5, .55)), white);
  }
  _stepEye(p, 11.5, 17, 1, line, white);
  _stepEye(p, 20.5, 17, 1, line, white);
  // The nose: a line with a foot, two blocks under it.
  p.fill(rectS(15.6, 17, 15.6 + p.by(.9, .7), 22.4), line);
  p.fill(rectS(15.6, 21.6, 18, 21.6 + p.by(.9, .7)), line);
  p.fill(rectS(14.1, 23.6, 15.2, 24.8), dark);
  p.fill(rectS(17.1, 23.6, 18.2, 24.8), dark);
  // A row of teeth.
  p.fill(rectS(10.5, 26, 21.5, 28), line);
  for (var x = 11.1; x < 21; x += 2) {
    p.fill(rectS(x, 26.4, x + p.by(.9, .9), 27.6), white);
  }
}

/// The ladybug robot about ([cx], [cy]): a spotted shell, feelers.
void _ladybug(Pen p, double cx, double cy) {
  final line = p.c('line'), grey = p.c('grey'), red = p.c('red');
  p.fill(capsule(cx - 1.5, cy - 2, cx - 2.6, cy - 4.2, _thin(p, .35)), line);
  p.fill(capsule(cx + 1.5, cy - 2, cx + 2.6, cy - 4.2, _thin(p, .35)), line);
  final body = ellipse(cx, cy, 3.6, 2.8);
  p.paint(body, (x, y) => y < cy - .6 ? grey : red);
  p.edge(body, line, px: p.by(1, 2));
  p.fill(rectS(cx - .5, cy - .6, cx + .5, cy + 2.8), line);
  for (final (dx, dy) in const [
    (-2.0, .6),
    (2.0, .6),
    (-1.6, 1.9),
    (1.6, 1.9),
  ]) {
    p.fill(ellipse(cx + dx, cy + dy, p.by(.5, .45), p.by(.5, .45)), line);
  }
}

const _blobInks = [
  Ink('red', 0xD8262E),
  Ink('redD', 0x8E1420),
  _ink,
  Ink('white', 0xF4F2EA),
  Ink('grey', 0x9A9AA2),
];
const _blobTeal = [
  Ink('red', 0x14B8A6),
  Ink('redD', 0x0C6E78),
  Ink('line', 0x1A1238),
  Ink('white', 0xF2E86A),
  Ink('grey', 0xFF9AC8),
];
const _blobGrape = [
  Ink('red', 0x8A4AF0),
  Ink('redD', 0x4A1E9E),
  Ink('line', 0x18102E),
  Ink('white', 0xB8F8D8),
  Ink('grey', 0xFFB03A),
];

final _blobHead = _ways(
  'spring_head',
  'Spring head',
  _blob,
  'A blob of a head in marker with a thick outline: eyes like steps cut '
      'downwards under bar brows, drops along the brow, a row of teeth, '
      'a spring on a stalk on top. For the chest.',
  const [
    ('', 'marker red', _blobInks),
    ('teal', 'teal and lemon', _blobTeal),
    ('grape', 'grape and mint', _blobGrape),
  ],
);

void _drawBlobBack(Pen p) {
  p.frame(.5, .4, sx: .72, () => _blob(p));
  // The string wanders off across the back to its pet.
  p.fill(
    strokePath([
      17.5,
      16,
      21,
      20.5,
      24.5,
      15,
      27,
      8,
      30.5,
      6,
      33,
      10,
      31,
      14.5,
      34,
      16.5,
    ], _thin(p, .4)),
    p.c('line'),
  );
  _ladybug(p, 35, 19.5);
}

final _blobBack = _ways(
  'spring_head_pet',
  'Spring head and its pet',
  _drawBlobBack,
  'The spring head with its string wandering off across the back to a '
      'little ladybug robot. A back print.',
  const [('', 'marker red', _blobInks), ('teal', 'teal and lemon', _blobTeal)],
  kind: 'back',
);

// -------------------------------------------------------------- the remixes

/// Two struck-out eyes about the middle [mx], [gap] apart, [r] big.
void _eyesPair(Pen p, double mx, double y, double gap, double r, double run) {
  final line = p.c('line'), blot = p.c('blot');
  for (final side in const [-1.0, 1.0]) {
    final x = mx + side * gap;
    p.halftone(
      ellipse(x, y, r * 1.5, r * 1.5),
      (_, _) => .55,
      blot,
      pitch: 2,
      angle: 0,
    );
    _cross(p, x, y, r, r * .22, line);
    _drip(p, x, y + r * .4, y + r + run, line);
    _drip(p, x + side * r * .8, y + r * .8, y + r + run * .45, line, fat: .7);
  }
}

const _eyesWays = <_Way>[
  ('', 'black on yellow', [Ink('line', 0x16141A), Ink('blot', 0xF2DC3A)]),
  ('duo', 'magenta on cyan', [Ink('line', 0xE0207A), Ink('blot', 0x1EC8E0)]),
  (
    'ember',
    'lemon on tangerine',
    [Ink('line', 0xF8F06A), Ink('blot', 0xFF6A1E)],
  ),
];

final _xEyes = _ways(
  'x_eyes',
  'X eyes',
  (p) => _eyesPair(p, 16, 11.5, 7.5, 5.2, 13),
  'Just the eyes of the sprayed face: two big crosses in blots of spray '
      'dots, paint running down. The same on both sides. For the chest.',
  _eyesWays,
);

final _xEyesBack = _ways(
  'x_eyes_wide',
  'X eyes, wide',
  (p) {
    _eyesPair(p, 20, 8.5, 10, 5, 8.5);
    final line = p.c('line');
    // The frown under them.
    for (final side in const [-1.0, 1.0]) {
      p.fill(
        strokePath([
          20,
          17.6,
          20 + side * 4,
          18.2,
          20 + side * 7,
          21,
        ], p.by(.8, .8)),
        line,
      );
    }
  },
  'The struck-out eyes and the frown, wide. A back print, the same '
      'either way round: it also goes on the back of a jacket.',
  [_eyesWays[0], _eyesWays[1]],
  kind: 'back',
);

/// A band of barred teeth from [x0] to [x1], [y0] down to [y1]: bars
/// two texels apart with little crosses between, a line along the gum.
void _teethBand(
  Pen p,
  double x0,
  double x1,
  double y0,
  double y1, {
  bool up = false,
}) {
  final line = p.c('line'), bone = p.c('bone'), gum = p.c('gum');
  p.fill(rectS(x0, y0, x1, y1), bone);
  for (var x = x0 + .1; x < x1; x += 2) {
    p.fill(rectS(x, y0, x + p.by(.9, .9), y1), line);
  }
  final gy = up ? y1 : y0 - 1;
  p.fill(rectS(x0, gy, x1, gy + 1), line);
  p.fill(rectS(x0, up ? y1 + 1 : y0 - 1.6, x1, up ? y1 + 1.6 : y0 - 1), gum);
  if (p.hi) {
    for (var x = x0 + 1.5; x < x1; x += 4) {
      _cross(p, x, (y0 + y1) / 2, .32, .12, line);
    }
  }
}

final _teeth = _ways(
  'bar_teeth',
  'Barred grin',
  (p) {
    // Two rows that meet, the lower the upper's mirror image; a zigzag
    // of nose over them, crosses at the corners.
    _teethBand(p, 3, 29, 12.5, 18);
    _teethBand(p, 3, 29, 19, 24.5, up: true);
    final line = p.c('line');
    p.fill(strokePath([13, 4, 16, 7, 19, 4, 16, 9.5], p.by(.7, .6)), line);
    for (final x in const [5, 26]) {
      _tick(p, x, 7, p.c('gum'));
      _tick(p, x, 28, p.c('gum'));
    }
  },
  'Just the teeth of the stitched skull, as a grin across the chest: '
      'two rows of bars that meet, a zigzag of nose over them.',
  const [
    ('', 'bone and gold', [_bone, _ink, Ink('gum', 0xE0B43A)]),
    (
      'candy',
      'candy',
      [Ink('bone', 0xFF9AD0), Ink('line', 0x2A1ED0), Ink('gum', 0xB8F02A)],
    ),
    (
      'rust',
      'ember',
      [Ink('bone', 0xFFC83A), Ink('line', 0x7A1420), Ink('gum', 0xFF5A2A)],
    ),
  ],
);

final _cloud = _ways(
  'scribble_cloud',
  'Scribble cloud',
  (p) {
    final cols = [p.c('a'), p.c('b'), p.c('c')];
    _scribble(p, 16, 10, 30, 13, cols, n: 9, seed: 2);
    _scribble(p, 16, 13.5, 24, 9, cols.reversed.toList(), n: 6, seed: 7);
    // It rains crosses and runs of paint.
    _drip(p, 9.5, 18, 26, cols[0], fat: .8);
    _drip(p, 22.5, 19, 29, cols[1], fat: .8);
    _tick(p, 15, 23, cols[2]);
    _tick(p, 27, 23, cols[0]);
    _tick(p, 5, 28, cols[1]);
  },
  'Just the scribble cloud from over the skull: loops of line tumbling '
      'along, raining crosses and runs of paint. For the chest.',
  const [
    (
      '',
      'chalk',
      [
        Ink('a', 0xF4F2EA, 'contrast'),
        Ink('b', 0xDAD6CA, 'contrast'),
        Ink('c', 0xE0B43A),
      ],
    ),
    (
      'neon',
      'neon loops',
      [Ink('a', 0xFF3E9A), Ink('b', 0x2AD8E8), Ink('c', 0xF2E03A)],
    ),
  ],
);

void _drawZiggurat(Pen p) {
  final line = p.c('line'), white = p.c('white');
  final panel = rrect(2, 4, 30, 28, 3);
  p.fill(panel, p.c('red'));
  p.edge(panel, line, px: p.by(1, 3));
  for (var x = 5; x <= 27; x += 2) {
    p.fill(ellipse(x + .5, 7.5, p.by(.5, .4), p.by(.5, .6)), white);
  }
  _stepEye(p, 9.5, 13.5, 2.3, line, white);
  _stepEye(p, 22.5, 13.5, 2.3, line, white);
  p.fill(rectS(8, 23.4, 24, 25.6), line);
  for (var x = 9.1; x < 23; x += 2) {
    p.fill(rectS(x, 23.8, x + p.by(.9, .9), 25.2), white);
  }
}

const _zigWays = <_Way>[
  ('', 'marker red', [Ink('red', 0xD8262E), _ink, Ink('white', 0xF4F2EA)]),
  (
    'volt',
    'volt',
    [Ink('red', 0xC8F03A), Ink('line', 0x2A1ED0), Ink('white', 0xFF3E9A)],
  ),
];

final _ziggurat = _ways(
  'step_eyes',
  'Step eyes',
  _drawZiggurat,
  'Just the eyes of the spring head, big, on a block of colour: steps '
      'cut downwards under bar brows, the drops above, the teeth below. '
      'For the chest.',
  _zigWays,
);

final _zigguratGlitch = _ways(
  'step_eyes_glitch',
  'Step eyes, bad signal',
  (p) {
    _drawZiggurat(p);
    _glitch(p, 5);
  },
  'The step eyes through a broken signal: rows of the picture slid '
      'sideways in bands. For the chest.',
  const [
    (
      '',
      'ultraviolet',
      [Ink('red', 0x5A2AC8), Ink('line', 0x12102A), Ink('white', 0x3AF0D8)],
    ),
    (
      'tape',
      'tape orange',
      [Ink('red', 0xFF7A1E), Ink('line', 0x1A1238), Ink('white', 0xF8F6EE)],
    ),
  ],
);

// ----------------------------------------------------------- all-over tiles

void _drawConfetti(Pen p) {
  final cols = [p.c('a'), p.c('b'), p.c('c'), p.c('d')];
  _wrapped(p, () {
    // Dabs and short strokes of a loaded brush, every which way.
    for (var i = 0; i < 44; i++) {
      final x = (i % 7) * 4.6 + hash(i, 1, 61) * 3.4;
      final y = (i ~/ 7) * 4.6 + hash(i, 2, 67) * 3.4;
      final a = hash(i, 3, 71) * m.pi, len = .3 + hash(i, 4, 73) * 1.5;
      final col = cols[(i * 5 + (hash(i, 6, 79) * 2).floor()) % 4];
      p.fill(
        capsule(
          x - m.cos(a) * len,
          y - m.sin(a) * len,
          x + m.cos(a) * len,
          y + m.sin(a) * len,
          .62 + hash(i, 5, 83) * .3,
        ),
        col,
      );
    }
    // A few runs.
    p.fill(capsule(7.5, 9, 7.5, 13, _thin(p, .3)), cols[1]);
    p.fill(capsule(24.5, 22, 24.5, 27, _thin(p, .3)), cols[1]);
  });
}

final _confettiTile = _ways(
  'confetti',
  'Confetti (all-over)',
  _drawConfetti,
  'Dabs and short strokes of a loaded brush in four colours, every '
      'which way, a run of paint here and there. An all-over tile.',
  const [
    (
      '',
      'watercolour',
      [
        Ink('a', 0xF27A5A),
        Ink('b', 0xC8328A),
        Ink('c', 0xE0A82A),
        Ink('d', 0x2A9A9A),
      ],
    ),
    (
      'rave',
      'rave',
      [
        Ink('a', 0xB8F02A),
        Ink('b', 0x2AD8F0),
        Ink('c', 0xFF3E9A),
        Ink('d', 0xF8F6EE),
      ],
    ),
    (
      'own',
      'in the garment\'s colours',
      [
        Ink('a', 0xFF8A2A, 'accent'),
        Ink('b', 0x5A2AC8, 'under'),
        Ink('c', 0xF4F2EA, 'cloth_light'),
        Ink('d', 0x23232C, 'cloth_dark'),
      ],
    ),
  ],
  kind: 'tile',
);

final _xTile = _ways(
  'x_eyes_tile',
  'X eyes (all-over)',
  (p) {
    final line = p.c('line'), dot = p.c('dot');
    _wrapped(p, () {
      for (final (x, y) in const [(8.0, 8.0), (24.0, 24.0)]) {
        for (final side in const [-1.0, 1.0]) {
          _cross(p, x + side * 3.5, y, 2.3, p.by(.5, .6), line);
          p.fill(
            capsule(
              x + side * 3.5,
              y + 1.5,
              x + side * 3.5,
              y + 6,
              _thin(p, .45),
            ),
            line,
          );
        }
        p.fill(rectS(x - 3, y + 8.1, x + 3, y + 9.9), dot);
      }
      for (final (x, y) in const [(24, 5), (8, 21), (20, 12), (4, 28)]) {
        _tick(p, x, y, dot);
      }
    });
  },
  'Pairs of struck-out eyes, a run of paint from each, a dash of a '
      'mouth; little crosses between. An all-over tile.',
  const [
    (
      '',
      'chalk and gold',
      [Ink('line', 0xF4F2EA, 'contrast'), Ink('dot', 0xE0B43A, 'accent')],
    ),
  ],
  kind: 'tile',
);

final _teethTile = _ways(
  'bar_teeth_tile',
  'Barred teeth (all-over)',
  (p) {
    _wrapped(p, () {
      _teethBand(p, 0, 32, 5, 10);
      _teethBand(p, 0, 32, 20, 25, up: true);
    });
    final line = p.c('line');
    _wrapped(p, () {
      for (var x = 2.0; x < 32; x += 8) {
        for (final (dx, y) in const [(0.0, 15.5), (4.0, 31.5)]) {
          p.fill(
            poly([
              x + dx,
              y,
              x + dx + 2,
              y - 2.1,
              x + dx + 4,
              y,
              x + dx + 2,
              y + 2.1,
            ]),
            line,
          );
        }
      }
    });
  },
  'Rows of barred teeth round the body, biting down and biting up by '
      'turns, a row of diamonds between. An all-over tile.',
  const [
    (
      '',
      'bone and gold',
      [_bone, Ink('line', 0x16141A, 'under'), Ink('gum', 0xE0B43A, 'accent')],
    ),
  ],
  kind: 'tile',
);

final _scribbleTile = _ways(
  'scribble_tile',
  'Scribble loops (all-over)',
  (p) {
    final a = p.c('a'), b = p.c('b');
    _wrapped(p, () {
      _scribble(p, 10, 8, 22, 11, [a], n: 6, seed: 3);
      _scribble(p, 26, 24, 22, 11, [a, b], n: 6, seed: 8);
      _scribble(p, 27, 8, 9, 8, [b], n: 3, seed: 5);
      _scribble(p, 9, 24, 9, 8, [b, a], n: 3, seed: 6);
    });
  },
  'The scribble cloud over and over: loops of line tumbling along in '
      'two rows. An all-over tile.',
  const [
    (
      '',
      'chalk and pink',
      [Ink('a', 0xF4F2EA, 'contrast'), Ink('b', 0xFF3E9A, 'accent')],
    ),
  ],
  kind: 'tile',
);

final _splatTile = _ways(
  'splatter',
  'Paint splatter (all-over)',
  (p) {
    final cols = [p.c('s1'), p.c('s2'), p.c('s3'), p.c('s4')];
    _wrapped(p, () {
      for (var i = 0; i < 26; i++) {
        final x = hash(i, 11, 91) * 32, y = hash(i, 12, 93) * 32;
        final r = .7 + hash(i, 13, 95) * 2.2;
        final col = cols[i % 4];
        p.fill(_lump(x, y, r * 1.15, r * .8, seed: i * 1.7, amp: .13), col);
        // What flew off it.
        for (var k = 0; k < 3; k++) {
          final a = hash(i, k, 97) * 2 * m.pi, d = r + 1 + hash(i, k, 99) * 2;
          p.fill(ellipse(x + m.cos(a) * d, y + m.sin(a) * d, .5, .5), col);
        }
      }
      for (var i = 0; i < 9; i++) {
        _tick(
          p,
          (hash(i, 21, 101) * 32).floor(),
          (hash(i, 22, 103) * 32).floor(),
          p.c('line'),
        );
      }
    });
  },
  'The paint thrown over the skull, on its own: blots in four colours '
      'and what flew off them, little crosses among them. An all-over '
      'tile.',
  const [
    (
      '',
      'paint-splashed',
      [
        Ink('s1', 0xD8322E),
        Ink('s2', 0x7A3A9E),
        Ink('s3', 0x2AA6A0),
        Ink('s4', 0xE0B43A),
        Ink('line', 0xF4F2EA, 'contrast'),
      ],
    ),
    (
      'acid',
      'acid',
      [
        Ink('s1', 0xFF3E9A),
        Ink('s2', 0x2440D0),
        Ink('s3', 0xC8F03A),
        Ink('s4', 0xFF8A2A),
        Ink('line', 0xF4F2EA, 'contrast'),
      ],
    ),
  ],
  kind: 'tile',
);

// ------------------------------------------------------------- sleeve hits

final _sleeveDrips = _ways(
  'sleeve_drips',
  'Sleeve: stitched band and drips',
  (p) {
    final line = p.c('line'), bone = p.c('bone');
    p.fill(rectS(0, 4, 12, 7), line);
    for (var x = .6; x < 12; x += 2.4) {
      p.fill(poly([x, 4, x + 1.5, 4, x + .75, 1]), line);
    }
    for (var x = 1.1; x < 11; x += 2) {
      p.fill(rectS(x, 4.9, x + p.by(.9, .45), 6.1), bone);
    }
    _drip(p, 2.5, 7, 17.5, line);
    _drip(p, 6.5, 7, 27.5, line, fat: 1.1);
    _drip(p, 9.5, 7, 12.5, line, fat: .8);
    _tick(p, 9, 20, p.c('gold'));
    _tick(p, 3, 25, p.c('gold'));
  },
  'The skull\'s stitched eye band round the top of the sleeve, its '
      'lashes above, three runs of paint down the arm.',
  const [
    (
      '',
      'bone and gold',
      [_bone, Ink('line', 0x16141A, 'contrast'), Ink('gold', 0xE0B43A)],
    ),
    (
      'pink',
      'hot pink',
      [Ink('bone', 0xF2E03A), Ink('line', 0xFF2E88), Ink('gold', 0x2AD8E8)],
    ),
  ],
  kind: 'sleeve',
  bestOn: const ['white', 'black'],
);

final _sleeveBug = _ways(
  'sleeve_ladybug',
  'Sleeve: ladybug robot on a string',
  (p) {
    final line = p.c('line');
    for (final (y, rx) in const [(4.6, 3.2), (3.0, 2.6), (1.5, 2.0)]) {
      p.fill(_loop(6, y, rx, 1.2, p.by(1.0, .45)), line);
    }
    p.fill(
      strokePath([
        6,
        5.5,
        6,
        8,
        3.5,
        10.5,
        8.5,
        13.5,
        3.5,
        16.5,
        8.5,
        19.5,
        6,
        22,
        6,
        23.5,
      ], _thin(p, .38)),
      line,
    );
    _ladybug(p, 6, 27.5);
  },
  'The spring at the shoulder, its string wandering down the arm to the '
      'ladybug robot at the cuff.',
  const [
    (
      '',
      'marker red',
      [
        Ink('line', 0xF4F2EA, 'contrast'),
        Ink('red', 0xD8262E),
        Ink('grey', 0x9A9AA2),
      ],
    ),
    (
      'teal',
      'teal and pink',
      [Ink('line', 0xF2E86A), Ink('red', 0x14B8A6), Ink('grey', 0xFF9AC8)],
    ),
  ],
  kind: 'sleeve',
  bestOn: const ['white', 'black'],
);

final _sleeveStitch = _ways(
  'sleeve_marks',
  'Sleeve: crosses, bars and steps',
  (p) {
    final a = p.c('a'), b = p.c('b');
    for (var y = 3; y < 32; y += 10) {
      _cross(p, 6, y + .5, 2.2, p.by(.55, .5), a);
      for (var x = 2.1; x < 10; x += 2) {
        p.fill(rectS(x, y + 4.5, x + p.by(.9, .9), y + 7.5), b);
      }
    }
  },
  'The marks of all the pictures down the arm in turn: a cross, a row '
      'of bars, a cross, a row of bars.',
  const [
    (
      '',
      'chalk and gold',
      [Ink('a', 0xF4F2EA, 'contrast'), Ink('b', 0xE0B43A)],
    ),
  ],
  kind: 'sleeve',
  bestOn: const ['white', 'black'],
);

final _sleeveTag = _ways(
  'sleeve_tag',
  'Sleeve: the artist\'s tag',
  (p) {
    // (One letter over the other: two side by side do not fit a sleeve.)
    final label = rrect(1.5, 16.5, 10.5, 31.5, 1);
    p.fill(label, p.c('tag'));
    final w = Bits.rows(const ['#...#', '#...#', '#.#.#', '##.##', '#...#']);
    final ink = p.c('ink');
    for (final y in const [18.0, 25.0]) {
      p.fill(p.bitsShape(w, 3, y), ink);
      p.fill(rectS(9, y + 4, 10, y + 5), ink);
    }
  },
  'A small woven tag at the cuff with the artist\'s initials, W.W. '
      '(optional: the only place the signature is used).',
  const [
    ('', 'cream tag', [Ink('tag', 0xF1E6CF), Ink('ink', 0x16141A)]),
  ],
  kind: 'sleeve',
  bestOn: const ['white', 'black'],
);
