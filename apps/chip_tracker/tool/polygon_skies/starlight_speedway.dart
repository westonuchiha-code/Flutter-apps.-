// Track 10, "Starlight Speedway": the bonus racing level, as laid-back jazz
// hop with grit: the speed is in the groove and the guitars, not the tempo.
// A dorian rising to B-flat, 90 BPM (timer driver at 60 Hz, 10 frames a
// row) with 60 % swing, 70 bars:
//
//   bar  0 Intro    the starting lights: three low OPL2 bell beeps and a
//                   "GO" while a SID noise engine revs up; then it all drops:
//                   crash, the breakbeat, the fat SID filter bass and the
//                   YM2612 rhythm guitar's grinding riff (palm-muted chugs
//                   and power chords)
//   bar  4 A        the hook, low on the muted trumpet, over the rising loop
//                   (Am9 Bm7 Cmaj9 D13), the guitar only stabbing; for the
//                   second eight the riff grinds and an FM lead guitar
//                   doubles the hook
//   bar 20 B        horn soli over Fmaj9 E7#9 Am9 D13..., held power chords,
//                   the dark OPL2 organ, walking bass
//   bar 28 Break    breakbeat, riff and bass with quick scratch cuts
//   bar 32 Bridge   a SID sync lead's tune, the tension rising through G13 and
//                   Gbmaj9 to F7#9, the engine revving again...
//   bar 40 A'       ...the key change: the hook a half step up, trumpet and
//                   twin lead guitars, the DJ in the gaps
//   bar 56 B'       the soli in B-flat
//   bar 64 Outro    the hook's first half, the finish line: a crash on Bbm9,
//                   the guitar's last chord rings
//
// The order list loops back to A (bar 4).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart'
    show crackleSample, rootNote, trumpetSample, vibesSample;
import 'kit_ext/mid.dart';

const title = 'Starlight Speedway';
const trackNumber = 10;

const speed = 10, swing = 60;
const tempoBpm = 90.0;

const intro = 0, secA = 4, secB = 20, brk = 28, bridge = 32, secA2 = 40;
const secB2 = 56, outro = 64, endBar = 70;
const totalRows = endBar * rowsPerBar;
const loopRow = secA * rowsPerBar;

const _loop = 'Am9 | Bm7 | Cmaj9 | D13';
const _bChords = 'Fmaj9 | E7#9 | Am9 | D13 | Fmaj9 | Em9 | Dm9 | E7#9';
const _brkChords = 'Am9 | Am9 | Fmaj9 | E13';
const _bridgeChords =
    'Fmaj9 | G13 | Em9 | Am9 | Fmaj9 | G13 | Gbmaj9 | F13sus F7#9';
const _finish = 'Am9 | Bm7 | Cmaj9 | D13 | Am9 | Am9';

/// Bars from [secA2] on are a half step up (B-flat).
const keyChange = 1;

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  ...chordBars(_brkChords, brk),
  ...chordBars(_bridgeChords, bridge),
  for (var b = secA2; b < secB2; b += 4)
    ...chordBars(_loop, b, transpose: keyChange),
  ...chordBars(_bChords, secB2, transpose: keyChange),
  ...chordBars(_finish, outro, transpose: keyChange),
];

int _shift(int bar) => bar >= secA2 ? keyChange : 0;

bool _isLoop(int bar) =>
    bar < secB || (bar >= secA2 && bar < secB2) || bar >= outro;

// --- Melodies ---------------------------------------------------------------

/// The hook (written an octave up; the trumpet and the lead guitar play it
/// an octave down, E3..B4): a racing line that climbs with the chords.
const _hook =
    'E4:2 A4:2 C5:2 E5:3 D#5:1 E5:2 G5:2 E5:2 '
    'F#5:3 D5:3 B4:2 A4:2 F#4:2 r:4 '
    'G4:2 B4:2 D5:2 E5:3 D5:1 E5:2 G5:2 E5:2 '
    'F#5:3 E5:3 C5:2 A4:3 F#4:3 D4:2 '
    'E4:2 A4:2 C5:2 E5:3 D#5:1 E5:2 G5:2 B5:2 '
    'A5:3 F#5:3 D5:2 B4:2 A4:2 F#4:2 E4:2 '
    'E4:2 G4:2 B4:2 D5:3 C5:1 B4:2 G4:2 E4:2 '
    'F#4:4 A4:2 C5:2 B4:2 A4:2 F#4:4';

