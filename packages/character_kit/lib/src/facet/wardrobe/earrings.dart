import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';

/// Earrings (the ears slot, a pair; on the gear page, [Tex.earrings]).
/// Hoops and drops hang from the lobes as moving parts on springs
/// ([FacetMover], on the gear page): they lag behind the head and swing
/// back. Huggies, studs and cuffs are fixed to the ear. All of them are
/// drawn with the small accessories, under the hair: long hair covers
/// them as it would.
///
/// Nothing is see-through (no depth buffer): a hoop is a ring of
/// facets, a charm is cut to its outline. They hang with their front
/// edge turned outward, away from the cheek, so they show from in front
/// and from the side; what clips, clips behind the ear.
///
/// Our own designs after generic styles: no maker's marks, no text.

const _white = 0xFFFFFFFF, _black = 0xFF101014;
const _wt = Wt(FJ.head);

/// The pictures in [Tex.earrings]: the charm, a strip of plain metal
/// (hooks, hoops), and a length of bamboo (a joint at each end).
const _charmT = TexRect(48, 0, 16, 16), _metalT = TexRect(48, 16, 16, 4);
const _bambooT = TexRect(48, 20, 8, 6);

typedef _Shape = List<(double, double)>;

_Shape _round(int n) => [
  for (var k = 0; k < n; k++)
    (
      math.sin(2 * math.pi * (k + 0.5) / n) / math.cos(math.pi / n),
      math.cos(2 * math.pi * (k + 0.5) / n) / math.cos(math.pi / n),
    ),
];

/// A lightning bolt.
const _Shape _bolt = [
  (0.15, 1),
  (-0.75, -0.12),
  (-0.12, -0.12),
  (-0.45, -1),
  (0.75, 0.22),
  (0.12, 0.22),
  (0.7, 1),
];

/// A high-top boot, toe to the left (wheels go under it).
const _Shape _boot = [
  (0.15, 1),
  (0.85, 1),
  (0.85, -0.3),
  (-0.95, -0.3),
  (-0.95, 0.12),
  (-0.35, 0.3),
  (0.05, 0.45),
];

/// Where an ear lobe is on [s] (metres), on the side [side]: the
/// lowest point of its ear (as `buildHead` makes it: a flap [earSize]
/// tall about 0.44 of the head's height, swept back), a little behind
/// the jaw's corner. A head drawn without ears has it where its ear
/// would be, on the skin.
Vector3 earLobe(FacetSpec s, double side) {
  final hh = s.head.height;
  final k = s.head.ears ? s.head.earSize : 1.0;
  final y = 0.44 - 0.1 * k - 0.006;
  final flap = headOutline(s, 0.46).$1 - 0.014 * hh;
  return Vector3(
    side *
        (s.head.ears
            ? flap
            : math.min(flap, headOutline(s, y).$1 + 0.004 * hh)),
    s.chinY + y * hh,
    s.headZ - 0.035 * k * hh,
  );
}

/// What hangs on one ear: its place, and the plane it hangs in: down
/// from the lobe, and across it mostly fore and aft (as an earring
/// hangs), its front swung out, away from the cheek, enough to show from
/// in front. Its back swings in behind the ear, where hair covers it.
class _Hang {
  _Hang(this.b, this.s, this.side, [double turn = 0.95])
    : lobe = earLobe(s, side),
      across = Vector3(side * math.cos(turn), 0, math.sin(turn)),
      hh = s.head.height;
  final FacetBuilder b;
  final FacetSpec s;
  final double side, hh;
  final Vector3 lobe, across;
  static final down = Vector3(0, -1, 0);

  /// The side its faces' normals point to (out and back).
  Vector3 get facing => down.cross(across) * -side;

  /// [x] across and [y] down from the lobe (head heights).
  Vector3 at(double x, double y) => lobe + across * (x * hh) + down * (y * hh);

  Vector3 _inside(Vector3 c) => c - facing * 0.05;

