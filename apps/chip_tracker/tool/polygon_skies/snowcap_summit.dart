// Track 6, "Snowcap Summit": the ice mountain, as cold, sparkly jazz hop.
// E minor, 86 BPM (timer driver at 57.33 Hz, 10 frames a row) with 58 %
// swing, 64 bars:
//
//   bar  0 Intro    a brush sweeps, the record needle-drops: our strings-
//                   and-celesta loop, low-passed and opening up; the airy
//                   pad and the SCC's whistling wind; brushed drums and the
//                   round bass from bar 4, the glockenspiel teasing the hook
//   bar  8 A        the hook on the S-DSP celesta over the loop
//                   (Em9 Cmaj9 Am9 B7b9), glockenspiel answers; the pad and
//                   the glockenspiel an octave up join for the second eight
//   bar 24 B        the Rhodes comps, the flute takes a tune over
//                   Gmaj9 F#m7b5-B7b9 Em9 A13, the bass walks, the SCC bells
//                   sparkle
//   bar 32 Bridge   the summit view (C major colours): kick and brushes
//                   only, the celesta's tune over SCC bell arpeggios with
//                   their tracker echo, the pad and Rhodes
//   bar 40 A'       the loop and the hook, celesta and glockenspiel in
//                   octaves, flute under it, the DJ in the gaps
//   bar 48 B'       the flute tune an octave up, the celesta doubling
//   bar 56 Outro    the loop, the beat thins, the hook's first phrase, a
//                   last Em9 and the record's filter closes like snowfall
//
// The order list loops back to A (bar 8).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart' show crackleSample, fluteSample, rootNote;
import 'kit_ext/mid.dart';

const title = 'Snowcap Summit';
const trackNumber = 6;

const speed = 10, swing = 58;
const tempoBpm = 86.0;

const intro = 0, secA = 8, secB = 24, bridge = 32, secA2 = 40, secB2 = 48;
const outro = 56, endBar = 64;
const totalRows = endBar * rowsPerBar;
const loopRow = secA * rowsPerBar;

const _loop = 'Em9 | Cmaj9 | Am9 | B7b9';
const _bChords =
    'Gmaj9 | F#m7b5 B7b9 | Em9 | A13 | Cmaj9 | F#m7b5 B7b9 | Em9 A13 | Am9 B7b9';
const _bridgeChords = 'Cmaj9 | Bm7 | Am9 | Gmaj9 | Cmaj9 | Bm7 | F#m7b5 | B7b9';
const _outroChords = '$_loop | Em9 | Cmaj9 | Em9 | Em9';

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  ...chordBars(_bridgeChords, bridge),
  for (var b = secA2; b < secB2; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB2),
  ...chordBars(_outroChords, outro),
];

bool _isLoop(int bar) =>
    bar < secB || (bar >= secA2 && bar < secB2) || bar >= outro;

// --- Melodies ---------------------------------------------------------------

/// The hook: a wistful call and answer that climbs, four two-bar phrases.
const _hook =
    'r:2 B4:2 E5:2 F#5:2 G5:4 F#5:2 E5:2 '
    'D5:3 E5:3 B4:2 r:8 '
    'r:2 A4:2 C5:2 E5:2 G5:4 F#5:2 E5:2 '
    'D#5:4 F#5:2 A5:6 r:4 '
    'r:2 B4:2 E5:2 F#5:2 G5:4 B5:2 A5:2 '
    'G5:3 F#5:3 E5:2 D5:4 B4:4 '
    'r:2 C5:2 E5:2 A5:2 G5:4 F#5:2 E5:2 '
    'F#5:6 D#5:2 B4:4 r:4';

/// Glockenspiel answers in the hook's gaps.
const _answers =
    'r:16 r:8 G5:2 B5:2 D6:4 '
    'r:16 r:12 C6:2 B5:2 '
    'r:16 r:16 '
    'r:16 r:12 F#5:2 B5:2';

const _bTune =
    'B5:6 A5:2 F#5:4 D5:4 '
    'E5:4 C5:4 D#5:3 F#5:3 A5:2 '
    'G5:8 r:2 E5:2 F#5:2 G5:2 '
    'F#5:4 C#5:4 E5:3 G5:3 F#5:2 '
    'E5:6 D5:2 B4:4 G5:4 '
    'A5:4 E5:4 F#5:3 A5:3 C6:2 '
    'B5:6 G5:2 E5:4 C#5:4 ';
