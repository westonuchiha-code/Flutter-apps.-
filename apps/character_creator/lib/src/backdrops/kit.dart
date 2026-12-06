// What the backdrops are painted with: a design space 270 units tall
// (wider or narrower with the stage), plates painted once and kept as
// pictures, and the cheap moves a frame may make with them (slide, turn).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// The height of every backdrop's design space.
const double designHeight = 270;

/// One picture of a backdrop, painted once ([paint], in design units) and
/// kept as an image [size] design units big.
class Plate {
  const Plate(this.size, this.paint);
  final Size size;
  final void Function(Canvas c, Size s) paint;
}

/// A backdrop's art: the plates to paint once, and how a frame lays them
/// out (nothing in [draw] may make a picture or paint anything heavy).
abstract class BackdropArt {
  const BackdropArt();

  List<Plate> plates(Size s);

  /// Draws the frame at [t] seconds: [p] are the [plates]' pictures and
  /// [ip] the paint to draw them with.
  void draw(Canvas c, Size s, List<ui.Image> p, double t, Paint ip);
}

Paint fill(Color c) => Paint()..color = c;

Paint stroke(Color c, double w, {bool round = true}) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
  ..strokeJoin = round ? StrokeJoin.round : StrokeJoin.miter;

Rect _src(ui.Image i) =>
    Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());

/// [img] over [dst].
void plate(Canvas c, ui.Image img, Rect dst, Paint ip) =>
    c.drawImageRect(img, _src(img), dst, ip);

/// [img] (as big as [dst], made to tile) slid by [dx], [dy] and wrapped.
void slide(
  Canvas c,
  ui.Image img,
  Rect dst,
  Paint ip, {
  double dx = 0,
  double dy = 0,
}) {
  final x = dx % dst.width, y = dy % dst.height;
  c.save();
  c.clipRect(dst);
  for (final ox in x == 0 ? const [0] : const [0, -1]) {
    for (final oy in y == 0 ? const [0] : const [0, -1]) {
      plate(c, img, dst.translate(x + ox * dst.width, y + oy * dst.height), ip);
    }
  }
  c.restore();
}

/// [img] centred on [at], turned by [angle] and [size] across.
void spin(
  Canvas c,
  ui.Image img,
  Offset at,
  double size,
  double angle,
  Paint ip,
) {
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(angle);
  plate(
    c,
    img,
    Rect.fromCenter(center: Offset.zero, width: size, height: size),
    ip,
  );
  c.restore();
}

/// A soft patch of [color] behind the figure, so it reads on a busy
/// backdrop ([strength] 0-1 at its middle).
void haze(
  Canvas c,
  Size s,
  Color color,
  double strength, {
  double y = 0.52,
  double radius = 0.56,
}) {
  final at = Offset(s.width / 2, s.height * y);
  final r = s.height * radius;
  c.drawCircle(
    at,
    r,
    Paint()
      ..shader = ui.Gradient.radial(
        at,
        r,
        [
          color.withValues(alpha: strength),
          color.withValues(alpha: strength * 0.6),
          color.withValues(alpha: 0),
        ],
        const [0, 0.55, 1],
      ),
  );
}

/// Paints [paint] nine times, a tile apart, so what crosses an edge of
/// [s] comes back in at the other (a plate that slides and wraps). With
/// [vertical] false only left and right wrap.
void wrapped(Canvas c, Size s, void Function() paint, {bool vertical = true}) {
  c.save();
  c.clipRect(Offset.zero & s);
  for (var ox = -1; ox <= 1; ox++) {
    for (var oy = vertical ? -1 : 0; oy <= (vertical ? 1 : 0); oy++) {
      c.save();
      c.translate(ox * s.width, oy * s.height);
      paint();
      c.restore();
    }
  }
  c.restore();
}

Path _placed(Path p, Offset at, double angle) {
  final co = math.cos(angle), si = math.sin(angle);
  return p.transform(
    Float64List.fromList([
      co, si, 0, 0, //
      -si, co, 0, 0,
      0, 0, 1, 0,
      at.dx, at.dy, 0, 1,
    ]),
  );
}

