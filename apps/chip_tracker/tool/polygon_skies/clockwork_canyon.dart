// Track 5, "Clockwork Canyon": a desert of machines. E Phrygian (E minor
// with the flat second, F, and the tritone, B-flat, for menace), 90 BPM
// (60 Hz timer, 10 frames a row), 54 % swing - nearly straight, like
// gears. 64 bars (2:51):
//
//   bar  0 Intro    the clock alone (POKEY ticks, tocks every dotted
//                   quarter, a ratchet), the canyon chimes; the record
//                   needle-drops, filtered, opening up; the kick and the
//                   gear clank, then the riff and a scratch fill
//   bar  8 A        the beat; the menacing riff (YM2612 growl over its
//                   slap bass) calls in one bar, the DJ answers in the
//                   next; a muted trumpet's dark line in the second eight
//   bar 24 B        the scratch hook in place of a melody, pitched on the
//                   platter, over Am Bb Am B7b9; brass stabs (YM2612 and
//                   S-DSP), the strings
//   bar 32 Break    the machine stalls: kick, clank and clock; the record
//                   juggled (first beats doubled, stutters), tremolo
//                   strings, the DJ hydroplanes; a spring winds up, a
//                   backspin into...
//   bar 40 A'       ...the riff, doubled by the S-DSP brass, cut-ups
//                   between phrases
//   bar 56 Outro    a four-bar scratch solo, then the clock winds down:
//                   ticks slow, the record stops, a last chime
//
// The order list loops back to A (bar 8), so the song loops like a level.
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart' show crackleSample, rootNote, trumpetSample;
import 'kit_ext/hard.dart';

const title = 'Clockwork Canyon';
const trackNumber = 5;
const bpm = 90.0;
const swing = 54;

// Sections (bars).
const intro = 0, secA = 8, secB = 24, brk = 32, secA2 = 40, outro = 56;
const endBar = 64;

final track = HardTrack(
  title: title,
  number: trackNumber,
  slug: '05_clockwork_canyon',
  bpm: bpm,
  swing: swing,
  endBar: endBar,
  loopBar: secA,
  parts: parts,
  stems: stems,
  mixSettings: mixSettings,
  sections: sections,
  labels: const {
    'drums': ('Drums', 'drums'),
    'chops': ('Record', 'record'),
    'dj': ('Scratches', 'scratches'),
    'clock': ('Clockwork', 'clock'),
    'riff': ('Riff & Bass', 'riff'),
    'band': ('Band', 'band'),
  },
);

Part _part(String name, String machine) =>
    Part(name, machine, speed: hardSpeed, swing: swing);

// --- Harmony ---------------------------------------------------------------

/// The loop: Em | F/E | Em | Bb/E; B: Am | Bb | Am | B7b9.
const _loopA = ['Em', 'F/E', 'Em2', 'Bb/E'];
const _loopB = ['Am', 'Bb', 'Am2', 'B7b9'];

/// The record's voicings: piano (low to high) and the celesta's three.
const _voicing = <String, (List<int>, List<int>)>{
  'Em': ([52, 59, 66, 67], [83, 88, 79]),
  'F/E': ([52, 57, 60, 65], [81, 84, 77]),
  'Em2': ([52, 59, 62, 67], [83, 86, 79]),
  'Bb/E': ([52, 58, 62, 65], [82, 86, 77]),
  'Am': ([57, 60, 64, 71], [84, 88, 81]),
  'Bb': ([58, 62, 65, 69], [82, 86, 77]),
  'Am2': ([57, 60, 64, 67], [84, 88, 79]),
  'B7b9': ([59, 63, 69, 72], [87, 84, 81]),
};

/// Bass roots of each chop.
const _root = {
  'Em': 40,
  'F/E': 40,
  'Em2': 40,
  'Bb/E': 40,
  'Am': 45,
  'Bb': 46,
  'Am2': 45,
  'B7b9': 47,
};

String chopFor(int bar) {
  if (bar >= secB && bar < brk) return _loopB[(bar - secB) % 4];
  return _loopA[bar % 4];
}

/// One bar of the record: the piano chord, re-struck short on the "and" of
/// three; pizzicato on one and three; the celesta ticking in threes.
List<RecNote> _recordBar(String chord) {
  final (piano, cel) = _voicing[chord]!;
  return [
    RecNote(0, piano, 1.6, Voice.piano, 0.85),
    RecNote(0, [piano.first - 12], 1.6, Voice.piano, 0.7),
    RecNote(2.5, piano.sublist(1), 0.45, Voice.piano, 0.6),
    RecNote(1, [piano.first + 12], 0.3, Voice.pluck, 0.8),
    RecNote(3, [piano[1] + 12], 0.3, Voice.pluck, 0.7),
    // 3 + 3 + 2 eighths of celesta against the beat.
    for (var i = 0; i < 8; i++)
      RecNote(
        i * 0.5,
        [
          cel[[0, 1, 2, 0, 1, 2, 0, 1][i]],
        ],
        0.4,
        Voice.bell,
        i % 3 == 0 ? 0.75 : 0.5,
      ),
  ];
}

