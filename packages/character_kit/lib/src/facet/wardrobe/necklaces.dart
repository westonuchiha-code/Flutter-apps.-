import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../accessories.dart';
import '../body.dart';
import '../layer.dart' show torsoOutlineAt;
import '../mesh.dart';
import '../necklace.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';

/// Necklaces as a system (the neck slot, on the gear page): any chain
/// ([NecklaceChain]) at any thickness, length and metal, with or without
/// a pendant ([necklacePendants]), up to [Necklace.most] of them layered
/// at stepped lengths. A design's own list (`CharacterDesign.necklaces`)
/// is worn as the part `neck_necklaces`; the ready-made ones
/// ([necklaceParts]) are the same thing with the list filled in.
///
/// A chain is a ribbon that lies on whatever the torso wears and goes
/// round the back of the neck; its links are a small picture repeated
/// along it at an even pitch. Nothing is see-through (no depth buffer),
/// so the gaps between links are painted dark (skin, for a choker's
/// lattice), and pendants are cut to their outline in facets.
///
/// All of it is our own drawing: no maker's marks, no text. The kanji
/// are drawn stroke by stroke ([kanjiStrokes]).

const _white = 0xFFFFFFFF, _black = 0xFF101014;

/// A pendant's picture and a chain's on the gear page, by look (0..2).
TexRect _pendantT(int i) => TexRect(i * 16.0, 16, 16, 16);
TexRect _chainT(int i) => TexRect(i * 16.0, 32, 16, 8);

/// The links' share of a chain's picture (rows from the top); the rest
/// is a strip of plain metal (clasps, spikes, a lock's shackle).
const _linkRows = 6.0;

typedef _Shape = List<(double, double)>;

/// A round outline of [n] sides (flat on top), in units of its radius.
_Shape _round(int n) => [
  for (var k = 0; k < n; k++)
    (
      math.sin(2 * math.pi * (k + 0.5) / n) / math.cos(math.pi / n),
      math.cos(2 * math.pi * (k + 0.5) / n) / math.cos(math.pi / n),
    ),
];

/// A plate with its corners cut.
const _Shape _plate = [
  (-0.7, 1),
  (0.7, 1),
  (1, 0.78),
  (1, -0.78),
  (0.7, -1),
  (-0.7, -1),
  (-1, -0.78),
  (-1, 0.78),
];

/// A five-pointed star, a point up.
final _Shape _star = [
  for (var k = 0; k < 10; k++)
    () {
      final a = 2 * math.pi * k / 10, r = k.isEven ? 1.0 : 0.46;
      return (math.sin(a) * r, math.cos(a) * r * 1.02 - 0.04);
    }(),
];

/// A heart, in the box's lower three quarters (a shackle goes above).
const _Shape _heart = [
  (0, 0.28),
  (0.4, 0.5),
  (0.86, 0.36),
  (1, -0.05),
  (0.62, -0.55),
  (0, -1),
  (-0.62, -0.55),
  (-1, -0.05),
  (-0.86, 0.36),
  (-0.4, 0.5),
];

/// A piece of a pendant: [shape] in the pendant's box (-1..1 across and
/// up), turned [turn] radians, scaled and moved, textured from the part
/// of the picture from ([u0], [v0]) to ([u1], [v1]) (0..1). [hole]: a
/// ring, open inside that share of it. [strip]: its picture is the
/// chain's plain metal.
class _Piece {
  const _Piece(
    this.shape, {
    this.u0 = 0,
    this.v0 = 0,
    this.u1 = 1,
    this.v1 = 1,
    this.dx = 0,
    this.dy = 0,
    this.sx = 1,
    this.sy = 1,
    this.turn = 0,
    this.hole = 0,
    this.strip = false,
    this.lift = 0,
  });
  final _Shape shape;
  final double u0, v0, u1, v1, dx, dy, sx, sy, turn, hole, lift;
  final bool strip;
}

/// What a painter needs to know: the metal at [m] (0 shadow .. 1 glint),
/// the necklace's own colour if it has one, the dark between links and
/// what shows through a lattice.
class _Ink {
  _Ink(this.m, this.color, this.under);
  final int Function(double t) m;
  final int? color;
  final int under;
  int get gap => mixColor(m(0), _black, 0.4);
}

/// A pendant: its half height (head heights), how wide it is to how
/// tall, its pieces and its picture.
class NecklacePendant {
  const NecklacePendant._(
    this.id,
    this.label,
    this._size,
    this._aspect,
    this._pieces,
    this._paint, {
    this.colored = false,
  });
  final String id, label;
  final double _size, _aspect;
  final List<_Piece> _pieces;
  final void Function(Painter p, _Ink k) _paint;

  /// Whether it takes the necklace's colour (enamel, plastic).
  final bool colored;
}

// ---------------------------------------------------------------------------
// Kanji, stroke by stroke (in a 14 x 14 box, y down; drawn a texel wide).

/// The strokes of the kanji pendants: 愛 love, 夢 dream, 力 strength,
/// 龍 dragon, 侍 samurai.
const Map<String, List<List<(double, double)>>> kanjiStrokes = {
  'ai': [
    // 爫: the slanted roof and its three dots.
    [(10.5, 0.5), (3.5, 1.5)],
    [(3.3, 2.6), (3.9, 3.5)],
    [(7, 2.5), (7, 3.5)],
    [(10.7, 2.6), (10.1, 3.5)],
    // 冖
    [(1.5, 6), (1.5, 4.5), (12.5, 4.5), (12.5, 6)],
    // 心
    [(3.5, 6.3), (3, 7.5)],
    [(5.5, 6), (5.5, 7.5), (9, 7.5), (9, 6.8)],
    [(7.2, 5.8), (7.6, 6.5)],
    [(10.6, 6.3), (11.2, 7.4)],
    // 夂
    [(6.5, 8.6), (3, 11)],
    [(5.5, 9.5), (10.5, 9.5), (7, 12), (2, 13.5)],
    [(5, 10.6), (8, 12.2), (12.5, 13.5)],
  ],
  'yume': [
    // 艹
    [(1, 1.5), (13, 1.5)],
    [(4.5, 0), (4.5, 3)],
    [(9.5, 0), (9.5, 3)],
    // 罒
    [(2.5, 4.5), (11.5, 4.5), (11.5, 6.5), (2.5, 6.5), (2.5, 4.5)],
    [(5.5, 4.5), (5.5, 6.5)],
    [(8.5, 4.5), (8.5, 6.5)],
    // 冖
    [(1.5, 9.6), (1.5, 8.5), (12.5, 8.5), (12.5, 9.6)],
    // 夕
    [(6.5, 9.4), (3.5, 12)],
    [(6, 10.5), (10.5, 10.5), (7.5, 12.6), (2.5, 13.7)],
    [(6, 11.6), (7.2, 12.4)],
  ],
  'chikara': [
    [(1.5, 4.5), (11.5, 4.5), (11.5, 12), (10.5, 13.5), (8.5, 12.6)],
    [(6.5, 0.5), (6.5, 6), (5.2, 10), (1.5, 13.5)],
  ],
  'ryu': [
    // 立
    [(3.5, 0), (3.5, 1.2)],
    [(1, 1.5), (6, 1.5)],
    [(2.3, 2.4), (2.8, 3.4)],
    [(4.9, 2.4), (4.4, 3.4)],
    [(0.5, 4), (6.5, 4)],
    // 月
    [(1.5, 5.5), (1.5, 12), (0.6, 13.6)],
    [(1.5, 5.5), (5.5, 5.5), (5.5, 13.5), (4.4, 13.2)],
    [(1.5, 8), (5.5, 8)],
    [(1.5, 10.5), (5.5, 10.5)],
    // The dragon's own side.
    [(8.5, 0.3), (8.5, 3.5)],
    [(8.5, 1.5), (13, 1.5)],
    [(8.5, 3.5), (12.5, 3.5), (12.5, 5.5), (8.5, 5.5)],
    [(8.5, 5.5), (8.5, 12.6), (9.5, 13.5), (13.5, 13.5), (13.5, 12)],
    [(10.5, 7.5), (13, 7.5)],
    [(10.5, 9.5), (13, 9.5)],
    [(10.5, 11.5), (13, 11.5)],
  ],
  'samurai': [
    // 亻
    [(4.5, 0.5), (1, 6)],
    [(3, 4), (3, 13.5)],
    // 土
    [(6.5, 2.5), (12.5, 2.5)],
    [(9.5, 0.3), (9.5, 5.5)],
    [(5, 5.5), (14, 5.5)],
    // 寸
    [(5, 8.5), (14, 8.5)],
    [(11.5, 6.5), (11.5, 12.6), (10.5, 13.5), (9, 12.8)],
    [(7, 10), (8.2, 11.6)],
  ],
};

