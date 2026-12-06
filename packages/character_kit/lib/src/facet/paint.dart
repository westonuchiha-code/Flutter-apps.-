import 'dart:math' as math;
import 'dart:typed_data';

import 'body.dart';
import 'face_parts.dart' show paintSideBeard;
import 'mesh.dart';
import 'hair_paint.dart';
import 'painter.dart';
import 'parts.dart';
import 'spec.dart';
import 'wardrobe/print_panel.dart';

const _white = 0xFFFFFFFF;

/// Paints the gear page of [s] (see [Tex.gearPage]), or null if nothing
/// it wears is on it.
Uint32List? paintGear(FacetSpec s, int scale) {
  final worn = [
    for (final a in FacetParts.accessoriesOf(s))
      if (a.gear) a,
  ];
  if (worn.isEmpty) return null;
  final p = Painter(Tex.gearPage, scale)
    ..region(TexRect(0, 0, Tex.gearPage.toDouble(), Tex.gearPage.toDouble()))
    ..fill(s.palette.line);
  for (final a in worn) {
    a.paint?.call(p, s);
  }
  if (scale == 1) p.to15Bit();
  return p.px;
}

/// Paints the body page of [s] ([scale] device pixels per PS1 texel).
Uint32List paintBody(FacetSpec s, int scale) {
  final p = Painter(Tex.page, scale);
  final c = s.palette;
  p
    ..region(const TexRect(0, 0, 128, 128))
    ..fill(c.skin);
  // (Each clothes slot in its own colours: see ColorScope.)
  final top = s.inScope(ColorScope.top);
  final legs = s.inScope(ColorScope.bottom);
  final feet = s.inScope(ColorScope.shoes);
  _torso(p, top);
  FacetParts.outerOf(s)?.paintShell?.call(p, top);
  _arm(p, top);
  _leg(p, legs);
  _shoe(p, feet);
  _hand(p, s);
  _neck(p, top);
  final ownHair = FacetParts.hairOf(s).paintHair;
  if (ownHair == null) {
    _hair(p, s);
  } else {
    p.region(Tex.hair);
    ownHair(p, s);
  }
  // Dyed hair's own roots (a colourway "over roots", or the Roots row):
  // a dark band at the crown that thins into the hair, over any style's
  // picture (each one's top edge is the crown). A fade shows its roots
  // as the clipped sides instead, under a top dyed to the tips.
  final roots = c.hairRoots;
  if (roots != null && FacetParts.hairOf(s).sideCut != 'fade') {
    p.region(Tex.hair);
    p.rect(0, 0, p.w, p.h * 0.08, roots);
    p.rect(0, p.h * 0.08, p.w, p.h * 0.15, roots, dither: 0.5);
  }
  // (A hat worn as an accessory takes the place of the hair style's own.)
  final hat = FacetParts.accessoryOf(s, PartSlot.head);
  if (hat == null) FacetParts.hairOf(s).paintExtra?.call(p, s);
  FacetParts.sockOf(s)?.paint?.call(p, s.inScope(ColorScope.socks));
  for (final a in FacetParts.accessoriesOf(s)) {
    if (!a.gear) a.paint?.call(p, s);
  }
  if (s.head.sidePaint) _side(p, s);
  paintPrints(p, top);
  FacetParts.bottomOf(s)?.paintOver?.call(p, legs);
  if (scale == 1) p.to15Bit();
  return p.px;
}

/// How far [x] is from [centre] across a picture [w] wide that wraps
/// round a tube (0 .. 0.5 of the way round).
double _around(double x, double centre, double w) {
  final d = ((x - centre) / w) % 1;
  return d > 0.5 ? 1 - d : d;
}

double _smooth(double t) {
  final k = t.clamp(0.0, 1.0);
  return k * k * (3 - 2 * k);
}

/// A painted shadow round a tube's picture: full within [half] of the
/// way round from [centre] (0..1 across), fading out over [soft] more.
void _band(
  Painter p,
  double centre,
  double y0,
  double y1,
  int color, {
  double half = 0.07,
  double soft = 0.1,
  double max = 1,
  int levels = 4,
}) {
  final w = p.w, cx = (centre % 1) * w;
  p.tint(
    0,
    y0,
    w,
    y1,
    color,
    (x, y) => 1 - _smooth((_around(x, cx, w) - half) / soft),
    max: max,
    levels: levels,
  );
}

/// Shadow down the sides of a tube's picture: [front] is where the front's
/// middle is (0..1 across), the sides a quarter either way. A limb takes
/// it on its inner side only ([inner]), a little toward the back.
void _sideShade(
  Painter p,
  double front,
  double y0,
  double y1,
  int shade, {
  double width = 0.09,
  bool inner = false,
  bool both = true,
  double max = 1,
}) {
  if (both || !inner) {
    _band(p, front - 0.25, y0, y1, shade, half: width * 0.6, max: max);
  }
  _band(
    p,
    front + (both ? 0.25 : 0.3),
    y0,
    y1,
    shade,
    half: width * (both ? 0.6 : 0.9),
    soft: both ? 0.1 : 0.14,
    max: max,
  );
}

/// A shadow cast down from an edge at [y]: strongest right under it,
/// gone [depth] texels lower.
void _cast(
  Painter p,
  double y,
  double depth,
  int color, {
  double max = 0.8,
  double x0 = 0,
  double? x1,
}) => p.tint(
  x0,
  y,
  x1 ?? p.w,
  y + depth,
  color,
  (x, yy) => 1 - (yy - y) / depth,
  max: max,
);

/// A crease in cloth: a dark stroke with a light ridge along one side.
void _fold(
  Painter p,
  double x0,
  double y0,
  double x1,
  double y1,
  int dark,
  int light, {
  double width = 1,
}) {
  final dx = x1 - x0, dy = y1 - y0;
  final l = math.sqrt(dx * dx + dy * dy);
  if (l < 1e-6) return;
  // The ridge sits on the stroke's upper / left side.
  var nx = -dy / l, ny = dx / l;
  if (ny > 0 || (ny == 0 && nx > 0)) {
    nx = -nx;
    ny = -ny;
  }
  p.line(
    x0 + dx * 0.15 + nx,
    y0 + dy * 0.15 + ny,
    x1 - dx * 0.25 + nx,
    y1 - dy * 0.25 + ny,
    light,
    width: 0.9,
  );
  p.line(x0, y0, x1, y1, dark, width: width);
}

/// Stitches: a dashed line.
void _stitch(
  Painter p,
  double x0,
  double y0,
  double x1,
  double y1,
  int color, {
  double on = 1,
  double off = 1,
}) {
  final dx = x1 - x0, dy = y1 - y0;
  final l = math.sqrt(dx * dx + dy * dy);
  for (var d = 0.0; d < l; d += on + off) {
    final e = math.min(l, d + on);
    p.line(
      x0 + dx * d / l,
      y0 + dy * d / l,
      x0 + dx * e / l,
      y0 + dy * e / l,
      color,
    );
  }
}

/// The same drawing on the picture and one turn either side of it, so
/// what runs off one edge comes back on the other.
void _wrapped(Painter p, void Function(double o) draw) {
  for (final o in [-p.w, 0.0, p.w]) {
    draw(o);
  }
}