// --- Parts -----------------------------------------------------------------

/// Amiga Paula drums: a tight, heavy kick, a cracking snare with a clap in
/// it, tight hats, and a gear clank where ghost notes would be.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final kick = p.instrument(
    Instrument(
      name: 'Kick',
      sample: hardKick(
        'Canyon Kick',
        f0: 53,
        sweep: 170,
        decay: 0.19,
        click: 0.75,
        drive: 3.4,
        len: 0.42,
      ),
    ),
  );
  final snare = p.instrument(
    Instrument(
      name: 'Snare',
      sample: hardSnare(
        'Canyon Snare',
        tone: 205,
        crackHz: 2600,
        crack: 3,
        clap: 0.35,
        roomAmt: 0.2,
        drive: 1.8,
      ),
    ),
  );
  final hat = p.instrument(
    Instrument(name: 'Hat', sample: hardHat('Tight Hat', decay: 0.022)),
  );
  final ohat = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hardHat('Open Hat', decay: 0.16, len: 0.42, seed: 5),
    ),
  );
  final clank = p.instrument(
    Instrument(
      name: 'Gear Clank',
      sample: metalHit(
        'Gear Clank',
        f: 520,
        decay: 0.09,
        len: 0.22,
        noise: 0.7,
        ratios: const [1, 2.1, 3.9, 5.3, 7.7],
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
  void oh(int row, int vol) => hit(2, row, ohat, vol);
  void c(int row, int vol, {int late = 0}) =>
      hit(3, row, clank, vol, late: late);

  /// The mechanical groove: kicks pushed off the grid in threes, the
  /// clank on the odd sixteenths.
  void groove(int bar, {bool busy = false, bool fill = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!odd) {
      k(r0 + 6, 12);
      k(r0 + 10, 14);
    } else {
      k(r0 + 3, 11);
      k(r0 + 9, 13);
      if (!fill) k(r0 + 14, 10);
    }
    s(r0 + 4);
    s(r0 + 12, fill ? 13 : 15);
    for (var i = 0; i < 16; i += busy ? 1 : 2) {
      if (turn && i >= 14) break;
      h(r0 + i, i.isOdd ? 5 : (i % 4 == 0 ? 11 : 8));
    }
    if (turn) oh(r0 + 14, 9);
    for (final (row, v)
        in odd
            ? const [(2, 8), (7, 6), (13, 7)]
            : const [(5, 7), (11, 8), (15, 5)]) {
      c(r0 + row, v, late: row.isOdd ? 1 : 0);
    }
    if (fill) {
      s(r0 + 13, 8);
      s(r0 + 14, 11);
      s(r0 + 15, 13);
    }
  }

  // Intro: the clock alone for two bars, then the kick and the clank.
  for (var b = intro + 2; b < intro + 4; b++) {
    final r0 = barRow(b);
    k(r0, 13);
    k(r0 + 10, 12);
    for (final row in const [5, 11, 15]) {
      c(r0 + row, 6);
    }
  }
  for (var b = intro + 4; b < secA; b++) {
    groove(b, fill: b == secA - 1);
  }
  for (var b = secA; b < secB; b++) {
    groove(b, fill: b % 8 == 7);
  }
  for (var b = secB; b < brk; b++) {
    groove(b, busy: true, fill: b == brk - 1);
  }
  // Break: the machine stalls - kick on one, the clank, building back.
  for (var b = brk; b < brk + 6; b++) {
    final r0 = barRow(b);
    k(r0, 14);
    if (b.isOdd) k(r0 + 10, 12);
    for (var i = 2; i < 16; i += 3) {
      c(r0 + i, 5 + (b - brk));
    }
  }
  for (var b = brk + 6; b < secA2; b++) {
    final r0 = barRow(b);
    k(r0);
    k(r0 + 10, 13);
    s(r0 + 4, 12);
    s(r0 + 12, 13);
    for (var i = 0; i < 16; i += 2) {
      h(r0 + i, 7);
    }
  }
  // The roll into A'.
  final roll = barRow(secA2 - 1);
  for (var i = 8; i < 16; i++) {
    s(roll + i, 6 + (i - 8));
  }
  for (var b = secA2; b < outro; b++) {
    groove(b, busy: b >= secA2 + 8, fill: b % 8 == 7);
  }
  for (var b = outro; b < outro + 4; b++) {
    groove(b, fill: b == outro + 3);
  }
  // Winding down: kick and clank thin out, then one last hit.
  for (var b = outro + 4; b < outro + 7; b++) {
    final r0 = barRow(b);
    k(r0, 14 - (b - outro - 4));
    if (b < outro + 6) s(r0 + 12, 12 - (b - outro - 4) * 2);
    c(r0 + 8, 6);
  }
  final last = barRow(outro + 7);
  k(last);
  s(last, 13);
  oh(last, 9);
  return p;
}

/// The record on a second Amiga: one chop a bar (piano, pizzicato,
/// celesta), juggles and stutters on the second channel, a backspin, and
/// the crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.5);
  final audio = <String, List<double>>{};
  final chop = <String, int>{};
  for (final c in [..._loopA, ..._loopB]) {
    audio[c] = recordAudio(_recordBar(c), 4, bpm, lpHz: 6200);
    chop[c] = p.instrument(
      Instrument(
        name: 'Chop $c',
        sample: chopOf('Chop $c', audio[c]!, root: _root[c]!),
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
          audio['Bb/E']!,
          'backspin',
          rowSeconds(0, 8, bpm, swing),
          span: 0,
          start: 2.6,
        ),
      ),
    ),
  );
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void bar(int b, {int vol = 14}) {
    final c = chopFor(b);
    p.put(0, barRow(b), note: _root[c], inst: chop[c], vol: vol);
  }

  /// A 16th stutter of the chop's first hit on channel 2, each choked by
  /// a quick volume slide before the next.
  void stut(int b, List<int> rows, {int vol = 11}) {
    final c = chopFor(b);
    for (var i = 0; i < rows.length; i++) {
      final r = barRow(b) + rows[i];
      p.put(
        1,
        r,
        note: _root[c],
        inst: chop[c],
        vol: vol - i,
        fx: 'A',
        param: 0,
      );
      p.put(1, r + 1, fx: 'A', param: 0x0F);
    }
  }

  p.put(3, 0, note: rootNote, inst: vinyl, vol: 12);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 12);

  for (var b = intro + 2; b < brk; b++) {
    bar(b);
    if (b >= secA && b % 4 == 3 && b % 8 != 7) stut(b, const [12, 14]);
  }
  // The break: a juggle - the first beat doubled, the chord re-cut.
  for (var b = brk; b < secA2; b++) {
    final r0 = barRow(b);
    final c = chopFor(b);
    final j = b - brk;
    p.put(0, r0, note: _root[c], inst: chop[c], vol: 13, fx: 'A', param: 0);
    p.put(0, r0 + 3, fx: 'A', param: 0x0A);
    p.put(1, r0 + 4, note: _root[c], inst: chop[c], vol: 13, fx: 'A', param: 0);
    p.put(1, r0 + 7, fx: 'A', param: 0x0A);
    p.put(0, r0 + 8, note: _root[c], inst: chop[c], vol: 12, fx: 'A', param: 0);
    // Channel 1 doubles the hit on 12 (and 14), channel 0 fades for the
    // next bar's one.
    stut(b, j.isOdd ? const [10, 12, 14] : const [12, 14], vol: 11);
    p.put(0, r0 + 15, fx: 'A', param: 0x0F);
  }
  // The backspin into A' (channel 3 keeps the crackle, so it goes on 2).
  p.put(2, barRow(secA2 - 1) + 8, note: rootNote, inst: spin, vol: 13);
  for (var b = secA2; b < outro + 4; b++) {
    bar(b);
    if (b % 4 == 3 && b % 8 != 7) stut(b, const [12, 14]);
  }
  // The record winds down with the clock: one more bar, then the
  // turntable switched off (slowing to a standstill over two bars).
  final stop = barRow(outro + 4);
  p.put(0, stop, note: 40, inst: chop['Em'], vol: 14);
  final down = p.instrument(
    Instrument(
      name: 'Power Down',
      sample: chopOf(
        'Power Down',
        bakeMove(
          audio['Em']!,
          'powerdown',
          rowSeconds(0, 32, bpm, swing),
          span: 0,
        ),
      ),
    ),
  );
  p.put(0, stop + 16, note: rootNote, inst: down, vol: 14);
  for (var i = 0; i < 12; i++) {
    p.put(3, barRow(endBar - 1) + i, vol: 11 - i);
  }
  p.put(3, barRow(endBar - 1) + 12, note: noteCut);
  return p;
}

