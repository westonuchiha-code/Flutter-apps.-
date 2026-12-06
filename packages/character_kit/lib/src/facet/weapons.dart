/// Weapons for the base set's people, in the bold shapes of a late-90s
/// console RPG: swords held in the right fist (build the figure with
/// `FacetModel.holding(right: true)`) and shields strapped to the left
/// fore arm. Each is one small flat-shaded mesh on a little page: its
/// colourway's colours in columns, and beside them a painted face (a
/// shield's field, a paddle's carving) laid over it, its light baked into
/// the facets like the figures'.
///
/// The registry: [weaponTypes] holds every design (a [WeaponKind], an id
/// and its colourways); a [WeaponDesign] names one by id and colourway.
/// The first four ids (shortSword, longSword, roundShield, kiteShield)
/// are those of the first saves and stay valid.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'body.dart' show fistGrip;
import 'character.dart';
import 'painter.dart' show mixColor;
import 'spec.dart';

part 'weapons_colours.dart';
part 'weapons_mesh.dart';
part 'weapons_shields.dart';
part 'weapons_swords.dart';

/// Where a weapon goes on the figure.
enum WeaponCarry { rightHand, leftForearm }

/// What a weapon is: a sword (held in the fist) or a shield (on the fore
/// arm). (A club like the glass paddle is held as a sword.)
enum WeaponKind { sword, shield }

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

/// One design: its id (saved in files: never change one), name, where it
/// is carried and its colourways. [settles]: a tall shield, which hangs
/// point down and turns less out to the side (it would lean).
class WeaponType {
  const WeaponType(
    this.id,
    this.label,
    this.carry,
    this.colourways, {
    this.settles = false,
  });
  final String id, label;
  final WeaponCarry carry;
  final bool settles;

  /// The first is the default.
  final List<WeaponColors> colourways;

  WeaponKind get kind =>
      carry == WeaponCarry.rightHand ? WeaponKind.sword : WeaponKind.shield;

  WeaponColors colourway(String? id) =>
      colourways.firstWhere((c) => c.id == id, orElse: () => colourways.first);
}

/// Every design: the swords, then the shields.
const weaponTypes = <WeaponType>[
  ..._classicSwords,
  ..._swordDesigns,
  ..._classicShields,
  ..._shieldDesigns,
];

WeaponType? weaponType(String? id) {
  for (final t in weaponTypes) {
    if (t.id == id) return t;
  }
  return null;
}

/// The designs of one kind, in the registry's order.
List<WeaponType> weaponTypesOf(WeaponKind kind) => [
  for (final t in weaponTypes)
    if (t.kind == kind) t,
];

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

  /// The page ([pageW] x [pageH], ARGB): the colours in columns on the
  /// left, the painted face on the right.
  final Uint32List page;
  static const pageW = 96, pageH = 64;

  int get triangleCount => mesh.indices.length ~/ 3;
}

/// Null for a type that does not exist.
WeaponModel? buildWeaponModel(WeaponDesign d) {
  final type = weaponType(d.type);
  if (type == null) return null;
  final colors = type.colourway(d.colourway);
  final make = _makers[type.id];
  if (make == null) return null;
  final b = _Builder();
  final paint = make(b);
  return WeaponModel._(type, colors, b.build(), _page(colors, paint));
}

/// What builds each design: it adds the mesh to the builder and gives
/// back the painter of its face (null: none).
const _makers = <String, _Paint? Function(_Builder)>{
  'shortSword': _shortSword,
  'longSword': _longSword,
  'twinFang': _twinFang,
  'knuckleCleaver': _knuckleCleaver,
  'katana': _katana,
  'kopis': _kopis,
  'kampilan': _kampilan,
  'basketBlade': _basketBlade,
  'hookBlade': _hookBlade,
  'crescentSabre': _crescentSabre,
  'glassPaddle': _glassPaddle,
  'sevenBranch': _sevenBranch,
  'roundShield': _roundShield,
  'kiteShield': _kiteShield,
  'mosaicRound': _mosaicRound,
  'bossedRound': _bossedRound,
  'gunShield': _gunShield,
  'crossHeater': _crossHeater,
  'spokeBuckler': _spokeBuckler,
  'towerShield': _towerShield,
  'chevronDome': _chevronDome,
  'hideOval': _hideOval,
  'coilDome': _coilDome,
  'wingTarge': _wingTarge,
  'tourneyShield': _tourneyShield,
  'pavise': _pavise,
  'beastFace': _beastFace,
};

/// A weapon in a scene: [node] goes on a figure with [attachWeapon] (or
/// anywhere, to show it alone).
class Weapon {
  Weapon._(this.model, this.node, this._page);
  final WeaponModel model;
  final Node node;
  final ui.Image _page;
  Node? _host;
  FacetCharacter? _on;
  Vector3 _rest = Vector3.zero();
  double _roll = 0, _turn = 0;

  /// Takes it off the figure it is on.
  void detach() {
    _host?.children.remove(node);
    _host = null;
    _on?.posed.remove(_settle);
    _on = null;
  }

  /// A shield turns round the fore arm (as the arm rolls) so its face
  /// looks out to the front and side, where it can be seen: out at the
  /// side with the arm down, to the front with the fore arm raised
  /// across. It also turns on its strap (about its face's normal) so it
  /// stays the right way up: a tall one's point hangs down.
  void _settle(Map<Node, Matrix4> worlds) {
    final w = worlds[_host];
    final at = worlds[_on?.root];
    if (w == null) return;
    final r = w.getRotation().transposed();
    // The way the figure faces and its left, in the fore arm's axes.
    final body = at?.getRotation();
    Vector3 axis(Vector3 v) => r.transform(body?.transform(v) ?? v);
    final front = axis(Vector3(0, 0, 1)), left = axis(Vector3(1, 0, 0));
    // (A tall one looks out less to the side: it would lean.)
    final want = front * 0.8 + left * (model.type.settles ? 0.3 : 0.6);
    // (Round the fore arm, y: the face's normal is (cos a, 0, -sin a).)
    if (want.x * want.x + want.z * want.z > 0.05) {
      _roll = math.atan2(-want.z, want.x);
    }
    final roll = Quaternion.axisAngle(Vector3(0, 1, 0), _roll);
    node.position = roll.rotated(_rest);
    // World up in the rolled shield's axes: it turns on its strap to
    // that (a painted face the right way up; a point hanging down).
    final up = roll.asRotationMatrix().transposed().transform(
      r.transform(Vector3(0, 1, 0)),
    );
    if (up.y * up.y + up.z * up.z > 0.04) _turn = math.atan2(up.z, up.y);
    node.rotation = roll * Quaternion.axisAngle(Vector3(1, 0, 0), _turn);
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
/// `FacetModel.holding(right: true)`), a shield on the left fore arm,
/// turned to each pose as [c] animates.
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
  if (w.model.type.carry == WeaponCarry.leftForearm) {
    w._rest = w.node.position.clone();
    w._roll = 0;
    w._turn = 0;
    w._on = c;
    c.posed.add(w._settle);
  }
}
