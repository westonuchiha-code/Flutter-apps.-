// Track 3, "Grassland Glide": the first level. D major (the last chorus
// and the ending in E), 150 BPM (timer driver at 60 Hz, 6 frames a row,
// 4 rows a beat), 96 bars:
//
//   bar  0 Intro    pads swell, celesta teases the hook, arps; bass and
//                   drums from bar 4, snare roll into...
//   bar  8 A        the hook on the C64 lead (with its echo voice), AdLib
//                   piano on the off-beats, slap bass bouncing in octaves
//   bar 24 B        the chorus: lifts to IV, brass stabs, harmony voice,
//                   16th hats, SCC arps
//   bar 40 A'       the hook again with an SCC counter-melody
//   bar 56 Bridge   to B-flat (bVI): drums drop out, SNES flute takes the
//                   tune over strings, half-time groove builds, B7...
//   bar 72 B'       ...the chorus a tone up in E, everything in
//   bar 88 Outro    the hook in E, then bVI - bVII - I hits and a button
//                   ending on bar 94 (bar 95 is the ring-out)
//
// The order list loops back to A (bar 8), so the song loops like a level.
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart';

const title = 'Grassland Glide';
const trackNumber = 3;

// Sections (bars).
const intro = 0, secA = 8, secB = 24, secA2 = 40, bridge = 56, secB2 = 72;
const outro = 88, endBar = 96;
const totalRows = endBar * rowsPerBar;
const loopRow = secA * rowsPerBar;

const _introChords = 'D | G/D | Em7 | A7sus | D | G/D | Em7 | A7';
const _aChords =
    'D | G/D | Bm7 | G A | D | F#m7 B7 | Em7 | A7sus A7 | '
    'D | G | Bm | G A | Gmaj7 | F#m7 Bm7 | Em7 A7 | D';
const _bChords =
    'G | A | F#m7 | Bm7 | Em7 | A | D/F# G | A7 | '
    'G | A | F#m7 B7 | Em7 | Gm6 | D/F# B7 | Em7 A7 | D';
const _bridgeChords =
    'Bbmaj7 | C | Am7 | Dm7 | Bbmaj7 | C | Dm7 | Dm7/C | '
    'Gm7 | C7 | Fmaj7 | Bbmaj7 | F#m7b5 | B7 | B7 | B7';
const _outroChords = 'A | B | G#m7 C#m7 | F#m7 B7 | C | D | E | E';

final chords = [
  ...chordBars(_introChords, intro),
  ...chordBars(_aChords, secA),
  ...chordBars(_bChords, secB),
  ...chordBars(_aChords, secA2),
  ...chordBars(_bridgeChords, bridge),
  ...chordBars(_bChords, secB2, transpose: 2),
  ...chordBars(_outroChords, outro),
];

// --- Melodies (lengths in rows = 16th notes) ------------------------------

const _hook =
    'A4:2 D5:2 F#5:3 E5:1 D5:2 E5:2 F#5:4 '
    'G5:3 F#5:1 E5:2 D5:2 B4:6 A4:2 '
    'B4:2 D5:2 F#5:2 A5:4 G5:2 F#5:2 E5:2 '
    'D5:3 E5:3 F#5:2 E5:4 C#5:4 '
    'A4:2 D5:2 F#5:3 E5:1 D5:2 E5:2 F#5:2 A5:2 '
    'C#6:3 B5:1 A5:2 F#5:2 D#5:3 F#5:1 A5:2 B5:2 '
    'G5:4 F#5:2 E5:2 B4:2 D5:2 E5:4 '
    'E5:6 D5:2 C#5:2 E5:2 A4:4';
const _hook2 =
    'A4:2 D5:2 F#5:3 E5:1 D5:2 E5:2 F#5:4 '
    'B5:3 A5:1 G5:2 F#5:2 G5:4 D5:4 '
    'F#5:2 B5:2 D6:3 C#6:1 B5:2 A5:2 F#5:4 '
    'G5:3 F#5:3 E5:2 E5:2 F#5:2 G5:2 A5:2 '
    'B5:6 A5:2 F#5:4 D5:4 '
    'E5:3 F#5:3 A5:2 D5:3 F#5:3 B5:2 '
    'G5:4 F#5:2 E5:2 C#5:2 E5:2 G5:2 E5:2 '
    'D5:8 r:2 D5:2 E5:2 F#5:2';
