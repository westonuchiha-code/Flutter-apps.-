// Fabric Lab: turns close-up photos of cloth into texture tiles for
// low-poly clothes, four ways (see tool/fabric_lab_test.dart):
//
//  A  direct:    crop, even the light, tile, shrink, quantise (Texture
//                Capture's own pipeline);
//  B  redraw:    a hand-made-looking pixel tile built from the photo's
//                palette and the weave's rhythm;
//  C  collage:   several fabrics combined into patterned materials;
//  D  colourways: the same structure in other colours.
//
// Pure Dart (no dart:ui), so tools and tests can run it headless.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pixel_kit/pixel_kit.dart' as pk;

import 'formats.dart';
import 'pic.dart';
import 'pipeline.dart';
import 'warp.dart';

// ---------------------------------------------------------------- colours

int lerpC(int a, int b, double t) => rgbD(
  rOf(a) + (rOf(b) - rOf(a)) * t,
  gOf(a) + (gOf(b) - gOf(a)) * t,
  bOf(a) + (bOf(b) - bOf(a)) * t,
);
int mulC(int c, double f) => rgbD(rOf(c) * f, gOf(c) * f, bOf(c) * f);

int hexColor(String s) =>
    0xFF000000 | int.parse(s.replaceFirst('#', ''), radix: 16);

/// [ramp] sampled at 0..1 (dark to light), blended between entries.
int rampAt(List<int> ramp, double t) {
  final x = t.clamp(0.0, 1.0) * (ramp.length - 1);
  final i = x.floor().clamp(0, ramp.length - 2);
  return lerpC(ramp[i], ramp[i + 1], x - i);
}

/// [ramp] sampled at 0..1, snapped to the nearest entry (flat pixel-art
/// colours).
int rampSnap(List<int> ramp, double t) =>
    ramp[(t.clamp(0.0, 1.0) * (ramp.length - 1)).round()];

// ------------------------------------------------------------------ specs

/// One fabric: where to crop in its photo and how to redraw it.
class FabricSpec {
  FabricSpec({
    required this.photo,
    required this.name,
    required this.kind,
    required this.cx,
    required this.cy,
    required this.side,
    this.rot = 0,
    this.seamless = true,
    this.holes = false,
    this.contrast = 1,
    this.wb = 0,
    this.pal,
    this.sett,
    this.thread = 1,
  });

  factory FabricSpec.fromJson(Map<String, Object?> j) {
    final c = (j['crop']! as List).map((e) => (e! as num).toDouble()).toList();
    return FabricSpec(
      photo: (j['photo']! as num).toInt(),
      name: j['name']! as String,
      kind: j['kind']! as String,
      cx: c[0],
      cy: c[1],
      side: c[2],
      rot: c.length > 3 ? c[3] : 0,
      seamless: (j['seamless'] as bool?) ?? true,
      holes: (j['holes'] as bool?) ?? false,
      contrast: ((j['contrast'] as num?) ?? 1).toDouble(),
      wb: ((j['wb'] as num?) ?? 0).toDouble(),
      pal: (j['pal'] as List?)?.map((e) => hexColor(e! as String)).toList(),
      sett: (j['sett'] as List?)
          ?.map((e) => ((e! as List)[0] as int, (e)[1] as int))
          .toList(),
      thread: ((j['thread'] as num?) ?? 1).toInt(),
    );
  }

  /// Index into the photo list.
  final int photo;
  final String name, kind;

  /// Crop centre and side as fractions of the photo's WIDTH; rotation in
  /// degrees (same sense as an image editor's "rotate counter-clockwise").
  final double cx, cy, side, rot;
  final bool seamless, holes;
  final double contrast;

  /// 0..1: how far to pull the photo's colour cast (warm room light) back
  /// to neutral, for grey/black/blue-grey fabrics.
  final double wb;

  /// Woven kinds: colours, then the sett (colour index, units of 1/32 tile).
  final List<int>? pal;
  final List<(int, int)>? sett;

  /// Thread width in pixels at 32 px (woven kinds).
  final int thread;
}

List<Pt> cropCorners(FabricSpec s, int photoW) {
  final c = math.cos(s.rot * math.pi / 180),
      sn = math.sin(s.rot * math.pi / 180);
  final h = s.side * photoW / 2;
  Pt p(double dx, double dy) => (
    x: s.cx * photoW + c * dx - sn * dy,
    y: s.cy * photoW + sn * dx + c * dy,
  );
  return [p(-h, -h), p(h, -h), p(h, h), p(-h, h)];
}

/// Decodes a photo. The `image` package turns the picture upright using
/// its EXIF orientation; [keepStoredOrientation] (default) undoes that, so
/// crop fractions refer to the pixels as stored in the file.
Pic decodePhoto(Uint8List bytes, {bool keepStoredOrientation = true}) {
  final isJpg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
  final im = (isJpg ? img.decodeJpg(bytes) : img.decodeImage(bytes))!.convert(
    numChannels: 4,
  );
  var pic = Pic(
    im.width,
    im.height,
    Uint32List.fromList(
      im.getBytes(order: img.ChannelOrder.bgra).buffer.asUint32List(),
    ),
  );
  final orientation = isJpg
      ? (img.decodeJpgExif(bytes)?.imageIfd.orientation ?? 1)
      : 1;
  if (!keepStoredOrientation || orientation == 1) return pic;
  // Undo the rotation that was applied for 6 (90° cw) / 8 (90° ccw) / 3.
  if (orientation == 6 || orientation == 8) {
    final w = pic.height, h = pic.width; // stored size
    final raw = Pic(w, h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        raw.px[y * w + x] = orientation == 6
            ? pic.px[x * pic.width + (h - 1 - y)]
            : pic.px[(w - 1 - x) * pic.width + y];
      }
    }
    pic = raw;
  } else if (orientation == 3) {
    pic = Pic(
      pic.width,
      pic.height,
      Uint32List.fromList(pic.px.reversed.toList()),
    );
  }
  return pic;
}

