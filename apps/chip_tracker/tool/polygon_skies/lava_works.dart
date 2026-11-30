// Track 9, "Lava Works": a foundry inside a volcano. F minor with the
// Phrygian G-flat, 92 BPM (61.3 Hz timer, 10 frames a row), 55 % swing,
// 64 bars (2:47):
//
//   bar  0 Intro    the works start up: anvils and pipes in 3-3-2, steam
//                   (2A03 noise), the VRC6 alarm, the triangle's pile
//                   driver; the overflow-saw bass and the record come in;
//                   a frantic cut-up into...
//   bar  8 A        the beat (a clang on every snare), the distorted bass
//                   riff, the record (brass blasts, a pounding piano,
//                   organ) on Fm Gb Fm C7b9, OPL2 organ; cut-ups between
//                   the phrases
//   bar 24 B        the furnace: Db C7b9 Bbm C7b9, grinding YM2612 guitars
//                   (power chords, palm mutes, in 3-3-2), OPL2 brass stabs and a
//                   bell-clang ostinato, the 2A03 conveyor arpeggios, the
//                   VRC6 riff, a scratch hook on the anvil and the blast
//   bar 32 Break    metal only: the clang groove, stutters of the record,
//                   the DJ cutting three decks at once; a stop, a
//                   transformer and a backspin into...
//   bar 40 A'       ...everything, the alarm over it, the guitars back for
//                   its second half
//   bar 56 Outro    the works power down: the bass slides away frame by
//                   frame, the alarm slows, the turntable stops, an anvil
//
// The order list loops back to A (bar 8).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart' show crackleSample, rootNote;
import 'kit_ext/hard.dart';

const title = 'Lava Works';
const trackNumber = 9;
const bpm = 92.0;
const swing = 55;

const intro = 0, secA = 8, secB = 24, brk = 32, secA2 = 40, outro = 56;
const endBar = 64;

final track = HardTrack(
  title: title,
  number: trackNumber,
  slug: '09_lava_works',
  bpm: bpm,
  swing: swing,
  endBar: endBar,
  loopBar: secA,
  parts: parts,
  stems: stems,
  mixSettings: mixSettings,
  sections: sections,
  labels: const {
    'drums': ('Drums & Metal', 'drums'),
    'chops': ('Record', 'record'),
    'dj': ('Scratches', 'scratches'),
    'works': ('Machines & Bass', 'machines'),
    'furnace': ('Organ & Brass', 'organ'),
    'guitar': ('Guitars', 'guitars'),
  },
  // The music video (Puppet Stage's "Lava Works" style, id foundry).
  videoSections: const {
    'Intro': 'intro',
    'A': 'verse',
    'B furnace': 'hook',
    'Break': 'break',
    "A'": 'verse',
    'Outro': 'outro',
  },
  videoWeights: const {
    'drums': 3,
    'chops': 1.5,
    'dj': 1.5,
    'works': 2,
    'furnace': 1.5,
    'guitar': 1,
  },
);

Part _part(String name, String machine) =>
    Part(name, machine, speed: hardSpeed, swing: swing);

// --- Harmony ---------------------------------------------------------------

const _loopA = ['Fm', 'Gb', 'Fm2', 'C7b9'];
const _loopB = ['Db', 'C7b9', 'Bbm', 'C7b9'];

/// The record's brass, pounding piano and organ for each chord.
const _voicing = <String, (List<int>, List<int>, List<int>)>{
  'Fm': ([53, 56, 60, 63], [41, 53], [65, 68, 72]),
  'Gb': ([54, 58, 61, 65], [42, 54], [66, 70, 73]),
  'Fm2': ([53, 56, 60, 65], [41, 53], [65, 68, 75]),
  'C7b9': ([52, 55, 58, 61], [36, 48], [64, 67, 70, 73]),
  'Db': ([53, 56, 61, 65], [37, 49], [65, 68, 73]),
  'Bbm': ([53, 58, 61, 65], [46, 58], [65, 70, 73]),
};

/// Bass notes (VRC6 saw) of each chord.
const _root = {'Fm': 29, 'Gb': 30, 'Fm2': 29, 'C7b9': 36, 'Db': 37, 'Bbm': 34};

String chordFor(int bar) =>
    bar >= secB && bar < brk ? _loopB[bar % 4] : _loopA[bar % 4];

