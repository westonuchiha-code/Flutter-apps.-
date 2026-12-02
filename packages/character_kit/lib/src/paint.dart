import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart' as pk;

import 'atlas.dart';
import 'body.dart';
import 'era.dart';
import 'geometry.dart';
import 'hair.dart';
import 'head.dart';
import 'rig.dart';
import 'spec.dart';

int _c(int v) => v.clamp(0, 255);

/// [c] with its brightness times [k].
int shade(int c, double k) => pk.argb(
  255,
  _c((pk.redOf(c) * k).round()),
  _c((pk.greenOf(c) * k).round()),
  _c((pk.blueOf(c) * k).round()),
);

/// [a] mixed towards [b] by [t].
int mix(int a, int b, double t) => pk.argb(
  255,
  _c((pk.redOf(a) + (pk.redOf(b) - pk.redOf(a)) * t).round()),
  _c((pk.greenOf(a) + (pk.greenOf(b) - pk.greenOf(a)) * t).round()),
  _c((pk.blueOf(a) + (pk.blueOf(b) - pk.blueOf(a)) * t).round()),
);

int _lum(int c) => (pk.redOf(c) * 3 + pk.greenOf(c) * 6 + pk.blueOf(c)) ~/ 10;

/// Drawing inside one rectangle of a texture with coordinates 0..1.
class Pane {
  Pane(this.px, this.size, UvRect r)
    : x0 = (r.u0 * size).round(),
      y0 = (r.v0 * size).round(),
      x1 = (r.u1 * size).round(),
      y1 = (r.v1 * size).round() {
    canvas = pk.Canvas(px, size, size, mask: pk.Rect(x0, y0, x1, y1));
  }

  final Uint32List px;
  final int size;
  final int x0, y0, x1, y1;
  late final pk.Canvas canvas;

  int get w => x1 - x0;
  int get h => y1 - y0;
  int gx(double x) => x0 + (x * w).floor();
  int gy(double y) => y0 + (y * h).floor();

  void fill(int c) => canvas.rect(x0, y0, x1 - 1, y1 - 1, c, filled: true);

  void rect(double ax, double ay, double bx, double by, int c) {
    final l = gx(ax), t = gy(ay);
    final r = math.max(l, gx(bx) - 1), b = math.max(t, gy(by) - 1);
    canvas.rect(l, t, r, b, c, filled: true);
  }

  void ellipse(double ax, double ay, double bx, double by, int c) {
    final l = gx(ax), t = gy(ay);
    canvas.ellipse(
      l,
      t,
      math.max(l, gx(bx) - 1),
      math.max(t, gy(by) - 1),
      c,
      filled: true,
    );
  }

  void line(
    double ax,
    double ay,
    double bx,
    double by,
    int c, {
    int width = 1,
  }) => canvas.line(gx(ax), gy(ay), gx(bx), gy(by), c, size: width);

  /// Changes every pixel by [f] (x, y in 0..1, the current colour).
  void each(int Function(double x, double y, int c) f) {
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        px[y * size + x] = f(
          (x - x0 + 0.5) / w,
          (y - y0 + 0.5) / h,
          px[y * size + x],
        );
      }
    }
  }

  /// A filled polygon (points in 0..1).
  void polygon(List<(double, double)> pts, int c) {
    each((x, y, old) {
      var inside = false;
      for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
        final (xi, yi) = pts[i];
        final (xj, yj) = pts[j];
        if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
          inside = !inside;
        }
      }
      return inside ? c : old;
    });
  }
}

/// Repeatable noise in 0..1 for a pixel.
double _noise(int x, int y, int seed) {
  var h = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF;
  h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF;
  return ((h ^ (h >> 16)) & 0xFFFF) / 0xFFFF;
}

const _digits = [
  '111101101101111',
  '010110010010111',
  '111001111100111',
  '111001111001111',
  '101101111001001',
  '111100111001111',
  '111100111101111',
  '111001010010010',
  '111101111101111',
  '111101111001111',
];

