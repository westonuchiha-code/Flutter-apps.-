import 'dart:convert';
import 'dart:math' as math;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/foundation.dart';

import '../saves.dart' show savedThumbFile;

/// The weapon a new one starts as.
const startWeapon = WeaponDesign('shortSword', 'steel', 'Blade');

/// [d] made whole: a type the kit knows, one of its colourways, a name,
/// and only parts and options that fit it.
WeaponDesign repairWeapon(WeaponDesign d) {
  final t = weaponType(d.type);
  if (t == null) {
    return repairWeapon(WeaponDesign(weaponTypes.first.id, '', d.name));
  }
  return d
      .copyWith(
        colourway: t.colourway(d.colourway).id,
        name: d.name.trim().isEmpty ? startWeapon.name : d.name.trim(),
      )
      .normalized;
}

/// The weapon being made, with undo and redo.
class WeaponController extends ChangeNotifier {
  WeaponController([WeaponDesign? start])
    : _design = repairWeapon(start ?? startWeapon);

  WeaponDesign _design;
  final _undo = <WeaponDesign>[];
  final _redo = <WeaponDesign>[];

  /// How many steps are kept.
  static const history = 100;

  WeaponDesign get design => _design;
  WeaponType get type => weaponType(_design.type)!;

  /// An option being looked at, shown on the big model until chosen.
  WeaponDesign? preview;

  /// What the preview shows: the [preview], or the design.
  WeaponDesign get shown => preview ?? _design;

  void startPreview(WeaponDesign d) {
    final r = repairWeapon(d);
    if (r == preview) return;
    preview = r;
    notifyListeners();
  }

  void endPreview() {
    if (preview == null) return;
    preview = null;
    notifyListeners();
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Changes the design to [next] (made whole first).
  void set(WeaponDesign next) {
    final d = repairWeapon(next);
    preview = null;
    if (d == _design) {
      notifyListeners();
      return;
    }
    _undo.add(_design);
    if (_undo.length > history) _undo.removeAt(0);
    _redo.clear();
    _design = d;
    notifyListeners();
  }

  /// Starts again from [d] (a loaded weapon): history is cleared.
  void load(WeaponDesign d) {
    _undo.clear();
    _redo.clear();
    _design = repairWeapon(d);
    preview = null;
    notifyListeners();
  }

  void _step(List<WeaponDesign> from, List<WeaponDesign> to) {
    if (from.isEmpty) return;
    to.add(_design);
    _design = from.removeLast();
    preview = null;
    notifyListeners();
  }

  void undo() => _step(_undo, _redo);
  void redo() => _step(_redo, _undo);

  void rename(String name) {
    final n = name.trim();
    if (n.isEmpty || n == _design.name) return;
    set(_design.copyWith(name: n));
  }

  final _random = math.Random();

  /// Picks a colourway at random ([all]: the type too).
  void randomise({bool all = false}) {
    final t = all ? weaponTypes[_random.nextInt(weaponTypes.length)] : type;
    final others = [
      for (final c in t.colourways)
        if (t.id != _design.type || c.id != _design.colourway) c,
    ];
    final c = others[_random.nextInt(others.length)];
    set(
      all
          ? _design.copyWith(
              type: t.id,
              colourway: c.id,
              parts: const {},
              options: const {},
            )
          : _design.copyWith(colourway: c.id),
    );
  }

  /// A random part in each slot (as each is made), and a few extras on a
  /// shield; the design and its colourway stay.
  void randomiseParts() {
    final was = _design;
    for (var tries = 0; tries < 8 && _design == was; tries++) {
      var d = _design.copyWith(parts: const {}, options: const {});
      for (final slot in weaponSlotsOf(type.kind)) {
        final parts = weaponPartsOf(slot);
        if (slot == WeaponSlot.extras) {
          for (final e in d.extras) {
            d = d.withPart(e);
          }
          for (final e in parts) {
            if (_random.nextDouble() < 0.3) d = d.withPart(e);
          }
        } else {
          d = d.withPart(parts[_random.nextInt(parts.length)]);
        }
      }
      set(d);
    }
  }
}

/// The weapons saved on this device (the Asset Locker has them too, for
/// other apps): newest first, one per name.
class WeaponLibrary extends ChangeNotifier {
  WeaponLibrary(this.storage);
  final AppStorage storage;
  static const file = 'weapons.json';

  final List<WeaponDesign> items = [];
  bool loaded = false;

  Future<void> load() async {
    final j = await storage.readJson(file);
    items.clear();
    if (j is Map && j['weapons'] is List) {
      for (final w in j['weapons'] as List) {
        final d = WeaponDesign.fromJson(w);
        if (d != null) items.add(repairWeapon(d));
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _write() => storage.writeJson(file, {
    'version': 1,
    'weapons': [for (final d in items) d.toJson()],
  });

  /// Keeps [d] (replacing one with the same name), with its picture.
  Future<void> save(WeaponDesign d, {List<int>? thumb}) async {
    items
      ..removeWhere((x) => x.name == d.name)
      ..insert(0, d);
    notifyListeners();
    await _write();
    if (thumb != null) {
      await storage.writeBytes(savedThumbFile('w', d.name), thumb);
    }
  }

  Future<Uint8List?> thumb(String name) =>
      storage.readBytes(savedThumbFile('w', name));

  bool has(String name) => items.any((x) => x.name == name);

  Future<void> delete(String name) async {
    items.removeWhere((x) => x.name == name);
    notifyListeners();
    await _write();
    await storage.delete(savedThumbFile('w', name));
  }
}

/// A weapon as the Asset Locker keeps it: the design's JSON.
List<int> weaponBytes(WeaponDesign d) =>
    utf8.encode(const JsonEncoder.withIndent(' ').convert(d.toJson()));

/// Reads a weapon back from the Asset Locker's bytes (a
/// [FormatException] if it is something else).
WeaponDesign weaponFromBytes(List<int> bytes) {
  final d = WeaponDesign.fromJson(jsonDecode(utf8.decode(bytes)));
  if (d == null) throw const FormatException('Not a weapon');
  return repairWeapon(d);
}

/// Whether the Asset Locker's [bytes] are a weapon.
bool isWeaponBytes(List<int> bytes) {
  try {
    final j = jsonDecode(utf8.decode(bytes));
    return j is Map && j['kind'] == WeaponDesign.kind;
  } on FormatException {
    return false;
  }
}