/// The DJ on a third Amiga: a dark horn stab and a gear clank on two
/// decks; answers to the riff, the hook, cut-ups, the solo.
Part djPart() {
  final p = _part('dj', 'paula');
  final dj = Dj(
    p,
    bpm: bpm,
    decks: {
      'horn': stabSource([64, 67, 70, 74], Voice.brass),
      'clang': clangSource(f: 300),
    },
  );
  final swell = p.instrument(
    Instrument(name: 'Reverse Cymbal', sample: reverseCymbal('Swell')),
  );
  int at(int bar, [int row = 0]) => barRow(bar) + row;

  // Intro: a fill into the beat, then into A.
  dj.routine(0, at(intro + 3, 8), 'chirp:2 chirp:2 forward:4', vol: 11);
  dj.routine(0, at(intro + 7, 4), 'baby:2 baby:2 chirp:2 chirp:2 transform:4');
  p.put(3, at(secA - 1, 16 - 8), note: rootNote, inst: swell, vol: 10);

  // A and A': the DJ answers the riff in every second bar.
  const answers = [
    'baby:2 baby:2 chirp:2 chirp:2 forward:4',
    'chirp:2 r:2 chirp:2 chirp:2 tear:4',
    'stab:2 stab:2 r:2 stab:2 transform:4',
    'deck=clang forward:2 forward:2 deck=horn flare:4 chirp:2 chirp:2',
    'tear:4 r:2 chirp:2 orbit:4',
    'baby:2 scrub:2 chirp:2 r:2 crab:4',
    'deck=clang stab:2 r:2 stab@3:2 stab:2 deck=horn transform:4',
    'flare2:4 chirp:2 chirp:2 tear3:4',
  ];
  // Cut-ups between the eight-bar phrases (they take the whole answer).
  const cutUps = [
    'chirp:2 chirp:2 crab:2 crab:2 orbit:4 transformer:4',
    'deck=clang stab:1 stab:1 stab:2 deck=horn crab:4 flare2:4 tear:4',
  ];
  for (final start in [secA, secA2]) {
    for (var i = 0; i < 8; i++) {
      final b = start + i * 2 + 1;
      if (b % 8 == 7) {
        dj.routine(0, at(b, 0), cutUps[(b ~/ 8) % 2], vol: 13);
      } else {
        dj.routine(0, at(b, 4), answers[(i + (start == secA2 ? 3 : 0)) % 8]);
      }
    }
  }

  // B: the scratch hook, pitched on the platter, twice; the second time
  // with the clank deck answering.
  const hook = [
    'forward:2 forward@3:2 r:2 forward:2 chirp:2 chirp@3:2 tear:4',
    'stab:2 r:2 stab@5:2 stab@3:2 r:2 transform:6',
    'forward:2 forward@3:2 r:2 forward:2 chirp:2 chirp@3:2 tear:4',
    'baby:2 baby@3:2 chirp:2 chirp:2 crab:4 flare:4',
  ];
  for (var i = 0; i < 8; i++) {
    final b = secB + i;
    var text = hook[i % 4];
    if (i == 7) text = 'baby:2 baby@3:2 crab:2 crab:2 orbit:4 transformer:4';
    dj.routine(0, at(b), text, vol: 13);
    if (i >= 4 && i.isOdd) {
      dj.routine(
        1,
        at(b, 8),
        'r:2 deck=clang stab:2 stab@2:2 stab@4:2',
        vol: 9,
      );
    }
  }

  // Break: the DJ drags and hydroplanes over the stalled machine.
  dj.routine(0, at(brk + 1, 8), 'hydro:8', vol: 11);
  dj.routine(0, at(brk + 3, 8), 'drag:4 scribble:4', vol: 11);
  dj.routine(0, at(brk + 5, 0), 'r:8 hydro+:8', vol: 12);
  dj.routine(0, at(brk + 6, 8), 'deck=clang stab:2 stab:2 stab:2 stab:2');
  p.put(3, at(secA2 - 1, 16 - 8), note: rootNote, inst: swell, vol: 11);

  // Outro: the scratch solo, four bars.
  const solo = [
    'transform:4 chirp:2 chirp:2 flare2:4 crab:2 crab:2',
    'tear:4 orbit:4 scribble:4 stab:2 stab@3:2',
    'deck=clang forward:2 forward:2 deck=horn transformer:4 chirpflare:4 tear3:4',
    'hydro:8 crab:2 orbit:2 baby:2 stab:2',
  ];
  for (var i = 0; i < 4; i++) {
    dj.routine(0, at(outro + i), solo[i], vol: 13);
  }
  dj.routine(0, at(outro + 5, 8), 'drag:8', vol: 9);
  return p;
}

