import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../layer.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;

/// `jacket_track_stripe`: a shiny 90s track top. A boxy blouson gathered
/// into an elastic hem at the hips, a ribbed stand collar, full zip,
/// raglan piping, ribbed cuffs, and down each sleeve a broad bar with a
/// narrow one beside it (an original stripe). Worn zipped it is a top of
/// its own; open, it is a shell over another top (see `layer.dart`).
TopFit _fit(BodyForm f) {
  final b = f.base, u = f.unit;
  final hemY = b.hipsY + 0.02 * u;
  final hip = f.hips, sh = f.shoulders;
  final hem = TorsoRing(
    hemY,
    math.max(hip.w * 1.22, b.legX + f.thighR),
    math.max(hip.front * 1.25, f.thighR * 1.1),
    math.max(hip.back * 1.25, f.thighR * 1.1),
    square: 0.45,
  );
  return (
    torso: [
      hem,
      // The body blouses out over the elastic.
      TorsoRing(
        hemY + 0.1 * u,
        hem.w * 1.1,
        hem.front * 1.12,
        hem.back * 1.12,
        square: 0.45,
      ),
      f.ring(f.y(3.1), ease: 1.38, add: 0.012),
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * 1.2,
        sh.front * 1.24,
        sh.back * 1.24,
      ),
      TorsoRing(
        b.neckY + 0.03 * u,
        b.neckR * 2.1,
        b.neckR * 2.0,
        b.neckR * 1.9,
      ),
      // The stand collar, up to the chin.
      TorsoRing(
        math.max(
          b.neckY + 0.085 * u,
          math.min(b.neckY + 0.13 * u, b.chinY + 0.005),
        ),
        b.neckR * 2.25,
        b.neckR * 2.1,
        b.neckR * 2.05,
      ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.75, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * 1.6),
      LimbRing(1, f.elbowR * 1.75),
      LimbRing(1.62, f.foreArmR * 1.9),
      LimbRing(_cuff, f.wristR * 1.8),
      LimbRing(_cuff + 0.02, f.wristR * 1.32),
      LimbRing(2, f.wristR * 1.24),
    ],
  );
}

/// Where the sleeve gathers into its cuff along the arm (2: the wrist).
const _cuff = 1.8;

/// Painting the body on either picture: the whole wrap on the torso
/// picture (zipped), or one half on the shell's (open). Places round the
/// body are given as [a], the part of the way round from the middle of
/// the front (0) to the middle of the back (0.5).
class _Lay {
  _Lay(this.p, this.half, this.row);
  final Painter p;
  final bool half;

  /// The picture's row for a height.
  final double Function(double y) row;

  double get _fx => Tex.torsoFront * p.w;

  /// Runs [draw] for each place the picture shows a side of the jacket,
  /// with where [a] is across it.
  void each(void Function(double Function(double a) x) draw) {
    if (half) return draw((a) => p.w * (1 - 2 * a));
    for (final o in [-p.w, 0.0, p.w]) {
      draw((a) => o + _fx + a * p.w);
      draw((a) => o + _fx - a * p.w);
    }
  }

  double _a(double x) {
    if (half) return (p.w - x) / (2 * p.w);
    final d = ((x - _fx) / p.w) % 1;
    return d > 0.5 ? 1 - d : d;
  }

  void band(
    double a0,
    double a1,
    double y0,
    double y1,
    int color, {
    double opacity = 1,
  }) => each((x) {
    final x0 = x(a0), x1 = x(a1);
    p.rect(math.min(x0, x1), y0, math.max(x0, x1), y1, color, opacity: opacity);
  });

  void line(
    double a0,
    double y0,
    double a1,
    double y1,
    int color, {
    double width = 1,
  }) => each((x) => p.line(x(a0), y0, x(a1), y1, color, width: width));

  void tint(
    double y0,
    double y1,
    int color,
    double Function(double a, double y) amount, {
    double max = 1,
    int levels = 4,
  }) => p.tint(
    0,
    y0,
    p.w,
    y1,
    color,
    (x, y) => amount(_a(x), y),
    max: max,
    levels: levels,
  );
}