const _bEnd = 'A4:4 C5:4 D#5:4 F#5:4';
const _b2End = 'C5:4 E5:4 D#5:4 F#5:4';

const _bridgeTune =
    'G5:6 B5:2 E6:4 D6:4 '
    'D6:8 A5:4 F#5:4 '
    'E5:6 G5:2 B5:4 C6:4 '
    'B5:8 F#5:4 A5:4 '
    'G5:6 B5:2 E6:4 G6:4 '
    'F#6:8 D6:4 B5:4 '
    'A5:6 C6:2 E6:4 C6:4 '
    'B5:4 A5:4 F#5:4 D#5:4';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

// --- Parts ------------------------------------------------------------------

/// Amiga Paula, brushed kit: soft kick, a crisp snare, tight hats, and on
/// the fourth channel brush taps, sweeps and a jingle stick.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final kickI = p.instrument(
    Instrument(
      name: 'Soft Kick',
      sample: kick(
        'Soft Kick',
        f0: 55,
        sweep: 95,
        sweepT: 0.024,
        decay: 0.17,
        click: 0.22,
        drive: 1.8,
        lpHz: 3800,
        len: 0.38,
        seed: 5,
      ),
    ),
  );
  final snareI = p.instrument(
    Instrument(
      name: 'Crisp Snare',
      sample: snare(
        'Crisp Snare',
        tone: 215,
        tone2: 360,
        crackHz: 2700,
        crack: 2.6,
        wires: 1.35,
        wiresHz: 2000,
        wireDecay: 0.06,
        len: 0.3,
        lpHz: 11500,
        tail: 0.08,
        taps: const [(7, 0.26), (13, 0.18), (21, 0.12)],
        seed: 19,
      ),
    ),
  );
  final hatI = p.instrument(
    Instrument(
      name: 'Tight Hat',
      sample: hat('Tight Hat', decay: 0.018, len: 0.08, seed: 9),
    ),
  );
  final ohatI = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hat('Open Hat', decay: 0.12, len: 0.4, seed: 13),
    ),
  );
  final tapI = p.instrument(Instrument(name: 'Brush Tap', sample: brushTap()));
  final sweepI = p.instrument(
    Instrument(name: 'Brush Sweep', sample: brushSweep(tempoBpm)),
  );
  final jingleI = p.instrument(
    Instrument(name: 'Jingle Stick', sample: jingle()),
  );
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

  void k(int row, [int vol = 15]) => hit(0, row, kickI, vol);
  void s(int row, [int vol = 14]) => hit(1, row, snareI, vol, late: 1);
  void h(int row, int vol, {bool open = false, int late = 0}) =>
      hit(2, row, open ? ohatI : hatI, vol, late: late);
  void t(int row, int vol) => hit(3, row, tapI, vol, late: 1);
  void j(int row, int vol) => hit(3, row, jingleI, vol);
  void sw(int row, int vol) => hit(3, row, sweepI, vol);

  void groove(
    int bar, {
    bool busy = false,
    bool fill = false,
    bool jingles = true,
  }) {
    final r0 = barRow(bar);
    final second = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!second) {
      k(r0 + 6, 10);
      k(r0 + 10, 14);
    } else {
      k(r0 + 9, 11);
      k(r0 + 10, 14);
      if (turn && !fill) k(r0 + 15, 9);
    }
    s(r0 + 4);
    s(r0 + 12, fill ? 12 : 14);
    for (var i = 0; i < 16; i += 2) {
      final off = i % 4 == 2;
      if (turn && i == 14) {
        h(r0 + i, 7, open: true);
      } else {
        h(r0 + i, off ? 7 : 10, late: off ? 1 : 0);
      }
    }
    if (busy) {
      for (final i in [3, 7, 11]) {
        h(r0 + i, 4, late: 1);
      }
    } else if (second) {
      h(r0 + 11, 4, late: 1);
    }
    // Brush taps around the backbeat; the jingle stick on the 4-and.
    if (!second) {
      t(r0 + 2, 4);
      t(r0 + 7, 5);
      t(r0 + 15, 4);
    } else {
      t(r0 + 6, 5);
      t(r0 + 9, 4);
      if (jingles && (busy || turn)) {
        j(r0 + 14, busy ? 7 : 8);
      } else if (!fill) {
        t(r0 + 14, 4);
      }
    }
    if (busy && !second) j(r0 + 13, 5);
    if (fill) {
      t(r0 + 13, 6);
      t(r0 + 14, 8);
      s(r0 + 15, 11);
    }
  }

  /// Kick and brushes: a sweep every half bar, taps on 2 and 4.
  void brushes(int bar, {bool kickToo = true, int vol = 10}) {
    final r0 = barRow(bar);
    if (kickToo) {
      k(r0, 12);
      k(r0 + 10, 11);
    }
    sw(r0, vol);
    sw(r0 + 8, vol - 1);
    h(r0 + 4, 6);
    h(r0 + 12, 6);
  }

  // Intro: a brush alone (the needle drop), then kick and hats.
  brushes(intro, kickToo: false, vol: 9);
  brushes(intro + 1, kickToo: false, vol: 9);
  brushes(intro + 2);
  brushes(intro + 3);
  k(barRow(intro + 3) + 14, 10);
  for (var b = intro + 4; b < secA; b++) {
    groove(b, fill: b == secA - 1, jingles: false);
  }
  for (var b = secA; b < secB; b++) {
    groove(b, fill: b == secB - 1, jingles: b >= secA + 8);
  }
  for (var b = secB; b < bridge; b++) {
    groove(b, busy: true, fill: b == bridge - 1);
  }
  for (var b = bridge; b < bridge + 7; b++) {
    brushes(b);
  }
  // Bar 39: the snare back with a brush roll into A'.
  final r39 = barRow(bridge + 7);
  k(r39);
  k(r39 + 10, 12);
  s(r39 + 4, 12);
  sw(r39, 9);
  for (var i = 8; i < 16; i++) {
    t(r39 + i, 4 + (i - 8));
  }
  s(r39 + 12, 13);
  h(r39 + 14, 8, open: true);
  for (var b = secA2; b < secB2; b++) {
    groove(b, fill: b == secB2 - 1);
  }
  for (var b = secB2; b < outro; b++) {
    groove(b, busy: true, fill: b == outro - 1);
  }
  for (var b = outro; b < outro + 4; b++) {
    groove(b);
  }
  for (var b = outro + 4; b < outro + 6; b++) {
    brushes(b);
  }
  final last = barRow(outro + 6);
  k(last, 13);
  s(last, 11);
  h(last, 8, open: true);
  return p;
}