void _bevel(Painter p, _Ink k, {double x0 = 0, double x1 = 16}) {
  p.rect(x0, 0, x1, 1.1, k.m(0.95));
  p.rect(x0, 0, x0 + 1.1, 16, k.m(0.85));
  p.rect(x1 - 1.1, 0, x1, 16, k.m(0.25));
  p.rect(x0, 14.9, x1, 16, k.m(0.12));
}

void Function(Painter, _Ink) _paintKanji(String which) => (p, k) {
  final lacquer = k.color;
  p.fill(lacquer ?? k.m(0.55));
  if (lacquer != null) {
    // Lacquer in a metal rim, the sign in metal.
    p.rect(0, 0, 16, 16, k.m(0.5));
    p.rect(1.1, 1.1, 14.9, 14.9, lacquer);
  }
  _bevel(p, k);
  final ink = lacquer == null ? mixColor(k.m(0), _black, 0.6) : k.m(0.95);
  for (final stroke in kanjiStrokes[which]!) {
    p.path([for (final (x, y) in stroke) (x + 1, y + 1)], ink, width: 1.05);
  }
};

void _paintTags(Painter p, _Ink k) {
  p.fill(k.m(0.55));
  _bevel(p, k);
  // (A rolled edge inside the rim.)
  p.rect(1.6, 1.6, 14.4, 2.2, k.m(0.3));
  p.rect(1.6, 13.8, 14.4, 14.4, k.m(0.8));
  p.ellipse(8, 3.6, 1.3, 1.3, k.gap);
  // Stamped dots in rows (no letters).
  const rows = [
    (6.4, [3, 5, 6, 8, 10, 11]),
    (8.8, [3, 4, 6, 7, 9, 12]),
    (11.2, [4, 5, 7, 9, 10]),
  ];
  for (final (y, xs) in rows) {
    for (final x in xs) {
      p.rect(x.toDouble(), y, x + 1.0, y + 1, k.m(0.12));
      p.rect(x.toDouble(), y + 1, x + 1.0, y + 1.5, k.m(1));
    }
  }
}

void _paintPeace(Painter p, _Ink k) {
  p.fill(k.m(0.3));
  p.ellipse(8, 8, 8.4, 8.4, k.m(0.6));
  p.ellipse(8, 8, 6, 6, k.color ?? k.gap);
  p.rect(7.1, 1.5, 8.9, 14.5, k.m(0.7));
  p.line(8, 8, 3.7, 12.3, k.m(0.7), width: 1.7);
  p.line(8, 8, 12.3, 12.3, k.m(0.7), width: 1.7);
  p.line(2.4, 5.4, 5.4, 2.4, k.m(1), width: 1.1);
  p.line(10.6, 13.6, 13.6, 10.6, k.m(0.15), width: 1.1);
}

int _hash(int x, int y) {
  var h = x * 374761393 + y * 668265263;
  h = (h ^ (h >> 13)) * 1274126177;
  return (h ^ (h >> 16)) & 0x7FFFFFFF;
}

void _paintStar(Painter p, _Ink k) {
  // Set all over with little stones, a raised edge, one big stone.
  p.texels(0, 0, 16, 16, (tx, ty) {
    final v = _hash(tx, ty) % 6;
    return k.m(v == 0 ? 1 : ((tx + ty).isEven ? 0.75 : 0.5));
  });
  final pts = [for (final (x, y) in _star) (8 + x * 7.7, 8 - y * 7.7)];
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i], b = pts[(i + 1) % pts.length];
    p.line(a.$1, a.$2, b.$1, b.$2, k.m(i < 5 ? 0.15 : 0.05), width: 2);
  }
  final stone = k.color ?? 0xFFE03050;
  p.ellipse(8, 8.6, 2.9, 2.9, k.m(0.1));
  p.ellipse(8, 8.6, 2.2, 2.2, stone);
  p.rect(7, 7.4, 8, 8.4, mixColor(stone, _white, 0.7));
}

void _paintSmiley(Painter p, _Ink k) {
  final c = k.color ?? 0xFFF5D020;
  p.fill(mixColor(c, _black, 0.35));
  p.ellipse(8, 8, 8.4, 8.4, mixColor(c, _black, 0.3));
  p.ellipse(7.7, 7.7, 7, 7, c);
  p.rect(5, 4.5, 6.2, 8, _black);
  p.rect(9.8, 4.5, 11, 8, _black);
  p.path(
    [(3.8, 9.6), (5.4, 11.6), (8, 12.4), (10.6, 11.6), (12.2, 9.6)],
    _black,
    width: 1.1,
  );
  p.line(2.6, 5.6, 4.6, 3, mixColor(c, _white, 0.7), width: 1);
}

/// A heart lock's body in the rectangle from ([x0], [y0]), [w] by [h].
void _heartBody(Painter p, _Ink k, double x0, double y0, double w, double h) {
  double x(double u) => x0 + u * w;
  double y(double v) => y0 + v * h;
  p.rect(x(0), y(0), x(1), y(1), k.m(0.5));
  p.rect(x(0), y(0), x(0.5), y(0.45), k.m(0.75));
  p.rect(x(0.6), y(0.5), x(1), y(1), k.m(0.25));
  p.rect(x(0.12), y(0.14), x(0.36), y(0.24), k.m(1));
  // The keyhole.
  p.ellipse(x(0.5), y(0.46), w * 0.11, h * 0.1, k.gap);
  p.poly([(x(0.5), y(0.46)), (x(0.6), y(0.74)), (x(0.4), y(0.74))], k.gap);
}

void _paintHeartLock(Painter p, _Ink k) {
  p.fill(k.m(0.5));
  _heartBody(p, k, 0, 4, 16, 12);
}

void _paintBatHeart(Painter p, _Ink k) {
  // The wing (the other is its mirror image), then the lock.
  final c = k.color ?? 0xFF17171B;
  p.rect(0, 0, 8, 16, c);
  for (final (x, y) in [(1.0, 13.0), (3.4, 15.0), (6.0, 14.0)]) {
    p.line(7.6, 4, x, y, mixColor(c, _white, 0.3), width: 0.9);
  }
  p.rect(0, 0, 8, 1.6, mixColor(c, _white, 0.22));
  p.rect(8, 0, 16, 16, k.m(0.5));
  _heartBody(p, k, 8, 4, 8, 12);
}

