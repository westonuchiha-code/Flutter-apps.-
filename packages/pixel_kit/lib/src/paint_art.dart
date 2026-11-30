/// More brush art, inspired by the owner's paintings: splatter, drips,
/// watercolour wash, ink scribble, palette-knife slabs and puffy paint.
///
/// Like [brush_art.dart] everything is whole pixels, palette colours only
/// (no blending: tones come from the palette you pass, or from a [snap]
/// function such as a palette lock), deterministic for a given seed, and
/// drawn through [Canvas] so the selection mask and mirrors apply.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'brush_art.dart';
import 'color.dart';
import 'draw.dart';

int _lum(int c) =>
    (299 * redOf(c) + 587 * greenOf(c) + 114 * blueOf(c)) ~/ 1000;

/// A colour with the ink of the paintings: opaque, the same everywhere.
typedef Snap = int Function(int);

/// The darker and lighter neighbours of [color]: the nearest palette
/// colours that are clearly darker / lighter. With no usable palette they
/// are computed (and passed through [snap], e.g. a palette lock), so a
/// colour that cannot go darker (black) gets itself back.
({int dark, int light}) paintTones(
  int color, {
  List<int> palette = const [],
  Snap? snap,
}) {
  final l = _lum(color);
  int? dark, light;
  var dd = 1 << 62, dl = 1 << 62;
  for (final p in palette) {
    if (alphaOf(p) < 128 || p == color) continue;
    final d = colorDistance(p, color);
    final lp = _lum(p);
    if (lp < l - 12 && d < dd) {
      dd = d;
      dark = p;
    } else if (lp > l + 12 && d < dl) {
      dl = d;
      light = p;
    }
  }
  int scale(double f) => argb(
    255,
    (redOf(color) * f).round().clamp(0, 255),
    (greenOf(color) * f).round().clamp(0, 255),
    (blueOf(color) * f).round().clamp(0, 255),
  );
  int lift(double f) => argb(
    255,
    (redOf(color) + (255 - redOf(color)) * f).round(),
    (greenOf(color) + (255 - greenOf(color)) * f).round(),
    (blueOf(color) + (255 - blueOf(color)) * f).round(),
  );
  int fit(int c) => snap == null ? c : snap(c);
  return (dark: dark ?? fit(scale(0.68)), light: light ?? fit(lift(0.38)));
}

/// The pixels a whole-area tool works on when there is no dragged area: the
/// selection (or the whole canvas).
BrushCoverage regionOf(Canvas c) {
  final r = BrushCoverage(c.w, c.h);
  final m = c.mask;
  final x0 = math.max(0, m?.left ?? 0), x1 = math.min(c.w, m?.right ?? c.w);
  final y0 = math.max(0, m?.top ?? 0), y1 = math.min(c.h, m?.bottom ?? c.h);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      r.bits[y * c.w + x] = 1;
    }
  }
  return r;
}

double _vnoise(double x, double y, int seed) {
  final xi = x.floor(), yi = y.floor();
  final fx = artSmooth(x - xi), fy = artSmooth(y - yi);
  final a = artRand(xi, yi, seed), b = artRand(xi + 1, yi, seed);
  final c = artRand(xi, yi + 1, seed), d = artRand(xi + 1, yi + 1, seed);
  return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy;
}

/// Bresenham line into a coverage.
void _covLine(BrushCoverage cov, int x0, int y0, int x1, int y1) {
  var dx = (x1 - x0).abs(), dy = -(y1 - y0).abs();
  final sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
  var err = dx + dy;
  var x = x0, y = y0;
  for (var guard = 0; guard < 100000; guard++) {
    cov.add(x, y);
    if (x == x1 && y == y1) break;
    final e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y += sy;
    }
  }
}

// ---- Splatter ----

