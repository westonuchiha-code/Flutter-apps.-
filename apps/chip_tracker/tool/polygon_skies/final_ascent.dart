// Track 11, "Final Ascent": the climb to the last level, reprising the
// album's main theme (kit_ext/mellow.dart's mainTheme, stated on Track 1
// in D major). It starts tense in B minor (the theme's relative minor,
// its motif teased over Bm9 Gmaj9 Em9 F#7b9) and climbs to triumph:
// the theme in D, a scratch-cut climax where the DJ plays the motif on
// the platter, then the theme up a whole step in E. 92 BPM (61.3 Hz
// timer, 10 frames a row), 58 % swing, 76 bars (3:18):
//
//   bar  0 Intro    tense: the record filtered, a muted trumpet's motif,
//                   timpani, celesta, the DJ's first chirps
//   bar  8 A        the beat; the flute teases the motif, the DJ answers;
//                   cut-ups every four bars
//   bar 24 Rise     the theme's bridge (Em9 A13 F#m7 Bm9...) on YM2612
//                   brass, the SID's arpeggios climbing, a noise riser
//   bar 32 Theme    the main theme in D: S-DSP brass lead, three-horn
//                   soli on the YM2612, the flute doubling it the
//                   second time (kept low to mid: nothing shrill)
//   bar 48 Climax   the scratch-cut climax: the motif played on the
//                   record's fanfare stab (pitched on the platter), crabs,
//                   transforms and orbits, the band hitting with it, to
//                   C9 B13sus...
//   bar 56 Final    ...and the theme in E, everything, the SID's counter-
//                   line, scratches between phrases
//   bar 72 Outro    Amaj9 B13sus Emaj9, held; a last scratch
//
// The order list loops back to A (bar 8).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart'
    show crackleSample, fluteSample, rootNote, trumpetSample;
import 'kit_ext/hard.dart';
import 'kit_ext/mellow.dart' show mainTheme;

const title = 'Final Ascent';
const trackNumber = 11;
const bpm = 92.0;
const swing = 58;

const intro = 0, secA = 8, rise = 24, theme = 32, climax = 48, fin = 56;
const outro = 72, endBar = 76;

final track = HardTrack(
  title: title,
  number: trackNumber,
  slug: '11_final_ascent',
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
    'horns': ('Horns & Bass', 'horns'),
    'band': ('Band', 'band'),
    'sid': ('Arpeggios', 'arps'),
  },
);

Part _part(String name, String machine) =>
    Part(name, machine, speed: hardSpeed, swing: swing);

// --- Harmony ---------------------------------------------------------------

const _tense = 'Bm9 | Gmaj9 | Em9 | F#7b9';
const _climax =
    'Gmaj9 | A13 | F#m7 Bm9 | Em9 A13 | Gmaj9 | A13 | F#m7 Bm9 | C9 B13sus';
const _outro = 'Amaj9 | B13sus | Emaj9 | Emaj9';

final chords = [
  for (var b = intro; b < rise; b += 4) ...chordBars(_tense, b),
  ...mainTheme.bridgeChordsAt(rise),
  ...mainTheme.chordsAt(theme),
  ...mainTheme.chordsAt(theme + 8),
  ...chordBars(_climax, climax),
  ...mainTheme.chordsAt(fin, transpose: 2),
  ...mainTheme.chordsAt(fin + 8, transpose: 2),
  ...chordBars(_outro, outro),
];

/// The chord's name with its root spelled the way [Chord.transposed] left
/// it (as a pitch class), for the chop table.
String _key(Chord c) => '${c.root}:${c.intervals.join(',')}';

/// The tune's notes: the theme, the motif.
final _motif = mainTheme.motif;

// --- The record -------------------------------------------------------------

/// Two beats of the record on [c]: a piano chord (the left hand on the
/// root), Rhodes and strings with it; major chords get a brass swell and a
/// bell on the top.
List<RecNote> _recordHalf(Chord c) {
  final v = voice(c, 4, 57, 76, null, rootless: true);
  final root = 48 + ((c.bass - 48) % 12 + 12) % 12;
  final major =
      c.intervals.contains(4) && !c.intervals.contains(10) ||
      c.intervals.contains(11);
  return [
    RecNote(0, [root, ...v], 0.9, Voice.piano, 0.85),
    RecNote(0, v, 1.9, Voice.rhodes, 0.6),
    RecNote(0, [root + 12, v[1], v[3]], 1.95, Voice.strings, 0.5),
    RecNote(1.25, v.sublist(2), 0.4, Voice.piano, 0.55),
    if (major) RecNote(0.25, v.sublist(1), 1.6, Voice.brass, 0.55),
    if (major) RecNote(0.5, [v.last + 12], 1.2, Voice.bell, 0.5),
  ];
}

