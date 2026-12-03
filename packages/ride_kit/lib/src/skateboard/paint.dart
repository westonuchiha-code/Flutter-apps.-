/// The skateboard's texture page, painted with pixel_kit (through
/// character_kit's Painter): deck top and underside, the edge's plies,
/// a wheel's side and tread, and the shine ramps of the trucks.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart';

import '../pix.dart';
import '../stickers.dart';
import 'graphics.dart';
import 'spec.dart';

/// Where everything is on the page (PS1 texels).
abstract final class BoardTex {
  static const page = 128;
  static const bottom = TexRect(0, 0, 40, 128);
  static const top = TexRect(40, 0, 40, 128);
  static const edge = TexRect(80, 0, 48, 8);
  static const wheelFace = TexRect(80, 8, 24, 24);
  static const tread = TexRect(104, 8, 24, 8);
  static const hanger = TexRect(104, 16, 24, 6);
  static const base = TexRect(104, 22, 24, 6);
  static const steel = TexRect(80, 32, 24, 6);
  static const riser = TexRect(104, 32, 24, 6);
  static const bushing = TexRect(80, 38, 24, 12);
  static const guard = TexRect(104, 38, 24, 6);
  static const coper = TexRect(104, 44, 24, 6);
  static const rail = TexRect(80, 50, 24, 6);
}

const _white = 0xFFFFFFFF;
const _maple = 0xFFE2BE8A, _bamboo = 0xFFEBD591, _walnut = 0xFF70492F;

double _h(int x, int y, [int k = 0]) => hash01(x, y, k);

/// [c] darker, as see-through as it was.
int _shade(int c, double k) => (c & 0xFF000000) | (shadeColor(c, k) & 0xFFFFFF);

int _alpha(int c, double a) =>
    ((a.clamp(0.0, 1.0) * 255).round() << 24) | (c & 0xFFFFFF);

/// What a truck's or wheel's finish is made of, for its shine.
(JewelMaterial, int) truckMetal(BoardSpec b) => switch (b.truckFinish) {
  'gold' => (JewelMaterial.gold, 0),
  'roseGold' => (JewelMaterial.roseGold, 0),
  'black' => (JewelMaterial.blackSteel, 0),
  'anodized' => (JewelMaterial.anodized, b.color('truck')),
  'painted' => (JewelMaterial.enamel, b.color('truck')),
  _ => (JewelMaterial.steel, 0),
};

/// Paints the page ([BoardTex.page] texels square, [scale] pixels per
/// texel); ARGB, not premultiplied. [pictures]: art for decals, by id.
Uint32List paintBoard(
  BoardSpec b,
  int scale, [
  Map<String, RidePicture> pictures = const {},
]) {
  final p = Painter(BoardTex.page, scale);
  final wear = _Wear(b.wear);
  for (final top in [false, true]) {
    final r = top ? BoardTex.top : BoardTex.bottom;
    final stamps = [
      for (final d in b.decals)
        if (d.part == (top ? 'deckTop' : 'deckBottom'))
          if (stickerArt(d.art, pictures) case final art?)
            DecalStamp(
              d,
              art,
              texelsWide: r.w,
              texelsLong: r.h,
              metresWide: b.shape.width,
              metresLong: b.shape.length,
            ),
    ];
    p.region(r);
    p.plotEach(
      0,
      0,
      r.w,
      r.h,
      (x, y) => _deck(b, top, x, y, r.w, r.h, stamps, wear, scale > 1),
    );
  }
  p.region(BoardTex.edge);
  p.texels(0, 0, 48, 8, (tx, ty) {
    final c = _edge(b, tx, ty);
    // Dings.
    return _h(tx ~/ 2, ty ~/ 2, 56) < const [0, 0.1, 0.3][b.wear]
        ? _shade(c, 0.66)
        : c;
  });
  _wheel(p, b);
  _trucks(p, b);
  // (Nothing is mapped to the rest of the page; solid, so only what is
  // meant to be see-through is.)
  for (var i = 0; i < p.px.length; i++) {
    if (p.px[i] == 0) p.px[i] = 0xFF000000;
  }
  if (scale == 1) p.to15Bit();
  return p.px;
}

/// Scratches: lines mostly along the board, more of them the more it
/// has been ridden.
class _Wear {
  _Wear(this.level) {
    final r = math.Random(1977 + level);
    for (var i = 0; i < const [0, 9, 30][level]; i++) {
      final x = 3 + r.nextDouble() * 34, y = r.nextDouble() * 128;
      final len = 7 + r.nextDouble() * r.nextDouble() * 50;
      _lines.add((
        x,
        y,
        x + (r.nextDouble() - 0.5) * len * 0.3,
        y + len,
        0.4 + r.nextDouble() * 0.45,
      ));
    }
  }
  final int level;
  final _lines = <(double, double, double, double, double)>[];