/// Throws a splat centred on (cx, cy): a main blob with tendril spikes (some
/// ending in a drop), a few satellite drops and a spray of fine specks.
///
/// [size] is the blob's diameter in pixels; [specks] (0-1) how much fine
/// spray. The blob and its tendrils use one of [colors] (chosen by the
/// seed); the drops and specks each pick from all of them, so a list of 2-4
/// colours gives confetti and a single colour a one-colour splat. Returns
/// the pixel bounds painted, or null.
Rect? splatter(
  Canvas c,
  int cx,
  int cy,
  List<int> colors, {
  int size = 16,
  double specks = 0.5,
  int seed = 1,
}) {
  if (colors.isEmpty) return null;
  size = size.clamp(2, 128);
  final w = c.w, h = c.h;
  final rng = math.Random(seed * 6151 + 29);
  final r = size / 2;
  final grid = Uint8List(w * h);
  var l = w, t = h, rr = -1, bb = -1;
  void put(int x, int y, int ci) {
    if (x < 0 || y < 0 || x >= w || y >= h) return;
    grid[y * w + x] = ci + 1;
    if (x < l) l = x;
    if (x > rr) rr = x;
    if (y < t) t = y;
    if (y > bb) bb = y;
  }

  void disc(double dx, double dy, double rad, int ci) {
    final px = cx + dx, py = cy + dy;
    for (var y = (py - rad - 1).floor(); y <= (py + rad + 1).ceil(); y++) {
      for (var x = (px - rad - 1).floor(); x <= (px + rad + 1).ceil(); x++) {
        final ex = x + 0.5 - px - 0.5, ey = y + 0.5 - py - 0.5;
        if (ex * ex + ey * ey <= rad * rad + 0.2) put(x, y, ci);
      }
    }
  }

  final n = colors.length;
  final main = rng.nextInt(n);
  int any() => rng.nextInt(n);

  // The main blob: a wobbly circle.
  final p1 = rng.nextDouble() * 6.28,
      p2 = rng.nextDouble() * 6.28,
      p3 = rng.nextDouble() * 6.28;
  final reach = (r * 1.4).ceil() + 1;
  for (var y = -reach; y <= reach; y++) {
    for (var x = -reach; x <= reach; x++) {
      final a = math.atan2(y.toDouble(), x.toDouble());
      final lim =
          r *
          (1 +
              0.2 * math.sin(3 * a + p1) +
              0.13 * math.sin(5 * a + p2) +
              0.08 * math.sin(8 * a + p3));
      if (math.sqrt(x * x + y * y) <= lim) put(cx + x, cy + y, main);
    }
  }

  // Tendrils: tapering spikes, a drop at the end of some.
  final spikes = (4 + r / 2.2).round().clamp(5, 11);
  final off = rng.nextDouble() * 6.28;
  for (var i = 0; i < spikes; i++) {
    final a = off + i * 6.2832 / spikes + (rng.nextDouble() - 0.5) * 0.5;
    final len = r * (0.45 + rng.nextDouble() * 1.15);
    final w0 = math.max(1.2, r * 0.28 * (0.6 + rng.nextDouble() * 0.6));
    final steps = math.max(2, (len * 1.5).round());
    for (var k = 0; k <= steps; k++) {
      final f = k / steps;
      final d = r * 0.7 + len * f;
      final rad = math.max(0.5, w0 / 2 * (1 - f * 0.85));
      disc(math.cos(a) * d, math.sin(a) * d, rad, main);
    }
    if (rng.nextDouble() < 0.6) {
      final d = r * 0.7 + len + 1.5 + rng.nextDouble() * 2.5;
      disc(
        math.cos(a) * d,
        math.sin(a) * d,
        0.8 + rng.nextDouble() * math.max(0.4, r * 0.12),
        any(),
      );
    }
  }

  // Satellite drops.
  final drops = 3 + rng.nextInt(4);
  for (var i = 0; i < drops; i++) {
    final a = rng.nextDouble() * 6.28;
    final d = r * (1.5 + rng.nextDouble() * 1.3);
    disc(
      math.cos(a) * d,
      math.sin(a) * d,
      0.7 + rng.nextDouble() * math.max(0.5, r * 0.18),
      any(),
    );
  }

  // Fine specks: single pixels (a few 2-pixel), most near the splat.
  final nSpecks = (specks.clamp(0.0, 1.0) * (size * 2.4 + 8)).round();
  for (var i = 0; i < nSpecks; i++) {
    final a = rng.nextDouble() * 6.28;
    final d = r * (1.15 + 2.3 * math.pow(rng.nextDouble(), 1.4));
    final x = cx + (math.cos(a) * d).round(),
        y = cy + (math.sin(a) * d).round();
    final ci = any();
    put(x, y, ci);
    if (rng.nextDouble() < 0.22) {
      rng.nextBool() ? put(x + 1, y, ci) : put(x, y + 1, ci);
    }
  }

  if (rr < 0) return null;
  for (var y = t; y <= bb; y++) {
    for (var x = l; x <= rr; x++) {
      final g = grid[y * w + x];
      if (g != 0) c.plot(x, y, colors[g - 1]);
    }
  }
  return Rect(l, t, rr + 1, bb + 1);
}

