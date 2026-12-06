// PoMo: a postmodern (Memphis) wall. Blocks of colour, a terrazzo floor,
// black-and-white patterns, and squiggles and confetti drifting past.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'kit.dart';

const _cream = Color(0xFFFFF3DC);
const _ink = Color(0xFF16141F);
const _pink = Color(0xFFFF8FB0);
const _aqua = Color(0xFF3FD9C8);
const _yellow = Color(0xFFFFD93B);
const _cobalt = Color(0xFF2F4BFF);
const _coral = Color(0xFFFF5A4E);
const _lilac = Color(0xFFB69CFF);
const _mint = Color(0xFFA8F0C8);

class PomoArt extends BackdropArt {
  const PomoArt();

  @override
  List<Plate> plates(Size s) => [Plate(s, _wall), Plate(s, _confetti)];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    final r = Offset.zero & s;
    plate(c, p[0], r, ip);
    slide(c, p[1], r, ip, dx: t * 7, dy: -t * 4);
    haze(c, s, _cream, 0.82, y: 0.5, radius: 0.5);
  }

  static void _wall(Canvas c, Size s) {
    final w = s.width, h = s.height;
    const floor = 204.0;
    c.drawRect(Offset.zero & s, fill(_cream));
    // A pink block with a grid of dots, top left.
    c.drawRect(Rect.fromLTWH(0, 0, w * 0.3, 78), fill(_pink));
    for (var y = 9.0; y < 78; y += 12) {
      for (var x = 8.0; x < w * 0.3 - 4; x += 12) {
        c.drawCircle(Offset(x, y), 1.8, fill(_ink));
      }
    }
    // A mint slab leaning behind it.
    c.drawPath(
      poly([
        Offset(w * 0.3, 0),
        Offset(w * 0.42, 0),
        Offset(w * 0.34, 118),
        Offset(w * 0.22, 118),
      ]),
      fill(_mint),
    );
    // The sun: a yellow disc over a striped one.
    final sun = Offset(w * 0.85, 54);
    c.save();
    c.clipPath(
      Path()..addOval(
        Rect.fromCircle(center: sun + const Offset(9, 9), radius: 44),
      ),
    );
    for (var y = 10.0; y < 120; y += 7) {
      c.drawRect(Rect.fromLTWH(sun.dx - 50, y, 120, 3.5), fill(_ink));
    }
    c.restore();
    c.drawCircle(sun, 44, fill(_yellow));
    // Cobalt steps coming down from the right.
    c.drawPath(
      poly([
        Offset(w, 96),
        Offset(w - 22, 96),
        Offset(w - 22, 120),
        Offset(w - 46, 120),
        Offset(w - 46, 144),
        Offset(w - 70, 144),
        Offset(w - 70, 168),
        Offset(w - 94, 168),
        Offset(w - 94, floor),
        Offset(w, floor),
      ]),
      fill(_cobalt),
    );
    // An arch of three bands in front of them.
    final arch = Offset(w * 0.73, floor);
    for (final (r, col) in [(52.0, _coral), (38.0, _cream), (24.0, _ink)]) {
      c.drawArc(
        Rect.fromCircle(center: arch, radius: r),
        math.pi,
        math.pi,
        true,
        fill(col),
      );
    }
    // An aqua quarter disc in the bottom-left corner.
    c.drawCircle(Offset(0, floor), 112, fill(_aqua));
    // A lilac column with a striped top and a ball on it.
    final col = Rect.fromLTWH(w * 0.2, 96, 24, floor - 96);
    c.drawRect(col, fill(_lilac));
    for (var y = col.top; y < col.top + 30; y += 6) {
      c.drawRect(Rect.fromLTWH(col.left, y, col.width, 3), fill(_ink));
    }
    c.drawCircle(Offset(col.center.dx, col.top - 12), 12, fill(_coral));
    // A zigzag and a squiggle on the wall.
    c.drawPath(zigzag(Offset(w * 0.34, 148), 70, 12, 5), stroke(_coral, 4));
    c.drawPath(
      squiggle(Offset(w * 0.52, 30), 86, 9, 4, 0.12),
      stroke(_ink, 4.5),
    );
    c.drawPath(
      squiggle(Offset(w * 0.58, 172), 60, 7, 3, -0.2),
      stroke(_cobalt, 4),
    );
    // The floor: terrazzo, behind a black-and-white checked skirting.
    c.drawRect(Rect.fromLTRB(0, floor, w, h), fill(const Color(0xFFFBF6EC)));
    final r = math.Random(90);
    const chips = [_pink, _cobalt, _yellow, _ink, _aqua, _coral, _lilac];
    for (var i = 0; i < w * 0.9; i++) {
      final at = Offset(r.nextDouble() * w, floor + 8 + r.nextDouble() * 60);
      final size = 2.5 + r.nextDouble() * 5 * (at.dy - floor) / 60;
      final turn = r.nextDouble() * 6.3;
      c.drawPath(
        poly([
          for (var k = 0; k < 4; k++)
            at +
                Offset(
                  math.cos(turn + k * 1.6) *
                      size *
                      (0.6 + r.nextDouble() * 0.6),
                  math.sin(turn + k * 1.6) * size * 0.5,
                ),
        ]),
        fill(chips[r.nextInt(chips.length)]),
      );
    }
    for (var x = 0.0, i = 0; x < w; x += 9, i++) {
      c.drawRect(
        Rect.fromLTWH(x, floor - 4, 9, 4.5),
        fill(i.isEven ? _ink : _cream),
      );
      c.drawRect(
        Rect.fromLTWH(x, floor + 0.5, 9, 4.5),
        fill(i.isEven ? _cream : _ink),
      );
    }
  }

  static void _confetti(Canvas c, Size s) {
    const colours = [_ink, _cobalt, _coral, _yellow, _aqua, _pink, _lilac];
    final cols = (s.width / 68).round().clamp(2, 12), rows = 4;
    final cw = s.width / cols, ch = s.height / rows;
    wrapped(c, s, () {
      final rr = math.Random(1987);
      for (var i = 0; i < cols * rows; i++) {
        final at = Offset(
          (i % cols + 0.2 + rr.nextDouble() * 0.6) * cw,
          (i ~/ cols + 0.2 + rr.nextDouble() * 0.6) * ch,
        );
        final col = colours[rr.nextInt(colours.length)];
        final turn = rr.nextDouble() * 6.3;
        switch (rr.nextInt(8)) {
          case 0:
            c.drawPath(squiggle(at, 30, 5, 3, turn), stroke(col, 3));
          case 1:
            c.drawPath(
              poly([
                for (var k = 0; k < 3; k++)
                  at +
                      Offset(
                            math.cos(turn + k * 2.1),
                            math.sin(turn + k * 2.1),
                          ) *
                          9,
              ]),
              fill(col),
            );
          case 2:
            c.drawCircle(at, 6.5, stroke(col, 3));
          case 3:
            c.drawPath(zigzag(at, 26, 6, 3, turn), stroke(col, 3));
          case 4:
            c.save();
            c.translate(at.dx, at.dy);
            c.rotate(turn);
            c.drawRect(const Rect.fromLTWH(-7, -1.6, 14, 3.2), fill(col));
            c.drawRect(const Rect.fromLTWH(-1.6, -7, 3.2, 14), fill(col));
            c.restore();
          case 5:
            c.drawArc(
              Rect.fromCircle(center: at, radius: 9),
              turn,
              math.pi,
              true,
              fill(col),
            );
          case 6:
            for (var k = 0; k < 9; k++) {
              c.drawCircle(
                at + Offset((k % 3 - 1) * 6.0, (k ~/ 3 - 1) * 6.0),
                1.6,
                fill(col),
              );
            }
          default:
            c.save();
            c.translate(at.dx, at.dy);
            c.rotate(turn);
            c.drawRect(const Rect.fromLTWH(-10, -5, 20, 10), fill(col));
            for (var x = -8.0; x < 10; x += 5) {
              c.drawRect(Rect.fromLTWH(x, -5, 2, 10), fill(_cream));
            }
            c.restore();
        }
      }
    });
  }
}