// --- Parts -----------------------------------------------------------------

Part drumsPart() {
  final p = _part('drums', 'paula');
  final kick = p.instrument(
    Instrument(
      name: 'Kick',
      sample: hardKick(
        'Summit Kick',
        f0: 50,
        decay: 0.23,
        knock: 0.4,
        drive: 3.2,
        len: 0.5,
        seed: 19,
      ),
    ),
  );
  final snare = p.instrument(
    Instrument(
      name: 'Snare',
      sample: hardSnare(
        'Summit Snare',
        tone: 195,
        crackHz: 2400,
        crack: 2.8,
        clap: 0.4,
        roomAmt: 0.28,
        drive: 1.8,
        seed: 23,
      ),
    ),
  );
  final hat = p.instrument(
    Instrument(name: 'Hat', sample: hardHat('Hat', decay: 0.026, seed: 4)),
  );
  final ohat = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hardHat('Open Hat', decay: 0.18, len: 0.45, seed: 8),
    ),
  );
  final crash = p.instrument(
    Instrument(
      name: 'Crash',
      sample: hardHat('Crash', decay: 0.6, len: 1.5, hpHz: 3200, seed: 14),
    ),
  );
  final tom = p.instrument(
    Instrument(
      name: 'Tom',
      sample: hardKick(
        // Short enough to die within a row, so tom runs never cut one off.
        'Tom',
        f0: 105,
        sweep: 60,
        sweepMs: 30,
        decay: 0.045,
        knock: 0.2,
        click: 0.3,
        drive: 1.8,
        len: 0.13,
        lpHz: 7000,
        seed: 3,
      ),
    ),
  );
  void hit(
    int ch,
    int row,
    int inst,
    int vol, {
    int late = 0,
    int note = rootNote,
  }) => p.put(
    ch,
    row,
    note: note,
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
  void cr(int row, [int vol = 12]) => hit(3, row, crash, vol);
  void t(int row, int vol, int note) => hit(3, row, tom, vol, note: note);

  void groove(int bar, {bool busy = false, bool fill = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!odd) {
      k(r0 + 7, 11);
      k(r0 + 10, 14);
    } else {
      k(r0 + 3, 10);
      k(r0 + 10, 14);
      if (!fill) k(r0 + 13, 11);
    }
    s(r0 + 4);
    s(r0 + 12);
    for (var i = 0; i < 16; i += busy ? 1 : 2) {
      if (turn && i >= 14) break;
      h(r0 + i, i.isOdd ? 5 : (i % 4 == 0 ? 11 : 8), late: i.isOdd ? 1 : 0);
    }
    if (turn) oh(r0 + 14, 9);
    if (fill) {
      t(r0 + 12, 12, rootNote + 3);
      t(r0 + 13, 11, rootNote);
      t(r0 + 14, 12, rootNote - 4);
      s(r0 + 15, 13);
    } else {
      g(r0 + (odd ? 7 : 6), 4);
      g(r0 + 15, 3);
    }
  }

  // Intro: kicks and toms like distant drums, hats from bar 4.
  for (var b = intro; b < secA; b++) {
    final r0 = barRow(b);
    k(r0, 12);
    if (b.isOdd) t(r0 + 10, 9, rootNote - 4);
    if (b >= intro + 4) {
      for (var i = 0; i < 16; i += 2) {
        h(r0 + i, i % 4 == 0 ? 9 : 6);
      }
      k(r0 + 10, 11);
      if (b >= intro + 6) s(r0 + 12, 12);
    }
  }
  for (var i = 0; i < 8; i++) {
    s(barRow(secA - 1) + 8 + i, 6 + i);
  }
  for (var b = secA; b < rise; b++) {
    groove(b, fill: b % 8 == 7);
  }
  // Rise: busier, a tom run, snare eighths into the theme.
  for (var b = rise; b < theme - 1; b++) {
    groove(b, busy: b >= rise + 4, fill: b % 4 == 3);
  }
  final r31 = barRow(theme - 1);
  k(r31);
  k(r31 + 8);
  for (var i = 0; i < 16; i += 2) {
    s(r31 + i, 8 + i ~/ 2);
  }
  for (var i = 12; i < 16; i++) {
    s(r31 + i, 14);
  }
  for (var b = theme; b < climax; b++) {
    groove(b, busy: b >= theme + 8, fill: b % 8 == 7);
  }
  // Climax: the drums hit with the band and the DJ (the accents of each
  // two-bar cut), hats and toms between.
  for (var b = climax; b < fin; b++) {
    final r0 = barRow(b);
    k(r0);
    cr(r0, b.isEven ? 12 : 9);
    s(r0 + 4, 14);
    s(r0 + 12, 14);
    k(r0 + 10, 14);
    k(r0 + 6, 11);
    for (var i = 1; i < 16; i += 2) {
      h(r0 + i, 7, late: 1);
    }
    if (b.isOdd) {
      t(r0 + 13, 11, rootNote + 3);
      t(r0 + 14, 12, rootNote);
      t(r0 + 15, 13, rootNote - 4);
    }
  }
  final r55 = barRow(fin - 1);
  for (var i = 8; i < 16; i++) {
    s(r55 + i, 8 + i - 8);
  }
  for (var b = fin; b < outro; b++) {
    groove(b, busy: true, fill: b % 8 == 7);
  }
  for (final b in [secA, rise, theme, theme + 8, fin, fin + 8]) {
    cr(barRow(b), 13);
  }
  // Outro: hits on the chords, then the last one.
  for (var b = outro; b < endBar - 1; b++) {
    final r0 = barRow(b);
    k(r0);
    cr(r0, 11);
    s(r0 + 4, 12);
    k(r0 + 10, 12);
    s(r0 + 12, 12);
  }
  final last = barRow(endBar - 1);
  k(last);
  s(last, 14);
  cr(last, 13);
  return p;
}

Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 1.2);
  final chop = <String, (int, int)>{};
  List<double>? lastAudio;
  for (final sp in chords) {
    final key = _key(sp.chord);
    if (chop.containsKey(key)) continue;
    final audio = recordAudio(
      _recordHalf(sp.chord),
      2,
      bpm,
      lpHz: 6800,
      drive: 1.6,
    );
    lastAudio = audio;
    final root = 48 + ((sp.chord.bass - 48) % 12 + 12) % 12;
    chop[key] = (
      p.instrument(
        Instrument(
          name: 'Chop ${sp.chord.symbol}',
          sample: chopOf('Chop ${sp.chord.symbol}', audio, root: root),
          pitch: wow,
        ),
      ),
      root,
    );
  }
  final spin = p.instrument(
    Instrument(
      name: 'Backspin',
      sample: chopOf(
        'Backspin',
        bakeMove(
          lastAudio!,
          'backspin',
          rowSeconds(0, 6, bpm, swing),
          span: 0,
          start: 1.1,
        ),
      ),
    ),
  );
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  /// The chops of bars [from]..[to]: one at each beat 1 and 3 (the chord
  /// there), alternating channels so each rings out.
  void play(int from, int to, {int vol = 14}) {
    var ch = 0;
    for (var r = barRow(from); r < barRow(to); r += 8) {
      final (inst, root) = chop[_key(chordAt(chords, r))]!;
      p.put(ch, r, note: root, inst: inst, vol: vol);
      ch = 1 - ch;
    }
  }

  p.put(3, 0, note: rootNote, inst: vinyl, vol: 11);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 11);
  play(intro, climax);
  // Climax: the record on the ones only, the DJ cutting over it.
  for (var b = climax; b < fin; b++) {
    final (inst, root) = chop[_key(chordAt(chords, barRow(b)))]!;
    p.put(0, barRow(b), note: root, inst: inst, vol: 13);
    if (b % 2 == 1) {
      final (i2, r2) = chop[_key(chordAt(chords, barRow(b) + 8))]!;
      p.put(1, barRow(b) + 8, note: r2, inst: i2, vol: 12);
    }
  }
  p.put(2, barRow(fin - 1) + 10, note: rootNote, inst: spin, vol: 12);
  play(fin, outro + 2);
  // Outro: Emaj9 rings, the crackle fades out.
  final (ei, er) = chop[_key(chordAt(chords, barRow(endBar - 2)))]!;
  p.put(0, barRow(outro + 2), note: er, inst: ei, vol: 13);
  p.put(0, barRow(endBar - 1), note: er, inst: ei, vol: 12, fx: 'A', param: 0);
  p.put(0, barRow(endBar - 1) + 6, fx: 'A', param: 0x08);
  p.put(3, barRow(endBar - 1), fx: 'A', param: 0x03);
  return p;
}

