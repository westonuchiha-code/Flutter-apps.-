// Album cover for "Polygon Phishing" by Professor Polyangle (the Polygon
// Skies soundtrack), version 2: drawn in code with pixel_kit (Pixel Forge's
// engine), in the owner's own painting style translated to pixels: thick
// wobbly black brush outlines with an offset coloured echo line, flat punchy
// colour fields with dry-brush hatching, a big profile face with one almond
// eye, a huge curled nose and zigzag teeth, and doodles (stars, circled X's,
// triangles, squiggles) all around. (Version 1 is cover_v1_make_cover.dart.)
//
// 256x256 native, one Pixel Forge layer per part. Run from apps/chip_tracker:
//
//   dart run tool/polygon_skies/cover/make_cover.dart
//
// Writes next to this file: cover.pixel_sprite.json (open it in Pixel Forge),
// cover.palette.json, cover_256.png and cover_1280.png (x5, nearest).
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';

const size = 256;

// ---- Palette: bold, few, flat (after the owner's paintings) ----
const black = 0xFF14110F;
const navy = 0xFF1C2A6B;
const cobalt = 0xFF1F4FB5;
const sky = 0xFF4FA3D8;
const skyL = 0xFFA9D8F0;
const teal = 0xFF1E9A8A;
const mint = 0xFF5FD3A8;
const lime = 0xFF8CC63F;
const sun = 0xFFF5C518;
const orange = 0xFFF08A20;
const pink = 0xFFF0508C;
const pinkL = 0xFFF79AB8;
const paper = 0xFFF2D4AC;
const paperD = 0xFFE3BC8C;
const cream = 0xFFFFF3DC;
const brown = 0xFF8A6A4A;
const purple = 0xFF7A2F86;

final rnd = math.Random(2026);

typedef Pt = (double, double);

/// Points from a flat list [x0, y0, x1, y1, ...].
List<Pt> P(List<num> v) => [
  for (var i = 0; i < v.length; i += 2) (v[i].toDouble(), v[i + 1].toDouble()),
];

class Layer {
  Layer(this.name) : px = Uint32List(size * size);
  final String name;
  final Uint32List px;

  /// Drawing transform (design coordinates -> pixels): scale about
  /// ([ax], [ay]) to ([ox], [oy]). Lets a part be drawn big and sized to fit.
  double sc = 1, ax = 0, ay = 0, ox = 0, oy = 0;
  Layer at2(double sc, double ax, double ay, double ox, double oy) {
    this.sc = sc;
    this.ax = ax;
    this.ay = ay;
    this.ox = ox;
    this.oy = oy;
    return this;
  }

  Pt m(Pt p) => ((p.$1 - ax) * sc + ox, (p.$2 - ay) * sc + oy);

  int at(int x, int y) =>
      x < 0 || y < 0 || x >= size || y >= size ? 0 : px[y * size + x];

  void put(int x, int y, int col) {
    if (x < 0 || y < 0 || x >= size || y >= size) return;
    px[y * size + x] = col;
  }

  /// Even-odd polygon fill at pixel centres.
  void fill(List<Pt> src, int col) {
    final pts = [for (final p in src) m(p)];
    var minY = size, maxY = 0;
    for (final p in pts) {
      minY = math.min(minY, p.$2.floor());
      maxY = math.max(maxY, p.$2.ceil());
    }
    for (var y = math.max(0, minY); y <= math.min(size - 1, maxY); y++) {
      final yc = y + 0.5;
      final xs = <double>[];
      for (var i = 0; i < pts.length; i++) {
        final a = pts[i], b = pts[(i + 1) % pts.length];
        if ((a.$2 <= yc && b.$2 > yc) || (b.$2 <= yc && a.$2 > yc)) {
          xs.add(a.$1 + (yc - a.$2) / (b.$2 - a.$2) * (b.$1 - a.$1));
        }
      }
      xs.sort();
      for (var i = 0; i + 1 < xs.length; i += 2) {
        for (
          var x = (xs[i] - 0.5).ceil();
          x <= (xs[i + 1] - 0.5).floor();
          x++
        ) {
          put(x, y, col);
        }
      }
    }
  }

  void disc(double cx, double cy, double r, int col, {double dry = 0}) {
    final c = m((cx, cy));
    _disc(c.$1, c.$2, r * sc, col, dry: dry);
  }

  void _disc(double cx, double cy, double r, int col, {double dry = 0}) {
    for (var y = (cy - r).floor(); y <= (cy + r).ceil(); y++) {
      for (var x = (cx - r).floor(); x <= (cx + r).ceil(); x++) {
        final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
        final d2 = dx * dx + dy * dy;
        if (d2 > r * r) continue;
        if (dry > 0 && r > 1.4 && d2 > (r - 1.1) * (r - 1.1)) {
          if (rnd.nextDouble() < dry) continue;
        }
        put(x, y, col);
      }
    }
  }

