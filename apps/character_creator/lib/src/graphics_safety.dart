// Graphics safety: the "Graphics: Normal / Gentle" setting, the switches
// that bisect a graphics-driver crash (environment variables), and the
// gate that keeps texture uploads and off-screen pictures apart.
//
// The owner's PC (NVIDIA RTX 5070, D3D11 through ANGLE) crashed inside
// the driver while the character was rebuilt (new textures) and option
// pictures were rendered off screen at the same time. Gentle mode makes
// the app do less of that at once; the crash catcher calls
// [GraphicsSafety.enableGentle] after a graphics-driver crash.
import 'dart:async';
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';

/// The setting (Settings page): Normal or Gentle graphics.
const graphicsSetting = ChoiceSetting(
  key: 'graphics',
  title: 'Graphics',
  subtitle:
      'Gentle: for graphics drivers that crash or freeze. Fewer pictures '
      'made at once, option pictures made more slowly.',
  defaultValue: 'normal',
  choices: {'normal': 'Normal', 'gentle': 'Gentle'},
);

/// Switches read from the environment at start, to find which piece of
/// GPU work trips a driver (see SELF_TEST.md). Defaults: everything on.
class GpuToggles {
  GpuToggles({
    this.lowRes = true,
    this.thumbs = true,
    this.serial = false,
    this.merge = true,
    this.textureCache = true,
    this.lowResImage = false,
    this.gentle = false,
  });

  /// From CREATOR_* variables (missing ones keep the defaults).
  factory GpuToggles.fromEnvironment([Map<String, String>? env]) {
    final e = env ?? Platform.environment;
    bool flag(String name, bool fallback) {
      final v = e[name]?.trim().toLowerCase();
      if (v == null || v.isEmpty) return fallback;
      return !(v == '0' || v == 'false' || v == 'off' || v == 'no');
    }

    return GpuToggles(
      lowRes: flag('CREATOR_LOWRES', true),
      thumbs: flag('CREATOR_THUMBS', true),
      serial: flag('CREATOR_SERIAL', false),
      merge: flag('CREATOR_MERGE', true),
      textureCache: flag('CREATOR_TEXCACHE', true),
      lowResImage: (e['CREATOR_LOWRES_MODE'] ?? '').toLowerCase() == 'image',
      gentle: flag('CREATOR_GENTLE', false),
    );
  }

  /// CREATOR_LOWRES=0: the PS1 look without its low-resolution picture
  /// (full resolution: no off-screen layer or image at all).
  final bool lowRes;

  /// CREATOR_THUMBS=0: no off-screen option pictures (thumbnails, mood and
  /// pose pictures, ride pictures).
  final bool thumbs;

  /// CREATOR_SERIAL=1: never build a character's textures while an option
  /// picture is being rendered (and the other way round).
  final bool serial;

  /// CREATOR_MERGE=0: draw triangles strictly in depth order, one draw
  /// call per change of texture (the engine's old way).
  final bool merge;

  /// CREATOR_TEXCACHE=0: upload every texture anew (no reuse by pixels).
  final bool textureCache;

  /// CREATOR_LOWRES_MODE=image: the old low-resolution path, a new GPU
  /// image every frame (to confirm it was the trigger).
  final bool lowResImage;

  /// CREATOR_GENTLE=1: start in Gentle graphics whatever the setting says.
  final bool gentle;

  String describe() =>
      'lowRes=${lowRes ? 1 : 0} lowResMode=${lowResImage ? 'image' : 'layer'} '
      'thumbs=${thumbs ? 1 : 0} serial=${serial ? 1 : 0} '
      'merge=${merge ? 1 : 0} texCache=${textureCache ? 1 : 0} '
      'gentle=${GraphicsSafety.gentle ? 1 : 0}'
      '${GraphicsSafety.gentle && GraphicsSafety.reason != null ? ' (${GraphicsSafety.reason})' : ''}';
}

/// Normal or Gentle graphics for the whole app, and what each means for
/// the engine. Bound to the setting by the app ([bind]); anything (the
/// crash catcher) may call [enableGentle].
abstract final class GraphicsSafety {
  /// The toggles in effect (from the environment at start).
  static GpuToggles toggles = GpuToggles();

  /// True in Gentle mode.
  static bool get gentle => mode.value;

  /// Gentle (true) or Normal; listen to hear changes.
  static final mode = ValueNotifier<bool>(false);

  /// Why Gentle was switched on by the app itself (null: by the user, or
  /// not on).
  static String? reason;

  static SettingsStore? _settings;
  static bool _pendingGentle = false;

  /// Reads the toggles from the environment and applies them (call once,
  /// before the app runs).
  static void loadEnvironment([Map<String, String>? env]) {
    toggles = GpuToggles.fromEnvironment(env);
    if (toggles.gentle) {
      reason ??= 'CREATOR_GENTLE';
      mode.value = true;
    }
    _apply();
  }