void _torso(Painter p, FacetSpec s) {
  final own = FacetParts.topOf(s)?.paintTorso;
  if (own != null) return own(p, s);
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  final fx = Tex.torsoFront * w;
  final bx = ((Tex.torsoFront + 0.5) % 1) * w;
  const tf = Tex.torsoFront;
  // The hem: the widest ring that has a narrower one just under it.
  var hemY = s.hipsY;
  for (var i = 1; i < s.torso.length; i++) {
    if ((s.torso[i].y - s.torso[i - 1].y).abs() < 0.012) hemY = s.torso[i].y;
  }
  final hem = row(hemY);
  // (The seat is the bottoms', in their colours.)
  final cb = s.inScope(ColorScope.bottom).palette;
  final bottomLight = shadeColor(cb.bottom, 1.22);
  final bottomDeep = mixColor(cb.bottomShade, c.line, 0.45);
  // Shorts or trousers below the hem: folds fanning out from the crotch,
  // a lit ridge down each thigh.
  void seat(double from) {
    p.rect(0, from, w, h, cb.bottom);
    _sideShade(p, tf, from, h, cb.bottomShade);
    _wrapped(p, (o) {
      for (final d in [-1.0, 1.0]) {
        p.rect(
          o + fx + d * 7 - 0.6,
          from + 4,
          o + fx + d * 7 + 0.6,
          h - 3,
          bottomLight,
          opacity: 0.5,
        );
        _fold(
          p,
          o + fx + d * 1.5,
          h - 2.5,
          o + fx + d * 9,
          h - 7.5,
          cb.bottomShade,
          bottomLight,
        );
        _fold(
          p,
          o + fx + d * 2.5,
          h - 5.5,
          o + fx + d * 7,
          h - 10,
          cb.bottomShade,
          bottomLight,
        );
        // The seat, behind.
        p.path([
          (o + bx + d * 1, from + 3),
          (o + bx + d * 5, h - 6),
          (o + bx + d * 10, h - 3.5),
        ], cb.bottomShade);
        p.rect(
          o + bx + d * 5.5 - 2,
          from + 4.5,
          o + bx + d * 5.5 + 2,
          from + 5.5,
          bottomLight,
          opacity: 0.5,
        );
      }
      p.line(o + bx, from + 2, o + bx, h, cb.bottomShade);
    });
    _cast(p, from, 3.5, bottomDeep, max: 0.9);
  }

  switch (s.top) {
    case TopStyle.cropJacket:
      final waist = row(s.spineY - 0.02);
      final underLight = shadeColor(c.under, 1.7);
      final topLight = mixColor(c.top, _white, 0.7);
      final topDeep = mixColor(c.topShade, c.accentShade, 0.35);
      // Shorts with a belt, a dark top tucked in.
      seat(hem);
      p.rect(0, hem, w, waist, c.under);
      _sideShade(p, tf, hem, waist, shadeColor(c.under, 0.6));
      // (The fitted top catches the light down its middle.)
      _wrapped(p, (o) {
        p.rect(o + fx - 6, hem + 2.5, o + fx - 4.5, waist - 1, underLight);
        p.rect(
          o + fx - 4.5,
          hem + 2.5,
          o + fx - 3,
          waist - 1,
          underLight,
          opacity: 0.5,
        );
      });
      p.rect(0, waist, w, waist + 2.2, c.sock);
      p.rect(0, waist + 1.6, w, waist + 2.2, c.sockShade);
      _sideShade(p, tf, waist, waist + 2.2, c.sockShade);
      p.rect(fx - 2, waist - 0.3, fx + 2, waist + 2.5, c.accent);
      p.rect(fx - 1, waist + 0.5, fx + 1, waist + 1.7, c.sock);
      // Fly and pockets (stitched).
      p.line(fx, waist + 2.5, fx, waist + 8, c.bottomShade);
      for (final d in [-1.0, 1.0]) {
        p.path([
          (fx + d * 5, waist + 2.6),
          (fx + d * 8, waist + 4),
          (fx + d * 10, waist + 7),
        ], c.bottomShade);
        _stitch(
          p,
          fx + d * 4.2,
          waist + 3.6,
          fx + d * 8.6,
          waist + 6.6,
          bottomLight,
        );
      }
      // The jacket: cream, an orange yoke and ribbing, a zip.
      p.rect(0, 0, w, hem, c.top);
      _sideShade(p, tf, 0, hem, c.topShade);
      final yoke = row(s.chestY + 0.035);
      // Folds in the cream: pulled from the arms toward the zip, a lit
      // swell either side of the chest.
      _wrapped(p, (o) {
        for (final d in [-1.0, 1.0]) {
          p.ellipse(o + fx + d * 6.5, yoke + 6.2, 3.4, 2.2, topLight);
          _fold(
            p,
            o + fx + d * 14,
            yoke + 2.5,
            o + fx + d * 8.5,
            yoke + 10,
            c.topShade,
            topLight,
          );
          // Behind: the shoulder blades' creases.
          _fold(
            p,
            o + bx + d * 13,
            yoke + 12,
            o + bx + d * 10,
            hem - 4.6,
            c.topShade,
            topLight,
          );
        }
      });
      _wrapped(p, (o) {
        p.poly([
          (o + fx - w * 0.5, 0),
          (o + fx + w * 0.5, 0),
          (o + fx + w * 0.5, yoke - 2),
          (o + fx + w * 0.16, yoke - 1),
          (o + fx, yoke + 2.5),
          (o + fx - w * 0.16, yoke - 1),
          (o + fx - w * 0.5, yoke - 2),
        ], c.accent);
      });
      _sideShade(p, tf, 0, yoke - 2, c.accentShade);
      p.rect(0, yoke + 3.2, w, yoke + 4.2, c.topShade, opacity: 0.5);
      // Collar and hem ribbing.
      p.rect(0, 0, w, 3.4, c.under);
      p.rect(0, hem - 3.4, w, hem, c.under);
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, 0, x + 1, 3.4, underLight);
        p.rect(x, hem - 3.4, x + 1, hem, underLight);
      }
      _sideShade(p, tf, hem - 3.4, hem, c.line, max: 0.7);
      p.rect(0, hem - 1, w, hem, c.line, opacity: 0.5);
      p.rect(0, hem - 4.2, w, hem - 3.4, c.topShade);
      p.rect(0, hem - 5.2, w, hem - 4.2, c.topShade, opacity: 0.5);
      // Zip and pull.
      p.rect(fx - 0.6, 0, fx + 0.6, hem, c.line);
      p.rect(fx + 0.6, 4.6, fx + 1.4, hem - 3.4, topDeep, opacity: 0.5);
      p.rect(fx - 1.4, yoke + 3, fx + 1.4, yoke + 5.4, c.sock);
      p.rect(fx - 1.4, yoke + 4.6, fx + 1.4, yoke + 5.4, c.sockShade);
      // A badge on her left chest.
      p.rect(fx + 5.5, yoke + 2.6, fx + 9.5, yoke + 6.6, c.accent);
      p.rect(fx + 6.5, yoke + 3.6, fx + 8.5, yoke + 5.6, c.sock);
      p.rect(fx + 5.5, yoke + 6.6, fx + 9.5, yoke + 7.4, c.topShade);
      // On the back: two bold chevrons.
      _wrapped(p, (o) {
        for (final (dy, col) in [(0.0, c.accent), (4.0, c.under)]) {
          p.poly([
            (o + bx - 9, yoke + 1 + dy),
            (o + bx, yoke + 5 + dy),
            (o + bx + 9, yoke + 1 + dy),
            (o + bx + 9, yoke + 3.4 + dy),
            (o + bx, yoke + 7.4 + dy),
            (o + bx - 9, yoke + 3.4 + dy),
          ], col);
        }
        p.line(o + bx, 4.6, o + bx, yoke + 1, c.accentShade);
      });
      // Shade under the collar.
      p.rect(0, 3.4, w, 4.6, c.accentShade);
      _cast(p, 4.6, 2, c.accentShade, max: 0.5);
      // Under the hem: dark, and its shadow on the top beneath.
      p.rect(0, hem, w, hem + 1.6, c.line);
      _cast(p, hem + 1.6, 3, c.line, max: 0.7);
    case TopStyle.layeredTee:
      final topLight = mixColor(c.top, _white, 0.45);
      final topDeep = mixColor(c.topShade, c.accentShade, 0.3);
      // Trousers with a belt under a long, boxy tee.
      seat(hem);
      p.line(fx, hem + 2, fx, h, c.bottomShade);
      for (final d in [-1.0, 1.0]) {
        // Pockets and belt loops.
        p.path([
          (fx + d * 6, hem + 3.6),
          (fx + d * 9.5, hem + 5),
          (fx + d * 11, hem + 8),
        ], c.bottomShade);
        _stitch(
          p,
          fx + d * 5.4,
          hem + 4.8,
          fx + d * 9.6,
          hem + 7.8,
          bottomLight,
        );
      }
      p.rect(0, 0, w, hem, c.top);
      _sideShade(p, tf, 0, hem, c.topShade);
      // The tee hangs off the shoulders: long soft folds, a lit chest.
      final chest = row(s.chestY + 0.01);
      _wrapped(p, (o) {
        for (final d in [-1.0, 1.0]) {
          p.rect(
            o + fx + d * 6 - 2.5,
            chest + 6,
            o + fx + d * 6 + 2.5,
            chest + 8.5,
            topLight,
            opacity: 0.5,
          );
          p.rect(
            o + fx + d * 6 - 1.5,
            chest + 6,
            o + fx + d * 6 + 1.5,
            chest + 7.4,
            topLight,
          );
          _fold(
            p,
            o + fx + d * 13,
            chest + 5.5,
            o + fx + d * 10,
            hem - 2,
            c.topShade,
            topLight,
          );
          _fold(
            p,
            o + bx + d * 12,
            chest + 5.5,
            o + bx + d * 9,
            hem - 2,
            c.topShade,
            topLight,
          );
          _fold(
            p,
            o + bx + d * 3,
            chest + 9,
            o + bx + d * 4.5,
            hem - 1.5,
            c.topShade,
            topLight,
          );
        }
        for (final (dx, len) in [
          (-8.0, 9.0),
          (-3.5, 5.0),
          (5.0, 7.0),
          (9.0, 4.5),
        ]) {
          _fold(
            p,
            o + fx + dx,
            hem - len - 1.2,
            o + fx + dx + 1.4,
            hem - 1.2,
            c.topShade,
            topLight,
          );
        }
      });
      // A bold chest band and a block on the front.
      p.rect(0, chest - 3, w, chest + 3.5, c.accent);
      _sideShade(p, tf, chest - 3, chest + 3.5, c.accentShade);
      p.rect(0, chest - 3, w, chest - 2, shadeColor(c.accent, 1.35));
      p.rect(0, chest + 3.5, w, chest + 4.8, c.sock);
      p.rect(0, chest - 4.3, w, chest - 3, c.sock);
      _sideShade(p, tf, chest + 3.5, chest + 4.8, c.sockShade);
      _sideShade(p, tf, chest - 4.3, chest - 3, c.sockShade);
      p.poly([
        (fx - 4.5, chest - 2),
        (fx - 0.5, chest - 2),
        (fx - 2.5, chest + 2.5),
      ], c.sock);
      p.rect(fx + 0.6, chest - 2, fx + 4.6, chest + 2.5, c.sock);
      p.rect(fx + 1.8, chest - 0.8, fx + 3.4, chest + 1.3, c.accent);
      _cast(p, chest + 4.8, 2.5, topDeep, max: 0.55);
      // The under layer at the neck, and the collar rib.
      p.rect(0, 0, w, 2.6, c.under);
      p.rect(0, 1.6, w, 2.6, c.sockShade);
      p.rect(0, 2.6, w, 4.2, shadeColor(c.top, 1.12));
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, 2.6, x + 1, 4.2, c.top);
      }
      p.rect(0, 4.2, w, 4.9, c.topShade);
      _cast(p, 4.9, 2.4, c.topShade, max: 0.6);
      // The hem: a stitched turn-up.
      p.rect(0, hem - 1.2, w, hem, c.topShade);
      _stitch(p, 0, hem - 2.7, w, hem - 2.7, c.topShade, on: 1.5);
      p.rect(0, hem, w, hem + 1.8, c.line);
      // Belt just under the tee.
      p.rect(0, hem + 1.8, w, hem + 3.6, c.line);
      p.rect(0, hem + 1.8, w, hem + 2.5, shadeColor(c.line, 1.9), opacity: 0.5);
      p.rect(fx - 1.6, hem + 1.6, fx + 1.6, hem + 3.8, c.sockShade);
      p.rect(fx - 0.7, hem + 2.3, fx + 0.7, hem + 3.1, c.line);
    case TopStyle.pufferVest:
      final topLight = mixColor(c.top, _white, 0.38);
      final topDeep = mixColor(c.topShade, c.line, 0.35);
      seat(hem);
      p.line(fx, hem + 2, fx, h, c.bottomShade);
      p.rect(0, 0, w, hem, c.top);
      // Quilted rolls, each one round: lit on top, shade pooling toward
      // the seam under it, pinched where the stitching pulls.
      for (var y = 9.0; y < hem - 2; y += 6.4) {
        p.rect(0, y, w, y + 1, topDeep);
        p.rect(0, y + 1, w, y + 2.4, topLight);
        p.rect(0, y + 2.4, w, y + 3.2, topLight, opacity: 0.5);
        p.rect(0, y + 4.4, w, y + 5.4, c.topShade, opacity: 0.5);
        p.rect(0, y + 5.4, w, y + 6.4, c.topShade);
      }
      _sideShade(p, tf, 6, hem, topDeep, width: 0.07, max: 0.75);
      // Collar: tall, with the zip.
      p.rect(0, 0, w, 7, shadeColor(c.top, 1.1));
      p.rect(0, 1.4, w, 2.8, topLight, opacity: 0.5);
      _sideShade(p, tf, 0, 7, c.topShade, width: 0.07);
      p.rect(0, 6.2, w, 7.2, topDeep);
      _cast(p, 7.2, 2, topDeep, max: 0.5);
      p.rect(0, 0, w, 1.4, c.topShade);
      p.rect(fx - 0.7, 0, fx + 0.7, hem, c.line);
      p.rect(fx + 0.7, 0, fx + 1.6, hem, c.sockShade);
      p.rect(fx - 1.6, 8, fx + 1.2, 11, c.accent);
      p.rect(fx - 1.6, 10.2, fx + 1.2, 11, c.accentShade);
      // A patch.
      p.rect(fx + 5, 14.5, fx + 10, 18.5, c.accent);
      p.rect(fx + 6, 15.5, fx + 9, 17.5, c.line);
      p.rect(fx + 5, 18.5, fx + 10, 19.3, topDeep);
      // Arm holes: a dark piped edge down each side.
      _wrapped(p, (o) {
        for (final d in [-0.25, 0.25]) {
          final x = o + (tf + d) * w;
          p.rect(x - 0.5, 7.2, x + 0.5, hem * 0.55, topDeep);
        }
      });
      p.rect(0, hem - 1.4, w, hem, topDeep);
      p.rect(0, hem, w, hem + 1.8, c.line);
  }
  // The very bottom (between the legs) stays dark.
  p.rect(0, h - 1.5, w, h, shadeColor(c.bottomShade, 0.8));
}