  /// A brushed line along [pts]: round brush [w] wide, a hand wobble, and
  /// dry-brush gaps along the edges.
  void stroke(
    List<Pt> pts,
    double w,
    int col, {
    double dry = 0.18,
    double wobble = 0.7,
    bool closed = false,
  }) {
    final src = closed ? [...pts, pts.first] : pts;
    final path = [for (final p in src) m(p)];
    w *= sc;
    final ph1 = rnd.nextDouble() * 6, ph2 = rnd.nextDouble() * 6;
    var s = 0.0;
    for (var i = 0; i + 1 < path.length; i++) {
      final a = path[i], b = path[i + 1];
      final len = math.sqrt(
        math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2),
      );
      final n = math.max(1, (len * 2).ceil());
      for (var k = 0; k <= n; k++) {
        final t = k / n;
        final x = a.$1 + (b.$1 - a.$1) * t, y = a.$2 + (b.$2 - a.$2) * t;
        final ss = s + len * t;
        final ox = math.sin(ss * 0.23 + ph1) * wobble;
        final oy = math.cos(ss * 0.19 + ph2) * wobble;
        _disc(x + ox, y + oy, w / 2, col, dry: dry);
      }
      s += len;
    }
  }

  /// A closed wobbly shape: coloured echo line offset beside it, flat fill,
  /// thick black outline. Returns the jittered points.
  List<Pt> shape(
    List<Pt> pts,
    int fillCol, {
    double w = 3.6,
    int? echo,
    double ex = 3,
    double ey = 3,
    double jit = 1.0,
    double step = 9,
  }) {
    final j = jitter(pts, jit, step);
    if (echo != null) {
      stroke(
        [for (final p in j) (p.$1 + ex, p.$2 + ey)],
        2.2,
        echo,
        closed: true,
        dry: 0.2,
      );
    }
    fill(j, fillCol);
    return j;
  }

  void outline(List<Pt> j, {double w = 3.6, int col = black}) =>
      stroke(j, w, col, closed: true);

  /// Rough brush hatching over the pixels that are [base] right now.
  void hatch(
    int base,
    int col, {
    double ang = 0.8,
    double gap = 5,
    double thick = 1.6,
    double dry = 0.22,
    int x0 = 0,
    int y0 = 0,
    int x1 = size,
    int y1 = size,
  }) {
    final ca = math.cos(ang), sa = math.sin(ang);
    final a = m((x0.toDouble(), y0.toDouble()));
    final b = m((x1.toDouble(), y1.toDouble()));
    final xa = math.max(0, a.$1.floor()), xb = math.min(size, b.$1.ceil());
    final ya = math.max(0, a.$2.floor()), yb = math.min(size, b.$2.ceil());
    for (var y = ya; y < yb; y++) {
      for (var x = xa; x < xb; x++) {
        if (at(x, y) != base) continue;
        final v = -x * sa + y * ca;
        final u = x * ca + y * sa + math.sin(v * 0.35) * 0.9;
        final ph = u - (u / gap).floorToDouble() * gap;
        if (ph < thick && rnd.nextDouble() > dry) put(x, y, col);
      }
    }
  }

  void speckle(int base, int col, double prob) {
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (at(x, y) == base && rnd.nextDouble() < prob) put(x, y, col);
      }
    }
  }
}

List<Pt> jitter(List<Pt> pts, double jit, double step) {
  final out = <Pt>[];
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i], b = pts[(i + 1) % pts.length];
    final len = math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2));
    final n = math.max(1, (len / step).round());
    for (var k = 0; k < n; k++) {
      final t = k / n;
      final j = k == 0 ? jit * 0.4 : jit;
      out.add((
        a.$1 + (b.$1 - a.$1) * t + (rnd.nextDouble() - 0.5) * 2 * j,
        a.$2 + (b.$2 - a.$2) * t + (rnd.nextDouble() - 0.5) * 2 * j,
      ));
    }
  }
  return out;
}

List<Pt> circle(double cx, double cy, double r, {int n = 18, double sq = 1}) =>
    [
      for (var i = 0; i < n; i++)
        (
          cx + math.cos(i / n * math.pi * 2) * r,
          cy + math.sin(i / n * math.pi * 2) * r * sq,
        ),
    ];

List<Pt> starPts(double cx, double cy, double r) => [
  for (var i = 0; i < 5; i++)
    (
      cx + math.cos(-math.pi / 2 + i * 4 * math.pi / 5) * r,
      cy + math.sin(-math.pi / 2 + i * 4 * math.pi / 5) * r,
    ),
];

/// A thick brushed star (drawn in one go, like the paintings' stars).
void star(Layer l, double cx, double cy, double r, int col, {int? echo}) {
  if (echo != null) {
    l.stroke(
      [for (final p in starPts(cx + 2, cy + 2, r)) p],
      2,
      echo,
      closed: true,
    );
  }
  l.stroke(starPts(cx, cy, r), 3, col, closed: true);
}