void _paintPacifier(Painter p, _Ink k) {
  final c = k.color ?? 0xFFFF4FA0;
  final ring = mixColor(c, _white, 0.55);
  // The shield (top half), then the ring's plastic.
  p.rect(0, 0, 16, 8, c);
  p.rect(0, 0, 16, 1.4, mixColor(c, _white, 0.45));
  p.rect(0, 6.6, 16, 8, mixColor(c, _black, 0.3));
  p.ellipse(3.4, 4, 1.1, 1.1, mixColor(c, _black, 0.45));
  p.ellipse(12.6, 4, 1.1, 1.1, mixColor(c, _black, 0.45));
  p.ellipse(8, 4, 2.6, 2.4, ring);
  p.ellipse(7.6, 3.6, 1.2, 1, _white);
  p.rect(0, 8, 16, 16, ring);
  p.rect(0, 8, 16, 10, mixColor(ring, _white, 0.5));
  p.rect(0, 14, 16, 16, mixColor(ring, _black, 0.25));
}

/// A lock's shackle: two posts and a bar, in the chain's plain metal.
const List<_Piece> _shackle = [
  _Piece(
    [(-0.5, 0.2), (-0.3, 0.2), (-0.3, 0.9), (-0.5, 0.9)],
    strip: true,
    lift: -0.002,
  ),
  _Piece(
    [(0.3, 0.2), (0.5, 0.2), (0.5, 0.9), (0.3, 0.9)],
    strip: true,
    lift: -0.002,
  ),
  _Piece(
    [(-0.5, 0.8), (0.5, 0.8), (0.36, 1), (-0.36, 1)],
    strip: true,
    lift: -0.002,
  ),
];

const _Shape _wing = [
  (0, 0.55),
  (1, 1),
  (0.86, 0.3),
  (1, -0.25),
  (0.66, -0.05),
  (0.5, -0.6),
  (0.24, -0.2),
  (0, -0.5),
];

/// The pendants, by id.
final Map<String, NecklacePendant> necklacePendants = {
  for (final p in [
    NecklacePendant._('dog_tags', 'Dog tags', 0.115, 0.6, const [
      _Piece(_plate, dx: 0.3, dy: -0.06, turn: -0.3, lift: -0.003),
      _Piece(_plate, dx: -0.22, turn: 0.16),
    ], _paintTags),
    NecklacePendant._(
      'peace',
      'Peace sign',
      0.09,
      1,
      [_Piece(_round(8))],
      _paintPeace,
      colored: true,
    ),
    for (final (id, label) in const [
      ('ai', 'Kanji: love'),
      ('yume', 'Kanji: dream'),
      ('chikara', 'Kanji: strength'),
      ('ryu', 'Kanji: dragon'),
      ('samurai', 'Kanji: samurai'),
    ])
      NecklacePendant._(
        'kanji_$id',
        label,
        0.1,
        0.9,
        const [_Piece(_plate)],
        _paintKanji(id),
        colored: true,
      ),
    NecklacePendant._(
      'big_star',
      'Big stone-set star',
      0.16,
      1,
      [_Piece(_star)],
      _paintStar,
      colored: true,
    ),
    NecklacePendant._(
      'smiley',
      'Smiley charm',
      0.085,
      1,
      [_Piece(_round(8))],
      _paintSmiley,
      colored: true,
    ),
    NecklacePendant._('heart_lock', 'Heart lock', 0.095, 0.82, const [
      ..._shackle,
      _Piece(_heart, v0: 0.25, dy: -0.22, sy: 0.78),
    ], _paintHeartLock),
    NecklacePendant._(
      'bat_heart',
      'Bat wings and heart lock',
      0.085,
      2.7,
      [
        for (final side in [1.0, -1.0])
          _Piece(
            [for (final (x, y) in _wing) (side * (0.3 + x * 0.7), y * 0.8)],
            u0: side > 0 ? 0.5 : 0.0,
            u1: side > 0 ? 0.0 : 0.5,
            lift: -0.003,
          ),
        const _Piece(_heart, u0: 0.5, v0: 0.25, dy: -0.22, sx: 0.32, sy: 0.78),
      ],
      _paintBatHeart,
      colored: true,
    ),
    NecklacePendant._(
      'pacifier',
      'Pacifier',
      0.11,
      0.85,
      [
        _Piece(_round(6), v0: 0.5, dy: -0.45, sx: 0.62, sy: 0.55, hole: 0.55),
        const _Piece(_plate, v1: 0.5, dy: 0.5, sy: 0.5, lift: 0.002),
      ],
      _paintPacifier,
      colored: true,
    ),
  ])
    p.id: p,
};

// ---------------------------------------------------------------------------
// Metals and chains' pictures

/// The shine ramp of [m]: the Metal Lab's own where it has that metal,
/// or the lab's steps in the metal's colour.
int Function(double t) _rampOf(NecklaceMetal m) {
  int Function(double) steps(List<int> ramp) =>
      (t) => ramp[(t.clamp(0.0, 1.0) * (ramp.length - 1)).round()];
  switch (m) {
    case NecklaceMetal.gold ||
        NecklaceMetal.silver ||
        NecklaceMetal.brass ||
        NecklaceMetal.gunmetal:
      return metalLike(m.color).shine;
    case NecklaceMetal.oilSlick:
      return steps(const [
        0xFF1C1238, 0xFF4A2A9A, 0xFF2A6AD0, 0xFF28B0A0, 0xFFD0C050, //
        0xFFFFE8F4,
      ]);
    case NecklaceMetal.pearl:
      return steps(const [
        0xFF9A8E9C, 0xFFC2B6C0, 0xFFDDD4D6, 0xFFEEE8E0, 0xFFF8F4EC, //
        0xFFFFFFFF,
      ]);
    default:
      final dark = mixColor(m.color, 0xFF200808, 0.68);
      final light = mixColor(m.color, _white, 0.72);
      return (t) {
        final q = (t.clamp(0.0, 1.0) * 5).round() / 5;
        return q < 0.6
            ? mixColor(dark, m.color, q / 0.6)
            : mixColor(m.color, light, (q - 0.6) / 0.4);
      };
  }
}

