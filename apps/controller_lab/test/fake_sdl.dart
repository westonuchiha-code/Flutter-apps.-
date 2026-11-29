import 'package:controller_lab/src/model/controls.dart';
import 'package:controller_lab/src/sdl/sdl_api.dart';

/// A controller plugged into [FakeSdl].
class FakePad {
  FakePad({
    required this.id,
    required this.name,
    this.vendor = 0,
    this.product = 0,
    this.mapped = true,
    this.type = GamepadType.standard,
    this.buttons = 15,
    this.axes = 6,
    this.hats = 0,
    this.connection = Connection.wireless,
    this.battery = 80,
  });

  final int id;
  final String name;
  final int vendor, product;
  bool mapped;

  /// A mapping given through [FakeSdl.addMapping]: the gamepad state is
  /// then worked out from the raw controls, as SDL would.
  String? customMapping;

  /// SDL's GUID layout: bus 0005 (Bluetooth), vendor and product little
  /// endian, version 0001.
  String get guid {
    String le(int v) =>
        (v & 0xff).toRadixString(16).padLeft(2, '0') +
        (v >> 8 & 0xff).toRadixString(16).padLeft(2, '0');
    return '05000000${le(vendor)}0000${le(product)}0000${le(id)}0000';
  }

  final GamepadType type;
  final int buttons, axes, hats;
  Connection connection;
  int battery;

  final Set<GButton> down = {};
  final Map<GAxis, int> axis = {};
  final Map<int, bool> rawButtons = {};
  final Map<int, int> rawAxes = {};
  final Map<int, int> rawHats = {};
  final List<(int, int, int)> rumbles = [];
}

/// SDL3 without SDL: tests plug pads in and out and press their buttons.
class FakeSdl implements SdlApi {
  final Map<int, FakePad> pads = {};
  final Set<int> opened = {};
  Map<String, String>? hints;
  bool failInit = false;
  final List<String> added = [];
  bool quitCalled = false;
  bool _events = false;

  void plug(FakePad p) {
    pads[p.id] = p;
    _events = true;
  }

  void unplug(int id) {
    pads.remove(id);
    _events = true;
  }

  /// A battery/remap event, as SDL would send.
  void event() => _events = true;

  /// The Wii U Pro as SDL's Wii driver presents it.
  static FakePad wiiUPro({int id = 1}) => FakePad(
    id: id,
    name: 'Nintendo Wii U Pro Controller',
    vendor: 0x057e,
    product: 0x0330,
  );

  @override
  String get version => '3.4.20';

  @override
  bool init(Map<String, String> hints) {
    this.hints = hints;
    return !failInit;
  }

  @override
  String lastError() => failInit ? 'No joystick subsystem' : '';

  @override
  bool pumpEvents() {
    final e = _events;
    _events = false;
    return e;
  }

  @override
  List<int> joystickIds() => pads.keys.toList();

  @override
  bool open(int id) => pads.containsKey(id) && opened.add(id);

  @override
  void close(int id) => opened.remove(id);

  @override
  ControllerInfo info(int id, String source) {
    final p = pads[id]!;
    return ControllerInfo(
      id: id,
      name: p.name,
      source: source,
      vendorId: p.vendor,
      productId: p.product,
      guid: p.guid,
      joystickType: p.mapped ? 1 : 0,
      gamepadType: p.mapped ? p.type : GamepadType.unknown,
      realGamepadType: p.mapped ? p.type : GamepadType.unknown,
      connection: p.connection,
      power: PowerState.onBattery,
      batteryPercent: p.battery,
      isGamepad: p.mapped,
      mapping: p.customMapping ?? (p.mapped ? 'guid,${p.name},a:b0,b:b1,' : ''),
      gamepadName: p.mapped ? p.name : '',
      buttonCount: p.buttons,
      axisCount: p.axes,
      hatCount: p.hats,
      hasButtons: p.customMapping != null
          ? {
              for (final f in _fields(p.customMapping!))
                if (_buttons[f] != null) _buttons[f]!,
            }
          : p.mapped
          ? GButton.values.take(15).toSet()
          : const <GButton>{},
      hasAxes: p.customMapping != null
          ? {
              for (final f in _fields(p.customMapping!))
                if (_axes[f.replaceAll(RegExp('^[+-]'), '')] != null)
                  _axes[f.replaceAll(RegExp('^[+-]'), '')]!,
            }
          : p.mapped
          ? GAxis.values.toSet()
          : const <GAxis>{},
      labels: p.mapped
          ? const {
              GButton.south: ButtonLabel.a,
              GButton.east: ButtonLabel.b,
              GButton.west: ButtonLabel.x,
              GButton.north: ButtonLabel.y,
            }
          : const {},
    );
  }

  @override
  (Connection, PowerState, int) power(int id) {
    final p = pads[id];
    if (p == null) return (Connection.unknown, PowerState.unknown, -1);
    return (p.connection, PowerState.onBattery, p.battery);
  }