/// A circle with an X in it (the owner's mark).
void circledX(
  Layer l,
  double cx,
  double cy,
  double r,
  int ring,
  int echo,
  int xcol,
) {
  l.disc(cx, cy, r + 1.5, ring);
  l.stroke(circle(cx + 1, cy + 1, r - 1), 1.6, echo, closed: true);
  l.disc(cx, cy, r - 3.2, paper);
  l.stroke([(cx - r + 2, cy - r + 2), (cx + r - 2, cy + r - 2)], 2.4, xcol);
  l.stroke([(cx + r - 2, cy - r + 2), (cx - r + 2, cy + r - 2)], 2.4, xcol);
}

void squiggle(
  Layer l,
  double x,
  double y,
  double len,
  int col, {
  double amp = 4,
  double w = 2.4,
  int lo = 0,
}) {
  final pts = <Pt>[];
  for (var t = 0.0; t <= len; t += 1.5) {
    pts.add((x + t, y + math.sin(t * 0.55) * amp));
  }
  l.stroke(pts, w, col);
}

void zigzag(
  Layer l,
  double x,
  double y,
  int n,
  double dx,
  double dy,
  int col, {
  double w = 2.4,
}) {
  l.stroke(
    [for (var i = 0; i <= n; i++) (x + i * dx, y + (i.isEven ? 0 : dy))],
    w,
    col,
  );
}

// ---- Brush lettering: each letter is a few strokes on a 4x6 grid ----

const _glyphs = <String, List<List<Pt>>>{
  'P': [
    [(0, 6), (0, 0), (3.4, 0), (4, 0.9), (4, 2.2), (3.4, 3), (0, 3)],
  ],
  'O': [
    [(1, 0), (3, 0), (4, 1), (4, 5), (3, 6), (1, 6), (0, 5), (0, 1), (1, 0)],
  ],
  'L': [
    [(0, 0), (0, 6), (4, 6)],
  ],
  'Y': [
    [(0, 0), (2, 3.2), (4, 0)],
    [(2, 3.2), (2, 6)],
  ],
  'G': [
    [
      (4, 1),
      (3, 0),
      (1, 0),
      (0, 1),
      (0, 5),
      (1, 6),
      (3, 6),
      (4, 5),
      (4, 3),
      (2, 3),
    ],
  ],
  'N': [
    [(0, 6), (0, 0), (4, 6), (4, 0)],
  ],
  'H': [
    [(0, 0), (0, 6)],
    [(4, 0), (4, 6)],
    [(0, 3), (4, 3)],
  ],
  'I': [
    [(0.3, 0), (3.7, 0)],
    [(2, 0), (2, 6)],
    [(0.3, 6), (3.7, 6)],
  ],
  'S': [
    [
      (4, 0.8),
      (3, 0),
      (1, 0),
      (0, 1),
      (0, 2),
      (1, 3),
      (3, 3),
      (4, 4),
      (4, 5),
      (3, 6),
      (1, 6),
      (0, 5.2),
    ],
  ],
  'R': [
    [(0, 6), (0, 0), (3.4, 0), (4, 0.9), (4, 2.2), (3.4, 3), (0, 3)],
    [(2, 3), (4, 6)],
  ],
  'F': [
    [(0, 6), (0, 0), (4, 0)],
    [(0, 3), (3, 3)],
  ],
  'E': [
    [(4, 0), (0, 0), (0, 6), (4, 6)],
    [(0, 3), (3, 3)],
  ],
  'A': [
    [(0, 6), (2, 0), (4, 6)],
    [(0.9, 4), (3.1, 4)],
  ],
};

/// Brush-lettered [text], centred on [cx], top at [y]; letters [cw] wide,
/// [ch] tall, [adv] apart. The echo goes down first, offset a little.
void brushText(
  Layer l,
  String text,
  double cx,
  double y, {
  required double cw,
  required double ch,
  required double adv,
  required double w,
  required int col,
  int? echo,
  double ex = 2,
  double ey = 2,
  double space = 0,
}) {
  var total = 0.0;
  for (final c in text.split('')) {
    total += c == ' ' ? space : adv;
  }
  total -= adv - cw;
  var x = cx - total / 2;
  for (final c in text.split('')) {
    if (c == ' ') {
      x += space;
      continue;
    }
    final g = _glyphs[c]!;
    for (final pass in [if (echo != null) 0, 1]) {
      for (final s in g) {
        final pts = [
          for (final p in s)
            (
              x + p.$1 / 4 * cw + (pass == 0 ? ex : 0),
              y + p.$2 / 6 * ch + (pass == 0 ? ey : 0),
            ),
        ];
        l.stroke(
          pts,
          pass == 0 ? w * 0.6 : w,
          pass == 0 ? echo! : col,
          dry: pass == 0 ? 0.25 : 0.12,
          wobble: 0.5,
        );
      }
    }
    x += adv;
  }
}

// ---- The picture ----

