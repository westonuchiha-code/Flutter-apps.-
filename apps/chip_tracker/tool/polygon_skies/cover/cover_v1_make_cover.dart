// Album cover for "Polygon Phishing" by Professor Polyangle (the Polygon
// Skies soundtrack), drawn in code with pixel_kit (Pixel Forge's engine).
// 256x256 native, one Pixel Forge layer per part so it can be edited there.
// (Version 1, kept for reference; writes cover_v1.* and cover_v1_*.png.)
// Run from apps/chip_tracker:
//
//   dart run tool/polygon_skies/cover/make_cover.dart
//
// Writes next to this file: cover.pixel_sprite.json (open it in Pixel Forge),
// cover_256.png (native) and cover_1280.png (x5, nearest neighbour).
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';

const size = 256;
const horizon = 152;

// ---- Palette (kept small on purpose) ----
const ink = 0xFF160D2E; // outlines
const cream = 0xFFFFF1D0;
const gold = 0xFFFFC96B;
const amber = 0xFFF59A4A;
const coral = 0xFFE2605F;
const magenta = 0xFFB1408A;

const skyBands = [
  0xFF0E0B2B,
  0xFF1A1245,
  0xFF2B1A63,
  0xFF4A2478,
  0xFF7A2F86,
  magenta,
  coral,
  amber,
  gold,
];

const seaBands = [
  0xFF8C3A84,
  0xFF5A2E82,
  0xFF312C7A,
  0xFF1F2764,
  0xFF14204F,
  0xFF0C1740,
  0xFF081232,
];

// ---- Little tools over one layer's pixels ----

const _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
double bayer(int x, int y) => (_bayer[(y & 3) * 4 + (x & 3)] + 0.5) / 16;

class Layer {
  Layer(this.name) : px = Uint32List(size * size) {
    c = Canvas(px, size, size);
  }
  final String name;
  final Uint32List px;
  late final Canvas c;

  int at(int x, int y) =>
      x < 0 || y < 0 || x >= size || y >= size ? 0 : px[y * size + x];

  void put(int x, int y, int col) {
    if (x < 0 || y < 0 || x >= size || y >= size) return;
    px[y * size + x] = col;
  }

  bool solid(int x, int y) => alphaOf(at(x, y)) > 0;

  /// Even-odd polygon fill at pixel centres.
  void poly(List<(num, num)> pts, int col) {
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
        final ay = a.$2.toDouble(), by = b.$2.toDouble();
        if ((ay <= yc && by > yc) || (by <= yc && ay > yc)) {
          xs.add(a.$1 + (yc - ay) / (by - ay) * (b.$1 - a.$1));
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

  void tri(num x0, num y0, num x1, num y1, num x2, num y2, int col) =>
      poly([(x0, y0), (x1, y1), (x2, y2)], col);

  void disc(num cx, num cy, num r, int col) {
    for (var y = (cy - r).floor(); y <= (cy + r).ceil(); y++) {
      for (var x = (cx - r).floor(); x <= (cx + r).ceil(); x++) {
        final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
        if (dx * dx + dy * dy <= r * r) put(x, y, col);
      }
    }
  }

  /// 1px outline round the solid pixels (4-neighbour).
  void outline(int col) {
    final src = Uint32List.fromList(px);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (alphaOf(src[y * size + x]) > 0) continue;
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final nx = x + dx, ny = y + dy;
          if (nx >= 0 &&
              ny >= 0 &&
              nx < size &&
              ny < size &&
              alphaOf(src[ny * size + nx]) > 0) {
            px[y * size + x] = col;
            break;
          }
        }
      }
    }
  }

  /// Colours on the silhouette: [rim] pixels whose right is empty, [shade]
  /// ones whose left is empty (light comes from the setting-sun side).
  void lightEdges(Map<int, int> rim, Map<int, int> shade) {
    final src = Uint32List.fromList(px);
    bool empty(int x, int y) =>
        x < 0 ||
        y < 0 ||
        x >= size ||
        y >= size ||
        alphaOf(src[y * size + x]) == 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = src[y * size + x];
        if (alphaOf(v) == 0) continue;
        if (rim.containsKey(v) && (empty(x + 1, y) || empty(x + 1, y - 1))) {
          px[y * size + x] = rim[v]!;
        } else if (shade.containsKey(v) &&
            (empty(x - 1, y) || empty(x, y + 1))) {
          px[y * size + x] = shade[v]!;
        }
      }
    }
  }
}

