// Track 4, "Coral Cove": the water level, dreamy and slow. E major (with
// D and C borrowed from the minor side), 80 BPM (timer driver at 53.3 Hz,
// 10 frames a row) with a lazy 55 % swing (rows of 11 and 9 frames), 52
// bars:
//
//   bar  0 Intro    under water: the record (a rolled harp over a pad, the
//                   Rhodes answering) filtered dark and swaying, bubbles,
//                   a shaker; the filter opens a little as we dive in
//   bar  4 A        the tune on the vibes, the SNES echo on it, the
//                   Rhodes shimmering under FM bells, fretless bass, a
//                   soft kit (kick, rimshots, brushes)
//   bar 12 A2       the flute takes the tune, the vibes a third under it,
//                   harp arpeggios
//   bar 20 B        C#m9 F#13 Amaj9...: the flute's second tune over the
//                   Rhodes, strings, the brush snare
//   bar 28 Deep     the deepest part: the loop closed down to a murmur,
//                   kick and rim, harp and vibes rippling, the flute
//                   sinking line, bubbles
//   bar 36 A3       back up: the loop opens, the tune on vibes and flute
//   bar 44 Outro    the beat thins out, the tune's opening on the vibes,
//                   a last Emaj9 and the filter closes as we sink
//
// The order list loops back to A (bar 4).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart';
import 'kit_ext/mellow.dart';

const title = 'Coral Cove';
const trackNumber = 4;
const speed = 10, swing = 55;
const bpm = 80.0;
final timerHz = timerFor(bpm, speed);

const intro = 0, secA = 4, secA2 = 12, secB = 20, deep = 28, secA3 = 36;
const outro = 44, endBar = 52;

const _loop = 'Emaj9 | Dmaj9/E | Cmaj9 | B13sus';
const _bChords =
    'C#m9 | F#13 | Amaj9 | G#m7 C#7b9 | F#m9 | B13sus | Cmaj9 | B13sus';

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  for (var b = deep; b < outro + 4; b += 4) ...chordBars(_loop, b),
  ...chordBars('Emaj9 | Dmaj9/E | Emaj9 | Emaj9', outro + 4),
];

bool _isLoop(int bar) => bar < secB || bar >= deep;

const _tune =
    'r:2 B4:2 D#5:2 F#5:10 '
    'E5:3 F#5:3 A5:2 C#6:8 '
    'B5:3 G5:3 E5:2 D5:8 '
    'C#5:6 E5:2 F#5:8 '
    'r:2 B4:2 D#5:2 F#5:4 G#5:2 B5:4 '
    'C#6:3 A5:3 F#5:2 E5:8 '
    'D5:2 E5:2 G5:4 B5:4 D6:4 '
    'C#6:6 B5:2 A5:4 F#5:4';

const _bTune =
    'E5:6 D#5:2 B4:4 G#4:4 '
    'A#4:4 C#5:4 D#5:4 E5:4 '
    'C#5:6 B4:2 E5:4 G#5:4 '
    'F#5:4 D#5:4 F5:4 D5:4 '
    'C#5:6 E5:2 G#5:4 A5:4 '
    'G#5:6 F#5:2 E5:4 C#5:4 '
    'B4:4 E5:4 G5:4 D5:4 '
    'E5:8 F#5:8';

/// The flute sinking through the deep.
const _sink =
    'r:16 A5:16 G5:16 F#5:16 '
    'G#5:16 F#5:16 E5:16 F#5:14 r:2';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

