/// 4koma 4, "Saturday": the most realistic people this pixel kit can
/// manage, in a sunny kitchen. Figures about 78 px tall with real
/// proportions (7.5 heads), shaded as rounded forms under one window
/// light, anti-aliased edges, folds, hair and faces; a close-up for the
/// twist. Everything is painted with shapes on a 4× grid ([Painter]) and
/// reduced to a fixed palette per sprite, like a pixel artist working
/// over a 3D sketch.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'kit.dart';

// Materials.
final _skin = Mat(0xFFE2AE8E, dark: 0xFF8E5546, light: 0xFFF8D8C0, levels: 7);
final _skinShade = Mat(0xFFC88E72, dark: 0xFF74413A, light: 0xFFE8B898);
final _hairM = Mat(0xFF3A2B24, dark: 0xFF161012, light: 0xFF6E5444, levels: 5);
final _hairW = Mat(0xFF8A4E2E, dark: 0xFF3A1C16, light: 0xFFC88A58, levels: 6);
final _suit = Mat(0xFF2F3B58, dark: 0xFF141828, light: 0xFF5B6E96, levels: 6);
final _shirt = Mat(0xFFE6EAF0, dark: 0xFF8E96AE, light: 0xFFFFFFFF, levels: 5);
final _shoe = Mat(0xFF4A2E22, dark: 0xFF1A0E0C, light: 0xFF8A5E46, shine: 0.3);
final _leather = Mat(0xFF7A4A2A, dark: 0xFF2E1810, light: 0xFFB27A4A);
final _cardigan = Mat(
  0xFFC27E84,
  dark: 0xFF5E2A3A,
  light: 0xFFEEB8B4,
  levels: 6,
);
final _jeans = Mat(0xFF3E5274, dark: 0xFF161E32, light: 0xFF7088B0);
final _top = Mat(0xFF5E7E6E, dark: 0xFF22342E, light: 0xFF96B4A2);
final _mugM = Mat(0xFFE8E4DC, dark: 0xFF8A8478, light: 0xFFFFFFFF, shine: 0.5);
final _mugBlue = Mat(0xFF3C6E9E, dark: 0xFF16283E, light: 0xFF7EAAD2);
final _woodM = Mat(0xFF9A6A40, dark: 0xFF4A2C18, light: 0xFFD2A070, levels: 6);

/// One flat colour as a material (no shading).
Mat _solid(int c) => Mat(c, levels: 1, dark: c, light: c);

const _eye = 0xFF2A1C1A, _lip = 0xFFB4645C, _brow = 0xFF6A4A3C;

/// Mirrors x for figures drawn facing left (the light stays on the left).
class _Fig {
  _Fig(this.p, {this.left = false});
  final Painter p;
  final bool left;
  double x(double v) => left ? p.w - v : v;
  (double, double) pt(double a, double b) => (x(a), b);
  List<(double, double)> pts(List<(double, double)> l) => [
    for (final (a, b) in l) (x(a), b),
  ];

  void ball(
    double cx,
    double cy,
    double rx,
    double ry,
    Mat m, {
    double bias = 0,
    double ambient = 0.3,
    double alpha = 1,
  }) =>
      p.ball(x(cx), cy, rx, ry, m, bias: bias, ambient: ambient, alpha: alpha);
  void limb(
    double x0,
    double y0,
    double x1,
    double y1,
    double r0,
    double r1,
    Mat m, {
    double bias = 0,
  }) => p.limb(x(x0), y0, x(x1), y1, r0, r1, m, bias: bias);
  void body(
    List<(double, double)> l,
    Mat m, {
    double bias = 0,
    double round = 0.85,
    double tilt = 0,
  }) => p.body(pts(l), m, bias: bias, round: round, tilt: tilt);
  void flat(List<(double, double)> l, int c, {double alpha = 1}) =>
      p.flat(pts(l), c, alpha: alpha);
  void stroke(List<(double, double)> l, double w, int c, {double alpha = 1}) =>
      p.stroke(pts(l), w, c, alpha: alpha);
}

/// Finishes a figure: resolve the samples, a fixed palette, then the
/// face drawn pixel by pixel (eyes, brows, mouth) with a pixel_kit Canvas.
Sprite _finish(
  Painter p,
  int colours,
  void Function(Canvas c) face, {
  double contour = 0.18,
}) {
  final px = limitColours(p.resolve(contour: contour), colours);
  final c = Canvas(px, p.w, p.h);
  face(c);
  return spriteOf(p.w, p.h, px);
}

/// A man's head in profile (facing right before mirroring), hair short.
void _manHead(_Fig f, double cx, double cy, {double tilt = 0}) {
  // Skull, jaw, nose, ear.
  f.ball(cx, cy, 4.2, 5.3, _skin);
  f.ball(cx + 1.3 + tilt * 0.4, cy + 3.0 - tilt * 0.6, 3.0, 2.5, _skin);
  f.flat([
    (cx + 3.6, cy - 0.6),
    (cx + 5.0, cy + 1.9 - tilt * 0.4),
    (cx + 3.7, cy + 2.2 - tilt * 0.2),
  ], 0xFFE8B898);
  f.ball(cx - 1.2, cy + 0.7, 1.0, 1.5, _skinShade);
  // Hair: short, dark, a little sideburn.
  f.body(
    [
      (cx - 4.5, cy + 0.8),
      (cx - 4.6, cy - 2.6),
      (cx - 3.0, cy - 5.0),
      (cx + 0.2, cy - 6.0),
      (cx + 3.3, cy - 5.0),
      (cx + 4.6, cy - 3.0),
      (cx + 3.0, cy - 3.2),
      (cx + 0.6, cy - 2.8),
      (cx - 0.4, cy - 1.0),
      (cx - 0.6, cy + 1.6),
      (cx - 2.4, cy + 1.6),
      (cx - 3.2, cy + 3.0),
    ],
    _hairM,
    round: 0.6,
    tilt: -0.3,
  );
}

void _manFace(Canvas c, _Fig f, double cx, double cy, {bool sip = false}) {
  int ix(double v) => f.x(v).floor();
  // Brow, eye (a lash line and the iris), mouth.
  c.plot(ix(cx + 2.8), (cy - 1.8).floor(), _brow);
  c.plot(ix(cx + 2.6), (cy - 0.2).floor(), _eye);
  if (!sip) c.plot(ix(cx + 3.4), (cy + 3.4).floor(), _lip);
}

