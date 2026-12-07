/// Weapons for the base set's people, in the bold shapes of a late-90s
/// console RPG: swords held in the right fist (build the figure with
/// `FacetModel.holding(right: true)`) and shields strapped to the left
/// fore arm. Each is one small flat-shaded mesh on a little page: its
/// colourway's colours in columns, and beside them a painted face (a
/// shield's field, a paddle's carving) laid over it, its light baked into
/// the facets like the figures'.
///
/// Every weapon is made of parts (weapons_parts.dart): a sword of a
/// blade, a guard, a grip and a pommel; a shield of a shape, a face, a
/// rim, a boss and extras. Any part fits with any other of its kind, and
/// each has options (a blade's length, a paddle's teeth, a material).
///
/// The registry: [weaponTypes] holds every design (a [WeaponKind], an id,
/// its colourways and the parts it is made of); a [WeaponDesign] names
/// one by id and colourway, and the parts and options changed from it.
/// The first four ids (shortSword, longSword, roundShield, kiteShield)
/// are those of the first saves and stay valid; a save without parts is
/// the design as it was made.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'body.dart' show fistGrip;
import 'character.dart';
import 'clear.dart';
import 'painter.dart' show mixColor;
import 'spec.dart';

part 'weapons_colours.dart';
part 'weapons_mesh.dart';
part 'weapons_parts.dart';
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

/// A weapon as saved: its type (the design it started from, whose
/// colourways it wears) and colourway ids, the name it was saved under
/// (empty: one of the built-ins), and the parts and options changed from
/// that design's ([parts]: slot name to part id, the extras a list of
/// ids joined by commas; [options]: "slot.option" to its value). A file
/// without parts is the design as it was made. Kind [kind] in the Asset
/// Locker; a character carries its weapons in its own file.
class WeaponDesign {
  const WeaponDesign(
    this.type, [
    this.colourway = '',
    this.name = '',
    this.parts = const {},
    this.options = const {},
  ]);
  final String type, colourway, name;
  final Map<String, String> parts;
  final Map<String, double> options;

  static const kind = 'weapon';

  WeaponType? get weaponTypeOf => weaponType(type);

  /// Where it is carried (null: an unknown type).
  WeaponCarry? get carry => weaponTypeOf?.carry;

  /// Whether a part or an option differs from its type's.
  bool get custom => parts.isNotEmpty || options.isNotEmpty;

  /// Its name, or its type's and colourway's for a built-in.
  String get label {
    if (name.isNotEmpty) return name;
    final t = weaponTypeOf;
    if (t == null) return type;
    final base = '${t.colourway(colourway).label} ${t.label.toLowerCase()}';
    return custom ? '$base (remade)' : base;
  }

  /// The part at [slot] (its type's unless chosen; extras: [extrasOf]).
  WeaponPart? partAt(WeaponSlot slot) =>
      weaponPart(slot, parts[slot.name] ?? _preset(type)?.parts[slot.name]);

  /// The extras on a shield, in the registry's order.
  List<WeaponPart> get extras {
    final ids =
        (parts[WeaponSlot.extras.name] ??
                _preset(type)?.parts[WeaponSlot.extras.name] ??
                '')
            .split(',');
    return [
      for (final p in weaponPartsOf(WeaponSlot.extras))
        if (ids.contains(p.id)) p,
    ];
  }

  /// The value of [option] of the part at [slot], as it is built.
  double option(WeaponSlot slot, WeaponOption option) {
    final key = '${slot.name}.${option.id}';
    final v = options[key] ?? _presetOption(slot, option);
    return option.clamp(v ?? option.value);
  }

  /// The type's own value for [option], if the part at [slot] is still
  /// the type's.
  double? _presetOption(WeaponSlot slot, WeaponOption option) {
    final pre = _preset(type);
    if (pre == null) return null;
    final key = '${slot.name}.${option.id}';
    if (slot == WeaponSlot.extras) {
      // (An extra the type has keeps the type's values.)
      final ids = (pre.parts[slot.name] ?? '').split(',');
      final owns = weaponPartsOf(slot)
          .any((p) => ids.contains(p.id) && p.options.contains(option));
      return owns ? pre.options[key] : null;
    }
    final mine = parts[slot.name];
    if (mine != null && mine != pre.parts[slot.name]) return null;
    return pre.options[key];
  }

  /// With [part] at its slot (an extra: switched on or off). The slot's
  /// options go back to the part's own.
  WeaponDesign withPart(WeaponPart part) {
    final slot = part.slot;
    final String id;
    if (slot == WeaponSlot.extras) {
      final on = {for (final e in extras) e.id};
      if (!on.remove(part.id)) on.add(part.id);
      id = [
        for (final p in weaponPartsOf(slot))
          if (on.contains(p.id)) p.id,
      ].join(',');
    } else {
      id = part.id;
    }
    return copyWith(
      parts: {...parts, slot.name: id},
      options: {
        for (final e in options.entries)
          if (slot == WeaponSlot.extras || !e.key.startsWith('${slot.name}.'))
            e.key: e.value,
      },
    ).normalized;
  }

  /// With [option] of the part at [slot] set to [value] (clamped).
  WeaponDesign withOption(WeaponSlot slot, WeaponOption option, double value) =>
      copyWith(options: {...options, '${slot.name}.${option.id}': value})
          .normalized;

