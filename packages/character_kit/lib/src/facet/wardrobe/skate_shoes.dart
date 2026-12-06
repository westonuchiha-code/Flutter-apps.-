import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../fit.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';

const _white = 0xFFFFFFFF;

/// The skate shoes and their kin: seven shoes from one last. A [_Cut]
/// says how each is shaped (how wide and tall, how thick its sole, a
/// shaft, an arch cut out of the sole, a wheel in the heel); each has
/// its own picture. Their colours: the upper (`shoe`), a second panel
/// (`shoePanel`), the heel and tongue (`shoeHeel`), the sole (`sole`)
/// and the laces (`lace`). The side marks are our own: a double arrow
/// and a four-point star.
class _Cut {
  const _Cut({
    this.wide = 1.06,
    this.soleK = 0.56,
    this.highK = 1.5,
    this.ground = 0.92,
    this.flare = 1.05,
    this.toe = 0.46,
    this.mid = 0.64,
    this.heel = 0.8,
    this.spring = 0.3,
    this.tongue = 0.24,
    this.collar = 0.84,
    this.arch = 0,
    this.wheel = false,
    this.ankle = 0,
  });

  /// The foot's width; the sole's thickness and the shoe's height in
  /// ankle heights.
  final double wide, soleK, highK;

  /// How wide the sole is on the ground and at its middle (0: a sole
  /// with a straight wall), of the foot's width.
  final double ground, flare;

  /// How high the upper stands over the toes, the instep and at the
  /// heel (of what there is above the sole).
  final double toe, mid, heel;

  /// How far the sole curls up under the toe (of its thickness), how
  /// high the tongue stands over the collar, how wide the collar is.
  final double spring, tongue, collar;

  /// An arch cut out of the sole (of its thickness): the grind plate.
  final double arch;

  /// A wheel in the heel.
  final bool wheel;

  /// A shaft: where the ankle is (of what there is above the sole; 0:
  /// a low shoe).
  final double ankle;

  ShoeFit fit(BodyForm f) {
    final b = f.base;
    return (
      len: b.footLen,
      width: b.footW * wide,
      sole: b.ankleY * soleK,
      height: b.ankleY * highK,
    );
  }

  /// How high the upper stands at [u] (0 the heel .. 1 the toe).
  double shoulder(double u) {
    if (u <= 0.1) return heel;
    if (u < 0.52) return heel + (mid - heel) * (u - 0.1) / 0.42;
    if (u < 0.9) return mid + (toe - mid) * (u - 0.52) / 0.38;
    return toe;
  }
}

enum _P { heel, heelSide, side, arch, toeSide, toe }

/// Round the foot: across (of half its width), along (of its length,
/// from the ankle), and what the point is.
const _ring8 = [
  (0.0, -0.3, _P.heel),
  (0.84, -0.24, _P.heelSide),
  (1.0, 0.22, _P.side),
  (0.76, 0.658, _P.toeSide),
  (0.0, 0.7, _P.toe),
  (-0.76, 0.658, _P.toeSide),
  (-0.92, 0.22, _P.side),
  (-0.8, -0.24, _P.heelSide),
];

/// The same with an arch between the heel and the ball of the foot.
const _ring12 = [
  (0.0, -0.3, _P.heel),
  (0.84, -0.24, _P.heelSide),
  (0.95, -0.06, _P.side),
  (0.9, 0.09, _P.arch),
  (1.0, 0.25, _P.side),
  (0.76, 0.658, _P.toeSide),
  (0.0, 0.7, _P.toe),
  (-0.76, 0.658, _P.toeSide),
  (-0.92, 0.25, _P.side),
  (-0.84, 0.09, _P.arch),
  (-0.88, -0.06, _P.side),
  (-0.8, -0.24, _P.heelSide),
];