/// The picture of [chain]: its links along the top six rows (the links
/// repeat four to the picture, or as they come), plain metal under them.
void _paintChain(Painter p, NecklaceChain chain, _Ink k) {
  final g = k.gap;
  const h = _linkRows;
  final c = k.color;
  switch (chain) {
    case NecklaceChain.cuban:
      p.fill(g);
      for (var x = -4.0; x < 16; x += 4) {
        p.poly([
          (x + 0.3, 5.7),
          (x + 1.7, 0.3),
          (x + 4.3, 0.3),
          (x + 2.9, 5.7),
        ], k.m(0.5));
        p.poly([
          (x + 1.7, 0.3),
          (x + 4.3, 0.3),
          (x + 4.0, 1.5),
          (x + 1.4, 1.5),
        ], k.m(1));
        p.poly([
          (x + 0.6, 4.6),
          (x + 3.2, 4.6),
          (x + 2.9, 5.7),
          (x + 0.3, 5.7),
        ], k.m(0.18));
        p.line(x + 1.7, 4.2, x + 2.7, 1.9, g, width: 0.8);
      }
    case NecklaceChain.rope:
      p.fill(k.m(0.5));
      p.rect(0, 0.5, 16, 1.9, k.m(1));
      p.rect(0, 4.3, 16, h, k.m(0.2));
      for (var x = -4.0; x < 18; x += 8 / 3) {
        p.line(x, h, x + 2.6, 0, k.m(0.05), width: 0.85);
      }
    case NecklaceChain.ball:
      p.fill(g);
      for (final cx in [8 / 3, 8.0, 40 / 3]) {
        p.ellipse(cx, 3, 2.6, 2.75, k.m(0.3));
        p.ellipse(cx - 0.25, 2.75, 2.1, 2.2, k.m(0.6));
        p.ellipse(cx - 0.7, 2.1, 1.1, 1, k.m(1));
      }
    case NecklaceChain.cable:
      p.fill(g);
      for (final x in [0.0, 8.0]) {
        p.ellipse(x + 2.9, 3, 2.9, 2.6, k.m(0.55));
        p.rect(x + 0.6, 0.5, x + 5.2, 1.4, k.m(1));
        p.ellipse(x + 2.9, 3.1, 1.5, 1.05, g);
        p.rect(x + 5.1, 2.2, x + 8.6, 3.9, k.m(0.4));
        p.rect(x + 5.1, 2.2, x + 8.6, 2.8, k.m(0.9));
      }
    case NecklaceChain.box:
      p.fill(g);
      for (var x = 0.0; x < 16; x += 4) {
        p.rect(x + 0.4, 0.7, x + 3.6, 5.3, k.m(0.5));
        p.rect(x + 0.4, 0.7, x + 3.6, 1.8, k.m(1));
        p.rect(x + 0.4, 4.2, x + 3.6, 5.3, k.m(0.15));
        p.rect(x + 1.5, 2.5, x + 2.5, 3.5, k.m(0.25));
      }
    case NecklaceChain.strap || NecklaceChain.studded || NecklaceChain.spiked:
      final strap = c ?? 0xFF1B1B20;
      p.fill(strap);
      p.rect(0, 0, 16, 1, mixColor(strap, _white, 0.28));
      p.rect(0, 5, 16, h, mixColor(strap, _black, 0.4));
      if (chain == NecklaceChain.studded) {
        // Pyramid studs: four faces each, lit from the top left.
        for (var x = 0.5; x < 16; x += 4) {
          final cx = x + 1.5;
          p.poly([(x, 1.5), (x + 3, 1.5), (cx, 3)], k.m(1));
          p.poly([(x, 1.5), (cx, 3), (x, 4.5)], k.m(0.65));
          p.poly([(x + 3, 1.5), (x + 3, 4.5), (cx, 3)], k.m(0.3));
          p.poly([(x, 4.5), (cx, 3), (x + 3, 4.5)], k.m(0.1));
        }
      } else if (chain == NecklaceChain.spiked) {
        // The spikes' base plates (the spikes stand on the strap).
        for (var x = 2.0; x < 16; x += 4) {
          p.ellipse(x, 3, 1.3, 1.3, k.m(0.4));
          p.rect(x - 0.6, 2.2, x + 0.2, 2.9, k.m(1));
        }
      }
    case NecklaceChain.cowrie:
      final shell = c ?? 0xFFF2E8D2;
      p.fill(k.under);
      p.rect(0, 2.5, 16, 3.5, 0xFF2A2018);
      for (final cx in [4.0, 12.0]) {
        p.ellipse(cx, 3.2, 3.5, 2.8, mixColor(shell, 0xFF7A5A3A, 0.4));
        p.ellipse(cx - 0.2, 2.9, 3.2, 2.5, shell);
        p.rect(cx - 2.3, 2.6, cx + 2.3, 3.4, 0xFF5A4028);
        for (var x = cx - 1.9; x < cx + 2; x += 1.3) {
          p.rect(x, 2.2, x + 0.5, 3.8, mixColor(shell, 0xFF5A4028, 0.45));
        }
      }
    case NecklaceChain.tattoo:
      final cord = c ?? 0xFF17171B;
      p.fill(k.under);
      for (var x = -4.0; x < 16; x += 4) {
        p.path([(x, 0.4), (x + 2, 3), (x + 4, 0.4)], cord, width: 0.85);
        p.path([(x, 5.6), (x + 2, 3), (x + 4, 5.6)], cord, width: 0.85);
      }
    case NecklaceChain.flower:
      final petal = c ?? 0xFFFF4FA0;
      p.fill(k.under);
      for (final (i, cx) in [8 / 3, 8.0, 40 / 3].indexed) {
        final col = i.isOdd ? mixColor(petal, _white, 0.55) : petal;
        for (final (dx, dy) in [
          (-1.5, 0.0),
          (1.5, 0.0),
          (0.0, -1.6),
          (0.0, 1.6),
        ]) {
          p.ellipse(cx + dx, 3 + dy, 1.2, 1.25, col);
        }
        p.ellipse(cx, 3, 0.95, 0.95, 0xFFF5E050);
      }
  }
  // The plain strip.
  p.rect(0, h, 16, 8, k.m(0.5));
  p.rect(0, h, 16, h + 0.9, k.m(1));
}

// ---------------------------------------------------------------------------
// Which pictures a set of necklaces takes

String _chainLook(Necklace n) => [
  n.chain.name,
  n.metal.name,
  if (n.chain.isStrap) ...[n.color, n.length == NecklaceLength.choker],
].join('/');

String _pendantLook(Necklace n) => [
  n.pendant,
  (n.pendantMetal ?? n.metal).name,
  if (necklacePendants[n.pendant]?.colored ?? false) n.color,
].join('/');

/// The picture each of [list] takes for its chain and for its pendant
/// (null: none): the same look shares one.
(List<int>, List<int?>) _looks(List<Necklace> list) {
  final chains = <String>[], pendants = <String>[];
  int slot(List<String> seen, String key) {
    var i = seen.indexOf(key);
    if (i < 0) {
      seen.add(key);
      i = seen.length - 1;
    }
    return math.min(i, Necklace.mostLooks - 1);
  }

  return (
    [for (final n in list) slot(chains, _chainLook(n))],
    [
      for (final n in list)
        necklacePendants.containsKey(n.pendant)
            ? slot(pendants, _pendantLook(n))
            : null,
    ],
  );
}