  /// A ring hanging from the lobe: [r] to the middle of its band, the
  /// band [band] wide, of [n] sides, each side taking the whole of
  /// [tex] ([tex] across the band if [around] is false).
  void ring(double r, double band, int n, TexRect tex, {double dy = 0}) {
    final cy = r - band / 2 + dy;
    final k = 1 / math.cos(math.pi / n);
    final outer = <int>[], inner = <int>[];
    for (var q = 0; q < n; q++) {
      final a = 2 * math.pi * (q + 0.5) / n;
      final sn = math.sin(a), cs = math.cos(a);
      outer.add(
        b.vert(at(sn * (r + band / 2) * k, cy - cs * (r + band / 2) * k), _wt),
      );
      inner.add(
        b.vert(at(sn * (r - band / 2) * k, cy - cs * (r - band / 2) * k), _wt),
      );
    }
    for (var q = 0; q < n; q++) {
      final j = (q + 1) % n;
      b.polyFacing(
        [outer[q], outer[j], inner[j], inner[q]],
        [tex.at(0, 0), tex.at(1, 0), tex.at(1, 1), tex.at(0, 1)],
        _inside(at(0, cy)),
      );
    }
  }

  /// The wire from the lobe down to a charm [gap] below it.
  void hook(double gap) {
    const w = 0.007;
    b.polyFacing(
      [
        b.vert(at(-w, -0.005), _wt),
        b.vert(at(w, -0.005), _wt),
        b.vert(at(w, gap + 0.01), _wt),
        b.vert(at(-w, gap + 0.01), _wt),
      ],
      [
        _metalT.at(0, 0),
        _metalT.at(0.2, 0),
        _metalT.at(0.2, 1),
        _metalT.at(0, 1),
      ],
      _inside(at(0, gap / 2)),
    );
  }