  @override
  void readState(int id, PadState into) {
    final p = pads[id];
    if (p == null) return;
    for (var i = 0; i < into.buttons.length; i++) {
      into.setRawButton(i, p.rawButtons[i] ?? false);
    }
    for (var i = 0; i < into.axes.length; i++) {
      into.setRawAxis(i, p.rawAxes[i] ?? 0);
    }
    for (var i = 0; i < into.hats.length; i++) {
      into.setRawHat(i, p.rawHats[i] ?? 0);
    }
    if (!p.mapped) return;
    final custom = p.customMapping;
    if (custom != null) {
      _evaluate(custom, into);
      return;
    }
    for (final b in GButton.values) {
      into.setButton(b, p.down.contains(b));
    }
    for (final a in GAxis.values) {
      into.setAxis(a, p.axis[a] ?? 0);
    }
  }

  @override
  bool rumble(int id, int low, int high, int ms) {
    pads[id]?.rumbles.add((low, high, ms));
    return pads.containsKey(id);
  }

  @override
  int addMapping(String mapping) {
    added.add(mapping);
    final guid = mapping.split(',').first.toLowerCase();
    var hit = 0;
    for (final p in pads.values) {
      if (p.guid != guid) continue;
      final had = p.customMapping != null;
      p
        ..customMapping = mapping
        ..mapped = true;
      hit = had ? 0 : 1;
      _events = true;
    }
    return hit;
  }

  static const _buttons = {
    'a': GButton.south,
    'b': GButton.east,
    'x': GButton.west,
    'y': GButton.north,
    'back': GButton.back,
    'guide': GButton.guide,
    'start': GButton.start,
    'leftstick': GButton.leftStick,
    'rightstick': GButton.rightStick,
    'leftshoulder': GButton.leftShoulder,
    'rightshoulder': GButton.rightShoulder,
    'dpup': GButton.dpadUp,
    'dpdown': GButton.dpadDown,
    'dpleft': GButton.dpadLeft,
    'dpright': GButton.dpadRight,
    'misc1': GButton.misc1,
  };
  static const _axes = {
    'leftx': GAxis.leftX,
    'lefty': GAxis.leftY,
    'rightx': GAxis.rightX,
    'righty': GAxis.rightY,
    'lefttrigger': GAxis.leftTrigger,
    'righttrigger': GAxis.rightTrigger,
  };

  static Iterable<String> _fields(String mapping) => mapping
      .split(',')
      .skip(2)
      .where((f) => f.contains(':') && !f.startsWith('platform'))
      .map((f) => f.substring(0, f.indexOf(':')));

  /// A small version of SDL's mapping: buttons, hats and axes into named
  /// buttons and axes (enough for the tests).
  static void _evaluate(String mapping, PadState s) {
    final buttons = <GButton>{};
    final axes = <GAxis, int>{};
    int raw(String v) {
      final half = v.startsWith('+') || v.startsWith('-');
      final inv = v.endsWith('~');
      final body = v.replaceAll(RegExp(r'^[+-]|~$'), '');
      if (body.startsWith('b')) {
        final i = int.parse(body.substring(1));
        return i < s.buttons.length && s.buttons[i] ? 32767 : 0;
      }
      if (body.startsWith('h')) {
        final [h, bit] = body.substring(1).split('.').map(int.parse).toList();
        return h < s.hats.length && s.hats[h] & bit != 0 ? 32767 : 0;
      }
      final i = int.parse(body.substring(1));
      var a = i < s.axes.length ? s.axes[i] : 0;
      if (inv) a = -a;
      if (half) {
        a = v.startsWith('+') ? a.clamp(0, 32767) : (-a).clamp(0, 32767);
      }
      return a;
    }

    for (final f in mapping.split(',').skip(2)) {
      final i = f.indexOf(':');
      if (i <= 0) continue;
      final k = f.substring(0, i), v = f.substring(i + 1);
      if (k == 'platform') continue;
      final value = raw(v);
      final b = _buttons[k];
      if (b != null) {
        if (value > 16000) buttons.add(b);
        continue;
      }
      final a = _axes[k.replaceAll(RegExp('^[+-]'), '')];
      if (a == null) continue;
      if (k.startsWith('+')) {
        if (value > 0) axes[a] = value;
      } else if (k.startsWith('-')) {
        if (value > 0) axes[a] = -value;
      } else if (a == GAxis.leftTrigger || a == GAxis.rightTrigger) {
        axes[a] = v.startsWith('+') || v.startsWith('-') || v.startsWith('b')
            ? value
            : ((value + 32768) ~/ 2).clamp(0, 32767);
      } else {
        axes[a] = value;
      }
    }
    for (final b in GButton.values) {
      s.setButton(b, buttons.contains(b));
    }
    for (final a in GAxis.values) {
      s.setAxis(a, axes[a] ?? 0);
    }
  }

  @override
  void quit() => quitCalled = true;
}
