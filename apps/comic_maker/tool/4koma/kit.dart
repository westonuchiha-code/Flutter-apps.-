/// Drawing and page-building helpers for the 4koma samples: sprites from
/// letter grids (like Pixel Forge's pencil, one pixel per letter, with an
/// automatic outline), colour ramps, a supersampled shading painter for the
/// bigger "realistic" figures, tile maps from drawn tiles, and a [Koma]
/// builder that makes a page through the app's own [Editor], the way a
/// user does (pick a panel, add a sprite, move it, add a balloon, type).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:comic_maker/src/balloon.dart';
import 'package:comic_maker/src/editor.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:pixel_kit/pixel_kit.dart';

// ---------------------------------------------------------------- colour

/// HSV (h in degrees) to an opaque ARGB colour.
int hsv(double h, double s, double v) {
  h = h % 360;
  s = s.clamp(0.0, 1.0);
  v = v.clamp(0.0, 1.0);
  final c = v * s, x = c * (1 - ((h / 60) % 2 - 1).abs()), m = v - c;
  final (r, g, b) = switch (h ~/ 60) {
    0 => (c, x, 0.0),
    1 => (x, c, 0.0),
    2 => (0.0, c, x),
    3 => (0.0, x, c),
    4 => (x, 0.0, c),
    _ => (c, 0.0, x),
  };
  int ch(double f) => ((f + m) * 255).round().clamp(0, 255);
  return argb(255, ch(r), ch(g), ch(b));
}

(double, double, double) toHsv(int c) {
  final r = redOf(c) / 255, g = greenOf(c) / 255, b = blueOf(c) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  final d = mx - mn;
  var h = 0.0;
  if (d > 0) {
    if (mx == r) {
      h = 60 * (((g - b) / d) % 6);
    } else if (mx == g) {
      h = 60 * ((b - r) / d + 2);
    } else {
      h = 60 * ((r - g) / d + 4);
    }
  }
  return (h < 0 ? h + 360 : h, mx == 0 ? 0 : d / mx, mx);
}

/// A shade of [c]: [t] < 0 darker (hue drifting to blue-violet, a little
/// more saturated), [t] > 0 lighter (drifting to warm yellow, less
/// saturated): the pixel artist's hue-shifted ramp.
int shade(int c, double t) {
  final (h, s, v) = toHsv(c);
  if (t < 0) {
    final k = -t;
    // Rotate toward 250° (blue-violet) by up to 28°.
    var dh = 250 - h;
    if (dh > 180) dh -= 360;
    if (dh < -180) dh += 360;
    return hsv(
      h + dh.sign * math.min(dh.abs(), 28 * k),
      s + (1 - s) * 0.25 * k,
      v * (1 - 0.62 * k),
    );
  }
  var dh = 55 - h;
  if (dh > 180) dh -= 360;
  if (dh < -180) dh += 360;
  return hsv(
    h + dh.sign * math.min(dh.abs(), 18 * t),
    s * (1 - 0.45 * t),
    v + (1 - v) * 0.8 * t,
  );
}

int mix(int a, int b, double t) {
  int m(int x, int y) => (x + (y - x) * t).round().clamp(0, 255);
  return argb(
    255,
    m(redOf(a), redOf(b)),
    m(greenOf(a), greenOf(b)),
    m(blueOf(a), blueOf(b)),
  );
}

// ------------------------------------------------------------ grid sprites

