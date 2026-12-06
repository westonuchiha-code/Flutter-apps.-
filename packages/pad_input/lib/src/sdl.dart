import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'axes.dart';
import 'buttons.dart';
import 'gamepad.dart';
import 'windows.dart' show fromStick;

/// `SDL_GamepadButton` values (positional: south is the bottom face button
/// on every brand) and the [PadButton] each one is. Guide and the extra
/// buttons (paddles, touchpad, capture) aren't used.
const sdlButtons = <int, PadButton>{
  0: PadButton.south,
  1: PadButton.east,
  2: PadButton.west,
  3: PadButton.north,
  4: PadButton.select, // BACK
  6: PadButton.start,
  7: PadButton.l3, // LEFT_STICK
  8: PadButton.r3, // RIGHT_STICK
  9: PadButton.l1, // LEFT_SHOULDER
  10: PadButton.r1, // RIGHT_SHOULDER
  11: PadButton.up, // DPAD_UP
  12: PadButton.down,
  13: PadButton.left,
  14: PadButton.right,
};

/// `SDL_GamepadAxis` values.
const sdlAxisLeftX = 0,
    sdlAxisLeftY = 1,
    sdlAxisRightX = 2,
    sdlAxisRightY = 3,
    sdlAxisLeftTrigger = 4,
    sdlAxisRightTrigger = 5;

/// How far the left stick goes (of 32767) before it counts as a direction,
/// as with XInput.
const sdlStickThreshold = 16000;

/// How far a trigger goes (of 32767) before it counts as L2 / R2: the same
/// share as XInput's 100 of 255.
const sdlTriggerThreshold = 12850;

/// The buttons held on an SDL gamepad: [button] says whether an
/// `SDL_GamepadButton` is down, [axis] reads an `SDL_GamepadAxis`
/// (sticks -32768..32767 with down positive, triggers 0..32767).
Set<PadButton> sdlPadPressed({
  required bool Function(int button) button,
  required int Function(int axis) axis,
}) {
  final pressed = <PadButton>{
    for (final e in sdlButtons.entries)
      if (button(e.key)) e.value,
  };
  if (axis(sdlAxisLeftTrigger) > sdlTriggerThreshold) {
    pressed.add(PadButton.l2);
  }
  if (axis(sdlAxisRightTrigger) > sdlTriggerThreshold) {
    pressed.add(PadButton.r2);
  }
  if (leftStickAsDpad) {
    // SDL's Y axes grow downward; fromStick wants up positive.
    final stick = fromStick(
      axis(sdlAxisLeftX),
      -axis(sdlAxisLeftY),
      sdlStickThreshold,
    );
    if (stick != null) pressed.add(stick);
  }
  return pressed;
}

/// An SDL gamepad's sticks and triggers (see [sdlPadPressed]).
PadAxes sdlPadAxes(int Function(int axis) axis) => PadAxes(
  lx: PadAxes.stick(axis(sdlAxisLeftX), 32767),
  ly: PadAxes.stick(-axis(sdlAxisLeftY), 32767),
  rx: PadAxes.stick(axis(sdlAxisRightX), 32767),
  ry: PadAxes.stick(-axis(sdlAxisRightY), 32767),
  lt: PadAxes.trigger(axis(sdlAxisLeftTrigger), 32767),
  rt: PadAxes.trigger(axis(sdlAxisRightTrigger), 32767),
);

/// The symbols for an `SDL_GamepadType`: PlayStation for PS3 (4), PS4 (5)
/// and PS5 (6), Xbox for everything else.
PadKind sdlPadKind(int gamepadType) =>
    gamepadType >= 4 && gamepadType <= 6 ? PadKind.playstation : PadKind.xbox;

/// The SDL3 hints set before it starts, so a Wii U Pro and a DualShock 3
/// are read by SDL's own drivers, and input keeps coming without an SDL
/// window. An environment variable of the same name wins (and is then
/// not set here at all).
const sdlHints = {
  'SDL_JOYSTICK_HIDAPI_WII': '1',
  'SDL_JOYSTICK_HIDAPI_PS3': '1',
  'SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS': '1',
};

