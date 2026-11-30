// Track 12, "Credits Roll": warm, nostalgic and a little bittersweet (the
// minor iv, Abm6, in the loop). E-flat major, 84 BPM (timer driver at
// 56 Hz, 10 frames a row) with 60 % swing (rows of 12 and 8 frames), 62
// bars:
//
//   bar  0 Intro    the record (Rhodes and strings, worn) and the crackle;
//                   the vibes remember the main theme's motif
//   bar  4 A        the credits tune on the flugelhorn over the loop
//                   (Ebmaj9 Cm9 Abmaj9 Abm6), the vibes answering
//   bar 12 A2       the flute an octave over it, the Rhodes comping
//   bar 20 Nod      Grassland Glide's hook (track 3) on its muted trumpet,
//                   a step down in E-flat (Fm9 Bb13 Ebmaj9 Cm9), the flute
//                   joining, the DJ in the gaps
//   bar 28 B        Abmaj9 Gm7 Fm9 ... Dbmaj9: horn soli, Rhodes, walking
//                   bass, the drums down to rimshots
//   bar 36 Theme    the main theme (track 1) a half step up, flugelhorn
//                   and flute in octaves with the horns under them
//   bar 44 A3       the credits tune with the trumpet a third under it
//   bar 52 Outro    the tune's first phrase on the vibes; the theme's
//                   motif called and answered as the beat thins; a last
//                   Ebmaj9 held, and the record winds down
//
// The order list loops back to A (bar 4).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart';
import 'kit_ext/mellow.dart';

const title = 'Credits Roll';
const trackNumber = 12;
const speed = 10, swing = 60;
const bpm = 84.0;
final timerHz = timerFor(bpm, speed);

const intro = 0, secA = 4, secA2 = 12, nod = 20, secB = 28, theme = 36;
const secA3 = 44, outro = 52, endBar = 62;

/// The main theme is in D; here it is a half step up, in E-flat.
const _up = 1;

const _loop = 'Ebmaj9 | Cm9 | Abmaj9 | Abm6';

/// Grassland Glide's loop, a step down (F major there).
const _nodLoop = 'Fm9 | Bb13 | Ebmaj9 | Cm9';
const _bChords =
    'Abmaj9 | Gm7 | Fm9 | Ebmaj9 | Dbmaj9 | Cm9 | Fm9 | Bb13sus Bb13';

final chords = [
  for (var b = intro; b < nod; b += 4) ...chordBars(_loop, b),
  ...chordBars(_nodLoop, nod),
  ...chordBars(_nodLoop, nod + 4),
  ...chordBars(_bChords, secB),
  ...mainTheme.chordsAt(theme, transpose: _up),
  ...chordBars(_loop, secA3),
  ...chordBars(_loop, secA3 + 4),
  ...chordBars(_loop, outro),
  ...chordBars('Abmaj9 | Gm7 Cm9 | Fm9 | Bb13sus Bb13', outro + 4),
  ...chordBars('Ebmaj9 | Ebmaj9', outro + 8),
];

bool _isLoop(int bar) => bar < secB || bar >= theme;

/// The credits tune: a rising call that sighs down on the minor iv.
const _tune =
    'r:2 Bb4:2 Eb5:2 F5:2 G5:6 F5:2 '
    'Eb5:4 D5:2 C5:2 Bb4:8 '
    'r:2 C5:2 Eb5:2 G5:2 Bb5:6 Ab5:2 '
    'F5:4 Eb5:4 B4:8 '
    'r:2 Bb4:2 Eb5:2 F5:2 G5:4 Bb5:2 C6:2 '
    'D6:6 C6:2 Bb5:4 G5:4 '
    'Ab5:3 G5:3 Eb5:2 C5:4 Eb5:4 '
    'F5:4 Eb5:4 Bb4:8';

const _answers =
    'r:16 r:8 Bb5:2 C6:2 D6:4 '
    'r:16 r:8 F5:2 Ab5:2 B5:4 '
    'r:16 r:16 r:16 r:8 Eb6:2 C6:2 Ab5:4';

