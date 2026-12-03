/// Small helpers for painting pictures point by point: steady noise,
/// shapes, and a chunky 5 x 5 letter set of our own.
library;

import 'dart:math' as math;

const inkBlack = 0xFF17171B, paperWhite = 0xFFF4EFE2;

/// A steady random number 0..1 for a texel.
double hash01(int x, int y, [int k = 0]) {
  var n = (x * 374761393 + y * 668265263 + k * 362437) & 0xFFFFFFFF;
  n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF;
  return ((n ^ (n >> 16)) & 0xFFFF) / 65535;
}

/// Smooth noise 0..1 (blended between the corners of a grid of 1).
double softNoise(double x, double y, [int k = 0]) {
  final x0 = x.floor(), y0 = y.floor();
  final fx = x - x0, fy = y - y0;
  final sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  final a = hash01(x0, y0, k), b = hash01(x0 + 1, y0, k);
  final c = hash01(x0, y0 + 1, k), d = hash01(x0 + 1, y0 + 1, k);
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy;
}

const _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

/// Whether the texel at ([x], [y]) is on for an amount [t] (0..1) of an
/// ordered dither (an airbrushed blend in flat colours).
bool dither(double x, double y, double t) =>
    t * 16 > _bayer[(y.floor() & 3) * 4 + (x.floor() & 3)] + 0.5;

bool inEllipse(double x, double y, double cx, double cy, double rx, double ry) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return dx * dx + dy * dy <= 1;
}

/// How far ([x], [y]) is from the line a-b.
double toLine(double x, double y, double ax, double ay, double bx, double by) {
  final dx = bx - ax, dy = by - ay;
  final l = dx * dx + dy * dy;
  final t = l == 0
      ? 0.0
      : (((x - ax) * dx + (y - ay) * dy) / l).clamp(0.0, 1.0);
  final px = ax + dx * t - x, py = ay + dy * t - y;
  return math.sqrt(px * px + py * py);
}

bool inPoly(double x, double y, List<(double, double)> p) {
  var inside = false;
  for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
    final (xi, yi) = p[i];
    final (xj, yj) = p[j];
    if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

/// A star with [points] points round ([cx], [cy]).
bool inStar(
  double x,
  double y,
  double cx,
  double cy,
  double r, {
  int points = 5,
  double inner = 0.45,
  double turn = 0,
}) => inPoly(x, y, [
  for (var i = 0; i < points * 2; i++)
    (
      cx + math.sin(turn + i * math.pi / points) * (i.isEven ? r : r * inner),
      cy - math.cos(turn + i * math.pi / points) * (i.isEven ? r : r * inner),
    ),
]);

bool inHeart(double x, double y, double cx, double cy, double r) {
  final u = (x - cx) / r, v = -(y - cy) / r + 0.25;
  final q = u * u + v * v - 1;
  return q * q * q - u * u * v * v * v <= 0;
}

/// Our chunky capitals and digits, five rows of five each.
const _glyphs = <String, String>{
  'A': '0111010001111111000110001',
  'B': '1111010001111101000111110',
  'C': '0111110000100001000001111',
  'D': '1111010001100011000111110',
  'E': '1111110000111101000011111',
  'F': '1111110000111101000010000',
  'G': '0111110000100111000101111',
  'H': '1000110001111111000110001',
  'I': '1111100100001000010011111',
  'J': '0011100001000011000101110',
  'K': '1000110010111001001010001',
  'L': '1000010000100001000011111',
  'M': '1000111011101011000110001',
  'N': '1000111001101011001110001',
  'O': '0111010001100011000101110',
  'P': '1111010001111101000010000',
  'Q': '0111010001101011001001101',
  'R': '1111010001111101001010001',
  'S': '0111110000011100000111110',
  'T': '1111100100001000010000100',
  'U': '1000110001100011000101110',
  'V': '1000110001100010101000100',
  'W': '1000110001101011101110001',
  'X': '1000101010001000101010001',
  'Y': '1000101010001000010000100',
  'Z': '1111100010001000100011111',
  '0': '0111010011101011100101110',
  '1': '0010001100001000010001110',
  '2': '1111000001011101000011111',
  '3': '1111000001011100000111110',
  '4': '1001010010111110001000010',
  '5': '1111110000111100000111110',
  '6': '0111010000111101000101110',
  '7': '1111100001000100010000100',
  '8': '0111010001011101000101110',
  '9': '0111010001011110000101110',
  '!': '0010000100001000000000100',
  '?': '1111000001001100000000100',
};

/// How many cells wide [text] is (five a letter, one between).
int textCells(String text) => text.isEmpty ? 0 : text.length * 6 - 1;

/// Whether the cell at ([col], [row]) of [text] (five rows high) is ink.
bool textInk(String text, double col, double row) {
  if (row < 0 || row >= 5 || col < 0) return false;
  final c = col.floor(), i = c ~/ 6, k = c % 6;
  if (i >= text.length || k > 4) return false;
  final g = _glyphs[text[i].toUpperCase()];
  return g != null && g.codeUnitAt(row.floor() * 5 + k) == 0x31;
}