Part djPart() {
  final p = _part('dj', 'paula');
  final dj = Dj(
    p,
    bpm: bpm,
    decks: {
      // The fanfare: a D major brass stab (the theme's key), so cutting it
      // at +2, +4, +7 plays the motif's notes.
      'fanfare': stabSource([62, 66, 69, 74], Voice.brass),
      'orch': orchHitSource([59, 62, 66, 71]),
    },
  );
  final swell = p.instrument(
    Instrument(
      name: 'Reverse Cymbal',
      sample: reverseCymbal('Swell', len: 1.35),
    ),
  );
  int at(int bar, [int row = 0]) => barRow(bar) + row;

  // Intro: chirps answering the trumpet.
  dj.routine(
    0,
    at(intro + 5, 8),
    'deck=orch chirp:2 chirp:2 forward:4',
    vol: 11,
  );
  dj.routine(0, at(intro + 7, 4), 'deck=orch baby:2 baby:2 tear:4 transform:4');
  p.put(3, at(secA - 1, 8), note: rootNote, inst: swell, vol: 10);
  // A: answers to the flute's motif, cut-ups every four bars.
  const answers = [
    'deck=orch chirp:2 chirp:2 tear:4',
    'deck=fanfare forward:2 forward@2:2 forward@4:2 stab@7:2',
    'deck=orch stab:2 r:2 chirp:2 chirp:2',
    'deck=fanfare flare:4 deck=orch tear3:4',
  ];
  const cutUps = [
    'deck=orch crab:2 crab:2 orbit:2 deck=fanfare stab@7:2',
    'deck=fanfare chirp@2:2 chirp@4:2 deck=orch transformer:4',
  ];
  var a = 0, c = 0;
  for (var b = secA + 1; b < rise; b += 2) {
    if (b % 4 == 3) {
      dj.routine(0, at(b, 8), cutUps[c++ % 2]);
    } else {
      dj.routine(0, at(b, 8), answers[a++ % 4]);
    }
  }
  p.put(3, at(rise - 1, 8), note: rootNote, inst: swell, vol: 10);
  // Rise: stabs ending the bridge's phrases.
  for (final b in [rise + 3, rise + 7]) {
    dj.routine(0, at(b, 8), 'deck=orch stab:2 stab@2:2 stab@4:2 stab@5:2');
  }
  p.put(3, at(theme - 1, 8), note: rootNote, inst: swell, vol: 11);
  // Theme: a cut at the end of each four bars.
  for (final b in [theme + 3, theme + 11]) {
    dj.routine(0, at(b, 12), 'deck=fanfare stab:2 stab@7:2');
  }
  dj.routine(0, at(theme + 7, 12), 'deck=orch crab:2 crab:2');
  dj.routine(
    0,
    at(theme + 15, 8),
    'deck=fanfare forward:2 forward@2:2 crab:2 orbit:2',
  );

  // The climax: the DJ plays the motif on the fanfare stab (A4 D5 E5 F#5
  // A5 = -5 0 +2 +4 +7 on the platter), then cuts it apart, faster each
  // time.
  const cuts = [
    'r:2 deck=fanfare forward@-5:2 forward:2 forward@2:2 stab@4:4 stab@7:4',
    'transform:4 crab:2 crab:2 orbit:4 tear:4',
    'r:2 forward@-5:2 forward:2 forward@2:2 stab@4:4 stab@9:4',
    'flare2:4 chirp@7:2 chirp@4:2 deck=orch crab:2 crab:2 transformer:4',
    'r:2 deck=fanfare forward@-5:2 forward:2 forward@2:2 forward@4:2 forward@7:2 forward@9:2 forward@12:2',
    'crab:1 crab:1 crab:1 crab:1 orbit:2 orbit:2 transformer:4 stab@7:2 stab@4:2',
    'deck=orch stab:1 stab:1 stab:2 deck=fanfare crab:2 crab:2 transform:4 scribble:4',
    'crab:1 crab:1 crab:1 crab:1 crab:1 crab:1 crab:1 crab:1 deck=orch stab:2 r:6',
  ];
  for (var i = 0; i < cuts.length; i++) {
    dj.routine(0, at(climax + i), cuts[i], vol: 14);
  }
  // The second deck doubling the climax's downbeats.
  for (var b = climax; b < fin; b += 2) {
    dj.routine(1, at(b), 'deck=orch stab:4', vol: 10);
  }
  p.put(3, at(fin - 1, 8), note: rootNote, inst: swell, vol: 12);
  // Final: scratches between the theme's phrases.
  for (final b in [fin + 3, fin + 11]) {
    dj.routine(0, at(b, 12), 'deck=fanfare stab@2:2 stab@9:2');
  }
  dj.routine(0, at(fin + 7, 12), 'deck=orch crab:2 orbit:2');
  dj.routine(
    0,
    at(fin + 15, 8),
    'deck=fanfare chirp@2:2 chirp@6:2 chirp@9:2 chirp@14:2',
  );
  // Outro: the last scratch.
  dj.routine(
    0,
    at(outro + 1, 8),
    'deck=fanfare forward@2:2 forward@6:2 transform:4',
  );
  dj.routine(0, at(endBar - 1), 'deck=fanfare stab@2:4');
  return p;
}