  bool scratched(double x, double y, [int every = 1]) {
    for (var i = 0; i < _lines.length; i += every) {
      final (ax, ay, bx, by, w) = _lines[i];
      if (y < ay - 1 || y > by + 1) continue;
      if (toLine(x, y, ax, ay, bx, by) < w) return true;
    }
    return false;
  }
}

int _wood(int base, int tx, int ty, {bool bamboo = false}) {
  // Long streaks along the board, each column's starting somewhere else.
  final streak = _h(tx, (ty + tx * 13) ~/ 30);
  var c = base;
  if (streak < 0.24) {
    c = shadeColor(c, 0.93);
  } else if (streak > 0.84) {
    c = mixColor(c, _white, 0.08);
  }
  if (_h(tx, (ty + tx * 5) ~/ 4, 7) < 0.035) c = shadeColor(c, 0.88);
  if (bamboo) {
    // Narrow strips, each its own tone, with a knuckle here and there.
    final strip = tx ~/ 3;
    c = shadeColor(c, 0.94 + 0.1 * _h(strip, 0, 17));
    if (_h(strip, (ty + strip * 37) ~/ 3, 18) < 0.03) c = shadeColor(c, 0.88);
  }
  return c;
}

/// [c] under a soft light: bright colours take up to [most] of white,
/// dark ones much less (white on black reads as a grey stripe).
int _sheen(int c, double most) {
  final l =
      (((c >> 16) & 255) * 0.3 + ((c >> 8) & 255) * 0.59 + (c & 255) * 0.11) /
      255;
  return mixColor(c, _white, most * (0.25 + 0.75 * l));
}

/// The deck's own surface (no grip, no bolts) at a texel.
int _surface(
  BoardSpec b,
  bool top,
  double x,
  double y,
  double across,
  double e,
) {
  final tx = x.floor(), ty = y.floor();
  final c = b.color('deck');
  // The sheen of a glossy board: a soft band of light along it, off to
  // one side (airbrushed in, not a line).
  final gloss = dither(x, y, 0.75 - (across + 0.45).abs() / 0.16);
  switch (b.deck) {
    case 'maple':
      return _wood(_maple, tx, ty);
    case 'bamboo':
      return _wood(_bamboo, tx, ty, bamboo: true);
    case 'walnut':
      return _wood(_walnut, tx, ty);
    case 'stained':
      return _wood(mixColor(_maple, c, 0.82), tx, ty);
    case 'laminate':
      final band = ((across.abs() * 20 + 2) / 4).floor();
      final seam = ((across.abs() * 20 + 2) % 4) < 0.7 && band > 0;
      final wood = _wood(
        mixColor(_maple, band.isEven ? c : b.color('deck2'), 0.85),
        tx,
        ty,
      );
      return seam ? shadeColor(wood, 0.72) : wood;
    case 'plastic':
      var k = materialTexel(JewelMaterial.plastic, c, tx, ty);
      if (top) {
        // The moulded tread.
        if (b.grip == 'none' && e > 0.16 && (tx % 3 == 0 || ty % 3 == 0)) {
          k = shadeColor(k, 0.84);
        }
      } else if ((across.abs() - 0.4).abs() < 0.06) {
        // Two moulded ribs.
        k = mixColor(k, _white, 0.2);
      }
      if (e < 0.1) k = mixColor(k, _white, 0.22);
      return gloss && !top ? _sheen(k, 0.22) : k;
    case 'clear':
      if (e < 0.12) return _alpha(mixColor(c, _white, 0.55), 0.8);
      if (gloss) return _alpha(mixColor(c, _white, 0.6), 0.6);
      return _alpha(
        mixColor(c, _white, 0.25),
        0.34 + 0.08 * (_h(tx ~/ 3, ty ~/ 9, 5) > 0.6 ? 1 : 0),
      );
    default: // painted
      if (e < 0.05) return shadeColor(c, 0.88);
      return gloss && !top ? _sheen(c, 0.16) : c;
  }
}

