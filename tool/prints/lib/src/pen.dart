/// The drawing kit for prints: one ARGB buffer, shapes as predicates in
/// "design units" (1 unit = 1 PS1 texel; the clean version is the same
/// design at [Pen.s] = 4 pixels per unit), dither / halftone / outline /
/// drop-shadow / distress helpers and pixel-font text.
library;

import 'dart:math' as m;
import 'dart:typed_data';

/// Is the point (x, y), in design units, inside?
typedef Shape = bool Function(double x, double y);

/// The colour (ARGB, 0 = leave alone) at a point.
typedef Tint = int Function(double x, double y);

int rgbC(int rgb) => 0xFF000000 | (rgb & 0xFFFFFF);

int lerpC(int a, int b, double t) {
  int ch(int sh) {
    final x = (a >> sh) & 255, y = (b >> sh) & 255;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

const _bayer = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];

/// 4x4 ordered-dither threshold (0..1) for pixel (px, py).
double bayer(int px, int py) => (_bayer[py & 3][px & 3] + .5) / 16;

// ---------------------------------------------------------------- shapes

Shape ellipse(double cx, double cy, double rx, double ry) => (x, y) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return dx * dx + dy * dy <= 1;
};

Shape rectS(double x0, double y0, double x1, double y1) =>
    (x, y) => x >= x0 && x < x1 && y >= y0 && y < y1;

/// Rounded rectangle.
Shape rrect(double x0, double y0, double x1, double y1, double r) => (x, y) {
  if (x < x0 || x >= x1 || y < y0 || y >= y1) return false;
  final cx = x < x0 + r ? x0 + r : (x > x1 - r ? x1 - r : x);
  final cy = y < y0 + r ? y0 + r : (y > y1 - r ? y1 - r : y);
  final dx = x - cx, dy = y - cy;
  return dx * dx + dy * dy <= r * r;
};

/// Polygon from a flat list x0,y0,x1,y1,... (even-odd).
Shape poly(List<double> p) => (x, y) {
  var inside = false;
  final n = p.length ~/ 2;
  for (var i = 0, j = n - 1; i < n; j = i++) {
    final xi = p[i * 2], yi = p[i * 2 + 1], xj = p[j * 2], yj = p[j * 2 + 1];
    if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
};

/// A fat line with round ends.
Shape capsule(double x0, double y0, double x1, double y1, double r) {
  final dx = x1 - x0, dy = y1 - y0;
  final l2 = dx * dx + dy * dy;
  return (x, y) {
    var t = l2 == 0 ? 0.0 : ((x - x0) * dx + (y - y0) * dy) / l2;
    t = t.clamp(0.0, 1.0);
    final ex = x - (x0 + dx * t), ey = y - (y0 + dy * t);
    return ex * ex + ey * ey <= r * r;
  };
}

/// A fat polyline from x0,y0,x1,y1,...
Shape strokePath(List<double> p, double r, {bool closed = false}) {
  final parts = <Shape>[];
  final n = p.length ~/ 2;
  for (var i = 0; i < n - 1; i++) {
    parts.add(capsule(p[i * 2], p[i * 2 + 1], p[i * 2 + 2], p[i * 2 + 3], r));
  }
  if (closed) parts.add(capsule(p[n * 2 - 2], p[n * 2 - 1], p[0], p[1], r));
  return union(parts);
}

Shape union(List<Shape> s) => (x, y) {
  for (final f in s) {
    if (f(x, y)) return true;
  }
  return false;
};

Shape diff(Shape a, Shape b) =>
    (x, y) => a(x, y) && !b(x, y);
Shape inter(Shape a, Shape b) =>
    (x, y) => a(x, y) && b(x, y);
Shape moved(Shape a, double dx, double dy) =>
    (x, y) => a(x - dx, y - dy);

/// Ring between two ellipses of the same centre.
Shape ring(double cx, double cy, double rx, double ry, double t) =>
    diff(ellipse(cx, cy, rx, ry), ellipse(cx, cy, rx - t, ry - t));

/// Regular star with [n] points.
Shape star(
  double cx,
  double cy,
  double ro,
  double ri, {
  int n = 5,
  double a0 = -90,
}) {
  final p = <double>[];
  for (var i = 0; i < n * 2; i++) {
    final a = (a0 + i * 180 / n) * m.pi / 180;
    final r = i.isEven ? ro : ri;
    p
      ..add(cx + m.cos(a) * r)
      ..add(cy + m.sin(a) * r);
  }
  return poly(p);
}

/// Cheap hash noise in 0..1.
double hash(int x, int y, [int seed = 0]) {
  var h = x * 374761393 + y * 668265263 + seed * 1442695041;
  h = (h ^ (h >> 13)) * 1274126177;
  h = h ^ (h >> 16);
  return (h & 0xFFFF) / 65535.0;
}

/// Smooth value noise (0..1) with features about 1/[f] units.
double vnoise(double x, double y, double f, [int seed = 0]) {
  final fx = x * f, fy = y * f;
  final ix = fx.floor(), iy = fy.floor();
  final tx = fx - ix, ty = fy - iy;
  final sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty);
  final a = hash(ix, iy, seed), b = hash(ix + 1, iy, seed);
  final c = hash(ix, iy + 1, seed), d = hash(ix + 1, iy + 1, seed);
  return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy;
}