const _chorus =
    'G5:3 A5:3 B5:4 A5:2 G5:2 D5:2 '
    'E5:3 F#5:3 A5:4 G5:2 F#5:2 E5:2 '
    'F#5:3 A5:3 C#6:6 B5:2 A5:2 '
    'B5:8 A5:2 F#5:2 D5:2 E5:2 '
    'G5:3 F#5:3 E5:4 D5:2 E5:2 G5:2 '
    'A5:3 G5:3 E5:2 C#5:8 '
    'F#5:3 A5:3 D6:2 D6:3 B5:3 G5:2 '
    'A5:8 G5:2 F#5:2 E5:2 C#5:2 '
    'G5:3 A5:3 B5:4 A5:2 G5:2 D6:2 '
    'C#6:3 B5:3 A5:4 E5:2 F#5:2 G5:2 '
    'A5:3 F#5:3 C#6:2 D#6:3 B5:3 F#5:2 '
    'G5:6 F#5:2 E5:2 F#5:2 G5:2 B5:2 '
    'Bb5:6 A5:2 G5:4 E5:4 '
    'F#5:6 A5:2 B5:4 D#5:4 '
    'E5:3 G5:3 B5:2 A5:2 G5:2 F#5:2 E5:2 '
    'D5:12 r:4';
const _bridgeTune =
    'D5:6 F5:2 A5:8 '
    'G5:6 E5:2 C5:8 '
    'E5:6 G5:2 C6:4 A5:2 G5:2 '
    'F5:8 E5:2 D5:2 C5:2 A4:2 '
    'D5:6 F5:2 A5:6 Bb5:2 '
    'C6:6 Bb5:2 G5:4 E5:4 '
    'F5:6 E5:2 D5:4 A5:4 '
    'A5:8 G5:4 F5:4 '
    'D5:4 F5:4 Bb5:6 A5:2 '
    'G5:6 E5:2 Bb4:4 C5:4 '
    'A5:6 G5:2 F5:4 E5:4 '
    'D5:6 F5:2 A5:8 '
    'A5:6 C6:2 E6:8 '
    'D#6:8 B5:4 F#5:4 '
    'A5:4 F#5:4 D#5:4 B4:4';
const _bridgeRun = 'B4:2 C#5:2 D#5:2 E5:2 F#5:4 G#5:4';
const _outroTune =
    'B4:2 E5:2 G#5:3 F#5:1 E5:2 F#5:2 A5:4 '
    'B5:3 A5:1 G#5:2 F#5:2 D#5:4 F#5:4 '
    'G#5:3 B5:3 D#6:2 E6:4 C#6:4 '
    'A5:3 G#5:3 F#5:2 D#5:4 F#5:2 A5:2';

/// A counter-line for A' (long guide tones under the hook).
const _counterA =
    'F#4:16 G4:16 A4:16 B4:8 C#5:8 D5:16 C#5:8 D#5:8 E5:8 D5:8 D5:8 C#5:8 '
    'A4:16 B4:16 D5:16 B4:8 C#5:8 F#5:16 E5:8 D5:8 B4:8 C#5:8 D5:12 r:4';

/// Answers in the chorus gaps for B' (in E, under the lead).
const _counterB =
    'r:12 B4:2 C#5:2 D#5:16 r:12 C#5:2 D#5:2 E5:16 '
    'r:8 E5:4 C#5:4 B4:12 C#5:4 E5:8 C#5:8 D#5:8 F#5:4 D#5:4 '
    'r:12 B4:2 C#5:2 D#5:16 r:8 D#5:4 F5:4 F#5:16 '
    'C5:16 B4:8 F5:8 E5:8 D#5:8 G#4:12 r:4';

/// Celesta in the intro (the hook's outline, two octaves up).
const _celestaIntro =
    'A5:2 D6:2 F#6:3 E6:1 D6:8 '
    'B5:2 D6:2 G6:3 F#6:1 D6:8 '
    'G5:2 B5:2 E6:3 D6:1 B5:8 '
    'A5:2 D6:2 E6:4 D6:8 '
    'A5:2 D6:2 F#6:3 E6:1 D6:2 E6:2 F#6:4 '
    'G6:3 F#6:1 E6:2 D6:2 B5:8 '
    'G5:2 B5:2 E6:3 D6:1 B5:2 D6:2 E6:4 '
    'C#6:4 E6:4 G6:4 A6:4';

// --- Instruments -----------------------------------------------------------

Envelope _env(List<int> v, {int loop = -1, int release = -1}) =>
    Envelope(v, loop, release);

/// Held at [hold], then a release tail down to zero over [tail] frames.
Envelope _sustain(int hold, int tail, {List<int> attack = const []}) {
  final rel = [for (var i = 1; i <= tail; i++) (hold * (1 - i / tail)).round()];
  final at = attack.length;
  return _env([...attack, hold, ...rel], loop: at, release: at);
}

