// Track 8, "Boss Battle": the hardest track, still on the album's laid-back
// groove - the weight comes from the low register, the grit and the drums,
// not the tempo. C minor, 92 BPM (61.3 Hz timer, 10 frames a row), 57 %
// swing, 68 bars (2:57). Grinding YM2612 guitars (power chords and
// palm-muted chugs, double-tracked) lock to the kick:
//
//   bar  0 Intro    the arena: timpani and a low piano, the SID's sync lead
//                   rising like a siren, the DJ stabbing an orchestra hit;
//                   a noise riser and a reversed cymbal into...
//   bar  4 A        the beat, heavy; the record (ominous piano, string
//                   stabs) on Cm Ab/C Fm/C G7b9; the SID's filter bass
//                   driving; dark YM2612 horn stabs; scratch stabs ending
//                   phrases and cut-ups every four bars
//   bar 20 B        the scratch hook in place of a melody (the orchestra
//                   hit and the horn stab, pitched on the platter), FM
//                   brass answering it, S-DSP strings in octaves
//   bar 28 C        phase two: the horn melody (YM2612 brass over S-DSP
//                   brass) on Ab Fm Db G7, double-time hats
//   bar 36 Break    the record juggled and stuttered over kick and bass,
//                   tremolo strings, the sync siren
//   bar 40 Solo     the DJ's big scratch solo, eight bars getting denser:
//                   babies and tears, chirps, transforms, flares and
//                   orbits, crabs, deck switching, scribbles and
//                   hydroplanes, fast crabs - and a backspin into...
//   bar 48 Final    the melody tutti; then the loop with the hook doubled
//                   and cut-ups between phrases
//   bar 64 Outro    the last stabs and the arena's timpani
//
// The order list loops back to A (bar 4).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart' show crackleSample, rootNote;
import 'kit_ext/hard.dart';

const title = 'Boss Battle';
const trackNumber = 8;
const bpm = 92.0;
const swing = 57;

const intro = 0, secA = 4, secB = 20, secC = 28, brk = 36, solo = 40;
const fin = 48, fin2 = 56, outro = 64, endBar = 68;

final track = HardTrack(
  title: title,
  number: trackNumber,
  slug: '08_boss_battle',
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
    'horns': ('Horns', 'horns'),
    'sid': ('Bass & Siren', 'bass'),
    'band': ('Orchestra', 'orchestra'),
    'guitar': ('Guitars', 'guitars'),
  },
);

Part _part(String name, String machine) =>
    Part(name, machine, speed: hardSpeed, swing: swing);

// --- Harmony ---------------------------------------------------------------

const _loopA = ['Cm', 'Ab/C', 'Fm/C', 'G7b9'];
const _loopC = ['Ab', 'Fm', 'Db', 'G7'];

/// Piano, string stab and low strings of each chop.
const _voicing = <String, (List<int>, List<int>, List<int>)>{
  'Cm': ([48, 55, 62, 63], [60, 63, 67, 72], [48, 55, 63]),
  'Ab/C': ([48, 56, 60, 63], [60, 63, 68, 72], [48, 56, 63]),
  'Fm/C': ([48, 56, 60, 65], [60, 65, 68, 72], [48, 56, 65]),
  'G7b9': ([47, 53, 56, 62], [59, 62, 65, 68], [47, 53, 62]),
  'Ab': ([44, 51, 60, 63], [60, 63, 68, 72], [44, 56, 63]),
  'Fm': ([41, 48, 56, 63], [60, 65, 68, 72], [53, 56, 60]),
  'Db': ([49, 56, 60, 65], [61, 65, 68, 72], [49, 56, 65]),
  'G7': ([43, 53, 59, 62], [59, 62, 65, 71], [47, 53, 59]),
};

/// Bass root (SID, sounding as written) of each chord.
const _root = {
  'Cm': 36,
  'Ab/C': 36,
  'Fm/C': 36,
  'G7b9': 31,
  'Ab': 32,
  'Fm': 29,
  'Db': 37,
  'G7': 31,
};

bool _isC(int bar) => (bar >= secC && bar < brk) || (bar >= fin && bar < fin2);

String chordFor(int bar) => _isC(bar) ? _loopC[bar % 4] : _loopA[bar % 4];

List<RecNote> _recordBar(String c) {
  final (piano, stab, low) = _voicing[c]!;
  return [
    RecNote(0, piano, 0.9, Voice.piano, 0.95),
    RecNote(0, [piano.first - 12], 1.5, Voice.piano, 0.8),
    RecNote(1.5, piano.sublist(1), 0.4, Voice.piano, 0.7),
    RecNote(0, stab, 0.35, Voice.stab, 1),
    RecNote(2.75, stab, 0.3, Voice.stab, 0.8),
    RecNote(3.5, stab.sublist(1), 0.4, Voice.stab, 0.9),
    RecNote(0, low, 3.8, Voice.strings, 0.55),
  ];
}

