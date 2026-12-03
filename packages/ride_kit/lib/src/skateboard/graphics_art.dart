/// Deck graphics after the owner's own pictures (Owner Art: the same
/// subjects as character_kit's `owner_*` prints), redrawn here for a
/// deck: tall, nose up, the main picture between the trucks (which sit
/// about rows 28 and 102 of the 128).
library;

import 'dart:math' as math;

import '../pix.dart';
import 'graphics.dart';

/// How far ([x], [y]) is from the line through [p].
double _toPath(double x, double y, List<(double, double)> p) {
  var best = 1e9;
  for (var i = 0; i + 1 < p.length; i++) {
    final d = toLine(x, y, p[i].$1, p[i].$2, p[i + 1].$1, p[i + 1].$2);
    if (d < best) best = d;
  }
  return best;
}

/// A cross with arms [r] long, [t] thick.
bool _cross(double x, double y, double cx, double cy, double r, double t) =>
    toLine(x, y, cx - r, cy - r, cx + r, cy + r) < t ||
    toLine(x, y, cx - r, cy + r, cx + r, cy - r) < t;

/// A run of paint down from [y0] to a blob at [y1].
bool _drip(double x, double y, double cx, double y0, double y1, double t) =>
    toLine(x, y, cx, y0, cx, y1) < t ||
    inEllipse(x, y, cx, y1, t + 0.9, t + 1.6);

/// A loop of line.
bool _loop(
  double x,
  double y,
  double cx,
  double cy,
  double rx,
  double ry,
  double t,
) =>
    inEllipse(x, y, cx, cy, rx, ry) && !inEllipse(x, y, cx, cy, rx - t, ry - t);

/// Whether a thing [inside] has an edge within [g] of ([x], [y]).
bool _near(
  bool Function(double x, double y) inside,
  double x,
  double y,
  double g,
) {
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    if (inside(x + math.cos(a) * g, y + math.sin(a) * g)) return true;
  }
  return false;
}

/// The stitched skull in profile under its scribble cloud, paint
/// running a long way down the board.
int? ownerSkullArt(GraphicInk k, double x, double y, String w) {
  bool head(double px, double py) =>
      inEllipse(px, py, 18, 53, 14, 12.5) ||
      (px > 19 &&
          px < 36 &&
          py > 55 &&
          py < 73 &&
          !(px > 33.5 && py > 70.5 && px + py > 105)) ||
      inPoly(px, py, [(8, 58), (22, 68), (17, 96), (3, 96)]);
  // The eye band: lashes over it, stitches in it, paint running from it.
  if (y > 50 && y < 55.5 && x > 11 && x < 36) {
    if (y > 51.6 && y < 54 && x < 27 && (x - 12.5) % 3.2 < 1) return paperWhite;
    if (_cross(x, y, 31, 52.8, 1.5, 0.45)) return paperWhite;
    return inkBlack;
  }
  for (var cx = 13.0; cx < 35; cx += 4) {
    if (inPoly(x, y, [(cx - 1.5, 50.5), (cx + 1.5, 50.5), (cx, 44.5)])) {
      return inkBlack;
    }
  }
  if (_drip(x, y, 15, 55, 90, 0.9) || _drip(x, y, 22, 55, 104, 0.9)) {
    return inkBlack;
  }
  if (_drip(x, y, 28.5, 73, 84, 0.7)) return inkBlack;
  // The nose and the barred teeth.
  if (_toPath(x, y, [(36, 56.5), (38.6, 58.5), (36.2, 60.5), (38.6, 62.5)]) <
      0.75) {
    return inkBlack;
  }
  if (x > 23 && x < 36 && y > 64 && y < 73) {
    if (y < 65.2 || (x - 23.6) % 3 < 1.1) return inkBlack;
  }
  if (head(x, y)) {
    // Paint thrown over the bone.
    if (softNoise(x * 0.3, y * 0.3, 3) > 0.68) return k.a;
    if (softNoise(x * 0.34 + 9, y * 0.34, 5) > 0.7) return k.b;
    if (softNoise(x * 0.4, y * 0.4 + 7, 8) > 0.74) return k.c;
    return paperWhite;
  }
  if (_near(head, x, y, 1.5)) return inkBlack;
  // The scribble cloud.
  for (var i = 0; i < 6; i++) {
    final cx = 7.5 + i * 5, cy = 13 + 1.8 * math.sin(i * 2.1);
    if (_loop(x, y, cx, cy, 4 + (i.isOdd ? 0.7 : 0), 5 + (i % 3) * 0.8, 1.1)) {
      return i.isEven ? k.c : paperWhite;
    }
  }
  // Crosses towards the tail.
  for (final (cx, cy) in [(30.0, 96.0), (9.0, 110.0), (31.0, 116.0)]) {
    if (_cross(x, y, cx, cy, 2.2, 0.6)) return k.a;
  }
  return null;
}

