import 'dart:io';

import 'package:path/path.dart' as p;

import 'mapping.dart';
import 'store.dart';

/// Where the PC XMB's file goes, under Documents.
const xmbFolder = 'Controller Lab';

/// What the PC XMB (Godot 4.7, SDL3) has to do with the file.
const xmbNote =
    'PC XMB: at start, read Documents/Controller Lab/gamecontrollerdb.txt '
    'and call Input.add_joy_mapping(line, true) for every line that isn\'t '
    'empty or a # comment (Godot skips lines for other platforms itself).';

/// The same as GDScript, to paste into the PC XMB's start-up code.
const xmbSnippet = '''
func _load_controller_lab_mappings() -> void:
	var path: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("Controller Lab/gamecontrollerdb.txt")
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	while not f.eof_reached():
		var line: String = f.get_line().strip_edges()
		if line != "" and not line.begins_with("#"):
			Input.add_joy_mapping(line, true)
''';

/// What each emulator calls the SDL mapping file in its data folder.
enum Emulator {
  duckstation('DuckStation', 'gamecontrollerdb.txt', 'DuckStation'),
  pcsx2('PCSX2', 'game_controller_db.txt', 'PCSX2');

  const Emulator(this.title, this.fileName, this.documentsFolder);
  final String title, fileName, documentsFolder;
}

/// RetroPad buttons in a RetroArch autoconfig and the SDL field each
/// comes from (RetroPad B is the bottom face button, SDL's a).
const retroPadButtons = <(String, String)>[
  ('b', 'a'),
  ('a', 'b'),
  ('y', 'x'),
  ('x', 'y'),
  ('select', 'back'),
  ('start', 'start'),
  ('up', 'dpup'),
  ('down', 'dpdown'),
  ('left', 'dpleft'),
  ('right', 'dpright'),
  ('l', 'leftshoulder'),
  ('r', 'rightshoulder'),
  ('l2', 'lefttrigger'),
  ('r2', 'righttrigger'),
  ('l3', 'leftstick'),
  ('r3', 'rightstick'),
  ('menu_toggle', 'guide'),
];

const retroPadSticks = <(String, String)>[
  ('l_x', 'leftx'),
  ('l_y', 'lefty'),
  ('r_x', 'rightx'),
  ('r_y', 'righty'),
];

/// SDL's gamepad button numbers (what RetroArch's sdl2 driver uses for a
/// pad SDL has a mapping for) and its axis numbers.
const _sdlButtonIndex = [
  'a',
  'b',
  'x',
  'y',
  'back',
  'guide',
  'start',
  'leftstick',
  'rightstick',
  'leftshoulder',
  'rightshoulder',
  'dpup',
  'dpdown',
  'dpleft',
  'dpright',
  'misc1',
];
const _sdlAxisIndex = [
  'leftx',
  'lefty',
  'rightx',
  'righty',
  'lefttrigger',
  'righttrigger',
];

/// `"name.cfg"`, without characters Windows doesn't allow.
String retroarchFileName(String device) =>
    '${device.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim()}.cfg';

/// A RetroArch autoconfig profile for the sdl2 controller driver.
///
/// When SDL already had a mapping for the pad ([SavedMapping.sdlKnown]),
/// RetroArch's sdl2 driver reads it as an SDL gamepad, so the profile uses
/// SDL's gamepad numbers (A 0 … D-pad → 14, triggers axes 4/5). Otherwise
/// it reads the raw joystick, and the profile uses the raw buttons, hats
/// and axes the wizard heard.
String retroarchCfg(SavedMapping saved) {
  final m = saved.mapping;
  final (vid, pid) = guidIds(m.guid);
  final names = {
    for (final s in saved.kind?.steps ?? const []) s.field: s.name,
  };
  final b = StringBuffer()
    ..writeln(
      '# ${m.name}: made by Controller Lab'
      '${saved.kind == null ? '' : ' (${saved.kind!.title} layout)'}.',
    )
    ..writeln(
      saved.sdlKnown
          ? '# SDL knows this pad, so these are SDL gamepad numbers.'
          : '# Raw joystick numbers (SDL has no mapping of its own for it).',
    )
    ..writeln('input_driver = "sdl2"')
    ..writeln('input_device = "${m.name}"');
  if (vid != 0 || pid != 0) {
    b
      ..writeln('input_vendor_id = "$vid"')
      ..writeln('input_product_id = "$pid"');
  }
  void line(String key, String value) => b.writeln('$key = "$value"');

  /// One RetroArch bind ("input_b") from an SDL mapping value.
  void bind(String key, String value, {bool minus = false}) {
    if (saved.sdlKnown) return;
    final btn = RegExp(r'^b(\d+)$').firstMatch(value);
    final hat = RegExp(r'^h(\d+)\.(\d+)$').firstMatch(value);
    final axis = RegExp(r'^([+-]?)a(\d+)(~?)$').firstMatch(value);
    if (btn != null) {
      line('${key}_btn', btn[1]!);
    } else if (hat != null) {
      final dir = const {1: 'up', 2: 'right', 4: 'down', 8: 'left'};
      line('${key}_btn', 'h${hat[1]}${dir[int.parse(hat[2]!)] ?? 'up'}');
    } else if (axis != null) {
      var neg = axis[1] == '-' || axis[3] == '~';
      if (minus) neg = !neg;
      line('${key}_axis', '${neg ? '-' : '+'}${axis[2]}');
    }
  }

  for (final (rp, field) in retroPadButtons) {
    final has = m[field];
    if (has == null) continue;
    if (saved.sdlKnown) {
      final ai = _sdlAxisIndex.indexOf(field);
      if (ai >= 0) {
        line('input_${rp}_axis', '+$ai');
      } else {
        line('input_${rp}_btn', '${_sdlButtonIndex.indexOf(field)}');
      }
    } else {
      bind('input_$rp', has.value);
    }
    final label = names[field];
    if (label != null) {
      final axis = saved.sdlKnown
          ? _sdlAxisIndex.contains(field)
          : _isAxis(has.value);
      line('input_${rp}_${axis ? 'axis' : 'btn'}_label', label);
    }
  }
  for (final (rp, field) in retroPadSticks) {
    final whole = m[field];
    final plus = m['+$field'], minus = m['-$field'];
    final ai = _sdlAxisIndex.indexOf(field);
    if (saved.sdlKnown) {
      if (whole != null || plus != null || minus != null) {
        line('input_${rp}_plus_axis', '+$ai');
        line('input_${rp}_minus_axis', '-$ai');
      }
      continue;
    }
    if (whole != null) {
      bind('input_${rp}_plus', whole.value);
      bind('input_${rp}_minus', whole.value, minus: true);
    }
    if (plus != null) bind('input_${rp}_plus', plus.value);
    if (minus != null) bind('input_${rp}_minus', minus.value);
    for (final (half, bnd) in [('plus', plus), ('minus', minus)]) {
      final label = names['${half == 'plus' ? '+' : '-'}$field'];
      if (bnd != null && label != null) {
        line(
          'input_${rp}_${half}_${_isAxis(bnd.value) ? 'axis' : 'btn'}_label',
          label,
        );
      }
    }
  }
  return b.toString();
}