/// A sprite from letter grids, one per frame; letters missing from [pal]
/// (like '.') are transparent. With [outline] set, every transparent pixel
/// touching the art (4 ways) gets that colour, and the sprite grows by one
/// pixel on every side for it.
Sprite gridSprite(
  List<List<String>> frames,
  Map<String, int> pal, {
  int? outline,
  int ms = 300,
}) {
  final gw = frames.first.first.length, gh = frames.first.length;
  for (final f in frames) {
    if (f.length != gh) throw ArgumentError('frame is not $gh rows');
    for (final r in f) {
      if (r.length != gw) throw ArgumentError('row "$r" is not $gw wide');
    }
  }
  final pad = outline == null ? 0 : 1;
  final w = gw + 2 * pad, h = gh + 2 * pad;
  final s = Sprite.blank(w, h);
  for (var f = 0; f < frames.length; f++) {
    if (f > 0) s.addFrame(copy: false);
    final cel = s.cel(f, 0);
    for (var y = 0; y < gh; y++) {
      for (var x = 0; x < gw; x++) {
        final c = pal[frames[f][y][x]];
        if (c != null) cel[(y + pad) * w + x + pad] = c;
      }
    }
    if (outline != null) outlineCel(cel, w, h, outline);
    s.frames[f].durationMs = ms;
  }
  return s;
}

/// Same rows as [base] with some replaced ({row: text}).
List<String> rowsWith(List<String> base, Map<int, String> changes) => [
  for (var i = 0; i < base.length; i++) changes[i] ?? base[i],
];

/// Adds an outside outline (4-neighbour) of [c] round the opaque pixels.
void outlineCel(Uint32List cel, int w, int h, int c) {
  final src = Uint32List.fromList(cel);
  bool on(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && alphaOf(src[y * w + x]) > 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (on(x, y)) continue;
      if (on(x - 1, y) || on(x + 1, y) || on(x, y - 1) || on(x, y + 1)) {
        cel[y * w + x] = c;
      }
    }
  }
}

// --------------------------------------------------------- shading painter

/// A material: shadow, middle and light colours; lighting picks between
/// them in [levels] bands (pixel-art banding; edges still anti-alias).
class Mat {
  Mat(int base, {this.levels = 5, int? dark, int? light, this.shine = 0})
    : mid = base,
      dark = dark ?? shade(base, -0.75),
      light = light ?? shade(base, 0.45);
  final int dark, mid, light;
  final int levels;

  /// Extra highlight on the brightest band (0..1, toward white).
  final double shine;

  int at(double v) {
    v = v.clamp(0.0, 1.0);
    if (levels > 1) v = ((v * (levels - 1)).round()) / (levels - 1);
    var c = v < 0.55
        ? mix(dark, mid, v / 0.55)
        : mix(mid, light, (v - 0.55) / 0.45);
    if (shine > 0 && v >= 0.99) c = mix(c, 0xFFFFFFFF, shine);
    return c;
  }
}

/// Light from the upper left, in front.
const _lx = -0.48, _ly = -0.62, _lz = 0.62;

double _light(double nx, double ny, double nz, double ambient) {
  final len = math.sqrt(nx * nx + ny * ny + nz * nz);
  if (len == 0) return ambient;
  final l = math.sqrt(_lx * _lx + _ly * _ly + _lz * _lz);
  final d = (nx * _lx + ny * _ly + nz * _lz) / (len * l);
  return (ambient + (1 - ambient) * math.max(0.0, d)).clamp(0.0, 1.0);
}

/// Paints shaded shapes at [ss]× resolution, then [resolve] averages each
/// block of samples into one pixel (colour of the covered samples, alpha =
/// coverage), so edges are anti-aliased.
class Painter {
  Painter(this.w, this.h, {this.ss = 4})
    : hi = Uint32List(w * ss * h * ss),
      tag = Uint8List(w * ss * h * ss);
  final int w, h, ss;
  final Uint32List hi;

  /// Part numbers (for internal contour lines between parts).
  final Uint8List tag;
  int _part = 0;

  int get hw => w * ss;
  int get hh => h * ss;