/// The marbled face: combed paint over the whole deck, two big swirled
/// eyes and a grille. The same on both sides.
int? ownerMarbleArt(GraphicInk k, double x, double y, String w) {
  final ax = (x - 20).abs();
  // Eyes: a big pair, and a small pair looking back from the tail.
  for (final (ex, ey, r) in [(9.6, 52.0, 8.4), (5.5, 112.0, 4.6)]) {
    final dx = ax - ex, dy = y - ey;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d < r) {
      if (d < r * 0.24) return inkBlack;
      final t = d * 3.4 / r + math.atan2(dy, dx) / (2 * math.pi);
      return (t - t.floor()) < 0.5 ? k.a : paperWhite;
    }
    if (d < r + 1.5) return inkBlack;
  }
  // The grille.
  if (ax < 11.5 && y > 68 && y < 84) {
    if (ax > 10 || y < 69.5 || y > 82.5) return inkBlack;
    if ((ax + 1.75) % 3.5 < 1 || (y - 69.5) % 4.4 > 3.5) return k.b;
    return k.c;
  }
  final v = math.sin(
    ax * 0.55 + y * 0.21 + softNoise(ax * 0.16, y * 0.1, 7) * 6.5,
  );
  return v > 0.45 ? k.a : (v < -0.6 ? k.b : null);
}

/// The sprayed frown: struck-out eyes in blots, a wide frown, paint
/// running to the tail, over a haze of spray dots.
int? ownerSprayArt(GraphicInk k, double x, double y, String w) {
  // The brow in one stroke, hair ticks over it.
  if (_toPath(x, y, [(4, 43), (11, 38.5), (22, 36.5), (36, 40.5)]) < 1.5) {
    return k.c;
  }
  for (final cx in [10.0, 16.0, 22.0, 28.0]) {
    if (toLine(x, y, cx, 26 + (cx - 19).abs() * 0.3, cx - 1, 32) < 0.7) {
      return k.c;
    }
  }
  for (final (cx, run) in [(10.5, 108.0), (29.5, 92.0)]) {
    if (_cross(x, y, cx, 53, 5.4, 1.3)) return k.c;
    if (_drip(x, y, cx, 57, run, 0.8)) return k.c;
  }
  if (_toPath(x, y, [(15, 62), (17, 66.5), (20, 63), (23, 66.5), (25, 62)]) <
      0.85) {
    return k.c;
  }
  if (_toPath(x, y, [(7, 87), (12, 79), (20, 76.5), (28, 79), (33, 87)]) <
      1.5) {
    return k.c;
  }
  if (_drip(x, y, 33, 87, 118, 0.7) || _drip(x, y, 7, 87, 97, 0.7)) return k.c;
  // A scrape of another colour.
  if (x > 26 && x < 37 && y > 68 && y < 71) return k.b;
  // Blots of spray behind the eyes, then the haze, in dots.
  final gx = (x / 2.5).floor() * 2.5 + 1.25,
      gy = (y / 2.5).floor() * 2.5 + 1.25;
  final dd = (x - gx) * (x - gx) + (y - gy) * (y - gy);
  for (final cx in [10.5, 29.5]) {
    if (inEllipse(gx, gy, cx, 53, 9, 9) && dd < 1.1) return k.b;
  }
  final hx = (gx - 20) / 21, hy = (gy - 60) / 46;
  final tone = 1.1 - 1.2 * (hx * hx + hy * hy);
  if (tone > 0.1 && dd < tone.clamp(0.0, 1.0) * 1.9) return k.a;
  if (hash01(x.floor(), y.floor(), 31) < 0.012) return k.c;
  return null;
}