/// Dithered ring glow: [colors] from the outside in, radii [r0]..[r1].
void glow(
  Layer l,
  num cx,
  num cy,
  num r0,
  num r1,
  List<int> colors, {
  double squash = 1,
}) {
  for (
    var y = (cy - r1 * squash).floor();
    y <= (cy + r1 * squash).ceil();
    y++
  ) {
    for (var x = (cx - r1).floor(); x <= (cx + r1).ceil(); x++) {
      final dx = x + 0.5 - cx, dy = (y + 0.5 - cy) / squash;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d >= r1 || d < r0) continue;
      final t = 1 - (d - r0) / (r1 - r0); // 1 near the middle
      final f = t * (colors.length);
      final i = f.floor().clamp(0, colors.length - 1);
      // Stronger (inner) colour wins where the dither allows.
      final frac = f - i;
      final idx = frac > bayer(x, y) ? i : i - 1;
      if (idx >= 0 && l.at(x, y) == 0) l.put(x, y, colors[idx]);
    }
  }
}

// ---- Block lettering (5x7, hand-drawn) ----

const _font = <String, List<String>>{
  'P': ['XXXX.', 'X...X', 'X...X', 'XXXX.', 'X....', 'X....', 'X....'],
  'O': ['.XXX.', 'X...X', 'X...X', 'X...X', 'X...X', 'X...X', '.XXX.'],
  'L': ['X....', 'X....', 'X....', 'X....', 'X....', 'X....', 'XXXXX'],
  'Y': ['X...X', 'X...X', '.X.X.', '..X..', '..X..', '..X..', '..X..'],
  'G': ['.XXX.', 'X...X', 'X....', 'X.XXX', 'X...X', 'X...X', '.XXX.'],
  'N': ['X...X', 'XX..X', 'X.X.X', 'X..XX', 'X...X', 'X...X', 'X...X'],
  'H': ['X...X', 'X...X', 'X...X', 'XXXXX', 'X...X', 'X...X', 'X...X'],
  'I': ['.XXX.', '..X..', '..X..', '..X..', '..X..', '..X..', '.XXX.'],
  'S': ['.XXXX', 'X....', 'X....', '.XXX.', '....X', '....X', 'XXXX.'],
  'R': ['XXXX.', 'X...X', 'X...X', 'XXXX.', 'X.X..', 'X..X.', 'X...X'],
  'F': ['XXXXX', 'X....', 'X....', 'XXXX.', 'X....', 'X....', 'X....'],
  'E': ['XXXXX', 'X....', 'X....', 'XXXX.', 'X....', 'X....', 'XXXXX'],
  'A': ['.XXX.', 'X...X', 'X...X', 'XXXXX', 'X...X', 'X...X', 'X...X'],
};

/// Ink mask of [text] at [scale] with [gap] font-pixels between letters.
({List<List<bool>> m, int w, int h}) textMask(
  String text,
  int scale, {
  int gap = 1,
}) {
  final cols = <int>[];
  var w = 0;
  for (final ch in text.split('')) {
    cols.add(w);
    w += ch == ' ' ? 3 : 5 + gap;
  }
  w -= gap;
  final m = [
    for (var y = 0; y < 7 * scale; y++) List<bool>.filled(w * scale, false),
  ];
  for (var i = 0; i < text.length; i++) {
    final g = _font[text[i]];
    if (g == null) continue;
    for (var y = 0; y < 7; y++) {
      for (var x = 0; x < 5; x++) {
        if (g[y][x] != 'X') continue;
        for (var sy = 0; sy < scale; sy++) {
          for (var sx = 0; sx < scale; sx++) {
            m[y * scale + sy][(cols[i] + x) * scale + sx] = true;
          }
        }
      }
    }
  }
  return (m: m, w: w * scale, h: 7 * scale);
}

/// Bevelled, extruded, outlined lettering centred at [cx], top at [y].
void lettering(
  Layer l,
  String text,
  int cx,
  int y,
  int scale, {
  required List<int> face, // top to bottom
  required int hi,
  required int lo,
  required int extrude,
  required int depth,
  int gap = 1,
}) {
  final t = textMask(text, scale, gap: gap);
  final x0 = cx - t.w ~/ 2;
  bool ink0(int x, int yy) =>
      x >= 0 && yy >= 0 && x < t.w && yy < t.h && t.m[yy][x];
  // Extrusion (down and right), then the outline round all of it.
  for (var d = depth; d >= 1; d--) {
    for (var yy = 0; yy < t.h; yy++) {
      for (var x = 0; x < t.w; x++) {
        if (t.m[yy][x]) l.put(x0 + x + d, y + yy + d, extrude);
      }
    }
  }
  for (var yy = 0; yy < t.h; yy++) {
    for (var x = 0; x < t.w; x++) {
      if (!t.m[yy][x]) continue;
      var col = face[(yy * face.length ~/ t.h).clamp(0, face.length - 1)];
      if (!ink0(x, yy - 1) || !ink0(x - 1, yy)) col = hi;
      if (!ink0(x, yy + 1) || !ink0(x + 1, yy)) col = lo;
      l.put(x0 + x, y + yy, col);
    }
  }
  l.outline(ink);
}

// ---- The picture ----

final rnd = math.Random(1998);