// ---- Drips (the tool: from a tap or along a dragged line) ----

/// Drips running down from [path]: a tap makes a little pool with [count]
/// drips; a drag makes them hang from the dragged line (start the drag on
/// the underside of a stroke). Returns the pixel bounds painted, or null.
Rect? dripsFrom(
  Canvas c,
  List<BrushPoint> path,
  int color, {
  int count = 3,
  int length = 14,
  int thick = 2,
  int seed = 1,
}) {
  if (path.isEmpty) return null;
  thick = thick.clamp(1, 6);
  final src = BrushCoverage(c.w, c.h);
  final pool = BrushCoverage(c.w, c.h);
  if (path.length == 1) {
    // A flat pool for the drips to hang from.
    final pw = math.max(4, count * (thick + 2));
    final (x, y) = path.first;
    final rx = pw / 2, ry = (thick + 2) / 2;
    for (var py = y - ry.ceil(); py <= y + ry.ceil(); py++) {
      for (var px = x - rx.ceil(); px <= x + rx.ceil(); px++) {
        final dx = (px - x) / rx, dy = (py - y) / ry;
        if (dx * dx + dy * dy <= 1) src.add(px, py);
      }
    }
    pool.addAll(src);
  } else {
    for (var i = 1; i < path.length; i++) {
      _covLine(src, path[i - 1].$1, path[i - 1].$2, path[i].$1, path[i].$2);
    }
  }
  final d = dripCoverage(
    c.w,
    c.h,
    src,
    count: count,
    length: length,
    thick: thick,
    seed: seed,
  );
  d.addAll(pool);
  d.paint(c, color);
  return d.bounds;
}

// ---- Watercolour wash ----

/// A watercolour wash.
class WashStyle {
  const WashStyle({
    this.rough = 0.5,
    this.blooms = 0.5,
    this.mottle = 0.5,
    this.ordered = true,
    this.paperOnly = false,
    this.seed = 1,
  });

  /// How uneven the edges are, 0 (clean) to 1 (very ragged).
  final double rough;

  /// How many pale blooms with dark rings, 0 to 1.
  final double blooms;

  /// How much of the area takes the darker / lighter tone, 0 to 1.
  final double mottle;

  /// Ordered (patterned) dither; false = noise dither.
  final bool ordered;

  /// Only wash bare paper. Off: the wash goes over colour too, but dark ink
  /// lines underneath still show through, as under real watercolour.
  final bool paperOnly;

  final int seed;
}

const _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