/// The head and its spring (drawn seven rows further up the deck).
int? _springHead(GraphicInk k, double x, double y) {
  bool head(double px, double py) {
    final a = math.atan2(py - 64, px - 20);
    final g = 1 + 0.06 * math.sin(3 * a + 2.2) + 0.04 * math.sin(5 * a + 4.4);
    return inEllipse(px, py, 20, 64, 16.5 * g, 15 * g);
  }

  // The spring on its stalk.
  if (x > 19.2 && x < 20.8 && y > 40 && y < 50) return inkBlack;
  for (final (cy, rx) in [(42.0, 6.5), (38.5, 5.4), (35.0, 4.3), (31.5, 3.2)]) {
    if (_loop(x, y, 20, cy, rx, 2.3, 1)) return inkBlack;
  }
  if (head(x, y)) {
    // Drops along the brow.
    if (y > 53 && y < 55.2 && x > 8 && x < 32 && (x - 8) % 3 < 1.2) {
      return paperWhite;
    }
    // Eyes like steps cut downwards under bar brows.
    for (final cx in [12.5, 27.5]) {
      final dx = (x - cx).abs(), dy = y - 58;
      if (dy > 0 && dy < 2 && dx < 4.6) return inkBlack;
      for (var i = 0; i < 3; i++) {
        if (dy > 2.3 + i * 1.9 && dy < 4.2 + i * 1.9 && dx < 3.6 - i * 1.3) {
          return i == 2 ? inkBlack : paperWhite;
        }
      }
    }
    // The nose: a line with a foot, two blocks under it.
    if ((x > 19.3 && x < 20.7 && y > 58 && y < 68) ||
        (x > 19.3 && x < 24 && y > 66.6 && y < 68)) {
      return inkBlack;
    }
    if (y > 69.5 &&
        y < 71.5 &&
        ((x > 16.5 && x < 18.5) || (x > 22 && x < 24))) {
      return k.b;
    }
    // A row of teeth.
    if (x > 11 && x < 29 && y > 73 && y < 76.6) {
      return y > 73.7 && y < 75.9 && (x - 11.8) % 3 < 1.6
          ? paperWhite
          : inkBlack;
    }
    final sx = x - 14, sy = y - 59;
    return sx * sx / 330 + sy * sy / 250 > 1 ? k.b : k.a;
  }
  if (_near(head, x, y, 1.6)) return inkBlack;
  return null;
}

/// The spring head: a blob of a head with step eyes, a spring on top,
/// its string wandering to the tail and the ladybug robot.
int? ownerSpringArt(GraphicInk k, double x, double y, String w) {
  final head = _springHead(k, x, y - 7);
  if (head != null) return head;
  // The ladybug robot at the tail, and the string to it.
  if (inEllipse(x, y, 20, 117, 6.6, 5)) {
    if ((x - 20).abs() < 0.7 && y > 116) return inkBlack;
    if (y < 116) return paperWhite;
    for (final (cx, cy) in [
      (16.0, 118.0),
      (24.0, 118.0),
      (17.5, 120.5),
      (22.5, 120.5),
    ]) {
      if (inEllipse(x, y, cx, cy, 0.9, 0.9)) return inkBlack;
    }
    return k.c;
  }
  if (inEllipse(x, y, 20, 117, 7.8, 6.2)) return inkBlack;
  if (toLine(x, y, 17.5, 112, 15, 107.5) < 0.6 ||
      toLine(x, y, 22.5, 112, 25, 107.5) < 0.6) {
    return inkBlack;
  }
  if (_toPath(x, y, [
        (22, 86),
        (31, 90),
        (33, 92),
        (12, 97),
        (7, 103),
        (14, 108),
        (20, 106),
        (20, 111),
      ]) <
      0.7) {
    return inkBlack;
  }
  return null;
}