/// Nintendo's USB vendor id.
const nintendoVendor = 0x057E;

/// Product ids of Nintendo's Wii-family pads that SDL's HIDAPI Wii driver
/// reads raw: the Wiimote (0x0306), the Wii U Pro (0x0330) and the Wii U
/// GameCube adapter (0x0337).
const wiiProducts = {0x0306, 0x0330, 0x0337};

/// Whether [vendor]/[product] is a raw Nintendo Wii pad (see [wiiProducts]).
bool isRawWiiPad(int vendor, int product) =>
    vendor == nintendoVendor && wiiProducts.contains(product);

/// Whether an `SDL_GamepadType` is Xbox-style (XBOX360 or XBOXONE), as the
/// virtual pad a wrapper (WiitarThing through ViGEm, say) makes is.
bool isXboxType(int gamepadType) => gamepadType == 2 || gamepadType == 3;

/// The pads to ignore among [pads] (id -> (type, vendor, product)): when
/// an Xbox-style pad is there, every raw Nintendo Wii pad, which is then
/// almost surely the same controller seen again under a wrapper. That
/// Xbox pad is the one other games and the XMB read. With no Xbox-style
/// pad, a raw Wii pad is read as it is.
Set<int> sdlShadowedPads(Map<int, ({int type, int vendor, int product})> pads) {
  bool raw(({int type, int vendor, int product}) p) =>
      isRawWiiPad(p.vendor, p.product);
  final xbox = pads.values.any((p) => isXboxType(p.type) && !raw(p));
  if (!xbox) return const {};
  return {
    for (final e in pads.entries)
      if (raw(e.value)) e.key,
  };
}

/// The few SDL3 gamepad calls [SdlPadSource] makes, so tests can stand in
/// for the library.
abstract class SdlGamepadApi {
  /// Sets [hints] and starts the gamepad (and joystick) subsystems.
  bool init(Map<String, String> hints);

  /// Reads the controllers (drains SDL's event queue). True if a gamepad
  /// was plugged in, removed or remapped.
  bool update();

  /// The ids of the gamepads plugged in.
  List<int> gamepads();

  bool open(int id);
  void close(int id);

  /// `SDL_GetGamepadType` of an open gamepad.
  int type(int id);

  /// `SDL_GetGamepadVendor` / `SDL_GetGamepadProduct` of an open gamepad
  /// (0 when unknown).
  int vendor(int id);
  int product(int id);
  bool button(int id, int button);
  int axis(int id, int axis);
  String name(int id);
  String get version;
  String lastError();

  /// Closes every gamepad and stops the subsystems [init] started.
  void quit();
}

/// Controllers through SDL3's gamepad API (Windows and Linux, when SDL3 is
/// there): SDL knows the layout of nearly every pad and reads each one
/// only once, however many ways Windows presents it. [open] is false when
/// SDL3 can't be loaded or started, and then something else is used.
class SdlPadSource implements PadSource, PadAxesSource {
  SdlPadSource({SdlGamepadApi? Function()? load, this.log})
    : _load = load ?? FfiSdlGamepads.load;

  final SdlGamepadApi? Function() _load;
  final void Function(String message)? log;

  SdlGamepadApi? _api;
  final Map<int, PadKind> _pads = {};

  /// Raw Wii pads ignored while an Xbox-style copy is there
  /// ([sdlShadowedPads]); worked out again when pads come and go.
  Set<int> _shadowed = const {};
  bool _dirty = true;
  PadAxes? _axes;

  @override
  bool open() {
    try {
      final api = _load();
      if (api == null) return false;
      final hints = {
        for (final e in sdlHints.entries)
          if (!_hasEnv(e.key)) e.key: e.value,
      };
      if (!api.init(hints)) {
        log?.call('SDL3: SDL_Init failed: ${api.lastError()}');
        return false;
      }
      _api = api;
      _dirty = true;
      log?.call('SDL3 ${api.version}: reading controllers.');
      return true;
    } catch (e) {
      log?.call('SDL3: $e');
      _api = null;
      return false;
    }
  }