/// The suit man, standing. [pose]: 'rush' (striding, briefcase swinging,
/// tie flying) or 'sip' (standing, gulping coffee, briefcase down).
Sprite manStanding(String pose, {bool left = true}) {
  final p = Painter(52, 86);
  final f = _Fig(p, left: left);
  final rush = pose == 'rush';
  final hx = rush ? 28.5 : 26.0, hy = rush ? 10.5 : 10.0;
  // Far leg and far arm first (in shadow).
  if (rush) {
    f.limb(25, 45, 21, 61, 3.4, 2.7, _suit, bias: -0.18);
    f.limb(21, 61, 16, 77, 2.7, 2.1, _suit, bias: -0.18);
    f.body([(12, 76), (18.5, 76), (19, 80.5), (11.5, 80.5)], _shoe, bias: -0.1);
    f.limb(27, 20.5, 31, 31, 2.6, 2.2, _suit, bias: -0.2);
    f.limb(31, 31, 35.5, 37.5, 2.2, 1.8, _suit, bias: -0.2);
    f.ball(36.6, 39, 1.6, 1.8, _skin, bias: -0.2);
  } else {
    f.limb(24.5, 45, 24, 62, 3.3, 2.6, _suit, bias: -0.18);
    f.limb(24, 62, 23.5, 78, 2.6, 2.1, _suit, bias: -0.18);
    f.body([(21, 77), (28.5, 77), (29, 81), (20.5, 81)], _shoe, bias: -0.1);
    f.limb(24, 20.5, 23, 32, 2.6, 2.2, _suit, bias: -0.2);
    f.limb(23, 32, 24.5, 42, 2.2, 1.8, _suit, bias: -0.2);
    f.ball(24.8, 43.6, 1.6, 1.9, _skin, bias: -0.2);
    // Briefcase on the floor behind him.
    f.body([(6, 69), (21, 69), (21, 81), (6, 81)], _leather, round: 0.4);
    f.stroke([(10, 69), (11, 66.5), (16, 66.5), (17, 69)], 1.0, 0xFF2E1810);
    f.stroke([(6, 73), (21, 73)], 0.7, 0xFF2E1810, alpha: 0.6);
  }
  // Neck, then the torso: shirt front and the jacket over it.
  f.limb(hx - 2, hy + 4.4, hx - 3, hy + 9, 1.9, 2.1, _skin, bias: -0.1);
  final lean = rush ? 1.6 : 0.0;
  f.body(
    [
      (20.0 + lean, 18.6),
      (28.5 + lean, 18.0),
      (31.2 + lean, 23.5),
      (30.4 + lean * 0.6, 35),
      (31.0, 46),
      (19.5, 46),
      (20.4, 35),
      (19.4 + lean * 0.6, 24),
    ],
    _suit,
    round: 0.65,
  );
  // Shirt and tie in the jacket's opening.
  f.flat([
    (27.2 + lean, 18.4),
    (29.6 + lean, 19.4),
    (30.2 + lean * 0.8, 27),
    (28.0 + lean * 0.8, 23),
  ], 0xFFEDEFF4);
  if (rush) {
    // Tie flying back over the shoulder.
    f.stroke(
      [(28.6 + lean, 20.5), (26, 21.5), (22.5, 21.2), (20, 19.8)],
      1.7,
      0xFFA8323C,
    );
    f.stroke([(26, 21.9), (21.5, 21.6)], 0.6, 0xFF6E1E28);
  } else {
    f.stroke([(29.0, 20.4), (29.6, 25), (29.4, 28.5)], 1.6, 0xFFA8323C);
    f.stroke([(29.8, 25), (29.6, 28.2)], 0.5, 0xFF6E1E28);
  }
  // Jacket lapel, pocket, buttons, folds.
  f.stroke(
    [(28 + lean, 18.6), (29.6 + lean * 0.8, 28)],
    0.8,
    0xFF141828,
    alpha: 0.7,
  );
  f.stroke([(22, 36), (25, 36)], 0.6, 0xFF141828, alpha: 0.6);
  f.ball(30.0 + lean * 0.5, 31, 0.5, 0.5, Mat(0xFF101420));
  f.ball(30.2, 37, 0.5, 0.5, Mat(0xFF101420));
  f.stroke([(21, 26), (23, 33)], 0.5, 0xFF141828, alpha: 0.5);
  // Near leg.
  if (rush) {
    f.limb(25, 45, 31, 60, 3.5, 2.8, _suit);
    f.limb(31, 60, 31.5, 77.5, 2.8, 2.2, _suit);
    f.body([(29, 76.5), (36.5, 77.5), (37.5, 81.5), (29, 81.5)], _shoe);
    f.stroke([(29, 61), (31.5, 65)], 0.6, 0xFF141828, alpha: 0.5);
  } else {
    f.limb(25.5, 45, 26.5, 62, 3.4, 2.7, _suit);
    f.limb(26.5, 62, 27, 78, 2.7, 2.2, _suit);
    f.body([(24.5, 77), (33, 77.5), (33.5, 81.5), (24, 81.5)], _shoe);
  }
  f.stroke([(19.5, 45.6), (31, 45.6)], 0.6, 0xFF141828, alpha: 0.6);
  // Head.
  _manHead(f, hx, hy, tilt: rush ? 0 : 1.5);
  // Near arm.
  if (rush) {
    f.limb(23.5, 20.5, 20.5, 32, 2.8, 2.3, _suit);
    f.limb(20.5, 32, 18.5, 41, 2.3, 1.9, _suit);
    f.ball(18.2, 42.8, 1.7, 1.9, _skin);
    // Briefcase swinging back.
    f.body([(9, 45), (24, 44), (25, 55), (10, 56)], _leather, round: 0.4);
    f.stroke(
      [(15, 44.6), (16.5, 42.4), (20, 42.2), (21, 44.4)],
      1.0,
      0xFF2E1810,
    );
    f.stroke([(9.4, 48.6), (24.4, 47.6)], 0.7, 0xFF2E1810, alpha: 0.6);
    f.ball(17, 48.3, 0.8, 0.6, Mat(0xFFE8C060));
  } else {
    // Mug raised to the mouth.
    f.limb(24, 20.5, 29.5, 29, 2.8, 2.3, _suit);
    f.limb(29.5, 29, 31, 18.5, 2.3, 1.9, _suit);
    f.ball(31.4, 17.4, 1.8, 1.8, _skin);
    f.body(
      [(30.4, 10.8), (35.4, 9.6), (36.4, 15.2), (31.4, 16.4)],
      _mugBlue,
      round: 0.7,
    );
    f.stroke([(30.8, 13.2), (29.2, 14.2), (30.2, 16)], 0.9, 0xFF2C5478);
  }
  return _finish(p, 56, (c) {
    _manFace(c, f, hx, hy, sip: !rush);
    if (!rush) {
      // Eyes squeezed shut while gulping: a lid line, not an eye.
      c.plot(f.x(hx + 2.6).floor(), (hy - 0.2).floor(), 0xFF8E5546);
    }
  });
}

