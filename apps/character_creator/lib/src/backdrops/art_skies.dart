// The console-era skies: a turning swirl, a blue-sky checkerboard stage,
// checkered hills with a loop, and a flat-shaded polygon dusk.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'kit.dart';

/// Swirl: pearly white and sea blue, with spirals slowly turning.
class SwirlArt extends BackdropArt {
  const SwirlArt();

  static const _small = 96.0;

  @override
  List<Plate> plates(Size s) {
    final d = math.sqrt(s.width * s.width + s.height * s.height).ceilToDouble();
    return [
      Plate(s, _sky),
      Plate(Size(d, d), _big),
      const Plate(Size(_small, _small), _little),
    ];
  }

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    final d = math.sqrt(s.width * s.width + s.height * s.height);
    spin(c, p[1], Offset(s.width / 2, s.height * 0.5), d, t * 0.12, ip);
    for (final (x, y, size, speed) in [
      (0.12, 0.2, 70.0, -0.7),
      (0.9, 0.3, 46.0, 0.9),
      (0.83, 0.74, 92.0, -0.5),
      (0.1, 0.8, 54.0, 0.6),
    ]) {
      final bob = math.sin(t * 0.8 + x * 9) * 4;
      spin(
        c,
        p[2],
        Offset(s.width * x, s.height * y + bob),
        size,
        t * speed,
        ip,
      );
    }
    haze(c, s, const Color(0xFFFFFFFF), 0.5, radius: 0.5);
  }

  static void _sky(Canvas c, Size s) {
    gradient(
      c,
      Offset.zero & s,
      const [
        Color(0xFFFDFEFF),
        Color(0xFFDDF4F6),
        Color(0xFF8FD8E8),
        Color(0xFF5FB4E4),
      ],
      const [0, 0.45, 0.8, 1],
    );
    // Bubbles rising.
    final r = math.Random(98);
    for (var i = 0; i < s.width / 9; i++) {
      final at = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      final rad = 2 + r.nextDouble() * 9;
      c.drawCircle(at, rad, fill(const Color(0x40FFFFFF)));
      c.drawCircle(at, rad, stroke(const Color(0x8CFFFFFF), 1));
      c.drawCircle(
        at - Offset(rad * 0.35, rad * 0.35),
        rad * 0.22,
        fill(const Color(0xCCFFFFFF)),
      );
    }
    // Ripples on the floor.
    for (var i = 0; i < 5; i++) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(s.width / 2, 232),
          width: s.width * (0.3 + i * 0.22),
          height: 16.0 + i * 13,
        ),
        stroke(Color.fromARGB(110 - i * 18, 255, 255, 255), 2),
      );
    }
  }

  static void _big(Canvas c, Size s) {
    final at = s.center(Offset.zero);
    const arms = [Color(0x596C7CFF), Color(0x5933D6B4), Color(0x59B77CFF)];
    for (var i = 0; i < 3; i++) {
      // Each arm thickens as it winds out.
      for (var k = 0; k < 5; k++) {
        c.drawPath(
          spiral(
            at,
            10 + k * s.width * 0.09,
            10 + (k + 1.05) * s.width * 0.09,
            0.42,
            start: i * 2 * math.pi / 3 + k * 0.42 * 2 * math.pi,
          ),
          stroke(arms[i], 6 + k * 7.0),
        );
      }
    }
  }

  static void _little(Canvas c, Size s) {
    final at = s.center(Offset.zero);
    c.drawPath(spiral(at, 3, 40, 1.6), stroke(const Color(0xFFFF4F9A), 9));
    c.drawPath(
      spiral(at, 3, 40, 1.6, start: math.pi),
      stroke(const Color(0xFFFFD23F), 9),
    );
    c.drawCircle(at, 6, fill(const Color(0xFFFFFFFF)));
  }
}

/// Blue Skies: an arcade stage. A checkerboard running to the sea under a
/// deep blue sky, clouds sliding by.
class BlueSkiesArt extends BackdropArt {
  const BlueSkiesArt();

  static const _horizon = 176.0;
  static const _cloudsH = 150.0;