/// The clock: POKEY ticks (noise, three frames), tocks (a distorted
/// square), a ratchet (low poly noise) and the canyon's chimes (pure
/// tones, out of tune the way POKEY's 8-bit dividers are).
Part clockPart() {
  final p = _part('clock', 'pokey');
  final tick = p.instrument(
    Instrument(name: 'Tick', patch: 'noise', volume: env([13, 5, 0])),
  );
  final tock = p.instrument(
    Instrument(
      name: 'Tock',
      patch: 'shift',
      volume: env([14, 8, 3, 0]),
      duty: env([1]),
    ),
  );
  final ratchet = p.instrument(
    Instrument(name: 'Ratchet', patch: 'noise', volume: env([10, 4, 1, 0])),
  );
  final chime = p.instrument(
    Instrument(
      name: 'Chime',
      patch: 'pure',
      volume: env([
        15,
        14,
        for (var i = 0; i < 60; i++) (13 * (1 - i / 60)).round(),
      ]),
    ),
  );
  final spring = p.instrument(
    Instrument(
      name: 'Spring',
      patch: 'shift',
      volume: env([9, 6, 3, 0]),
      duty: env([3]),
    ),
  );
  const tickNote = 96, tockNote = 55, ratchetNote = 48;

  void ticks(int from, int to, {int every = 2, int vol = 11}) {
    for (var r = barRow(from); r < barRow(to); r += every) {
      p.put(
        0,
        r,
        note: tickNote,
        inst: tick,
        vol: (r % 8 == 0) ? vol + 2 : vol - 2,
      );
    }
  }

  /// Tocks every dotted quarter (six rows), three against the bar's four.
  void tocks(int from, int to, {int vol = 11}) {
    for (var r = barRow(from); r < barRow(to); r += 6) {
      p.put(1, r, note: tockNote, inst: tock, vol: vol);
    }
  }

  void ratchets(int from, int to) {
    for (var b = from; b < to; b++) {
      if (b.isEven) continue;
      for (var i = 0; i < 5; i++) {
        p.put(
          2,
          barRow(b) + 10 + i,
          note: ratchetNote,
          inst: ratchet,
          vol: 10 - i,
        );
      }
    }
  }

  void strike(int bar, List<int> notes, {int every = 8}) {
    for (var i = 0; i < notes.length; i++) {
      p.put(3, barRow(bar) + i * every, note: notes[i], inst: chime, vol: 12);
    }
  }

  ticks(intro, secA);
  tocks(intro + 1, secA, vol: 10);
  ratchets(intro + 2, secA);
  strike(intro, const [76, 71]);
  strike(intro + 4, const [76, 71, 67, 64], every: 4);
  ticks(secA, brk, vol: 9);
  tocks(secA, secB, vol: 8);
  ratchets(secB, brk);
  strike(secB, const [81, 76]);
  // Break: the clock up front, ticks doubling, then a spring winding up.
  ticks(brk, secA2 - 1, vol: 12);
  tocks(brk, secA2 - 1, vol: 12);
  ratchets(brk, secA2 - 1);
  strike(brk, const [76, 70]);
  strike(brk + 4, const [76, 70]);
  final wind = barRow(secA2 - 1);
  for (var i = 0; i < 16; i++) {
    p.put(
      2,
      wind + i,
      note: 48 + i * 2,
      inst: spring,
      vol: 6 + i ~/ 3,
      fx: '1',
      param: 4,
    );
  }
  ticks(secA2, outro, vol: 9);
  tocks(secA2 + 8, outro, vol: 8);
  ratchets(secA2, outro);
  strike(secA2, const [76, 71]);
  ticks(outro, outro + 4, vol: 10);
  // Winding down: ticks every 8th, then every quarter, then every half.
  ticks(outro + 4, outro + 5, every: 2, vol: 11);
  ticks(outro + 5, outro + 6, every: 4, vol: 11);
  ticks(outro + 6, outro + 7, every: 8, vol: 10);
  p.put(0, barRow(outro + 7) + 4, note: tickNote, inst: tick, vol: 8);
  strike(outro + 7, const [76, 71, 64], every: 4);
  return p;
}