Layer drawSky() {
  final l = Layer('Sky');
  for (var y = 0; y < horizon + 4; y++) {
    final f = math.pow(y / horizon, 1.1) * (skyBands.length - 1);
    final i = f.floor().clamp(0, skyBands.length - 2);
    final frac = ((f - i - 0.3) / 0.4).clamp(0.0, 1.0);
    for (var x = 0; x < size; x++) {
      l.put(x, y, frac > bayer(x, y) ? skyBands[i + 1] : skyBands[i]);
    }
  }
  // Stars (not behind the title), a few with sparkles.
  const star = 0xFFFFF6E0;
  for (var n = 0; n < 70; n++) {
    final x = rnd.nextInt(size), y = 2 + rnd.nextInt(112);
    if (x > 24 && x < 232 && y < 76) continue;
    if (math.pow(x - 190, 2) + math.pow(y - 124, 2) < 46 * 46) continue;
    final bright = y < 70 ? 1.0 : (110 - y) / 40;
    if (bright <= 0 || rnd.nextDouble() > bright) continue;
    l.put(x, y, n % 5 == 0 ? star : 0xFFBFB6F0);
    if (n % 11 == 0) {
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        l.put(x + dx, y + dy, 0xFF8E84D8);
      }
    }
  }
  // Two big sparkles by the title.
  for (final (sx, sy) in const [(14, 40), (241, 56)]) {
    l.put(sx, sy, cream);
    for (var d = 1; d <= 3; d++) {
      final c = d == 1 ? 0xFFE8DCFF : 0xFF9A8EE0;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        l.put(sx + dx * d, sy + dy * d, c);
      }
    }
  }
  return l;
}

Layer drawVinyl() {
  final l = Layer('Vinyl moon');
  const cx = 190.0, cy = 122.0, r = 37.0;
  for (var y = 70; y < 170; y++) {
    for (var x = 140; x < 240; x++) {
      final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > r) continue;
      var col = 0xFF1B1334;
      if (d > r - 1.2) {
        col = 0xFF4A3A78; // rim catches the light
      } else if (d > 16) {
        final ring = d.floor();
        col = ring % 3 == 0 ? 0xFF241A44 : 0xFF1B1334;
        if (ring == 23 || ring == 29 || ring == 33) col = 0xFF3D2F68;
        // Two sheen wedges across the grooves.
        final a = (math.atan2(dy, dx) + math.pi * 2) % math.pi;
        if ((a > 0.35 && a < 0.7) || (a > 2.1 && a < 2.4)) {
          col = ring % 2 == 0 ? 0xFF5A478F : 0xFF3D2F68;
        }
      } else if (d > 13) {
        col = 0xFF0F0A22; // run-in groove
      } else {
        // Label.
        col = d > 11 ? 0xFFE2605F : amber;
        if (d < 8.5) col = gold;
        if (d < 8.5 && d > 6.5 && dy > 1) col = amber;
        if (d < 2.2) col = 0;
      }
      if (col != 0) l.put(x, y, col);
    }
  }
  // A tiny polygon on the label.
  l.tri(cx - 4, cy + 5, cx + 4, cy + 5, cx, cy + 9.5, 0xFFE2605F);
  return l;
}