Layer drawPaper() {
  final l = Layer('Paper');
  for (var i = 0; i < size * size; i++) {
    l.px[i] = paper;
  }
  // Paper grain and a few dry streaks.
  for (var i = 0; i < 1500; i++) {
    l.put(rnd.nextInt(size), rnd.nextInt(size), paperD);
  }
  for (var i = 0; i < 26; i++) {
    final x = rnd.nextInt(size), y = rnd.nextInt(size);
    final len = 6 + rnd.nextInt(18);
    for (var k = 0; k < len; k++) {
      l.put(x + k, y, paperD);
    }
  }
  return l;
}

Layer drawScribbles() {
  final l = Layer('Scribbles');
  // Big loose lime and cobalt strokes behind the head (like the paintings).
  final lime1 = <Pt>[];
  for (var i = 0; i <= 14; i++) {
    lime1.add((i * 18.0 - 6, 128 + (i.isEven ? -26.0 : 26.0)));
  }
  l.stroke(lime1, 6, lime, dry: 0.3, wobble: 2);
  final cob = <Pt>[];
  for (var i = 0; i <= 40; i++) {
    final a = i * 0.7;
    cob.add((
      128 + math.cos(a) * (40 + i * 2.6),
      140 + math.sin(a) * (30 + i * 1.7),
    ));
  }
  l.stroke(cob, 3, cobalt, dry: 0.3, wobble: 1.5);
  // A big cobalt triangle outline with a lime echo, top right.
  l.stroke(P([172, 100, 216, 52, 262, 112]), 3, lime, closed: true);
  l.stroke(P([176, 104, 220, 56, 258, 116]), 4, cobalt, closed: true, dry: 0.3);
  return l;
}

Layer drawWater() {
  final l = Layer('Water');
  final top = <Pt>[(128, 214)];
  for (var x = 128.0; x <= 262; x += 7) {
    top.add((x, 210 + math.sin(x * 0.21) * 4));
  }
  final j = l.shape(
    [...top, (262, 240), (128, 240)],
    cobalt,
    echo: teal,
    ex: 0,
    ey: -3,
    jit: 0.6,
    step: 20,
  );
  l.hatch(cobalt, sky, ang: -0.6, gap: 6, thick: 1.5, y0: 205, y1: 240);
  l.hatch(cobalt, navy, ang: 0.9, gap: 9, thick: 1.3, y0: 205, y1: 240);
  l.outline(j, w: 3);
  // Black wave curls, like the painted waves.
  for (final (x, y) in const [(150, 224), (186, 222), (222, 224)]) {
    final pts = <Pt>[];
    for (var t = 0.0; t < 10; t += 0.6) {
      pts.add((x + t * 2.6 + math.sin(t) * 3, y + math.cos(t * 1.1) * 3));
    }
    l.stroke(pts, 2.4, sky);
  }
  return l;
}

Layer drawBody() {
  final l = Layer('Body');
  // Thick neck.
  final neck = l.shape(
    P([80, 190, 152, 190, 158, 240, 72, 240]),
    sun,
    echo: orange,
    ex: -3,
    ey: 0,
  );
  l.hatch(sun, orange, ang: 1.2, gap: 6, thick: 1.5, x0: 70, x1: 160, y0: 190);
  l.outline(neck);
  // Cardigan with open shawl collar.
  final coat = l.shape(
    P([
      -6,
      242,
      2,
      214,
      50,
      200,
      84,
      206,
      104,
      228,
      128,
      228,
      150,
      206,
      190,
      198,
      224,
      214,
      236,
      242,
    ]),
    cobalt,
    echo: skyL,
    ex: 0,
    ey: -3,
    step: 12,
  );
  l.hatch(cobalt, sky, ang: 0.7, gap: 6, thick: 1.6, y0: 196);
  l.hatch(cobalt, navy, ang: -0.8, gap: 11, thick: 1.4, y0: 196);
  l.outline(coat);
  // Lime shawl collars.
  for (final pts in [
    P([50, 202, 84, 208, 104, 230, 86, 238, 62, 222]),
    P([190, 200, 150, 208, 128, 230, 148, 238, 176, 222]),
  ]) {
    final j = l.shape(pts, lime, echo: mint, w: 3, jit: 0.7);
    l.hatch(lime, teal, ang: 1.0, gap: 5, thick: 1.4, y0: 196);
    l.outline(j, w: 3);
  }
  return l;
}