const _bTune =
    'A4:6 G4:2 E4:4 C4:4 '
    'D4:4 G#4:4 B4:3 G4:3 E4:2 '
    'C5:8 r:2 A4:2 B4:2 C5:2 '
    'B4:4 A4:4 F#4:3 C5:3 A4:2 '
    'G4:6 E4:2 C4:4 A4:4 '
    'B4:4 G4:4 F#4:3 D4:3 E4:2 '
    'F4:6 A4:2 C5:4 E5:4 '
    'D5:4 B4:4 G#4:4 G4:4';

/// The bridge (the SID plays it an octave down).
const _bridgeTune =
    'C4:6 E4:2 G4:4 A4:4 '
    'B4:6 F4:2 E4:4 D4:4 '
    'E4:8 G4:4 B4:4 '
    'C5:8 B4:4 G4:4 '
    'A4:6 C5:2 E5:4 G5:4 '
    'F5:6 D5:2 B4:4 E5:4 '
    'F5:4 Db5:4 Bb4:4 Ab4:4 '
    'Bb4:4 C5:4 A4:4 G#4:4';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

// --- Parts ------------------------------------------------------------------

/// Amiga Paula, a heavy breakbeat kit: a fat, driven kick, a crunchy
/// snare, tight hats, a crash, ghost notes.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final kickI = p.instrument(
    Instrument(
      name: 'Fat Kick',
      sample: kick(
        'Fat Kick',
        f0: 49,
        sweep: 140,
        sweepT: 0.024,
        decay: 0.16,
        click: 0.5,
        drive: 3.0,
        lpHz: 4800,
        len: 0.32,
        seed: 43,
      ),
    ),
  );
  final snareI = p.instrument(
    Instrument(
      name: 'Crunch Snare',
      sample: snare(
        'Crunch Snare',
        tone: 185,
        tone2: 330,
        crackHz: 2000,
        crack: 1.5,
        wires: 1.1,
        wiresHz: 1200,
        wireDecay: 0.09,
        len: 0.32,
        lpHz: 6000,
        tail: 0.14,
        drive: 1.5,
        taps: const [(8, 0.3), (15, 0.2), (24, 0.12)],
        seed: 47,
      ),
    ),
  );
  final hatI = p.instrument(
    Instrument(
      name: 'Tight Hat',
      sample: hat('Tight Hat', decay: 0.024, len: 0.09, seed: 51, hpHz: 5500),
    ),
  );
  final ohatI = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hat('Open Hat', decay: 0.13, len: 0.36, seed: 57, hpHz: 5500),
    ),
  );
  final crashI = p.instrument(Instrument(name: 'Crash', sample: crash()));
  const a4 = rootNote;

  void hit(int ch, int row, int inst, int vol, {int late = 0}) => p.put(
    ch,
    row,
    note: a4,
    inst: inst,
    vol: vol,
    fx: late > 0 ? 'G' : null,
    param: late > 0 ? late : null,
  );

  // The crash rings on the fourth channel; ghosts keep off it for eight
  // rows (Paula would cut it dead).
  final crashes = {
    for (final b in [intro + 1, secA, secB, brk, bridge, secA2]) barRow(b): 13,
    barRow(secA + 8): 11,
    barRow(secA2 + 8): 12,
    barRow(secB2): 13,
    barRow(outro): 12,
    barRow(outro + 4): 15,
  };
  bool ringing(int row) => crashes.keys.any((c) => row > c && row < c + 8);

  void k(int row, [int vol = 15]) => hit(0, row, kickI, vol);
  void s(int row, [int vol = 15]) => hit(1, row, snareI, vol, late: 1);
  void h(int row, int vol, {bool open = false, int late = 0}) =>
      hit(2, row, open ? ohatI : hatI, vol, late: late);
  void g(int row, int vol) {
    if (!ringing(row)) hit(3, row, snareI, vol, late: 2);
  }

  /// The breakbeat; [hard] = more ghosts (break, A' second half).
  void groove(int bar, {bool fill = false, bool hard = false}) {
    final r0 = barRow(bar);
    final second = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!second) {
      k(r0 + 6, 12);
      k(r0 + 10, 14);
    } else {
      k(r0 + 2, 10);
      k(r0 + 7, 12);
      k(r0 + 10, 14);
      if (!fill && !turn) k(r0 + 13, 9);
    }
    s(r0 + 4);
    s(r0 + 12, fill ? 13 : 15);
    for (var i = 0; i < 16; i += 2) {
      if (second && i == 14 && !fill) {
        h(r0 + i, 8, open: true);
      } else {
        h(r0 + i, i % 4 == 0 ? 10 : 7, late: i % 4 == 2 ? 1 : 0);
      }
    }
    if (hard) {
      for (final i in [3, 7, 11]) {
        h(r0 + i, 4, late: 1);
      }
    }
    if (!second) {
      g(r0 + 7, 5);
      g(r0 + 9, 4);
      if (hard) g(r0 + 15, 6);
    } else {
      g(r0 + 1, 4);
      g(r0 + 9, 5);
      if (hard) {
        g(r0 + 6, 5);
        g(r0 + 14, 6);
      }
    }
    if (fill) {
      g(r0 + 13, 7);
      g(r0 + 14, 9);
      s(r0 + 15, 13);
    }
  }

  // The countdown bar: hats on the beeps, a snare pickup on "GO".
  final r0 = barRow(intro);
  for (final i in [0, 4, 8]) {
    h(r0 + i, 6);
  }
  g(r0 + 13, 7);
  g(r0 + 14, 9);
  s(r0 + 15, 13);
  for (var b = intro + 1; b < secA; b++) {
    groove(b, fill: b == secA - 1);
  }
  for (var b = secA; b < secB; b++) {
    groove(b, fill: b == secA + 7 || b == secB - 1);
  }
  for (var b = secB; b < brk; b++) {
    groove(b, fill: b == brk - 1);
  }
  for (var b = brk; b < bridge; b++) {
    groove(b, hard: true, fill: b == bridge - 1);
  }
  for (var b = bridge; b < secA2; b++) {
    groove(b, fill: b == secA2 - 1, hard: b >= bridge + 4);
  }
  for (var b = secA2; b < secB2; b++) {
    groove(b, fill: b == secA2 + 7 || b == secB2 - 1, hard: b >= secA2 + 8);
  }
  for (var b = secB2; b < outro; b++) {
    groove(b, fill: b == outro - 1);
  }
  for (var b = outro; b < outro + 4; b++) {
    groove(b, fill: b == outro + 3);
  }
  // The finish line.
  final fin = barRow(outro + 4);
  k(fin);
  s(fin, 14);
  for (final e in crashes.entries) {
    hit(3, e.key, crashI, e.value);
  }
  return p;
}