Layer drawIslands() {
  final l = Layer('Islands');
  // Hazy far ridge.
  const haze = 0xFF6A2C80, hazeLit = 0xFF8A3A86;
  final ridge = <(num, num)>[
    (0, 152),
    (0, 143),
    (14, 138),
    (30, 146),
    (52, 136),
    (66, 144),
    (96, 140),
    (120, 148),
    (150, 142),
    (170, 148),
    (196, 138),
    (216, 146),
    (238, 140),
    (256, 144),
    (256, 152),
  ];
  l.poly(ridge, haze);
  l.tri(196, 138, 216, 146, 204, 146, hazeLit);
  l.tri(52, 136, 66, 144, 58, 144, hazeLit);

  // Left island, faceted. Shades from the light side to the dark side.
  const g = [0xFF4DB59A, 0xFF2F8A7A, 0xFF226B6B, 0xFF174A5A, 0xFF0F2F45];
  void facet(int s, List<(num, num)> p) => l.poly(p, g[s]);
  facet(3, [(-6, 152), (12, 136), (22, 144)]);
  facet(4, [(-6, 152), (22, 144), (14, 152)]);
  facet(3, [(12, 136), (26, 124), (22, 144)]);
  facet(2, [(26, 124), (44, 106), (40, 128)]);
  facet(3, [(26, 124), (40, 128), (22, 144)]);
  facet(2, [(22, 144), (40, 128), (38, 152)]);
  facet(4, [(22, 144), (38, 152), (14, 152)]);
  facet(1, [(44, 106), (56, 120), (40, 128)]);
  facet(2, [(40, 128), (56, 120), (54, 140)]);
  facet(1, [(56, 120), (68, 128), (54, 140)]);
  facet(3, [(40, 128), (54, 140), (38, 152)]);
  facet(0, [(68, 128), (84, 140), (70, 146)]);
  facet(1, [(54, 140), (68, 128), (70, 146)]);
  facet(2, [(54, 140), (70, 146), (60, 152)]);
  facet(3, [(38, 152), (54, 140), (60, 152)]);
  facet(0, [(84, 140), (100, 152), (70, 146)]);
  facet(1, [(70, 146), (100, 152), (60, 152)]);
  // Facet edges catch a little light along the ridge line.
  l.c.line(44, 106, 56, 120, 0xFF8EE6C0);
  l.c.line(56, 120, 68, 128, 0xFF6FD0AC);
  l.c.line(68, 128, 84, 140, 0xFF6FD0AC);
  // Low-poly pines.
  for (final (tx, ty, th) in const [
    (28, 138, 12),
    (33, 142, 9),
    (62, 140, 9),
  ]) {
    l.tri(tx, ty - th, tx - th / 3, ty, tx, ty, 0xFF0F3A3A);
    l.tri(tx, ty - th, tx, ty, tx + th / 3, ty, 0xFF1B6258);
  }
  // Lighthouse on the peak with a lit lamp.
  l.c.rect(42, 97, 46, 106, cream, filled: true);
  l.c.rect(42, 97, 43, 106, 0xFFB9B2D8, filled: true);
  l.c.rect(42, 101, 46, 102, coral, filled: true);
  l.c.rect(42, 94, 46, 96, gold, filled: true);
  l.c.line(41, 93, 47, 93, ink);
  l.tri(44, 89, 41, 93, 47, 93, coral);
  l.put(44, 95, 0xFFFFF6C0);

  // Right island, lit from the left (the record).
  const r = [0xFF4DB59A, 0xFF2F8A7A, 0xFF226B6B, 0xFF174A5A];
  l.poly([(206, 152), (222, 140), (238, 150)], r[2]);
  l.poly([(222, 140), (236, 126), (232, 146)], r[1]);
  l.poly([(236, 126), (248, 116), (246, 140)], r[1]);
  l.poly([(232, 146), (236, 126), (246, 140)], r[2]);
  l.poly([(248, 116), (262, 132), (246, 140)], r[3]);
  l.poly([(246, 140), (262, 132), (262, 152), (238, 152)], r[3]);
  l.poly([(222, 140), (232, 146), (238, 150)], r[3]);
  l.poly([(206, 152), (238, 150), (238, 152)], r[3]);
  l.c.line(236, 126, 248, 116, 0xFF8EE6C0);
  l.c.line(222, 140, 236, 126, 0xFF6FD0AC);
  return l;
}

/// Row y of the sea: perspective spacing for the wave dashes.
const waveRows = [
  154, 157, 161, 165, 170, 176, 183, 191, 200, 210, 221, 233, 246, //
];

Layer drawSea() {
  final l = Layer('Sea');
  for (var y = horizon; y < size; y++) {
    final f =
        math.pow((y - horizon) / (size - horizon), 0.7) * (seaBands.length - 1);
    final i = f.floor().clamp(0, seaBands.length - 2);
    final frac = ((f - i - 0.3) / 0.4).clamp(0.0, 1.0);
    for (var x = 0; x < size; x++) {
      l.put(x, y, frac > bayer(x, y) ? seaBands[i + 1] : seaBands[i]);
    }
  }
  // The record's reflection: broken bars of warm light that widen.
  for (var k = 0; k < waveRows.length; k++) {
    final y = waveRows[k];
    final half = 4 + (y - horizon) * 0.34;
    for (var yy = y; yy < y + (k < 4 ? 1 : 2); yy++) {
      var x = 190 - half.round();
      while (x < 190 + half) {
        final len = 2 + rnd.nextInt(5 + k ~/ 2);
        final hot = (x - 190).abs() < half * 0.55;
        if (rnd.nextDouble() < (k > 9 ? 0.4 : 0.75)) {
          final col = hot ? (k < 6 ? gold : amber) : (k < 6 ? amber : coral);
          for (var s = 0; s < len; s++) {
            l.put(x + s, yy, col);
          }
        }
        x += len + 1 + rnd.nextInt(4);
      }
    }
  }
  // Wave dashes everywhere else, lighter and darker.
  for (var k = 0; k < waveRows.length; k++) {
    final y = waveRows[k];
    final len = 3 + k;
    for (var n = 0; n < 5 + k; n++) {
      final x = rnd.nextInt(size + len) - len;
      final lit = rnd.nextBool();
      final col = lit
          ? [0xFF6A4FA8, 0xFF4A4F9A, 0xFF3C5CA8][math.min(2, k ~/ 4)]
          : 0xFF081232;
      if (lit && (x - 190).abs() < 30 + k * 3) continue;
      for (var s = 0; s < len; s++) {
        l.put(x + s, y + 1, col);
      }
    }
  }
  return l;
}