void _build(FacetBuilder b, FacetSpec s, double side, _Cut cut) {
  final len = s.footLen, hw = s.footW / 2;
  final heelZ = -len * 0.3, toeZ = len * 0.7;
  const w = Wt(FJ.footL);
  int vert(double x, double y, double z) =>
      b.vert(Vector3((s.footX + x) * side, y, z), side < 0 ? w.mirrored : w);
  final t = cut.arch > 0 ? _ring12 : _ring8;
  final n = t.length;
  final sole = s.soleH, top = s.shoeH, up = top - sole;
  List<int> ring(double k, double Function(int i) y, {double toeBack = 0}) {
    final tz = toeZ - toeBack;
    return [
      for (var i = 0; i < n; i++)
        vert(t[i].$1 * hw * k, y(i), switch (t[i].$3) {
          _P.heel => heelZ * (0.92 + 0.08 * k),
          _P.toe || _P.toeSide => t[i].$2 / 0.7 * tz,
          _ => t[i].$2 * len,
        }),
    ];
  }

  // The ground: the sole curls up under the toe; an arch is cut out of
  // it; a heel with a wheel stands clear of the floor.
  double ground(int i) => switch (t[i].$3) {
    _P.toe => sole * cut.spring,
    _P.toeSide => sole * cut.spring * 0.6,
    _P.arch => sole * cut.arch,
    _P.heel || _P.heelSide => cut.wheel ? sole * 0.3 : 0,
    _P.side => 0,
  };
  final r0 = ring(cut.ground, ground);
  final r1 = cut.flare > 0
      ? ring(cut.flare, (i) => ground(i) * 0.6 + sole * 0.45)
      : null;
  final r2 = ring(1, (_) => sole);
  final r3 = ring(
    0.86,
    (i) =>
        sole +
        up * cut.shoulder(t[i].$2 + 0.3) * (t[i].$3 == _P.toe ? 0.97 : 1),
    toeBack: len * 0.04,
  );
  List<int> round(double y, double r, double lift, double front) => [
    for (var i = 0; i < n; i++)
      () {
        final a = 2 * math.pi * i / n;
        final f = -math.cos(a);
        return vert(
          math.sin(a) * r,
          y + (f > 0 ? f * lift : 0),
          -0.004 - math.cos(a) * r * (f > 0 ? front : 1.08),
        );
      }(),
  ];
  (double, double) tx(int i) {
    final p = b.pos(i);
    return Tex.shoe.at(
      ((p.z - heelZ) / len).clamp(0.0, 1.0).toDouble(),
      (1 - p.y / (top * 1.18)).clamp(0.0, 1.0).toDouble(),
    );
  }

  final centre = Vector3(s.footX * side, sole + 0.01, len * 0.2);
  final dark = Tex.shoe.at(0.02, 0.02);
  void band(List<int> lo, List<int> hi, [int from = 0, int? to]) {
    for (var k = from; k < (to ?? n); k++) {
      final q = [lo[k], lo[(k + 1) % n], hi[(k + 1) % n], hi[k]];
      b.polyFacing(q, [for (final i in q) tx(i)], centre);
    }
  }

  if (cut.wheel) {
    // The wheel: six sided, on an axle across the heel.
    final r = sole * 0.62, cz = heelZ * 0.5, half = hw * 0.42;
    final tyre = Tex.shoe.at(0.89, 0.03), hub = Tex.shoe.at(0.96, 0.03);
    final mid = Vector3(s.footX * side, r, cz);
    final rims = [
      for (final x in [-half, half])
        [
          for (var i = 0; i < 6; i++)
            vert(
              x,
              r + r * math.sin(i * math.pi / 3),
              cz + r * math.cos(i * math.pi / 3),
            ),
        ],
    ];
    for (var i = 0; i < 6; i++) {
      final q = [
        rims[0][i],
        rims[0][(i + 1) % 6],
        rims[1][(i + 1) % 6],
        rims[1][i],
      ];
      b.polyFacing(q, [for (final _ in q) tyre], mid);
    }
    for (final rim in rims) {
      b.polyFacing(rim, [for (final _ in rim) hub], mid);
    }
  }
  b.polyFacing(r0, [for (final i in r0) tx(i)], centre);
  if (r1 == null) {
    band(r0, r2);
  } else {
    band(r0, r1);
    band(r1, r2);
  }
  if (trousersCoverShoe(s)) {
    // Under long trousers: the sole and the toe (see the sneakers).
    final from = t.indexWhere((p) => p.$2 > 0.2);
    band(r2, r3, from, n - from);
    final lid = [for (var k = from; k <= n - from; k++) r3[k]];
    b.polyFacing(lid, [for (final i in lid) tx(i)], centre);
    // (Closed over with its own cloth: what shows of it under a hem
    // that lies on the instep is shoe, not a hole.)
    b.polyFacing(r2, [for (final i in r2) tx(i)], centre - Vector3(0, sole, 0));
    return;
  }
  band(r2, r3);
  if (cut.ankle > 0) {
    if (trousersOverShaft(s, hw * cut.collar)) {
      // Trousers that taper into the shoe hide its shaft (see the boots).
      b.polyFacing(r3, [for (final i in r3) tx(i)], centre);
      return;
    }
    final ra = round(
      sole + up * cut.ankle,
      hw * (cut.collar - 0.07),
      up * 0.04,
      1.22,
    );
    final r4 = round(top, hw * cut.collar, up * cut.tongue, 1.22);
    band(r3, ra);
    band(ra, r4);
    b.polyFacing(r4, [for (final _ in r4) dark], centre);
    return;
  }
  final r4 = round(top, hw * cut.collar, up * cut.tongue, 1.3);
  band(r3, r4);
  b.polyFacing(r4, [for (final _ in r4) dark], centre);
}

bool _pale(int c) =>
    ((c >> 16) & 255) * 0.3 + ((c >> 8) & 255) * 0.59 + (c & 255) * 0.11 > 140;

/// What the pictures are painted with: the shoe's side, heel to the
/// left, laid out by [at].
class _Kit {
  _Kit(this.p, this.s, this.cut) {
    p.region(Tex.shoe);
    w = p.w;
    h = p.h;
    final c = s.palette;
    upper = c.shoe;
    shade = c.shoeShade;
    panel = c.gearColor(
      ColorChannel.shoePanel,
      mixColor(c.shoe, c.shoeShade, 0.6),
    );
    heel = c.gearColor(ColorChannel.shoeHeel, panel);
    lace = c.gearColor(ColorChannel.lace, 0xFFF6F4EC);
    sole = c.sole;
    out = _pale(sole) ? shadeColor(sole, 0.45) : mixColor(sole, _white, 0.3);
    line = c.line;
    soleRow = row(s.soleH);
    topRow = row(s.shoeH);
  }
  final Painter p;
  final FacetSpec s;
  final _Cut cut;
  late final double w, h, soleRow, topRow;
  late final int upper, shade, panel, heel, lace, sole, out, line;

  double row(double y) => h * (1 - y / (s.shoeH * 1.18));

  /// The row of the upper's shoulder at [u].
  double shoulder(double u) =>
      row(s.soleH + (s.shoeH - s.soleH) * cut.shoulder(u));

  /// A place on the side: [u] along (0 the heel .. 1 the toe), [t] up
  /// (0 the sole's top, 1 the shoulder, 2 the collar).
  (double, double) at(double u, double t) {
    final sh = shoulder(u);
    return (
      w * u,
      t <= 1 ? soleRow + (sh - soleRow) * t : sh + (topRow - sh) * (t - 1),
    );
  }

  List<(double, double)> pts(List<double> ut) => [
    for (var i = 0; i < ut.length; i += 2) at(ut[i], ut[i + 1]),
  ];

  /// A piece of the upper in [colour], its seam stitched round it.
  void piece(List<double> ut, int colour, {bool seam = true}) {
    final q = pts(ut);
    p.poly(q, colour);
    if (!seam) return;
    final edge = shadeColor(colour, _pale(colour) ? 0.72 : 0.6);
    for (var i = 0; i < q.length; i++) {
      final a = q[i], b = q[(i + 1) % q.length];
      // (Not along the sole or the page's edge.)
      if ((a.$2 >= soleRow - 0.1 && b.$2 >= soleRow - 0.1) ||
          (a.$1 <= 0.1 && b.$1 <= 0.1) ||
          (a.$1 >= w - 0.1 && b.$1 >= w - 0.1)) {
        continue;
      }
      p.line(a.$1, a.$2, b.$1, b.$2, edge, width: 0.5);
    }
  }

