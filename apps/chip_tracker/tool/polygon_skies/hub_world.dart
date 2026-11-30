// Track 2, "Hub World": the village everything starts from, a relaxed
// head-nod groove. B-flat major, 94 BPM (timer driver at 75.2 Hz, 12 frames
// a row) with a heavy 62 % swing (rows of 15 and 9 frames), 64 bars:
//
//   bar  0 Intro    the record (jazz guitar comping, vibes on top) over
//                   the crackle; tambourine and hats, then the beat
//   bar  4 A        the village tune on the flute over the loop
//                   (Bbmaj9 Gm9 Ebmaj9 Ab13), the vibes answering
//   bar 12 A2       the tune again; muted trumpet and trombone chat in
//                   its gaps, the AdLib organ underneath
//   bar 20 B        the conversation: trumpet asks, trombone answers,
//                   over Cm9 F13 Dm7 G7#9..., organ comping, walking bass
//   bar 28 A3       flute and trumpet in octaves, the DJ in the gaps
//   bar 36 Solo     the vibes take a chorus over the loop
//   bar 44 B2       the conversation again, the flute floating on top
//   bar 52 A4       the tune with the horns harmonised under it
//   bar 60 Outro    a last call and answer, Bbmaj9, the record stops
//
// The order list loops back to A (bar 4): a hub you can stand around in.
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart';
import 'kit_ext/mellow.dart';

const title = 'Hub World';
const trackNumber = 2;
const speed = 12, swing = 62;
const bpm = 94.0;
final timerHz = timerFor(bpm, speed);

const intro = 0, secA = 4, secA2 = 12, secB = 20, secA3 = 28, solo = 36;
const secB2 = 44, secA4 = 52, outro = 60, endBar = 64;

const _loop = 'Bbmaj9 | Gm9 | Ebmaj9 | Ab13';
const _bChords =
    'Cm9 | F13 | Dm7 | G7#9 | Cm9 | F13 | Ebmaj9 Ebm6 | F13sus F13';

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  for (var b = secA3; b < secB2; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB2),
  ...chordBars(_loop, secA4),
  ...chordBars(_loop, secA4 + 4),
  ...chordBars('Bbmaj9 | Gm9 | Ebmaj9 Ab13 | Bbmaj9', outro),
];

bool _isLoop(int bar) =>
    bar < secB || (bar >= secA3 && bar < secB2) || bar >= secA4;

/// The village tune: eight bars over the loop twice.
const _tune =
    'r:2 F5:2 D5:2 F5:2 G5:4 F5:2 D5:2 '
    'Bb5:3 A5:3 F5:2 G5:4 r:4 '
    'r:2 G5:2 Bb5:2 G5:2 F5:4 D5:2 Eb5:2 '
    'C5:3 Eb5:3 F5:2 Gb5:4 r:4 '
    'r:2 F5:2 D5:2 F5:2 G5:4 Bb5:2 C6:2 '
    'D6:3 C6:3 Bb5:2 A5:4 F5:4 '
    'G5:3 F5:3 Eb5:2 Bb4:2 C5:2 D5:4 '
    'C5:4 Bb4:2 Ab4:2 r:8';

/// The vibes answering the tune's gaps.
const _answers =
    'r:16 r:12 A5:2 D6:2 r:16 r:12 Eb6:2 C6:2 '
    'r:16 r:16 r:16 r:8 C6:2 Eb6:2 F6:2 Gb6:2';

/// B: trumpet calls (odd bars), trombone answers (even bars).
const _calls =
    'r:2 G5:2 Bb5:2 C6:2 Eb6:3 D6:3 Bb5:2 r:16 '
    'r:2 F5:2 A5:2 C6:4 A5:2 G5:2 E5:2 r:16 '
    'r:2 Eb5:2 G5:2 Bb5:2 D6:6 C6:2 r:16 '
    'G5:4 Bb5:4 Gb5:4 F5:2 Eb5:2 Bb4:4 C5:4 A4:4 r:4';
const _answersLow =
    'r:16 A3:3 C4:3 D4:2 Eb4:4 r:4 '
    'r:16 B3:3 D4:3 F4:2 Bb3:4 r:4 '
    'r:16 D4:3 C4:3 A3:2 F3:4 r:4 '
    'Eb4:4 G4:4 Eb4:4 Gb4:4 D4:4 Eb4:4 C4:4 r:4';