  /// Fills every sample (in sprite coordinates) where [inside] holds with
  /// [color], over the box [x0, y0]-[x1, y1].
  void fill(
    double x0,
    double y0,
    double x1,
    double y1,
    bool Function(double x, double y) inside,
    int Function(double x, double y) color, {
    double alpha = 1,
    bool newPart = true,
  }) {
    if (newPart) _part = (_part % 250) + 1;
    final a = (x0 * ss).floor().clamp(0, hw), b = (x1 * ss).ceil().clamp(0, hw);
    final c = (y0 * ss).floor().clamp(0, hh), d = (y1 * ss).ceil().clamp(0, hh);
    for (var sy = c; sy < d; sy++) {
      final y = (sy + 0.5) / ss;
      for (var sx = a; sx < b; sx++) {
        final x = (sx + 0.5) / ss;
        if (!inside(x, y)) continue;
        final i = sy * hw + sx;
        final col = color(x, y);
        hi[i] = alpha >= 1 ? col : blendOver(hi[i], col, alpha);
        if (alpha >= 0.5) tag[i] = _part;
      }
    }
  }

  /// An ellipsoid lit as a ball.
  void ball(
    double cx,
    double cy,
    double rx,
    double ry,
    Mat m, {
    double ambient = 0.3,
    double bias = 0,
    double alpha = 1,
  }) => fill(
    cx - rx,
    cy - ry,
    cx + rx,
    cy + ry,
    (x, y) => _sq((x - cx) / rx) + _sq((y - cy) / ry) <= 1,
    (x, y) {
      final nx = (x - cx) / rx, ny = (y - cy) / ry;
      final nz = math.sqrt(math.max(0, 1 - nx * nx - ny * ny));
      return m.at(_light(nx, ny, nz, ambient) + bias);
    },
    alpha: alpha,
  );

  /// A limb: a tapered capsule from (x0, y0) radius r0 to (x1, y1) r1,
  /// lit as a cylinder.
  void limb(
    double x0,
    double y0,
    double x1,
    double y1,
    double r0,
    double r1,
    Mat m, {
    double ambient = 0.3,
    double bias = 0,
  }) {
    final dx = x1 - x0, dy = y1 - y0;
    final len2 = math.max(1e-9, dx * dx + dy * dy);
    final r = math.max(r0, r1);
    fill(
      math.min(x0, x1) - r,
      math.min(y0, y1) - r,
      math.max(x0, x1) + r,
      math.max(y0, y1) + r,
      (x, y) {
        final t = (((x - x0) * dx + (y - y0) * dy) / len2).clamp(0.0, 1.0);
        final px = x0 + dx * t, py = y0 + dy * t, rr = r0 + (r1 - r0) * t;
        return _sq(x - px) + _sq(y - py) <= rr * rr;
      },
      (x, y) {
        final t = (((x - x0) * dx + (y - y0) * dy) / len2).clamp(0.0, 1.0);
        final px = x0 + dx * t, py = y0 + dy * t, rr = r0 + (r1 - r0) * t;
        final nx = (x - px) / rr, ny = (y - py) / rr;
        final nz = math.sqrt(math.max(0, 1 - nx * nx - ny * ny));
        return m.at(_light(nx, ny, nz, ambient) + bias);
      },
    );
  }

  /// A polygon lit as if rounded across each row (a torso, a skirt):
  /// the normal leans left/right with the position between the row's
  /// edges, and [tilt] leans it up (negative) or down.
  void body(
    List<(double, double)> pts,
    Mat m, {
    double ambient = 0.3,
    double round = 0.85,
    double tilt = 0,
    double bias = 0,
    double alpha = 1,
  }) {
    var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (final (x, y) in pts) {
      x0 = math.min(x0, x);
      y0 = math.min(y0, y);
      x1 = math.max(x1, x);
      y1 = math.max(y1, y);
    }
    // Row spans, cached by sample row.
    final spans = <int, (double, double)>{};
    (double, double) span(double y) => spans.putIfAbsent((y * ss).floor(), () {
      final xs = <double>[];
      for (var i = 0; i < pts.length; i++) {
        final (ax, ay) = pts[i];
        final (bx, by) = pts[(i + 1) % pts.length];
        if ((ay <= y && by > y) || (by <= y && ay > y)) {
          xs.add(ax + (y - ay) / (by - ay) * (bx - ax));
        }
      }
      if (xs.isEmpty) return (0, 0);
      xs.sort();
      return (xs.first, xs.last);
    });
    fill(x0, y0, x1, y1, (x, y) => inPolygon(pts, x, y), (x, y) {
      final (l, r) = span(y);
      final t = r > l ? (x - l) / (r - l) * 2 - 1 : 0.0;
      final nx = t * round, ny = tilt;
      final nz = math.sqrt(math.max(0.05, 1 - nx * nx - ny * ny));
      return m.at(_light(nx, ny, nz, ambient) + bias);
    }, alpha: alpha);
  }