  @override
  List<Plate> plates(Size s) => [
    Plate(s, _stage),
    Plate(Size(s.width, _cloudsH), _clouds),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    slide(c, p[1], Rect.fromLTWH(0, 6, s.width, _cloudsH), ip, dx: -t * 5);
    haze(c, s, const Color(0xFFE8FBFF), 0.3, y: 0.45);
  }

  static void _stage(Canvas c, Size s) {
    final w = s.width;
    gradient(
      c,
      Rect.fromLTWH(0, 0, w, _horizon),
      const [
        Color(0xFF1746E0),
        Color(0xFF2E86FF),
        Color(0xFF7FD4FF),
        Color(0xFFDFF8FF),
      ],
      const [0, 0.45, 0.82, 1],
    );
    // The sea, with glints.
    c.drawRect(
      Rect.fromLTWH(0, _horizon - 14, w, 14),
      fill(const Color(0xFF1B8FD0)),
    );
    final r = math.Random(32);
    for (var i = 0; i < w / 8; i++) {
      final x = r.nextDouble() * w, y = _horizon - 12 + r.nextDouble() * 10;
      c.drawRect(
        Rect.fromLTWH(x, y, 4 + r.nextDouble() * 10, 1),
        fill(const Color(0xB3FFFFFF)),
      );
    }
    checkerFloor(
      c,
      s,
      _horizon,
      const Color(0xFFFFF6E3),
      const Color(0xFF13B5A9),
      const Color(0xFFBFF3F0),
    );
    // Barber-pole posts at the sides of the stage, with a ball on top.
    for (final (x, top, wide) in [
      (w * 0.07, 96.0, 15.0),
      (w * 0.93, 96.0, 15.0),
      (w * 0.2, 128.0, 9.0),
      (w * 0.8, 128.0, 9.0),
    ]) {
      final base = _horizon + (wide - 6) * 3.4;
      final post = Rect.fromLTRB(x - wide / 2, top, x + wide / 2, base);
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x + wide * 0.8, base),
          width: wide * 3,
          height: wide * 0.6,
        ),
        fill(const Color(0x33103A5C)),
      );
      c.save();
      c.clipRect(post);
      c.drawRect(post, fill(const Color(0xFFFFFFFF)));
      for (var y = post.top - wide; y < post.bottom; y += wide * 1.3) {
        c.drawPath(
          poly([
            Offset(post.left, y + wide),
            Offset(post.right, y),
            Offset(post.right, y + wide * 0.65),
            Offset(post.left, y + wide * 1.65),
          ]),
          fill(const Color(0xFFFF4D7E)),
        );
      }
      c.drawRect(
        Rect.fromLTWH(
          post.right - wide * 0.3,
          post.top,
          wide * 0.3,
          post.height,
        ),
        fill(const Color(0x33203060)),
      );
      c.restore();
      c.drawCircle(
        Offset(x, top - wide * 0.6),
        wide * 0.8,
        fill(const Color(0xFFFFD21F)),
      );
      c.drawCircle(
        Offset(x - wide * 0.25, top - wide * 0.85),
        wide * 0.22,
        fill(const Color(0xFFFFFFFF)),
      );
    }
    // Checkered cubes hanging in the sky.
    for (final (x, y, size) in [
      (w * 0.17, 58.0, 26.0),
      (w * 0.86, 44.0, 20.0),
      (w * 0.7, 88.0, 12.0),
    ]) {
      _cube(c, Offset(x, y), size);
    }
  }

  /// A cube seen from below its corner, its faces checked.
  static void _cube(Canvas c, Offset at, double a) {
    const light = Color(0xFFFFE23D), dark = Color(0xFFFF8A1F);
    final right = Offset(a * 0.86, -a * 0.36),
        left = Offset(-a * 0.86, -a * 0.36);
    final down = Offset(0, a);
    void face(Offset o, Offset u, Offset v, double shade) {
      for (var i = 0; i < 2; i++) {
        for (var j = 0; j < 2; j++) {
          final p = o + u * (i / 2) + v * (j / 2);
          c.drawPath(
            poly([p, p + u / 2, p + u / 2 + v / 2, p + v / 2]),
            fill(
              Color.lerp(
                (i + j).isEven ? light : dark,
                const Color(0xFF6A2A7A),
                shade,
              )!,
            ),
          );
        }
      }
    }

    face(at, right, down, 0.28);
    face(at, left, down, 0.05);
    face(at, right, left, 0);
  }

  static void _clouds(Canvas c, Size s) => cloudBank(c, s, seed: 64);
}

