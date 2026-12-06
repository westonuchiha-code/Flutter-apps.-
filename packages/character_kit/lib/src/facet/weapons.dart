/// Weapons for the base set's people, in the bold shapes of a late-90s
/// console RPG: a short sword and a long sword held in the right fist
/// (build the figure with `FacetModel.holding(right: true)`), a round
/// shield and a kite shield strapped to the left fore arm. Each is one
/// small flat-shaded mesh on a tiny page of its colourway's five colours,
/// its light baked into the facets like the figures'.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'body.dart' show fistGrip;
import 'character.dart';
import 'painter.dart' show mixColor;
import 'spec.dart';

/// Where a weapon goes on the figure.
enum WeaponCarry { rightHand, leftForearm }

/// One colourway: [main] and [second] are the blade's edge and core, or
/// a shield's two fields; [metal] the guard, pommel, rim and boss; [wrap]
/// the grip or the arm strap; [gem] the jewel.
class WeaponColors {
  const WeaponColors(
    this.id,
    this.label, {
    required this.main,
    required this.second,
    required this.metal,
    required this.wrap,
    required this.gem,
  });
  final String id, label;
  final int main, second, metal, wrap, gem;
}

class WeaponType {
  const WeaponType(this.id, this.label, this.carry, this.colourways);
  final String id, label;
  final WeaponCarry carry;

  /// The first is the default.
  final List<WeaponColors> colourways;

  WeaponColors colourway(String? id) =>
      colourways.firstWhere((c) => c.id == id, orElse: () => colourways.first);
}

const weaponTypes = <WeaponType>[
  WeaponType('shortSword', 'Short sword', WeaponCarry.rightHand, [
    WeaponColors(
      'steel',
      'Steel',
      main: 0xFFE6ECF2,
      second: 0xFF8FB4D8,
      metal: 0xFFE2B33C,
      wrap: 0xFF8A3B2E,
      gem: 0xFFE0324A,
    ),
    WeaponColors(
      'ember',
      'Ember',
      main: 0xFFFFE9B8,
      second: 0xFFF2702A,
      metal: 0xFF3A3640,
      wrap: 0xFF1F8C8A,
      gem: 0xFF4FE3F0,
    ),
    WeaponColors(
      'jade',
      'Jade',
      main: 0xFFBDF2D2,
      second: 0xFF1F8F64,
      metal: 0xFFC97A45,
      wrap: 0xFF5B3A8C,
      gem: 0xFFFF7FB6,
    ),
    WeaponColors(
      'candy',
      'Candy',
      main: 0xFFFFF4FA,
      second: 0xFFFF6FA8,
      metal: 0xFFB9A2F0,
      wrap: 0xFFF6CF3A,
      gem: 0xFF2FD6C2,
    ),
  ]),
  WeaponType('longSword', 'Long sword', WeaponCarry.rightHand, [
    WeaponColors(
      'knight',
      'Knight',
      main: 0xFFEEF2F6,
      second: 0xFF3D5C9E,
      metal: 0xFFE9BE4A,
      wrap: 0xFF7A2440,
      gem: 0xFF2FCF7A,
    ),
    WeaponColors(
      'dusk',
      'Dusk',
      main: 0xFFE4D8FF,
      second: 0xFF7446C8,
      metal: 0xFFC9CED8,
      wrap: 0xFFE8742C,
      gem: 0xFFFFE04A,
    ),
    WeaponColors(
      'sunforge',
      'Sunforge',
      main: 0xFFFFD75A,
      second: 0xFFC8283C,
      metal: 0xFF9A6A36,
      wrap: 0xFF26222C,
      gem: 0xFF3FA0FF,
    ),
    WeaponColors(
      'glacier',
      'Glacier',
      main: 0xFFF4FCFF,
      second: 0xFF3CC4E8,
      metal: 0xFFF0F0F4,
      wrap: 0xFF24336E,
      gem: 0xFFF03CA8,
    ),
  ]),
  WeaponType('roundShield', 'Round shield', WeaponCarry.leftForearm, [
    WeaponColors(
      'crest',
      'Crest',
      main: 0xFFD2343E,
      second: 0xFFF6EBD2,
      metal: 0xFFB9C2CE,
      wrap: 0xFF6A4630,
      gem: 0xFFF0C040,
    ),
    WeaponColors(
      'lagoon',
      'Lagoon',
      main: 0xFF18A7A0,
      second: 0xFFF7D94A,
      metal: 0xFFC97A45,
      wrap: 0xFF3A2A4E,
      gem: 0xFFFF6B5E,
    ),
    WeaponColors(
      'plum',
      'Plum',
      main: 0xFF6B3AA8,
      second: 0xFF9CF0C8,
      metal: 0xFFE9BE4A,
      wrap: 0xFF2C2A3A,
      gem: 0xFFFF7FB6,
    ),
    WeaponColors(
      'hornet',
      'Hornet',
      main: 0xFF26242C,
      second: 0xFFFFB321,
      metal: 0xFFF2F0EA,
      wrap: 0xFF7A2A2A,
      gem: 0xFFE8323C,
    ),
  ]),
  WeaponType('kiteShield', 'Kite shield', WeaponCarry.leftForearm, [
    WeaponColors(
      'royal',
      'Royal',
      main: 0xFF2E56C2,
      second: 0xFFF2F4F8,
      metal: 0xFFE9BE4A,
      wrap: 0xFF5A3A2A,
      gem: 0xFFE0324A,
    ),
    WeaponColors(
      'wildfire',
      'Wildfire',
      main: 0xFFF2702A,
      second: 0xFF34323C,
      metal: 0xFFEADFC8,
      wrap: 0xFF34323C,
      gem: 0xFF2FD6C2,
    ),
    WeaponColors(
      'orchid',
      'Orchid',
      main: 0xFFD83C9C,
      second: 0xFF27306E,
      metal: 0xFFC9CED8,
      wrap: 0xFF27306E,
      gem: 0xFFB6F03C,
    ),
    WeaponColors(
      'moss',
      'Moss',
      main: 0xFF4E9A46,
      second: 0xFFE2B33C,
      metal: 0xFF6E5236,
      wrap: 0xFF2E2A22,
      gem: 0xFFA06CF0,
    ),
  ]),
];