List<RecNote> _recordBar(String c) {
  final (brass, piano, organ) = _voicing[c]!;
  return [
    RecNote(0, brass, 0.5, Voice.brass, 1),
    RecNote(2.5, brass, 0.4, Voice.brass, 0.85),
    RecNote(3.25, brass.sublist(1), 0.5, Voice.stab, 0.8),
    for (var i = 0; i < 4; i++)
      RecNote(i.toDouble(), piano, 0.45, Voice.piano, i == 0 ? 1 : 0.75),
    RecNote(1.75, [piano.last + 12], 0.2, Voice.piano, 0.6),
    RecNote(0, organ, 3.9, Voice.organ, 0.5),
  ];
}

// --- Parts -----------------------------------------------------------------

Part drumsPart() {
  final p = _part('drums', 'paula');
  final kick = p.instrument(
    Instrument(
      name: 'Kick',
      sample: hardKick(
        'Furnace Kick',
        f0: 44,
        sweep: 140,
        decay: 0.24,
        knock: 0.5,
        click: 0.5,
        drive: 4.5,
        lpHz: 4500,
        len: 0.5,
        seed: 13,
      ),
    ),
  );
  final snare = p.instrument(
    Instrument(
      name: 'Snare',
      sample: hardSnare(
        'Foundry Snare',
        tone: 190,
        crackHz: 1900,
        crack: 2.8,
        clap: 0.2,
        roomAmt: 0.35,
        drive: 2.4,
        seed: 17,
      ),
    ),
  );
  final hat = p.instrument(
    Instrument(
      name: 'Hat',
      sample: hardHat('Steam Hat', decay: 0.035, hpHz: 6000, seed: 21),
    ),
  );
  final clang = p.instrument(
    Instrument(
      name: 'Clang',
      sample: metalHit(
        'Clang',
        f: 700,
        decay: 0.15,
        len: 0.3,
        noise: 0.6,
        seed: 29,
      ),
    ),
  );
  final anvil = p.instrument(
    Instrument(
      name: 'Anvil',
      sample: metalHit('Anvil', f: 420, decay: 0.4, len: 0.7, drive: 1.6),
    ),
  );
  final pipe = p.instrument(
    Instrument(
      name: 'Pipe',
      sample: metalHit(
        'Pipe',
        f: 180,
        ratios: const [1, 2.0, 2.98, 4.1, 5.2],
        decay: 0.6,
        len: 0.9,
        noise: 0.3,
      ),
    ),
  );
  void hit(int ch, int row, int inst, int vol, {int late = 0}) => p.put(
    ch,
    row,
    note: rootNote,
    inst: inst,
    vol: vol,
    fx: late > 0 ? 'G' : null,
    param: late > 0 ? late : null,
  );
  void k(int row, [int vol = 15]) => hit(0, row, kick, vol);
  void s(int row, [int vol = 15]) => hit(1, row, snare, vol, late: 1);
  void h(int row, int vol) => hit(2, row, hat, vol);
  void m(int row, int inst, int vol, {int late = 0}) =>
      hit(3, row, inst, vol, late: late);

  /// The works: anvil and pipe in 3 + 3 + 2 eighths.
  void metal(int bar, {int vol = 11}) {
    final r0 = barRow(bar);
    m(r0, anvil, vol);
    m(r0 + 6, anvil, vol - 2);
    m(r0 + 12, pipe, vol - 1);
    if (bar.isOdd) m(r0 + 14, anvil, vol - 4);
  }

  void groove(int bar, {bool fill = false, bool busy = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    k(r0);
    if (!odd) {
      k(r0 + 7, 12);
      k(r0 + 10, 15);
    } else {
      k(r0 + 3, 11);
      k(r0 + 8, 13);
      k(r0 + 10, 14);
      if (!fill) k(r0 + 13, 11);
    }
    s(r0 + 4);
    s(r0 + 12);
    m(r0 + 4, clang, 9, late: 1);
    m(r0 + 12, clang, 10, late: 1);
    if (busy) m(r0 + (odd ? 14 : 6), anvil, 7);
    for (var i = 0; i < 16; i += 2) {
      h(r0 + i, i % 4 == 0 ? 11 : 8);
    }
    h(r0 + (odd ? 15 : 7), 5);
    if (fill) {
      s(r0 + 14, 11);
      s(r0 + 15, 13);
    }
  }

  for (var b = intro; b < intro + 8; b++) {
    metal(b, vol: 9 + b ~/ 3);
    if (b >= intro + 4) {
      k(barRow(b), 14);
      k(barRow(b) + 10, 13);
    }
    if (b >= intro + 6) s(barRow(b) + 12, 13);
  }
  for (var b = secA; b < secB; b++) {
    groove(b, fill: b % 4 == 3);
  }
  for (var b = secB; b < brk; b++) {
    groove(b, fill: b == brk - 1, busy: true);
  }
  // Break: metal only, then kick and snare return.
  for (var b = brk; b < secA2 - 1; b++) {
    metal(b, vol: 12);
    final r0 = barRow(b);
    k(r0, 14);
    if (b >= brk + 4) {
      m(r0 + 4, clang, 10);
      m(r0 + 9, clang, 8);
      s(r0 + 12, 12);
      k(r0 + 10, 12);
    }
  }
  // The stop: one hit, two beats of nothing, then the roll.
  final stop = barRow(secA2 - 1);
  k(stop);
  m(stop, anvil, 13);
  for (var i = 8; i < 16; i++) {
    s(stop + i, 7 + (i - 8));
  }
  for (var b = secA2; b < outro; b++) {
    groove(b, fill: b % 4 == 3, busy: b >= secA2 + 8);
  }
  // Outro: the works slow down.
  for (var b = outro; b < outro + 4; b++) {
    groove(b, fill: b == outro + 3);
  }
  for (var b = outro + 4; b < endBar - 1; b++) {
    metal(b, vol: 12 - (b - outro - 4) * 2);
    k(barRow(b), 13);
  }
  final last = barRow(endBar - 1);
  k(last);
  m(last, anvil, 14);
  return p;
}

Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.2);
  final audio = <String, List<double>>{};
  final chop = <String, int>{};
  for (final c in {..._loopA, ..._loopB}) {
    audio[c] = recordAudio(_recordBar(c), 4, bpm, lpHz: 6000, drive: 2.3);
    chop[c] = p.instrument(
      Instrument(
        name: 'Chop $c',
        sample: chopOf('Chop $c', audio[c]!, root: 48),
        pitch: wow,
      ),
    );
  }
  final spin = p.instrument(
    Instrument(
      name: 'Backspin',
      sample: chopOf(
        'Backspin',
        bakeMove(
          audio['C7b9']!,
          'backspin',
          rowSeconds(0, 6, bpm, swing),
          span: 0,
          start: 2.4,
        ),
      ),
    ),
  );
  final down = p.instrument(
    Instrument(
      name: 'Power Down',
      sample: chopOf(
        'Power Down',
        bakeMove(
          audio['Fm']!,
          'powerdown',
          rowSeconds(0, 32, bpm, swing),
          span: 0,
        ),
      ),
    ),
  );
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void bar(int b, {int vol = 14}) =>
      p.put(0, barRow(b), note: 48, inst: chop[chordFor(b)], vol: vol);

  void stut(int b, List<int> rows, {int vol = 11, int ch = 1}) {
    final inst = chop[chordFor(b)];
    for (var i = 0; i < rows.length; i++) {
      final r = barRow(b) + rows[i];
      p.put(ch, r, note: 48, inst: inst, vol: vol, fx: 'A', param: 0);
      p.put(ch, r + 1, fx: 'A', param: 0x0F);
    }
  }

  p.put(3, 0, note: rootNote, inst: vinyl, vol: 11);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 11);
  for (var b = intro + 4; b < brk; b++) {
    bar(b);
    if (b >= secA && b.isOdd) {
      stut(b, b % 4 == 3 ? const [10, 12, 14] : const [14]);
    }
  }
  // Break: the record cut to pieces - its first hit stuttered, juggled
  // between the two channels, the brass blasts doubled.
  for (var b = brk; b < secA2 - 1; b++) {
    final r0 = barRow(b);
    final inst = chop[chordFor(b)];
    final j = b - brk;
    p.put(0, r0, note: 48, inst: inst, vol: 13, fx: 'A', param: 0);
    p.put(0, r0 + 3, fx: 'A', param: 0x0C);
    stut(b, j.isEven ? const [4, 6, 10] : const [4, 8, 10, 12, 14]);
    p.put(0, r0 + 8, note: 48, inst: inst, vol: 12, fx: 'A', param: 0);
    p.put(0, r0 + 11, fx: 'A', param: 0x0C);
  }
  p.put(
    0,
    barRow(secA2 - 1),
    note: 48,
    inst: chop['C7b9'],
    vol: 13,
    fx: 'A',
    param: 0,
  );
  p.put(0, barRow(secA2 - 1) + 4, fx: 'A', param: 0x0F);
  p.put(2, barRow(secA2 - 1) + 10, note: rootNote, inst: spin, vol: 13);
  for (var b = secA2; b < outro + 2; b++) {
    bar(b);
    if (b.isOdd) stut(b, b % 4 == 3 ? const [10, 12, 14] : const [14]);
  }
  // The turntable stops with the works.
  p.put(0, barRow(outro + 2), note: 48, inst: chop['Fm'], vol: 13);
  p.put(0, barRow(outro + 3), note: rootNote, inst: down, vol: 14);
  for (var i = 0; i < 12; i++) {
    p.put(3, barRow(endBar - 1) + i, vol: 10 - i);
  }
  p.put(3, barRow(endBar - 1) + 11, note: noteCut);
  return p;
}