/// The riff and the bass on the YM2612: the growl riff (an octave over the
/// slap bass) calls, the bass holds the pedal while the DJ answers; brass
/// stabs on three more channels.
Part riffPart() {
  final p = _part('riff', 'fm');
  final bass = p.instrument(
    Instrument(
      name: 'Slap Bass',
      patch: 'bass',
      volume: sustainEnv(15, 4),
      duty: env([6]),
    ),
  );
  final growl = p.instrument(
    Instrument(
      name: 'Growl',
      patch: 'growl',
      volume: sustainEnv(14, 3),
      duty: env([11, 10, 9, 8]),
      pitch: env([-6, -3, -1, 0]),
    ),
  );
  final brass = p.instrument(
    Instrument(
      name: 'Dark Brass',
      patch: 'brass',
      volume: sustainEnv(14, 5, attack: [10, 13]),
      duty: env([5]),
    ),
  );
  const riff = 'E2:2 r:1 E2:1 G2:2 E2:1 r:1 F2:3 E2:1 r:1 D2:1 Bb1:2';
  const riff2 = 'E2:2 r:1 E2:1 G2:2 E2:1 r:1 F2:3 E2:1 Bb1:1 B1:1 D2:2';
  const pedal = 'E2:3 r:5 E2:2 r:2 B1:2 D2:2';
  const pedalEnd = 'E2:3 r:5 E2:2 r:6';

  void bassLine(String l, int bar, {int vol = 15, int up = 12}) => p.play(
    0,
    line(l, barRow(bar), transpose: up),
    inst: bass,
    vol: vol,
    gap: true,
  );
  void growlLine(String l, int bar, {int vol = 14}) => p.play(
    1,
    line(l, barRow(bar), transpose: 12),
    inst: growl,
    vol: vol,
    gap: true,
  );

  void riffSection(int from, int to, {bool growls = true}) {
    for (var b = from; b < to; b += 2) {
      final r = (b - from) % 8 == 6 ? riff2 : riff;
      bassLine(r, b);
      if (growls) growlLine(r, b);
      bassLine(b + 1 == to - 1 || (b + 1) % 8 == 7 ? pedalEnd : pedal, b + 1);
    }
  }

  // Intro: the riff, alone on the growl, from bar 4.
  growlLine(riff, intro + 4, vol: 12);
  growlLine(riff2, intro + 6, vol: 13);
  bassLine(pedal, intro + 5, vol: 13);
  bassLine(pedalEnd, intro + 7, vol: 14);
  riffSection(secA, secB);
  // B: the bass under the hook (A, B-flat, A, B pedals), brass stabs.
  for (var b = secB; b < brk; b++) {
    final root = _root[chopFor(b)]!;
    final r0 = barRow(b);
    for (final (off, n, len, v) in [
      (0, root, 3, 15),
      (6, root, 2, 12),
      (10, root + 12, 2, 13),
      (12, root + 7, 2, 12),
      (14, root + (b % 4 == 3 ? 5 : 10), 2, 12),
    ]) {
      p.note(0, r0 + off, n, len, inst: bass, vol: v, gap: true);
    }
    final (piano, _) = _voicing[chopFor(b)]!;
    final v = [for (final n in piano.sublist(1)) n];
    if (b.isOdd) {
      for (var k = 0; k < 3; k++) {
        p.note(2 + k, r0, v[k], 2, inst: brass, vol: 13);
        p.note(2 + k, r0 + 10, v[k], 2, inst: brass, vol: 12);
      }
    }
  }
  // Break: the bass holds E under the juggle, the riff returns at its end.
  for (var b = brk; b < brk + 6; b++) {
    p.note(0, barRow(b), 52, 12, inst: bass, vol: 13);
  }
  bassLine(riff, brk + 6, vol: 14);
  growlLine(riff, brk + 6, vol: 12);
  bassLine(pedalEnd, brk + 7);
  riffSection(secA2, outro);
  // A': stabs on the B-flat bars.
  for (var b = secA2 + 3; b < outro; b += 4) {
    final r0 = barRow(b);
    for (var k = 0; k < 3; k++) {
      final n = const [58, 62, 65][k];
      p.note(2 + k, r0, n, 2, inst: brass, vol: 13);
      p.note(2 + k, r0 + 6, n, 2, inst: brass, vol: 12);
      p.note(2 + k, r0 + 10, n + 1, 4, inst: brass, vol: 13);
    }
  }
  // Outro: the pedal under the solo, then one low E with the clock.
  for (var b = outro; b < outro + 4; b++) {
    bassLine(b.isOdd ? pedalEnd : pedal, b);
  }
  p.note(0, barRow(outro + 4), 52, 24, inst: bass, vol: 13);
  p.note(0, barRow(outro + 7), 52, 16, inst: bass, vol: 14);
  return p;
}

