// The arcade: an attract-mode screen of rolling colour bars and turning
// rays, and a sunset over a neon grid.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'kit.dart';

/// Arcade: colour bars rolling up the screen, rays turning behind a
/// field of sparkles, checked strips running along the top and bottom.
class ArcadeArt extends BackdropArt {
  const ArcadeArt();

  static const _strip = 12.0;

  @override
  List<Plate> plates(Size s) {
    final d = math.sqrt(s.width * s.width + s.height * s.height).ceilToDouble();
    return [
      const Plate(Size(8, designHeight), _bars),
      Plate(Size(d, d), _rays),
      Plate(s, _sparkles),
      Plate(Size(s.width, _strip), _checks),
    ];
  }

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    final all = Offset.zero & s;
    slide(c, p[0], all, ip, dy: -t * 12);
    final d = math.sqrt(s.width * s.width + s.height * s.height);
    spin(c, p[1], Offset(s.width / 2, s.height * 0.56), d, t * 0.08, ip);
    slide(c, p[2], all, ip, dx: -t * 20);
    haze(c, s, const Color(0xFF140A4A), 0.5, radius: 0.5);
    slide(c, p[3], Rect.fromLTWH(0, 0, s.width, _strip), ip, dx: t * 26);
    slide(
      c,
      p[3],
      Rect.fromLTWH(0, s.height - _strip, s.width, _strip),
      ip,
      dx: -t * 26,
    );
  }

  static void _bars(Canvas c, Size s) {
    // (The first and last colours are the same: it rolls round.)
    const colours = [
      Color(0xFF1A0B5E),
      Color(0xFF4A1FD0),
      Color(0xFF1E7BFF),
      Color(0xFF22D8D0),
      Color(0xFF8CF5B0),
      Color(0xFF22D8D0),
      Color(0xFF1E7BFF),
      Color(0xFF4A1FD0),
      Color(0xFF1A0B5E),
    ];
    bands(c, Offset.zero & s, colours, steps: 45);
  }

  static void _rays(Canvas c, Size s) {
    final at = s.center(Offset.zero);
    const n = 24;
    for (var i = 0; i < n; i += 2) {
      final a0 = i * 2 * math.pi / n, a1 = (i + 1) * 2 * math.pi / n;
      c.drawPath(
        poly([
          at,
          at + Offset(math.cos(a0), math.sin(a0)) * s.width,
          at + Offset(math.cos(a1), math.sin(a1)) * s.width,
        ]),
        fill(const Color(0x1FFFFFFF)),
      );
    }
  }

  static void _sparkles(Canvas c, Size s) {
    const colours = [
      Color(0xFFFFFFFF),
      Color(0xFFFFE94A),
      Color(0xFFFF6BB5),
      Color(0xFFB8FFF0),
    ];
    wrapped(c, s, () {
      final r = math.Random(1994);
      for (var i = 0; i < s.width / 7; i++) {
        final at = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
        final col = colours[r.nextInt(colours.length)];
        final size = 1.5 + r.nextDouble() * r.nextDouble() * 9;
        switch (r.nextInt(4)) {
          case 0:
            c.drawPath(star(at, size, 4, inner: 0.25), fill(col));
          case 1:
            c.drawPath(
              poly([
                at.translate(0, -size),
                at.translate(size * 0.6, 0),
                at.translate(0, size),
                at.translate(-size * 0.6, 0),
              ]),
              fill(col.withValues(alpha: 0.8)),
            );
          case 2:
            c.drawCircle(at, size * 0.6, stroke(col, 1.4));
          default:
            c.drawRect(
              Rect.fromCenter(center: at, width: 2, height: 2),
              fill(col),
            );
        }
      }
    });
  }

  static void _checks(Canvas c, Size s) {
    final n = (s.width / (s.height / 2)).round() ~/ 2 * 2;
    final sq = s.width / n;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < 2; j++) {
        c.drawRect(
          Rect.fromLTWH(i * sq, j * s.height / 2, sq + 0.3, s.height / 2 + 0.3),
          fill(
            (i + j).isEven ? const Color(0xFFFFE94A) : const Color(0xFF16104F),
          ),
        );
      }
    }
  }
}

/// Sunset Grid: a striped sun going down behind dark hills, and a neon
/// grid rushing toward the screen.
class SunsetGridArt extends BackdropArt {
  const SunsetGridArt();

  static const _horizon = 172.0;

  @override
  List<Plate> plates(Size s) => [Plate(s, _scene)];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    // The grid's cross lines, coming closer.
    final fh = s.height - _horizon;
    final step = (t * 0.55) % 1;
    final line = Paint()..strokeWidth = 1.4;
    for (var i = 0; i < 16; i++) {
      final z = 1 + (i - step) * 0.42;
      if (z < 1) continue;
      line.color = Color.lerp(
        const Color(0xFFB8FF5A),
        const Color(0xFF2FE6D8),
        ((z - 1) / 2).clamp(0.0, 1.0),
      )!.withValues(alpha: (1.5 / z).clamp(0.1, 0.9));
      final y = _horizon + fh / z;
      c.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
    haze(c, s, const Color(0xFF2A0F5C), 0.22, y: 0.55, radius: 0.5);
  }

