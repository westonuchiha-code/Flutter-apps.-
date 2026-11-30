// Track 1, "Title Screen": the album's main theme (kit_ext/mellow.dart,
// mainTheme), hopeful and inviting. D major, 86 BPM (timer driver at
// 68.8 Hz, 12 frames a row) with 58 % swing (rows of 14 and 10 frames),
// 54 bars:
//
//   bar  0 Intro    the needle drops: crackle and the record (Rhodes,
//                   strings and vibes) low-passed and opening up; AdLib
//                   bells tease the motif, rimshots, a chirp scratch
//   bar  4 A        the theme on the flugelhorn over the loop, the vibes
//                   answering; drums and upright bass come in
//   bar 12 A2       flute and flugelhorn in octaves, tambourine
//   bar 20 B        the middle (Em9 A13 F#m7 Bm9 ...): muted trumpet and
//                   horn soli, Rhodes comping, walking bass, bells
//   bar 28 A3       the theme with the trumpet a third under it, the DJ
//                   cutting in the gaps
//   bar 36 Break    "attract mode": beat, record, bass and a scratch
//                   routine
//   bar 40 A4       everyone: flugelhorn and flute, horns under them
//   bar 48 Outro    the loop thins out, the motif on the bells and the
//                   flugelhorn, a last Dmaj9 and the record winds down
//
// The order list loops back to A (bar 4) like a title screen left running.
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart';
import 'kit_ext/mellow.dart';

const title = 'Title Screen';
const trackNumber = 1;
const speed = 12, swing = 58;
const bpm = 86.0;
final timerHz = timerFor(bpm, speed);

const intro = 0, secA = 4, secA2 = 12, secB = 20, secA3 = 28, brk = 36;
const secA4 = 40, outro = 48, endBar = 54;

const _loop = 'Gmaj9 | F#m7 Bm9 | Em9 | A13';

final chords = [
  ...chordBars(_loop, intro),
  ...mainTheme.chordsAt(secA),
  ...mainTheme.chordsAt(secA2),
  ...mainTheme.bridgeChordsAt(secB),
  ...mainTheme.chordsAt(secA3),
  ...chordBars(_loop, brk),
  ...mainTheme.chordsAt(secA4),
  ...chordBars(_loop, outro),
  ...chordBars('Dmaj9 | Dmaj9', outro + 4),
];

bool _isLoop(int bar) => bar < secB || bar >= secA3;

/// The vibes' answers in the theme's gaps (bars 4 and 8 of it).
const _answers =
    'r:16 r:16 r:16 r:12 C#6:2 E6:2 '
    'r:16 r:16 r:16 r:10 F#5:2 A5:2 E6:2';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