/// The man sitting (facing left by default): jacket off, tie loose,
/// shirt sleeves; hands on the table edge.
Sprite manSeated({bool left = true}) {
  final p = Painter(48, 66);
  final f = _Fig(p, left: left);
  const hx = 26.0, hy = 8.0;
  // Far arm on the table.
  f.limb(25, 17, 27, 29, 2.4, 2.1, _shirt, bias: -0.2);
  f.limb(27, 29, 35, 30.5, 2.1, 1.7, _shirt, bias: -0.2);
  f.ball(36.5, 30.4, 1.6, 1.5, _skin, bias: -0.2);
  f.limb(hx - 2, hy + 4.3, hx - 3, hy + 9, 1.9, 2.1, _skin, bias: -0.1);
  // Shirt torso, sitting.
  f.body(
    [
      (19.6, 16.6),
      (28.0, 16.2),
      (30.8, 21.5),
      (29.8, 33),
      (30.6, 44),
      (19.0, 44),
      (19.6, 32),
      (19.0, 22),
    ],
    _shirt,
    round: 0.65,
  );
  // Open collar, loose tie.
  f.flat([(26.6, 16.6), (29.2, 17.4), (28.2, 21.4)], 0xFFE2AE8E);
  f.stroke([(27.8, 19.6), (28.6, 23), (28.0, 28)], 1.6, 0xFFA8323C);
  f.stroke([(28.8, 23), (28.4, 27.6)], 0.5, 0xFF6E1E28);
  f.stroke([(22, 24), (24, 31)], 0.5, 0xFF8E96AE, alpha: 0.7);
  f.stroke([(20.5, 36), (27, 37)], 0.5, 0xFF8E96AE, alpha: 0.6);
  // Belt line.
  f.stroke([(19.2, 40.5), (30.4, 40.5)], 0.9, 0xFF2A2020);
  _seatedLegs(f, _suit, _shoe);
  _manHead(f, hx, hy);
  // Near arm.
  f.limb(23, 17.4, 25, 30, 2.6, 2.2, _shirt);
  f.limb(25, 30, 34, 31.5, 2.2, 1.8, _shirt);
  f.stroke([(24, 26), (25.5, 28)], 0.5, 0xFF8E96AE, alpha: 0.7);
  f.ball(35.4, 31.6, 1.7, 1.6, _skin);
  return _finish(p, 44, (c) {
    _manFace(c, f, hx, hy);
    // A sheepish glance down: the eye a pixel lower, the lid shaded.
    c.plot(f.x(hx + 2.6).floor(), (hy - 0.2).floor(), 0xFFC08470);
    c.plot(f.x(hx + 2.6).floor(), (hy + 0.8).floor(), _eye);
  });
}

/// Legs of a seated figure: thighs forward along the seat (y 44), shins
/// down to the floor (y 64), shoes.
void _seatedLegs(_Fig f, Mat pants, Mat shoes) {
  f.limb(25, 41, 37, 42.5, 3.6, 3.0, pants, bias: -0.2);
  f.limb(37, 42.5, 37.5, 60.5, 2.8, 2.2, pants, bias: -0.2);
  f.body([(35, 59.5), (42.5, 60), (43, 64), (35, 64)], shoes, bias: -0.15);
  f.limb(23, 42, 35, 44, 3.8, 3.1, pants);
  f.limb(35, 44, 34, 61, 2.9, 2.3, pants);
  f.stroke([(28, 43.6), (33, 44.4)], 0.5, 0xFF101420, alpha: 0.5);
  f.body([(31.5, 60.4), (39.5, 61), (40, 64.5), (31.5, 64.5)], shoes);
}