Layer drawHair() {
  final l = Layer('Hair').at2(0.84, 100, 62, 92, 66);
  // The wild hair as triangles (and a crown), behind the head.
  final tris = <(List<num>, int, int, int)>[
    ([34, 108, 20, 76, 50, 100], orange, brown, 0),
    ([38, 104, 46, 70, 72, 102], pink, teal, 1),
    ([64, 102, 80, 64, 106, 100], cream, black, 2),
    ([144, 100, 172, 68, 172, 112], lime, teal, 1),
  ];
  for (final (v, col, hcol, mode) in tris) {
    final j = l.shape(
      P(v),
      col,
      echo: mode == 1 ? sky : skyL,
      jit: 0.8,
      step: 12,
    );
    if (mode == 1) l.hatch(col, hcol, ang: 0.5, gap: 5, thick: 1.5);
    if (mode == 2) l.hatch(col, hcol, ang: -0.9, gap: 5, thick: 1.1, dry: 0.3);
    if (mode == 0) l.hatch(col, hcol, ang: 0.3, gap: 5, thick: 1.2);
    l.outline(j);
  }
  // The big crown: a sky-blue frame round a pink triangle with teal stripes.
  final frame = P([100, 62, 154, 62, 154, 104, 100, 104]);
  l.stroke(frame, 2.6, skyL, closed: true, wobble: 1);
  final crown = l.shape(
    P([104, 104, 128, 66, 152, 102]),
    pink,
    echo: purple,
    ex: 3,
    ey: 2,
    jit: 0.6,
    step: 12,
  );
  l.hatch(pink, teal, ang: 0.4, gap: 6, thick: 2, dry: 0.1);
  l.outline(crown);
  for (final (x, y) in const [(108, 70), (108, 80)]) {
    l.disc(x.toDouble(), y.toDouble(), 1.6, black);
  }
  return l;
}

Layer drawHead() {
  final l = Layer('Head').at2(0.84, 100, 62, 92, 66);
  final head = l.shape(
    P([
      38,
      100,
      152,
      96,
      166,
      112,
      166,
      128,
      172,
      148,
      168,
      180,
      164,
      214,
      152,
      222,
      86,
      222,
      64,
      206,
      36,
      180,
      30,
      140,
    ]),
    sun,
    echo: orange,
    ex: -4,
    ey: 2,
    w: 4.4,
    jit: 1.2,
    step: 11,
  );
  // Flat colour fields with rough hatching: orange on the back and jaw.
  l.hatch(sun, orange, ang: 0.9, gap: 5, thick: 1.7, x0: 28, x1: 70, y0: 96);
  l.hatch(sun, orange, ang: 0.9, gap: 6, thick: 1.5, x0: 60, x1: 172, y0: 196);
  l.hatch(
    sun,
    lime,
    ang: -0.7,
    gap: 9,
    thick: 1.4,
    dry: 0.35,
    x0: 70,
    x1: 100,
    y0: 100,
    y1: 190,
  );
  l.speckle(sun, 0xFFFFE680, 0.03);
  l.outline(head, w: 4.4);
  return l;
}

