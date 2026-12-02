import 'dart:math' as math;
import 'dart:typed_data';

import 'era.dart';
import 'head.dart';
import 'paint.dart' show mix, shade;
import 'spec.dart';

int _lum(int c) =>
    (((c >> 16) & 255) * 3 + ((c >> 8) & 255) * 6 + (c & 255)) ~/ 10;

double _g(double v, double c, double s) =>
    math.exp(-(v - c) * (v - c) / (s * s));

/// Paints into the face part of a head texture in head coordinates: x in
/// head heights from the middle (+ the character's left, the picture's
/// right), f from 0 (chin) to 1 (crown).
class FaceCanvas {
  FaceCanvas(this.px, this.size, this.half);

  /// ARGB pixels, [size] square; the face fills the left three quarters.
  final Uint32List px;
  final int size;

  /// Half the face picture's width, head heights.
  final double half;

  double get _w => size * HeadTex.faceU;

  /// One texel of the picture, in head heights.
  double get texel => 1 / size;

  /// Changes every pixel in the box by [fn] (x, f, the current colour).
  void paint(
    double x0,
    double f0,
    double x1,
    double f1,
    int Function(double x, double f, int c) fn,
  ) {
    final l = ((0.5 + math.min(x0, x1) / half * 0.5) * _w).floor().clamp(
      0,
      _w.round() - 1,
    );
    final r = ((0.5 + math.max(x0, x1) / half * 0.5) * _w).ceil().clamp(
      0,
      _w.round() - 1,
    );
    final t = ((1 - math.max(f0, f1)) * size).floor().clamp(0, size - 1);
    final b = ((1 - math.min(f0, f1)) * size).ceil().clamp(0, size - 1);
    for (var y = t; y <= b; y++) {
      final f = 1 - (y + 0.5) / size;
      for (var x = l; x <= r; x++) {
        final xx = ((x + 0.5) / _w - 0.5) * 2 * half;
        final i = y * size + x;
        px[i] = fn(xx, f, px[i]);
      }
    }
  }

  void all(int Function(double x, double f, int c) fn) =>
      paint(-half, 0, half, 1, fn);

  /// A filled ellipse.
  void ellipse(double cx, double cf, double rx, double rf, int color) {
    paint(cx - rx, cf - rf, cx + rx, cf + rf, (x, f, c) {
      final dx = (x - cx) / rx, df = (f - cf) / rf;
      return dx * dx + df * df <= 1 ? color : c;
    });
  }

  /// A line through [pts] (x, f, width), its width changing along it.
  void stroke(List<(double, double, double)> pts, int color) {
    var x0 = 9.0, x1 = -9.0, f0 = 9.0, f1 = -9.0, wm = 0.0;
    for (final (x, f, w) in pts) {
      x0 = math.min(x0, x);
      x1 = math.max(x1, x);
      f0 = math.min(f0, f);
      f1 = math.max(f1, f);
      wm = math.max(wm, w);
    }
    paint(x0 - wm, f0 - wm, x1 + wm, f1 + wm, (x, f, c) {
      for (var i = 0; i + 1 < pts.length; i++) {
        final (ax, af, aw) = pts[i];
        final (bx, bf, bw) = pts[i + 1];
        final dx = bx - ax, df = bf - af;
        final l2 = dx * dx + df * df;
        final t = l2 == 0
            ? 0.0
            : (((x - ax) * dx + (f - af) * df) / l2).clamp(0.0, 1.0);
        final qx = ax + dx * t - x, qf = af + df * t - f;
        final w = (aw + (bw - aw) * t) / 2;
        if (qx * qx + qf * qf <= w * w) return color;
      }
      return c;
    });
  }
}