/// Loop Hills: checkered hills with turf hanging over their edges, a
/// loop to run round, fan trees and pinwheel flowers, by the sea.
class LoopHillsArt extends BackdropArt {
  const LoopHillsArt();

  static const _cloudsH = 120.0;
  static const _soilA = Color(0xFF5A3BD1), _soilB = Color(0xFF8F6BFF);
  static const _grass = Color(0xFFD4F03A), _grassLight = Color(0xFFF8FFA8);

  @override
  List<Plate> plates(Size s) => [
    const Plate(Size(8, designHeight), _sky),
    Plate(Size(s.width, _cloudsH), _clouds),
    Plate(s, _hills),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    slide(c, p[1], Rect.fromLTWH(0, 0, s.width, _cloudsH), ip, dx: -t * 6);
    plate(c, p[2], Offset.zero & s, ip);
    haze(c, s, const Color(0xFFFFFBE0), 0.34, y: 0.42);
  }

  static void _sky(Canvas c, Size s) => gradient(
    c,
    Offset.zero & s,
    const [
      Color(0xFF38C8E8),
      Color(0xFF9CEBE0),
      Color(0xFFFFF3B0),
      Color(0xFFFFC9A0),
    ],
    const [0, 0.3, 0.52, 0.62],
  );

  static void _clouds(Canvas c, Size s) =>
      cloudBank(c, s, seed: 21, under: const Color(0xFFFFB8D0), every: 96);

  static void _hills(Canvas c, Size s) {
    final w = s.width;
    const sea = 158.0;
    // The sea and its glints.
    gradient(c, Rect.fromLTRB(0, sea, w, 200), const [
      Color(0xFF2B6BFF),
      Color(0xFF28C0E0),
    ]);
    final r = math.Random(16);
    for (var i = 0; i < w / 6; i++) {
      c.drawRect(
        Rect.fromLTWH(
          r.nextDouble() * w,
          sea + 2 + r.nextDouble() * 30,
          3 + r.nextDouble() * 9,
          1,
        ),
        fill(const Color(0xCCFFFFFF)),
      );
    }
    // Far islands: lilac mounds with pale stripes.
    for (final (x, rad) in [(0.3, 46.0), (0.47, 30.0), (0.62, 54.0)]) {
      final at = Offset(w * x, sea + 4);
      c.save();
      c.clipRect(Rect.fromLTRB(0, 0, w, sea + 2));
      c.drawOval(
        Rect.fromCenter(center: at, width: rad * 2.6, height: rad * 1.3),
        fill(const Color(0xFFB79CF2)),
      );
      for (var k = 1; k < 4; k++) {
        c.drawOval(
          Rect.fromCenter(
            center: at,
            width: rad * 2.6 * (1 - k * 0.22),
            height: rad * 1.3 * (1 - k * 0.22),
          ),
          stroke(const Color(0x66FFFFFF), 2),
        );
      }
      c.restore();
    }
    // The loop, standing on the right-hand hill.
    double right(double x) => 196 - 38 * ease(w * 0.6, w * 0.74, x);
    double left(double x) => 190 - 30 * (1 - ease(w * 0.2, w * 0.36, x));
    // (Its foot is sunk in the hill: a track, not a hoop.)
    final loop = Offset(w * 0.86, 158 - 26);
    const outer = 46.0, inner = 31.0;
    for (var i = 0; i < 28; i++) {
      final a0 = i * 2 * math.pi / 28, a1 = (i + 1.04) * 2 * math.pi / 28;
      Offset on(double a, double rr) =>
          loop + Offset(math.cos(a), math.sin(a)) * rr;
      c.drawPath(
        poly([on(a0, inner), on(a0, outer), on(a1, outer), on(a1, inner)]),
        fill(i.isEven ? _soilA : _soilB),
      );
    }
    c.drawCircle(loop, outer, stroke(const Color(0xFF3A2494), 2));
    c.drawCircle(loop, inner + 2, stroke(_grass, 5));
    c.drawCircle(loop, inner - 0.5, stroke(_grassLight, 1.5));
    // Fan trees and a totem on the hills behind.
    _fanTree(c, Offset(w * 0.67, right(w * 0.67) + 4), 62);
    _fanTree(c, Offset(w * 0.3, left(w * 0.3) + 4), 50);
    _totem(c, Offset(w * 0.1, left(w * 0.1) + 3));
    checkedHill(
      c,
      s,
      right,
      a: _soilA,
      b: _soilB,
      grass: _grass,
      grassLight: _grassLight,
    );
    checkedHill(
      c,
      s,
      left,
      a: _soilA,
      b: _soilB,
      grass: _grass,
      grassLight: _grassLight,
    );
    for (final x in [0.05, 0.19, 0.78, 0.95]) {
      final f = x < 0.5 ? left : right;
      _pinwheel(c, Offset(w * x, f(w * x) + 2), 1);
    }
    // The ground in front, in bigger squares.
    double front(double x) => 216 + 5 * math.sin(x / 46 + 1);
    checkedHill(
      c,
      s,
      front,
      a: const Color(0xFF4A2DBE),
      b: const Color(0xFF7D58F2),
      grass: _grass,
      grassLight: _grassLight,
      square: 18,
      turf: 12,
    );
    for (final x in [0.14, 0.31, 0.7, 0.88]) {
      _pinwheel(c, Offset(w * x, front(w * x) + 3), 1.5);
    }
  }

