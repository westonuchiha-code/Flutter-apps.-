// Metal Lab: photo textures of metal -> tiny PS1 tiles and a shine ramp,
// shown on tiny hardware (button, buckle, zip pull, rivet, chain, medallion).
// Pure Dart.
import 'dart:math' as math;
import 'dart:typed_data';

import 'fabric_lab.dart';
import 'formats.dart';
import 'pic.dart';

/// How the grain of a metal is redrawn.
enum Grain { brushed, polished, pitted, cast }

class MetalSpec {
  const MetalSpec(
    this.name,
    this.file,
    this.grain, {
    this.shine = 1.3,
    this.sat = 1,
    this.bright = 1,
    this.hue = 0,
    this.note = '',
  });

  final String name, file, note;
  final Grain grain;

  /// Contrast of the shine ramp around its middle (chrome is high).
  final double shine;
  final double sat, bright, hue;
}

/// The owner's metal photos (see the Fabric Lab report) and how to use them.
const metalSpecs = <MetalSpec>[
  MetalSpec(
    'gold',
    'pk_Brass_BaseColor.png',
    Grain.polished,
    shine: 1.5,
    sat: 1.3,
    bright: 1.15,
    hue: 12,
    note: 'no gold photo: brass photo pushed warmer and brighter',
  ),
  MetalSpec(
    'silver_chrome',
    'wd_steel.png',
    Grain.polished,
    shine: 2.1,
    sat: 0.6,
  ),
  MetalSpec(
    'brass',
    'i7_brass.png',
    Grain.brushed,
    shine: 1.05,
    sat: 1.25,
    bright: 1.35,
    hue: 7,
  ),
  MetalSpec('copper', 'm48_copper.png', Grain.cast, shine: 1.4, sat: 1.1),
  MetalSpec(
    'gunmetal',
    'g131_polemetal.png',
    Grain.cast,
    shine: 1.9,
    bright: 1.1,
    note: 'black oxide: dark ramp with a cool highlight',
  ),
  MetalSpec(
    'brushed_steel',
    'pk_BrushedSteel_BaseColor.png',
    Grain.brushed,
    shine: 1.8,
  ),
  MetalSpec(
    'tarnished_brass',
    'g132_metal_pitted.png',
    Grain.pitted,
    shine: 1.25,
    note: 'aged: pitted, dark in the hollows',
  ),
  MetalSpec(
    'rusty_chrome',
    'pk_ChromeRusty_BaseColor.png',
    Grain.pitted,
    shine: 1.5,
    note: 'aged chrome with rust flecks',
  ),
  MetalSpec('zinc', 'b85_zinc.png', Grain.cast, shine: 1.4),
];

/// A metal ready to use: the tone ramp and the photo master.
class Metal {
  Metal(this.spec, this.master, this.ramp);

  final MetalSpec spec;
  final Pic master;

  /// Six colours: shadow, dark, mid, light, bright, specular highlight.
  final List<int> ramp;
  String get name => spec.name;

  static Metal build(Pic texture, MetalSpec spec) {
    // The whole texture, shrunk to a 256² master (they all tile).
    final master = resizeTile(texture, 256, 256);
    final ls = <(double, int)>[for (final c in master.px) (lumaOf(c), c)]
      ..sort((a, b) => a.$1.compareTo(b.$1));
    int mean(double lo, double hi) {
      final a = (ls.length * lo).floor(),
          b = math.max(a + 1, (ls.length * hi).floor());
      var r = 0, g = 0, bl = 0;
      for (var i = a; i < b; i++) {
        r += rOf(ls[i].$2);
        g += gOf(ls[i].$2);
        bl += bOf(ls[i].$2);
      }
      final n = b - a;
      return rgb(r ~/ n, g ~/ n, bl ~/ n);
    }

    var r = [
      mean(0, 0.06),
      mean(0.06, 0.28),
      mean(0.28, 0.58),
      mean(0.58, 0.84),
      mean(0.84, 0.97),
      mean(0.97, 1),
    ];
    // Shine: spread around the middle, then adjust colour.
    final mid = r[2];
    r = [
      for (var i = 0; i < 6; i++)
        _adjust(lerpC(mid, r[i], spec.shine), spec.sat, spec.bright, spec.hue),
    ];
    // Reflective metals need dark reflections to read as shiny.
    final deep = spec.shine >= 1.8 ? 0.55 : 0.8;
    r[0] = mulC(r[0], deep);
    r[1] = mulC(r[1], 0.5 + deep / 2);
    // The top step is a specular glint: pulled toward white.
    r[5] = lerpC(r[4], 0xFFFFFFFF, 0.55);
    r[4] = lerpC(r[3], r[5], 0.45);
    return Metal(spec, master, r);
  }