/// Paints the body texture page for [spec] (clothes, hands, shoes, hair,
/// pieces and the swatches the geometry asked for).
Uint32List paintAtlas(
  CharacterSpec spec,
  Wardrobe wd,
  EraStyle era,
  Swatches sw,
) {
  final s = era.atlasSize;
  final px = Uint32List(s * s);
  final o = spec.outfit;
  final skin = spec.skin;
  final seed = stableHash(spec.name);
  final fine = era.detail >= 2;
  final animal = spec.plan.animal || spec.plan == BodyPlan.mascot;
  final belly = animal ? mix(skin, 0xFFFFF4E4, 0.6) : skin;

  // ---- Torso ----
  final t = Pane(px, s, Atlas.torso);
  t.fill(skin);
  final yCollar = 1 - wd.collar, yBelt = 1 - wd.belt, yHem = 1 - wd.topHem;
  final yChest = 1 - wd.chestS;
  if (animal && spec.top != Top.armour) {
    // A lighter belly down the front.
    t.ellipse(0.36, yChest - 0.1, 0.64, 1.02, belly);
  } else if (spec.top == Top.none ||
      spec.top == Top.crop ||
      spec.top == Top.tank) {
    // Chest and stomach hints on bare skin.
    final d = shade(skin, 0.86);
    t.line(0.44, yChest + 0.06, 0.56, yChest + 0.06, d);
    t.line(0.5, yChest + 0.1, 0.5, yBelt - 0.04, d);
  }
  if (wd.pantsEnd > 0 || spec.bottom == Bottom.skirt) {
    _paintBottomsTorso(t, spec, yBelt, seed, fine);
  }
  if (spec.top != Top.none) {
    _paintTop(t, spec, yCollar, yHem, yChest, seed, fine);
  }

  // ---- Arms ----
  final a = Pane(px, s, Atlas.arm);
  a.fill(animal ? skin : skin);
  if (!animal && fine) {
    // Elbow crease and a little muscle shading.
    a.each(
      (x, y, c) =>
          (y - 0.5).abs() < 0.02 && (x - 0.5).abs() < 0.12 ? shade(c, 0.9) : c,
    );
  }
  final sleeve = wd.sleeveEnd / 2;
  if (sleeve > 0) {
    final top = spec.top == Top.armour ? 0xFF2A2C34 : o.main;
    a.rect(0, 0, 1, sleeve, top);
    if (spec.top == Top.tracksuit) {
      a.rect(0.69, 0, 0.73, sleeve, o.trim);
      a.rect(0.77, 0, 0.81, sleeve, o.trim);
    } else if (spec.top == Top.bomber) {
      a.rect(0.62, 0.1, 0.86, 0.22, shade(o.main, 0.8)); // sleeve pocket
      a.rect(0.65, 0.12, 0.83, 0.13, o.accent);
    } else if (spec.top == Top.jersey) {
      a.rect(0, sleeve - 0.07, 1, sleeve - 0.03, o.accent);
    }
    if (sleeve >= 0.99) {
      // Ribbed cuffs and creases at the elbow.
      a.rect(
        0,
        0.93,
        1,
        1,
        spec.top == Top.leather ? shade(top, 0.8) : shade(top, 0.85),
      );
      for (final yy in [0.46, 0.52, 0.56]) {
        a.line(0.35, yy, 0.65, yy + 0.02, shade(top, 0.82));
      }
    } else {
      a.rect(0, sleeve - 0.03, 1, sleeve, shade(top, 0.84)); // hem
    }
    _folds(a, top, seed, 0, sleeve);
  }
  if (spec.top == Top.tank) {
    // Nothing on the arms.
  }

  // ---- Legs ----
  final l = Pane(px, s, Atlas.leg);
  l.fill(skin);
  _paintLegs(l, spec, wd, seed, fine);

  // ---- Hands ----
  final h = Pane(px, s, Atlas.hand);
  final glove = spec.plan == BodyPlan.mascot
      ? 0xFFF4F4F0
      : spec.has(Accessory.gloves) || spec.has(Accessory.fingerless)
      ? (spec.top == Top.armour ? 0xFF3A3530 : 0xFF2A2626)
      : 0;
  h.fill(glove != 0 ? glove : skin);
  if (spec.has(Accessory.fingerless) && glove != 0) h.rect(0, 0.62, 1, 1, skin);
  if (glove != 0 && spec.plan != BodyPlan.mascot) {
    h.rect(0, 0, 1, 0.14, shade(glove, 0.75));
    h.rect(0.6, 0.3, 0.9, 0.45, shade(glove, 1.35)); // knuckle pad
  }
  final lines = shade(glove != 0 ? glove : skin, 0.78);
  for (final x in [0.125, 0.25, 0.375, 0.625, 0.75, 0.875]) {
    if (spec.plan != BodyPlan.mascot) h.line(x, 0.72, x, 1, lines);
  }

  // ---- Shoes ----
  _paintShoes(Pane(px, s, Atlas.shoe), spec, seed);

  // ---- Hair strands ----
  final hp = Pane(px, s, Atlas.hair);
  hp.fill(spec.hairColor);
  hp.each((x, y, c) {
    final n = _noise((x * 31).floor(), 0, seed);
    final band = math.exp(-math.pow((y - 0.28) / 0.12, 2)) * 0.35;
    final k = 0.82 + n * 0.3 + band * (fine ? 1 : 0.6);
    return shade(c, k);
  });

  // ---- Cloth pieces: main, bottoms, trim, accent columns ----
  final cl = Pane(px, s, Atlas.cloth);
  for (final (i, c) in [
    (0, o.main),
    (1, spec.bottom == Bottom.skirt ? o.second : o.second),
    (2, o.trim),
    (3, o.accent),
  ]) {
    cl.rect(i / 4, 0, (i + 1) / 4, 1, c);
    cl.each((x, y, old) {
      if (x < i / 4 || x >= (i + 1) / 4) return old;
      // Pleats and folds.
      final k = 0.9 + 0.1 * math.sin(x * 4 * 2 * math.pi * 2);
      return shade(old, k);
    });
  }

  // ---- Plates: armour colour, dark metal ----
  final pl = Pane(px, s, Atlas.plate);
  pl.rect(0, 0, 0.5, 1, o.accent);
  pl.rect(0.5, 0, 1, 1, 0xFF4A4E58);
  pl.each((x, y, c) => shade(c, 0.85 + 0.3 * (1 - y)));

  // ---- Swatches ----
  for (var i = 0; i < sw.colors.length; i++) {
    final cx = i % Atlas.swatchCols, cy = i ~/ Atlas.swatchCols;
    final cw = 1 / Atlas.swatchCols;
    final ch = (1 - Atlas.swatchTop) / Atlas.swatchRows;
    Pane(
      px,
      s,
      UvRect(
        cw * cx,
        Atlas.swatchTop + ch * cy,
        cw * (cx + 1),
        Atlas.swatchTop + ch * (cy + 1),
      ),
    ).fill(sw.colors[i]);
  }
  return px;
}

/// Soft diagonal fold lines on cloth.
void _folds(Pane p, int c, int seed, double from, double to) {
  final d = shade(c, 0.86);
  for (var i = 0; i < 3; i++) {
    final y =
        from +
        (to - from) * (0.25 + 0.25 * i) +
        (_noise(i, 3, seed) - 0.5) * 0.05;
    p.line(0.15 + 0.1 * i, y, 0.3 + 0.1 * i, y + 0.03, d);
  }
}

void _paintBottomsTorso(
  Pane t,
  CharacterSpec spec,
  double yBelt,
  int seed,
  bool fine,
) {
  final o = spec.outfit;
  final c = _bottomColor(spec);
  t.rect(0, yBelt, 1, 1.01, c);
  if (spec.bottom == Bottom.jeans || spec.bottom == Bottom.baggy) {
    _denim(t, seed, yBelt, 1);
    // Back pockets and the fly.
    t.rect(0.06, yBelt + 0.1, 0.17, yBelt + 0.22, shade(c, 0.85));
    t.rect(0.83, yBelt + 0.1, 0.94, yBelt + 0.22, shade(c, 0.85));
    t.line(0.52, yBelt + 0.04, 0.52, 0.94, shade(c, 0.75));
  }
  if (spec.bottom != Bottom.track && spec.bottom != Bottom.skirt) {
    // A belt with a buckle.
    t.rect(0, yBelt, 1, yBelt + 0.035, 0xFF2A2220);
    t.rect(0.47, yBelt - 0.003, 0.53, yBelt + 0.04, 0xFFD8C070);
  } else {
    t.rect(0, yBelt, 1, yBelt + 0.03, shade(c, 0.8));
    if (spec.bottom == Bottom.track) {
      t.line(0.5, yBelt + 0.03, 0.5, yBelt + 0.12, o.trim);
    }
  }
}