/// Delayed vibrato (in 1/16 semitones) after [delay] frames, with a small
/// scoop up into the note.
Envelope _vibrato({int delay = 16, int depth = 3, bool scoop = true}) {
  final head = [
    if (scoop) ...[-3, -1],
    for (var i = scoop ? 2 : 0; i < delay; i++) 0,
  ];
  final cycle = [
    0,
    for (var i = 1; i <= depth; i++) i,
    for (var i = depth - 1; i >= -depth; i--) i,
    for (var i = -depth + 1; i < 0; i++) i,
  ];
  return _env([...head, ...cycle], loop: head.length);
}

// --- Parts -----------------------------------------------------------------

Part leadPart() {
  final p = Part('lead', 'sid');
  final lead = p.instrument(
    Instrument(
      name: 'Glide Lead',
      patch: 'pwm',
      volume: _sustain(11, 8, attack: [15, 14, 13, 12, 12]),
      pitch: _vibrato(),
      duty: _env([6]),
    ),
  );
  final soft = p.instrument(
    Instrument(
      name: 'Echo / Harmony',
      patch: 'pwm',
      volume: _sustain(10, 8, attack: [13, 12, 11]),
      pitch: _vibrato(delay: 20, depth: 2, scoop: false),
      duty: _env([4]),
    ),
  );
  final scale = majorScale('D');

  void tune(List<N> l, {bool echo = true, bool harmony = false, int key = 0}) {
    p.play(0, l, inst: lead, vol: 15);
    if (echo) {
      // The C64 "echo channel": the tune again three rows later, softer.
      p.play(1, [for (final n in l) n.shifted(rows: 3)], inst: soft, vol: 7);
    }
    if (harmony) {
      final s = {for (final x in scale) (x + key) % 12};
      p.play(
        2,
        [
          for (final n in l)
            n.note == null
                ? n
                : N(
                    n.row,
                    harmonyBelow(n.note!, chordAt(chords, n.row), s),
                    n.len,
                  ),
        ],
        inst: soft,
        vol: 11,
      );
    }
  }

  tune(line(_hook, barRow(secA)));
  tune(line(_hook2, barRow(secA + 8)));
  tune(line(_chorus, barRow(secB)), harmony: true);
  tune(line(_hook, barRow(secA2)));
  tune(line(_hook2, barRow(secA2 + 8)));
  tune(line(_bridgeRun, barRow(bridge + 15)), echo: false);
  tune(line(_chorus, barRow(secB2), transpose: 2), harmony: true, key: 2);
  tune(line(_outroTune, barRow(outro)));
  // The ending: C and D hits, then E held under the button.
  tune(
    line('E5:3 G5:3 C6:2 r:8 F#5:3 A5:3 D6:2 r:8 E6:10 r:6', barRow(outro + 4)),
    echo: false,
  );
  p.play(2, line('G#5:10 r:6', barRow(outro + 6)), inst: soft, vol: 11);
  return p;
}