WeaponType? weaponType(String? id) {
  for (final t in weaponTypes) {
    if (t.id == id) return t;
  }
  return null;
}

/// A weapon as saved: its type and colourway ids, and the name it was
/// saved under (empty: one of the built-ins). Kind [kind] in the Asset
/// Locker; a character carries its weapons in its own file.
class WeaponDesign {
  const WeaponDesign(this.type, [this.colourway = '', this.name = '']);
  final String type, colourway, name;

  static const kind = 'weapon';

  WeaponType? get weaponTypeOf => weaponType(type);

  /// Where it is carried (null: an unknown type).
  WeaponCarry? get carry => weaponTypeOf?.carry;

  /// Its name, or its type's and colourway's for a built-in.
  String get label {
    if (name.isNotEmpty) return name;
    final t = weaponTypeOf;
    if (t == null) return type;
    return '${t.colourway(colourway).label} ${t.label.toLowerCase()}';
  }

  WeaponDesign copyWith({String? type, String? colourway, String? name}) =>
      WeaponDesign(
        type ?? this.type,
        colourway ?? this.colourway,
        name ?? this.name,
      );

  Map<String, Object?> toJson() => {
    'kind': kind,
    'type': type,
    'colourway': colourway,
    if (name.isNotEmpty) 'name': name,
  };

  /// Reads [toJson]'s map (null: not a weapon this kit knows).
  static WeaponDesign? fromJson(Object? j) {
    if (j is! Map) return null;
    if (j['kind'] != null && j['kind'] != kind) return null;
    final t = j['type'];
    if (t is! String || weaponType(t) == null) return null;
    final c = j['colourway'], n = j['name'];
    return WeaponDesign(t, c is String ? c : '', n is String ? n : '');
  }

  @override
  bool operator ==(Object other) =>
      other is WeaponDesign &&
      other.type == type &&
      other.colourway == colourway &&
      other.name == name;

  @override
  int get hashCode => Object.hash(type, colourway, name);
}

/// A built weapon: plain data (make it off the UI thread), drawn through
/// [instantiateWeapon]. Sizes are for a figure with Juno's hands;
/// [attachWeapon] scales it to the figure that carries it.
class WeaponModel {
  WeaponModel._(this.type, this.colors, this.mesh, this.page);
  final WeaponType type;
  final WeaponColors colors;
  final Mesh mesh;