int _bottomColor(CharacterSpec spec) => switch (spec.bottom) {
  Bottom.fur => spec.skin,
  Bottom.armour => 0xFF2A2C34,
  _ => spec.outfit.second,
};

void _denim(Pane p, int seed, double from, double to) {
  p.each((x, y, c) {
    if (y < from || y > to) return c;
    final px = (x * p.w).floor(), py = (y * p.h).floor();
    final twill = ((px + py) % 3 == 0) ? 0.93 : 1.0;
    final n = 0.94 + _noise(px, py, seed) * 0.1;
    return shade(c, twill * n);
  });
}

void _paintTop(
  Pane t,
  CharacterSpec spec,
  double yCollar,
  double yHem,
  double yChest,
  int seed,
  bool fine,
) {
  final o = spec.outfit;
  final top = spec.top;
  final main = top == Top.armour ? 0xFF2A2C34 : o.main;
  t.rect(0, yCollar, 1, yHem, main);
  _folds(t, main, seed, yChest, yHem);
  final dark = shade(main, 0.8);
  switch (top) {
    case Top.tee || Top.crop:
      t.rect(0, yCollar, 1, yCollar + 0.025, shade(main, 0.85)); // collar band
      t.rect(0, yHem - 0.02, 1, yHem, dark);
    case Top.tank:
      // Arm holes and a scoop neck.
      t.ellipse(0.17, yCollar - 0.02, 0.33, yChest + 0.04, spec.skin);
      t.ellipse(0.67, yCollar - 0.02, 0.83, yChest + 0.04, spec.skin);
      t.ellipse(0.4, yCollar - 0.06, 0.6, yCollar + 0.09, spec.skin);
    case Top.jersey:
      t.rect(0, yCollar, 1, yCollar + 0.03, o.accent);
      t.polygon([
        (0.43, yCollar),
        (0.57, yCollar),
        (0.5, yCollar + 0.1),
      ], spec.skin);
      t.rect(0.2, yCollar + 0.05, 0.25, yHem, o.trim);
      t.rect(0.75, yCollar + 0.05, 0.8, yHem, o.trim);
      t.rect(0, yHem - 0.03, 1, yHem, o.accent);
    case Top.hoodie:
      t.rect(0, yHem - 0.045, 1, yHem, dark); // ribbed waistband
      // Kangaroo pocket.
      final py = yHem - 0.2;
      t.polygon([
        (0.36, py + 0.04),
        (0.64, py + 0.04),
        (0.68, yHem - 0.05),
        (0.32, yHem - 0.05),
      ], shade(main, 0.9));
      t.line(0.36, py + 0.04, 0.32, yHem - 0.05, dark);
      t.line(0.64, py + 0.04, 0.68, yHem - 0.05, dark);
      t.line(0.36, py + 0.04, 0.64, py + 0.04, dark);
      // Drawstrings.
      t.line(0.47, yCollar, 0.46, yCollar + 0.14, o.trim);
      t.line(0.53, yCollar, 0.54, yCollar + 0.14, o.trim);
    case Top.bomber || Top.leather:
      final leather = top == Top.leather;
      // Open front: the shirt underneath, zip edges.
      final half = leather ? 0.05 : 0.04;
      t.rect(0.5 - half, yCollar, 0.5 + half, yHem, o.trim);
      t.line(
        0.5 - half,
        yCollar,
        0.5 - half,
        yHem,
        shade(main, 0.65),
        width: fine ? 2 : 1,
      );
      t.line(
        0.5 + half,
        yCollar,
        0.5 + half,
        yHem,
        shade(main, 0.65),
        width: fine ? 2 : 1,
      );
      if (leather) {
        // Lapels and a shine down the front.
        t.polygon([
          (0.5 - half, yCollar),
          (0.36, yCollar),
          (0.5 - half, yChest),
        ], shade(main, 1.3));
        t.polygon([
          (0.5 + half, yCollar),
          (0.64, yCollar),
          (0.5 + half, yChest),
        ], shade(main, 1.3));
        t.rect(0.3, yChest - 0.05, 0.33, yHem - 0.1, shade(main, 1.25));
        t.rect(0.67, yChest - 0.05, 0.7, yHem - 0.1, shade(main, 1.25));
      } else {
        // Ribbed hem and collar with stripes.
        t.rect(0, yHem - 0.05, 1, yHem, shade(main, 0.75));
        t.rect(0, yHem - 0.035, 1, yHem - 0.025, o.accent);
        t.rect(0.58, yChest - 0.02, 0.66, yChest + 0.05, o.accent); // patch
      }
      t.rect(
        0,
        yCollar,
        1,
        yCollar + 0.03,
        leather ? shade(main, 0.7) : o.accent,
      );
    case Top.tracksuit:
      t.line(0.5, yCollar, 0.5, yHem, o.trim);
      t.rect(0.22, yCollar + 0.02, 0.25, yHem, o.trim);
      t.rect(0.75, yCollar + 0.02, 0.78, yHem, o.trim);
      t.rect(0, yCollar, 1, yCollar + 0.035, o.trim);
      t.rect(0, yHem - 0.03, 1, yHem, dark);
    case Top.armour || Top.none:
  }
  // Prints on the chest.
  if (top != Top.armour && top != Top.none) {
    final cx = top.open ? 0.33 : 0.5; // on the left side of an open jacket
    final big = top.open ? 0.55 : 1.0;
    final y = yChest - 0.02;
    final sz = 0.11 * big;
    final ink = o.accent;
    switch (spec.print) {
      case Print.logo:
        t.ellipse(cx - sz, y - sz * 0.8, cx + sz, y + sz * 1.2, ink);
        t.ellipse(
          cx - sz * 0.6,
          y - sz * 0.45,
          cx + sz * 0.6,
          y + sz * 0.85,
          main,
        );
        t.rect(cx - sz * 0.15, y - sz * 0.6, cx + sz * 0.15, y + sz, ink);
      case Print.stripes:
        for (var i = 0; i < 3; i++) {
          t.rect(0, y - 0.06 + i * 0.07, 1, y - 0.035 + i * 0.07, ink);
        }
      case Print.number:
        _number(
          t,
          (stableHash(spec.name) % 89) + 10,
          cx,
          y + 0.04,
          sz * 1.6,
          ink,
        );
        if (!top.open) {
          _number(
            t,
            (stableHash(spec.name) % 89) + 10,
            0.0,
            y + 0.04,
            sz * 1.6,
            ink,
            wrap: true,
          );
        }
      case Print.bolt:
        t.polygon([
          (cx + sz * 0.2, y - sz * 1.1),
          (cx - sz * 0.6, y + sz * 0.15),
          (cx - sz * 0.05, y + sz * 0.15),
          (cx - sz * 0.3, y + sz * 1.3),
          (cx + sz * 0.6, y - sz * 0.1),
          (cx + sz * 0.05, y - sz * 0.1),
          (cx + sz * 0.35, y - sz * 1.1),
        ], ink);
      case Print.star:
        final pts = <(double, double)>[];
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? sz : sz * 0.42;
          final a = -math.pi / 2 + i * math.pi / 5;
          pts.add((
            cx + math.cos(a) * r * 0.9,
            y + 0.02 + math.sin(a) * r * 1.2,
          ));
        }
        t.polygon(pts, ink);
      case Print.grid:
        t.each((x, yy, c) {
          if (yy < yCollar + 0.02 || yy > yHem - 0.02) return c;
          final gx = (x * 24) % 1, gy = (yy * 24) % 1;
          return gx < 0.12 || gy < 0.12 ? mix(c, ink, 0.6) : c;
        });
      case Print.plain:
    }
  }
}