  /// The app's services: the Graphics setting is followed and the
  /// recovery file goes to its storage.
  static void attach(ShellServices services) {
    bind(services.settings);
    _bigGpuCache();
    CreatorRecovery.storage ??= services.storage;
  }

  static bool _cacheSet = false;

  /// A bigger cache of the graphics engine's own textures and render
  /// targets on Windows: fewer freed and remade while the character
  /// changes (each new character and option picture needs some), which the
  /// owner's NVIDIA driver crashed on.
  static void _bigGpuCache() {
    if (_cacheSet || !Platform.isWindows) return;
    _cacheSet = true;
    unawaited(
      SystemChannels.skia
          .invokeMethod<void>('Skia.setResourceCacheMaxBytes', 768 << 20)
          .catchError((Object _) {}),
    );
  }

  /// Follows [settings]' Graphics choice (the app calls this whenever its
  /// settings are at hand; calling it again is harmless).
  static void bind(SettingsStore settings) {
    if (!identical(_settings, settings)) {
      _settings?.removeListener(_fromSettings);
      _settings = settings..addListener(_fromSettings);
      if (_pendingGentle) {
        _pendingGentle = false;
        settings.set(graphicsSetting, 'gentle');
      }
    }
    _fromSettings();
  }

  static void _fromSettings() {
    final s = _settings;
    if (s == null) return;
    final on = s.get(graphicsSetting) == 'gentle' || toggles.gentle;
    if (on != mode.value) {
      if (!on) reason = null;
      mode.value = on;
      _apply();
    }
  }

  /// Switches Gentle graphics on (and saves it in the setting, so the
  /// next start is gentle too). The crash catcher calls this after a
  /// graphics-driver crash; [reason] is shown in logs.
  static void enableGentle(String reason) {
    GraphicsSafety.reason = reason;
    debugPrint('Graphics: Gentle ($reason)');
    final s = _settings;
    if (s != null) {
      if (s.get(graphicsSetting) != 'gentle') {
        s.set(graphicsSetting, 'gentle');
      }
    } else {
      _pendingGentle = true;
    }
    if (!mode.value) {
      mode.value = true;
      _apply();
    }
  }

  /// Graphics-driver files (lower case prefixes): NVIDIA D3D11/OpenGL,
  /// AMD, Intel, and Direct3D/DXGI themselves.
  static const driverModules = [
    'nvwgf2um',
    'nvoglv',
    'atidxx',
    'amdxx',
    'igd10',
    'igdumd',
    'd3d11',
    'dxgi',
  ];

  /// Whether [module] (a crash's faulting module) is a graphics driver.
  static bool isDriverModule(String? module) {
    final m = module?.toLowerCase().trim();
    if (m == null || m.isEmpty) return false;
    return driverModules.any(m.startsWith);
  }

  /// The note the crash dialog shows when [afterCrash] switched modes.
  static const switchedNote =
      'Switched to Gentle graphics after a graphics-driver crash. '
      'Change it in Settings.';

  /// The note when the picture froze inside the driver.
  static const frozeNote =
      'Switched to Gentle graphics after the graphics driver froze the '
      'picture. Change it in Settings.';

  /// At start, with the last run's report: a native crash inside a
  /// graphics driver, or a frozen picture whose hang report has a thread
  /// busy inside one (its top frame in the driver), switches Gentle on
  /// (saved) and adds a note to the report's dialog. Returns whether it
  /// did.
  static bool afterCrash(CrashReport report, [ShellServices? services]) {
    final module = report.faultingModule;
    final String why, note;
    if (isDriverModule(module)) {
      why = 'graphics-driver crash in $module';
      note = switchedNote;
    } else {
      final busy = report.hangTopModules.where(isDriverModule);
      if (busy.isEmpty) return false;
      why = 'picture froze inside ${busy.first}';
      note = frozeNote;
    }
    if (services != null) attach(services);
    final was = gentle;
    enableGentle(why);
    if (!was) report.notes.add(note);
    return true;
  }

  /// Back to Normal (the user's choice; tests).
  static void disableGentle() {
    _settings?.set(graphicsSetting, 'normal');
    _pendingGentle = false;
    reason = null;
    if (mode.value && !toggles.gentle) {
      mode.value = false;
      _apply();
    }
  }

  /// Sets the engine's knobs for the mode and toggles.
  static void _apply() {
    Renderer.lowResMode = toggles.lowResImage
        ? LowResMode.image
        : LowResMode.layer;
    Renderer.mergeBatches = toggles.merge;
    TextureCache.instance
      ..enabled = toggles.textureCache
      ..maxUploads = gentle ? 1 : 0
      ..uploadGap = gentle ? const Duration(milliseconds: 20) : Duration.zero;
  }

