import 'dart:async';
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart' show leftStickAsDpad;
import 'package:window_manager/window_manager.dart';

import 'src/home.dart';
import 'src/render.dart';
import 'src/sfx.dart';
import 'src/theme.dart';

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
  ],
);

void main() {
  // The d-pad moves through the menus; the sticks are the camera (the
  // left one zooms and turns: see CreatorInput's _steer).
  leftStickAsDpad = false;
  runShellApp(appConfig, (_) => const CreatorApp(manageWindow: true));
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

  bool? _full;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.manageWindow) HardwareKeyboard.instance.addHandler(_onKey);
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
    _sfx ??= widget.sfx ?? Sfx();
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
      child: widget.home ?? CreatorHome(sfx: _sfx),
    ),
  );
}