// ---------------------------------------------------------------- bitmaps

/// A 1-bit picture (a glyph, a word).
class Bits {
  Bits(this.w, this.h, this.d);

  factory Bits.rows(List<String> rows) {
    final w = rows.fold<int>(0, (a, r) => r.length > a ? r.length : a);
    final d = Uint8List(w * rows.length);
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        if (rows[y][x] == '#') d[y * w + x] = 1;
      }
    }
    return Bits(w, rows.length, d);
  }

  final int w, h;
  final Uint8List d;
  final Map<int, Bits> _smooth = {};

  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && d[y * w + x] == 1;

  /// Scale2x/EPX: doubles the size and rounds the corners.
  Bits epx() {
    final o = Uint8List(w * 2 * h * 2);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = at(x, y), a = at(x, y - 1), b = at(x + 1, y);
        final c = at(x - 1, y), dd = at(x, y + 1);
        var o1 = p, o2 = p, o3 = p, o4 = p;
        if (c == a && c != dd && a != b) o1 = a;
        if (a == b && a != c && b != dd) o2 = b;
        if (dd == c && dd != b && c != a) o3 = c;
        if (b == dd && b != a && dd != c) o4 = dd;
        final r = y * 2 * (w * 2) + x * 2;
        o[r] = o1 ? 1 : 0;
        o[r + 1] = o2 ? 1 : 0;
        o[r + w * 2] = o3 ? 1 : 0;
        o[r + w * 2 + 1] = o4 ? 1 : 0;
      }
    }
    return Bits(w * 2, h * 2, o);
  }

  /// Corner-rounded 2^[p] times bigger.
  Bits smooth(int p) {
    if (p <= 0) return this;
    return _smooth[p] ??= smooth(p - 1).epx();
  }

  /// Words laid side by side, tops aligned.
  static Bits join(List<Bits> parts, {int gap = 1}) {
    final h = parts.fold<int>(0, (a, b) => b.h > a ? b.h : a);
    final w = parts.fold<int>(0, (a, b) => a + b.w) + gap * (parts.length - 1);
    final d = Uint8List(w * h);
    var ox = 0;
    for (final b in parts) {
      for (var y = 0; y < b.h; y++) {
        for (var x = 0; x < b.w; x++) {
          if (b.d[y * b.w + x] == 1) d[y * w + ox + x] = 1;
        }
      }
      ox += b.w + gap;
    }
    return Bits(w, h, d);
  }
}

// ---------------------------------------------------------------- pen

/// One drawing surface. Coordinates are design units; [s] pixels per unit
/// (1 = PS1 size, 4 = the clean version).
class Pen {
  Pen(this.w, this.h, this.s, this.palette) : buf = Uint32List(w * h);

  final int w, h, s;
  final Uint32List buf;
  final Map<String, int> palette;

  bool get hi => s > 1;
  double get unitsW => w / s;
  double get unitsH => h / s;

  /// [lo] at PS1 size, [hi] in the clean version (pixels, widths...).
  T by<T>(T lo, T hi) => this.hi ? hi : lo;

  int c(String name) =>
      palette[name] ?? (throw ArgumentError('No palette colour "$name"'));

  // ---- transform (local -> world), applied by paint()
  double _tx = 0, _ty = 0, _cos = 1, _sin = 0, _sx = 1, _sy = 1;

