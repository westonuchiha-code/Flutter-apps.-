// The street: a painted wall under a cartoon sky, and a skate park's
// concrete with stickers on it.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'kit.dart';

const _ink = Color(0xFF24123C);

/// A soft-cornered blob round [at] (a painted letter with no name).
Path _blob(Offset at, double w, double h, math.Random r, [double turn = 0]) {
  final p = Path();
  const n = 10;
  final pts = <Offset>[
    for (var i = 0; i < n; i++)
      () {
        final a = i * 2 * math.pi / n + turn;
        // (Squarish: fuller at the corners.)
        final sq = 1 + 0.22 * math.cos(a * 4 + math.pi).abs();
        final k = sq * (0.85 + r.nextDouble() * 0.3);
        return at + Offset(math.cos(a) * w / 2 * k, math.sin(a) * h / 2 * k);
      }(),
  ];
  p.moveTo((pts[0].dx + pts[n - 1].dx) / 2, (pts[0].dy + pts[n - 1].dy) / 2);
  for (var i = 0; i < n; i++) {
    final a = pts[i], b = pts[(i + 1) % n];
    p.quadraticBezierTo(a.dx, a.dy, (a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  }
  return p..close();
}

/// Tag Wall: a wall covered in painted pieces, rooftops behind it and a
/// flat cartoon sky.
class TagWallArt extends BackdropArt {
  const TagWallArt();

  static const _cloudsH = 110.0;
  static const _wallTop = 108.0, _floor = 208.0;

  @override
  List<Plate> plates(Size s) => [
    const Plate(Size(8, designHeight), _sky),
    Plate(Size(s.width, _cloudsH), _clouds),
    Plate(s, _street),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    slide(c, p[1], Rect.fromLTWH(0, -8, s.width, _cloudsH), ip, dx: t * 7);
    plate(c, p[2], Offset.zero & s, ip);
    haze(c, s, const Color(0xFFF2E8FF), 0.4, y: 0.56, radius: 0.46);
  }

  static void _sky(Canvas c, Size s) => bands(c, Offset.zero & s, const [
    Color(0xFF0FA6D8),
    Color(0xFF1FC8D0),
    Color(0xFF58E0B8),
    Color(0xFFC8F27A),
    Color(0xFFFFF08A),
  ], steps: 9);

  static void _clouds(Canvas c, Size s) => cloudBank(
    c,
    s,
    seed: 5,
    under: const Color(0xFFFFD0E8),
    outline: _ink,
    every: 110,
  );

  static void _street(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final r = math.Random(2002);
    final line = stroke(_ink, 2.2);
    // Rooftops: blocks with lit windows, a water tower, aerials.
    for (var x = -10.0; x < w;) {
      final wide = 26 + r.nextDouble() * 44, tall = 22 + r.nextDouble() * 58;
      final b = Rect.fromLTRB(x, _wallTop - tall, x + wide, _wallTop + 4);
      c.drawRect(
        b,
        fill(r.nextBool() ? const Color(0xFF7458D8) : const Color(0xFF9478F0)),
      );
      c.drawRect(
        Rect.fromLTWH(b.right - wide * 0.3, b.top, wide * 0.3, b.height),
        fill(const Color(0x33200040)),
      );
      for (var wy = b.top + 6; wy < b.bottom - 8; wy += 9) {
        for (var wx = b.left + 5; wx < b.right - 7; wx += 8) {
          if (r.nextDouble() < 0.6) {
            c.drawRect(
              Rect.fromLTWH(wx, wy, 4, 5),
              fill(
                r.nextBool()
                    ? const Color(0xFFFFF08A)
                    : const Color(0xFF4A30A8),
              ),
            );
          }
        }
      }
      c.drawRect(b, line);
      if (r.nextDouble() < 0.4) {
        // An aerial: a mast with two rabbit ears.
        final thin = stroke(_ink, 1.4);
        final tip = b.topCenter.translate(0, -9);
        c.drawLine(b.topCenter, tip, thin);
        c.drawLine(tip, tip.translate(-7, -9), thin);
        c.drawLine(tip, tip.translate(7, -9), thin);
      } else if (r.nextDouble() < 0.4 && wide > 34) {
        final t = Rect.fromLTWH(b.left + 6, b.top - 20, 16, 13);
        c.drawRect(t, fill(const Color(0xFFFF7A5A)));
        c.drawRect(t, line);
        c.drawLine(t.bottomLeft, t.bottomLeft.translate(-2, 7), line);
        c.drawLine(t.bottomRight, t.bottomRight.translate(2, 7), line);
      }
      x += wide - 2;
    }
    // Wires across the sky.
    for (final (y, sag) in [(44.0, 20.0), (58.0, 14.0)]) {
      c.drawPath(
        Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(w / 2, y + sag, w, y - 6),
        stroke(_ink, 1.2),
      );
    }
    // The wall: bricks, a pale cap.
    final wall = Rect.fromLTRB(0, _wallTop, w, _floor);
    c.drawRect(wall, fill(const Color(0xFFCDBCE4)));
    final mortar = stroke(const Color(0xFFAE9CCC), 1, round: false);
    for (var y = _wallTop + 10, row = 0; y < _floor; y += 10, row++) {
      c.drawLine(Offset(0, y), Offset(w, y), mortar);
      for (var x = row.isEven ? 0.0 : 12.0; x < w; x += 24) {
        c.drawLine(Offset(x, y - 10), Offset(x, y), mortar);
      }
    }
    c.drawRect(
      Rect.fromLTWH(0, _wallTop - 5, w, 7),
      fill(const Color(0xFFF2EAFF)),
    );
    c.drawRect(Rect.fromLTWH(0, _wallTop - 5, w, 7), line);
    // The pavement, a yellow kerb line and its joints.
    c.drawRect(Rect.fromLTRB(0, _floor, w, h), fill(const Color(0xFF6E5E96)));
    c.drawRect(Rect.fromLTWH(0, _floor, w, 5), fill(const Color(0xFFFFD23F)));
    c.drawLine(Offset(0, _floor), Offset(w, _floor), line);
    c.drawLine(Offset(0, _floor + 5), Offset(w, _floor + 5), stroke(_ink, 1.4));
    final joint = stroke(const Color(0xFF4E4074), 1.4);
    for (var i = -12; i <= 12; i++) {
      c.drawLine(
        Offset(w / 2 + i * 34.0, _floor + 5),
        Offset(w / 2 + i * 90.0, h),
        joint,
      );
    }
    c.drawLine(Offset(0, _floor + 30), Offset(w, _floor + 30), joint);

    // ---- the pieces
    // Left: four fat letters of no alphabet, lime to yellow, on a
    // magenta shadow, with an arrow and a crown.
    _piece(
      c,
      Offset(w * 0.19, 160),
      r,
      const [Color(0xFFB8FF3C), Color(0xFFFFF03C)],
      const Color(0xFFFF2E9A),
      w * 0.3,
    );
    c.drawPath(
      poly([
        Offset(w * 0.035, 196),
        Offset(w * 0.3, 190),
        Offset(w * 0.3, 184),
        Offset(w * 0.345, 195),
        Offset(w * 0.3, 205),
        Offset(w * 0.3, 199),
        Offset(w * 0.04, 203),
      ]),
      fill(const Color(0xFF28D8F0)),
    );
    c.drawPath(
      poly([
        Offset(w * 0.035, 196),
        Offset(w * 0.3, 190),
        Offset(w * 0.3, 184),
        Offset(w * 0.345, 195),
        Offset(w * 0.3, 205),
        Offset(w * 0.3, 199),
        Offset(w * 0.04, 203),
      ]),
      line,
    );
    final crown = Offset(w * 0.12, 124);
    final crownShape = poly([
      crown.translate(-11, 7),
      crown.translate(-13, -7),
      crown.translate(-5, 0),
      crown.translate(0, -10),
      crown.translate(5, 0),
      crown.translate(13, -7),
      crown.translate(11, 7),
    ]);
    c.drawPath(crownShape, fill(const Color(0xFFFFD23F)));
    c.drawPath(crownShape, line);
    // Right: a burst with an eye in it, cyan on orange.
    final burst = Offset(w * 0.82, 156);
    c.drawPath(
      star(burst.translate(4, 4), 44, 11, inner: 0.62, turn: 0.2),
      fill(_ink),
    );
    c.drawPath(
      star(burst, 44, 11, inner: 0.62, turn: 0.2),
      fill(const Color(0xFFFF8A2A)),
    );
    c.drawPath(star(burst, 44, 11, inner: 0.62, turn: 0.2), stroke(_ink, 2.6));
    c.drawPath(
      star(burst, 31, 11, inner: 0.62, turn: 0.2),
      fill(const Color(0xFF3CF0E0)),
    );
    final eye = Path()
      ..moveTo(burst.dx - 19, burst.dy)
      ..quadraticBezierTo(burst.dx, burst.dy - 17, burst.dx + 19, burst.dy)
      ..quadraticBezierTo(burst.dx, burst.dy + 17, burst.dx - 19, burst.dy);
    c.drawPath(eye, fill(const Color(0xFFFFFFFF)));
    c.drawPath(eye, line);
    c.drawCircle(burst, 6.5, fill(const Color(0xFFFF2E9A)));
    c.drawCircle(burst, 6.5, line);
    c.drawCircle(burst.translate(-2, -2), 1.8, fill(const Color(0xFFFFFFFF)));
    // Drips under both.
    for (var i = 0; i < 16; i++) {
      final left = i.isEven;
      final x = left
          ? w * (0.07 + r.nextDouble() * 0.24)
          : w * (0.74 + r.nextDouble() * 0.16);
      final from = left ? 178.0 : 186.0;
      final len = 6 + r.nextDouble() * 18;
      c.drawLine(
        Offset(x, from),
        Offset(x, from + len),
        stroke(left ? const Color(0xFFFF2E9A) : const Color(0xFFFF8A2A), 2.4),
      );
    }
    // Small things between them: stars, hearts, squiggles, posters.
    for (final (x, y, size, col) in [
      (0.36, 128.0, 9.0, Color(0xFFFF2E9A)),
      (0.65, 122.0, 7.0, Color(0xFF28D8F0)),
      (0.94, 118.0, 8.0, Color(0xFFFFF03C)),
      (0.04, 150.0, 6.0, Color(0xFFFFFFFF)),
    ]) {
      final at = Offset(w * x, y);
      c.drawPath(star(at, size, 5, turn: x * 9), fill(col));
      c.drawPath(star(at, size, 5, turn: x * 9), stroke(_ink, 1.6));
    }
    c.drawPath(
      squiggle(Offset(w * 0.36, 190), w * 0.1, 4, 4, -0.08),
      stroke(_ink, 2.4),
    );
    c.drawPath(
      squiggle(Offset(w * 0.56, 194), w * 0.1, 3.5, 5, 0.05),
      stroke(const Color(0xFFFFFFFF), 2.4),
    );
    c.drawPath(
      spiral(Offset(w * 0.64, 172), 1, 8, 2.2),
      stroke(const Color(0xFF6A3CE0), 2.2),
    );
    // Posters pasted up at the far right, one torn.
    for (final (i, col) in const [
      Color(0xFFFF5A4E),
      Color(0xFFFFF03C),
      Color(0xFF3CF0E0),
    ].indexed) {
      final pr = Rect.fromLTWH(w * 0.55 + i * 17.0 - 60, 116, 15, 21);
      if (pr.left < w * 0.38 || pr.right > w * 0.62) {
        c.drawRect(pr, fill(col));
        c.drawRect(pr, stroke(_ink, 1.4));
      }
    }
    // A misty ring of white paint where the figure stands.
    c.drawOval(
      Rect.fromCenter(center: Offset(w / 2, 160), width: 120, height: 90),
      Paint()
        ..shader = ui.Gradient.radial(Offset(w / 2, 160), 60, const [
          Color(0x66FFFFFF),
          Color(0x00FFFFFF),
        ]),
    );
  }

  /// Four fat shapes side by side, [span] wide round [at].
  static void _piece(
    Canvas c,
    Offset at,
    math.Random r,
    List<Color> colours,
    Color shadow,
    double span,
  ) {
    final shapes = [
      for (var i = 0; i < 4; i++)
        _blob(
          at.translate(
            (i - 1.5) * span / 4.4,
            (i.isEven ? -4 : 5) + r.nextDouble() * 4,
          ),
          span / 3.4,
          50 + r.nextDouble() * 12,
          r,
          r.nextDouble(),
        ),
    ];
    for (final p in shapes) {
      c.drawPath(p.shift(const Offset(5, 5)), fill(shadow));
      c.drawPath(p.shift(const Offset(5, 5)), stroke(_ink, 2.6));
    }
    for (final p in shapes) {
      final b = p.getBounds();
      c.drawPath(
        p,
        Paint()
          ..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, colours),
      );
      c.drawPath(p, stroke(_ink, 2.8));
      // A hole and a shine in each.
      c.drawOval(
        Rect.fromCenter(
          center: b.center.translate(0, 3),
          width: b.width * 0.22,
          height: b.height * 0.3,
        ),
        fill(_ink),
      );
      c.drawLine(
        b.topLeft.translate(b.width * 0.28, b.height * 0.2),
        b.topLeft.translate(b.width * 0.5, b.height * 0.14),
        stroke(const Color(0xFFFFFFFF), 2.4),
      );
    }
  }
}

/// Skate Park: a painted concrete bank under an evening sky, a fence
/// along its top, stickers slapped on.
class SkateParkArt extends BackdropArt {
  const SkateParkArt();

  static const _cloudsH = 100.0;
  static const _lip = 116.0, _floor = 196.0;

  @override
  List<Plate> plates(Size s) => [
    const Plate(Size(8, designHeight), _sky),
    Plate(Size(s.width, _cloudsH), _clouds),
    Plate(s, _park),
  ];

  @override
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip) {
    plate(c, p[0], Offset.zero & s, ip);
    slide(c, p[1], Rect.fromLTWH(0, -14, s.width, _cloudsH), ip, dx: -t * 4);
    plate(c, p[2], Offset.zero & s, ip);
    haze(c, s, const Color(0xFFF4F0FF), 0.3, y: 0.56, radius: 0.46);
  }

  static void _sky(Canvas c, Size s) => gradient(
    c,
    Offset.zero & s,
    const [
      Color(0xFF7A8CF0),
      Color(0xFFF7A8C8),
      Color(0xFFFFD9A0),
      Color(0xFFFFF0C0),
    ],
    const [0, 0.22, 0.38, 0.45],
  );

  static void _clouds(Canvas c, Size s) => cloudBank(
    c,
    s,
    seed: 11,
    body: const Color(0xFFFFF4E0),
    under: const Color(0xFFF09AC0),
    every: 120,
  );

  static void _park(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final r = math.Random(1999);
    // Trees and a fence along the top of the bank.
    for (var x = -10.0; x < w; x += 22 + r.nextDouble() * 30) {
      final rad = 12 + r.nextDouble() * 16;
      c.drawCircle(
        Offset(x, _lip - rad * 0.9),
        rad,
        fill(const Color(0xFF3C8C8A)),
      );
      c.drawCircle(
        Offset(x + rad * 0.4, _lip - rad * 0.5),
        rad * 0.8,
        fill(const Color(0xFF2A6C78)),
      );
    }
    final mesh = stroke(const Color(0x8C3A3458), 0.7, round: false);
    c.save();
    c.clipRect(Rect.fromLTRB(0, _lip - 44, w, _lip - 6));
    for (var x = -60.0; x < w + 60; x += 6) {
      c.drawLine(Offset(x, _lip - 44), Offset(x + 38, _lip - 6), mesh);
      c.drawLine(Offset(x + 38, _lip - 44), Offset(x, _lip - 6), mesh);
    }
    c.restore();
    final post = stroke(const Color(0xFF4A4468), 2, round: false);
    for (var x = w / 2 % 60 - 30; x < w; x += 60) {
      c.drawLine(Offset(x, _lip - 46), Offset(x, _lip - 6), post);
    }
    c.drawLine(Offset(0, _lip - 44), Offset(w, _lip - 44), post);
    // The deck, the steel coping, the bank and the flat.
    c.drawRect(
      Rect.fromLTRB(0, _lip - 8, w, _lip),
      fill(const Color(0xFF8E86A8)),
    );
    gradient(c, Rect.fromLTRB(0, _lip, w, _floor), const [
      Color(0xFFA9A2C0),
      Color(0xFFC4BEDA),
      Color(0xFFE0DBF0),
    ]);
    gradient(c, Rect.fromLTRB(0, _floor, w, h), const [
      Color(0xFFE0DBF0),
      Color(0xFFBDB6D2),
    ]);
    // Paint on the bank: a mint band, a salmon half sun, a yellow line.
    c.save();
    c.clipRect(Rect.fromLTRB(0, _lip + 3, w, _floor));
    c.drawPath(
      poly([
        Offset(-10, _lip),
        Offset(w * 0.2, _lip),
        Offset(w * 0.36, _floor),
        Offset(w * 0.1, _floor),
      ]),
      fill(const Color(0xD97CE8C4)),
    );
    c.drawPath(
      poly([
        Offset(w * 0.22, _lip),
        Offset(w * 0.25, _lip),
        Offset(w * 0.41, _floor),
        Offset(w * 0.38, _floor),
      ]),
      fill(const Color(0xD9FFE04A)),
    );
    final half = Offset(w * 0.8, _floor);
    for (final (rad, col) in [
      (70.0, const Color(0xE6FF9080)),
      (52.0, const Color(0xE6FFF0E0)),
      (36.0, const Color(0xE65C6CF0)),
    ]) {
      c.drawCircle(half, rad, fill(col));
    }
    c.restore();
    // Concrete: speckle, joints, cracks, wheel marks.
    for (var i = 0; i < w * 5; i++) {
      final at = Offset(r.nextDouble() * w, _lip + r.nextDouble() * (h - _lip));
      c.drawRect(
        Rect.fromLTWH(at.dx, at.dy, 1, 1),
        fill(r.nextBool() ? const Color(0x2E2A2440) : const Color(0x40FFFFFF)),
      );
    }
    final joint = stroke(const Color(0x593A3458), 1, round: false);
    for (var i = -8; i <= 8; i++) {
      final x = w / 2 + i * 62.0 + 31;
      c.drawLine(Offset(x, _lip), Offset(x, _floor), joint);
      c.drawLine(
        Offset(x, _floor),
        Offset(w / 2 + (x - w / 2) * 1.7, h),
        joint,
      );
    }
    c.drawLine(Offset(0, _floor), Offset(w, _floor), joint);
    for (final (x, y) in [(0.3, 222.0), (0.72, 240.0), (0.9, 150.0)]) {
      final crack = <Offset>[Offset(w * x, y)];
      for (var k = 0; k < 9; k++) {
        crack.add(
          crack.last.translate(
            5 + r.nextDouble() * 7,
            (r.nextDouble() - 0.5) * 9,
          ),
        );
      }
      c.drawPath(
        Path()..addPolygon(crack, false),
        stroke(const Color(0x733A3458), 0.9),
      );
    }
    for (var i = 0; i < 9; i++) {
      final x = r.nextDouble() * w;
      c.drawArc(
        Rect.fromLTWH(
          x,
          _lip + 20 + r.nextDouble() * 30,
          60 + r.nextDouble() * 80,
          60,
        ),
        math.pi * 1.1,
        math.pi * (0.3 + r.nextDouble() * 0.4),
        false,
        stroke(const Color(0x333A3458), 1.2),
      );
    }
    c.drawRect(
      Rect.fromLTWH(0, _lip - 1.5, w, 4),
      fill(const Color(0xFFF4F4FA)),
    );
    c.drawRect(
      Rect.fromLTWH(0, _lip + 2.5, w, 1.5),
      fill(const Color(0xFF5A5478)),
    );
    // Stickers, in two clumps either side of the middle.
    var kind = 0;
    for (final (x0, x1) in [(0.02, 0.33), (0.67, 0.98)]) {
      for (var i = 0; i < 9; i++) {
        final at = Offset(
          w * (x0 + (x1 - x0) * (i + r.nextDouble() * 0.6) / 9),
          _lip + 16 + r.nextDouble() * 56,
        );
        _sticker(
          c,
          at,
          9 + r.nextDouble() * 5,
          (r.nextDouble() - 0.5) * 0.9,
          kind++,
        );
      }
    }
    // A rail on the flat, and a cone.
    final rail = stroke(const Color(0xFF4A4468), 3, round: false);
    final a = Offset(w * 0.62, 232), b = Offset(w * 0.97, 222);
    c.drawLine(
      a.translate(4, 5),
      b.translate(4, 5),
      stroke(const Color(0x333A3458), 3),
    );
    for (final f in [0.08, 0.5, 0.92]) {
      final top = Offset.lerp(a, b, f)!;
      c.drawLine(top, top.translate(0, 16), rail);
    }
    c.drawLine(a, b, rail);
    c.drawLine(
      a.translate(0, -1.2),
      b.translate(0, -1.2),
      stroke(const Color(0xFFF4F4FA), 1),
    );
    final cone = Offset(w * 0.2, 246);
    c.drawOval(
      Rect.fromCenter(center: cone.translate(5, 1), width: 30, height: 7),
      fill(const Color(0x333A3458)),
    );
    c.drawRect(
      Rect.fromCenter(center: cone, width: 22, height: 4),
      fill(const Color(0xFFFF5A2E)),
    );
    c.drawPath(
      poly([
        cone.translate(-8, -2),
        cone.translate(8, -2),
        cone.translate(2, -27),
        cone.translate(-2, -27),
      ]),
      fill(const Color(0xFFFF7A3C)),
    );
    c.drawPath(
      poly([
        cone.translate(-5.6, -10),
        cone.translate(5.6, -10),
        cone.translate(4.2, -16),
        cone.translate(-4.2, -16),
      ]),
      fill(const Color(0xFFFFFFFF)),
    );
  }

  /// One sticker round [at]: a white-edged shape with a little picture.
  static void _sticker(
    Canvas c,
    Offset at,
    double size,
    double turn,
    int kind,
  ) {
    const white = Color(0xFFFFFFFF);
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: size * 2.1,
      height: size * 2.1,
    );
    void round(Color col) {
      c.drawCircle(
        const Offset(0.8, 1),
        size * 1.12,
        fill(const Color(0x402A2440)),
      );
      c.drawCircle(Offset.zero, size * 1.12, fill(white));
      c.drawCircle(Offset.zero, size * 0.95, fill(col));
    }

    void square(Color col) {
      final rr = RRect.fromRectAndRadius(box, Radius.circular(size * 0.3));
      c.drawRRect(
        rr.shift(const Offset(0.8, 1)),
        fill(const Color(0x402A2440)),
      );
      c.drawRRect(rr, fill(white));
      c.drawRRect(rr.deflate(size * 0.14), fill(col));
    }

    switch (kind % 9) {
      case 0: // A star.
        round(const Color(0xFF3848F0));
        c.drawPath(
          star(Offset.zero, size * 0.75, 5),
          fill(const Color(0xFFFFE04A)),
        );
      case 1: // A flame.
        square(_ink);
        for (final (k, col) in [
          (1.0, const Color(0xFFFF5A2E)),
          (0.55, const Color(0xFFFFE04A)),
        ]) {
          c.drawPath(
            Path()
              ..moveTo(0, -size * 0.8 * k)
              ..quadraticBezierTo(size * 0.9 * k, size * 0.1, 0, size * 0.75)
              ..quadraticBezierTo(
                -size * 0.9 * k,
                size * 0.1,
                0,
                -size * 0.8 * k,
              ),
            fill(col),
          );
        }
      case 2: // An eyeball.
        round(white);
        c.drawCircle(Offset.zero, size * 0.5, fill(const Color(0xFF1FC8B0)));
        c.drawCircle(Offset.zero, size * 0.24, fill(_ink));
        c.drawCircle(
          Offset(-size * 0.15, -size * 0.15),
          size * 0.1,
          fill(white),
        );
      case 3: // A lightning bolt.
        square(const Color(0xFFFF4FA3));
        c.drawPath(
          poly([
            Offset(size * 0.15, -size * 0.8),
            Offset(-size * 0.45, size * 0.1),
            Offset(-size * 0.05, size * 0.1),
            Offset(-size * 0.2, size * 0.8),
            Offset(size * 0.45, -size * 0.2),
            Offset(size * 0.05, -size * 0.2),
          ]),
          fill(const Color(0xFFFFE04A)),
        );
      case 4: // Checks.
        square(white);
        final q = size * 0.44;
        for (var k = 0; k < 16; k++) {
          if ((k % 4 + k ~/ 4).isEven) {
            c.drawRect(
              Rect.fromLTWH(-q * 2 + (k % 4) * q, -q * 2 + (k ~/ 4) * q, q, q),
              fill(_ink),
            );
          }
        }
      case 5: // A sunburst.
        round(const Color(0xFFFF7A3C));
        c.drawPath(
          star(Offset.zero, size * 0.85, 10, inner: 0.6),
          fill(const Color(0xFFFFE04A)),
        );
        c.drawCircle(Offset.zero, size * 0.3, fill(const Color(0xFFFF4F4F)));
      case 6: // Cherries.
        square(const Color(0xFFB8F0E0));
        final stem = stroke(const Color(0xFF2A8C5A), size * 0.14);
        c.drawLine(
          Offset(0, -size * 0.7),
          Offset(-size * 0.4, size * 0.2),
          stem,
        );
        c.drawLine(
          Offset(0, -size * 0.7),
          Offset(size * 0.4, size * 0.3),
          stem,
        );
        c.drawCircle(
          Offset(-size * 0.4, size * 0.3),
          size * 0.33,
          fill(const Color(0xFFE82A4A)),
        );
        c.drawCircle(
          Offset(size * 0.4, size * 0.4),
          size * 0.33,
          fill(const Color(0xFFE82A4A)),
        );
      case 7: // A spiral.
        round(const Color(0xFF7CE8C4));
        c.drawPath(
          spiral(Offset.zero, 0.5, size * 0.75, 2.2),
          stroke(const Color(0xFF6A3CE0), size * 0.2),
        );
      default: // A wave.
        square(const Color(0xFFFFE04A));
        for (final y in [-0.35, 0.1, 0.55]) {
          c.drawPath(
            squiggle(
              Offset(-size * 0.75, size * y),
              size * 1.5,
              size * 0.22,
              2,
            ),
            stroke(const Color(0xFF3848F0), size * 0.17),
          );
        }
    }
    c.restore();
  }
}