void _number(
  Pane p,
  int n,
  double cx,
  double cy,
  double h,
  int c, {
  bool wrap = false,
}) {
  final digits = '$n'.split('').map(int.parse).toList();
  final dw = h * 0.42, gap = h * 0.12;
  final total = digits.length * dw + (digits.length - 1) * gap;
  for (var i = 0; i < digits.length; i++) {
    final x0 = cx - total / 2 + i * (dw + gap);
    final bits = _digits[digits[i]];
    for (var r = 0; r < 5; r++) {
      for (var k = 0; k < 3; k++) {
        if (bits[r * 3 + k] != '1') continue;
        for (final off in wrap ? [0.0, 1.0] : [0.0]) {
          p.rect(
            x0 + k * dw / 3 + off,
            cy - h / 2 + r * h / 5,
            x0 + (k + 1) * dw / 3 + off,
            cy - h / 2 + (r + 1) * h / 5,
            c,
          );
        }
      }
    }
  }
}

void _paintLegs(Pane l, CharacterSpec spec, Wardrobe wd, int seed, bool fine) {
  final o = spec.outfit;
  final c = _bottomColor(spec);
  final end = wd.pantsEnd / 2;
  if (spec.bottom == Bottom.fur) {
    l.fill(spec.skin);
  } else if (end > 0) {
    l.rect(0, 0, 1, math.min(1, end + 0.01), c);
    switch (spec.bottom) {
      case Bottom.jeans || Bottom.baggy || Bottom.shorts:
        _denim(l, seed, 0, end);
        // Fading on the thighs and knees, seams, stacking at the bottom.
        l.each((x, y, col) {
          if (y > end) return col;
          final front = math.exp(-math.pow((x - 0.5) / 0.14, 2));
          final thigh = math.exp(-math.pow((y - 0.2) / 0.1, 2));
          final knee = math.exp(-math.pow((y - 0.5) / 0.05, 2));
          return mix(col, 0xFFC8D8E8, (thigh * 0.18 + knee * 0.12) * front);
        });
        l.line(0.75, 0, 0.75, end, shade(c, 0.72));
        l.line(0.25, 0.05, 0.25, end, shade(c, 0.8));
        final folds = spec.bottom == Bottom.baggy ? 5 : 2;
        for (var i = 0; i < folds; i++) {
          final y = end - 0.03 - i * 0.045;
          l.line(0.3, y, 0.5, y - 0.02, shade(c, 0.78));
          l.line(0.5, y - 0.02, 0.72, y + 0.005, shade(c, 0.78));
        }
      case Bottom.cargo:
        l.rect(0.63, 0.26, 0.88, 0.44, shade(c, 0.9));
        l.rect(0.63, 0.26, 0.88, 0.29, shade(c, 0.78));
        l.line(0.63, 0.26, 0.63, 0.44, shade(c, 0.75));
        l.line(0.88, 0.26, 0.88, 0.44, shade(c, 0.75));
        l.line(0.75, 0, 0.75, end, shade(c, 0.8));
        for (final y in [0.52, 0.56]) {
          l.line(0.38, y, 0.62, y, shade(c, 0.84));
        }
      case Bottom.track:
        l.rect(0.7, 0, 0.73, end, o.trim);
        l.rect(0.77, 0, 0.8, end, o.trim);
        l.rect(0, end - 0.05, 1, end, shade(c, 0.8));
      case Bottom.armour:
        l.line(0.5, 0, 0.5, end, shade(c, 1.3));
      case Bottom.skirt || Bottom.fur:
    }
    if (spec.bottom == Bottom.shorts) {
      l.rect(0, end - 0.03, 1, end, shade(c, 0.8));
    }
  }
  if (spec.bottom == Bottom.shorts || spec.bottom == Bottom.skirt) {
    // Socks.
    l.rect(0, 0.88, 1, 1, o.trim);
    l.rect(0, 0.9, 1, 0.915, o.accent);
  }
  final top = wd.shoeTop / 2;
  if (top < 0.99) {
    final boot = spec.shoes == Shoes.boots;
    final sc = boot ? _bootColor(spec) : o.accent;
    l.rect(0, top, 1, 1, sc);
    l.rect(0, top, 1, top + 0.03, shade(sc, boot ? 0.75 : 1.2));
    // Laces up the front.
    for (var y = top + 0.04; y < 0.98; y += 0.05) {
      l.line(0.44, y, 0.56, y + 0.025, boot ? 0xFFB09070 : o.trim);
    }
    if (!boot) l.ellipse(0.66, top + 0.06, 0.84, top + 0.16, o.trim);
  }
}

