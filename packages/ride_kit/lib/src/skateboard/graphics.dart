/// Deck graphics: our own pictures, worked out point by point for
/// pixel_kit to plot. Each is drawn on a deck 40 texels across and 128
/// long (nose at the top), in the deck's colour and three of its own.
/// Words are made up; nothing here is anyone's logo or character.
library;

import 'dart:math' as math;

import '../pix.dart';
import 'graphics_art.dart';

/// The colours a graphic is drawn in.
class GraphicInk {
  const GraphicInk(
    this.deck,
    this.a,
    this.b,
    this.c, {
    this.clearFrom = 14,
    this.clearTo = 114,
  });
  final int deck, a, b, c;

  /// The stretch of the deck (y, nose at 0) that nothing bolted on
  /// hides: between the trucks. Words keep to it.
  final double clearFrom, clearTo;
}

/// A graphic's colour at a point, or null where the deck shows.
typedef GraphicArt = int? Function(
  GraphicInk k,
  double x,
  double y,
  String word,
);

/// The made-up words the big type graphic can say.
const graphicWords = ['ZORBO', 'GLOMP', 'KWAZI', 'SNERK', 'FLUMP', 'WOBBA'];

/// Words read along the board (tail to nose, tops towards the left of
/// the page: upright when the board lies nose to the right).
bool _word(
  String text,
  double x,
  double y, {
  required double from,
  required double cell,
  double top = 7.5,
  double high = 5,
}) => textInk(text, (from - y) / cell, (x - top) / high);

int? _spiral(GraphicInk k, double x, double y, String w) {
  final dx = x - 20, dy = (y - 64) * 0.62;
  final r = math.sqrt(dx * dx + dy * dy);
  if (r < 1.6) return k.c;
  final v = math.log(r + 1.5) * 2.7 + math.atan2(dy, dx) / math.pi;
  return v.floor().isEven ? k.a : k.b;
}

int? _opStripes(GraphicInk k, double x, double y, String w) {
  // Stripes that swell over two bulges and ripple between them.
  var pos = y + 2.6 * math.sin(x * 0.32);
  for (final cy in [36.0, 94.0]) {
    final dx = (x - 20) / 19, dy = (y - cy) / 26;
    final q = dx * dx + dy * dy;
    if (q < 1) pos -= 15 * dy * (1 - q) * (1 - q);
  }
  return (pos / 4.4).floor().isEven ? k.a : k.b;
}

int? _swirl(GraphicInk k, double x, double y, String w) {
  final tx = x.floor(), ty = y.floor();
  if (hash01(tx, ty, 21) < 0.012) return paperWhite;
  final t =
      0.5 +
      0.27 * math.sin(x * 0.17 + 2.4 * math.sin(y * 0.05)) +
      0.23 * math.sin(y * 0.075 + x * 0.1 + 1.3);
  final stops = [k.a, k.b, k.c, k.deck];
  final f = t.clamp(0.0, 0.999) * 3;
  final i = f.floor();
  return dither(x, y, f - i) ? stops[i + 1] : stops[i];
}

int? _flames(GraphicInk k, double x, double y, String w) {
  // Hot-rod flames from the nose, licking back towards the tail.
  final xx = x + 2.6 * math.sin(y * 0.085);
  bool lick(double high, double phase, double wide) =>
      y <
      high *
          (0.3 +
              0.7 *
                  math
                      .pow(math.sin(xx * math.pi / wide + phase).abs(), 0.75)
                      .toDouble());
  if (lick(40, 0.9, 13)) return k.c;
  if (lick(60, 0.5, 13.5)) return k.b;
  if (lick(82, 0.2, 14)) return k.a;
  return null;
}

