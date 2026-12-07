import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../jewel.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'materials.dart';

/// Glasses (the face slot). They stand a little off the face at the
/// eyes of whoever wears them (sized from the eyes' own measures), wrap
/// back toward the temples, and their arms run to the ears. They are on
/// the gear page ([Tex.eyewear]) and in the 'gear' piece, which sorts
/// over the face and under hair and hats.
///
/// Nothing here is see-through (the engine has no depth buffer): clear
/// glasses are frames with nothing in them, so every eye style shows;
/// shades and novelty lenses are painted lenses that hide the eyes.
///
/// All of them are our own designs after generic styles: no maker's
/// marks, no text.

const _white = 0xFFFFFFFF, _black = 0xFF101014;
const _wt = Wt(FJ.head);

/// The pictures in [Tex.eyewear]: a lens with its frame (the nose at its
/// left edge), a second one (a lens that differs from the first; a
/// flipped-up shade), the arm (hinge at the left) and the bridge.
const _lensT = TexRect(0, 0, 16, 16), _lens2T = TexRect(16, 0, 16, 16);
const _armT = TexRect(32, 0, 16, 8), _bridgeT = TexRect(32, 8, 16, 4);
const _extraT = TexRect(32, 12, 16, 4);

typedef _Shape = List<(double, double)>;

/// A round outline of [n] sides (flat on top), in units of the lens's
/// half width and half height.
_Shape _round(int n) => [
  for (var k = 0; k < n; k++)
    (
      math.sin(2 * math.pi * (k + 0.5) / n) / math.cos(math.pi / n),
      math.cos(2 * math.pi * (k + 0.5) / n) / math.cos(math.pi / n),
    ),
];

/// A soft square: flat brow, upright sides, the lower corners cut.
const _Shape _softSquare = [
  (-0.8, 1),
  (0.8, 1),
  (1, 0.8),
  (1, -0.4),
  (0.52, -1),
  (-0.52, -1),
  (-1, -0.4),
  (-1, 0.8),
];

/// Six-sided going on eight: flat top and bottom, a point at each side.
const _Shape _hex = [
  (-0.56, 1),
  (0.56, 1),
  (1, 0.3),
  (1, -0.22),
  (0.5, -1),
  (-0.5, -1),
  (-1, -0.22),
  (-1, 0.3),
];

/// A flat-topped shield, its outer lower corner cut away.
const _Shape _shield = [
  (-1, 1),
  (1, 1),
  (1, 0.1),
  (0.5, -1),
  (-0.62, -1),
  (-1, -0.35),
];

/// Where a pair of glasses is on a head. Lengths are in head heights;
/// [halfW] and [halfH] are the lens's (frame and all).
class _Fit {
  _Fit(
    this.b,
    this.s, {
    required this.halfW,
    required this.halfH,
    double drop = 0,
    this.wrap = 0.2,
    double stand = 0.035,
    double bridge = 0.04,
  }) {
    final h = s.head;
    cx = math.max(h.eyeGap, halfW + bridge);
    cy = h.eyeY + drop;
    _z0 = headOutline(s, h.eyeY).$2 + stand * hh;
  }

  /// Glasses whose lenses take in the eyes of [s] with [more] to spare
  /// (frame included), never so big that they meet over the nose.
  static (double, double) round(FacetSpec s, double more) {
    final h = s.head;
    final r = math.min(math.max(h.eyeW, h.eyeH) / 2 + more, h.eyeGap - 0.035);
    return (r, r);
  }

  final FacetBuilder b;
  final FacetSpec s;
  final double halfW, halfH, wrap;
  late final double cx, cy, _z0;
  double get hh => s.head.height;

  /// The point [x] out from the middle of the face on the side [side]
  /// and [y] above the chin.
  Vector3 at(double side, double x, double y) =>
      Vector3(side * x * hh, s.chinY + y * hh, _z0 - wrap * x * hh);

  Vector3 _lp(double side, double lx, double ly) => at(side, cx + lx, cy + ly);

  (double, double) _uv(TexRect t, double ux, double uy) => t.at(
    (0.5 + ux * 0.5).clamp(0.0, 1.0).toDouble(),
    (0.5 - uy * 0.5).clamp(0.0, 1.0).toDouble(),
  );

  Vector3 get _behind => Vector3(0, s.chinY + cy * hh, 0);

  /// Where see-through lenses go (null: the glasses as made).
  FacetBuilder? get _clear =>
      s.clear[PartSlot.face.name] == null ? null : b.clearInto ?? b;

  /// A see-through lens filling [shape] (scaled by [kx], [ky]) on each
  /// side. Its colour is its surface's: the texels are not read.
  void _clearLens(_Shape shape, double kx, double ky) {
    final into = _clear!;
    for (final side in [1.0, -1.0]) {
      into.polyFacing(
        [
          for (final (x, y) in shape)
            into.vert(_lp(side, x * kx * halfW, y * ky * halfH), _wt),
        ],
        [for (final _ in shape) _uv(_lensT, 0, 0)],
        _behind,
      );
    }
  }

