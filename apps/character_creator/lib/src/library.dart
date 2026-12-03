import 'dart:convert';

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/foundation.dart';

import 'saves.dart' show savedThumbFile;

/// The characters saved on this device (the Asset Locker has them too,
/// for other apps): newest first, one per name.
class CharacterLibrary extends ChangeNotifier {
  CharacterLibrary(this.storage);
  final AppStorage storage;
  static const file = 'characters.json';

  final List<CharacterDesign> items = [];
  bool loaded = false;

  Future<void> load() async {
    final j = await storage.readJson(file);
    items.clear();
    if (j is Map && j['characters'] is List) {
      for (final c in j['characters'] as List) {
        try {
          items.add(CharacterDesign.fromJson(c));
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
    'characters': [for (final d in items) d.toJson()],
  });

  /// Keeps [d] (replacing one with the same name), with its picture
  /// ([thumb]: a PNG) for the saves screen.
  Future<void> save(CharacterDesign d, {List<int>? thumb}) async {
    items
      ..removeWhere((x) => x.name == d.name)
      ..insert(0, d);
    notifyListeners();
    await _write();
    if (thumb != null) {
      await storage.writeBytes(savedThumbFile('c', d.name), thumb);
    }
  }

  /// The picture [name] was saved with, if it has one.
  Future<Uint8List?> thumb(String name) =>
      storage.readBytes(savedThumbFile('c', name));

  bool has(String name) => items.any((x) => x.name == name);

  Future<void> delete(String name) async {
    items.removeWhere((x) => x.name == name);
    notifyListeners();
    await _write();
    await storage.delete(savedThumbFile('c', name));
  }
}

/// A character as the Asset Locker keeps it: the design's JSON.
List<int> characterBytes(CharacterDesign d) =>
    utf8.encode(const JsonEncoder.withIndent(' ').convert(d.toJson()));

/// Reads a character back from the Asset Locker's bytes.
CharacterDesign characterFromBytes(List<int> bytes) =>
    CharacterDesign.fromJson(jsonDecode(utf8.decode(bytes)));