/// The woman sitting (facing right by default): long auburn hair, a
/// cardigan over a green top, both hands round a mug.
Sprite womanSeated({bool left = false, bool smile = false}) {
  final p = Painter(48, 66);
  final f = _Fig(p, left: left);
  const hx = 25.5, hy = 8.0;
  // Hair falling down the back (behind everything).
  f.body(
    [
      (hx - 4.8, hy - 1),
      (hx - 1, hy - 4),
      (hx + 2, hy + 2),
      (hx + 0.5, hy + 12),
      (hx - 2.0, hy + 20),
      (hx - 6.8, hy + 19),
      (hx - 6.4, hy + 8),
    ],
    _hairW,
    round: 0.7,
  );
  // Far arm.
  f.limb(26, 17, 28.5, 28, 2.3, 2.0, _cardigan, bias: -0.2);
  f.limb(28.5, 28, 35.5, 27.5, 2.0, 1.6, _cardigan, bias: -0.2);
  f.limb(hx - 1.6, hy + 4.4, hx - 2.4, hy + 9, 1.6, 1.8, _skin, bias: -0.1);
  // Torso.
  f.body(
    [
      (20.4, 17.2),
      (27.4, 16.4),
      (30.6, 22.5),
      (30.2, 27),
      (28.6, 33),
      (29.6, 44),
      (19.4, 44),
      (20.0, 32),
      (19.6, 23),
    ],
    _cardigan,
    round: 0.7,
  );
  // The top in the cardigan's V, a fold, a button.
  f.body(
    [(26.2, 16.6), (28.6, 17.4), (30.4, 22.6), (29.0, 27.4)],
    _top,
    round: 0.3,
  );
  f.stroke([(26.4, 17), (28.8, 28), (28.6, 40)], 0.7, 0xFF8E4A58, alpha: 0.8);
  f.stroke([(21.5, 30), (24.5, 35)], 0.5, 0xFF8E4A58, alpha: 0.6);
  _seatedLegs(f, _jeans, _shoe);
  // Head: skull, softer jaw, small nose; ear under the hair.
  f.ball(hx, hy, 3.9, 5.0, _skin);
  f.ball(hx + 1.2, hy + 2.6, 2.7, 2.3, _skin);
  f.flat([
    (hx + 3.3, hy - 0.4),
    (hx + 4.4, hy + 1.8),
    (hx + 3.4, hy + 2.0),
  ], 0xFFE8B898);
  // Hair over the head: a side parting, fringe swept back, tucked.
  f.body(
    [
      (hx - 4.6, hy + 2.5),
      (hx - 4.4, hy - 2.8),
      (hx - 2.6, hy - 5.0),
      (hx + 0.6, hy - 5.8),
      (hx + 3.4, hy - 4.6),
      (hx + 4.4, hy - 2.2),
      (hx + 3.6, hy - 1.6),
      (hx + 1.4, hy - 3.0),
      (hx - 0.2, hy - 1.4),
      (hx - 0.8, hy + 3.4),
      (hx - 2.0, hy + 6.0),
      (hx - 3.6, hy + 6.4),
    ],
    _hairW,
    round: 0.55,
    tilt: -0.3,
  );
  f.stroke(
    [(hx - 3, hy - 3.6), (hx - 1.6, hy + 1)],
    0.5,
    0xFFC88A58,
    alpha: 0.7,
  );
  // Near arm: forearm on the table, hands round the mug.
  f.limb(22.6, 17.8, 24.4, 29.5, 2.5, 2.1, _cardigan);
  f.limb(24.4, 29.5, 33.5, 29.5, 2.1, 1.7, _cardigan);
  f.body(
    [(34.5, 22.6), (40.5, 22.6), (40.2, 30), (34.8, 30)],
    _mugM,
    round: 0.7,
  );
  f.stroke([(40.6, 24.4), (42.2, 25.4), (40.6, 27.6)], 0.8, 0xFFB0A898);
  f.ball(35.2, 28.2, 1.7, 1.6, _skin);
  f.ball(39.4, 28.4, 1.4, 1.3, _skin, bias: -0.1);
  return _finish(p, 48, (c) {
    int ix(double v) => f.x(v).floor();
    c.plot(ix(hx + 2.0), (hy - 1.5).floor(), 0xFF5A3020);
    c.plot(ix(hx + 2.9), (hy - 1.7).floor(), 0xFF5A3020);
    c.plot(ix(hx + 2.4), (hy - 0.2).floor(), _eye);
    if (smile) {
      c.plot(ix(hx + 2.6), (hy + 3.2).floor(), _lip);
      c.plot(ix(hx + 3.4), (hy + 3.0).floor(), _lip);
    } else {
      c.plot(ix(hx + 3.2), (hy + 3.3).floor(), _lip);
    }
  });
}

