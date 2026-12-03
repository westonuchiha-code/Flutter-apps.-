import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../jewel.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'glasses.dart' show tortoiseshell;
import 'hats.dart' show hatWt;
import 'materials.dart';

/// Things worn in the hair (the head slot, in place of a hat; painted
/// in [Tex.extra]): clips, pins, a scrunchie, headbands.
///
/// A clip sits on the hair itself, whatever the style: the hair is
/// built once to find where its surface is ([_Hair]). A headband tucks
/// the hair that would come through it under it ([AccessoryPart
/// .pressHair]). Plastic, rubber, acrylic and enamel are the material
/// tiles from the owner's photos, tinted.
///
/// Our own designs after generic styles: no maker's marks, no text.

const _white = 0xFFFFFFFF, _black = 0xFF101014;

TexRect _t(double x, double y, double w, double h) =>
    TexRect(Tex.extra.x + x, Tex.extra.y + y, w, h);

/// The pictures in [Tex.extra]: a strip that goes round a band, four
/// tiles, and two strips of cloth and metal.
final _stripT = _t(0, 0, 64, 10);
final _tiles = [for (var k = 0; k < 4; k++) _t(k * 16.0, 10, 16, 16)];
final _clothT = _t(0, 26, 32, 14), _pinT = _t(32, 26, 32, 14);

typedef _Shape = List<(double, double)>;

/// Where the hair of [s] is: its surface along any line from the
/// middle of the head.
class _Hair {
  _Hair(this.b, this.s) {
    final own = FacetBuilder(Tex.page.toDouble());
    FacetParts.hairOf(s).build(own, FacetBuilder(Tex.page.toDouble()), s);
    if (own.triangleCount > 0) {
      final m = own.build().mesh;
      _pos = m.positions;
      _idx = m.indices;
    }
  }
  final FacetBuilder b;
  final FacetSpec s;
  List<double> _pos = const [];
  List<int> _idx = const [];
  double get hh => s.head.height;
  Vector3 get centre => Vector3(0, s.chinY + hh * 0.6, 0);

  /// The way [yaw] degrees round from the front (to the figure's left)
  /// and [pitch] degrees up.
  static Vector3 way(double yaw, double pitch) {
    final a = yaw * math.pi / 180, e = pitch * math.pi / 180;
    return Vector3(
      math.sin(a) * math.cos(e),
      math.sin(e),
      math.cos(a) * math.cos(e),
    );
  }

  /// How far the skull is from the middle along [d].
  double _skull(Vector3 d) {
    final (w, f, bk) = headOutline(s, 0.6);
    final x = d.x / w, y = d.y / (0.46 * hh), z = d.z / (d.z > 0 ? f : bk);
    return 1 / math.sqrt(x * x + y * y + z * z);
  }

  /// How far the hair is from the middle along [d]: its outside, or
  /// (with [inner]) the first of it past the skull. Never inside the
  /// skull.
  double reach(Vector3 d, {bool inner = false}) {
    final o = centre, skull = _skull(d);
    var best = skull;
    var first = double.infinity;
    for (var i = 0; i + 2 < _idx.length; i += 3) {
      Vector3 p(int k) => Vector3(
        _pos[_idx[i + k] * 3],
        _pos[_idx[i + k] * 3 + 1],
        _pos[_idx[i + k] * 3 + 2],
      );
      final a = p(0), e1 = p(1) - a, e2 = p(2) - a;
      final h = d.cross(e2), det = e1.dot(h);
      if (det.abs() < 1e-12) continue;
      final t0 = o - a, u = t0.dot(h) / det;
      if (u < 0 || u > 1) continue;
      final q = t0.cross(e1), v = d.dot(q) / det;
      if (v < 0 || u + v > 1) continue;
      final t = e2.dot(q) / det;
      if (t <= 0) continue;
      best = math.max(best, t);
      if (t >= skull * 0.98) first = math.min(first, t);
    }
    return inner ? (first.isFinite ? first : skull) : best;
  }