  /// A flat-coloured polygon.
  void flat(List<(double, double)> pts, int color, {double alpha = 1}) {
    var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (final (x, y) in pts) {
      x0 = math.min(x0, x);
      y0 = math.min(y0, y);
      x1 = math.max(x1, x);
      y1 = math.max(y1, y);
    }
    fill(
      x0,
      y0,
      x1,
      y1,
      (x, y) => inPolygon(pts, x, y),
      (_, _) => color,
      alpha: alpha,
    );
  }

  /// A line of [width] through [pts] (folds, strands, seams).
  void stroke(
    List<(double, double)> pts,
    double width,
    int color, {
    double alpha = 1,
  }) {
    final r = width / 2;
    for (var i = 0; i + 1 < pts.length; i++) {
      final (ax, ay) = pts[i];
      final (bx, by) = pts[i + 1];
      final dx = bx - ax, dy = by - ay;
      final len2 = math.max(1e-9, dx * dx + dy * dy);
      fill(
        math.min(ax, bx) - r,
        math.min(ay, by) - r,
        math.max(ax, bx) + r,
        math.max(ay, by) + r,
        (x, y) {
          final t = (((x - ax) * dx + (y - ay) * dy) / len2).clamp(0.0, 1.0);
          return _sq(x - ax - dx * t) + _sq(y - ay - dy * t) <= r * r;
        },
        (_, _) => color,
        alpha: alpha,
        newPart: i == 0,
      );
    }
  }

  /// One pixel per block: covered samples' average colour, alpha =
  /// coverage (snapped so nearly-full edges are solid). With [contour],
  /// a pixel whose block holds two parts (and so a seam) is darkened.
  Uint32List resolve({double contour = 0, int alphaSteps = 4}) {
    final out = Uint32List(w * h);
    final n = ss * ss;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var r = 0, g = 0, b = 0, cov = 0;
        final parts = <int>{};
        for (var j = 0; j < ss; j++) {
          for (var i = 0; i < ss; i++) {
            final idx = (y * ss + j) * hw + x * ss + i;
            final c = hi[idx];
            final a = alphaOf(c);
            if (a == 0) continue;
            cov++;
            r += redOf(c);
            g += greenOf(c);
            b += blueOf(c);
            if (tag[idx] != 0) parts.add(tag[idx]);
          }
        }
        if (cov == 0) continue;
        var col = argb(255, r ~/ cov, g ~/ cov, b ~/ cov);
        if (contour > 0 && parts.length > 1) col = shade(col, -contour);
        var a = cov / n;
        a = (a * alphaSteps).round() / alphaSteps;
        if (a <= 0) continue;
        out[y * w + x] = (col & 0xFFFFFF) | ((a * 255).round() << 24);
      }
    }
    return out;
  }
}

double _sq(double v) => v * v;