/// Bass and brass on the YM2612.
Part fmPart() {
  final p = Part('fm', 'fm');
  final bass = p.instrument(
    Instrument(name: 'Slap Bass', patch: 'bass', duty: _env([10])),
  );
  final brass = p.instrument(
    Instrument(name: 'Brass Stab', patch: 'brass', duty: _env([9])),
  );
  final swell = p.instrument(
    Instrument(
      name: 'Brass Swell',
      patch: 'brass',
      volume: _sustain(15, 6, attack: [5, 6, 7, 8, 9, 10, 11, 12, 13, 14]),
      duty: _env([5, 5, 5, 6, 6, 7, 7, 8, 8, 9], loop: 9),
    ),
  );

  int low(int pc) => 33 + ((pc - 33) % 12 + 12) % 12; // A1..G#2

  List<ChordSpan> spansIn(int bar) => [
    for (final c in chords)
      if (c.row >= barRow(bar) && c.row < barRow(bar + 1)) c,
  ];

  int approach(int from, int toRoot) {
    final up = toRoot + 12 * ((from - toRoot) ~/ 12);
    final target = (up - from).abs() <= 6 ? up : up + ((up < from) ? 12 : -12);
    if (target == from) return from + 7;
    return target > from ? target - 1 : target + 1;
  }

  void bassBar(int bar, String style, {int vol = 14}) {
    final spans = spansIn(bar);
    for (var s = 0; s < spans.length; s++) {
      final sp = spans[s];
      final r = low(sp.chord.bass);
      final fifth = r + 7 - (r + 7 > 45 ? 12 : 0);
      final next = chordAt(chords, sp.row + sp.len).bass;
      final a = approach(r, next);
      final List<(int, int, int)> hits = switch ((style, sp.len)) {
        ('bounce', 16) => [
          (0, r, 2),
          (2, r + 12, 1),
          (4, r, 2),
          (6, r + 12, 1),
          (8, fifth, 2),
          (10, r + 12, 1),
          (12, r, 2),
          (14, a, 2),
        ],
        ('bounce', _) => [(0, r, 2), (2, r + 12, 1), (4, r, 2), (6, a, 2)],
        ('octaves', 16) => [
          (0, r, 2),
          (2, r + 12, 1),
          (4, r, 2),
          (6, r + 12, 1),
          (7, r + 12, 1),
          (8, r, 2),
          (10, r + 12, 1),
          (12, fifth, 2),
          (14, r + 12, 1),
          (15, a, 1),
        ],
        ('octaves', _) => [
          (0, r, 2),
          (2, r + 12, 1),
          (4, r, 2),
          (6, r + 12, 1),
          (7, a, 1),
        ],
        ('long', _) => [(0, r, sp.len - 2), (sp.len - 2, r + 12, 2)],
        ('half', 16) => [(0, r, 6), (6, r, 2), (8, fifth, 4), (12, a, 4)],
        ('half', _) => [(0, r, 6), (6, a, 2)],
        _ => [(0, r, sp.len)],
      };
      for (final (off, n, len) in hits) {
        p.note(0, sp.row + off, n, len, inst: bass, vol: vol);
      }
    }
  }

  for (var b = intro + 4; b < secA; b++) {
    bassBar(b, 'bounce', vol: 13);
  }
  for (var b = secA; b < secB; b++) {
    bassBar(b, 'bounce');
  }
  for (var b = secB; b < secA2; b++) {
    bassBar(b, 'octaves');
  }
  for (var b = secA2; b < bridge; b++) {
    bassBar(b, 'bounce');
  }
  for (var b = bridge; b < bridge + 8; b++) {
    bassBar(b, 'long', vol: 12);
  }
  for (var b = bridge + 8; b < bridge + 15; b++) {
    bassBar(b, 'half', vol: 13);
  }
  // Bar 71: B pedal in eighths, building.
  for (var i = 0; i < 8; i++) {
    p.note(0, barRow(bridge + 15) + i * 2, 35, 1, inst: bass, vol: 10 + i ~/ 2);
  }
  for (var b = secB2; b < outro; b++) {
    bassBar(b, 'octaves');
  }
  for (var b = outro; b < outro + 4; b++) {
    bassBar(b, 'bounce');
  }

  // Brass: 3 voices on FM 2-4.
  List<int>? prev;
  void stab(int row, int len, {int vol = 13, int inst = -1}) {
    final c = chordAt(chords, row);
    final v = voice(c, 3, 60, 77, prev);
    prev = v;
    for (var k = 0; k < 3; k++) {
      p.note(1 + k, row, v[k], len, inst: inst < 0 ? brass : inst, vol: vol);
    }
  }

  // Intro bar 7: a swell into A.
  stab(barRow(intro + 7), 15, inst: swell, vol: 11);
  void chorusBrass(int start, {int vol = 13}) {
    for (var b = 0; b < 16; b++) {
      final r = barRow(start + b);
      if (b == 7 || b == 15) {
        stab(r, b == 15 ? 10 : 14, inst: swell, vol: vol);
        continue;
      }
      final spans = spansIn(start + b);
      if (spans.length == 2) {
        stab(r, 3, vol: vol);
        stab(r + 6, 2, vol: vol - 2);
        stab(r + 8, 3, vol: vol);
        stab(r + 14, 2, vol: vol - 2);
      } else {
        stab(r, 3, vol: vol);
        stab(r + 6, 2, vol: vol - 2);
        stab(r + 10, 4, vol: vol);
      }
    }
  }

  chorusBrass(secB, vol: 12);
  // A': swells on the turnaround.
  for (final b in [secA2 + 12, secA2 + 13, secA2 + 14]) {
    stab(barRow(b), 14, inst: swell, vol: 10);
  }
  stab(barRow(secA2 + 15), 8, vol: 12);
  // Bridge: soft swells on the B7 build.
  stab(barRow(bridge + 13), 14, inst: swell, vol: 9);
  stab(barRow(bridge + 14), 14, inst: swell, vol: 11);
  stab(barRow(bridge + 15), 14, inst: swell, vol: 13);
  chorusBrass(secB2, vol: 14);
  // Outro: stabs on the hook, then the hits.
  for (var b = outro; b < outro + 4; b++) {
    stab(barRow(b), 3, vol: 12);
    stab(barRow(b) + 6, 2, vol: 10);
    stab(barRow(b) + 10, 4, vol: 12);
  }
  for (final b in [outro + 4, outro + 5]) {
    stab(barRow(b), 3, vol: 14);
    stab(barRow(b) + 3, 3, vol: 14);
    stab(barRow(b) + 6, 2, vol: 15);
  }
  stab(barRow(outro + 6), 10, vol: 15);
  // Bass under the hits.
  for (final (b, n) in [(outro + 4, 36), (outro + 5, 38)]) {
    for (final off in [0, 3, 6]) {
      p.note(0, barRow(b) + off, n, 2, inst: bass, vol: 15);
    }
  }
  p.note(0, barRow(outro + 6), 40, 10, inst: bass, vol: 15);
  return p;
}