/// The record on a second Amiga: a dark organ-and-brass record chopped per
/// half bar, the DJ's quick cuts, the crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.4, period: 52);

  SampleData chop(String name, List<int> chord, int root) => recordChop(
    'Chop $name',
    [
      Strike(0, chord, recOrgan, gain: 0.14, beats: 1.7),
      Strike(0, chord.sublist(2), recBrass, gain: 0.18, beats: 0.4, vel: 0.8),
      Strike(
        0.75,
        chord.sublist(2),
        recBrass,
        gain: 0.13,
        beats: 0.2,
        vel: 0.65,
      ),
      Strike(
        1.5,
        chord.sublist(3),
        recBrass,
        gain: 0.12,
        beats: 0.25,
        vel: 0.6,
      ),
    ],
    bpm: tempoBpm,
    root: root,
    hpHz: 150,
    lpHz: 4600,
    drive: 2.0,
  );

  final specs = {
    'Am9': ([45, 55, 59, 60, 64, 67], 45),
    'Bm7': ([47, 54, 57, 62, 66], 47),
    'Cmaj9': ([48, 55, 59, 62, 64], 48),
    'D13': ([50, 54, 60, 64, 66, 71], 50),
  };
  final roots = {for (final e in specs.entries) e.key: e.value.$2};
  final chop0 = {
    for (final e in specs.entries)
      e.key: p.instrument(
        Instrument(
          name: 'Chop ${e.key}',
          sample: chop(e.key, e.value.$1, e.value.$2),
          pitch: wow,
        ),
      ),
  };
  final stab = stabOf(recBrass, [57, 60, 64, 67], hpHz: 250, lpHz: 4500);
  final scratch = {
    for (final n in ['cut', 'chirp', 'transform', 'tear', 'flare', 'stab'])
      n: p.instrument(
        Instrument(name: 'Scratch $n', sample: scratchOf(n, stab, tempoBpm)),
      ),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void chopBar(int bar, {int vol = 14, bool stutter = true}) {
    final r0 = barRow(bar);
    // (Transposed chords keep their symbol; Paula plays the chop a half
    // step up from its period table.)
    final c = chordAt(chords, r0).symbol;
    final n = roots[c]! + _shift(bar);
    p.put(0, r0, note: n, inst: chop0[c], vol: vol);
    p.put(0, r0 + 8, note: n, inst: chop0[c], vol: vol - 1);
    if (stutter && bar % 4 == 2) {
      for (final (row, v) in [(11, vol - 3), (14, vol - 4), (15, vol - 5)]) {
        p.put(1, r0 + row, note: n, inst: chop0[c], vol: v, fx: 'A');
        p.put(1, r0 + row + 1, fx: 'A', param: 0x0F);
      }
    }
  }

  void scr(int bar, int row, String name, [int vol = 13]) => p.put(
    2,
    barRow(bar) + row,
    note: rootNote,
    inst: scratch[name],
    vol: vol,
  );

  p.put(3, 0, note: rootNote, inst: vinyl, vol: 12);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 11);

  for (var b = intro + 1; b < outro + 4; b++) {
    if (_isLoop(b)) chopBar(b, stutter: b >= secA);
  }
  // The break: the record flipped: the Am9 chop choked short, the Cmaj9
  // chop down a fifth for the Fmaj9, the D13 up a tone for the E13.
  for (var b = brk; b < brk + 2; b++) {
    final r0 = barRow(b);
    p.put(1, r0, note: 45, inst: chop0['Am9'], vol: 12, fx: 'A');
    p.put(1, r0 + 2, fx: 'A', param: 0x0F);
    p.put(1, r0 + 6, note: 45, inst: chop0['Am9'], vol: 11, fx: 'A');
    p.put(1, r0 + 8, fx: 'A', param: 0x0F);
  }
  p.put(0, barRow(brk + 2), note: 41, inst: chop0['Cmaj9'], vol: 13);
  p.put(0, barRow(brk + 2) + 8, note: 41, inst: chop0['Cmaj9'], vol: 12);
  p.put(0, barRow(brk + 3), note: 52, inst: chop0['D13'], vol: 13);
  p.put(0, barRow(brk + 3) + 8, note: 52, inst: chop0['D13'], vol: 12);
  // The finish: the Am9 chop (a half step up) rings, the crackle fades.
  final fin = barRow(outro + 4);
  p.put(0, fin, note: 46, inst: chop0['Am9'], vol: 14);
  for (var i = 0; i < 12; i++) {
    p.put(3, fin + 8 + i, vol: 11 - i);
  }
  p.put(3, fin + 20, note: noteCut);

  scr(intro, 12, 'cut', 12);
  scr(secA + 7, 12, 'chirp');
  scr(secA + 15, 8, 'transform', 12);
  scr(secB - 1, 12, 'cut');
  scr(brk, 8, 'cut');
  scr(brk, 12, 'chirp');
  scr(brk + 1, 4, 'tear');
  scr(brk + 1, 12, 'cut');
  scr(brk + 2, 8, 'flare');
  scr(brk + 3, 4, 'cut');
  scr(brk + 3, 12, 'stab');
  scr(secA2 + 1, 12, 'cut');
  scr(secA2 + 3, 12, 'stab', 12);
  scr(secA2 + 9, 12, 'chirp');
  scr(secA2 + 15, 8, 'transform', 12);
  return p;
}

