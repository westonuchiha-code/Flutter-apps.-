// The look (PS1, 360, 480, 720, 1080 or Clean) is remembered between runs:
// a big TV may want the clean one every time. Select / View steps through
// them, wrapping from Clean back to PS1.
import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';

const lookSetting = ChoiceSetting(
  key: 'look',
  title: 'Look',
  subtitle:
      'From PS1 (240 lines, wobbly, chunky pixels) up through 360, 480, '
      '720 and 1080 lines to Clean (smooth, for big TVs). Select / View on '
      'the controller steps through them.',
  defaultValue: 'ps1',
  // FacetLook's names and labels, in its order (a test checks they match).
  choices: {
    'ps1': 'PS1',
    'r360': '360',
    'r480': '480',
    'r720': '720',
    'r1080': '1080',
    'clean': 'Clean',
  },
);

/// The saved look ('ps1' and 'clean' from older versions still load).
FacetLook savedLook(SettingsStore s) => FacetLook.named(s.get(lookSetting));

void saveLook(SettingsStore s, FacetLook look) => s.set(lookSetting, look.name);