/// The jacket's body from its collar ([rings].last) to its hem
/// ([rings].first).
void _body(_Lay l, FacetSpec s, List<TorsoRing> rings) {
  final c = s.palette, p = l.p;
  final hem = l.row(rings[0].y), blouse = l.row(rings[1].y);
  final chest = l.row(rings[2].y);
  final base = l.row(rings[4].y), top = l.row(rings[5].y);
  final light = mixColor(c.outer, _white, 0.5);
  final deep = mixColor(c.outerShade, c.line, 0.4);
  p.rect(0, top, p.w, hem, c.outer);
  // Shade down the sides; nylon catching the light on chest and back.
  l.tint(
    top,
    hem,
    c.outerShade,
    (a, y) => 1 - ((a - 0.25).abs() - 0.035) / 0.09,
    max: 0.9,
  );
  nylonSheen(p, base + 2, hem - 5, light, (x, y) {
    final a = l._a(x);
    return math.max(1 - (a - 0.115).abs() / 0.022, 1 - (a - 0.4).abs() / 0.03);
  });
  // Raglan seams, piped: from the collar to under the arms.
  l.line(0.065, base, 0.215, chest + 1.5, c.trim, width: 1.1);
  l.line(0.435, base, 0.285, chest + 1.5, c.trim, width: 1.1);
  l.line(0.075, base + 0.4, 0.225, chest + 2.2, c.outerShade);
  l.line(0.425, base + 0.4, 0.275, chest + 2.2, c.outerShade);
  // Pulled across from the arms; gathered into the elastic.
  l.line(0.2, chest + 3, 0.15, chest + 7, c.outerShade);
  l.line(0.3, chest + 3, 0.36, chest + 7, c.outerShade);
  for (final (a, len) in [
    (0.06, 4.0),
    (0.13, 6.5),
    (0.2, 4.5),
    (0.33, 6.0),
    (0.41, 4.0),
    (0.455, 6.5),
  ]) {
    l.line(a, hem - 4.5 - len, a, hem - 4.8, c.outerShade, width: 0.8);
  }
  l.tint(
    blouse - 1,
    hem - 4.5,
    c.outerShade,
    (a, y) => (y - blouse) / (hem - 4.5 - blouse),
    max: 0.45,
    levels: 2,
  );
  // Slanted welt pockets.
  l.line(0.105, blouse - 6, 0.15, blouse - 1, deep, width: 1.1);
  l.line(0.117, blouse - 6, 0.162, blouse - 1, light);
  // The elastic hem: ribbed, tipped with two lines.
  _rib(l, hem - 4.5, hem, c);
  // The stand collar, the same.
  _rib(l, top, base, c);
  p.rect(0, base, p.w, base + 0.7, c.outerShade);
  paintCast(p, base + 0.7, 2, c.outerShade, max: 0.5);
}

void _rib(_Lay l, double y0, double y1, FacetPalette c) {
  final p = l.p;
  p.rect(0, y0, p.w, y1, shadeColor(c.outer, 0.92));
  for (var x = 0.5; x < p.w; x += 2) {
    p.rect(x, y0, x + 1, y1, c.outerShade, opacity: 0.6);
  }
  final h = y1 - y0;
  p.rect(0, y0 + h * 0.2, p.w, y0 + h * 0.2 + 0.9, c.trim);
  p.rect(0, y0 + h * 0.55, p.w, y0 + h * 0.55 + 0.9, c.trim);
  l.tint(
    y0,
    y1,
    c.outerShade,
    (a, y) => 1 - ((a - 0.25).abs() - 0.03) / 0.08,
    max: 0.7,
  );
}

/// Zipped up: the whole jacket on the torso picture.
void _torso(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  // (The hem: the first ring with the seat's last one just under it.)
  var at = 0;
  for (var i = 1; i < s.torso.length && at == 0; i++) {
    if ((s.torso[i].y - s.torso[i - 1].y).abs() < 0.012) at = i;
  }
  final rings = s.torso.sublist(at);
  final hem = row(rings.first.y);
  paintSeatOf(p, s, hem + 1.8);
  final l = _Lay(p, false, row);
  _body(l, s, rings);
  // The zip: tape, teeth, and the pull under the collar.
  final base = row(rings[4].y);
  l.band(0, 0.016, 0, hem, c.trimShade);
  l.each((x) {
    for (var y = 0.5; y < hem; y += 2) {
      p.rect(x(0) - 0.5, y, x(0) + 0.5, y + 1, mixColor(c.trim, _white, 0.5));
    }
  });
  l.band(0, 0.02, base + 1, base + 3.4, mixColor(c.trim, _white, 0.6));
  l.band(0, 0.012, base + 3.4, base + 5, c.trimShade);
  // Inside the collar; under the hem.
  p.rect(0, 0, w, 0.9, mixColor(c.outerShade, c.line, 0.6));
  p.rect(0, hem, w, hem + 1.8, mixColor(c.outerShade, c.line, 0.6));
}