/// AdLib piano / organ comping.
Part keysPart() {
  final p = Part('keys', 'opl2');
  final piano = p.instrument(
    Instrument(name: 'Comp Piano', patch: 'piano', duty: _env([9])),
  );
  final organ = p.instrument(
    Instrument(
      name: 'Soft Organ',
      patch: 'organ',
      volume: _sustain(12, 10),
      duty: _env([4]),
    ),
  );
  List<int>? prev;
  // Hits alternate between FM 1-3 and FM 4-6 (organ: 1-4 and 5-8), so a chord
  // never keys on over its own release tail (the OPL2 resets the phase on
  // key-on: a click while the last note still rings).
  var bank = 0;
  void hit(int row, int len, int vol, {int inst = -1, int voices = 3}) {
    final c = chordAt(chords, row);
    final v = voice(c, voices, 60, 77, prev);
    prev = v;
    final base = voices * (bank++ % 2);
    for (var k = 0; k < voices; k++) {
      p.note(base + k, row, v[k], len, inst: inst < 0 ? piano : inst, vol: vol);
    }
  }

  void offbeats(int from, int to, int vol) {
    for (var b = from; b < to; b++) {
      for (final off in [2, 6, 10, 14]) {
        hit(barRow(b) + off, 1, off == 6 || off == 14 ? vol : vol - 1);
      }
    }
  }

  void push(int from, int to, int vol) {
    for (var b = from; b < to; b++) {
      for (final (off, len) in [
        (0, 2),
        (3, 2),
        (6, 1),
        (8, 2),
        (11, 2),
        (14, 1),
      ]) {
        hit(barRow(b) + off, len, off % 4 == 0 ? vol : vol - 2);
      }
    }
  }

  offbeats(intro + 4, secA, 10);
  offbeats(secA, secB, 12);
  push(secB, secA2, 12);
  offbeats(secA2, bridge, 12);
  for (var b = bridge + 8; b < bridge + 16; b++) {
    final spans = chords.where((c) => c.row ~/ rowsPerBar == b);
    for (final sp in spans) {
      hit(sp.row, sp.len - 1, 10, inst: organ, voices: 4);
    }
  }
  push(secB2, outro, 13);
  offbeats(outro, outro + 4, 12);
  return p;
}

/// Konami SCC: counter-melodies and the bubbling arpeggios (with an echo
/// voice, the way MSX composers faked a delay).
Part wavesPart() {
  final p = Part('waves', 'scc');
  final counter = p.instrument(
    Instrument(
      name: 'Counter Organ',
      patch: 'wave',
      volume: _sustain(12, 10, attack: [7, 9, 10, 11]),
      pitch: _vibrato(delay: 24, depth: 2, scoop: false),
      duty: _env([3]),
    ),
  );
  final arp = p.instrument(
    Instrument(
      name: 'Bubble Arp',
      patch: 'wave',
      volume: _env([13, 11, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]),
      duty: _env([7]),
    ),
  );

  void arps(int from, int to, {int vol = 12, bool echo = true}) {
    for (var row = barRow(from); row < barRow(to); row++) {
      final c = chordAt(chords, row);
      final tones = [
        for (var m = 74; m <= 93; m++)
          if (c.pcs.contains(m % 12)) m,
      ];
      final seqLen = tones.length * 2 - 2;
      final i = (row % rowsPerBar) % seqLen;
      final idx = i < tones.length ? i : seqLen - i;
      p.note(1, row, tones[idx], 1, inst: arp, vol: vol, end: '');
      if (echo) {
        p.note(2, row + 3, tones[idx], 1, inst: arp, vol: vol - 5, end: '');
      }
    }
  }

  arps(intro + 2, secA, vol: 10);
  arps(secB, secA2, vol: 11);
  arps(bridge + 8, bridge + 16, vol: 9);
  arps(secB2, outro, vol: 12);
  p.play(0, line(_counterA, barRow(secA2)), inst: counter, vol: 12);
  p.play(0, line(_counterB, barRow(secB2)), inst: counter, vol: 12);
  return p;
}