Part djPart() {
  final p = _part('dj', 'paula');
  final dj = Dj(
    p,
    bpm: bpm,
    decks: {
      'anvil': clangSource(f: 200),
      'blast': stabSource([65, 68, 72, 75], Voice.brass),
      'organ': stabSource([65, 66, 72, 78], Voice.organ, len: 0.6),
    },
  );
  final swell = p.instrument(
    Instrument(
      name: 'Reverse Cymbal',
      sample: reverseCymbal('Swell', len: 1.3),
    ),
  );
  int at(int bar, [int row = 0]) => barRow(bar) + row;

  // The frantic cut-ups: decks switched every move or two.
  const cutUps = [
    'deck=blast stab:1 stab:1 deck=anvil stab:2 deck=blast crab:2 orbit:2',
    'deck=anvil forward:1 forward:1 deck=organ chirp:2 deck=blast stab:1 stab@3:1 transformer:2',
    'deck=blast crab:1 crab:1 deck=anvil stab:1 stab:1 deck=organ tear:2 deck=blast chirp:2',
    'deck=organ stab:2 deck=blast stab@5:1 stab@3:1 stab:2 deck=anvil stab:2',
  ];
  var cu = 0;
  void cutUp(int bar, {int vol = 13}) =>
      dj.routine(0, at(bar, 8), cutUps[cu++ % cutUps.length], vol: vol);

  // Intro: a cut-up into A.
  dj.routine(0, at(intro + 5, 12), 'deck=anvil stab:2 stab@3:2');
  cutUp(secA - 1);
  p.put(3, at(secA - 1, 8), note: rootNote, inst: swell, vol: 10);
  // A and A': cut-ups between the two-bar phrases, the eight-bar turn
  // longer.
  for (final start in [secA, secA2]) {
    for (var b = start + 1; b < start + 16; b += 2) {
      if (b % 8 == 7) {
        dj.routine(
          0,
          at(b, 4),
          'deck=blast tear:2 chirp:2 deck=anvil stab:1 stab:1 stab:2 '
          'deck=blast crab:2 orbit:2',
        );
      } else {
        cutUp(b);
      }
    }
  }
  // B: the hook on the anvil and the blast.
  const hook = [
    'deck=anvil stab:2 stab:2 deck=blast forward:2 r:2 chirp:2 chirp:2 tear:4',
    'deck=anvil stab:2 r:2 stab@3:2 stab@5:2 deck=blast transform:8',
    'deck=anvil stab:2 stab:2 deck=blast forward:2 r:2 chirp:2 chirp@3:2 tear3:4',
    'deck=blast flare:2 flare:2 orbit:4 deck=anvil stab:1 stab:1 stab:1 stab:1 deck=blast crab:4',
  ];
  for (var i = 0; i < 8; i++) {
    dj.routine(0, at(secB + i), hook[i % 4]);
  }
  // Break: three decks cut at once (two channels), getting faster.
  for (var b = brk; b < secA2 - 1; b++) {
    final j = b - brk;
    dj.routine(
      0,
      at(b, 2),
      j < 3
          ? 'deck=anvil stab:2 r:2 stab:2 r:4 deck=blast chirp:2 chirp:2'
          : 'deck=anvil stab:1 stab:1 deck=blast crab:2 deck=organ stab:2 '
                'deck=anvil stab:1 stab:1 deck=blast transformer:4 orbit:2',
    );
    dj.routine(
      1,
      at(b, 8),
      j.isEven ? 'deck=organ drag:8' : 'deck=organ r:4 hydro:4',
      vol: 9,
    );
  }
  dj.routine(
    0,
    at(secA2 - 1, 8),
    'deck=blast transformer:4 crab:1 crab:1 crab:1 crab:1',
  );
  p.put(3, at(secA2 - 1, 8), note: rootNote, inst: swell, vol: 11);
  // Outro: the last cut-up, a drag as it all slows.
  cutUp(outro + 1);
  cutUp(outro + 3);
  dj.routine(0, at(outro + 4, 8), 'deck=blast drag:8', vol: 10);
  return p;
}

