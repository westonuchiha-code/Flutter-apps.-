// Track 10, "Starlight Speedway": the bonus racing level, the album's
// fastest boom bap. D major rising to E-flat, 100 BPM (timer driver at
// 60 Hz, 9 frames a row) with a light 56 % swing, 72 bars:
//
//   bar  0 Intro    the starting lights: three OPL2 bell beeps and a high
//                   "GO", then everything at once: crash, the breakbeat,
//                   the YM2612 slap bass; our brass-and-organ record chops
//                   open up, the OPL2 clavinet riff comes in
//   bar  4 A        the hook on the muted trumpet over the rising loop
//                   (Dmaj9 Em9 F#m9 Gmaj9-A13), the clav riffing, vibes; the
//                   flute doubles it an octave up for the second eight
//   bar 20 B        horn soli over Bm9 C#m7b5-F#7b9 Bm9 E13..., walking bass,
//                   the organ holding chords, FM brass hits
//   bar 28 Break    the breakbeat on its own with quick scratch cuts and
//                   brass hits
//   bar 32 Bridge   the flute's tune over Gmaj9 A13 F#m9 Bm9, climbing
//                   through Cmaj9 and B-flat 13 to...
//   bar 40 A'       ...the key change: the hook up a half step in E-flat,
//                   trumpet, flute and horns, the DJ cutting in
//   bar 56 B'       the soli in E-flat
//   bar 64 Outro    the hook once more, then the finish line: a crash on
//                   Ebmaj9 and a victory arpeggio
//
// The order list loops back to A (bar 4).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart'
    show crackleSample, fluteSample, rootNote, trumpetSample, vibesSample;
import 'kit_ext/mid.dart';

const title = 'Starlight Speedway';
const trackNumber = 10;

const speed = 9, swing = 56;
const tempoBpm = 100.0;

const intro = 0, secA = 4, secB = 20, brk = 28, bridge = 32, secA2 = 40;
const secB2 = 56, outro = 64, endBar = 72;
const totalRows = endBar * rowsPerBar;
const loopRow = secA * rowsPerBar;

const _loop = 'Dmaj9 | Em9 | F#m9 | Gmaj9 A13';
const _bChords =
    'Bm9 | C#m7b5 F#7b9 | Bm9 | E13 | Gmaj9 | F#m9 | Em9 | A13sus A13';
const _brkChords = 'Bm9 | Bm9 | Gmaj9 | A13sus A13';
const _bridgeChords =
    'Gmaj9 | A13 | F#m9 | Bm9 | Gmaj9 | A13 | Cmaj9 | Bb13sus Bb13';
const _finish = 'Dmaj9 | Gmaj9 A13 | Dmaj9 | Dmaj9';

/// Bars from [secA2] on are a half step up (E-flat).
const keyChange = 1;

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  ...chordBars(_brkChords, brk),
  ...chordBars(_bridgeChords, bridge),
  for (var b = secA2; b < secB2; b += 4)
    ...chordBars(_loop, b, transpose: keyChange),
  ...chordBars(_bChords, secB2, transpose: keyChange),
  ...chordBars(_loop, outro, transpose: keyChange),
  ...chordBars(_finish, outro + 4, transpose: keyChange),
];

int _shift(int bar) => bar >= secA2 ? keyChange : 0;

bool _isLoop(int bar) =>
    bar < secB || (bar >= secA2 && bar < secB2) || bar >= outro;

// --- Melodies ---------------------------------------------------------------

/// The hook: a racing line that climbs with the chords, then answers
/// itself higher.
const _hook =
    'A4:2 D5:2 F#5:2 A5:3 G#5:1 A5:2 C#6:2 E6:2 '
    'D6:3 B5:3 G5:2 F#5:2 E5:2 r:4 '
    'C#5:2 E5:2 G#5:2 B5:3 A5:1 B5:2 E6:2 C#6:2 '
    'B5:3 A5:3 F#5:2 G5:3 E5:3 C#5:2 '
    'A4:2 D5:2 F#5:2 A5:3 G#5:1 A5:2 C#6:2 F#6:2 '
    'E6:3 D6:3 B5:2 G5:2 F#5:2 E5:2 D5:2 '
    'E5:2 F#5:2 A5:2 C#6:3 B5:1 A5:2 G#5:2 E5:2 '
    'F#5:4 D5:2 B4:2 C#5:2 E5:2 A5:4';

