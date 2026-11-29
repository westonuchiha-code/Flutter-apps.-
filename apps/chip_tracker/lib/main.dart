import 'package:app_shell/app_shell.dart';
import 'package:material_ui/material_ui.dart';

import 'src/ui/home.dart';

const appConfig = AppShellConfig(
  id: 'chip_tracker',
  name: 'Chip Tracker',
  version: '0.1.0',
  description:
      'Write songs for the real channels of old sound chips: Game Boy, NES, '
      'Commodore 64, ZX Spectrum, Master System, Atari 2600, Namco arcade, '
      'Genesis FM and every chip added to chip_synth. Patterns, order list, '
      'instruments with envelopes, classic effects at the machine\'s frame '
      'rate, WAV and MP3 export.',
  accent: Color(0xFF3AC2A0),
);

void main() => runShellApp(appConfig, (_) => const HomePage());