  /// The upper: its colour, round (shade pooling low and at the heel);
  /// [suede] has a nap.
  void base({bool suede = false}) {
    p.fill(upper);
    p.tint(
      0,
      0,
      w,
      soleRow,
      shade,
      (x, y) => (y - (soleRow - 4)) / 4,
      max: 0.6,
    );
    p.tint(
      0,
      0,
      w * 0.2,
      soleRow,
      shade,
      (x, y) => 1 - x / (w * 0.14),
      max: 0.4,
    );
    if (suede) nap(0, 0, w, soleRow, upper);
  }

  /// Suede's nap: specks, lighter and darker.
  void nap(double x0, double y0, double x1, double y1, int colour) {
    p.shape(
      x0,
      y0,
      x1,
      y1,
      (x, y) => ((x * 4).floor() * 5 + (y * 4).floor() * 11) % 13 == 0,
      mixColor(colour, _white, 0.5),
      opacity: 0.35,
    );
    p.shape(
      x0,
      y0,
      x1,
      y1,
      (x, y) => ((x * 4).floor() * 7 + (y * 4).floor() * 3) % 17 == 0,
      shadeColor(colour, 0.6),
      opacity: 0.35,
    );
  }

  /// Airy mesh over a piece: rows of holes.
  void mesh(List<double> ut, int colour) {
    final q = pts(ut);
    p.poly(q, colour);
    p.poly(q, shadeColor(colour, 0.55), dither: 0.5);
  }

  /// A row of punched holes.
  void holes(List<double> ut, int colour) {
    for (final (x, y) in pts(ut)) {
      p.rect(x - 0.3, y - 0.3, x + 0.3, y + 0.3, shadeColor(colour, 0.5));
    }
  }

  /// A checkerboard over a piece.
  void checker(List<double> ut, int a, int b, {double size = 1}) {
    final q = pts(ut);
    p.poly(q, a);
    var x0 = w, x1 = 0.0, y0 = h, y1 = 0.0;
    for (final (x, y) in q) {
      x0 = math.min(x0, x);
      x1 = math.max(x1, x);
      y0 = math.min(y0, y);
      y1 = math.max(y1, y);
    }
    bool inside(double x, double y) {
      var hit = false;
      for (var i = 0, j = q.length - 1; i < q.length; j = i++) {
        if ((q[i].$2 > y) != (q[j].$2 > y) &&
            x <
                (q[j].$1 - q[i].$1) * (y - q[i].$2) / (q[j].$2 - q[i].$2) +
                    q[i].$1) {
          hit = !hit;
        }
      }
      return hit;
    }

    p.shape(
      x0,
      y0,
      x1,
      y1,
      (x, y) =>
          ((x / size).floor() + (y / size).floor()).isEven && inside(x, y),
      b,
    );
  }

  /// The padded collar and its lining, and the tongue standing in front.
  void collar(int colour, int tongue, {double deep = 0.9, int? label}) {
    final y = topRow + deep;
    p.rect(0, 0, w * 0.5, y, colour);
    p.rect(
      0,
      topRow - 0.5,
      w * 0.5,
      topRow + 0.2,
      mixColor(colour, _white, 0.35),
    );
    p.rect(0, y - 0.5, w * 0.5, y, shadeColor(colour, 0.65));
    p.rect(w * 0.46, 0, w * 0.68, y + 0.4, tongue);
    p.rect(w * 0.46, 0, w * 0.68, 0.6, mixColor(tongue, _white, 0.3));
    if (label != null) p.rect(w * 0.5, 1, w * 0.62, y - 0.9, label);
    p.rect(0, 0, 1.6, 1.6, line);
  }

  /// Laces down the instep, [fat] or thin, in [n] bars: each crosses
  /// the line the top of the foot takes its picture from, so they stay
  /// apart from above as well as from the side.
  void laces(int n, {double fat = 0.9, int? colour, double from = 1.0}) {
    final a = (w * 0.51, topRow + from), b = at(0.85, 1);
    final dx = b.$1 - a.$1, dy = b.$2 - 0.4 - a.$2;
    final l = math.sqrt(dx * dx + dy * dy);
    // (Across the line: a quarter turn from it.)
    final nx = -dy / l, ny = dx / l;
    for (var i = 0; i < n; i++) {
      final k = (i + 0.5) / n;
      final x = a.$1 + dx * k, y = a.$2 + dy * k;
      final x0 = x - nx * 1.3, y0 = y - ny * 1.3;
      final x1 = x + nx * 1.5, y1 = y + ny * 1.5;
      p.line(x0 + 0.5, y0 + 0.4, x1 + 0.5, y1 + 0.4, shade, width: fat);
      p.line(x0, y0, x1, y1, colour ?? lace, width: fat);
    }
  }

  /// Our mark: two arrow heads, one behind the other, pointing forward.
  void arrows(double u, double t, int colour, {double size = 1}) {
    final (x, y) = at(u, t);
    for (final dx in [0.0, 2.3 * size]) {
      p.path(
        [
          (x + dx, y - 1.7 * size),
          (x + dx + 1.9 * size, y),
          (x + dx, y + 1.7 * size),
        ],
        colour,
        width: 0.9 * size,
      );
    }
  }

  /// Our other mark: a four-point star.
  void star(double u, double t, int colour, {double size = 1}) {
    final (x, y) = at(u, t);
    final r = 2.1 * size, q = 0.55 * size;
    p.poly([
      (x, y - r),
      (x + q, y - q),
      (x + r, y),
      (x + q, y + q),
      (x, y + r),
      (x - q, y + q),
      (x - r, y),
      (x - q, y - q),
    ], colour);
  }

  /// A cup sole: a stitched wall on a tread.
  void cupSole({bool stitched = true, int? stripe}) {
    p.rect(0, soleRow, w, h, sole);
    p.rect(0, soleRow, w, soleRow + 0.6, shadeColor(sole, 0.6));
    p.rect(0, soleRow + 0.6, w, soleRow + 1.2, _white, opacity: 0.4);
    final foot = soleRow + (h - soleRow) * 0.68;
    if (stitched) {
      for (var x = 0.6; x < w; x += 1.5) {
        p.rect(x, soleRow + 1.5, x + 0.8, soleRow + 1.9, shadeColor(sole, 0.7));
      }
    }
    if (stripe != null) {
      p.rect(w * 0.08, foot - 1.4, w * 0.8, foot - 0.7, stripe);
    }
    p.rect(0, foot, w, h, out);
    p.rect(0, foot, w, foot + 0.5, shadeColor(out, 0.7));
    for (var x = 1.2; x < w; x += 2.6) {
      p.rect(x, foot + 0.9, x + 0.8, h, shadeColor(out, 0.65));
    }
  }