/// The record on a second Amiga: strings, vibes and celesta, chopped one
/// chord at a time, plus the scratches (a bell-and-strings stab) and the
/// crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.6, period: 56);

  SampleData chop(String name, List<int> chord, (int, int) sparkle, int root) =>
      recordChop(
        'Chop $name',
        [
          Strike(0, chord, recStrings, gain: 0.2, beats: 1.85),
          Strike(0, chord.sublist(1), recVibe, gain: 0.16, vel: 0.6),
          Strike(1.0, chord.sublist(2), recVibe, gain: 0.12, vel: 0.45),
          Strike(0.6, [sparkle.$1], recCelesta, gain: 0.22, vel: 0.7),
          Strike(1.6, [sparkle.$2], recCelesta, gain: 0.16, vel: 0.55),
        ],
        bpm: tempoBpm,
        root: root,
        hpHz: 190,
        lpHz: 7500,
      );

  final specs = {
    'Em9': ([52, 59, 62, 66, 67], (83, 78), 52),
    'Cmaj9': ([48, 55, 59, 62, 64], (79, 74), 48),
    'Am9': ([45, 55, 60, 64, 71], (76, 71), 45),
    'B7b9': ([47, 57, 60, 63, 66], (78, 75), 47),
  };
  final chop0 = {
    for (final e in specs.entries)
      e.key: p.instrument(
        Instrument(
          name: 'Chop ${e.key}',
          sample: chop(e.key, e.value.$1, e.value.$2, e.value.$3),
          pitch: wow,
        ),
      ),
  };
  final roots = {for (final e in specs.entries) e.key: e.value.$3};
  final stab = stabOf(
    (f, t, v, h) => recGlock(f, t, v, h) * 0.7 + recStrings(f, t, v, h) * 0.8,
    [71, 76, 79, 83],
  );
  final scratch = {
    for (final n in ['baby', 'chirp', 'transform', 'tear', 'drag'])
      n: p.instrument(
        Instrument(name: 'Scratch $n', sample: scratchOf(n, stab, tempoBpm)),
      ),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void chopBar(int bar, {int vol = 14, bool stutter = true}) {
    final r0 = barRow(bar);
    final c = chordAt(chords, r0).symbol;
    p.put(0, r0, note: roots[c], inst: chop0[c], vol: vol);
    p.put(0, r0 + 8, note: roots[c], inst: chop0[c], vol: vol - 1);
    if (stutter && bar % 4 == 3) {
      // The phrase's last beat chopped on the other channel: an 8th and
      // two 16ths, each choked by a volume fade.
      for (final (row, v) in [(10, vol - 3), (12, vol - 4), (14, vol - 5)]) {
        p.put(1, r0 + row, note: roots[c], inst: chop0[c], vol: v, fx: 'A');
        p.put(1, r0 + row + 1, fx: 'A', param: 0x0C);
      }
    }
  }

  void scr(int bar, int row, String name, [int vol = 12]) => p.put(
    2,
    barRow(bar) + row,
    note: rootNote,
    inst: scratch[name],
    vol: vol,
  );

  p.put(3, 0, note: rootNote, inst: vinyl, vol: 11);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 11);

  for (var b = 0; b < endBar - 2; b++) {
    if (_isLoop(b)) chopBar(b, stutter: b >= intro + 4 && b < outro + 4);
  }
  // The last Em9, its volume falling as the filter closes; the crackle
  // fades with it.
  final fin = barRow(endBar - 2);
  p.put(0, fin, note: 52, inst: chop0['Em9'], vol: 13);
  p.put(0, fin + 8, note: 52, inst: chop0['Em9'], vol: 11);
  p.put(
    0,
    fin + 16,
    note: 52,
    inst: chop0['Em9'],
    vol: 9,
    fx: 'A',
    param: 0x01,
  );
  p.put(0, fin + 31, note: noteCut);
  for (var i = 0; i < 12; i++) {
    p.put(3, fin + 16 + i, vol: 10 - (i * 10 ~/ 12));
  }
  p.put(3, fin + 28, note: noteCut);

  scr(intro + 7, 8, 'drag', 11);
  scr(secA + 15, 12, 'chirp');
  scr(secB - 1, 8, 'baby');
  scr(secB - 1, 12, 'tear');
  scr(secA2 + 1, 8, 'baby');
  scr(secA2 + 3, 12, 'chirp');
  scr(secA2 + 5, 8, 'transform', 11);
  scr(secA2 + 7, 12, 'tear');
  scr(outro + 3, 8, 'baby', 11);
  return p;
}

