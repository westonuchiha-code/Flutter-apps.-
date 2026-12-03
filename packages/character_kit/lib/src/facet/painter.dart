import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart' as pk;

import 'mesh.dart';

/// Mixes two ARGB colours ([t] = 0: [a], 1: [b]).
int mixColor(int a, int b, double t) {
  int ch(int s) =>
      (((a >> s) & 255) + (((b >> s) & 255) - ((a >> s) & 255)) * t)
          .round()
          .clamp(0, 255);
  return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// [c] darker (k below 1) or lighter (above).
int shadeColor(int c, double k) {
  int ch(int s) => (((c >> s) & 255) * k).round().clamp(0, 255);
  return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// Paints a texture page in texels of the PS1 page; the clean page is the
/// same picture drawn [scale] times finer (same shapes, crisper edges;
/// dither stays PS1-texel sized). Drawing is clipped to the current
/// region and measured from its corner.
class Painter {
  Painter(this.size, this.scale) : px = Uint32List(size * scale * size * scale);

  /// Page size in PS1 texels, and device pixels per texel.
  final int size, scale;
  final Uint32List px;
  int get pixels => size * scale;

  double _ox = 0, _oy = 0, _w = 0, _h = 0;
  late pk.Canvas _canvas = pk.Canvas(px, pixels, pixels);

  double get w => _w;
  double get h => _h;

  // A turn and a scale about a point, for what is drawn until [place]
  // is called again with nothing.
  bool _placed = false;
  double _px = 0, _py = 0, _cos = 1, _sin = 0, _inv = 1;

  /// Draws what follows turned by [angle] (radians, clockwise on the
  /// page) and [scale] times the size about ([x], [y]); with no
  /// arguments, as it is again. (Shapes only: [texels] are not placed.)
  void place([double x = 0, double y = 0, double angle = 0, double scale = 1]) {
    _placed = angle != 0 || scale != 1;
    _px = x;
    _py = y;
    _cos = math.cos(angle);
    _sin = math.sin(angle);
    _inv = 1 / scale;
  }

  /// Where the drawing's point is for the page's point ([x], [y]).
  (double, double) _back(double x, double y) {
    final dx = (x - _px) * _inv, dy = (y - _py) * _inv;
    return (_px + dx * _cos + dy * _sin, _py - dx * _sin + dy * _cos);
  }

  /// The page's box round the drawing's box.
  (double, double, double, double) _box(
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    if (!_placed) return (x0, y0, x1, y1);
    var ax = double.infinity, ay = double.infinity;
    var bx = -double.infinity, by = -double.infinity;
    for (final (x, y) in [(x0, y0), (x1, y0), (x0, y1), (x1, y1)]) {
      final dx = (x - _px) / _inv, dy = (y - _py) / _inv;
      final fx = _px + dx * _cos - dy * _sin, fy = _py + dx * _sin + dy * _cos;
      ax = math.min(ax, fx);
      ay = math.min(ay, fy);
      bx = math.max(bx, fx);
      by = math.max(by, fy);
    }
    return (ax, ay, bx, by);
  }

  /// Draw inside [r] from now on.
  void region(TexRect r) {
    _ox = r.x;
    _oy = r.y;
    _w = r.w;
    _h = r.h;
    _canvas = pk.Canvas(
      px,
      pixels,
      pixels,
      mask: pk.Rect(
        (r.x * scale).round(),
        (r.y * scale).round(),
        ((r.x + r.w) * scale).round(),
        ((r.y + r.h) * scale).round(),
      ),
    );
  }

  /// Colours every pixel of the box for which [inside] holds (texel
  /// coordinates of the pixel's centre). [dither] 1 paints all of them,
  /// 0.5 a checkerboard, 0.25 one in four (in PS1 texels).
  void shape(
    double x0,
    double y0,
    double x1,
    double y1,
    bool Function(double x, double y) inside,
    int color, {
    double dither = 1,
    double opacity = 1,
  }) {
    if (_placed) {
      final inner = inside;
      inside = (x, y) {
        final (bx, by) = _back(x, y);
        return bx >= x0 && bx <= x1 && by >= y0 && by <= y1 && inner(bx, by);
      };
      (x0, y0, x1, y1) = _box(x0, y0, x1, y1);
    }
    final ax = ((_ox + math.max(0, x0)) * scale).floor(),
        ay = ((_oy + math.max(0, y0)) * scale).floor(),
        bx = ((_ox + math.min(_w, x1)) * scale).ceil(),
        by = ((_oy + math.min(_h, y1)) * scale).ceil();
    for (var y = ay; y < by; y++) {
      for (var x = ax; x < bx; x++) {
        final tx = (x + 0.5) / scale - _ox, ty = (y + 0.5) / scale - _oy;
        if (!inside(tx, ty)) continue;
        if (dither < 1) {
          final cx = (x / scale).floor(), cy = (y / scale).floor();
          final on = dither >= 0.5
              ? (cx + cy).isEven
              : (cx.isEven && cy.isEven) ||
                    (dither > 0.3 && (cx + cy) % 4 == 3);
          if (!on) continue;
        }
        _canvas.plot(
          x,
          y,
          opacity >= 1
              ? color
              : pk.blendOver(_canvas.get(x, y), color, opacity),
        );
      }
    }
  }

  /// Painted shading: blends [color] over the box by [amount] (0..1 per
  /// pixel, in texel coordinates), in [levels] flat steps (bands of
  /// colour, as a brush would lay them; never a smooth blur). [max] is
  /// the opacity of the strongest step.
  void tint(
    double x0,
    double y0,
    double x1,
    double y1,
    int color,
    double Function(double x, double y) amount, {
    int levels = 4,
    double max = 1,
  }) {
    if (_placed) {
      final inner = amount;
      final bx0 = x0, by0 = y0, bx1 = x1, by1 = y1;
      amount = (x, y) {
        final (bx, by) = _back(x, y);
        return bx >= bx0 && bx <= bx1 && by >= by0 && by <= by1
            ? inner(bx, by)
            : 0;
      };
      (x0, y0, x1, y1) = _box(x0, y0, x1, y1);
    }
    final ax = ((_ox + math.max(0, x0)) * scale).floor(),
        ay = ((_oy + math.max(0, y0)) * scale).floor(),
        bx = ((_ox + math.min(_w, x1)) * scale).ceil(),
        by = ((_oy + math.min(_h, y1)) * scale).ceil();
    for (var y = ay; y < by; y++) {
      for (var x = ax; x < bx; x++) {
        final tx = (x + 0.5) / scale - _ox, ty = (y + 0.5) / scale - _oy;
        final a = amount(tx, ty).clamp(0.0, 1.0) * levels;
        final step = a.round();
        if (step <= 0) continue;
        final o = math.min(step, levels) / levels * max;
        _canvas.plot(
          x,
          y,
          o >= 1 ? color : pk.blendOver(_canvas.get(x, y), color, o),
        );
      }
    }
  }

  /// Colours the box texel by texel: [texel] gives each PS1 texel's
  /// colour (its column and row in the region), or null to leave it (the
  /// clean page gets the same texels, bigger: woven cloth stays as coarse
  /// as the console's).
  void texels(
    double x0,
    double y0,
    double x1,
    double y1,
    int? Function(int tx, int ty) texel,
  ) {
    final ax = ((_ox + math.max(0, x0)) * scale).floor(),
        ay = ((_oy + math.max(0, y0)) * scale).floor(),
        bx = ((_ox + math.min(_w, x1)) * scale).ceil(),
        by = ((_oy + math.min(_h, y1)) * scale).ceil();
    for (var y = ay; y < by; y++) {
      for (var x = ax; x < bx; x++) {
        final c = texel(
          ((x + 0.5) / scale - _ox).floor(),
          ((y + 0.5) / scale - _oy).floor(),
        );
        if (c != null) _canvas.plot(x, y, c);
      }
    }
  }

  /// Colours the box pixel by pixel: [color] gives the colour at each
  /// pixel's centre (texel coordinates), or null to leave it.
  void plotEach(
    double x0,
    double y0,
    double x1,
    double y1,
    int? Function(double x, double y) color,
  ) {
    if (_placed) {
      final inner = color;
      final bx0 = x0, by0 = y0, bx1 = x1, by1 = y1;
      color = (x, y) {
        final (bx, by) = _back(x, y);
        return bx >= bx0 && bx <= bx1 && by >= by0 && by <= by1
            ? inner(bx, by)
            : null;
      };
      (x0, y0, x1, y1) = _box(x0, y0, x1, y1);
    }
    final ax = ((_ox + math.max(0, x0)) * scale).floor(),
        ay = ((_oy + math.max(0, y0)) * scale).floor(),
        bx = ((_ox + math.min(_w, x1)) * scale).ceil(),
        by = ((_oy + math.min(_h, y1)) * scale).ceil();
    for (var y = ay; y < by; y++) {
      for (var x = ax; x < bx; x++) {
        final c = color((x + 0.5) / scale - _ox, (y + 0.5) / scale - _oy);
        if (c != null) _canvas.plot(x, y, c);
      }
    }
  }

  void rect(
    double x0,
    double y0,
    double x1,
    double y1,
    int c, {
    double dither = 1,
    double opacity = 1,
  }) => shape(
    x0,
    y0,
    x1,
    y1,
    (x, y) => true,
    c,
    dither: dither,
    opacity: opacity,
  );

  void fill(int c) => rect(0, 0, _w, _h, c);

  void ellipse(
    double cx,
    double cy,
    double rx,
    double ry,
    int c, {
    double dither = 1,
    double opacity = 1,
  }) => shape(
    cx - rx,
    cy - ry,
    cx + rx,
    cy + ry,
    (x, y) {
      final dx = (x - cx) / rx, dy = (y - cy) / ry;
      return dx * dx + dy * dy <= 1;
    },
    c,
    dither: dither,
    opacity: opacity,
  );

  /// A filled polygon (any shape, even-odd).
  void poly(
    List<(double, double)> p,
    int c, {
    double dither = 1,
    double opacity = 1,
  }) {
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = -double.infinity, y1 = -double.infinity;
    for (final (x, y) in p) {
      x0 = math.min(x0, x);
      y0 = math.min(y0, y);
      x1 = math.max(x1, x);
      y1 = math.max(y1, y);
    }
    shape(
      x0,
      y0,
      x1,
      y1,
      (x, y) {
        var inside = false;
        for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
          final (xi, yi) = p[i];
          final (xj, yj) = p[j];
          if ((yi > y) != (yj > y) &&
              x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
            inside = !inside;
          }
        }
        return inside;
      },
      c,
      dither: dither,
      opacity: opacity,
    );
  }

  /// A line [width] texels thick with square ends.
  void line(
    double x0,
    double y0,
    double x1,
    double y1,
    int c, {
    double width = 1,
    double dither = 1,
    double opacity = 1,
  }) {
    final dx = x1 - x0, dy = y1 - y0;
    final l = math.sqrt(dx * dx + dy * dy);
    if (l < 1e-6) return;
    final nx = -dy / l * width / 2, ny = dx / l * width / 2;
    poly(
      [
        (x0 + nx, y0 + ny),
        (x1 + nx, y1 + ny),
        (x1 - nx, y1 - ny),
        (x0 - nx, y0 - ny),
      ],
      c,
      dither: dither,
      opacity: opacity,
    );
  }

  /// A curve through [p] (straight pieces), [width] thick.
  void path(List<(double, double)> p, int c, {double width = 1}) {
    for (var i = 0; i + 1 < p.length; i++) {
      line(p[i].$1, p[i].$2, p[i + 1].$1, p[i + 1].$2, c, width: width);
      ellipse(p[i + 1].$1, p[i + 1].$2, width / 2, width / 2, c);
    }
  }

  /// The PS1 page keeps 15-bit colour, like the console.
  void to15Bit() {
    for (var i = 0; i < px.length; i++) {
      final c = px[i];
      int ch(int s) {
        final v = ((c >> s) & 255) >> 3;
        return (v << 3) | (v >> 2);
      }

      px[i] = (c & 0xFF000000) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
    }
  }
}