  /// Whether off-screen option pictures are made at all.
  static bool get thumbsEnabled => toggles.thumbs;

  /// Whether texture builds and off-screen pictures take turns.
  static bool get serial => toggles.serial || gentle;

  /// The preview's options for [look] (the look's low resolution
  /// dropped with CREATOR_LOWRES=0).
  static RenderOptions stage(FacetLook look) {
    final o = look.render.copyWith(fog: false);
    return toggles.lowRes ? o : o.copyWith(lowRes: 0);
  }

  /// The low resolution for an option picture in [look], where [lowRes]
  /// is the PS1 look's: scaled with the look's own (240 → 480 doubles it),
  /// 0 for Clean and with CREATOR_LOWRES=0.
  static int thumbLowRes(FacetLook look, int lowRes) {
    final own = look.render.lowRes;
    if (own == 0 || !toggles.lowRes) return 0;
    final ps1 = FacetLook.ps1.render.lowRes;
    return own == ps1 ? lowRes : (lowRes * own / ps1).round();
  }

  // ---------------------------------------------------------------- gate

  static Future<void> _gate = Future.value();
  static int _stageBusy = 0;
  static final _stageIdle = <Completer<void>>[];

  /// Runs [work] (a character's textures being built, or an option picture
  /// rendered): in turn with the others when [serial], else at once.
  static Future<T> gpuWork<T>(Future<T> Function() work) {
    if (!serial) return work();
    final done = Completer<void>();
    final before = _gate;
    _gate = done.future;
    return before.then((_) => work()).whenComplete(done.complete);
  }

  /// The preview starts (true) or stops (false) building a character:
  /// option pictures wait until it is done (the preview comes first).
  static void stageBusy(bool busy) {
    if (busy) _lastBuild = DateTime.now();
    _stageBusy = (_stageBusy + (busy ? 1 : -1)).clamp(0, 1 << 20);
    if (_stageBusy == 0) {
      for (final c in _stageIdle) {
        c.complete();
      }
      _stageIdle.clear();
    }
  }

  /// Waits before an option picture is made: while the preview is
  /// building, and in Gentle mode a little more (pictures come slowly).
  /// When the preview last started building a character.
  static DateTime? _lastBuild;

  /// How long the preview must have been still before option pictures
  /// are made (randomise pressed again and again: one set of pictures for
  /// the character that stays, not one per press). The owner's NVIDIA
  /// driver crashed while pictures were remade on every randomise.
  static const quietBeforeThumbs = Duration(milliseconds: 900);

  static Future<void> beforeThumb() async {
    // (Bounded: pictures still come after 30 s of non-stop changes.)
    for (var i = 0; i < 100; i++) {
      final last = _lastBuild;
      if (last == null) break;
      final wait = quietBeforeThumbs - DateTime.now().difference(last);
      if (wait <= Duration.zero) break;
      await Future<void>.delayed(wait);
    }
    if (_stageBusy > 0) {
      final c = Completer<void>();
      _stageIdle.add(c);
      // (Never stuck for good: a preview that never finishes still lets
      // pictures through after a while.)
      await c.future.timeout(const Duration(seconds: 3), onTimeout: () {});
    }
    if (gentle) await Future<void>.delayed(const Duration(milliseconds: 120));
  }
}

/// Saves the character being made right now, without asking (a frame
/// watchdog calls [saveNow] when the picture stops, so a freeze or a
/// driver crash never loses work). Written to the app's storage as
/// [fileName]; [load] reads it back.
abstract final class CreatorRecovery {
  static const fileName = 'recovery_character.json';

  /// Where the design comes from (the home screen registers itself).
  static Map<String, Object?>? Function()? source;
  static AppStorage? storage;

  /// Writes the current design now; false if there is none to write.
  static Future<bool> saveNow({String reason = 'watchdog'}) async {
    final s = storage, get = source;
    final json = get?.call();
    if (s == null || json == null) return false;
    try {
      await s.writeJson(fileName, {
        'savedAt': DateTime.now().toIso8601String(),
        'reason': reason,
        'design': json,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The design saved by [saveNow], if any.
  static Future<Map<String, Object?>?> load() async {
    final j = await storage?.readJson(fileName);
    if (j is! Map) return null;
    final d = j['design'];
    return d is Map ? d.cast<String, Object?>() : null;
  }
}

/// Finds the first state of type [T] in the running app (the self-test and
/// recovery use it without the screens knowing).
T? findState<T extends State>() {
  T? found;
  void visit(Element e) {
    if (found != null) return;
    if (e is StatefulElement && e.state is T) {
      found = e.state as T;
      return;
    }
    e.visitChildren(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}
