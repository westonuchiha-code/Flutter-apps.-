/// Hand-painted looks drawn with pixel_kit's brush art: wobbly panel
/// borders, painted balloon / caption / sound-effect outlines (with an echo
/// line beside them) and doodle stamps around sound effects. Everything is
/// deterministic (same inputs, same pixels) and uses only the colours it is
/// given, so the palette lock still holds.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';

import 'balloon.dart';
import 'model.dart';

/// The painted border that applies to [panel] on [page], or null for the
/// plain straight one.
BorderArt? effectiveBorder(ComicPage page, Panel panel) {
  final b = panel.borderArt ?? page.borderArt;
  return b != null && b.painted ? b : null;
}

/// How far in from the panel edge a border of this look can reach (line,
/// wobble and echo), so tests and layouts know the band it stays inside.
int borderReach(BorderArt b) {
  final w = b.width.toDouble();
  final amp = b.wobble * (0.5 + w * 0.12);
  final line = _centre(b) + w / 2 + amp + 1;
  if (!b.echo) return line.ceil();
  final ew = _echoWidth(b);
  return (_centre(b) + _echoGap(b) + ew / 2 + b.wobble * (0.5 + ew * 0.12) + 1)
      .ceil();
}

int _centre(BorderArt b) =>
    (b.width / 2 + b.wobble * (0.5 + b.width * 0.12)).ceil();

double _echoWidth(BorderArt b) => math.max(1.0, b.width * 0.6);

int _echoGap(BorderArt b) =>
    math.max(2, (b.width / 2 + _echoWidth(b) / 2 + 1).ceil());

/// Draws the border of a [w]×[h] panel picture into [px], inside its edge.
/// [color] is the line, [echoColor] the echo; [seed] makes each panel's
/// hand a little different.
void paintBorder(
  Uint32List px,
  int w,
  int h,
  BorderArt b,
  int color,
  int echoColor,
  int seed,
) {
  if (w < 4 || h < 4) return;
  final c = Canvas(px, w, h);
  final m = math.min(_centre(b), math.min(w, h) ~/ 2 - 1);
  final g = _echoGap(b);
  final x1 = w - 1 - m, y1 = h - 1 - m;
  // Four sides, each as a line of points a few pixels apart.
  List<BrushPoint> side(int ax, int ay, int bx, int by) {
    final n = math.max(
      2,
      (math.max((bx - ax).abs(), (by - ay).abs()) / 6).ceil(),
    );
    return [
      for (var i = 0; i <= n; i++)
        (ax + ((bx - ax) * i / n).round(), ay + ((by - ay) * i / n).round()),
    ];
  }

  final sides = [
    (side(m, m, x1, m), 0, g),
    (side(x1, m, x1, y1), -g, 0),
    (side(m, y1, x1, y1), 0, -g),
    (side(m, m, m, y1), g, 0),
  ];
  final ew = _echoWidth(b);
  final echoes = <BrushCoverage>[];
  final mains = <BrushCoverage>[];
  for (var i = 0; i < sides.length; i++) {
    final (pts, dx, dy) = sides[i];
    final s = seed * 31 + i * 101 + b.seed * 7;
    mains.add(
      brushArea(
        w,
        h,
        pts,
        width: b.width.toDouble(),
        wobble: b.wobble,
        dry: b.dry,
        taper: 0,
        seed: s,
      ),
    );
    if (b.echo) {
      echoes.add(
        brushArea(
          w,
          h,
          [for (final p in pts) (p.$1 + dx, p.$2 + dy)],
          width: ew,
          wobble: b.wobble,
          dry: b.dry,
          taper: 0,
          seed: s,
          dryHash: s + 7777,
        ),
      );
    }
  }
  // Echoes first (underneath), then the main lines.
  for (final e in echoes) {
    e.paint(c, echoColor);
  }
  for (final e in mains) {
    e.paint(c, color);
  }
}

// ---- Painted outlines ----

const _dirs = [
  (-1, 0),
  (-1, -1),
  (0, -1),
  (1, -1),
  (1, 0),
  (1, 1),
  (0, 1),
  (-1, 1),
];

/// Outer contours (one per 8-connected blob) of [mask] ([w]×[h]), as
/// ordered pixel lists, by Moore-neighbour tracing.
List<List<BrushPoint>> traceContours(Uint8List mask, int w, int h) {
  bool on(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && mask[y * w + x] != 0;
  final seen = Uint8List(w * h);
  final out = <List<BrushPoint>>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!on(x, y) || seen[y * w + x] != 0) continue;
      // Flood the blob so it is traced once.
      final stack = [(x, y)];
      seen[y * w + x] = 1;
      while (stack.isNotEmpty) {
        final (cx, cy) = stack.removeLast();
        for (final (dx, dy) in _dirs) {
          final nx = cx + dx, ny = cy + dy;
          if (on(nx, ny) && seen[ny * w + nx] == 0) {
            seen[ny * w + nx] = 1;
            stack.add((nx, ny));
          }
        }
      }
      out.add(_trace(on, x, y, w * h * 4));
    }
  }
  return out;
}