/// The machines and the bass on the Famicom + VRC6: the 2A03's pulses as
/// conveyor arpeggios (0xy at the frame rate), its triangle as a pile
/// driver, its noise as steam; the VRC6 pulses as the alarm and a riff;
/// the VRC6 saw, overdriven past its accumulator's limit, as the bass.
Part worksPart() {
  final p = _part('works', 'vrc6');
  final conveyor = p.instrument(
    Instrument(
      name: 'Conveyor',
      patch: 'apu_pulse',
      volume: env([10, 8, 6, 4, 2, 0]),
      duty: env([0]),
    ),
  );
  final driver = p.instrument(
    Instrument(
      name: 'Pile Driver',
      patch: 'apu_tri',
      volume: env([15, 15, 15, 15, 15, 0]),
      pitch: env([0, -48, -96, -144, -192, -192]),
    ),
  );
  final steam = p.instrument(
    Instrument(
      name: 'Steam',
      patch: 'apu_noise',
      volume: env([
        6,
        10,
        12,
        12,
        11,
        10,
        9,
        8,
        7,
        6,
        5,
        4,
        3,
        3,
        2,
        2,
        1,
        1,
        0,
      ]),
    ),
  );
  final hiss = p.instrument(
    Instrument(
      name: 'Hiss',
      patch: 'apu_noise',
      volume: env([5, 4, 3, 2, 1, 0]),
    ),
  );
  final alarm = p.instrument(
    Instrument(
      name: 'Alarm',
      patch: 'pulse',
      volume: sustainEnv(11, 6, attack: [6, 9]),
      duty: env([3]),
      pitch: env([
        0,
        4,
        8,
        12,
        16,
        12,
        8,
        4,
        0,
        -4,
        -8,
        -12,
        -16,
        -12,
        -8,
        -4,
      ], loop: 0),
    ),
  );
  final riff = p.instrument(
    Instrument(
      name: 'VRC6 Riff',
      patch: 'pulse',
      volume: sustainEnv(13, 3),
      duty: env([7, 6, 5, 4]),
    ),
  );
  final bass = p.instrument(
    Instrument(
      name: 'Overflow Bass',
      patch: 'sawdirt',
      volume: sustainEnv(15, 3),
    ),
  );
  final cleanBass = p.instrument(
    Instrument(name: 'Saw Bass', patch: 'saw', volume: sustainEnv(14, 4)),
  );

  const bassRiff = 'F1:2 r:1 F1:1 r:2 F1:2 Ab1:2 r:1 F1:1 Gb1:2 Eb1:2';
  const bassRiff2 = 'F1:2 r:1 F1:1 r:2 F1:2 Ab1:2 r:1 F1:1 C2:2 B1:2';
  void bassBar(int bar, {int vol = 15}) {
    final c = chordFor(bar);
    final r = _root[c]!;
    final text = c.startsWith('Fm')
        ? (bar.isOdd ? bassRiff2 : bassRiff)
        : 'F1:3 r:1 F1:2 r:2 F1:2 F2:2 r:2 F1:2';
    p.play(
      6,
      line(text, barRow(bar), transpose: c.startsWith('Fm') ? 12 : r - 17),
      inst: bass,
      vol: vol,
      gap: true,
    );
  }

  // Steam and the pile driver: the intro, the break, under the beat.
  void steamAt(int row, {int vol = 12, int note = 70}) =>
      p.note(3, row, note, 12, inst: steam, vol: vol, end: '-');
  for (var b = intro; b < secA; b += 2) {
    steamAt(barRow(b) + 8, vol: 11);
  }
  for (var b = intro + 2; b < intro + 6; b++) {
    for (var i = 0; i < 16; i += 8) {
      p.note(
        4,
        barRow(b) + i,
        i == 0 ? 72 : 66,
        8,
        inst: alarm,
        vol: 10,
        gap: true,
      );
    }
  }
  for (var b = intro; b < secA; b++) {
    // (From bar 1: its first thud would start the song on a step.)
    if (b > intro) p.note(2, barRow(b), 53, 1, inst: driver, end: '');
    if (b >= intro + 4) p.note(2, barRow(b) + 10, 53, 1, inst: driver, end: '');
  }
  // The bass: a drone from bar 4, the riff from A.
  p.note(6, barRow(intro + 4), 41, 24, inst: cleanBass, vol: 12);
  p.note(6, barRow(intro + 6), 41, 30, inst: bass, vol: 13);
  for (var b = secA; b < brk; b++) {
    bassBar(b);
  }
  for (var b = brk; b < secA2 - 1; b++) {
    p.note(
      6,
      barRow(b),
      41,
      12,
      inst: bass,
      vol: 12 + (b - brk) ~/ 3,
      gap: true,
    );
    p.note(
      6,
      barRow(b) + 12,
      b.isOdd ? 42 : 41,
      4,
      inst: bass,
      vol: 13,
      gap: true,
    );
  }
  p.note(6, barRow(secA2 - 1), 41, 4, inst: bass, vol: 15);
  for (var b = secA2; b < outro + 4; b++) {
    bassBar(b);
  }
  // The works power down: the bass slides away, frame by frame.
  final down = barRow(outro + 4);
  p.note(6, down, 41, 40, inst: bass, vol: 14);
  for (var i = 0; i < 20; i++) {
    p.put(6, down + 8 + i, fx: '2', param: i < 16 ? 1 : 0);
  }
  // ...and fades with it (a volume slide, frame by frame).
  p.put(6, down + 28, fx: 'A', param: 0x01);
  // Steam and hiss under the beat.
  for (var b = secA; b < outro + 4; b++) {
    if (b >= brk && b < secA2) continue;
    if (b % 4 == 3) steamAt(barRow(b) + 8, vol: 9);
    for (var i = 2; i < 16; i += 4) {
      p.note(3, barRow(b) + i, 79, 1, inst: hiss, vol: 9, end: '');
    }
  }
  // The pile driver on the ones of the break.
  for (var b = brk; b < secA2; b++) {
    p.note(2, barRow(b), 53, 1, inst: driver, end: '');
    p.note(2, barRow(b) + 6, 53, 1, inst: driver, end: '');
    steamAt(barRow(b) + 10, vol: 12, note: b.isEven ? 70 : 74);
  }
  // The conveyor: the chord's notes arpeggiated at the frame rate, 16ths.
  void conveyorBar(int bar, {int vol = 9}) {
    final c = chordFor(bar);
    final (brassV, _, _) = _voicing[c]!;
    final arp = c == 'C7b9' ? 0x36 : (c == 'Gb' || c == 'Db' ? 0x47 : 0x37);
    for (var i = 0; i < 16; i++) {
      if (i % 4 == 3) continue;
      p.put(
        i.isEven ? 0 : 1,
        barRow(bar) + i,
        note: brassV.first + 12,
        inst: conveyor,
        vol: i % 4 == 0 ? vol + 2 : vol,
        fx: '0',
        param: arp,
      );
    }
  }

  for (var b = secB; b < brk; b++) {
    conveyorBar(b);
  }
  for (var b = secA2 + 8; b < outro; b++) {
    conveyorBar(b, vol: 8);
  }
  // The VRC6 riff in B (the bass riff's shape, two octaves up), harmonised
  // a minor third over on the other pulse.
  for (var b = secB; b < brk; b += 2) {
    final r = _root[chordFor(b)]!;
    final l = line(
      'F3:2 r:2 F3:1 F3:1 Ab3:2 r:2 Gb3:2 F3:2 Eb3:2',
      barRow(b),
      transpose: r - 29 + 12,
    );
    p.play(5, l, inst: riff, vol: 12, gap: true);
  }
  // The alarm over A' and the break.
  for (var b = brk + 4; b < outro; b += 2) {
    p.note(4, barRow(b), 72, 8, inst: alarm, vol: 9, gap: true);
    p.note(4, barRow(b) + 8, 66, 8, inst: alarm, vol: 9, gap: true);
  }
  // Outro: the alarm slows down with the works.
  for (var i = 0; i < 4; i++) {
    p.note(
      4,
      barRow(outro + 4) + i * 12,
      i.isEven ? 72 : 66,
      10,
      inst: alarm,
      vol: 9 - i,
      gap: true,
    );
  }
  return p;
}