  /// A vulcanized sole: flat foxing tape with a stripe round it, a toe
  /// bumper, a thin outsole.
  void vulcSole(int stripe) {
    p.rect(0, soleRow, w, h, sole);
    p.rect(0, soleRow, w, soleRow + 0.5, shadeColor(sole, 0.7));
    final y = soleRow + (h - soleRow) * 0.42;
    p.rect(0, y, w * 0.86, y + 0.7, stripe);
    for (var x = w * 0.88; x < w; x += 1.0) {
      p.rect(x, soleRow + 0.8, x + 0.4, h - 1, shadeColor(sole, 0.8));
    }
    p.rect(0, h - 1, w, h, out);
  }

  /// The wheel's swatches (see the build): tyre and hub.
  void wheelSwatch(int tyre, int hub) {
    p.rect(w * 0.84, 0, w * 0.925, 1.3, tyre);
    p.rect(w * 0.925, 0, w, 1.3, hub);
  }
}

// --- `shoe_skate_puffy` ---------------------------------------------

const _puffy = _Cut(
  wide: 1.2,
  soleK: 0.6,
  highK: 1.58,
  flare: 1.1,
  toe: 0.52,
  mid: 0.7,
  heel: 0.82,
  spring: 0.22,
  tongue: 0.5,
  collar: 0.94,
);
ShoeFit _puffyFit(BodyForm f) => _puffy.fit(f);
void _puffyBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _puffy);
void _puffyPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _puffy);
  k.base(suede: true);
  // A wave of leather sweeps from the heel under the laces to the toe.
  k.piece([
    0,
    0,
    0,
    0.42,
    0.16,
    0.62,
    0.36,
    0.34,
    0.56,
    0.5,
    0.8,
    0.5,
    0.94,
    0,
    1,
    0,
  ], k.panel);
  k.piece([0, 0.42, 0.16, 0.62, 0.36, 0.34, 0.5, 0.46, 0.3, 0, 0, 0], k.heel);
  k.holes([0.84, 0.72, 0.9, 0.7, 0.87, 0.9, 0.93, 0.88], k.upper);
  k.star(0.36, 0.72, k.lace, size: 0.8);
  // Fat padding: the collar in rolls, a tongue like a pillow.
  k.collar(k.heel, k.upper, deep: 1.6, label: k.panel);
  for (final u in [0.1, 0.22, 0.34]) {
    p.rect(
      k.w * u,
      k.topRow - 0.6,
      k.w * u + 0.6,
      k.topRow + 1.6,
      shadeColor(k.heel, 0.7),
    );
  }
  k.laces(4, fat: 1.5);
  k.cupSole(stripe: k.heel);
}

const shoeSkatePuffy = ShoePart(
  id: 'shoe_skate_puffy',
  label: 'Puffy skate shoes',
  fit: _puffyFit,
  build: _puffyBuild,
  paintShoe: _puffyPaint,
  triangles: 160,
  channels: _channels,
  colorways: [
    Colorway('Oxblood / cream', {
      ColorChannel.shoe: 0xFF7A2630,
      ColorChannel.shoePanel: 0xFFF2EAD6,
      ColorChannel.shoeHeel: 0xFF1E1A1E,
      ColorChannel.sole: 0xFFE8DDB8,
      ColorChannel.lace: 0xFFF6F4EC,
    }),
    Colorway('Slime / grape', {
      ColorChannel.shoe: 0xFF9AD82E,
      ColorChannel.shoePanel: 0xFF5A2CA0,
      ColorChannel.shoeHeel: 0xFF1C1430,
      ColorChannel.sole: 0xFFF4F0E4,
      ColorChannel.lace: 0xFFFF7AC8,
    }),
    Colorway('Sky / tangerine', {
      ColorChannel.shoe: 0xFF58B8F0,
      ColorChannel.shoePanel: 0xFFFF8A1E,
      ColorChannel.shoeHeel: 0xFFFFFFFF,
      ColorChannel.sole: 0xFF1E2A5A,
      ColorChannel.lace: 0xFFFFE24A,
    }),
    Colorway('Bubblegum / teal', {
      ColorChannel.shoe: 0xFFFF86B4,
      ColorChannel.shoePanel: 0xFF10A8A0,
      ColorChannel.shoeHeel: 0xFF2A1E3A,
      ColorChannel.sole: 0xFFC79A57,
      ColorChannel.lace: 0xFFFFFFFF,
    }),
  ],
);

const _channels = [
  ColorChannel.shoe,
  ColorChannel.shoePanel,
  ColorChannel.shoeHeel,
  ColorChannel.sole,
  ColorChannel.lace,
];

// --- `shoe_grind_plate` ---------------------------------------------