Layer drawGlow() {
  final l = Layer('Glows');
  // Record halo (dithered, over sky and ridge).
  glow(l, 190, 122, 37, 47, [0xFFB1408A, 0xFFE2605F, amber]);
  // The caught polygon glows cyan.
  glow(l, 180, 188, 11, 26, [0xFF1F6A9A, 0xFF2C94B4, 0xFF5CC8D8, 0xFFA8F0F0]);
  // Lantern, warm.
  glow(l, 39, 180, 4, 17, [0xFF7A3A4A, 0xFFC8604A, 0xFFF59A4A]);
  return l;
}

Layer drawProfessor() {
  final l = Layer('Professor');
  const skin = 0xFFF2BC92, skinD = 0xFFC98A6A, skinDD = 0xFF9A5E4E;
  const hair = 0xFFF0EAF8, hairD = 0xFFB6A8D6, hairDD = 0xFF8C7CC0;
  const rust = 0xFFC8553A, rustD = 0xFF8E3A32, rustL = 0xFFE8814A;
  const sleeve = 0xFFD8683F;
  const shirt = 0xFFFFF1D0, shirtD = 0xFFD2BFA0;
  const pants = 0xFF3A4A8A, pantsD = 0xFF27336A;
  const gframe = 0xFFE8A93A;

  // Rod first, so hands go over it.
  l.c.line(110, 196, 170, 145, 0xFF5A3A24);
  l.c.line(110, 195, 170, 144, 0xFFB9824A);

  // Knee and shin behind the hull.
  l.poly([(92, 196), (114, 190), (121, 198), (119, 210), (92, 210)], pants);
  l.poly([(92, 204), (119, 204), (119, 210), (92, 210)], pantsD);
  l.c.line(98, 195, 112, 191, 0xFF5A6AB0);

  // Torso: cardigan with a shawl collar and the cream shirt showing.
  l.poly([
    (74, 172),
    (98, 172),
    (104, 180),
    (106, 208),
    (68, 208),
    (70, 180),
  ], rust);
  l.poly([(70, 180), (74, 172), (80, 174), (78, 208), (68, 208)], rustD);
  l.poly([(82, 172), (91, 172), (89, 202), (85, 202)], shirt);
  l.poly([(86, 174), (91, 172), (89, 202), (87, 202)], shirtD);
  l.c.line(81, 172, 84, 202, rustL);
  l.c.line(92, 172, 90, 202, rustD);
  l.c.line(80, 173, 83, 182, rustL);
  l.c.line(93, 173, 91, 182, rustL);
  for (final by in const [184, 191, 198]) {
    l.put(88, by, gold);
  }
  // Pocket.
  l.c.rect(71, 192, 79, 199, rustD, filled: true);
  l.c.line(71, 192, 79, 192, 0xFF6A2A2E);
  // Bow tie.
  l.tri(77, 170, 85, 175, 77, 179, coral);
  l.tri(93, 170, 85, 175, 93, 179, coral);
  l.c.rect(84, 172, 86, 177, 0xFF8E2A44, filled: true);

  // Near arm to the rod, lighter so it separates from the body.
  l.poly([(95, 175), (105, 177), (109, 191), (99, 193)], sleeve);
  l.poly([(100, 188), (110, 190), (115, 198), (106, 201)], sleeve);
  l.c.line(95, 175, 99, 193, rustD);
  l.c.line(99, 193, 106, 201, rustD);
  l.c.rect(103, 187, 106, 190, 0xFF8E5A32, filled: true); // elbow patch
  l.c.line(110, 191, 114, 197, shirt); // cuff
  l.disc(114, 197, 3, skin);
  l.c.line(113, 199, 116, 198, skinD);

  // Neck.
  l.c.rect(82, 164, 92, 173, skinD, filled: true);
  l.c.rect(87, 164, 92, 171, skin, filled: true);

  // Headphones round the neck: cups on the chest, band in front.
  l.c.line(76, 176, 80, 181, 0xFF2A2440, size: 2);
  l.c.line(80, 181, 90, 183, 0xFF2A2440, size: 2);
  l.c.line(90, 183, 96, 181, 0xFF2A2440, size: 2);
  l.c.line(96, 181, 98, 176, 0xFF2A2440, size: 2);
  for (final cx in const [76, 98]) {
    l.c.rect(cx - 3, 169, cx + 3, 178, 0xFFE24A4A, filled: true);
    l.c.rect(cx - 1, 171, cx + 1, 176, 0xFF9E2A3A, filled: true);
    l.c.line(cx - 3, 169, cx + 3, 169, 0xFFFF9A8A);
    l.c.line(cx - 3, 170, cx - 3, 177, 0xFFFF9A8A);
  }

  // Wild hair: a faceted fan and radial spikes, lit from the right.
  const hcx = 87.0, hcy = 146.0;
  int tone(double ang) {
    // Light from the right and above (angle -45 degrees).
    final d = math.cos(ang - (-math.pi / 4));
    return d > 0.45 ? hair : (d > -0.3 ? hairD : hairDD);
  }

  const spikes = <(double, double, double)>[
    // angle (deg), length, half-width (deg)
    (165, 25, 17), (190, 29, 15), (215, 33, 14), (240, 30, 14),
    (262, 36, 13), (285, 31, 14), (308, 35, 14), (332, 29, 15),
    (352, 25, 16), //
  ];
  for (final (deg, len, hw) in spikes) {
    final a = deg * math.pi / 180;
    final a1 = (deg - hw) * math.pi / 180, a2 = (deg + hw) * math.pi / 180;
    const r0 = 16.0;
    final tip = (hcx + math.cos(a) * len, hcy + math.sin(a) * len * 0.92);
    final b1 = (hcx + math.cos(a1) * r0, hcy + math.sin(a1) * r0);
    final b2 = (hcx + math.cos(a2) * r0, hcy + math.sin(a2) * r0);
    final m = (hcx + math.cos(a) * 12, hcy + math.sin(a) * 12);
    l.poly([tip, b1, m], tone(a - 0.35));
    l.poly([tip, m, b2], tone(a + 0.35));
  }
  const n = 14;
  for (var i = 0; i < n; i++) {
    final a1 = (i / n) * math.pi * 2, a2 = ((i + 1) / n) * math.pi * 2;
    l.poly([
      (hcx, hcy),
      (hcx + math.cos(a1) * 18, hcy + math.sin(a1) * 17),
      (hcx + math.cos(a2) * 18, hcy + math.sin(a2) * 17),
    ], tone((a1 + a2) / 2));
  }

  // Face.
  l.c.ellipse(74, 138, 100, 168, skin, filled: true);
  for (var y = 138; y <= 168; y++) {
    for (var x = 74; x <= 100; x++) {
      if (l.at(x, y) != skin) continue;
      if (x < 78 || y > 165 || (x < 80 && y > 161)) l.put(x, y, skinD);
    }
  }
  // Ear on the far side, blush.
  l.c.ellipse(72, 150, 76, 158, skinD, filled: true);
  l.c.line(73, 152, 73, 156, skinDD);
  l.c.rect(91, 158, 95, 159, 0xFFE8907A, filled: true);
  // Nose pointing at the water.
  l.poly([(98, 152), (105, 158), (99, 162), (95, 159)], skin);
  l.c.line(98, 162, 104, 159, skinD);
  l.put(104, 158, 0xFFFFD2B0);
  // Hairline: a zigzag fringe, and bushy brows.
  l.poly([
    (74, 146),
    (76, 140),
    (81, 144),
    (85, 137),
    (90, 143),
    (95, 137),
    (100, 142),
    (101, 146),
    (101, 132),
    (74, 132),
  ], hair);
  l.poly([(74, 146), (76, 140), (81, 144), (74, 132), (80, 132)], hairD);
  l.poly([(76, 140), (81, 144), (85, 137), (80, 134)], hairD);
  l.c.line(77, 147, 86, 147, hairD, size: 2);
  l.c.line(91, 146, 101, 145, hair, size: 2);
  // Round glasses: gold rims, cyan lenses, eyes on the fish.
  for (final cx in const [82, 95]) {
    l.disc(cx, 154, 6.2, gframe);
    l.disc(cx, 154, 5.0, 0xFFBDEFFF);
    l.disc(cx + 1.2, 155, 2.6, 0xFF7ACBE8);
    l.c.rect(cx + 2, 154, cx + 3, 156, ink, filled: true); // pupil
    l.put(cx - 3, 151, 0xFFFFFFFF);
    l.put(cx - 2, 150, 0xFFFFFFFF);
    l.put(cx - 4, 152, 0xFFFFFFFF);
  }
  l.c.line(88, 153, 89, 153, gframe);
  l.c.line(75, 152, 76, 152, gframe);
  // Bushy moustache and a grin.
  l.poly([
    (87, 161),
    (99, 160),
    (104, 163),
    (101, 167),
    (94, 166),
    (87, 165),
  ], hair);
  l.poly([(87, 164), (94, 166), (101, 167), (87, 167)], hairD);
  l.c.line(89, 168, 95, 169, skinDD);
  l.put(96, 168, skinDD);

  // A flyaway tuft over the fringe.
  l.tri(88, 138, 92, 126, 98, 138, hair);

  l.lightEdges(
    {hair: 0xFFFFE2B0, skin: 0xFFFFD2A0, rust: rustL, pants: 0xFF5A6AB0},
    {hair: hairD, skin: skinD, rust: rustD, pants: pantsD},
  );
  l.outline(ink);
  return l;
}