void _arm(Painter p, FacetSpec s) {
  // (Under an open jacket the arms are its sleeves.)
  final own = (FacetParts.outerOf(s) ?? FacetParts.topOf(s))?.paintArm;
  if (own != null) return own(p, s);
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w;
  switch (s.top) {
    case TopStyle.cropJacket:
      final topLight = mixColor(c.top, _white, 0.7);
      p.fill(c.top);
      _sideShade(p, af, 0, h, c.topShade, inner: true, both: false);
      // Orange shoulder, two stripes down the outside.
      p.rect(0, 0, w, 5, c.accent);
      _sideShade(p, af, 0, 5, c.accentShade, inner: true, both: false);
      p.rect(0, 1, w, 2, mixColor(c.accent, _white, 0.3), opacity: 0.5);
      p.rect(0, 5, w, 6, c.topShade);
      _cast(p, 6, 2, c.topShade, max: 0.5);
      _wrapped(p, (o) {
        p.rect(outer - 2.6 + o, 6, outer - 0.9 + o, h, c.accent);
        p.rect(outer + 0.9 + o, 6, outer + 2.6 + o, h, c.accent);
        // The loose sleeve: creases at the elbow, bunching into the cuff.
        _fold(
          p,
          o + fx - 4,
          h * 0.45,
          o + fx + 3,
          h * 0.49,
          c.topShade,
          topLight,
        );
        _fold(
          p,
          o + fx - 2,
          h * 0.55,
          o + fx + 5,
          h * 0.52,
          c.topShade,
          topLight,
        );
        _fold(
          p,
          o + fx + 3,
          h * 0.3,
          o + fx + 5.5,
          h * 0.42,
          c.topShade,
          topLight,
        );
        for (final (dx, y) in [(-5.0, 0.7), (1.0, 0.73), (6.0, 0.69)]) {
          _fold(
            p,
            o + fx + dx,
            h * y,
            o + fx + dx + 4.5,
            h * y + 1.6,
            c.topShade,
            topLight,
          );
        }
        // Light down the front of the sleeve.
        p.rect(o + fx - 3, 8, o + fx - 1.8, h * 0.4, topLight);
        p.rect(o + fx - 2.6, h * 0.58, o + fx - 1.4, h * 0.68, topLight);
      });
      // Ribbed cuff.
      p.rect(0, h - 6.5, w, h, c.under);
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, h - 6.5, x + 1, h, shadeColor(c.under, 1.7));
      }
      _sideShade(p, af, h - 6.5, h, c.line, inner: true, both: false, max: 0.7);
      p.rect(0, h - 7.5, w, h - 6.5, c.topShade);
      p.rect(0, h - 8.5, w, h - 7.5, c.topShade, opacity: 0.5);
    case TopStyle.layeredTee:
      final topLight = mixColor(c.top, _white, 0.45);
      // Long striped sleeves under the tee's short ones.
      p.fill(c.under);
      for (var y = 0.0; y < h; y += 4) {
        p.rect(0, y, w, y + 1.6, c.line);
      }
      // (The stripes buckle at the elbow.)
      _wrapped(p, (o) {
        p.poly([
          (o + fx - 5, h * 0.5 - 1),
          (o + fx + 1, h * 0.5 + 0.6),
          (o + fx + 5, h * 0.5 - 1),
          (o + fx + 5, h * 0.5),
          (o + fx + 1, h * 0.5 + 1.6),
          (o + fx - 5, h * 0.5),
        ], shadeColor(c.under, 0.62));
      });
      _sideShade(
        p,
        af,
        0,
        h,
        mixColor(c.line, c.accent, 0.4),
        inner: true,
        both: false,
        width: 0.07,
        max: 0.5,
      );
      final sleeve = h * 0.31;
      p.rect(0, 0, w, sleeve, c.top);
      _sideShade(p, af, 0, sleeve, c.topShade, inner: true, both: false);
      _wrapped(p, (o) {
        p.rect(o + fx - 3.4, 2, o + fx - 2, sleeve - 5, topLight);
        _fold(
          p,
          o + fx + 2,
          3,
          o + fx + 4.5,
          sleeve - 4.5,
          c.topShade,
          topLight,
        );
      });
      p.rect(0, sleeve - 3.4, w, sleeve - 1.2, c.accent);
      p.rect(0, sleeve - 1.2, w, sleeve, c.sock);
      _sideShade(
        p,
        af,
        sleeve - 3.4,
        sleeve,
        c.accentShade,
        inner: true,
        both: false,
        max: 0.8,
      );
      p.rect(0, sleeve, w, sleeve + 1.8, c.line);
      _cast(p, sleeve + 1.8, 3, mixColor(c.line, c.accent, 0.4), max: 0.55);
      p.rect(0, h - 3, w, h, c.line);
    case TopStyle.pufferVest:
      // A striped long-sleeve shirt.
      p.fill(c.under);
      for (var y = 2.0; y < h - 4; y += 7) {
        p.rect(0, y, w, y + 3, c.sock);
      }
      _wrapped(p, (o) {
        // Creases across the elbow, light down the front.
        for (final (y, dx) in [(0.46, -3.0), (0.53, 1.0), (0.78, -1.0)]) {
          p.line(
            o + fx + dx - 3.5,
            h * y,
            o + fx + dx + 3.5,
            h * y + 1.2,
            shadeColor(c.under, 0.62),
          );
        }
        p.rect(
          o + fx - 3.2,
          1,
          o + fx - 2,
          h * 0.42,
          mixColor(c.under, _white, 0.4),
          opacity: 0.5,
        );
      });
      _sideShade(
        p,
        af,
        0,
        h,
        shadeColor(c.under, 0.55),
        inner: true,
        both: false,
        width: 0.07,
        max: 0.65,
      );
      _cast(p, 0, 4, shadeColor(c.under, 0.5), max: 0.6);
      p.rect(0, h - 4.5, w, h, shadeColor(c.under, 0.72));
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, h - 4.5, x + 1, h, shadeColor(c.under, 0.9));
      }
      p.rect(0, h - 5.3, w, h - 4.5, c.line);
  }
  p.rect(0, h - 1.2, w, h, c.line);
}