/// Amiga drums: a soft kit (a round kick, a brush snare, soft rimshots,
/// hats, a brush swish on the open-hat slot) and the shaker.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final d = Drummer(
    p,
    kick: p.instrument(
      Instrument(
        name: 'Soft Kick',
        sample: kickOf(
          'Soft Kick',
          body: 47,
          drop: 70,
          dropTime: 0.035,
          decay: 0.26,
          click: 0.12,
          drive: 1.5,
          tone: 2200,
          len: 0.5,
          seed: 21,
        ),
      ),
    ),
    snare: p.instrument(
      Instrument(
        name: 'Brush Snare',
        sample: snareOf(
          'Brush Snare',
          brush: true,
          tone: 190,
          tail: 0.15,
          tailDecay: 0.14,
          drive: 1.1,
          seed: 17,
        ),
      ),
    ),
    rim: p.instrument(
      Instrument(
        name: 'Soft Rim',
        sample: rimOf('Soft Rim', knock: 760, click: 2200),
      ),
    ),
    hat: p.instrument(
      Instrument(
        name: 'Soft Hat',
        sample: hatOf(
          'Soft Hat',
          decay: 0.03,
          len: 0.12,
          tone: 1.5,
          cut: 7000,
          seed: 8,
        ),
      ),
    ),
    ohat: p.instrument(
      Instrument(name: 'Brush Swish', sample: brushSwishSample()),
    ),
    perc: p.instrument(Instrument(name: 'Shaker', sample: shakerSample())),
  );

  void groove(int bar, {bool brush = false, bool snare = false}) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    d.k(r0, 14);
    if (odd) {
      d.k(r0 + 7, 9);
      d.k(r0 + 11, 12);
    } else {
      d.k(r0 + 10, 12);
    }
    d.r(r0 + 4, 11);
    if (snare) {
      d.s(r0 + 12, 13, 2);
    } else {
      d.r(r0 + 12, 11);
    }
    d.hats8(r0, top: 8);
    for (var i = 2; i < 16; i += 4) {
      d.pc(r0 + i, 6);
    }
    if (brush && odd) d.h(r0 + 13, 8, open: true);
    if (bar % 4 == 3) {
      d.g(r0 + 14, 4);
      d.g(r0 + 15, 6);
    }
  }

  for (var b = intro + 2; b < secA; b++) {
    final r0 = barRow(b);
    for (var i = 2; i < 16; i += 4) {
      d.pc(r0 + i, 5);
    }
    d.r(r0 + 12, 8);
  }
  for (var b = secA; b < secA2; b++) {
    groove(b);
  }
  for (var b = secA2; b < secB; b++) {
    groove(b, brush: true);
  }
  for (var b = secB; b < deep; b++) {
    groove(b, brush: true, snare: true);
  }
  for (var b = deep; b < secA3; b++) {
    final r0 = barRow(b);
    d.k(r0, 11);
    if (b >= deep + 4) {
      d.k(r0 + 10, 9);
      d.r(r0 + 12, 8);
    }
    for (var i = 2; i < 16; i += 4) {
      d.pc(r0 + i, 4);
    }
  }
  for (var b = secA3; b < outro + 4; b++) {
    groove(b, brush: true, snare: b >= secA3 + 4 && b < outro);
  }
  for (var b = outro + 4; b < outro + 6; b++) {
    final r0 = barRow(b);
    d.k(r0, 11);
    for (var i = 2; i < 16; i += 4) {
      d.pc(r0 + i, 4);
    }
  }
  final last = barRow(outro + 6);
  d.k(last, 12);
  d.h(last, 8, open: true);
  return p;
}