/// The YM2612 E-Piano as a Rhodes (two banks of three channels).
Part keysPart() {
  final p = _part('keys', 'fm');
  final rhodes = p.instrument(
    Instrument(
      name: 'Rhodes',
      patch: 'epiano',
      volume: tremoloEnv([15, 15, 14, 13, 12, 12, 12, 13, 14, 15], 10),
      duty: envOf([7]),
    ),
  );
  List<int>? prev;
  var bank = 0;
  void hit(int row, int len, int vol) {
    final v = voice(chordAt(chords, row), 3, 57, 76, prev, rootless: true);
    prev = v;
    final base = 3 * (bank++ % 2);
    for (var k = 0; k < 3; k++) {
      p.note(base + k, row, v[k], len, inst: rhodes, vol: vol);
    }
  }

  void comp(int from, int to, {int vol = 12}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final bar = sp.row ~/ rowsPerBar;
      if (sp.len == 16) {
        hit(sp.row, 3, vol);
        hit(sp.row + 6, 4, vol - 2);
        if (bar.isOdd) hit(sp.row + 14, 2, vol - 3);
      } else {
        hit(sp.row, 3, vol);
        hit(sp.row + 6, 2, vol - 2);
      }
    }
  }

  void pads(int from, int to, {int vol = 10}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      hit(sp.row, sp.len - 1, vol);
    }
  }

  comp(secB, bridge);
  pads(bridge, secA2);
  comp(secB2, outro, vol: 13);
  hit(barRow(outro + 6), 28, 12);
  return p;
}