/// A wavy line from [a], [len] long at [angle], with [waves] bumps.
Path squiggle(Offset a, double len, double amp, int waves, [double angle = 0]) {
  final p = Path()..moveTo(0, 0);
  final step = len / (waves * 2);
  for (var i = 0; i < waves * 2; i++) {
    final up = i.isEven ? -amp : amp;
    p.quadraticBezierTo(step * (i + 0.5), up, step * (i + 1), 0);
  }
  return _placed(p, a, angle);
}

/// A zigzag from [a], [len] long at [angle], with [teeth] points.
Path zigzag(Offset a, double len, double amp, int teeth, [double angle = 0]) {
  final p = Path()..moveTo(0, 0);
  final step = len / (teeth * 2);
  for (var i = 1; i <= teeth * 2; i++) {
    p.lineTo(step * i, i.isOdd ? -amp : 0);
  }
  return _placed(p, a, angle);
}

/// A star with [points] points round [at] ([inner] 0-1: how deep it cuts).
Path star(
  Offset at,
  double r,
  int points, {
  double inner = 0.45,
  double turn = 0,
}) {
  final p = Path();
  for (var i = 0; i < points * 2; i++) {
    final a = turn - math.pi / 2 + i * math.pi / points;
    final rr = i.isEven ? r : r * inner;
    final o = at + Offset(math.cos(a), math.sin(a)) * rr;
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

/// A closed shape through [pts].
Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);

/// A spiral round [at] from radius [r0] to [r1] in [turns] turns.
Path spiral(Offset at, double r0, double r1, double turns, {double start = 0}) {
  final p = Path();
  final n = (turns * 40).ceil();
  for (var i = 0; i <= n; i++) {
    final f = i / n;
    final a = start + f * turns * 2 * math.pi;
    final o = at + Offset(math.cos(a), math.sin(a)) * (r0 + (r1 - r0) * f);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p;
}

/// A puffy cloud with a flat bottom, [w] wide, its bottom-left at [at].
Path cloud(Offset at, double w, math.Random r) {
  final p = Path();
  final h = w * 0.22;
  p.addRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(at.dx, at.dy - h, w, h),
      Radius.circular(h / 2),
    ),
  );
  final n = 3 + r.nextInt(3);
  for (var i = 0; i < n; i++) {
    final f = (i + 0.5) / n;
    final rr = w * (0.13 + r.nextDouble() * 0.09) * (1 - (f - 0.5).abs());
    p.addOval(
      Rect.fromCircle(
        center: Offset(at.dx + w * (0.16 + f * 0.68), at.dy - h * 0.8),
        radius: rr + w * 0.04,
      ),
    );
  }
  return p;
}

/// A checkerboard floor seen from above it, running from the bottom of
/// [s] to the horizon at [horizon], in [a] and [b], fading to [far].
void checkerFloor(
  Canvas c,
  Size s,
  double horizon,
  Color a,
  Color b,
  Color far, {
  double tile = 0.42,
  double spread = 2.3,
  double fade = 0.9,
}) {
  final h = s.height - horizon;
  final cx = s.width / 2;
  c.save();
  c.clipRect(Rect.fromLTRB(0, horizon, s.width, s.height));
  c.drawRect(Rect.fromLTRB(0, horizon, s.width, s.height), fill(far));
  double y(double z) => horizon + h / z;
  double x(double wx, double z) => cx + wx * h * spread / z;
  for (var iz = 0; iz < 60; iz++) {
    final z0 = 1 + iz * tile, z1 = z0 + tile;
    final k = (1 - 1 / z0) * fade;
    final reach = (s.width / 2 * z1 / (h * spread) / tile).ceil() + 1;
    for (var ix = -reach; ix < reach; ix++) {
      final col = Color.lerp((ix + iz).isEven ? a : b, far, k * k)!;
      c.drawPath(
        poly([
          Offset(x(ix * tile, z0), y(z0)),
          Offset(x((ix + 1) * tile, z0), y(z0)),
          Offset(x((ix + 1) * tile, z1), y(z1)),
          Offset(x(ix * tile, z1), y(z1)),
        ]),
        fill(col),
      );
    }
  }
  c.restore();
}