/// The YM2612: three-horn soli under the theme and the tutti stabs (three
/// brass), the slap bass, and two brass an octave under the lead.
Part hornsPart() {
  final p = _part('horns', 'fm');
  final horn = p.instrument(
    Instrument(
      name: 'Horns',
      patch: 'brass',
      volume: sustainEnv(14, 6, attack: [10, 12, 13]),
      duty: env([6, 7, 8, 8, 7]),
      pitch: vibratoEnv(delay: 20, depth: 2, scoop: 6),
    ),
  );
  final stab = p.instrument(
    Instrument(
      name: 'Stab',
      patch: 'brass',
      volume: sustainEnv(15, 4, attack: [12]),
      duty: env([10, 9, 8, 7]),
      pitch: env([-8, -4, -2, 0]),
    ),
  );
  final bass = p.instrument(
    Instrument(
      name: 'Slap Bass',
      patch: 'bass',
      volume: sustainEnv(15, 4),
      duty: env([7]),
    ),
  );

  // The bass: boom bap (an octave above where the FM bass sounds).
  // Written A2..G#3: the FM bass sounds an octave under (A1..G#2).
  int low(int pc) => 45 + ((pc - 45) % 12 + 12) % 12;
  void bassBar(int bar, {String style = 'boom', int vol = 15}) {
    for (final sp in chords) {
      if (sp.row < barRow(bar) || sp.row >= barRow(bar + 1)) continue;
      final r = low(sp.chord.bass);
      final nextBass = chordAt(chords, sp.row + sp.len).bass;
      var a = low(nextBass);
      a = a > r ? a - 1 : a + 1;
      final List<(int, int, int)> hits = switch ((style, sp.len)) {
        ('boom', 16) => [(0, r, 4), (7, r, 2), (10, r + 12, 2), (14, a, 2)],
        ('drive', 16) => [
          (0, r, 3),
          (3, r, 2),
          (6, r + 12, 2),
          (8, r, 2),
          (10, r + 7, 2),
          (12, r + 12, 2),
          (14, a, 2),
        ],
        ('long', 16) => [(0, r, 12), (12, r + 7, 2), (14, a, 2)],
        _ => [(0, r, 4), (4, r, 2), (6, a, 2)],
      };
      for (final (off, n, len) in hits) {
        p.note(3, sp.row + off, n, len, inst: bass, vol: vol, gap: true);
      }
    }
  }

  for (var b = intro + 4; b < secA; b++) {
    bassBar(b, style: 'long', vol: 13);
  }
  for (var b = secA; b < rise; b++) {
    bassBar(b);
  }
  for (var b = rise; b < theme; b++) {
    bassBar(b, style: b >= rise + 4 ? 'drive' : 'boom');
  }
  for (var b = theme; b < climax; b++) {
    bassBar(b, style: b >= theme + 8 ? 'drive' : 'boom');
  }
  for (var b = climax; b < outro; b++) {
    bassBar(b, style: 'drive');
  }
  for (var b = outro; b < endBar - 1; b++) {
    bassBar(b, style: 'long');
  }
  p.note(3, barRow(endBar - 1), low(4), 14, inst: bass, vol: 15);

  /// Soli: under each melody note the next two chord tones down.
  void soli(List<N> mel, {int vol = 13}) {
    for (final (ch, depth) in [(0, 1), (1, 2)]) {
      p.play(
        ch,
        [
          for (final n in mel)
            if (n.note == null)
              n
            else
              () {
                final c = chordAt(chords, n.row);
                final pcs = {...c.rootless(4), c.root % 12};
                var m = n.note!;
                for (var d = 0; d < depth; d++) {
                  m = below(m - 1, pcs);
                }
                return N(n.row, m, n.len);
              }(),
        ],
        inst: horn,
        vol: vol - depth,
        gap: true,
      );
    }
  }

  // Rise: the bridge on two horns.
  final br = mainTheme.bridgeAt(barRow(rise));
  p.play(4, br, inst: horn, vol: 13, gap: true);
  soli(mainTheme.bridgeAt(barRow(rise)), vol: 11);
  // Theme and final: soli under the S-DSP lead, an octave under on 4-5.
  soli(mainTheme.melodyAt(barRow(theme)), vol: 12);
  soli(mainTheme.melodyAt(barRow(theme + 8)), vol: 13);
  p.play(
    4,
    mainTheme.melodyAt(barRow(theme + 8), transpose: -12),
    inst: horn,
    vol: 12,
    gap: true,
  );
  soli(mainTheme.melodyAt(barRow(fin), transpose: 2), vol: 13);
  soli(mainTheme.melodyAt(barRow(fin + 8), transpose: 2), vol: 14);
  p.play(
    4,
    mainTheme.melodyAt(barRow(fin), transpose: -10),
    inst: horn,
    vol: 12,
    gap: true,
  );
  p.play(
    5,
    mainTheme.melodyAt(barRow(fin + 8), transpose: -10),
    inst: horn,
    vol: 12,
    gap: true,
  );

  // Climax: tutti stabs on the cuts' accents.
  List<int>? prev;
  void hitAt(int row, int len, {int vol = 14}) {
    final v = voice(chordAt(chords, row), 3, 60, 79, prev);
    prev = v;
    for (var k = 0; k < 3; k++) {
      p.note(k, row, v[k], len, inst: stab, vol: vol);
    }
  }

  for (var b = climax; b < fin; b++) {
    final r0 = barRow(b);
    if (b.isEven) {
      hitAt(r0, 2);
      hitAt(r0 + 10, 2, vol: 13);
    } else {
      hitAt(r0 + 6, 2, vol: 13);
      hitAt(r0 + 12, 4);
    }
  }
  // Outro: the chords held.
  for (var b = outro; b < endBar; b++) {
    hitAt(barRow(b), b == endBar - 1 ? 14 : 15, vol: 13);
  }
  return p;
}

