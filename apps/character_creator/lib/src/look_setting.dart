// The look (PS1 or Clean) is remembered between runs: a big TV may want
// the clean one every time. Select / View switches it.
import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart';

const lookSetting = ChoiceSetting(
  key: 'look',
  title: 'Look',
  subtitle:
      'PS1: low resolution and chunky pixels. Clean: smooth, for big '
      'TVs. Select / View on the controller switches it.',
  defaultValue: 'ps1',
  choices: {'ps1': 'PS1', 'clean': 'Clean'},
);

FacetLook savedLook(SettingsStore s) =>
    s.get(lookSetting) == 'clean' ? FacetLook.clean : FacetLook.ps1;

void saveLook(SettingsStore s, FacetLook look) =>
    s.set(lookSetting, look == FacetLook.clean ? 'clean' : 'ps1');