// ------------------------------------------------------------------- tone

double _meanLuma(Pic p) {
  var s = 0.0;
  for (final c in p.px) {
    s += lumaOf(c);
  }
  return s / p.px.length;
}

double _stdLuma(Pic p, double mean) {
  var s = 0.0;
  for (final c in p.px) {
    final d = lumaOf(c) - mean;
    s += d * d;
  }
  return math.sqrt(s / p.px.length);
}

/// Spreads brightness around the mean to [targetStd] (never darkens or
/// brightens the fabric overall) and scales colour by [sat].
Pic toneStretch(
  Pic p, {
  double targetStd = 34,
  double maxGain = 3.2,
  double sat = 1,
}) {
  final m = _meanLuma(p), sd = _stdLuma(p, m);
  final gain = (targetStd / math.max(sd, 1)).clamp(0.8, maxGain);
  final out = Pic(p.width, p.height);
  for (var i = 0; i < p.px.length; i++) {
    final c = p.px[i], l = lumaOf(c), nl = m + (l - m) * gain;
    final k = sat * math.min(gain, 1.6);
    out.px[i] = rgbD(
      nl + (rOf(c) - l) * k,
      nl + (gOf(c) - l) * k,
      nl + (bOf(c) - l) * k,
    );
  }
  return out;
}

/// 3×3 unsharp mask on a tiling picture.
Pic sharpen(Pic p, double amount) {
  final w = p.width, h = p.height;
  final out = Pic(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var r = 0.0, g = 0.0, b = 0.0;
      for (var j = -1; j <= 1; j++) {
        for (var i = -1; i <= 1; i++) {
          final c = p.px[((y + j) % h) * w + (x + i) % w];
          r += rOf(c);
          g += gOf(c);
          b += bOf(c);
        }
      }
      final c = p.px[y * w + x];
      out.px[y * w + x] = rgbD(
        rOf(c) + (rOf(c) - r / 9) * amount,
        gOf(c) + (gOf(c) - g / 9) * amount,
        bOf(c) + (bOf(c) - b / 9) * amount,
      );
    }
  }
  return out;
}

// ---------------------------------------------------------------- fabrics

/// A fabric ready to turn into tiles.
class Fabric {
  Fabric(this.spec, this.master, this.ramp, this.holeLuma);

  final FabricSpec spec;

  /// 256² toned, even-lit, (usually) seamless master from Texture Capture.
  final Pic master;

  /// Five colours, dark to light, taken from the master.
  final List<int> ramp;

  /// Luma below which a pixel is a hole (see-through knit); 0 = none.
  final double holeLuma;

  String get name => spec.name;

  static Fabric build(Pic photo, FabricSpec spec) {
    final res = buildMaster(
      photo,
      MasterSettings(
        corners: cropCorners(spec, photo.width),
        size: 256,
        lighting: 0.85,
        seamless: spec.seamless,
        blend: 0.22,
      ),
    );
    var balanced = res.master;
    if (spec.wb > 0) {
      var r = 0.0, g = 0.0, b = 0.0;
      for (final c in balanced.px) {
        r += rOf(c);
        g += gOf(c);
        b += bOf(c);
      }
      final n = balanced.px.length, l = (r + g + b) / 3 / n;
      final kr = 1 + (l / (r / n) - 1) * spec.wb;
      final kg = 1 + (l / (g / n) - 1) * spec.wb;
      final kb = 1 + (l / (b / n) - 1) * spec.wb;
      balanced = Pic(
        balanced.width,
        balanced.height,
        Uint32List.fromList([
          for (final c in balanced.px)
            rgbD(rOf(c) * kr, gOf(c) * kg, bOf(c) * kb),
        ]),
      );
    }
    final m = _meanLuma(balanced), sd = _stdLuma(balanced, m);
    final master = toneStretch(
      balanced,
      targetStd: math.max(sd, 34 * spec.contrast),
      sat: 1.15,
    );
    var ramp = pk.medianCut(master.px, 5);
    while (ramp.length < 5) {
      ramp = [...ramp, ramp.last];
    }
    // Slightly widen the ramp so the darkest/lightest steps read.
    final mid = ramp[2];
    ramp = [
      for (var i = 0; i < 5; i++)
        lerpC(
          mid,
          ramp[i],
          i == 2 ? 1 : 1.25,
        ).let((c) => 0xFF000000 | (c & 0xFFFFFF)),
    ];
    return Fabric(spec, master, ramp, spec.holes ? m * 0.52 : 0);
  }

  // ----- A: direct -----

  /// The photo tile at [n]×[n]: shrunk, sharpened, re-contrasted, then held
  /// in [format] (null = full colour). Holes (see-through knits) become
  /// alpha 0.
  Pic direct(int n, {TexFormat? format, bool dither = false}) {
    var t = resizeTile(master, n, n);
    if (n <= 64) t = sharpen(t, n <= 32 ? 0.7 : 0.5);
    final base = _stdLuma(master, _meanLuma(master));
    t = toneStretch(t, targetStd: base * 0.95, maxGain: 2.2);
    return _withHoles(t, format, dither);
  }