int _bootColor(CharacterSpec spec) =>
    spec.top == Top.armour ? 0xFF3A3530 : 0xFF4A3424;

void _paintShoes(Pane p, CharacterSpec spec, int seed) {
  final o = spec.outfit;
  switch (spec.shoes) {
    case Shoes.sneakers:
      p.fill(o.trim);
      p.each((x, y, c) => (x < 0.2 || x > 0.8) ? 0xFFF4F0E8 : c);
      // Swoosh on both sides, a coloured heel, laces.
      for (final cx in [0.3, 0.7]) {
        p.polygon([
          (cx - 0.07, 0.25),
          (cx + 0.05, 0.75),
          (cx + 0.03, 0.8),
          (cx - 0.1, 0.35),
        ], o.accent);
      }
      p.rect(0, 0, 1, 0.14, o.accent);
      for (var y = 0.3; y < 0.72; y += 0.08) {
        p.line(0.43, y, 0.57, y + 0.04, shade(o.trim, 0.7));
      }
      p.each(
        (x, y, c) =>
            (x < 0.18 || x > 0.82) && (x < 0.14 || x > 0.86) ? 0xFF8A6A4A : c,
      );
    case Shoes.highTops:
      p.fill(o.accent);
      p.each((x, y, c) => (x < 0.2 || x > 0.8) ? 0xFFF0ECE0 : c);
      p.rect(0.3, 0.82, 0.7, 1, 0xFFF0ECE0); // toe cap
      for (var y = 0.3; y < 0.75; y += 0.08) {
        p.line(0.43, y, 0.57, y + 0.04, o.trim);
      }
    case Shoes.boots:
      final b = _bootColor(spec);
      p.fill(b);
      p.each((x, y, c) {
        if (x < 0.17 || x > 0.83) return 0xFF1E1A18;
        return shade(
          c,
          0.9 +
              0.2 * math.exp(-math.pow((x - 0.5) / 0.15, 2)) +
              (y > 0.8 ? 0.1 : 0),
        );
      });
      for (var y = 0.2; y < 0.6; y += 0.08) {
        p.line(0.44, y, 0.56, y + 0.04, 0xFFB09070);
      }
    case Shoes.big:
      p.fill(o.accent);
      p.each(
        (x, y, c) =>
            (x < 0.2 || x > 0.8) ? 0xFFF4F0E8 : shade(c, 0.95 + 0.15 * y),
      );
      p.rect(0.2, 0.3, 0.8, 0.38, o.trim); // strap
      p.rect(0.44, 0.27, 0.56, 0.41, 0xFFE8C040); // buckle
    case Shoes.paws:
      p.fill(spec.skin);
      for (final x in [0.42, 0.5, 0.58]) {
        p.line(x, 0.8, x, 1, shade(spec.skin, 0.7));
      }
      p.each((x, y, c) => (x < 0.15 || x > 0.85) ? 0xFF3A2A28 : c);
  }
}

// ---------------------------------------------------------------- faces --

/// Paints the head texture for [spec] wearing [e]: the face (seen from
/// the front, the hairline painted on), plus swatches.
Uint32List paintHead(
  CharacterSpec spec,
  HeadShape shape,
  EraStyle era,
  Expression e,
) {
  final f = era.faceSize;
  final px = Uint32List(f * f);
  final skin = spec.skin;
  final hairC = spec.hairColor;
  final animal = spec.plan.animal;
  final light = animal
      ? (spec.plan == BodyPlan.bear
            ? mix(skin, 0xFFE8D0A8, 0.45)
            : mix(skin, 0xFFFFF8F0, 0.78))
      : mix(skin, 0xFFFFFFFF, 0.2);
  final face = Pane(px, f, const UvRect(0, 0, HeadTex.faceU, 1));
  final seed = stableHash(spec.name);
  // Swatches column.
  Pane(px, f, const UvRect(HeadTex.faceU, 0, 1, 0.25)).fill(skin);
  Pane(
    px,
    f,
    const UvRect(HeadTex.faceU, 0.25, 1, 0.5),
  ).fill(_hairSwatch(spec));
  Pane(px, f, const UvRect(HeadTex.faceU, 0.5, 1, 0.75)).fill(light);
  Pane(px, f, const UvRect(HeadTex.faceU, 0.75, 1, 1)).fill(0xFF1E1618);

  if (spec.plan == BodyPlan.robot) {
    _robotFace(face, spec, e);
    return px;
  }
  final hh = shape.hh, half = shape.faceHalf;
  // Face coordinates: X in head heights (- right .. + left), F 0 chin .. 1 crown.
  double fx(double x) => 0.5 + x / (half / hh) * 0.5;
  double fy(double fv) => 1 - fv;

  face.fill(skin);
  // Soft modelling: darker towards the edges, under the brow, under the chin.
  face.each((x, y, c) {
    final xx = (x - 0.5) * 2 * (half / hh); // head heights
    final fv = 1 - y;
    final (hw, _, _, _, _) = shape.at(fv);
    final edge = (xx.abs() / math.max(0.05, hw)).clamp(0.0, 1.2);
    var k = 1.0 - math.max(0.0, edge - 0.55) * 0.35;
    if (fv < 0.12) k *= 0.9;
    return shade(c, k);
  });
  if (!animal && spec.plan != BodyPlan.mascot) {
    // Hair on the scalp, following the hairline.
    final style = spec.hair;
    face.each((x, y, c) {
      final xx = (x - 0.5) * 2 * (half / hh);
      final fv = 1 - y;
      final (hw, _, _, _, _) = shape.at(fv);
      final sn = (xx / math.max(0.05, hw)).clamp(-1.0, 1.0);
      final phi = math.asin(sn);
      final line = HeadShape.hairline(style, phi);
      if (fv < line) return c;
      final n = _noise((x * 40).floor(), (y * 9).floor(), seed);
      final hc = _hairSwatch(spec);
      if (style == HairStyle.fade || style == HairStyle.mohawk) {
        // Short at the edges: skin shows through.
        final depth = ((fv - line) / 0.08).clamp(0.0, 1.0);
        return mix(c, hc, 0.55 + 0.45 * depth * (0.8 + 0.2 * n));
      }
      return shade(hc, 0.9 + 0.2 * n);
    });
    // Sideburns for short hair.
    if (spec.body.shape < 0.5 &&
        (style == HairStyle.fade ||
            style == HairStyle.spiky ||
            style == HairStyle.swept)) {
      for (final s in [-1.0, 1.0]) {
        final x = fx(s * 0.33);
        face.rect(
          math.min(x, x + s * 0.04),
          fy(0.66),
          math.max(x, x + s * 0.04),
          fy(0.5),
          mix(skin, hairC, 0.7),
        );
      }
    }
  }
  if (animal) {
    _animalFace(face, spec, shape, e, light, fx, fy, era);
  } else if (spec.plan == BodyPlan.mascot) {
    _cartoonFace(face, spec, e, fx, fy, era);
  } else {
    _humanFace(face, spec, shape, e, fx, fy, era);
  }
  return px;
}

