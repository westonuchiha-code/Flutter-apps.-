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

/// Bracelets, cuffs and watches (the wrists slot) and rings (the hands
/// slot), on the gear page ([Tex.wrists], [Tex.rings]).
///
/// A bracelet is a band of facets round the forearm just above the
/// hand, following the arm as it is dressed (it rides over a cuff). A
/// ring is a strap across one finger of the mitt and a raised face on
/// the back of the hand. Plastic, rubber, acrylic and enamel are the
/// material tiles from the owner's photos (`materials.dart`), tinted.
///
/// Our own designs after generic styles: no maker's marks, no text.

const _white = 0xFFFFFFFF, _black = 0xFF101014;

/// The pictures in [Tex.wrists]: two bands that go once round the
/// wrist, a watch's face, and the studs' metal.
const _bandA = TexRect(0, 40, 32, 8), _bandB = TexRect(0, 48, 32, 8);
const _faceT = TexRect(0, 56, 8, 8), _caseT = TexRect(8, 56, 8, 8);
const _spikeT = TexRect(16, 56, 8, 8);

/// The two ring faces in [Tex.rings]: a picture inside a rim one texel
/// wide (the ring's sides and band are its rim).
const _ringA = TexRect(48, 32, 8, 8), _ringB = TexRect(56, 32, 8, 8);

class _Colours {
  const _Colours(this.main, this.second, this.metal);
  final int main, second, metal;
}

/// The metal of [color] at [t] (0 shadow .. 1 glint): the Metal Lab's
/// ramp for a plain metal, the same steps in its own colour for a
/// lacquered or anodised one.
int _metal(int color, double t) {
  if (const [_gold, _silver, _gun, _brass].contains(color)) {
    return metalLike(color).shine(t);
  }
  return materialShine(JewelMaterial.anodized, color, t);
}

/// [m] in [color] at the texel ([tx], [ty]) of a band [t] of the way
/// up it (round across: light above, dark below, its own grain).
int _mat(JewelMaterial m, int color, int tx, int ty, double t) => mixColor(
  materialTexel(m, color, tx, ty),
  materialShine(m, color, 0.08 + 0.74 * t),
  0.55,
);

/// Fills rows [y0]..[y1] of a band with [m], coloured texel by texel by
/// [color] (null: left as it is).
void _rows(
  Painter p,
  double y0,
  double y1,
  JewelMaterial m,
  int? Function(int tx, int ty) color, {
  double x0 = 0,
  double x1 = 32,
}) {
  p.texels(x0, y0, x1, y1, (tx, ty) {
    final c = color(tx, ty);
    if (c == null) return null;
    return _mat(m, c, tx, ty, 1 - (ty - y0 + 0.5) / (y1 - y0));
  });
}

// ---------------------------------------------------------------------------
// The wrist

/// One wrist of [s]: where its forearm is, as it is dressed.
class _Wrist {
  _Wrist(this.b, this.s, this.side);
  final FacetBuilder b;
  final FacetSpec s;
  final double side;

  Wt get wt =>
      side < 0 ? const Wt(FJ.lowerArmL).mirrored : const Wt(FJ.lowerArmL);
  double get wristY => s.shoulderY - s.upperArm - s.foreArm;

  /// The arm's middle and its two radii [up] metres above the hand.
  (Vector3, double, double) at(double up) {
    final t = (2 - up / s.foreArm).clamp(0.0, 2.0);
    final rows = s.arm;
    var i = rows.length - 2;
    while (i > 0 && rows[i].t > t) {
      i--;
    }
    final a = rows[i], c = rows[i + 1];
    final k = c.t == a.t ? 1.0 : ((t - a.t) / (c.t - a.t)).clamp(0.0, 1.0);
    double mix(double p, double q) => p + (q - p) * k;
    return (
      Vector3(side * (s.shoulderX + mix(a.x, c.x)), wristY + up, mix(a.z, c.z)),
      mix(a.rx, c.rx),
      mix(a.rz, c.rz),
    );
  }

  /// The widest the arm is from [up] to [up] + [tall]: a band is a
  /// hoop, it does not taper with the arm.
  (Vector3, double, double) _hoop(double up, double tall) {
    final (c, rx0, rz0) = at(up);
    final (_, rx1, rz1) = at(up + tall);
    return (c, math.max(rx0, rx1), math.max(rz0, rz1));
  }

  /// A point [pad] off the arm, [theta] round it from straight out
  /// (towards the front), [up] above the hand.
  Vector3 point(double theta, double up, double pad) {
    final (c, rx, rz) = at(up);
    return c +
        Vector3(
          side * math.cos(theta) * (rx + pad),
          0,
          math.sin(theta) * (rz + pad),
        );
  }