  Pic _withHoles(Pic t, TexFormat? format, bool dither) {
    List<bool>? hole;
    if (holeLuma > 0) {
      hole = [for (final c in t.px) lumaOf(c) < holeLuma];
    }
    var q = format == null ? t : applyFormat(t, format, dither: dither);
    if (hole != null) {
      q = Pic(q.width, q.height, Uint32List.fromList(q.px));
      for (var i = 0; i < hole.length; i++) {
        if (hole[i]) q.px[i] = 0;
      }
    }
    return q;
  }

  // ----- B: redraw -----

  /// A redrawn tile at [n]. At [n] ≤ 64 colours snap to the five-colour
  /// ramp (flat pixel art); bigger sizes blend smoothly (clean version).
  Pic redraw(int n, {TexFormat? format, bool dither = false}) {
    final t = renderRecipe(this, n);
    if (format == null) return t;
    return _withHoles(_opaque(t), format, dither).also((q) {
      for (var i = 0; i < t.px.length; i++) {
        if ((t.px[i] >> 24) == 0) q.px[i] = 0;
      }
    });
  }
}

Pic _opaque(Pic p) {
  final o = Pic(p.width, p.height);
  for (var i = 0; i < p.px.length; i++) {
    o.px[i] = (p.px[i] >> 24) == 0 ? rgb(0, 0, 0) : p.px[i];
  }
  return o;
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
  T also(void Function(T) f) {
    f(this);
    return this;
  }
}

// ------------------------------------------------------------- generators

double _sm(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _fr(double x) => x - x.floorToDouble();
double _bell(double x, double c, double w) =>
    math.exp(-math.pow((x - c) / w, 2).toDouble());

double _h(int x, int y, int s) {
  var h = x * 374761393 + y * 668265263 + s * 2147483647;
  h = (h ^ (h >> 13)) * 1274126177;
  h = h ^ (h >> 16);
  return (h & 0xFFFF) / 65536.0;
}

/// Tileable value noise with [pu]×[pv] lattice cells.
double vnoise(double u, double v, int pu, int pv, int seed) {
  final x = u * pu, y = v * pv;
  final ix = x.floor(), iy = y.floor();
  final fx = _sm(0, 1, x - ix), fy = _sm(0, 1, y - iy);
  double g(int a, int b) => _h(a % pu, b % pv, seed);
  final top = g(ix, iy) * (1 - fx) + g(ix + 1, iy) * fx;
  final bot = g(ix, iy + 1) * (1 - fx) + g(ix + 1, iy + 1) * fx;
  return top * (1 - fy) + bot * fy;
}

typedef Worley = ({double d1, double d2, double id});

/// Tileable cellular noise on a [g]×[g] lattice (distances in cell units).
Worley worley(double u, double v, int g, int seed, {double ax = 1}) {
  final x = u * g, y = v * g;
  final cx = x.floor(), cy = y.floor();
  var d1 = 9.0, d2 = 9.0, id = 0.0;
  for (var j = -1; j <= 1; j++) {
    for (var i = -1; i <= 1; i++) {
      final a = cx + i, b = cy + j;
      final px = a + _h(a % g, b % g, seed);
      final py = b + _h(a % g, b % g, seed + 77);
      final dx = (x - px) * ax, dy = y - py;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < d1) {
        d2 = d1;
        d1 = d;
        id = _h(a % g, b % g, seed + 5);
      } else if (d < d2) {
        d2 = d;
      }
    }
  }
  return (d1: d1, d2: d2, id: id);
}

/// Shade 0..1 at (u, v) of an [n]-px tile; negative = a hole.
typedef Gen = double Function(double u, double v, int n);

double _speck(double u, double v, int n, int s) =>
    _h((u * n).floor(), (v * n).floor(), s) - 0.5;

Gen knitGen({
  double cols = 8,
  double rows = 8,
  double jit = 0.2,
  int seed = 1,
}) => (u, v, n) {
  final x = u * cols, y = v * rows;
  final cx = x.floor(), cy = y.floor();
  final fx = x - cx, fy = y - cy;
  final d = math.min((fx - fy / 2).abs(), ((1 - fx) - fy / 2).abs());
  var s = 0.18 + 0.68 * (1 - _sm(0.07, 0.19, d));
  final j = _h(cx % cols.round(), cy % rows.round(), seed);
  s = s * (1 - jit) + s * jit * 2 * j;
  return s.clamp(0.0, 1.0);
};

Gen knitRibGen() {
  final k = knitGen(cols: 8, rows: 8, jit: 0.3, seed: 3);
  return (u, v, n) {
    final stripe = 0.5 + 0.5 * math.cos(2 * math.pi * u * 4);
    return (k(u, v, n) * 0.75 + stripe * 0.35 - 0.08).clamp(0.0, 1.0);
  };
}

Gen ribGen({int cols = 4, int slope = 12, int rows = 8}) => (u, v, n) {
  final w = 0.5 + 0.5 * math.cos(2 * math.pi * (u * cols + v * slope));
  var s = 0.2 + 0.7 * w;
  s *= 1 - 0.25 * _sm(0.7, 1, _fr(v * rows + u * 2));
  return (s + _speck(u, v, n, 9) * 0.1).clamp(0.0, 1.0);
};

Gen fleeceGen({int g = 9, int seed = 2}) => (u, v, n) {
  final w = worley(u, v, g, seed, ax: 0.8);
  final w2 = worley(u, v, 4, seed + 9);
  var s =
      0.3 + 0.35 * (1 - _sm(0, 0.7, w.d1)) + 0.22 * (1 - _sm(0, 0.9, w2.d1));
  s *= 0.85 + 0.3 * w.id;
  s += _speck(u, v, n, 13) * 0.14;
  return s.clamp(0.0, 1.0);
};