  /// Runs [body] with a local frame: origin at (cx, cy), rotated by [angle]
  /// degrees, scaled by [sx] (negative flips) and [sy].
  void frame(
    double cx,
    double cy,
    void Function() body, {
    double angle = 0,
    double sx = 1,
    double? sy,
  }) {
    final o = (_tx, _ty, _cos, _sin, _sx, _sy);
    _tx = cx;
    _ty = cy;
    _cos = m.cos(angle * m.pi / 180);
    _sin = m.sin(angle * m.pi / 180);
    _sx = sx;
    _sy = sy ?? sx.abs();
    body();
    _tx = o.$1;
    _ty = o.$2;
    _cos = o.$3;
    _sin = o.$4;
    _sx = o.$5;
    _sy = o.$6;
  }

  (double, double) toLocal(double wx, double wy) {
    final dx = wx - _tx, dy = wy - _ty;
    return ((dx * _cos + dy * _sin) / _sx, (-dx * _sin + dy * _cos) / _sy);
  }

  (double, double) toWorld(double lx, double ly) {
    final a = lx * _sx, b = ly * _sy;
    return (_tx + a * _cos - b * _sin, _ty + a * _sin + b * _cos);
  }

  /// Pixel being painted (for dither colour functions).
  int px = 0, py = 0;