  /// A band round the wrist from [up] to [up] + [tall], [pad] off the
  /// arm, of [n] sides: its picture is [tex] once round (from [v0] at
  /// its top to [v1]), the middle of the picture on the outside of the
  /// wrist. [tilt] hangs its outer side lower (a loose bangle), [turn]
  /// turns which way that is.
  void band(
    double up,
    double tall,
    double pad,
    TexRect tex, {
    int n = 6,
    double v0 = 0,
    double v1 = 1,
    double tilt = 0,
    double turn = 0,
  }) {
    final (c, rx, rz) = _hoop(up, tall);
    final top = <int>[], foot = <int>[];
    for (var k = 0; k < n; k++) {
      final th = -math.pi + 2 * math.pi * (k + 0.5) / n;
      final dy = -tilt * math.cos(th - turn);
      final p = Vector3(
        side * math.cos(th) * (rx + pad),
        dy,
        math.sin(th) * (rz + pad),
      );
      top.add(b.vert(c + p + Vector3(0, tall, 0), wt));
      foot.add(b.vert(c + p, wt));
    }
    final inside = c + Vector3(0, tall / 2, 0);
    for (var k = 0; k < n; k++) {
      final j = (k + 1) % n;
      final u0 = (k + 0.5) / n, u1 = (k + 1.5) / n;
      if (u1 > 1) {
        // (The side that crosses the picture's ends: in two halves.)
        Vector3 mid(int a, int c) => (b.pos(a) + b.pos(c)) * 0.5;
        final mt = b.vert(mid(top[k], top[j]), wt);
        final mf = b.vert(mid(foot[k], foot[j]), wt);
        b.polyFacing(
          [top[k], mt, mf, foot[k]],
          [tex.at(u0, v0), tex.at(1, v0), tex.at(1, v1), tex.at(u0, v1)],
          inside,
        );
        b.polyFacing(
          [mt, top[j], foot[j], mf],
          [
            tex.at(0, v0),
            tex.at(u1 - 1, v0),
            tex.at(u1 - 1, v1),
            tex.at(0, v1),
          ],
          inside,
        );
        continue;
      }
      b.polyFacing(
        [top[k], top[j], foot[j], foot[k]],
        [tex.at(u0, v0), tex.at(u1, v0), tex.at(u1, v1), tex.at(u0, v1)],
        inside,
      );
    }
  }

  /// A spike [long] standing on the band at [theta], [up].
  void spike(double theta, double up, double pad, double r, double long) {
    final base = point(theta, up, pad);
    final out = Vector3(side * math.cos(theta), 0, math.sin(theta));
    final along = Vector3(-side * math.sin(theta), 0, math.cos(theta));
    final tip = b.vert(base + out * long, wt);
    final ring = [
      for (var k = 0; k < 3; k++)
        b.vert(
          base +
              along * (r * math.sin(2 * math.pi * k / 3)) +
              Vector3(0, r * math.cos(2 * math.pi * k / 3), 0),
          wt,
        ),
    ];
    for (var k = 0; k < 3; k++) {
      final u = k / 3;
      b.polyFacing(
        [ring[k], ring[(k + 1) % 3], tip],
        [_spikeT.at(u, 1), _spikeT.at(u + 1 / 3, 1), _spikeT.at(u + 1 / 6, 0)],
        base - out * 0.01,
      );
    }
  }