Gen sherpaGen({int seed = 4}) => (u, v, n) {
  final w = worley(u, v, 10, seed, ax: 0.85);
  final w2 = worley(u, v, 5, seed + 3, ax: 0.9);
  var s =
      0.32 + 0.3 * (1 - _sm(0.05, 0.7, w.d1)) + 0.2 * (1 - _sm(0, 0.8, w2.d1));
  s -= 0.18 * _bell(w.d1, 0.42, 0.08);
  s *= 0.82 + 0.3 * w.id;
  s += _speck(u, v, n, 14) * 0.16;
  return s.clamp(0.0, 1.0);
};

Gen twillGen({
  int k = 8,
  double soft = 0,
  double speck = 0.12,
  double fade = 0,
  double flecks = 0,
  int seed = 6,
}) => (u, v, n) {
  final ph = (u + v) * k;
  final i = ph.floor() % k, t = _fr(ph);
  final p = 1 - (2 * t - 1).abs();
  var s = 0.3 + 0.55 * p * (1 - soft * 0.7);
  s += (_h(i, 0, seed) - 0.5) * 0.16 * (1 - soft);
  s += _speck(u, v, n, seed + 1) * speck;
  if (fade != 0) s += fade * (vnoise(u, v, 3, 3, seed + 2) - 0.5) * 2;
  if (flecks > 0 && _h((u * n).floor(), (v * n).floor(), seed + 3) > 0.93) {
    s += flecks;
  }
  return s.clamp(0.0, 1.0);
};

Gen jerseyGen({int w = 16}) => (u, v, n) {
  final wale = 0.5 + 0.5 * math.cos(2 * math.pi * u * w);
  final ry = _fr(v * w);
  var s = 0.42 + 0.22 * wale + 0.1 * math.sin(2 * math.pi * ry);
  s += _speck(u, v, n, 11) * 0.1;
  return s.clamp(0.0, 1.0);
};

Gen brushedGen() => (u, v, n) {
  final soft = vnoise(u, v, 3, 3, 21) - 0.5;
  final nap = vnoise(u, v, math.max(8, n ~/ 2), math.max(8, n ~/ 2), 22) - 0.5;
  return (0.5 +
          0.35 * soft +
          0.3 * nap +
          _speck(u, v, n, 23) * 0.28 +
          0.06 * math.sin(2 * math.pi * (u * 4 + v * 2)))
      .clamp(0.0, 1.0);
};

Gen taffetaGen() => (u, v, n) {
  final soft = vnoise(u, v, 2, 2, 31) - 0.5;
  final soft2 = vnoise(u, v, 5, 5, 33) - 0.5;
  final sheen =
      0.5 + 0.5 * math.sin(2 * math.pi * (u + v) * (math.max(16, n) / 2));
  return (0.55 +
          0.5 * soft +
          0.25 * soft2 +
          0.07 * sheen +
          _speck(u, v, n, 34) * 0.05)
      .clamp(0.0, 1.0);
};

Gen crinkleGen({int g = 6}) => (u, v, n) {
  final w = worley(u, v, g, 41);
  final ridge = 1 - _sm(0, 0.12, w.d2 - w.d1);
  final soft = vnoise(u, v, 6, 6, 43) - 0.5;
  final s =
      0.5 +
      0.3 * (w.id - 0.5) +
      0.3 * soft -
      0.2 * ridge * (w.id > 0.45 ? 1 : -0.6);
  return (s + _speck(u, v, n, 42) * 0.07).clamp(0.0, 1.0);
};

Gen meshGen() {
  final base = twillGen(k: 8, soft: 0.5, speck: 0.08, seed: 51);
  return (u, v, n) {
    const cols = 4;
    final y = v * cols, cy = y.floor();
    final x = u * cols + (cy.isOdd ? 0.5 : 0);
    final fx = _fr(x) - 0.5, fy = y - cy - 0.5;
    if (fx * fx + fy * fy < 0.04) return 0.05;
    return base(u, v, n).clamp(0.3, 1.0);
  };
}

Gen pointelleGen() {
  final k = knitGen(cols: 16, rows: 16, jit: 0.25, seed: 61);
  return (u, v, n) {
    final y = v * 8, cy = y.floor();
    final fx = _fr(u * 8 + (cy.isOdd ? 0.5 : 0)) - 0.5, fy = y - cy - 0.5;
    final e = math.pow(fx / 0.21, 2) + math.pow(fy / 0.3, 2);
    if (e < 1) return -1;
    return (k(u, v, n) * (0.55 + 0.45 * _sm(1, 2.4, e.toDouble())) + 0.05)
        .clamp(0.0, 1.0);
  };
}

Gen foamGen() => (u, v, n) {
  final w = worley(u, v, 11, 71);
  var s = 0.55 + (vnoise(u, v, 4, 4, 72) - 0.5) * 0.3;
  if (w.d1 < 0.21) return 0.04 + w.id * 0.08;
  s += 0.3 * _bell(w.d1, 0.38, 0.07);
  return (s + _speck(u, v, n, 73) * 0.12).clamp(0.0, 1.0);
};

Gen webbingGen({int rows = 8, int cols = 6}) => (u, v, n) {
  final rf = _fr(v * rows), j = (v * rows).floor();
  final ph = _fr(u * cols + (j.isEven ? rf : -rf) * 0.5);
  var s = 0.28 + 0.55 * (0.5 + 0.5 * math.cos(2 * math.pi * ph));
  s *= 1 - 0.55 * (1 - _sm(0, 0.18, rf));
  return (s + _speck(u, v, n, 81) * 0.06).clamp(0.0, 1.0);
};