int? _portrait(GraphicInk k, double x, double y, String w) {
  // Cut paper: flat shapes, each with its black shadow a little off.
  bool head(double px, double py) => inEllipse(px, py, 20, 57, 10.5, 14.5);
  bool hawk(double px, double py) {
    for (var i = 0; i < 5; i++) {
      final cx = 12.0 + i * 4, tip = 22.0 + (i - 2).abs() * 3;
      if (inPoly(px, py, [
        (cx - 3, 46),
        (cx + (i - 2) * 1.2, tip),
        (cx + 3, 46),
      ])) {
        return true;
      }
    }
    return false;
  }

  bool coat(double px, double py) => inPoly(px, py, [
    (1, 114),
    (7, 84),
    (16, 79),
    (24, 79),
    (33, 84),
    (39, 114),
  ]);
  // Strips of torn paper top and bottom, blocked out like cut letters.
  if (y > 5 && y < 15) {
    final cell = (x / 5).floor();
    return (x % 5) < 4 && y > 6.5 && y < 13.5 && cell.isOdd ? inkBlack : k.b;
  }
  if (y > 117 && y < 125) {
    return ((x + y * 0.5) / 4).floor().isEven ? k.a : inkBlack;
  }
  if (inEllipse(x, y, 13.5, 58, 2.6, 2) || inEllipse(x, y, 26.5, 58, 2.6, 2)) {
    return y < 58.4 ? paperWhite : inkBlack; // the glint on the shades
  }
  if (x > 9.5 && x < 30.5 && y > 55 && y < 61 && head(x, y - 2)) {
    return inkBlack;
  }
  if (x > 15 && x < 25.5 && y > 66.5 && y < 68.3) return inkBlack;
  if (inPoly(x, y, [(20, 60), (18.6, 64.4), (21.6, 64.4)])) return k.c;
  if (head(x, y)) return paperWhite;
  if (hawk(x, y)) return k.b;
  // The collar's points over the coat.
  if (inPoly(x, y, [(14, 80), (20, 92), (16, 96), (9, 84)]) ||
      inPoly(x, y, [(26, 80), (20, 92), (24, 96), (31, 84)])) {
    return inkBlack;
  }
  if (x > 16.5 && x < 23.5 && y > 68 && y < 86) return paperWhite;
  if (coat(x, y)) return k.a;
  if (head(x - 1.6, y - 1.6) ||
      hawk(x - 1.6, y - 1.6) ||
      coat(x - 1.6, y - 1.6)) {
    return inkBlack;
  }
  if (inEllipse(x, y, 20, 54, 18, 24)) {
    return k.c; // the sun behind
  }
  return null;
}

int? _skull(GraphicInk k, double x, double y, String w) {
  bool bone(double g) =>
      inEllipse(x, y, 20, 52, 12 + g, 13 + g) ||
      (x > 13.5 - g && x < 26.5 + g && y > 58 && y < 75 + g);
  // The ribbon under it, with forked ends.
  bool ribbon(double g) =>
      (x > 5 - g && x < 35 + g && y > 82 - g && y < 91 + g) &&
      !inPoly(x, y, [(5 - g, 84.5), (8.5 - g, 86.5), (5 - g, 88.5)]) &&
      !inPoly(x, y, [(35 + g, 84.5), (31.5 + g, 86.5), (35 + g, 88.5)]);
  if (inEllipse(x, y, 15, 53.5, 3.6, 4.2) ||
      inEllipse(x, y, 25, 53.5, 3.6, 4.2)) {
    return inEllipse(x, y, 15.8, 54.4, 1.2, 1.2) ||
            inEllipse(x, y, 25.8, 54.4, 1.2, 1.2)
        ? k.c
        : inkBlack;
  }
  if (inPoly(x, y, [(20, 58.5), (17.8, 64), (22.2, 64)])) return inkBlack;
  if (bone(0)) {
    if (y > 67 && y < 68) return inkBlack;
    if (y >= 68 && ((x - 13.5) % 3.25) < 0.7) return inkBlack;
    // Flash shading: hatching down one side.
    if (x > 27 && y < 60 && ((x + y) % 2.4) < 0.8) return inkBlack;
    return paperWhite;
  }
  if (bone(1.3)) return inkBlack;
  if (ribbon(0)) return k.a;
  if (ribbon(1.2)) return inkBlack;
  for (final (cx, cy, r) in [
    (8.0, 30.0, 4.5),
    (32.0, 34.0, 3.5),
    (9.0, 104.0, 3.5),
    (31.0, 100.0, 4.5),
    (20.0, 114.0, 3.0),
    (20.0, 24.0, 3.0),
  ]) {
    if (inStar(x, y, cx, cy, r, points: 4, inner: 0.32)) return k.b;
    if (inStar(x, y, cx, cy, r + 1.6, points: 4, inner: 0.42)) return inkBlack;
  }
  return null;
}