Layer drawFace() {
  final l = Layer('Face').at2(0.84, 100, 62, 92, 66);
  // Ear with a spiral, on the far (left) side of the head.
  final ear = l.shape(
    circle(62, 140, 11, n: 12, sq: 1.35),
    orange,
    echo: brown,
    ex: -2.5,
    ey: 2,
    w: 3,
    jit: 0.6,
    step: 8,
  );
  l.outline(ear, w: 3);
  l.stroke(
    [
      for (var t = 0.0; t < 9; t += 0.8)
        (62 + math.cos(t) * (1 + t * 0.5), 140 + math.sin(t) * (2 + t * 0.7)),
    ],
    1.6,
    black,
    dry: 0,
  );

  // Cheek: a pink patch with scribble hatching.
  final cheek = l.shape(
    circle(112, 180, 15, n: 12, sq: 0.7),
    pink,
    echo: pinkL,
    w: 3,
    jit: 0.8,
    step: 8,
  );
  l.hatch(pink, purple, ang: 0.9, gap: 4, thick: 1.2);
  l.outline(cheek, w: 2.6);

  // Round glasses round the one big almond eye.
  final lens = l.shape(
    circle(118, 128, 26, n: 22),
    sky,
    echo: teal,
    ex: 3.5,
    ey: 3.5,
    w: 4,
    jit: 0.8,
    step: 9,
  );
  l.hatch(sky, skyL, ang: -0.9, gap: 6, thick: 1.6, dry: 0.3);
  l.outline(lens, w: 4.2);
  // Arm of the glasses to the ear, bridge to the nose.
  l.stroke(P([92, 128, 70, 134]), 3.2, black);
  l.stroke(P([144, 122, 166, 120]), 3.2, black);
  l.stroke(P([145, 126, 166, 124]), 1.8, teal);
  // The eye: white almond, a cobalt iris looking right, black pupil.
  final eye = l.shape(
    P([
      96,
      129,
      106,
      120,
      118,
      116,
      132,
      118,
      144,
      129,
      132,
      140,
      118,
      142,
      106,
      138,
    ]),
    0xFFFFFFFF,
    echo: mint,
    ex: 2,
    ey: 3,
    w: 3,
    jit: 0.5,
    step: 10,
  );
  l.disc(127, 129, 9, cobalt);
  l.disc(127, 129, 9, cobalt);
  l.hatch(
    cobalt,
    sky,
    ang: 0.6,
    gap: 4,
    thick: 1,
    dry: 0.4,
    x0: 115,
    x1: 140,
    y0: 118,
    y1: 140,
  );
  l.disc(129, 129, 4.2, black);
  l.disc(131, 127, 1.4, 0xFFFFFFFF);
  l.outline(eye, w: 3.2);
  // Spiky lashes on the upper lid.
  for (final (x, a) in const [
    (100, -2.3),
    (108, -2.0),
    (118, -1.6),
    (129, -1.2),
    (138, -0.9),
  ]) {
    final dx = math.cos(a.toDouble()), dy = math.sin(a.toDouble());
    final sx = x + 0.0, sy = 119 + (x - 118).abs() * 0.12;
    l.stroke([(sx, sy), (sx + dx * 9, sy + dy * 9)], 2.6, black, dry: 0.05);
  }

  // Huge curled nose: a bulb, a curl line, one deep nostril.
  final nose = l.shape(
    P([162, 124, 186, 130, 202, 148, 198, 168, 182, 176, 166, 168, 160, 150]),
    orange,
    echo: brown,
    ex: -3,
    ey: 3,
    w: 4,
    jit: 1.0,
    step: 10,
  );
  l.hatch(orange, sun, ang: 0.8, gap: 5, thick: 1.5, dry: 0.3);
  l.hatch(orange, pink, ang: -0.8, gap: 9, thick: 1.3, dry: 0.4);
  l.outline(nose, w: 4);
  final curl = <Pt>[];
  for (var t = 0.0; t < 2.6; t += 0.15) {
    curl.add((186 + math.cos(-2.2 + t) * 9, 150 + math.sin(-2.2 + t) * 11));
  }
  l.stroke(curl, 2.4, black, dry: 0.05);
  l.disc(176, 160, 3.6, black);
  l.stroke(P([164, 138, 176, 140]), 2, brown);

  // Blocky lips and zigzag teeth.
  final up = l.shape(
    P([160, 182, 180, 179, 198, 188, 190, 196, 160, 196]),
    pink,
    echo: purple,
    ex: 0,
    ey: -3,
    w: 3.4,
    jit: 0.6,
    step: 11,
  );
  l.hatch(pink, pinkL, ang: -0.9, gap: 4, thick: 1.2, dry: 0.3);
  l.outline(up, w: 3.4);
  l.fill(P([160, 197, 192, 197, 190, 203, 160, 203]), black);
  final teeth = [
    (160.0, 197.0),
    (164.0, 204.0),
    (168.0, 197.0),
    (172.0, 204.0),
    (176.0, 197.0),
    (180.0, 204.0),
    (184.0, 197.0),
    (188.0, 203.0),
    (190.0, 197.0),
  ];
  l.fill(teeth, cream);
  final lo = l.shape(
    P([160, 204, 190, 204, 184, 216, 162, 218]),
    pink,
    echo: purple,
    ex: 3,
    ey: 3,
    w: 3.4,
    jit: 0.6,
    step: 11,
  );
  l.hatch(pink, pinkL, ang: -0.9, gap: 4, thick: 1.2, dry: 0.3, y0: 204);
  l.outline(lo, w: 3.4);
  return l;
}

Layer drawPhones() {
  final l = Layer('Headphones').at2(0.84, 100, 62, 92, 66);
  // The band round the neck and two cups, each a circle with an X.
  l.stroke(
    P([78, 208, 90, 228, 118, 236, 146, 228, 160, 208]),
    5,
    0xFF2A2230,
    wobble: 0.8,
  );
  l.stroke(P([79, 211, 91, 231, 118, 239, 145, 231, 159, 211]), 2, pink);
  for (final cx in const [78.0, 160.0]) {
    l.disc(cx, 212, 11.5, black);
    l.disc(cx, 212, 9.5, orange);
    l.stroke(circle(cx, 212, 7, n: 10), 1.6, sun, closed: true);
    l.stroke([(cx - 5, 207), (cx + 5, 217)], 2.4, black);
    l.stroke([(cx + 5, 207), (cx - 5, 217)], 2.4, black);
  }
  return l;
}

Layer drawRod() {
  final l = Layer('Rod and fist');
  // The rod: a thick brush line with a coloured echo, held in a fist.
  l.stroke(P([154, 228, 244, 70]), 3.4, sun, wobble: 0.4);
  l.stroke(P([150, 226, 240, 68]), 4, black, wobble: 0.6);
  l.stroke(P([152, 230, 242, 72]), 1.6, lime, wobble: 0.5);
  final fist = l.shape(
    P([132, 214, 160, 210, 166, 232, 136, 238]),
    sun,
    echo: orange,
    ex: 3,
    ey: 3,
    w: 3.6,
    jit: 0.8,
    step: 10,
  );
  l.hatch(sun, orange, ang: 0.9, gap: 5, thick: 1.4, dry: 0.3);
  l.outline(fist, w: 3.6);
  for (final k in const [0, 1, 2]) {
    l.stroke(
      [(140 + k * 7.0, 215 - k * 1.0), (142 + k * 7.0, 226 + k * 0.5)],
      2.2,
      black,
    );
  }
  // The line, dropping to the hook.
  final line = <Pt>[];
  for (var y = 70.0; y <= 121; y += 3) {
    line.add((243 - (y - 70) * 0.29 + math.sin(y * 0.2) * 0.8, y));
  }
  l.stroke(line, 1.8, black, wobble: 0.3, dry: 0);
  l.stroke(
    [for (final p in line) (p.$1 + 2.5, p.$2)],
    1.2,
    pink,
    dry: 0.2,
    wobble: 0.3,
  );
  return l;
}