/// Doodle Folder: the cover of a school folder. Brush swooshes and a
/// laser grid, and everything a bored pen draws, drifting across it.
class DoodleFolderArt extends BackdropArt {
  const DoodleFolderArt();

  @override
  List<Plate> plates(Size s) => [Plate(s, _cover), Plate(s, _doodles)];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    final r = Offset.zero & s;
    plate(c, p[0], r, ip);
    slide(c, p[1], r, ip, dx: t * 5, dy: t * 3.5);
    haze(c, s, const Color(0xFF1B1450), 0.72, radius: 0.5);
  }

  static void _cover(Canvas c, Size s) {
    final w = s.width, h = s.height;
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(w, h),
          const [
            Color(0xFF0B8C96),
            Color(0xFF2E3FB8),
            Color(0xFF6A1FA8),
            Color(0xFFD02A8C),
          ],
          const [0, 0.42, 0.75, 1],
        ),
    );
    // A laser grid fanning out of the bottom-left corner.
    final laser = stroke(const Color(0x5958F0FF), 1);
    for (var i = 0; i <= 14; i++) {
      final a = -i * math.pi / 28;
      c.drawLine(
        Offset(0, h),
        Offset(0, h) + Offset(math.cos(a), math.sin(a)) * (w + h),
        laser,
      );
    }
    for (var rr = 30.0; rr < w; rr += 26) {
      c.drawCircle(Offset(0, h), rr, laser);
    }
    // Dry-brush swooshes: bundles of thin strokes.
    final r = math.Random(92);
    void swoosh(Offset a, Offset b, double bend, Color col, double wide) {
      for (var k = 0; k < wide; k += 2) {
        final off = Offset(0, k - wide / 2);
        final gapAt = r.nextDouble();
        final mid = Offset.lerp(a, b, 0.5)! + Offset(0, bend);
        final path = Path()
          ..moveTo(a.dx + r.nextDouble() * 14, a.dy + off.dy)
          ..quadraticBezierTo(
            mid.dx,
            mid.dy + off.dy,
            b.dx - r.nextDouble() * 22,
            b.dy + off.dy,
          );
        c.drawPath(
          path,
          stroke(col.withValues(alpha: 0.55 + gapAt * 0.4), 1.6),
        );
      }
    }

    swoosh(
      Offset(w * 0.02, 62),
      Offset(w * 0.5, 30),
      -34,
      const Color(0xFF3FF0C8),
      30,
    );
    swoosh(
      Offset(w * 0.1, 84),
      Offset(w * 0.46, 64),
      -22,
      const Color(0xFFFFE94A),
      12,
    );
    swoosh(
      Offset(w * 0.52, 236),
      Offset(w * 0.99, 196),
      30,
      const Color(0xFFFF7A3C),
      28,
    );
    swoosh(
      Offset(w * 0.6, 214),
      Offset(w * 0.95, 186),
      22,
      const Color(0xFFB8A0FF),
      12,
    );
    // Paint spatter.
    for (var i = 0; i < 70; i++) {
      c.drawCircle(
        Offset(r.nextDouble() * w, r.nextDouble() * h),
        0.6 + r.nextDouble() * r.nextDouble() * 3,
        fill(const Color(0xB3FFFFFF)),
      );
    }
  }

  static void _doodles(Canvas c, Size s) {
    const inks = [
      Color(0xFFFFFFFF),
      Color(0xFFFFE94A),
      Color(0xFFFF7AC0),
      Color(0xFF9CFF6B),
      Color(0xFF7CEBFF),
    ];
    final cols = (s.width / 54).round().clamp(2, 16), rows = 5;
    final cw = s.width / cols, ch = s.height / rows;
    wrapped(c, s, () {
      final r = math.Random(1996);
      for (var i = 0; i < cols * rows; i++) {
        final at = Offset(
          (i % cols + 0.25 + r.nextDouble() * 0.5) * cw,
          (i ~/ cols + 0.25 + r.nextDouble() * 0.5) * ch,
        );
        final pen = stroke(inks[r.nextInt(inks.length)], 1.8);
        final turn = (r.nextDouble() - 0.5) * 0.9;
        c.save();
        c.translate(at.dx, at.dy);
        c.rotate(turn);
        _doodle(c, (i * 7 + r.nextInt(3)) % 14, pen);
        c.restore();
      }
    });
  }

  /// One doodle round the origin, about 30 units across.
  static void _doodle(Canvas c, int kind, Paint pen) {
    switch (kind) {
      case 0: // A star, drawn twice.
        c.drawPath(star(Offset.zero, 12, 5), pen);
        c.drawPath(star(Offset.zero, 6, 5), pen);
      case 1:
        c.drawPath(spiral(Offset.zero, 1, 12, 2.6), pen);
      case 2: // A lightning bolt.
        c.drawPath(
          poly(const [
            Offset(2, -14),
            Offset(-7, 2),
            Offset(-1, 2),
            Offset(-4, 14),
            Offset(7, -3),
            Offset(1, -3),
          ]),
          pen,
        );
      case 3: // A heart with an arrow.
        c.drawPath(
          Path()
            ..moveTo(0, 10)
            ..cubicTo(-18, -4, -6, -14, 0, -5)
            ..cubicTo(6, -14, 18, -4, 0, 10),
          pen,
        );
        c.drawLine(const Offset(-14, 8), const Offset(14, -8), pen);
        c.drawLine(const Offset(14, -8), const Offset(8, -8), pen);
        c.drawLine(const Offset(14, -8), const Offset(12, -2), pen);
      case 4: // A box in 3D.
        c.drawRect(const Rect.fromLTWH(-11, -5, 15, 15), pen);
        c.drawRect(const Rect.fromLTWH(-4, -11, 15, 15), pen);
        for (final o in const [
          Offset(-11, -5),
          Offset(4, -5),
          Offset(-11, 10),
          Offset(4, 10),
        ]) {
          c.drawLine(o, o.translate(7, -6), pen);
        }
      case 5:
        c.drawPath(zigzag(const Offset(-14, 3), 28, 8, 4), pen);
      case 6: // A ringed planet.
        c.drawCircle(Offset.zero, 8, pen);
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 30, height: 8),
          pen,
        );
      case 7: // A spring.
        final p = Path()..moveTo(-13, 0);
        for (var k = 0; k < 5; k++) {
          p.addOval(Rect.fromLTWH(-13 + k * 5.0, -6, 8, 12));
        }
        c.drawPath(p, pen);
      case 8: // An eye.
        c.drawPath(
          Path()
            ..moveTo(-14, 0)
            ..quadraticBezierTo(0, -13, 14, 0)
            ..quadraticBezierTo(0, 13, -14, 0),
          pen,
        );
        c.drawCircle(Offset.zero, 4.5, pen);
        for (var k = -2; k <= 2; k++) {
          c.drawLine(Offset(k * 5.0, -8), Offset(k * 6.5, -13), pen);
        }
      case 9: // A flower.
        for (var k = 0; k < 6; k++) {
          final a = k * math.pi / 3;
          c.drawCircle(Offset(math.cos(a), math.sin(a)) * 7.5, 4, pen);
        }
        c.drawCircle(Offset.zero, 3, pen);
      case 10: // A crown.
        c.drawPath(
          poly(const [
            Offset(-12, 8),
            Offset(-13, -7),
            Offset(-6, 1),
            Offset(0, -10),
            Offset(6, 1),
            Offset(13, -7),
            Offset(12, 8),
          ]),
          pen,
        );
      case 11: // A music note.
        c.drawOval(const Rect.fromLTWH(-10, 4, 9, 7), pen);
        c.drawOval(const Rect.fromLTWH(4, 1, 9, 7), pen);
        c.drawLine(const Offset(-1, 7), const Offset(-1, -11), pen);
        c.drawLine(const Offset(13, 4), const Offset(13, -14), pen);
        c.drawLine(const Offset(-1, -11), const Offset(13, -14), pen);
      case 12: // A patch of checks.
        for (var k = 0; k < 16; k++) {
          final r = Rect.fromLTWH(
            -12 + (k % 4) * 6.0,
            -12 + (k ~/ 4) * 6.0,
            6,
            6,
          );
          (k % 4 + k ~/ 4).isEven
              ? c.drawRect(r, Paint()..color = pen.color)
              : c.drawRect(r, pen);
        }
      default: // An arrow that loops.
        c.drawPath(
          Path()
            ..moveTo(-14, 6)
            ..cubicTo(-4, 6, 4, -12, -3, -12)
            ..cubicTo(-10, -12, -2, 6, 13, 4),
          pen,
        );
        c.drawLine(const Offset(13, 4), const Offset(8, -1), pen);
        c.drawLine(const Offset(13, 4), const Offset(7, 8), pen);
    }
  }
}

