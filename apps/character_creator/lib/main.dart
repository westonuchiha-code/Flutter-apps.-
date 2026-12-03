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

const appConfig = AppShellConfig(
  id: 'character_creator',
  name: 'Character Creator',
  version: '0.1.0',
  description:
      'Make characters from every part, colour and outfit of the base set: '
      'a live 3D preview, saved to the Asset Locker for the other apps.',
  accent: Color(0xFFFF7A1A),
  defaultThemeMode: ThemeMode.dark,
  settings: [menuSoundsSetting],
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

class _CreatorAppState extends State<CreatorApp> {
  late final ModelFactory factory = widget.factory ?? ModelFactory();
  late final ThumbCache thumbs = widget.thumbs ?? ThumbCache(factory);
  Sfx? _sfx;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = Shell.of(context).settings;
    _sfx ??= widget.sfx ?? Sfx();
    _sfx!.enabled = settings.get(menuSoundsSetting);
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