  static void _scene(Canvas c, Size s) {
    final w = s.width, h = s.height;
    gradient(
      c,
      Rect.fromLTWH(0, 0, w, _horizon),
      const [
        Color(0xFF120838),
        Color(0xFF3A1680),
        Color(0xFFB02C92),
        Color(0xFFFF6E5A),
        Color(0xFFFFC76B),
      ],
      const [0, 0.35, 0.68, 0.9, 1],
    );
    final r = math.Random(84);
    for (var i = 0; i < w / 4; i++) {
      final y = r.nextDouble() * 96;
      c.drawRect(
        Rect.fromLTWH(r.nextDouble() * w, y, 1.2, 1.2),
        fill(Color.fromARGB((230 * (1 - y / 110)).round(), 255, 255, 255)),
      );
    }
    // The sun, cut by wider and wider gaps toward the horizon.
    final sun = Offset(w / 2, 118);
    const rad = 66.0;
    c.save();
    final gaps = Path()..addRect(Rect.fromLTWH(0, 0, w, sun.dy - 6));
    for (var i = 0, y = sun.dy - 6; y < _horizon; i++) {
      final band = 9.0 - i * 0.8, gap = 2.0 + i * 1.1;
      gaps.addRect(Rect.fromLTWH(0, y, w, math.max(band, 2.5)));
      y += math.max(band, 2.5) + gap;
    }
    c.clipPath(gaps);
    c.drawCircle(
      sun,
      rad,
      Paint()
        ..shader = ui.Gradient.linear(
          sun.translate(0, -rad),
          sun.translate(0, rad * 0.85),
          const [Color(0xFFFFF48A), Color(0xFFFFA24A), Color(0xFFFF3D9A)],
          const [0, 0.5, 1],
        ),
    );
    c.restore();
    // Hills at the sides (low in the middle), with a lit ridge.
    final ridge = <Offset>[];
    for (var x = 0.0; x <= w + 6; x += 6) {
      final side = ((x / w - 0.5).abs() * 2).clamp(0.0, 1.0);
      final tall = 4 + 44 * side * side;
      ridge.add(
        Offset(
          x,
          _horizon -
              tall *
                  (0.55 +
                      0.45 * math.sin(x * 0.21 + math.sin(x * 0.07) * 3).abs()),
        ),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(0, _horizon)
        ..addPolygon(ridge, false)
        ..lineTo(w, _horizon)
        ..lineTo(0, _horizon),
      fill(const Color(0xFF24104F)),
    );
    c.drawPath(
      Path()..addPolygon(ridge, false),
      stroke(const Color(0xFFFF5FC0), 1.2),
    );
    // The floor and the grid's long lines.
    gradient(c, Rect.fromLTRB(0, _horizon, w, h), const [
      Color(0xFF3A1470),
      Color(0xFF0E0528),
    ]);
    final fh = h - _horizon;
    for (final (wide, alpha) in [(4.0, 0.14), (1.3, 0.85)]) {
      final line = stroke(
        const Color(0xFF2FE6D8).withValues(alpha: alpha),
        wide,
      );
      for (var i = -30; i <= 30; i++) {
        c.drawLine(
          Offset(w / 2 + i * 0.4 * fh * 2.2 / 40, _horizon + fh / 40),
          Offset(w / 2 + i * 0.4 * fh * 2.2, h),
          line,
        );
      }
    }
    c.drawRect(
      Rect.fromLTWH(0, _horizon - 1, w, 2.4),
      fill(const Color(0xFFFFE0A0)),
    );
    // Palms at the edges.
    _palm(c, Offset(w * 0.06, _horizon + 18), 96, 1);
    _palm(c, Offset(w * 0.95, _horizon + 12), 82, -1);
    _palm(c, Offset(w * 0.16, _horizon + 6), 50, 1);
  }

  static void _palm(Canvas c, Offset foot, double tall, double lean) {
    const ink = Color(0xFF12062E);
    final top = foot.translate(lean * tall * 0.22, -tall);
    c.drawPath(
      Path()
        ..moveTo(foot.dx, foot.dy)
        ..quadraticBezierTo(foot.dx, foot.dy - tall * 0.6, top.dx, top.dy),
      stroke(ink, tall * 0.055),
    );
    for (var i = 0; i < 7; i++) {
      final a = -math.pi * (0.02 + i * 0.16);
      final reach = tall * 0.42;
      final tip =
          top +
          Offset(math.cos(a) * reach, math.sin(a) * reach * 0.6 + reach * 0.42);
      final mid =
          top + Offset(math.cos(a) * reach * 0.6, math.sin(a) * reach * 0.75);
      c.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx, mid.dy + reach * 0.22, top.dx, top.dy),
        fill(ink),
      );
    }
  }
}