  /// A watch's case on the outside of the wrist: [half] across and up
  /// the arm, [deep] proud of the strap.
  void watchCase(double up, double pad, double half, double deep) {
    final base = point(0, up, pad);
    final out = Vector3(side, 0, 0);
    // (Its picture reads from outside: left to right is front to back
    // on the left wrist.)
    final across = Vector3(0, 0, -side), upward = Vector3(0, 1, 0);
    Vector3 corner(double x, double y, double z, double k) =>
        base + across * (x * half * k) + upward * (y * half * k) + out * z;
    final low = [
      for (final (x, y) in const [
        (-1.0, 1.0),
        (1.0, 1.0),
        (1.0, -1.0),
        (-1.0, -1.0),
      ])
        b.vert(corner(x, y, -0.004, 1), wt),
    ];
    final high = [
      for (final (x, y) in const [
        (-1.0, 1.0),
        (1.0, 1.0),
        (1.0, -1.0),
        (-1.0, -1.0),
      ])
        b.vert(corner(x, y, deep, 0.86), wt),
    ];
    final inside = base - out * 0.01;
    b.polyFacing(high, [
      _faceT.at(0, 0),
      _faceT.at(1, 0),
      _faceT.at(1, 1),
      _faceT.at(0, 1),
    ], inside);
    for (var k = 0; k < 4; k++) {
      final j = (k + 1) % 4;
      b.polyFacing(
        [high[k], high[j], low[j], low[k]],
        [_caseT.at(0, 0), _caseT.at(1, 0), _caseT.at(1, 1), _caseT.at(0, 1)],
        inside,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Paint: wrists

void _clear(Painter p) {
  p.region(Tex.wrists);
  p.fill(_black);
}

/// Slap bracelet: a wide strip of glossy plastic with a zigzag and
/// confetti, its two ends overlapping under the wrist.
void _paintSlap(Painter p, _Colours c) {
  _clear(p);
  _rows(p, 0, 8, JewelMaterial.plastic, (tx, ty) {
    final z = tx % 8 < 4 ? tx % 4 : 3 - tx % 4;
    if (ty == z + 2 || ty == z + 3) return c.second;
    if ((tx * 7 + ty * 5) % 17 == 0 && (ty < 2 || ty > 5)) return c.metal;
    return c.main;
  });
  // The glint along its top, and the end that laps over.
  p.rect(13, 0.6, 19, 1.4, mixColor(c.main, _white, 0.85));
  p.rect(0, 0, 0.8, 8, mixColor(c.main, _black, 0.55));
}

/// A round bead in its cell ([x], [y] from -1 to 1 across it), or null
/// outside it.
int? _bead(JewelMaterial m, int color, double x, double y) {
  final d = x * x + y * y;
  if (d > 1) return null;
  if (d > 0.72) return materialShine(m, color, 0.1);
  final t = 0.56 - 0.42 * x * 0.5 - 0.5 * y;
  final hot = (x + 0.35) * (x + 0.35) + (y + 0.4) * (y + 0.4) < 0.07;
  return materialShine(m, color, hot ? 1 : t.clamp(0.15, 0.8));
}

/// Bead bracelets: a row of round plastic beads, and a row with square
/// tile beads between them.
void _paintBeads(Painter p, _Colours c) {
  _clear(p);
  final cols = [c.main, c.second, c.metal, 0xFFF4F0E4];
  p.plotEach(0, 0, 32, 8, (x, y) {
    final k = (x / 4).floor();
    return _bead(
      JewelMaterial.plastic,
      cols[k % 4],
      (x - k * 4 - 2) / 2,
      (y - 4) / 3.8,
    );
  });
  p.plotEach(0, 8, 32, 16, (x, y) {
    final k = (x / 4).floor();
    final bx = (x - k * 4 - 2) / 2, by = (y - 12) / 3.8;
    if (k.isOdd) {
      // A tile bead: white, a dot of colour on it.
      if (bx.abs() > 0.82 || by.abs() > 0.82) return null;
      final dot = bx * bx + by * by < 0.2;
      return dot
          ? cols[(k ~/ 2) % 3]
          : materialShine(
              JewelMaterial.enamel,
              0xFFF4F0E4,
              (0.6 - by * 0.4).clamp(0.0, 0.8),
            );
    }
    return _bead(JewelMaterial.acrylic, cols[(k ~/ 2 + 1) % 3], bx, by);
  });
}

/// A stud [w] texels square at ([x], [y]): a little pyramid, lit from
/// above left.
void _stud(Painter p, double x, double y, double w, int metal) {
  final m = w / 2;
  p.poly([(x, y), (x + w, y), (x + m, y + m)], _metal(metal, 0.95));
  p.poly([(x, y), (x + m, y + m), (x, y + w)], _metal(metal, 0.7));
  p.poly([(x + w, y), (x + w, y + w), (x + m, y + m)], _metal(metal, 0.32));
  p.poly([(x, y + w), (x + m, y + m), (x + w, y + w)], _metal(metal, 0.12));
}

/// A strap of leather (or vinyl) in [color], stitched along both edges
/// in [stitch], with a snap where it closes.
void _strap(Painter p, double y0, double y1, int color, int stitch, int metal) {
  _rows(p, y0, y1, JewelMaterial.rubber, (tx, ty) => color);
  p.texels(0, y0, 32, y1, (tx, ty) {
    final edge = ty == y0.round() || ty == y1.round() - 1;
    return edge && tx % 3 != 2 ? stitch : null;
  });
  p.rect(0, y0, 1, y1, mixColor(color, _black, 0.6));
  p.ellipse(2.6, (y0 + y1) / 2, 1.1, 1.1, _metal(metal, 0.75));
  p.rect(2.2, (y0 + y1) / 2 - 0.9, 2.8, (y0 + y1) / 2 - 0.3, _metal(metal, 1));
}

void _paintSpikeMetal(Painter p, int metal) {
  // A cone seen from its side, three times over: bright, mid, dark.
  p.region(_spikeT);
  for (var k = 0; k < 3; k++) {
    final x = k * 8 / 3;
    p.rect(x, 0, x + 8 / 3, 8, _metal(metal, const [0.92, 0.55, 0.2][k]));
    p.rect(x, 0, x + 0.9, 8, _metal(metal, const [1.0, 0.7, 0.35][k]));
  }
}

/// Spiked cuff: a leather strap; the spikes are facets.
void _paintSpiked(Painter p, _Colours c) {
  _clear(p);
  _strap(p, 0, 8, c.main, c.second, c.metal);
  // (The foot of each spike, on the strap.)
  for (var k = 0; k < 6; k++) {
    final x = (k + 0.5) * 32 / 6 + 32 / 12;
    p.ellipse(x % 32, 4, 1.7, 1.7, _metal(c.metal, 0.2));
  }
  _paintSpikeMetal(p, c.metal);
}

/// Pyramid-stud cuff: two rows of studs on a wide strap.
void _paintPyramid(Painter p, _Colours c) {
  _clear(p);
  _strap(p, 0, 8, c.main, c.second, c.metal);
  for (var k = 1; k < 8; k++) {
    _stud(p, k * 4 + 0.5, 1, 3, c.metal);
    _stud(p, k * 4 + 0.5, 4.2, 3, c.metal);
  }
}

/// Jelly digital watch: a clear strap with a row of holes, glitter in
/// it; the face is a grey-green LCD in a moulded case with two buttons.
void _paintJellyWatch(Painter p, _Colours c) {
  _clear(p);
  _rows(p, 0, 8, JewelMaterial.acrylic, (tx, ty) => c.main);
  p.texels(0, 0, 32, 8, (tx, ty) {
    if ((tx * 13 + ty * 7) % 19 == 0) return mixColor(c.main, _white, 0.8);
    return null;
  });
  // The holes, the buckle and the keeper.
  for (final x in [1.5, 4.0, 6.5, 25.5, 28.0, 30.5]) {
    p.rect(x, 3.4, x + 1, 4.6, mixColor(c.main, _black, 0.7));
  }
  p.rect(22.2, 0.4, 23.4, 7.6, mixColor(c.second, _black, 0.15));
  p.rect(9, 0, 10, 8, mixColor(c.main, _black, 0.35));
  // Its case, from the side.
  p.region(_caseT);
  p.texels(
    0,
    0,
    8,
    8,
    (tx, ty) => _mat(JewelMaterial.plastic, c.second, tx, ty, 1 - ty / 8),
  );
  p.rect(3, 3, 5, 5, _metal(c.metal, 0.8));
  // Its face.
  p.region(_faceT);
  p.texels(
    0,
    0,
    8,
    8,
    (tx, ty) => _mat(JewelMaterial.plastic, c.second, tx, ty, 1 - ty / 9),
  );
  const lcd = 0xFFB4C4A0, ink = 0xFF2A3428;
  p.rect(1, 1.2, 7, 5.2, mixColor(c.second, _black, 0.6));
  p.rect(1.3, 1.5, 6.7, 4.9, lcd);
  // (The time, as blocks: two digits, a colon, two digits.)
  for (final x in [1.7, 2.9, 4.5, 5.6]) {
    p.rect(x, 2.1, x + 0.75, 4.3, ink);
  }
  p.rect(2.0, 2.6, 2.2, 3.0, lcd);
  p.rect(4.8, 3.4, 5.0, 3.8, lcd);
  p.rect(3.9, 2.5, 4.2, 2.9, ink);
  p.rect(3.9, 3.5, 4.2, 3.9, ink);
  p.rect(1.2, 1.2, 6.8, 1.6, mixColor(lcd, _white, 0.5), opacity: 0.6);
  p.rect(1.6, 5.9, 3.4, 6.9, c.main);
  p.rect(4.6, 5.9, 6.4, 6.9, _metal(c.metal, 0.85));
}

/// Bangles: one of enamel, one of glossy plastic, one of metal.
void _paintBangles(Painter p, _Colours c) {
  _clear(p);
  _rows(p, 0, 4, JewelMaterial.enamel, (tx, ty) => c.main);
  _rows(p, 4, 8, JewelMaterial.plastic, (tx, ty) {
    // (Candy stripes on the plastic one.)
    return (tx + ty) % 8 < 2 ? 0xFFF4F0E4 : c.second;
  });
  p.texels(
    0,
    8,
    32,
    12,
    (tx, ty) => _metal(c.metal, const [1.0, 0.7, 0.45, 0.12][ty - 8]),
  );
  p.rect(14, 0.3, 18, 1.1, mixColor(c.main, _white, 0.8));
  p.rect(20, 4.4, 22, 5.1, _white);
}

/// Jelly bands: thin rubber rings, four colours.
void _paintJellies(Painter p, _Colours c) {
  _clear(p);
  _rows(p, 0, 4, JewelMaterial.rubber, (tx, ty) => c.main);
  _rows(p, 4, 8, JewelMaterial.rubber, (tx, ty) => c.second);
  _rows(p, 8, 12, JewelMaterial.rubber, (tx, ty) => c.metal);
  _rows(p, 12, 16, JewelMaterial.rubber, (tx, ty) => 0xFF1C1C22);
}

/// Friendship bracelet: knotted thread in chevrons.
void _paintFriendship(Painter p, _Colours c) {
  _clear(p);
  final cols = [c.main, c.second, c.metal, 0xFFF4F0E4];
  p.texels(0, 0, 32, 8, (tx, ty) {
    final v = ty < 4 ? ty : 7 - ty;
    final col = cols[((tx + v) ~/ 2) % 4];
    // (Each knot a little darker at its foot.)
    return (tx + v).isOdd ? mixColor(col, _black, 0.22) : col;
  });
  p.rect(0, 0, 32, 0.7, _black, opacity: 0.35);
  p.rect(0, 7.3, 32, 8, _black, opacity: 0.35);
}

// ---------------------------------------------------------------------------
// The wrist parts

const _gold = 0xFFD8A83A, _silver = 0xFFC0C4CC, _gun = 0xFF5A5658;
const _brass = 0xFFB08D57;
const _hotPink = 0xFFFF4FA0, _acid = 0xFFA6E22E, _sky = 0xFF48B0E8;
const _orange = 0xFFFF8A1E, _uv = 0xFF8A3FF0, _lemon = 0xFFF5E050;
const _ink = 0xFF17171B, _bone = 0xFFF4F0E4, _teal = 0xFF18A8A0;
const _red = 0xFFE02A2A, _mint = 0xFF7FE0B8, _lilac = 0xFFC8A8F0;
const _left = [1.0], _right = [-1.0], _both = [1.0, -1.0];

AccessoryPart _wrist(
  String id,
  String label,
  void Function(Painter p, _Colours c) paint,
  List<(String, _Colours)> ways,
  List<double> sides,
  void Function(_Wrist w) build, {
  int triangles = 48,
}) => AccessoryPart(
  id: id,
  slot: PartSlot.wrists,
  label: label,
  gear: true,
  build: (b, s) {
    for (final side in sides) {
      build(_Wrist(b, s, side));
    }
  },
  paint: (p, s) {
    final c = ways.first.$2, pal = s.palette;
    paint(
      p,
      _Colours(
        pal.gearColor(ColorChannel.wrist, c.main),
        pal.gearColor(ColorChannel.wrist2, c.second),
        pal.gearColor(ColorChannel.wristMetal, c.metal),
      ),
    );
  },
  channels: const [
    ColorChannel.wrist,
    ColorChannel.wrist2,
    ColorChannel.wristMetal,
  ],
  triangles: triangles,
  colorways: [
    for (final (name, c) in ways)
      Colorway(name, {
        ColorChannel.wrist: c.main,
        ColorChannel.wrist2: c.second,
        ColorChannel.wristMetal: c.metal,
      }),
  ],
);

final List<AccessoryPart> wristParts = [
  _wrist(
    'wrist_slap',
    'Slap bracelet',
    _paintSlap,
    const [
      ('Hot pink, lemon zigzag', _Colours(_hotPink, _lemon, _sky)),
      ('Acid lime, UV zigzag', _Colours(_acid, _uv, _hotPink)),
      ('Ink, orange zigzag', _Colours(_ink, _orange, _mint)),
      ('Sky, white zigzag', _Colours(_sky, _bone, _red)),
      ('Lilac, teal zigzag', _Colours(_lilac, _teal, _lemon)),
      ('Orange, ink zigzag', _Colours(_orange, _ink, _bone)),
    ],
    _right,
    (w) => w.band(0.012, 0.04, 0.005, _bandA),
  ),
  _wrist(
    'wrist_beads',
    'Bead bracelets',
    _paintBeads,
    const [
      ('Candy: pink, sky, lemon', _Colours(_hotPink, _sky, _lemon)),
      ('Rave: lime, UV, orange', _Colours(_acid, _uv, _orange)),
      ('Seaside: teal, coral, sand', _Colours(_teal, 0xFFFF7060, 0xFFE8D0A0)),
      ('Ink, red, bone', _Colours(_ink, _red, _bone)),
      ('Mint, lilac, peach', _Colours(_mint, _lilac, 0xFFFFA070)),
    ],
    _both,
    (w) {
      // A stack of three on the left, one on the right.
      w.band(0.008, 0.017, 0.006, _bandA);
      if (w.side < 0) return;
      w.band(0.026, 0.017, 0.006, _bandB);
      w.band(0.044, 0.017, 0.006, _bandA, v0: 1, v1: 0);
    },
    triangles: 64,
  ),
  _wrist(
    'wrist_spiked_cuff',
    'Spiked cuffs',
    _paintSpiked,
    const [
      ('Black leather, silver', _Colours(_ink, 0xFF3A3A44, _silver)),
      ('Ox-blood, gold', _Colours(0xFF6A1420, 0xFFB04050, _gold)),
      ('White vinyl, hot pink spikes', _Colours(_bone, _sky, _hotPink)),
      ('UV purple, acid spikes', _Colours(0xFF3A1E78, _lilac, _acid)),
      ('Teal, black chrome', _Colours(0xFF0E5A5A, _mint, 0xFF26262C)),
    ],
    _both,
    (w) {
      w.band(0.012, 0.042, 0.005, _bandA);
      for (var k = 0; k < 6; k++) {
        if (k == 5) continue; // (None against the body's side.)
        w.spike(
          -math.pi + 2 * math.pi * (k + 1) / 6,
          0.033,
          0.004,
          0.011,
          0.036,
        );
      }
    },
    triangles: 64,
  ),
  _wrist(
    'wrist_pyramid_cuff',
    'Pyramid-stud cuff',
    _paintPyramid,
    const [
      ('Black leather, silver', _Colours(_ink, 0xFF3A3A44, _silver)),
      ('Red vinyl, gold', _Colours(_red, 0xFFFF8070, _gold)),
      ('Sky, lemon studs', _Colours(_sky, _bone, _lemon)),
      ('Bone, gunmetal', _Colours(_bone, 0xFFB8B0A0, _gun)),
      ('Hot pink, black chrome', _Colours(_hotPink, _lilac, 0xFF26262C)),
    ],
    _left,
    (w) => w.band(0.01, 0.05, 0.006, _bandA, n: 8),
  ),
  _wrist(
    'wrist_jelly_watch',
    'Jelly digital watch',
    _paintJellyWatch,
    const [
      ('Clear pink, lemon case', _Colours(_hotPink, _lemon, _silver)),
      ('Clear sky, orange case', _Colours(_sky, _orange, _silver)),
      ('Clear lime, UV case', _Colours(_acid, _uv, _gold)),
      ('Smoke, red case', _Colours(0xFF6A6E7C, _red, _gun)),
      ('Clear lilac, mint case', _Colours(_lilac, _mint, _silver)),
      ('Clear orange, teal case', _Colours(_orange, _teal, _gold)),
    ],
    _left,
    (w) => w
      ..band(0.02, 0.022, 0.004, _bandA)
      ..watchCase(0.031, 0.004, 0.024, 0.012),
  ),
  _wrist(
    'wrist_bangles',
    'Bangles',
    _paintBangles,
    const [
      ('Ink enamel, red candy, gold', _Colours(_ink, _red, _gold)),
      ('Teal, hot pink, silver', _Colours(_teal, _hotPink, _silver)),
      ('Lemon, UV, copper', _Colours(_lemon, _uv, 0xFFC06A3C)),
      ('White, sky, rose gold', _Colours(_bone, _sky, 0xFFE0A08C)),
      ('Orange, lime, black chrome', _Colours(_orange, _acid, 0xFF26262C)),
    ],
    _right,
    (w) => w
      ..band(0.004, 0.011, 0.013, _bandA, v1: 0.5, tilt: 0.008)
      ..band(0.02, 0.011, 0.012, _bandA, v0: 0.5, tilt: 0.005, turn: 2)
      ..band(0.036, 0.009, 0.011, _bandB, v1: 0.5, tilt: 0.007, turn: -1.4),
  ),
  _wrist(
    'wrist_jelly_bands',
    'Jelly bands',
    _paintJellies,
    const [
      ('Neon: pink, lime, orange', _Colours(_hotPink, _acid, _orange)),
      ('Cool: sky, UV, mint', _Colours(_sky, _uv, _mint)),
      ('Sweets: lemon, lilac, red', _Colours(_lemon, _lilac, _red)),
      ('All black and one teal', _Colours(0xFF24242A, _teal, 0xFF2E2E36)),
      ('White, hot pink, sky', _Colours(_bone, _hotPink, _sky)),
    ],
    _both,
    (w) {
      w
        ..band(0.008, 0.008, 0.004, _bandA, n: 5, v1: 0.5)
        ..band(0.018, 0.008, 0.004, _bandA, n: 5, v0: 0.5);
      if (w.side < 0) return;
      w
        ..band(0.028, 0.008, 0.004, _bandB, n: 5, v1: 0.5)
        ..band(0.038, 0.008, 0.004, _bandB, n: 5, v0: 0.5);
    },
    triangles: 72,
  ),
  _wrist(
    'wrist_friendship',
    'Friendship bracelet',
    _paintFriendship,
    const [
      ('Sunset: red, orange, lemon', _Colours(_red, _orange, _lemon)),
      ('Sea: teal, sky, UV', _Colours(_teal, _sky, _uv)),
      ('Hot pink, ink, lime', _Colours(_hotPink, _ink, _acid)),
      ('Forest: green, brown, cream', _Colours(0xFF3A8A3A, 0xFF7A4A2A, _mint)),
      ('Lilac, mint, peach', _Colours(_lilac, _mint, 0xFFFFA070)),
    ],
    _left,
    (w) => w.band(0.012, 0.02, 0.004, _bandA),
  ),
];

// ---------------------------------------------------------------------------
// Rings

/// One hand of [s] (the mitt `buildHand` makes: its back is its outer
/// side, its fingers are side by side from front to back).
class _Hand {
  _Hand(this.b, this.s, this.side);
  final FacetBuilder b;
  final FacetSpec s;
  final double side;

  Wt get wt => side < 0 ? const Wt(FJ.handL).mirrored : const Wt(FJ.handL);

  /// A ring on the finger at [finger] (-1 the little finger's edge of
  /// the hand .. 1 the first finger's), its face [size] of the hand's
  /// width across and [tall] of it proud, with [tex]'s picture.
  void ring(
    double finger,
    TexRect tex, {
    double size = 0.3,
    double tall = 0.08,
  }) {
    const drop = 0.63;
    final len = s.handLen, hw = s.handW / 2, th = s.handW * 0.24;
    final thick = th * 1.0, half = hw * 1.06;
    final c = Vector3(
      s.shoulderX + thick + 0.0015,
      s.shoulderY - s.upperArm - s.foreArm - drop * len,
      0.006 * drop + finger * (half - hw * 0.27),
    );
    int v(double x, double y, double z) =>
        b.vert(Vector3((c.x + x) * side, c.y + y, c.z + z), wt);
    final inside = Vector3((c.x - thick) * side, c.y, c.z);
    // The band: across the finger's back, and round the hand's edge if
    // it is the first or the last finger.
    final fw = hw * 0.27, bh = len * 0.038;
    final rim = [tex.at(0, 0), tex.at(1, 0), tex.at(1, 0.1), tex.at(0, 0.1)];
    b.polyFacing(
      [v(0, bh, -fw), v(0, bh, fw), v(0, -bh, fw), v(0, -bh, -fw)],
      rim,
      inside,
    );
    if (finger.abs() > 0.6) {
      final e = finger.sign * (half + 0.0015) - (c.z - 0.006 * drop);
      b.polyFacing(
        [
          v(0, bh, e),
          v(-2 * thick, bh, e),
          v(-2 * thick, -bh, e),
          v(0, -bh, e),
        ],
        rim,
        inside,
      );
    }
    // The face, standing on it.
    final r = hw * size, h = s.handW * tall;
    const sq = [(-1.0, 1.0), (1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)];
    // (Read from outside: left to right is front to back on the left.)
    final low = [for (final (x, y) in sq) v(0, y * r, -x * side * r)];
    final high = [
      for (final (x, y) in sq) v(h, y * r * 0.84, -x * side * r * 0.84),
    ];
    b.polyFacing(high, [
      tex.at(0.14, 0.14),
      tex.at(0.86, 0.14),
      tex.at(0.86, 0.86),
      tex.at(0.14, 0.86),
    ], inside);
    for (var k = 0; k < 4; k++) {
      final j = (k + 1) % 4;
      b.polyFacing([high[k], high[j], low[j], low[k]], rim, inside);
    }
  }
}

/// A ring's rim in [metal] (a tile [t] of [Tex.rings]); its picture
/// goes inside it.
void _rim(Painter p, TexRect t, int metal) {
  p.region(t);
  p.fill(_metal(metal, 0.55));
  p.rect(0, 0, 8, 1, _metal(metal, 0.62));
  p.rect(0, 7, 8, 8, _metal(metal, 0.15));
  p.rect(7, 1, 8, 7, _metal(metal, 0.3));
}

/// A domed stone filling the face: [color] at each point (-1..1).
void _stone(Painter p, int Function(double x, double y, double t) color) {
  p.plotEach(1, 1, 7, 7, (px, py) {
    final x = (px - 4) / 3, y = (py - 4) / 3;
    final d = x * x + y * y;
    if (d > 1) return null;
    final hot = (x + 0.4) * (x + 0.4) + (y + 0.45) * (y + 0.45) < 0.06;
    return color(x, y, hot ? 1 : (0.6 - 0.3 * x - 0.4 * y).clamp(0.1, 0.8));
  });
}

/// Mood ring: an oval stone whose colour drifts across it.
void _paintMood(Painter p, TexRect t, _Colours c) {
  _rim(p, t, c.metal);
  _stone(
    p,
    (x, y, k) => materialShine(
      JewelMaterial.enamel,
      mixColor(c.main, c.second, ((x - y) * 0.5 + 0.5).clamp(0.0, 1.0)),
      k,
    ),
  );
}

/// A two-drop swirl ring (after the yin and yang sign).
void _paintSwirl(Painter p, TexRect t, _Colours c) {
  _rim(p, t, c.metal);
  _stone(p, (x, y, k) {
    // The S between the halves: a small circle above, one below.
    final up = x * x + (y + 0.5) * (y + 0.5) < 0.25;
    final down = x * x + (y - 0.5) * (y - 0.5) < 0.25;
    final dark = up ? false : (down ? true : x < 0);
    final eye =
        x * x + (y + 0.5) * (y + 0.5) < 0.03 ||
        x * x + (y - 0.5) * (y - 0.5) < 0.03;
    return (dark != eye) ? c.main : c.second;
  });
}

/// Eyeball ring.
void _paintEye(Painter p, TexRect t, _Colours c) {
  _rim(p, t, c.metal);
  _stone(p, (x, y, k) {
    final d = x * x + y * y;
    if ((x + 0.25) * (x + 0.25) + (y + 0.3) * (y + 0.3) < 0.035) return _white;
    if (d < 0.1) return _black;
    if (d < 0.36) return mixColor(c.main, _black, d < 0.3 ? 0 : 0.45);
    // (A vein or two, in the second colour.)
    if (d > 0.5 && (x * 3 + y * 5).round() % 4 == 0 && y > 0.2) return c.second;
    return materialShine(JewelMaterial.enamel, 0xFFF4F0E4, k);
  });
}

/// Smiley ring.
void _paintSmiley(Painter p, TexRect t, _Colours c) {
  _rim(p, t, c.metal);
  _stone(p, (x, y, k) {
    final eye = (x.abs() - 0.36).abs() < 0.15 && (y + 0.3).abs() < 0.24;
    if (eye) return c.second;
    final m = math.sqrt(x * x + (y + 0.05) * (y + 0.05));
    if (y > 0.18 && (m - 0.6).abs() < 0.13) return c.second;
    return materialShine(JewelMaterial.plastic, c.main, k * 0.85);
  });
}

/// Signet ring: a flat metal face, a star cut into it.
void _paintSignet(Painter p, TexRect t, _Colours c) {
  _rim(p, t, c.metal);
  p.rect(1, 1, 7, 7, _metal(c.metal, 0.7));
  p.rect(1, 1, 7, 1.7, _metal(c.metal, 1));
  p.rect(1.4, 1.6, 6.6, 6.6, c.main);
  p.poly([
    for (var k = 0; k < 8; k++)
      (
        4 + (k.isEven ? 2.3 : 0.95) * math.sin(k * math.pi / 4),
        4.1 - (k.isEven ? 2.3 : 0.95) * math.cos(k * math.pi / 4),
      ),
  ], c.second);
}

/// Chunky plastic ring: a faceted block of see-through colour.
void _paintChunky(Painter p, TexRect t, int color) {
  p.region(t);
  p.texels(
    0,
    0,
    8,
    8,
    (tx, ty) => _mat(JewelMaterial.acrylic, color, tx, ty, 1 - ty / 8),
  );
  p.poly([(1, 1), (7, 1), (4, 4)], mixColor(color, _white, 0.6));
  p.poly([(1, 1), (4, 4), (1, 7)], mixColor(color, _white, 0.25));
  p.poly([(7, 1), (7, 7), (4, 4)], mixColor(color, _black, 0.25));
  p.poly([(1, 7), (4, 4), (7, 7)], mixColor(color, _black, 0.5));
  p.rect(2, 1.6, 3.2, 2.6, _white);
}

typedef _RingPaint = void Function(Painter p, TexRect t, _Colours c);

AccessoryPart _rings(
  String id,
  String label,
  _RingPaint a,
  List<(String, _Colours)> ways,
  void Function(_Hand h) build, {
  _RingPaint? b,
  List<double> sides = _both,
}) => AccessoryPart(
  id: id,
  slot: PartSlot.hands,
  label: label,
  gear: true,
  build: (bld, s) {
    for (final side in sides) {
      build(_Hand(bld, s, side));
    }
  },
  paint: (p, s) {
    final w = ways.first.$2, pal = s.palette;
    final c = _Colours(
      pal.gearColor(ColorChannel.ring, w.main),
      pal.gearColor(ColorChannel.ring2, w.second),
      pal.gearColor(ColorChannel.ringMetal, w.metal),
    );
    p.region(Tex.rings);
    p.fill(_black);
    a(p, _ringA, c);
    (b ?? a)(p, _ringB, c);
  },
  channels: const [
    ColorChannel.ring,
    ColorChannel.ring2,
    ColorChannel.ringMetal,
  ],
  colorways: [
    for (final (name, c) in ways)
      Colorway(name, {
        ColorChannel.ring: c.main,
        ColorChannel.ring2: c.second,
        ColorChannel.ringMetal: c.metal,
      }),
  ],
);

final List<AccessoryPart> ringParts = [
  _rings(
    'ring_mood',
    'Mood ring',
    _paintMood,
    const [
      ('Teal to violet, silver', _Colours(_teal, _uv, _silver)),
      ('Amber to green, gold', _Colours(_orange, 0xFF3AA050, _gold)),
      ('Hot pink to sky, silver', _Colours(_hotPink, _sky, _silver)),
      ('Ink to blue, gunmetal', _Colours(_ink, 0xFF2A7AF0, _gun)),
      ('Lemon to red, copper', _Colours(_lemon, _red, 0xFFC06A3C)),
    ],
    (h) => h.ring(-0.3, _ringA, size: 0.34),
    sides: _left,
  ),
  _rings(
    'ring_swirl',
    'Two-drop swirl ring',
    _paintSwirl,
    const [
      ('Hot pink and lemon, silver', _Colours(_hotPink, _lemon, _silver)),
      ('Ink and bone, silver', _Colours(_ink, _bone, _silver)),
      ('UV and acid lime, gunmetal', _Colours(_uv, _acid, _gun)),
      ('Teal and orange, gold', _Colours(_teal, _orange, _gold)),
      ('Sky and red, silver', _Colours(_sky, _red, _silver)),
    ],
    (h) => h.ring(0.75, _ringA, size: 0.38),
    sides: _right,
  ),
  _rings(
    'ring_eyeball',
    'Eyeball ring',
    _paintEye,
    const [
      ('Acid green eye, silver', _Colours(_acid, _red, _silver)),
      ('Blue eye, silver', _Colours(0xFF2A7AF0, _red, _silver)),
      ('Violet eye, black chrome', _Colours(_uv, _hotPink, 0xFF26262C)),
      ('Amber eye, gold', _Colours(_orange, _red, _gold)),
      ('Red eye, gunmetal', _Colours(_red, _uv, _gun)),
    ],
    (h) => h.ring(0.25, _ringA, size: 0.4, tall: 0.11),
    sides: _right,
  ),
  _rings(
    'ring_smiley',
    'Smiley ring',
    _paintSmiley,
    const [
      ('Hot pink, silver', _Colours(_hotPink, _ink, _silver)),
      ('Lemon, gold', _Colours(_lemon, _ink, _gold)),
      ('Acid lime, UV grin', _Colours(_acid, _uv, _silver)),
      ('Sky, white grin', _Colours(_sky, _bone, _silver)),
      ('Orange, gunmetal', _Colours(_orange, _ink, _gun)),
    ],
    (h) => h.ring(0.25, _ringA, size: 0.4),
    sides: _left,
  ),
  _rings(
    'ring_signet',
    'Signet ring',
    _paintSignet,
    const [
      ('Gold, ink and star', _Colours(_ink, _gold, _gold)),
      ('Silver, red enamel', _Colours(_red, _bone, _silver)),
      ('Rose gold, teal', _Colours(_teal, _lemon, 0xFFE0A08C)),
      ('Black chrome, UV', _Colours(_uv, _acid, 0xFF26262C)),
      ('Copper, sky', _Colours(_sky, _bone, 0xFFC06A3C)),
    ],
    (h) => h.ring(-0.78, _ringA, size: 0.33, tall: 0.06),
    sides: _right,
  ),
  _rings(
    'ring_chunky',
    'Chunky plastic rings',
    (p, t, c) => _paintChunky(p, t, c.main),
    b: (p, t, c) => _paintChunky(p, t, c.second),
    const [
      ('Hot pink and lime', _Colours(_hotPink, _acid, _silver)),
      ('Orange and UV', _Colours(_orange, _uv, _silver)),
      ('Sky and lemon', _Colours(_sky, _lemon, _silver)),
      ('Red and teal', _Colours(_red, _teal, _silver)),
      ('Lilac and mint', _Colours(_lilac, _mint, _silver)),
    ],
    (h) {
      if (h.side < 0) {
        h
          ..ring(0.75, _ringA, size: 0.4, tall: 0.14)
          ..ring(-0.3, _ringB, size: 0.4, tall: 0.14);
      } else {
        h.ring(0.25, _ringB, size: 0.42, tall: 0.14);
      }
    },
  ),
  _rings(
    'ring_smiley_eyeball',
    'Smiley and eyeball rings',
    _paintSmiley,
    b: _paintEye,
    const [
      ('Lemon smiley, green eye', _Colours(_lemon, _ink, _silver)),
      ('Hot pink smiley, pink eye', _Colours(_hotPink, _ink, _silver)),
      ('Lime smiley, lime eye', _Colours(_acid, _uv, _gun)),
      ('Sky smiley, sky eye', _Colours(_sky, _red, _gold)),
    ],
    (h) => h.side > 0
        ? h.ring(0.25, _ringA, size: 0.4)
        : h.ring(0.25, _ringB, size: 0.4, tall: 0.11),
  ),
];