/// SNES S-DSP: string pad (4 voices), celesta (3 voices, round robin) and
/// flute, all with the S-DSP echo.
Part orchestraPart() {
  final p = Part('orchestra', 'snes');
  final strings = p.instrument(
    Instrument(
      name: 'Strings',
      sample: stringsSample(),
      volume: _sustain(15, 30),
    ),
  );
  final celesta = p.instrument(
    Instrument(name: 'Celesta', sample: celestaSample()),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: _sustain(15, 12),
      pitch: _vibrato(delay: 14, depth: 3, scoop: false),
    ),
  );

  // Pad: voice-led chords, common tones held.
  void pad(int from, int to, int vol) {
    final cur = <int?>[null, null, null, null];
    final start = [0, 0, 0, 0];
    List<int>? prev;
    void close(int k, int row, {bool last = false}) {
      final n = cur[k];
      if (n == null) return;
      p.note(
        k,
        start[k],
        n,
        row - start[k],
        inst: strings,
        vol: vol,
        end: last ? '=' : '',
        gap: !last,
      );
    }

    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final v = voice(sp.chord, 4, 55, 76, prev);
      prev = v;
      for (var k = 0; k < 4; k++) {
        if (cur[k] == v[k]) continue;
        close(k, sp.row);
        cur[k] = v[k];
        start[k] = sp.row;
      }
    }
    for (var k = 0; k < 4; k++) {
      close(k, barRow(to), last: true);
    }
  }

  pad(intro, secA, 11);
  pad(secA, secB, 9);
  pad(secB, secA2, 12);
  pad(secA2, bridge, 10);
  pad(bridge, secB2, 13);
  pad(secB2, outro, 13);
  pad(outro, outro + 6, 12);
  // The last chord rings on its own, then releases.
  final last = voice(chordAt(chords, barRow(outro + 6)), 4, 55, 76, null);
  for (var k = 0; k < 4; k++) {
    p.note(k, barRow(outro + 6), last[k], 24, inst: strings, vol: 13);
  }

  // Celesta, round robin over voices 5, 7 and 8 so notes ring over each
  // other (each keys off one frame before it is used again).
  final rr = [4, 6, 7];
  var turn = 0;
  void bells(List<N> l, int vol) {
    final notes = [
      for (final n in l)
        if (n.note != null) n,
    ];
    final next = <int, int>{};
    for (var i = 0; i < notes.length; i++) {
      final ch = rr[turn++ % rr.length];
      next[i] = ch;
    }
    for (var i = 0; i < notes.length; i++) {
      final ch = next[i]!;
      var until = notes[i].row + 32;
      for (var j = i + 1; j < notes.length; j++) {
        if (next[j] == ch) {
          until = notes[j].row;
          break;
        }
      }
      p.note(
        ch,
        notes[i].row,
        notes[i].note!,
        until - notes[i].row,
        inst: celesta,
        vol: vol,
        end: '',
        gap: true,
      );
    }
  }

  bells(line(_celestaIntro, barRow(intro)), 13);
  // Sparkles on the chorus downbeats (top chord tones), and in the bridge.
  for (final start in [secB, secB2]) {
    for (var b = 0; b < 16; b += 2) {
      final c = chordAt(chords, barRow(start + b));
      final top = below(96, c.pcs);
      bells([
        N(barRow(start + b), top, 2),
        N(barRow(start + b) + 2, below(top - 1, c.pcs), 2),
        N(barRow(start + b) + 4, below(below(top - 1, c.pcs) - 1, c.pcs), 4),
      ], 9);
    }
  }
  bells(
    line(
      'r:8 F6:2 A6:2 D7:4 r:8 E6:2 G6:2 C7:4 r:8 C6:2 E6:2 A6:4 r:8 A5:2 D6:2 F6:4',
      barRow(bridge + 4),
    ),
    10,
  );
  bells(line('E6:2 G#6:2 B6:2 E7:10', barRow(outro + 6)), 12);

  // Flute: the bridge tune.
  p.play(5, line(_bridgeTune, barRow(bridge)), inst: flute, vol: 15, gap: true);
  return p;
}