const _bTune =
    'F#5:6 E5:2 D5:4 C#5:4 '
    'E5:4 G5:4 A#5:3 G5:3 E5:2 '
    'D5:8 r:2 B4:2 C#5:2 D5:2 '
    'E5:4 G#5:4 B5:3 D6:3 C#6:2 '
    'B5:6 A5:2 F#5:4 D5:4 '
    'C#5:4 E5:4 G#5:3 A5:3 C#6:2 '
    'B5:6 G5:2 E5:4 D5:4 '
    'E5:4 D5:4 C#5:4 E5:4';

const _bridgeTune =
    'D6:6 B5:2 A5:4 F#5:4 '
    'G5:6 E5:2 C#5:4 E5:4 '
    'A5:6 G#5:2 E5:4 C#5:4 '
    'D5:8 F#5:4 A5:4 '
    'B5:6 D6:2 F#6:4 E6:4 '
    'C#6:6 A5:2 G5:4 E5:4 '
    'E5:4 G5:4 B5:4 D6:4 '
    'C6:4 Eb6:4 D6:4 F6:4';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

// --- Parts ------------------------------------------------------------------

/// Amiga Paula, the funk kit: punchy kick, a cracking snare, tight hats,
/// a crash, ghost notes and a jingle.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final kickI = p.instrument(
    Instrument(
      name: 'Punch Kick',
      sample: kick(
        'Punch Kick',
        f0: 58,
        sweep: 160,
        sweepT: 0.02,
        decay: 0.14,
        click: 0.6,
        drive: 2.8,
        lpHz: 6500,
        len: 0.3,
        seed: 43,
      ),
    ),
  );
  final snareI = p.instrument(
    Instrument(
      name: 'Crack Snare',
      sample: snare(
        'Crack Snare',
        tone: 200,
        tone2: 350,
        crackHz: 2400,
        crack: 2.9,
        wires: 1.2,
        wiresHz: 1500,
        wireDecay: 0.07,
        len: 0.28,
        lpHz: 10500,
        tail: 0.1,
        drive: 1.6,
        taps: const [(6, 0.25), (12, 0.18), (19, 0.1)],
        seed: 47,
      ),
    ),
  );
  final hatI = p.instrument(
    Instrument(
      name: 'Tight Hat',
      sample: hat('Tight Hat', decay: 0.02, len: 0.08, seed: 51),
    ),
  );
  final ohatI = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hat('Open Hat', decay: 0.13, len: 0.36, seed: 57),
    ),
  );
  final crashI = p.instrument(Instrument(name: 'Crash', sample: crash()));
  final jingleI = p.instrument(Instrument(name: 'Jingle', sample: jingle()));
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

  // The crash rings on the fourth channel; ghosts and jingles keep off it
  // for eight rows (Paula would cut it dead).
  final crashes = {
    for (final b in [intro + 1, secA, secA + 8, secB, brk, bridge, secA2])
      barRow(b): 13,
    barRow(secA2 + 8): 12,
    barRow(secB2): 13,
    barRow(outro): 12,
    barRow(outro + 6): 15,
  };
  bool ringing(int row) => crashes.keys.any((c) => row > c && row < c + 8);

  void k(int row, [int vol = 15]) => hit(0, row, kickI, vol);
  void s(int row, [int vol = 15]) => hit(1, row, snareI, vol, late: 1);
  void h(int row, int vol, {bool open = false}) =>
      hit(2, row, open ? ohatI : hatI, vol);
  void g(int row, int vol) {
    if (!ringing(row)) hit(3, row, snareI, vol, late: 1);
  }

  void j(int row, int vol) {
    if (!ringing(row)) hit(3, row, jingleI, vol);
  }

  /// The breakbeat; [hard] = the break section (more ghosts, open hats).
  void groove(
    int bar, {
    bool fill = false,
    bool hard = false,
    bool jingles = false,
  }) {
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
    for (var i = 0; i < 16; i++) {
      if (second && i == 14 && !fill) {
        h(r0 + i, 8, open: true);
      } else if (!(second && i == 15 && !fill)) {
        h(r0 + i, i.isOdd ? 5 : (i % 4 == 0 ? 10 : 8));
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
    if (jingles) {
      j(r0 + 4, 7);
      j(r0 + 12, 7);
    }
    if (fill) {
      g(r0 + 13, 7);
      g(r0 + 14, 9);
      s(r0 + 15, 13);
    }
  }

  // The countdown bar: hats on the beeps only, a snare pickup on "GO".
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
    groove(b, fill: b == brk - 1, jingles: true);
  }
  for (var b = brk; b < bridge; b++) {
    groove(b, hard: true, fill: b == bridge - 1);
  }
  for (var b = bridge; b < secA2; b++) {
    groove(b, fill: b == secA2 - 1, jingles: b >= bridge + 4);
  }
  for (var b = secA2; b < secB2; b++) {
    groove(b, fill: b == secA2 + 7 || b == secB2 - 1, hard: b >= secA2 + 8);
  }
  for (var b = secB2; b < outro; b++) {
    groove(b, fill: b == outro - 1, jingles: true);
  }
  for (var b = outro; b < outro + 6; b++) {
    groove(b, fill: b == outro + 5);
  }
  // The finish line.
  final fin = barRow(outro + 6);
  k(fin);
  s(fin, 14);
  for (final e in crashes.entries) {
    hit(3, e.key, crashI, e.value);
  }
  return p;
}