/// The OPL2: an organ (three voices) under it all, brass stabs (three) in
/// the furnace, and FM bells pitched low so they clang (two).
Part furnacePart() {
  final p = _part('furnace', 'opl2');
  final organ = p.instrument(
    Instrument(
      name: 'Organ',
      patch: 'organ',
      volume: sustainEnv(12, 8, attack: [8, 10, 11]),
      duty: env([6]),
      pitch: vibratoEnv(delay: 1, depth: 1),
    ),
  );
  final brass = p.instrument(
    Instrument(
      name: 'Brass',
      patch: 'brass',
      volume: sustainEnv(14, 4, attack: [11]),
      duty: env([10, 9, 8, 7]),
    ),
  );
  final bell = p.instrument(
    Instrument(
      name: 'Clang Bell',
      patch: 'bell',
      volume: sustainEnv(13, 20),
      duty: env([12]),
    ),
  );
  final lead = p.instrument(
    Instrument(
      name: 'Buzz Lead',
      patch: 'lead',
      volume: sustainEnv(13, 6, attack: [9, 12]),
      duty: env([8]),
      pitch: vibratoEnv(delay: 14, depth: 3, scoop: 12),
    ),
  );

  List<int>? prev;
  void organBar(int bar, {int vol = 11, int len = 15}) {
    final v = voice(Chord.parse(_chordName(chordFor(bar))), 3, 53, 72, prev);
    prev = v;
    for (var k = 0; k < 3; k++) {
      p.note(k, barRow(bar), v[k], len, inst: organ, vol: vol);
    }
  }

  void brassHit(int row, String chord, int len, {int vol = 14}) {
    final v = voice(Chord.parse(_chordName(chord)), 3, 58, 77, null);
    for (var k = 0; k < 3; k++) {
      p.note(3 + k, row, v[k], len, inst: brass, vol: vol);
    }
  }

  for (var b = intro + 4; b < secA; b++) {
    organBar(b, vol: 9);
  }
  for (var b = secA; b < secB; b++) {
    organBar(b);
  }
  // B: the furnace - brass stabs, the bell clangs, a buzz lead's motif.
  for (var b = secB; b < brk; b++) {
    organBar(b, vol: 10);
    brassHit(barRow(b), chordFor(b), 2);
    brassHit(barRow(b) + 6, chordFor(b), 2, vol: 12);
    if (b.isOdd) brassHit(barRow(b) + 10, chordFor(b), 4, vol: 13);
    for (var i = 0; i < 16; i += 6) {
      p.note(
        6 + (i ~/ 6) % 2,
        barRow(b) + i,
        _root[chordFor(b)]! + 24,
        6,
        inst: bell,
        vol: 11,
      );
    }
  }
  const motif = 'C5:6 Db5:2 C5:4 Ab4:4 G4:8 F4:4 E4:4';
  p.play(8, line(motif, barRow(secB + 4)), inst: lead, vol: 12, gap: true);
  p.play(
    8,
    line('C5:6 Db5:2 C5:4 Ab4:4 Bb4:8 C5:4 E5:4', barRow(secB + 6)),
    inst: lead,
    vol: 12,
    gap: true,
  );
  // Break: the bells clang the 3-3-2.
  for (var b = brk; b < secA2 - 1; b++) {
    for (final (i, n) in const [(0, 53), (6, 53), (12, 54)]) {
      p.note(6 + (i ~/ 6) % 2, barRow(b) + i, n, 6, inst: bell, vol: 10);
    }
  }
  for (var b = secA2; b < outro + 4; b++) {
    organBar(b, vol: b >= secA2 + 8 ? 12 : 11);
    if (b >= secA2 + 8 && b.isOdd) {
      brassHit(barRow(b) + 10, chordFor(b), 2, vol: 13);
      brassHit(barRow(b) + 14, chordFor(b + 1), 2, vol: 12);
    }
  }
  // Outro: the organ holds F minor while the works stop.
  organBar(outro + 4, vol: 11, len: 44);
  return p;
}