/// Bare legs, painted round: shade on the inside and the back, light
/// down the front of the thigh and shin, a blushing knee with the cap's
/// edge under it, the calf's swell and the hollow behind the knee.
/// Every tone is made from the skin's own colour, and kept soft. Starting
/// below the top ([from] > 0, under a hem) the hem's shadow fades into
/// the thigh with no edge.
void _legSkin(
  Painter p,
  FacetSpec s,
  double from,
  double to, {
  double? kneeRow,
}) {
  final c = s.palette;
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, back = (lf + 0.5) * w;
  // A lighter and two darker steps of this skin (not white or the
  // outline colour, which turn chalky or grey on deeper skins).
  final skinLight = mixColor(shadeColor(c.skin, 1.16), _white, 0.08);
  final skinSoft = mixColor(c.skin, c.skinShade, 0.7);
  final skinDeep = shadeColor(c.skinShade, 0.9);
  final kneeTone = mixColor(c.skin, c.blush, 0.4);
  {
    final knee = kneeRow ?? h * 0.5;
    p.rect(0, from, w, h, c.skin);
    _sideShade(p, lf, from, h, skinSoft, inner: true, both: false, max: 0.85);
    _band(p, lf + 0.36, from, h, skinDeep, half: 0.02, soft: 0.09, max: 0.35);
    if (from > 0) {
      _cast(p, from, math.min(9.0, (h - from) * 0.3), skinSoft, max: 0.5);
    }
    _wrapped(p, (o) {
      if (knee > from + 6) {
        p.rect(
          o + fx - 3.4,
          from + 5,
          o + fx - 2,
          knee - 5,
          skinLight,
          opacity: 0.7,
        );
        p.rect(
          o + fx - 2,
          from + 6,
          o + fx - 1,
          knee - 6,
          skinLight,
          opacity: 0.35,
        );
      }
      if (to > knee + 6) {
        p.rect(
          o + fx - 1.6,
          knee + 5,
          o + fx - 0.4,
          to - 3,
          skinLight,
          opacity: 0.7,
        );
        // The calf, behind.
        p.poly(
          [
            (o + back - 3.5, knee + 4),
            (o + back + 3.5, knee + 4),
            (o + back + 2, knee + 11),
            (o + back, knee + 13),
            (o + back - 2, knee + 11),
          ],
          skinSoft,
          opacity: 0.5,
        );
        p.line(o + back, knee + 12, o + back, to, skinSoft);
      }
      if (knee > from + 2 && knee < to - 2) {
        p.ellipse(o + fx, knee - 0.4, 3.6, 2.8, kneeTone, opacity: 0.5);
        p.ellipse(o + fx, knee - 0.2, 2, 1.4, kneeTone, opacity: 0.7);
        p.rect(
          o + fx - 1.6,
          knee - 1.9,
          o + fx - 0.4,
          knee - 0.9,
          skinLight,
          opacity: 0.7,
        );
        p.path([
          (o + fx - 2.8, knee + 1.3),
          (o + fx - 1, knee + 2.3),
          (o + fx + 1, knee + 2.3),
          (o + fx + 2.8, knee + 1.3),
        ], skinSoft);
        // Behind the knee: two tendons.
        for (final d in [-1.0, 1.0]) {
          p.line(
            o + back + d * 2.2,
            knee - 3,
            o + back + d * 1.6,
            knee + 2.5,
            skinSoft,
          );
        }
      }
    });
  }
}