Gen plasticGen() =>
    (u, v, n) =>
        (0.5 + _speck(u, v, n, 91) * 0.08 + (v - 0.5) * 0.1).clamp(0.0, 1.0);

/// Where a recipe's print or motif sits: 0..1 cover.
typedef Cover = double Function(double u, double v, int n);

/// Our own ink-splatter (not anybody's print): irregular blobs, streaks
/// and satellite drops, tileable.
Cover splatterCover({int seed = 5, int count = 26}) {
  final r = math.Random(seed);
  final blobs = <List<double>>[];
  for (var i = 0; i < count; i++) {
    final x = r.nextDouble(), y = r.nextDouble();
    final rad = 0.014 + 0.05 * math.pow(r.nextDouble(), 3);
    final st = 1 + r.nextDouble() * (rad > 0.06 ? 1.6 : 0.5);
    final ang = r.nextDouble() * math.pi;
    blobs.add([x, y, rad, st, ang, r.nextDouble() * 6]);
    if (rad > 0.05) {
      for (var k = 0; k < 4; k++) {
        final a = ang + (r.nextDouble() - 0.5) * 1.4;
        final d = rad * (1.8 + r.nextDouble() * 2.5);
        blobs.add([
          x + math.cos(a) * d,
          y + math.sin(a) * d,
          0.012 + r.nextDouble() * 0.014,
          1,
          0,
          r.nextDouble() * 6,
        ]);
      }
    }
  }
  return (u, v, n) {
    var best = 0.0;
    for (final b in blobs) {
      var dx = u - b[0], dy = v - b[1];
      dx -= dx.roundToDouble();
      dy -= dy.roundToDouble();
      final c = math.cos(b[4]), s = math.sin(b[4]);
      final px = (dx * c + dy * s) / b[3], py = -dx * s + dy * c;
      final d = math.sqrt(px * px + py * py);
      final th = math.atan2(py, px);
      final rr =
          b[2] *
          (1 +
              0.3 * math.sin(3 * th + b[5]) +
              0.18 * math.sin(5 * th + b[5] * 2));
      final k = 1 - _sm(rr - 1.0 / n, rr + 0.5 / n, d);
      if (k > best) best = k;
    }
    return best;
  };
}

/// Dashed diagonal stitching (two parallel lines), tileable.
Cover stitchCover() => (u, v, n) {
  final d = (_fr((u - v) * 2) - 0.5).abs();
  final line =
      d > 0.5 - 1.1 / math.max(n, 16) * 2 ||
      (d - 0.17).abs() < 0.5 / math.max(n, 16) * 2;
  final dash = _fr((u + v) * 8) < 0.62;
  return line && dash ? 1 : 0;
};

/// Four-point sparkles on a half-drop (our own motif).
Cover sparkleCover() => (u, v, n) {
  double star(double cx, double cy, double r) {
    var dx = (u - cx).abs(), dy = (v - cy).abs();
    dx = math.min(dx, 1 - dx);
    dy = math.min(dy, 1 - dy);
    final e = math.pow(dx / r, 2 / 3) + math.pow(dy / r, 2 / 3);
    return 1 - _sm(0.9, 1.1, e.toDouble());
  }

  return [
    star(0.25, 0.25, 0.17),
    star(0.75, 0.75, 0.17),
    star(0.75, 0.25, 0.05),
    star(0.25, 0.75, 0.05),
  ].reduce(math.max);
};

/// A recipe: how to draw a fabric kind.
class Recipe {
  const Recipe(this.gen, {this.cover, this.ink, this.light = false});

  /// Ink is the ramp's lightest colour (stitching) rather than its darkest.
  final bool light;
  final Gen gen;
  final Cover? cover;

  /// Ink colour for [cover]; defaults to the ramp's darkest.
  final int? ink;
}

Recipe recipeFor(String kind) => switch (kind) {
  'knit' => Recipe(knitGen()),
  'knit_rib' => Recipe(knitRibGen()),
  'rib' => Recipe(ribGen()),
  'fleece' => Recipe(fleeceGen()),
  'sherpa' => Recipe(sherpaGen()),
  'twill' => Recipe(twillGen()),
  'twill_stitch' => Recipe(twillGen(), cover: stitchCover(), light: true),
  'twill_soft' => Recipe(twillGen(k: 8, soft: 0.8, speck: 0.1, fade: 0.1)),
  'jersey_twill' => Recipe(twillGen(k: 16, soft: 0.5, speck: 0.12, fade: 0.06)),
  'denim' => Recipe(
    twillGen(k: 8, soft: 0.5, speck: 0.1, fade: 0.18, flecks: 0.25),
  ),
  'jersey' => Recipe(jerseyGen()),
  'jersey_light' => Recipe(
    twillGen(k: 16, soft: 1, speck: 0.07, fade: 0.08),
    cover: splatterCover(),
  ),
  'brushed' => Recipe(brushedGen()),
  'taffeta' => Recipe(taffetaGen()),
  'crinkle' => Recipe(crinkleGen()),
  'mesh' => Recipe(meshGen()),
  'pointelle' => Recipe(pointelleGen()),
  'foam' => Recipe(foamGen()),
  'webbing' => Recipe(webbingGen()),
  'plastic' => Recipe(plasticGen()),
  _ => Recipe(brushedGen()),
};