  /// The colour page ([pageW] x [pageH], ARGB).
  final Uint32List page;
  static const pageW = 32, pageH = 16;

  int get triangleCount => mesh.indices.length ~/ 3;
}

/// Null for a type that does not exist.
WeaponModel? buildWeaponModel(WeaponDesign d) {
  final type = weaponType(d.type);
  if (type == null) return null;
  final colors = type.colourway(d.colourway);
  final b = _Builder();
  switch (type.id) {
    case 'shortSword':
      _sword(
        b,
        back: 0.07,
        wing: 0.1,
        blade: const [
          (0.0, 0.036),
          (0.07, 0.031),
          (0.31, 0.054),
          (0.43, 0.04),
          (0.52, 0.0),
        ],
      );
    case 'longSword':
      _sword(
        b,
        back: 0.18,
        wing: 0.15,
        blade: const [
          (0.0, 0.046),
          (0.1, 0.037),
          (0.7, 0.032),
          (0.86, 0.027),
          (0.98, 0.0),
        ],
      );
    case 'roundShield':
      _roundShield(b);
    default:
      _kiteShield(b);
  }
  return WeaponModel._(type, colors, b.build(), _page(colors));
}

// Page slots (columns of four texels, lighter at the top).
const _main = 0, _second = 1, _metal = 2, _wrap = 3, _gem = 4, _dark = 5;

Uint32List _page(WeaponColors c) {
  const w = WeaponModel.pageW, h = WeaponModel.pageH;
  final slots = [
    c.main,
    c.second,
    c.metal,
    c.wrap,
    c.gem,
    mixColor(c.wrap, 0xFF101014, 0.55),
    0xFFFFFFFF,
    0xFF101014,
  ];
  final out = Uint32List(w * h);
  for (var y = 0; y < h; y++) {
    final t = y / (h - 1);
    for (var x = 0; x < w; x++) {
      final base = slots[x ~/ 4];
      out[y * w + x] = t < 0.5
          ? mixColor(base, 0xFFFFFFFF, (0.5 - t) * 0.7)
          : mixColor(base, 0xFF14101E, (t - 0.5) * 0.7);
    }
  }
  return out;
}

final _light = Vector3(-0.28, 0.7, 0.66).normalized();

class _Builder {
  final _p = <double>[], _n = <double>[], _uv = <double>[];
  final _c = <int>[], _i = <int>[];