/// Which grip tape covers the top at (across -1..1, s 0..1): 0 none,
/// 1 the first, 2 the second.
int _grip(BoardSpec b, double across, double s, double x, double y) {
  final a = across.abs();
  switch (b.grip) {
    case 'none':
      return 0;
    case 'split':
      return s + 0.09 * across > 0.5 ? 1 : 2;
    case 'splitLong':
      return across < 0 ? 1 : 2;
    case 'checker':
      return ((x / 5).floor() + (y / 5).floor()).isEven ? 1 : 2;
    case 'zigzag':
      final z = 0.47 + 0.06 * (((across * 2.5) % 2 + 2) % 2 - 1).abs();
      if ((s - z).abs() < 0.012) return 0;
      return s > z ? 1 : 2;
    case 'stripe':
      return a < 0.075 ? 0 : 1;
    case 'bars':
      for (final k in [-1, 0, 1]) {
        if ((s - 0.5 - k * 0.06).abs() < 0.012 && a < 0.78) return 0;
      }
      return 1;
    case 'strips':
      return s > 0.1 && s < 0.9 && (a < 0.11 || (a > 0.36 && a < 0.58)) ? 1 : 0;
    case 'pads':
      final (r, f) = b.shape.trucks;
      final on =
          ((s - r).abs() < 0.11 || (s - f).abs() < 0.11) &&
          a < b.shape.halfWidthAt(s) - 0.14;
      return on ? 1 : 0;
    default:
      return 1;
  }
}

int _grit(int c, int tx, int ty) {
  final n = _h(tx, ty, 3);
  if (n < 0.2) return mixColor(c, _white, 0.16);
  if (n > 0.84) return shadeColor(c, 0.82);
  return c;
}

int _deck(
  BoardSpec b,
  bool top,
  double x,
  double y,
  double w,
  double h,
  List<DecalStamp> stamps,
  _Wear wear,
  bool fine,
) {
  // Across: -1 (z = -half width) .. 1 on top; the underside is seen
  // from below, so it runs the other way.
  final across = (x / w * 2 - 1) * (top ? 1 : -1);
  final s = 1 - y / h;
  final e = b.shape.halfWidthAt(s) - across.abs();
  final tx = x.floor(), ty = y.floor();
  final bare = _surface(b, top, x, y, across, e);
  var c = bare;
  final graphic = b.graphic;
  if (graphic != null && (!top || b.graphicTop)) {
    c =
        graphic.art(
          GraphicInk(
            b.color('deck'),
            b.color('art1'),
            b.color('art2'),
            b.color('art3'),
            clearFrom:
                (1 - b.shape.trucks.$2) * 128 + 0.075 / b.shape.length * 128,
            clearTo:
                (1 - b.shape.trucks.$1) * 128 - 0.075 / b.shape.length * 128,
          ),
          x * 40 / w,
          y * 128 / h,
          b.word,
        ) ??
        c;
  }
  final g = top ? _grip(b, across, s, x, y) : 0;
  if (g != 0) c = _grit(b.color(g == 1 ? 'griptape' : 'griptape2'), tx, ty);
  for (final stamp in stamps) {
    c = stamp.at(x, y, fine) ?? c;
  }
  if (top) {
    // The bolts: four over each truck.
    final (rear, front) = b.shape.trucks;
    for (final t in [rear, front]) {
      for (final ds in [-1, 1]) {
        for (final dz in [-1, 1]) {
          final bx = (0.5 + dz * 0.0205 / b.shape.width) * w;
          final by = (1 - (t + ds * 0.027 / b.shape.length)) * h;
          final d = math.max((x - bx).abs(), (y - by).abs());
          if (d > 0.75) continue;
          final mark = b.marked && t == front && ds == 1 && dz == -1;
          final bolt = b.color(mark ? 'boltMark' : 'bolt');
          return d < 0.3 ? mixColor(bolt, _white, 0.35) : bolt;
        }
      }
    }
  }
  if (wear.level == 0) return c;
  // What shows where the finish has gone: raw wood (bare plastic paler,
  // clear plastic frosted).
  final hard = wear.level == 2;
  final raw = b.deck == 'clear'
      ? _alpha(mixColor(b.color('deck'), _white, 0.75), 0.86)
      : b.deck == 'plastic'
      ? mixColor(bare, _white, 0.42)
      : _wood(mixColor(_maple, _white, 0.1), tx, ty);
  final dirty = _shade(raw, 0.78);
  final (rear, front) = b.shape.trucks;
  // Chipped ends and knocked rails, top and underside alike.
  final tip = math.max(0.085 - s, s - 0.915) / 0.085;
  if (tip > 0 &&
      _h(tx ~/ 2, ty ~/ 2, 52) < (hard ? 0.3 + 0.7 * tip : 0.5 * tip)) {
    return _h(tx, ty, 57) < 0.5 ? dirty : raw;
  }
  if (e < (hard ? 0.1 : 0.05) &&
      _h(tx ~/ 2, ty ~/ 3, 53) < (hard ? 0.5 : 0.3)) {
    return dirty;
  }
  if (g != 0) {
    // Grip worn pale where the feet go, and torn back from the rails.
    final feet = (s - rear).abs() < 0.1 || (s - front).abs() < 0.1 || s < 0.14;
    if (feet && _h(tx, ty, 54) < (hard ? 0.5 : 0.22)) {
      return mixColor(c, 0xFFB8B4AC, 0.5);
    }
    if (hard && e < 0.16 && _h(tx ~/ 3, ty ~/ 3, 55) < 0.4) return bare;
    return c;
  }
  if (wear.scratched(x, y, top ? 3 : 1)) return raw;
  // Slid on: the middle of the underside rubbed through in streaks.
  if (hard &&
      !top &&
      s > rear + 0.05 &&
      s < front - 0.05 &&
      e > 0.12 &&
      _h(tx, (ty + tx * 7) ~/ 5, 51) < 0.3) {
    return raw;
  }
  return c;
}