/// The flute floating over the second conversation.
const _float =
    'Eb6:16 Eb6:12 r:4 C6:16 D6:8 B5:8 '
    'Bb5:16 A5:12 r:4 G5:8 Gb5:8 C6:16';

/// The vibes' chorus.
const _solo =
    'r:2 D5:2 F5:2 A5:2 C6:4 A5:2 F5:2 '
    'G5:2 Bb5:2 D6:2 F6:2 D6:4 A5:4 '
    'Bb5:3 G5:3 D5:2 F5:4 G5:2 Bb5:2 '
    'C6:3 Bb5:1 Gb5:2 Eb5:2 F5:4 r:4 '
    'r:2 F5:1 G5:1 A5:2 C6:2 D6:4 C6:2 A5:2 '
    'Bb5:2 A5:2 G5:2 F5:2 D5:4 F5:2 A5:2 '
    'G5:2 Bb5:2 D6:2 Eb6:2 D6:3 Bb5:3 G5:2 '
    'F5:3 Eb5:3 C5:2 r:8';

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

/// Amiga drums: a tighter kit (a short kick, a snare with hand claps,
/// tight hats) and a tambourine.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final d = Drummer(
    p,
    kick: p.instrument(
      Instrument(
        name: 'Tight Kick',
        sample: kickOf(
          'Tight Kick',
          body: 58,
          drop: 160,
          dropTime: 0.02,
          decay: 0.14,
          click: 0.6,
          drive: 2.6,
          tone: 6500,
          len: 0.34,
          seed: 9,
        ),
      ),
    ),
    snare: p.instrument(
      Instrument(
        name: 'Clap Snare',
        sample: snareOf(
          'Clap Snare',
          tone: 200,
          crackHz: 2400,
          crack: 2.0,
          wires: 0.9,
          wireDecay: 0.06,
          tail: 0.08,
          clap: true,
          seed: 13,
        ),
      ),
    ),
    rim: p.instrument(
      Instrument(name: 'Rim', sample: rimOf('Rim', knock: 900)),
    ),
    hat: p.instrument(
      Instrument(
        name: 'Tight Hat',
        sample: hatOf('Tight Hat', decay: 0.022, len: 0.09, tone: 1.9, seed: 5),
      ),
    ),
    ohat: p.instrument(
      Instrument(
        name: 'Open Hat',
        sample: hatOf('Open Hat', decay: 0.13, len: 0.4, tone: 1.9, seed: 6),
      ),
    ),
    perc: p.instrument(
      Instrument(name: 'Tambourine', sample: tambourineSample()),
    ),
  );

  void groove(
    int bar, {
    bool busy = false,
    bool fill = false,
    bool tamb = false,
  }) {
    final r0 = barRow(bar);
    final odd = bar.isOdd;
    final turn = bar % 4 == 3;
    d.k(r0);
    if (!odd) {
      d.k(r0 + 3, 10);
      d.k(r0 + 10, 14);
    } else {
      d.k(r0 + 8, 12);
      d.k(r0 + 10, 13);
      if (turn && !fill) d.k(r0 + 15, 9);
    }
    d.s(r0 + 4);
    d.s(r0 + 12, fill ? 13 : 14);
    if (busy) {
      d.hats16(r0, top: 9, openEnd: turn);
      for (var i = 2; i < 16; i += 4) {
        d.pc(r0 + i, 7);
      }
    } else {
      d.hats8(r0, top: 10);
      d.h(r0 + 7, 5, late: 1);
      d.h(r0 + 15, 4, late: 1);
      if (turn) d.h(r0 + 14, 7, open: true);
      if (tamb) {
        d.pc(r0 + 4, 8);
        d.pc(r0 + 12, 8);
        d.pc(r0 + 14, 5);
      } else {
        d.g(r0 + 6, 4);
        if (odd) d.g(r0 + 9, 3);
      }
    }
    if (fill) {
      d.g(r0 + 13, 6);
      d.g(r0 + 14, 8);
      d.s(r0 + 15, 12);
    }
  }

  for (var b = intro + 2; b < secA; b++) {
    final r0 = barRow(b);
    d.hats8(r0, top: 8);
    d.pc(r0 + 4, 8);
    d.pc(r0 + 12, 8);
  }
  d.k(barRow(secA - 1) + 14, 11);
  for (var b = secA; b < secA2; b++) {
    groove(b, fill: b == secA2 - 1);
  }
  for (var b = secA2; b < secB; b++) {
    groove(b, tamb: true, fill: b == secB - 1);
  }
  for (var b = secB; b < secA3; b++) {
    groove(b, busy: true, fill: b == secA3 - 1);
  }
  for (var b = secA3; b < solo; b++) {
    groove(b, tamb: true, fill: b == solo - 1);
  }
  for (var b = solo; b < secB2; b++) {
    groove(b, busy: b >= solo + 4, tamb: true, fill: b == secB2 - 1);
  }
  for (var b = secB2; b < secA4; b++) {
    groove(b, busy: true, fill: b == secA4 - 1);
  }
  for (var b = secA4; b < outro; b++) {
    groove(b, tamb: true, fill: b == outro - 1);
  }
  for (var b = outro; b < outro + 3; b++) {
    final r0 = barRow(b);
    d.k(r0, 13);
    d.k(r0 + 10, 12);
    d.hats8(r0, top: 8);
    d.r(r0 + 4, 10);
    d.r(r0 + 12, 10);
    d.pc(r0 + 12, 6);
  }
  final last = barRow(outro + 3);
  d.k(last);
  d.s(last, 14);
  d.h(last, 9, open: true);
  return p;
}

