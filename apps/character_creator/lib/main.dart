import 'package:app_shell/app_shell.dart';
import 'package:material_ui/material_ui.dart';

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

const appConfig = AppShellConfig(
  id: 'character_creator',
  name: 'Character Creator',
  version: '0.1.0',
  description:
      'Make characters from every part, colour and outfit of the base set: '
      'a live 3D preview, saved to the Asset Locker for the other apps.',
  accent: Color(0xFFFF7A1A),
  defaultThemeMode: ThemeMode.dark,
  settings: [menuSoundsSetting, musicSetting, musicVolumeSetting],
);

void main() => runShellApp(appConfig, (_) => const CreatorApp());

/// The creator with its services: models built in the background, the
/// option pictures, the menu sounds.
class CreatorApp extends StatefulWidget {
  const CreatorApp({super.key, this.factory, this.thumbs, this.sfx, this.home});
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