/// The deck's edge: its plies top (row 0) to bottom (row 7).
int _edge(BoardSpec b, int tx, int ty) {
  final c = b.color('deck');
  switch (b.deck) {
    case 'plastic':
      return ty < 1
          ? mixColor(c, _white, 0.1)
          : ty < 3
          ? mixColor(c, _white, 0.42)
          : ty > 5
          ? shadeColor(c, 0.8)
          : c;
    case 'clear':
      return _alpha(
        mixColor(c, _white, ty == 0 || ty == 7 ? 0.75 : 0.5),
        ty == 0 || ty == 7 ? 0.9 : 0.72,
      );
    case 'laminate':
      return _wood(mixColor(_maple, c, 0.85), ty, tx);
  }
  final face = switch (b.deck) {
    'walnut' => _walnut,
    'bamboo' => _bamboo,
    'stained' => mixColor(_maple, c, 0.82),
    _ => _maple,
  };
  // Seven plies in eight rows: the faces outside, the paint below.
  if (ty == 7) return b.deck == 'painted' ? c : shadeColor(face, 0.8);
  if (ty == 0) return face;
  final light = mixColor(_maple, _white, 0.18), dark = shadeColor(_maple, 0.74);
  final dye = b.color('ply');
  return switch (b.edge) {
    'dyed' => ty.isOdd ? dye : light,
    'solid' => ty.isOdd ? dye : shadeColor(dye, 0.78),
    _ => ty.isOdd ? light : dark,
  };
}

void _wheel(Painter p, BoardSpec b) {
  final (JewelMaterial m, bool clear) = switch (b.compound) {
    'soft' => (JewelMaterial.rubber, false),
    'translucent' => (JewelMaterial.acrylic, true),
    'clay' => (JewelMaterial.rubber, false),
    'steel' => (JewelMaterial.steel, false),
    _ => (JewelMaterial.plastic, false),
  };
  final clay = b.compound == 'clay', steel = b.compound == 'steel';
  final c = b.color('wheel');
  int urethane(double t, int tx, int ty, {bool rim = false}) {
    var k = materialShine(m, c, t);
    // Hard wheels are glassy (a white glint), soft ones satin, clay
    // chalky and flecked.
    if (b.compound == 'hard' && t > 0.8) k = mixColor(k, _white, 0.6);
    if (b.compound == 'soft') k = mixColor(shadeColor(c, 0.92), k, 0.4);
    if (clay) {
      k = mixColor(c, k, 0.4);
      final n = _h(tx, ty, 11);
      if (n < 0.1) k = shadeColor(k, 0.88);
      if (n > 0.93) k = mixColor(k, _white, 0.2);
    }
    if (b.wear == 2 && _h(tx, ty, 60) < 0.2) k = shadeColor(k, 0.78);
    return clear ? _alpha(k, rim ? 0.9 : 0.7) : k;
  }

  p.region(BoardTex.wheelFace);
  const r = 11.6;
  final core = steel ? 0.0 : b.coreShare;
  final conical = b.wheel == 'conical';
  final open = b.wheel == 'vintage' || b.wheel == 'rollerSkate';
  p.plotEach(0, 0, 24, 24, (x, y) {
    final dx = x - 12, dy = y - 12;
    final d = math.sqrt(dx * dx + dy * dy) / r;
    // Lit from the upper left.
    final light = (-dx - dy * 1.3) / (r * 1.7);
    final tx = x.floor(), ty = y.floor();
    if (d < 0.09) return 0xFF24242A; // the axle's end
    if (d < 0.2) return materialShine(JewelMaterial.steel, 0, 0.7 + light);
    if (d < 0.34) {
      // The bearing: its shield, or (old wheels) its loose balls.
      if (open) {
        return _h(tx, ty, 2) < 0.5
            ? materialShine(JewelMaterial.steel, 0, 0.9)
            : 0xFF3A3A40;
      }
      return materialShine(
        JewelMaterial.enamel,
        b.color('bearing'),
        0.45 + light * 0.5,
      );
    }
    if (d < core) {
      final edge = d > core - 0.07;
      return materialShine(
        JewelMaterial.plastic,
        b.color('core'),
        (edge ? 0.25 : 0.5) + light * 0.4,
      );
    }
    var t = 0.5 + light * 0.42;
    if (d > 0.84) t -= 0.2; // the rounded lip
    if (conical && d < 0.72) t -= 0.16; // the dish
    if (conical && d > 0.72 && d < 0.8) t += 0.2;
    // A glint on the shoulder, towards the light.
    if (d > 0.6 && d < 0.8 && light > 0.3) t = 0.95;
    return urethane(t, tx, ty, rim: d > 0.84);
  });
  // The tread: a band of light along it, the outside edge at the top.
  p.region(BoardTex.tread);
  const band = [0.3, 0.52, 0.86, 0.66, 0.52, 0.46, 0.36, 0.22];
  p.texels(
    0,
    0,
    24,
    8,
    (tx, ty) => urethane(band[ty], tx, ty, rim: ty == 0 || ty == 7),
  );
}