  /// An open frame: [shape]'s outline, [thick] wide, nothing inside it
  /// (see-through lenses, if [FacetSpec.clear] asks for them).
  void frame(_Shape shape, double thick, {TexRect tex = _lensT}) {
    final kx = 1 - thick / halfW, ky = 1 - thick / halfH;
    if (_clear != null) _clearLens(shape, kx, ky);
    for (final side in [1.0, -1.0]) {
      final outer = <int>[], inner = <int>[];
      for (final (x, y) in shape) {
        outer.add(b.vert(_lp(side, x * halfW, y * halfH), _wt));
        inner.add(b.vert(_lp(side, x * kx * halfW, y * ky * halfH), _wt));
      }
      for (var i = 0; i < shape.length; i++) {
        final j = (i + 1) % shape.length;
        final (xi, yi) = shape[i];
        final (xj, yj) = shape[j];
        b.polyFacing(
          [outer[i], outer[j], inner[j], inner[i]],
          [
            _uv(tex, xi, yi),
            _uv(tex, xj, yj),
            _uv(tex, xj * kx, yj * ky),
            _uv(tex, xi * kx, yi * ky),
          ],
          _behind,
        );
      }
    }
  }

  /// A lens that is all one painted piece ([other]: the picture of the
  /// one on the figure's right, if it differs).
  /// With see-through lenses it is a frame round one.
  void lens(_Shape shape, {TexRect tex = _lensT, TexRect? other}) {
    if (_clear != null) {
      frame(shape, math.min(halfW, halfH) * 0.16, tex: tex);
      return;
    }
    for (final side in [1.0, -1.0]) {
      final t = side > 0 ? tex : other ?? tex;
      b.polyFacing(
        [
          for (final (x, y) in shape)
            b.vert(_lp(side, x * halfW, y * halfH), _wt),
        ],
        [for (final (x, y) in shape) _uv(t, x, y)],
        _behind,
      );
    }
  }

  /// A round shade hinged on the top of each lens and flipped up, [lean]
  /// radians forward of upright.
  void flipped(int n, double lean) {
    for (final side in [1.0, -1.0]) {
      final hinge = _lp(side, 0, halfH);
      final up = Vector3(0, math.cos(lean), math.sin(lean));
      final shape = _round(n);
      b.polyFacing(
        [
          for (final (x, y) in shape)
            b.vert(
              hinge +
                  Vector3(side * x * halfW * hh, 0, -wrap * x * halfW * hh) +
                  up * ((y + 1) * halfH * hh),
              _wt,
            ),
        ],
        [for (final (x, y) in shape) _uv(_lens2T, x, y)],
        _behind + Vector3(0, hh, 0),
      );
    }
  }

  /// The bridge: between the lenses from [top] down to [bottom] at
  /// their edges and to [mid] over the nose (heights from the lenses'
  /// middle). [into] is how far it reaches into each frame.
  void bridge(
    double top,
    double bottom, {
    double? mid,
    double into = 0.012,
    TexRect tex = _bridgeT,
  }) {
    final x = cx - halfW + into;
    for (final side in [1.0, -1.0]) {
      b.polyFacing(
        [
          b.vert(at(side, x, cy + top), _wt),
          b.vert(at(side, 0, cy + top), _wt),
          b.vert(at(side, 0, cy + (mid ?? bottom)), _wt),
          b.vert(at(side, x, cy + bottom), _wt),
        ],
        [tex.at(0, 0), tex.at(1, 0), tex.at(1, 1), tex.at(0, 1)],
        _behind,
      );
    }
  }

  /// Where an arm reaches the ear on [side] (metres), [y] above the chin.
  Vector3 ear(double side, double y) => Vector3(
    side * (headOutline(s, 0.46).$1 + 0.016 * hh),
    s.chinY + y * hh,
    s.headZ - 0.05 * hh,
  );