/// Woven colour (houndstooth, plaid): warp and weft follow the sett and a
/// 2/2 twill decides which shows. [t32] = thread width in px at 32 px.
int weaveAt(
  int x,
  int y,
  int n,
  List<int> pal,
  List<(int, int)> sett,
  int t32,
) {
  final th = math.max(1, (t32 * n / 32).round());
  final tx = x ~/ th, ty = y ~/ th, total = n ~/ th;
  int at(int t) {
    final f = (t % total) / total * 32;
    var acc = 0;
    for (final (c, w) in sett) {
      acc += w;
      if (f < acc) return pal[c];
    }
    return pal[sett.last.$1];
  }

  // Width (in threads) of the band a thread sits in: narrow bands (1-2
  // threads) are drawn solid so thin plaid lines stay continuous.
  int run(int t) {
    final col = at(t);
    var a = 0, b = 0;
    while (a < total && at(t - a - 1) == col) {
      a++;
    }
    while (b < total && at(t + b + 1) == col) {
      b++;
    }
    return a + b + 1;
  }

  final warp = at(tx), weft = at(ty);
  var up = ((tx - ty) % 4 + 4) % 4 < 2;
  if (warp != weft) {
    if (run(tx) <= 2) {
      up = true;
    } else if (run(ty) <= 2) {
      up = false;
    }
  }
  var c = up ? warp : weft;
  // The thread that shows on top is a touch lighter; a little yarn noise.
  c = mulC(c, (up ? 1.06 : 0.94) + (_h(x, y, 7) - 0.5) * 0.06);
  return c;
}

/// B: a redrawn tile (flat 5-colour at ≤64 px, smooth above).
Pic renderRecipe(Fabric f, int n) {
  final out = Pic(n, n);
  final smooth = n > 64;
  final s = f.spec;
  if (s.sett != null && s.pal != null) {
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        out.px[y * n + x] = weaveAt(x, y, n, s.pal!, s.sett!, s.thread);
      }
    }
    return out;
  }
  if (s.kind == 'houndstooth') {
    final pal = [f.ramp[0], f.ramp[4]];
    final sett = [for (var i = 0; i < 8; i++) (i.isEven ? 0 : 1, 4)];
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        out.px[y * n + x] = weaveAt(x, y, n, pal, sett, 1);
      }
    }
    return out;
  }
  final rec = recipeFor(s.kind);
  final ink = rec.ink ?? (rec.light ? f.ramp[4] : mulC(f.ramp[0], 0.45));
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final u = (x + 0.5) / n, v = (y + 0.5) / n;
      final t = rec.gen(u, v, n);
      if (t < 0) {
        out.px[y * n + x] = 0;
        continue;
      }
      var c = smooth ? rampAt(f.ramp, t) : rampSnap(f.ramp, t);
      final cv = rec.cover?.call(u, v, n) ?? 0;
      if (cv > 0.01) {
        final inked = rec.light ? ink : mulC(ink, 0.75 + 0.5 * t);
        c = smooth ? lerpC(c, inked, cv) : (cv > 0.5 ? inked : c);
      }
      out.px[y * n + x] = c;
    }
  }
  return out;
}

// -------------------------------------------------------------- colourways

class Colourway {
  const Colourway(this.name, this.hue, this.dark, this.mid, this.light);
  final String name;

  /// Hue rotation for already-coloured fabrics.
  final double hue;

  /// Gradient for grey/black ones.
  final int dark, mid, light;
}

const colourways = <Colourway>[
  Colourway('rust', 20, 0xFF2E120E, 0xFF96482A, 0xFFECAA7C),
  Colourway('sea', 165, 0xFF0A2228, 0xFF247074, 0xFFA0D6C8),
  Colourway('plum', 285, 0xFF24102E, 0xFF70347C, 0xFFD6A0DC),
];

double _saturation(Pic p) {
  var s = 0.0;
  for (final c in p.px) {
    final mx = math.max(rOf(c), math.max(gOf(c), bOf(c)));
    final mn = math.min(rOf(c), math.min(gOf(c), bOf(c)));
    s += mx == 0 ? 0 : (mx - mn) / mx;
  }
  return s / p.px.length;
}

int _hueRotate(int c, double deg) {
  final a = deg * math.pi / 180, cs = math.cos(a), sn = math.sin(a);
  final r = rOf(c).toDouble(), g = gOf(c).toDouble(), b = bOf(c).toDouble();
  return rgbD(
    r * (0.213 + cs * 0.787 - sn * 0.213) +
        g * (0.715 - cs * 0.715 - sn * 0.715) +
        b * (0.072 - cs * 0.072 + sn * 0.928),
    r * (0.213 - cs * 0.213 + sn * 0.143) +
        g * (0.715 + cs * 0.285 + sn * 0.140) +
        b * (0.072 - cs * 0.072 - sn * 0.283),
    r * (0.213 - cs * 0.213 - sn * 0.787) +
        g * (0.715 - cs * 0.715 + sn * 0.715) +
        b * (0.072 + cs * 0.928 + sn * 0.072),
  );
}

/// The same structure in another colour: coloured fabrics rotate hue;
/// grey/black ones are mapped through the colourway's gradient (stretched,
/// so black fabric still shows its weave). Alpha (holes) is kept.
Pic recolor(Pic p, Colourway cw) {
  final out = Pic(p.width, p.height);
  final coloured = _saturation(p) > 0.17;
  final ls = [
    for (final c in p.px)
      if ((c >> 24) != 0) lumaOf(c),
  ]..sort();
  final lo = ls.isEmpty ? 0.0 : ls[(ls.length * 0.02).floor()];
  final hi = ls.isEmpty
      ? 255.0
      : ls[(ls.length * 0.98).floor().clamp(0, ls.length - 1)];
  for (var i = 0; i < p.px.length; i++) {
    final c = p.px[i];
    if ((c >> 24) == 0) {
      continue;
    }
    if (coloured) {
      out.px[i] = _hueRotate(c, cw.hue);
    } else {
      final t = ((lumaOf(c) - lo) / math.max(1, hi - lo)).clamp(0.0, 1.0);
      out.px[i] = t < 0.5
          ? lerpC(cw.dark, cw.mid, t * 2)
          : lerpC(cw.mid, cw.light, (t - 0.5) * 2);
    }
  }
  return out;
}