/// Washes [area] (a dragged area), or the selection / whole canvas when
/// null, in [color] with a darker and a lighter palette neighbour for the
/// mottling, pooled edges and blooms. Returns the number of pixels painted.
int washArea(
  Canvas c,
  int color,
  WashStyle s, {
  BrushCoverage? area,
  List<int> palette = const [],
  Snap? snap,
}) {
  final w = c.w, h = c.h;
  final region = area ?? regionOf(c);
  final b = region.bounds;
  if (b == null) return 0;
  final tones = paintTones(color, palette: palette, snap: snap);

  // Distance from the edge of the area (canvas borders are not edges).
  final d = Float32List(w * h);
  for (var i = 0; i < d.length; i++) {
    d[i] = region.bits[i] != 0 ? 1e6 : 0;
  }
  double at(int x, int y) =>
      x < 0 || y < 0 || x >= w || y >= h ? 1e6 : d[y * w + x];
  for (var y = b.top; y < b.bottom; y++) {
    for (var x = b.left; x < b.right; x++) {
      final i = y * w + x;
      if (d[i] == 0) continue;
      d[i] = math.min(
        d[i],
        math.min(
          math.min(at(x - 1, y), at(x, y - 1)) + 1,
          math.min(at(x - 1, y - 1), at(x + 1, y - 1)) + 1.4,
        ),
      );
    }
  }
  for (var y = b.bottom - 1; y >= b.top; y--) {
    for (var x = b.right - 1; x >= b.left; x--) {
      final i = y * w + x;
      if (d[i] == 0) continue;
      d[i] = math.min(
        d[i],
        math.min(
          math.min(at(x + 1, y), at(x, y + 1)) + 1,
          math.min(at(x + 1, y + 1), at(x - 1, y + 1)) + 1.4,
        ),
      );
    }
  }

  final seed = s.seed;
  // 0 = base colour, 1 = darker, 2 = lighter, -1 = left bare.
  final lvl = Int8List(w * h)..fillRange(0, w * h, -1);
  double thr(int x, int y) => s.ordered
      ? (_bayer[(y & 3) * 4 + (x & 3)] + 0.5) / 16
      : artRand(x, y, seed + 71);
  var included = 0;
  for (var y = b.top; y < b.bottom; y++) {
    for (var x = b.left; x < b.right; x++) {
      final i = y * w + x;
      if (region.bits[i] == 0) continue;
      final f1 = _vnoise(x / 5.5, y / 5.5, seed + 3);
      final f2 = _vnoise(x / 2.4, y / 2.4, seed + 11);
      final eff =
          d[i] + (f1 * 2 - 1) * s.rough * 4.2 + (f2 * 2 - 1) * s.rough * 1.6;
      if (eff <= 0.9) continue;
      included++;
      var v = 0;
      if (eff < 2.0) {
        v = 1; // the dark rim where the wash pooled
      } else if (eff < 3.0 && thr(x, y) < 0.4) {
        v = 1;
      } else {
        final m =
            (f1 * 0.65 + f2 * 0.35 - 0.5) * s.mottle.clamp(0.0, 1.0) * 2.6;
        if (m > 0 && m > thr(x, y)) {
          v = 1;
        } else if (m < 0 && -m > thr(x, y)) {
          v = 2;
        }
      }
      lvl[i] = v;
    }
  }
  if (included == 0) return 0;

  // Blooms: pale patches with a darker ring where the wash crept outwards.
  final count = (s.blooms.clamp(0.0, 1.0) * math.sqrt(included) / 6).round();
  for (var k = 0; k < count; k++) {
    var bx = -1, by = -1;
    for (var tries = 0; tries < 24; tries++) {
      final x = b.left + (artRand(k, tries, seed + 21) * b.width).floor();
      final y = b.top + (artRand(k, tries, seed + 22) * b.height).floor();
      if (x < w && y < h && lvl[y * w + x] >= 0 && d[y * w + x] > 3.5) {
        bx = x;
        by = y;
        break;
      }
    }
    if (bx < 0) continue;
    final rb = 2.4 + artRand(k, 5, seed + 23) * 3.4;
    final ph = artRand(k, 6, seed + 24) * 6.28;
    final reach = rb.ceil() + 2;
    for (var y = by - reach; y <= by + reach; y++) {
      for (var x = bx - reach; x <= bx + reach; x++) {
        if (x < 0 || y < 0 || x >= w || y >= h || lvl[y * w + x] < 0) continue;
        final dx = x - bx, dy = y - by;
        final lim =
            rb *
            (1 +
                0.22 *
                    math.sin(
                      3 * math.atan2(dy.toDouble(), dx.toDouble()) + ph,
                    ));
        final dist = math.sqrt(dx * dx + dy * dy);
        if ((dist - lim).abs() <= 0.75) {
          lvl[y * w + x] = 1;
        } else if (dist < lim && thr(x, y) < 0.72) {
          lvl[y * w + x] = 2;
        }
      }
    }
  }

  final keep = _lum(tones.dark) - 10;
  var n = 0;
  for (var y = b.top; y < b.bottom; y++) {
    for (var x = b.left; x < b.right; x++) {
      final v = lvl[y * w + x];
      if (v < 0) continue;
      final under = c.get(x, y);
      if (alphaOf(under) != 0) {
        if (s.paperOnly) continue;
        if (_lum(under) < keep) continue; // ink shows through the wash
      }
      c.plot(x, y, v == 1 ? tones.dark : (v == 2 ? tones.light : color));
      n++;
    }
  }
  return n;
}

// ---- Ink scribble ----

/// Loose pen scribbling.
class ScribbleStyle {
  const ScribbleStyle({
    this.angle = 35,
    this.density = 0.5,
    this.loops = false,
    this.seed = 1,
  });