  static void _fanTree(Canvas c, Offset foot, double tall) {
    const bandsOf = [Color(0xFFFF8A3C), Color(0xFFFFD23F)];
    for (var i = 0; i < tall / 6; i++) {
      c.drawRect(
        Rect.fromLTWH(
          foot.dx - 3.5 + math.sin(i * 0.5) * 1.5,
          foot.dy - (i + 1) * 6,
          7,
          6.4,
        ),
        fill(bandsOf[i % 2]),
      );
    }
    final top = foot.translate(math.sin(tall / 12) * 1.5, -tall);
    for (var i = 0; i < 7; i++) {
      final a = -math.pi * (0.04 + i * 0.153);
      c.save();
      c.translate(top.dx, top.dy);
      c.rotate(a);
      c.drawOval(
        const Rect.fromLTWH(2, -5, 30, 10),
        fill(i.isEven ? const Color(0xFF12B5A0) : const Color(0xFF3FE0B0)),
      );
      c.restore();
    }
    c.drawCircle(top, 5, fill(const Color(0xFFFF5F8F)));
  }

  static void _totem(Canvas c, Offset foot) {
    const blocks = [
      Color(0xFFFF5A4E),
      Color(0xFFFFD23F),
      Color(0xFF28C0E0),
      Color(0xFFFF8FB0),
    ];
    for (final (i, col) in blocks.indexed) {
      final r = Rect.fromLTWH(foot.dx - 9, foot.dy - (i + 1) * 15, 18, 15);
      c.drawRect(r, fill(col));
      c.drawRect(
        Rect.fromLTWH(r.left, r.bottom - 3, r.width, 3),
        fill(const Color(0x33200040)),
      );
      // A zigzag or two dots on each block.
      if (i.isEven) {
        c.drawPath(
          zigzag(r.centerLeft.translate(2, 2), 14, 5, 2),
          stroke(const Color(0xFFFFFFFF), 1.6),
        );
      } else {
        c.drawCircle(
          r.center.translate(-4, -1),
          2,
          fill(const Color(0xFF3A2494)),
        );
        c.drawCircle(
          r.center.translate(4, -1),
          2,
          fill(const Color(0xFF3A2494)),
        );
      }
    }
    final top = foot.translate(0, -blocks.length * 15.0);
    c.drawPath(
      poly([
        top.translate(-13, 0),
        top.translate(13, 0),
        top.translate(0, -14),
      ]),
      fill(const Color(0xFF7D58F2)),
    );
  }