  /// The design in its plain form: parts and options that are the
  /// type's dropped, unknown ones too, values clamped.
  WeaponDesign get normalized {
    final t = weaponTypeOf;
    final pre = _preset(type);
    if (t == null || pre == null) return this;
    final p = <String, String>{};
    for (final slot in weaponSlotsOf(t.kind)) {
      final id = parts[slot.name];
      if (id == null) continue;
      if (slot == WeaponSlot.extras) {
        final ids = id.split(',');
        final clean = [
          for (final e in weaponPartsOf(slot))
            if (ids.contains(e.id)) e.id,
        ].join(',');
        if (clean != (pre.parts[slot.name] ?? '')) p[slot.name] = clean;
      } else if (weaponPart(slot, id) != null && id != pre.parts[slot.name]) {
        p[slot.name] = id;
      }
    }
    final base = WeaponDesign(type, colourway, name, p);
    final o = <String, double>{};
    for (final slot in weaponSlotsOf(t.kind)) {
      final owners = slot == WeaponSlot.extras
          ? base.extras
          : [?base.partAt(slot)];
      for (final part in owners) {
        for (final opt in part.options) {
          final key = '${slot.name}.${opt.id}';
          final v = options[key];
          if (v == null || !v.isFinite) continue;
          final c = (opt.clamp(v) * 1e4).round() / 1e4;
          final was = opt.clamp(base._presetOption(slot, opt) ?? opt.value);
          if ((c - was).abs() > 1e-6) o[key] = c;
        }
      }
    }
    return WeaponDesign(type, colourway, name, p, o);
  }

  WeaponDesign copyWith({
    String? type,
    String? colourway,
    String? name,
    Map<String, String>? parts,
    Map<String, double>? options,
  }) => WeaponDesign(
    type ?? this.type,
    colourway ?? this.colourway,
    name ?? this.name,
    parts ?? this.parts,
    options ?? this.options,
  );

  /// The design it started from, as it was made (its colourway and name
  /// kept).
  WeaponDesign get plain => WeaponDesign(type, colourway, name);

  Map<String, Object?> toJson() => {
    'kind': kind,
    'type': type,
    'colourway': colourway,
    if (name.isNotEmpty) 'name': name,
    if (parts.isNotEmpty) 'parts': {...parts},
    if (options.isNotEmpty) 'options': {...options},
  };

  /// Reads [toJson]'s map (null: not a weapon this kit knows).
  static WeaponDesign? fromJson(Object? j) {
    if (j is! Map) return null;
    if (j['kind'] != null && j['kind'] != kind) return null;
    final t = j['type'];
    if (t is! String || weaponType(t) == null) return null;
    final c = j['colourway'], n = j['name'];
    final p = j['parts'], o = j['options'];
    return WeaponDesign(
      t,
      c is String ? c : '',
      n is String ? n : '',
      {
        if (p is Map)
          for (final e in p.entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
      },
      {
        if (o is Map)
          for (final e in o.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toDouble(),
      },
    ).normalized;
  }

  @override
  bool operator ==(Object other) =>
      other is WeaponDesign &&
      other.type == type &&
      other.colourway == colourway &&
      other.name == name &&
      _sameMap(other.parts, parts) &&
      _sameMap(other.options, options);

  @override
  int get hashCode => Object.hash(
    type,
    colourway,
    name,
    Object.hashAllUnordered([
      for (final e in parts.entries) Object.hash(e.key, e.value),
    ]),
    Object.hashAllUnordered([
      for (final e in options.entries) Object.hash(e.key, e.value),
    ]),
  );
}

bool _sameMap<K, V>(Map<K, V> a, Map<K, V> b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    if (!b.containsKey(e.key) || b[e.key] != e.value) return false;
  }
  return true;
}

/// A built weapon: plain data (make it off the UI thread), drawn through
/// [instantiateWeapon]. Sizes are for a figure with Juno's hands;
/// [attachWeapon] scales it to the figure that carries it.
class WeaponModel {
  WeaponModel._(
    this.type,
    this.colors,
    this.mesh,
    this.page, {
    required this.settles,
    this.clear = const [],
  });
  final WeaponType type;
  final WeaponColors colors;
  final Mesh mesh;

  /// A tall shield: it hangs point down and turns less out to the side.
  final bool settles;

  /// Its see-through triangles (clear plastic, glass): ranges of
  /// [mesh]'s triangles (start, count) and their kind, after the solid
  /// ones.
  final List<(int, int, ClearKind)> clear;

  /// The page ([pageW] x [pageH], ARGB): the colours in columns on the
  /// left, the painted face on the right.
  final Uint32List page;
  static const pageW = 128, pageH = 64;

  int get triangleCount => mesh.indices.length ~/ 3;
}

/// Null for a type that does not exist.
WeaponModel? buildWeaponModel(WeaponDesign d) {
  final type = weaponType(d.type);
  if (type == null) return null;
  final colors = type.colourway(d.colourway);
  final b = _Builder();
  final (paint, settles, paintColors) = type.kind == WeaponKind.sword
      ? _buildSword(b, d.normalized, colors)
      : _buildShield(b, d.normalized, colors);
  return WeaponModel._(
    type,
    colors,
    b.build(),
    _page(paintColors, paint),
    settles: settles,
    clear: b.clearRanges,
  );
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
    final want = front * 0.8 + left * (model.settles ? 0.3 : 0.6);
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
  final solid = Surface(texture: page, lit: false, name: 'weapon');
  final clear = model.clear;
  return Weapon._(
    model,
    Node(
        name: 'weapon ${model.type.id}',
        mesh: model.mesh,
        material: solid,
        // (A shield lies on the arm: it must not sink into it in the sort.)
        depthBias: model.type.carry == WeaponCarry.leftForearm ? 0.03 : 0,
      )
      ..parts = clear.isEmpty
          ? null
          : [
              (0, clear.first.$1, solid),
              for (final (start, count, kind) in clear)
                (
                  start,
                  count,
                  // (Its far side shows through its near one.)
                  Surface(
                    texture: page,
                    lit: false,
                    doubleSided: true,
                    clear: kind.look,
                    name: 'weapon ${kind.name}',
                  ),
                ),
            ],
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