/// The face's shading and skin (no features): the same for every
/// expression. [f] pixels square.
void paintSkin(
  FaceCanvas p,
  CharacterSpec spec,
  HeadShape shape,
  EraStyle era,
) {
  final skin = spec.skin;
  final fem = spec.body.shape;
  final crunchy = era.detail == 0;
  final dark = mix(shade(skin, 0.52), 0xFF5A2030, 0.18);
  final lite = mix(skin, 0xFFFFF2E0, 0.55);
  final blush = mix(skin, 0xFFE05A60, 0.6);
  p.all((x, f, c) {
    final ax = x.abs();
    final (hw, _, _, _, _) = shape.at(f);
    final edge = (ax / math.max(0.05, hw)).clamp(0.0, 1.2);
    // Shadows: the sides of the face, eye sockets, beside and under the
    // nose, under the lip and the cheekbones, under the chin.
    var d =
        math.max(0.0, edge - 0.5) * 0.5 +
        0.3 * _g(f, 0.57, 0.05) * _g(ax, 0.14, 0.1) +
        (0.16 - 0.08 * fem) *
            _g(ax, 0.05, 0.022) *
            (f > 0.42 && f < 0.6 ? 1.0 : _g(f, f > 0.5 ? 0.6 : 0.42, 0.03)) +
        0.32 * _g(f, 0.384, 0.016) * _g(x, 0, 0.06) +
        0.2 * _g(f, 0.222, 0.022) * _g(x, 0, 0.075) +
        (0.09 - 0.07 * fem) * _g(f, 0.3, 0.07) * _g(ax, 0.3, 0.06) +
        (f < 0.1 ? 0.22 * (1 - f / 0.1) : 0.0);
    // Light: forehead, down the nose and on its tip, cheekbones, chin.
    var l =
        0.1 * _g(f, 0.72, 0.07) * _g(x, -0.03, 0.18) +
        0.16 * _g(x, 0, 0.016) * (f > 0.44 && f < 0.6 ? 1.0 : 0.0) +
        0.26 * _g(f, 0.438, 0.022) * _g(x, 0, 0.026) +
        0.12 * _g(f, 0.445, 0.04) * _g(ax, 0.22, 0.06) +
        0.1 * _g(f, 0.125, 0.035) * _g(x, 0, 0.055) +
        0.08 * _g(f, 0.345, 0.012) * _g(ax, 0.018, 0.01);
    if (crunchy) {
      d = (d * 5).round() / 5;
      l = (l * 5).round() / 5;
    }
    var out = mix(c, dark, d.clamp(0.0, 0.8));
    out = mix(out, lite, l.clamp(0.0, 0.6));
    final b = (0.1 + 0.16 * fem) * _g(f, 0.4, 0.05) * _g(ax, 0.215, 0.07);
    return mix(out, blush, b);
  });
}

/// Hair on the face, painted on the skin.
void paintFacialHair(
  FaceCanvas p,
  CharacterSpec spec,
  HeadShape shape,
  int seed,
) {
  final style = spec.facialHair;
  if (style == FacialHair.none) return;
  final hair = mix(spec.hairColor, 0xFF100C0A, 0.3);
  p.paint(-p.half, 0, p.half, 0.5, (x, f, c) {
    final ax = x.abs();
    final (hw, _, _, _, _) = shape.at(f);
    final edge = ax / math.max(0.05, hw);
    var a = 0.0;
    // Around the mouth and on the chin.
    final tash =
        f > 0.318 && f < 0.36 && ax < 0.13 - (0.36 - f) * 0.2 && ax > 0.008;
    final ring = ax > 0.105 && ax < 0.14 && f > 0.2 && f < 0.335;
    final chin = f < 0.215 && f > 0.03 && ax < 0.14 - (0.215 - f) * 0.25;
    final soul = f > 0.215 && f < 0.25 && ax < 0.022;
    switch (style) {
      case FacialHair.goatee:
        if (tash || ring || chin || soul) a = 0.92;
      case FacialHair.moustache:
        if (tash) a = 0.92;
      case FacialHair.chinstrap:
        // A thin crisp band along the jaw, up to the ears.
        if (f < 0.47 && edge > 0.84 - (f < 0.14 ? (0.14 - f) * 6 : 0)) {
          a = 0.9;
        }
        if (f < 0.07) a = 0.9;
        if (soul) a = 0.9;
      case FacialHair.stubble:
        // A five o'clock shadow: soft-edged, a little grain.
        final jaw = ((0.4 - f) / 0.1).clamp(0.0, 1.0);
        final side = ((edge - 0.42) / 0.3).clamp(0.0, 1.0);
        final low = ((0.23 - f) / 0.06).clamp(0.0, 1.0);
        final lipArea = f > 0.262 && f < 0.318 && ax < 0.1;
        final top =
            0.85 * _g(f, 0.345, 0.022) * (ax < 0.12 ? 1.0 : _g(ax, 0.12, 0.03));
        final h =
            ((x * 2311).floor() * 7919 + (f * 2311).floor() * 104729 + seed) %
            11;
        a = lipArea
            ? 0.0
            : math.max(jaw * math.max(side, low), top) * (0.3 + h * 0.012);
      case FacialHair.none:
    }
    return a == 0 ? c : mix(c, hair, a);
  });
}