/// Amiga drums: the album's dusty kit (the kit's own samples) and a
/// tambourine.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final d = Drummer(
    p,
    kick: p.instrument(Instrument(name: 'Kick', sample: kickSample())),
    snare: p.instrument(Instrument(name: 'Snare', sample: snareSample())),
    rim: p.instrument(Instrument(name: 'Rimshot', sample: rimSample())),
    hat: p.instrument(Instrument(name: 'Hat', sample: hatSample())),
    ohat: p.instrument(
      Instrument(name: 'Open Hat', sample: hatSample(open: true)),
    ),
    perc: p.instrument(
      Instrument(name: 'Tambourine', sample: tambourineSample()),
    ),
  );

  void groove(int bar, {bool busy = false, bool fill = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    final turn = bar % 4 == 3;
    d.k(r0);
    if (!odd) {
      d.k(r0 + 9, 14);
      d.k(r0 + 11, 10);
    } else {
      d.k(r0 + 6, 11);
      d.k(r0 + 10, 14);
      if (turn && !fill) d.k(r0 + 14, 10);
    }
    d.s(r0 + 4);
    d.s(r0 + 12, fill ? 13 : 14);
    if (busy) {
      d.hats16(r0, openEnd: turn);
      d.pc(r0 + 4, 8);
      d.pc(r0 + 12, 8);
      d.pc(r0 + 14, 5);
    } else {
      d.hats8(r0);
      if (turn) d.h(r0 + 14, 7, open: true);
      if (!odd) {
        d.g(r0 + 7, 4);
        d.g(r0 + 15, 3);
      } else {
        d.g(r0 + 2, 3);
        d.g(r0 + 9, 4);
        if (!fill) d.g(r0 + 14, 4);
      }
    }
    if (fill) {
      d.g(r0 + 13, 6);
      d.g(r0 + 14, 8);
      d.s(r0 + 15, 12);
    }
  }

  /// The middle: kick, a rim on 2, the snare on 4, quarter hats and the
  /// tambourine on the eighths (it opens up, half-time).
  void lift(int bar, {bool fill = false}) {
    final r0 = barRow(bar);
    d.k(r0, 14);
    d.k(r0 + 10, 12);
    if (bar.isOdd) d.k(r0 + 7, 9);
    d.r(r0 + 4, 11);
    d.s(r0 + 12, 14);
    for (var i = 0; i < 16; i += 4) {
      d.h(r0 + i, 8);
    }
    for (var i = 2; i < 16; i += 4) {
      d.pc(r0 + i, 6);
    }
    if (fill) {
      for (var i = 13; i < 16; i++) {
        d.g(r0 + i, 4 + (i - 13) * 2);
      }
    }
  }

  for (var b = intro + 2; b < secA; b++) {
    final r0 = barRow(b);
    d.hats8(r0, top: 8);
    d.r(r0 + 4, 9);
    d.r(r0 + 12, 9);
  }
  d.k(barRow(secA - 1) + 14, 11);
  for (var b = secA; b < secA2; b++) {
    groove(b, fill: b == secA2 - 1);
  }
  for (var b = secA2; b < secB; b++) {
    groove(b, busy: b >= secA2 + 4, fill: b == secB - 1);
  }
  for (var b = secB; b < secA3; b++) {
    lift(b, fill: b == secA3 - 1);
  }
  for (var b = secA3; b < brk; b++) {
    groove(b, fill: b == brk - 1);
  }
  for (var b = brk; b < secA4; b++) {
    groove(b, busy: true, fill: b == secA4 - 1);
  }
  for (var b = secA4; b < outro; b++) {
    groove(b, busy: b >= secA4 + 4, fill: b == outro - 1);
  }
  for (var b = outro; b < outro + 2; b++) {
    groove(b);
  }
  for (var b = outro + 2; b < outro + 4; b++) {
    final r0 = barRow(b);
    d.k(r0, 13);
    d.k(r0 + 9, 12);
    d.hats8(r0, top: 8);
    d.r(r0 + 12, 9);
  }
  final last = barRow(outro + 4);
  d.k(last);
  d.s(last, 14);
  d.h(last, 9, open: true);
  return p;
}