/// Grassland Glide's hook as track 3 plays it (in F), and the vibes'
/// answers to it.
const _grasslandHook =
    'r:2 A4:2 C5:2 D5:4 F5:2 E5:2 D5:2 '
    'C5:3 A4:3 G4:2 r:8 '
    'r:2 A4:2 C5:2 D5:4 G5:2 F5:2 E5:2 '
    'F5:3 E5:3 C5:2 r:4 A4:2 C5:2 '
    'D5:4 F5:2 A5:6 G5:2 F5:2 '
    'E5:3 D5:1 C5:2 A4:2 Bb4:4 r:4 '
    'r:2 A4:2 C5:2 E5:4 G5:2 A5:2 C6:2 '
    'A5:6 G5:2 E5:2 D5:2 r:4';
const _grasslandAnswers =
    'r:16 r:8 E5:2 G5:2 Bb5:4 '
    'r:16 r:8 A5:2 C6:2 r:4 '
    'r:16 r:12 D6:2 E6:2 '
    'r:16 r:12 F5:2 A5:2';

const _bTune =
    'C6:6 Bb5:2 G5:4 Eb5:4 '
    'F5:4 D5:4 Bb4:4 D5:4 '
    'Ab5:6 G5:2 Eb5:4 C5:4 '
    'D5:8 r:2 Bb4:2 C5:2 D5:2 '
    'F5:4 Ab5:4 C6:4 Eb6:4 '
    'D6:6 C6:2 G5:4 Eb5:4 '
    'Ab5:3 G5:3 F5:2 Eb5:4 C5:4 '
    'Eb5:4 F5:4 D5:4 F5:4';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

/// Amiga drums: a deeper kick, a snare with a bigger room, the kit's
/// hats, rimshot and shaker.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final d = Drummer(
    p,
    kick: p.instrument(
      Instrument(
        name: 'Deep Kick',
        sample: kickOf(
          'Deep Kick',
          body: 49,
          drop: 120,
          dropTime: 0.032,
          decay: 0.24,
          click: 0.55,
          drive: 2.4,
          tone: 5000,
          len: 0.48,
          seed: 27,
        ),
      ),
    ),
    snare: p.instrument(
      Instrument(
        name: 'Room Snare',
        sample: snareOf(
          'Room Snare',
          tone: 172,
          crackHz: 1900,
          crack: 2.0,
          wireDecay: 0.09,
          tail: 0.22,
          tailDecay: 0.2,
          len: 0.46,
          seed: 29,
        ),
      ),
    ),
    rim: p.instrument(Instrument(name: 'Rimshot', sample: rimSample())),
    hat: p.instrument(Instrument(name: 'Hat', sample: hatSample())),
    ohat: p.instrument(
      Instrument(name: 'Open Hat', sample: hatSample(open: true)),
    ),
    perc: p.instrument(Instrument(name: 'Shaker', sample: shakerSample())),
  );

  void groove(int bar, {bool busy = false, bool fill = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    final turn = bar % 4 == 3;
    d.k(r0);
    if (!odd) {
      d.k(r0 + 10, 13);
      d.k(r0 + 13, 9);
    } else {
      d.k(r0 + 7, 11);
      d.k(r0 + 10, 14);
      // A pickup kick on the swung "a" of four (early enough to die away
      // before the downbeat: Paula cuts a ringing sample dead).
      if (turn && !fill) d.k(r0 + 13, 9);
    }
    d.s(r0 + 4);
    d.s(r0 + 12, fill ? 13 : 14, 2);
    if (busy) {
      d.hats16(r0, openEnd: turn);
      d.pc(r0 + 4, 7);
      d.pc(r0 + 12, 7);
    } else {
      d.hats8(r0, top: 10);
      if (turn) d.h(r0 + 14, 7, open: true);
      if (!odd) {
        d.g(r0 + 7, 4);
      } else {
        d.g(r0 + 2, 3);
        d.g(r0 + 9, 4);
        if (!fill) d.g(r0 + 15, 3);
      }
    }
    if (fill) {
      d.g(r0 + 13, 6);
      d.g(r0 + 14, 8);
      d.s(r0 + 15, 12);
    }
  }

  void breakdown(int bar) {
    final r0 = barRow(bar);
    d.k(r0, 13);
    d.k(r0 + 10, 12);
    d.r(r0 + 4, 11);
    d.r(r0 + 12, 11);
    for (var i = 0; i < 16; i += 4) {
      d.h(r0 + i, 6);
    }
    for (var i = 2; i < 16; i += 4) {
      d.pc(r0 + i, 6);
    }
  }

  for (var b = intro + 2; b < secA; b++) {
    final r0 = barRow(b);
    d.hats8(r0, top: 8);
    d.r(r0 + 4, 9);
    d.r(r0 + 12, 9);
  }
  d.k(barRow(secA - 1) + 14, 11);
  for (var b = secA; b < nod; b++) {
    groove(b, fill: b == secA2 - 1 || b == nod - 1);
  }
  for (var b = nod; b < secB; b++) {
    groove(b, busy: b >= nod + 4, fill: b == secB - 1);
  }
  for (var b = secB; b < theme - 1; b++) {
    breakdown(b);
  }
  // The snare comes back with a ghost-note roll into the theme.
  final r35 = barRow(theme - 1);
  d.k(r35);
  d.k(r35 + 10, 12);
  d.s(r35 + 4, 12);
  d.hats8(r35, top: 8);
  for (var i = 8; i < 16; i++) {
    d.g(r35 + i, 3 + i - 8);
  }
  d.s(r35 + 12, 13);
  for (var b = theme; b < secA3; b++) {
    groove(b, busy: true, fill: b == secA3 - 1);
  }
  for (var b = secA3; b < outro + 4; b++) {
    groove(b, fill: b == outro - 1);
  }
  for (var b = outro + 4; b < outro + 8; b++) {
    final r0 = barRow(b);
    d.k(r0, 13);
    d.k(r0 + 10, 11);
    d.hats8(r0, top: 7);
    d.r(r0 + 12, 9);
  }
  final last = barRow(outro + 8);
  d.k(last);
  d.s(last, 13);
  d.h(last, 9, open: true);
  return p;
}