int? _kawaii(GraphicInk k, double x, double y, String w) {
  bool body(double g) =>
      inEllipse(x, y, 20, 64, 15.5 + g, 30 + g) ||
      inEllipse(x, y, 9.5, 37, 5 + g, 6 + g) ||
      inEllipse(x, y, 30.5, 37, 5 + g, 6 + g);
  if (body(0)) {
    for (final cx in [13.0, 27.0]) {
      if (inEllipse(x, y, cx - 1.1, 56.6, 1.1, 1.2)) return paperWhite;
      if (inEllipse(x, y, cx, 58, 3.2, 3.6)) return inkBlack;
      if (inEllipse(x, y, cx - 3.2 + (cx - 20) * 0.3, 64.5, 2.8, 1.7)) {
        return k.b;
      }
    }
    // A little cat's mouth.
    for (final cx in [18.4, 21.6]) {
      final dx = x - cx, dy = y - 63.6;
      final d = math.sqrt(dx * dx + dy * dy);
      if (dy > 0 && (d - 1.6).abs() < 0.55) return inkBlack;
    }
    if (inEllipse(x, y, 20, 82, 7.5, 9)) return k.c;
    return k.a;
  }
  if (body(1.4)) return inkBlack;
  for (final (cx, cy) in [(7.0, 108.0), (33.0, 16.0)]) {
    if (inHeart(x, y, cx, cy, 3.4)) return k.b;
  }
  for (final (cx, cy) in [
    (33.0, 104.0),
    (7.0, 20.0),
    (20.0, 118.0),
    (20.0, 10.0),
  ]) {
    if (inStar(x, y, cx, cy, 3.4, points: 4, inner: 0.3)) return k.c;
  }
  return null;
}

const _branch = <(double, double)>[
  (5, 126),
  (14, 98),
  (12, 72),
  (24, 48),
  (22, 22),
  (30, 2),
];
const _twigs = <(double, double, double, double)>[
  (14, 98, 29, 88),
  (12, 72, 3, 58),
  (24, 48, 35, 37),
  (22, 22, 12, 12),
];
const _blossoms = <(double, double, double)>[
  (29, 88, 4.6),
  (3.5, 58, 4.2),
  (35, 37, 4.4),
  (12, 12, 4.4),
  (14, 98, 3.6),
  (24, 48, 4.8),
  (17, 62, 3.6),
  (22, 22, 3.8),
  (8, 112, 3.4),
  (27, 8, 3.2),
  (23, 76, 3.2),
];

int? _sakura(GraphicInk k, double x, double y, String w) {
  for (final (cx, cy, r) in _blossoms) {
    final dx = x - cx, dy = y - cy;
    if (dx.abs() > r + 1 || dy.abs() > r + 1) continue;
    if (dx * dx + dy * dy < r * r * 0.07) return k.b;
    for (var p = 0; p < 5; p++) {
      final a = p * math.pi * 2 / 5 + cx;
      if (inEllipse(
        x,
        y,
        cx + math.sin(a) * r * 0.55,
        cy - math.cos(a) * r * 0.55,
        r * 0.5,
        r * 0.5,
      )) {
        // A notch of the darker pink at each petal's root.
        return dx * dx + dy * dy < r * r * 0.2 ? k.b : k.a;
      }
    }
  }
  for (var i = 0; i + 1 < _branch.length; i++) {
    final (ax, ay) = _branch[i];
    final (bx, by) = _branch[i + 1];
    if (toLine(x, y, ax, ay, bx, by) < 1.5 - i * 0.14) return k.c;
  }
  for (final (ax, ay, bx, by) in _twigs) {
    if (toLine(x, y, ax, ay, bx, by) < 0.7) return k.c;
  }
  // Petals on the wind.
  final cx = (x / 9).floor(), cy = (y / 11).floor();
  if (hash01(cx, cy, 31) < 0.3) {
    final px = cx * 9 + 2 + hash01(cx, cy, 32) * 5,
        py = cy * 11 + 2 + hash01(cx, cy, 33) * 7;
    if (inEllipse(x, y, px, py, 1.3, 0.8)) return k.a;
  }
  return null;
}

