/// Shapes of the lettering, in whole pixels: speech balloons (a rounded
/// oval with a pointed tail), thought balloons (a cloud with a trail of
/// bubbles), caption boxes and sound effects (bold letters with an
/// outline). Everything is a mask; the outline is the ring of pixels just
/// outside it, so balloon and tail share one clean line.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'glyphs.dart';
import 'layout.dart';
import 'model.dart';
import 'painted.dart';

class BalloonShape {
  BalloonShape({
    required this.bounds,
    required this.fill,
    required this.edge,
    required this.body,
    required this.textBox,
    required this.lines,
    required this.scale,
    required this.hasTail,
  });

  /// Area covered (panel pixels); [fill] and [edge] are masks over it.
  final IRect bounds;
  final Uint8List fill, edge;

  /// The balloon without its tail, and where the words go.
  final IRect body;
  final IRect textBox;
  final List<String> lines;
  final int scale;
  final bool hasTail;

  bool fillAt(int x, int y) =>
      bounds.contains(x, y) &&
      fill[(y - bounds.y) * bounds.w + x - bounds.x] == 1;

  bool edgeAt(int x, int y) =>
      bounds.contains(x, y) &&
      edge[(y - bounds.y) * bounds.w + x - bounds.x] == 1;

  bool hit(int x, int y) => fillAt(x, y) || edgeAt(x, y);
}

/// Superellipse power: 4 is a squarish oval, which holds lines of text
/// with little wasted room.
const _power = 4.0;
final _cornerReach = math.pow(2, 1 / _power).toDouble();