/// The S-DSP band: round bass, celesta (the hook), flute, glockenspiel
/// (two voices ringing over each other) and the airy pad (three voices).
Part bandPart() {
  final p = _part('band', 'snes');
  final bass = p.instrument(
    Instrument(
      name: 'Round Bass',
      sample: roundBassSample(),
      volume: sustainEnv(15, 6),
    ),
  );
  final celesta = p.instrument(
    Instrument(
      name: 'Celesta',
      sample: celestaSample(),
      volume: sustainEnv(15, 8),
    ),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: sustainEnv(15, 18, attack: [10, 12, 14]),
      pitch: sineVibrato(delay: 14, depth: 3, period: 11),
    ),
  );
  final glock = p.instrument(
    Instrument(
      name: 'Glockenspiel',
      sample: glockSample(),
      volume: sustainEnv(15, 14),
    ),
  );
  final pad = p.instrument(
    Instrument(
      name: 'Airy Pad',
      sample: airyPadSample(),
      volume: sustainEnv(15, 24),
    ),
  );

  // --- Bass -------------------------------------------------------------
  void bassRun(
    int from,
    int to,
    String Function(int bar) style, {
    int vol = 14,
  }) {
    for (var b = from; b < to; b++) {
      bassBar(p, 0, chords, b, style(b), inst: bass, vol: vol);
    }
  }

  bassRun(intro + 4, secA, (_) => 'two', vol: 13);
  bassRun(secA, secB, (b) => b < secA + 8 ? 'two' : 'boom');
  bassRun(secB, bridge, (b) => 'walk');
  bassRun(bridge, secA2, (b) => b == secA2 - 1 ? 'walk' : 'long', vol: 13);
  bassRun(secA2, secB2, (b) => b.isEven ? 'boom' : 'walk');
  bassRun(secB2, outro, (b) => 'walk');
  bassRun(outro, outro + 6, (_) => 'two', vol: 13);
  p.note(0, barRow(outro + 6), 40, 24, inst: bass, vol: 14);

  // --- Celesta and flute ------------------------------------------------
  void cel(List<N> l, {int vol = 15, int up = 0}) => p.play(
    1,
    [for (final n in l) n.shifted(semis: up)],
    inst: celesta,
    vol: vol,
    gap: true,
  );
  void fl(List<N> l, {int vol = 14, int up = 0}) => p.play(
    2,
    [for (final n in l) n.shifted(semis: up)],
    inst: flute,
    vol: vol,
    gap: true,
  );

  final glocks = RoundRobin(p, [3, 4], glock);

  cel(line(_hook, barRow(secA)));
  final a2 = line(_hook, barRow(secA + 8));
  cel(a2);
  glocks.play(a2, 8, up: 12, ring: 6);
  fl(line(_bTune + _bEnd, barRow(secB)));
  cel(line(_bridgeTune, barRow(bridge)), vol: 14);
  final hookC = line(_hook, barRow(secA2));
  cel(hookC);
  glocks.play(hookC, 8, up: 12, ring: 6);
  // The flute under it, in its low register, for the second half.
  fl([
    for (final n in hookC)
      if (n.row >= barRow(secA2 + 4)) n,
  ], vol: 11);
  final b2 = line(_bTune + _b2End, barRow(secB2));
  fl(b2, vol: 13, up: 12);
  cel(b2, vol: 11);
  // Outro: the hook's first phrase, then an Em9 broken upwards.
  cel(
    line(
      'r:2 B4:2 E5:2 F#5:2 G5:4 F#5:2 E5:2 D5:3 E5:3 B4:2 r:8',
      barRow(outro + 4),
    ),
    vol: 13,
  );
  glocks.play(
    line('E5:2 G5:2 B5:2 D6:2 F#6:8', barRow(outro + 6)),
    9,
    ring: 20,
  );

  // --- Glockenspiel -------------------------------------------------------
  // The tease in the intro: the hook's first half, an octave up, softly.
  glocks.play(
    [
      for (final n in line(_hook, barRow(intro + 4)))
        if (n.row < barRow(secA)) n,
    ],
    8,
    up: 12,
    ring: 10,
  );
  glocks.play(line(_answers, barRow(secA)), 10);
  // B: a sparkle on the long notes.
  for (final start in [secB, secB2]) {
    for (final b in [0, 2, 4, 6]) {
      final c = chordAt(chords, barRow(start + b) + 8);
      final v = voice(c, 3, 79, 93, null, rootless: true);
      glocks.play([
        for (var k = 0; k < 3; k++) N(barRow(start + b) + 8 + k * 2, v[k], 2),
      ], 7);
    }
  }

  // --- Airy pad -----------------------------------------------------------
  List<int>? prev;
  void padRun(int from, int to, {int vol = 9}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final v = voice(sp.chord, 3, 59, 79, prev, rootless: true);
      prev = v;
      for (var k = 0; k < 3; k++) {
        // Released early enough for the tail to finish before the next
        // chord keys on (no key-on over a sounding voice).
        p.note(5 + k, sp.row, v[k], sp.len - 3, inst: pad, vol: vol);
      }
    }
  }

  padRun(intro, secA, vol: 8);
  padRun(secA + 8, secB, vol: 7);
  padRun(bridge, secA2, vol: 9);
  padRun(secA2 + 8, secB2, vol: 7);
  padRun(outro, outro + 6, vol: 8);
  for (var k = 0; k < 3; k++) {
    p.note(5 + k, barRow(outro + 6), [59, 66, 71][k], 26, inst: pad, vol: 9);
  }
  return p;
}