/// The YM2612 guitars: the feedback-heavy serial "growl" algorithm as a
/// distorted guitar. A rhythm guitar (power chords: root, fifth, octave)
/// grinding a riff of palm-muted chugs (dark, short) and open chords
/// (bright, ringing), and lead guitars for the hook (twin in A').
Part guitarsPart() {
  final p = _part('guitars', 'fm');
  final chug = p.instrument(
    Instrument(name: 'Palm Mute', patch: 'growl', duty: envOf([7, 6, 5])),
  );
  final power = p.instrument(
    Instrument(
      name: 'Power Chord',
      patch: 'growl',
      duty: envOf([15, 14, 13, 12, 12, 11]),
    ),
  );
  final lead = p.instrument(
    Instrument(
      name: 'Lead Guitar',
      patch: 'growl',
      duty: envOf([13, 12, 11, 11, 10]),
      pitch: sineVibrato(delay: 14, depth: 4, period: 9),
    ),
  );

  /// One power chord: root in E2..D#3, the fifth, the octave when open.
  void chord(int row, int len, {required bool open, int vol = 13}) {
    final c = chordAt(chords, row);
    final r = bassLow(c.root, 40);
    final fifth = r + (c.intervals.contains(6) ? 6 : 7);
    final notes = open ? [r, fifth, r + 12] : [r, fifth];
    for (var k = 0; k < notes.length; k++) {
      p.note(
        k,
        row,
        notes[k],
        len,
        inst: open ? power : chug,
        vol: open ? vol : vol - 2,
        gap: true,
      );
    }
  }

  void riff(int bar, {int vol = 13}) {
    final r0 = barRow(bar);
    const even = [
      (0, true, 3),
      (3, false, 1),
      (4, false, 1),
      (6, true, 2),
      (8, false, 1),
      (9, false, 1),
      (10, true, 3),
      (14, false, 1),
      (15, false, 1),
    ];
    const odd = [
      (0, true, 2),
      (2, false, 1),
      (3, false, 1),
      (4, false, 1),
      (6, true, 4),
      (11, false, 1),
      (12, true, 2),
      (14, false, 1),
      (15, false, 1),
    ];
    for (final (off, open, len) in bar.isEven ? even : odd) {
      chord(r0 + off, len, open: open, vol: vol);
    }
  }

  void stabs(int bar, {int vol = 12}) {
    final r0 = barRow(bar);
    chord(r0, 3, open: true, vol: vol);
    chord(r0 + 10, 2, open: true, vol: vol - 1);
  }

  void held(int from, int to, {int vol = 12}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      chord(sp.row, 7, open: true, vol: vol);
      chord(sp.row + 8, sp.len == 16 ? 5 : 7, open: true, vol: vol - 2);
    }
  }

  for (var b = intro + 1; b < secA; b++) {
    riff(b);
  }
  for (var b = secA; b < secA + 8; b++) {
    stabs(b);
  }
  for (var b = secA + 8; b < secB; b++) {
    riff(b, vol: 12);
  }
  held(secB, brk, vol: 11);
  for (var b = brk; b < bridge; b++) {
    riff(b);
  }
  for (var b = bridge; b < secA2; b++) {
    b < bridge + 4 ? stabs(b, vol: 11) : riff(b, vol: 12);
  }
  for (var b = secA2; b < secB2; b++) {
    riff(b, vol: 12);
  }
  held(secB2, outro, vol: 11);
  for (var b = outro; b < outro + 4; b++) {
    riff(b, vol: 12);
  }
  chord(barRow(outro + 4), 22, open: true, vol: 13);

  // Lead guitars: the hook an octave down (with the trumpet).
  void ld(int ch, List<N> l, {int vol = 12}) =>
      p.play(ch, l, inst: lead, vol: vol, gap: true);
  ld(3, line(_hook, barRow(secA + 8), transpose: -12));
  final h1 = line(_hook, barRow(secA2), transpose: keyChange - 12);
  final h2 = line(_hook, barRow(secA2 + 8), transpose: keyChange - 12);
  ld(3, h1);
  ld(3, h2);
  // Twin harmony a chord tone under it for the second eight.
  ld(4, [
    for (final n in h2)
      if (n.note == null)
        n
      else
        N(n.row, below(n.note! - 2, chordAt(chords, n.row).pcs), n.len),
  ], vol: 10);
  ld(3, [
    for (final n in line(_hook, barRow(outro), transpose: keyChange - 12))
      if (n.row < barRow(outro + 4)) n,
  ], vol: 11);
  return p;
}