/// What is wrong with [list] as a set of necklaces, in words.
List<String> validateNecklaces(List<Necklace> list) {
  final out = <String>[];
  if (list.length > Necklace.most) {
    out.add('${list.length} necklaces (the most is ${Necklace.most})');
  }
  final chains = <String>{}, pendants = <String>{};
  for (final n in list) {
    if (!(n.thickness >= 0 && n.thickness <= 1)) {
      out.add('A necklace\'s thickness is ${n.thickness} (0 to 1)');
    }
    chains.add(_chainLook(n));
    if (n.pendant != null) {
      if (necklacePendants.containsKey(n.pendant)) {
        pendants.add(_pendantLook(n));
      } else {
        out.add('No pendant "${n.pendant}"');
      }
    }
  }
  for (final (what, n) in [('chains', chains), ('pendants', pendants)]) {
    if (n.length > Necklace.mostLooks) {
      out.add(
        '${n.length} different $what (the most is ${Necklace.mostLooks})',
      );
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Building

double _smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// How wide a chain is from its middle to its edge (metres).
double necklaceHalfWidth(FacetSpec s, Necklace n) =>
    ((n.chain.isStrap ? 0.014 : 0.006) + 0.03 * n.thickness.clamp(0.0, 1.0)) *
    (s.neckY - s.hipsY);

/// How far below the collar the lowest point of a necklace of [length]
/// hangs on [s], the [step]th of that length it wears (metres above the
/// ground).
double necklaceLowY(FacetSpec s, NecklaceLength length, int step) {
  final u = s.neckY - s.hipsY;
  final y0 = _collarY(s);
  final y = switch (length) {
    NecklaceLength.choker => y0,
    NecklaceLength.collarbone => y0 - 0.13 * u,
    NecklaceLength.midChest => math.min(s.chestY - 0.03 * u, y0 - 0.3 * u),
    NecklaceLength.long => math.min(s.chestY - 0.3 * u, y0 - 0.68 * u),
  };
  return y - step * 0.055 * u;
}

double _collarY(FacetSpec s) =>
    math.min(s.torso.last.y, s.neckY + 0.04 * (s.neckY - s.hipsY)) + 0.004;

/// Builds [list] on [s]: each necklace in turn, the later ones a little
/// further off the chest, those of one length stepped down it.
void buildNecklaces(FacetBuilder b, FacetSpec s, List<Necklace> list) {
  final worn = list.take(Necklace.most).toList();
  final (chains, pendants) = _looks(worn);
  final steps = <NecklaceLength, int>{};
  for (final (i, n) in worn.indexed) {
    final step = steps[n.length] ?? 0;
    steps[n.length] = step + 1;
    _buildOne(b, s, n, i, step, chains[i], pendants[i]);
  }
}

void _buildOne(
  FacetBuilder b,
  FacetSpec s,
  Necklace n,
  int index,
  int step,
  int look,
  int? pendantLook,
) {
  final u = s.neckY - s.hipsY, hh = s.head.height;
  final half = necklaceHalfWidth(s, n);
  final off = 0.011 + 0.004 * index;
  final tile = _chainT(look);
  final links = TexRect(tile.x, tile.y, tile.w, _linkRows);
  final strip = TexRect(tile.x + 2, tile.y + _linkRows, 12, 8 - _linkRows);
  // How much chain one picture is.
  final tileLen = half * 2 * tile.w / _linkRows;

  final pts = <Vector3>[], normals = <Vector3>[];
  final wts = <Wt>[];
  // Where a pendant hangs from, and the way out of the body there.
  late final Vector3 low;
  // (Stretches of the back of the neck: their links are not counted.)
  var hidden = 0;
  if (n.length == NecklaceLength.choker) {
    // Round the neck, under the chin; on a figure with no neck to speak
    // of, round the top of the collar.
    final lo = math.max(s.torso.last.y, s.neckY - 0.02);
    final room = s.chinY - half - 0.003;
    final y =
        math.min(lo + (s.chinY + 0.04 * hh - lo) * 0.5, room) -
        step * 2.3 * half;
    final onNeck = y - half * 0.5 >= lo;
    final t = ((y - (s.neckY - 0.04)) / (s.chinY + hh * 0.1 - (s.neckY - 0.04)))
        .clamp(0.0, 1.0);
    final ring = torsoOutlineAt(s.torso, y) ?? s.torso.last;
    final nr = s.neckR * (1.08 - 0.08 * t);
    final cz = onNeck ? s.headZ * (0.3 + 0.3 * t) : ring.z;
    final k = 1 / math.cos(math.pi / 8);
    for (var q = 0; q < 8; q++) {
      final a = 2 * math.pi * (q + 0.5) / 8;
      final sn = math.sin(a), cs = math.cos(a);
      final rx = (onNeck ? nr : ring.w) * k + off * 0.6;
      final rz =
          (onNeck ? nr : (cs > 0 ? ring.front : ring.back)) * k + off * 0.6;
      pts.add(Vector3(sn * rx, y, cz + cs * rz));
      normals.add(Vector3(sn * rz, 0, cs * rx).normalized());
      wts.add(onNeck ? Wt(FJ.neck, FJ.head, 0.3 + 0.5 * t) : torsoWeight(s, y));
    }
    low = Vector3(0, y - half, (pts[0].z + pts[7].z) / 2);
  } else {
    // A longer one lies further out on the shoulders (a necklace as
    // narrow as these necks would hang like a string), where the slope
    // of the collar is as wide as it is.
    final top = s.torso.last, under = s.torso[s.torso.length - 2];
    final wide = math.min(
      math.max(s.neckR * 1.35, top.w * 0.95) *
          switch (n.length) {
            NecklaceLength.collarbone => 1.15,
            NecklaceLength.midChest => 1.4,
            _ => 1.6,
          },
      math.max(s.shoulderX * 0.6, top.w),
    );
    final slope = under.w > top.w
        ? ((wide - top.w) / (under.w - top.w)).clamp(0.0, 0.8)
        : 0.0;
    final yTop = _collarY(s);
    final y0 = yTop - (top.y - under.y) * slope;
    final zc = s.neckR * 0.2;
    final yLow = necklaceLowY(s, n.length, step);
    final drop = y0 - yLow;
    // (A pendant pulls it into more of a V.)
    final e = n.pendant == null ? 1.0 : 1.15;
    Vector3 front(double th) {
      final sn = math.sin(th);
      final x = wide * sn.sign * math.pow(sn.abs(), e);
      final y = y0 - drop * math.cos(th);
      final lie = chestSurface(s, x, y) + off;
      // (At the neck it leaves the chest for the nape; out on the
      // shoulders it stays on the cloth.)
      final a = slope > 0 ? 0.0 : _smooth(0.8, 1, sn.abs());
      return Vector3(x, y, lie + (zc - lie) * a);
    }

    // Down the chest: from the figure's right shoulder to the lowest
    // point and up to the left, in even steps.
    const fine = 48;
    final dense = [
      for (var q = 0; q <= fine; q++) front(-math.pi / 2 + math.pi * q / fine),
    ];
    final at = <double>[0];
    for (var i = 0; i + 1 < dense.length; i++) {
      at.add(at.last + (dense[i + 1] - dense[i]).length);
    }
    final total = at.last;
    final least = switch (n.length) {
      NecklaceLength.collarbone => 6,
      NecklaceLength.midChest => 8,
      _ => 10,
    };
    // (A fine chain's links do not show: it can do with fewer facets.)
    var count = (total / tileLen).ceil().clamp(
      least,
      n.thickness < 0.15 ? least : least + 4,
    );
    if (count.isOdd) count++;
    var seg = 0;
    for (var j = 0; j <= count; j++) {
      final d = total * j / count;
      while (seg + 2 < dense.length && at[seg + 1] < d) {
        seg++;
      }
      final t = (d - at[seg]) / math.max(at[seg + 1] - at[seg], 1e-9);
      pts.add(dense[seg] + (dense[seg + 1] - dense[seg]) * t.clamp(0.0, 1.0));
    }
    // Round the back of the neck.
    hidden = 3;
    for (var q = 1; q < hidden; q++) {
      final a = math.pi * q / hidden;
      pts.add(
        Vector3(
          wide * math.cos(a),
          y0 + (yTop - y0 + 0.012 * u) * math.sin(a),
          zc - wide * 0.95 * math.sin(a),
        ),
      );
    }
    for (final p in pts) {
      final radial = Vector3(p.x, 0, p.z - zc + 1e-6).normalized();
      final k = _smooth(y0 - 0.3 * drop, y0 - 0.04 * drop, p.y);
      normals.add((Vector3(0, 0, 1) * (1 - k) + radial * k).normalized());
      wts.add(torsoWeight(s, math.min(p.y, s.neckY)));
    }
    low = pts[count ~/ 2] + Vector3(0, -half * 0.4, 0);
  }

  // The ribbon.
  final count = pts.length;
  final rows = <(int, int)>[];
  for (var j = 0; j < count; j++) {
    final along = pts[(j + 1) % count] - pts[(j + count - 1) % count];
    final side = along.cross(normals[j]).normalized() * half;
    rows.add((b.vert(pts[j] - side, wts[j]), b.vert(pts[j] + side, wts[j])));
  }
  double spanOf(double length) {
    final share = length / tileLen;
    return share >= 1
        ? 1.0
        : math.max(0.25, (share * 4).round() / 4).toDouble();
  }

  for (var j = 0; j < count; j++) {
    final k = (j + 1) % count;
    final mid = (pts[j] + pts[k]) * 0.5;
    final out = (normals[j] + normals[k]).normalized();
    final inside = mid - out * 0.05;
    final span = spanOf((pts[k] - pts[j]).length);
    b.polyFacing(
      [rows[j].$1, rows[k].$1, rows[k].$2, rows[j].$2],
      [links.at(0, 0), links.at(span, 0), links.at(span, 1), links.at(0, 1)],
      inside,
    );
    if (n.chain == NecklaceChain.spiked && out.z > -0.3) {
      // A spike on each stretch that shows from the front or the side.
      final along = (pts[k] - pts[j]).normalized();
      final up = along.cross(out).normalized();
      final r = half * 0.62;
      final base = [
        b.vert(mid + along * r, wts[j]),
        b.vert(mid - along * (r * 0.5) + up * (r * 0.87), wts[j]),
        b.vert(mid - along * (r * 0.5) - up * (r * 0.87), wts[j]),
      ];
      final tip = b.vert(mid + out * (half * 2.4), wts[j]);
      for (var q = 0; q < 3; q++) {
        b.polyFacing(
          [base[q], base[(q + 1) % 3], tip],
          [strip.at(q / 3, 1), strip.at((q + 1) / 3, 1), strip.at(0.5, 0)],
          mid,
        );
      }
    }
  }
  if (n.chain == NecklaceChain.ball) {
    // The capsule clasp, at the back of the neck.
    var j = 0;
    for (var q = 1; q < count; q++) {
      if (pts[q].z < pts[j].z) j = q;
    }
    final along = (pts[(j + 1) % count] - pts[(j + count - 1) % count])
        .normalized();
    final side = along.cross(normals[j]).normalized() * (half * 1.5);
    final c = pts[j] + normals[j] * 0.003;
    final len = along * (half * 3.2);
    b.polyFacing(
      [
        b.vert(c - len - side, wts[j]),
        b.vert(c + len - side, wts[j]),
        b.vert(c + len + side, wts[j]),
        b.vert(c - len + side, wts[j]),
      ],
      [strip.at(0, 0), strip.at(1, 0), strip.at(1, 1), strip.at(0, 1)],
      c - normals[j] * 0.05,
    );
  }

  // The pendant: flat on the chest under the lowest point.
  final pendant = necklacePendants[n.pendant];
  if (pendant == null || pendantLook == null) return;
  final rh = pendant._size * hh * (0.85 + 0.4 * n.thickness.clamp(0.0, 1.0));
  final rw = rh * pendant._aspect;
  final cy = low.y - rh * 0.92;
  final lie = math.max(low.z, chestSurface(s, 0, cy) + off) + 0.005;
  final w = n.length == NecklaceLength.choker
      ? wts.first
      : torsoWeight(s, math.min(cy, s.neckY));
  final pic = _pendantT(pendantLook);
  for (final piece in pendant._pieces) {
    final cs = math.cos(piece.turn), sn = math.sin(piece.turn);
    final t = piece.strip ? strip : pic;
    (int, (double, double)) corner(double x, double y, [double k = 1]) {
      final px = x * piece.sx * k, py = y * piece.sy * k;
      final qx = px * cs - py * sn + piece.dx,
          qy = px * sn + py * cs + piece.dy;
      // (The picture follows the piece's own shape, not where it is.)
      final uu = piece.strip ? 0.5 + x * 0.5 : 0.5 + x * k * 0.5;
      final vv = piece.strip ? 0.5 - y * 0.5 : 0.5 - y * k * 0.5;
      return (
        b.vert(Vector3(qx * rw, cy + qy * rh, lie + piece.lift), w),
        t.at(
          (piece.u0 + (piece.u1 - piece.u0) * uu).clamp(0.0, 1.0).toDouble(),
          (piece.v0 + (piece.v1 - piece.v0) * vv).clamp(0.0, 1.0).toDouble(),
        ),
      );
    }

    final inside = Vector3(0, cy, lie - 0.05);
    final outer = [for (final (x, y) in piece.shape) corner(x, y)];
    final m = outer.length;
    if (piece.hole > 0) {
      final inner = [
        for (final (x, y) in piece.shape) corner(x, y, piece.hole),
      ];
      for (var i = 0; i < m; i++) {
        final j = (i + 1) % m;
        b.polyFacing(
          [outer[i].$1, outer[j].$1, inner[j].$1, inner[i].$1],
          [outer[i].$2, outer[j].$2, inner[j].$2, inner[i].$2],
          inside,
        );
      }
    } else if (m <= 4) {
      b.polyFacing(
        [for (final c in outer) c.$1],
        [for (final c in outer) c.$2],
        inside,
      );
    } else {
      // (From its middle: hearts and stars are not convex.)
      final c = corner(0, 0);
      for (var i = 0; i < m; i++) {
        final j = (i + 1) % m;
        b.polyFacing(
          [c.$1, outer[i].$1, outer[j].$1],
          [c.$2, outer[i].$2, outer[j].$2],
          inside,
        );
      }
    }
  }
}

/// Paints the pictures of [list] on the gear page.
void paintNecklaces(Painter p, FacetSpec s, List<Necklace> list) {
  final worn = list.take(Necklace.most).toList();
  final (chains, pendants) = _looks(worn);
  final doneC = <int>{}, doneP = <int>{};
  final skin = mixColor(s.palette.skin, s.palette.skinShade, 0.35);
  for (final (i, n) in worn.indexed) {
    final ink = _Ink(
      _rampOf(n.metal),
      n.color,
      n.length == NecklaceLength.choker ? skin : 0xFF1A1A20,
    );
    if (doneC.add(chains[i])) {
      p.region(_chainT(chains[i]));
      _paintChain(p, n.chain, ink);
    }
    final look = pendants[i];
    if (look != null && doneP.add(look)) {
      p.region(_pendantT(look));
      necklacePendants[n.pendant]!._paint(
        p,
        _Ink(_rampOf(n.pendantMetal ?? n.metal), n.color, ink.under),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// The parts

/// The id of the part that wears a design's own necklaces.
const necklacesPartId = 'neck_necklaces';

/// A ready-made set: its necklaces in the chain's metal [m], the colour
/// [c] and the second metal [m2] (a pendant's, another layer's) that the
/// character's colours give.
typedef _Preset = List<Necklace> Function(
  NecklaceMetal m,
  int? c,
  NecklaceMetal m2,
);

typedef _M = NecklaceMetal;

/// A colourway: the chain's metal, and what else the set takes (a
/// colour, a second metal).
Colorway _w(String name, _M metal, {int? color, _M? second}) => Colorway(name, {
  ColorChannel.metal: metal.color,
  ColorChannel.necklace: ?color,
  ColorChannel.pendant: ?second?.color,
});

AccessoryPart _preset(
  String id,
  String label,
  _Preset make,
  List<Colorway> ways, {
  int triangles = 110,
}) {
  List<Necklace> of(FacetSpec s) {
    final m = NecklaceMetal.nearest(s.palette.metal);
    final second = s.palette.gear[ColorChannel.pendant];
    return make(
      m,
      s.palette.gear[ColorChannel.necklace],
      second == null ? m : NecklaceMetal.nearest(second),
    );
  }

  return AccessoryPart(
    id: id,
    slot: PartSlot.neck,
    label: label,
    gear: true,
    build: (b, s) => buildNecklaces(b, s, of(s)),
    paint: (p, s) => paintNecklaces(p, s, of(s)),
    channels: [
      ColorChannel.metal,
      for (final ch in [ColorChannel.necklace, ColorChannel.pendant])
        if (ways.any((w) => w.colors.containsKey(ch))) ch,
    ],
    colorways: ways,
    triangles: triangles,
  );
}

const _c = NecklaceLength.collarbone, _m = NecklaceLength.midChest;
const _ch = NecklaceLength.choker, _l = NecklaceLength.long;

// Colours the sets are offered in (references set the shapes, not these).
const _ruby = 0xFFE03050, _acid = 0xFFA6E22E, _hotPink = 0xFFFF4FA0;
const _sky = 0xFF48B0E8, _orange = 0xFFFF8A1E, _uv = 0xFF8A3FF0;
const _lemon = 0xFFF5E050, _mint = 0xFF7FE0B8, _ice = 0xFFBFE8F8;
const _ink = 0xFF17171B, _bone = 0xFFE8E4DC, _blood = 0xFFA0181E;
const _teal = 0xFF18A8A0, _lilac = 0xFFC8A8F0, _jade = 0xFF2E9A78;

final List<AccessoryPart> necklaceParts = [
  AccessoryPart(
    id: necklacesPartId,
    slot: PartSlot.neck,
    label: 'Necklaces (your own)',
    gear: true,
    build: (b, s) => buildNecklaces(b, s, s.necklaces),
    paint: (p, s) => paintNecklaces(p, s, s.necklaces),
    triangles: 240,
  ),
  // The five chains, alone.
  _preset(
    'neck_cuban_chain',
    'Cuban chain',
    (m, _, _) => [
      Necklace(
        chain: NecklaceChain.cuban,
        thickness: 0.6,
        length: _c,
        metal: m,
      ),
    ],
    [
      _w('Gold', _M.gold),
      _w('Oil slick', _M.oilSlick),
      _w('Black chrome', _M.blackChrome),
      _w('Hot pink anodised', _M.anodizedPink),
      _w('Pearl', _M.pearl),
      _w('Rose gold', _M.roseGold),
    ],
  ),
  _preset(
    'neck_rope_chain',
    'Rope chain',
    (m, _, _) => [
      Necklace(chain: NecklaceChain.rope, thickness: 0.4, length: _m, metal: m),
    ],
    [
      _w('Gold', _M.gold),
      _w('Electric blue', _M.anodizedBlue),
      _w('Copper', _M.copper),
      _w('Oil slick', _M.oilSlick),
      _w('Acid lime', _M.anodizedLime),
    ],
  ),
  _preset(
    'neck_ball_chain',
    'Fine ball chain',
    (m, _, _) => [
      Necklace(
        chain: NecklaceChain.ball,
        thickness: 0.08,
        length: _c,
        metal: m,
      ),
    ],
    [
      _w('Steel', _M.silver),
      _w('Acid lime', _M.anodizedLime),
      _w('Hot pink', _M.anodizedPink),
      _w('Oil slick', _M.oilSlick),
      _w('Copper', _M.copper),
    ],
  ),
  _preset(
    'neck_cable_chain',
    'Cable chain',
    (m, _, _) => [
      Necklace(
        chain: NecklaceChain.cable,
        thickness: 0.25,
        length: _m,
        metal: m,
      ),
    ],
    [
      _w('Silver', _M.silver),
      _w('Brass', _M.brass),
      _w('Electric blue', _M.anodizedBlue),
      _w('Black chrome', _M.blackChrome),
      _w('Pearl', _M.pearl),
    ],
  ),
  _preset(
    'neck_box_chain',
    'Box chain',
    (m, _, _) => [
      Necklace(chain: NecklaceChain.box, thickness: 0.3, length: _c, metal: m),
    ],
    [
      _w('Gold', _M.gold),
      _w('Gunmetal', _M.gunmetal),
      _w('Hot pink anodised', _M.anodizedPink),
      _w('Oil slick', _M.oilSlick),
      _w('Rose gold', _M.roseGold),
    ],
  ),
  // Layered.
  _preset(
    'neck_ball_stack',
    'Three chunky ball chains',
    (m, _, _) => [
      for (var i = 0; i < 3; i++)
        Necklace(
          chain: NecklaceChain.ball,
          thickness: 0.5,
          length: _c,
          metal: m,
        ),
    ],
    [
      _w('Polished steel', _M.silver),
      _w('Pearls', _M.pearl),
      _w('Oil slick', _M.oilSlick),
      _w('Black chrome', _M.blackChrome),
      _w('Bubblegum', _M.anodizedPink),
      _w('Copper', _M.copper),
    ],
  ),
  _preset(
    'neck_fine_five',
    'Five fine chains',
    (m, _, _) => [
      for (final len in [_c, _c, _m, _m, _l])
        Necklace(
          chain: NecklaceChain.cable,
          thickness: 0.02,
          length: len,
          metal: m,
        ),
    ],
    [
      _w('Gold', _M.gold),
      _w('Rose gold', _M.roseGold),
      _w('Oil slick', _M.oilSlick),
      _w('Electric blue', _M.anodizedBlue),
      _w('Pearl', _M.pearl),
    ],
    triangles: 150,
  ),
  _preset(
    'neck_layered_trio',
    'Layered trio: cuban, rope and a star',
    (m, c, m2) => [
      Necklace(
        chain: NecklaceChain.cuban,
        thickness: 0.5,
        length: _c,
        metal: m,
      ),
      Necklace(
        chain: NecklaceChain.rope,
        thickness: 0.25,
        length: _m,
        metal: m2,
      ),
      Necklace(
        chain: NecklaceChain.box,
        thickness: 0.15,
        length: _l,
        metal: m,
        pendant: 'big_star',
        color: c,
      ),
    ],
    [
      _w('Gold on gold, ruby', _M.gold, color: _ruby, second: _M.gold),
      _w(
        'Black chrome and lime',
        _M.blackChrome,
        color: _acid,
        second: _M.anodizedLime,
      ),
      _w('Oil slick and pearl', _M.oilSlick, color: _ice, second: _M.pearl),
      _w('Rose gold and copper', _M.roseGold, color: _teal, second: _M.copper),
      _w(
        'Silver and hot pink',
        _M.silver,
        color: _hotPink,
        second: _M.anodizedPink,
      ),
    ],
    triangles: 130,
  ),
  // Pendants.
  _preset(
    'neck_dog_tags',
    'Dog tags',
    (m, _, m2) => [
      Necklace(
        chain: NecklaceChain.ball,
        thickness: 0.06,
        length: _m,
        metal: m,
        pendant: 'dog_tags',
        pendantMetal: m2,
      ),
    ],
    [
      _w('Steel', _M.silver, second: _M.silver),
      _w('Black chrome, oil-slick tags', _M.blackChrome, second: _M.oilSlick),
      _w('Gold, gunmetal tags', _M.gold, second: _M.gunmetal),
      _w('Hot pink, pearl tags', _M.anodizedPink, second: _M.pearl),
      _w('Copper, brass tags', _M.copper, second: _M.brass),
      _w('Lime, black tags', _M.anodizedLime, second: _M.blackChrome),
    ],
  ),
  _preset(
    'neck_peace',
    'Peace sign',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.cable,
        thickness: 0.1,
        length: _m,
        metal: m,
        pendant: 'peace',
        color: c,
      ),
    ],
    [
      _w('Silver, black enamel', _M.silver, color: _ink),
      _w('Gold, sky enamel', _M.gold, color: _sky),
      _w('Oil slick, hot pink', _M.oilSlick, color: _hotPink),
      _w('Black chrome, acid lime', _M.blackChrome, color: _acid),
      _w('Copper, cream', _M.copper, color: _bone),
      _w('Electric blue, orange', _M.anodizedBlue, color: _orange),
    ],
  ),
  for (final (id, word) in const [
    ('ai', 'love'),
    ('yume', 'dream'),
    ('chikara', 'strength'),
    ('ryu', 'dragon'),
    ('samurai', 'samurai'),
  ])
    _preset(
      'neck_kanji_$id',
      'Kanji pendant: $word',
      (m, c, _) => [
        Necklace(
          chain: NecklaceChain.box,
          thickness: 0.12,
          length: _m,
          metal: m,
          pendant: 'kanji_$id',
          color: c,
        ),
      ],
      [
        _w('Gold, red lacquer', _M.gold, color: 0xFFB01820),
        _w('Silver, black lacquer', _M.silver, color: _ink),
        _w('Black chrome, acid lime', _M.blackChrome, color: _acid),
        _w('Oil slick, midnight', _M.oilSlick, color: 0xFF141830),
        _w('Rose gold, jade', _M.roseGold, color: _jade),
        _w('Pearl, violet', _M.pearl, color: _uv),
      ],
    ),
  _preset(
    'neck_big_star',
    'Big star chain',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.cuban,
        thickness: 0.45,
        length: _l,
        metal: m,
        pendant: 'big_star',
        color: c,
      ),
    ],
    [
      _w('Gold, ruby', _M.gold, color: _ruby),
      _w('Black chrome, acid stone', _M.blackChrome, color: _acid),
      _w('Oil slick, ice stone', _M.oilSlick, color: _ice),
      _w('Hot pink, lemon stone', _M.anodizedPink, color: _lemon),
      _w('Pearl, sapphire', _M.pearl, color: 0xFF2858D0),
      _w('Copper, teal stone', _M.copper, color: _teal),
    ],
  ),
  _preset(
    'neck_smiley',
    'Smiley charm',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.ball,
        thickness: 0.08,
        length: _c,
        metal: m,
        pendant: 'smiley',
        color: c,
      ),
    ],
    [
      _w('Silver, yellow', _M.silver, color: 0xFFF5D020),
      _w('Black chrome, acid green', _M.blackChrome, color: _acid),
      _w('Oil slick, orange', _M.oilSlick, color: _orange),
      _w('Electric blue, lilac', _M.anodizedBlue, color: _lilac),
      _w('Gold, mint', _M.gold, color: _mint),
      _w('Hot pink, white', _M.anodizedPink, color: _bone),
    ],
  ),
  _preset(
    'neck_heart_lock',
    'Heart lock chain',
    (m, _, m2) => [
      Necklace(
        chain: NecklaceChain.cable,
        thickness: 0.5,
        length: _c,
        metal: m,
        pendant: 'heart_lock',
        pendantMetal: m2,
      ),
    ],
    [
      _w('Silver', _M.silver, second: _M.silver),
      _w(
        'Black chrome, hot pink lock',
        _M.blackChrome,
        second: _M.anodizedPink,
      ),
      _w('Gold, pearl lock', _M.gold, second: _M.pearl),
      _w('Oil slick', _M.oilSlick, second: _M.oilSlick),
      _w('Gunmetal, copper lock', _M.gunmetal, second: _M.copper),
      _w('Electric blue, silver lock', _M.anodizedBlue, second: _M.silver),
    ],
  ),
  _preset(
    'neck_pacifier',
    'Pacifier necklace',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.ball,
        thickness: 0.12,
        length: _m,
        metal: m,
        pendant: 'pacifier',
        color: c,
      ),
    ],
    [
      _w('Hot pink', _M.silver, color: _hotPink),
      _w('Acid green on lime beads', _M.anodizedLime, color: _acid),
      _w('Sky on pearl beads', _M.pearl, color: _sky),
      _w('Orange on blue beads', _M.anodizedBlue, color: _orange),
      _w('UV purple on black beads', _M.blackChrome, color: _uv),
      _w('Lemon on pink beads', _M.anodizedPink, color: _lemon),
    ],
  ),
  // Chokers.
  _preset(
    'neck_choker_cowrie',
    'Cowrie shell choker',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.cowrie,
        thickness: 0.3,
        length: _ch,
        metal: m,
        color: c,
      ),
    ],
    [
      _w('Natural', _M.silver, color: 0xFFF2E8D2),
      _w('Bubblegum', _M.silver, color: 0xFFF2A0C0),
      _w('Sea glass', _M.silver, color: 0xFF8AD8D0),
      _w('Black pearl', _M.silver, color: 0xFF3A3444),
      _w('Sunset', _M.silver, color: 0xFFFF9A4A),
      _w('Lilac', _M.silver, color: _lilac),
    ],
  ),
  _preset(
    'neck_choker_tattoo',
    'Tattoo choker',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.tattoo,
        thickness: 0.3,
        length: _ch,
        metal: m,
        color: c,
      ),
    ],
    [
      _w('Black', _M.silver, color: _ink),
      _w('UV purple', _M.silver, color: _uv),
      _w('Acid lime', _M.silver, color: 0xFF7AC010),
      _w('Electric blue', _M.silver, color: 0xFF2A7AF0),
      _w('Blood red', _M.silver, color: 0xFFC0202A),
      _w('Hot pink', _M.silver, color: _hotPink),
    ],
  ),
  _preset(
    'neck_choker_flower',
    'Neon flower choker',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.flower,
        thickness: 0.3,
        length: _ch,
        metal: m,
        color: c,
      ),
    ],
    [
      _w('Hot pink', _M.silver, color: _hotPink),
      _w('Acid green', _M.silver, color: _acid),
      _w('Orange', _M.silver, color: _orange),
      _w('Sky blue', _M.silver, color: _sky),
      _w('UV purple', _M.silver, color: _uv),
      _w('Black daisies', _M.silver, color: 0xFF2A2630),
    ],
  ),
  _preset(
    'neck_choker_studded',
    'Studded choker',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.studded,
        thickness: 0.45,
        length: _ch,
        metal: m,
        color: c,
      ),
    ],
    [
      _w('Black, silver studs', _M.silver, color: 0xFF1B1B20),
      _w('Acid lime, black chrome studs', _M.blackChrome, color: _acid),
      _w('Hot pink, gold studs', _M.gold, color: _hotPink),
      _w('Electric blue, oil-slick studs', _M.oilSlick, color: 0xFF2048D0),
      _w('White, pearl studs', _M.pearl, color: _bone),
      _w('Blood red, gunmetal studs', _M.gunmetal, color: _blood),
    ],
  ),
  _preset(
    'neck_choker_spiked',
    'Spiked choker',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.spiked,
        thickness: 0.4,
        length: _ch,
        metal: m,
        color: c,
      ),
    ],
    [
      _w('Black, silver spikes', _M.silver, color: 0xFF1B1B20),
      _w('UV purple, oil-slick spikes', _M.oilSlick, color: 0xFF5A2B82),
      _w('White, gold spikes', _M.gold, color: _bone),
      _w('Acid lime, black chrome spikes', _M.blackChrome, color: _acid),
      _w('Orange, gunmetal spikes', _M.gunmetal, color: _orange),
    ],
  ),
  _preset(
    'neck_choker_batwing',
    'Bat-wing choker with a heart lock',
    (m, c, _) => [
      Necklace(
        chain: NecklaceChain.strap,
        thickness: 0.2,
        length: _ch,
        metal: m,
        pendant: 'bat_heart',
        color: c,
      ),
    ],
    [
      _w('Black, silver lock', _M.silver, color: _ink),
      _w('Wine, gold lock', _M.gold, color: 0xFF6A1B2F),
      _w('UV purple, oil-slick lock', _M.oilSlick, color: _uv),
      _w('White, black chrome lock', _M.blackChrome, color: _bone),
      _w('Hot pink, pearl lock', _M.pearl, color: _hotPink),
    ],
  ),
];