const _grind = _Cut(
  wide: 1.16,
  soleK: 0.74,
  highK: 1.66,
  ground: 1.02,
  flare: 0,
  toe: 0.46,
  mid: 0.62,
  heel: 0.78,
  spring: 0.16,
  tongue: 0.34,
  collar: 0.9,
  arch: 0.62,
);
ShoeFit _grindFit(BodyForm f) => _grind.fit(f);
void _grindBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _grind);
void _grindPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _grind);
  k.base();
  // A mud guard curls up from the sole, low at the waist, over the toe.
  k.piece([
    0,
    0,
    0,
    0.5,
    0.14,
    0.44,
    0.34,
    0.16,
    0.56,
    0.2,
    0.72,
    0.62,
    0.9,
    0.7,
    1,
    0.7,
    1,
    0,
  ], k.panel);
  k.piece([0, 0.5, 0, 1, 0.12, 1, 0.2, 0.5, 0.14, 0.44], k.heel);
  k.holes([0.6, 0.86, 0.66, 0.9, 0.72, 0.92], k.upper);
  k.arrows(0.3, 0.62, k.heel, size: 0.8);
  k.collar(k.heel, k.upper, deep: 1.2, label: k.panel);
  k.laces(4, fat: 1.1);
  // The sole: thick, and in its arch the grind plate, a hard plastic
  // trough to slide down rails on.
  k.cupSole(stitched: false);
  final w = k.w, y0 = k.soleRow;
  final plate = k.panel, deep = shadeColor(plate, 0.62);
  p.poly([
    (w * 0.2, k.h),
    (w * 0.25, y0 + 1.2),
    (w * 0.53, y0 + 1.2),
    (w * 0.58, k.h),
  ], plate);
  p.rect(w * 0.25, y0 + 1.2, w * 0.53, y0 + 1.7, mixColor(plate, _white, 0.5));
  p.rect(w * 0.27, y0 + 2.4, w * 0.51, y0 + 2.9, deep);
  for (final u in [0.24, 0.535]) {
    p.rect(w * u, y0 + 1.6, w * u + 0.5, y0 + 2.1, k.line);
  }
}

const shoeGrindPlate = ShoePart(
  id: 'shoe_grind_plate',
  label: 'Grind shoes',
  fit: _grindFit,
  build: _grindBuild,
  paintShoe: _grindPaint,
  triangles: 190,
  channels: _channels,
  colorways: [
    Colorway('Black / hazard yellow', {
      ColorChannel.shoe: 0xFF1E1E24,
      ColorChannel.shoePanel: 0xFFF4B81E,
      ColorChannel.shoeHeel: 0xFFF4B81E,
      ColorChannel.sole: 0xFF2A2A30,
      ColorChannel.lace: 0xFF1E1E24,
    }),
    Colorway('Ice / hot magenta', {
      ColorChannel.shoe: 0xFFEAF4F8,
      ColorChannel.shoePanel: 0xFFE8208A,
      ColorChannel.shoeHeel: 0xFF2038B0,
      ColorChannel.sole: 0xFFC8D4DC,
      ColorChannel.lace: 0xFF2038B0,
    }),
    Colorway('Forest / safety orange', {
      ColorChannel.shoe: 0xFF1E5A3C,
      ColorChannel.shoePanel: 0xFFFF6A1A,
      ColorChannel.shoeHeel: 0xFFEADFC0,
      ColorChannel.sole: 0xFFC79A57,
      ColorChannel.lace: 0xFFEADFC0,
    }),
    Colorway('Violet / aqua', {
      ColorChannel.shoe: 0xFF5A2CA0,
      ColorChannel.shoePanel: 0xFF2EE0D0,
      ColorChannel.shoeHeel: 0xFFFFE24A,
      ColorChannel.sole: 0xFFF4F0E4,
      ColorChannel.lace: 0xFF2EE0D0,
    }),
  ],
);

// --- `shoe_heel_wheel` ----------------------------------------------

const _roller = _Cut(
  wide: 1.12,
  soleK: 0.78,
  highK: 1.72,
  ground: 0.98,
  flare: 1.06,
  toe: 0.44,
  mid: 0.62,
  heel: 0.78,
  spring: 0.2,
  tongue: 0.3,
  collar: 0.88,
  wheel: true,
);
ShoeFit _rollerFit(BodyForm f) => _roller.fit(f);
void _rollerBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _roller);
void _rollerPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _roller);
  k.base();
  // A toe cap, a heel cup, and two racing bars down the side.
  k.piece([0.74, 0, 0.78, 0.66, 0.88, 1, 1, 1, 1, 0], k.panel);
  k.piece([0, 0, 0, 1, 0.12, 1, 0.24, 0.3, 0.26, 0], k.heel);
  for (final u in [0.36, 0.47]) {
    k.piece(
      [u, 0.06, u + 0.06, 0.06, u + 0.16, 0.9, u + 0.1, 0.9],
      k.panel,
      seam: false,
    );
  }
  k.star(0.1, 0.52, k.upper, size: 0.62);
  k.collar(k.heel, k.panel, deep: 1.1, label: k.upper);
  k.laces(4);
  // The sole: thick at the heel, where the wheel sits in its well.
  k.cupSole(stripe: k.panel);
  final w = k.w, sr = k.soleRow;
  final r = k.h * s.soleH * 0.62 / (s.shoeH * 1.18) * 1.15;
  final cx = w * 0.15, cy = k.row(s.soleH * 0.62);
  final tyre = _pale(k.sole) ? 0xFF2A2A32 : 0xFFE8E4DA;
  p.ellipse(cx, cy, r * 1.9, r * 1.35, k.line);
  p.rect(0, 0, w, sr, 0, opacity: 0);
  p.ellipse(cx, cy, r * 1.5, r, tyre);
  p.ellipse(cx, cy, r * 0.7, r * 0.48, k.panel);
  p.ellipse(cx, cy, r * 0.25, r * 0.18, k.line);
  k.wheelSwatch(tyre, k.panel);
}

const shoeHeelWheel = ShoePart(
  id: 'shoe_heel_wheel',
  label: 'Heel-wheel shoes',
  fit: _rollerFit,
  build: _rollerBuild,
  paintShoe: _rollerPaint,
  triangles: 200,
  channels: _channels,
  colorways: [
    Colorway('White / cherry / royal', {
      ColorChannel.shoe: 0xFFF4F4F0,
      ColorChannel.shoePanel: 0xFFD8242E,
      ColorChannel.shoeHeel: 0xFF2444B8,
      ColorChannel.sole: 0xFFF0ECE0,
      ColorChannel.lace: 0xFFF6F4EC,
    }),
    Colorway('Black / acid lime', {
      ColorChannel.shoe: 0xFF1C1C22,
      ColorChannel.shoePanel: 0xFFB8F02A,
      ColorChannel.shoeHeel: 0xFF6A38C8,
      ColorChannel.sole: 0xFF26262C,
      ColorChannel.lace: 0xFFB8F02A,
    }),
    Colorway('Lilac / sunflower', {
      ColorChannel.shoe: 0xFFC0A8F0,
      ColorChannel.shoePanel: 0xFFFFC81E,
      ColorChannel.shoeHeel: 0xFFFF5A8A,
      ColorChannel.sole: 0xFFF8F4EA,
      ColorChannel.lace: 0xFFFFFFFF,
    }),
    Colorway('Teal / coral', {
      ColorChannel.shoe: 0xFF0E8A8A,
      ColorChannel.shoePanel: 0xFFFF7058,
      ColorChannel.shoeHeel: 0xFFF4E8C8,
      ColorChannel.sole: 0xFF12343C,
      ColorChannel.lace: 0xFFF4E8C8,
    }),
  ],
);