/// The record under water on a second Amiga: harp chops (dark and
/// swaying, with a deep wow), bubbles, the crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final w = wow(depth: 3, frames: 64);
  final symbols = {
    for (final c in chords)
      if (_isLoop(c.row ~/ rowsPerBar)) chordName(c.chord): c.chord,
  };
  final chop = <String, int>{};
  final roots = <String, int>{};
  for (final MapEntry(key: s, value: ch) in symbols.entries) {
    final (notes, answer) = chopVoicing(ch, lo: 47);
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
          colour: ChopColour.harp,
        ),
        pitch: w,
      ),
    );
  }
  final bubble = p.instrument(
    Instrument(name: 'Bubble', sample: bubbleSample()),
  );
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );
  p.put(3, 0, note: rootNote, inst: vinyl, vol: 11);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 11);

  for (final sp in chords) {
    final bar = sp.row ~/ rowsPerBar;
    if (!_isLoop(bar) || bar >= endBar - 1) continue;
    final s = chordName(sp.chord);
    p.put(0, sp.row, note: roots[s], inst: chop[s], vol: 14);
    if (sp.len == 16) {
      p.put(0, sp.row + 8, note: roots[s], inst: chop[s], vol: 12);
    }
  }
  // The last Emaj9 sinks (slides down slowly as the filter closes).
  final stop = barRow(endBar - 1);
  for (var i = 0; i < 12; i++) {
    p.put(
      0,
      stop + i,
      note: i == 0 ? roots['Emaj9'] : null,
      inst: i == 0 ? chop['Emaj9'] : null,
      vol: 13 - i,
      fx: '2',
      param: 1 + i,
    );
  }
  p.put(0, stop + 12, note: noteCut);
  for (var i = 0; i < 8; i++) {
    p.put(3, stop + 8 + i, vol: 9 - i);
  }
  p.put(3, stop + 15, note: noteCut);

  // Bubbles: little rising clusters (a fixed pattern of rows and pitches).
  const cluster = [(0, 0, 9), (2, 5, 7), (3, 9, 6), (6, 3, 8), (7, 12, 5)];
  void bubbles(int bar, int row, int base) {
    for (final (dr, semis, v) in cluster) {
      p.put(
        2,
        barRow(bar) + row + dr,
        note: base + semis,
        inst: bubble,
        vol: v,
      );
    }
  }

  bubbles(intro, 4, 60);
  bubbles(intro + 1, 10, 64);
  bubbles(intro + 3, 2, 62);
  bubbles(secA + 3, 8, 64);
  bubbles(secA2 + 7, 6, 62);
  bubbles(deep, 6, 57);
  bubbles(deep + 2, 2, 60);
  bubbles(deep + 3, 10, 64);
  bubbles(deep + 5, 6, 59);
  bubbles(deep + 7, 2, 62);
  bubbles(outro + 2, 6, 60);
  bubbles(outro + 5, 4, 57);
  bubbles(endBar - 1, 2, 55);
  return p;
}

/// The YM2612: Rhodes shimmering (one bank of three channels) and FM bells
/// (the other three).
Part keysPart() {
  final p = _part('keys', 'fm');
  final rhodes = p.instrument(
    Instrument(
      name: 'Rhodes',
      patch: 'epiano',
      // A slower, deeper suitcase tremolo than on dry land.
      volume: tremolo([
        15,
        15,
        15,
        14,
        13,
        12,
        11,
        11,
        11,
        11,
        12,
        13,
        14,
        15,
        15,
        15,
      ], 14),
      duty: env([7]),
    ),
  );
  final bell = p.instrument(
    Instrument(name: 'FM Bell', patch: 'bell', volume: sustain(14, 16)),
  );
  final c = Comper(
    p,
    rhodes,
    chords,
    banks: const [
      [0, 1, 2],
    ],
    lo: 56,
    hi: 76,
  );
  c.pads(secA, secA2, vol: 9);
  c.pads(secA2, secB, vol: 9);
  c.comp(
    secB,
    deep,
    vol: 12,
    full: const [(0, 7, 0), (8, 6, -2)],
    half: const [(0, 6, 0)],
  );
  c.pads(secA3, outro + 4, vol: 9);
  c.hit(barRow(outro + 6), 16, 11);

  final m = Mallets(p, [3, 4, 5], bell, ring: 16);
  void shimmer(int from, int to, int vol) {
    for (var b = from; b < to; b++) {
      final ch = chordAt(chords, barRow(b) + 8);
      final v = voice(ch, 3, 76, 91, null, rootless: true);
      m.play([
        N(barRow(b) + 6, v[0], 2),
        N(barRow(b) + 8, v[1], 2),
        N(barRow(b) + 10, v[2], 4),
      ], vol);
    }
  }

  shimmer(secA, secA2, 9);
  shimmer(deep, secA3, 8);
  shimmer(secA3, outro, 8);
  return p;
}