int? _galaxy(GraphicInk k, double x, double y, String w) {
  final tx = x.floor(), ty = y.floor();
  // A ringed planet and its shadow side.
  final dx = x - 25, dy = y - 60;
  final ring = (dx * 0.94 + dy * 0.34), across = (-dx * 0.34 + dy * 0.94) * 3.2;
  final rr = math.sqrt(ring * ring + across * across);
  final planet = dx * dx + dy * dy < 21;
  if (rr > 7.4 && rr < 9.4 && !(planet && across < 0)) return paperWhite;
  if (planet) return dx + dy * 0.6 > 1.8 ? k.b : k.deck;
  final s = hash01(tx, ty, 41);
  if (s < 0.022) return paperWhite;
  for (final (cx, cy) in [
    (8.0, 18.0),
    (11.0, 84.0),
    (31.0, 108.0),
    (33.0, 66.0),
  ]) {
    if (inStar(x, y, cx, cy, 2.6, points: 4, inner: 0.2)) return paperWhite;
  }
  // Clouds of two colours over the dark.
  final n1 = softNoise(x / 9, y / 15, 1), n2 = softNoise(x / 7 + 5, y / 12, 2);
  if (n1 > 0.5 && dither(x, y, (n1 - 0.5) * 3.2)) return k.a;
  if (n2 > 0.52 && dither(x, y, (n2 - 0.52) * 3)) return k.b;
  return k.c;
}

int? _type(GraphicInk k, double x, double y, String word) {
  if (y < 7 || y > 121) return k.c;
  if ((y > 9 && y < 11) || (y > 117 && y < 119)) return k.b;
  // The word sits between the trucks, squeezed if it has to be. Its
  // cells are whole texels when they fit (even strokes at the PS1's
  // one texel a unit), and it is never much taller than it is wide.
  final room = k.clearTo - k.clearFrom - 1;
  final fit = room / textCells(word);
  final cell = fit >= 2 ? math.min(4.0, fit.floorToDouble()) : fit;
  final high = (cell + 2).floorToDouble().clamp(3.0, 5.0);
  final top = ((40 - high * 5) / 2).roundToDouble();
  final from = ((k.clearFrom + k.clearTo) / 2 + textCells(word) * cell / 2)
      .roundToDouble();
  bool ink(double ox, double oy) =>
      _word(word, x - ox, y - oy, from: from, cell: cell, top: top, high: high);
  if (ink(0, 0)) return k.a;
  // A block shadow, down and towards the tail.
  for (final o in [1.0, 2.0]) {
    if (ink(o, o)) return k.b;
  }
  return null;
}

int? _floral(GraphicInk k, double x, double y, String w) {
  int? best;
  for (var row = -1; row < 7; row++) {
    final cx = row.isEven ? 10.0 : 30.0, cy = 10.0 + row * 21;
    final dx = x - cx, dy = y - cy;
    if (dx.abs() > 16 || dy.abs() > 16) continue;
    final turn = row * 0.9;
    // The stamen, then five wide petals, then the leaves behind.
    if (toLine(
          x,
          y,
          cx,
          cy,
          cx + math.sin(turn) * 6.5,
          cy - math.cos(turn) * 6.5,
        ) <
        0.7) {
      return k.c;
    }
    if (dx * dx + dy * dy < 3.2) return k.b;
    for (var p = 0; p < 5; p++) {
      final a = turn + p * math.pi * 2 / 5;
      final px = cx + math.sin(a) * 4.6, py = cy - math.cos(a) * 4.6;
      if (inEllipse(x, y, px, py, 3.7, 3.7)) {
        return toLine(x, y, cx, cy, px, py) < 0.45 ? k.b : k.a;
      }
    }
    for (final side in [-1.0, 1.0]) {
      final a = turn + 1.9 * side;
      final lx = cx + math.sin(a) * 9.5, ly = cy - math.cos(a) * 9.5;
      final ux = math.sin(a), uy = -math.cos(a);
      final along = (x - lx) * ux + (y - ly) * uy,
          off = -(x - lx) * uy + (y - ly) * ux;
      if ((along / 6.5) * (along / 6.5) + (off / 2.8) * (off / 2.8) <= 1) {
        // A split leaf: its vein and two cuts show the deck.
        best = off.abs() < 0.4 || ((along % 2.6).abs() < 0.5 && off.abs() > 1.2)
            ? null
            : k.c;
      }
    }
  }
  return best;
}