List<BrushPoint> _trace(bool Function(int, int) on, int sx, int sy, int cap) {
  final path = <BrushPoint>[(sx, sy)];
  var px = sx, py = sy;
  var back = 0; // direction from the pixel to the empty one we came past
  (int, int)? first;
  for (var guard = 0; guard < cap; guard++) {
    int? found;
    for (var i = 1; i <= 8; i++) {
      final d = (back + i) % 8;
      if (on(px + _dirs[d].$1, py + _dirs[d].$2)) {
        found = d;
        break;
      }
    }
    if (found == null) break; // a single pixel
    final nx = px + _dirs[found].$1, ny = py + _dirs[found].$2;
    final prev = (found + 7) % 8;
    final cx = px + _dirs[prev].$1, cy = py + _dirs[prev].$2;
    final step = (nx, ny);
    if (px == sx && py == sy && first != null && step == first) break;
    first ??= step;
    // Direction from the new pixel back to the last empty one.
    final ddx = cx - nx, ddy = cy - ny;
    back = _dirs.indexWhere((d) => d.$1 == ddx && d.$2 == ddy);
    if (back < 0) back = 0;
    px = nx;
    py = ny;
    path.add((px, py));
  }
  return path;
}

/// Paints the outline of [shape] (panel pixels) as brush strokes: [outline]
/// colour, plus an optional echo line in [echoColor] that only shows
/// outside the balloon. Sound effects also keep the letters clean (the
/// caller draws them over this).
void paintShapeOutline(
  Uint32List px,
  int w,
  int h,
  BalloonShape shape,
  Lettering l,
  int outline,
  int echoColor,
) {
  final b = shape.bounds;
  final mask = Uint8List(b.w * b.h);
  for (var i = 0; i < mask.length; i++) {
    if (shape.fill[i] == 1 || shape.edge[i] == 1) mask[i] = 1;
  }
  final contours = traceContours(mask, b.w, b.h);
  final c = Canvas(px, w, h);
  final width = l.paintWidth.toDouble();
  final seed = l.text.length * 13 + l.cx * 7 + l.cy * 3 + l.kind.index;
  final gap = math.max(2, l.paintWidth);
  final echoes = <BrushCoverage>[];
  final mains = <BrushCoverage>[];
  for (var k = 0; k < contours.length; k++) {
    final raw = contours[k];
    if (raw.length < 2) continue;
    // Every other pixel, closed back on itself with a little overlap.
    final pts = <BrushPoint>[
      for (var i = 0; i < raw.length; i += 2)
        (raw[i].$1 + b.x, raw[i].$2 + b.y),
    ];
    pts
      ..add((raw[0].$1 + b.x, raw[0].$2 + b.y))
      ..add((
        raw[math.min(2, raw.length - 1)].$1 + b.x,
        raw[math.min(2, raw.length - 1)].$2 + b.y,
      ));
    final s = seed + k * 17;
    mains.add(
      brushArea(
        w,
        h,
        pts,
        width: width,
        wobble: 0.4,
        dry: 0.2,
        taper: 0,
        seed: s,
      ),
    );
    if (l.echo) {
      final cov = brushArea(
        w,
        h,
        [for (final p in pts) (p.$1 + gap, p.$2 + gap)],
        width: math.max(1, width * 0.6),
        wobble: 0.4,
        dry: 0.2,
        taper: 0,
        seed: s,
        dryHash: s + 7777,
      );
      // Not over the balloon itself.
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (cov.has(x, y) && shape.fillAt(x, y)) cov.bits[y * w + x] = 0;
        }
      }
      echoes.add(cov);
    }
  }
  for (final e in echoes) {
    e.paint(c, echoColor);
  }
  for (final e in mains) {
    e.paint(c, outline);
  }
}

/// Doodle stamps either side of (and above) a sound effect's letters.
void paintDoodles(
  Uint32List px,
  int w,
  int h,
  BalloonShape shape,
  Lettering l,
  int color,
  int echoColor,
) {
  final kind = l.doodle;
  if (kind == null) return;
  final c = Canvas(px, w, h);
  final t = shape.textBox;
  final s = l.doodleScale;
  final r = 5 * s + 2;
  final seed = l.text.length * 11 + l.cx + l.cy * 5;
  int cx(int x) => x.clamp(r, math.max(r, w - 1 - r));
  int cy(int y) => y.clamp(r, math.max(r, h - 1 - r));
  final spots = [
    (t.x - r, t.y + t.h ~/ 2),
    (t.right + r, t.y + t.h ~/ 3),
    (t.right - t.w ~/ 4, t.y - r + 2),
  ];
  for (var i = 0; i < spots.length; i++) {
    stampDoodle(
      c,
      kind,
      cx(spots[i].$1),
      cy(spots[i].$2),
      color,
      scale: s,
      rotation: i == 1 ? 1 : 0,
      jitter: 0.6,
      seed: seed + i * 3,
      echo: l.echo,
      echoColor: echoColor,
      echoDx: 2,
      echoDy: 2,
    );
  }
}