/// The close-up: her head and shoulders, about 3.5× the size, calm, eyes
/// lowered, a small smile, a mug held low in both hands.
Sprite womanCloseUp() {
  final p = Painter(124, 113, ss: 3);
  final f = _Fig(p);
  const cx = 62.0, cy = 40.0; // head centre
  // An arc of the head's outline (angles in degrees, 180 = left, 270 =
  // top), for the hair.
  List<(double, double)> arc(
    double a0,
    double a1,
    double rx,
    double ry, {
    double oy = -1,
  }) => [
    for (var a = a0; a <= a1 + 0.01; a += 8)
      (
        cx + rx * math.cos(a * math.pi / 180),
        cy + oy + ry * math.sin(a * math.pi / 180),
      ),
  ];
  // Hair behind: long, down past the shoulders on both sides.
  f.body(
    [
      ...arc(150, 300, 15.6, 18.4),
      (cx + 8, cy - 18),
      (cx + 15.5, cy - 4),
      (cx + 16.5, cy + 14),
      (cx + 15, cy + 32),
      (cx + 9, cy + 34),
      (cx + 6, cy + 20),
      (cx - 4, cy + 30),
      (cx - 6, cy + 50),
      (cx - 24, cy + 52),
      (cx - 25, cy + 22),
    ],
    _hairW,
    round: 0.75,
  );
  // Neck, its shadow, the shoulders.
  f.limb(cx - 1, cy + 11, cx - 2, cy + 27, 5.8, 6.8, _skin, bias: -0.06);
  f.stroke(
    [(cx - 6, cy + 16.5), (cx + 5, cy + 17.5)],
    3.0,
    0xFF9A6250,
    alpha: 0.55,
  );
  f.body(
    [
      (cx - 40, cy + 46),
      (cx - 24, cy + 30),
      (cx - 7, cy + 26),
      (cx + 10, cy + 28),
      (cx + 30, cy + 38),
      (cx + 42, cy + 74),
      (cx - 46, cy + 74),
    ],
    _cardigan,
    round: 0.75,
  );
  // Green top in the V of the cardigan, the skin of her neckline.
  f.body(
    [
      (cx - 9, cy + 27),
      (cx + 8, cy + 28),
      (cx + 2, cy + 52),
      (cx - 4, cy + 52),
    ],
    _top,
    round: 0.4,
  );
  f.flat([(cx - 8, cy + 27), (cx + 7, cy + 28), (cx - 1, cy + 35)], 0xFFD8A284);
  f.stroke(
    [(cx - 7, cy + 28.4), (cx - 1, cy + 35), (cx + 6.4, cy + 29)],
    0.6,
    0xFFB07A62,
    alpha: 0.7,
  );
  // Knit ribs along the cardigan's edges, a couple of folds.
  f.stroke(
    [(cx - 9, cy + 27), (cx - 4, cy + 54), (cx - 3, cy + 74)],
    1.8,
    0xFFA4646C,
  );
  f.stroke(
    [(cx + 8, cy + 28), (cx + 2, cy + 54), (cx + 3, cy + 74)],
    1.8,
    0xFFA4646C,
  );
  f.stroke(
    [(cx - 30, cy + 46), (cx - 26, cy + 70)],
    1.0,
    0xFF7E3E4C,
    alpha: 0.5,
  );
  f.stroke(
    [(cx + 24, cy + 42), (cx + 28, cy + 70)],
    1.0,
    0xFF7E3E4C,
    alpha: 0.5,
  );
  // The face: cranium and the cheeks/jaw (3/4 view toward the right).
  f.ball(cx, cy - 1, 12.6, 14.6, _skin);
  f.ball(cx + 1.6, cy + 5.4, 10.9, 10.4, _skin);
  // Shadow down the far side of the face.
  f.stroke(
    [(cx + 12.2, cy - 6), (cx + 12.0, cy + 5), (cx + 8.6, cy + 12.4)],
    1.3,
    0xFFB27A64,
    alpha: 0.4,
  );
  // A little blush.
  f.ball(cx + 8.0, cy + 6.4, 3.0, 2.0, _solid(0xFFE89484), alpha: 0.35);
  f.ball(cx - 5.4, cy + 6.6, 3.6, 2.4, _solid(0xFFE89484), alpha: 0.3);
  // Nose: light down the bridge, shadow on the far side, tip, nostril,
  // and its shadow on the lip.
  f.stroke(
    [(cx + 8.8, cy - 2.4), (cx + 10.9, cy + 5.4)],
    1.1,
    0xFFB47A62,
    alpha: 0.6,
  );
  f.stroke(
    [(cx + 7.8, cy - 2.6), (cx + 9.2, cy + 4.6)],
    0.8,
    0xFFFCE0CC,
    alpha: 0.7,
  );
  f.ball(cx + 10.2, cy + 6.5, 1.9, 1.5, _skin);
  f.stroke([(cx + 7.6, cy + 8.0), (cx + 9.8, cy + 8.3)], 0.9, 0xFF8E5446);
  f.stroke(
    [(cx + 6.6, cy + 9.2), (cx + 10.4, cy + 9.2)],
    0.8,
    0xFFB47A62,
    alpha: 0.45,
  );
  // Eyes lowered: the lid comes most of the way down, so a sliver of
  // white and the bottom of the iris show under a dark lash line.
  for (final (ex, w, k) in [(cx - 3.4, 6.4, 1.0), (cx + 7.0, 4.4, 0.8)]) {
    f.stroke(
      [(ex - w / 2, cy - 1.2), (ex + w / 2, cy - 1.4)],
      1.6 * k,
      0xFFC08A72,
      alpha: 0.45,
    );
    f.ball(ex, cy + 1.3, w / 2, 1.0 * k, _solid(0xFFF0E8E2));
    f.ball(ex + w * 0.1, cy + 1.6, 1.3 * k, 0.8 * k, _solid(0xFF5A3A26));
    f.stroke(
      [
        (ex - w / 2 - 0.3, cy + 1.2),
        (ex - w / 4, cy + 0.5),
        (ex + w / 4, cy + 0.4),
        (ex + w / 2 + 0.9, cy + 0.9),
      ],
      0.9 * k,
      0xFF2A1A18,
    );
    f.stroke(
      [(ex - w / 2 + 0.4, cy - 0.8), (ex + w / 2, cy - 0.9)],
      0.5,
      0xFF9A6250,
      alpha: 0.6,
    );
    f.stroke(
      [(ex - w / 2 + 0.8, cy + 2.6), (ex + w / 2 - 0.2, cy + 2.5)],
      0.5,
      0xFFC08470,
      alpha: 0.5,
    );
    f.stroke(
      [
        (ex - w / 2 - 0.6, cy - 4.0),
        (ex, cy - 5.2),
        (ex + w / 2 + 0.8, cy - 4.6),
      ],
      1.2 * k,
      0xFF6A3A24,
    );
  }
  // Lips: a small, knowing smile.
  f.body(
    [
      (cx + 0.8, cy + 11.0),
      (cx + 4.2, cy + 10.3),
      (cx + 8.2, cy + 10.5),
      (cx + 7.6, cy + 11.6),
      (cx + 4.2, cy + 12.8),
      (cx + 1.2, cy + 11.8),
    ],
    Mat(0xFFC07068, dark: 0xFF7A3634, light: 0xFFE4A094),
    round: 0.5,
  );
  f.stroke(
    [(cx + 0.4, cy + 10.5), (cx + 4.2, cy + 11.4), (cx + 8.6, cy + 10.2)],
    0.7,
    0xFF7A3634,
  );
  f.stroke(
    [(cx + 3, cy + 14.6), (cx + 6, cy + 14.4)],
    0.8,
    0xFFC48A70,
    alpha: 0.5,
  );
  // Hair over the head: parted on the left, swept across the brow and
  // tucked behind the ear; light catching the strands.
  f.body(
    [
      ...arc(160, 330, 14.4, 17.2),
      (cx + 13.6, cy - 5),
      (cx + 10, cy - 9.4),
      (cx + 3, cy - 11.4),
      (cx - 3.5, cy - 9.6),
      (cx - 8, cy - 3.5),
      (cx - 9.6, cy + 5),
      (cx - 10.6, cy + 12),
      (cx - 13.4, cy + 12),
    ],
    _hairW,
    round: 0.6,
    tilt: -0.35,
  );
  for (final (pts, a) in [
    (arc(200, 300, 12.6, 15.6), 0.8),
    (arc(185, 250, 11.0, 13.6), 0.6),
    (arc(250, 320, 11.4, 14.0), 0.55),
  ]) {
    f.stroke(pts, 0.8, 0xFFDCA06A, alpha: a);
  }
  f.stroke(
    [(cx - 3.5, cy - 9.6), (cx + 3, cy - 11.4), (cx + 10, cy - 9.4)],
    0.8,
    0xFF5A2A1C,
    alpha: 0.6,
  );
  f.stroke(
    [(cx - 8, cy - 3), (cx - 9.6, cy + 5), (cx - 11, cy + 12)],
    0.8,
    0xFF3A1C16,
    alpha: 0.7,
  );
  f.stroke(
    [(cx + 13.2, cy - 6), (cx + 15.2, cy + 4), (cx + 14.4, cy + 12)],
    0.7,
    0xFF6A3A22,
    alpha: 0.9,
  );
  // The mug, held low; her near hand round it, sleeve pushed to the
  // knuckles; steam.
  f.body(
    [
      (cx + 14, cy + 48),
      (cx + 33, cy + 48),
      (cx + 32, cy + 70),
      (cx + 15, cy + 70),
    ],
    _mugM,
    round: 0.8,
  );
  f.ball(cx + 23.5, cy + 48.4, 9.5, 2.1, _solid(0xFF6A4026));
  f.stroke(
    [
      (cx + 33, cy + 52),
      (cx + 38, cy + 54),
      (cx + 38, cy + 61),
      (cx + 32.6, cy + 63),
    ],
    2.0,
    0xFFD8D2C8,
  );
  f.stroke(
    [
      (cx + 21, cy + 44),
      (cx + 19, cy + 39),
      (cx + 22, cy + 34),
      (cx + 20, cy + 29),
    ],
    1.0,
    0xFFFFFFFF,
    alpha: 0.45,
  );
  f.stroke(
    [(cx + 26, cy + 43), (cx + 28, cy + 38), (cx + 25.5, cy + 33)],
    0.9,
    0xFFFFFFFF,
    alpha: 0.35,
  );
  f.limb(cx + 2, cy + 66, cx + 15, cy + 63, 5.0, 4.2, _cardigan, bias: -0.05);
  for (var i = 0; i < 4; i++) {
    final y = cy + 54 + i * 3.4;
    f.limb(
      cx + 14.5,
      y,
      cx + 20 - i * 0.6,
      y + 0.6,
      1.5,
      1.3,
      _skin,
      bias: -i * 0.05,
    );
    f.stroke(
      [(cx + 20.2 - i * 0.6, y - 0.6), (cx + 20.2 - i * 0.6, y + 1.4)],
      0.4,
      0xFFB47A62,
      alpha: 0.6,
    );
  }
  return _finish(p, 72, (_) {}, contour: 0);
}