/// The record on a second Amiga: chops of each chord (Rhodes, strings and
/// vibes), the DJ's scratches of a Dmaj7 horn stab, the crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final w = wow(depth: 2);
  final symbols = {
    for (final c in chords)
      if (_isLoop(c.row ~/ rowsPerBar)) chordName(c.chord): c.chord,
  };
  final chop = <String, int>{};
  final roots = <String, int>{};
  for (final MapEntry(key: s, value: ch) in symbols.entries) {
    final (notes, answer) = chopVoicing(ch);
    roots[s] = notes.first;
    chop[s] = p.instrument(
      Instrument(
        name: 'Chop $s',
        sample: chopOf(
          'Chop $s',
          notes,
          answer,
          notes.first,
          bpm: bpm,
          swing: swing,
          colour: ChopColour.rhodesStrings,
        ),
        pitch: w,
      ),
    );
  }
  final scratch = {
    for (final n in ['baby', 'chirp', 'transform', 'flare', 'tear', 'stab'])
      n: p.instrument(
        Instrument(
          name: 'Scratch $n',
          sample: scratchOf(n, bpm: bpm, stab: const [62, 66, 69, 73]),
        ),
      ),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void chopSpan(ChordSpan sp, {int vol = 14, bool stutter = false}) {
    final s = chordName(sp.chord);
    p.put(0, sp.row, note: roots[s], inst: chop[s], vol: vol);
    if (sp.len == 16) {
      p.put(0, sp.row + 8, note: roots[s], inst: chop[s], vol: vol - 1);
    }
    if (stutter) {
      for (final (row, v) in [(12, vol - 3), (14, vol - 5)]) {
        p.put(1, sp.row + row, note: roots[s], inst: chop[s], vol: v, fx: 'A');
        p.put(1, sp.row + row + 1, fx: 'A', param: 0x0C);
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
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 12);

  for (final sp in chords) {
    final bar = sp.row ~/ rowsPerBar;
    if (!_isLoop(bar) || bar >= endBar - 1) continue;
    chopSpan(
      sp,
      stutter: sp.len == 16 && bar % 4 == 3 && bar >= secA && bar < outro,
    );
  }
  // The record slows to a stop on Dmaj9.
  final stop = barRow(endBar - 1);
  const slide = [2, 4, 6, 10, 16, 24, 32, 40];
  for (var i = 0; i < slide.length; i++) {
    p.put(
      0,
      stop + i,
      note: i == 0 ? roots['Dmaj9'] : null,
      inst: i == 0 ? chop['Dmaj9'] : null,
      vol: 14 - i * 2,
      fx: '2',
      param: slide[i],
    );
  }
  p.put(0, stop + slide.length, note: noteCut);
  for (var i = 0; i < 8; i++) {
    p.put(3, stop + 8 + i, vol: 10 - i);
  }
  p.put(3, stop + 15, note: noteCut);

  // Scratches: into the beat, in the theme's gaps, the break's routine.
  scr(intro + 3, 12, 'chirp', 12);
  scr(secA + 7, 11, 'baby', 11);
  scr(secA2 + 7, 11, 'tear', 12);
  scr(secB - 1, 12, 'chirp', 12);
  scr(secA3 + 3, 12, 'chirp');
  scr(secA3 + 7, 10, 'baby');
  scr(secA3 + 7, 14, 'stab', 12);
  scr(brk, 0, 'baby');
  scr(brk, 8, 'baby');
  scr(brk + 1, 0, 'chirp');
  scr(brk + 1, 8, 'transform');
  scr(brk + 2, 0, 'flare');
  scr(brk + 2, 8, 'tear');
  scr(brk + 2, 12, 'stab');
  scr(brk + 3, 0, 'transform');
  scr(brk + 3, 12, 'chirp', 12);
  scr(secA4 + 3, 12, 'flare', 12);
  scr(outro + 3, 12, 'chirp', 11);
  return p;
}

/// The YM2612's E-Piano as a Rhodes, comping in the middle and under the
/// last theme.
Part keysPart() {
  final p = _part('keys', 'fm');
  final rhodes = p.instrument(
    Instrument(
      name: 'Rhodes',
      patch: 'epiano',
      volume: tremolo([15, 15, 15, 14, 13, 12, 12, 12, 13, 14, 15, 15], 10),
      duty: env([8]),
    ),
  );
  final c = Comper(p, rhodes, chords);
  c.comp(secB, secA3, vol: 12);
  c.comp(
    secA4,
    outro,
    vol: 10,
    full: const [(0, 6, 0), (10, 4, -2)],
    half: const [(0, 6, 0)],
  );
  c.hit(barRow(outro + 4), 24, 12);
  return p;
}

/// AdLib bells (OPL2 FM): the title's sparkle.
Part bellsPart() {
  final p = _part('bells', 'opl2');
  final bell = p.instrument(
    Instrument(name: 'Bells', patch: 'bell', volume: sustain(15, 12)),
  );
  final m = Mallets(p, [0, 1, 2], bell, ring: 20);
  // Intro: the motif an octave up, "press start".
  m.play(mainTheme.motifAt(barRow(intro + 1), transpose: 12), 10);
  m.play(line('r:4 F#6:2 A6:2 B6:4 A6:4', barRow(intro + 2)), 9);
  m.play(line('E6:4 C#6:4 A5:8', barRow(intro + 3)), 8);
  // The middle: the chords broken upwards on the long notes.
  for (var b = secB; b < secA3; b++) {
    final c = chordAt(chords, barRow(b) + 8);
    final v = voice(c, 3, 74, 90, null, rootless: true);
    m.play([for (var k = 0; k < 3; k++) N(barRow(b) + 8 + k * 2, v[k], 2)], 8);
  }
  // Outro: the motif again, then the top of the last chord.
  m.play(mainTheme.motifAt(barRow(outro), transpose: 12), 10);
  m.play(line('A5:2 C#6:2 E6:2 F#6:2 A6:8', barRow(outro + 4)), 9);
  return p;
}

/// The SNES band: upright bass (0), flugelhorn (1), horns (2-3), flute
/// (4), vibes (5-7), all through the S-DSP echo except the bass.
Part bandPart() {
  final p = _part('band', 'snes');
  final bass = p.instrument(
    Instrument(
      name: 'Upright Bass',
      sample: uprightSample(),
      volume: sustain(15, 6),
    ),
  );
  final flugel = p.instrument(
    Instrument(
      name: 'Flugelhorn',
      sample: flugelSample(),
      volume: sustain(15, 12, attack: [9, 12, 14]),
      pitch: vibrato(delay: 22, depth: 3, scoop: 8),
    ),
  );
  final trumpet = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: sustain(14, 10, attack: [11, 13]),
      pitch: vibrato(delay: 20, depth: 3, scoop: 10),
    ),
  );
  final horn = p.instrument(
    Instrument(
      name: 'Horn Section',
      sample: trumpetSample(),
      volume: sustain(13, 8, attack: [10, 12]),
      pitch: vibrato(delay: 24, depth: 2, scoop: 6),
    ),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: sustain(15, 18, attack: [11, 13, 14]),
      pitch: vibrato(delay: 14, depth: 3),
    ),
  );
  final vibes = p.instrument(
    Instrument(
      name: 'Vibes',
      sample: vibesSample(),
      volume: tremolo([15, 15, 14, 13, 12, 12, 12, 13, 14, 15, 15, 15], 18),
    ),
  );

  // --- Bass ----------------------------------------------------------------
  final b = Bassist(p, 0, bass, chords);
  b.bars(secA, secA + 4, 'boom', vol: 13);
  for (var x = secA + 4; x < secA2; x++) {
    b.bar(x, 'boom');
  }
  for (var x = secA2; x < secB; x++) {
    b.bar(x, x.isEven ? 'boom' : 'walk');
  }
  b.bars(secB, secA3, 'walk');
  for (var x = secA3; x < brk; x++) {
    b.bar(x, x.isEven ? 'boom' : 'walk');
  }
  b.bars(brk, secA4, 'boom');
  for (var x = secA4; x < outro; x++) {
    b.bar(x, x.isEven ? 'boom' : 'walk');
  }
  b.bars(outro, outro + 4, 'boom', vol: 13);
  p.note(0, barRow(outro + 4), 38, 20, inst: bass, vol: 14);

  // --- Leads ---------------------------------------------------------------
  final scale = majorScale('D');
  void fl(int ch, List<N> l, int inst, int vol, {int up = 0}) => p.play(
    ch,
    [for (final n in l) n.shifted(semis: up)],
    inst: inst,
    vol: vol,
    gap: true,
  );

  final a1 = mainTheme.melodyAt(barRow(secA));
  fl(1, a1, flugel, 15);
  final a2 = mainTheme.melodyAt(barRow(secA2));
  fl(1, a2, flugel, 14);
  fl(4, a2, flute, 12, up: 12);
  final bTune = mainTheme.bridgeAt(barRow(secB));
  fl(1, bTune, trumpet, 15);
  soliUnder(p, [2, 3], bTune, chords, inst: horn, vol: 12);
  final a3 = mainTheme.melodyAt(barRow(secA3));
  fl(1, a3, flugel, 15);
  fl(2, thirdsUnder(a3, chords, scale), trumpet, 12);
  final a4 = mainTheme.melodyAt(barRow(secA4));
  fl(1, a4, flugel, 15);
  fl(4, a4, flute, 13, up: 12);
  soliUnder(p, [2, 3], a4, chords, inst: horn, vol: 11);
  // Outro: the motif once more and the 9th held on the last chord.
  fl(1, mainTheme.motifAt(barRow(outro + 2)), flugel, 13);
  fl(1, line('E5:14 r:2', barRow(outro + 4)), flugel, 13);

  // --- Vibes ---------------------------------------------------------------
  final m = Mallets(p, [5, 6, 7], vibes);
  m.play(line(_answers, barRow(secA)), 12);
  m.play(line(_answers, barRow(secA2)), 11);
  for (final start in [secB]) {
    for (final x in [0, 2, 4, 6]) {
      final c = chordAt(chords, barRow(start + x) + 8);
      final v = voice(c, 3, 72, 88, null, rootless: true);
      m.play([
        for (var k = 0; k < 3; k++) N(barRow(start + x) + 8 + k * 2, v[k], 2),
      ], 9);
    }
  }
  m.play(line(_answers, barRow(secA4)), 11);
  m.play(line('F#5:2 A5:2 C#6:2 E6:10', barRow(outro + 4)), 10);
  return p;
}