  /// A place on the hair: its point, the way out from it, and across
  /// and up it.
  ({Vector3 at, Vector3 out, Vector3 right, Vector3 up}) place(
    double yaw,
    double pitch, {
    double pad = 0.012,
    bool inner = false,
  }) {
    final d = way(yaw, pitch);
    final at = centre + d * (reach(d, inner: inner) + pad * hh);
    final ref = d.y.abs() > 0.95 ? Vector3(0, 0, -1) : Vector3(0, 1, 0);
    final up = (ref - d * ref.dot(d)).normalized();
    return (at: at, out: d, right: up.cross(d), up: up);
  }

  /// A flat piece cut to [shape] lying on the hair at [yaw], [pitch]:
  /// [size] head heights from its middle to its edge, turned [turn]
  /// degrees, tipped up from the hair by [lift] degrees about its own
  /// upright (a wing). Its picture is [tex] (the part from [u0] to
  /// [u1] across).
  void plate(
    double yaw,
    double pitch,
    _Shape shape,
    double size,
    TexRect tex, {
    double turn = 0,
    double lift = 0,
    double sx = 1,
    double u0 = 0,
    double u1 = 1,
    double pad = 0.014,
  }) {
    final f = place(yaw, pitch, pad: pad);
    final a = turn * math.pi / 180, l = lift * math.pi / 180;
    final right = f.right * math.cos(a) + f.up * math.sin(a);
    final up = f.up * math.cos(a) - f.right * math.sin(a);
    (int, (double, double)) corner(double x, double y) {
      // (Tipped about its upright: the far side comes off the hair.)
      final across = right * math.cos(l) + f.out * (math.sin(l) * x.sign);
      return (
        b.vert(
          f.at + across * (x * sx * size * hh) + up * (y * size * hh),
          hatWt,
        ),
        tex.at(u0 + (u1 - u0) * (0.5 + x * 0.5), 0.5 - y * 0.5),
      );
    }

    final inside = f.at - f.out * 0.05;
    final outer = [for (final (x, y) in shape) corner(x, y)];
    if (outer.length <= 4) {
      b.polyFacing(
        [for (final c in outer) c.$1],
        [for (final c in outer) c.$2],
        inside,
      );
      return;
    }
    final c = corner(0, 0);
    for (var i = 0; i < outer.length; i++) {
      final j = (i + 1) % outer.length;
      b.polyFacing(
        [c.$1, outer[i].$1, outer[j].$1],
        [c.$2, outer[i].$2, outer[j].$2],
        inside,
      );
    }
  }
}

/// One wing of a butterfly (its body at the left edge).
const _Shape _wing = [(-1, 0.25), (0.6, 1), (1, 0.35), (0.45, -1), (-1, -0.3)];

/// A bat, wings spread, scalloped below.
const _Shape _bat = [
  (-0.16, 0.55),
  (-0.3, 0.9),
  (-0.42, 0.42),
  (-1, 0.62),
  (-0.86, -0.35),
  (-0.6, -0.05),
  (-0.36, -0.5),
  (0, -0.1),
  (0.36, -0.5),
  (0.6, -0.05),
  (0.86, -0.35),
  (1, 0.62),
  (0.42, 0.42),
  (0.3, 0.9),
  (0.16, 0.55),
];

/// A skull: round above, a narrow jaw.
const _Shape _skullShape = [
  (-0.5, 1),
  (0.5, 1),
  (1, 0.45),
  (0.92, -0.2),
  (0.5, -0.45),
  (0.45, -1),
  (-0.45, -1),
  (-0.5, -0.45),
  (-0.92, -0.2),
  (-1, 0.45),
];

/// A snap clip: a long rounded triangle.
const _Shape _snap = [(-1, 0.38), (0.7, 0.3), (1, 0), (0.7, -0.3), (-1, -0.38)];

// ---------------------------------------------------------------------------
// Colours and paint

class _Colours {
  const _Colours(this.main, this.second, this.third);
  final int main, second, third;
  static _Colours of(FacetSpec s) =>
      _Colours(s.palette.hat, s.palette.hatAccent, s.palette.hatTrim);
}

int _metal(int color, double t) {
  if (const [_gold, _silver, _gun].contains(color)) {
    return metalLike(color).shine(t);
  }
  return materialShine(JewelMaterial.anodized, color, t);
}