/// The kitchen table, from the front and a little above: the top (a
/// band of light wood), its edge, the apron and two legs.
Sprite tableSprite(int w) {
  const h = 36;
  final p = Painter(w, h);
  final wd = w.toDouble();
  p.body(
    [(3, 0), (wd - 3, 0), (wd, 8), (0, 8)],
    Mat(0xFFB88454, dark: 0xFF6A4224, light: 0xFFE4B888, levels: 6),
    round: 0.25,
    tilt: -0.85,
  );
  // Grain and the window's light on the top.
  final rnd = math.Random(3);
  for (var i = 0; i < 22; i++) {
    final y = 1 + rnd.nextDouble() * 6;
    final x = rnd.nextDouble() * (w - 30) + 6;
    p.stroke(
      [(x, y), (x + 8 + rnd.nextDouble() * 18, y + 0.2)],
      0.4,
      0xFF8A5A34,
      alpha: 0.5,
    );
  }
  p.flat([(10, 1), (50, 1), (40, 7), (2, 7)], 0xFFFFF0D0, alpha: 0.25);
  p.body(
    [(0, 8), (wd, 8), (wd, 11), (0, 11)],
    _woodM,
    round: 0.15,
    bias: -0.05,
  );
  p.stroke([(0, 8.2), (wd, 8.2)], 0.5, 0xFFF0C890, alpha: 0.8);
  p.body(
    [(3, 11), (wd - 3, 11), (wd - 3, 15), (3, 15)],
    _woodM,
    round: 0.2,
    bias: -0.3,
  );
  for (final x in [5.0, wd - 10]) {
    p.body(
      [(x, 11), (x + 5, 11), (x + 4.4, h.toDouble()), (x + 0.6, h.toDouble())],
      _woodM,
      round: 0.7,
      bias: -0.15,
    );
  }
  return spriteOf(w, h, limitColours(p.resolve(), 24));
}

/// A plate of toast (a prop for the table top).
Sprite toastSprite() {
  final p = Painter(16, 7);
  p.ball(8, 5, 7.6, 1.8, _mugM);
  p.body(
    [(3.5, 1), (12, 0.6), (12.6, 4.6), (4, 5)],
    Mat(0xFFD8A060, dark: 0xFF7A4A22, light: 0xFFF0CC8A),
    round: 0.5,
    tilt: -0.5,
  );
  p.stroke([(4, 1.2), (12, 0.8)], 0.7, 0xFF9A6030);
  return spriteOf(16, 7, limitColours(p.resolve(), 12));
}

/// A kitchen chair from the side (facing right): back post with two
/// rails, seat, front leg.
Sprite chairSprite() {
  final p = Painter(16, 64);
  p.body([(1, 0), (4, 0), (4.4, 64), (1.4, 64)], _woodM, round: 0.6);
  for (final y in [5.0, 13.0]) {
    p.body(
      [(1, y), (4, y), (4, y + 3), (1, y + 3)],
      _woodM,
      round: 0.3,
      bias: 0.1,
    );
  }
  p.body(
    [(0, 42), (16, 42), (16, 45.5), (0, 45.5)],
    _woodM,
    round: 0.2,
    tilt: -0.5,
  );
  p.body(
    [(12, 45.5), (15, 45.5), (14.6, 64), (12.4, 64)],
    _woodM,
    round: 0.6,
    bias: -0.15,
  );
  return spriteOf(16, 64, limitColours(p.resolve(), 16));
}

// -------------------------------------------------------------- kitchen