// --- `shoe_skate_suede_low` -----------------------------------------

const _low = _Cut(
  wide: 1.04,
  soleK: 0.42,
  highK: 1.32,
  ground: 0.98,
  flare: 1.03,
  toe: 0.4,
  mid: 0.6,
  heel: 0.8,
  spring: 0.14,
  tongue: 0.3,
  collar: 0.82,
);
ShoeFit _lowFit(BodyForm f) => _low.fit(f);
void _lowBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _low);
void _lowPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _low);
  k.base(suede: true);
  // A heel in another colour, cut on a slant; mesh let into the
  // quarter; the mark on the side.
  k.piece([0, 0, 0, 1, 0.1, 1, 0.26, 0], k.heel);
  k.mesh([0.14, 1, 0.22, 0.56, 0.46, 0.62, 0.5, 1], k.panel);
  k.piece(
    [0.56, 0, 0.6, 0.5, 0.7, 0.86, 0.72, 1, 0.74, 0.86, 0.66, 0.5, 0.62, 0],
    shadeColor(k.upper, 0.8),
    seam: false,
  );
  k.arrows(0.36, 0.34, k.lace, size: 0.7);
  k.collar(k.line, k.heel, deep: 0.7, label: k.panel);
  k.laces(5, fat: 0.7);
  k.vulcSole(k.heel);
}

const shoeSkateSuedeLow = ShoePart(
  id: 'shoe_skate_suede_low',
  label: 'Suede skate lows',
  fit: _lowFit,
  build: _lowBuild,
  paintShoe: _lowPaint,
  triangles: 160,
  channels: _channels,
  colorways: [
    Colorway('Pine / mustard', {
      ColorChannel.shoe: 0xFF14584A,
      ColorChannel.shoePanel: 0xFF0E4238,
      ColorChannel.shoeHeel: 0xFFD8962A,
      ColorChannel.sole: 0xFFF2EEE0,
      ColorChannel.lace: 0xFFF2EEE0,
    }),
    Colorway('Grape / highlighter', {
      ColorChannel.shoe: 0xFF6A2CB0,
      ColorChannel.shoePanel: 0xFF1E1830,
      ColorChannel.shoeHeel: 0xFFD4F02A,
      ColorChannel.sole: 0xFFFFFFFF,
      ColorChannel.lace: 0xFFD4F02A,
    }),
    Colorway('Brick / turquoise', {
      ColorChannel.shoe: 0xFFC8482A,
      ColorChannel.shoePanel: 0xFF16B0B8,
      ColorChannel.shoeHeel: 0xFF16B0B8,
      ColorChannel.sole: 0xFFF6EED8,
      ColorChannel.lace: 0xFF2A2030,
    }),
    Colorway('Butter / cobalt', {
      ColorChannel.shoe: 0xFFF4DC7A,
      ColorChannel.shoePanel: 0xFFFF7AA8,
      ColorChannel.shoeHeel: 0xFF2848C8,
      ColorChannel.sole: 0xFF6A4A2A,
      ColorChannel.lace: 0xFF2848C8,
    }),
  ],
);

// --- `shoe_skate_mid` -----------------------------------------------

const _midCut = _Cut(
  wide: 1.1,
  soleK: 0.52,
  highK: 2.0,
  flare: 1.06,
  toe: 0.3,
  mid: 0.42,
  heel: 0.5,
  spring: 0.18,
  tongue: 0.16,
  collar: 0.9,
  ankle: 0.7,
);
ShoeFit _midFit(BodyForm f) => _midCut.fit(f);
void _midBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _midCut);
void _midPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _midCut);
  final w = k.w;
  k.base();
  // Panels: a toe cap and its wing, a pale quarter with holes punched
  // in it, a heel strip, and a padded mesh collar with a checkerboard
  // band under it.
  k.piece([0.6, 0, 0.64, 0.7, 0.8, 1, 1, 1, 1, 0], k.panel);
  k.piece([0.26, 0, 0.3, 1, 0.56, 1, 0.66, 0.4, 0.62, 0], k.heel);
  k.holes([0.5, 0.3, 0.55, 0.42, 0.5, 0.58, 0.55, 0.7], k.heel);
  k.piece([0, 0, 0, 1, 0.14, 1, 0.2, 0], k.panel);
  k.star(0.4, 0.52, k.upper, size: 0.9);
  final ankle = k.row(s.soleH + (s.shoeH - s.soleH) * _midCut.ankle);
  p.rect(0, 0, w * 0.5, ankle + 0.6, k.panel);
  p.rect(0, 0, w * 0.5, ankle + 0.6, shadeColor(k.panel, 0.55), dither: 0.5);
  p.shape(
    0,
    ankle + 0.6,
    w * 0.5,
    ankle + 2.6,
    (x, y) => (x.floor() + (y - ankle - 0.6).floor()).isEven,
    k.lace,
  );
  p.shape(
    0,
    ankle + 0.6,
    w * 0.5,
    ankle + 2.6,
    (x, y) => (x.floor() + (y - ankle - 0.6).floor()).isOdd,
    k.line,
  );
  p.rect(
    0,
    k.topRow - 0.3,
    w * 0.5,
    k.topRow + 0.5,
    mixColor(k.panel, _white, 0.4),
  );
  p.rect(w * 0.46, 0, w * 0.68, ankle + 1, k.upper);
  p.rect(w * 0.5, 1, w * 0.62, 3, k.heel);
  p.rect(0, 0, 1.6, 1.6, k.line);
  // Laces up the shaft.
  k.laces(6, fat: 0.9, from: 1.4);
  k.cupSole(stripe: k.panel);
}

