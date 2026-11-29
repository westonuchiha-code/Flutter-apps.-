import 'package:app_shell/app_shell.dart';
import 'package:material_ui/material_ui.dart';

import 'src/ui/editor_page.dart';

export 'src/ui/editor_page.dart' show HomePage;

const appConfig = AppShellConfig(
  id: 'comic_maker',
  name: 'Pixel Comic Maker',
  version: '0.1.0',
  description:
      'Pixel art comics: page layouts with draggable gutters, Asset Locker '
      'sprites and backgrounds, speech and thought balloons, captions and '
      'sound effects in pixel fonts, palette lock and old-hardware finishes. '
      'Exports PNG pages, .cbz comic books and GIFs.',
  accent: Color(0xFFE85D3A),
);

void main() => runShellApp(appConfig, (_) => const HomePage());