/// Open: half the jacket on the shell's picture, and the facing inside
/// its front edge.
void _shell(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.outer);
  final rings = s.outer;
  final top = rings.last.y, bottom = rings.first.y;
  final l = _Lay(p, true, (y) => (top - y) / (top - bottom) * p.h);
  _body(l, s, rings);
  // The front edge: the zip's tape and teeth, then the facing turned in.
  final edge = shellEdgeU * p.w;
  p.rect(edge, 0, p.w, p.h, mixColor(c.outerShade, c.line, 0.25));
  p.rect(edge - 1.4, 0, edge + 0.4, p.h, c.trimShade);
  for (var y = 0.5; y < p.h; y += 2) {
    p.rect(edge - 0.2, y, edge + 0.8, y + 1, mixColor(c.trim, _white, 0.5));
  }
}

void _arm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w, back = (af + 0.5) * w;
  final light = mixColor(c.outer, _white, 0.5);
  final cuff = _cuff / 2 * h;
  p.fill(c.outer);
  paintSideShade(p, af, 0, h, c.outerShade, inner: true, both: false);
  nylonSheen(p, 3, cuff - 3, light, (x, y) {
    final d = ((x - fx + 2.4) / w) % 1;
    return 1 - (d > 0.5 ? 1 - d : d) / 0.03;
  });
  paintWrapped(p, (o) {
    // The stripe down the outside: a broad bar and a narrow one.
    p.rect(o + outer - 2.4, 1, o + outer + 0.4, cuff, c.trim);
    p.rect(o + outer + 1.4, 1, o + outer + 2.4, cuff, c.trim);
    p.rect(
      o + outer - 2.4,
      1,
      o + outer - 1.8,
      cuff,
      c.trimShade,
      opacity: 0.5,
    );
    // Creases at the elbow, the sleeve bunching into the cuff.
    paintFold(
      p,
      o + fx - 4,
      h * 0.46,
      o + fx + 3,
      h * 0.5,
      c.outerShade,
      light,
    );
    paintFold(
      p,
      o + fx - 2,
      h * 0.56,
      o + fx + 5,
      h * 0.53,
      c.outerShade,
      light,
    );
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, c.outerShade);
    for (final (dx, y) in [(-5.0, 0.72), (1.0, 0.76), (6.0, 0.71)]) {
      paintFold(
        p,
        o + fx + dx,
        h * y,
        o + fx + dx + 4.5,
        h * y + 1.6,
        c.outerShade,
        light,
      );
    }
  });
  // The raglan piping ends at the shoulder.
  p.rect(0, 0, w, 1, c.outerShade);
  // Ribbed cuff, tipped like the hem.
  final y0 = cuff + 1.8;
  p.rect(0, cuff, w, y0, mixColor(c.outerShade, c.line, 0.5));
  p.rect(0, y0, w, h, shadeColor(c.outer, 0.92));
  for (var x = 0.5; x < w; x += 2) {
    p.rect(x, y0, x + 1, h, c.outerShade, opacity: 0.6);
  }
  p.rect(0, y0 + 0.6, w, y0 + 1.4, c.trim);
  p.rect(0, y0 + 2.1, w, y0 + 2.9, c.trim);
  paintSideShade(
    p,
    af,
    y0,
    h,
    c.outerShade,
    inner: true,
    both: false,
    max: 0.7,
  );
  p.tint(0, cuff - 3, w, cuff, c.outerShade, (x, y) => (y - cuff + 3) / 3);
}

const jacketTrackStripe = TopPart(
  id: 'jacket_track_stripe',
  label: 'Stripe track jacket',
  fit: _fit,
  paintTorso: _torso,
  paintArm: _arm,
  paintShell: _shell,
  channels: [ColorChannel.outer, ColorChannel.trim],
  colorways: [
    Colorway('Teal', {
      ColorChannel.outer: 0xFF1F8F8F,
      ColorChannel.trim: 0xFFF1E6CF,
    }),
    Colorway('Tangerine', {
      ColorChannel.outer: 0xFFF37B28,
      ColorChannel.trim: 0xFFF6F1E4,
    }),
    Colorway('Signal red', {
      ColorChannel.outer: 0xFFC93A2E,
      ColorChannel.trim: 0xFFF6F1E4,
    }),
    Colorway('Navy and gold', {
      ColorChannel.outer: 0xFF1F2B5A,
      ColorChannel.trim: 0xFFD8A83A,
    }),
  ],
);