  static bool _hasEnv(String name) {
    try {
      return Platform.environment.containsKey(name);
    } catch (_) {
      return false;
    }
  }

  @override
  void close() {
    final api = _api;
    _api = null;
    _pads.clear();
    _shadowed = const {};
    _held.clear();
    _muted.clear();
    _lead = null;
    if (api == null) return;
    try {
      api.quit();
    } catch (_) {}
  }

  @override
  PadAxes? axes() => _axes;

  @override
  PadKind? read(bool rescan, Set<PadButton> pressed) {
    final api = _api;
    _axes = null;
    if (api == null) return null;
    try {
      if (api.update()) _dirty = true;
      if (_dirty || rescan) {
        _dirty = false;
        _reconcile(api);
      }
      _reads++;
      final held = <int, Set<PadButton>>{};
      final starting = <int>[];
      for (final id in _pads.keys) {
        if (_shadowed.contains(id)) continue;
        final mine = sdlPadPressed(
          button: (b) => api.button(id, b),
          axis: (a) => api.axis(id, a),
        );
        final a = sdlPadAxes((x) => api.axis(id, x));
        if (!a.idle && a.amount > (_axes?.amount ?? 0)) _axes = a;
        final before = _held[id] ?? const {};
        _held[id] = mine;
        if (mine.isEmpty) {
          _muted.remove(id);
          continue;
        }
        if (_muted.contains(id)) continue;
        held[id] = mine;
        if (mine.any((b) => !before.contains(b))) starting.add(id);
      }
      _dropEchoes(held, starting);
      PadKind? touched;
      for (final MapEntry(key: id, value: mine) in held.entries) {
        pressed.addAll(mine);
        touched = _pads[id];
      }
      return touched;
    } catch (e) {
      log?.call('SDL3 read failed: $e');
      return null;
    }
  }

  /// Reads so far, the pad last pressed first and when, the buttons each
  /// pad held at the last read, and the pads ignored until let go.
  int _reads = 0, _leadAt = -1000;
  int? _lead;
  final Map<int, Set<PadButton>> _held = {};
  final Set<int> _muted = {}, _echoLogged = {};

  /// How many reads (of [GamepadInput.tick]) after one pad's press another
  /// pad's press counts as its echo.
  static const echoReads = 3;

  /// One controller seen twice (a Wii U Pro read by SDL's own driver and
  /// again through an Xbox-style driver made for it, which goes by the
  /// letters: its top button, X, is the Xbox pad's left one) would press
  /// two buttons at once: Y would be camera and shuffle, A select and
  /// back. So when a pad starts pressing just as another did, it is taken
  /// for an echo and ignored until all its buttons are let go. Among pads
  /// pressing at the same moment, the one in use wins, then one with a
  /// layout of its own (not Xbox-style), then the first plugged in.
  void _dropEchoes(Map<int, Set<PadButton>> held, List<int> starting) {
    if (starting.isEmpty) return;
    final recent = _reads - _leadAt <= echoReads;
    final lead = _lead;
    if (recent && lead != null && held.containsKey(lead)) {
      for (final id in starting) {
        if (id != lead) _mute(id, held);
      }
      if (starting.contains(lead)) _leadAt = _reads;
      return;
    }
    if (recent && lead != null && !starting.contains(lead)) {
      // The pad in use let go already: a slower echo of its press.
      for (final id in starting) {
        _mute(id, held);
      }
      return;
    }
    int rank(int id) {
      if (id == lead) return 0;
      final t = _api?.type(id) ?? 0;
      return t == 2 || t == 3 ? 2 : 1; // XBOX360, XBOXONE
    }

    final winner =
        (starting.toList()..sort((a, b) {
              final r = rank(a).compareTo(rank(b));
              return r != 0 ? r : a.compareTo(b);
            }))
            .first;
    for (final id in starting) {
      if (id != winner) _mute(id, held);
    }
    if (winner != lead) {
      log?.call('SDL3: pressing on ${_api?.name(winner) ?? winner}');
    }
    _lead = winner;
    _leadAt = _reads;
  }