// --- Parts -----------------------------------------------------------------

Part drumsPart() {
  final p = _part('drums', 'paula');
  final kick = p.instrument(
    Instrument(
      name: 'Kick',
      sample: hardKick(
        'Boss Kick',
        f0: 46,
        sweep: 175,
        decay: 0.26,
        knock: 0.45,
        click: 0.7,
        drive: 3.8,
        len: 0.55,
      ),
    ),
  );
  final snare = p.instrument(
    Instrument(
      name: 'Snare',
      sample: hardSnare(
        'Boss Snare',
        tone: 175,
        crackHz: 2300,
        crack: 3.2,
        clap: 0.5,
        roomAmt: 0.3,
        drive: 2,
        len: 0.48,
      ),
    ),
  );
  final hat = p.instrument(
    Instrument(name: 'Hat', sample: hardHat('Boss Hat', decay: 0.028, seed: 9)),
  );
  final ohat = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hardHat('Open Hat', decay: 0.2, len: 0.5, seed: 6),
    ),
  );
  final crash = p.instrument(
    Instrument(
      name: 'Crash',
      sample: hardHat('Crash', decay: 0.55, len: 1.4, hpHz: 3500, seed: 12),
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
  void h(int row, int vol, {int late = 0}) => hit(2, row, hat, vol, late: late);
  void oh(int row, int vol) => hit(2, row, ohat, vol);
  void g(int row, int vol) => hit(3, row, snare, vol, late: 2);
  void cr(int bar, [int vol = 12]) => hit(3, barRow(bar), crash, vol);

  void groove(int bar, {bool double = false, bool fill = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!odd) {
      k(r0 + 2, 10);
      k(r0 + 7, 12);
      k(r0 + 10, 15);
    } else {
      k(r0 + 6, 12);
      k(r0 + 9, 14);
      k(r0 + 11, 10);
      if (!fill) k(r0 + 14, 12);
    }
    s(r0 + 4);
    s(r0 + 12);
    for (var i = 0; i < 16; i++) {
      if (turn && i >= 14) break;
      if (!double && i.isOdd && i % 4 != 3) continue;
      h(r0 + i, i.isOdd ? 6 : (i % 4 == 0 ? 12 : 9), late: i.isOdd ? 1 : 0);
    }
    if (turn) oh(r0 + 14, 10);
    if (!fill) {
      g(r0 + (odd ? 7 : 6), 5);
      g(r0 + 15, 4);
    } else {
      for (final (row, v) in const [(13, 9), (14, 11), (15, 13)]) {
        s(r0 + row, v);
      }
      g(r0 + 10, 6);
    }
  }

  // Intro: the arena - kicks with the timpani, a roll at the end.
  for (var b = intro; b < secA; b++) {
    k(barRow(b), 13);
    if (b >= intro + 2) k(barRow(b) + 10, 12);
  }
  for (var i = 0; i < 8; i++) {
    s(barRow(secA - 1) + 8 + i, 6 + i);
  }
  for (var b = secA; b < secB; b++) {
    groove(b, fill: b % 4 == 3 && b % 8 == 3);
  }
  for (var b = secB; b < secC; b++) {
    groove(b, fill: b == secC - 1);
  }
  for (var b = secC; b < brk; b++) {
    groove(b, double: true, fill: b == brk - 1);
  }
  // Break: kick and the snare on three, open hats.
  for (var b = brk; b < solo; b++) {
    final r0 = barRow(b);
    k(r0);
    k(r0 + 10, 13);
    s(r0 + 8, 13);
    oh(r0 + 4, 7);
    oh(r0 + 12, 7);
  }
  // Solo: kick, snare and hats only - room for the DJ.
  for (var b = solo; b < fin; b++) {
    final r0 = barRow(b);
    k(r0);
    k(r0 + 10, 14);
    if (b.isOdd) k(r0 + 7, 11);
    s(r0 + 4, 14);
    s(r0 + 12, 14);
    for (var i = 0; i < 16; i += 2) {
      h(r0 + i, i % 4 == 0 ? 10 : 7);
    }
  }
  for (var i = 0; i < 8; i++) {
    s(barRow(fin - 1) + 8 + i, 7 + i ~/ 2 + 1);
  }
  for (var b = fin; b < outro; b++) {
    groove(b, double: b < fin2, fill: b % 8 == 7);
  }
  for (final b in [secA, secB, secC, fin, fin2]) {
    cr(b);
  }
  // Outro: hits with the stabs, then the last one.
  for (var b = outro; b < endBar - 1; b++) {
    final r0 = barRow(b);
    k(r0);
    s(r0 + 4, 13);
    k(r0 + 10, 13);
    s(r0 + 12, 12);
    for (var i = 0; i < 16; i += 2) {
      h(r0 + i, 7);
    }
  }
  final last = barRow(endBar - 1);
  k(last);
  s(last, 14);
  cr(endBar - 1, 13);
  return p;
}

Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.5);
  final audio = <String, List<double>>{};
  final chop = <String, int>{};
  for (final c in [..._loopA, ..._loopC]) {
    audio[c] = recordAudio(_recordBar(c), 4, bpm, lpHz: 6500, drive: 2);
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
          audio['G7b9']!,
          'backspin',
          rowSeconds(0, 6, bpm, swing),
          span: 0,
          start: 2.2,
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

  for (var b = secA; b < brk; b++) {
    bar(b);
    if (b % 4 == 3) stut(b, const [12, 14]);
  }
  // Break: the juggle - beat one doubled on both channels, stutters.
  for (var b = brk; b < solo; b++) {
    final r0 = barRow(b);
    final inst = chop[chordFor(b)];
    p.put(0, r0, note: 48, inst: inst, vol: 13, fx: 'A', param: 0);
    p.put(0, r0 + 3, fx: 'A', param: 0x0A);
    p.put(1, r0 + 4, note: 48, inst: inst, vol: 13, fx: 'A', param: 0);
    p.put(1, r0 + 7, fx: 'A', param: 0x0A);
    p.put(0, r0 + 8, note: 48, inst: inst, vol: 12, fx: 'A', param: 0);
    p.put(0, r0 + 11, fx: 'A', param: 0x0F);
    stut(b, b == solo - 1 ? const [8, 10, 12, 14] : const [12, 14]);
    if (b == solo - 1) p.put(0, r0 + 8, note: noteCut);
  }
  // Solo: the loop filtered (in the mix), quieter.
  for (var b = solo; b < fin; b++) {
    bar(b, vol: 11);
  }
  p.put(2, barRow(fin - 1) + 10, note: rootNote, inst: spin, vol: 13);
  for (var b = fin; b < outro; b++) {
    bar(b);
    if (b % 4 == 3) stut(b, const [12, 14]);
  }
  // Outro: two bars of the loop, then the last chord's first hit.
  for (var b = outro; b < endBar - 1; b++) {
    bar(b, vol: 13);
  }
  final last = barRow(endBar - 1);
  p.put(0, last, note: 48, inst: chop['Cm'], vol: 13, fx: 'A', param: 0);
  p.put(0, last + 4, fx: 'A', param: 0x0A);
  p.put(3, last + 8, fx: 'A', param: 0x02);
  return p;
}