  /// A flat face of colour [slot] facing away from [inside]; [tone] 0
  /// (light) to 1 (dark) picks the row of the page.
  void face(
    List<Vector3> pts,
    int slot, {
    required Vector3 inside,
    double tone = 0.5,
  }) {
    final p = <Vector3>[];
    for (final v in pts) {
      if (p.isEmpty ||
          ((v - p.last).length2 > 1e-12 && (v - p.first).length2 > 1e-12)) {
        p.add(v);
      }
    }
    if (p.length < 3) return;
    final n = Vector3.zero(), mid = Vector3.zero();
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      n.x += (a.y - b.y) * (a.z + b.z);
      n.y += (a.z - b.z) * (a.x + b.x);
      n.z += (a.x - b.x) * (a.y + b.y);
      mid.add(a);
    }
    if (n.length < 1e-9) return;
    n.normalize();
    mid.scale(1 / p.length);
    var order = [for (var i = 0; i < p.length; i++) i];
    if (n.dot(mid - inside) < 0) {
      n.negate();
      order = order.reversed.toList();
    }
    final first = _p.length ~/ 3;
    final shade = ((0.78 + 0.22 * n.dot(_light)).clamp(0.6, 1.0) * 255).round();
    final u = (slot * 4 + 2) / WeaponModel.pageW;
    final v =
        (0.5 + tone.clamp(0.0, 1.0) * (WeaponModel.pageH - 1)) /
        WeaponModel.pageH;
    for (final i in order) {
      _p.addAll([p[i].x, p[i].y, p[i].z]);
      _n.addAll([n.x, n.y, n.z]);
      _uv.addAll([u, v]);
      _c.add(0xFF000000 | (shade << 16) | (shade << 8) | shade);
    }
    for (var k = 1; k + 1 < p.length; k++) {
      _i.addAll([first, first + k, first + k + 1]);
    }
  }

  /// A convex outline [poly] pushed from [lo] to [hi]; [at] places a
  /// point of the outline at a depth.
  void prism(
    List<(double, double)> poly,
    double lo,
    double hi,
    Vector3 Function(double a, double b, double d) at,
    int slot, {
    double tone = 0.5,
    bool capLo = true,
    bool capHi = true,
  }) {
    var ca = 0.0, cb = 0.0;
    for (final (a, b) in poly) {
      ca += a / poly.length;
      cb += b / poly.length;
    }
    final inside = at(ca, cb, (lo + hi) / 2);
    for (var k = 0; k < poly.length; k++) {
      final (a0, b0) = poly[k];
      final (a1, b1) = poly[(k + 1) % poly.length];
      face(
        [at(a0, b0, hi), at(a1, b1, hi), at(a1, b1, lo), at(a0, b0, lo)],
        slot,
        inside: inside,
        tone: tone,
      );
    }
    if (capLo) {
      face(
        [for (final (a, b) in poly) at(a, b, lo)],
        slot,
        inside: inside,
        tone: tone,
      );
    }
    if (capHi) {
      face(
        [for (final (a, b) in poly) at(a, b, hi)],
        slot,
        inside: inside,
        tone: tone,
      );
    }
  }

  /// Two pyramids base to base round [c]: tips at c +- [tip], the ring
  /// through c +- [u] and c +- [v].
  void jewel(Vector3 c, Vector3 tip, Vector3 u, Vector3 v, int slot) {
    final ring = [c + u, c + v, c - u, c - v];
    for (var k = 0; k < 4; k++) {
      final a = ring[k], b = ring[(k + 1) % 4];
      face([a, b, c + tip], slot, inside: c, tone: k.isEven ? 0.1 : 0.45);
      face([a, b, c - tip], slot, inside: c, tone: k.isEven ? 0.55 : 0.9);
    }
  }

  Mesh build() => Mesh(
    positions: Float32List.fromList(_p),
    normals: Float32List.fromList(_n),
    uvs: Float32List.fromList(_uv),
    indices: Uint32List.fromList(_i),
    colors: Uint32List.fromList(_c),
  );
}

/// A sword, its grip along z through the origin (the middle of the fist),
/// the blade to +z, its edges up and down. [back]: how far the grip runs
/// behind the fist; [wing]: the guard's half width; [blade]: (distance
/// from the guard, half width) down its length, ending in the point.
void _sword(
  _Builder b, {
  required double back,
  required double wing,
  required List<(double, double)> blade,
}) {
  const guardZ = 0.066;
  Vector3 yz(double y, double z, double x) => Vector3(x, y, z);
  // Grip: six sides, a little thicker to the guard, a band at its end.
  const sides = 6;
  List<(double, double)> ring(double r) => [
    for (var k = 0; k < sides; k++)
      (
        r * math.cos(k * 2 * math.pi / sides),
        r * 1.15 * math.sin(k * 2 * math.pi / sides),
      ),
  ];
  Vector3 xy(double x, double y, double z) => Vector3(x, y, z);
  b.prism(ring(0.0165), -back, guardZ, xy, _wrap, capLo: false, capHi: false);
  b.prism(ring(0.021), -back - 0.012, -back + 0.006, xy, _metal, tone: 0.7);
  // Pommel: a cut stone of metal.
  b.jewel(
    Vector3(0, 0, -back - 0.036),
    Vector3(0, 0, 0.032),
    Vector3(0.024, 0, 0),
    Vector3(0, 0.032, 0),
    _metal,
  );
  // Guard: two swept wings, their tips towards the blade.
  for (final s in [1.0, -1.0]) {
    b.prism(
      [
        (0, guardZ - 0.004),
        (s * wing * 0.8, guardZ + 0.008),
        (s * wing, guardZ + 0.05),
        (s * wing * 0.55, guardZ + 0.032),
        (0, guardZ + 0.036),
      ],
      -0.017,
      0.017,
      yz,
      _metal,
      tone: s > 0 ? 0.3 : 0.6,
    );
  }
  b.jewel(
    Vector3(0, 0, guardZ + 0.016),
    Vector3(0.03, 0, 0),
    Vector3(0, 0.018, 0),
    Vector3(0, 0, 0.018),
    _gem,
  );
  // Blade: a flat coloured core between two bright bevels.
  const t = 0.0075;
  final z0 = guardZ + 0.03;
  List<Vector3> section((double, double) s) {
    final (d, w) = s;
    final z = z0 + d, cw = w * 0.42, th = w == 0 ? 0.0 : t;
    return [
      Vector3(0, w, z),
      Vector3(th, cw, z),
      Vector3(th, -cw, z),
      Vector3(0, -w, z),
      Vector3(-th, -cw, z),
      Vector3(-th, cw, z),
    ];
  }

  for (var j = 0; j + 1 < blade.length; j++) {
    final a = section(blade[j]), c = section(blade[j + 1]);
    final inside = Vector3(0, 0, z0 + (blade[j].$1 + blade[j + 1].$1) / 2);
    for (var k = 0; k < 6; k++) {
      final n = (k + 1) % 6;
      final core = k == 1 || k == 4;
      b.face(
        [a[k], a[n], c[n], c[k]],
        core ? _second : _main,
        inside: inside,
        tone: core
            ? 0.25 + 0.5 * j / blade.length
            : (k == 0 || k == 5 ? 0.2 : 0.62),
      );
    }
  }
}