String _chordName(String c) => switch (c) {
  'Fm2' => 'Fm',
  'C7b9' => 'C7b9',
  _ => c,
};

/// A YM2612 as grinding guitars in the furnace: power chords and palm
/// mutes in the works' 3 + 3 + 2, double-tracked (channels 0-2, 3-5).
Part guitarPart() {
  final p = _part('guitar', 'fm');
  final g = Guitars(p, vol: 13);
  const pattern = [
    (0, 2, true),
    (2, 1, false),
    (3, 1, false),
    (4, 1, false),
    (6, 2, true),
    (8, 1, false),
    (9, 1, false),
    (10, 1, false),
    (12, 2, true),
    (14, 1, false),
    (15, 1, false),
  ];
  int root(int bar) => Guitars.low(_root[chordFor(bar)]!);
  for (var b = secB; b < brk; b++) {
    g.riff(b, root(b), pattern);
  }
  // The break's stop and A''s second half.
  g.chord(barRow(secA2 - 1), root(secA2 - 1), 6);
  for (var b = secA2 + 8; b < outro; b++) {
    g.riff(b, root(b), pattern);
  }
  g.chord(barRow(outro + 4), Guitars.low(5), 24, v: 12);
  return p;
}

List<Part> parts() => [
  drumsPart(),
  chopsPart(),
  djPart(),
  worksPart(),
  furnacePart(),
  guitarPart(),
];