int? _racing(GraphicInk k, double x, double y, String w) {
  // A numbered roundel over off-centre stripes.
  final dx = x - 20, dy = (y - 62) * 1.02;
  final d = math.sqrt(dx * dx + dy * dy);
  if (d < 10.5) {
    if (textInk('7', (68 - y) / 2.4, (x - 14) / 2.4)) return inkBlack;
    return paperWhite;
  }
  if (d < 12.2) return inkBlack;
  if (x > 8 && x < 17) return k.a;
  if (x > 18.6 && x < 21) return k.b;
  if (x > 22.6 && x < 25) return k.c;
  // A chevron by the tail.
  final v = y - 104 - (x - 20).abs() * 0.7;
  if (v > 0 && v < 4) return k.b;
  if (v > 6 && v < 10) return k.c;
  return null;
}

/// A graphic: its picture and ready-made colourways (deck, then its
/// three colours).
class DeckGraphic {
  const DeckGraphic(this.id, this.label, this.art, this.ways, {this.note = ''});
  final String id, label, note;
  final GraphicArt art;
  final List<(String, GraphicInk)> ways;
}

const _k = inkBlack, _w = paperWhite;

/// Every deck graphic. Colourways are bold on purpose; at most one of
/// each is the expected one.
const deckGraphics = <DeckGraphic>[
  DeckGraphic('spiral', 'Op-art spiral', _spiral, [
    ('Hypno', GraphicInk(_w, _k, _w, 0xFFFF3B6B)),
    ('Citrus', GraphicInk(0xFFFFD21F, 0xFF7A3FE0, 0xFFFFD21F, 0xFFFF7A1A)),
    ('Lagoon', GraphicInk(0xFF19B5C8, 0xFFFF5A4F, 0xFFB6F032, 0xFF2447D6)),
  ]),
  DeckGraphic('opStripes', 'Op-art stripes', _opStripes, [
    ('Ripple', GraphicInk(_w, _k, _w, _k)),
    ('Melon', GraphicInk(0xFF1FCB8B, 0xFFFF3B6B, 0xFF1FCB8B, _k)),
    ('Dusk', GraphicInk(0xFFFF7A1A, 0xFF2447D6, 0xFFFF7ACB, _k)),
  ]),
  DeckGraphic('swirl', 'Airbrush swirl', _swirl, [
    ('Sorbet', GraphicInk(0xFFFFD21F, 0xFFFF3B6B, 0xFFFF7A1A, 0xFF7A3FE0)),
    ('Reef', GraphicInk(0xFFB6F032, 0xFF2447D6, 0xFF19B5C8, 0xFFFF7ACB)),
    ('Ember', GraphicInk(_k, 0xFFFFD21F, 0xFFFF5A4F, 0xFF7A3FE0)),
  ]),
  DeckGraphic('flames', 'Flames', _flames, [
    ('Hot rod', GraphicInk(_k, 0xFFE2261C, 0xFFFF7A1A, 0xFFFFD21F)),
    ('Ghost', GraphicInk(0xFF7A3FE0, 0xFF19B5C8, 0xFFB6F032, _w)),
    ('Candy', GraphicInk(0xFFFFD21F, 0xFFFF3B6B, 0xFFFF7ACB, _w)),
  ]),
  DeckGraphic('portrait', 'Cut-paper portrait', _portrait, [
    ('Zine', GraphicInk(0xFFFF3B6B, 0xFF2447D6, 0xFFB6F032, 0xFFFFD21F)),
    ('Photocopy', GraphicInk(_w, _k, 0xFFE2261C, 0xFFC0C4CC)),
    ('Acid', GraphicInk(0xFF19B5C8, 0xFFFF7A1A, 0xFFFF7ACB, 0xFFB6F032)),
  ], note: 'Nobody in particular.'),
  DeckGraphic('skull', 'Tattoo-flash skull', _skull, [
    ('Parlour', GraphicInk(0xFFF4E3B8, 0xFFE2261C, 0xFF1FCB8B, 0xFFE2261C)),
    ('Midnight', GraphicInk(0xFF2447D6, 0xFFFFD21F, 0xFFFF7ACB, 0xFF19B5C8)),
    ('Slime', GraphicInk(0xFFB6F032, 0xFF7A3FE0, 0xFFFF7A1A, 0xFFFF3B6B)),
  ]),
  DeckGraphic('kawaii', 'Kawaii face', _kawaii, [
    ('Mochi', GraphicInk(0xFF19B5C8, _w, 0xFFFF7ACB, 0xFFFFD21F)),
    ('Peach', GraphicInk(0xFF7A3FE0, 0xFFFFB38A, 0xFFFF3B6B, _w)),
    ('Matcha', GraphicInk(0xFFFF7ACB, 0xFFB6F032, 0xFFFF7A1A, _w)),
  ]),
  DeckGraphic('sakura', 'Sakura branch', _sakura, [
    ('Spring', GraphicInk(_w, 0xFFFF9CC8, 0xFFE2457A, 0xFF4A2E22)),
    ('Night market', GraphicInk(_k, 0xFFFF7ACB, 0xFFFFD21F, 0xFF19B5C8)),
    ('Sherbet', GraphicInk(0xFF1FCB8B, _w, 0xFFFF7A1A, 0xFF2447D6)),
  ]),
  DeckGraphic('galaxy', 'Galaxy', _galaxy, [
    ('Nebula', GraphicInk(0xFFFF7A1A, 0xFFFF3BB0, 0xFF19B5C8, 0xFF1A1440)),
    ('Aurora', GraphicInk(0xFFFFD21F, 0xFF1FCB8B, 0xFF7A3FE0, 0xFF0C2238)),
    ('Supernova', GraphicInk(0xFF19B5C8, 0xFFFF7A1A, 0xFFFFD21F, 0xFF40102A)),
  ]),
  DeckGraphic('type', 'Big type', _type, [
    ('Loud', GraphicInk(0xFFFFD21F, 0xFFFF3B6B, _k, 0xFF2447D6)),
    ('Arcade', GraphicInk(_k, 0xFFB6F032, 0xFFFF3B6B, 0xFF7A3FE0)),
    ('Milk', GraphicInk(_w, 0xFF2447D6, 0xFFFF7A1A, 0xFF1FCB8B)),
  ], note: 'One of our own made-up words.'),
  DeckGraphic('floral', 'Hawaiian floral', _floral, [
    ('Luau', GraphicInk(0xFF2447D6, 0xFFFF3B6B, 0xFFFFD21F, 0xFF1FCB8B)),
    ('Papaya', GraphicInk(0xFFFF7A1A, _w, 0xFFFF3B6B, 0xFF7A3FE0)),
    ('Moonlight', GraphicInk(_k, 0xFF19B5C8, _w, 0xFFFF7ACB)),
  ]),
  DeckGraphic('racing', 'Racing stripes', _racing, [
    ('Seventies', GraphicInk(0xFFF4E3B8, 0xFFE2661C, 0xFF8A4A1E, 0xFFE8B21F)),
    ('Jet', GraphicInk(0xFF19B5C8, 0xFFFF3B6B, 0xFFFFD21F, _w)),
    ('Grape', GraphicInk(0xFF7A3FE0, 0xFFB6F032, _w, 0xFFFF7A1A)),
  ], note: 'The first colourway is the period one.'),
  // Owner Art: after the owner's own pictures (see `graphics_art.dart`).
  DeckGraphic('ownerSkull', 'Stitched skull (Owner Art)', ownerSkullArt, [
    ('Paint-splashed', GraphicInk(_k, 0xFFD8322E, 0xFF7A3A9E, 0xFFE0B43A)),
    ('Acid', GraphicInk(0xFFC8F03A, 0xFFFF3E9A, 0xFF2440D0, 0xFFFF8A2A)),
    ('Ice', GraphicInk(0xFF5A2AC8, 0xFF3AC8E8, 0xFFFF7AC0, 0xFFF2E03A)),
  ]),
  DeckGraphic('ownerMarble', 'Marbled face (Owner Art)', ownerMarbleArt, [
    ('Cobalt', GraphicInk(0xFFF2E6C4, 0xFF1E3FC0, 0xFF1FA79A, 0xFFF2C81E)),
    ('Sherbet', GraphicInk(0xFFBFF2D8, 0xFFFF3E9A, 0xFFFF8A2A, 0xFFB9A2F2)),
    ('Toxic', GraphicInk(0xFFB8F02A, 0xFF6A2AD8, _k, 0xFFFF5A2A)),
  ]),
  DeckGraphic('ownerSpray', 'Sprayed frown (Owner Art)', ownerSprayArt, [
    ('Yellow haze', GraphicInk(_w, 0xFFF2DC3A, 0xFF3A6AD8, _k)),
    ('Bubblegum', GraphicInk(0xFFFFF6C8, 0xFFFF7AC0, 0xFF2AD8E8, 0xFF1C2FB0)),
    ('Night', GraphicInk(_k, 0xFF5A2AC8, 0xFFFF3E9A, 0xFFC8F03A)),
  ]),
  DeckGraphic('ownerSpring', 'Spring head (Owner Art)', ownerSpringArt, [
    ('Marker red', GraphicInk(_w, 0xFFD8262E, 0xFF8E1420, 0xFFD8262E)),
    ('Teal', GraphicInk(0xFFF2E86A, 0xFF14B8A6, 0xFF0C6E78, 0xFFFF7AC0)),
    ('Grape', GraphicInk(0xFFFF8A2A, 0xFF8A4AF0, 0xFF4A1E9E, 0xFFB8F8D8)),
  ]), // Street JP: deck versions of character_kit's `street_*` prints.
  DeckGraphic('streetOni', 'Sprayed oni (Street JP)', streetOniArt, [
    ('Concrete', GraphicInk(0xFFB8B4AA, 0xFFD8322E, 0xFF8E1420, 0xFF8A867C)),
    ('Ember', GraphicInk(_k, 0xFFFF5A1E, 0xFFF2C81E, 0xFF5A1E2A)),
    ('Mint', GraphicInk(0xFF5A2AC8, 0xFF3AE8B4, 0xFFFF3E9A, 0xFF7A4AE8)),
  ]),
  DeckGraphic('streetCat', 'Wall cat (Street JP)', streetCatArt, [
    ('Calico', GraphicInk(0xFFF2E6C4, 0xFFE8862A, 0xFFE8D03A, 0xFF9A968E)),
    ('Dusk', GraphicInk(0xFF2A1E6E, 0xFFFF5AA8, 0xFFFFC23A, 0xFF6A4AD8)),
    ('Mint', GraphicInk(0xFFA8F0D0, 0xFFFF6A3A, 0xFF2440D0, 0xFF1FA79A)),
  ]),
  DeckGraphic('streetStickers', 'Sticker bomb (Street JP)', streetStickersArt, [
    ('Street', GraphicInk(_k, 0xFF2AB86A, 0xFFF2C81E, 0xFFE0322E)),
    ('Candy', GraphicInk(0xFFFF7AC0, 0xFF2AD8E8, 0xFFF6EC7A, 0xFF7A4AE8)),
    ('Lime', GraphicInk(0xFFC8F03A, 0xFF2440D0, 0xFFFF8A2A, 0xFFFF3E9A)),
  ]),
  DeckGraphic('streetPoster', 'MOON SNAX (Street JP)', streetPosterArt, [
    ('Night shop', GraphicInk(0xFF1C2FB0, 0xFFF2E03A, 0xFFFF3E9A, 0xFF3A56E0)),
    ('Sunset', GraphicInk(0xFF3A1458, 0xFFFF8A2A, 0xFF2AD8E8, 0xFF6A1E8E)),
    ('Late show', GraphicInk(_k, 0xFF3AE8B4, 0xFFFF5A1E, 0xFF2A2A3A)),
  ]),
];

DeckGraphic? deckGraphic(String id) {
  for (final g in deckGraphics) {
    if (g.id == id) return g;
  }
  return null;
}