const shoeSkateMid = ShoePart(
  id: 'shoe_skate_mid',
  label: 'Skate mid-tops',
  fit: _midFit,
  build: _midBuild,
  paintShoe: _midPaint,
  triangles: 190,
  channels: _channels,
  colorways: [
    Colorway('Black / petrol / white', {
      ColorChannel.shoe: 0xFF1E1E26,
      ColorChannel.shoePanel: 0xFF1C7A8C,
      ColorChannel.shoeHeel: 0xFFF4F4F0,
      ColorChannel.sole: 0xFFF2EEE4,
      ColorChannel.lace: 0xFFF2EEE4,
    }),
    Colorway('Cream / flame / plum', {
      ColorChannel.shoe: 0xFFF2E6C8,
      ColorChannel.shoePanel: 0xFFF0481E,
      ColorChannel.shoeHeel: 0xFF5A1E5A,
      ColorChannel.sole: 0xFFC79A57,
      ColorChannel.lace: 0xFFFFFFFF,
    }),
    Colorway('Cobalt / lemon', {
      ColorChannel.shoe: 0xFF2444C8,
      ColorChannel.shoePanel: 0xFFFFE23A,
      ColorChannel.shoeHeel: 0xFFFFFFFF,
      ColorChannel.sole: 0xFFFFFFFF,
      ColorChannel.lace: 0xFFFFE23A,
    }),
    Colorway('Mint / raspberry', {
      ColorChannel.shoe: 0xFF9AE8C8,
      ColorChannel.shoePanel: 0xFFD81E6A,
      ColorChannel.shoeHeel: 0xFF22323A,
      ColorChannel.sole: 0xFF22323A,
      ColorChannel.lace: 0xFFFFFFFF,
    }),
  ],
);

// --- `shoe_runner_chunky_2k` ----------------------------------------

const _runner = _Cut(
  wide: 1.12,
  soleK: 0.72,
  highK: 1.64,
  ground: 0.9,
  flare: 1.12,
  toe: 0.4,
  mid: 0.62,
  heel: 0.84,
  spring: 0.55,
  tongue: 0.3,
  collar: 0.86,
);
ShoeFit _runnerFit(BodyForm f) => _runner.fit(f);
void _runnerBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _runner);
void _runnerPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _runner);
  final w = k.w, h = k.h, sr = k.soleRow;
  k.base();
  // Quilted ribs over the waist, a flash over the toes, a heel clip.
  for (var i = 0; i < 5; i++) {
    final u = 0.3 + i * 0.07;
    final a = k.at(u, 0.1), b = k.at(u + 0.14, 1);
    p.line(a.$1, a.$2, b.$1, b.$2, k.shade, width: 0.6);
    p.line(
      a.$1 + 0.6,
      a.$2,
      b.$1 + 0.6,
      b.$2,
      mixColor(k.upper, _white, 0.45),
      width: 0.4,
    );
  }
  k.piece([
    0.6,
    0,
    0.66,
    0.5,
    0.8,
    0.84,
    0.97,
    0.6,
    0.86,
    0.42,
    0.8,
    0,
  ], k.panel);
  k.piece([0, 0, 0, 0.78, 0.12, 0.6, 0.28, 0], k.heel);
  k.arrows(0.07, 0.36, k.upper, size: 0.55);
  k.collar(mixColor(k.upper, _white, 0.8), k.upper, deep: 1.3, label: k.panel);
  k.laces(5, fat: 0.8);
  // The sole: a fat sculpted midsole, scooped under the arch, on pods.
  p.rect(0, sr, w, h, k.sole);
  p.rect(0, sr, w, sr + 0.6, shadeColor(k.sole, 0.65));
  final d = h - sr;
  double wave(double x) =>
      sr + d * (0.62 - 0.2 * math.sin(x / w * math.pi * 2 * 1.5 + 0.6));
  p.shape(0, sr, w, h, (x, y) => y > wave(x), k.out);
  p.shape(
    0,
    sr,
    w,
    h,
    (x, y) => y > wave(x) && y < wave(x) + 0.5,
    shadeColor(k.out, 0.6),
  );
  p.shape(
    0,
    sr,
    w,
    h,
    (x, y) => y > wave(x) - 1.3 && y < wave(x) - 0.8,
    k.panel,
  );
  // An air window at the heel.
  p.rect(w * 0.06, sr + 1.3, w * 0.24, sr + 2.6, k.heel);
  p.rect(w * 0.06, sr + 1.3, w * 0.24, sr + 1.7, mixColor(k.heel, _white, 0.6));
  for (var x = 1.4; x < w; x += 3.2) {
    p.rect(x, h - 1.2, x + 1.2, h, shadeColor(k.out, 0.55));
  }
}

const shoeRunnerChunky2k = ShoePart(
  id: 'shoe_runner_chunky_2k',
  label: 'Chunky runners',
  fit: _runnerFit,
  build: _runnerBuild,
  paintShoe: _runnerPaint,
  triangles: 160,
  channels: _channels,
  colorways: [
    Colorway('Cherry / yolk / slate', {
      ColorChannel.shoe: 0xFFD82C3C,
      ColorChannel.shoePanel: 0xFFF2D21E,
      ColorChannel.shoeHeel: 0xFF78808C,
      ColorChannel.sole: 0xFFF6F6F2,
      ColorChannel.lace: 0xFFD82C3C,
    }),
    Colorway('Silver / laser blue', {
      ColorChannel.shoe: 0xFFC8CCD4,
      ColorChannel.shoePanel: 0xFF1E5AF0,
      ColorChannel.shoeHeel: 0xFFFF4AA0,
      ColorChannel.sole: 0xFFFFFFFF,
      ColorChannel.lace: 0xFF1E5AF0,
    }),
    Colorway('Ink / volt / ember', {
      ColorChannel.shoe: 0xFF1A1C2A,
      ColorChannel.shoePanel: 0xFFC8F01E,
      ColorChannel.shoeHeel: 0xFFFF5A1E,
      ColorChannel.sole: 0xFF2A2C3A,
      ColorChannel.lace: 0xFFC8F01E,
    }),
    Colorway('Peach / jade', {
      ColorChannel.shoe: 0xFFFFB48A,
      ColorChannel.shoePanel: 0xFF12A078,
      ColorChannel.shoeHeel: 0xFF5A2A8A,
      ColorChannel.sole: 0xFFFFF4E0,
      ColorChannel.lace: 0xFFFFFFFF,
    }),
  ],
);