/// The record on a second Amiga: warm Rhodes-and-strings chops, the DJ's
/// scratches of an E-flat stab, the crackle.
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
          colour: ChopColour.warm,
        ),
        pitch: w,
      ),
    );
  }
  final scratch = {
    for (final n in ['baby', 'chirp', 'transform', 'flare', 'tear'])
      n: p.instrument(
        Instrument(
          name: 'Scratch $n',
          sample: scratchOf(n, bpm: bpm, stab: const [63, 67, 70, 74]),
        ),
      ),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );
  p.put(3, 0, note: rootNote, inst: vinyl, vol: 12);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 12);

  for (final sp in chords) {
    final bar = sp.row ~/ rowsPerBar;
    if (!_isLoop(bar) || bar >= endBar - 1) continue;
    final s = chordName(sp.chord);
    const vol = 14;
    p.put(0, sp.row, note: roots[s], inst: chop[s], vol: vol);
    if (sp.len == 16) {
      p.put(0, sp.row + 8, note: roots[s], inst: chop[s], vol: vol - 1);
    }
    if (sp.len == 16 && bar % 4 == 3 && bar >= secA && bar < outro) {
      for (final (row, v) in [(12, vol - 3), (14, vol - 5)]) {
        p.put(1, sp.row + row, note: roots[s], inst: chop[s], vol: v, fx: 'A');
        p.put(1, sp.row + row + 1, fx: 'A', param: 0x0C);
      }
    }
  }
  final stop = barRow(endBar - 1);
  const slide = [1, 2, 3, 5, 8, 12, 16, 24, 32, 40];
  for (var i = 0; i < slide.length; i++) {
    p.put(
      0,
      stop + i,
      note: i == 0 ? roots['Ebmaj9'] : null,
      inst: i == 0 ? chop['Ebmaj9'] : null,
      vol: 14 - i,
      fx: '2',
      param: slide[i],
    );
  }
  p.put(0, stop + slide.length, note: noteCut);
  for (var i = 0; i < 8; i++) {
    p.put(3, stop + 8 + i, vol: 10 - i);
  }
  p.put(3, stop + 15, note: noteCut);

  void scr(int bar, int row, String name, [int vol = 13]) => p.put(
    2,
    barRow(bar) + row,
    note: rootNote,
    inst: scratch[name],
    vol: vol,
  );
  scr(intro + 3, 12, 'chirp', 11);
  scr(secA2 - 1, 8, 'baby', 11);
  // The nod: the DJ cuts in the hook's gaps, as on track 3.
  scr(nod + 1, 8, 'baby');
  scr(nod + 1, 12, 'flare');
  scr(nod + 3, 12, 'chirp');
  scr(nod + 5, 12, 'tear');
  scr(nod + 7, 12, 'chirp', 12);
  scr(secA3 + 1, 8, 'baby', 12);
  scr(secA3 + 3, 8, 'transform', 12);
  scr(secA3 + 7, 8, 'baby', 12);
  scr(secA3 + 7, 12, 'tear', 12);
  return p;
}