/// The S-DSP band: the lead (a muted trumpet while it's tense, the brass
/// section for the theme), flute, three strings, timpani, celesta.
Part bandPart() {
  final p = _part('band', 'snes');
  final muted = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: sustainEnv(14, 10, attack: [11, 13]),
      pitch: vibratoEnv(delay: 20, depth: 3, scoop: 10),
    ),
  );
  final lead = p.instrument(
    Instrument(
      name: 'Brass Lead',
      sample: snesBrass(),
      volume: sustainEnv(15, 8, attack: [11, 13, 14]),
      pitch: vibratoEnv(delay: 16, depth: 3, scoop: 8),
    ),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: sustainEnv(15, 16, attack: [11, 13, 14]),
      pitch: vibratoEnv(delay: 14, depth: 3),
    ),
  );
  final strings = p.instrument(
    Instrument(
      name: 'Strings',
      sample: snesStrings(),
      volume: sustainEnv(14, 12),
    ),
  );
  final timp = p.instrument(Instrument(name: 'Timpani', sample: snesTimpani()));
  final cel = p.instrument(Instrument(name: 'Celesta', sample: snesCelesta()));

  // The motif teased (intro: muted trumpet; A: flute).
  for (final b in [intro + 4, intro + 6]) {
    p.play(0, line(_motif, barRow(b)), inst: muted, vol: 12, gap: true);
  }
  for (final b in [secA + 2, secA + 6, secA + 10, secA + 14]) {
    p.play(1, line(_motif, barRow(b)), inst: flute, vol: 12, gap: true);
    p.play(
      1,
      line('A#5:6 r:10', barRow(b + 1)),
      inst: flute,
      vol: 11,
      gap: true,
    );
  }
  // Theme: the brass lead; the flute doubles it the second time.
  p.play(5, mainTheme.melodyAt(barRow(theme)), inst: lead, vol: 14, gap: true);
  p.play(
    5,
    mainTheme.melodyAt(barRow(theme + 8)),
    inst: lead,
    vol: 15,
    gap: true,
  );
  p.play(
    1,
    mainTheme.melodyAt(barRow(theme + 8)),
    inst: flute,
    vol: 12,
    gap: true,
  );
  // Climax: the lead holds the chord tones the DJ is cutting around.
  p.play(
    5,
    line(
      'F#5:16 E5:16 F#5:8 D5:8 E5:8 C#5:8 D5:16 E5:16 F#5:8 A5:8 G5:8 F#5:8',
      barRow(climax),
    ),
    inst: lead,
    vol: 12,
    gap: true,
  );
  // Final: the theme in E, lead and flute together.
  p.play(
    5,
    mainTheme.melodyAt(barRow(fin), transpose: 2),
    inst: lead,
    vol: 15,
    gap: true,
  );
  p.play(
    5,
    mainTheme.melodyAt(barRow(fin + 8), transpose: 2),
    inst: lead,
    vol: 15,
    gap: true,
  );
  p.play(
    1,
    mainTheme.melodyAt(barRow(fin), transpose: 2),
    inst: flute,
    vol: 12,
    gap: true,
  );
  p.play(
    1,
    mainTheme.melodyAt(barRow(fin + 8), transpose: 2),
    inst: flute,
    vol: 13,
    gap: true,
  );
  p.play(
    5,
    line('G#5:16 F#5:16 E5:32', barRow(outro)),
    inst: lead,
    vol: 14,
    gap: true,
  );

  // Strings: pads over the chords (three voices), voice-led.
  List<int>? prev;
  void pads(int from, int to, {int vol = 10}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final v = voice(sp.chord, 3, 59, 79, prev, rootless: true);
      prev = v;
      for (var k = 0; k < 3; k++) {
        p.note(2 + k, sp.row, v[k], sp.len - 1, inst: strings, vol: vol);
      }
    }
  }

  pads(intro, secA, vol: 9);
  pads(rise, theme, vol: 10);
  pads(theme, climax, vol: 10);
  pads(climax, fin, vol: 11);
  pads(fin, endBar, vol: 11);

  // Timpani: the climb's footsteps, rolls into the theme and the final.
  for (var b = intro; b < secA; b += 2) {
    p.note(6, barRow(b), 47, 16, inst: timp, vol: 12);
  }
  for (final b in [secA, rise, theme, climax, fin, outro, endBar - 1]) {
    p.note(6, barRow(b), b >= fin ? 40 : 47, 16, inst: timp, vol: 14);
  }
  for (final b in [theme - 1, fin - 1]) {
    for (var i = 0; i < 8; i++) {
      p.note(
        6,
        barRow(b) + 8 + i,
        b == fin - 1 ? 47 : 45,
        1,
        inst: timp,
        vol: 8 + i ~/ 2,
        end: '',
        gap: true,
      );
    }
  }
  // Celesta: the motif's notes high up in the intro, sparkle in the final.
  for (var b = intro; b < intro + 4; b++) {
    p.play(
      7,
      line('F#5:4 D5:4 B4:4 A4:4', barRow(b)),
      inst: cel,
      vol: 9,
      gap: true,
    );
  }
  for (var b = fin; b < outro; b += 2) {
    final v = voice(
      chordAt(chords, barRow(b)),
      3,
      64,
      79,
      null,
      rootless: true,
    );
    p.play(
      7,
      [for (var k = 0; k < 3; k++) N(barRow(b) + 8 + k * 2, v[k], 2)],
      inst: cel,
      vol: 9,
      gap: true,
    );
  }
  return p;
}