void _leg(Painter p, FacetSpec s) {
  final own = FacetParts.bottomOf(s)?.paintLeg;
  if (own != null) return own(p, s);
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, outer = (lf - 0.25) * w, back = (lf + 0.5) * w;
  final bottomLight = shadeColor(c.bottom, 1.22);
  final bottomDeep = mixColor(c.bottomShade, c.line, 0.45);
  // The hem is where two rings share a place along the leg.
  var hemT = 2.0;
  for (var i = 1; i < s.leg.length; i++) {
    if ((s.leg[i].t - s.leg[i - 1].t).abs() < 0.03 && hemT == 2.0) {
      hemT = s.leg[i].t;
    }
  }
  final hem = hemT / 2 * h;
  void skin(double from, double to) => _legSkin(p, s, from, to);

  switch (s.legs) {
    case LegStyle.shortsAndSlouchSocks:
      final sock = h * 0.76;
      skin(hem + 1.8, sock);
      p.rect(0, 0, w, hem, c.bottom);
      _sideShade(p, lf, 0, hem, c.bottomShade);
      _wrapped(p, (o) {
        p.rect(o + fx - 3, 1, o + fx - 1.8, hem - 3, bottomLight, opacity: 0.5);
        _fold(
          p,
          o + fx + 2,
          1.5,
          o + fx + 5,
          hem - 3,
          c.bottomShade,
          bottomLight,
        );
        p.rect(o + outer - 0.5, 0, o + outer + 0.5, hem, c.bottomShade);
      });
      // A turned-up hem with stitches.
      p.rect(0, hem - 2.6, w, hem, shadeColor(c.bottom, 1.12));
      p.rect(0, hem - 2.6, w, hem - 1.8, shadeColor(c.bottom, 1.5));
      _sideShade(p, lf, hem - 2.6, hem, c.bottomShade, max: 0.8);
      p.rect(0, hem, w, hem + 1.8, c.line);
      // Slouch socks: fat folds, each lit on top.
      p.rect(0, sock, w, h, c.sock);
      for (var y = sock + 2.2; y < h; y += 3.2) {
        p.rect(0, y, w, y + 1, c.sockShade);
        p.rect(0, y + 1, w, y + 1.6, c.sockShade, opacity: 0.5);
        _wrapped(p, (o) {
          p.rect(o + fx - 5, y + 1.8, o + fx + 1, y + 2.6, _white);
          // (Folds sag unevenly.)
          p.line(o + outer - 3, y + 1, o + outer + 2, y + 2.2, c.sockShade);
        });
      }
      _sideShade(
        p,
        lf,
        sock,
        h,
        mixColor(c.sockShade, c.bottomShade, 0.35),
        inner: true,
        both: false,
        width: 0.06,
        max: 0.8,
      );
      p.tint(
        0,
        sock - 3.5,
        w,
        sock,
        c.skinShade,
        (x, y) => (y - (sock - 3.5)) / 3.5,
        max: 0.8,
      );
      p.rect(0, sock, w, sock + 1.8, c.accent);
      _sideShade(
        p,
        lf,
        sock,
        sock + 1.8,
        c.accentShade,
        inner: true,
        both: false,
      );
    case LegStyle.baggyPants:
      final knee = h * 0.5;
      p.fill(c.bottom);
      _sideShade(p, lf, 0, h, c.bottomShade);
      _wrapped(p, (o) {
        // A lit crease down the front, breaking at the knee.
        p.rect(o + fx - 0.6, 3, o + fx + 0.6, knee - 3, bottomLight);
        p.rect(o + fx + 0.6, 3, o + fx + 1.4, knee - 3, c.bottomShade);
        p.rect(
          o + fx - 0.2,
          knee + 5,
          o + fx + 1,
          h * 0.8,
          bottomLight,
          opacity: 0.5,
        );
        // The knee bags: a lit bulge, a deep fold under it.
        p.ellipse(o + fx, knee - 1.4, 4.2, 2.2, bottomLight, opacity: 0.5);
        p.ellipse(o + fx - 0.6, knee - 1.6, 2.4, 1.2, bottomLight);
        p.poly([
          (o + fx - 6, knee + 1),
          (o + fx, knee + 2.6),
          (o + fx + 6, knee + 0.6),
          (o + fx + 6, knee + 1.8),
          (o + fx, knee + 4.2),
          (o + fx - 6, knee + 2.4),
        ], c.bottomShade);
        // Side seam and a cargo pocket on the outside.
        p.rect(outer - 0.5 + o, 0, outer + 0.5 + o, h, c.bottomShade);
        final px0 = outer - 4.5 + o, px1 = outer + 4.5 + o;
        p.rect(px0, h * 0.3, px1, h * 0.47, shadeColor(c.bottom, 1.14));
        p.rect(px0, h * 0.3, px1, h * 0.345, shadeColor(c.bottom, 1.32));
        p.rect(px0, h * 0.345, px1, h * 0.362, c.bottomShade);
        p.rect(px0, h * 0.47, px1, h * 0.49, bottomDeep);
        p.rect(px1 - 0.9, h * 0.3, px1, h * 0.47, c.bottomShade);
        _stitch(
          p,
          px0 + 1,
          h * 0.455,
          px1 - 1,
          h * 0.455,
          shadeColor(c.bottom, 1.4),
        );
        p.rect(outer - 0.6 + o, h * 0.315, outer + 0.6 + o, h * 0.335, c.line);
        // Folds: behind the knee, stacking at the hem.
        for (final d in [-1.0, 1.0]) {
          p.line(
            o + back + d * 4,
            knee - 2,
            o + back,
            knee + 1.5,
            c.bottomShade,
          );
          p.line(
            o + back + d * 4,
            knee + 2.5,
            o + back,
            knee + 5,
            c.bottomShade,
          );
        }
        for (final (y, dx) in [(0.8, -2.0), (0.86, 2.5), (0.92, -1.0)]) {
          _fold(
            p,
            o + fx - 6 + dx,
            h * y,
            o + fx + 6 + dx,
            h * y + 1.6,
            c.bottomShade,
            bottomLight,
          );
          _fold(
            p,
            o + back - 5 - dx,
            h * y + 1,
            o + back + 5 - dx,
            h * y - 0.4,
            c.bottomShade,
            bottomLight,
          );
        }
      });
      _cast(p, 0, 5, bottomDeep, max: 0.7);
      p.rect(0, h - 2.6, w, h - 1.8, shadeColor(c.bottom, 1.3));
      _stitch(p, 0, h - 3.8, w, h - 3.8, bottomDeep, on: 1.5);
    case LegStyle.longShorts:
      final sock = h * 0.8;
      skin(hem + 2, sock);
      p.rect(0, 0, w, hem, c.bottom);
      _sideShade(p, lf, 0, hem, c.bottomShade);
      final knee = h * 0.5;
      _wrapped(p, (o) {
        p.rect(o + fx - 0.6, 3, o + fx + 0.6, knee - 4, bottomLight);
        p.ellipse(o + fx, knee - 1.5, 3.8, 2, bottomLight, opacity: 0.5);
        p.poly([
          (o + fx - 5.5, knee + 1),
          (o + fx, knee + 2.4),
          (o + fx + 5.5, knee + 0.6),
          (o + fx + 5.5, knee + 1.6),
          (o + fx, knee + 3.6),
          (o + fx - 5.5, knee + 2.2),
        ], c.bottomShade);
        _fold(
          p,
          o + fx + 3,
          4,
          o + fx + 5.5,
          knee - 5,
          c.bottomShade,
          bottomLight,
        );
        for (final d in [-1.0, 1.0]) {
          p.line(
            o + back + d * 4,
            knee - 2,
            o + back,
            knee + 1.5,
            c.bottomShade,
          );
        }
        p.rect(outer - 2 + o, 0, outer + 2 + o, hem, c.accent);
        p.rect(outer - 0.5 + o, 0, outer + 0.5 + o, hem, c.sock);
        p.rect(outer + 1.2 + o, 0, outer + 2 + o, hem, c.accentShade);
      });
      _cast(p, 0, 5, bottomDeep, max: 0.7);
      p.rect(0, hem - 3, w, hem - 2, shadeColor(c.bottom, 1.35));
      _stitch(p, 0, hem - 4.4, w, hem - 4.4, bottomDeep, on: 1.5);
      p.rect(0, hem - 1, w, hem, c.bottomShade);
      p.rect(0, hem, w, hem + 2, c.line);
      // A plaster on the shin.
      p.rect(fx - 2.6, hem + 6, fx + 2.6, hem + 8.4, 0xFFF2DCC0);
      p.rect(fx - 0.9, hem + 6, fx + 0.9, hem + 8.4, 0xFFD9B894);
      p.rect(fx - 2.6, hem + 8.4, fx + 2.6, hem + 9.1, c.skinShade);
      // Sports socks with two stripes.
      p.rect(0, sock, w, h, c.sock);
      p.rect(0, sock + 1.6, w, sock + 3, c.top);
      p.rect(0, sock + 4.2, w, sock + 5.4, c.under);
      for (var x = 0.5; x < w; x += 2) {
        p.rect(x, sock, x + 1, sock + 1.6, c.sockShade);
      }
      _sideShade(
        p,
        lf,
        sock,
        h,
        mixColor(c.sockShade, c.bottomShade, 0.4),
        inner: true,
        both: false,
        width: 0.06,
        max: 0.8,
      );
      p.tint(
        0,
        sock - 3,
        w,
        sock,
        c.skinShade,
        (x, y) => (y - (sock - 3)) / 3,
        max: 0.8,
      );
  }
  p.rect(0, h - 1.2, w, h, c.line);
}