Layer drawBoat() {
  final l = Layer('Boat');
  const wood = 0xFF8A4632, woodL = 0xFFB85E40, woodD = 0xFF55272A;
  const plank = 0xFFE8C9A0;
  // Lantern pole and lantern at the stern.
  l.c.line(39, 198, 39, 182, 0xFF3A2418);
  l.c.rect(35, 174, 43, 182, 0xFF3A2418, filled: true);
  l.c.rect(36, 175, 42, 181, 0xFFFFD866, filled: true);
  l.c.rect(38, 177, 40, 180, 0xFFFFF6C0, filled: true);
  l.c.line(36, 173, 42, 173, 0xFF3A2418);
  l.c.line(38, 171, 40, 171, 0xFF3A2418);
  l.put(39, 172, 0xFF3A2418);
  // A game cartridge propped at the stern.
  l.poly([(52, 200), (50, 184), (62, 183), (63, 200)], 0xFF8A8CA2);
  l.poly([(50, 184), (62, 183), (62, 186), (51, 187)], 0xFFB6B8CC);
  l.c.rect(53, 188, 60, 195, amber, filled: true);
  l.c.rect(54, 189, 59, 191, gold, filled: true);
  l.tri(55, 194, 59, 194, 57, 191, coral);
  l.c.line(53, 199, 62, 199, 0xFF5A5C70);
  // Hull, in facets.
  l.poly([(32, 198), (88, 202), (86, 226), (46, 226), (36, 214)], wood);
  l.poly([(88, 202), (150, 194), (136, 220), (118, 227), (86, 226)], woodL);
  l.poly([(32, 198), (36, 214), (46, 226), (60, 226), (44, 206)], woodD);
  l.poly([(86, 226), (118, 227), (104, 232), (66, 231)], woodD);
  // Plank stripe along the sheer and a waterline stripe.
  l.poly([(32, 198), (88, 202), (88, 206), (33, 203)], plank);
  l.poly([(88, 202), (150, 194), (148, 199), (88, 206)], 0xFFF4DFC0);
  l.c.line(35, 214, 120, 222, teal);
  // Bow post and a little pennant.
  l.c.line(150, 194, 152, 184, 0xFF3A2418);
  l.tri(152, 184, 152, 190, 162, 187, coral);
  l.outline(ink);
  return l;
}