/// The bracer a shield is strapped on by: a band round the fore arm,
/// which runs down y through (-[_armR], 0, 0).
const _armR = 0.046;
void _strap(_Builder b, double y) {
  b.prism(
    [
      (-_armR * 2.05, -_armR * 1.08),
      (0.004, -_armR * 1.08),
      (0.004, _armR * 1.08),
      (-_armR * 2.05, _armR * 1.08),
    ],
    y - 0.03,
    y + 0.03,
    (x, z, d) => Vector3(x, d, z),
    _wrap,
    capLo: false,
    capHi: false,
  );
}

/// A domed round shield facing +x, its back at x = 0: a metal rim, a
/// pinwheel of the two fields, a boss with a jewel cap.
void _roundShield(_Builder b) {
  const n = 10, cy = -0.03;
  Vector3 at(int k, double r, double x) {
    final a = (k + 0.5) * 2 * math.pi / n;
    return Vector3(x, cy + r * math.cos(a), r * math.sin(a));
  }

  final inside = Vector3(0.02, cy, 0);
  const rings = [
    (0.215, 0.004),
    (0.215, 0.022),
    (0.183, 0.034),
    (0.078, 0.056),
    (0.052, 0.088),
    (0.0, 0.104),
  ];
  for (var k = 0; k < n; k++) {
    for (var j = 0; j + 1 < rings.length; j++) {
      final (r0, x0) = rings[j];
      final (r1, x1) = rings[j + 1];
      final (slot, tone) = switch (j) {
        0 => (_metal, 0.75),
        1 => (_metal, 0.3),
        2 => (k.isEven ? _main : _second, 0.5),
        3 => (_metal, 0.55),
        _ => (_gem, 0.3),
      };
      b.face(
        [at(k, r0, x0), at(k + 1, r0, x0), at(k + 1, r1, x1), at(k, r1, x1)],
        slot,
        inside: inside,
        tone: tone,
      );
    }
  }
  b.face(
    [for (var k = 0; k < n; k++) at(k, 0.215, 0.004)],
    _dark,
    inside: inside,
  );
  _strap(b, 0);
}