/// The SCC shimmer: bell-wave arpeggios with a tracker echo on the next
/// two channels (three rows and six rows late, quieter each time), and a
/// sine "wind" whistling on channel 4.
Part shimmerPart() {
  final p = _part('shimmer', 'scc');
  final bell = p.instrument(
    Instrument(
      name: 'Bell Arp',
      patch: 'wave',
      volume: decayEnv([
        14,
        13,
        11,
        10,
        9,
        8,
        7,
        6,
        5,
        5,
        4,
        4,
        3,
        3,
        2,
        2,
        1,
        1,
        0,
      ]),
      duty: envOf([7]),
    ),
  );
  final wind = p.instrument(
    Instrument(
      name: 'Wind',
      patch: 'wave',
      volume: sustainEnv(9, 30, attack: [1, 2, 3, 4, 5, 6, 7, 8]),
      pitch: sineVibrato(delay: 6, depth: 5, period: 17),
      duty: envOf([0]),
    ),
  );

  /// Arpeggios of each chord's top notes: up in 16ths for two beats, a
  /// beat of rest, a last note.
  List<N> arps(int from, int to, {bool dense = false}) {
    final out = <N>[];
    for (var b = from; b < to; b++) {
      final r0 = barRow(b);
      for (final half in [0, 8]) {
        final c = chordAt(chords, r0 + half);
        final v = voice(c, 4, 74, 93, null, rootless: true);
        final order = (b + half ~/ 8).isEven ? [0, 1, 2, 3] : [3, 2, 1, 0];
        for (var i = 0; i < 4; i++) {
          out.add(N(r0 + half + i, v[order[i]], 1));
        }
        if (dense) out.add(N(r0 + half + 6, v[order[1]] + 12, 1));
      }
    }
    return out;
  }

  void shimmer(int from, int to, {int vol = 11, bool dense = false}) {
    final l = arps(from, to, dense: dense);
    p.play(0, l, inst: bell, vol: vol, end: '');
    trackerEcho(p, 1, l, inst: bell, vol: vol - 4, rows: 3, gap: false);
    trackerEcho(p, 2, l, inst: bell, vol: vol - 7, rows: 6, gap: false);
  }

  // Wind in the intro and the bridge: long sine notes on the top of the
  // chord.
  void windRun(int from, int to, {int vol = 12}) {
    for (var b = from; b < to; b += 2) {
      final c = chordAt(chords, barRow(b));
      final top = voice(c, 2, 83, 95, null, rootless: true).last;
      p.note(3, barRow(b), top, 28, inst: wind, vol: vol);
    }
  }

  windRun(intro, intro + 4, vol: 10);
  shimmer(intro + 6, secA, vol: 9);
  for (final b in [secB, secB2]) {
    shimmer(b + 4, b + 8, vol: 9);
  }
  shimmer(bridge, secA2, vol: 11, dense: true);
  windRun(bridge, secA2, vol: 9);
  shimmer(secA2 + 8, secB2, vol: 9);
  shimmer(outro, outro + 4, vol: 9);
  windRun(outro + 4, endBar, vol: 10);
  return p;
}