/// The features of a human face wearing [e], painted over the skin.
void paintFeatures(
  FaceCanvas p,
  CharacterSpec spec,
  HeadShape shape,
  Expression e,
  EraStyle era,
) {
  final skin = spec.skin;
  final fem = spec.body.shape;
  final lady = fem > 0.5;
  final fine = era.detail >= 2;
  // Low resolutions get bigger eyes and thicker lines.
  final tx = 1 / era.faceSize;
  final big = fine ? 1.0 : 1.14;
  double wmin(double w, [double texels = 1]) => math.max(w, tx * texels);
  final deep = _lum(skin) < 100;
  final line = deep ? 0xFF0C0706 : 0xFF24130F;
  final brow = mix(
    spec.hairColor,
    0xFF160E0C,
    _lum(spec.hairColor) > 90 ? 0.55 : 0.3,
  );
  const white = 0xFFF7F4EE;
  final ew = 0.079 * big * (1 + 0.05 * fem);
  final eh = 0.037 * big * (1 + 0.14 * fem);
  const ey = 0.548;
  final ex = (0.162 - 0.006 * fem) * (fine ? 1 : 1.02);
  final tilt = 0.008 + 0.014 * fem;
  final (open, low) = switch (e) {
    Expression.shout => (1.18, 0.62),
    Expression.cool => (0.58, 0.5),
    Expression.smile => (0.92, 0.26),
    _ => (1.0, 0.55),
  };

  for (final side in [-1.0, 1.0]) {
    final cx = side * ex;
    double yc(double t) => ey + tilt * t;
    double upper(double t, [double o = 1]) =>
        yc(t) + eh * o * math.pow(math.max(0, 1 - t * t), 0.7) * (1 - 0.12 * t);
    double lower(double t) =>
        yc(t) - eh * low * math.pow(math.max(0, 1 - t * t), 0.85);
    double xt(double t) => cx + side * t * ew;
    // The lid's crease, and for women a soft shadow on the lid.
    if (fine || lady) {
      final shadowC = mix(
        skin,
        spec.lips != 0 ? shade(spec.lips, 0.5) : 0xFF3A2030,
        0.5,
      );
      if (lady) {
        p.paint(cx - ew * 1.4, ey - eh, cx + ew * 1.4, ey + eh * 2.6, (
          x,
          f,
          c,
        ) {
          final t = (x - cx) * side / ew;
          if (t.abs() > 1.25) return c;
          final u = upper(t.clamp(-1.0, 1.0), math.max(open, 1.0));
          final d = (f - u) / (eh * 1.1);
          if (d < 0 || d > 1) return c;
          return mix(c, shadowC, 0.6 * (1 - d) * (0.6 + 0.4 * (t + 1) / 2));
        });
      }
      p.stroke([
        for (var i = 0; i <= 8; i++)
          () {
            final t = -0.9 + 1.85 * i / 8;
            return (
              xt(t),
              upper(t, math.max(open, 1.0) * 1.18) + eh * 0.34,
              wmin(0.006, 0.6),
            );
          }(),
      ], shade(skin, deep ? 0.6 : 0.7));
    }
    // Brows: thick at the nose, tapering out; their slant carries the mood.
    final bh = ey + eh + (lady ? 0.062 : 0.05);
    final up = side > 0 && e == Expression.cool ? 0.016 : 0.0;
    final (bi, bm, bo) = switch (e) {
      Expression.shout => (-0.026, 0.012, 0.018),
      Expression.cool => (-0.02 + up * 0.4, 0.0 + up, 0.0 + up * 0.7),
      Expression.smile => (0.01, 0.026, 0.008),
      _ => lady ? (0.0, 0.016, 0.002) : (-0.01, 0.008, 0.002),
    };
    final bw = (lady ? 0.02 : 0.028) * (fine ? 1 : 1.15);
    p.stroke([
      (xt(-1.02), bh + bi - 0.004, wmin(bw * 0.8, 1.2)),
      (xt(-0.7), bh + bi + 0.004, wmin(bw, 1.5)),
      (xt(0.25), bh + bm, wmin(bw * 0.82, 1.3)),
      (xt(1.2), bh + bo - 0.012, wmin(bw * 0.22, 0.8)),
    ], brow);

    if (e == Expression.blink) {
      // Shut: the lash line curves down, lashes below it.
      final pts = [
        for (var i = 0; i <= 8; i++)
          () {
            final t = -1 + 2 * i / 8;
            return (
              xt(t),
              yc(t) - eh * 0.3 * (1 - t * t),
              wmin(lady ? 0.016 : 0.011, 1.2),
            );
          }(),
      ];
      p.stroke(pts, line);
      if (lady) {
        for (final t in const [0.3, 0.65, 1.0]) {
          p.stroke([
            (xt(t), yc(t) - eh * 0.3 * (1 - t * t), wmin(0.009)),
            (
              xt(t + 0.22),
              yc(t) - eh * 0.3 * (1 - t * t) - 0.02,
              wmin(0.003, 0.6),
            ),
          ], line);
        }
      }
      continue;
    }
    // The eye: white, iris, pupil, two highlights, the lid's shadow.
    final ir = math.max(eh * 0.98, 0.031 * big);
    final ix = cx - side * 0.004,
        iy = ey + (e == Expression.shout ? 0.0 : 0.004);
    final iris = spec.eyeColor;
    final irisLight = mix(iris, 0xFFFFD8A8, 0.34);
    final irisRim = shade(iris, 0.42);
    p.paint(cx - ew * 1.05, ey - eh * 1.3, cx + ew * 1.05, ey + eh * 1.6, (
      x,
      f,
      c,
    ) {
      final t = (x - cx) * side / ew;
      if (t.abs() >= 1) return c;
      final u = upper(t, open), l = lower(t);
      if (f > u || f < l) return c;
      var out = white;
      final dx = x - ix, df = f - iy;
      final r = math.sqrt(dx * dx + df * df) / ir;
      if (r < 1) {
        if (r > 0.84) {
          out = irisRim;
        } else if (r < 0.42) {
          out = 0xFF080506;
        } else {
          // Lighter in the lower half, the way light pools in an iris.
          final k = ((-df / ir) * 0.7 + 0.35).clamp(0.0, 1.0);
          out = mix(iris, irisLight, k);
        }
        final hx = dx + ir * 0.34, hf = df - ir * 0.36;
        if (hx * hx + hf * hf < ir * ir * (fine ? 0.075 : 0.11)) {
          out = 0xFFFFFFFF;
        }
        final gx = dx - ir * 0.36, gf = df + ir * 0.34;
        if (fine && gx * gx + gf * gf < ir * ir * 0.018) out = 0xFFE8ECF4;
      }
      // The upper lid shades the top of the eye.
      final sh = ((f - (u - eh * 0.42)) / (eh * 0.42)).clamp(0.0, 1.0);
      return mix(out, 0xFF1A1420, sh * 0.42);
    });
    // The lash line along the upper lid, heavier towards the outside.
    final lw = (0.012 + (deep ? 0.008 : 0.005) * fem) * (fine ? 1 : 1.1);
    p.stroke([
      for (var i = 0; i <= 10; i++)
        () {
          final t = -1.02 + 2.06 * i / 10;
          final tc = t.clamp(-1.0, 1.0);
          return (
            xt(t),
            upper(tc, open) + lw * 0.3,
            wmin(lw * (0.62 + 0.38 * (t + 1) / 2), 1.2),
          );
        }(),
    ], line);
    if (lady) {
      // A wing at the outer corner and two lashes.
      p.stroke([
        (xt(0.9), upper(0.9, open) + lw * 0.3, wmin(lw, 1.2)),
        (xt(1.2), yc(1.2) + eh * 0.42, wmin(lw * 0.7, 1.0)),
        (xt(1.42), yc(1.42) + eh * 0.86, wmin(0.003, 0.5)),
      ], line);
      if (fine) {
        for (final t in const [0.42, 0.7]) {
          p.stroke([
            (xt(t), upper(t, open) + lw * 0.5, wmin(0.008)),
            (xt(t + 0.2), upper(t, open) + lw * 0.5 + 0.022, 0.003),
          ], line);
        }
      }
    }
    // Lower lid: only the outer half is drawn.
    p.stroke([
      for (var i = 0; i <= 5; i++)
        () {
          final t = -0.15 + 1.15 * i / 5;
          return (xt(t), lower(t) - 0.003, wmin(lady ? 0.006 : 0.005, 0.7));
        }(),
    ], mix(skin, line, lady ? 0.75 : 0.55));
  }

  // Nostrils and the crease round the wings.
  final nose = 1 - 0.14 * fem;
  for (final side in [-1.0, 1.0]) {
    p.ellipse(
      side * 0.033 * nose,
      0.403,
      wmin(0.016, 0.9) * nose,
      wmin(0.008, 0.6),
      mix(shade(skin, 0.4), 0xFF300C10, 0.3),
    );
    if (fine) {
      p.stroke([
        (side * 0.056 * nose, 0.44, 0.004),
        (side * 0.068 * nose, 0.418, 0.006),
        (side * 0.054 * nose, 0.398, 0.005),
      ], shade(skin, 0.72));
    }
  }

  // The mouth.
  final lip = spec.lips != 0
      ? spec.lips
      : (lady
            ? mix(skin, 0xFFB8304A, 0.5)
            : mix(shade(skin, 0.8), 0xFFA84848, 0.3));
  final lipUp = shade(lip, 0.82);
  final gloss = mix(lip, 0xFFFFFFFF, lady ? 0.5 : 0.28);
  final mline = mix(lip, 0xFF1C0608, 0.72);
  const my = 0.292;
  final wide = switch (e) {
    Expression.smile => 1.18,
    Expression.shout => 0.84,
    _ => 1.0,
  };
  final mw = (lady ? 0.092 : 0.102) * wide * (fine ? 1 : 1.08);
  final ul = (0.015 + 0.01 * fem) * (fine ? 1 : 1.15);
  final ll = (0.022 + 0.012 * fem) * (fine ? 1 : 1.15);
  // How far the corners lift (the left one alone for a smirk).
  double lift(double x) => switch (e) {
    Expression.smile => 0.022,
    Expression.cool => x > 0 ? 0.017 : -0.001,
    Expression.shout => -0.004,
    _ => 0.004,
  };
  final gap = switch (e) {
    Expression.smile => 0.024,
    Expression.shout => 0.088,
    _ => 0.0,
  };
  p.paint(-mw * 1.15, my - gap - ll - 0.02, mw * 1.15, my + ul + 0.045, (
    x,
    f,
    c,
  ) {
    final q = x / mw;
    if (q.abs() > 1.08) return c;
    final q2 = math.min(1.0, q * q);
    final mid = my + lift(x) * q2;
    final arch = math.pow(1 - q2, e == Expression.shout ? 0.45 : 0.7);
    // The opening (teeth or the dark of the mouth).
    final top = mid + (e == Expression.shout ? 0.012 * arch : 0.0);
    final bot = mid - gap * arch;
    final bow = math.pow(1 - q2, 0.6) * (1 - 0.3 * _g(x, 0, 0.02));
    final lipTop = top + ul * bow;
    final lipBot = bot - ll * math.pow(1 - q2, 0.8);
    if (q.abs() >= 1) {
      // The corners: a dot of shadow.
      return (f - mid).abs() < wmin(0.005, 0.6) ? mix(c, mline, 0.8) : c;
    }
    if (f > lipTop || f < lipBot) return c;
    if (f > top) {
      return mix(lipUp, lip, ((f - top) / math.max(1e-6, lipTop - top)) * 0.4);
    }
    if (f >= bot && gap > 0) {
      if (e == Expression.smile) {
        // Teeth, shaded into the corners.
        final edge = f - bot < wmin(0.004, 0.5) ? 0.5 : 0.0;
        return mix(0xFFFAF7F0, 0xFF5A3038, q2 * q2 * 0.6 + edge * 0.5);
      }
      // Shouting: teeth along the top, the tongue below.
      if (f > top - 0.02 * arch - 0.004 && q.abs() < 0.86) return 0xFFF6F2EA;
      final tx2 = x / (mw * 0.62), tf = (f - bot) / (gap * 0.42);
      if (tx2 * tx2 + (tf - 0.35) * (tf - 0.35) < 1 && tf < 1.2) {
        return mix(0xFFC8505E, 0xFF7A2030, (tf * 0.5).clamp(0.0, 1.0));
      }
      return 0xFF2A0609;
    }
    // Lower lip, a highlight on it.
    final h = _g(x, -0.016, 0.03) * _g(f, bot - ll * 0.42, ll * 0.24);
    return mix(lip, gloss, h * 0.9);
  });
  if (gap == 0) {
    p.stroke([
      for (var i = 0; i <= 10; i++)
        () {
          final x = -mw * 1.04 + 2.08 * mw * i / 10;
          final q2 = math.min(1.0, x * x / (mw * mw));
          return (x, my + lift(x) * q2, wmin(0.0085 * (1 - 0.45 * q2), 0.9));
        }(),
    ], mline);
  }
  if (fine) {
    // The philtrum.
    for (final side in [-1.0, 1.0]) {
      p.stroke([
        (side * 0.011, 0.384, 0.004),
        (side * 0.017, my + ul * 0.75 + (gap > 0.05 ? 0.012 : 0), 0.004),
      ], shade(skin, 0.86));
    }
  }
}
