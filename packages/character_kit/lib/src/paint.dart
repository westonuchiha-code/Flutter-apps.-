import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart' as pk;

import 'atlas.dart';
import 'body.dart';
import 'era.dart';
import 'face_paint.dart';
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
    final d = shade(skin, 0.84);
    if (spec.body.shape < 0.5) {
      t.line(0.44, yChest + 0.06, 0.56, yChest + 0.06, d);
    }
    t.line(0.5, yChest + 0.12, 0.5, yBelt - 0.07, shade(skin, 0.9));
    t.ellipse(0.49, yBelt - 0.06, 0.51, yBelt - 0.035, shade(skin, 0.6));
  }
  if (wd.pantsEnd > 0 || spec.bottom == Bottom.skirt) {
    _paintBottomsTorso(t, spec, yBelt, seed, fine);
  }
  if (spec.top != Top.none) {
    _paintTop(t, spec, wd, era, yCollar, yHem, yChest, seed, fine);
  }
  _light(t, era, (u, v) {
    final sv = 1 - v;
    final side = math.exp(-math.pow(((u - 0.5).abs() - 0.25) / 0.075, 2));
    final front = math.exp(-math.pow((u - 0.5) / 0.16, 2));
    var k = 0.0;
    // Under the arms, under the chin, the top's shadow on the trousers,
    // under the chest, between the legs.
    if (sv > wd.belt && sv < wd.collar) k -= 0.17 * side;
    if (sv > wd.collar) k -= 0.1 + 0.5 * (sv - wd.collar);
    if (spec.top != Top.none && sv < wd.topHem) {
      k -= 0.26 * (1 - (wd.topHem - sv) / 0.06).clamp(0.0, 1.0);
    }
    k -=
        (0.07 + 0.1 * spec.body.shape) *
        math.exp(-math.pow((sv - wd.chestS + 0.085) / 0.035, 2)) *
        front;
    k += 0.05 * math.exp(-math.pow((sv - wd.chestS - 0.02) / 0.06, 2)) * front;
    if (sv < 0.09) k -= 0.16 * (1 - sv / 0.09);
    if (wd.band && sv > wd.topHem && sv < wd.topHem + 0.14) {
      // The body blousing over its waistband.
      final d = (sv - wd.topHem) / 0.14;
      k += 0.07 * math.sin(d * math.pi) - 0.1 * (1 - d) * (1 - d);
    }
    return k;
  });

  // ---- Arms ----
  final a = Pane(px, s, Atlas.arm);
  a.fill(skin);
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
      a.line(0.7, 0.13, 0.7, 0.22, shade(o.main, 1.5));
    } else if (spec.top == Top.jersey) {
      a.rect(0, sleeve - 0.075, 1, sleeve - 0.02, o.accent);
      a.rect(0, sleeve - 0.055, 1, sleeve - 0.04, o.trim);
      a.rect(0.7, 0, 0.8, sleeve - 0.075, mix(o.main, o.trim, 0.85));
      a.rect(0.735, 0, 0.765, sleeve - 0.075, o.accent);
    }
    if (sleeve >= 0.99) {
      // Ribbed cuffs.
      final cuff = Wardrobe.cuff / 2;
      final rib = spec.top == Top.bomber
          ? shade(top, 0.7)
          : (spec.top == Top.tracksuit ? o.trim : shade(top, 0.82));
      a.rect(0, cuff, 1, 1, rib);
      a.each(
        (x, y, c) =>
            y > cuff && ((x * a.w).floor() % 3 == 0) ? shade(c, 0.82) : c,
      );
      if (spec.top == Top.bomber) {
        a.rect(0, cuff + 0.02, 1, cuff + 0.035, o.accent);
      }
    } else {
      a.rect(0, sleeve - 0.02, 1, sleeve, shade(top, 0.8)); // hem
    }
  }
  _light(a, era, (u, v) {
    final sv = v * 2;
    var k = -0.13 * math.exp(-math.pow((u - 0.25) / 0.13, 2));
    if (sv < 0.12) k -= 0.1 * (1 - sv / 0.12);
    if (wd.sleeveEnd > 0 && wd.sleeveEnd < 1.9) {
      // The sleeve's shadow on the arm.
      final d = sv - wd.sleeveEnd;
      if (d > 0 && d < 0.14) k -= 0.24 * (1 - d / 0.14);
      if (d < 0 && d > -0.1) k -= 0.05;
    }
    if (wd.sleeveEnd >= 2) {
      k += Wardrobe.foldAt(wd.armFolds, sv) / wd.k * 9;
      if (sv > Wardrobe.cuff - 0.05 && sv < Wardrobe.cuff) k -= 0.12;
    } else if (sv > wd.sleeveEnd && !animal) {
      // Bare arms: the biceps, the elbow's crease, the forearm.
      final front = math.exp(-math.pow((u - 0.5) / 0.14, 2));
      k += 0.06 * math.exp(-math.pow((sv - 0.55) / 0.2, 2)) * front;
      k -= 0.08 * math.exp(-math.pow((sv - 0.98) / 0.035, 2)) * front;
      k += 0.05 * math.exp(-math.pow((sv - 1.25) / 0.16, 2)) * front;
    }
    return k;
  });

  // ---- Legs ----
  final l = Pane(px, s, Atlas.leg);
  l.fill(skin);
  _paintLegs(l, spec, wd, seed, fine);
  _light(l, era, (u, v) {
    final sv = v * 2;
    var k = -0.15 * math.exp(-math.pow((u - 0.25) / 0.13, 2));
    if (sv < 0.15) k -= 0.12 * (1 - sv / 0.15);
    k += Wardrobe.foldAt(wd.legFolds, sv) / wd.k * 9;
    final front = math.exp(-math.pow((u - 0.5) / 0.15, 2));
    k += 0.05 * math.exp(-math.pow((sv - 0.98) / 0.1, 2)) * front;
    k -= 0.06 * math.exp(-math.pow((sv - 1.12) / 0.05, 2)) * front;
    if (wd.pantsEnd > 0.05 && wd.pantsEnd < 1.9) {
      final d = sv - wd.pantsEnd;
      if (d > 0 && d < 0.14) k -= 0.24 * (1 - d / 0.14);
    }
    return k;
  });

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

  _light(h, era, (u, v) => -0.1 * math.exp(-math.pow((u - 0.25) / 0.15, 2)));

  // ---- Shoes ----
  final shoe = Pane(px, s, Atlas.shoe);
  _paintShoes(shoe, spec, seed);
  _light(shoe, era, (u, v) => v < 0.2 ? -0.08 : 0.06 * math.sin(v * math.pi));

  // ---- Hair strands ----
  final hp = Pane(px, s, Atlas.hair);
  hp.fill(spec.hairColor);
  final hairLight = mix(spec.hairColor, 0xFFB08860, 0.5);
  hp.each((x, y, c) {
    final ix = (x * hp.w).floor(), iy = (y * hp.h).floor();
    switch (spec.hair) {
      case HairStyle.fade:
        // The scalp shell: v 1 is the hairline, 0 the crown. Skin shows
        // through low on the sides and back (the fade); the front edge
        // stays crisp. Fine rings of waves on top.
        final phi = (x * 2 - 1) * math.pi;
        final up = ((1 - y) / 0.55).clamp(0.0, 1.0);
        final a = phi.abs() < 0.86 ? 1.0 : 0.12 + 0.88 * up * up * (3 - 2 * up);
        final wave = fine ? 0.94 + 0.1 * math.sin(y * 34 + x * 9) : 1.0;
        return mix(skin, shade(c, wave), a);
      case HairStyle.afro:
        // Tight curls: a speckle of light and dark.
        final n = _noise(ix, iy, seed), m = _noise(ix ~/ 2, iy ~/ 2, seed + 7);
        final top = math.exp(-math.pow((y - 0.68) / 0.25, 2));
        return mix(
          shade(c, 0.8 + m * 0.3),
          hairLight,
          n * n * 0.35 + top * (0.2 + 0.3 * n),
        );
      case HairStyle.locs:
        // Twisted segments down each strand.
        final seg = math.sin(y * math.pi * 11 + x * 5);
        return mix(
          shade(c, 0.8 + 0.25 * seg.abs()),
          hairLight,
          seg > 0.75 ? 0.35 : 0.0,
        );
      case _:
        final n = _noise((x * 31).floor(), 0, seed);
        final band = math.exp(-math.pow((y - 0.28) / 0.12, 2)) * 0.45;
        final k = 0.8 + n * 0.3;
        return mix(shade(c, k), hairLight, band * (fine ? 0.8 : 0.5) * n);
    }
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

/// Paints light and shade into a pane (u around, v along; [extra] adds
/// to the brightness): turned from the light at the back, plus whatever
/// the part knows about its own folds and overhangs. PS2 / GameCube gets
/// smooth gradients, N64 a little stronger and softer, PS1 hard dithered
/// steps.
void _light(Pane p, EraStyle era, double Function(double u, double v) extra) {
  final crunchy = era.detail == 0;
  final gain = era.detail == 1 ? 1.15 : 1.0;
  for (var y = p.y0; y < p.y1; y++) {
    for (var x = p.x0; x < p.x1; x++) {
      final u = (x - p.x0 + 0.5) / p.w, v = (y - p.y0 + 0.5) / p.h;
      var k =
          (0.11 * math.cos(2 * math.pi * (u - 0.5)) -
              0.05 +
              extra(u, v) * 1.3) *
          gain;
      if (crunchy) {
        // Three or four flat tones, checkered where they meet.
        final d = ((x + y) & 1) == 0 ? 0.025 : -0.025;
        k = ((k + d) / 0.09).round() * 0.09;
      }
      final c = p.px[y * p.size + x];
      p.px[y * p.size + x] = k >= 0
          ? mix(c, 0xFFFFFFFF, (k * 0.9).clamp(0.0, 0.5))
          : mix(c, _shadow(c), (-k * 1.7).clamp(0.0, 0.85));
    }
  }
}

/// The colour [c] falls to in shade: darker and a little cooler.
int _shadow(int c) => pk.argb(
  255,
  _c((pk.redOf(c) * 0.42).round()),
  _c((pk.greenOf(c) * 0.42).round()),
  _c((pk.blueOf(c) * 0.5 + 6).round()),
);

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
    final stitch = mix(c, 0xFFE0A050, 0.6);
    for (final x in [0.06, 0.83]) {
      t.rect(x, yBelt + 0.1, x + 0.11, yBelt + 0.22, shade(c, 0.85));
      t.line(x, yBelt + 0.1, x + 0.11, yBelt + 0.1, stitch);
      t.line(x + 0.02, yBelt + 0.14, x + 0.055, yBelt + 0.17, stitch);
      t.line(x + 0.055, yBelt + 0.17, x + 0.09, yBelt + 0.14, stitch);
    }
    // Front pockets.
    t.line(0.3, yBelt + 0.04, 0.36, yBelt + 0.11, stitch);
    t.line(0.7, yBelt + 0.04, 0.64, yBelt + 0.11, stitch);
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
  Wardrobe wd,
  EraStyle era,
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
      if (top == Top.crop) {
        // A scooped neck.
        t.ellipse(0.36, yCollar - 0.07, 0.64, yCollar + 0.085, dark);
        t.ellipse(0.375, yCollar - 0.07, 0.625, yCollar + 0.07, spec.skin);
        t.rect(0, yCollar, 0.36, yCollar + 0.02, dark);
        t.rect(0.64, yCollar, 1, yCollar + 0.02, dark);
      } else {
        t.rect(0, yCollar, 1, yCollar + 0.025, shade(main, 0.85));
      }
      t.rect(0, yHem - 0.02, 1, yHem, dark);
    case Top.tank:
      // Arm holes and a scoop neck.
      t.ellipse(0.17, yCollar - 0.02, 0.33, yChest + 0.04, spec.skin);
      t.ellipse(0.67, yCollar - 0.02, 0.83, yChest + 0.04, spec.skin);
      t.ellipse(0.4, yCollar - 0.06, 0.6, yCollar + 0.09, spec.skin);
    case Top.jersey:
      // Mesh, contrast side panels, a V neck with a double trim.
      if (fine) {
        t.each((x, y, c) {
          if (y < yCollar || y > yHem) return c;
          final ix = (x * t.w).floor(), iy = (y * t.h).floor();
          return (ix + iy).isEven && iy.isEven ? shade(c, 0.9) : c;
        });
      }
      for (final x in [0.25, 0.75]) {
        t.rect(x - 0.035, yCollar + 0.06, x + 0.035, yHem, o.trim);
        t.rect(x - 0.012, yCollar + 0.06, x + 0.012, yHem, o.accent);
      }
      t.rect(0, yCollar, 1, yCollar + 0.028, o.accent);
      t.polygon([
        (0.455, yCollar),
        (0.545, yCollar),
        (0.5, yCollar + 0.07),
      ], spec.skin);
      t.rect(0, yHem - 0.035, 1, yHem, o.accent);
      t.rect(0, yHem - 0.024, 1, yHem - 0.014, o.trim);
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
      final half = era.torsoSides >= 12
          ? wd.openHalf(era.torsoSides) - 0.6 / t.w
          : 0.065;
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
        t.rect(0, yHem - 0.055, 1, yHem, shade(main, 0.7));
        t.each(
          (x, y, c) =>
              y > yHem - 0.055 && y < yHem && (x * t.w).floor() % 3 == 0
              ? shade(c, 0.75)
              : c,
        );
        t.rect(0, yHem - 0.04, 1, yHem - 0.031, o.accent);
        t.rect(0, yHem - 0.022, 1, yHem - 0.013, o.accent);
        t.rect(0.6, yChest - 0.03, 0.68, yChest + 0.03, o.accent); // patch
        t.rect(0.62, yChest - 0.015, 0.66, yChest + 0.015, shade(main, 1.2));
        // Satin: a sheen down each side of the chest, slash pockets.
        t.each((x, y, c) {
          if (y < yCollar + 0.04 || y > yHem - 0.06) return c;
          final sh =
              math.exp(-math.pow((x - 0.36) / 0.03, 2)) +
              math.exp(-math.pow((x - 0.64) / 0.03, 2)) +
              math.exp(-math.pow((x - 0.08) / 0.04, 2)) +
              math.exp(-math.pow((x - 0.92) / 0.04, 2));
          return (x - 0.5).abs() < half + 0.01
              ? c
              : mix(c, 0xFF8A90A8, 0.22 * sh);
        });
        t.line(0.3, yHem - 0.19, 0.34, yHem - 0.09, shade(main, 0.5));
        t.line(0.7, yHem - 0.19, 0.66, yHem - 0.09, shade(main, 0.5));
        // The tee underneath: its collar.
        t.rect(0.5 - half, yCollar, 0.5 + half, yCollar + 0.05, spec.skin);
        t.rect(
          0.5 - half,
          yCollar + 0.05,
          0.5 + half,
          yCollar + 0.062,
          shade(o.trim, 0.82),
        );
      }
      t.rect(
        0,
        yCollar,
        1,
        yCollar + 0.03,
        leather ? shade(main, 0.7) : o.accent,
      );
    case Top.tracksuit:
      // A zip with its pull, piping from the shoulders, a chest badge.
      t.rect(0.492, yCollar, 0.508, yHem, shade(main, 0.7));
      t.line(0.5, yCollar, 0.5, yHem, 0xFFD0D4DC);
      t.rect(0.488, yCollar + 0.05, 0.512, yCollar + 0.075, 0xFFE8EAF0);
      t.rect(0.22, yCollar + 0.02, 0.245, yHem, o.trim);
      t.rect(0.755, yCollar + 0.02, 0.78, yHem, o.trim);
      t.polygon([
        (0.6, yChest - 0.03),
        (0.66, yChest - 0.03),
        (0.63, yChest + 0.02),
      ], o.trim);
      t.rect(0, yHem - 0.045, 1, yHem, shade(main, 0.82));
      t.each(
        (x, y, c) => y > yHem - 0.045 && y < yHem && (x * t.w).floor() % 3 == 0
            ? shade(c, 0.8)
            : c,
      );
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
        // Whiskers at the hip, stitching, a worn hem.
        for (var i = 0; i < 3; i++) {
          l.line(0.36, 0.05 + i * 0.03, 0.6, 0.035 + i * 0.03, shade(c, 1.18));
        }
        l.line(0.77, 0, 0.77, end, mix(c, 0xFFE0A050, 0.55));
        final hemY = math.min(1.0, end) - 0.02;
        l.rect(0, hemY, 1, 1, shade(c, 1.15));
        l.line(0, hemY, 1, hemY, mix(c, 0xFFE0A050, 0.6));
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
) => paintHeads(spec, shape, era)[e]!;