Part djPart() {
  final p = _part('dj', 'paula');
  final dj = Dj(
    p,
    bpm: bpm,
    decks: {
      'orch': orchHitSource([60, 63, 67, 72]),
      'horn': stabSource([60, 63, 66, 70], Voice.brass),
      'piano': stabSource([36, 48, 49, 55], Voice.piano, len: 0.6),
    },
  );
  final swell = p.instrument(
    Instrument(
      name: 'Reverse Cymbal',
      sample: reverseCymbal('Swell', len: 1.4),
    ),
  );
  int at(int bar, [int row = 0]) => barRow(bar) + row;

  // Intro: orchestra hits stabbed with the timpani, a transform build.
  dj.routine(0, at(intro), 'deck=orch stab:4 r:12', vol: 12);
  dj.routine(0, at(intro + 1), 'deck=orch stab:4 r:4 stab:2 r:6', vol: 12);
  dj.routine(0, at(intro + 2), 'deck=orch stab:4 r:6 stab:2 stab@3:4', vol: 13);
  dj.routine(
    0,
    at(intro + 3),
    'deck=orch stab:2 stab:2 transform:4 transformer:8',
  );
  p.put(3, at(secA - 1, 8), note: rootNote, inst: swell, vol: 11);

  // A: stabs end every second bar, a cut-up every fourth.
  const ends = [
    'deck=orch stab:2 stab@3:2',
    'deck=horn chirp:2 chirp:2',
    'deck=orch forward:2 forward@5:2',
    'deck=horn tear:4',
  ];
  const cutUps = [
    'deck=orch stab:2 stab:2 deck=horn crab:2 crab:2',
    'deck=horn chirp:2 chirp@3:2 orbit:4',
    'deck=piano forward:2 deck=orch stab:2 deck=horn transform:4',
    'deck=horn flare2:4 deck=orch stab:2 stab@5:2',
  ];
  var e = 0, cu = 0;
  void phraseEnds(int from, int to) {
    for (var b = from + 1; b < to; b += 2) {
      if (b % 4 == 3) {
        dj.routine(0, at(b, 8), cutUps[cu++ % cutUps.length]);
      } else {
        dj.routine(0, at(b, 12), ends[e++ % ends.length]);
      }
    }
  }

  phraseEnds(secA, secB);

  // B: the hook.
  const hook = [
    'deck=orch stab:2 stab:2 r:2 stab@3:2 tear:4 chirp:2 chirp:2',
    'deck=orch forward:2 r:2 forward@-2:2 r:2 deck=horn transform:8',
    'deck=orch stab:2 stab:2 r:2 stab@5:2 tear:4 chirp:2 chirp:2',
    'deck=orch chirp:2 chirp@3:2 chirp@5:2 chirp@7:2 deck=horn crab:4 orbit:4',
  ];
  void hookAt(int from, {int vol = 13}) {
    for (var i = 0; i < 8; i++) {
      dj.routine(0, at(from + i), hook[i % 4], vol: vol);
    }
  }

  hookAt(secB);
  p.put(3, at(secC - 1, 8), note: rootNote, inst: swell, vol: 10);
  // C: cuts between the melody's phrases.
  for (final b in [secC + 3, secC + 7]) {
    dj.routine(
      0,
      at(b, 8),
      b == secC + 7
          ? 'deck=horn crab:2 crab:2 transformer:4'
          : 'deck=orch stab:2 r:2 stab@3:2 stab@5:2',
    );
  }
  // Break: the DJ lets the horn stab play out, taps it, drags it.
  dj.routine(0, at(brk), 'r:8 deck=horn release:4 twiddle:4');
  dj.routine(0, at(brk + 1), 'r:8 deck=piano drag:8', vol: 12);
  dj.routine(0, at(brk + 2), 'r:8 deck=horn release:4 crab:4');
  dj.routine(
    0,
    at(brk + 3),
    'deck=orch stab:2 r:2 stab:2 r:2 stab:2 stab:2 stab:2 stab:2',
  );

  // The solo: eight bars, denser and faster as it goes.
  const routine = [
    'deck=horn baby:4 r:2 baby:2 tear:4 r:4',
    'chirp:2 chirp:2 chirp:2 r:2 tear3:4 chirp:2 chirp:2',
    'transform:4 transform:4 r:2 stab:2 transform:4',
    'flare:4 flare2:4 orbit:4 orbit:4',
    'crab:2 crab:2 twiddle:2 crab:2 deck=orch stab:2 stab@3:2 deck=horn crab:4',
    'deck=piano forward:2 forward:2 deck=orch forward@3:2 deck=horn chirpflare:4 tear:4 r:2',
    'scribble:4 transformer:4 hydro:8',
    'crab:1 crab:1 crab:1 crab:1 orbit:2 orbit:2 transformer:4 deck=orch stab:2 r:2',
  ];
  for (var i = 0; i < routine.length; i++) {
    dj.routine(0, at(solo + i), routine[i], vol: 13);
  }
  // A second deck under the solo's peak: orchestra hits on the ones.
  for (var b = solo + 4; b < fin; b++) {
    dj.routine(1, at(b), 'deck=orch stab:4', vol: 9);
  }
  p.put(3, at(fin - 1, 8), note: rootNote, inst: swell, vol: 12);

  // Final: cut-ups between the melody's phrases, then the hook doubled.
  for (final b in [fin + 3, fin + 7]) {
    dj.routine(
      0,
      at(b, 8),
      b == fin + 7
          ? 'deck=horn crab:2 crab:2 orbit:2 orbit:2'
          : 'deck=orch stab:2 stab@3:2 stab@5:2 stab@7:2',
    );
  }
  hookAt(fin2);
  for (var b = fin2 + 1; b < outro; b += 2) {
    dj.routine(1, at(b, 8), 'deck=orch r:2 stab:2 stab@-5:2 stab:2', vol: 9);
  }
  // Outro: the orchestra hit, last.
  dj.routine(0, at(outro + 1, 12), 'deck=orch chirp:2 chirp:2');
  dj.routine(0, at(endBar - 1), 'deck=orch stab:4');
  return p;
}