  /// Direction the pen travels, degrees (0 = horizontal).
  final double angle;

  /// 0 (a few loose lines) to 1 (tightly shaded).
  final double density;

  /// Looping scribble (a spiralling pen) instead of back and forth.
  final bool loops;

  final int seed;

  /// Distance between passes, pixels.
  double get gap => math.max(2.0, 8 - 6 * density.clamp(0.0, 1.0));
}

/// Scribbles 1-pixel pen lines over [area] (a dragged area), or the
/// selection / whole canvas when null. [onFilled] keeps to pixels that
/// already have colour (to shade a shape). Returns the pixels marked.
int scribbleArea(
  Canvas c,
  int color,
  ScribbleStyle s, {
  BrushCoverage? area,
  bool onFilled = false,
}) {
  final w = c.w, h = c.h;
  final region = area ?? regionOf(c);
  final b = region.bounds;
  if (b == null) return 0;
  final a = s.angle * math.pi / 180;
  final ca = math.cos(a), sa = math.sin(a);
  // Rotated frame: v along the pen's travel, u across the passes.
  double vOf(num x, num y) => x * ca + y * sa;
  double uOf(num x, num y) => -x * sa + y * ca;
  var umin = 1e9, umax = -1e9;
  for (final (x, y) in [
    (b.left, b.top),
    (b.right, b.top),
    (b.left, b.bottom),
    (b.right, b.bottom),
  ]) {
    umin = math.min(umin, uOf(x, y));
    umax = math.max(umax, uOf(x, y));
  }
  // The area's extent along v at every u (one bin per pixel of u).
  final nb = (umax - umin).ceil() + 2;
  final lo = List<double>.filled(nb, 1e9), hi = List<double>.filled(nb, -1e9);
  for (var y = b.top; y < b.bottom; y++) {
    for (var x = b.left; x < b.right; x++) {
      if (region.bits[y * w + x] == 0) continue;
      final u = uOf(x + 0.5, y + 0.5), v = vOf(x + 0.5, y + 0.5);
      final k = (u - umin).floor();
      if (v < lo[k]) lo[k] = v;
      if (v > hi[k]) hi[k] = v;
    }
  }
  bool has(int k) => k >= 0 && k < nb && hi[k] > lo[k] - 1;
  (double, double)? extent(double u, [int span = 1]) {
    final k = (u - umin).floor();
    var l = 1e9, hh = -1e9;
    for (var i = k - span; i <= k + span; i++) {
      if (!has(i)) continue;
      l = math.min(l, lo[i]);
      hh = math.max(hh, hi[i]);
    }
    return hh < l ? null : (l, hh);
  }

  final cov = BrushCoverage(w, h);
  (int, int)? last;
  void to(double v, double u) {
    final p = ((v * ca - u * sa).floor(), (v * sa + u * ca).floor());
    final q = last;
    if (q != null) _covLine(cov, q.$1, q.$2, p.$1, p.$2);
    last = p;
  }

  final gap = s.gap;
  final rng = math.Random(s.seed * 4093 + 7);
  var row = 0;
  if (!s.loops) {
    // Back and forth: a zigzag whose turns land inside the area.
    var u = umin + rng.nextDouble() * gap * 0.5;
    var left = true;
    while (u < umax + gap) {
      final e = extent(u + gap / 2, math.max(1, (gap / 2).round()));
      if (e == null) {
        last = null; // lift the pen
        u += gap;
        continue;
      }
      final over = 0.5 + rng.nextDouble() * 1.5;
      final j0 = rng.nextDouble() * gap * 0.6,
          j1 = rng.nextDouble() * gap * 0.6;
      final va = left ? e.$1 - over + j0 : e.$2 + over - j1;
      final vb = left ? e.$2 + over - j1 : e.$1 - over + j0;
      final bow = (rng.nextDouble() - 0.5) * gap * 0.7;
      if (last == null) to(va, u);
      to((va + vb) / 2, u + gap * 0.25 + bow);
      to(vb, u + gap * 0.5);
      left = !left;
      u += gap * (0.7 + rng.nextDouble() * 0.6) / 1.0;
      row++;
    }
  } else {
    // Loops: the pen circles as it travels along, row after row.
    final radius = gap * 0.85;
    final pitch = radius * 2.3;
    var u = umin + radius;
    var forward = true;
    while (u < umax + radius) {
      final e = extent(u, math.max(1, radius.round()));
      if (e == null) {
        last = null;
        u += gap * 1.5;
        continue;
      }
      final v0 = e.$1 - radius * 0.5, v1 = e.$2 + radius * 0.5;
      final len = v1 - v0;
      final turns = math.max(1, len / pitch);
      final steps = (turns * 18).ceil();
      for (var i = 0; i <= steps; i++) {
        final f = i / steps;
        final ph = f * turns * 2 * math.pi;
        final vv =
            (forward ? v0 + len * f : v1 - len * f) -
            (forward ? 1 : -1) * radius * 0.85 * math.sin(ph);
        to(
          vv,
          u + radius * math.cos(ph) * (0.8 + 0.4 * artRand(row, 1, s.seed)),
        );
      }
      forward = !forward;
      u += gap * 1.5;
      row++;
    }
  }

  var n = 0;
  for (var y = b.top; y < b.bottom; y++) {
    for (var x = b.left; x < b.right; x++) {
      if (cov.bits[y * w + x] == 0 || region.bits[y * w + x] == 0) continue;
      if (onFilled && alphaOf(c.get(x, y)) == 0) continue;
      c.plot(x, y, color);
      n++;
    }
  }
  return n;
}