/// [m] in [color] over the painter's region: its tile, lit from above.
void _fill(Painter p, JewelMaterial m, int Function(int tx, int ty) color) {
  final h = p.h;
  p.texels(0, 0, p.w, h, (tx, ty) {
    final c = color(tx, ty);
    return mixColor(
      materialTexel(m, c, tx, ty),
      materialShine(m, c, 0.12 + 0.7 * (1 - (ty + 0.5) / h)),
      0.5,
    );
  });
}

void _clear(Painter p) {
  p.region(Tex.extra);
  p.fill(_black);
}

/// Butterfly clips: see-through plastic wings, in three colours.
void _paintButterflies(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  for (final (k, col) in [c.main, c.second, c.third].indexed) {
    p.region(_tiles[k]);
    _fill(p, JewelMaterial.acrylic, (tx, ty) => col);
    // The veins, fanning from the body; a pale edge; a spot.
    final vein = mixColor(col, _black, 0.45);
    for (final (x, y) in [(15.0, 1.0), (15.5, 7.0), (12.0, 15.0)]) {
      p.line(0, 8, x, y, vein, width: 0.8);
    }
    p.rect(0, 0, 1.6, 16, mixColor(col, _black, 0.6));
    p.ellipse(10.5, 5, 1.8, 1.8, mixColor(col, _white, 0.75));
    p.ellipse(9, 11.5, 1.2, 1.2, mixColor(col, _white, 0.6));
  }
}

/// Bat clips: enamel bats with two small eyes.
void _paintBats(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  p.region(_tiles[0]);
  _fill(p, JewelMaterial.enamel, (tx, ty) => c.main);
  // The wings' ribs, and the eyes.
  final rib = mixColor(c.main, _white, 0.3);
  for (final x in [2.5, 5.0, 11.0, 13.5]) {
    p.line(8, 4, x, 12, rib, width: 0.7);
  }
  p.rect(6.2, 3.2, 7.4, 4.4, c.second);
  p.rect(8.6, 3.2, 9.8, 4.4, c.second);
}

/// Skull clips: glazed, with hollow eyes, a nose and teeth.
void _paintSkulls(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  p.region(_tiles[0]);
  _fill(p, JewelMaterial.enamel, (tx, ty) => c.main);
  final dark = mixColor(c.second, _black, 0.2);
  p.ellipse(4.8, 6.6, 2.2, 2.4, dark);
  p.ellipse(11.2, 6.6, 2.2, 2.4, dark);
  p.poly([(8, 9.2), (9.1, 11.4), (6.9, 11.4)], dark);
  p.rect(4.6, 12.6, 11.4, 13.2, dark);
  for (final x in [6.2, 7.7, 9.2]) {
    p.rect(x, 12.6, x + 0.6, 16, dark);
  }
  p.ellipse(4, 2.6, 1.6, 0.9, mixColor(c.main, _white, 0.8));
}

/// Snap clips: enamel, three colours, a ridge down the middle.
void _paintSnaps(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  for (final (k, col) in [c.main, c.second, c.third].indexed) {
    p.region(_tiles[k]);
    _fill(p, JewelMaterial.enamel, (tx, ty) => col);
    p.rect(1, 7.4, 13, 8.6, mixColor(col, _black, 0.4));
    p.rect(1, 3.4, 11, 4.4, mixColor(col, _white, 0.7));
  }
}

/// Claw clip: tortoiseshell acrylic, with its teeth.
void _paintClaw(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  for (final k in [0, 1]) {
    p.region(_tiles[k]);
    _fill(
      p,
      JewelMaterial.acrylic,
      (tx, ty) => tortoiseshell(c.main, c.second, tx + k * 16, ty),
    );
    p.rect(0, 0, 16, 1.2, mixColor(c.second, _white, 0.55));
  }
  // (The second tile: a tooth, darker towards its tip.)
  p.rect(0, 10, 16, 16, mixColor(c.main, _black, 0.3), opacity: 0.6);
}

/// Bobby pins: a strip of metal (or enamel paint) with a crimped side.
void _paintPins(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  for (final (k, col) in [c.main, c.second].indexed) {
    p.region(TexRect(_pinT.x, _pinT.y + k * 7, 32, 7));
    p.fill(_metal(col, 0.5));
    p.rect(0, 0, 32, 2, _metal(col, 0.95));
    p.rect(0, 5, 32, 7, _metal(col, 0.12));
    for (var x = 6.0; x < 26; x += 4) {
      p.rect(x, 2, x + 1.4, 5, _metal(col, 0.2));
    }
    p.ellipse(30, 3.5, 2, 2.6, _metal(col, 0.85));
  }
}