/// Dark horn stabs and the melody on the YM2612: three brass stab voices,
/// the melody on two (an octave apart), a growl doubling the bass in the
/// final.
Part hornsPart() {
  final p = _part('horns', 'fm');
  final stab = p.instrument(
    Instrument(
      name: 'Horn Stab',
      patch: 'brass',
      volume: sustainEnv(15, 4, attack: [12]),
      duty: env([9, 8, 7, 6]),
      pitch: env([-8, -4, -2, 0]),
    ),
  );
  final lead = p.instrument(
    Instrument(
      name: 'Horn Lead',
      patch: 'brass',
      volume: sustainEnv(14, 8, attack: [10, 12, 13]),
      duty: env([5, 6, 7, 7, 6]),
      pitch: vibratoEnv(delay: 18, depth: 3, scoop: 8),
    ),
  );
  final growl = p.instrument(
    Instrument(
      name: 'Growl',
      patch: 'growl',
      volume: sustainEnv(13, 3),
      duty: env([10, 9, 8]),
    ),
  );
  List<int>? prev;
  void stabs(int row, String chord, int len, {int vol = 14}) {
    // Voice-led, under the record's own stab.
    final c = Chord.parse(chord.split('/').first);
    final v = voice(c, 3, 55, 72, prev);
    prev = v;
    for (var k = 0; k < 3; k++) {
      p.note(k, row, v[k], len, inst: stab, vol: vol);
    }
  }

  // A: stabs on the "and" of four every bar, the downbeat every fourth.
  void aStabs(int from, int to) {
    for (var b = from; b < to; b++) {
      final r0 = barRow(b);
      if (b % 4 == 0) stabs(r0, chordFor(b), 3);
      stabs(r0 + 14, chordFor(b + 1), 2, vol: 12);
    }
  }

  aStabs(secA + 8, secB);
  // B: horns answering the hook on beat three of each bar.
  for (var b = secB; b < secC; b++) {
    final r0 = barRow(b);
    stabs(r0 + 8, chordFor(b), 2, vol: 13);
    if (b.isOdd) stabs(r0 + 11, chordFor(b), 3, vol: 14);
  }
  // C and the final: the melody.
  const melody =
      'C5:4 Eb5:2 D5:2 C5:4 G4:4 '
      'Ab4:6 G4:2 F4:4 Eb4:4 '
      'F4:4 Ab4:2 G4:2 F4:4 Db5:4 '
      'C5:8 B4:4 G4:4 '
      'C5:4 Eb5:2 F5:2 G5:4 Eb5:4 '
      'Ab5:6 G5:2 F5:4 Db5:4 '
      'C5:4 Eb5:2 Db5:2 C5:4 Bb4:4 '
      'B4:8 D5:4 F5:4';
  p.play(
    3,
    line(melody, barRow(secC), transpose: -12),
    inst: lead,
    vol: 14,
    gap: true,
  );
  p.play(
    4,
    line(melody, barRow(secC), transpose: -24),
    inst: lead,
    vol: 10,
    gap: true,
  );
  p.play(
    3,
    line(melody, barRow(fin), transpose: -12),
    inst: lead,
    vol: 15,
    gap: true,
  );
  p.play(
    4,
    line(melody, barRow(fin), transpose: -24),
    inst: lead,
    vol: 13,
    gap: true,
  );
  // Stabs under the melody's long notes.
  for (final start in [secC, fin]) {
    for (var b = start; b < start + 8; b++) {
      stabs(barRow(b), chordFor(b), 2, vol: 12);
      if (b % 4 == 3) stabs(barRow(b) + 10, chordFor(b), 2, vol: 13);
    }
  }
  aStabs(fin2, outro);
  // The growl doubles the SID bass an octave up in the final.
  for (var b = fin2; b < outro; b++) {
    final r = _root[chordFor(b)]! + 12;
    p.play(
      5,
      line('C3:3 r:3 C3:2 r:2 C3:2 r:2 C3:2', barRow(b), transpose: r - 48),
      inst: growl,
      vol: 12,
      gap: true,
    );
  }
  // Outro: the stabs, last chord held.
  for (var b = outro; b < endBar - 1; b++) {
    stabs(barRow(b), chordFor(b), 2);
    stabs(barRow(b) + 10, chordFor(b), 2, vol: 13);
  }
  stabs(barRow(endBar - 1), 'Cm', 12, vol: 14);
  return p;
}

