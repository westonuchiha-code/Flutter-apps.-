import 'dart:io';

/// SDL's name for this platform in mapping strings (`platform:Windows`);
/// Godot and SDL skip lines for other platforms.
String sdlPlatform() {
  if (Platform.isWindows) return 'Windows';
  if (Platform.isLinux) return 'Linux';
  if (Platform.isAndroid) return 'Android';
  if (Platform.isMacOS) return 'Mac OS X';
  return '';
}

/// One raw joystick control the wizard heard.
sealed class RawInput {
  const RawInput();

  /// How it is shown ("button 3", "hat 0 up", "axis 2 +").
  String get label;
}

class RawButton extends RawInput {
  const RawButton(this.index);
  final int index;

  @override
  String get label => 'button $index';

  @override
  bool operator ==(Object other) => other is RawButton && other.index == index;
  @override
  int get hashCode => index;
}

class RawHat extends RawInput {
  const RawHat(this.index, this.bit);
  final int index;

  /// 1 up, 2 right, 4 down, 8 left.
  final int bit;

  static const names = {1: 'up', 2: 'right', 4: 'down', 8: 'left'};

  @override
  String get label => 'hat $index ${names[bit] ?? bit}';

  @override
  bool operator ==(Object other) =>
      other is RawHat && other.index == index && other.bit == bit;
  @override
  int get hashCode => Object.hash(index, bit);
}

/// An axis moved one way ([positive]) from where it rests. [full]: it
/// rests at one end (a trigger going -32768 → 32767), so the whole range
/// is the one movement.
class RawAxis extends RawInput {
  const RawAxis(this.index, {required this.positive, this.full = false});
  final int index;
  final bool positive, full;

  @override
  String get label => 'axis $index ${positive ? '+' : '−'}';

  @override
  bool operator ==(Object other) =>
      other is RawAxis &&
      other.index == index &&
      other.positive == positive &&
      other.full == full;
  @override
  int get hashCode => Object.hash(index, positive, full);
}

/// One field of an SDL mapping string: `a:b0`, `dpup:h0.1`,
/// `lefttrigger:a2`, `leftx:a0~`, `-righty:b5`.
class Binding {
  const Binding(this.field, this.value);

  /// SDL's field, with a `+`/`-` when it is half of an output axis.
  final String field;

  /// The input: `b3`, `h0.4`, `a2`, `+a2`, `-a2`, `a1~`.
  final String value;

  @override
  String toString() => '$field:$value';

  @override
  bool operator ==(Object other) =>
      other is Binding && other.field == field && other.value == value;
  @override
  int get hashCode => Object.hash(field, value);
}

/// An SDL gamepad mapping (`guid,name,field:value,...,platform:X,`).
class GamepadMapping {
  GamepadMapping({
    required this.guid,
    required String name,
    required this.bindings,
    this.platform = '',
  }) : name = cleanName(name);

  final String guid, name, platform;
  final List<Binding> bindings;

  /// Commas would split the line.
  static String cleanName(String n) =>
      n.replaceAll(',', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  String get line {
    final b = StringBuffer('$guid,$name,');
    for (final x in bindings) {
      b.write('$x,');
    }
    if (platform.isNotEmpty) b.write('platform:$platform,');
    return b.toString();
  }

  @override
  String toString() => line;

  /// Reads one gamecontrollerdb line; null if it isn't one.
  static GamepadMapping? parse(String line) {
    final t = line.trim();
    if (t.isEmpty || t.startsWith('#')) return null;
    final parts = t.split(',');
    if (parts.length < 2) return null;
    final guid = parts[0].trim();
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(guid) && guid != 'xinput') {
      return null;
    }
    var platform = '';
    final bindings = <Binding>[];
    for (final f in parts.skip(2)) {
      final i = f.indexOf(':');
      if (i <= 0) continue;
      final k = f.substring(0, i).trim(), v = f.substring(i + 1).trim();
      if (k == 'platform') {
        platform = v;
      } else {
        bindings.add(Binding(k, v));
      }
    }
    return GamepadMapping(
      guid: guid.toLowerCase(),
      name: parts[1],
      bindings: bindings,
      platform: platform,
    );
  }

  /// The binding for [field], if any.
  Binding? operator [](String field) {
    for (final b in bindings) {
      if (b.field == field) return b;
    }
    return null;
  }
}

/// USB vendor and product ids from an SDL GUID (bytes 4-5 and 8-9, little
/// endian), or (0, 0) when the GUID doesn't hold them.
(int, int) guidIds(String guid) {
  if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(guid)) return (0, 0);
  int byte(int i) => int.parse(guid.substring(i * 2, i * 2 + 2), radix: 16);
  if (byte(6) != 0 || byte(7) != 0 || byte(10) != 0 || byte(11) != 0) {
    return (0, 0);
  }
  return (byte(4) | byte(5) << 8, byte(8) | byte(9) << 8);
}