  /// A flat charm cut to [shape], [halfW] by [halfH], its middle [cy]
  /// under the lobe. Its picture is the part of the charm's from ([u0],
  /// [v0]) to ([u1], [v1]); the figure's right ear wears the mirror
  /// image, unless [mirror] is false.
  void charm(
    _Shape shape,
    double halfW,
    double halfH,
    double cy, {
    double cx = 0,
    double u0 = 0,
    double v0 = 0,
    double u1 = 1,
    double v1 = 1,
    bool mirror = true,
  }) {
    final flip = mirror ? side : 1.0;
    (int, (double, double)) corner(double x, double y) => (
      b.vert(at(cx * flip + x * flip * halfW, cy - y * halfH), _wt),
      _charmT.at(
        u0 + (u1 - u0) * (0.5 + x * 0.5),
        v0 + (v1 - v0) * (0.5 - y * 0.5),
      ),
    );
    final inside = _inside(at(cx * flip, cy));
    final outer = [for (final (x, y) in shape) corner(x, y)];
    if (outer.length <= 4) {
      b.polyFacing(
        [for (final c in outer) c.$1],
        [for (final c in outer) c.$2],
        inside,
      );
      return;
    }
    // (From its middle: a bolt is not convex.)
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

  /// A cube of half side [r], its middle [cy] under the lobe; each pair
  /// of faces takes a quarter of the charm's picture. (It sits out from
  /// the hang's plane, so it stays clear of the cheek.)
  void cube(double r, double cy) {
    final c = at(0, cy) + facing * (r * hh);
    final ax = [across * (r * hh), down * (r * hh), facing * (r * hh)];
    for (var f = 0; f < 3; f++) {
      final n = ax[f], u = ax[(f + 1) % 3], v = ax[(f + 2) % 3];
      final qu = (f % 2) * 0.5, qv = (f ~/ 2) * 0.5;
      for (final sgn in [1.0, -1.0]) {
        final m = c + n * sgn;
        b.polyFacing(
          [
            b.vert(m - u - v, _wt),
            b.vert(m + u - v, _wt),
            b.vert(m + u + v, _wt),
            b.vert(m - u + v, _wt),
          ],
          [
            _charmT.at(qu, qv),
            _charmT.at(qu + 0.5, qv),
            _charmT.at(qu + 0.5, qv + 0.5),
            _charmT.at(qu, qv + 0.5),
          ],
          c,
        );
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Colours and paint

class _Colours {
  const _Colours(this.main, this.second, this.metal);
  final int main, second, metal;

  _Colours on(FacetSpec s) {
    final p = s.palette;
    return _Colours(
      p.gearColor(ColorChannel.earring, main),
      p.gearColor(ColorChannel.earring2, second),
      p.gearColor(ColorChannel.earMetal, metal),
    );
  }
}

/// The metal of [color] at [t] (0 shadow .. 1 glint): the Metal Lab's
/// ramp for a plain metal, the same steps in its own colour for a
/// lacquered or anodised one.
int _metal(int color, double t) {
  if (const [_gold, _silver, _gun, _brass].contains(color)) {
    return metalLike(color).shine(t);
  }
  final q = (t.clamp(0.0, 1.0) * 5).round() / 5;
  return q < 0.6
      ? mixColor(mixColor(color, 0xFF200808, 0.68), color, q / 0.6)
      : mixColor(color, mixColor(color, _white, 0.72), (q - 0.6) / 0.4);
}

/// The plain metal strip and the bamboo, in [c]'s metal.
void _paintMetal(Painter p, _Colours c) {
  p.region(_metalT);
  p.fill(_metal(c.metal, 0.5));
  p.rect(0, 0, 16, 1.3, _metal(c.metal, 1));
  p.rect(0, 3, 16, 4, _metal(c.metal, 0.12));
  p.region(_bambooT);
  // A length of cane: round across, a knot at each end.
  p.fill(_metal(c.metal, 0.5));
  p.rect(0, 0, 8, 1.6, _metal(c.metal, 1));
  p.rect(0, 4.4, 8, 6, _metal(c.metal, 0.15));
  for (final x in [0.0, 6.8]) {
    p.rect(x, 0, x + 1.2, 6, _metal(c.metal, 0.9));
  }
  p.rect(1.2, 0, 1.9, 6, _metal(c.metal, 0.05));
  p.rect(6.1, 0, 6.8, 6, _metal(c.metal, 0.05));
}

void _paintCassette(Painter p, _Colours c) {
  p.region(_charmT);
  p.fill(c.main);
  p.rect(0, 0, 16, 1, mixColor(c.main, _white, 0.4));
  p.rect(0, 15, 16, 16, mixColor(c.main, _black, 0.4));
  // The label, with stripes; the window and its two reels.
  p.rect(1.5, 2, 14.5, 10.5, 0xFFF4F0E4);
  p.rect(1.5, 2, 14.5, 3.6, c.second);
  p.rect(1.5, 4.2, 14.5, 5, mixColor(c.second, _white, 0.5));
  p.rect(3, 6, 13, 9.6, 0xFF2A2630);
  p.ellipse(5.5, 7.8, 1.5, 1.5, 0xFFF4F0E4);
  p.ellipse(10.5, 7.8, 1.5, 1.5, 0xFFF4F0E4);
  p.rect(5, 7.4, 6, 8.2, 0xFF2A2630);
  p.rect(10, 7.4, 11, 8.2, 0xFF2A2630);
  // The head's opening.
  p.poly([
    (3.5, 16),
    (4.6, 12),
    (11.4, 12),
    (12.5, 16),
  ], mixColor(c.main, _black, 0.3));
  p.rect(6, 13.6, 7, 14.6, _black);
  p.rect(9, 13.6, 10, 14.6, _black);
}

void _paintCube(Painter p, _Colours c) {
  p.region(_charmT);
  // Four faces' worth of tiles, two by two each, in the cube's plastic
  // (which shows round them: the cube's own colour).
  p.fill(c.main);
  final tiles = [
    c.second,
    0xFFF5E050,
    0xFF48B0E8,
    0xFFF4F0E4,
    0xFFA6E22E,
    0xFFFF8A1E,
  ];
  for (var q = 0; q < 4; q++) {
    final ox = (q % 2) * 8.0, oy = (q ~/ 2) * 8.0;
    for (var t = 0; t < 4; t++) {
      final x = ox + 0.7 + (t % 2) * 3.6, y = oy + 0.7 + (t ~/ 2) * 3.6;
      final col = tiles[(q * 3 + t * (q + 1)) % tiles.length];
      p.rect(x, y, x + 2.6, y + 2.6, col);
      p.rect(x, y, x + 2.6, y + 0.8, mixColor(col, _white, 0.45));
    }
  }
}

void _paintBolt(Painter p, _Colours c) {
  p.region(_charmT);
  // The bolt, with a thick edge on its lower right.
  p.fill(c.second);
  p.poly([
    for (final (x, y) in _bolt) (8 + x * 6.4 - 0.9, 8 - y * 7 - 0.6),
  ], c.main);
  p.line(6.2, 3.4, 4.2, 7, mixColor(c.main, _white, 0.7), width: 1);
}

void _paintSkate(Painter p, _Colours c) {
  p.region(_charmT);
  // The boot (the top eleven rows), then the wheels' row.
  p.rect(0, 0, 16, 10.4, c.main);
  p.rect(9.5, 0, 16, 1.6, c.second);
  p.poly([(0, 6.4), (5.5, 4.8), (8.6, 3.6), (9.6, 5.2), (1, 8)], c.second);
  for (final y in [2.6, 4.2, 5.8]) {
    p.line(7.4, y + 1.2, 10.4, y, mixColor(c.main, _black, 0.45), width: 0.8);
  }
  // A star on the ankle.
  p.poly([
    (12.6, 3.4),
    (13.4, 5.2),
    (15, 5.4),
    (13.8, 6.5),
    (14.2, 8),
  ], c.second);
  p.poly([
    (12.6, 3.4),
    (11.8, 5.2),
    (10.4, 5.4),
    (11.4, 6.5),
    (11, 8),
  ], c.second);
  p.rect(11.2, 5.2, 14, 7, c.second);
  p.rect(0, 9.2, 16, 10.4, mixColor(c.second, _black, 0.5));
  p.rect(0, 10.4, 16, 16, _metal(c.metal, 0.35));
  for (final cx in [4.0, 12.0]) {
    p.ellipse(cx, 13.2, 3.4, 2.9, 0xFFF5D020);
    p.ellipse(cx, 13.2, 1.2, 1.1, _metal(c.metal, 0.9));
  }
}

void _paintPeace(Painter p, _Colours c) {
  p.region(_charmT);
  p.fill(_metal(c.metal, 0.3));
  p.ellipse(8, 8, 8.4, 8.4, c.second);
  p.ellipse(8, 8, 6, 6, c.main);
  p.rect(7.1, 1.5, 8.9, 14.5, c.second);
  p.line(8, 8, 3.7, 12.3, c.second, width: 1.7);
  p.line(8, 8, 12.3, 12.3, c.second, width: 1.7);
  p.line(2.6, 5.4, 5.4, 2.6, mixColor(c.second, _white, 0.6), width: 1);
}

/// Our own critter: a round bug-eyed little frog-bat, all head.
void _paintCritter(Painter p, _Colours c) {
  p.region(_charmT);
  p.fill(mixColor(c.main, _black, 0.4));
  p.ellipse(8, 8.6, 8.2, 7.6, mixColor(c.main, _black, 0.3));
  p.ellipse(7.7, 8.2, 7.2, 6.8, c.main);
  // Big eyes, set wide; a wide mouth; two cheek spots.
  for (final cx in [4.6, 11.4]) {
    p.ellipse(cx, 6.2, 2.7, 2.9, _white);
    p.ellipse(cx + 0.3, 6.6, 1.3, 1.6, _black);
    p.rect(cx - 0.6, 5, cx + 0.2, 5.8, _white);
  }
  p.path([(3.6, 11), (6, 12.6), (10, 12.6), (12.4, 11)], _black, width: 1);
  p.ellipse(2.6, 9.8, 1.1, 0.8, c.second);
  p.ellipse(13.4, 9.8, 1.1, 0.8, c.second);
}

// ---------------------------------------------------------------------------
// The parts

typedef _HangBuild = void Function(_Hang h);

AccessoryPart _part(
  String id,
  String label,
  void Function(Painter p, _Colours c) paint,
  List<(String, _Colours)> ways, {
  _HangBuild? drop,
  double length = 0.1,
  double rate = 2.4,
  _HangBuild? fixed,
  bool second = true,
  bool mainColour = true,
  int triangles = 48,
}) {
  final channels = [
    if (mainColour) ColorChannel.earring,
    if (mainColour && second) ColorChannel.earring2,
    ColorChannel.earMetal,
  ];
  return AccessoryPart(
    id: id,
    slot: PartSlot.ears,
    label: label,
    gear: true,
    build: fixed == null
        ? (b, s) {}
        : (b, s) {
            for (final side in [1.0, -1.0]) {
              fixed(_Hang(b, s, side));
            }
          },
    movers: drop == null
        ? null
        : (s) => [
            for (final side in [1.0, -1.0])
              FacetMover(
                name: 'earring${side > 0 ? 'L' : 'R'}',
                pivot: earLobe(s, side),
                axis: Vector3(0, -1, 0),
                kind: MoverKind.spring,
                rate: rate,
                length: length * s.head.height,
                phase: side > 0 ? 0 : 0.41,
                gear: true,
                build: (b) => drop(_Hang(b, s, side)),
              ),
          ],
    paint: (p, s) {
      final c = ways.first.$2.on(s);
      p.region(Tex.earrings);
      p.fill(_black);
      _paintMetal(p, c);
      paint(p, c);
    },
    channels: channels,
    triangles: triangles,
    colorways: [
      for (final (name, c) in ways)
        Colorway(name, {
          if (mainColour) ColorChannel.earring: c.main,
          if (mainColour && second) ColorChannel.earring2: c.second,
          ColorChannel.earMetal: c.metal,
        }),
    ],
  );
}

void _none(Painter p, _Colours c) {}

const _gold = 0xFFD8A83A, _silver = 0xFFC0C4CC, _gun = 0xFF5A5658;
const _brass = 0xFFB08D57;
const _hotPink = 0xFFFF4FA0, _acid = 0xFFA6E22E, _sky = 0xFF48B0E8;
const _orange = 0xFFFF8A1E, _uv = 0xFF8A3FF0, _lemon = 0xFFF5E050;
const _ink = 0xFF17171B, _bone = 0xFFF4F0E4, _teal = 0xFF18A8A0;
const _red = 0xFFE02A2A, _mint = 0xFF7FE0B8, _lilac = 0xFFC8A8F0;

List<(String, _Colours)> _metals(List<(String, int)> m) => [
  for (final (name, c) in m) (name, _Colours(0, 0, c)),
];

final List<AccessoryPart> earringParts = [
  _part(
    'ear_bamboo_hoop',
    'Bamboo hoops',
    _none,
    _metals(const [
      ('Gold', _gold),
      ('Hot pink lacquer', _hotPink),
      ('Black chrome', 0xFF26262C),
      ('Acid lime', _acid),
      ('Rose gold', 0xFFE0A08C),
      ('Silver', _silver),
    ]),
    drop: (h) => h.ring(0.1, 0.032, 8, _bambooT),
    length: 0.19,
    rate: 1.9,
    mainColour: false,
  ),
  _part(
    'ear_bamboo_triangle',
    'Bamboo triangle hoops',
    _none,
    _metals(const [
      ('Gold', _gold),
      ('Electric blue', 0xFF2A7AF0),
      ('Gunmetal', _gun),
      ('Orange lacquer', _orange),
      ('Lilac', _lilac),
    ]),
    // (Three sides, point down: each side two canes long.)
    drop: (h) => h.ring(0.062, 0.03, 3, _bambooT, dy: -0.045),
    length: 0.19,
    rate: 1.9,
    mainColour: false,
  ),
  _part(
    'ear_big_hoop',
    'Big hoops',
    _none,
    _metals(const [
      ('Silver', _silver),
      ('Gold', _gold),
      ('UV purple', _uv),
      ('Hot pink', _hotPink),
      ('Black chrome', 0xFF26262C),
      ('Teal', _teal),
    ]),
    drop: (h) => h.ring(0.13, 0.022, 10, _metalT),
    length: 0.24,
    rate: 1.7,
    mainColour: false,
  ),
  _part(
    'ear_huggie',
    'Huggie hoops',
    _none,
    _metals(const [
      ('Gold', _gold),
      ('Silver', _silver),
      ('Copper', 0xFFC06A3C),
      ('Acid lime', _acid),
      ('Sky', _sky),
      ('Black chrome', 0xFF26262C),
    ]),
    fixed: (h) => h.ring(0.042, 0.028, 6, _metalT, dy: -0.016),
    mainColour: false,
  ),
  _part(
    'ear_drop_cassette',
    'Cassette earrings',
    _paintCassette,
    const [
      ('Hot pink, sky label', _Colours(_hotPink, _sky, _silver)),
      ('Black, lemon label', _Colours(_ink, _lemon, _silver)),
      ('Mint, orange label', _Colours(_mint, _orange, _gold)),
      ('Clear smoke, UV label', _Colours(0xFF8A8E9C, _uv, _gun)),
      ('Lemon, red label', _Colours(_lemon, _red, _gold)),
    ],
    drop: (h) => h
      ..hook(0.045)
      ..charm(const [(-1, 1), (1, 1), (1, -1), (-1, -1)], 0.1, 0.068, 0.113),
    length: 0.145,
  ),
  _part(
    'ear_drop_cube',
    'Colour cube earrings',
    _paintCube,
    const [
      ('Black cube, red', _Colours(_ink, _red, _silver)),
      ('White cube, hot pink', _Colours(_bone, _hotPink, _gold)),
      ('UV cube, teal', _Colours(0xFF3A1E78, _teal, _silver)),
      ('Lime cube, ink', _Colours(0xFF5A8A10, _ink, _gun)),
    ],
    drop: (h) => h
      ..hook(0.045)
      ..cube(0.055, 0.1),
    length: 0.125,
  ),
  _part(
    'ear_drop_bolt',
    'Lightning bolt earrings',
    _paintBolt,
    const [
      ('Lemon, red edge', _Colours(_lemon, _red, _gold)),
      ('Hot pink, ink edge', _Colours(_hotPink, _ink, _silver)),
      ('Sky, white edge', _Colours(_sky, _bone, _silver)),
      ('Acid lime, UV edge', _Colours(_acid, _uv, _gun)),
      ('White, orange edge', _Colours(_bone, _orange, _gold)),
    ],
    drop: (h) => h
      ..hook(0.04)
      ..charm(_bolt, 0.075, 0.13, 0.17),
    length: 0.215,
  ),
  _part(
    'ear_drop_skate',
    'Roller skate earrings',
    _paintSkate,
    const [
      ('White, sky and star', _Colours(_bone, _sky, _silver)),
      ('Hot pink, lemon', _Colours(_hotPink, _lemon, _gold)),
      ('Black, acid lime', _Colours(_ink, _acid, _silver)),
      ('Lilac, teal', _Colours(_lilac, _teal, _silver)),
      ('Orange, white', _Colours(_orange, _bone, _gold)),
    ],
    drop: (h) => h
      ..hook(0.04)
      // The boot, then its two wheels.
      ..charm(_boot, 0.1, 0.085, 0.125, v1: 0.65)
      ..charm(_round(6), 0.037, 0.034, 0.215, cx: -0.054, u1: 0.5, v0: 0.65)
      ..charm(_round(6), 0.037, 0.034, 0.215, cx: 0.052, u0: 0.5, v0: 0.65),
    length: 0.185,
  ),
  _part(
    'ear_drop_peace',
    'Peace sign earrings',
    _paintPeace,
    const [
      ('Silver on black', _Colours(_ink, _silver, _silver)),
      ('Lemon on UV', _Colours(_uv, _lemon, _gold)),
      ('White on hot pink', _Colours(_hotPink, _bone, _silver)),
      ('Ink on acid lime', _Colours(_acid, _ink, _gun)),
      ('Orange on teal', _Colours(_teal, _orange, _gold)),
    ],
    drop: (h) => h
      ..hook(0.04)
      ..charm(_round(8), 0.08, 0.08, 0.12, mirror: false),
    length: 0.145,
  ),
  _part('ear_critter_stud', 'Critter studs', _paintCritter, const [
    ('Leaf green', _Colours(0xFF5AC040, _hotPink, _gold)),
    ('Grape', _Colours(_uv, _lemon, _silver)),
    ('Sky', _Colours(_sky, _orange, _silver)),
    ('Peach', _Colours(0xFFFFA070, _red, _gold)),
    ('Ghost white', _Colours(_bone, _sky, _gun)),
  ], fixed: (h) => h.charm(_round(8), 0.058, 0.055, 0.016, mirror: false)),
  _part(
    'ear_cuff',
    'Ear cuffs',
    _none,
    _metals(const [
      ('Silver', _silver),
      ('Gold', _gold),
      ('Black chrome', 0xFF26262C),
      ('Hot pink', _hotPink),
      ('Electric blue', 0xFF2A7AF0),
    ]),
    fixed: _cuff,
    mainColour: false,
  ),
];

/// Two bands clipped round the rim of the ear, high on it.
void _cuff(_Hang h) {
  final s = h.s, hh = h.hh, side = h.side;
  final k = s.head.ears ? s.head.earSize : 1.0;
  for (final (dy, tall) in [(0.075, 0.042), (0.02, 0.026)]) {
    final c = Vector3(
      side * (headOutline(s, 0.46).$1 + (s.head.ears ? 0.036 * k : 0.006) * hh),
      s.chinY + (0.44 + dy * k) * hh,
      s.headZ - (s.head.ears ? 0.085 * k : 0.02) * hh,
    );
    // Seen from the side and from behind: a band on each.
    for (final (u, n) in [
      (Vector3(0, 0, 1), Vector3(side, 0, 0)),
      (Vector3(side, 0, 0), Vector3(0, 0, -1)),
    ]) {
      final m = c + n * (0.012 * hh);
      final w = u * (0.03 * hh), t = Vector3(0, tall * hh / 2, 0);
      h.b.polyFacing(
        [
          h.b.vert(m - w + t, _wt),
          h.b.vert(m + w + t, _wt),
          h.b.vert(m + w - t, _wt),
          h.b.vert(m - w - t, _wt),
        ],
        [
          _metalT.at(0.3, 0),
          _metalT.at(0.7, 0),
          _metalT.at(0.7, 1),
          _metalT.at(0.3, 1),
        ],
        c,
      );
    }
  }
}
