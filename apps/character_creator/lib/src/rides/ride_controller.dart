import 'dart:convert';

import 'package:app_shell/app_shell.dart';
import 'package:flutter/foundation.dart';
import 'package:ride_kit/ride_kit.dart';

import '../saves.dart' show savedThumbFile;

/// The ride being made, with undo and redo. Every change is checked
/// ([RideKit.validate]); one that cannot be built is repaired or, failing
/// that, refused (the reason goes to [problem]).
class RideController extends ChangeNotifier {
  RideController([ItemDesign? start])
    : _design = RideKit.repair(start ?? skateboardType.start);

  ItemDesign _design;
  final _undo = <ItemDesign>[];
  final _redo = <ItemDesign>[];
  String? _group;
  DateTime _groupAt = DateTime(0);

  /// How many steps are kept.
  static const history = 100;

  /// Why the last change was refused (cleared by the next one that is not).
  String? problem;

  ItemDesign get design => _design;

  /// The kind of ride it is (its slots, colours, shots).
  RideType get type => RideKit.of(_design.type) ?? skateboardType;

  /// Which of the design's decals the stickers page is working on.
  int decal = -1;

  /// An option being looked at (the cursor or the mouse on it), shown on
  /// the big model before it is chosen.
  ItemDesign? preview;

  /// What the preview shows: the [preview], or the design.
  ItemDesign get shown => preview ?? _design;

  /// Shows [d] on the big model until [endPreview] (if it can be built).
  void startPreview(ItemDesign d) {
    if (identical(d, preview)) return;
    final r = RideKit.validate(d).isEmpty ? d : RideKit.repair(d);
    if (RideKit.validate(r).isNotEmpty) return;
    if (preview != null && sameRide(preview!, r)) return;
    preview = r;
    notifyListeners();
  }

  /// Stops showing a preview.
  void endPreview() {
    if (preview == null) return;
    preview = null;
    notifyListeners();
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Changes the design to [next]. Changes with the same [group] within a
  /// moment of each other (a slider being dragged) are one undo step.
  /// Returns whether it was taken.
  bool set(ItemDesign next, {String? group}) {
    var d = next;
    if (RideKit.validate(d).isNotEmpty) d = RideKit.repair(d);
    final errors = RideKit.validate(d);
    if (errors.isNotEmpty) {
      problem = errors.first;
      notifyListeners();
      return false;
    }
    problem = null;
    final now = DateTime.now();
    final merge =
        group != null &&
        group == _group &&
        now.difference(_groupAt) < const Duration(milliseconds: 900);
    if (!merge) {
      _undo.add(_design);
      if (_undo.length > history) _undo.removeAt(0);
    }
    _group = group;
    _groupAt = now;
    _redo.clear();
    _design = d;
    preview = null;
    if (decal >= d.decals.length) decal = d.decals.length - 1;
    notifyListeners();
    return true;
  }

  /// Starts again from [d] (a loaded ride): history is cleared.
  void load(ItemDesign d) {
    _undo.clear();
    _redo.clear();
    _group = null;
    _design = RideKit.repair(d);
    preview = null;
    decal = -1;
    problem = null;
    notifyListeners();
  }

  void _step(List<ItemDesign> from, List<ItemDesign> to) {
    if (from.isEmpty) return;
    to.add(_design);
    _design = from.removeLast();
    _group = null;
    preview = null;
    if (decal >= _design.decals.length) decal = _design.decals.length - 1;
    notifyListeners();
  }

  void undo() => _step(_undo, _redo);
  void redo() => _step(_redo, _undo);

  void rename(String name) {
    final n = name.trim();
    if (n.isEmpty || n == _design.name) return;
    set(_design.copyWith(name: n), group: 'name');
  }

  /// Picks the decal the stickers page works on.
  void selectDecal(int i) {
    if (i == decal) return;
    decal = i;
    notifyListeners();
  }

  int _seed = DateTime.now().microsecondsSinceEpoch & 0xFFFFF;

  /// Randomises [area] (a `RideArea.id`, or null: everything), with a
  /// fresh seed each time.
  void randomise(String? area) => set(RideKit.shuffle(_design, area, ++_seed));
}

/// Whether [a] and [b] are the same design.
bool sameRide(ItemDesign a, ItemDesign b) =>
    identical(a, b) || jsonEncode(a.toJson()) == jsonEncode(b.toJson());

/// The rides saved on this device (the Asset Locker has them too, for
/// other apps): newest first, one per name.
class RideLibrary extends ChangeNotifier {
  RideLibrary(this.storage);
  final AppStorage storage;
  static const file = 'rides.json';

  final List<ItemDesign> items = [];
  bool loaded = false;

  Future<void> load() async {
    final j = await storage.readJson(file);
    items.clear();
    if (j is Map && j['rides'] is List) {
      for (final r in j['rides'] as List) {
        try {
          items.add(RideKit.repair(ItemDesign.fromJson(r)));
        } on FormatException {
          // (Not one of ours: left out.)
        }
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _write() => storage.writeJson(file, {
    'version': 1,
    'rides': [for (final d in items) d.toJson()],
  });

  /// Keeps [d] (replacing one with the same name), with its picture
  /// ([thumb]: a PNG) for the saves screen.
  Future<void> save(ItemDesign d, {List<int>? thumb}) async {
    items
      ..removeWhere((x) => x.name == d.name)
      ..insert(0, d);
    notifyListeners();
    await _write();
    if (thumb != null) {
      await storage.writeBytes(savedThumbFile('r', d.name), thumb);
    }
  }

  /// The picture [name] was saved with, if it has one.
  Future<Uint8List?> thumb(String name) =>
      storage.readBytes(savedThumbFile('r', name));

  bool has(String name) => items.any((x) => x.name == name);

  Future<void> delete(String name) async {
    items.removeWhere((x) => x.name == name);
    notifyListeners();
    await _write();
    await storage.delete(savedThumbFile('r', name));
  }
}

/// A ride as the Asset Locker keeps it: the design's JSON.
List<int> rideBytes(ItemDesign d) =>
    utf8.encode(const JsonEncoder.withIndent(' ').convert(d.toJson()));

/// Reads a ride back from the Asset Locker's bytes (a
/// [FormatException] if it is something else).
ItemDesign rideFromBytes(List<int> bytes) =>
    RideKit.repair(ItemDesign.fromJson(jsonDecode(utf8.decode(bytes))));

/// Whether the Asset Locker's [bytes] are a ride (not a character or
/// another preset).
bool isRideBytes(List<int> bytes) {
  try {
    final j = jsonDecode(utf8.decode(bytes));
    return j is Map && j['kind'] == ItemDesign.kind;
  } on FormatException {
    return false;
  }
}