  /// The arms: from the frame's outer edge, [hinge] above the lenses'
  /// middle, back over the ear and down behind it. [h0] and [h1] are
  /// how tall they are at the hinge and at the ear; [hook] how far the
  /// end comes down.
  void arms(
    double hinge,
    double h0,
    double h1, {
    double hook = 0.1,
    TexRect tex = _armT,
    double from = 0.97,
  }) {
    for (final side in [1.0, -1.0]) {
      final p0 = _lp(side, halfW * from, hinge);
      final p1 = ear(side, cy + hinge + 0.015);
      final p2 = p1 + Vector3(-side * 0.012, -hook, -hook * 0.9) * hh;
      final up = Vector3(0, hh / 2, 0);
      final lean = Vector3(0, 0.6, -0.8) * (hh / 2);
      final rows = [
        (b.vert(p0 + up * h0, _wt), b.vert(p0 - up * h0, _wt)),
        (b.vert(p1 + up * h1, _wt), b.vert(p1 - up * h1, _wt)),
        (b.vert(p2 + lean * h1, _wt), b.vert(p2 - lean * h1, _wt)),
      ];
      const us = [0.0, 0.66, 1.0];
      for (var i = 0; i + 1 < rows.length; i++) {
        b.polyFacing(
          [rows[i].$1, rows[i + 1].$1, rows[i + 1].$2, rows[i].$2],
          [
            tex.at(us[i], 0),
            tex.at(us[i + 1], 0),
            tex.at(us[i + 1], 1),
            tex.at(us[i], 1),
          ],
          Vector3(0, p1.y, p1.z),
        );
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Colours and paint

/// A pair's own colours: what its channels are if the character's
/// palette does not set them (its first colourway).
class _Colours {
  const _Colours(this.frame, this.frame2, this.lens, this.metal, [this.lens2]);
  final int frame, frame2, lens, metal;
  final int? lens2;

  Map<String, int> get map => {
    ColorChannel.frame: frame,
    ColorChannel.frame2: frame2,
    ColorChannel.lens: lens,
    ColorChannel.lens2: ?lens2,
    ColorChannel.frameMetal: metal,
  };

  /// These, with whatever [s] sets of them.
  _Colours on(FacetSpec s) {
    final p = s.palette;
    return _Colours(
      p.gearColor(ColorChannel.frame, frame),
      p.gearColor(ColorChannel.frame2, frame2),
      p.gearColor(ColorChannel.lens, lens),
      p.gearColor(ColorChannel.frameMetal, metal),
      p.gearColor(ColorChannel.lens2, lens2 ?? lens),
    );
  }
}

int _hash(int x, int y) {
  var h = x * 374761393 + y * 668265263;
  h = (h ^ (h >> 13)) * 1274126177;
  return (h ^ (h >> 16)) & 0x7FFFFFFF;
}

/// Tortoiseshell: [base] with flecks of [fleck] (amber in dark brown),
/// the same blotches every time. For frames, and for clips later.
int tortoiseshell(int base, int fleck, int tx, int ty) {
  // Blotches a few texels across, leaning one way.
  final a = _hash((tx + ty) ~/ 3, (ty * 2 - tx) ~/ 5) % 100;
  final b = _hash(tx ~/ 2 + 40, ty ~/ 2 + 7) % 100;
  if (a < 30 && b < 60) return fleck;
  if (a < 42) return mixColor(base, fleck, 0.5);
  if (b > 90) return mixColor(base, _black, 0.35);
  return base;
}

/// The metal of [color] at [t] (0 shadow .. 1 glint): the Metal Lab's
/// ramp for a plain metal, the same steps in its own colour otherwise.
int _metal(int color, double t) {
  if (const [_gold, _silver, _gun].contains(color)) {
    return metalLike(color).shine(t);
  }
  // (Any other colour: its own, as an anodised metal - the nearest
  // plain metal would turn a picked orange to gold.)
  return materialShine(JewelMaterial.anodized, color, t);
}

/// A metal strip filling the painter's region: lit along its top.
void _metalStrip(Painter p, int color) {
  p.fill(_metal(color, 0.45));
  p.rect(0, 0, p.w, p.h * 0.34, _metal(color, 0.95));
  p.rect(0, p.h * 0.72, p.w, p.h, _metal(color, 0.1));
}

/// A painted lens: [shape] (as the mesh has it) filled with [lens],
/// darker at the top, with a streak of light; [rim] texels of frame are
/// left round it.
void _paintLens(Painter p, _Shape shape, int lens, double rim) {
  final w = p.w, h = p.h;
  final kx = 1 - rim * 2 / w, ky = 1 - rim * 2 / h;
  List<(double, double)> pts(double k) => [
    for (final (x, y) in shape)
      (w / 2 + x * kx * k * w / 2, h / 2 - y * ky * k * h / 2),
  ];
  p.poly(pts(1), mixColor(lens, _black, 0.3));
  p.poly([for (final (x, y) in pts(1)) (x, math.max(y, h * 0.42))], lens);
  p.poly([
    for (final (x, y) in pts(1)) (x, math.max(y, h * 0.7)),
  ], mixColor(lens, _white, 0.22));
  // The streak: up and to the nose side.
  p.line(
    w * 0.3,
    h * 0.56,
    w * 0.48,
    h * 0.26,
    _white,
    width: 1.2,
    opacity: 0.55,
  );
}

/// A plain arm: [c] with a darker under edge, its last third [tip].
void _paintArm(Painter p, int c, {int? tip, int? pin}) {
  p.region(_armT);
  p.fill(c);
  p.rect(0, p.h * 0.7, p.w, p.h, mixColor(c, _black, 0.3));
  p.rect(0, 0, p.w, 1, mixColor(c, _white, 0.3));
  if (tip != null) {
    p.rect(p.w * 0.62, 0, p.w, p.h, tip);
    p.rect(p.w * 0.62, p.h * 0.7, p.w, p.h, mixColor(tip, _black, 0.25));
  }
  if (pin != null) {
    p.rect(1, p.h * 0.25, 3, p.h * 0.75, _metal(pin, 0.5));
    p.rect(1, p.h * 0.25, 2, p.h * 0.5, _metal(pin, 1));
  }
}

AccessoryPart _part(
  String id,
  String label,
  void Function(FacetBuilder b, FacetSpec s) build,
  void Function(Painter p, FacetSpec s, _Colours c) paint,
  List<(String, _Colours)> ways, {
  List<String> channels = const [
    ColorChannel.frame,
    ColorChannel.frame2,
    ColorChannel.lens,
    ColorChannel.frameMetal,
  ],
  int triangles = 60,
}) => AccessoryPart(
  id: id,
  slot: PartSlot.face,
  label: label,
  gear: true,
  build: build,
  paint: (p, s) {
    p.region(Tex.eyewear);
    p.fill(_black);
    paint(p, s, ways.first.$2.on(s));
  },
  channels: channels,
  triangles: triangles,
  colorways: [
    for (final (name, c) in ways)
      Colorway(name, {
        for (final e in c.map.entries)
          if (channels.contains(e.key)) e.key: e.value,
      }),
  ],
);

// ---------------------------------------------------------------------------
// face_round_wood: thick round wooden frames, a thin metal bridge with
// two rivets a side, striped wooden arms that bend at the ear.

void _buildRoundWood(FacetBuilder b, FacetSpec s) {
  final (r, _) = _Fit.round(s, 0.04);
  _Fit(b, s, halfW: r, halfH: r)
    ..frame(_round(8), 0.036)
    ..bridge(0.058, 0.03, mid: 0.045)
    ..arms(0.02, 0.034, 0.03);
}

void _paintRoundWood(Painter p, FacetSpec s, _Colours c) {
  p.region(_lensT);
  p.fill(c.frame);
  // Brushed grain along the frame, lighter than it or darker.
  final dark = mixColor(c.frame, _black, 0.35),
      light = mixColor(c.frame, c.frame2, 0.4);
  p.texels(0, 0, 16, 16, (tx, ty) {
    final v = _hash(tx ~/ 4 + ty * 3, ty) % 7;
    return v == 0 ? light : (v == 1 ? dark : null);
  });
  // The rivets, by the bridge.
  for (final y in [5.0, 7.0]) {
    p.rect(1, y, 2, y + 1, _metal(c.metal, 1));
  }
  // The arms: wood in stripes, end to end.
  p.region(_armT);
  final w = c.frame2;
  final rows = [
    mixColor(w, _white, 0.25),
    w,
    mixColor(w, _black, 0.45),
    w,
    mixColor(w, _white, 0.12),
    mixColor(w, _black, 0.3),
    w,
    mixColor(w, _black, 0.5),
  ];
  for (var y = 0; y < 8; y++) {
    p.rect(0, y.toDouble(), 16, y + 1.0, rows[y]);
  }
  p.rect(0, 0, 2, 8, c.frame);
  p.rect(2, 3, 3, 5, _metal(c.metal, 0.9));
  p.region(_bridgeT);
  _metalStrip(p, c.metal);
}

// ---------------------------------------------------------------------------
// face_flip_shades: round wire glasses with a pair of round shades
// hinged on top, flipped up.

void _buildFlip(FacetBuilder b, FacetSpec s) {
  final (r, _) = _Fit.round(s, 0.022);
  _Fit(b, s, halfW: r, halfH: r)
    ..frame(_round(8), 0.016)
    ..flipped(8, 0.5)
    ..bridge(0.035, 0.015, mid: 0.025)
    ..arms(0.03, 0.016, 0.016);
}

void _paintFlip(Painter p, FacetSpec s, _Colours c) {
  p.region(_lensT);
  p.fill(_metal(c.metal, 0.5));
  p.rect(0, 0, 16, 5, _metal(c.metal, 0.9));
  p.rect(0, 12, 16, 16, _metal(c.metal, 0.15));
  p.region(_lens2T);
  p.fill(_metal(c.metal, 0.3));
  _paintLens(p, _round(8), c.lens, 1);
  _paintArm(p, _metal(c.metal, 0.5), tip: c.frame);
  p.region(_bridgeT);
  _metalStrip(p, c.metal);
}

// ---------------------------------------------------------------------------
// face_spiral_nerd: thick round frames with swirl lenses.

void _buildSpiral(FacetBuilder b, FacetSpec s) {
  final (r, _) = _Fit.round(s, 0.045);
  _Fit(b, s, halfW: r, halfH: r)
    ..lens(_round(10))
    ..bridge(0.035, -0.005, mid: 0.012, tex: _extraT)
    ..arms(0.01, 0.036, 0.03);
}

void _paintSpiral(Painter p, FacetSpec s, _Colours c) {
  p.region(_lensT);
  p.fill(c.frame);
  p.ellipse(8, 8, 8.4, 8.4, mixColor(c.frame, _white, 0.3));
  p.ellipse(8.3, 8.3, 8, 8, c.frame);
  p.ellipse(8, 8, 6.1, 6.1, c.lens);
  // The swirl: two and a half turns, out from the middle.
  const turns = 2.5, steps = 60;
  var last = (8.0, 8.0);
  for (var i = 1; i <= steps; i++) {
    final t = i / steps, a = t * turns * 2 * math.pi;
    final q = (8 + math.cos(a) * t * 5.6, 8 + math.sin(a) * t * 5.6);
    p.line(last.$1, last.$2, q.$1, q.$2, c.frame2, width: 1.15);
    last = q;
  }
  p.rect(7.5, 7.5, 8.5, 8.5, c.frame2);
  _paintArm(p, c.frame);
  p.region(_extraT);
  p.fill(c.frame);
  p.rect(0, 0, 16, 1, mixColor(c.frame, _white, 0.3));
}

// ---------------------------------------------------------------------------
// face_tiny_oval: tiny 90s oval shades, worn low on the nose.

void _buildTinyOval(FacetBuilder b, FacetSpec s) {
  final eh = s.head.eyeH;
  _Fit(b, s, halfW: 0.105, halfH: 0.06, drop: -eh * 0.42, stand: 0.045)
    ..lens(_round(10))
    ..bridge(0.03, 0.008, mid: 0.018)
    ..arms(0.02, 0.014, 0.014, hook: 0.07);
}

void _paintTinyOval(Painter p, FacetSpec s, _Colours c) {
  p.region(_lensT);
  p.fill(_metal(c.metal, 0.55));
  p.rect(0, 0, 16, 3, _metal(c.metal, 1));
  _paintLens(p, _round(10), c.lens, 1.3);
  _paintArm(p, _metal(c.metal, 0.5), tip: c.frame);
  p.region(_bridgeT);
  _metalStrip(p, c.metal);
}

// ---------------------------------------------------------------------------
// face_chunky_gold_arm: chunky flat-topped shades, a thick brow bar, fat
// gold arms cut like chain links.

void _buildChunky(FacetBuilder b, FacetSpec s) {
  final h = s.head;
  final hw = math.min(h.eyeW / 2 + 0.07, 0.185);
  _Fit(b, s, halfW: hw, halfH: h.eyeH / 2 + 0.035, stand: 0.04, bridge: 0.015)
    ..lens(_shield)
    ..bridge(h.eyeH / 2 + 0.035, 0.03, mid: 0.045, tex: _extraT, into: 0.004)
    ..arms(h.eyeH / 2 - 0.02, 0.085, 0.06, hook: 0.08);
}

void _paintChunky(Painter p, FacetSpec s, _Colours c) {
  p.region(_lensT);
  p.fill(c.frame);
  _paintLens(p, _shield, c.lens, 1.4);
  // The brow bar, thick, with a glint along it.
  p.rect(0, 0, 16, 3.4, c.frame);
  p.rect(0, 0.4, 16, 1.2, mixColor(c.frame, _white, 0.35));
  // The arms: links cut through the metal, the tips in the frame's own.
  p.region(_armT);
  p.fill(_metal(c.metal, 0.5));
  p.rect(0, 0, 16, 2, _metal(c.metal, 1));
  p.rect(0, 6.4, 16, 8, _metal(c.metal, 0.1));
  for (var x = 2.0; x < 10; x += 4) {
    p.poly([
      (x, 5.4),
      (x + 1.2, 2.8),
      (x + 3, 2.8),
      (x + 1.8, 5.4),
    ], _metal(c.metal, 0));
    p.rect(x + 1.2, 2.8, x + 3, 3.4, _black, opacity: 0.5);
  }
  p.rect(10.6, 0, 16, 8, c.frame);
  p.rect(0, 0, 1.4, 8, c.frame);
  p.region(_extraT);
  p.fill(c.frame);
  p.rect(0, 0.4, 16, 1.2, mixColor(c.frame, _white, 0.35));
}

// ---------------------------------------------------------------------------
// face_soft_square_fade: oversized soft-square frames in see-through
// plastic, one colour at the brow fading to another at the foot; thin
// metal arms with tips in the second colour.

void _buildFade(FacetBuilder b, FacetSpec s) {
  final h = s.head;
  _Fit(
      b,
      s,
      halfW: math.min(h.eyeW / 2 + 0.085, 0.19),
      halfH: h.eyeH / 2 + 0.07,
      drop: -0.012,
      bridge: 0.022,
    )
    ..frame(_softSquare, 0.03)
    ..bridge(0.075, 0.02, mid: 0.04, tex: _extraT, into: 0.01)
    ..arms(0.07, 0.016, 0.02);
}

void _paintFade(Painter p, FacetSpec s, _Colours c) {
  p.region(_lensT);
  p.plotEach(0, 0, 16, 16, (x, y) {
    final t = ((y - 3) / 10).clamp(0.0, 1.0).toDouble();
    return mixColor(c.frame, c.frame2, t);
  });
  // (See-through plastic: a line of light inside the brow.)
  p.rect(1, 0.3, 15, 0.9, _white, opacity: 0.3);
  // The hinge: a little block of metal at the outer edge.
  p.rect(14.6, 3, 16, 5, _metal(c.metal, 0.9));
  p.rect(14.6, 4.2, 16, 5, _metal(c.metal, 0.3));
  _paintArm(p, _metal(c.metal, 0.75), tip: mixColor(c.frame2, _white, 0.15));
  p.region(_extraT);
  p.fill(mixColor(c.frame, c.frame2, 0.12));
  p.rect(0, 0, 16, 0.8, mixColor(c.frame, _white, 0.3));
}

// ---------------------------------------------------------------------------
// face_hex_tortoise: thick six-sided frames in tortoiseshell with a
// keyhole bridge and chunky straight arms, a gold pin at each hinge.

void _buildHex(FacetBuilder b, FacetSpec s) {
  final h = s.head;
  final r = math.min(math.max(h.eyeW, h.eyeH) / 2 + 0.048, h.eyeGap - 0.02);
  _Fit(b, s, halfW: r, halfH: r * 0.94, bridge: 0.02)
    ..frame(_hex, 0.04)
    // (A keyhole: high between the lenses, arched over the nose.)
    ..bridge(0.085, 0.005, mid: 0.04, tex: _extraT, into: 0.014)
    ..arms(0.035, 0.042, 0.038, hook: 0.07);
}

void _paintHex(Painter p, FacetSpec s, _Colours c) {
  int shell(int tx, int ty) => tortoiseshell(c.frame, c.frame2, tx, ty);
  p.region(_lensT);
  p.texels(0, 0, 16, 16, shell);
  p.rect(0, 0, 16, 0.8, _white, opacity: 0.22);
  p.rect(14.4, 3.6, 15.6, 4.8, _metal(c.metal, 1));
  p.region(_armT);
  p.texels(0, 0, 16, 8, (tx, ty) => shell(tx + 20, ty + 3));
  p.rect(0, 0, 16, 1, _white, opacity: 0.22);
  p.rect(0, 6, 16, 8, _black, opacity: 0.3);
  p.rect(1, 2.5, 3, 5, _metal(c.metal, 0.6));
  p.rect(1, 2.5, 2, 3.7, _metal(c.metal, 1));
  p.region(_extraT);
  p.texels(0, 0, 16, 4, (tx, ty) => shell(tx + 7, ty + 31));
  p.rect(0, 0, 16, 0.8, _white, opacity: 0.22);
}

// ---------------------------------------------------------------------------
// face_3d_paper (and _stripe, _stars), face_3d_rainbow: card 3D glasses,
// folded flat: a card front with two lens windows, card arms with hooked
// ends. The lenses are two colours (or a rainbow sheen); the card is
// plain or printed.

void _buildPaper(FacetBuilder b, FacetSpec s) {
  final f = _Fit(b, s, halfW: 0.17, halfH: 0.1, wrap: 0.1, stand: 0.045);
  _cardFront(f, 0.105, -0.1, 0.075, -0.02, _lensT, _lens2T);
  f.arms(0.0025, 0.205, 0.11, hook: 0.12, from: 1);
}

/// A flat front in two halves that meet over the nose: from [top] to
/// [bottom] (heights from the lenses' middle), with a notch for the
/// nose [notchW] wide that reaches up to [notchY].
void _cardFront(
  _Fit f,
  double top,
  double bottom,
  double notchW,
  double notchY,
  TexRect left,
  TexRect right,
) {
  final w = f.cx + f.halfW;
  for (final side in [1.0, -1.0]) {
    final t = side > 0 ? left : right;
    final pts = [
      (0.0, top),
      (w, top),
      (w, bottom),
      (notchW, bottom),
      (0.0, notchY),
    ];
    f.b.polyFacing(
      [for (final (x, y) in pts) f.b.vert(f.at(side, x, f.cy + y), _wt)],
      [for (final (x, y) in pts) t.at(x / w, (top - y) / (top - bottom))],
      f._behind,
    );
  }
}

enum _Print { plain, stripes, stars }

/// The card's print at a texel.
int _printAt(_Print print, _Colours c, int tx, int ty) => switch (print) {
  _Print.plain => c.frame,
  // (The picture is stretched two to one: these lie at a slant.)
  _Print.stripes => (tx + ty * 2) % 6 < 2 ? c.frame2 : c.frame,
  _Print.stars => () {
    final v = _hash(tx ~/ 2, ty ~/ 2) % 9;
    if (v == 0 && tx.isEven && ty.isEven) return c.frame2;
    if (v == 1 && tx.isOdd && ty.isOdd) return _white;
    return c.frame;
  }(),
};

/// A pastel rainbow sheen in slanting bands.
int _rainbowAt(double x, double y) {
  final t = ((x + y * 1.6) / 9) % 1.0;
  int ch(double shift) {
    final v = 0.5 + 0.5 * math.cos(2 * math.pi * (t + shift));
    return (150 + 105 * v).round();
  }

  return 0xFF000000 | ch(0) << 16 | ch(1 / 3) << 8 | ch(2 / 3);
}

void Function(Painter, FacetSpec, _Colours) _paintPaper(
  _Print print, {
  bool rainbow = false,
}) => (p, s, c) {
  for (final (t, lens) in [(_lensT, c.lens), (_lens2T, c.lens2 ?? c.lens)]) {
    p.region(t);
    final off = t == _lensT ? 0 : 16;
    p.texels(0, 0, 16, 16, (tx, ty) => _printAt(print, c, tx + off, ty));
    p.rect(0, 15, 16, 16, _black, opacity: 0.18);
    // The window: its cut edge, then the lens.
    p.rect(3, 4, 13.5, 12.5, mixColor(c.frame, _black, 0.45));
    if (rainbow) {
      p.plotEach(3.5, 4.5, 13, 12, (x, y) => _rainbowAt(x + off, y));
      p.line(5, 11, 9, 5.5, _white, width: 1.1, opacity: 0.6);
    } else {
      p.rect(3.5, 4.5, 13, 12, lens);
      p.rect(3.5, 4.5, 13, 6, mixColor(lens, _black, 0.22));
      p.rect(3.5, 10.5, 13, 12, mixColor(lens, _white, 0.2));
      p.line(5, 11, 8, 6, _white, width: 1, opacity: 0.5);
    }
  }
  p.region(_armT);
  p.texels(0, 0, 16, 8, (tx, ty) => _printAt(print, c, tx + 5, ty * 2 + 1));
  p.rect(0, 0, 0.8, 8, _black, opacity: 0.25);
  p.rect(0, 7, 16, 8, _black, opacity: 0.18);
};

// ---------------------------------------------------------------------------
// face_3d_shutter: a chunky plastic shutter visor of the early 2000s: a
// wide boxy wraparound with square tinted lenses and a cable at the side.

void _buildShutter(FacetBuilder b, FacetSpec s) {
  final f = _Fit(
    b,
    s,
    halfW: 0.19,
    halfH: 0.12,
    wrap: 0.1,
    stand: 0.085,
    bridge: 0.02,
  );
  final hh = f.hh;
  const top = 0.125, bottom = -0.115;
  _cardFront(f, top, bottom, 0.06, -0.055, _lensT, _lensT);
  // Its top: back from the front's edge to the brow.
  final w = f.cx + f.halfW, back = Vector3(0, 0, -0.1 * hh);
  for (final side in [1.0, -1.0]) {
    final a = f.at(side, 0, f.cy + top), c = f.at(side, w, f.cy + top);
    b.polyFacing(
      [
        b.vert(a, _wt),
        b.vert(c, _wt),
        b.vert(c + back, _wt),
        b.vert(a + back, _wt),
      ],
      [_extraT.at(0, 1), _extraT.at(1, 1), _extraT.at(1, 0), _extraT.at(0, 0)],
      f._behind - Vector3(0, hh, 0),
    );
  }
  f.arms(0.005, 0.24, 0.13, hook: 0.06, from: 1);
  // The cable: out of the back of the right arm, hanging by the neck.
  final c0 = f.ear(-1, f.cy - 0.03) + Vector3(0, 0, -0.03 * hh);
  final path = [
    c0,
    c0 + Vector3(-0.02, -0.2, -0.03) * hh,
    c0 + Vector3(0.03, -0.36, -0.01) * hh,
  ];
  final half = Vector3(0.7, 0, 0.7) * (0.012 * hh);
  final rows = [
    for (final q in path) (b.vert(q - half, _wt), b.vert(q + half, _wt)),
  ];
  for (var i = 0; i + 1 < rows.length; i++) {
    b.polyFacing(
      [rows[i].$1, rows[i].$2, rows[i + 1].$2, rows[i + 1].$1],
      [
        _bridgeT.at(0, i / 2),
        _bridgeT.at(1, i / 2),
        _bridgeT.at(1, (i + 1) / 2),
        _bridgeT.at(0, (i + 1) / 2),
      ],
      Vector3(0, path[i].y, 0),
    );
  }
}

void _paintShutter(Painter p, FacetSpec s, _Colours c) {
  final hi = mixColor(c.frame, _white, 0.28),
      lo = mixColor(c.frame, _black, 0.4);
  p.region(_lensT);
  p.fill(c.frame);
  p.rect(0, 0, 16, 1, hi);
  p.rect(0, 14.6, 16, 16, lo);
  // The lens: square, set in a bevel.
  p.rect(2.6, 3.6, 13.4, 13, lo);
  p.rect(3.2, 4.2, 12.8, 12.4, c.lens);
  p.rect(3.2, 4.2, 12.8, 5.8, mixColor(c.lens, _black, 0.3));
  p.rect(3.2, 10.8, 12.8, 12.4, mixColor(c.lens, _white, 0.25));
  p.line(5, 11.4, 8.2, 5.4, _white, width: 1, opacity: 0.45);
  // A light by the temple.
  p.rect(14, 2, 15, 3, 0xFFE83030);
  p.region(_armT);
  p.fill(c.frame);
  p.rect(0, 0, 16, 1, hi);
  p.rect(0, 6.6, 16, 8, lo);
  for (var x = 4.0; x < 10; x += 2) {
    for (var y = 2.6; y < 6; y += 1.6) {
      p.rect(x, y, x + 1, y + 0.8, lo);
    }
  }
  p.region(_extraT);
  p.fill(mixColor(c.frame, _white, 0.12));
  p.rect(0, 3, 16, 4, hi);
  p.region(_bridgeT);
  p.fill(0xFF2A2A30);
  p.rect(0, 0, 6, 4, 0xFF4A4A54);
}

// ---------------------------------------------------------------------------
// The glasses, and their colourways.

const _gold = 0xFFD8A83A, _silver = 0xFFC0C4CC, _gun = 0xFF5A5658;
const _card = 0xFFF2F0EA, _red = 0xFFE02A2A;
const _paperChannels = [
  ColorChannel.frame,
  ColorChannel.frame2,
  ColorChannel.lens,
  ColorChannel.lens2,
];

final List<AccessoryPart> glassesParts = [
  _part(
    'face_round_wood',
    'Round wood glasses',
    _buildRoundWood,
    _paintRoundWood,
    [
      ('Ebony, walnut arms', _Colours(0xFF2B2A2E, 0xFFA8714C, 0, _silver)),
      ('Walnut, maple arms', _Colours(0xFF6B4226, 0xFFD9B27A, 0, _gold)),
      ('Bone, rosewood arms', _Colours(0xFFE8DFC8, 0xFF7A3B2E, 0, _silver)),
      ('Matte black', _Colours(0xFF1C1C20, 0xFF26262B, 0, _gun)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.frame2,
      ColorChannel.frameMetal,
    ],
  ),
  _part(
    'face_flip_shades',
    'Flip-up shades',
    _buildFlip,
    _paintFlip,
    [
      ('Black wire, smoke', _Colours(0xFF1C1C20, 0, 0xFF3A3F4A, _gun)),
      ('Gold wire, green', _Colours(0xFF3A2416, 0, 0xFF2F5A44, _gold)),
      ('Silver wire, rose', _Colours(0xFF2B2A2E, 0, 0xFFC0567A, _silver)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.lens,
      ColorChannel.frameMetal,
    ],
  ),
  _part(
    'face_spiral_nerd',
    'Swirl glasses',
    _buildSpiral,
    _paintSpiral,
    [
      ('Sky blue', _Colours(0xFF7CC8EE, 0xFF1C1C20, 0xFFF4F6F8, 0)),
      ('Black', _Colours(0xFF1C1C20, 0xFF1C1C20, 0xFFF4F6F8, 0)),
      ('Bubblegum', _Colours(0xFFF27AA8, 0xFF5A2B82, 0xFFFFF4C8, 0)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.frame2,
      ColorChannel.lens,
    ],
  ),
  _part(
    'face_tiny_oval',
    'Tiny oval shades',
    _buildTinyOval,
    _paintTinyOval,
    [
      ('Silver, smoke', _Colours(0xFF1C1C20, 0, 0xFF2A2C36, _silver)),
      ('Gold, rose', _Colours(0xFF3A2416, 0, 0xFFD9577E, _gold)),
      ('Silver, ice blue', _Colours(0xFF1C1C20, 0, 0xFF5AA6D8, _silver)),
      ('Gold, amber', _Colours(0xFF3A2416, 0, 0xFFD49A3A, _gold)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.lens,
      ColorChannel.frameMetal,
    ],
  ),
  _part(
    'face_chunky_gold_arm',
    'Chunky shades',
    _buildChunky,
    _paintChunky,
    [
      ('Black, gold arms', _Colours(0xFF16161A, 0, 0xFF30323E, _gold)),
      ('Crystal, gold arms', _Colours(0xFFE6EEF2, 0, 0xFFBFD6E2, _gold)),
      ('Black, silver arms', _Colours(0xFF16161A, 0, 0xFF5A3B82, _silver)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.lens,
      ColorChannel.frameMetal,
    ],
  ),
  _part(
    'face_soft_square_fade',
    'Fade square glasses',
    _buildFade,
    _paintFade,
    [
      ('Royal to aqua', _Colours(0xFF2448B0, 0xFF6ED6CC, 0, _gold)),
      ('Plum to rose', _Colours(0xFF5A2B82, 0xFFF2A6C0, 0, _gold)),
      ('Smoke to clear', _Colours(0xFF3A3F4A, 0xFFD6DEE4, 0, _silver)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.frame2,
      ColorChannel.frameMetal,
    ],
  ),
  _part(
    'face_hex_tortoise',
    'Hex tortoiseshell glasses',
    _buildHex,
    _paintHex,
    [
      ('Tortoiseshell', _Colours(0xFF3A2416, 0xFFC8862E, 0, _gold)),
      ('Black', _Colours(0xFF17171B, 0xFF2A2A30, 0, _gold)),
      ('Clear honey', _Colours(0xFFD9A441, 0xFFF2D896, 0, _gold)),
    ],
    channels: const [
      ColorChannel.frame,
      ColorChannel.frame2,
      ColorChannel.frameMetal,
    ],
  ),
  _part(
    'face_3d_paper',
    'Paper 3D glasses',
    _buildPaper,
    _paintPaper(_Print.plain),
    [
      ('White, red and cyan', _Colours(_card, _card, _red, 0, 0xFF18B8E0)),
      ('Black, red and cyan', _Colours(0xFF1A1A1E, 0, _red, 0, 0xFF18B8E0)),
      ('White, red and blue', _Colours(_card, _card, _red, 0, 0xFF2038C8)),
      (
        'White, magenta and green',
        _Colours(_card, _card, 0xFFE0209A, 0, 0xFF18A050),
      ),
      ('White, red and green', _Colours(_card, _card, _red, 0, 0xFF18A050)),
    ],
    channels: const [ColorChannel.frame, ColorChannel.lens, ColorChannel.lens2],
    triangles: 30,
  ),
  _part(
    'face_3d_paper_stripe',
    'Paper 3D glasses, striped',
    _buildPaper,
    _paintPaper(_Print.stripes),
    [
      (
        'Blue and charcoal',
        _Colours(0xFF2458C8, 0xFF2A2C34, _red, 0, 0xFF18B8E0),
      ),
      ('Red and white', _Colours(0xFFD02A2A, _card, _red, 0, 0xFF2038C8)),
      (
        'Black and yellow',
        _Colours(0xFF1A1A1E, 0xFFF2C230, _red, 0, 0xFF18B8E0),
      ),
    ],
    channels: _paperChannels,
    triangles: 30,
  ),
  _part(
    'face_3d_paper_stars',
    'Paper 3D glasses, starry',
    _buildPaper,
    _paintPaper(_Print.stars),
    [
      (
        'Navy, gold stars',
        _Colours(0xFF1A2466, 0xFFF2C230, _red, 0, 0xFF18B8E0),
      ),
      (
        'Black, silver stars',
        _Colours(0xFF1A1A1E, 0xFFC0C4CC, _red, 0, 0xFF18B8E0),
      ),
      (
        'Purple, pink stars',
        _Colours(0xFF4A2478, 0xFFF27AA8, 0xFFE0209A, 0, 0xFF18A050),
      ),
    ],
    channels: _paperChannels,
    triangles: 30,
  ),
  _part(
    'face_3d_rainbow',
    'Rainbow lens glasses',
    _buildPaper,
    _paintPaper(_Print.plain, rainbow: true),
    [
      ('Black', _Colours(0xFF1A1A1E, 0, 0, 0)),
      ('White', _Colours(_card, 0, 0, 0)),
      ('Hot pink', _Colours(0xFFF0308A, 0, 0, 0)),
    ],
    channels: const [ColorChannel.frame],
    triangles: 30,
  ),
  _part(
    'face_3d_shutter',
    'Shutter 3D visor',
    _buildShutter,
    _paintShutter,
    [
      ('Black, LCD green', _Colours(0xFF18181C, 0, 0xFFAEC49A, 0)),
      ('Grey, amber', _Colours(0xFF5A5C64, 0, 0xFFD8B060, 0)),
      ('Black, ice blue', _Colours(0xFF18181C, 0, 0xFF7AA6D8, 0)),
    ],
    channels: const [ColorChannel.frame, ColorChannel.lens],
    triangles: 40,
  ),
];