  void _mute(int id, Map<int, Set<PadButton>> held) {
    held.remove(id);
    if (_muted.add(id) && _echoLogged.add(id)) {
      log?.call(
        'SDL3: ${_api?.name(id) ?? id} pressed with another pad; '
        'ignored as its echo until let go',
      );
    }
  }

  /// Opens new gamepads and forgets the ones that went.
  void _reconcile(SdlGamepadApi api) {
    final ids = api.gamepads().toSet();
    for (final gone in _pads.keys.where((id) => !ids.contains(id)).toList()) {
      api.close(gone);
      _pads.remove(gone);
      _held.remove(gone);
      _muted.remove(gone);
      if (_lead == gone) _lead = null;
    }
    for (final id in ids) {
      if (_pads.containsKey(id) || !api.open(id)) continue;
      _pads[id] = sdlPadKind(api.type(id));
      log?.call('SDL3 gamepad: ${api.name(id)} (type ${api.type(id)})');
    }
    // A remap can change what a pad is.
    for (final id in _pads.keys) {
      _pads[id] = sdlPadKind(api.type(id));
    }
    final shadowed = sdlShadowedPads({
      for (final id in _pads.keys)
        id: (
          type: api.type(id),
          vendor: api.vendor(id),
          product: api.product(id),
        ),
    });
    for (final id in shadowed.difference(_shadowed)) {
      log?.call(
        'SDL3: ${api.name(id)} is also there as an Xbox pad; '
        'reading that one only',
      );
    }
    for (final id in _shadowed.difference(shadowed)) {
      if (!_pads.containsKey(id)) continue;
      log?.call('SDL3: no Xbox copy of ${api.name(id)} now; reading it');
    }
    for (final id in shadowed) {
      _held.remove(id);
      _muted.remove(id);
      if (_lead == id) _lead = null;
    }
    _shadowed = shadowed;
  }

  @override
  ({int sony, int others}) count() {
    // A shadowed pad is the same controller as its Xbox copy: counted once.
    final kinds = [
      for (final e in _pads.entries)
        if (!_shadowed.contains(e.key)) e.value,
    ];
    final sony = kinds.where((k) => k == PadKind.playstation).length;
    return (sony: sony, others: kinds.length - sony);
  }
}

/// The first of [sources] that opens is the only one read, so one pad is
/// never read twice (SDL3 first, then the older ways).
class FirstWorkingPadSource implements PadSource, PadAxesSource {
  FirstWorkingPadSource(this.sources);

  final List<PadSource> sources;
  PadSource? _used;

  /// The source that opened, if any.
  PadSource? get used => _used;

  @override
  bool open() {
    for (final s in sources) {
      if (s.open()) {
        _used = s;
        return true;
      }
    }
    return false;
  }

  @override
  PadKind? read(bool rescan, Set<PadButton> pressed) =>
      _used?.read(rescan, pressed);

  @override
  ({int sony, int others}) count() => _used?.count() ?? (sony: 0, others: 0);

  @override
  PadAxes? axes() {
    final s = _used;
    return s is PadAxesSource ? (s as PadAxesSource).axes() : null;
  }

  @override
  void close() {
    _used?.close();
    _used = null;
  }
}

// --- SDL3 through dart:ffi (SDL 3.2+; CI ships 3.4.x on Windows) ---

const _initJoystick = 0x200;
const _initGamepad = 0x2000;
const _eventGamepadAdded = 0x653;
const _eventGamepadRemoved = 0x654;
const _eventGamepadRemapped = 0x655;

/// sizeof(SDL_Event): a union padded to 128 bytes.
const _eventSize = 128;

typedef _Gp = Pointer<Void>;