/// The SNES band: fretless bass (0), flute (1), harp (2-3), strings (4),
/// vibes (5-7); everything but the bass through the S-DSP echo.
Part bandPart() {
  final p = _part('band', 'snes');
  final bass = p.instrument(
    Instrument(
      name: 'Fretless Bass',
      sample: fretlessSample(),
      volume: sustain(15, 8),
      pitch: vibrato(delay: 24, depth: 2, scoop: 6),
    ),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: sustain(15, 22, attack: [9, 11, 13, 14]),
      pitch: vibrato(delay: 16, depth: 3),
    ),
  );
  final harp = p.instrument(
    Instrument(name: 'Harp', sample: harpSample(), volume: sustain(15, 14)),
  );
  final strings = p.instrument(
    Instrument(
      name: 'Strings',
      sample: stringsSample(),
      volume: sustain(14, 24, attack: [4, 6, 8, 10, 11, 12, 13]),
      pitch: vibrato(delay: 20, depth: 2),
    ),
  );
  final vibes = p.instrument(
    Instrument(
      name: 'Vibes',
      sample: vibesSample(),
      // The motor slowed down: a wide, slow wobble.
      volume: tremolo([
        15,
        15,
        14,
        13,
        12,
        11,
        10,
        10,
        10,
        11,
        12,
        13,
        14,
        15,
        15,
        15,
      ], 22),
    ),
  );

  final b = Bassist(p, 0, bass, chords, base: 33);
  b.bars(secA, secA2, 'float', vol: 13);
  b.bars(secA2, secB, 'float');
  b.bars(secB, deep, 'two');
  b.bars(deep, secA3, 'long', vol: 12);
  b.bars(secA3, outro + 4, 'float');
  b.bars(outro + 4, outro + 6, 'float', vol: 12);
  p.note(0, barRow(outro + 6), 40, 16, inst: bass, vol: 13);

  final scale = majorScale('E');
  final vib = Mallets(p, [5, 6, 7], vibes, ring: 32);
  final harps = Mallets(p, [2, 3], harp, ring: 16);

  // A: the tune on the vibes.
  vib.play(line(_tune, barRow(secA)), 13);
  // A2: the flute, the vibes a third under, harp arpeggios.
  final a2 = line(_tune, barRow(secA2));
  p.play(1, a2, inst: flute, vol: 14, gap: true);
  vib.play(thirdsUnder(a2, chords, scale), 10);
  void arps(int from, int to, int vol) {
    for (var x = from; x < to; x++) {
      final c = chordAt(chords, barRow(x));
      final v = voice(c, 4, 59, 79, null, rootless: true);
      harps.play([
        for (var k = 0; k < 4; k++) N(barRow(x) + k * 2, v[k], 2),
        N(barRow(x) + 8, v[3] + 12 - (v[3] + 12 > 88 ? 12 : 0), 4),
        N(barRow(x) + 12, v[1] + 12, 4),
      ], vol);
    }
  }

  arps(secA2, secB, 10);
  // B: the flute's tune, strings on the guide tones.
  p.play(1, line(_bTune, barRow(secB)), inst: flute, vol: 15, gap: true);
  // A2's last note runs into B's first: key it off a frame early.
  p.put(1, barRow(secB) - 1, fx: 'S', param: p.framesOf(barRow(secB) - 1) - 1);
  List<int>? prev;
  void pads(int from, int to, int vol) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      final v = voice(sp.chord, 1, 62, 74, prev, rootless: true);
      prev = v;
      p.note(4, sp.row, v[0], sp.len, inst: strings, vol: vol, gap: true);
    }
  }

  pads(secB, deep, 11);
  // The deep: harp and vibes rippling, the flute sinking.
  arps(deep, secA3, 9);
  for (var x = deep; x < secA3; x++) {
    final c = chordAt(chords, barRow(x));
    final v = voice(c, 3, 72, 86, null, rootless: true);
    vib.play([
      N(barRow(x) + 2, v[0], 2),
      N(barRow(x) + 6, v[1], 2),
      N(barRow(x) + 10, v[2], 6),
    ], 9);
  }
  p.play(1, line(_sink, barRow(deep)), inst: flute, vol: 12, gap: true);
  pads(deep + 4, secA3, 8);
  // A3: vibes and flute together.
  final a3 = line(_tune, barRow(secA3));
  vib.play(a3, 13);
  p.play(1, a3, inst: flute, vol: 11, gap: true);
  arps(secA3 + 4, outro, 9);
  pads(secA3, outro, 8);
  // Outro: the opening of the tune on the vibes, the last chord's top.
  vib.play(between(line(_tune, barRow(outro)), outro, outro + 4), 12);
  vib.play(line('B5:4 D#6:4 F#6:8', barRow(outro + 6)), 10);
  p.play(1, line('G#5:16', barRow(outro + 6)), inst: flute, vol: 10, gap: true);
  return p;
}