/// Up and down bands of [colors] over [r] (hard steps, like an old
/// machine's sky).
void bands(Canvas c, Rect r, List<Color> colors, {int steps = 0}) {
  final n = steps == 0 ? colors.length : steps;
  final bh = r.height / n;
  for (var i = 0; i < n; i++) {
    final f = n == 1 ? 0.0 : i / (n - 1) * (colors.length - 1);
    final lo = f.floor().clamp(0, colors.length - 1);
    final hi = (lo + 1).clamp(0, colors.length - 1);
    c.drawRect(
      Rect.fromLTWH(r.left, r.top + i * bh, r.width, bh + 0.5),
      fill(Color.lerp(colors[lo], colors[hi], f - lo)!),
    );
  }
}

/// A smooth top-to-bottom gradient of [colors] over [r].
void gradient(Canvas c, Rect r, List<Color> colors, [List<double>? stops]) {
  c.drawRect(
    r,
    Paint()
      ..shader = ui.Gradient.linear(
        r.topCenter,
        r.bottomCenter,
        colors,
        stops ??
            [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)],
      ),
  );
}

/// A row of clouds over [s], made to wrap left and right: [body] with
/// [under] below, and an [outline] round them if given.
void cloudBank(
  Canvas c,
  Size s, {
  required int seed,
  Color body = const Color(0xFFFFFFFF),
  Color under = const Color(0xFFB9C8FF),
  Color? outline,
  double every = 80,
}) {
  wrapped(c, s, vertical: false, () {
    final r = math.Random(seed);
    final n = (s.width / every).round().clamp(2, 14);
    for (var i = 0; i < n; i++) {
      final w = 44 + r.nextDouble() * 70;
      final at = Offset(
        (i + r.nextDouble() * 0.7) * s.width / n,
        34 + r.nextDouble() * (s.height - 44),
      );
      final shape = r.nextInt(1 << 20);
      if (outline != null) {
        c.drawPath(
          cloud(at + const Offset(0, 1.5), w, math.Random(shape)),
          stroke(outline, 5),
        );
      }
      c.drawPath(
        cloud(at + const Offset(0, 3), w, math.Random(shape)),
        fill(under),
      );
      c.drawPath(cloud(at, w, math.Random(shape)), fill(body));
    }
  });
}

/// The ground under the curve [f] (its height at each x), checked in [a]
/// and [b], with a band of [grass] hanging over its edge.
void checkedHill(
  Canvas c,
  Size s,
  double Function(double x) f, {
  required Color a,
  required Color b,
  required Color grass,
  required Color grassLight,
  double square = 12,
  double turf = 9,
}) {
  final edge = <Offset>[
    for (var x = -4.0; x <= s.width + 4; x += 3) Offset(x, f(x)),
  ];
  final under = Path()
    ..moveTo(-4, s.height)
    ..addPolygon(edge, false)
    ..lineTo(s.width + 4, s.height)
    ..lineTo(-4, s.height)
    ..close();
  var top = s.height;
  for (final p in edge) {
    top = math.min(top, p.dy);
  }
  c.save();
  c.clipPath(under);
  c.drawRect(Offset.zero & s, fill(a));
  for (var y = top - top % square, row = 0; y < s.height; y += square, row++) {
    for (var x = row.isEven ? 0.0 : square; x < s.width; x += square * 2) {
      c.drawRect(Rect.fromLTWH(x, y, square, square), fill(b));
    }
  }
  // Darker toward the bottom, and a shadow under the turf.
  c.drawRect(
    Rect.fromLTRB(0, top, s.width, s.height),
    Paint()
      ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, s.height), const [
        Color(0x00000000),
        Color(0x40100030),
      ]),
  );
  c.drawPath(
    Path()..addPolygon([for (final p in edge) p.translate(0, turf + 3)], false),
    stroke(const Color(0x40100030), 5),
  );
  c.restore();
  final line = Path()
    ..addPolygon([for (final p in edge) p.translate(0, turf / 2)], false);
  c.drawPath(line, stroke(grass, turf));
  for (var i = 0; i < edge.length; i += 3) {
    c.drawCircle(edge[i].translate(0, turf + 1), turf * 0.42, fill(grass));
  }
  c.drawPath(
    Path()..addPolygon([for (final p in edge) p.translate(0, 1.5)], false),
    stroke(grassLight, 2.5),
  );
}

/// 0 below [a], 1 above [b], smooth between.
double ease(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}