  /// A photo tile at [n] (e.g. 8 or 16), stretched toward the ramp's range
  /// and held in [format] (4-bit CLUT by default).
  Pic direct(int n, {TexFormat? format = clut4ps1}) {
    var t = resizeTile(master, n, n);
    t = toneStretch(t, targetStd: 26, maxGain: 3);
    return format == null ? t : applyFormat(t, format);
  }

  /// A redrawn tile at [n]: grain pattern mapped through the ramp.
  Pic redraw(int n) {
    final out = Pic(n, n);
    final smooth = n > 32;
    final g = _grain(spec.grain, n);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final t = g((x + 0.5) / n, (y + 0.5) / n);
        out.px[y * n + x] = smooth ? rampAt(ramp, t) : rampSnap(ramp, t);
      }
    }
    return out;
  }
}

int _adjust(int c, double sat, double bright, double hue) {
  final l = lumaOf(c);
  var r = l + (rOf(c) - l) * sat,
      g = l + (gOf(c) - l) * sat,
      b = l + (bOf(c) - l) * sat;
  var o = rgbD(r * bright, g * bright, b * bright);
  if (hue != 0) {
    final a = hue * math.pi / 180, cs = math.cos(a), sn = math.sin(a);
    r = rOf(o).toDouble();
    g = gOf(o).toDouble();
    b = bOf(o).toDouble();
    o = rgbD(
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
  return o;
}

double _hs(int x, int y, int s) {
  var h = x * 374761393 + y * 668265263 + s * 2147483647;
  h = (h ^ (h >> 13)) * 1274126177;
  h = h ^ (h >> 16);
  return (h & 0xFFFF) / 65536.0;
}

/// Grain value 0..1 (0 = ramp shadow, ~.75 = bright, >1 clamps to the glint).
double Function(double u, double v) _grain(Grain g, int n) {
  final rows = math.max(4, n ~/ 2);
  switch (g) {
    case Grain.brushed:
      // Horizontal streaks: each row has its own brightness; short breaks.
      return (u, v) {
        final y = (v * n).floor(), x = (u * n).floor();
        var t = 0.5 + (_hs(y % rows, 0, 3) - 0.5) * 0.34;
        t += (_hs(x ~/ 3, y, 4) - 0.5) * 0.14;
        if (_hs(x, y, 5) > 0.965) t = 0.97;
        return t.clamp(0.0, 1.0);
      };
    case Grain.polished:
      // A soft diagonal sheen band plus rare glints.
      return (u, v) {
        final band = 0.5 + 0.28 * math.sin(2 * math.pi * (u + v) * 1);
        final x = (u * n).floor(), y = (v * n).floor();
        var t = band + (_hs(x, y, 6) - 0.5) * 0.14;
        if (_hs(x, y, 7) > 0.975) t = 0.98;
        return t.clamp(0.0, 1.0);
      };
    case Grain.pitted:
      return (u, v) {
        final x = (u * n).floor(), y = (v * n).floor();
        var t = 0.55 + (_hs(x, y, 8) - 0.5) * 0.35;
        final pit = _hs(x ~/ 2, y ~/ 2, 9);
        if (pit > 0.86) t = 0.12 + _hs(x, y, 10) * 0.1;
        if (_hs(x, y, 11) > 0.97) t = 0.95;
        return t.clamp(0.0, 1.0);
      };
    case Grain.cast:
      return (u, v) {
        final x = (u * n).floor(), y = (v * n).floor();
        var t = 0.52 + (_hs(x, y, 12) - 0.5) * 0.4;
        t += 0.12 * math.sin(2 * math.pi * (u * 2 + v));
        if (_hs(x, y, 13) > 0.975) t = 0.97;
        return t.clamp(0.0, 1.0);
      };
  }
}

// ----------------------------------------------------------------- hardware

/// Height at a point of a little piece of hardware; null = empty, below 0 =
/// a hole (dark). Coordinates are in tiny-texel units.
typedef Height = double? Function(double x, double y);

class Hardware {
  const Hardware(this.name, this.w, this.h, this.height);
  final String name;
  final double w, h;
  final Height height;
}

double _sm(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _roundRectD(
  double x,
  double y,
  double x0,
  double y0,
  double x1,
  double y1,
  double r,
) {
  final cx = (x0 + x1) / 2,
      cy = (y0 + y1) / 2,
      hx = (x1 - x0) / 2 - r,
      hy = (y1 - y0) / 2 - r;
  final dx = (x - cx).abs() - hx, dy = (y - cy).abs() - hy;
  final out = math.sqrt(
    math.max(dx, 0) * math.max(dx, 0) + math.max(dy, 0) * math.max(dy, 0),
  );
  return -(out + math.min(math.max(dx, dy), 0) - r); // positive inside
}

double _ellipseD(double x, double y, double cx, double cy, double a, double b) {
  final k = math.sqrt(math.pow((x - cx) / a, 2) + math.pow((y - cy) / b, 2));
  return (1 - k) * math.min(a, b);
}

double _bevel(double d, double w) => math.sin(_sm(0, w, d) * math.pi / 2);

final hardware = <Hardware>[
  Hardware('button', 12, 12, (x, y) {
    final dx = x - 6, dy = y - 6, r = math.sqrt(dx * dx + dy * dy);
    if (r > 5.8) return null;
    for (final (hx, hy) in [
      (-1.2, -1.2),
      (1.2, -1.2),
      (-1.2, 1.2),
      (1.2, 1.2),
    ]) {
      if ((dx - hx) * (dx - hx) + (dy - hy) * (dy - hy) < 0.5) return -1;
    }
    if (r > 4.2) {
      final t = (r - 4.2) / 1.6;
      return 0.4 + 0.55 * math.sin(math.pi * t.clamp(0.0, 1.0)) * (1 - 0.3 * t);
    }
    return 0.18 + 0.1 * (r / 4.2);
  }),
  Hardware('buckle', 20, 14, (x, y) {
    final out = _roundRectD(x, y, 0.3, 0.3, 19.7, 13.7, 2.4);
    if (out < 0) return null;
    final inner = -_roundRectD(x, y, 4, 3, 16, 11, 1.0);
    // prong bar
    final bar = _roundRectD(x, y, 4, 6.1, 13.5, 7.9, 0.9);
    if (inner < 0 && bar < 0) return null;
    if (bar >= 0) return 0.25 + 0.65 * _bevel(bar, 1.0);
    if (inner < 0) return null;
    return 0.1 + 0.8 * _bevel(math.min(out, inner), 1.8);
  }),
  Hardware('zip pull', 8, 16, (x, y) {
    final ring = _ellipseD(x, y, 4, 3.2, 2.9, 2.9);
    final ringHole = _ellipseD(x, y, 4, 3.2, 1.2, 1.2);
    final tab = _roundRectD(x, y, 1.4, 5.4, 6.6, 15.6, 2.0);
    final slot = _roundRectD(x, y, 3.0, 9.0, 5.0, 13.0, 1.0);
    final inRing = ring >= 0 && ringHole < 0;
    if (!inRing && tab < 0) return null;
    if (slot >= 0) return -1;
    final d = inRing ? ring : tab;
    return 0.15 +
        0.8 * _bevel(math.max(inRing ? ring : -9, tab), 1.5) * (d > -9 ? 1 : 0);
  }),
  Hardware('rivet', 8, 8, (x, y) {
    final dx = x - 4, dy = y - 4, r = math.sqrt(dx * dx + dy * dy);
    if (r > 3.9) return null;
    if (r > 2.7) return 0.12 + 0.12 * _sm(3.9, 2.7, r);
    return 0.3 + 0.7 * math.sqrt(math.max(0, 1 - math.pow(r / 2.7, 2)));
  }),
  Hardware('chain', 26, 10, (x, y) {
    double? link(double cx, double a, double b, double ia, double ib) {
      final o = _ellipseD(x, y, cx, 5, a, b);
      if (o < 0) return null;
      if (ia > 0) {
        final i = -_ellipseD(x, y, cx, 5, ia, ib);
        if (i < 0) return null;
        return 0.15 + 0.85 * _bevel(math.min(o, i), 1.3);
      }
      return 0.15 + 0.85 * _bevel(o, 1.5);
    }

    final l1 = link(5.5, 5.2, 3.9, 3.3, 1.9);
    final l3 = link(20.5, 5.2, 3.9, 3.3, 1.9);
    final mid = link(13, 5.4, 1.9, 0, 0);
    if (mid != null && (x > 6.5 && x < 19.5)) {
      // the middle link passes over link 1's right half and under link 3's left
      if (x < 12 && l1 != null && x < 5.5) return l1;
      return mid;
    }
    return l1 ?? l3 ?? mid;
  }),
  Hardware('medallion', 16, 16, (x, y) {
    final dx = x - 8, dy = y - 8, r = math.sqrt(dx * dx + dy * dy);
    if (r > 7.8) return null;
    var h = r > 6.2
        ? 0.45 + 0.5 * math.sin(math.pi * ((r - 6.2) / 1.6).clamp(0.0, 1.0))
        : 0.2;
    if (r <= 6.2) {
      final e =
          math.pow(dx.abs() / 4.6, 2 / 3) + math.pow(dy.abs() / 4.6, 2 / 3);
      h += 0.5 * (1 - _sm(0.55, 1.0, e.toDouble()));
    }
    return h;
  }),
];

/// Shades [piece] with [metal]'s ramp and grain [tile] at [scale]× its tiny
/// size. Scale 1 is flat 6-colour pixel art; bigger scales blend smoothly.
/// Empty pixels are transparent.
Pic shadeHardware(Hardware piece, Metal metal, Pic tile, {int scale = 1}) {
  final w = (piece.w * scale).ceil(), h = (piece.h * scale).ceil();
  final out = Pic(w, h);
  final e = 0.5;
  const lx = -0.45, ly = -0.55, lz = 0.7;
  final ll = math.sqrt(lx * lx + ly * ly + lz * lz);
  final hx = lx / ll, hy = ly / ll, hz = (lz / ll + 1);
  final hl = math.sqrt(hx * hx + hy * hy + hz * hz);
  for (var py = 0; py < h; py++) {
    for (var px = 0; px < w; px++) {
      final x = (px + 0.5) / scale, y = (py + 0.5) / scale;
      final ht = piece.height(x, y);
      if (ht == null) continue;
      if (ht < 0) {
        out.px[py * w + px] = mulC(metal.ramp[0], 0.45);
        continue;
      }
      double hAt(double xx, double yy) {
        final v = piece.height(xx, yy);
        return v == null ? 0 : math.max(0, v);
      }

      final gx = (hAt(x + e, y) - hAt(x - e, y)) / (2 * e) * 1.6;
      final gy = (hAt(x, y + e) - hAt(x, y - e)) / (2 * e) * 1.6;
      final nl = math.sqrt(gx * gx + gy * gy + 1);
      final nx = -gx / nl, ny = -gy / nl, nz = 1 / nl;
      final d = (nx * lx + ny * ly + nz * lz) / ll;
      var t = ((d - 0.05) / 0.95).clamp(0.0, 1.0) * 0.8; // 0..0.8 of the ramp
      final sp = math
          .pow(math.max(0, (nx * hx + ny * hy + nz * hz) / hl), 26)
          .toDouble();
      // Grain from the tile moves the tone a little (scratches, pits).
      final tx = ((x / piece.w) * tile.width).floor() % tile.width;
      final ty = ((y / piece.h) * tile.height).floor() % tile.height;
      final gv = lumaOf(tile.px[ty * tile.width + tx]);
      t += (gv - lumaOf(metal.ramp[2])) / 255 * 0.7;
      var c = scale == 1
          ? rampSnap(metal.ramp, t.clamp(0.0, 1.0) * 0.8)
          : rampAt(metal.ramp, t.clamp(0.0, 1.0) * 0.8);
      if (sp > (scale == 1 ? 0.5 : 0.25)) {
        c = scale == 1
            ? metal.ramp[5]
            : lerpC(c, metal.ramp[5], _sm(0.25, 0.8, sp));
      }
      out.px[py * w + px] = c;
    }
  }
  return out;
}

/// Convenience for tests and tools.
Uint32List metalRampColours(Metal m) => Uint32List.fromList(m.ramp);