// ---------------------------------------------------------------- collage

/// Detail of [tile] as a brightness multiplier (1 = average).
double detailOf(Pic tile, int x, int y, double mean) {
  final l = lumaOf(tile.px[y * tile.width + x]) / math.max(1, mean);
  return math.pow(l.clamp(0.4, 1.8), 0.85).toDouble();
}

/// Dashed stitch line helpers draw into [p] (modifies it).
void stitchRow(
  Pic p,
  int y,
  int colour, {
  int on = 2,
  int off = 1,
  int from = 0,
  int to = -1,
}) {
  final end = to < 0 ? p.width : to;
  for (var x = from; x < end; x++) {
    if ((x % (on + off)) < on) p.px[y * p.width + x] = colour;
  }
}

void stitchCol(
  Pic p,
  int x,
  int colour, {
  int on = 2,
  int off = 1,
  int from = 0,
  int to = -1,
}) {
  final end = to < 0 ? p.height : to;
  for (var y = from; y < end; y++) {
    if ((y % (on + off)) < on) p.px[y * p.width + x] = colour;
  }
}

/// Every collage recipe: name, the fabrics it needs, and how to build it
/// from [tile] (a fabric's tile at the wanted size) and [ramp].
class Collage {
  const Collage(this.name, this.needs, this.note, this.build);
  final String name, note;
  final List<String> needs;
  final Pic Function(
    int n,
    Pic Function(String) tile,
    List<int> Function(String) ramp,
  )
  build;
}

Pic _copy(Pic p) => Pic(p.width, p.height, Uint32List.fromList(p.px));