/// The kitchen, morning: a window on the left throwing light across,
/// cabinets, a tiled splashback, a coffee maker, a clock at ten to eight.
({int w, int h, Uint32List px}) kitchenPicture() {
  const w = 320, h = 120;
  final px = Uint32List(w * h);
  // Wall: warm cream, brighter near the window.
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final d = math.sqrt(
        math.pow((x - 56) / 180, 2) + math.pow((y - 36) / 120, 2),
      );
      px[y * w + x] = mix(0xFFF4EAD6, 0xFFC9B8A0, d.clamp(0.0, 1.0));
    }
  }
  final p = Painter(w, h, ss: 2);
  // Hand the wall to the painter as its base.
  for (var y = 0; y < h * 2; y++) {
    for (var x = 0; x < w * 2; x++) {
      p.hi[y * w * 2 + x] = px[(y ~/ 2) * w + x ~/ 2];
    }
  }
  // Floor: warm tiles, a little perspective.
  p.flat([(0, 98), (320, 98), (320, 120), (0, 120)], 0xFFB49C82);
  for (final y in [101.0, 105.0, 110.5, 117.0]) {
    p.stroke([(0, y), (320, y)], 0.5, 0xFF8E7862, alpha: 0.7);
  }
  for (var i = -8; i < 20; i++) {
    final x0 = 160 + i * 22.0;
    p.stroke(
      [(160 + (x0 - 160) * 0.82, 98), (160 + (x0 - 160) * 1.25, 120)],
      0.5,
      0xFF8E7862,
      alpha: 0.6,
    );
  }
  // Window.
  p.flat([(18, 10), (96, 10), (96, 66), (18, 66)], 0xFFF6F2EC);
  for (var y = 13; y < 63; y++) {
    final t = (y - 13) / 50;
    p.flat([
      (21, y.toDouble()),
      (93, y.toDouble()),
      (93, y + 1.0),
      (21, y + 1.0),
    ], mix(0xFF9CCBEC, 0xFFE6F0EE, t));
  }
  // Far trees and a roof outside.
  p.ball(34, 60, 14, 9, Mat(0xFF8FB490, levels: 3), ambient: 0.7);
  p.ball(52, 62, 12, 7, Mat(0xFF9EC09A, levels: 3), ambient: 0.7);
  p.flat([(62, 63), (74, 52), (92, 52), (93, 63)], 0xFFC6A7A0);
  p.flat([(60, 54), (75, 45), (93, 45), (93, 52), (74, 52)], 0xFF9A6E6A);
  p.stroke([(57, 10), (57, 66)], 2.2, 0xFFF6F2EC);
  p.stroke([(18, 38), (96, 38)], 2.2, 0xFFF6F2EC);
  p.stroke([(21, 13.5), (93, 13.5)], 1, 0xFFC8C2BC, alpha: 0.7);
  p.flat([(14, 66), (100, 66), (100, 70), (14, 70)], 0xFFE8E2DA);
  p.stroke([(14, 70.2), (100, 70.2)], 0.8, 0xFF9A9088);
  // Pot plant on the sill.
  p.body(
    [(70, 59), (80, 59), (79, 66), (71, 66)],
    Mat(0xFFC0704A, dark: 0xFF6A3422, light: 0xFFE89A70),
    round: 0.7,
  );
  for (final (a, b) in [
    (66.0, 50.0),
    (71.0, 47.0),
    (76.0, 46.0),
    (81.0, 49.0),
    (84.0, 53.0),
  ]) {
    p.limb(
      75,
      59,
      a,
      b,
      1.2,
      1.8,
      Mat(0xFF4E8A4A, dark: 0xFF1E3E22, light: 0xFF8EC47A),
    );
  }
  // Sunlight falling across the wall and floor.
  p.flat(
    [(96, 14), (150, 30), (200, 98), (120, 98), (96, 66)],
    0xFFFFF6D8,
    alpha: 0.35,
  );
  p.flat(
    [(120, 98), (200, 98), (226, 120), (130, 120)],
    0xFFFFF0D0,
    alpha: 0.35,
  );
  // Clock.
  p.ball(122, 24, 8.5, 8.5, Mat(0xFF4A3A30, levels: 2));
  p.ball(
    122,
    24,
    7.2,
    7.2,
    Mat(0xFFFAF6EE, light: 0xFFFFFFFF, levels: 2),
    ambient: 0.8,
  );
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    p.stroke(
      [
        (122 + 5.4 * math.sin(a), 24 - 5.4 * math.cos(a)),
        (122 + 6.4 * math.sin(a), 24 - 6.4 * math.cos(a)),
      ],
      0.5,
      0xFF4A3A30,
    );
  }
  // Hands at 7:50.
  final hour = (7 + 50 / 60) * math.pi / 6, minute = 50 * math.pi / 30;
  p.stroke(
    [(122, 24), (122 + 3.6 * math.sin(hour), 24 - 3.6 * math.cos(hour))],
    1.0,
    0xFF2A2220,
  );
  p.stroke(
    [(122, 24), (122 + 5.6 * math.sin(minute), 24 - 5.6 * math.cos(minute))],
    0.7,
    0xFF2A2220,
  );
  // Upper cabinets.
  final wood = Mat(0xFFB48C62, dark: 0xFF6A4A30, light: 0xFFDAB88E, levels: 5);
  p.body(
    [(150, 4), (320, 4), (320, 42), (150, 42)],
    wood,
    round: 0.1,
    ambient: 0.6,
  );
  for (var x = 150.0; x < 320; x += 34) {
    p.stroke(
      [(x + 3, 7), (x + 31, 7), (x + 31, 39), (x + 3, 39), (x + 3, 7)],
      0.8,
      0xFF7A5A3C,
      alpha: 0.8,
    );
    p.stroke([(x + 4, 8), (x + 30, 8)], 0.5, 0xFFE8CCA2, alpha: 0.8);
    p.stroke([(x + 27, 33), (x + 27, 37)], 1.0, 0xFF8A8A90);
  }
  p.flat([(150, 42), (320, 42), (320, 44.5), (150, 44.5)], 0xFF7A5A3C);
  // Splashback tiles.
  p.flat([(150, 44.5), (320, 44.5), (320, 66), (150, 66)], 0xFFF2F2EE);
  for (var row = 0; row < 4; row++) {
    final y = 44.5 + row * 5.4;
    p.stroke([(150, y), (320, y)], 0.5, 0xFFBEBAB4);
    for (var x = 150.0 + (row.isEven ? 0 : 6); x < 320; x += 12) {
      p.stroke([(x, y), (x, y + 5.4)], 0.5, 0xFFBEBAB4);
    }
  }
  // Shadow under the cabinets.
  p.flat(
    [(150, 44.5), (320, 44.5), (320, 49), (150, 49)],
    0xFF6A5A4A,
    alpha: 0.25,
  );
  // Coffee maker and kettle on the counter.
  p.body(
    [(258, 44), (274, 44), (274, 66), (258, 66)],
    Mat(0xFF3A3A40, dark: 0xFF141418, light: 0xFF7A7A84),
    round: 0.6,
  );
  p.body(
    [(260, 54), (272, 54), (271.5, 65), (260.5, 65)],
    Mat(0xFF6A88A0, dark: 0xFF2A3A48, light: 0xFFB0CCE0, shine: 0.6),
    round: 0.8,
  );
  p.flat([(261, 59), (271, 59), (271, 65), (261, 65)], 0xFF3A2418, alpha: 0.8);
  p.ball(
    306,
    60,
    8,
    6.5,
    Mat(0xFFD8DADE, dark: 0xFF6E7078, light: 0xFFFFFFFF, shine: 0.7),
  );
  p.stroke([(300, 54), (306, 50.5), (312, 54)], 1.2, 0xFF2A2A30);
  p.ball(282, 63, 9, 3, Mat(0xFFEDE6DA));
  p.ball(278, 60, 3, 3, Mat(0xFFE04A3A, dark: 0xFF7A1A18, light: 0xFFFF9A80));
  p.ball(285, 59.5, 3, 3, Mat(0xFFE8B83E, dark: 0xFF8A5A10, light: 0xFFFFE89A));
  p.ball(
    281.5,
    57.5,
    2.6,
    2.6,
    Mat(0xFF8AB83E, dark: 0xFF3A5A10, light: 0xFFD8F09A),
  );
  // Counter top and base cabinets.
  p.body(
    [(146, 66), (320, 66), (320, 70), (146, 70)],
    Mat(0xFF9A9894, dark: 0xFF5A5854, light: 0xFFE2E0DA, levels: 4),
    round: 0.1,
    tilt: -0.8,
  );
  p.body(
    [(148, 70), (320, 70), (320, 98), (148, 98)],
    wood,
    round: 0.1,
    ambient: 0.5,
    bias: -0.08,
  );
  for (var x = 148.0; x < 320; x += 34.4) {
    p.stroke(
      [(x + 3, 73), (x + 31, 73), (x + 31, 94), (x + 3, 94), (x + 3, 73)],
      0.8,
      0xFF6A4A30,
      alpha: 0.8,
    );
    p.stroke([(x + 27, 76), (x + 27, 80)], 1.0, 0xFF8A8A90);
  }
  p.flat([(148, 94.5), (320, 94.5), (320, 98), (148, 98)], 0xFF4A3424);
  p.stroke([(146, 70.4), (320, 70.4)], 0.8, 0xFF4A4844);
  final out = p.resolve();
  for (var i = 0; i < out.length; i++) {
    out[i] |= 0xFF000000;
  }
  return (w: w, h: h, px: limitColours(out, 96));
}