Layer drawFish() {
  final l = Layer('Polygon phish');
  // Splash rings under it.
  for (final rx in const [16.0, 25.0]) {
    final ring = <Pt>[];
    for (var a = 0.0; a < math.pi * 2; a += 0.3) {
      ring.add((228 + math.cos(a) * rx, 212 + math.sin(a) * rx * 0.2));
    }
    l.stroke(ring, 1.6, rx < 20 ? sky : skyL, closed: true, dry: 0.3);
  }
  // A faceted kite of a fish: four triangles, each its own flat colour,
  // and a forked tail of two more.
  const top = (228.0, 122.0), lef = (204.0, 152.0), rig = (253.0, 148.0);
  const mid = (226.0, 152.0), bot = (232.0, 188.0);
  final tail = l.shape(
    [bot, (212, 206), (226, 202), (232, 209), (240, 202), (254, 206)],
    sky,
    w: 2.4,
    jit: 0.3,
    step: 14,
  );
  l.hatch(sky, cobalt, ang: 0.8, gap: 4, thick: 1.2, dry: 0.3);
  l.outline(tail, w: 2.4);
  final tris = <(List<Pt>, int, int)>[
    ([top, lef, mid], pink, pinkL),
    ([top, mid, rig], sun, orange),
    ([lef, bot, mid], lime, teal),
    ([mid, bot, rig], orange, purple),
  ];
  for (final (v, col, hc) in tris) {
    final j = l.shape(
      v,
      col,
      w: 2.4,
      jit: 0.3,
      step: 14,
      echo: mint,
      ex: 0,
      ey: 0,
    );
    l.hatch(col, hc, ang: 0.7, gap: 5, thick: 1.4, dry: 0.3);
    l.outline(j, w: 2.4);
  }
  // The owner's mark as its eye, and a worried mouth.
  circledX(l, 218, 148, 6.5, black, teal, black);
  l.stroke(P([226, 126, 232, 126]), 1.8, black);
  l.stroke(P([228, 120, 228, 124]), 2, black, dry: 0);
  // Glints and drops.
  l.stroke(P([210, 146, 212, 146]), 1.2, 0xFFFFFFFF, dry: 0);
  l.stroke(P([242, 138, 244, 138]), 1.2, 0xFFFFFFFF, dry: 0);
  for (final (dx, dy) in const [
    (206, 196),
    (252, 196),
    (200, 180),
    (256, 176),
  ]) {
    l.stroke(
      [(dx.toDouble(), dy.toDouble()), (dx + 1.0, dy + 4.0)],
      2,
      skyL,
      dry: 0,
    );
  }
  return l;
}

Layer drawDoodles() {
  final l = Layer('Doodles');
  // Circled X's down the left edge.
  for (var i = 0; i < 5; i++) {
    circledX(
      l,
      14,
      112 + i * 19.0,
      7,
      i.isEven ? cobalt : teal,
      i.isEven ? skyL : mint,
      i.isEven ? skyL : navy,
    );
  }
  // Stars.
  star(l, 16, 84, 8, black, echo: sun);
  star(l, 205, 92, 7, black, echo: pink);
  star(l, 124, 246, 6, sun);
  // A small striped triangle, upper left of the head.
  final tri = l.shape(
    P([6, 64, 30, 66, 16, 80]),
    mint,
    echo: black,
    ex: 0,
    ey: 0,
    w: 2.6,
    jit: 0.4,
    step: 14,
  );
  l.hatch(mint, black, ang: 0.3, gap: 4, thick: 1.4, dry: 0.1);
  l.outline(tri, w: 2.6);
  // Squiggles, zigzags, dashes, dots, a coil.
  squiggle(l, 196, 108, 22, cobalt, amp: 3.5);
  zigzag(l, 206, 68, 6, 4, 6, black, w: 2.2);
  for (var i = 0; i < 3; i++) {
    l.stroke(
      [(180.0 + i * 5, 205.0 - i * 2), (184.0 + i * 5, 202.0 - i * 2)],
      2,
      teal,
      dry: 0,
    );
  }
  for (var i = 0; i < 4; i++) {
    l.disc(34 + i * 8.0, 92 - (i % 2) * 3, 1.5, black);
  }
  final coil = <Pt>[];
  for (var t = 0.0; t < 15; t += 0.4) {
    coil.add((30 + t * 3 + math.cos(t * 2.2) * 5, 240 + math.sin(t * 2.2) * 4));
  }
  l.stroke(coil, 1.6, sky, dry: 0);
  for (final (x, y) in const [(222, 118), (228, 124)]) {
    l.stroke(
      [(x.toDouble(), y.toDouble()), (x + 5.0, y.toDouble())],
      2,
      black,
      dry: 0,
    );
  }
  return l;
}

