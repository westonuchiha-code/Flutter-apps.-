import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'legwear.dart';

const _white = 0xFFFFFFFF;

/// Skirts: a pleated mini, a plaid mini, a denim mini and a long flowy
/// skirt. Each is a tube of its own from the seat at the hips (see
/// `legwear.dart`: `buildSkirt`), sorted with the bare legs inside it, a
/// dark plate under its hem; its waistband and yoke are the seat on the
/// torso picture.
enum _Kind { pleated, plaid, denim, flowy }

const _mini = SkirtCut(
  hemT: 0.36,
  flare: 1.42,
  mid: [(0.45, 0.5)],
  rows: 16,
  follow: 0.45,
);
const _denimCut = SkirtCut(
  hemT: 0.4,
  flare: 1.22,
  mid: [(0.5, 0.55)],
  rows: 16,
  follow: 0.4,
);
const _flowyCut = SkirtCut(
  hemT: 1.72,
  flare: 2.05,
  mid: [(0.2, 0.14), (0.5, 0.45), (0.78, 0.78)],
  rows: 44,
  follow: 0.85,
);

SkirtCut _cut(_Kind k) => switch (k) {
  _Kind.pleated || _Kind.plaid => _mini,
  _Kind.denim => _denimCut,
  _Kind.flowy => _flowyCut,
};

Cloth _cloth(_Kind k) => switch (k) {
  _Kind.denim => Cloth.denim,
  _Kind.flowy => Cloth.lycra,
  _ => Cloth.twill,
};

List<LimbRing> Function(BodyForm) _fit(_Kind k) =>
    (f) => skirtLegs(f, _cut(k));

/// The tartan of the plaid mini at texel ([x], [y]): ground, a broad
/// dark band, a bold stripe of the trim and a fine light line, woven
/// across and down.
int _tartan(FacetSpec s, double x, double y) {
  final c = s.palette;
  final trim = bottomTrimOf(s, 0xFFF2D23A);
  final dark = mixColor(c.bottomShade, c.line, 0.35);
  int band(double t) {
    final m = (t % 10 + 10) % 10;
    if (m < 3) return 2; // broad dark
    if (m >= 6 && m < 7) return 3; // bold stripe
    if (m >= 8.5 && m < 9) return 1; // fine light line
    return 0;
  }

  final a = band(x), b = band(y);
  // Where two bands cross, the weave shows them both (a twill step).
  final pick = ((x.floor() + y.floor()) % 2 == 0) ? a : b;
  final hit = math.max(a, b) == 3 ? 3 : (a == 2 && b == 2 ? 4 : pick);
  return switch (hit) {
    2 => mixColor(c.bottom, dark, 0.55),
    3 => trim,
    4 => dark,
    1 => mixColor(c.bottom, _white, 0.55),
    _ => c.bottom,
  };
}