void _shoe(Painter p, FacetSpec s) {
  final own = FacetParts.shoeOf(s)?.paintShoe;
  if (own != null) return own(p, s);
  final c = s.palette;
  p.region(Tex.shoe);
  final w = p.w, h = p.h;
  final soleRow = h * (1 - s.soleH / (s.shoeH * 1.18));
  final shoeLight = mixColor(c.shoe, _white, 0.6);
  p.fill(c.shoe);
  // The upper is round: light along the top of the toe, shade pooling low
  // and under the collar.
  p.tint(
    0,
    0,
    w,
    soleRow,
    c.shoeShade,
    (x, y) => (y - (soleRow - 5.5)) / 5,
    max: 0.9,
  );
  p.tint(
    0,
    0,
    w * 0.5,
    soleRow,
    c.shoeShade,
    (x, y) => 1 - x / (w * 0.22),
    max: 0.7,
  );
  p.poly([
    (w * 0.74, soleRow),
    (w * 0.8, soleRow - 5.5),
    (w, soleRow - 6.5),
    (w, soleRow),
  ], shadeColor(c.shoe, 1.12));
  p.line(w * 0.74, soleRow, w * 0.8, soleRow - 5.5, c.shoeShade);
  _stitch(p, w * 0.71, soleRow - 0.5, w * 0.77, soleRow - 5.5, c.shoeShade);
  switch (s.shoes) {
    case ShoeStyle.platform:
      // A bold side flash and heel block.
      p.poly([
        (w * 0.2, soleRow - 1),
        (w * 0.42, soleRow - 9),
        (w * 0.52, soleRow - 9),
        (w * 0.36, soleRow - 1),
      ], c.accent);
      p.line(w * 0.36, soleRow - 1, w * 0.52, soleRow - 9, c.accentShade);
      p.poly([
        (w * 0.44, soleRow - 1),
        (w * 0.58, soleRow - 6.5),
        (w * 0.64, soleRow - 6.5),
        (w * 0.54, soleRow - 1),
      ], c.under);
      p.rect(0, 2, w * 0.13, soleRow, c.accent);
      p.rect(0, soleRow - 3, w * 0.13, soleRow, c.accentShade);
    case ShoeStyle.skate:
      p.rect(0, 0, w * 0.5, 5, c.shoeShade);
      p.poly([
        (w * 0.14, soleRow - 2),
        (w * 0.5, soleRow - 7.5),
        (w * 0.7, soleRow - 5),
        (w * 0.7, soleRow - 3.4),
        (w * 0.5, soleRow - 5.4),
        (w * 0.18, soleRow - 0.6),
      ], c.sock);
      p.rect(0, 2, w * 0.1, soleRow, c.under);
      _stitch(p, w * 0.12, 6, w * 0.46, 6, shoeLight, on: 1.5);
    case ShoeStyle.highTop:
      p.rect(0, 0, w * 0.55, 4, c.top);
      p.rect(0, 3, w * 0.55, 4, c.topShade);
      p.ellipse(w * 0.3, 8.2, 3.3, 3.3, c.top);
      p.ellipse(w * 0.3, 8.2, 1.7, 1.7, c.shoe);
      p.rect(w * 0.74, soleRow - 6.4, w, soleRow, c.sock);
      p.rect(w * 0.74, soleRow - 2, w, soleRow, c.sockShade, opacity: 0.5);
      p.line(w * 0.74, soleRow, w * 0.8, soleRow - 5.5, c.shoeShade);
      _stitch(p, w * 0.1, soleRow - 1.6, w * 0.7, soleRow - 1.6, c.shoeShade);
  }
  // The toe's shine.
  p.rect(w * 0.84, soleRow - 5.2, w * 0.95, soleRow - 4.2, _white);
  // Laces up the front.
  for (var i = 0; i < 3; i++) {
    final x = w * (0.5 + i * 0.075), y = 3.5 + i * 2.6;
    p.line(x, y, x + 3.2, y + 1.6, c.line, width: 0.9);
  }
  // The sole: a thick slab with a stripe and tread.
  p.rect(0, soleRow, w, h, c.sole);
  p.rect(0, soleRow, w, soleRow + 0.9, c.line);
  p.rect(
    0,
    soleRow + 0.9,
    w,
    soleRow + 1.8,
    mixColor(c.sole, _white, 0.45),
    opacity: 0.5,
  );
  p.rect(0, h - 2.2, w, h, shadeColor(c.sole, 0.7));
  if (s.shoes == ShoeStyle.platform) {
    p.rect(0, soleRow + 2.2, w, soleRow + 3.6, c.sock);
  }
  for (var x = 2.0; x < w; x += 4) {
    p.rect(x, h - 2.2, x + 1, h, c.line);
  }
  // Inside the collar.
  p.rect(0, 0, 1.6, 1.6, c.line);
}

void _hand(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.hand);
  final w = p.w, h = p.h;
  final skinLight = mixColor(c.skin, _white, 0.4);
  final skinDeep = mixColor(c.skinShade, c.line, 0.22);
  p.fill(c.skin);
  // Out of the cuff's shadow; knuckles catch the light; fingers part.
  _cast(p, 0, 3.5, c.skinShade, max: 1);
  p.rect(0, h - 2.4, w, h, c.skinShade);
  for (final x in [w * 0.34, w * 0.5, w * 0.66]) {
    p.rect(x - 0.45, h * 0.52, x + 0.45, h, skinDeep);
    p.rect(x - 2.2, h * 0.42, x - 1, h * 0.5, skinLight);
  }
  p.rect(w * 0.74, h * 0.42, w * 0.8, h * 0.5, skinLight);
  p.rect(0, h * 0.5, w * 0.8, h * 0.56, c.skinShade, opacity: 0.5);
  p.rect(w * 0.84, 0, w, h, c.skinShade, opacity: 0.5);
  p.rect(w * 0.92, 0, w, h, c.skinShade);
  _palm(p, s);
}