/// The YM2612's E-Piano as a Rhodes.
Part keysPart() {
  final p = _part('keys', 'fm');
  final rhodes = p.instrument(
    Instrument(
      name: 'Rhodes',
      patch: 'epiano',
      volume: tremolo([15, 15, 15, 14, 13, 12, 12, 12, 13, 14, 15, 15], 12),
      duty: env([8]),
    ),
  );
  final c = Comper(p, rhodes, chords);
  c.comp(
    secA2,
    nod,
    vol: 10,
    full: const [(0, 6, 0), (10, 4, -2)],
    half: const [(0, 6, 0)],
  );
  c.comp(secB, theme, vol: 12);
  c.pads(theme, secA3, vol: 10);
  c.comp(secA3, outro, vol: 11);
  c.pads(outro + 4, outro + 8, vol: 10);
  c.hit(barRow(outro + 8), 28, 12);
  return p;
}

/// The SNES band: upright bass (0), flugelhorn / trumpet (1), horns (2-3),
/// flute (4), vibes (5-7).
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
      volume: sustain(15, 14, attack: [9, 12, 14]),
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

  final b = Bassist(p, 0, bass, chords);
  b.bars(secA, secA + 4, 'boom', vol: 13);
  b.bars(secA + 4, secA2, 'boom');
  for (var x = secA2; x < nod; x++) {
    b.bar(x, x.isEven ? 'boom' : 'walk');
  }
  for (var x = nod; x < secB; x++) {
    b.bar(x, x < nod + 4 ? 'boom' : (x.isEven ? 'boom' : 'walk'));
  }
  b.bars(secB, theme, 'walk');
  for (var x = theme; x < secA3; x++) {
    b.bar(x, x.isEven ? 'boom' : 'walk');
  }
  b.bars(secA3, outro, 'boom');
  b.bars(outro, outro + 4, 'boom', vol: 13);
  b.bars(outro + 4, outro + 8, 'two', vol: 13);
  p.note(0, barRow(outro + 8), 39, 28, inst: bass, vol: 14);

  void play(int ch, List<N> l, int inst, int vol, {int up = 0}) => p.play(
    ch,
    [for (final n in l) n.shifted(semis: up)],
    inst: inst,
    vol: vol,
    gap: true,
  );

  final scale = majorScale('Eb');
  play(1, line(_tune, barRow(secA)), flugel, 15);
  final a2 = line(_tune, barRow(secA2));
  play(1, a2, flugel, 14);
  play(4, a2, flute, 11, up: 12);
  // The nod to Grassland Glide.
  final hook = line(_grasslandHook, barRow(nod), transpose: -2);
  play(1, hook, trumpet, 15);
  play(4, between(hook, nod + 4, secB), flute, 12);
  // The middle: horn soli.
  final bt = line(_bTune, barRow(secB));
  play(1, bt, flugel, 15);
  soliUnder(p, [2, 3], bt, chords, inst: horn, vol: 12);
  // The main theme, a half step up.
  final th = mainTheme.melodyAt(barRow(theme), transpose: _up);
  play(1, th, flugel, 15);
  play(4, th, flute, 13, up: 12);
  soliUnder(p, [2, 3], th, chords, inst: horn, vol: 11);
  // A3: the tune with the trumpet a third under.
  final a3 = line(_tune, barRow(secA3));
  play(1, a3, flugel, 15);
  play(2, thirdsUnder(a3, chords, scale), trumpet, 12);
  // Outro: the theme's motif called on the flugelhorn, answered by the
  // flute; the 9th held over the last chord.
  play(1, mainTheme.motifAt(barRow(outro + 4), transpose: _up), flugel, 13);
  play(
    4,
    mainTheme.motifAt(barRow(outro + 6), transpose: _up),
    flute,
    12,
    up: 12,
  );
  play(1, line('F5:24 r:4', barRow(outro + 8)), flugel, 12);

  final m = Mallets(p, [5, 6, 7], vibes);
  // The intro remembers the title screen.
  m.play(mainTheme.motifAt(barRow(intro + 1), transpose: _up), 10);
  m.play(line(_answers, barRow(secA)), 12);
  m.play(line(_answers, barRow(secA2)), 10);
  m.play(line(_grasslandAnswers, barRow(nod), transpose: -2), 12);
  for (final x in [0, 2, 4, 6]) {
    final c = chordAt(chords, barRow(secB + x) + 8);
    final v = voice(c, 3, 72, 88, null, rootless: true);
    m.play([
      for (var k = 0; k < 3; k++) N(barRow(secB + x) + 8 + k * 2, v[k], 2),
    ], 9);
  }
  m.play(line(_answers, barRow(secA3)), 11);
  m.play(between(line(_tune, barRow(outro)), outro, outro + 4), 11);
  m.play(line('G5:2 Bb5:2 D6:2 F6:20', barRow(outro + 8)), 10);
  return p;
}