BalloonShape shapeBalloon(Lettering l, GlyphFont font) {
  final s = l.size;
  final lines = wrapText(l.text, font, s, l.wrap);
  final (tw, th) = l.kind == LetterKind.sfx
      ? boldBlockSize(lines, font, s)
      : textBlockSize(lines, font, s);
  final tx0 = l.cx - tw ~/ 2, ty0 = l.cy - th ~/ 2;
  final textBox = IRect(tx0, ty0, tw, th);

  switch (l.kind) {
    case LetterKind.caption:
      final padX = 3 + s, padY = 2 + s;
      final body = IRect(
        tx0 - padX,
        ty0 - padY,
        math.max(8, tw + 2 * padX),
        math.max(6, th + 2 * padY),
      );
      return _fromMask(
        body.x,
        body.y,
        body.w,
        body.h,
        (x, y) => true,
        body,
        textBox,
        lines,
        s,
        false,
      );
    case LetterKind.sfx:
      return _sfx(l, font, lines, textBox);
    case LetterKind.speech:
    case LetterKind.thought:
      break;
  }
  final thought = l.kind == LetterKind.thought;
  final pad = 2.0 + s;
  final a = math.max(7.0, tw / 2 * _cornerReach + pad);
  final b = math.max(5.0, th / 2 * _cornerReach + pad);
  // The middle of the text block (exact, so odd sizes stay inside).
  final mx = tx0 + tw / 2, my = ty0 + th / 2;
  bool inBody(double px, double py) {
    final dx = (px - mx).abs() / a, dy = (py - my).abs() / b;
    return math.pow(dx, _power) + math.pow(dy, _power) <= 1;
  }

  final body = IRect(
    (mx - a).floor(),
    (my - b).floor(),
    (2 * a).ceil() + 1,
    (2 * b).ceil() + 1,
  );
  // Cloud bumps round the edge.
  final bumps = <(double, double, double)>[];
  if (thought) {
    final rb = (math.min(a, b) * 0.5).clamp(3.0, 10.0);
    final perimeter = 2 * math.pi * math.sqrt((a * a + b * b) / 2);
    final n = math.max(6, (perimeter / (rb * 1.45)).round());
    for (var k = 0; k < n; k++) {
      final t = 2 * math.pi * (k + 0.5) / n;
      final c = math.cos(t), sn = math.sin(t);
      // Point on the superellipse at angle t.
      final ex = mx + a * c.sign * math.pow(c.abs(), 2 / _power);
      final ey = my + b * sn.sign * math.pow(sn.abs(), 2 / _power);
      bumps.add((ex, ey, rb));
    }
  }
  // Tail: a point (speech) or bubbles (thought), if the tip is outside.
  final tipX = l.tx + 0.5, tipY = l.ty + 0.5;
  final tail = l.kind.hasTail && !inBody(tipX, tipY);
  final dirX = tipX - mx, dirY = tipY - my;
  final dist = math.max(1e-6, math.sqrt(dirX * dirX + dirY * dirY));
  final ux = dirX / dist, uy = dirY / dist;
  // Where the line to the tip leaves the body.
  var edgeT = 0.0;
  if (tail) {
    var lo = 0.0, hi = dist;
    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) / 2;
      if (inBody(mx + ux * mid, my + uy * mid)) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    edgeT = lo;
  }
  final trail = <(double, double, double)>[];
  if (tail && thought) {
    final gap = dist - edgeT;
    final r0 = (math.min(a, b) * 0.42).clamp(3.0, 7.0);
    // Three shrinking bubbles leading off the cloud, the last at most at
    // the tip.
    final steps = [r0 * 2.2, r0 * 4.5, r0 * 6.4];
    final fit = math.min(1.0, gap / steps.last);
    for (var i = 0; i < 3; i++) {
      final d = edgeT + steps[i] * fit;
      trail.add((
        mx + ux * d,
        my + uy * d,
        math.max(1.2, r0 * [1.0, 0.72, 0.5][i]),
      ));
    }
  }
  final hw = (math.min(a, b) * 0.42).clamp(2.0, 6.0);
  // Base of the speech tail: across the line, at the middle.
  final bx1 = mx - uy * hw, by1 = my + ux * hw;
  final bx2 = mx + uy * hw, by2 = my - ux * hw;
  bool inTail(double px, double py) {
    if (!tail || thought) return false;
    double side(double ax, double ay, double bx, double by) =>
        (bx - ax) * (py - ay) - (by - ay) * (px - ax);
    final d1 = side(bx1, by1, bx2, by2);
    final d2 = side(bx2, by2, tipX, tipY);
    final d3 = side(tipX, tipY, bx1, by1);
    final neg = d1 < 0 || d2 < 0 || d3 < 0;
    final pos = d1 > 0 || d2 > 0 || d3 > 0;
    if (!(neg && pos)) return true;
    // Near the tip the triangle is thinner than a pixel: keep a line of
    // pixels along its middle so the point never breaks up.
    final t = (((px - mx) * ux + (py - my) * uy) / dist).clamp(0.0, 1.0);
    final cx = mx + ux * dist * t, cy = my + uy * dist * t;
    final dx = px - cx, dy = py - cy;
    return dx * dx + dy * dy <= 0.75 * 0.75;
  }

  bool inCircles(List<(double, double, double)> cs, double px, double py) {
    for (final (cx, cy, r) in cs) {
      final dx = px - cx, dy = py - cy;
      if (dx * dx + dy * dy <= r * r) return true;
    }
    return false;
  }

  var x0 = body.x, y0 = body.y, x1 = body.right, y1 = body.bottom;
  for (final (cx, cy, r) in [...bumps, ...trail]) {
    x0 = math.min(x0, (cx - r).floor());
    y0 = math.min(y0, (cy - r).floor());
    x1 = math.max(x1, (cx + r).ceil() + 1);
    y1 = math.max(y1, (cy + r).ceil() + 1);
  }
  if (tail && !thought) {
    x0 = math.min(x0, l.tx);
    y0 = math.min(y0, l.ty);
    x1 = math.max(x1, l.tx + 1);
    y1 = math.max(y1, l.ty + 1);
  }
  return _fromMask(
    x0,
    y0,
    x1 - x0,
    y1 - y0,
    (x, y) {
      final px = x + 0.5, py = y + 0.5;
      return inBody(px, py) ||
          inCircles(bumps, px, py) ||
          inCircles(trail, px, py) ||
          inTail(px, py);
    },
    body,
    textBox,
    lines,
    s,
    tail,
  );
}