/// The palm: lighter and softer than the back of the hand (no knuckles,
/// no nails), a soft heel, one crease across, the fingers barely parted.
void _palm(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.palm);
  final w = p.w, h = p.h;
  // (Palms are paler than the back on every skin, and a little warmer.)
  final palm = mixColor(c.skin, 0xFFF6D2BE, 0.26);
  final soft = mixColor(palm, _white, 0.16);
  final crease = mixColor(palm, c.skinShade, 0.5);
  p.fill(palm);
  // The heel of the hand, catching the light; the cuff's shadow on it.
  p.rect(w * 0.12, h * 0.12, w * 0.88, h * 0.36, soft);
  _cast(p, 0, 1.6, c.skinShade, max: 0.7);
  // The crease across, and the fingers' first fold.
  p.rect(w * 0.15, h * 0.44, w * 0.75, h * 0.5, crease, opacity: 0.7);
  p.rect(w * 0.12, h * 0.62, w * 0.88, h * 0.67, crease, opacity: 0.4);
  for (final x in [w * 0.34, w * 0.5, w * 0.66]) {
    p.rect(x - 0.3, h * 0.67, x + 0.3, h, crease, opacity: 0.6);
  }
  // Round at the edges, front and back.
  p.rect(0, 0, w * 0.1, h, c.skinShade, opacity: 0.35);
  p.rect(w * 0.9, 0, w, h, c.skinShade, opacity: 0.35);
}

void _neck(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.neck);
  p.fill(c.skin);
  // The chin's shadow, deepest right under it.
  p.tint(0, 0, p.w, p.h, c.skinShade, (x, y) => 1.25 - y / (p.h * 0.8), max: 1);
  p.rect(0, 0, p.w, p.h * 0.22, mixColor(c.skinShade, c.line, 0.18));
}

/// The hair picture: eight locks side by side (the width of the big
/// clumps' own strips), root at the top, tips at the bottom. Each lock
/// has a lit and a shaded half, a band of shine broken into streaks by
/// its strands, and dark ragged tips.
void _hair(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.hair);
  final w = p.w, h = p.h;
  final rnd = math.Random(s.name.length * 7 + 3);
  double r() => rnd.nextDouble() - 0.5;
  final mid = mixColor(c.hair, c.hairLight, 0.5);
  final dim = mixColor(c.hair, c.hairShade, 0.35);
  final glow = mixColor(c.hairLight, _white, 0.3);
  final deep = mixColor(c.hairShade, c.line, 0.4);
  final spark = mixColor(c.hairLight, _white, 0.6);
  p.fill(c.hair);
  const lock = 0.12, first = 0.02;
  for (var k = -1; k < 9; k++) {
    final x0 = (first + lock * k) * w, lw = lock * w;
    final xc = x0 + lw / 2, x1 = x0 + lw;
    double at(double f) => x0 + lw * f;
    // The far half of each lock sits in shade.
    p.rect(xc, 0, x1, h, dim);
    // The shine: a jagged band, bright on the lit half, with a glint;
    // once high on the lock (round the crown) and again where the big
    // clumps bend toward their tips.
    for (final y0 in [0.28, 0.57]) {
      final y = h * (y0 + 0.025 * math.sin(k * 2.4)) + r() * 1.6;
      p.poly([
        (at(0.06), y - 3.2 + r()),
        (at(0.16), y - 5 + r()),
        (at(0.27), y - 3.4),
        (at(0.38), y - 5.6 + r()),
        (at(0.5), y - 3.6),
        (at(0.5), y + 3.4),
        (at(0.4), y + 5.4 + r()),
        (at(0.29), y + 2.8),
        (at(0.18), y + 4.6 + r()),
        (at(0.06), y + 2.4),
      ], c.hairLight);
      p.poly([
        (at(0.1), y - 1.8),
        (at(0.18), y - 3 + r()),
        (at(0.28), y - 1.6),
        (at(0.38), y - 3.2),
        (at(0.46), y - 1.8),
        (at(0.46), y + 1.4),
        (at(0.38), y + 2.8 + r()),
        (at(0.28), y + 1),
        (at(0.18), y + 2.2),
        (at(0.1), y + 0.8),
      ], glow);
      p.rect(at(0.14), y - 1.4, at(0.3), y - 0.3, spark);
      p.poly([
        (at(0.56), y - 2.6 + r()),
        (at(0.7), y - 4),
        (at(0.86), y - 2.4 + r()),
        (at(0.86), y + 2),
        (at(0.72), y + 3.8),
        (at(0.56), y + 2.2),
      ], c.hair);
      p.rect(at(0.6), y - 1.6, at(0.82), y + 1, mid);
    }
    // Strands: thin dark lines through the shine and down the length,
    // a light one catching in the shade.
    for (final (f, col) in [(0.32, c.hair), (0.68, c.hairShade)]) {
      final x = at(f + r() * 0.06);
      p.line(x, h * 0.12, x, h * (0.8 + r() * 0.2), col, width: 0.9);
    }
    p.line(at(0.2), h * 0.4, at(0.2), h * 0.47, mid, width: 0.9);
    // Toward the tips: shade coming in as ragged teeth, then deep.
    for (final (a, b) in [(0.0, 0.5), (0.5, 1.0)]) {
      final t0 = at(a), t1 = at(b), tm = (t0 + t1) / 2;
      final ty = h * (0.74 + r() * 0.08);
      p.poly([
        (t0, ty + 4),
        (tm, ty),
        (t1, ty + 4),
        (t1, h),
        (t0, h),
      ], a < 0.5 ? dim : c.hairShade);
      p.poly([
        (t0, ty + 7.5),
        (tm, ty + 4.5),
        (t1, ty + 7.5),
        (t1, h),
        (t0, h),
      ], a < 0.5 ? c.hairShade : deep);
    }
    // The crease between this lock and the next.
    p.rect(x1 - 0.5, 0, x1 + 0.5, h, c.hairShade);
  }
  // The roots.
  p.rect(0, 0, w, h * 0.05, c.hairShade);
  p.rect(0, h * 0.05, w, h * 0.1, c.hairShade, opacity: 0.5);
}

/// The bucket hat's picture ([Tex.extra]).
void paintBucketHat(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final light = mixColor(c.accent, _white, 0.4);
  final deep = mixColor(c.accentShade, c.line, 0.3);
  p.fill(c.accent);
  // Crown panels, each one turning from light to shade, with stitched
  // seams; a band; a stitched brim; the dark under side.
  for (var k = 0; k < 8; k++) {
    final x = k * w / 8, pw = w / 8;
    p.rect(x + pw * 0.62, 0, x + pw, h * 0.52, c.accentShade, opacity: 0.5);
    p.rect(x + pw * 0.82, 0, x + pw, h * 0.52, c.accentShade);
    p.rect(x + pw * 0.14, h * 0.06, x + pw * 0.3, h * 0.44, light);
    p.rect(x - 0.5, 0, x + 0.5, h * 0.52, deep);
    _stitch(p, x + 1.4, h * 0.04, x + 1.4, h * 0.5, light, on: 1.2, off: 1.4);
  }
  p.tint(0, 0, w, h * 0.2, c.accentShade, (x, y) => 0.5, max: 0.6, levels: 2);
  p.tint(
    0,
    h * 0.38,
    w,
    h * 0.52,
    c.accentShade,
    (x, y) => (y - h * 0.38) / (h * 0.14),
    max: 0.7,
  );
  p.rect(0, h * 0.52, w, h * 0.63, c.line);
  p.rect(0, h * 0.54, w, h * 0.565, c.sock);
  p.rect(0, h * 0.63, w, h * 0.86, shadeColor(c.accent, 1.06));
  _cast(p, h * 0.63, 2.4, c.accentShade, max: 0.85);
  for (final y in [0.7, 0.77]) {
    p.rect(0, h * y, w, h * y + 0.8, c.accentShade);
  }
  p.rect(0, h * 0.845, w, h * 0.86, light);
  // The under side (it shows where the brim is turned up).
  p.rect(0, h * 0.86, w, h, mixColor(c.accent, c.accentShade, 0.25));
  p.rect(0, h * 0.86, w, h * 0.9, c.accentShade);
  p.rect(0, h * 0.95, w, h * 0.965, c.accentShade);
}