// ---- Palette knife ----

/// A palette-knife slab.
class KnifeStyle {
  const KnifeStyle({
    this.width = 10,
    this.streaks = 0.5,
    this.ragged = 0.5,
    this.seed = 1,
  });

  /// Blade width in pixels.
  final int width;

  /// How much of the slab is scraped thin so what is below shows, 0 to 1.
  final double streaks;

  /// How ragged the far end of the stroke is, 0 (clean) to 1.
  final double ragged;

  final int seed;
}

/// The pixels of a palette-knife stroke along [pts]: a flat slab of constant
/// width with square ends, scraped streaks running along it (left unpainted
/// so the colour below shows) and a ragged end.
BrushCoverage knifeArea(int w, int h, List<BrushPoint> pts, KnifeStyle s) {
  final cov = BrushCoverage(w, h);
  if (pts.isEmpty) return cov;
  // Odd widths sit symmetrically on the drag line, so an even one gets 1 more.
  final width = s.width.clamp(2, 64) | 1;
  final half = width / 2;
  var raw = [for (final p in pts) (p.$1 + 0.5, p.$2 + 0.5)];
  if (raw.length == 1) {
    // A tap: a short dab across the blade.
    raw = [
      (raw.first.$1 - width * 0.6, raw.first.$2),
      (raw.first.$1 + width * 0.6, raw.first.$2),
    ];
  }
  final path = <(double, double)>[raw.first];
  for (final p in raw.skip(1)) {
    if ((p.$1 - path.last.$1).abs() + (p.$2 - path.last.$2).abs() > 0.01) {
      path.add(p);
    }
  }
  if (path.length < 2) return cov;
  final pl = artSmoothPath(path);
  final cum = <double>[0];
  for (var i = 1; i < pl.length; i++) {
    cum.add(
      cum.last +
          math.sqrt(
            math.pow(pl[i].$1 - pl[i - 1].$1, 2) +
                math.pow(pl[i].$2 - pl[i - 1].$2, 2),
          ),
    );
  }
  final total = cum.last;
  if (total <= 0) return cov;

  final best = Float32List(w * h)..fillRange(0, w * h, 1e9);
  final sAt = Float32List(w * h), tAt = Float32List(w * h);
  for (var i = 0; i + 1 < pl.length; i++) {
    final (ax, ay) = pl[i];
    final (bx, by) = pl[i + 1];
    final dx = bx - ax, dy = by - ay;
    final len = cum[i + 1] - cum[i];
    if (len <= 0) continue;
    final ux = dx / len, uy = dy / len;
    final x0 = math.max(0, (math.min(ax, bx) - half - 1).floor());
    final x1 = math.min(w - 1, (math.max(ax, bx) + half + 1).ceil());
    final y0 = math.max(0, (math.min(ay, by) - half - 1).floor());
    final y1 = math.min(h - 1, (math.max(ay, by) + half + 1).ceil());
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final px = x + 0.5 - ax, py = y + 0.5 - ay;
        final sl = px * ux + py * uy;
        if (i == 0 && sl < 0) continue; // flat start
        if (i == pl.length - 2 && sl > len) continue; // flat end
        final cl = sl.clamp(0.0, len);
        final ex = px - ux * cl, ey = py - uy * cl;
        final d = math.sqrt(ex * ex + ey * ey);
        if (d >= half || d >= best[y * w + x]) continue;
        best[y * w + x] = d;
        sAt[y * w + x] = cum[i] + cl;
        tAt[y * w + x] = px * -uy + py * ux;
      }
    }
  }

  final gw = width >= 8 ? 2 : 1;
  final seed = s.seed;
  final lanes = (width / gw).ceil();
  final laneStart = [
    for (var k = 0; k < lanes; k++)
      s.ragged *
          2.0 *
          artRand(k, seed, 2) *
          (k == 0 || k == lanes - 1 ? 1.6 : 0.5),
  ];
  final laneEnd = [
    for (var k = 0; k < lanes; k++)
      total -
          s.ragged *
              width *
              1.1 *
              math.pow(artRand(k, seed, 1), 1.2) *
              (k == 0 || k == lanes - 1 ? 1.3 : 1.0),
  ];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (best[i] > 1e8) continue;
      final lane = ((tAt[i] + half) / gw).floor().clamp(0, lanes - 1);
      final sPos = sAt[i];
      if (sPos < laneStart[lane] || sPos > laneEnd[lane]) continue;
      // Scraped streaks: stretches of a lane where the paint is thin.
      final bl = 5 + (artRand(lane, 3, seed) * 14).floor();
      final blk = ((sPos + artRand(lane, 4, seed) * bl) / bl).floor();
      final fade = 0.2 + 0.8 * (sPos / total);
      if (artRand(lane, blk, seed + 9) < s.streaks * 0.62 * fade) continue;
      cov.bits[i] = 1;
    }
  }
  return cov;
}