/// The skirt's own picture (the top [_cut].rows of the leg picture):
/// x = 0 is the middle of the back, x = w the middle of the front.
void _skirtPicture(Painter p, FacetSpec s, _Kind k) {
  final c = s.palette;
  final cut = _cut(k);
  final w = p.w;
  final (top, hem) = skirtRows(cut, p.h);
  final light = clothLight(_cloth(k), c.bottom);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  p.rect(0, top, w, hem + 0.6, c.bottom);
  // Panels are w / 8 wide (sixteen round, half of them here).
  final pw = w / (skirtSides / 2);
  switch (k) {
    case _Kind.plaid || _Kind.pleated:
      if (k == _Kind.plaid) {
        p.texels(0, top, w, hem, (tx, ty) => _tartan(s, tx + 0.0, ty * 0.9));
      } else {
        paintCloth(p, s, Cloth.twill, 0, top, w, hem);
      }
      // Knife pleats: every panel folds over the next, a lit edge on its
      // fold and the crease's shadow under it, widening to the hem.
      for (var i = 0; i < skirtSides / 2; i++) {
        final x = i * pw;
        p.poly(
          [
            (x + pw - 0.6, top + 2),
            (x + pw, top + 2),
            (x + pw + 0.3, hem),
            (x + pw - 1.3, hem),
          ],
          c.bottomShade,
          opacity: 0.75,
        );
        p.line(x + 0.3, top + 2, x + 0.1, hem, light, width: 0.7);
      }
      // The stripe round the hem.
      if (k == _Kind.pleated) {
        final trim = bottomTrimOf(s, _white);
        p.rect(0, hem - 3, w, hem - 2.2, trim);
        p.rect(0, hem - 1.6, w, hem - 1.1, trim);
      }
    case _Kind.denim:
      paintCloth(p, s, Cloth.denim, 0, top, w, hem);
      final thread = bottomThread(c, bottomTrimOf(s, bottomThread(c)));
      // The front's seam, stitched either side, and the back's.
      p.rect(w - 1, top, w, hem, c.bottomShade);
      paintStitch(p, w - 2.2, top, w - 2.2, hem - 2, thread);
      p.rect(0, top, 0.8, hem, c.bottomShade);
      paintStitch(p, 1.8, top, 1.8, hem - 2, thread);
      // Side seams, a fade down the front, a little split at the back.
      p.rect(w / 2 - 0.5, top, w / 2 + 0.5, hem, c.bottomShade);
      paintStitch(p, w / 2 + 1.3, top, w / 2 + 1.3, hem - 2, thread);
      p.tint(
        w * 0.62,
        top,
        w - 3,
        hem,
        mixColor(c.bottom, _white, 0.4),
        (x, y) => 0.6 - (y - top) / (hem - top) * 0.3,
        max: 0.5,
      );
      p.poly([(0, hem - 5), (1.6, hem), (0, hem)], deep);
      // The hem, frayed.
      paintStitch(p, 0, hem - 2.2, w, hem - 2.2, thread, on: 1.5);
      p.shape(
        0,
        hem - 1,
        w,
        hem + 0.6,
        (x, y) => (x.floor() * 7) % 5 < 2,
        mixColor(c.bottom, _white, 0.6),
      );
    case _Kind.flowy:
      paintCloth(p, s, Cloth.lycra, 0, top, w, hem);
      final trim = bottomTrimOf(s, _white);
      // A scatter of little flowers, then a border of them at the hem.
      for (var y = top + 3.0, r = 0; y < hem - 7; y += 4.2, r++) {
        for (var x = (r.isOdd ? 2.0 : 0.0); x < w; x += 4.5) {
          p.rect(x, y, x + 1, y + 1, trim);
          p.rect(x + 1, y + 1, x + 1.6, y + 1.6, mixColor(trim, c.bottom, 0.5));
        }
      }
      p.rect(0, hem - 5, w, hem - 4.3, trim);
      for (var x = 0.5; x < w; x += 3) {
        p.ellipse(x + 1, hem - 2.6, 1, 1, trim);
        p.rect(x + 0.6, hem - 2.9, x + 1.4, hem - 2.3, c.bottom);
      }
      // Soft gathers falling from the waist, deeper toward the hem.
      for (var i = 0; i < skirtSides / 2; i++) {
        final x = i * pw + pw * 0.4;
        p.poly(
          [(x, top + 4), (x + 0.6, top + 4), (x + 1.6, hem), (x - 0.8, hem)],
          c.bottomShade,
          opacity: 0.55,
        );
        p.line(x - 1.2, top + 8, x - 1.6, hem - 6, light, width: 0.6);
      }
      p.rect(0, hem - 1, w, hem, c.bottomShade, opacity: 0.6);
  }
  // Shade down the sides (the middle of the picture) and under the seat.
  p.tint(
    0,
    top,
    w,
    hem,
    c.bottomShade,
    (x, y) {
      final d = ((x - w / 2) / (w * 0.18)).abs();
      return (1 - d).clamp(0.0, 1.0) * 0.6;
    },
    max: 0.5,
    levels: 3,
  );
  paintCast(p, top, 2.5, deep, max: 0.6);
  // A line of shadow at the very hem's edge.
  p.rect(0, hem, w, hem + 0.6, deep);
}

void _leg(Painter p, FacetSpec s, _Kind k) {
  p.region(Tex.leg);
  paintSkirtLegs(p, s, _cut(k));
  _skirtPicture(p, s, k);
}

void _seat(Painter p, FacetSpec s, double from, _Kind k) {
  final c = s.palette;
  final denim = k == _Kind.denim;
  paintBottomSeat(
    p,
    s,
    from,
    SeatLook(
      cloth: _cloth(k),
      waist: denim ? Waist.jeans : Waist.skirt,
      fly: denim,
      pockets: denim,
      backPockets: denim,
      ridge: false,
      rise: k == _Kind.flowy ? 0.04 : 0,
    ),
    thread: denim ? bottomTrimOf(s, bottomThread(c)) : null,
  );
  final w = p.w, h = p.h;
  final row = torsoRowOf(s, h);
  final band = seatBandRow(
    s,
    SeatLook(cloth: Cloth.twill, rise: k == _Kind.flowy ? 0.04 : 0),
    row,
  );
  final start = row(skirtTopY(s));
  if (k == _Kind.plaid) {
    // The same tartan as the skirt's picture: across from the middle of
    // the back, mirrored at the front.
    final bx = ((Tex.torsoFront + 0.5) % 1) * w;
    p.texels(0, band + 2.6, w, start + 0.5, (tx, ty) {
      final m = (tx - bx) % w;
      return _tartan(s, math.min(m, w - m), (ty - start) * 0.9);
    });
  }
  if (k == _Kind.pleated || k == _Kind.plaid) {
    // The pleats begin under the band.
    for (var i = 0; i < 16; i++) {
      final x = i * w / 16;
      p.line(x, band + 3.5, x + 0.2, start + 1, c.bottomShade);
    }
  }
  if (k == _Kind.flowy) {
    // Gathered into the band: little tucks.
    for (var i = 0; i < 24; i++) {
      final x = i * w / 24;
      p.line(x, band + 3.2, x, band + 5.5, c.bottomShade);
    }
  }
  paintSkirtLining(p, s);
}

