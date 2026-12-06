import 'dart:async';
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart' show leftStickAsDpad;
import 'package:window_manager/window_manager.dart';

import 'src/weapons/weapon_controller.dart';
import 'src/backdrops/backdrop.dart';
import 'src/controller.dart';
import 'src/graphics_safety.dart';
import 'src/look_setting.dart';
import 'src/home.dart';
import 'src/render.dart';
import 'src/rides/ride_controller.dart';
import 'src/self_test.dart';
import 'src/sfx.dart';
import 'src/theme.dart';
import 'src/ui_scale.dart';

const menuSoundsSetting = BoolSetting(
  key: 'menuSounds',
  title: 'Menu sounds',
  defaultValue: true,
);

const musicSetting = BoolSetting(
  key: 'menuMusic',
  title: 'Menu music',
  defaultValue: true,
);

const musicVolumeSetting = SliderSetting(
  key: 'menuMusicVolume',
  title: 'Music volume',
  defaultValue: 0.6,
  divisions: 10,
);

const fullscreenSetting = BoolSetting(
  key: 'fullscreen',
  title: 'Full screen',
  subtitle: 'Fill the screen (F11 switches it on the PC)',
  defaultValue: true,
);

const appConfig = AppShellConfig(
  id: 'character_creator',
  name: 'Character Creator',
  version: '0.1.0',
  description:
      'Make characters from every part, colour and outfit of the base set: '
      'a live 3D preview, saved to the Asset Locker for the other apps.',
  accent: Color(0xFFFF7A1A),
  defaultThemeMode: ThemeMode.dark,
  settings: [
    fullscreenSetting,
    menuSoundsSetting,
    musicSetting,
    musicVolumeSetting,
    graphicsSetting,
    lookSetting,
    backdropSetting,
    textSizeSetting,
  ],
  appBuilder: UiScale.wrap,
);

void main([List<String> args = const []]) {
  // The d-pad moves through the menus; the sticks are the camera (the
  // left one zooms and turns: see CreatorInput's _steer).
  leftStickAsDpad = false;
  SelfTest.boot(args);
  runShellApp(
    appConfig,
    (_) => const CreatorApp(manageWindow: true),
    // A crash inside the graphics driver last time: Gentle from now on.
    onLastCrash: GraphicsSafety.afterCrash,
  );
}

/// The creator with its services: models built in the background, the
/// option pictures, the menu sounds.
class CreatorApp extends StatefulWidget {
  const CreatorApp({
    super.key,
    this.factory,
    this.thumbs,
    this.sfx,
    this.home,
    this.manageWindow = false,
  });

  /// Full screen and the F11 key (the real app; tests leave the window be).
  final bool manageWindow;
  final ModelFactory? factory;
  final ThumbCache? thumbs;
  final Sfx? sfx;

  /// The screen (a test's own); [CreatorHome] if not given.
  final Widget? home;

  @override
  State<CreatorApp> createState() => _CreatorAppState();
}

class _CreatorAppState extends State<CreatorApp> with WidgetsBindingObserver {
  late final ModelFactory factory = widget.factory ?? ModelFactory();
  late final ThumbCache thumbs = widget.thumbs ?? ThumbCache(factory);
  Sfx? _sfx;

  // Made here (not in CreatorHome) so their changes go into the crash
  // catcher's breadcrumbs (app_shell's Breadcrumbs).
  final _character = CreatorController();
  final _ride = RideController();
  final _weapon = WeaponController();

  bool? _full;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.manageWindow) HardwareKeyboard.instance.addHandler(_onKey);
    noteDesignChanges(
      'character',
      _character,
      () => _character.design.toJson(),
      () => _character.preview?.toJson(),
      () => _character.problem,
    );
    noteDesignChanges(
      'ride',
      _ride,
      () => _ride.design.toJson(),
      () => _ride.preview?.toJson(),
      () => _ride.problem,
    );
    noteDesignChanges(
      'weapon',
      _weapon,
      () => _weapon.design.toJson(),
      () => _weapon.preview?.toJson(),
      () => null,
    );
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.f11) {
      return false;
    }
    final settings = Shell.of(context).settings;
    settings.set(fullscreenSetting, !settings.get(fullscreenSetting));
    return true;
  }

  /// Fills the screen: a borderless full-screen window on the PC, the
  /// system bars hidden on Android (a swipe brings them back for a moment).
  Future<void> _applyFullscreen(bool full) async {
    try {
      if (Platform.isWindows || Platform.isLinux) {
        await windowManager.ensureInitialized();
        await windowManager.setFullScreen(full);
      } else if (Platform.isAndroid) {
        await SystemChrome.setEnabledSystemUIMode(
          full ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.manageWindow) HardwareKeyboard.instance.removeHandler(_onKey);
    _sfx?.setMusic(false, 0);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The menu loop stops while the app is in the background.
    _sfx?.setPaused(
      state == AppLifecycleState.paused || state == AppLifecycleState.hidden,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = Shell.of(context).settings;
    GraphicsSafety.attach(Shell.of(context));
    _sfx ??= widget.sfx ?? NotedSfx();
    final full = settings.get(fullscreenSetting);
    if (widget.manageWindow && full != _full) {
      _full = full;
      unawaited(_applyFullscreen(full));
    }
    _sfx!.enabled = settings.get(menuSoundsSetting);
    _sfx!.setMusic(
      settings.get(musicSetting),
      settings.get(musicVolumeSetting),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Cc.theme(),
    child: Studio(
      factory: factory,
      thumbs: thumbs,
      child:
          widget.home ??
          CreatorHome(
            sfx: _sfx,
            controller: _character,
            rideController: _ride,
            weaponController: _weapon,
          ),
    ),
  );
}

/// Notes each change to a design (what changed), each option being looked
/// at on the big model, and each change refused, as breadcrumbs for crash
/// reports.
void noteDesignChanges(
  String what,
  Listenable changes,
  Map<String, Object?> Function() design,
  Map<String, Object?>? Function() preview,
  String? Function() problem,
) {
  var last = design();
  Map<String, Object?>? lastPreview;
  changes.addListener(() {
    try {
      final d = design();
      final change = Breadcrumbs.describeChange(last, d);
      if (change.isNotEmpty) Breadcrumbs.note('$what: $change');
      last = d;
      final p = preview();
      if (p != null && Breadcrumbs.describeChange(lastPreview, p).isNotEmpty) {
        Breadcrumbs.note('$what preview: ${Breadcrumbs.describeChange(d, p)}');
      }
      lastPreview = p;
      final refused = problem();
      if (refused != null) Breadcrumbs.note('$what refused: $refused');
    } catch (_) {}
  });
}

/// The menu sounds, each noted as a breadcrumb (a sound starting is one
/// of the native calls a crash report wants to see).
class NotedSfx extends Sfx {
  @override
  void play(Blip b) {
    if (b != Blip.move) Breadcrumbs.note('sound ${b.name}');
    super.play(b);
  }

  @override
  void setMusic(bool on, double volume) {
    Breadcrumbs.note('music ${on ? 'on' : 'off'} ${volume.toStringAsFixed(1)}');
    super.setMusic(on, volume);
  }

  @override
  void setPaused(bool paused) {
    Breadcrumbs.note('music ${paused ? 'paused' : 'playing'}');
    super.setPaused(paused);
  }
}