/// The C64: PWM arpeggios climbing through the rise and the final, a
/// filter-saw counter-line, and the noise riser.
Part sidPart() {
  final p = _part('sid', 'sid');
  final arp = p.instrument(
    Instrument(
      name: 'PWM Arp',
      patch: 'pwm',
      volume: env([12, 10, 8, 6, 4, 0]),
      duty: env([6]),
    ),
  );
  final saw = p.instrument(
    Instrument(
      name: 'Filter Saw',
      patch: 'saw',
      volume: sustainEnv(12, 6, attack: [8, 10]),
      duty: env([4, 5, 6, 7, 8, 9, 10, 10, 9, 8, 7, 6, 5, 5], loop: 0),
      pitch: vibratoEnv(delay: 16, depth: 3),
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

  /// 16th arpeggios of the chord, climbing an octave over each bar.
  void arps(int from, int to, {int vol = 11}) {
    for (var b = from; b < to; b++) {
      for (var i = 0; i < 16; i++) {
        final r = barRow(b) + i;
        final c = chordAt(chords, r);
        final tones = voice(c, 4, 50, 69, null, rootless: true);
        final n = tones[i % 4] + (i >= 8 ? 12 : 0);
        p.put(0, r, note: n > 96 ? n - 12 : n, inst: arp, vol: vol);
      }
    }
  }

  arps(rise + 4, theme, vol: 10);
  arps(climax + 4, fin, vol: 11);
  arps(fin + 8, outro, vol: 10);
  // The counter-line in the final's second half: long notes moving up.
  const counter =
      'B4:16 B4:8 G#4:8 A4:16 A4:8 G#4:8 '
      'C#5:16 D#5:8 E5:8 C#5:8 D#5:8 E5:16';
  p.play(1, line(counter, barRow(fin + 8)), inst: saw, vol: 11, gap: true);
  p.play(
    1,
    line('C#5:16 B4:16 B4:32', barRow(outro)),
    inst: saw,
    vol: 10,
    gap: true,
  );
  for (final b in [theme, climax, fin]) {
    p.note(2, barRow(b) - 12, 84, 12, inst: riser, vol: 11, end: '-');
  }
  return p;
}

List<Part> parts() => [
  drumsPart(),
  chopsPart(),
  djPart(),
  hornsPart(),
  bandPart(),
  sidPart(),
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
    'perc',
    'drums',
    {3},
    pan: -0.32,
    level: -19,
    eq: (-3, 0, 1),
    reverb: 0.18,
  ),
  Stem(
    'record',
    'chops',
    {0, 1, 2},
    pan: -0.08,
    level: -15.5,
    eq: (-1, 1, 0),
    reverb: 0.07,
    lowPass: [
      (0, 450),
      (_s(secA - 1), 1200),
      (_s(secA), 3500),
      (_s(rise), 5000),
      (_s(theme - 0.5), 20000),
      (_s(endBar - 2), 20000),
      (_s(endBar), 1500),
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
    reverb: 0.09,
    echo: 0.08,
  ),
  const Stem(
    'scratch2',
    'dj',
    {1},
    pan: -0.56,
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
    'horns',
    'horns',
    {0, 1, 2},
    pan: 0.45,
    level: -15,
    eq: (-4, 1, 0),
    reverb: 0.16,
  ),
  const Stem(
    'fmbass',
    'horns',
    {3},
    level: -10,
    eq: (2, -1, -2),
    reverb: 0,
    highPass: 40,
  ),
  const Stem(
    'lowhorns',
    'horns',
    {4, 5},
    pan: -0.4,
    level: -16,
    eq: (-3, 1, 0),
    reverb: 0.14,
  ),
  const Stem(
    'muted',
    'band',
    {0},
    pan: 0.24,
    level: -13.5,
    eq: (-4, 1, 0),
    reverb: 0.18,
    echo: 0.14,
  ),
  const Stem(
    'flute',
    'band',
    {1},
    pan: 0.51,
    level: -15.5,
    eq: (-4, 0, 0.5),
    reverb: 0.2,
    echo: 0.12,
  ),
  const Stem(
    'strings',
    'band',
    {2, 3, 4},
    pan: -0.32,
    level: -16.5,
    eq: (-5, 0, 0.5),
    reverb: 0.25,
    chorus: true,
    width: 1,
  ),
  const Stem(
    'lead',
    'band',
    {5},
    pan: 0.08,
    level: -12,
    eq: (-4, 1, 0.5),
    reverb: 0.16,
    echo: 0.1,
  ),
  const Stem(
    'timpani',
    'band',
    {6},
    pan: -0.16,
    level: -14,
    eq: (1.5, -1, -2),
    reverb: 0.25,
    highPass: 32,
  ),
  const Stem(
    'celesta',
    'band',
    {7},
    pan: 0.61,
    level: -19,
    eq: (-4, 0, 1),
    reverb: 0.25,
    echo: 0.15,
  ),
  const Stem(
    'arps',
    'sid',
    {0},
    pan: -0.61,
    level: -19,
    eq: (-5, 0, 0),
    reverb: 0.15,
    echo: 0.15,
  ),
  const Stem(
    'counter',
    'sid',
    {1},
    pan: 0.56,
    level: -16,
    eq: (-4, 0.5, 0),
    reverb: 0.2,
    echo: 0.12,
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
];

/// A wide hall at the summit, a quarter-note echo, tape.
const mixSettings = MixSettings(
  reverbSize: 0.66,
  reverbDamp: 0.5,
  echoMs: 60000 / bpm,
  echoFeedback: 0.28,
  echoDamp: 0.6,
  masterEq: (1, 0.5, 2),
  masterMidHz: 350,
  tapeDrive: 7,
  tapeTone: 13000,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, rise),
  ('Rise', rise, theme),
  ('Theme', theme, climax),
  ('Climax', climax, fin),
  ('Final', fin, outro),
  ('Outro', outro, endBar),
];