/// How high the hair comes down the side of the head, [u] of the way from
/// the face's edge to the back (head heights above the chin): above the
/// ear, then down behind it to the nape.
double sideHairline(FacetSpec s, double u) {
  const pts = [(0.0, 0.6), (0.2, 0.57), (0.34, 0.46), (0.6, 0.3), (1.0, 0.24)];
  for (var i = 0; i + 1 < pts.length; i++) {
    final (u0, y0) = pts[i];
    final (u1, y1) = pts[i + 1];
    if (u <= u1) return y0 + (y1 - y0) * ((u - u0) / (u1 - u0));
  }
  return pts.last.$2;
}

/// The side of the head: skin turning into the jaw's shade, the hair cut
/// short round the ear (it is the under layer of the big clumps), with
/// its ragged edge, strands and the shadow behind the ear.
void _side(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.side);
  final w = p.w, h = p.h;
  double row(double y) => (1 - y) * h;
  final under = mixColor(c.hair, c.hairShade, 0.6);
  final deep = mixColor(c.hairShade, c.line, 0.35);
  p.fill(mixColor(c.skin, c.skinShade, 0.12));
  // Toward the back of the neck and under the jaw: shade.
  p.tint(0, 0, w, h, c.skinShade, (x, y) => (x / w - 0.45) * 1.6, max: 0.7);
  p.tint(
    0,
    row(0.24),
    w,
    h,
    c.skinShade,
    (x, y) => (y - row(0.24)) / (h - row(0.24)),
    max: 0.9,
  );
  paintSideBeard(p, s, w, row);
  final cut = FacetParts.hairOf(s).sideCut;
  if (cut != null) {
    if (cut == 'shadow') {
      // A shaved head: only the shadow of the hair, to its line.
      final stubble = stubbleColor(c);
      for (var x = 0.0; x < w; x += 1) {
        final y1 = row(sideHairline(s, (x + 0.5) / w));
        p.rect(x, 0, x + 1, y1 * 0.8, stubble, opacity: 0.3);
        p.rect(x, y1 * 0.8, x + 1, y1, stubble, opacity: 0.14);
      }
    }
    if (cut == 'fade') {
      // Clipped: stubble, dense at the top, thinning out to the skin
      // in steps.
      final stubble = stubbleColor(c);
      for (var x = 0.0; x < w; x += 1) {
        final y1 = row(sideHairline(s, (x + 0.5) / w));
        p.rect(x, 0, x + 1, y1 * 0.4, stubble);
        p.rect(x, y1 * 0.4, x + 1, y1 * 0.62, stubble, opacity: 0.7);
        p.rect(x, y1 * 0.62, x + 1, y1 * 0.82, stubble, opacity: 0.42);
        p.rect(x, y1 * 0.82, x + 1, y1, stubble, opacity: 0.2);
      }
    }
    p.ellipse(w * 0.2, row(0.44), 2.6, 3.2, c.skinShade);
    p.ellipse(
      w * 0.17,
      row(0.44),
      1.4,
      2.4,
      mixColor(c.skinShade, c.line, 0.2),
    );
    return;
  }
  // The hair, down to its line.
  final edge = <(double, double)>[
    for (var x = 0.0; x <= w; x += 1) (x, row(sideHairline(s, x / w))),
  ];
  p.poly([(0, 0), ...edge, (w, 0)], under);
  // Its shadow on the skin, then the ragged ends of the cut.
  p.poly([
    for (final (x, y) in edge) (x, y + 1.6),
    for (final (x, y) in edge.reversed) (x, y),
  ], c.skinShade);
  final rnd = math.Random(s.name.length * 5 + 1);
  for (var x = 0.5; x < w; x += 2) {
    final y = row(sideHairline(s, x / w));
    final len = 1.2 + rnd.nextDouble() * 1.6;
    p.poly([(x, y - 0.5), (x + 2, y - 0.5), (x + 0.4, y + len)], under);
  }
  // Strands, swept back and down; light on the crown side.
  for (var i = 0; i < 9; i++) {
    final x = w * (0.06 + i * 0.105);
    final y1 = row(sideHairline(s, x / w)) - 1;
    final y0 = math.max(0.0, y1 - 6 - rnd.nextDouble() * 5);
    p.line(x - 2.4, y0, x, y1, i.isEven ? deep : c.hairShade, width: 0.9);
    if (i % 3 == 1) p.line(x - 1.2, y0, x + 1.2, y1 - 2, c.hair, width: 0.9);
  }
  p.tint(0, 0, w, row(0.62), c.hair, (x, y) => 1 - y / row(0.62), max: 0.7);
  // Behind the ear: a pocket of shade.
  p.ellipse(w * 0.2, row(0.44), 2.6, 3.2, c.skinShade);
  p.ellipse(w * 0.17, row(0.44), 1.4, 2.4, mixColor(c.skinShade, c.line, 0.2));
}

/// The painting helpers, for parts painted in files of their own.
const paintBand = _band;

/// The locks every hair style shares, for a picture that adds to them.
const paintLocksHair = _hair;
const paintSideShade = _sideShade;
const paintCast = _cast;
const paintFold = _fold;
const paintStitch = _stitch;
const paintWrapped = _wrapped;

/// Bare leg skin on the leg picture (the current region must be
/// [Tex.leg]) from the row [from] down to [to]; [kneeRow] is the knee's row
/// (half way down if not given).
const paintLegSkin = _legSkin;

/// The seat of what [s] wears below, on the torso picture from the row
/// [from] down (the current region must be [Tex.torso]): the bottom's own
/// ([BottomPart.paintSeat]), or plain cloth in its colours.
void paintSeatOf(Painter p, FacetSpec s, double from) {
  // (A top paints it, in the top's colours: the seat is the bottoms'.)
  s = s.inScope(ColorScope.bottom);
  final own = FacetParts.bottomOf(s)?.paintSeat;
  if (own != null) return own(p, s, from);
  final c = s.palette;
  p.rect(0, from, p.w, p.h, c.bottom);
  _sideShade(p, Tex.torsoFront, from, p.h, c.bottomShade);
  _cast(p, from, 3.5, mixColor(c.bottomShade, c.line, 0.45), max: 0.9);
}

/// Bare arm skin on the arm picture (the current region must be
/// [Tex.arm]) from the row [from] down: shade on the inner side, light
/// down the front, the elbow and the wrist.
void paintArmSkin(Painter p, FacetSpec s, double from) {
  final c = s.palette;
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, back = (af + 0.5) * w;
  final skinLight = mixColor(c.skin, _white, 0.4);
  final skinDeep = mixColor(c.skinShade, c.line, 0.22);
  final elbow = h * 0.5;
  p.rect(0, from, w, h, c.skin);
  _sideShade(p, af, from, h, c.skinShade, inner: true, both: false);
  _band(p, af + 0.38, from, h, skinDeep, half: 0.02, soft: 0.07, max: 0.45);
  _wrapped(p, (o) {
    if (elbow > from + 5) {
      p.rect(o + fx - 2.4, from + 3, o + fx - 1.2, elbow - 3, skinLight);
    }
    p.rect(o + fx - 2, elbow + 3, o + fx - 0.9, h - 5, skinLight);
    p.rect(o + fx - 0.9, elbow + 4, o + fx, h - 7, skinLight, opacity: 0.5);
    if (elbow > from + 1) {
      // The point of the elbow behind, the crook in front.
      p.ellipse(
        o + back,
        elbow,
        2.6,
        2,
        mixColor(c.skin, c.blush, 0.45),
        opacity: 0.5,
      );
      p.path([
        (o + back - 2.4, elbow + 1.6),
        (o + back, elbow + 2.4),
        (o + back + 2.4, elbow + 1.6),
      ], c.skinShade);
      p.line(o + fx - 2.5, elbow + 0.4, o + fx + 2, elbow - 0.3, c.skinShade);
    }
  });
  // Narrowing to the wrist.
  p.tint(0, h - 4, w, h, c.skinShade, (x, y) => (y - (h - 4)) / 4, max: 0.6);
}