/// The S-DSP band: strings (three voices), a muted trumpet, two brass,
/// timpani and the celesta, all but the timpani in the echo.
Part bandPart() {
  final p = _part('band', 'snes');
  final strings = p.instrument(
    Instrument(
      name: 'Strings',
      sample: snesStrings(),
      volume: sustainEnv(14, 12),
    ),
  );
  final tremolo = p.instrument(
    Instrument(
      name: 'Tremolo Strings',
      sample: snesStrings(),
      volume: env(
        [15, 14, 12, 10, 9, 10, 12, 14, 11, 8, 5, 2, 0],
        loop: 0,
        release: 7,
      ),
    ),
  );
  final trumpet = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: sustainEnv(14, 10, attack: [11, 13]),
      pitch: vibratoEnv(delay: 20, depth: 3, scoop: 10),
    ),
  );
  final brass = p.instrument(
    Instrument(
      name: 'Brass',
      sample: snesBrass(),
      volume: sustainEnv(14, 6, attack: [12]),
      pitch: vibratoEnv(delay: 24, depth: 2, scoop: 6),
    ),
  );
  final timp = p.instrument(Instrument(name: 'Timpani', sample: snesTimpani()));
  final cel = p.instrument(Instrument(name: 'Celesta', sample: snesCelesta()));

  // Strings: a dark pad over the intro, B and A''s second half.
  void pad(int bar, List<int> notes, int len, {int vol = 11, int? inst}) {
    for (var k = 0; k < 3; k++) {
      p.note(k, barRow(bar), notes[k], len, inst: inst ?? strings, vol: vol);
    }
  }

  pad(intro + 2, const [52, 59, 67], 32, vol: 9);
  pad(intro + 4, const [52, 59, 66], 28, vol: 10);
  pad(intro + 6, const [53, 57, 65], 28, vol: 10);
  for (var b = secB; b < brk; b++) {
    final (piano, _) = _voicing[chopFor(b)]!;
    pad(b, [piano[0] + 12, piano[1] + 12, piano[3] + 12], 15, vol: 10);
  }
  // Break: tremolo strings rising.
  const brkChords = [
    [52, 59, 67],
    [53, 60, 65],
    [52, 59, 67],
    [52, 58, 65],
    [52, 59, 67],
    [53, 60, 65],
    [52, 58, 64],
    [52, 58, 65],
  ];
  for (var b = brk; b < secA2; b++) {
    pad(b, brkChords[b - brk], 15, vol: 9 + (b - brk) ~/ 2, inst: tremolo);
  }
  for (var b = secA2 + 8; b < outro; b += 2) {
    pad(b, b % 4 == 2 ? const [64, 70, 77] : const [64, 71, 79], 30, vol: 9);
  }
  pad(outro + 4, const [52, 59, 67], 60, vol: 10);

  // The muted trumpet: a dark line over A's second eight (and A''s).
  const tune =
      'B4:8 r:4 C5:2 B4:2 G4:12 r:4 '
      'B4:6 C5:2 D5:4 C5:2 B4:2 Bb4:12 r:4 '
      'B4:8 r:4 C5:2 B4:2 G4:6 F4:2 E4:8 '
      'r:2 G4:2 Bb4:2 C5:2 Db5:4 C5:2 Bb4:2 B4:16';
  p.play(3, line(tune, barRow(secA + 8)), inst: trumpet, vol: 13, gap: true);
  p.play(3, line(tune, barRow(secA2)), inst: trumpet, vol: 12, gap: true);

  // Brass: the riff doubled in A''s second half, an octave up.
  const riff = 'E2:2 r:1 E2:1 G2:2 E2:1 r:1 F2:3 E2:1 r:1 D2:1 Bb1:2';
  for (var b = secA2 + 8; b < outro; b += 2) {
    p.play(
      4,
      line(riff, barRow(b), transpose: 24),
      inst: brass,
      vol: 12,
      gap: true,
    );
    p.play(
      5,
      line(riff, barRow(b), transpose: 31),
      inst: brass,
      vol: 10,
      gap: true,
    );
  }
  // B: brass answers on the hook's odd bars.
  for (var b = secB + 1; b < brk; b += 2) {
    final (piano, _) = _voicing[chopFor(b)]!;
    p.note(4, barRow(b) + 6, piano[2] + 12, 2, inst: brass, vol: 12, gap: true);
    p.note(5, barRow(b) + 6, piano[3] + 12, 2, inst: brass, vol: 11, gap: true);
  }

  // Timpani: the canyon's floor at the section starts, a roll into A'.
  for (final b in [secA, secB, brk, brk + 4, secA2, outro + 7]) {
    p.note(6, barRow(b), 40, 16, inst: timp, vol: 14);
  }
  final roll = barRow(secA2 - 1);
  for (var i = 0; i < 16; i++) {
    p.note(
      6,
      roll + i,
      i < 8 ? 40 : 47,
      1,
      inst: timp,
      vol: 6 + i ~/ 2,
      end: '',
      gap: true,
    );
  }

  // Celesta: the music box in the intro and the break, the last chime.
  void box(int bar, String notes, {int vol = 10}) =>
      p.play(7, line(notes, barRow(bar)), inst: cel, vol: vol, gap: true);
  const boxA = 'E5:2 B4:2 G4:2 E5:2 B4:2 G4:2 F#5:2 E5:2';
  const boxB = 'F5:2 C5:2 A4:2 F5:2 C5:2 A4:2 E5:2 C5:2';
  for (var b = intro; b < intro + 4; b++) {
    box(b, b.isEven ? boxA : boxB, vol: 9 + b ~/ 2);
  }
  for (var b = brk + 2; b < brk + 6; b++) {
    box(b, b.isEven ? boxA : boxB, vol: 9);
  }
  box(outro + 6, 'E5:4 B4:4 G4:4 E4:4', vol: 10);
  box(outro + 7, 'E4:16', vol: 9);
  return p;
}