  static void _pinwheel(Canvas c, Offset foot, double k) {
    c.drawRect(
      Rect.fromLTWH(foot.dx - k, foot.dy - 12 * k, 2 * k, 12 * k),
      fill(const Color(0xFF12B5A0)),
    );
    final at = foot.translate(0, -14 * k);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + 0.4;
      final tip = at + Offset(math.cos(a), math.sin(a)) * 6 * k;
      final side = at + Offset(math.cos(a + 1.1), math.sin(a + 1.1)) * 4.4 * k;
      c.drawPath(
        poly([at, tip, side]),
        fill(i.isEven ? const Color(0xFFFF5F8F) : const Color(0xFFFFFFFF)),
      );
    }
    c.drawCircle(at, 1.6 * k, fill(const Color(0xFFFFD23F)));
  }
}

/// Polygon Dusk: flat-shaded mountains under a banded sunset, a wire
/// grid for a floor, gems bobbing in the air.
class PolygonDuskArt extends BackdropArt {
  const PolygonDuskArt();

  static const _horizon = 170.0;
  static const _gem = Size(40, 56);

  @override
  List<Plate> plates(Size s) => [
    Plate(s, _scene),
    const Plate(_gem, _gemPlate),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    for (final (x, y, k, phase) in [
      (0.14, 0.3, 1.0, 0.0),
      (0.3, 0.16, 0.55, 2.0),
      (0.9, 0.22, 0.8, 4.0),
    ]) {
      final at = Offset(
        s.width * x,
        s.height * y + math.sin(t * 0.9 + phase) * 5,
      );
      plate(
        c,
        p[1],
        Rect.fromCenter(
          center: at,
          width: _gem.width * k,
          height: _gem.height * k,
        ),
        ip,
      );
    }
    haze(c, s, const Color(0xFF1A1250), 0.3, y: 0.5, radius: 0.5);
  }

  static void _gemPlate(Canvas c, Size s) {
    final top = Offset(s.width / 2, 1),
        bottom = Offset(s.width / 2, s.height - 1);
    final l = Offset(1, s.height * 0.42),
        r = Offset(s.width - 1, s.height * 0.42);
    final m = Offset(s.width * 0.42, s.height * 0.5);
    for (final (pts, col) in [
      ([top, l, m], const Color(0xFF7CF7E6)),
      ([top, m, r], const Color(0xFF2BC4D8)),
      ([l, bottom, m], const Color(0xFF2A8FCF)),
      ([m, bottom, r], const Color(0xFF2A4FA8)),
    ]) {
      c.drawPath(poly(pts), fill(col));
    }
  }