  /// Paints [colour] where [inside] holds. A colour of 0 leaves the pixel.
  void paint(Shape inside, Tint colour) {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final (lx, ly) = toLocal((x + .5) / s, (y + .5) / s);
        if (!inside(lx, ly)) continue;
        px = x;
        py = y;
        final col = colour(lx, ly);
        if (col != 0) buf[y * w + x] = col;
      }
    }
  }

  void fill(Shape inside, int colour) => paint(inside, (_, _) => colour);

  void erase(Shape inside) {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final (lx, ly) = toLocal((x + .5) / s, (y + .5) / s);
        if (inside(lx, ly)) buf[y * w + x] = 0;
      }
    }
  }

  /// A colour from [cols] (dark..light) at [t] 0..1: ordered dither at PS1
  /// size, a smooth blend in the clean version.
  int ramp(List<int> cols, double t, {bool? smooth, bool hard = false}) {
    final n = cols.length;
    final p = t.clamp(0.0, 1.0) * (n - 1);
    final i = p.floor().clamp(0, n - 2);
    final f = p - i;
    if (smooth == true) return lerpC(cols[i], cols[i + 1], f);
    if (hard) return f >= .5 ? cols[i + 1] : cols[i];
    if (hi && smooth != false) {
      // clean version: 4 dithered in-between shades per step keeps the
      // palette small while the gradient looks smooth
      final q = (f * 4 + bayer(px, py) - .5).round().clamp(0, 4) / 4;
      return lerpC(cols[i], cols[i + 1], q);
    }
    return f > bayer(px, py) ? cols[i + 1] : cols[i];
  }

  /// Dome shading: light from the upper left ([lx], [ly]), [cols] dark..light.
  Tint dome(
    double cx,
    double cy,
    double rx,
    double ry,
    List<int> cols, {
    double lx = -.5,
    double ly = -.6,
    double bias = 0,
    bool? smooth,
    bool hard = false,
  }) {
    final ll = m.sqrt(lx * lx + ly * ly + .5);
    return (x, y) {
      final nx = ((x - cx) / rx).clamp(-1.0, 1.0),
          ny = ((y - cy) / ry).clamp(-1.0, 1.0);
      final nz = m.sqrt((1 - nx * nx - ny * ny).clamp(0.0, 1.0));
      final d = (nx * lx + ny * ly + nz * .7071) / ll;
      return ramp(cols, (d * .5 + .5 + bias), smooth: smooth, hard: hard);
    };
  }

  /// Linear gradient from (x0,y0) to (x1,y1).
  Tint linear(
    double x0,
    double y0,
    double x1,
    double y1,
    List<int> cols, {
    bool? smooth,
  }) {
    final dx = x1 - x0, dy = y1 - y0, l2 = dx * dx + dy * dy;
    return (x, y) =>
        ramp(cols, ((x - x0) * dx + (y - y0) * dy) / l2, smooth: smooth);
  }

  /// A real halftone: dots on a 45 degree grid, radius following [tone]
  /// (0..1 ink coverage). [pitch] is in units.
  void halftone(
    Shape inside,
    double Function(double x, double y) tone,
    int colour, {
    double pitch = 2.4,
    double angle = 45,
  }) {
    final ca = m.cos(angle * m.pi / 180), sa = m.sin(angle * m.pi / 180);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final (lx, ly) = toLocal((x + .5) / s, (y + .5) / s);
        if (!inside(lx, ly)) continue;
        final u = (lx * ca + ly * sa) / pitch, v = (-lx * sa + ly * ca) / pitch;
        final du = u - (u.floor() + .5), dv = v - (v.floor() + .5);
        // coverage of a round dot: pi r^2 = tone  (cell area 1)
        final cu = (u.floor() + .5) * pitch, cv = (v.floor() + .5) * pitch;
        final wx = cu * ca - cv * sa, wy = cu * sa + cv * ca;
        final t = tone(wx, wy).clamp(0.0, 1.0);
        if (t < .1) continue;
        final r = t >= .96 ? 1.0 : m.sqrt(t / m.pi) * 1.05;
        if (du * du + dv * dv <= r * r) buf[y * w + x] = colour;
      }
    }
  }

  /// Engraving: parallel lines at [angle] every [period] units inside
  /// [inside], thicker where [tone] (0..1) is darker.
  void hatch(
    Shape inside,
    double Function(double x, double y) tone,
    int colour, {
    double period = 2,
    double angle = 45,
  }) {
    final ca = m.cos(angle * m.pi / 180), sa = m.sin(angle * m.pi / 180);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final (lx, ly) = toLocal((x + .5) / s, (y + .5) / s);
        if (!inside(lx, ly)) continue;
        final u = (lx * ca + ly * sa) / period;
        final f = u - u.floor();
        if (f < tone(lx, ly).clamp(0.0, 1.0)) buf[y * w + x] = colour;
      }
    }
  }

  /// A single design-unit cell (an [s]x[s] block) at integer unit (ux, uy).
  void cell(int ux, int uy, int colour) {
    for (var j = 0; j < s; j++) {
      for (var i = 0; i < s; i++) {
        final x = ux * s + i, y = uy * s + j;
        if (x >= 0 && y >= 0 && x < w && y < h) buf[y * w + x] = colour;
      }
    }
  }

  /// A pixel-wide line ([lo] / [hi] pixels thick), from world units.
  void pline(
    double x0,
    double y0,
    double x1,
    double y1,
    int colour, {
    int lo = 1,
    int hi = 2,
  }) {
    final t = this.hi ? hi : lo;
    (x0, y0) = toWorld(x0, y0);
    (x1, y1) = toWorld(x1, y1);
    var ax = (x0 * s).floor(), ay = (y0 * s).floor();
    final bx = (x1 * s).floor(), by = (y1 * s).floor();
    final dx = (bx - ax).abs(), dy = -(by - ay).abs();
    final sx = ax < bx ? 1 : -1, sy = ay < by ? 1 : -1;
    var err = dx + dy;
    while (true) {
      for (var j = 0; j < t; j++) {
        for (var i = 0; i < t; i++) {
          final x = ax - (t - 1) ~/ 2 + i, y = ay - (t - 1) ~/ 2 + j;
          if (x >= 0 && y >= 0 && x < w && y < h) buf[y * w + x] = colour;
        }
      }
      if (ax == bx && ay == by) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        ax += sx;
      }
      if (e2 <= dx) {
        err += dx;
        ay += sy;
      }
    }
  }

  /// A pixel polyline from x0,y0,x1,y1,...
  void ppath(List<double> p, int colour, {int lo = 1, int hi = 2}) {
    for (var i = 0; i + 3 < p.length; i += 2) {
      pline(p[i], p[i + 1], p[i + 2], p[i + 3], colour, lo: lo, hi: hi);
    }
  }

  /// A 4-point sparkle.
  void sparkle(double x, double y, double r, int colour, {int? core}) {
    fill(capsule(x - r, y, x + r, y, .35), colour);
    fill(capsule(x, y - r, x, y + r, .35), colour);
    fill(ellipse(x, y, .7, .7), core ?? colour);
  }

  // ---- whole-picture passes

  bool _opaque(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && (buf[y * w + x] >> 24) != 0;

  /// Colours the transparent pixels touching the picture ([px] wide).
  void outlineAll(int colour, {int px = 1, bool eight = false}) {
    for (var i = 0; i < px; i++) {
      final add = <int>[];
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (_opaque(x, y)) continue;
          var n =
              _opaque(x - 1, y) ||
              _opaque(x + 1, y) ||
              _opaque(x, y - 1) ||
              _opaque(x, y + 1);
          if (eight && !n) {
            n =
                _opaque(x - 1, y - 1) ||
                _opaque(x + 1, y - 1) ||
                _opaque(x - 1, y + 1) ||
                _opaque(x + 1, y + 1);
          }
          if (n) add.add(y * w + x);
        }
      }
      for (final i in add) {
        buf[i] = colour;
      }
    }
  }

  Uint8List maskOf(Shape inside) {
    final mk = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final (lx, ly) = toLocal((x + .5) / s, (y + .5) / s);
        if (inside(lx, ly)) mk[y * w + x] = 1;
      }
    }
    return mk;
  }

  /// An outline of [inside]: outside it (default) or inside its rim.
  void edge(
    Shape inside,
    int colour, {
    int px = 1,
    bool outside = true,
    bool emptyOnly = false,
  }) {
    final mk = maskOf(inside);
    final want = outside ? 0 : 1;
    bool get(Uint8List a, int x, int y) =>
        x >= 0 && y >= 0 && x < w && y < h && a[y * w + x] == 1;
    var cur = Uint8List.fromList(mk);
    final out = <int>{};
    for (var i = 0; i < px; i++) {
      final next = Uint8List.fromList(cur);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (outside) {
            if (cur[y * w + x] == 1) continue;
            if (get(cur, x - 1, y) ||
                get(cur, x + 1, y) ||
                get(cur, x, y - 1) ||
                get(cur, x, y + 1)) {
              next[y * w + x] = 1;
              out.add(y * w + x);
            }
          } else {
            if (cur[y * w + x] == 0) continue;
            final edge =
                !get(cur, x - 1, y) ||
                !get(cur, x + 1, y) ||
                !get(cur, x, y - 1) ||
                !get(cur, x, y + 1) ||
                x == 0 ||
                y == 0 ||
                x == w - 1 ||
                y == h - 1;
            if (edge) {
              next[y * w + x] = 0;
              out.add(y * w + x);
            }
          }
        }
      }
      cur = next;
    }
    if (want < 0) return;
    for (final i in out) {
      if (!emptyOnly || buf[i] == 0) buf[i] = colour;
    }
  }

  /// Draws a copy of the picture's silhouette offset by (dx, dy) units
  /// *under* it (a drop shadow).
  void dropShadow(int colour, double dx, double dy) {
    final ox = (dx * s).round(), oy = (dy * s).round();
    final src = Uint32List.fromList(buf);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if ((src[y * w + x] >> 24) != 0) continue;
        final sx = x - ox, sy = y - oy;
        if (sx >= 0 &&
            sy >= 0 &&
            sx < w &&
            sy < h &&
            (src[sy * w + sx] >> 24) != 0) {
          buf[y * w + x] = colour;
        }
      }
    }
  }

  /// Knocks pixels out of [inside] where noise passes [threshold]
  /// (a worn, cracked print). Features are about 1/[freq] units.
  void distress(
    Shape inside, {
    double freq = 1.2,
    double threshold = .66,
    int seed = 1,
    double fine = .35,
  }) {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final (lx, ly) = toLocal((x + .5) / s, (y + .5) / s);
        if (!inside(lx, ly) || buf[y * w + x] == 0) continue;
        final n =
            vnoise(lx, ly, freq, seed) * (1 - fine) + hash(x, y, seed) * fine;
        if (n > threshold) buf[y * w + x] = 0;
      }
    }
  }

  // ---- text

  /// A bit-picture as a shape with its top-left at (x, y); each bit is [k]
  /// units; [angle] turns it about its centre (clean version only looks
  /// right turned).
  Shape bitsShape(
    Bits b,
    double x,
    double y, {
    double k = 1,
    double angle = 0,
  }) {
    // glyph pixels must sit on the pixel grid
    x = (x * s).round() / s;
    y = (y * s).round() / s;
    final p = hi ? (m.log(k * s) / m.ln2).ceil().clamp(0, 6) : 0;
    final sm = b.smooth(p);
    final per = (1 << p).toDouble();
    final hw = b.w * k / 2, hh = b.h * k / 2;
    final a = (hi ? angle : 0) * m.pi / 180;
    final ca = m.cos(a), sa = m.sin(a);
    final cx = x + hw, cy = y + hh;
    return (wx, wy) {
      final dx = wx - cx, dy = wy - cy;
      final lx = dx * ca + dy * sa + hw, ly = -dx * sa + dy * ca + hh;
      if (lx < 0 || ly < 0 || lx >= b.w * k || ly >= b.h * k) return false;
      return sm.at((lx / k * per).floor(), (ly / k * per).floor());
    };
  }

  /// Copies the buffer into 0xAARRGGBB pixels.
  Uint32List pixels() => Uint32List.fromList(buf);
}