BottomPart _part(
  _Kind k,
  String id,
  String label,
  List<String> channels,
  List<Colorway> colorways,
) => BottomPart(
  defaultFinish: k == _Kind.denim ? FabricFinish.redraw : FabricFinish.painted,
  id: id,
  label: label,
  fit: _fit(k),
  seatEase: 1.08,
  paintLeg: (p, s) => _leg(p, s, k),
  paintSeat: (p, s, from) => _seat(p, s, from, k),
  buildExtra: (b, shade, s) => buildSkirt(b, shade, s, _cut(k)),
  channels: channels,
  colorways: colorways,
);

/// The skirts, in the order the creator lists them.
final List<BottomPart> skirts = [
  _part(
    _Kind.pleated,
    'skirt_pleated_mini',
    'Pleated mini skirt',
    [ColorChannel.bottom, ColorChannel.bottomTrim],
    const [
      Colorway('Mint, grape stripes', {
        ColorChannel.bottom: 0xFF8FE0BC,
        ColorChannel.bottomTrim: 0xFF5A2A8A,
      }),
      Colorway('Tangerine, sky stripes', {
        ColorChannel.bottom: 0xFFFF8A2A,
        ColorChannel.bottomTrim: 0xFF9AD8FF,
      }),
      Colorway('Hot pink, black stripes', {
        ColorChannel.bottom: 0xFFFF4AA0,
        ColorChannel.bottomTrim: 0xFF1C1C24,
      }),
      Colorway('Navy, white stripes', {
        ColorChannel.bottom: 0xFF222C58,
        ColorChannel.bottomTrim: 0xFFF2F0EA,
      }),
    ],
  ),
  _part(
    _Kind.plaid,
    'skirt_plaid_mini',
    'Plaid mini skirt',
    [ColorChannel.bottom, ColorChannel.bottomTrim],
    const [
      Colorway('Lilac tartan, lime', {
        ColorChannel.bottom: 0xFFB49AE8,
        ColorChannel.bottomTrim: 0xFFC8F03A,
      }),
      Colorway('Teal tartan, tangerine', {
        ColorChannel.bottom: 0xFF1E8C8C,
        ColorChannel.bottomTrim: 0xFFFF8A2A,
      }),
      Colorway('Bubblegum tartan, sky', {
        ColorChannel.bottom: 0xFFF2A8C8,
        ColorChannel.bottomTrim: 0xFF3A8AFF,
      }),
      Colorway('Red tartan', {
        ColorChannel.bottom: 0xFFB0222E,
        ColorChannel.bottomTrim: 0xFFF2D23A,
      }),
    ],
  ),
  _part(
    _Kind.denim,
    'skirt_denim_mini',
    'Denim mini skirt',
    [ColorChannel.bottom, ColorChannel.bottomTrim, ColorChannel.bottomMetal],
    const [
      Colorway('Ice wash, pink stitch', {
        ColorChannel.bottom: 0xFFA8C4E4,
        ColorChannel.bottomTrim: 0xFFFF5AA8,
        ColorChannel.bottomMetal: 0xFFE8E8EE,
      }),
      Colorway('Cherry denim, gold', {
        ColorChannel.bottom: 0xFFB02A3A,
        ColorChannel.bottomTrim: 0xFFF2C24A,
        ColorChannel.bottomMetal: 0xFFE0B04A,
      }),
      Colorway('Black denim, lime stitch', {
        ColorChannel.bottom: 0xFF26262E,
        ColorChannel.bottomTrim: 0xFFB8F03A,
        ColorChannel.bottomMetal: 0xFFB8BCC4,
      }),
      Colorway('Mid wash', {
        ColorChannel.bottom: 0xFF5E82B8,
        ColorChannel.bottomTrim: 0xFFE0B060,
        ColorChannel.bottomMetal: 0xFFC89A4A,
      }),
    ],
  ),
  _part(
    _Kind.flowy,
    'skirt_long_flowy',
    'Long flowy skirt',
    [ColorChannel.bottom, ColorChannel.bottomTrim],
    const [
      Colorway('Marigold, little white flowers', {
        ColorChannel.bottom: 0xFFF0A82A,
        ColorChannel.bottomTrim: 0xFFFFF6E0,
      }),
      Colorway('Ultraviolet, lemon flowers', {
        ColorChannel.bottom: 0xFF4A2AA8,
        ColorChannel.bottomTrim: 0xFFF5E03A,
      }),
      Colorway('Sea glass, coral flowers', {
        ColorChannel.bottom: 0xFF8ED8C8,
        ColorChannel.bottomTrim: 0xFFFF6A5A,
      }),
      Colorway('Black, pale flowers', {
        ColorChannel.bottom: 0xFF1E1E24,
        ColorChannel.bottomTrim: 0xFFE8E0D0,
      }),
    ],
  ),
];