bool inPolygon(List<(double, double)> pts, double x, double y) {
  var inside = false;
  for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    final (xi, yi) = pts[i];
    final (xj, yj) = pts[j];
    if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

/// Snaps every opaque colour of [px] to [count] colours found by median
/// cut (keeping alpha): a sprite with a fixed, rich palette.
Uint32List limitColours(Uint32List px, int count) {
  final pal = Palette('sprite', medianCut(px, count));
  final memo = <int, int>{};
  return Uint32List.fromList([
    for (final c in px)
      alphaOf(c) == 0
          ? 0
          : (memo[c | 0xFF000000] ??= pal.nearest(c | 0xFF000000)) & 0xFFFFFF |
                (c & 0xFF000000),
  ]);
}

/// A one-frame sprite from pixels.
Sprite spriteOf(int w, int h, Uint32List px) {
  final s = Sprite.blank(w, h);
  s.cel(0, 0).setAll(0, px);
  return s;
}

/// A sprite from several frames of pixels.
Sprite spriteFrames(int w, int h, List<Uint32List> frames, {int ms = 300}) {
  final s = Sprite.blank(w, h);
  for (var f = 0; f < frames.length; f++) {
    if (f > 0) s.addFrame(copy: false);
    s.cel(f, 0).setAll(0, frames[f]);
    s.frames[f].durationMs = ms;
  }
  return s;
}

// ---------------------------------------------------------------- tiles

/// A tile map from named tiles (each [size]² pixels) and rows of letters
/// naming them ('.' or any unknown letter = empty).
TileMap tileMapOf(int size, Map<String, Uint32List> tiles, List<String> rows) {
  final keys = tiles.keys.toList();
  final set = TileSet(size, [Uint32List(size * size), ...tiles.values]);
  final cols = rows.first.length;
  final m = TileMap(cols, rows.length, set);
  for (var r = 0; r < rows.length; r++) {
    if (rows[r].length != cols) throw ArgumentError('map row $r');
    for (var c = 0; c < cols; c++) {
      final i = keys.indexOf(rows[r][c]);
      if (i >= 0) m.set(c, r, i + 1);
    }
  }
  return m;
}

/// A tile drawn with a pixel_kit [Canvas].
Uint32List tile(int size, void Function(Canvas c) draw) {
  final px = Uint32List(size * size);
  draw(Canvas(px, size, size));
  return px;
}

/// Cuts a [size]² tile at (x, y) out of a bigger drawing.
Uint32List cutTile(Uint32List src, int w, int x, int y, int size) {
  final t = Uint32List(size * size);
  for (var j = 0; j < size; j++) {
    for (var i = 0; i < size; i++) {
      t[j * size + i] = src[(y + j) * w + x + i];
    }
  }
  return t;
}

// ----------------------------------------------------------- page builder

/// A face (or other must-stay-visible spot) on a placed sprite, in panel
/// pixels, so lettering can be checked against it.
class Spot {
  Spot(this.panel, this.rect, this.what);
  final int panel;
  final IRect rect;
  final String what;
}

/// Builds a 4koma page through the app's [Editor].
class Koma {
  Koma(String name, {String? title})
    : editor = Editor(Comic(name: name, size: PageSize.portraitL)) {
    editor.setTemplate('4-panel strip');
    editor.setComic((c) {
      c
        ..exportScale = 4
        ..border = 2
        ..gutter = 4;
    });
  }

  final Editor editor;
  final faces = <Spot>[];
  Comic get comic => editor.comic;
  List<IRect> get rects => editor.geometry.panels;

  String art(String id, Art a) => editor.addArt(a, id: id);

  void _panel(int i) => editor.select(Selection(SelKind.panel, panel: i));

  void background(
    int panel, {
    BackgroundKind kind = BackgroundKind.color,
    int color = 0xFFF4F4F4,
    String? asset,
    int dx = 0,
    int dy = 0,
    int scale = 1,
    bool tile = false,
  }) {
    _panel(panel);
    editor.setBackground((b) {
      b
        ..kind = kind
        ..color = color
        ..asset = asset
        ..dx = dx
        ..dy = dy
        ..scale = scale
        ..tile = tile;
    });
  }

  /// Adds sprite [id] the way the app does (Add sprite), then moves it.
  /// [face] is the face box in the sprite's own pixels (unflipped).
  void sprite(
    int panel,
    String id, {
    required int x,
    required int y,
    int scale = 2,
    bool flip = false,
    int frame = 0,
    IRect? face,
  }) {
    _panel(panel);
    editor.addSprite(id);
    editor.updateSprite((s) {
      s
        ..x = x
        ..y = y
        ..scale = scale
        ..flipX = flip
        ..frame = frame;
    });
    if (face != null) {
      final w = comic.library[id]!.width;
      final fx = flip ? w - face.right : face.x;
      faces.add(
        Spot(
          panel,
          IRect(
            x + fx * scale,
            y + face.y * scale,
            face.w * scale,
            face.h * scale,
          ),
          id,
        ),
      );
    }
  }

  /// Adds lettering (Add speech / thought / caption / sound effect) and
  /// types the words.
  void letter(
    int panel,
    LetterKind kind,
    String text, {
    required int cx,
    required int cy,
    int tx = 0,
    int ty = 0,
    int? wrap,
    int size = 1,
    String font = 'pixelify',
    int? textColor,
    int? fill,
    int? outline,
  }) {
    _panel(panel);
    editor.addLetter(kind);
    editor.updateLetter((l) {
      l
        ..text = text
        ..cx = cx
        ..cy = cy
        ..tx = kind.hasTail ? tx : cx
        ..ty = kind.hasTail ? ty : cy
        ..size = size
        ..font = font;
      if (wrap != null) l.wrap = wrap;
      if (textColor != null) l.textColor = textColor;
      if (fill != null) l.fill = fill;
      if (outline != null) l.outline = outline;
    });
  }

  void say(
    int panel,
    String text, {
    required int cx,
    required int cy,
    required int tx,
    required int ty,
    int wrap = 110,
    String font = 'pixelify',
  }) => letter(
    panel,
    LetterKind.speech,
    text,
    cx: cx,
    cy: cy,
    tx: tx,
    ty: ty,
    wrap: wrap,
    font: font,
  );

  /// Problems a reader would notice: lettering over a face, outside its
  /// panel, or two balloons overlapping.
  List<String> check(Map<String, GlyphFont> fonts) {
    final out = <String>[];
    final b = comic.border;
    for (var p = 0; p < comic.pages.first.panels.length; p++) {
      final r = rects[p];
      final shapes = <(Lettering, IRect)>[];
      for (final l in comic.pages.first.panels[p].letters) {
        final s = shapeBalloon(l, fonts[l.font]!);
        final box = s.bounds;
        shapes.add((l, box));
        if (box.x < b ||
            box.y < b ||
            box.right > r.w - b ||
            box.bottom > r.h - b) {
          out.add('panel ${p + 1}: "${l.text}" leaves the panel ($box)');
        }
        for (final f in faces.where((f) => f.panel == p)) {
          if (_hitsFace(s, f.rect)) {
            out.add('panel ${p + 1}: "${l.text}" covers ${f.what}\'s face');
          }
        }
      }
      for (var i = 0; i < shapes.length; i++) {
        for (var j = i + 1; j < shapes.length; j++) {
          final a = shapes[i].$2, c = shapes[j].$2;
          if (a.x < c.right &&
              c.x < a.right &&
              a.y < c.bottom &&
              c.y < a.bottom) {
            final sa = shapeBalloon(shapes[i].$1, fonts[shapes[i].$1.font]!);
            final sc = shapeBalloon(shapes[j].$1, fonts[shapes[j].$1.font]!);
            if (_overlap(sa, sc)) {
              out.add(
                'panel ${p + 1}: "${shapes[i].$1.text}" overlaps '
                '"${shapes[j].$1.text}"',
              );
            }
          }
        }
      }
    }
    return out;
  }
}

bool _hitsFace(BalloonShape s, IRect f) {
  for (var y = f.y; y < f.bottom; y++) {
    for (var x = f.x; x < f.right; x++) {
      if (s.hit(x, y)) return true;
    }
  }
  return false;
}

bool _overlap(BalloonShape a, BalloonShape b) {
  final r = a.bounds;
  for (var y = r.y; y < r.bottom; y++) {
    for (var x = r.x; x < r.right; x++) {
      if (a.hit(x, y) && b.hit(x, y)) return true;
    }
  }
  return false;
}