Layer drawTitleBand() {
  final l = Layer('Title band');
  final band = l.shape(
    P([-6, 2, 262, 0, 262, 60, -6, 62]),
    sun,
    echo: pink,
    ex: 0,
    ey: 4,
    w: 4.4,
    jit: 1.0,
    step: 22,
  );
  l.hatch(sun, orange, ang: 0.15, gap: 6, thick: 1.2, dry: 0.45);
  l.hatch(sun, lime, ang: -0.4, gap: 16, thick: 2, dry: 0.5, x0: 0, x1: 40);
  l.outline(band, w: 4.4);
  return l;
}

Layer drawTitle() {
  final l = Layer('Title');
  brushText(
    l,
    'POLYGON',
    128,
    7,
    cw: 17,
    ch: 19,
    adv: 22,
    w: 4.2,
    col: black,
    echo: cobalt,
    ex: 2.5,
    ey: 2.5,
  );
  brushText(
    l,
    'PHISHING',
    128,
    35,
    cw: 17,
    ch: 19,
    adv: 21,
    w: 4.2,
    col: black,
    echo: pink,
    ex: 2.5,
    ey: 2.5,
  );
  return l;
}

Layer drawBanner() {
  final l = Layer('Banner');
  final b = l.shape(
    P([-6, 237, 262, 235, 262, 262, -6, 262]),
    black,
    echo: pink,
    ex: 0,
    ey: -3,
    w: 3,
    jit: 0.9,
    step: 20,
  );
  l.stroke(P([0, 235, 60, 236, 130, 234, 200, 236, 256, 234]), 1.6, orange);
  l.speckle(black, 0xFF2A2230, 0.06);
  assert(b.isNotEmpty);
  return l;
}

Layer drawArtist() {
  final l = Layer('Artist');
  brushText(
    l,
    'PROFESSOR POLYANGLE',
    128,
    241,
    cw: 8,
    ch: 12,
    adv: 12.2,
    w: 2.2,
    col: sun,
    echo: pink,
    ex: 1.2,
    ey: 1.2,
    space: 7,
  );
  return l;
}

/// Merges the rarest colours into their nearest neighbours until [n] are
/// left, remaps every layer and returns the palette.
Palette reduceColours(Sprite s, int n) {
  final count = <int, int>{};
  for (final v in s.flatten(0)) {
    if (alphaOf(v) > 0) count[v] = (count[v] ?? 0) + 1;
  }
  final keep = count.keys.toList();
  while (keep.length > n) {
    int? gone, into;
    var cost = double.infinity;
    for (final c in keep) {
      var best = 0, bestD = 1 << 62;
      for (final k in keep) {
        if (k == c) continue;
        final d = colorDistance(c, k);
        if (d < bestD) {
          bestD = d;
          best = k;
        }
      }
      final cc = count[c]! * (bestD + 30.0);
      if (cc < cost) {
        cost = cc;
        gone = c;
        into = best;
      }
    }
    keep.remove(gone);
    count[into!] = count[into]! + count[gone]!;
  }
  keep.sort((a, b) => a.compareTo(b));
  final pal = Palette('Polygon Phishing', keep);
  final cache = <int, int>{};
  for (final cel in s.frames.first.cels) {
    for (var i = 0; i < cel.length; i++) {
      if (alphaOf(cel[i]) == 0) continue;
      cel[i] = cache.putIfAbsent(cel[i], () => pal.nearest(cel[i]));
    }
  }
  return pal;
}

void main() {
  final layers = [
    drawPaper(),
    drawScribbles(),
    drawWater(),
    drawDoodles(),
    drawBody(),
    drawHair(),
    drawHead(),
    drawFace(),
    drawPhones(),
    drawRod(),
    drawFish(),
    drawBanner(),
    drawTitleBand(),
    drawTitle(),
    drawArtist(),
  ];
  final s = Sprite.blank(size, size);
  s.layers.first.name = layers.first.name;
  s.frames.first.cels.first.setAll(0, layers.first.px);
  for (final l in layers.skip(1)) {
    s.addLayer(l.name);
    s.frames.first.cels.last.setAll(0, l.px);
  }
  final pal = reduceColours(s, 40);
  final dir = Directory.fromUri(Platform.script.resolve('.'));
  File('${dir.path}/cover.pixel_sprite.json').writeAsBytesSync(
    utf8.encode(const JsonEncoder.withIndent(' ').convert(s.toJson())),
  );
  File('${dir.path}/cover_256.png').writeAsBytesSync(spriteToPng(s));
  File('${dir.path}/cover_1280.png').writeAsBytesSync(spriteToPng(s, scale: 5));
  File('${dir.path}/cover.palette.json').writeAsBytesSync(
    utf8.encode(const JsonEncoder.withIndent(' ').convert(pal.toJson())),
  );
  final colours = s.flatten(0).toSet().length;
  print('cover: ${s.layers.length} layers, $colours colours');
}