final collages = <Collage>[
  Collage(
    'tartan_twill',
    ['flannel_plaid', 'twill_black'],
    'Flannel with black-twill bands: a checked cloth where the bands are '
        'a different weave.',
    (n, tile, ramp) {
      final fl = tile('flannel_plaid'), tw = tile('twill_black');
      final out = Pic(n, n);
      final bw = n ~/ 5, off = n ~/ 8;
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final hy = (y + off) % (n ~/ 2) < bw, vx = (x + off) % (n ~/ 2) < bw;
          final a = fl.px[y * n + x], b = tw.px[y * n + x];
          out.px[y * n + x] = hy && vx
              ? mulC(b, 0.8)
              : (hy || vx ? lerpC(a, b, 0.62) : a);
        }
      }
      return out;
    },
  ),
  Collage(
    'splatter_on_heather',
    ['heather_knit_stripe'],
    'Our own ink splatter printed over the heather knit; the knit shows '
        'through the ink.',
    (n, tile, ramp) {
      final k = tile('heather_knit_stripe');
      final cover = splatterCover(seed: 9, count: 40);
      final m = _meanLuma(k);
      final out = _copy(k);
      final ink = mulC(ramp('heather_knit_stripe')[0], 0.35);
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          if (cover((x + 0.5) / n, (y + 0.5) / n, n) > 0.5) {
            out.px[y * n + x] = mulC(ink, 0.8 + 0.5 * detailOf(k, x, y, m));
          }
        }
      }
      return out;
    },
  ),
  Collage(
    'houndstooth_patch',
    ['twill_black', 'houndstooth_patch'],
    'A houndstooth patch with a stitched edge on black twill.',
    (n, tile, ramp) {
      final tw = _copy(tile('twill_black')), hs = tile('houndstooth_patch');
      final x0 = n * 5 ~/ 32,
          x1 = n * 27 ~/ 32,
          y0 = n * 8 ~/ 32,
          y1 = n * 24 ~/ 32;
      final thread = ramp('twill_black')[4];
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          tw.px[y * n + x] = hs.px[y * n + x];
        }
      }
      final s = math.max(1, n ~/ 32);
      for (var k = 0; k < s; k++) {
        stitchRow(
          tw,
          y0 + s + k,
          thread,
          on: 2 * s,
          off: s,
          from: x0 + s,
          to: x1 - s,
        );
        stitchRow(
          tw,
          y1 - 2 * s + k,
          thread,
          on: 2 * s,
          off: s,
          from: x0 + s,
          to: x1 - s,
        );
        stitchCol(
          tw,
          x0 + s + k,
          thread,
          on: 2 * s,
          off: s,
          from: y0 + s,
          to: y1 - s,
        );
        stitchCol(
          tw,
          x1 - 2 * s + k,
          thread,
          on: 2 * s,
          off: s,
          from: y0 + s,
          to: y1 - s,
        );
      }
      for (var x = x0; x < x1; x++) {
        tw.px[(y0 - 1) * n + x] = mulC(tw.px[(y0 - 1) * n + x], 0.55);
        tw.px[y1 * n + x] = mulC(tw.px[y1 * n + x], 0.55);
      }
      return tw;
    },
  ),
  Collage(
    'sherpa_collar_nylon',
    ['sherpa_black', 'nylon_crinkle'],
    'Sherpa collar strip over a nylon body with a stitched seam.',
    (n, tile, ramp) {
      final sh = tile('sherpa_black'), ny = tile('nylon_crinkle');
      final out = Pic(n, n);
      final edge = n * 9 ~/ 32;
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          out.px[y * n + x] = y < edge ? sh.px[y * n + x] : ny.px[y * n + x];
        }
      }
      for (var x = 0; x < n; x++) {
        out.px[edge * n + x] = mulC(ny.px[edge * n + x], 0.45);
      }
      final s = math.max(1, n ~/ 32);
      stitchRow(out, edge + 2 * s, ramp('nylon_crinkle')[4], on: 2 * s, off: s);
      return out;
    },
  ),
  Collage(
    'denim_seam_panel',
    ['denim_black'],
    'Denim with a flat-felled seam and two rows of stitches (trouser side).',
    (n, tile, ramp) {
      final d = _copy(tile('denim_black'));
      final cx = n ~/ 2, s = math.max(1, n ~/ 32);
      final thread = lerpC(ramp('denim_black')[4], 0xFFC8A05A, 0.5);
      for (var y = 0; y < n; y++) {
        for (var k = -s; k < s; k++) {
          final i = y * n + cx + k;
          d.px[i] = k < 0 ? mulC(d.px[i], 1.18) : mulC(d.px[i], 0.7);
        }
      }
      for (var k = 0; k < s; k++) {
        stitchCol(d, cx - 3 * s + k, thread, on: 2 * s, off: s);
        stitchCol(d, cx + 3 * s - k, thread, on: 2 * s, off: s);
      }
      return d;
    },
  ),
  Collage(
    'coverstitch_panel',
    ['twill_grey_smooth'],
    'Grey twill with a sportswear coverstitch seam: two parallel rows with '
        'a zigzag between.',
    (n, tile, ramp) {
      final d = _copy(tile('twill_grey_smooth'));
      final y0 = n ~/ 2, s = math.max(1, n ~/ 32);
      final thread = lerpC(ramp('twill_grey_smooth')[4], 0xFFFFFFFF, 0.25);
      for (var x = 0; x < n; x++) {
        for (var k = 0; k < s; k++) {
          d.px[(y0 - 2 * s + k) * n + x] = thread;
          d.px[(y0 + 2 * s + k) * n + x] = thread;
          if ((x ~/ s) % 2 == 0) {
            d.px[(y0 - s + k) * n + x] = mulC(thread, 0.8);
          } else {
            d.px[(y0 + s + k) * n + x] = mulC(thread, 0.8);
          }
        }
      }
      return d;
    },
  ),
  Collage(
    'track_stripe',
    ['taffeta_smooth', 'webbing_black'],
    'Nylon taffeta with a webbing stripe down the leg and edge stitching.',
    (n, tile, ramp) {
      final t = _copy(tile('taffeta_smooth')), w = tile('webbing_black');
      final x0 = n * 13 ~/ 32, x1 = n * 19 ~/ 32, s = math.max(1, n ~/ 32);
      for (var y = 0; y < n; y++) {
        for (var x = x0; x < x1; x++) {
          t.px[y * n + x] = w.px[y * n + x];
        }
      }
      final th = ramp('taffeta_smooth')[4];
      for (var k = 0; k < s; k++) {
        stitchCol(t, x0 - s + k, th, on: 2 * s, off: s);
        stitchCol(t, x1 + k, th, on: 2 * s, off: s);
      }
      return t;
    },
  ),
  Collage(
    'sparkle_jersey',
    ['jersey_dark_a'],
    'Dark jersey with our own four-point sparkles (instead of copying a '
        'maker\'s asterisk print).',
    (n, tile, ramp) {
      final j = _copy(tile('jersey_dark_a'));
      final c = sparkleCover(), m = _meanLuma(j);
      const ink = 0xFFD8D6DC;
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          if (c((x + 0.5) / n, (y + 0.5) / n, n) > 0.5) {
            j.px[y * n + x] = mulC(ink, 0.8 + 0.3 * detailOf(j, x, y, m));
          }
        }
      }
      return j;
    },
  ),
  Collage(
    'sport_chevron_mesh',
    ['mesh_white'],
    'Our own chevron colour-blocking (yellow, black, white) over sports '
        'mesh, instead of the original print.',
    (n, tile, ramp) {
      final m = tile('mesh_white'), mean = _meanLuma(m);
      final out = Pic(n, n);
      const yellow = 0xFFE8C42A, black = 0xFF1C1C20, white = 0xFFE4E4E8;
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final u = (x + 0.5) / n, v = (y + 0.5) / n;
          final zig = (_fr(u * 2) - 0.5).abs() * 2;
          final t = _fr(v * 2 + zig * 0.5);
          final base = t < 0.4 ? yellow : (t < 0.52 ? black : white);
          out.px[y * n + x] = mulC(base, 0.55 + 0.45 * detailOf(m, x, y, mean));
        }
      }
      return out;
    },
  ),
  Collage(
    'sneaker_foam_dash',
    ['foam_teal'],
    'Teal open-cell foam (shoe lining) with our own white dash marks.',
    (n, tile, ramp) {
      final f = _copy(tile('foam_teal'));
      final s = math.max(1, n ~/ 32);
      for (final (cx, cy) in [(8, 9), (22, 15), (12, 25)]) {
        for (var k = -4; k <= 4; k++) {
          for (var w = 0; w < s; w++) {
            final x = (cx * s + k * s + w).clamp(0, n - 1);
            final y = (cy * s + (k * 1.4).round() * s ~/ 2).clamp(0, n - 1);
            f.px[y * n + x] = 0xFFEFEFE6;
            f.px[((y + 1) % n) * n + x] = 0xFFB4B4AC;
          }
        }
      }
      return f;
    },
  ),
];