/// Scrunchie: gathered cloth with a small print, creased all round.
void _paintScrunchie(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  p.region(_clothT);
  p.texels(0, 0, 32, 14, (tx, ty) {
    // Gathers: folds a few texels apart, each lit on one side.
    final fold = (tx + (ty ~/ 5)) % 4;
    final dot = (tx % 6 == 2 && ty % 5 == 1) || (tx % 6 == 5 && ty % 5 == 3);
    final col = dot ? c.second : c.main;
    return switch (fold) {
      0 => mixColor(col, _black, 0.38),
      1 => mixColor(col, _black, 0.12),
      3 => mixColor(col, _white, 0.22),
      _ => col,
    };
  });
  p.rect(0, 0, 32, 1.4, _white, opacity: 0.25);
  p.rect(0, 11.5, 32, 14, _black, opacity: 0.3);
}

/// Printed 80s headband: bright stretch cloth, squiggles, triangles and
/// dots (our own print).
void _paintPrinted(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  p.region(_stripT);
  p.fill(c.main);
  for (var k = 0; k < 8; k++) {
    final x = k * 8.0;
    if (k.isEven) {
      p.poly([(x + 1, 7.5), (x + 4, 2), (x + 7, 7.5)], c.second);
      p.poly([(x + 3, 6.4), (x + 4, 4.4), (x + 5, 6.4)], c.main);
    } else {
      p.path(
        [(x + 0.5, 3.0), (x + 2.5, 6.5), (x + 4.5, 3.0), (x + 6.5, 6.5)],
        c.third,
        width: 1.2,
      );
      p.ellipse(x + 6.6, 2.2, 1, 1, c.second);
    }
  }
  // Its rolled edges.
  p.rect(0, 0, 64, 1.1, mixColor(c.main, _white, 0.35));
  p.rect(0, 8.8, 64, 10, mixColor(c.main, _black, 0.4));
}

/// Padded headband: satin over padding, a long highlight.
void _paintPadded(Painter p, FacetSpec s) {
  final c = _Colours.of(s);
  _clear(p);
  p.region(_stripT);
  _fill(p, JewelMaterial.enamel, (tx, ty) {
    // (Polka dots, or plain if the two colours are the same.)
    final dot =
        (tx % 8 - 3.5).abs() < 1.2 &&
        (ty - 5 - (tx ~/ 8 % 2) * 2 + 1).abs() < 1.2;
    return dot ? c.second : c.main;
  });
  p.rect(0, 1.2, 64, 2.4, _white, opacity: 0.45);
}

// ---------------------------------------------------------------------------
// Headbands

/// A band round the head [at] head heights up at the front, [drop]
/// lower at the back, [tall] wide: where it is at [a] radians round
/// from the front.
Vector3 _roundHead(FacetSpec s, double a, double at, double drop, double pad) {
  final hh = s.head.height;
  final y = at - drop * (1 - math.cos(a)) / 2;
  final (w, f, bk) = headOutline(s, y);
  final cz = math.cos(a);
  return Vector3(
    math.sin(a) * (w + pad * hh),
    s.chinY + y * hh,
    cz * ((cz > 0 ? f : bk) + pad * hh),
  );
}

const _printAt = 0.79, _printDrop = 0.3, _printTall = 0.13;

void _buildPrinted(FacetBuilder b, FacetSpec s) {
  const n = 10;
  final hh = s.head.height;
  final top = <int>[], foot = <int>[];
  for (var k = 0; k <= n; k++) {
    final a = 2 * math.pi * k / n + math.pi;
    final p = _roundHead(s, a, _printAt, _printDrop, 0.11);
    top.add(b.vert(p + Vector3(0, _printTall * hh / 2, 0), hatWt));
    // (A little wider at its foot than its top: it sits on the brow.)
    final q = _roundHead(s, a, _printAt, _printDrop, 0.118);
    foot.add(b.vert(q - Vector3(0, _printTall * hh / 2, 0), hatWt));
  }
  final inside = Vector3(0, s.chinY + 0.65 * hh, 0);
  for (var k = 0; k < n; k++) {
    b.polyFacing(
      [top[k], top[k + 1], foot[k + 1], foot[k]],
      [
        _stripT.at(k / n, 0),
        _stripT.at((k + 1) / n, 0),
        _stripT.at((k + 1) / n, 1),
        _stripT.at(k / n, 1),
      ],
      inside,
    );
  }
}