/// Every part, in mixing order (note cuts timed to the driver's rows).
List<Part> parts() => [
  for (final p in [
    drumsPart(),
    chopsPart(),
    keysPart(),
    bandPart(),
    shimmerPart(),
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
    level: -10,
    eq: (2, -1.5, 0),
    reverb: 0,
    highPass: 34,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.05,
    level: -13,
    eq: (-1, 1, 2),
    reverb: 0.16,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.32,
    level: -21.5,
    eq: (-6, 0, 2.5),
    reverb: 0.05,
  ),
  const Stem(
    'brushes',
    'drums',
    {3},
    pan: -0.25,
    level: -22,
    eq: (-5, 0, 1.5),
    reverb: 0.14,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.04,
    level: -15,
    eq: (-1, 0, 0.5),
    reverb: 0.1,
    lowPass: [
      (0, 380),
      (_s(2), 800),
      (_s(3.5), 3200),
      (_s(4), 20000),
      (_s(endBar - 3), 20000),
      (_s(endBar - 1), 1100),
      (_s(endBar), 350),
    ],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: 0.28,
    level: -17,
    eq: (-3, 1, 0),
    reverb: 0.12,
    echo: 0.1,
  ),
  const Stem('crackle', 'chops', {3}, level: -33, eq: (-6, 0, -1), reverb: 0),
  const Stem(
    'rhodes',
    'keys',
    {0, 1, 2, 3, 4, 5},
    pan: -0.22,
    level: -16,
    eq: (-2, 1, 0.5),
    reverb: 0.2,
    chorus: true,
    width: 0.6,
  ),
  const Stem(
    'bass',
    'band',
    {0},
    level: -10,
    eq: (1.5, -1, -2),
    reverb: 0,
    highPass: 32,
  ),
  const Stem(
    'celesta',
    'band',
    {1},
    pan: 0.1,
    level: -12,
    eq: (-4, 0.5, 1),
    reverb: 0.2,
    echo: 0.14,
  ),
  const Stem(
    'flute',
    'band',
    {2},
    pan: 0.3,
    level: -15,
    eq: (-4, 0, 0.5),
    reverb: 0.22,
    echo: 0.1,
  ),
  const Stem(
    'glock',
    'band',
    {3, 4},
    pan: -0.35,
    level: -17.5,
    eq: (-5, -1, 1),
    reverb: 0.24,
    echo: 0.12,
  ),
  const Stem(
    'pad',
    'band',
    {5, 6, 7},
    pan: 0,
    level: -20,
    eq: (-4, -1, 1),
    reverb: 0.3,
    chorus: true,
    width: 0.9,
  ),
  const Stem(
    'shimmer',
    'shimmer',
    {0, 1, 2},
    pan: 0.4,
    level: -20.5,
    eq: (-6, -1, 1),
    reverb: 0.25,
    echo: 0.08,
  ),
  const Stem(
    'wind',
    'shimmer',
    {3},
    pan: -0.45,
    level: -25,
    eq: (-6, 0, -1),
    reverb: 0.35,
  ),
];

/// A cold, bigger room than the grasslands, a dotted-8th echo, tape.
const mixSettings = MixSettings(
  reverbSize: 0.62,
  reverbDamp: 0.5,
  echoMs: 60000 / tempoBpm * 0.75,
  echoFeedback: 0.3,
  echoDamp: 0.6,
  masterEq: (1, 0.5, 1.5),
  masterMidHz: 320,
  tapeDrive: 5,
  tapeTone: 12500,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B', secB, bridge),
  ('Bridge', bridge, secA2),
  ("A'", secA2, secB2),
  ("B'", secB2, outro),
  ('Outro', outro, endBar),
];

final track = TrackDef(
  number: trackNumber,
  title: title,
  slug: '06_snowcap_summit',
  key: 'E minor',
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
    'drums': ('Brushed Drums', 'drums'),
    'chops': ('Record & Scratches', 'chops'),
    'keys': ('Rhodes', 'rhodes'),
    'band': ('Band', 'band'),
    'shimmer': ('Bell Shimmer', 'shimmer'),
  },
);