List<Part> parts() => [drumsPart(), chopsPart(), keysPart(), bandPart()];

double _s(num bar) => bar * rowsPerBar * speed / timerHz;

List<Stem> get stems => [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -9,
    eq: (2, -1.5, 0),
    reverb: 0,
    highPass: 30,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.06,
    level: -12.5,
    eq: (0, 1, 1),
    reverb: 0.14,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.35,
    level: -22,
    eq: (-6, 0, 2),
    reverb: 0.05,
  ),
  const Stem(
    'perc',
    'drums',
    {3},
    pan: -0.2,
    level: -23,
    eq: (-4, 0, 1),
    reverb: 0.1,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.05,
    level: -15.5,
    eq: (-1, 0.5, -0.5),
    reverb: 0.08,
    lowPass: [
      (0, 420),
      (_s(1.5), 900),
      (_s(3.5), 3500),
      (_s(4), 20000),
      (_s(endBar - 2.5), 20000),
      (_s(endBar - 1), 1300),
      (_s(endBar), 450),
    ],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: 0.3,
    level: -16.5,
    eq: (-3, 1, 0),
    reverb: 0.1,
    echo: 0.08,
  ),
  const Stem('crackle', 'chops', {3}, level: -33, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'rhodes',
    'keys',
    {0, 1, 2, 3, 4, 5},
    pan: -0.25,
    level: -16,
    eq: (-2, 1, 0.5),
    reverb: 0.18,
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
    highPass: 34,
  ),
  const Stem(
    'lead',
    'band',
    {1},
    pan: 0.1,
    level: -12,
    eq: (-3, 1.5, 1.5),
    reverb: 0.17,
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
    level: -15.5,
    eq: (-4, 0, 0.5),
    reverb: 0.22,
    echo: 0.12,
  ),
  const Stem(
    'vibes',
    'band',
    {5, 6, 7},
    pan: -0.38,
    level: -18,
    eq: (-4, 0, 1),
    reverb: 0.22,
    echo: 0.08,
  ),
];

final track = TrackDef(
  slug: '12_credits_roll',
  title: title,
  number: trackNumber,
  key: 'E-flat major',
  speed: speed,
  swing: swing,
  timerHz: timerHz,
  endBar: endBar,
  loopBar: secA,
  parts: parts,
  stems: stems,
  mixSettings: MixSettings(
    reverbSize: 0.55,
    reverbDamp: 0.6,
    echoMs: 60000 / bpm,
    echoFeedback: 0.3,
    echoDamp: 0.7,
    masterEq: (1.5, 1, 0),
    masterMidHz: 320,
    tapeDrive: 4.5,
    tapeTone: 10500,
  ),
  sections: const [
    ('Intro', intro, secA),
    ('A', secA, secA2),
    ('A2', secA2, nod),
    ('Nod', nod, secB),
    ('B', secB, theme),
    ('Theme', theme, secA3),
    ('A3', secA3, outro),
    ('Outro', outro, endBar),
  ],
);
