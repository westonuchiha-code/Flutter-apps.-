// Test Card: a station's test pattern off a worn tape. Colour bars, a
// grey ramp, a big circle with a grid, and a band of tracking noise
// rolling down the picture.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../theme.dart';
import 'kit.dart';

class TestCardArt extends BackdropArt {
  const TestCardArt();

  static const _noiseH = 10.0;

  @override
  List<Plate> plates(Size s) => [
    Plate(s, _card),
    Plate(Size(s.width, _noiseH), _noise),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    // The tracking band, and a fainter one after it.
    for (final (lag, alpha) in [(0.0, 0.5), (97.0, 0.22)]) {
      final y = (t * 34 + lag) % (s.height + 60) - 30;
      c.drawRect(
        Rect.fromLTWH(0, y - 3, s.width, _noiseH + 6),
        fill(Color.fromRGBO(255, 255, 255, alpha * 0.16)),
      );
      slide(
        c,
        p[1],
        Rect.fromLTWH(0, y, s.width, _noiseH),
        ip,
        dx: t * 260 + lag,
      );
    }
    // The head-switching tear along the bottom.
    slide(
      c,
      p[1],
      Rect.fromLTWH(0, s.height - 7, s.width, _noiseH),
      ip,
      dx: -t * 420,
    );
  }

  static void _noise(Canvas c, Size s) {
    wrapped(c, s, vertical: false, () {
      final r = math.Random(8);
      for (var i = 0; i < s.width / 2.5; i++) {
        final v = r.nextBool() ? 255 : 20;
        c.drawRect(
          Rect.fromLTWH(
            r.nextDouble() * s.width,
            r.nextInt(s.height ~/ 2) * 2.0,
            2 + r.nextDouble() * 22,
            1.5,
          ),
          fill(Color.fromARGB(90 + r.nextInt(140), v, v, v)),
        );
      }
    });
  }

  static void _card(Canvas c, Size s) {
    final w = s.width, h = s.height;
    c.drawRect(Offset.zero & s, fill(const Color(0xFF17171E)));
    const bars = [
      Color(0xFFF2ECD8),
      Color(0xFFFFDD3C),
      Color(0xFF3FE0D0),
      Color(0xFF8CE85A),
      Color(0xFFFF6BB5),
      Color(0xFFFF5340),
      Color(0xFF3848F0),
    ];
    final bw = w / bars.length;
    for (final (i, col) in bars.indexed) {
      c.drawRect(Rect.fromLTWH(i * bw, 0, bw + 0.5, 152), fill(col));
      // (Colour smeared to the right, as tape does.)
      c.drawRect(
        Rect.fromLTWH((i + 1) * bw, 0, 5, 152),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset((i + 1) * bw, 0),
            Offset((i + 1) * bw + 5, 0),
            [col.withValues(alpha: 0.7), col.withValues(alpha: 0)],
          ),
      );
      // The short row under them: the bars backwards, between black.
      c.drawRect(
        Rect.fromLTWH(i * bw, 152, bw + 0.5, 16),
        fill(i.isOdd ? const Color(0xFF17171E) : bars[bars.length - 1 - i]),
      );
    }
    // The grey ramp.
    const steps = 11;
    for (var i = 0; i < steps; i++) {
      final v = (i * 255 / (steps - 1)).round();
      c.drawRect(
        Rect.fromLTWH(i * w / steps, 168, w / steps + 0.5, 34),
        fill(Color.fromARGB(255, v, v, (v * 1.04).clamp(0, 255).round())),
      );
    }
    // A grid under it all.
    final grid = stroke(const Color(0x66FFFFFF), 0.8, round: false);
    for (var y = 214.0; y < h; y += 12) {
      c.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    for (var x = w / 2 % 12; x < w; x += 12) {
      c.drawLine(Offset(x, 202), Offset(x, h), grid);
    }
    // The circle: dark inside, with its own grid and cross (the figure
    // stands in front of it).
    final at = Offset(w / 2, 132);
    const rad = 112.0;
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: at, radius: rad)));
    c.drawRect(Offset.zero & s, fill(const Color(0xD914141C)));
    final fine = stroke(const Color(0x40B8C8FF), 0.8, round: false);
    for (var k = -10; k <= 10; k++) {
      c.drawLine(Offset(at.dx + k * 16, 0), Offset(at.dx + k * 16, h), fine);
      c.drawLine(Offset(0, at.dy + k * 16), Offset(w, at.dy + k * 16), fine);
    }
    // Finer and finer lines at its sides.
    for (final side in [-1.0, 1.0]) {
      for (var i = 0, x = 0.0; i < 14; i++) {
        final wide = 5.0 - i * 0.3;
        c.drawRect(
          Rect.fromLTWH(
            at.dx + side * (70 + x) - (side < 0 ? wide / 2 : 0),
            at.dy - 22,
            wide / 2,
            44,
          ),
          fill(const Color(0xB3FFFFFF)),
        );
        x += wide;
      }
    }
    c.restore();
    c.drawCircle(at, rad, stroke(const Color(0xFFFFFFFF), 2));
    c.drawCircle(at, rad - 5, stroke(const Color(0x80FFFFFF), 0.8));
    // Wedges in the corners.
    for (final corner in [
      const Offset(30, 30),
      Offset(w - 30, 30),
      Offset(30, h - 34),
      Offset(w - 30, h - 34),
    ]) {
      c.drawCircle(corner, 21, fill(const Color(0xFF17171E)));
      for (var i = 0; i < 16; i += 2) {
        c.drawArc(
          Rect.fromCircle(center: corner, radius: 19),
          i * math.pi / 8,
          math.pi / 8,
          true,
          fill(const Color(0xFFF2ECD8)),
        );
      }
      c.drawCircle(corner, 5, fill(const Color(0xFFFF5340)));
      c.drawCircle(corner, 21, stroke(const Color(0xFFFFFFFF), 1.2));
    }
    // What the recorder writes over the picture.
    void osd(String text, Offset where, {bool right = false}) {
      for (final (dx, col) in [
        (1.2, const Color(0xCC101014)),
        (0.0, const Color(0xFFD8FFD0)),
      ]) {
        final tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: Cc.pixel, fontSize: 13, color: col),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(c, where.translate(dx - (right ? tp.width : 0), dx));
        tp.dispose();
      }
    }

    osd('PLAY', const Offset(62, 20));
    c.drawPath(
      poly(const [Offset(100, 23), Offset(100, 35), Offset(110, 29)]),
      fill(const Color(0xFFD8FFD0)),
    );
    osd('SP  0:19:94', Offset(w - 60, h - 44), right: true);
    // Scan lines.
    final scan = fill(const Color(0x1F000000));
    for (var y = 0.0; y < h; y += 2) {
      c.drawRect(Rect.fromLTWH(0, y, w, 0.8), scan);
    }
  }
}