/// Paints a palette-knife stroke; returns the pixel bounds painted, or null.
Rect? knifeStroke(Canvas c, List<BrushPoint> pts, int color, KnifeStyle s) {
  final cov = knifeArea(c.w, c.h, pts, s);
  cov.paint(c, color);
  return cov.bounds;
}

// ---- Puffy paint ----

/// Raised, loopy puffy paint.
class PuffyStyle {
  const PuffyStyle({
    this.loop = 6,
    this.tube = 3,
    this.white = false,
    this.seed = 1,
  });

  /// Radius of each loop in pixels.
  final int loop;

  /// Thickness of the paint line.
  final int tube;

  /// A white shine instead of a lighter shade of the colour.
  final bool white;

  final int seed;
}

/// Paints puffy paint along [pts]: a line that loops as it travels, drawn
/// as a raised tube, a 1-pixel highlight along the top and a darker shadow
/// below (light from the upper left), later loops lying over earlier ones
/// with a little cast shadow. [dark] / [light] are the shade colours (see
/// [paintTones]); [shine] replaces the highlight (e.g. white). Returns the
/// pixel bounds painted, or null.
Rect? puffyStroke(
  Canvas c,
  List<BrushPoint> pts,
  int color,
  PuffyStyle s, {
  required int dark,
  required int light,
  int? shine,
}) {
  if (pts.isEmpty) return null;
  final w = c.w, h = c.h;
  final loop = s.loop.clamp(2, 40).toDouble();
  final tube = s.tube.clamp(1, 8);
  final r = tube / 2;
  var raw = [for (final p in pts) (p.$1 + 0.5, p.$2 + 0.5)];
  final pitch = loop * 2.7;
  if (raw.length == 1) {
    raw = [
      (raw.first.$1 - pitch, raw.first.$2),
      (raw.first.$1 + pitch, raw.first.$2),
    ];
  }
  final base = artSmoothPath(raw);
  final cum = <double>[0];
  for (var i = 1; i < base.length; i++) {
    cum.add(
      cum.last +
          math.sqrt(
            math.pow(base[i].$1 - base[i - 1].$1, 2) +
                math.pow(base[i].$2 - base[i - 1].$2, 2),
          ),
    );
  }
  final total = cum.last;
  if (total <= 0) return null;

  // Point and tangent at arc length s along the drag.
  var seg = 0;
  (double, double, double, double) along(double sAlong) {
    final sc = sAlong.clamp(0.0, total);
    while (seg > 0 && cum[seg] > sc) {
      seg--;
    }
    while (seg < base.length - 2 && cum[seg + 1] < sc) {
      seg++;
    }
    final a = base[seg], b = base[seg + 1];
    final len = math.max(1e-6, cum[seg + 1] - cum[seg]);
    final t = ((sc - cum[seg]) / len).clamp(0.0, 1.0);
    return (
      a.$1 + (b.$1 - a.$1) * t,
      a.$2 + (b.$2 - a.$2) * t,
      (b.$1 - a.$1) / len,
      (b.$2 - a.$2) / len,
    );
  }

  const phi0 = math.pi / 2;
  final phiEnd = phi0 + total / pitch * 2 * math.pi;
  final dphi = (0.5 / loop).clamp(0.03, 0.3);
  final all = <(double, double)>[];
  for (var phi = phi0; ; phi += dphi) {
    final p = math.min(phi, phiEnd);
    final (bx, by, tx, ty) = along((p - phi0) / (2 * math.pi) * pitch);
    final nx = -ty, ny = tx;
    all.add((
      bx + tx * (-loop * 1.3 * math.sin(p)) + nx * (-loop * math.cos(p) + loop),
      by + ty * (-loop * 1.3 * math.sin(p)) + ny * (-loop * math.cos(p) + loop),
    ));
    if (p >= phiEnd) break;
  }

  // Half a turn at a time; each piece lies over the ones before it.
  final perChunk = math.max(2, (math.pi / dphi).round());
  final done = BrushCoverage(w, h);
  var l = w, t = h, rr = -1, bb = -1;
  final bestD = Float32List(w * h),
      nxA = Float32List(w * h),
      nyA = Float32List(w * h);
  const lx = -0.45, ly = -0.9;
  final thr = math.max(0.4, r * 0.5);
  for (var start = 0; start < all.length - 1; start += perChunk) {
    final end = math.min(all.length, start + perChunk + 2);
    final chunk = all.sublist(start, end);
    var x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (final (cx, cy) in chunk) {
      x0 = math.min(x0, (cx - r - 2).floor());
      y0 = math.min(y0, (cy - r - 2).floor());
      x1 = math.max(x1, (cx + r + 2).ceil());
      y1 = math.max(y1, (cy + r + 2).ceil());
    }
    x0 = math.max(0, x0);
    y0 = math.max(0, y0);
    x1 = math.min(w - 1, x1);
    y1 = math.min(h - 1, y1);
    if (x1 < x0 || y1 < y0) continue;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        bestD[y * w + x] = 1e9;
      }
    }
    for (final (cx, cy) in chunk) {
      final ya = math.max(y0, (cy - r - 1).floor());
      final yb = math.min(y1, (cy + r + 1).ceil());
      final xa = math.max(x0, (cx - r - 1).floor());
      final xb = math.min(x1, (cx + r + 1).ceil());
      for (var y = ya; y <= yb; y++) {
        for (var x = xa; x <= xb; x++) {
          final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d <= r + 0.3 && d < bestD[y * w + x]) {
            bestD[y * w + x] = d;
            nxA[y * w + x] = dx;
            nyA[y * w + x] = dy;
          }
        }
      }
    }
    // Cast shadow on what is already there.
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        if (bestD[y * w + x] > 1e8) continue;
        final sx = x + 1, sy = y + 1;
        if (sx >= w || sy >= h) continue;
        if (bestD[sy * w + sx] < 1e8 && sx <= x1 && sy <= y1) continue;
        if (done.has(sx, sy)) c.plot(sx, sy, dark);
      }
    }
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final i = y * w + x;
        if (bestD[i] > 1e8) continue;
        final lit = nxA[i] * lx + nyA[i] * ly;
        c.plot(
          x,
          y,
          lit >= thr ? (shine ?? light) : (lit <= -thr ? dark : color),
        );
        done.add(x, y);
        if (x < l) l = x;
        if (x > rr) rr = x;
        if (y < t) t = y;
        if (y > bb) bb = y;
      }
    }
  }
  return rr < 0 ? null : Rect(l, t, rr + 1, bb + 1);
}