int _hairSwatch(CharacterSpec spec) =>
    spec.plan.animal || spec.plan == BodyPlan.mascot
    ? shade(spec.skin, 0.9)
    : spec.hairColor;

void _humanFace(
  Pane p,
  CharacterSpec spec,
  HeadShape shape,
  Expression e,
  double Function(double) fx,
  double Function(double) fy,
  EraStyle era,
) {
  final skin = spec.skin;
  final fem = spec.body.shape;
  final fine = era.detail >= 2;
  final n64 = era.detail == 1;
  final big = (n64 ? 1.2 : 1.0) * (1.12 + 0.1 * fem); // game faces: big eyes
  final dark = _lum(skin) < 90;
  final line = dark ? 0xFF140C0A : 0xFF2A1A16;
  final brow = mix(spec.hairColor, 0xFF000000, 0.25);
  final lid = shade(skin, 0.78);
  final white = 0xFFF2EEE6;
  final ew = 0.075 * big, eh = 0.04 * big * (e == Expression.shout ? 1.3 : 1);
  const ey = 0.545, ex = 0.158;

  // Cheekbones and the nose's shadow (lit from the left of the picture).
  p.ellipse(fx(-0.29), fy(0.47), fx(-0.17), fy(0.36), shade(skin, 0.93));
  p.ellipse(fx(0.17), fy(0.47), fx(0.29), fy(0.36), shade(skin, 0.95));
  p.rect(fx(-0.045), fy(0.55), fx(-0.022), fy(0.43), shade(skin, 0.88));
  if (fine) {
    p.ellipse(
      fx(-0.2),
      fy(0.38),
      fx(-0.11),
      fy(0.33),
      mix(skin, 0xFFE07070, 0.12),
    );
    p.ellipse(
      fx(0.11),
      fy(0.38),
      fx(0.2),
      fy(0.33),
      mix(skin, 0xFFE07070, 0.12),
    );
  }
  // Nostrils.
  p.rect(fx(-0.045), fy(0.418), fx(-0.025), fy(0.4), shade(skin, 0.6));
  p.rect(fx(0.025), fy(0.418), fx(0.045), fy(0.4), shade(skin, 0.6));

  for (final side in [-1.0, 1.0]) {
    final cx = side * ex;
    final l = fx(cx - ew), r = fx(cx + ew);
    var top = fy(ey + eh), bot = fy(ey - eh);
    // Brows.
    final (bi, bo) = switch (e) {
      Expression.shout => (0.615, 0.66),
      Expression.cool => (0.615, 0.62),
      Expression.smile => (0.655, 0.645),
      _ => (0.645, 0.655),
    };
    final bw = fem > 0.5 ? 1 : (fine ? 3 : 2);
    final inner = fx(side * (ex - ew * 0.9)),
        outer = fx(side * (ex + ew * 1.15));
    p.line(inner, fy(bi), outer, fy(bo), brow, width: bw);
    if (e == Expression.blink) {
      p.line(
        l,
        fy(ey - eh * 0.1),
        r,
        fy(ey - eh * 0.1),
        line,
        width: fine ? 2 : 1,
      );
      p.line(l, fy(ey - eh * 0.1), (l + r) / 2, fy(ey - eh * 0.45), line);
      p.line(r, fy(ey - eh * 0.1), (l + r) / 2, fy(ey - eh * 0.45), line);
      continue;
    }
    if (e == Expression.smile) bot = fy(ey - eh * 0.35);
    // Eye white, iris (looking slightly to camera), pupil, shine.
    p.ellipse(l, top, r, bot, white);
    final ir = ew * 0.52;
    p.ellipse(
      fx(cx - ir),
      fy(ey + ir * 1.0),
      fx(cx + ir),
      fy(ey - ir * 1.05),
      spec.eyeColor,
    );
    if (fine) {
      p.ellipse(
        fx(cx - ir * 0.45),
        fy(ey + ir * 0.45),
        fx(cx + ir * 0.45),
        fy(ey - ir * 0.5),
        0xFF0A0808,
      );
      p.rect(
        fx(cx - ir * 0.5),
        fy(ey + ir * 0.7),
        fx(cx - ir * 0.1),
        fy(ey + ir * 0.3),
        0xFFFFFFFF,
      );
    } else if (n64) {
      p.rect(
        fx(cx - ir * 0.4),
        fy(ey + ir * 0.5),
        fx(cx),
        fy(ey + ir * 0.1),
        0xFFFFFFFF,
      );
    }
    // Lids over the top (half shut for "cool").
    if (e == Expression.cool) {
      p.rect(l, top, r, fy(ey + eh * 0.05), lid);
      top = fy(ey + eh * 0.05);
    }
    if (e == Expression.smile) {
      p.rect(l, bot, r, fy(ey - eh * 1.1), skin);
    }
    p.line(l, top, r, top, line, width: fine ? 2 : 1);
    // Outer corner flick (lashes for the feminine shape).
    final oc = side > 0 ? r : l;
    p.line(
      oc,
      top,
      oc + side * (fem > 0.5 ? 0.03 : 0.015),
      top - 0.012,
      line,
      width: fem > 0.5 && fine ? 2 : 1,
    );
    if (fine) p.line(l, bot, r, bot, shade(skin, 0.82));
  }

  // Mouth.
  final lip = spec.lips != 0
      ? spec.lips
      : mix(shade(skin, 0.78), 0xFFB04848, 0.3);
  final mline = mix(lip, 0xFF200808, 0.6);
  const my = 0.29;
  final mw = 0.1 * (n64 ? 1.15 : 1);
  switch (e) {
    case Expression.smile:
      p.ellipse(fx(-mw), fy(my + 0.025), fx(mw), fy(my - 0.055), mline);
      p.rect(
        fx(-mw * 0.8),
        fy(my + 0.02),
        fx(mw * 0.8),
        fy(my - 0.005),
        0xFFF4F0E8,
      );
      p.rect(
        fx(-mw - 0.01),
        fy(my + 0.03),
        fx(mw + 0.01),
        fy(my + 0.012),
        skin,
      );
      p.line(
        fx(-mw - 0.01),
        fy(my + 0.02),
        fx(-mw + 0.01),
        fy(my + 0.005),
        mline,
      );
      p.line(
        fx(mw + 0.01),
        fy(my + 0.02),
        fx(mw - 0.01),
        fy(my + 0.005),
        mline,
      );
    case Expression.shout:
      p.ellipse(
        fx(-mw * 0.9),
        fy(my + 0.04),
        fx(mw * 0.9),
        fy(my - 0.1),
        0xFF2A0A0C,
      );
      p.rect(
        fx(-mw * 0.7),
        fy(my + 0.035),
        fx(mw * 0.7),
        fy(my + 0.01),
        0xFFF4F0E8,
      );
      p.ellipse(
        fx(-mw * 0.5),
        fy(my - 0.05),
        fx(mw * 0.5),
        fy(my - 0.1),
        0xFFB04050,
      );
    case Expression.cool:
      p.line(
        fx(-mw * 0.8),
        fy(my),
        fx(mw * 0.9),
        fy(my + 0.018),
        mline,
        width: fine ? 2 : 1,
      );
      p.rect(fx(-mw * 0.5), fy(my - 0.012), fx(mw * 0.5), fy(my - 0.03), lip);
    case _:
      p.rect(fx(-mw * 0.6), fy(my - 0.008), fx(mw * 0.6), fy(my - 0.032), lip);
      p.line(fx(-mw), fy(my), fx(mw), fy(my), mline, width: fine ? 2 : 1);
  }
  if (fem > 0.5 && e != Expression.shout) {
    p.rect(fx(-mw * 0.8), fy(my + 0.02), fx(mw * 0.8), fy(my + 0.004), lip);
  }
  // Chin shadow.
  p.rect(fx(-0.06), fy(0.17), fx(0.06), fy(0.15), shade(skin, 0.9));
}