bool _isAxis(String value) => value.contains('a');

/// [existing] (another program's mapping file, maybe the whole community
/// DB) with [ours] put in: lines for the same controllers are replaced,
/// everything else is kept.
String mergeDb(String? existing, List<SavedMapping> ours) {
  final keep = <String>[];
  if (existing != null) {
    for (final raw in existing.split('\n')) {
      final line = raw.trimRight();
      if (line.startsWith('# controller-lab') ||
          line.startsWith('# gamecontrollerdb.txt from Controller Lab') ||
          line.startsWith('# SDL, Godot (Input.add_joy_mapping)')) {
        continue;
      }
      final m = GamepadMapping.parse(line);
      if (m != null &&
          ours.any((o) => o.guid == m.guid && o.platform == m.platform)) {
        continue;
      }
      keep.add(line);
    }
    while (keep.isNotEmpty && keep.last.isEmpty) {
      keep.removeLast();
    }
  }
  final b = StringBuffer();
  for (final l in keep) {
    b.writeln(l);
  }
  if (keep.isNotEmpty) b.writeln();
  b.write(MappingStore.format(ours));
  return b.toString();
}

/// Writes the PC XMB's file: Documents/Controller Lab/gamecontrollerdb.txt.
File writeXmbDb(Directory documents, List<SavedMapping> items) {
  final f = File(p.join(documents.path, xmbFolder, MappingStore.fileName));
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(MappingStore.format(items), flush: true);
  return f;
}

/// One autoconfig profile per controller in [folder].
List<File> writeRetroarch(Directory folder, List<SavedMapping> items) {
  folder.createSync(recursive: true);
  return [
    for (final m in items)
      File(p.join(folder.path, retroarchFileName(m.name)))
        ..writeAsStringSync(retroarchCfg(m), flush: true),
  ];
}

/// Puts the mappings in [emu]'s mapping file in [folder], keeping what
/// was there (the old file is kept as `.bak`).
File writeEmulatorDb(Emulator emu, Directory folder, List<SavedMapping> items) {
  folder.createSync(recursive: true);
  final f = File(p.join(folder.path, emu.fileName));
  String? old;
  if (f.existsSync()) {
    old = f.readAsStringSync();
    f.copySync('${f.path}.bak');
  }
  f.writeAsStringSync(mergeDb(old, items), flush: true);
  return f;
}

/// RetroArch's usual autoconfig/sdl2 folder on this PC, if RetroArch is
/// installed in one of the usual places.
String? findRetroarchAutoconfig({
  Map<String, String>? environment,
  bool? windows,
}) {
  final env = environment ?? Platform.environment;
  final win = windows ?? Platform.isWindows;
  final roots = <String>[
    if (win) ...[
      if (env['APPDATA'] != null) p.join(env['APPDATA']!, 'RetroArch'),
      r'C:\RetroArch-Win64',
      r'C:\RetroArch',
      if (env['ProgramFiles'] != null)
        p.join(env['ProgramFiles']!, 'RetroArch'),
    ] else ...[
      if (env['HOME'] != null) p.join(env['HOME']!, '.config', 'retroarch'),
      if (env['HOME'] != null)
        p.join(
          env['HOME']!,
          '.var',
          'app',
          'org.libretro.RetroArch',
          'config',
          'retroarch',
        ),
    ],
  ];
  for (final r in roots) {
    final auto = Directory(p.join(r, 'autoconfig'));
    if (auto.existsSync()) return p.join(auto.path, 'sdl2');
  }
  return null;
}