/// The C64 SID: a fat filter bass (its cutoff closing on every note, as
/// SID drivers stepped it each frame), a sync lead for the bridge and a
/// noise "engine" revving up.
Part sidPart() {
  final p = _part('sid', 'sid');
  final bass = p.instrument(
    Instrument(
      name: 'Fat Bass',
      patch: 'bass',
      volume: sustainEnv(15, 8),
      duty: envOf([10, 9, 8, 7, 7, 6, 6, 5]),
    ),
  );
  final sync = p.instrument(
    Instrument(
      name: 'Sync Lead',
      patch: 'sync',
      volume: sustainEnv(13, 10),
      pitch: sineVibrato(delay: 12, depth: 4, period: 9),
      duty: envOf([4, 3, 3, 2]),
    ),
  );
  final engine = p.instrument(
    Instrument(
      name: 'Engine',
      patch: 'noise',
      volume: sustainEnv(13, 6, attack: [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
      duty: envOf([2, 3, 4, 5, 6, 7, 8, 9, 10], loop: 8),
    ),
  );

  // The first note fades in, the last one fades out slowly (the SID here
  // has no ADSR of its own, and its 4-bit volume steps on a low, smooth
  // bass zip if they come fast).
  final bassIn = p.instrument(
    Instrument(
      name: 'Fat Bass In',
      patch: 'bass',
      volume: sustainEnv(15, 8, attack: [3, 5, 7, 9, 11, 13]),
      duty: envOf([10, 9, 8, 7, 7, 6, 6, 5]),
    ),
  );
  final bassOut = p.instrument(
    Instrument(
      name: 'Fat Bass Out',
      patch: 'bass',
      volume: sustainEnv(15, 45),
      duty: envOf([10, 9, 8, 7, 7, 6, 6, 5]),
    ),
  );

  // So the bass is played legato: every note runs into the next (no
  // release or cut in between, which would click), a fat, grinding line.
  for (var b = intro + 1; b < outro + 4; b++) {
    final style = switch (b) {
      < secB => 'funk',
      < brk => 'walk',
      < bridge => 'funk',
      < bridge + 4 => 'two',
      < secB2 => 'funk',
      < outro => 'walk',
      _ => 'funk',
    };
    bassBar(p, 0, chords, b, style, inst: bass, vol: 15, lo: 28, gap: false);
  }
  p.note(0, barRow(outro + 4), 34, 22, inst: bassOut, vol: 15);
  for (var r = 0; r < barRow(outro + 4); r++) {
    if (p.at(0, r).note == noteOff) p.put(0, r, note: noteNone);
  }
  p.put(0, barRow(intro + 1), inst: bassIn);

  p.play(
    1,
    line(_bridgeTune, barRow(bridge), transpose: -12),
    inst: sync,
    vol: 13,
  );

  // The engine revs: a pitch slide up under the countdown and before the
  // key change.
  void rev(int row, int len, int note, int slide) {
    p.put(2, row, note: note, inst: engine, vol: 13, fx: '1', param: slide);
    p.put(2, row + len, note: noteOff, fx: '1', param: 0);
  }

  rev(barRow(intro), 16, 36, 2);
  rev(barRow(secA2 - 2), 32, 36, 1);
  return p;
}

/// The OPL2, kept dark: the starting-light beeps and a low organ.
Part keysPart() {
  final p = _part('keys', 'opl2');
  final organ = p.instrument(
    Instrument(
      name: 'Dark Organ',
      patch: 'organ',
      pitch: sineVibrato(delay: 20, depth: 1, period: 9),
      duty: envOf([3]),
    ),
  );
  final beep = p.instrument(
    Instrument(name: 'Start Beep', patch: 'bell', duty: envOf([3])),
  );

  // The countdown: 3, 2, 1, GO.
  for (final r in [0, 4, 8]) {
    p.note(6, barRow(intro) + r, 69, 2, inst: beep, vol: 13);
  }
  p.note(6, barRow(intro) + 12, 81, 10, inst: beep, vol: 14);

  List<int>? prev;
  void held(int from, int to, {int vol = 10}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final v = voice(sp.chord, 3, 50, 67, prev, rootless: true);
      prev = v;
      for (var k = 0; k < 3; k++) {
        p.note(k, sp.row, v[k], sp.len - 1, inst: organ, vol: vol);
      }
    }
  }

  held(secB, brk);
  held(bridge, secA2, vol: 11);
  held(secB2, outro);
  held(outro, outro + 4, vol: 9);
  for (var k = 0; k < 3; k++) {
    p.note(k, barRow(outro + 4), [53, 56, 60][k], 22, inst: organ, vol: 10);
  }
  return p;
}

/// The S-DSP band, low: muted trumpet (the hook an octave down), two horns
/// for the soli, vibes.
Part bandPart() {
  final p = _part('band', 'snes');
  final trumpet = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: sustainEnv(15, 8, attack: [12, 14]),
      pitch: sineVibrato(delay: 16, depth: 3, period: 10, scoop: 8),
    ),
  );
  final horn = p.instrument(
    Instrument(
      name: 'Horn Section',
      sample: trumpetSample(),
      volume: sustainEnv(13, 8, attack: [10, 12]),
      pitch: sineVibrato(delay: 20, depth: 2, period: 10, scoop: 5),
    ),
  );
  final vibes = p.instrument(
    Instrument(
      name: 'Vibes',
      sample: vibesSample(),
      volume: tremoloEnv([15, 15, 14, 13, 12, 12, 13, 14, 15, 15], 14),
    ),
  );

  void lead(List<N> l, {int vol = 15}) =>
      p.play(0, l, inst: trumpet, vol: vol, gap: true);

  void soli(List<N> l, {int vol = 15}) {
    lead(l, vol: vol);
    for (final (ch, depth) in [(1, 1), (2, 2)]) {
      p.play(
        ch,
        [
          for (final n in l)
            if (n.note == null)
              n
            else
              () {
                final pcs = chordAt(chords, n.row).rootless(4).toSet();
                var m = n.note!;
                for (var d = 0; d < depth; d++) {
                  m = below(m - 1, pcs);
                }
                return N(n.row, m, n.len);
              }(),
        ],
        inst: horn,
        vol: vol - 3,
        gap: true,
      );
    }
  }

  lead(line(_hook, barRow(secA), transpose: -12));
  lead(line(_hook, barRow(secA + 8), transpose: -12));
  soli(line(_bTune, barRow(secB)));
  lead(line(_hook, barRow(secA2), transpose: keyChange - 12));
  lead(line(_hook, barRow(secA2 + 8), transpose: keyChange - 12), vol: 14);
  soli(line(_bTune, barRow(secB2), transpose: keyChange));
  lead([
    for (final n in line(_hook, barRow(outro), transpose: keyChange - 12))
      if (n.row < barRow(outro + 4)) n,
  ]);
  lead(line('B4:16', barRow(outro + 4), transpose: keyChange - 12), vol: 13);

  final rr = RoundRobin(p, [3, 4, 5], vibes);
  // A: the hook's shadow, softly, at its written octave (second eight).
  rr.play(line(_hook, barRow(secA + 8)), 8, ring: 6);
  // Chord sparkles on the 4-and of every other bar.
  for (final start in [secA, secA2]) {
    for (var b = start; b < start + 8; b += 2) {
      final row = barRow(b + 1) + 14;
      final v = voice(chordAt(chords, row), 3, 60, 76, null, rootless: true);
      rr.play([for (var k = 0; k < 3; k++) N(row, v[k], 2)], 8, ring: 6);
    }
  }
  // Bridge: two notes a beat, climbing.
  for (var b = bridge; b < secA2; b++) {
    final c = chordAt(chords, barRow(b));
    final v = voice(c, 4, 60 + (b - bridge), 81, null, rootless: true);
    rr.play([for (var k = 0; k < 4; k++) N(barRow(b) + k * 4 + 2, v[k], 2)], 9);
  }
  // The last chord, broken upwards.
  rr.play(
    line('A3:1 C4:1 E4:1 G4:1 B4:12', barRow(outro + 4), transpose: keyChange),
    10,
    ring: 16,
  );
  return p;
}

