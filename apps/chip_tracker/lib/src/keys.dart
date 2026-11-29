// The computer keyboard as a piano, tracker style: the bottom letter row
// (Z–M, with S D G H J as sharps) is one octave, the top row (Q–P, with
// 2 3 5 6 7 9 0 as sharps) the next. By physical key, so it works on any
// keyboard layout.
import 'package:flutter/services.dart';

final Map<PhysicalKeyboardKey, int> pianoKeyMap = {
  // Lower octave.
  PhysicalKeyboardKey.keyZ: 0,
  PhysicalKeyboardKey.keyS: 1,
  PhysicalKeyboardKey.keyX: 2,
  PhysicalKeyboardKey.keyD: 3,
  PhysicalKeyboardKey.keyC: 4,
  PhysicalKeyboardKey.keyV: 5,
  PhysicalKeyboardKey.keyG: 6,
  PhysicalKeyboardKey.keyB: 7,
  PhysicalKeyboardKey.keyH: 8,
  PhysicalKeyboardKey.keyN: 9,
  PhysicalKeyboardKey.keyJ: 10,
  PhysicalKeyboardKey.keyM: 11,
  PhysicalKeyboardKey.comma: 12,
  PhysicalKeyboardKey.keyL: 13,
  PhysicalKeyboardKey.period: 14,
  PhysicalKeyboardKey.semicolon: 15,
  PhysicalKeyboardKey.slash: 16,
  // Upper octave.
  PhysicalKeyboardKey.keyQ: 12,
  PhysicalKeyboardKey.digit2: 13,
  PhysicalKeyboardKey.keyW: 14,
  PhysicalKeyboardKey.digit3: 15,
  PhysicalKeyboardKey.keyE: 16,
  PhysicalKeyboardKey.keyR: 17,
  PhysicalKeyboardKey.digit5: 18,
  PhysicalKeyboardKey.keyT: 19,
  PhysicalKeyboardKey.digit6: 20,
  PhysicalKeyboardKey.keyY: 21,
  PhysicalKeyboardKey.digit7: 22,
  PhysicalKeyboardKey.keyU: 23,
  PhysicalKeyboardKey.keyI: 24,
  PhysicalKeyboardKey.digit9: 25,
  PhysicalKeyboardKey.keyO: 26,
  PhysicalKeyboardKey.digit0: 27,
  PhysicalKeyboardKey.keyP: 28,
};

/// The note a key plays at [octave] (C-[octave] on Z), or null.
int? noteForKey(PhysicalKeyboardKey key, int octave) {
  final semis = pianoKeyMap[key];
  if (semis == null) return null;
  final n = (octave + 1) * 12 + semis;
  return n >= 12 && n <= 119 ? n : null;
}

/// Hex digit typed on [key] (0–9, A–F), or null.
int? hexForKey(LogicalKeyboardKey key) {
  final l = key.keyLabel;
  if (l.length != 1) return null;
  return int.tryParse(l, radix: 16);
}

/// Shown in the help.
const keyHelp = [
  ('Z S X D C V G B H N J M', 'notes, lower octave'),
  ('Q 2 W 3 E R 5 T 6 Y 7 U I 9 O 0 P', 'notes, upper octave'),
  ('1', 'note release (===)'),
  ('\\  or  `', 'note cut (---)'),
  ('Numpad / *  or  F1 F2', 'octave down / up'),
  ('Arrows, Tab, PgUp/PgDn, Home/End', 'move'),
  ('Shift + arrows', 'select'),
  ('Delete / Backspace', 'clear / clear and pull up'),
  ('Insert', 'push down'),
  ('Ctrl+C / X / V', 'copy / cut / paste'),
  ('Ctrl+Up / Down (+Shift: octave)', 'transpose'),
  ('Ctrl+Z / Ctrl+Y', 'undo / redo'),
  ('Space', 'play / stop'),
  ('F5 / F6 / F7 / F8', 'play song / pattern / from row / stop'),
  ('Ctrl+S', 'save to the Asset Locker'),
];