/// The head texture for every expression (they share the skin's shading
/// and the hairline, painted once).
Map<Expression, Uint32List> paintHeads(
  CharacterSpec spec,
  HeadShape shape,
  EraStyle era,
) {
  if (spec.plan != BodyPlan.human) {
    return {
      for (final e in Expression.values)
        e: _paintCreatureHead(spec, shape, era, e),
    };
  }
  final f = era.faceSize;
  final base = Uint32List(f * f);
  final skin = spec.skin;
  final seed = stableHash(spec.name);
  _headSwatches(base, f, spec, mix(skin, 0xFFFFFFFF, 0.2));
  final half = shape.faceHalf / shape.hh;
  Pane(base, f, const UvRect(0, 0, HeadTex.faceU, 1)).fill(skin);
  final fc = FaceCanvas(base, f, half);
  paintSkin(fc, spec, shape, era);
  // Hair on the scalp, following the hairline.
  final style = spec.hair;
  final hc = spec.hairColor;
  if (style != HairStyle.none) {
    fc.paint(-half, 0.4, half, 1, (x, fv, c) {
      final (hw, _, _, _, _) = shape.at(fv);
      final sn = (x / math.max(0.05, hw)).clamp(-1.0, 1.0);
      final phi = math.asin(sn);
      final line = HeadShape.hairline(style, phi);
      if (fv < line) {
        // A soft shadow under the hairline (not under a razor-cut one).
        if (style == HairStyle.fade) return c;
        final d = (line - fv) / 0.035;
        return d < 1 ? mix(c, shade(skin, 0.6), 0.3 * (1 - d)) : c;
      }
      final n = _noise((x * 300).floor(), (fv * 60).floor(), seed);
      if (style == HairStyle.fade || style == HairStyle.mohawk) {
        // Short at the sides: skin shows through. The front is cut sharp.
        final depth = ((fv - line) / 0.1).clamp(0.0, 1.0);
        final a = phi.abs() < 0.86 ? 1.0 : 0.3 + 0.7 * depth;
        return mix(c, shade(hc, 0.92 + 0.12 * n), a);
      }
      return shade(hc, 0.86 + 0.22 * n);
    });
    // Sideburns for short hair.
    if (spec.body.shape < 0.5 &&
        (style == HairStyle.fade ||
            style == HairStyle.spiky ||
            style == HairStyle.swept)) {
      fc.paint(-half, 0.46, half, 0.66, (x, fv, c) {
        final (hw, _, _, _, _) = shape.at(fv);
        final edge = x.abs() / math.max(0.05, hw);
        if (edge < 0.9) return c;
        return mix(c, hc, 0.75 * ((fv - 0.46) / 0.14).clamp(0.0, 1.0));
      });
    }
  }
  paintFacialHair(fc, spec, shape, seed);
  // Features are drawn larger and shrunk (smooth edges), except on PS1,
  // where the pixels stay hard.
  final ss = era.detail == 0 ? 1 : 3;
  final out = <Expression, Uint32List>{};
  for (final e in Expression.values) {
    if (ss == 1) {
      final px = Uint32List.fromList(base);
      paintFeatures(FaceCanvas(px, f, half), spec, shape, e, era);
      out[e] = px;
      continue;
    }
    final n = f * ss;
    final big = Uint32List(n * n);
    for (var y = 0; y < n; y++) {
      final row = (y ~/ ss) * f;
      for (var x = 0; x < n; x++) {
        big[y * n + x] = base[row + x ~/ ss];
      }
    }
    paintFeatures(FaceCanvas(big, n, half), spec, shape, e, era);
    final px = Uint32List.fromList(base);
    final w = (f * HeadTex.faceU).round();
    for (var y = 0; y < f; y++) {
      for (var x = 0; x < w; x++) {
        var r = 0, g = 0, b = 0;
        for (var j = 0; j < ss; j++) {
          for (var i = 0; i < ss; i++) {
            final c = big[(y * ss + j) * n + x * ss + i];
            r += (c >> 16) & 255;
            g += (c >> 8) & 255;
            b += c & 255;
          }
        }
        final q = ss * ss;
        px[y * f + x] = pk.argb(255, r ~/ q, g ~/ q, b ~/ q);
      }
    }
    out[e] = px;
  }
  return out;
}