/// Every part, in mixing order (note cuts timed to the driver's rows).
List<Part> parts() => [
  for (final p in [
    drumsPart(),
    chopsPart(),
    guitarsPart(),
    sidPart(),
    keysPart(),
    bandPart(),
  ])
    fixGaps(p, totalRows),
];

const _spb = rowsPerBar * 60 / (tempoBpm * 4);
double _s(num bar) => bar * _spb;

final List<Stem> stems = [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -6,
    eq: (2, -1, 0),
    reverb: 0,
    highPass: 32,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.04,
    level: -11.5, // owner: the clap peaked too high
    eq: (0.5, 0, -2),
    reverb: 0.12,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.3,
    level: -23,
    eq: (-6, 0, 1),
    reverb: 0.04,
  ),
  const Stem(
    'ghosts',
    'drums',
    {3},
    pan: -0.24,
    level: -21,
    eq: (-4, 0.5, 0.5),
    reverb: 0.1,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.06,
    level: -18,
    eq: (0, 0.5, -1),
    reverb: 0.1,
    lowPass: [(0, 400), (_s(1), 600), (_s(3), 2200), (_s(4), 20000)],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: 0.28,
    level: -16,
    eq: (-3, 1.5, -0.5),
    reverb: 0.08,
    echo: 0.08,
  ),
  const Stem('crackle', 'chops', {3}, level: -34, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'rhythm gtr',
    'guitars',
    {0, 1, 2},
    pan: -0.2,
    level: -17,
    eq: (1, 0.5, -3),
    reverb: 0.08,
    chorus: true,
    width: 0.9,
    highPass: 70,
  ),
  const Stem(
    'lead gtr',
    'guitars',
    {3, 4},
    pan: 0.25,
    level: -16,
    eq: (-2, 1, -3),
    reverb: 0.14,
    echo: 0.12,
    highPass: 90,
  ),
  const Stem(
    'bass',
    'sid',
    {0},
    level: -10.5,
    eq: (1.5, 0, -2),
    reverb: 0,
    highPass: 28,
  ),
  const Stem(
    'sync',
    'sid',
    {1},
    pan: 0.2,
    level: -15,
    eq: (-2, 1, -4),
    reverb: 0.16,
    echo: 0.14,
  ),
  const Stem(
    'engine',
    'sid',
    {2},
    pan: -0.1,
    level: -20,
    eq: (0, 0, -3),
    reverb: 0.1,
  ),
  const Stem(
    'organ',
    'keys',
    {0, 1, 2},
    pan: -0.3,
    level: -21,
    eq: (-2, 0, -2),
    reverb: 0.18,
    chorus: true,
    width: 0.7,
  ),
  const Stem(
    'beeps',
    'keys',
    {6},
    level: -16,
    eq: (-3, 0, -2),
    reverb: 0.15,
    echo: 0.15,
  ),
  const Stem(
    'trumpet',
    'band',
    {0},
    pan: 0.08,
    level: -13,
    eq: (-2, 1.5, -1),
    reverb: 0.12,
    echo: 0.08,
  ),
  const Stem(
    'horns',
    'band',
    {1, 2},
    pan: -0.32,
    level: -19,
    eq: (-3, 0.5, -1),
    reverb: 0.16,
  ),
  const Stem(
    'vibes',
    'band',
    {3, 4, 5},
    pan: -0.4,
    level: -21,
    eq: (-4, 0, 0),
    reverb: 0.2,
    echo: 0.08,
  ),
];