// ----------------------------------------------------------------- page

const _manRushFace = IRect(23, 4, 11, 12);
const _seatedFace = IRect(16, 2, 14, 12);

Koma realisticKoma() {
  final k = Koma('Saturday');
  final kitchen = kitchenPicture();
  k.art('kitchen', Art.picture('Kitchen', kitchen.w, kitchen.h, kitchen.px));
  k.art('manRush', Art.sprite('Man, rushing', manStanding('rush')));
  k.art('manSip', Art.sprite('Man, gulping coffee', manStanding('sip')));
  k.art('manSeated', Art.sprite('Man, seated', manSeated()));
  k.art('woman', Art.sprite('Woman, seated', womanSeated()));
  k.art(
    'womanSmile',
    Art.sprite('Woman, seated, smiling', womanSeated(smile: true)),
  );
  k.art('closeUp', Art.sprite('Woman, close-up', womanCloseUp()));
  k.art('table', Art.sprite('Table', tableSprite(124)));
  k.art('toast', Art.sprite('Toast', toastSprite()));
  k.art('chair', Art.sprite('Chair', chairSprite()));

  void bg(int p) => k.background(
    p,
    kind: BackgroundKind.picture,
    asset: 'kitchen',
    dx: -4,
    dy: -4,
  );
  const seat = 92, floor = 112, tableX = 60, tableY = 76;
  // The standing man's face, mirrored (he faces left).
  void man(int p, String id, int x) {
    k.sprite(p, id, x: x, y: floor - 82, scale: 1);
    final w = k.comic.library[id]!.width;
    k.faces.add(
      Spot(
        p,
        IRect(
          x + w - _manRushFace.right,
          floor - 78,
          _manRushFace.w,
          _manRushFace.h,
        ),
        'man',
      ),
    );
  }

  void woman(int p, {String id = 'woman'}) {
    k.sprite(p, 'chair', x: 41, y: seat - 46, scale: 1);
    k.sprite(p, id, x: 26, y: seat - 44, scale: 1, face: _seatedFace);
  }

  // 1 (ki): ten to eight, and he is late.
  bg(0);
  woman(0);
  k.sprite(0, 'table', x: tableX, y: tableY, scale: 1);
  man(0, 'manRush', 214);
  k.letter(0, LetterKind.caption, '7:50 a.m.', cx: 30, cy: 12);
  k.say(
    0,
    "I'm late! The big meeting's at nine!",
    cx: 160,
    cy: 24,
    tx: 230,
    ty: 34,
    wrap: 120,
  );

  // 2 (sho): coffee, standing up.
  bg(1);
  woman(1);
  k.sprite(1, 'table', x: tableX, y: tableY, scale: 1);
  man(1, 'manSip', 200);
  k.letter(
    1,
    LetterKind.sfx,
    'gulp gulp',
    cx: 262,
    cy: 50,
    textColor: 0xFFF4EAD6,
    outline: 0xFF4A3424,
  );
  k.say(1, 'Honey...', cx: 54, cy: 22, tx: 60, ty: 44, wrap: 80);
  k.say(
    1,
    'No time, love! Gotta run!',
    cx: 156,
    cy: 22,
    tx: 214,
    ty: 34,
    wrap: 90,
  );

  // 3 (ten): the close-up.
  k.background(
    2,
    kind: BackgroundKind.picture,
    asset: 'kitchen',
    scale: 2,
    dx: -60,
    dy: -40,
  );
  k.sprite(
    2,
    'closeUp',
    x: 70,
    y: 2,
    scale: 1,
    face: const IRect(46, 24, 34, 36),
  );
  k.say(2, "It's Saturday.", cx: 236, cy: 36, tx: 166, ty: 52, wrap: 90);

  // 4 (ketsu): breakfast after all.
  bg(3);
  woman(3, id: 'womanSmile');
  k.sprite(3, 'chair', x: 180, y: seat - 46, scale: 1, flip: true);
  k.sprite(3, 'manSeated', x: 163, y: seat - 44, scale: 1);
  k.faces.add(
    Spot(3, IRect(163 + 48 - _seatedFace.right, seat - 42, 14, 12), 'man'),
  );
  k.sprite(3, 'table', x: tableX, y: tableY, scale: 1);
  k.sprite(3, 'toast', x: 146, y: tableY + 1, scale: 1);
  k.say(3, '...I knew that.', cx: 250, cy: 24, tx: 190, ty: 44, wrap: 90);
  return k;
}
