import 'dart:io';

import 'kinds.dart';
import 'mapping.dart';

/// A mapping the owner made, with what Controller Lab knows about it.
class SavedMapping {
  const SavedMapping(this.mapping, {this.kind, this.sdlKnown = false});

  final GamepadMapping mapping;

  /// Which wizard table made it.
  final PadKind? kind;

  /// SDL already had its own mapping for this controller when it was made
  /// (so RetroArch's sdl2 driver reads it as a gamepad, not a joystick).
  final bool sdlKnown;

  String get guid => mapping.guid;
  String get name => mapping.name;
  String get platform => mapping.platform;

  bool sameDevice(SavedMapping o) => o.guid == guid && o.platform == platform;
}

/// The saved mappings as a gamecontrollerdb.txt file (SDL's format, so the
/// same file can be handed to SDL programs). Each mapping line has a
/// `# controller-lab kind=… sdl_known=…` comment above it, which SDL,
/// Godot and the emulators skip.
class MappingStore {
  MappingStore(this.file);

  static const fileName = 'gamecontrollerdb.txt';
  static const _meta = '# controller-lab ';

  final File file;
  final List<SavedMapping> items = [];

  /// Reads the file (or its backup); a missing file is an empty list.
  void load() {
    items.clear();
    for (final f in [file, File('${file.path}.bak')]) {
      try {
        if (!f.existsSync()) continue;
        items.addAll(parse(f.readAsStringSync()));
        return;
      } catch (_) {
        items.clear();
      }
    }
  }

  /// Writes it crash-safe: a temp file renamed over the old one, which is
  /// kept as `.bak`.
  void save() {
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')
      ..writeAsStringSync(format(items), flush: true);
    if (file.existsSync()) file.copySync('${file.path}.bak');
    tmp.renameSync(file.path);
  }

  /// Adds [m], replacing an older one for the same controller.
  void put(SavedMapping m) {
    items.removeWhere(m.sameDevice);
    items.add(m);
    save();
  }

  void remove(SavedMapping m) {
    items.removeWhere(m.sameDevice);
    save();
  }

  /// The mappings meant for [platform] (or for every platform).
  Iterable<SavedMapping> forPlatform(String platform) =>
      items.where((m) => m.platform.isEmpty || m.platform == platform);

  static List<SavedMapping> parse(String text) {
    final out = <SavedMapping>[];
    PadKind? kind;
    var known = false;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.startsWith(_meta)) {
        kind = null;
        known = false;
        for (final kv in line.substring(_meta.length).split(' ')) {
          final i = kv.indexOf('=');
          if (i < 0) continue;
          final k = kv.substring(0, i), v = kv.substring(i + 1);
          if (k == 'kind') kind = PadKind.byName(v);
          if (k == 'sdl_known') known = v == '1';
        }
        continue;
      }
      final m = GamepadMapping.parse(line);
      if (m == null) continue;
      out.add(SavedMapping(m, kind: kind, sdlKnown: known));
      kind = null;
      known = false;
    }
    return out;
  }

  static String format(List<SavedMapping> items) {
    final b = StringBuffer()
      ..writeln(
        '# gamecontrollerdb.txt from Controller Lab: SDL gamepad mappings, '
        'one per line.',
      )
      ..writeln(
        '# SDL, Godot (Input.add_joy_mapping), PCSX2 and DuckStation skip '
        'lines starting with #.',
      );
    for (final m in items) {
      b
        ..writeln()
        ..writeln(
          '$_meta${m.kind == null ? '' : 'kind=${m.kind!.name} '}'
                  'sdl_known=${m.sdlKnown ? 1 : 0}'
              .trimRight(),
        )
        ..writeln(m.mapping.line);
    }
    return b.toString();
  }
}