void _cartoonFace(
  Pane p,
  CharacterSpec spec,
  Expression e,
  double Function(double) fx,
  double Function(double) fy,
  EraStyle era,
) {
  final fine = era.detail >= 2;
  final white = 0xFFFAF8F2;
  for (final side in [-1.0, 1.0]) {
    final cx = side * 0.13;
    if (e == Expression.blink) {
      p.line(
        fx(cx - 0.1),
        fy(0.6),
        fx(cx + 0.1),
        fy(0.6),
        0xFF101010,
        width: fine ? 3 : 1,
      );
      continue;
    }
    final tall = e == Expression.shout ? 0.17 : 0.14;
    p.ellipse(
      fx(cx - 0.11),
      fy(0.6 + tall),
      fx(cx + 0.11),
      fy(0.6 - tall * 0.8),
      0xFF101010,
    );
    p.ellipse(
      fx(cx - 0.095),
      fy(0.6 + tall - 0.015),
      fx(cx + 0.095),
      fy(0.6 - tall * 0.8 + 0.015),
      white,
    );
    final pupilX = cx + side * -0.02;
    final top = e == Expression.cool ? 0.62 : 0.66;
    p.ellipse(
      fx(pupilX - 0.05),
      fy(top),
      fx(pupilX + 0.05),
      fy(0.55),
      spec.eyeColor,
    );
    p.ellipse(
      fx(pupilX - 0.03),
      fy(top - 0.02),
      fx(pupilX + 0.03),
      fy(0.57),
      0xFF080808,
    );
    p.rect(
      fx(pupilX - 0.03),
      fy(top - 0.01),
      fx(pupilX),
      fy(top - 0.035),
      0xFFFFFFFF,
    );
    if (e == Expression.cool) {
      p.rect(
        fx(cx - 0.11),
        fy(0.6 + tall + 0.02),
        fx(cx + 0.11),
        fy(0.63),
        shade(spec.skin, 0.85),
      );
    }
  }
  final my = 0.3;
  switch (e) {
    case Expression.shout:
      p.ellipse(fx(-0.12), fy(my + 0.06), fx(0.12), fy(my - 0.12), 0xFF3A0A10);
      p.ellipse(fx(-0.07), fy(my - 0.04), fx(0.07), fy(my - 0.11), 0xFFE05060);
    case Expression.smile:
      p.ellipse(fx(-0.16), fy(my + 0.04), fx(0.16), fy(my - 0.1), 0xFF3A0A10);
      p.rect(fx(-0.17), fy(my + 0.05), fx(0.17), fy(my), spec.skin);
      p.ellipse(fx(-0.07), fy(my - 0.04), fx(0.07), fy(my - 0.095), 0xFFE05060);
    case _:
      p.line(
        fx(-0.12),
        fy(my),
        fx(0.12),
        fy(my - 0.02),
        0xFF3A0A10,
        width: fine ? 2 : 1,
      );
  }
}