const teal = 0xFF2AA6D0;

Layer drawPhish() {
  final l = Layer('Polygon phish');
  const cx = 180;
  // Line from the rod tip to the hook.
  l.c.line(170, 144, 175, 164, 0xFFEDE8F7);
  l.c.line(175, 164, 178, 170, 0xFFEDE8F7);
  // Hook (a little J).
  l.c.line(178, 168, 178, 174, 0xFFC8CCD4);
  // Body: a faceted kite hanging by its mouth.
  const top = (180.0, 171.0), lef = (167.0, 187.0), rig = (193.0, 185.0);
  const bot = (181.0, 205.0), mid = (180.0, 186.0);
  l.tri(top.$1, top.$2, lef.$1, lef.$2, mid.$1, mid.$2, 0xFFB8F6FF);
  l.tri(top.$1, top.$2, mid.$1, mid.$2, rig.$1, rig.$2, 0xFF63D8F0);
  l.tri(lef.$1, lef.$2, bot.$1, bot.$2, mid.$1, mid.$2, 0xFF2AA6D0);
  l.tri(mid.$1, mid.$2, bot.$1, bot.$2, rig.$1, rig.$2, 0xFF1B6FA8);
  // Side fins and forked tail (separate polygons).
  l.tri(167, 187, 159, 183, 163, 194, 0xFF7AE8F0);
  l.tri(193, 185, 201, 181, 197, 193, 0xFF2AA6D0);
  l.tri(181, 205, 172, 214, 181, 211, 0xFF63D8F0);
  l.tri(181, 205, 190, 214, 181, 211, 0xFF1B6FA8);
  // Wireframe edges.
  const edge = 0xFFE8FFFF;
  for (final (a, b) in [(top, lef), (top, rig), (lef, bot), (rig, bot)]) {
    l.c.line(a.$1.round(), a.$2.round(), b.$1.round(), b.$2.round(), edge);
  }
  l.c.line(
    top.$1.round(),
    top.$2.round(),
    mid.$1.round(),
    mid.$2.round(),
    0xFF8EE6F4,
  );
  l.c.line(
    lef.$1.round(),
    lef.$2.round(),
    rig.$1.round(),
    rig.$2.round(),
    0xFF8EE6F4,
  );
  l.c.line(
    mid.$1.round(),
    mid.$2.round(),
    bot.$1.round(),
    bot.$2.round(),
    0xFF2C94B4,
  );
  // Eye and a worried little mouth.
  l.disc(175, 180, 2.4, 0xFFFFFFFF);
  l.c.rect(175, 180, 176, 181, ink, filled: true);
  l.c.line(178, 175, 182, 175, ink);
  l.put(177, 176, ink);
  l.put(183, 176, ink);
  // Sparkles on the facets.
  for (final (sx, sy) in const [(171, 177), (190, 189)]) {
    l.put(sx, sy, 0xFFFFFFFF);
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      l.put(sx + dx, sy + dy, 0xFFE8FFFF);
    }
  }
  l.outline(0xFF0C3A5A);
  // Splash ring on the water beneath, and drops falling off the tail.
  for (final (rx, ry, rr, col) in const [
    (cx, 221, 16, 0xFF8EE6F4),
    (cx, 221, 24, 0xFF4A8AC8),
  ]) {
    for (var a = 0.0; a < math.pi * 2; a += 0.04) {
      final x = (rx + math.cos(a) * rr).round();
      final y = (ry + math.sin(a) * rr * 0.28).round();
      if (l.at(x, y) == 0 && (x + y) % 3 != 0) l.put(x, y, col);
    }
  }
  for (final (dx, dy) in const [
    (171, 218),
    (190, 217),
    (186, 224),
    (175, 226),
    (193, 212),
    (168, 208),
  ]) {
    l.c.rect(dx, dy, dx, dy + 1, 0xFFBFF4FF, filled: true);
  }
  return l;
}