/// The record on a second Amiga: jazz guitar chops, scratches of a
/// B-flat horn stab, the crackle.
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
    final (notes, answer) = chopVoicing(ch, lo: 46);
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
          colour: ChopColour.guitar,
        ),
        pitch: w,
      ),
    );
  }
  final scratch = {
    for (final n in ['baby', 'chirp', 'flare', 'tear', 'stab', 'drag'])
      n: p.instrument(
        Instrument(
          name: 'Scratch $n',
          sample: scratchOf(n, bpm: bpm, stab: const [58, 62, 65, 69]),
        ),
      ),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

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
    final s = chordName(sp.chord);
    const vol = 14;
    p.put(0, sp.row, note: roots[s], inst: chop[s], vol: vol);
    if (sp.len == 16) {
      p.put(0, sp.row + 8, note: roots[s], inst: chop[s], vol: vol - 1);
    }
    // At each phrase's turn the last beat is chopped up on the other
    // channel (each piece choked by a volume fade).
    if (sp.len == 16 && bar % 4 == 3 && bar >= secA) {
      for (final (row, v) in [(12, vol - 3), (13, vol - 6), (14, vol - 4)]) {
        p.put(1, sp.row + row, note: roots[s], inst: chop[s], vol: v, fx: 'A');
        p.put(1, sp.row + row + 1, fx: 'A', param: 0x0C);
      }
    }
  }
  final stop = barRow(endBar - 1);
  const slide = [2, 4, 6, 10, 16, 24, 32, 40];
  for (var i = 0; i < slide.length; i++) {
    p.put(
      0,
      stop + i,
      note: i == 0 ? roots['Bbmaj9'] : null,
      inst: i == 0 ? chop['Bbmaj9'] : null,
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

  scr(intro + 3, 12, 'chirp', 12);
  scr(secA + 7, 8, 'baby', 12);
  scr(secA + 7, 12, 'chirp', 12);
  scr(secA3 + 1, 12, 'stab');
  scr(secA3 + 3, 12, 'chirp');
  scr(secA3 + 5, 0, 'drag', 11);
  scr(secA3 + 7, 8, 'flare');
  scr(secA3 + 7, 12, 'tear');
  scr(solo + 3, 12, 'chirp', 11);
  scr(secA4 + 7, 8, 'baby', 12);
  scr(secA4 + 7, 12, 'stab', 12);
  return p;
}

/// The AdLib's organ (OPL2, two operators added), on two banks.
Part organPart() {
  final p = _part('organ', 'opl2');
  final organ = p.instrument(
    Instrument(
      name: 'Organ',
      patch: 'organ',
      // The driver fades each chord in and out over a few frames, in
      // total-level steps (the OPL2's organ attack is instant).
      volume: sustain(15, 16, attack: [1, 3, 6, 10, 13]),
      duty: env([6]),
    ),
  );
  final c = Comper(p, organ, chords, lo: 53, hi: 72);
  c.pads(secA2, secB, vol: 8);
  const stabs = [(2, 2, 0), (6, 3, -1), (10, 2, -1), (14, 2, -3)];
  const halfStabs = [(2, 2, 0), (6, 2, -2)];
  c.comp(secB, secA3, vol: 12, full: stabs, half: halfStabs);
  c.comp(solo, secB2, vol: 11, full: stabs, half: halfStabs);
  c.comp(secB2, secA4, vol: 12, full: stabs, half: halfStabs);
  c.pads(secA4, outro, vol: 9);
  c.hit(barRow(outro + 3), 20, 11);
  return p;
}

/// The SNES band: finger bass (0), muted trumpet (1), trombone (2), flute
/// (4), vibes (5-7).
Part bandPart() {
  final p = _part('band', 'snes');
  final bass = p.instrument(
    Instrument(
      name: 'Finger Bass',
      sample: fingerBassSample(),
      volume: sustain(15, 5),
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
  final trombone = p.instrument(
    Instrument(
      name: 'Trombone',
      sample: tromboneSample(),
      volume: sustain(15, 10, attack: [10, 13]),
      pitch: vibrato(delay: 22, depth: 2, scoop: 12),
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
  b.bars(secA, secA2, 'bounce', vol: 13);
  b.bars(secA2, secB, 'bounce');
  b.bars(secB, secA3, 'walk');
  for (var x = secA3; x < solo; x++) {
    b.bar(x, x.isEven ? 'bounce' : 'boom');
  }
  b.bars(solo, secB2, 'walk', vol: 13);
  b.bars(secB2, secA4, 'walk');
  b.bars(secA4, outro, 'bounce');
  b.bars(outro, outro + 3, 'two', vol: 13);
  p.note(0, barRow(outro + 3), 34, 20, inst: bass, vol: 14);

  void play(int ch, List<N> l, int inst, int vol, {int up = 0}) => p.play(
    ch,
    [for (final n in l) n.shifted(semis: up)],
    inst: inst,
    vol: vol,
    gap: true,
  );

  final scale = majorScale('Bb');
  play(4, line(_tune, barRow(secA)), flute, 15);
  play(4, line(_tune, barRow(secA2)), flute, 15);
  // The horns chat in the tune's gaps.
  play(1, line('D5:2 F5:2', barRow(secA2 + 1) + 12), trumpet, 13);
  play(2, line('Eb4:2 C4:2', barRow(secA2 + 3) + 12), trombone, 13);
  play(1, line('A5:2 C6:2', barRow(secA2 + 5) + 14), trumpet, 12);
  play(1, line('F5:2 Gb5:2', barRow(secA2 + 7) + 8), trumpet, 13);
  play(2, line('Eb4:2 C4:2', barRow(secA2 + 7) + 12), trombone, 13);
  play(1, line(_calls, barRow(secB)), trumpet, 15);
  play(2, line(_answersLow, barRow(secB)), trombone, 15);
  final a3 = line(_tune, barRow(secA3));
  play(4, a3, flute, 14);
  play(1, a3, trumpet, 13, up: -12);
  play(1, line(_calls, barRow(secB2)), trumpet, 15);
  play(2, line(_answersLow, barRow(secB2)), trombone, 15);
  play(4, line(_float, barRow(secB2)), flute, 11);
  final a4 = line(_tune, barRow(secA4));
  play(4, a4, flute, 15);
  soliUnder(p, [1], a4, chords, inst: trumpet, vol: 12);
  play(2, thirdsUnder(a4, chords, scale), trombone, 12, up: -12);
  // Outro: the tune's first bars, then the last call and answer.
  play(4, between(line(_tune, barRow(outro)), outro, outro + 2), flute, 13);
  play(1, line('r:2 F5:2 G5:2 Bb5:4 r:6', barRow(outro + 2)), trumpet, 13);
  play(2, line('r:12 Eb4:2 C4:2', barRow(outro + 2)), trombone, 13);
  play(4, line('D6:14 r:2', barRow(outro + 3)), flute, 12);
  play(2, line('F3:14 r:2', barRow(outro + 3)), trombone, 11);

  final m = Mallets(p, [5, 6, 7], vibes);
  m.play(line(_answers, barRow(secA)), 12);
  m.play(line(_answers, barRow(secA3)), 11);
  m.play(line(_solo, barRow(solo)), 13);
  m.play(line(_answers, barRow(secA4)), 11);
  m.play(line('A5:2 C6:2 D6:2 F6:10', barRow(outro + 3)), 10);
  return p;
}

List<Part> parts() => [drumsPart(), chopsPart(), organPart(), bandPart()];

double _s(num bar) => bar * rowsPerBar * speed / timerHz;

List<Stem> get stems => [
  const Stem(
    'kick',
    'drums',
    {0},
    level: -9,
    eq: (2, -1.5, 0.5),
    reverb: 0,
    highPass: 32,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: -0.05,
    level: -12,
    eq: (0, 1.5, 2),
    reverb: 0.1,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.35,
    level: -21,
    eq: (-6, 0, 2.5),
    reverb: 0.03,
  ),
  const Stem(
    'perc',
    'drums',
    {3},
    pan: -0.3,
    level: -22,
    eq: (-5, 0, 1.5),
    reverb: 0.08,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: 0.1,
    level: -15,
    eq: (-1, 1, 0.5),
    reverb: 0.06,
    lowPass: [
      (0, 500),
      (_s(1.5), 1000),
      (_s(3.5), 4000),
      (_s(4), 20000),
      (_s(endBar - 3), 20000),
      (_s(endBar - 1), 1500),
      (_s(endBar), 500),
    ],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: -0.3,
    level: -16,
    eq: (-3, 1, 0),
    reverb: 0.1,
    echo: 0.08,
  ),
  const Stem('crackle', 'chops', {3}, level: -35, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'organ',
    'organ',
    {0, 1, 2, 3, 4, 5},
    pan: -0.2,
    level: -17,
    eq: (-3, 0.5, -1),
    reverb: 0.14,
    chorus: true,
    width: 0.7,
  ),
  const Stem(
    'bass',
    'band',
    {0},
    level: -10,
    eq: (1, -0.5, -1.5),
    reverb: 0,
    highPass: 34,
  ),
  const Stem(
    'trumpet',
    'band',
    {1},
    pan: 0.3,
    level: -13,
    eq: (-4, 1, 0.5),
    reverb: 0.14,
    echo: 0.08,
  ),
  const Stem(
    'trombone',
    'band',
    {2},
    pan: -0.3,
    level: -14,
    eq: (-2, 1, 0.5),
    reverb: 0.16,
    echo: 0.06,
  ),
  const Stem(
    'flute',
    'band',
    {4},
    pan: 0.08,
    level: -13,
    eq: (-4, 0.5, 2),
    reverb: 0.18,
    echo: 0.1,
  ),
  const Stem(
    'vibes',
    'band',
    {5, 6, 7},
    pan: -0.42,
    level: -17,
    eq: (-4, 0, 1),
    reverb: 0.2,
    echo: 0.06,
  ),
];

final track = TrackDef(
  slug: '02_hub_world',
  title: title,
  number: trackNumber,
  key: 'B-flat major',
  speed: speed,
  swing: swing,
  timerHz: timerHz,
  endBar: endBar,
  loopBar: secA,
  parts: parts,
  stems: stems,
  mixSettings: MixSettings(
    reverbSize: 0.4,
    reverbDamp: 0.6,
    echoMs: 60000 / bpm * 0.75,
    echoFeedback: 0.25,
    echoDamp: 0.65,
    masterEq: (1.5, 0.5, 1),
    masterMidHz: 300,
    tapeDrive: 6,
    tapeTone: 12000,
  ),
  sections: const [
    ('Intro', intro, secA),
    ('A', secA, secA2),
    ('A2', secA2, secB),
    ('B', secB, secA3),
    ('A3', secA3, solo),
    ('Solo', solo, secB2),
    ('B2', secB2, secA4),
    ('A4', secA4, outro),
    ('Outro', outro, endBar),
  ],
);