List<Part> parts() => [
  drumsPart(),
  chopsPart(),
  djPart(),
  clockPart(),
  riffPart(),
  bandPart(),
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
    reverb: 0.13,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.51,
    level: -19.5,
    eq: (-6, 0, 3),
    reverb: 0.03,
  ),
  const Stem(
    'clank',
    'drums',
    {3},
    pan: -0.48,
    level: -21,
    eq: (-4, 0, 1),
    reverb: 0.1,
    echo: 0.05,
  ),
  Stem(
    'record',
    'chops',
    {0, 1, 2},
    pan: -0.1,
    level: -15.5,
    eq: (-1, 0.5, -0.5),
    reverb: 0.06,
    lowPass: [
      (0, 380),
      (_s(2), 380),
      (_s(3.5), 2400),
      (_s(4), 20000),
      (_s(brk), 20000),
      (_s(brk + 0.5), 2200),
      (_s(secA2 - 1), 3200),
      (_s(secA2 - 0.5), 20000),
      (_s(endBar - 4), 20000),
      (_s(endBar - 2), 1200),
      (_s(endBar), 500),
    ],
  ),
  const Stem('crackle', 'chops', {3}, level: -33, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'scratch',
    'dj',
    {0},
    pan: 0.35,
    level: -14.5,
    eq: (-3, 1.5, 0.5),
    reverb: 0.08,
    echo: 0.07,
  ),
  const Stem(
    'scratch2',
    'dj',
    {1},
    pan: -0.56,
    level: -18,
    eq: (-3, 1, 0),
    reverb: 0.1,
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
    'ticks',
    'clock',
    {0, 1},
    pan: 0.65,
    level: -29,
    eq: (-6, 0, 0.5),
    reverb: 0.08,
    echo: 0.12,
    highPass: 250,
  ),
  const Stem(
    'gears',
    'clock',
    {2, 3},
    pan: -0.64,
    level: -25,
    eq: (-4, 0, -1),
    reverb: 0.2,
    echo: 0.1,
    highPass: 200,
  ),
  const Stem(
    'bass',
    'riff',
    {0},
    level: -10,
    eq: (2, -1, -2),
    reverb: 0,
    highPass: 40,
  ),
  const Stem(
    'growl',
    'riff',
    {1},
    pan: -0.19,
    level: -14,
    eq: (-3, 1.5, 0),
    reverb: 0.08,
  ),
  const Stem(
    'fmbrass',
    'riff',
    {2, 3, 4},
    pan: 0.4,
    level: -17,
    eq: (-4, 1, 0),
    reverb: 0.14,
  ),
  const Stem(
    'strings',
    'band',
    {0, 1, 2},
    pan: -0.32,
    level: -17,
    eq: (-5, 0, 0.5),
    reverb: 0.24,
    chorus: true,
    width: 1,
  ),
  const Stem(
    'trumpet',
    'band',
    {3},
    pan: 0.29,
    level: -13.5,
    eq: (-4, 1, 0),
    reverb: 0.16,
    echo: 0.12,
  ),
  const Stem(
    'brass',
    'band',
    {4, 5},
    pan: 0.48,
    level: -16,
    eq: (-4, 1, 0.5),
    reverb: 0.16,
  ),
  const Stem(
    'timpani',
    'band',
    {6},
    pan: -0.16,
    level: -15,
    eq: (1, -1, -2),
    reverb: 0.25,
    highPass: 35,
  ),
  const Stem(
    'celesta',
    'band',
    {7},
    pan: 0.56,
    level: -19,
    eq: (-4, 0, 1),
    reverb: 0.25,
    echo: 0.15,
  ),
];

/// A dry, dusty room (the canyon), a dotted-eighth echo, tape.
const mixSettings = MixSettings(
  reverbSize: 0.5,
  reverbDamp: 0.6,
  echoMs: 60000 / bpm * 0.75,
  echoFeedback: 0.3,
  echoDamp: 0.65,
  masterEq: (1.5, 0.5, 1),
  masterMidHz: 350,
  tapeDrive: 7,
  tapeTone: 13000,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B hook', secB, brk),
  ('Break', brk, secA2),
  ("A'", secA2, outro),
  ('Outro', outro, endBar),
];