void _trucks(Painter p, BoardSpec b) {
  final (m, tint) = truckMetal(b);
  final raw = b.truckFinish == 'raw';
  int metal(int tx, int ty) {
    final t = tx ~/ 4 / 5;
    // Raw cast metal keeps to the middle of its ramp and has a grain.
    if (!raw) return materialShine(m, tint, t);
    final k = materialShine(m, tint, 0.2 + t * 0.55);
    final n = _h(tx, ty, 9);
    return n < 0.22 ? shadeColor(k, 0.9) : k;
  }

  // Ground on: the finish gone from the hanger towards its ends.
  final coated = !const {'raw', 'polished'}.contains(b.truckFinish);
  p.region(BoardTex.hanger);
  p.texels(
    0,
    0,
    24,
    6,
    (tx, ty) => coated && ty >= 6 - b.wear * 2 && _h(tx, ty, 58) < 0.75
        ? materialShine(JewelMaterial.steel, 0, 0.25 + tx ~/ 4 / 5 * 0.5)
        : metal(tx, ty),
  );
  for (final (rect, channel) in [
    (BoardTex.rail, 'rail'),
    (BoardTex.guard, 'guard'),
    (BoardTex.coper, 'coper'),
  ]) {
    p.region(rect);
    p.texels(0, 0, 24, 6, (tx, ty) {
      final k = materialShine(
        JewelMaterial.plastic,
        b.color(channel),
        tx ~/ 4 / 5,
      );
      // Scraped pale along their length.
      return _h(tx ~/ 3, ty, 59) < const [0, 0.15, 0.45][b.wear]
          ? mixColor(k, _white, 0.4)
          : k;
    });
  }
  p.region(BoardTex.base);
  p.texels(0, 0, 24, 6, metal);
  p.region(BoardTex.steel);
  p.texels(
    0,
    0,
    24,
    6,
    (tx, ty) => materialShine(JewelMaterial.steel, 0, tx ~/ 4 / 5),
  );
  p.region(BoardTex.riser);
  p.texels(
    0,
    0,
    24,
    6,
    (tx, ty) => mixColor(
      b.color('riser'),
      materialShine(JewelMaterial.rubber, b.color('riser'), tx ~/ 4 / 5),
      0.8,
    ),
  );
  // The kingpin's stack, top to bottom: washer, cushion, the hanger's
  // ring, cushion, nut.
  p.region(BoardTex.bushing);
  p.texels(0, 0, 24, 12, (tx, ty) {
    final t = tx ~/ 4 / 5;
    if (ty == 0 || ty == 11) return materialShine(JewelMaterial.steel, 0, t);
    if (ty == 5 || ty == 6) return materialShine(m, tint, t);
    return materialShine(JewelMaterial.plastic, b.color('bushing'), t * 0.9);
  });
}