/// Hair in the band's way is tucked under it.
Vector3 _pressPrinted(FacetSpec s, Vector3 p) {
  final hh = s.head.height;
  final a = math.atan2(p.x, p.z);
  final c = _roundHead(s, a, _printAt, _printDrop, 0.09);
  if ((p.y - c.y).abs() > (_printTall / 2 + 0.05) * hh) return p;
  final r = math.sqrt(p.x * p.x + p.z * p.z);
  final most = math.sqrt(c.x * c.x + c.z * c.z);
  if (r <= most) return p;
  return Vector3(p.x * most / r, p.y, p.z * most / r);
}

const _padZ = 0.03;

/// A padded band over the head, ear to ear, lying on the hair (hair
/// that stands higher than a hand's width off the head comes up past
/// it, in front and behind).
void _buildPadded(FacetBuilder b, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = h.hh;
  const steps = [-98.0, -70.0, -40.0, 0.0, 40.0, 70.0, 98.0];
  final (w, _, _) = headOutline(s, 0.6);
  final o = Vector3(0, s.chinY + 0.5 * hh, _padZ * hh);
  Vector3 way(double d) {
    final a = d * math.pi / 180;
    return Vector3(math.sin(a), math.cos(a), 0);
  }

  // How far out it is at each step: on the hair, but never far off the
  // head, and never dipping at one step (a parting).
  final skull = [
    for (final d in steps)
      () {
        final v = way(d);
        final x = v.x / w, y = v.y / (0.56 * hh);
        return 1 / math.sqrt(x * x + y * y);
      }(),
  ];
  final raw = [
    for (final (i, d) in steps.indexed)
      (h.reach(way(d)) - (o - h.centre).dot(way(d))).clamp(
        skull[i] + 0.03 * hh,
        skull[i] + 0.2 * hh,
      ),
  ];
  final far = [
    for (var i = 0; i < raw.length; i++)
      i == 0 || i == raw.length - 1
          ? skull[i] + 0.035 * hh
          : math.max(raw[i], math.min(raw[i - 1], raw[i + 1])),
  ];
  // Its section: front foot, front shoulder, back shoulder, back foot
  // (thinner at the ears than over the top).
  final rows = [
    for (final (i, d) in steps.indexed)
      () {
        final out = way(d);
        final p = o + out * far[i];
        final fat = 0.04 + 0.05 * math.cos(d * math.pi / 180).clamp(0.0, 1.0);
        final z = Vector3(0, 0, 0.075 * hh);
        return [
          b.vert(p + z, hatWt),
          b.vert(p + z * 0.55 + out * (fat * hh), hatWt),
          b.vert(p - z * 0.55 + out * (fat * hh), hatWt),
          b.vert(p - z, hatWt),
        ];
      }(),
  ];
  for (var i = 0; i + 1 < rows.length; i++) {
    final u0 = i / 6, u1 = (i + 1) / 6;
    for (var q = 0; q < 3; q++) {
      // (Front face: the lit part of the strip; top; back in shadow.)
      final v0 = const [0.0, 0.3, 0.6][q], v1 = const [0.3, 0.6, 1.0][q];
      b.polyFacing(
        [rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]],
        [
          _stripT.at(u0, v0),
          _stripT.at(u1, v0),
          _stripT.at(u1, v1),
          _stripT.at(u0, v1),
        ],
        o,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Clips

void _buildButterflies(FacetBuilder b, FacetSpec s) {
  final h = _Hair(b, s);
  // A row of six across the front of the hair, wings up in a V.
  const yaws = [-62.0, -38.0, -13.0, 13.0, 38.0, 62.0];
  for (final (k, yaw) in yaws.indexed) {
    final pitch = 40.0 + 8 * math.cos(yaw * math.pi / 90);
    for (final sx in [1.0, -1.0]) {
      h.plate(
        yaw,
        pitch,
        [for (final (x, y) in _wing) ((x + 1) / 2 * sx, y)],
        0.115,
        _tiles[k % 3],
        lift: 22,
        turn: yaw * 0.3,
        u0: -sx,
        u1: sx,
      );
    }
  }
}

void _buildPair(
  FacetBuilder b,
  FacetSpec s,
  _Shape shape,
  double size, {
  double yaw = 50,
  double pitch = 34,
  double turn = 12,
}) {
  final h = _Hair(b, s);
  for (final side in [1.0, -1.0]) {
    h.plate(side * yaw, pitch, shape, size, _tiles[0], turn: -side * turn);
  }
}

void _buildSnaps(FacetBuilder b, FacetSpec s) {
  final h = _Hair(b, s);
  // Three on the left, fanned; two on the right.
  for (final (k, (yaw, pitch, turn)) in const [
    (58.0, 44.0, 20.0),
    (64.0, 30.0, 8.0),
    (68.0, 16.0, -4.0),
    (-60.0, 40.0, 164.0),
    (-66.0, 25.0, 176.0),
  ].indexed) {
    h.plate(yaw, pitch, _snap, 0.1, _tiles[k % 3], turn: turn, u1: 0.9);
  }
}

void _buildPins(FacetBuilder b, FacetSpec s) {
  final h = _Hair(b, s);
  // Two crossed on the left, a row of three on the right.
  for (final (k, (yaw, pitch, turn)) in const [
    (66.0, 36.0, 24.0),
    (66.0, 36.0, -24.0),
    (-58.0, 46.0, 172.0),
    (-64.0, 36.0, 176.0),
    (-68.0, 26.0, 180.0),
  ].indexed) {
    h.plate(
      yaw,
      pitch,
      const [(-1, 0.14), (1, 0.14), (1, -0.14), (-1, -0.14)],
      0.11,
      TexRect(_pinT.x, _pinT.y + (k < 2 ? 0 : 7), 32, 7),
      turn: turn,
      pad: 0.014 + 0.004 * (k % 2),
    );
  }
}

/// A claw clip on the back of the head: two jaws hinged along their
/// top, their teeth biting the hair, and the two tabs you squeeze.
void _buildClaw(FacetBuilder b, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = h.hh;
  final f = h.place(180, 22, pad: 0.02);
  final wide = 0.17 * hh, deep = 0.12 * hh, proud = 0.09 * hh;
  Vector3 at(double x, double y, double z) =>
      f.at + f.right * (x * wide) + f.up * (y * deep) + f.out * (z * proud);
  final inside = f.at - f.out * 0.05;
  for (final sy in [1.0, -1.0]) {
    // The jaw: from the hinge (proud of the hair) down to the hair.
    final hinge = [b.vert(at(-0.8, 0, 1), hatWt), b.vert(at(0.8, 0, 1), hatWt)];
    final edge = [
      b.vert(at(-1, sy * 0.72, 0.25), hatWt),
      b.vert(at(1, sy * 0.72, 0.25), hatWt),
    ];
    b.polyFacing(
      [hinge[0], hinge[1], edge[1], edge[0]],
      [
        _tiles[0].at(0, 0),
        _tiles[0].at(1, 0),
        _tiles[0].at(1, 1),
        _tiles[0].at(0, 1),
      ],
      inside,
    );
    // Its teeth.
    for (var k = 0; k < 4; k++) {
      final x0 = -1 + k * 0.5, x1 = x0 + 0.5;
      b.polyFacing(
        [
          b.vert(at(x0 + 0.05, sy * 0.72, 0.25), hatWt),
          b.vert(at(x1 - 0.05, sy * 0.72, 0.25), hatWt),
          b.vert(at((x0 + x1) / 2, sy * 1.25, -0.1), hatWt),
        ],
        [_tiles[1].at(0, 0), _tiles[1].at(1, 0), _tiles[1].at(0.5, 1)],
        inside,
      );
    }
    // Its tab, standing out past the hinge.
    b.polyFacing(
      [
        hinge[0],
        hinge[1],
        b.vert(at(0.5, -sy * 0.3, 1.7), hatWt),
        b.vert(at(-0.5, -sy * 0.3, 1.7), hatWt),
      ],
      [
        _tiles[0].at(0, 0.1),
        _tiles[0].at(1, 0.1),
        _tiles[0].at(0.8, 0.5),
        _tiles[0].at(0.2, 0.5),
      ],
      f.at + f.out * (proud * 1.2),
    );
  }
}

/// A scrunchie: a fat gathered ring standing on the hair, high at the
/// back, where a tail or a bun is tied.
void _buildScrunchie(FacetBuilder b, FacetSpec s) {
  final h = _Hair(b, s);
  final hh = h.hh;
  final f = h.place(180, 52, pad: 0.0, inner: true);
  const n = 7;
  final r = 0.15 * hh, fat = 0.06 * hh;
  // Its section: inner foot, crest, outer foot.
  List<int> ring(double rad, double off) => [
    for (var k = 0; k < n; k++)
      () {
        final a = 2 * math.pi * k / n;
        // (Gathered: every other point a little out.)
        final w = rad * (k.isEven ? 1.06 : 0.94);
        return b.vert(
          f.at +
              f.right * (math.cos(a) * w) +
              f.up * (math.sin(a) * w) +
              f.out * off,
          hatWt,
        );
      }(),
  ];
  final rings = [
    ring(r - fat, 0.01 * hh),
    ring(r, fat * 1.5),
    ring(r + fat, 0.0),
  ];
  for (var j = 0; j < 2; j++) {
    for (var k = 0; k < n; k++) {
      final k1 = (k + 1) % n;
      b.polyFacing(
        [rings[j][k], rings[j][k1], rings[j + 1][k1], rings[j + 1][k]],
        [
          _clothT.at(k / n, j * 0.5),
          _clothT.at((k + 1) / n, j * 0.5),
          _clothT.at((k + 1) / n, j * 0.5 + 0.5),
          _clothT.at(k / n, j * 0.5 + 0.5),
        ],
        // (Faces look away from the ring's own middle line.)
        f.at +
            f.right * (math.cos(2 * math.pi * (k + 0.5) / n) * r) +
            f.up * (math.sin(2 * math.pi * (k + 0.5) / n) * r),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// The parts

const _gold = 0xFFD8A83A, _silver = 0xFFC0C4CC, _gun = 0xFF5A5658;
const _hotPink = 0xFFFF4FA0, _acid = 0xFFA6E22E, _sky = 0xFF48B0E8;
const _orange = 0xFFFF8A1E, _uv = 0xFF8A3FF0, _lemon = 0xFFF5E050;
const _ink = 0xFF17171B, _bone = 0xFFF4F0E4, _teal = 0xFF18A8A0;
const _red = 0xFFE02A2A, _mint = 0xFF7FE0B8, _lilac = 0xFFC8A8F0;

AccessoryPart _part(
  String id,
  String label,
  void Function(FacetBuilder b, FacetSpec s) build,
  PartPaint paint,
  List<(String, int, int, int)> ways, {
  Vector3 Function(FacetSpec s, Vector3 p)? press,
  int triangles = 60,
}) => AccessoryPart(
  id: id,
  slot: PartSlot.head,
  label: label,
  build: build,
  paint: paint,
  pressHair: press,
  channels: const [
    ColorChannel.hat,
    ColorChannel.hatAccent,
    ColorChannel.hatTrim,
  ],
  triangles: triangles,
  colorways: [
    for (final (name, a, c, d) in ways)
      Colorway(name, {
        ColorChannel.hat: a,
        ColorChannel.hatAccent: c,
        ColorChannel.hatTrim: d,
      }),
  ],
);

final List<AccessoryPart> hairClipParts = [
  _part(
    'clip_butterflies',
    'Butterfly clips',
    _buildButterflies,
    _paintButterflies,
    const [
      ('Pink, sky, lemon', _hotPink, _sky, _lemon),
      ('Lilac, mint, peach', _lilac, _mint, 0xFFFFA070),
      ('Lime, UV, orange', _acid, _uv, _orange),
      ('Ice: white, sky, silver', _bone, _sky, _silver),
      ('Red, teal, lemon', _red, _teal, _lemon),
      ('Smoke, hot pink, lime', 0xFF6A6E7C, _hotPink, _acid),
    ],
  ),
  _part('clip_scrunchie', 'Scrunchie', _buildScrunchie, _paintScrunchie, const [
    ('Hot pink, lemon dots', _hotPink, _lemon, _bone),
    ('Teal, orange dots', _teal, _orange, _bone),
    ('UV velvet, lime dots', 0xFF5A2AB0, _acid, _bone),
    ('Denim blue, white dots', 0xFF3A62A8, _bone, _bone),
    ('Lemon, red dots', _lemon, _red, _bone),
    ('Ink, sky dots', _ink, _sky, _bone),
  ]),
  _part('clip_claw', 'Claw clip', _buildClaw, _paintClaw, const [
    ('Tortoiseshell', 0xFF4A2A14, 0xFFD89A3A, _gold),
    ('Bubblegum shell', _hotPink, _lemon, _silver),
    ('Sea glass shell', _teal, _mint, _silver),
    ('Grape soda shell', _uv, _sky, _silver),
    ('Lava shell', _ink, _orange, _gold),
    ('Lime shell', 0xFF3A7A1A, _acid, _silver),
  ]),
  _part(
    'band_printed',
    'Printed 80s headband',
    _buildPrinted,
    _paintPrinted,
    const [
      ('Hot pink, sky, lemon', _hotPink, _sky, _lemon),
      ('Teal, orange, white', _teal, _orange, _bone),
      ('Ink, lime, hot pink', _ink, _acid, _hotPink),
      ('Lemon, UV, red', _lemon, _uv, _red),
      ('White, red, sky', _bone, _red, _sky),
      ('UV, mint, orange', _uv, _mint, _orange),
    ],
    press: _pressPrinted,
  ),
  _part('band_padded', 'Padded headband', _buildPadded, _paintPadded, const [
    ('Red satin, plain', _red, _red, _bone),
    ('Ink, hot pink dots', _ink, _hotPink, _bone),
    ('Sky, white dots', _sky, _bone, _bone),
    ('Lime, plain', _acid, _acid, _bone),
    ('Lilac, UV dots', _lilac, _uv, _bone),
    ('Orange, teal dots', _orange, _teal, _bone),
  ]),
  _part('clip_bobby_pins', 'Bobby pins', _buildPins, _paintPins, const [
    ('Gold and hot pink', _gold, _hotPink, _bone),
    ('Silver and sky', _silver, _sky, _bone),
    ('Lime and UV', _acid, _uv, _bone),
    ('Gunmetal and red', _gun, _red, _bone),
    ('Orange and teal', _orange, _teal, _bone),
  ]),
  _part(
    'clip_bats',
    'Bat clips',
    (b, s) => _buildPair(b, s, _bat, 0.19),
    _paintBats,
    const [
      ('Ink, red eyes', _ink, _red, _bone),
      ('UV, lime eyes', _uv, _acid, _bone),
      ('Hot pink, ink eyes', _hotPink, _ink, _bone),
      ('Bone, orange eyes', _bone, _orange, _bone),
      ('Teal, lemon eyes', _teal, _lemon, _bone),
    ],
  ),
  _part(
    'clip_skulls',
    'Skull clips',
    (b, s) => _buildPair(b, s, _skullShape, 0.105, turn: 8),
    _paintSkulls,
    const [
      ('Bone', _bone, _ink, _bone),
      ('Hot pink, ink', _hotPink, _ink, _bone),
      ('Acid lime, UV', _acid, _uv, _bone),
      ('Ink, red eyes', 0xFF2A2A32, _red, _bone),
      ('Sky, white eyes', _sky, _bone, _bone),
    ],
  ),
  _part('clip_snaps', 'Snap clips', _buildSnaps, _paintSnaps, const [
    ('Pink, lemon, sky', _hotPink, _lemon, _sky),
    ('Lime, orange, UV', _acid, _orange, _uv),
    ('Red, white, teal', _red, _bone, _teal),
    ('Lilac, mint, peach', _lilac, _mint, 0xFFFFA070),
    ('Ink, silver, hot pink', _ink, _silver, _hotPink),
  ]),
];