void _animalFace(
  Pane p,
  CharacterSpec spec,
  HeadShape shape,
  Expression e,
  int light,
  double Function(double) fx,
  double Function(double) fy,
  EraStyle era,
) {
  final fine = era.detail >= 2;
  final plan = spec.plan;
  final cat = plan == BodyPlan.cat || plan == BodyPlan.fox;
  // Light cheeks and muzzle base, a darker brow mask (foxes).
  if (plan == BodyPlan.fox || plan == BodyPlan.cat) {
    p.polygon([
      (fx(-0.45), fy(0.5)),
      (fx(-0.1), fy(0.42)),
      (fx(0), fy(0.1)),
      (fx(-0.4), fy(0.12)),
    ], light);
    p.polygon([
      (fx(0.45), fy(0.5)),
      (fx(0.1), fy(0.42)),
      (fx(0), fy(0.1)),
      (fx(0.4), fy(0.12)),
    ], light);
  } else {
    p.ellipse(fx(-0.25), fy(0.48), fx(0.25), fy(0.05), light);
  }
  final iris = spec.eyeColor;
  for (final side in [-1.0, 1.0]) {
    final cx = side * 0.19;
    const ey = 0.58;
    final w = 0.095, h = e == Expression.shout ? 0.085 : 0.07;
    if (e == Expression.blink) {
      p.line(
        fx(cx - w),
        fy(ey),
        fx(cx + w),
        fy(ey - 0.015),
        0xFF101010,
        width: fine ? 2 : 1,
      );
      continue;
    }
    // Slanted almond eyes for cats and foxes, round for bears and dogs.
    if (cat) {
      p.polygon([
        (fx(cx - side * w), fy(ey - h * 0.6)),
        (fx(cx), fy(ey + h)),
        (fx(cx + side * w * 1.1), fy(ey + h * 0.7)),
        (fx(cx + side * w * 0.6), fy(ey - h * 0.8)),
      ], 0xFF101010);
      p.ellipse(
        fx(cx - w * 0.6),
        fy(ey + h * 0.65),
        fx(cx + w * 0.6),
        fy(ey - h * 0.55),
        iris,
      );
      p.ellipse(
        fx(cx - w * 0.15),
        fy(ey + h * 0.6),
        fx(cx + w * 0.15),
        fy(ey - h * 0.5),
        0xFF080808,
      );
    } else {
      p.ellipse(
        fx(cx - w * 0.8),
        fy(ey + h),
        fx(cx + w * 0.8),
        fy(ey - h),
        0xFF101010,
      );
      p.ellipse(
        fx(cx - w * 0.6),
        fy(ey + h * 0.75),
        fx(cx + w * 0.6),
        fy(ey - h * 0.75),
        iris,
      );
      p.ellipse(
        fx(cx - w * 0.3),
        fy(ey + h * 0.4),
        fx(cx + w * 0.3),
        fy(ey - h * 0.4),
        0xFF080808,
      );
    }
    if (e == Expression.smile) {
      // Happy: the lower lids push up.
      p.ellipse(
        fx(cx - w * 1.1),
        fy(ey - h * 0.25),
        fx(cx + w * 1.1),
        fy(ey - h * 1.6),
        spec.plan == BodyPlan.fox || spec.plan == BodyPlan.cat
            ? light
            : spec.skin,
      );
    }
    p.rect(
      fx(cx - w * 0.35),
      fy(ey + h * 0.55),
      fx(cx - w * 0.05),
      fy(ey + h * 0.2),
      0xFFFFFFFF,
    );
    if (e == Expression.cool) {
      p.rect(
        fx(cx - w * 1.1),
        fy(ey + h * 1.2),
        fx(cx + w * 1.1),
        fy(ey + h * 0.1),
        shade(spec.skin, 0.85),
      );
      p.line(
        fx(cx - w),
        fy(ey + h * 0.1),
        fx(cx + w),
        fy(ey + h * 0.1),
        0xFF101010,
      );
    }
    // Brow tuft.
    final by = e == Expression.shout ? 0.72 : 0.7;
    p.line(
      fx(cx - side * w * 0.6),
      fy(by - (e == Expression.shout ? 0.03 : 0)),
      fx(cx + side * w * 0.6),
      fy(by),
      shade(spec.skin, 0.6),
      width: fine ? 2 : 1,
    );
  }
  // Mouth (under the muzzle, seen when it opens).
  if (e == Expression.shout) {
    p.ellipse(
      fx(-0.12),
      fy(0.2),
      fx(0.12),
      fy(e == Expression.shout ? 0.04 : 0.12),
      0xFF3A0A10,
    );
  }
}

void _robotFace(Pane p, CharacterSpec spec, Expression e) {
  final glow = spec.eyeColor;
  p.fill(0xFF101418);
  p.each(
    (x, y, c) => (y * p.h).floor().isEven ? shade(c, 1.25) : c,
  ); // scan lines
  const ey = 0.42;
  for (final side in [-1.0, 1.0]) {
    final cx = 0.5 + side * 0.2;
    switch (e) {
      case Expression.blink:
        p.rect(cx - 0.1, ey + 0.02, cx + 0.1, ey + 0.05, glow);
      case Expression.smile:
        p.line((cx - 0.1), ey + 0.04, cx, ey - 0.04, glow, width: 2);
        p.line(cx, ey - 0.04, cx + 0.1, ey + 0.04, glow, width: 2);
      case Expression.cool:
        p.rect(cx - 0.11, ey - 0.0, cx + 0.11, ey + 0.05, glow);
      case Expression.shout:
        p.ellipse(cx - 0.1, ey - 0.08, cx + 0.1, ey + 0.1, glow);
        p.ellipse(cx - 0.05, ey - 0.03, cx + 0.05, ey + 0.05, 0xFF101418);
      case Expression.neutral:
        p.ellipse(cx - 0.08, ey - 0.06, cx + 0.08, ey + 0.08, glow);
    }
  }
  if (e == Expression.shout) {
    p.rect(0.4, 0.62, 0.6, 0.72, glow);
  } else {
    p.rect(0.4, 0.66, 0.6, 0.68, shade(glow, 0.7));
  }
}

/// Lightness of the proportions' skin, for tests and pickers.
double skinLightness(Proportions p) => _lum(p.spec.skin) / 255;