/// A tall kite shield facing +x: a metal rim, the two fields in
/// quarters rising to a middle ridge, a cut jewel on it.
void _kiteShield(_Builder b) {
  const cy = -0.1;
  const outline = [
    (-0.17, 0.3),
    (0.0, 0.335),
    (0.17, 0.3),
    (0.195, 0.05),
    (0.125, -0.23),
    (0.0, -0.43),
    (-0.125, -0.23),
    (-0.195, 0.05),
  ];
  Vector3 at(int k, double scale, double x) {
    final (z, y) = outline[k % outline.length];
    return Vector3(x, cy + y * scale - 0.02 * (1 - scale), z * scale);
  }

  final inside = Vector3(0.02, cy, 0);
  final top = Vector3(0.074, cy - 0.01, 0);
  for (var k = 0; k < outline.length; k++) {
    b.face(
      [
        at(k, 1, 0.004),
        at(k + 1, 1, 0.004),
        at(k + 1, 1, 0.02),
        at(k, 1, 0.02),
      ],
      _metal,
      inside: inside,
      tone: 0.75,
    );
    b.face(
      [
        at(k, 1, 0.02),
        at(k + 1, 1, 0.02),
        at(k + 1, 0.84, 0.032),
        at(k, 0.84, 0.032),
      ],
      _metal,
      inside: inside,
      tone: 0.3,
    );
    final (z0, y0) = outline[k];
    final (z1, y1) = outline[(k + 1) % outline.length];
    final quarter = (z0 + z1) * (y0 + y1 + 0.1) > 0;
    b.face(
      [at(k, 0.84, 0.032), at(k + 1, 0.84, 0.032), top],
      quarter ? _second : _main,
      inside: inside,
      tone: y0 + y1 > 0 ? 0.35 : 0.6,
    );
  }
  b.face(
    [for (var k = 0; k < outline.length; k++) at(k, 1, 0.004)],
    _dark,
    inside: inside,
  );
  b.jewel(
    top + Vector3(-0.012, 0, 0),
    Vector3(0.034, 0, 0),
    Vector3(0, 0.07, 0),
    Vector3(0, 0, 0.045),
    _gem,
  );
  _strap(b, 0);
}

/// A weapon in a scene: [node] goes on a figure with [attachWeapon] (or
/// anywhere, to show it alone).
class Weapon {
  Weapon._(this.model, this.node, this._page);
  final WeaponModel model;
  final Node node;
  final ui.Image _page;
  Node? _host;
  FacetCharacter? _on;
  double _turn = 0;

  /// Takes it off the figure it is on.
  void detach() {
    _host?.children.remove(node);
    _host = null;
    _on?.posed.remove(_hang);
    _on = null;
  }

  /// A long shield turns on its arm strap (about its face's normal) so
  /// its point hangs down however the fore arm lies: down the side with
  /// the arm down, over head and body with the fore arm raised across.
  void _hang(Map<Node, Matrix4> worlds) {
    final w = worlds[_host];
    if (w == null) return;
    // World up in the fore arm's own axes.
    final up = w.getRotation().transposed().transform(Vector3(0, 1, 0));
    if (up.y * up.y + up.z * up.z > 0.04) _turn = math.atan2(up.z, up.y);
    node.rotation = Quaternion.axisAngle(Vector3(1, 0, 0), _turn);
  }

  void dispose() {
    detach();
    releaseImage(_page);
  }
}

Future<Weapon> instantiateWeapon(WeaponModel model) async {
  final page = await imageFromArgb(
    model.page,
    WeaponModel.pageW,
    WeaponModel.pageH,
  );
  return Weapon._(
    model,
    Node(
      name: 'weapon ${model.type.id}',
      mesh: model.mesh,
      material: Surface(texture: page, lit: false, name: 'weapon'),
      // (A shield lies on the arm: it must not sink into it in the sort.)
      depthBias: model.type.carry == WeaponCarry.leftForearm ? 0.03 : 0,
    ),
    page,
  );
}

/// How much bigger or smaller [s]'s weapons are than Juno's (by hand).
double weaponScale(FacetSpec s) => (s.handW / 0.105).clamp(0.7, 1.2);

/// Puts [w] on [c]: a sword in the right fist (the figure built with
/// `FacetModel.holding(right: true)`), a shield on the left fore arm.
void attachWeapon(FacetCharacter c, Weapon w) {
  w.detach();
  final s = c.model.spec;
  final k = weaponScale(s);
  final String joint;
  switch (w.model.type.carry) {
    case WeaponCarry.rightHand:
      joint = 'handR';
      w.node.position = fistGrip(s, -1) - c.model.bindJoints[joint]!;
    case WeaponCarry.leftForearm:
      joint = 'lowerArmL';
      w.node.position = Vector3(_armR * k, -s.foreArm * 0.5, 0);
  }
  w.node.scale = Vector3.all(k);
  final host = c.joints[joint]!;
  host.children.add(w.node);
  w._host = host;
  w.node.rotation = Quaternion.identity();
  if (w.model.type.id == 'kiteShield') {
    w._on = c;
    c.posed.add(w._hang);
  }
}