/// A small room, an 8th-note echo, tape driven a little harder and darker
/// than the other tracks (the grit).
const mixSettings = MixSettings(
  reverbSize: 0.42,
  reverbDamp: 0.65,
  echoMs: 60000 / tempoBpm / 2,
  echoFeedback: 0.25,
  echoDamp: 0.7,
  masterEq: (1.5, 0.5, -1),
  masterMidHz: 300,
  tapeDrive: 4,
  tapeTone: 9000,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B', secB, brk),
  ('Break', brk, bridge),
  ('Bridge', bridge, secA2),
  ("A'", secA2, secB2),
  ("B'", secB2, outro),
  ('Outro', outro, endBar),
];

final track = TrackDef(
  number: trackNumber,
  title: title,
  slug: '10_starlight_speedway',
  key: 'A dorian -> B-flat dorian',
  bpm: tempoBpm,
  speed: speed,
  swing: swing,
  totalRows: totalRows,
  loopRow: loopRow,
  parts: parts,
  stems: stems,
  mix: mixSettings,
  sections: sections,
  labels: const {
    'drums': ('Breakbeat', 'drums'),
    'chops': ('Record & Cuts', 'chops'),
    'guitars': ('FM Guitars', 'guitars'),
    'sid': ('Fat Bass, Sync Lead & Engine', 'bass'),
    'keys': ('Lights & Organ', 'keys'),
    'band': ('Band', 'band'),
  },
);