/// Builds the fill and a 1-pixel outline ring (4-neighbours) round it.
BalloonShape _fromMask(
  int x0,
  int y0,
  int w,
  int h,
  bool Function(int x, int y) inside,
  IRect body,
  IRect textBox,
  List<String> lines,
  int scale,
  bool tail,
) {
  // One pixel of room on every side for the outline.
  final bx = x0 - 1, by = y0 - 1, bw = w + 2, bh = h + 2;
  final fill = Uint8List(bw * bh), edge = Uint8List(bw * bh);
  for (var y = 0; y < bh; y++) {
    for (var x = 0; x < bw; x++) {
      if (x > 0 &&
          y > 0 &&
          x < bw - 1 &&
          y < bh - 1 &&
          inside(bx + x, by + y)) {
        fill[y * bw + x] = 1;
      }
    }
  }
  _ring(fill, edge, bw, bh, 1);
  return BalloonShape(
    bounds: IRect(bx, by, bw, bh),
    fill: fill,
    edge: edge,
    body: body,
    textBox: textBox,
    lines: lines,
    scale: scale,
    hasTail: tail,
  );
}

/// Marks in [edge] the pixels within [width] (4-neighbour steps) of
/// [fill] that are not in it.
void _ring(Uint8List fill, Uint8List edge, int w, int h, int width) {
  var front = Uint8List.fromList(fill);
  for (var step = 0; step < width; step++) {
    final next = Uint8List.fromList(front);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        if (front[i] == 1) continue;
        if ((x > 0 && front[i - 1] == 1) ||
            (x < w - 1 && front[i + 1] == 1) ||
            (y > 0 && front[i - w] == 1) ||
            (y < h - 1 && front[i + w] == 1)) {
          next[i] = 1;
        }
      }
    }
    front = next;
  }
  for (var i = 0; i < fill.length; i++) {
    if (front[i] == 1 && fill[i] == 0) edge[i] = 1;
  }
}

/// Sound effects: the letters are the fill (bold), with a thick outline.
BalloonShape _sfx(Lettering l, GlyphFont font, List<String> lines, IRect text) {
  final s = l.size;
  final ow = math.max(1, (s + 1) ~/ 2);
  final bx = text.x - ow - 1, by = text.y - ow - 1;
  final bw = text.w + 2 * ow + 2, bh = text.h + 2 * ow + 2;
  final fill = Uint8List(bw * bh), edge = Uint8List(bw * bh);
  forEachInkPixel(lines, font, s, text.x, text.y, text.w, (x, y) {
    final ix = x - bx, iy = y - by;
    if (ix >= 0 && iy >= 0 && ix < bw && iy < bh) fill[iy * bw + ix] = 1;
  }, bold: true);
  _ring(fill, edge, bw, bh, ow);
  return BalloonShape(
    bounds: IRect(bx, by, bw, bh),
    fill: fill,
    edge: edge,
    body: text,
    textBox: text,
    lines: lines,
    scale: s,
    hasTail: false,
  );
}

/// Draws [l] into a panel picture ([w]×[h] ARGB), clipped to it. A painted
/// outline (and the sound effect doodles) use the lettering's colours.
void drawLettering(Uint32List px, int w, int h, Lettering l, GlyphFont font) {
  final shape = shapeBalloon(l, font);
  final b = shape.bounds;
  final sfx = l.kind == LetterKind.sfx;
  // Painted outlines go under the letters of a sound effect, over a
  // balloon's fill.
  if (l.painted && sfx) {
    paintShapeOutline(px, w, h, shape, l, l.outline, l.echoColor);
  }
  for (var y = 0; y < b.h; y++) {
    final py = b.y + y;
    if (py < 0 || py >= h) continue;
    for (var x = 0; x < b.w; x++) {
      final pxx = b.x + x;
      if (pxx < 0 || pxx >= w) continue;
      final i = y * b.w + x;
      if (shape.edge[i] == 1) {
        if (!l.painted) px[py * w + pxx] = l.outline;
      } else if (shape.fill[i] == 1) {
        px[py * w + pxx] = sfx ? l.textColor : l.fill;
      }
    }
  }
  if (l.painted && !sfx) {
    paintShapeOutline(px, w, h, shape, l, l.outline, l.echoColor);
  }
  if (sfx) {
    paintDoodles(px, w, h, shape, l, l.doodleColor, l.echoColor);
    return;
  }
  final t = shape.textBox;
  forEachInkPixel(shape.lines, font, shape.scale, t.x, t.y, t.w, (x, y) {
    if (x >= 0 && y >= 0 && x < w && y < h) px[y * w + x] = l.textColor;
  });
}