/// Amiga Paula drums: kick, snare, hats, and crash / toms / shaker.
Part drumsPart() {
  final p = Part('drums', 'paula');
  final kick = p.instrument(Instrument(name: 'Kick', sample: kickSample()));
  final snare = p.instrument(Instrument(name: 'Snare', sample: snareSample()));
  final hat = p.instrument(Instrument(name: 'Hat', sample: hatSample()));
  final ohat = p.instrument(
    Instrument(name: 'Open Hat', sample: hatSample(open: true)),
  );
  final crash = p.instrument(Instrument(name: 'Crash', sample: crashSample()));
  final tom = p.instrument(Instrument(name: 'Tom', sample: tomSample()));
  final shaker = p.instrument(
    Instrument(name: 'Shaker', sample: shakerSample()),
  );
  const a4 = rootNote;

  void k(int row, [int vol = 15]) =>
      p.note(0, row, a4, 1, inst: kick, vol: vol, end: '');
  void s(int row, [int vol = 14]) =>
      p.note(1, row, a4, 1, inst: snare, vol: vol, end: '');
  void h(int row, int vol, {bool open = false}) =>
      p.note(2, row, a4, 1, inst: open ? ohat : hat, vol: vol, end: '');
  void x(int row, {int vol = 14}) =>
      p.note(3, row, a4, 1, inst: crash, vol: vol, end: '');
  void t(int row, int note, [int vol = 13]) =>
      p.note(3, row, note, 1, inst: tom, vol: vol, end: '');
  void sh(int row, int vol) =>
      p.note(3, row, a4, 1, inst: shaker, vol: vol, end: '');

  void groove(int bar, {bool busy = false, bool fill = false, int? toms}) {
    final r = barRow(bar);
    final odd = bar.isOdd;
    k(r);
    k(r + 8);
    if (odd || busy) k(r + 10, 13);
    if (busy && bar % 4 == 3) k(r + 14, 12);
    s(r + 4);
    s(r + 12);
    if (!fill && odd) s(r + 15, 6);
    for (var i = 0; i < 16; i += busy ? 1 : 2) {
      if (fill && i >= 12) break;
      final open = busy && odd && i == 14;
      final vol = i.isOdd ? 6 : (i % 4 == 2 ? 12 : 9);
      h(r + i, vol, open: open);
    }
    if (fill) {
      s(r + 13, 10);
      s(r + 14, 12);
      s(r + 15, 14);
    }
    if (toms != null) {
      t(r + 8, a4 + 9, 13);
      t(r + 10, a4 + 9, 12);
      t(r + 12, a4 + 5, 13);
      t(r + 13, a4 + 5, 12);
      t(r + 14, a4, 14);
      t(r + 15, a4, 13);
    }
  }

  // Intro: shaker and hats from bar 2, the groove from bar 4, a roll.
  for (var b = intro + 2; b < intro + 4; b++) {
    for (var i = 2; i < 16; i += 4) {
      sh(barRow(b) + i, 7);
      sh(barRow(b) + i + 1, 4);
    }
  }
  for (var b = intro + 4; b < intro + 7; b++) {
    groove(b);
  }
  final roll = barRow(intro + 7);
  k(roll);
  k(roll + 8);
  for (var i = 0; i < 16; i++) {
    s(roll + i, (5 + i * 9 ~/ 15).clamp(0, 14));
  }

  void section(int start, {required bool busy, required int bars}) {
    x(barRow(start));
    for (var b = start; b < start + bars; b++) {
      final i = b - start;
      final phraseEnd = i % 8 == 7;
      if (i == 8) x(barRow(b), vol: 12);
      groove(
        b,
        busy: busy,
        fill: phraseEnd && i != bars - 1,
        toms: phraseEnd && i == bars - 1 ? 1 : null,
      );
    }
  }

  section(secA, busy: false, bars: 16);
  section(secB, busy: true, bars: 16);
  section(secA2, busy: false, bars: 16);

  // Bridge: a crash, then only shaker and soft rim-like hats...
  x(barRow(bridge), vol: 12);
  for (var b = bridge; b < bridge + 8; b++) {
    for (var i = 0; i < 16; i += 2) {
      if (b == bridge && i == 0) continue; // the crash
      sh(barRow(b) + i, i % 4 == 2 ? 8 : 5);
    }
    if (b >= bridge + 4) {
      k(barRow(b), 11);
      h(barRow(b) + 8, 8);
    }
  }
  // ...then half-time, building to B'.
  for (var b = bridge + 8; b < bridge + 14; b++) {
    final r = barRow(b);
    k(r);
    k(r + 10, 12);
    s(r + 8);
    for (var i = 0; i < 16; i += 2) {
      h(r + i, i % 4 == 2 ? 11 : 8);
    }
  }
  final b14 = barRow(bridge + 14);
  for (var i = 0; i < 16; i += 2) {
    k(b14 + i, i % 4 == 0 ? 14 : 11);
    s(b14 + i + 1, 6 + i ~/ 2);
  }
  final b15 = barRow(bridge + 15);
  for (var i = 0; i < 16; i++) {
    s(b15 + i, (7 + i * 7 ~/ 15).clamp(0, 14));
    if (i % 4 == 0) k(b15 + i, 14);
  }
  t(b15 + 12, a4 + 9);
  t(b15 + 13, a4 + 5);
  t(b15 + 14, a4 + 2);
  t(b15 + 15, a4);

  section(secB2, busy: true, bars: 16);

  // Outro: four bars of groove, then the hits and the button.
  x(barRow(outro));
  for (var b = outro; b < outro + 4; b++) {
    groove(b, busy: true, fill: b == outro + 3);
  }
  for (final b in [outro + 4, outro + 5]) {
    final r = barRow(b);
    for (final off in [0, 3, 6]) {
      k(r + off);
      s(r + off, 13);
    }
    x(r, vol: 12);
    for (var i = 8; i < 16; i++) {
      s(r + i, (6 + (i - 8) + (b - outro - 4) * 3).clamp(0, 14));
    }
  }
  final hitRow = barRow(outro + 6);
  k(hitRow);
  s(hitRow, 15);
  x(hitRow, vol: 15);
  return p;
}