/// The record on a second Amiga: an organ-and-brass funk record, chopped
/// per half bar; the DJ's quick cuts; the crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.2, period: 40);

  SampleData chop(String name, List<int> chord, int root) => recordChop(
    'Chop $name',
    [
      Strike(0, chord, recOrgan, gain: 0.13, beats: 1.7),
      Strike(0, chord.sublist(2), recBrass, gain: 0.2, beats: 0.4, vel: 0.85),
      Strike(
        0.75,
        chord.sublist(2),
        recBrass,
        gain: 0.15,
        beats: 0.2,
        vel: 0.7,
      ),
      Strike(
        1.5,
        chord.sublist(3),
        recBrass,
        gain: 0.13,
        beats: 0.25,
        vel: 0.65,
      ),
    ],
    bpm: tempoBpm,
    root: root,
    hpHz: 200,
    lpHz: 7500,
    drive: 1.8,
  );

  final specs = {
    'Dmaj9': ([50, 57, 61, 64, 66, 69], 50),
    'Em9': ([52, 59, 62, 66, 67, 71], 52),
    'F#m9': ([54, 61, 64, 68, 69, 73], 54),
    'Gmaj9': ([55, 62, 66, 69, 71, 74], 55),
    'A13': ([57, 61, 67, 71, 73, 78], 57),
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
  final stab = stabOf(recBrass, [62, 66, 69, 73], hpHz: 350, lpHz: 6500);
  final scratch = {
    for (final n in ['cut', 'chirp', 'transform', 'tear', 'flare', 'stab'])
      n: p.instrument(
        Instrument(name: 'Scratch $n', sample: scratchOf(n, stab, tempoBpm)),
      ),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void chopHalf(int row, {int vol = 14}) {
    final c = chordAt(chords, row).symbol;
    final bar = row ~/ rowsPerBar;
    // (Transposed chords keep their symbol; Paula plays the chop a half
    // step up from its period table.)
    p.put(0, row, note: roots[c]! + _shift(bar), inst: chop0[c], vol: vol);
  }

  void chopBar(int bar, {int vol = 14, bool stutter = true}) {
    final r0 = barRow(bar);
    chopHalf(r0, vol: vol);
    chopHalf(r0 + 8, vol: vol - 1);
    if (stutter && bar % 4 == 2) {
      final c = chordAt(chords, r0).symbol;
      for (final (row, v) in [(11, vol - 3), (14, vol - 4), (15, vol - 5)]) {
        p.put(
          1,
          r0 + row,
          note: roots[c]! + _shift(bar),
          inst: chop0[c],
          vol: v,
          fx: 'A',
        );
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

  for (var b = intro + 1; b < outro + 6; b++) {
    if (_isLoop(b)) chopBar(b, stutter: b >= secA);
  }
  // The break: a producer flipping the record: the F#m9 chop up a fourth
  // is a Bm9, the Dmaj9 chop over it a Bm11, each choked short.
  for (var b = brk; b < brk + 3; b++) {
    final r0 = barRow(b);
    p.put(1, r0, note: 59, inst: chop0['F#m9'], vol: 12, fx: 'A');
    p.put(1, r0 + 2, fx: 'A', param: 0x0F);
    p.put(1, r0 + 6, note: 50, inst: chop0['Dmaj9'], vol: 11, fx: 'A');
    p.put(1, r0 + 8, fx: 'A', param: 0x0F);
  }
  p.put(0, barRow(brk + 3) + 8, note: 57, inst: chop0['A13'], vol: 13);
  // The finish: the Dmaj9 chop (a half step up), let ring, crackle out.
  final fin = barRow(outro + 6);
  p.put(0, fin, note: 51, inst: chop0['Dmaj9'], vol: 14);
  for (var i = 0; i < 12; i++) {
    p.put(3, fin + 8 + i, vol: 11 - i);
  }
  p.put(3, fin + 20, note: noteCut);

  scr(intro, 12, 'cut', 12);
  scr(secA + 7, 12, 'chirp');
  scr(secA + 15, 8, 'transform', 12);
  scr(secB - 1, 12, 'cut');
  // The break's cuts.
  scr(brk, 8, 'cut');
  scr(brk, 12, 'chirp');
  scr(brk + 1, 4, 'tear');
  scr(brk + 1, 12, 'cut');
  scr(brk + 2, 8, 'flare');
  scr(brk + 3, 4, 'cut');
  scr(brk + 3, 12, 'stab');
  // In the hook's gaps.
  scr(secA2 + 1, 12, 'cut');
  scr(secA2 + 5, 14, 'stab', 12);
  scr(secA2 + 9, 12, 'chirp');
  scr(secA2 + 15, 8, 'transform', 12);
  scr(outro + 1, 12, 'cut', 12);
  return p;
}

/// The OPL2: clavinet riff (a bright buzz voice, keyed short), organ
/// holding chords, the starting-light beeps.
Part keysPart() {
  final p = _part('keys', 'opl2');
  final clav = p.instrument(
    Instrument(
      name: 'Clavinet',
      patch: 'lead',
      duty: envOf([15, 14, 13, 12, 11]),
    ),
  );
  final organ = p.instrument(
    Instrument(
      name: 'Organ',
      patch: 'organ',
      pitch: sineVibrato(delay: 20, depth: 1, period: 9),
      duty: envOf([8]),
    ),
  );
  final beep = p.instrument(
    Instrument(name: 'Start Beep', patch: 'bell', duty: envOf([4])),
  );

  // The countdown: 3, 2, 1, GO.
  for (final r in [0, 4, 8]) {
    p.note(6, barRow(intro) + r, 81, 2, inst: beep, vol: 13);
  }
  p.note(6, barRow(intro) + 12, 93, 10, inst: beep, vol: 14);

  /// The clav riff: rootless three-note stabs on syncopated 16ths, each
  /// keyed for a row (the OPL2's release lets it ring a little).
  List<int>? prev;
  void clavBar(int bar, {int vol = 12, bool sparse = false}) {
    final r0 = barRow(bar);
    final hits = sparse
        ? const [(0, 0), (6, -2), (10, -1)]
        : bar.isEven
        ? const [(0, 0), (3, -3), (6, -1), (10, -2), (11, -4), (14, -1)]
        : const [(0, 0), (2, -3), (6, -1), (8, -2), (11, -1), (14, -2)];
    for (final (off, dv) in hits) {
      final c = chordAt(chords, r0 + off);
      final v = voice(c, 3, 62, 79, prev, rootless: true);
      prev = v;
      for (var k = 0; k < 3; k++) {
        p.note(k, r0 + off, v[k], 1, inst: clav, vol: vol + dv);
      }
    }
  }

  List<int>? oprev;
  void held(int from, int to, {int vol = 10}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final v = voice(sp.chord, 3, 55, 72, oprev, rootless: true);
      oprev = v;
      for (var k = 0; k < 3; k++) {
        p.note(3 + k, sp.row, v[k], sp.len - 1, inst: organ, vol: vol);
      }
    }
  }

  for (var b = intro + 2; b < secA; b++) {
    clavBar(b, sparse: b == intro + 2);
  }
  for (var b = secA; b < secB; b++) {
    clavBar(b);
  }
  for (var b = secB; b < brk; b++) {
    clavBar(b, sparse: true, vol: 11);
  }
  held(secB, brk);
  held(brk, bridge, vol: 9);
  for (var b = bridge; b < secA2; b++) {
    clavBar(b, sparse: b < bridge + 4, vol: 11);
  }
  held(bridge, secA2, vol: 11);
  for (var b = secA2; b < secB2; b++) {
    clavBar(b);
  }
  for (var b = secB2; b < outro; b++) {
    clavBar(b, sparse: true, vol: 11);
  }
  held(secB2, outro);
  for (var b = outro; b < outro + 6; b++) {
    clavBar(b);
  }
  held(outro + 4, outro + 6, vol: 10);
  final fin = barRow(outro + 6);
  for (var k = 0; k < 3; k++) {
    p.note(3 + k, fin, [62, 65, 67][k], 24, inst: organ, vol: 11);
  }
  return p;
}

/// The YM2612: slap bass (its sub-octave operator gives the low end) and
/// three channels of FM brass hits.
Part fmPart() {
  final p = _part('fm', 'fm');
  final bass = p.instrument(
    Instrument(name: 'Slap Bass', patch: 'bass', duty: envOf([11, 10, 9, 8])),
  );
  final brass = p.instrument(
    Instrument(
      name: 'FM Brass',
      patch: 'brass',
      duty: envOf([12, 11, 10, 9, 8]),
    ),
  );

  for (var b = intro + 1; b < outro + 6; b++) {
    final style = switch (b) {
      < secB => 'funk',
      < brk => 'walk',
      < bridge => 'boom',
      < bridge + 4 => 'two',
      < secA2 => 'funk',
      < secB2 => 'funk',
      < outro => 'walk',
      _ => 'funk',
    };
    bassBar(p, 0, chords, b, style, inst: bass, vol: 14, lo: 43);
  }
  p.note(0, barRow(outro + 6), 51, 16, inst: bass, vol: 14);

  List<int>? prev;
  void stab(int row, int len, int vol) {
    final v = voice(chordAt(chords, row), 3, 60, 77, prev, rootless: true);
    prev = v;
    for (var k = 0; k < 3; k++) {
      p.note(1 + k, row, v[k], len, inst: brass, vol: vol);
    }
  }

  // B and B': hits pushing into each other bar.
  for (final start in [secB, secB2]) {
    for (var b = start; b < start + 8; b++) {
      if (b.isOdd) stab(barRow(b) + 14, 2, 11);
    }
    stab(barRow(start + 7) + 8, 2, 12);
    stab(barRow(start + 7) + 11, 2, 12);
  }
  // The break: hits on the one and the 2-and.
  for (var b = brk; b < bridge; b++) {
    stab(barRow(b), 2, 12);
    if (b < bridge - 1) stab(barRow(b) + 6, 1, 10);
  }
  stab(barRow(bridge - 1) + 8, 2, 12);
  stab(barRow(bridge - 1) + 11, 2, 12);
  stab(barRow(bridge - 1) + 14, 2, 13);
  // Into the key change.
  stab(barRow(secA2 - 1) + 8, 3, 12);
  stab(barRow(secA2 - 1) + 12, 4, 13);
  // The finish line.
  stab(barRow(outro + 6), 20, 13);
  return p;
}

/// The S-DSP band: muted trumpet (the hook), flute, two more horns for the
/// soli, vibes.
Part bandPart() {
  final p = _part('band', 'snes');
  final trumpet = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: sustainEnv(15, 8, attack: [12, 14]),
      pitch: sineVibrato(delay: 16, depth: 3, period: 9, scoop: 8),
    ),
  );
  final horn = p.instrument(
    Instrument(
      name: 'Horn Section',
      sample: trumpetSample(),
      volume: sustainEnv(13, 8, attack: [10, 12]),
      pitch: sineVibrato(delay: 20, depth: 2, period: 9, scoop: 5),
    ),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: sustainEnv(15, 14, attack: [11, 13, 14]),
      pitch: sineVibrato(delay: 12, depth: 3, period: 9),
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
  void fl(List<N> l, {int vol = 13, int up = 0}) => p.play(
    1,
    [for (final n in l) n.shifted(semis: up)],
    inst: flute,
    vol: vol,
    gap: true,
  );

  void soli(List<N> l, {int vol = 15}) {
    lead(l, vol: vol);
    for (final (ch, depth) in [(2, 1), (3, 2)]) {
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

  lead(line(_hook, barRow(secA)));
  final a2 = line(_hook, barRow(secA + 8));
  lead(a2);
  fl(a2, vol: 11, up: 12);
  soli(line(_bTune, barRow(secB)));
  fl(line(_bridgeTune, barRow(bridge)), vol: 15);
  final h1 = line(_hook, barRow(secA2), transpose: keyChange);
  soli(h1);
  fl(h1, vol: 11, up: 12);
  final h2 = line(_hook, barRow(secA2 + 8), transpose: keyChange);
  lead(h2);
  fl(h2, vol: 12, up: 12);
  soli(line(_bTune, barRow(secB2), transpose: keyChange));
  final h3 = line(_hook, barRow(outro), transpose: keyChange);
  lead([
    for (final n in h3)
      if (n.row < barRow(outro + 4)) n,
  ]);
  fl(
    [
      for (final n in h3)
        if (n.row < barRow(outro + 4)) n,
    ],
    vol: 11,
    up: 12,
  );
  // Into the finish: the hook's last bar, then the 9th on top.
  lead(
    line(
      'F#5:4 D5:2 B4:2 C#5:2 E5:2 A5:4',
      barRow(outro + 5),
      transpose: keyChange,
    ),
  );
  lead(line('E6:16', barRow(outro + 6), transpose: keyChange), vol: 14);

  final rr = RoundRobin(p, [4, 5, 6], vibes);
  // A: chord sparkles on the 4-and, pushing into the next bar.
  for (final start in [secA, secA2]) {
    for (var b = start; b < start + 16; b += 2) {
      final row = barRow(b + 1) + 14;
      final v = voice(chordAt(chords, row), 3, 72, 86, null, rootless: true);
      rr.play([for (var k = 0; k < 3; k++) N(row, v[k], 2)], 8, ring: 6);
    }
  }
  // Bridge: two notes a beat, climbing.
  for (var b = bridge; b < secA2; b++) {
    final c = chordAt(chords, barRow(b));
    final v = voice(c, 4, 67 + (b - bridge), 88, null, rootless: true);
    rr.play([for (var k = 0; k < 4; k++) N(barRow(b) + k * 4 + 2, v[k], 2)], 9);
  }
  // The victory arpeggio.
  rr.play(line('Eb5:1 G5:1 Bb5:1 D6:1 F6:12', barRow(outro + 6)), 11, ring: 16);
  return p;
}

/// Every part, in mixing order (note cuts timed to the driver's rows).
List<Part> parts() => [
  for (final p in [drumsPart(), chopsPart(), keysPart(), fmPart(), bandPart()])
    fixGaps(p, totalRows),
];

const _spb = rowsPerBar * 60 / (tempoBpm * 4);
double _s(num bar) => bar * _spb;

final List<Stem> stems = [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -7.5,
    eq: (1.5, -1, 0.5),
    reverb: 0,
    highPass: 36,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.04,
    level: -9.5,
    eq: (-1, 1.5, 2),
    reverb: 0.1,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.3,
    level: -21,
    eq: (-6, 0, 2.5),
    reverb: 0.04,
  ),
  const Stem(
    'ghosts',
    'drums',
    {3},
    pan: -0.24,
    level: -21,
    eq: (-4, 0.5, 1.5),
    reverb: 0.08,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.06,
    level: -16,
    eq: (-1, 0.5, 0.5),
    reverb: 0.08,
    lowPass: [(0, 400), (_s(1), 600), (_s(3), 2500), (_s(4), 20000)],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: 0.28,
    level: -15,
    eq: (-3, 1.5, 0.5),
    reverb: 0.08,
    echo: 0.08,
  ),
  const Stem('crackle', 'chops', {3}, level: -34, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'clav',
    'keys',
    {0, 1, 2},
    pan: 0.3,
    level: -18,
    eq: (-4, 1, 1),
    reverb: 0.1,
    chorus: true,
    width: 0.5,
  ),
  const Stem(
    'organ',
    'keys',
    {3, 4, 5},
    pan: -0.28,
    level: -20.5,
    eq: (-3, 0, 0),
    reverb: 0.18,
    chorus: true,
    width: 0.7,
  ),
  const Stem(
    'beeps',
    'keys',
    {6},
    pan: 0,
    level: -15,
    eq: (-4, 0, 0),
    reverb: 0.15,
    echo: 0.15,
  ),
  const Stem(
    'bass',
    'fm',
    {0},
    level: -10.5,
    eq: (1.5, 0, -1),
    reverb: 0,
    highPass: 34,
  ),
  const Stem(
    'brass',
    'fm',
    {1, 2, 3},
    pan: -0.12,
    level: -18,
    eq: (-3, 1, 0),
    reverb: 0.14,
  ),
  const Stem(
    'trumpet',
    'band',
    {0},
    pan: 0.08,
    level: -12.5,
    eq: (-4, 1, 0.5),
    reverb: 0.12,
    echo: 0.08,
  ),
  const Stem(
    'flute',
    'band',
    {1},
    pan: 0.32,
    level: -16.5,
    eq: (-4, 0, 0.5),
    reverb: 0.16,
    echo: 0.1,
  ),
  const Stem(
    'horns',
    'band',
    {2, 3},
    pan: -0.3,
    level: -18,
    eq: (-4, 0.5, 0),
    reverb: 0.16,
  ),
  const Stem(
    'vibes',
    'band',
    {4, 5, 6},
    pan: -0.4,
    level: -20,
    eq: (-4, 0, 1),
    reverb: 0.2,
    echo: 0.08,
  ),
];

/// A tighter room, an 8th-note echo, more tape drive (it's a race).
const mixSettings = MixSettings(
  reverbSize: 0.4,
  reverbDamp: 0.6,
  echoMs: 60000 / tempoBpm / 2,
  echoFeedback: 0.25,
  echoDamp: 0.65,
  masterEq: (1.5, 0.5, 1),
  masterMidHz: 350,
  tapeDrive: 3.5,
  tapeTone: 12000,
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
  key: 'D major -> E-flat major',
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
    'keys': ('Clav, Organ & Lights', 'keys'),
    'fm': ('Slap Bass & Brass', 'bass_brass'),
    'band': ('Band', 'band'),
  },
);