/// The C64: the filter bass (its cutoff snapping shut on every note, frame
/// by frame), the sync lead's siren, and a noise sweep for the risers.
Part sidPart() {
  final p = _part('sid', 'sid');
  final bass = p.instrument(
    Instrument(
      name: 'Filter Bass',
      patch: 'bass',
      volume: sustainEnv(15, 7),
      duty: env([13, 11, 9, 8, 7, 6, 6, 5]),
    ),
  );
  final siren = p.instrument(
    Instrument(
      name: 'Sync Siren',
      patch: 'sync',
      volume: sustainEnv(12, 12, attack: [4, 7, 10]),
      duty: env([
        for (var i = 0; i < 16; i++) i,
        for (var i = 15; i > 0; i--) i,
      ], loop: 0),
      pitch: vibratoEnv(delay: 10, depth: 4),
    ),
  );
  final riser = p.instrument(
    Instrument(
      name: 'Noise Riser',
      patch: 'noise',
      volume: env([
        for (var i = 0; i < 116; i++) i * 14 ~/ 116,
        14,
        10,
        6,
        3,
        0,
      ]),
      duty: env([for (var i = 0; i < 121; i++) i * 15 ~/ 120]),
    ),
  );

  void bassBar(int bar, {String style = 'drive', int vol = 15}) {
    final c = chordFor(bar);
    final r = _root[c]!;
    final next = _root[chordFor(bar + 1)]!;
    final List<(int, int, int)> hits = switch (style) {
      'drive' => [
        (0, r, 3),
        (3, r, 2),
        (6, r + 12, 2),
        (8, r, 2),
        (10, r, 2),
        (12, r + 7, 2),
        (14, next + (next > r ? -1 : 1), 2),
      ],
      'pedal' => [(0, r, 6), (8, r, 4), (13, r, 3)],
      _ => [(0, r, 3), (6, r, 2), (10, r + 12, 2), (14, r + 10, 2)],
    };
    for (final (off, n, len) in hits) {
      // Legato where the line drives (the SID has no envelope here,
      // only its 4-bit volume, so a release is a step): every note rings
      // into the next.
      p.note(0, barRow(bar) + off, n, len, inst: bass, vol: vol, end: '');
    }
  }

  for (var b = secA; b < brk; b++) {
    bassBar(b, style: b < secA + 4 ? 'boom' : 'drive');
  }
  for (var b = brk; b < solo; b++) {
    bassBar(b, style: 'pedal');
  }
  for (var b = solo; b < fin; b++) {
    bassBar(b, style: 'boom', vol: 14);
  }
  for (var b = fin; b < outro; b++) {
    bassBar(b);
  }
  for (var b = outro; b < endBar - 1; b++) {
    bassBar(b, style: 'boom');
  }
  p.note(0, barRow(endBar - 1), 36, 12, inst: bass, vol: 15);

  // The siren: intro, the break.
  p.note(1, barRow(intro), 60, 28, inst: siren, vol: 10);
  p.note(1, barRow(intro + 2), 63, 24, inst: siren, vol: 11);
  p.note(1, barRow(brk), 60, 28, inst: siren, vol: 10);
  p.note(1, barRow(brk + 2), 66, 28, inst: siren, vol: 11);
  // Risers into A, the final and B (two-second sweeps).
  for (final b in [secA, secB, fin]) {
    const rows = 12;
    p.note(2, barRow(b) - rows, 84, rows, inst: riser, vol: 11, end: '-');
  }
  return p;
}