  static void _scene(Canvas c, Size s) {
    final w = s.width, h = s.height;
    bands(c, Rect.fromLTWH(0, 0, w, _horizon), const [
      Color(0xFF16104F),
      Color(0xFF3B1F8C),
      Color(0xFF8A2C9C),
      Color(0xFFE0457A),
      Color(0xFFFF8A4A),
      Color(0xFFFFD86B),
    ], steps: 17);
    // The sun: a fan of flat triangles.
    final sun = Offset(w * 0.73, 128);
    for (var i = 0; i < 12; i++) {
      final a0 = i * math.pi / 6, a1 = (i + 1) * math.pi / 6;
      c.drawPath(
        poly([
          sun,
          sun + Offset(math.cos(a0), math.sin(a0)) * 36,
          sun + Offset(math.cos(a1), math.sin(a1)) * 36,
        ]),
        fill(i.isEven ? const Color(0xFFFFF6B8) : const Color(0xFFFFE27A)),
      );
    }
    // Two ranges of mountains, each peak a lit and a shaded face.
    void range(
      int seed,
      double base,
      double tall,
      double every,
      Color lit,
      Color shade,
    ) {
      final r = math.Random(seed);
      for (
        var x = -every;
        x < w + every;
        x += every * (0.5 + r.nextDouble() * 0.5)
      ) {
        final wide = every * (0.9 + r.nextDouble() * 0.8);
        // (Lower in the middle, where the figure stands.)
        final mid = 0.45 + 0.55 * ((x / w - 0.5).abs() * 2).clamp(0.0, 1.0);
        final peak = Offset(
          x + wide * 0.1,
          base - tall * mid * (0.5 + r.nextDouble() * 0.5),
        );
        final foot = Offset(x + wide * (r.nextDouble() * 0.3 - 0.05), base);
        c.drawPath(poly([Offset(x - wide, base), peak, foot]), fill(lit));
        c.drawPath(poly([foot, peak, Offset(x + wide, base)]), fill(shade));
      }
    }

    range(
      4,
      _horizon,
      92,
      54,
      const Color(0xFF8E48B8),
      const Color(0xFF4A2585),
    );
    range(
      9,
      _horizon,
      50,
      38,
      const Color(0xFF2A86A8),
      const Color(0xFF173F6E),
    );
    // The floor: a wire grid, a few of its tiles filled.
    gradient(c, Rect.fromLTRB(0, _horizon, w, h), const [
      Color(0xFF2A1F7A),
      Color(0xFF0B1030),
    ]);
    final fh = h - _horizon, cx = w / 2;
    double y(double z) => _horizon + fh / z;
    double x(double wx, double z) => cx + wx * fh * 2.2 / z;
    const tile = 0.5;
    final r = math.Random(77);
    for (var i = 0; i < 26; i++) {
      final ix = r.nextInt(16) - 8, iz = r.nextInt(9);
      final z0 = 1 + iz * tile, z1 = z0 + tile;
      c.drawPath(
        poly([
          Offset(x(ix * tile, z0), y(z0)),
          Offset(x((ix + 1) * tile, z0), y(z0)),
          Offset(x((ix + 1) * tile, z1), y(z1)),
          Offset(x(ix * tile, z1), y(z1)),
        ]),
        fill(
          (r.nextBool() ? const Color(0xFFFF4FA3) : const Color(0xFF2BC4D8))
              .withValues(alpha: 0.16 + r.nextDouble() * 0.2),
        ),
      );
    }
    final wire = stroke(const Color(0xFF58F0FF), 1.2);
    for (var iz = 0; iz < 40; iz++) {
      final z = 1 + iz * tile;
      wire.color = const Color(0xFF58F0FF)
          .withValues(alpha: (1.6 / z).clamp(0.12, 0.85));
      c.drawLine(Offset(0, y(z)), Offset(w, y(z)), wire);
    }
    wire.color = const Color(0xA658F0FF);
    for (var ix = -40; ix <= 40; ix++) {
      c.drawLine(
        Offset(x(ix * tile, 1), h),
        Offset(x(ix * tile, 30), y(30)),
        wire,
      );
    }
    c.drawRect(
      Rect.fromLTWH(0, _horizon - 1, w, 2),
      fill(const Color(0xFFFFF0B0)),
    );
    // Pyramids standing on the grid.
    for (final (px, z, size) in [
      (-1.9, 1.7, 0.5),
      (1.75, 1.45, 0.42),
      (-2.6, 3.2, 0.5),
      (2.9, 3.6, 0.6),
    ]) {
      final foot = Offset(x(px, z), y(z));
      final half = size * fh * 2.2 / z / 2;
      final peak = foot.translate(0, -half * 2.6);
      c.drawPath(
        poly([
          foot.translate(-half, 0),
          peak,
          foot.translate(half * 0.25, half * 0.3),
        ]),
        fill(const Color(0xFFFF8F6B)),
      );
      c.drawPath(
        poly([
          foot.translate(half * 0.25, half * 0.3),
          peak,
          foot.translate(half, 0),
        ]),
        fill(const Color(0xFFB03A78)),
      );
    }
  }
}