List<Part> parts() => [drumsPart(), chopsPart(), keysPart(), bandPart()];

double _s(num bar) => bar * rowsPerBar * speed / timerHz;

List<Stem> get stems => [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -10,
    eq: (2.5, -1.5, -1),
    reverb: 0,
    highPass: 30,
  ),
  const Stem(
    'rims',
    'drums',
    {1},
    pan: 0.1,
    level: -15,
    eq: (-1, 1, 0.5),
    reverb: 0.18,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.35,
    level: -23,
    eq: (-6, 0, 2),
    reverb: 0.1,
  ),
  const Stem(
    'shaker',
    'drums',
    {3},
    pan: -0.3,
    level: -24,
    eq: (-5, 0, 0.5),
    reverb: 0.12,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.05,
    level: -15,
    eq: (0, 0.5, 0),
    reverb: 0.15,
    echo: 0.08,
    lowPass: [
      (0, 300),
      (_s(3), 900),
      (_s(4), 2400),
      (_s(deep - 0.5), 2400),
      (_s(deep + 0.5), 480),
      (_s(secA3 - 1), 480),
      (_s(secA3), 4500),
      (_s(outro + 3), 4500),
      (_s(endBar - 1), 700),
      (_s(endBar), 280),
    ],
  ),
  const Stem(
    'bubbles',
    'chops',
    {2},
    pan: 0.35,
    level: -22,
    eq: (-4, 0, -1),
    reverb: 0.3,
    echo: 0.2,
  ),
  const Stem('crackle', 'chops', {3}, level: -36, eq: (-6, 0, -3), reverb: 0),
  const Stem(
    'rhodes',
    'keys',
    {0, 1, 2},
    pan: -0.25,
    level: -16,
    eq: (-2, 1, 0.5),
    reverb: 0.25,
    chorus: true,
    width: 0.8,
  ),
  const Stem(
    'bells',
    'keys',
    {3, 4, 5},
    pan: 0.35,
    level: -21,
    eq: (-6, 0, 1),
    reverb: 0.3,
    echo: 0.2,
  ),
  const Stem(
    'bass',
    'band',
    {0},
    level: -10.5,
    eq: (1.5, -1, -2),
    reverb: 0.02,
    highPass: 32,
  ),
  const Stem(
    'flute',
    'band',
    {1},
    pan: 0.2,
    level: -14,
    eq: (-4, 0, 0.5),
    reverb: 0.25,
    echo: 0.18,
  ),
  const Stem(
    'harp',
    'band',
    {2, 3},
    pan: 0.4,
    level: -19,
    eq: (-4, 0, 0.5),
    reverb: 0.25,
    echo: 0.2,
  ),
  const Stem(
    'strings',
    'band',
    {4},
    pan: -0.15,
    level: -19,
    eq: (-4, 0, -1),
    reverb: 0.3,
    chorus: true,
    width: 0.8,
  ),
  const Stem(
    'vibes',
    'band',
    {5, 6, 7},
    pan: -0.1,
    level: -14.5,
    eq: (-4, 0.5, 2),
    reverb: 0.25,
    echo: 0.25,
  ),
];

final track = TrackDef(
  slug: '04_coral_cove',
  title: title,
  number: trackNumber,
  key: 'E major',
  speed: speed,
  swing: swing,
  timerHz: timerHz,
  endBar: endBar,
  loopBar: secA,
  parts: parts,
  stems: stems,
  mixSettings: MixSettings(
    reverbSize: 0.72,
    reverbDamp: 0.5,
    echoMs: 60000 / bpm * 0.75,
    echoFeedback: 0.4,
    echoDamp: 0.6,
    masterEq: (1, 0.5, 1),
    masterMidHz: 300,
    tapeDrive: 5,
    tapeTone: 10000,
  ),
  sections: const [
    ('Intro', intro, secA),
    ('A', secA, secA2),
    ('A2', secA2, secB),
    ('B', secB, deep),
    ('Deep', deep, secA3),
    ('A3', secA3, outro),
    ('Outro', outro, endBar),
  ],
);