/// Every part of the track, in mixing order.
List<Part> parts() => [
  drumsPart(),
  fmPart(),
  keysPart(),
  leadPart(),
  wavesPart(),
  orchestraPart(),
];

/// How each part's channels are recorded and mixed: pan, loudness while
/// playing (dBFS), EQ (low / mid / high dB), reverb and echo sends.
final List<Stem> stems = [
  // Drums: each Paula channel on its own (Paula hard-pans them L R R L).
  Stem(
    'kick',
    'drums',
    {0},
    level: -8,
    eq: (0, 0, 1),
    reverb: 0.02,
    highPass: 30,
  ),
  Stem(
    'snare',
    'drums',
    {1},
    pan: 0.05,
    level: -10,
    eq: (0, 1, 3),
    reverb: 0.18,
  ),
  Stem(
    'hats',
    'drums',
    {2},
    pan: 0.4,
    level: -19,
    eq: (-6, 0, 2),
    reverb: 0.06,
  ),
  Stem(
    'perc',
    'drums',
    {3},
    pan: -0.4,
    level: -17,
    eq: (-4, 0, 3),
    reverb: 0.2,
  ),
  Stem('bass', 'fm', {0}, level: -8, eq: (0, -2, 1), reverb: 0, highPass: 32),
  Stem(
    'brass L',
    'fm',
    {1},
    pan: -0.5,
    level: -16,
    eq: (-3, 1, 2),
    reverb: 0.22,
  ),
  Stem(
    'brass C',
    'fm',
    {2},
    pan: 0.1,
    level: -16,
    eq: (-3, 1, 2),
    reverb: 0.22,
  ),
  Stem(
    'brass R',
    'fm',
    {3},
    pan: 0.5,
    level: -16,
    eq: (-3, 1, 2),
    reverb: 0.22,
  ),
  Stem(
    'piano',
    'keys',
    {0, 1, 2, 3, 4, 5, 6, 7},
    pan: -0.4,
    level: -16,
    eq: (-5, 0, 2),
    reverb: 0.18,
  ),
  Stem('lead', 'lead', {0}, level: -8, eq: (-4, 1, 0), reverb: 0.15, echo: 0.1),
  Stem(
    'lead echo',
    'lead',
    {1},
    pan: 0.55,
    level: -18,
    eq: (-6, 0, 0),
    reverb: 0.25,
  ),
  Stem(
    'harmony',
    'lead',
    {2},
    pan: -0.3,
    level: -13,
    eq: (-6, 0, 0),
    reverb: 0.2,
  ),
  Stem(
    'counter',
    'waves',
    {0},
    pan: -0.5,
    level: -14,
    eq: (-4, 0, 1),
    reverb: 0.25,
  ),
  Stem(
    'arps',
    'waves',
    {1},
    pan: 0.55,
    level: -18,
    eq: (-6, 0, 1),
    reverb: 0.2,
    echo: 0.2,
  ),
  Stem(
    'arp echo',
    'waves',
    {2},
    pan: -0.6,
    level: -21,
    eq: (-6, 0, 0),
    reverb: 0.25,
  ),
  Stem(
    'strings',
    'orchestra',
    {0, 1, 2, 3},
    level: -12,
    eq: (-3, 0, 2),
    reverb: 0.3,
    chorus: true,
    width: 1,
  ),
  Stem(
    'celesta',
    'orchestra',
    {4, 6, 7},
    pan: 0.3,
    level: -15,
    eq: (-6, 0, 3),
    reverb: 0.3,
  ),
  Stem(
    'flute',
    'orchestra',
    {5},
    pan: -0.1,
    level: -9,
    eq: (-4, 0, 1),
    reverb: 0.28,
    echo: 0.12,
  ),
];

/// Bars of each section (for the level report).
const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B', secB, secA2),
  ("A'", secA2, bridge),
  ('Bridge', bridge, secB2),
  ("B'", secB2, outro),
  ('Outro', outro, endBar),
];

const tempoBpm = 150.0;