Layer drawTitle() {
  final l = Layer('Title');
  const face = [0xFFFFE9A0, 0xFFFFD45E, 0xFFFFA83A, 0xFFF08030];
  lettering(
    l,
    'POLYGON',
    128,
    10,
    4,
    face: face,
    hi: 0xFFFFFAD8,
    lo: 0xFFD2561E,
    extrude: magenta,
    depth: 3,
  );
  lettering(
    l,
    'PHISHING',
    128,
    44,
    4,
    face: face,
    hi: 0xFFFFFAD8,
    lo: 0xFFD2561E,
    extrude: magenta,
    depth: 3,
  );
  return l;
}

/// A dark label strip along the bottom for the artist's name.
Layer drawBanner() {
  final l = Layer('Banner');
  for (var y = 226; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (y < 231) {
        if ((y - 226) / 5 > bayer(x, y)) l.put(x, y, 0xFF0A0E2A);
      } else {
        l.put(x, y, 0xFF0A0E2A);
      }
    }
  }
  for (var x = 0; x < size; x++) {
    l.put(x, 231, x % 4 < 3 ? gold : amber);
    l.put(x, 232, 0xFF3A2A6E);
  }
  return l;
}

Layer drawArtist() {
  final l = Layer('Artist');
  lettering(
    l,
    'PROFESSOR POLYANGLE',
    128,
    237,
    2,
    face: const [0xFFFFF6E0, 0xFFFFE9B0],
    hi: 0xFFFFFFFF,
    lo: 0xFFD8B070,
    extrude: 0xFF3A2A6E,
    depth: 1,
  );
  return l;
}

/// Boat's reflection and shadow on the water (own layer, under the boat).
Layer drawReflect() {
  final l = Layer('Boat reflection');
  for (var y = 226; y < 236; y++) {
    final w = 100 - (y - 226) * 4;
    for (var x = 90 - w ~/ 2; x < 90 + w ~/ 2; x++) {
      if ((x + y * 2) % 5 < 3 && (y % 2 == 0)) l.put(x, y, 0xFF081232);
    }
  }
  // Lantern glints on the water.
  for (var y = 204; y < 232; y += 3) {
    final w = 3 + (y - 204) ~/ 6;
    l.c.line(39 - w, y, 39 + w, y, y < 216 ? amber : 0xFFA85A4A);
  }
  return l;
}

/// Merges the rarest colours into their nearest neighbours until [n] are
/// left (so the cover has one small, rich palette), remaps every layer and
/// returns the palette.
Palette reduceColours(Sprite s, int n) {
  final count = <int, int>{};
  for (final v in s.flatten(0)) {
    if (alphaOf(v) > 0) count[v] = (count[v] ?? 0) + 1;
  }
  final keep = count.keys.toList();
  while (keep.length > n) {
    // Drop the colour whose loss costs least: few pixels x a near neighbour.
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
    drawSky(),
    drawVinyl(),
    drawIslands(),
    drawSea(),
    drawReflect(),
    drawGlow(),
    drawProfessor(),
    drawBoat(),
    drawPhish(),
    drawTitle(),
    drawBanner(),
    drawArtist(),
  ];
  final s = Sprite.blank(size, size);
  s.layers.first.name = layers.first.name;
  s.frames.first.cels.first.setAll(0, layers.first.px);
  for (final l in layers.skip(1)) {
    s.addLayer(l.name);
    s.frames.first.cels.last.setAll(0, l.px);
  }
  final pal = reduceColours(s, 48);
  final dir = Directory.fromUri(Platform.script.resolve('.'));
  File('${dir.path}/cover_v1.pixel_sprite.json').writeAsBytesSync(
    utf8.encode(const JsonEncoder.withIndent(' ').convert(s.toJson())),
  );
  File('${dir.path}/cover_v1_256.png').writeAsBytesSync(spriteToPng(s));
  File('${dir.path}/cover_v1_1280.png')
      .writeAsBytesSync(spriteToPng(s, scale: 5));
  File('${dir.path}/cover_v1.palette.json').writeAsBytesSync(
    utf8.encode(const JsonEncoder.withIndent(' ').convert(pal.toJson())),
  );
  final colours = s.flatten(0).toSet().length;
  print('cover: ${s.layers.length} layers, $colours colours');
}