double _s(num bar) => bar * 240 / bpm;

final List<Stem> stems = [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -9,
    eq: (1, -2, 0.5),
    reverb: 0,
    highPass: 35,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.08,
    level: -11,
    eq: (0, 1.5, 2.5),
    reverb: 0.16,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.48,
    level: -19.5,
    eq: (-6, 0, 3),
    reverb: 0.04,
  ),
  const Stem(
    'metal',
    'drums',
    {3},
    pan: -0.4,
    level: -16,
    eq: (-3, 0.5, 1),
    reverb: 0.22,
    echo: 0.08,
  ),
  Stem(
    'record',
    'chops',
    {0, 1, 2},
    pan: -0.06,
    level: -15.5,
    eq: (-1, 1, -0.5),
    reverb: 0.07,
    lowPass: [
      (0, 300),
      (_s(4), 300),
      (_s(7.5), 3000),
      (_s(8), 20000),
      (_s(brk), 20000),
      (_s(brk + 0.25), 1800),
      (_s(secA2 - 1), 4000),
      (_s(secA2 - 0.75), 20000),
      (_s(endBar - 5), 20000),
      (_s(endBar - 2), 900),
    ],
  ),
  const Stem('crackle', 'chops', {3}, level: -34, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'scratch',
    'dj',
    {0},
    pan: 0.32,
    level: -13.5,
    eq: (-3, 1.5, 0.5),
    reverb: 0.08,
    echo: 0.07,
  ),
  const Stem(
    'scratch2',
    'dj',
    {1},
    pan: -0.61,
    level: -18,
    eq: (-3, 1, 0),
    reverb: 0.12,
    echo: 0.1,
  ),
  const Stem(
    'swell',
    'dj',
    {3},
    pan: 0.16,
    level: -22,
    eq: (-6, 0, 0),
    reverb: 0.2,
  ),
  const Stem(
    'conveyor',
    'works',
    {0, 1},
    pan: 0.56,
    level: -21,
    eq: (-5, 0, -1),
    reverb: 0.12,
    echo: 0.12,
    highPass: 150,
  ),
  const Stem(
    'driver',
    'works',
    {2},
    level: -16,
    eq: (1, 0, -3),
    reverb: 0.1,
    highPass: 30,
  ),
  const Stem(
    'steam',
    'works',
    {3},
    pan: -0.56,
    level: -23,
    eq: (-6, 0, -1),
    reverb: 0.2,
    highPass: 200,
  ),
  const Stem(
    'alarm',
    'works',
    {4},
    pan: 0.64,
    level: -20,
    eq: (-4, 0, -1),
    reverb: 0.25,
    echo: 0.15,
    highPass: 150,
  ),
  const Stem(
    'riff',
    'works',
    {5},
    pan: -0.4,
    level: -17,
    eq: (-4, 1, -1),
    reverb: 0.12,
    highPass: 120,
  ),
  const Stem(
    'bass',
    'works',
    {6},
    level: -10,
    eq: (2, 0, -2),
    reverb: 0,
    highPass: 40,
  ),
  const Stem(
    'organ',
    'furnace',
    {0, 1, 2},
    pan: -0.32,
    level: -18,
    eq: (-5, 0, -1),
    reverb: 0.16,
    chorus: true,
    width: 1,
  ),
  const Stem(
    'fmbrass',
    'furnace',
    {3, 4, 5},
    pan: 0.35,
    level: -15,
    eq: (-4, 1, 0),
    reverb: 0.16,
  ),
  const Stem(
    'bells',
    'furnace',
    {6, 7},
    pan: 0.48,
    level: -20,
    eq: (-3, 0, 0),
    reverb: 0.25,
    echo: 0.12,
  ),
  const Stem(
    'lead',
    'furnace',
    {8},
    pan: -0.16,
    level: -15,
    eq: (-4, 1, -1),
    reverb: 0.15,
    echo: 0.12,
  ),
  const Stem(
    'guitarL',
    'guitar',
    {0, 1, 2},
    pan: -0.55,
    level: -14.5,
    eq: (-1, 1, -2),
    reverb: 0.07,
    highPass: 70,
  ),
  const Stem(
    'guitarR',
    'guitar',
    {3, 4, 5},
    pan: 0.55,
    level: -15,
    eq: (-1, 1, -2),
    reverb: 0.07,
    highPass: 70,
  ),
];

/// A hot, boxy foundry room, a dotted-eighth echo, the most tape.
const mixSettings = MixSettings(
  reverbSize: 0.55,
  reverbDamp: 0.7,
  echoMs: 60000 / bpm * 0.75,
  echoFeedback: 0.3,
  echoDamp: 0.7,
  masterEq: (1.5, 0.5, 1),
  masterMidHz: 400,
  tapeDrive: 9,
  tapeTone: 13000,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B furnace', secB, brk),
  ('Break', brk, secA2),
  ("A'", secA2, outro),
  ('Outro', outro, endBar),
];