/// [SdlGamepadApi] over the real SDL3 library.
class FfiSdlGamepads implements SdlGamepadApi {
  FfiSdlGamepads._(DynamicLibrary lib)
    : _setHint = lib
          .lookupFunction<
            Bool Function(Pointer<Utf8>, Pointer<Utf8>),
            bool Function(Pointer<Utf8>, Pointer<Utf8>)
          >('SDL_SetHint'),
      _initSub = lib.lookupFunction<Bool Function(Uint32), bool Function(int)>(
        'SDL_InitSubSystem',
      ),
      _quitSub = lib.lookupFunction<Void Function(Uint32), void Function(int)>(
        'SDL_QuitSubSystem',
      ),
      _getError = lib
          .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
            'SDL_GetError',
          ),
      _getVersion = lib.lookupFunction<Int32 Function(), int Function()>(
        'SDL_GetVersion',
      ),
      _free = lib
          .lookupFunction<
            Void Function(Pointer<Void>),
            void Function(Pointer<Void>)
          >('SDL_free'),
      _pollEvent = lib
          .lookupFunction<
            Bool Function(Pointer<Uint8>),
            bool Function(Pointer<Uint8>)
          >('SDL_PollEvent'),
      _getGamepads = lib
          .lookupFunction<
            Pointer<Uint32> Function(Pointer<Int32>),
            Pointer<Uint32> Function(Pointer<Int32>)
          >('SDL_GetGamepads'),
      _openGamepad = lib
          .lookupFunction<_Gp Function(Uint32), _Gp Function(int)>(
            'SDL_OpenGamepad',
          ),
      _closeGamepad = lib
          .lookupFunction<Void Function(_Gp), void Function(_Gp)>(
            'SDL_CloseGamepad',
          ),
      _gpType = lib.lookupFunction<Int32 Function(_Gp), int Function(_Gp)>(
        'SDL_GetGamepadType',
      ),
      _gpVendor = lib.lookupFunction<Uint16 Function(_Gp), int Function(_Gp)>(
        'SDL_GetGamepadVendor',
      ),
      _gpProduct = lib.lookupFunction<Uint16 Function(_Gp), int Function(_Gp)>(
        'SDL_GetGamepadProduct',
      ),
      _gpName = lib
          .lookupFunction<
            Pointer<Utf8> Function(_Gp),
            Pointer<Utf8> Function(_Gp)
          >('SDL_GetGamepadName'),
      _gpButton = lib
          .lookupFunction<Bool Function(_Gp, Int32), bool Function(_Gp, int)>(
            'SDL_GetGamepadButton',
          ),
      _gpAxis = lib
          .lookupFunction<Int16 Function(_Gp, Int32), int Function(_Gp, int)>(
            'SDL_GetGamepadAxis',
          );

  /// Where SDL3 is looked for, in order: `PAD_INPUT_SDL3` (a path), next
  /// to the app (Windows: SDL3.dll beside the .exe, as CI ships it with a
  /// windows/needs_sdl3 marker; Linux: the bundle's lib/), then the
  /// system's.
  static List<String> candidates() {
    final env = Platform.environment['PAD_INPUT_SDL3'];
    final exeDir = p.dirname(Platform.resolvedExecutable);
    return [
      if (env != null && env.isNotEmpty) env,
      if (Platform.isWindows) ...[p.join(exeDir, 'SDL3.dll'), 'SDL3.dll'],
      if (Platform.isLinux) ...[
        p.join(exeDir, 'lib', 'libSDL3.so.0'),
        'libSDL3.so.0',
        'libSDL3.so',
      ],
    ];
  }

  /// SDL3, or null if it isn't there (or is too old).
  static FfiSdlGamepads? load() {
    final List<String> where;
    try {
      where = candidates();
    } catch (_) {
      return null;
    }
    for (final c in where) {
      try {
        return FfiSdlGamepads._(DynamicLibrary.open(c));
      } catch (_) {
        // Not there, or missing a call: try the next.
      }
    }
    return null;
  }

  final bool Function(Pointer<Utf8>, Pointer<Utf8>) _setHint;
  final bool Function(int) _initSub;
  final void Function(int) _quitSub;
  final Pointer<Utf8> Function() _getError;
  final int Function() _getVersion;
  final void Function(Pointer<Void>) _free;
  final bool Function(Pointer<Uint8>) _pollEvent;
  final Pointer<Uint32> Function(Pointer<Int32>) _getGamepads;
  final _Gp Function(int) _openGamepad;
  final void Function(_Gp) _closeGamepad;
  final int Function(_Gp) _gpType;
  final int Function(_Gp) _gpVendor;
  final int Function(_Gp) _gpProduct;
  final Pointer<Utf8> Function(_Gp) _gpName;
  final bool Function(_Gp, int) _gpButton;
  final int Function(_Gp, int) _gpAxis;

  final Map<int, _Gp> _open = {};
  Pointer<Uint8>? _event;
  Pointer<Int32>? _count;
  bool _started = false;

  @override
  String get version {
    final v = _getVersion();
    return '${v ~/ 1000000}.${v ~/ 1000 % 1000}.${v % 1000}';
  }

  @override
  String lastError() {
    final s = _getError();
    return s == nullptr ? '' : s.toDartString();
  }

  @override
  bool init(Map<String, String> hints) {
    using((arena) {
      for (final e in hints.entries) {
        _setHint(
          e.key.toNativeUtf8(allocator: arena),
          e.value.toNativeUtf8(allocator: arena),
        );
      }
    });
    // Gamepads (and the joysticks under them) only: no video, no window.
    if (!_initSub(_initGamepad | _initJoystick)) return false;
    _started = true;
    _event = calloc<Uint8>(_eventSize);
    _count = calloc<Int32>();
    return true;
  }

  @override
  bool update() {
    final ev = _event;
    if (ev == null) return false;
    var changed = false;
    // SDL_PollEvent reads the controllers when the queue is empty; the
    // state is read directly, so the queue is only drained.
    var n = 0;
    while (n++ < 4096 && _pollEvent(ev)) {
      final type = ev.cast<Uint32>().value;
      if (type == _eventGamepadAdded ||
          type == _eventGamepadRemoved ||
          type == _eventGamepadRemapped) {
        changed = true;
      }
    }
    return changed;
  }

  @override
  List<int> gamepads() {
    final count = _count;
    if (count == null) return const [];
    count.value = 0;
    final ids = _getGamepads(count);
    if (ids == nullptr) return const [];
    final out = [for (var i = 0; i < count.value; i++) ids[i]];
    _free(ids.cast());
    return out;
  }

  @override
  bool open(int id) {
    final gp = _openGamepad(id);
    if (gp == nullptr) return false;
    _open[id] = gp;
    return true;
  }

  @override
  void close(int id) {
    final gp = _open.remove(id);
    if (gp != null) _closeGamepad(gp);
  }

  @override
  int type(int id) {
    final gp = _open[id];
    return gp == null ? 0 : _gpType(gp);
  }

  @override
  int vendor(int id) {
    final gp = _open[id];
    return gp == null ? 0 : _gpVendor(gp);
  }

  @override
  int product(int id) {
    final gp = _open[id];
    return gp == null ? 0 : _gpProduct(gp);
  }

  @override
  bool button(int id, int button) {
    final gp = _open[id];
    return gp != null && _gpButton(gp, button);
  }

  @override
  int axis(int id, int axis) {
    final gp = _open[id];
    return gp == null ? 0 : _gpAxis(gp, axis);
  }

  @override
  String name(int id) {
    final gp = _open[id];
    if (gp == null) return '';
    final s = _gpName(gp);
    return s == nullptr ? '' : s.toDartString();
  }

  @override
  void quit() {
    for (final id in _open.keys.toList()) {
      close(id);
    }
    // Only what init started (other SDL users in the app keep theirs).
    if (_started) _quitSub(_initGamepad | _initJoystick);
    _started = false;
    if (_event != null) calloc.free(_event!);
    if (_count != null) calloc.free(_count!);
    _event = null;
    _count = null;
  }
}