void _headSwatches(Uint32List px, int f, CharacterSpec spec, int light) {
  Pane(px, f, const UvRect(HeadTex.faceU, 0, 1, 0.25)).fill(spec.skin);
  Pane(
    px,
    f,
    const UvRect(HeadTex.faceU, 0.25, 1, 0.5),
  ).fill(_hairSwatch(spec));
  Pane(px, f, const UvRect(HeadTex.faceU, 0.5, 1, 0.75)).fill(light);
  Pane(px, f, const UvRect(HeadTex.faceU, 0.75, 1, 1)).fill(0xFF1E1618);
}

/// Heads that aren't people: animals, mascots, a robot's face screen.
Uint32List _paintCreatureHead(
  CharacterSpec spec,
  HeadShape shape,
  EraStyle era,
  Expression e,
) {
  final f = era.faceSize;
  final px = Uint32List(f * f);
  final skin = spec.skin;
  final animal = spec.plan.animal;
  final light = animal
      ? (spec.plan == BodyPlan.bear
            ? mix(skin, 0xFFE8D0A8, 0.45)
            : mix(skin, 0xFFFFF8F0, 0.78))
      : mix(skin, 0xFFFFFFFF, 0.2);
  final face = Pane(px, f, const UvRect(0, 0, HeadTex.faceU, 1));
  _headSwatches(px, f, spec, light);
  if (spec.plan == BodyPlan.robot) {
    _robotFace(face, spec, e);
    return px;
  }
  final hh = shape.hh, half = shape.faceHalf;
  // Face coordinates: X in head heights (- right .. + left), F 0 chin .. 1 crown.
  double fx(double x) => 0.5 + x / (half / hh) * 0.5;
  double fy(double fv) => 1 - fv;

  face.fill(skin);
  // Soft modelling: darker towards the edges and under the chin.
  face.each((x, y, c) {
    final xx = (x - 0.5) * 2 * (half / hh); // head heights
    final fv = 1 - y;
    final (hw, _, _, _, _) = shape.at(fv);
    final edge = (xx.abs() / math.max(0.05, hw)).clamp(0.0, 1.2);
    var k = 1.0 - math.max(0.0, edge - 0.55) * 0.35;
    if (fv < 0.12) k *= 0.9;
    return shade(c, k);
  });
  if (animal) {
    _animalFace(face, spec, shape, e, light, fx, fy, era);
  } else {
    _cartoonFace(face, spec, e, fx, fy, era);
  }
  return px;
}

int _hairSwatch(CharacterSpec spec) =>
    spec.plan.animal || spec.plan == BodyPlan.mascot
    ? shade(spec.skin, 0.9)
    : spec.hairColor;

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