List<Part> parts() => [
  drumsPart(),
  chopsPart(),
  keysPart(),
  bellsPart(),
  bandPart(),
];

double _s(num bar) => bar * rowsPerBar * speed / timerHz;

List<Stem> get stems => [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -9,
    eq: (2, -1.5, 0),
    reverb: 0,
    highPass: 32,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.06,
    level: -12,
    eq: (0, 1.5, 1.5),
    reverb: 0.12,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.35,
    level: -21,
    eq: (-6, 0, 2.5),
    reverb: 0.04,
  ),
  const Stem(
    'perc',
    'drums',
    {3},
    pan: -0.25,
    level: -23,
    eq: (-4, 0, 1),
    reverb: 0.1,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.05,
    level: -15,
    eq: (-1, 0.5, 0),
    reverb: 0.07,
    lowPass: [
      (0, 420),
      (_s(1.5), 800),
      (_s(3.5), 3500),
      (_s(4), 20000),
      (_s(endBar - 3), 20000),
      (_s(endBar - 1), 1400),
      (_s(endBar), 500),
    ],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: 0.3,
    level: -16,
    eq: (-3, 1, 0),
    reverb: 0.1,
    echo: 0.08,
  ),
  const Stem('crackle', 'chops', {3}, level: -34, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'rhodes',
    'keys',
    {0, 1, 2, 3, 4, 5},
    pan: -0.25,
    level: -16,
    eq: (-2, 1, 0.5),
    reverb: 0.16,
    chorus: true,
    width: 0.6,
  ),
  const Stem(
    'bells',
    'bells',
    {0, 1, 2},
    pan: 0.4,
    level: -20,
    eq: (-6, 0, 1),
    reverb: 0.25,
    echo: 0.15,
  ),
  const Stem(
    'bass',
    'band',
    {0},
    level: -10,
    eq: (1.5, -1, -2),
    reverb: 0,
    highPass: 34,
  ),
  const Stem(
    'flugel',
    'band',
    {1},
    pan: 0.1,
    level: -12,
    eq: (-3, 1.5, 2),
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
    reverb: 0.2,
  ),
  const Stem(
    'flute',
    'band',
    {4},
    pan: 0.32,
    level: -16,
    eq: (-4, 0, 2),
    reverb: 0.2,
    echo: 0.12,
  ),
  const Stem(
    'vibes',
    'band',
    {5, 6, 7},
    pan: -0.38,
    level: -18,
    eq: (-4, 0, 1),
    reverb: 0.2,
    echo: 0.06,
  ),
];

final track = TrackDef(
  slug: '01_title_screen',
  title: title,
  number: trackNumber,
  key: 'D major',
  speed: speed,
  swing: swing,
  timerHz: timerHz,
  endBar: endBar,
  loopBar: secA,
  parts: parts,
  stems: stems,
  mixSettings: MixSettings(
    reverbSize: 0.5,
    reverbDamp: 0.6,
    echoMs: 60000 / bpm,
    echoFeedback: 0.28,
    echoDamp: 0.7,
    masterEq: (1.5, 1, 0.5),
    masterMidHz: 320,
    tapeDrive: 6,
    tapeTone: 11000,
  ),
  sections: const [
    ('Intro', intro, secA),
    ('A', secA, secA2),
    ('A2', secA2, secB),
    ('B', secB, secA3),
    ('A3', secA3, brk),
    ('Break', brk, secA4),
    ('A4', secA4, outro),
    ('Outro', outro, endBar),
  ],
);