// --- `shoe_platform_hi_quilted` -------------------------------------

const _platform = _Cut(
  wide: 1.12,
  soleK: 0.92,
  highK: 2.75,
  ground: 1.04,
  flare: 0,
  toe: 0.22,
  mid: 0.34,
  heel: 0.42,
  spring: 0.04,
  tongue: 0.12,
  collar: 0.9,
  ankle: 0.66,
);
ShoeFit _platformFit(BodyForm f) => _platform.fit(f);
void _platformBuild(FacetBuilder b, FacetSpec s, double side) =>
    _build(b, s, side, _platform);
void _platformPaint(Painter p, FacetSpec s) {
  final k = _Kit(p, s, _platform);
  final w = k.w, h = k.h, sr = k.soleRow;
  k.base(suede: true);
  final ankle = k.row(s.soleH + (s.shoeH - s.soleH) * _platform.ankle);
  // Quilted ribs: a padded fan round the ankle, bars down the side.
  final rib = shadeColor(k.panel, 0.62), puff = mixColor(k.panel, _white, 0.4);
  p.rect(0, k.topRow - 0.6, w * 0.5, ankle + 1.2, k.panel);
  for (var y = k.topRow + 0.5; y < ankle + 1.2; y += 1.5) {
    p.rect(0, y, w * 0.5, y + 0.45, rib);
    p.rect(0, y + 0.45, w * 0.5, y + 0.8, puff);
  }
  k.piece([0, 0, 0, 1, 0.14, 1, 0.2, 0], k.heel);
  for (final u in [0.27, 0.44]) {
    k.piece([u, 0.08, u + 0.1, 0.08, u + 0.16, 0.92, u + 0.06, 0.92], k.panel);
  }
  k.piece([0.74, 0, 0.78, 0.7, 0.9, 1, 1, 1, 1, 0], k.heel);
  // A strap across the ankle with the mark on it.
  p.rect(0, ankle + 1.2, w * 0.52, ankle + 3, k.heel);
  p.rect(0, ankle + 1.2, w * 0.52, ankle + 1.6, mixColor(k.heel, _white, 0.4));
  p.rect(0, ankle + 2.6, w * 0.52, ankle + 3, shadeColor(k.heel, 0.6));
  final (sx, sy) = (w * 0.3, ankle + 2.1);
  p.poly([
    (sx, sy - 0.8),
    (sx + 0.3, sy - 0.3),
    (sx + 1.2, sy),
    (sx + 0.3, sy + 0.3),
    (sx, sy + 0.8),
    (sx - 0.3, sy + 0.3),
    (sx - 1.2, sy),
    (sx - 0.3, sy - 0.3),
  ], k.upper);
  p.rect(w * 0.46, 0, w * 0.68, ankle + 1.2, k.upper);
  p.rect(w * 0.46, 0, w * 0.68, 0.6, mixColor(k.upper, _white, 0.4));
  p.rect(0, 0, 1.6, 1.6, k.line);
  // Fat rope laces.
  k.laces(5, fat: 1.5, from: 1.2);
  // The platform: a slab in two layers, ribbed at the toe and heel.
  p.rect(0, sr, w, h, k.sole);
  p.rect(0, sr, w, sr + 0.6, shadeColor(k.sole, 0.6));
  final d = h - sr;
  p.rect(0, sr + d * 0.5, w, sr + d * 0.5 + 0.5, shadeColor(k.sole, 0.72));
  p.rect(0, sr + d * 0.5 + 0.5, w, sr + d * 0.5 + 0.9, _white, opacity: 0.45);
  for (final (x0, x1) in [(0.0, w * 0.16), (w * 0.78, w)]) {
    for (var x = x0 + 0.5; x < x1; x += 1.5) {
      p.rect(x, sr + d * 0.5 + 1.2, x + 0.5, h - 1.2, shadeColor(k.sole, 0.74));
    }
  }
  p.rect(0, h - 0.9, w, h, k.out);
}

const shoePlatformHiQuilted = ShoePart(
  id: 'shoe_platform_hi_quilted',
  label: 'Quilted platform hi-tops',
  fit: _platformFit,
  build: _platformBuild,
  paintShoe: _platformPaint,
  triangles: 190,
  channels: _channels,
  colorways: [
    Colorway('Bone', {
      ColorChannel.shoe: 0xFFD8D2C4,
      ColorChannel.shoePanel: 0xFFE6E0D2,
      ColorChannel.shoeHeel: 0xFFC4BCAC,
      ColorChannel.sole: 0xFFEEEAE0,
      ColorChannel.lace: 0xFFF2EEE4,
    }),
    Colorway('Hot pink / black', {
      ColorChannel.shoe: 0xFFF02A8A,
      ColorChannel.shoePanel: 0xFF1E1A22,
      ColorChannel.shoeHeel: 0xFFFFD21E,
      ColorChannel.sole: 0xFF1E1A22,
      ColorChannel.lace: 0xFFFFFFFF,
    }),
    Colorway('Electric blue / orange', {
      ColorChannel.shoe: 0xFF1E48E0,
      ColorChannel.shoePanel: 0xFFFF7A1E,
      ColorChannel.shoeHeel: 0xFFF4F0E4,
      ColorChannel.sole: 0xFFF4F0E4,
      ColorChannel.lace: 0xFFFF7A1E,
    }),
    Colorway('Moss / lilac', {
      ColorChannel.shoe: 0xFF5A7A2E,
      ColorChannel.shoePanel: 0xFFC8A8F4,
      ColorChannel.shoeHeel: 0xFF2A2A1E,
      ColorChannel.sole: 0xFFE8DCB4,
      ColorChannel.lace: 0xFFC8A8F4,
    }),
  ],
);

/// The shoes of this file.
const skateShoes = <ShoePart>[
  shoeSkatePuffy,
  shoeGrindPlate,
  shoeHeelWheel,
  shoeSkateSuedeLow,
  shoeSkateMid,
  shoeRunnerChunky2k,
  shoePlatformHiQuilted,
];