/// The S-DSP orchestra: strings (three voices), two brass, timpani,
/// tremolo strings and a low piano.
Part bandPart() {
  final p = _part('band', 'snes');
  final strings = p.instrument(
    Instrument(
      name: 'Strings',
      sample: snesStrings(),
      volume: sustainEnv(14, 10),
    ),
  );
  final ost = p.instrument(
    Instrument(
      name: 'Spiccato',
      sample: snesStrings(),
      volume: env([15, 13, 10, 7, 4, 0]),
    ),
  );
  final brass = p.instrument(
    Instrument(
      name: 'Brass',
      sample: snesBrass(),
      volume: sustainEnv(14, 6, attack: [12]),
      pitch: vibratoEnv(delay: 22, depth: 2, scoop: 6),
    ),
  );
  final timp = p.instrument(Instrument(name: 'Timpani', sample: snesTimpani()));
  final trem = p.instrument(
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
  final piano = p.instrument(
    Instrument(name: 'Low Piano', sample: snesPiano()),
  );

  void timpHit(int row, int n, {int vol = 14, int len = 16}) =>
      p.note(5, row, n, len, inst: timp, vol: vol);

  // Intro: timpani on the ones, the low piano's doom, a roll.
  for (var b = intro; b < secA; b++) {
    timpHit(barRow(b), 36, vol: 13);
    if (b >= intro + 2) timpHit(barRow(b) + 10, 43, vol: 11, len: 6);
    p.note(7, barRow(b), b.isEven ? 36 : 37, 16, inst: piano, vol: 13);
  }
  for (var i = 0; i < 8; i++) {
    p.note(
      5,
      barRow(secA - 1) + 8 + i,
      36,
      1,
      inst: timp,
      vol: 8 + i ~/ 2,
      end: '',
      gap: true,
    );
  }
  // A, second half: spiccato strings, 8ths of the chord's root and fifth.
  void ostinato(int from, int to, {int vol = 11, int up = 0}) {
    for (var b = from; b < to; b++) {
      final r = _root[chordFor(b)]! + 24 + up;
      for (var i = 0; i < 8; i++) {
        final n = r + const [0, 0, 12, 0, 7, 0, 12, 10][i];
        p.note(
          6,
          barRow(b) + i * 2,
          n,
          2,
          inst: ost,
          vol: vol,
          end: '',
          gap: true,
        );
      }
    }
  }

  ostinato(secA + 8, secB);
  // B: strings in octaves, the hook's chords held.
  for (var b = secB; b < secC; b++) {
    final (_, s, _) = _voicing[chordFor(b)]!;
    for (var k = 0; k < 3; k++) {
      p.note(
        k,
        barRow(b),
        s[k + 1] - 12 * (k == 0 ? 1 : 0),
        15,
        inst: strings,
        vol: 11,
      );
    }
  }
  ostinato(secB, secC, vol: 10, up: 12);
  // C and the final: brass under the melody, strings pad.
  const melody =
      'C5:4 Eb5:2 D5:2 C5:4 G4:4 '
      'Ab4:6 G4:2 F4:4 Eb4:4 '
      'F4:4 Ab4:2 G4:2 F4:4 Db5:4 '
      'C5:8 B4:4 G4:4 '
      'C5:4 Eb5:2 F5:2 G5:4 Eb5:4 '
      'Ab5:6 G5:2 F5:4 Db5:4 '
      'C5:4 Eb5:2 Db5:2 C5:4 Bb4:4 '
      'B4:8 D5:4 F5:4';
  for (final start in [secC, fin]) {
    final l = line(melody, barRow(start), transpose: -12);
    p.play(3, l, inst: brass, vol: start == fin ? 13 : 11, gap: true);
    if (start == fin) {
      p.play(
        4,
        [for (final n in l) n.shifted(semis: 12)],
        inst: brass,
        vol: 8,
        gap: true,
      );
    }
    for (var b = start; b < start + 8; b++) {
      final (_, _, low) = _voicing[chordFor(b)]!;
      for (var k = 0; k < 3; k++) {
        p.note(k, barRow(b), low[k] + 12, 15, inst: strings, vol: 10);
      }
    }
    timpHit(barRow(start), _root[chordFor(start)]! + 12);
  }
  // Break: tremolo strings, rising.
  for (var b = brk; b < solo; b++) {
    final (_, _, low) = _voicing[chordFor(b)]!;
    for (var k = 0; k < 3; k++) {
      p.note(
        k,
        barRow(b),
        low[k] + 12 + (k == 2 ? 12 : 0),
        15,
        inst: trem,
        vol: 9 + (b - brk),
      );
    }
  }
  // Solo: the timpani marks every second bar, the piano's doom.
  for (var b = solo; b < fin; b += 2) {
    timpHit(barRow(b), 36, vol: 12);
    p.note(7, barRow(b), 36, 30, inst: piano, vol: 12);
  }
  for (var i = 0; i < 8; i++) {
    p.note(
      5,
      barRow(fin - 1) + 8 + i,
      43,
      1,
      inst: timp,
      vol: 8 + i ~/ 2,
      end: '',
      gap: true,
    );
  }
  ostinato(fin2, outro, vol: 11);
  for (final b in [secA, secB, fin2, endBar - 1]) {
    timpHit(barRow(b), 36);
    p.note(7, barRow(b), 36, 16, inst: piano, vol: 12);
  }
  for (var b = fin2; b < outro; b += 2) {
    final (_, s, _) = _voicing[chordFor(b)]!;
    p.note(3, barRow(b) + 14, s[2], 2, inst: brass, vol: 12, gap: true);
    p.note(4, barRow(b) + 14, s[3], 2, inst: brass, vol: 11, gap: true);
  }
  // Outro: strings hold the last chord.
  for (var k = 0; k < 3; k++) {
    p.note(
      k,
      barRow(endBar - 1),
      const [48, 55, 63][k] + 12,
      14,
      inst: strings,
      vol: 12,
    );
  }
  return p;
}

/// A second YM2612 as the rhythm guitars: power chords and palm-muted
/// chugs locked to the kick, double-tracked (channels 0-2 and 3-5).
Part guitarPart() {
  final p = _part('guitar', 'fm');
  final g = Guitars(p);
  // The chugs follow the kick of each bar of the groove; open chords sit
  // on its accents.
  const even = [
    (0, 1, false),
    (2, 1, false),
    (3, 1, false),
    (4, 2, true),
    (7, 1, false),
    (8, 1, false),
    (10, 2, true),
    (12, 1, false),
    (14, 2, false),
  ];
  const odd = [
    (0, 2, true),
    (3, 1, false),
    (6, 1, false),
    (7, 1, false),
    (9, 1, false),
    (11, 1, false),
    (12, 2, true),
    (14, 1, false),
    (15, 1, false),
  ];
  int root(int bar) => Guitars.low(_root[chordFor(bar)]!);
  void riffs(int from, int to) {
    for (var b = from; b < to; b++) {
      g.riff(b, root(b), b.isEven ? even : odd);
    }
  }

  riffs(secA + 8, secB);
  // B: one held chord every two bars, under the scratch hook.
  for (var b = secB; b < secC; b += 2) {
    g.chord(barRow(b), root(b), 12, v: 12);
  }
  riffs(secC, brk);
  // Break: one chord on the one, ringing.
  g.chord(barRow(brk), root(brk), 14, v: 12);
  riffs(fin, outro);
  for (var b = outro; b < endBar - 1; b++) {
    g.riff(b, root(b), const [(0, 2, true), (10, 2, true)]);
  }
  g.chord(barRow(endBar - 1), Guitars.low(0), 12);
  return p;
}

List<Part> parts() => [
  drumsPart(),
  chopsPart(),
  djPart(),
  hornsPart(),
  sidPart(),
  bandPart(),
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
    pan: 0.06,
    level: -10.5,
    eq: (0, 1.5, 2.5),
    reverb: 0.15,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.48,
    level: -19.5,
    eq: (-6, 0, 3),
    reverb: 0.03,
  ),
  const Stem(
    'ghosts',
    'drums',
    {3},
    pan: -0.35,
    level: -20,
    eq: (-4, 0, 1),
    reverb: 0.14,
  ),
  Stem(
    'record',
    'chops',
    {0, 1, 2},
    pan: -0.08,
    level: -15,
    eq: (-1, 1, -0.5),
    reverb: 0.06,
    lowPass: [
      (0, 20000),
      (_s(solo), 20000),
      (_s(solo + 0.25), 1500),
      (_s(fin - 1), 2500),
      (_s(fin - 0.25), 20000),
    ],
  ),
  const Stem('crackle', 'chops', {3}, level: -34, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'scratch',
    'dj',
    {0},
    pan: 0.29,
    level: -13.5,
    eq: (-3, 1.5, 0.5),
    reverb: 0.08,
    echo: 0.08,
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
    level: -21,
    eq: (-6, 0, 0),
    reverb: 0.2,
  ),
  const Stem(
    'fmstabs',
    'horns',
    {0, 1, 2},
    pan: 0.45,
    level: -15,
    eq: (-4, 1.5, 0),
    reverb: 0.14,
  ),
  const Stem(
    'fmlead',
    'horns',
    {3, 4},
    pan: -0.16,
    level: -12.5,
    eq: (-4, 1, 0),
    reverb: 0.14,
    echo: 0.08,
  ),
  const Stem(
    'growl',
    'horns',
    {5},
    pan: -0.32,
    level: -17,
    eq: (-3, 1, 0),
    reverb: 0.05,
  ),
  const Stem(
    'bass',
    'sid',
    {0},
    level: -10,
    eq: (2, -0.5, -1.5),
    reverb: 0,
    highPass: 40,
  ),
  const Stem(
    'siren',
    'sid',
    {1},
    pan: 0.48,
    level: -18,
    eq: (-4, 0, 0),
    reverb: 0.25,
    echo: 0.2,
  ),
  const Stem(
    'riser',
    'sid',
    {2},
    pan: -0.32,
    level: -20,
    eq: (-6, 0, 0),
    reverb: 0.2,
  ),
  const Stem(
    'strings',
    'band',
    {0, 1, 2},
    pan: -0.35,
    level: -16,
    eq: (-5, 0, 0.5),
    reverb: 0.25,
    chorus: true,
    width: 1,
  ),
  const Stem(
    'brass',
    'band',
    {3, 4},
    pan: 0.32,
    level: -15,
    eq: (-4, 1, 0.5),
    reverb: 0.18,
  ),
  const Stem(
    'timpani',
    'band',
    {5},
    pan: -0.16,
    level: -13,
    eq: (1.5, -1, -2),
    reverb: 0.25,
    highPass: 32,
  ),
  const Stem(
    'spiccato',
    'band',
    {6},
    pan: 0.56,
    level: -18,
    eq: (-5, 0.5, 0.5),
    reverb: 0.18,
  ),
  const Stem(
    'piano',
    'band',
    {7},
    pan: -0.48,
    level: -16,
    eq: (0, -1, -2),
    reverb: 0.3,
    highPass: 35,
  ),
  const Stem(
    'guitarL',
    'guitar',
    {0, 1, 2},
    pan: -0.55,
    level: -14,
    eq: (-1, 1, -2),
    reverb: 0.06,
    highPass: 70,
  ),
  const Stem(
    'guitarR',
    'guitar',
    {3, 4, 5},
    pan: 0.55,
    level: -14.5,
    eq: (-1, 1, -2),
    reverb: 0.06,
    highPass: 70,
  ),
];

/// A big hall (the arena), a quarter-note echo, more tape.
const mixSettings = MixSettings(
  reverbSize: 0.62,
  reverbDamp: 0.55,
  echoMs: 60000 / bpm,
  echoFeedback: 0.28,
  echoDamp: 0.65,
  masterEq: (1.5, 0.5, 1.5),
  masterMidHz: 380,
  tapeDrive: 8,
  tapeTone: 13000,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B hook', secB, secC),
  ('C', secC, brk),
  ('Break', brk, solo),
  ('Solo', solo, fin),
  ('Final', fin, outro),
  ('Outro', outro, endBar),
];