/// Holo Foil: a sticker sheet's rainbow foil. The colours and a sheen
/// slide across a field of prisms and stars.
class HoloFoilArt extends BackdropArt {
  const HoloFoilArt();

  @override
  List<Plate> plates(Size s) => [
    Plate(s, _rainbow),
    Plate(s, _sheen),
    Plate(s, _prisms),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    final r = Offset.zero & s;
    slide(c, p[0], r, ip, dx: -t * 14);
    slide(c, p[1], r, ip, dx: t * 46);
    plate(c, p[2], r, ip);
    haze(c, s, const Color(0xFFFFFFFF), 0.5, radius: 0.5);
  }

  /// A gradient across [s] on the slant, repeating [times] across the
  /// width (so the plate wraps left to right).
  static Paint _slanted(
    Size s,
    int times,
    List<Color> colours,
    List<double> stops,
  ) {
    final gx = s.width / (1.25 * times);
    return Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(gx, gx * 0.5),
        colours,
        stops,
        TileMode.repeated,
      );
  }

  static void _rainbow(Canvas c, Size s) => c.drawRect(
    Offset.zero & s,
    _slanted(
      s,
      2,
      const [
        Color(0xFFFFA8E0),
        Color(0xFFFFF09A),
        Color(0xFFA8FFD0),
        Color(0xFF9AE4FF),
        Color(0xFFCDB0FF),
        Color(0xFFFFA8E0),
      ],
      const [0, 0.2, 0.4, 0.6, 0.8, 1],
    ),
  );

  static void _sheen(Canvas c, Size s) => c.drawRect(
    Offset.zero & s,
    _slanted(
      s,
      1,
      const [
        Color(0x00FFFFFF),
        Color(0x00FFFFFF),
        Color(0xB3FFFFFF),
        Color(0x00FFFFFF),
        Color(0x40FFFFFF),
        Color(0x00FFFFFF),
        Color(0x00FFFFFF),
      ],
      const [0, 0.3, 0.42, 0.52, 0.6, 0.68, 1],
    ),
  );

  static void _prisms(Canvas c, Size s) {
    final r = math.Random(2000);
    const a = 20.0;
    final hgt = a * math.sqrt(3) / 2;
    for (var row = 0; row * hgt < s.height; row++) {
      for (var i = -1; i * a / 2 < s.width + a; i++) {
        final up = (i + row).isEven;
        final x = i * a / 2, y = row * hgt;
        final pts = up
            ? [Offset(x, y + hgt), Offset(x + a / 2, y), Offset(x + a, y + hgt)]
            : [Offset(x, y), Offset(x + a, y), Offset(x + a / 2, y + hgt)];
        final v = r.nextDouble();
        c.drawPath(
          poly(pts),
          fill(
            v < 0.25
                ? Color.fromRGBO(120, 60, 200, 0.05 + v * 0.3)
                : Color.fromRGBO(255, 255, 255, (v - 0.25) * 0.5),
          ),
        );
      }
    }
    // Stars pressed into the foil, and glints.
    for (var i = 0; i < s.width / 22; i++) {
      final at = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      final size = 6 + r.nextDouble() * 12;
      if (i.isEven) {
        final turn = r.nextDouble();
        c.drawPath(
          star(at.translate(1.2, 1.2), size, 5, turn: turn),
          stroke(const Color(0x4D8040C0), 1.4),
        );
        c.drawPath(
          star(at, size, 5, turn: turn),
          stroke(const Color(0xCCFFFFFF), 1.6),
        );
      } else {
        c.drawPath(
          star(at, size * 0.8, 4, inner: 0.18),
          fill(const Color(0xF2FFFFFF)),
        );
      }
    }
  }
}
