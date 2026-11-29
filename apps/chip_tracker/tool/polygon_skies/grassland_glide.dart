// Track 3, "Grassland Glide": the first level, as laid-back jazz hop. F
// major, 90 BPM (timer driver at 60 Hz, 10 frames a row at 4 rows a beat)
// with 60 % swing (rows of 12 and 8 frames), 64 bars:
//
//   bar  0 Intro    a record needle-drops: crackle and the chopped Rhodes
//                   loop, low-passed and opening up; hats and rimshots,
//                   a chirp scratch, then drums and upright bass from bar 4
//                   while the vibes tease the hook
//   bar  8 A        the hook on the muted trumpet over the loop
//                   (Gm9 C13 Fmaj9 Dm9), vibes answering; flute joins in
//                   unison for the second eight
//   bar 24 B        the band: Rhodes comping, three-horn soli, walking bass
//   bar 32 Bridge   to E-flat minor: drums break down to rimshots, the flute
//                   takes a tune over Rhodes and vibes, D7b9 back to...
//   bar 40 A'       ...the loop and the hook, trumpet and flute in octaves,
//                   the DJ cutting in the gaps
//   bar 48 B'       the soli again, the flute an octave up
//   bar 56 Outro    the loop with the vibes on the hook, the beat thins
//                   out, a last Fmaj9 and the record winds down to a stop
//
// The order list loops back to A (bar 8), so the song loops like a level.
import 'dart:math' as math;

import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart';

const title = 'Grassland Glide';
const trackNumber = 3;

/// Driver: 60 Hz timer, 10 frames a row (90 BPM), 60 % swing.
const speed = 10, swing = 60;
const tempoBpm = 90.0;
const secondsPerBar = rowsPerBar * speed / 60;

// Sections (bars).
const intro = 0, secA = 8, secB = 24, bridge = 32, secA2 = 40, secB2 = 48;
const outro = 56, endBar = 64;
const totalRows = endBar * rowsPerBar;
const loopRow = secA * rowsPerBar;

const _loop = 'Gm9 | C13 | Fmaj9 | Dm9';
const _bChords =
    'Bbmaj9 | Am7 D7b9 | Gm9 | C13 C7#9 | Bbmaj9 | Am7 D7b9 | Gm11 | C13sus Bb13';
const _b2Chords =
    'Bbmaj9 | Am7 D7b9 | Gm9 | C13 C7#9 | Bbmaj9 | Am7 D7b9 | Gm11 | Am7 D7b9';
const _bridgeChords =
    'Ebm9 | Ab13 | Dbmaj9 | Bbm9 | Ebm9 | Ab13 | Am7b5 | D7b9';
const _outroChords = '$_loop | Gm9 | C13 | Fmaj9 | Fmaj9';

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  ...chordBars(_bridgeChords, bridge),
  for (var b = secA2; b < secB2; b += 4) ...chordBars(_loop, b),
  ...chordBars(_b2Chords, secB2),
  ...chordBars(_outroChords, outro),
];

bool _isLoop(int bar) =>
    bar < secB || (bar >= secA2 && bar < secB2) || bar >= outro;

// --- Melodies (lengths in rows = 16th notes) ------------------------------

/// The hook: two bars of call and answer, four times, climbing.
const _hook =
    'r:2 A4:2 C5:2 D5:4 F5:2 E5:2 D5:2 '
    'C5:3 A4:3 G4:2 r:8 '
    'r:2 A4:2 C5:2 D5:4 G5:2 F5:2 E5:2 '
    'F5:3 E5:3 C5:2 r:4 A4:2 C5:2 '
    'D5:4 F5:2 A5:6 G5:2 F5:2 '
    'E5:3 D5:1 C5:2 A4:2 Bb4:4 r:4 '
    'r:2 A4:2 C5:2 E5:4 G5:2 A5:2 C6:2 '
    'A5:6 G5:2 E5:2 D5:2 r:4';

/// Vibes answering in the hook's gaps.
const _answers =
    'r:16 r:8 E5:2 G5:2 Bb5:4 '
    'r:16 r:8 A5:2 C6:2 r:4 '
    'r:16 r:12 D6:2 E6:2 '
    'r:16 r:12 F5:2 A5:2';

/// B: the soli tune (the last bar differs in B and B').
const _bTune =
    'F5:6 E5:2 D5:4 C5:4 '
    'C5:4 E5:4 F#5:3 Eb5:3 C5:2 '
    'D5:8 r:2 Bb4:2 C5:2 D5:2 '
    'E5:4 A5:4 G5:3 Eb5:3 E5:2 '
    'F5:6 E5:2 D5:4 A5:4 '
    'G5:4 E5:4 F#5:3 A5:3 C6:2 '
    'Bb5:6 A5:2 F5:4 D5:4 ';
const _bEnd = 'C5:4 D5:4 D5:4 F5:4';
const _b2End = 'C5:4 D5:4 Eb5:4 F#5:4';

const _bridgeTune =
    'Bb5:6 Ab5:2 Gb5:4 F5:4 '
    'Eb5:8 r:4 C5:2 Eb5:2 '
    'F5:6 Eb5:2 C5:4 Ab4:4 '
    'Db5:8 C5:4 r:4 '
    'Gb5:6 F5:2 Db5:4 Bb4:4 '
    'C5:4 Eb5:4 F5:4 Gb5:4 '
    'G5:6 Eb5:2 C5:4 A4:4 '
    'A4:4 C5:4 Eb5:4 F#5:4';

// --- Instruments -----------------------------------------------------------

Envelope _env(List<int> v, {int loop = -1, int release = -1}) =>
    Envelope(v, loop, release);

/// Held at [hold], then a release tail down to zero over [tail] frames.
Envelope _sustain(int hold, int tail, {List<int> attack = const []}) {
  final rel = [for (var i = 1; i <= tail; i++) (hold * (1 - i / tail)).round()];
  final at = attack.length;
  return _env([...attack, hold, ...rel], loop: at, release: at);
}

/// A looped tremolo (a Rhodes suitcase, the vibes' motor): [cycle] while
/// held, then [tail] frames down to zero.
Envelope _tremolo(List<int> cycle, int tail) {
  final top = cycle.first;
  final rel = [for (var i = 1; i <= tail; i++) (top * (1 - i / tail)).round()];
  return _env([...cycle, ...rel], loop: 0, release: cycle.length - 1);
}

/// Delayed vibrato (in 1/16 semitones) after [delay] frames, with a scoop
/// of [scoop] sixteenths up into the note.
Envelope _vibrato({int delay = 16, int depth = 3, int scoop = 0}) {
  final head = [for (var s = scoop; s > 0; s = s * 2 ~/ 3) -s, 0];
  while (head.length < delay) {
    head.add(0);
  }
  final cycle = [
    0,
    for (var i = 1; i <= depth; i++) i,
    for (var i = depth - 1; i >= -depth; i--) i,
    for (var i = -depth + 1; i < 0; i++) i,
  ];
  return _env([...head, ...cycle], loop: head.length);
}

/// A record's wow: a slow pitch wobble, frame-stepped in 1/16 semitones.
Envelope _wow() => _env([
  for (var i = 0; i < 48; i++)
    (2 * math.sin(2 * math.pi * i / 48) +
            0.6 * math.sin(2 * math.pi * (i * 3 / 48 + 0.3)))
        .round(),
], loop: 0);

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

// --- Parts -----------------------------------------------------------------

/// Amiga Paula drums: kick, snare (and rimshots), hats, ghosts / shaker.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final kick = p.instrument(Instrument(name: 'Kick', sample: kickSample()));
  final snare = p.instrument(Instrument(name: 'Snare', sample: snareSample()));
  final rim = p.instrument(Instrument(name: 'Rimshot', sample: rimSample()));
  final hat = p.instrument(Instrument(name: 'Hat', sample: hatSample()));
  final ohat = p.instrument(
    Instrument(name: 'Open Hat', sample: hatSample(open: true)),
  );
  final shaker = p.instrument(
    Instrument(name: 'Shaker', sample: shakerSample()),
  );
  const a4 = rootNote;

  // Gxx delays a hit by a frame or two: the snare sits back, the hats
  // drag a little, as on a sampler played by hand.
  void hit(int ch, int row, int inst, int vol, {int late = 0, int note = a4}) {
    p.put(
      ch,
      row,
      note: note,
      inst: inst,
      vol: vol,
      fx: late > 0 ? 'G' : null,
      param: late > 0 ? late : null,
    );
  }

  void k(int row, [int vol = 15]) => hit(0, row, kick, vol);
  void s(int row, [int vol = 15]) => hit(1, row, snare, vol, late: 1);
  void r(int row, [int vol = 12]) => hit(1, row, rim, vol, late: 1);
  void h(int row, int vol, {bool open = false, int late = 0}) =>
      hit(2, row, open ? ohat : hat, vol, late: late);
  void g(int row, int vol) => hit(3, row, snare, vol, late: 2);
  void sh(int row, int vol) => hit(3, row, shaker, vol, late: 1);

  void hats8(int r0, {int top = 10, bool loose = true}) {
    for (var i = 0; i < 16; i += 2) {
      final off = i % 4 == 2;
      h(r0 + i, off ? top - 3 : top, late: loose && off && i == 6 ? 1 : 0);
    }
  }

  /// The boom bap groove; [busy] = 16th hats and a shaker for B.
  void groove(int bar, {bool busy = false, bool fill = false}) {
    final r0 = barRow(bar);
    final second = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!second) {
      k(r0 + 7, 11);
      k(r0 + 10, 14);
    } else {
      k(r0 + 3, 9);
      k(r0 + 10, 14);
      if (turn && !fill) k(r0 + 14, 10);
    }
    s(r0 + 4);
    s(r0 + 12, fill ? 13 : 14);
    if (busy) {
      for (var i = 0; i < 16; i++) {
        final v = i.isOdd ? 5 : (i % 4 == 2 ? 8 : 10);
        if (turn && i == 14) {
          h(r0 + i, 8, open: true);
        } else if (!(turn && i == 15)) {
          h(r0 + i, v, late: i.isOdd ? 1 : 0);
        }
      }
      sh(r0 + 4, 6);
      sh(r0 + 12, 6);
      g(r0 + 15, 4);
    } else {
      hats8(r0);
      if (second) h(r0 + 13, 5, late: 1);
      if (turn) {
        h(r0 + 14, 7, open: true);
      }
      // Ghost notes around the backbeat.
      if (!second) {
        g(r0 + 6, 4);
        g(r0 + 15, 3);
      } else {
        g(r0 + 2, 3);
        g(r0 + 7, 5);
        if (!fill) g(r0 + 14, 4);
      }
    }
    if (fill) {
      g(r0 + 13, 6);
      g(r0 + 14, 8);
      s(r0 + 15, 12);
    }
  }

  /// The bridge: kick, rimshots, soft hats and a shaker.
  void breakdown(int bar) {
    final r0 = barRow(bar);
    k(r0, 13);
    k(r0 + 10, 12);
    r(r0 + 4, 11);
    r(r0 + 12, 11);
    for (var i = 0; i < 16; i += 4) {
      h(r0 + i, 6);
    }
    for (var i = 2; i < 16; i += 4) {
      sh(r0 + i, 6);
    }
  }

  // Intro: nothing for two bars (the record alone), then hats and rims.
  for (var b = intro + 2; b < intro + 4; b++) {
    final r0 = barRow(b);
    hats8(r0, top: 8);
    r(r0 + 4, 9);
    r(r0 + 12, 9);
  }
  k(barRow(intro + 3) + 14, 11);
  for (var b = intro + 4; b < secA; b++) {
    groove(b, fill: b == secA - 1);
  }
  for (var b = secA; b < secB; b++) {
    groove(b, fill: b == secB - 1);
  }
  for (var b = secB; b < bridge; b++) {
    groove(b, busy: true, fill: b == bridge - 1);
  }
  for (var b = bridge; b < bridge + 7; b++) {
    breakdown(b);
  }
  // Bar 39: the snare comes back with a ghost-note roll.
  final r39 = barRow(bridge + 7);
  k(r39);
  k(r39 + 10, 12);
  s(r39 + 4, 12);
  hats8(r39, top: 8);
  for (var i = 8; i < 16; i++) {
    g(r39 + i, 3 + i - 8);
  }
  s(r39 + 12, 13);
  for (var b = secA2; b < secB2; b++) {
    groove(b, fill: b == secB2 - 1);
  }
  for (var b = secB2; b < outro; b++) {
    groove(b, busy: true, fill: b == outro - 1);
  }
  for (var b = outro; b < outro + 4; b++) {
    groove(b);
  }
  // The beat thins out: kick and hats, then the last hit.
  for (var b = outro + 4; b < outro + 6; b++) {
    final r0 = barRow(b);
    k(r0, 13);
    k(r0 + 10, 12);
    hats8(r0, top: 8);
    r(r0 + 12, 9);
  }
  final last = barRow(outro + 6);
  k(last);
  s(last, 14);
  h(last, 9, open: true);
  return p;
}

/// The record on a second Amiga: the chopped loop (four chops, one per
/// chord, pitched by note), the DJ's scratches and the vinyl crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = _wow();
  final chop = {
    'Gm9': p.instrument(
      Instrument(
        name: 'Chop Gm9',
        sample: chopSample('Chop Gm9', [55, 65, 69, 70, 74], 72, 55),
        pitch: wow,
      ),
    ),
    'C13': p.instrument(
      Instrument(
        name: 'Chop C13',
        sample: chopSample('Chop C13', [48, 58, 64, 69, 74], 76, 48),
        pitch: wow,
      ),
    ),
    'Fmaj9': p.instrument(
      Instrument(
        name: 'Chop Fmaj9',
        sample: chopSample('Chop Fmaj9', [53, 64, 67, 69, 72], 74, 53),
        pitch: wow,
      ),
    ),
    'Dm9': p.instrument(
      Instrument(
        name: 'Chop Dm9',
        sample: chopSample('Chop Dm9', [50, 60, 65, 69, 76], 77, 50),
        pitch: wow,
      ),
    ),
  };
  final roots = {'Gm9': 55, 'C13': 48, 'Fmaj9': 53, 'Dm9': 50};
  final scratch = {
    for (final n in ['baby', 'chirp', 'transform', 'flare', 'tear', 'stab'])
      n: p.instrument(Instrument(name: 'Scratch $n', sample: scratchSample(n))),
  };
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void chopBar(int bar, {int vol = 14, bool stutter = true}) {
    final r0 = barRow(bar);
    final c = chordAt(chords, r0).symbol;
    final inst = chop[c]!;
    p.put(0, r0, note: roots[c], inst: inst, vol: vol);
    p.put(0, r0 + 8, note: roots[c], inst: inst, vol: vol - 1);
    if (stutter && bar % 4 == 3) {
      // The last two 16ths of the phrase chopped on the other channel,
      // each choked by a quick volume fade (A0C) before the next.
      for (final (row, v) in [(12, vol - 3), (14, vol - 5)]) {
        p.put(1, r0 + row, note: roots[c], inst: inst, vol: v, fx: 'A');
        p.put(1, r0 + row + 1, fx: 'A', param: 0x0C);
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

  // Crackle from the needle drop (again where the song loops).
  p.put(3, 0, note: rootNote, inst: vinyl, vol: 12);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 12);

  for (var b = 0; b < endBar - 2; b++) {
    if (_isLoop(b)) chopBar(b, stutter: b >= intro + 4);
  }
  // The end: one more Fmaj9, and the record slows to a stop (a slide down
  // that speeds up, the volume falling with it).
  final stop = barRow(endBar - 1);
  p.put(0, barRow(endBar - 2), note: 53, inst: chop['Fmaj9'], vol: 14);
  const slide = [2, 4, 6, 10, 16, 24, 32, 40];
  for (var i = 0; i < slide.length; i++) {
    p.put(
      0,
      stop + i,
      note: i == 0 ? 53 : null,
      inst: i == 0 ? chop['Fmaj9'] : null,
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

  // Scratches: fills into the beat, then in the hook's gaps.
  scr(intro + 3, 12, 'chirp', 12);
  scr(intro + 7, 8, 'transform');
  scr(secA + 15, 12, 'chirp');
  scr(secB - 1, 8, 'baby');
  scr(secB - 1, 12, 'tear');
  scr(secA2 + 1, 8, 'baby');
  scr(secA2 + 1, 12, 'flare');
  scr(secA2 + 3, 8, 'stab');
  scr(secA2 + 5, 12, 'chirp');
  scr(secA2 + 7, 12, 'tear');
  scr(secB2 + 7, 8, 'transform', 12);
  scr(outro + 3, 8, 'baby', 12);
  scr(outro + 3, 12, 'chirp', 12);
  return p;
}

/// The YM2612's E-Piano as a Rhodes: rootless voicings, comping, two banks
/// of three channels so each chord rings over the last one's release.
Part keysPart() {
  final p = _part('keys', 'fm');
  final rhodes = p.instrument(
    Instrument(
      name: 'Rhodes',
      patch: 'epiano',
      volume: _tremolo([15, 15, 15, 14, 13, 12, 12, 12, 13, 14, 15, 15], 10),
      duty: _env([8]),
    ),
  );
  List<int>? prev;
  var bank = 0;
  void hit(int row, int len, int vol) {
    final c = chordAt(chords, row);
    final v = voice(c, 3, 55, 75, prev, rootless: true);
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
        hit(sp.row, 4, vol);
        hit(sp.row + 6, 2, vol - 2);
        hit(sp.row + 10, bar.isOdd ? 5 : 3, vol - 1);
      } else {
        hit(sp.row, 4, vol);
        hit(sp.row + 6, 2, vol - 2);
      }
    }
  }

  void pads(int from, int to, {int vol = 11}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      hit(sp.row, sp.len - 1, vol);
    }
  }

  comp(secB, bridge);
  pads(bridge, secA2);
  comp(secB2, outro, vol: 13);
  // The last chord, held as the record stops.
  hit(barRow(outro + 6), 24, 13);
  return p;
}

/// The SNES band: upright bass, the muted trumpet and two more horns,
/// flute, and vibes (three voices, ringing over each other), all through
/// the S-DSP echo except the bass.
Part bandPart() {
  final p = _part('band', 'snes');
  final bass = p.instrument(
    Instrument(
      name: 'Upright Bass',
      sample: uprightSample(),
      volume: _sustain(15, 6),
    ),
  );
  final trumpet = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: _sustain(14, 10, attack: [11, 13]),
      pitch: _vibrato(delay: 20, depth: 3, scoop: 10),
    ),
  );
  final horn = p.instrument(
    Instrument(
      name: 'Horn Section',
      sample: trumpetSample(),
      volume: _sustain(13, 8, attack: [10, 12]),
      pitch: _vibrato(delay: 24, depth: 2, scoop: 6),
    ),
  );
  final flute = p.instrument(
    Instrument(
      name: 'Flute',
      sample: fluteSample(),
      volume: _sustain(15, 18, attack: [11, 13, 14]),
      pitch: _vibrato(delay: 14, depth: 3),
    ),
  );
  final vibes = p.instrument(
    Instrument(
      name: 'Vibes',
      sample: vibesSample(),
      volume: _tremolo([15, 15, 14, 13, 12, 12, 12, 13, 14, 15, 15, 15], 18),
    ),
  );

  // --- Upright bass --------------------------------------------------------
  int low(int pc) => 31 + ((pc - 31) % 12 + 12) % 12; // G1..F#2

  int approach(int from, int toRoot) {
    var target = low(toRoot);
    if ((target + 12 - from).abs() < (target - from).abs()) target += 12;
    if (target == from) return from + 7;
    return target > from ? target - 1 : target + 1;
  }

  List<ChordSpan> spansIn(int bar) => [
    for (final c in chords)
      if (c.row >= barRow(bar) && c.row < barRow(bar + 1)) c,
  ];

  void bassBar(int bar, String style, {int vol = 14}) {
    for (final sp in spansIn(bar)) {
      final c = sp.chord;
      final r = low(c.bass);
      final third = r + (c.intervals.contains(3) ? 3 : 4);
      final fifth = r + (c.intervals.contains(6) ? 6 : 7);
      final next = chordAt(chords, sp.row + sp.len).bass;
      final a = approach(r, next);
      final List<(int, int, int, int)> hits = switch ((style, sp.len)) {
        // Round and syncopated with the kick.
        ('boom', 16) when bar.isEven => [
          (0, r, 6, vol),
          (7, r, 2, vol - 3),
          (10, r + 12, 3, vol - 1),
          (14, a, 2, vol - 2),
        ],
        ('boom', 16) => [
          (0, r, 3, vol),
          (3, r, 3, vol - 2),
          (6, fifth, 2, vol - 3),
          (10, r + 12, 2, vol - 1),
          (12, fifth, 2, vol - 2),
          (14, a, 2, vol - 2),
        ],
        // Walking quarters.
        ('walk', 16) => [
          (0, r, 4, vol),
          (4, third, 4, vol - 2),
          (8, fifth, 4, vol - 1),
          (12, a, 4, vol - 2),
        ],
        ('walk', _) || ('boom', _) => [(0, r, 4, vol), (4, a, 4, vol - 2)],
        // Long notes for the bridge.
        _ => [(0, r, 10, vol), (10, fifth, 4, vol - 2), (14, a, 2, vol - 3)],
      };
      for (final (off, n, len, v) in hits) {
        p.note(0, sp.row + off, n, len, inst: bass, vol: v, gap: true);
      }
    }
  }

  for (var b = intro + 4; b < secA; b++) {
    bassBar(b, 'boom', vol: 13);
  }
  for (var b = secA; b < secB; b++) {
    bassBar(b, b < secA + 8 ? 'boom' : (b.isEven ? 'boom' : 'walk'));
  }
  for (var b = secB; b < bridge; b++) {
    bassBar(b, 'walk');
  }
  for (var b = bridge; b < secA2; b++) {
    bassBar(b, b == secA2 - 1 ? 'walk' : 'long', vol: 13);
  }
  for (var b = secA2; b < secB2; b++) {
    bassBar(b, b.isEven ? 'boom' : 'walk');
  }
  for (var b = secB2; b < outro; b++) {
    bassBar(b, 'walk');
  }
  for (var b = outro; b < outro + 6; b++) {
    bassBar(b, 'boom', vol: 13);
  }
  p.note(0, barRow(outro + 6), 41, 20, inst: bass, vol: 14);

  // --- Horns and flute -----------------------------------------------------
  void lead(List<N> l, {int vol = 15}) =>
      p.play(1, l, inst: trumpet, vol: vol, gap: true);
  void fl(List<N> l, {int vol = 14, int up = 0}) => p.play(
    4,
    [for (final n in l) n.shifted(semis: up)],
    inst: flute,
    vol: vol,
    gap: true,
  );

  /// Three-horn soli: the tune on top, the next two chord tones under it.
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
                final c = chordAt(chords, n.row);
                final pcs = c.rootless(4).toSet();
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

  final hookA = line(_hook, barRow(secA));
  lead(hookA);
  final hookA2 = line(_hook, barRow(secA + 8));
  lead(hookA2);
  fl(hookA2, vol: 12);
  soli(line(_bTune + _bEnd, barRow(secB)));
  fl(line(_bridgeTune, barRow(bridge)), vol: 15);
  final hookC = line(_hook, barRow(secA2));
  lead(hookC);
  fl(hookC, vol: 12, up: 12);
  final b2 = line(_bTune + _b2End, barRow(secB2));
  soli(b2);
  fl(
    [
      for (final n in b2)
        if (n.row >= barRow(secB2 + 4)) n,
    ],
    vol: 11,
    up: 12,
  );
  // Outro: the hook's first two bars once more, then the 9th held on the
  // last chord.
  lead(
    line(
      'r:2 A4:2 C5:2 D5:4 F5:2 E5:2 D5:2 C5:3 A4:3 G4:2 r:8',
      barRow(outro + 4),
    ),
    vol: 13,
  );
  lead(line('G5:12 r:4', barRow(outro + 6)), vol: 13);

  // --- Vibes ---------------------------------------------------------------
  // Round robin over voices 6-8 so notes ring over each other (each keys
  // off one frame before it is used again).
  const rr = [5, 6, 7];
  var turn = 0;
  void bells(List<N> l, int vol, {int up = 0}) {
    final notes = [
      for (final n in l)
        if (n.note != null) n.shifted(semis: up),
    ];
    final chans = [for (var i = 0; i < notes.length; i++) rr[turn++ % 3]];
    for (var i = 0; i < notes.length; i++) {
      var until = notes[i].row + 24;
      for (var j = i + 1; j < notes.length; j++) {
        if (chans[j] == chans[i]) {
          until = notes[j].row;
          break;
        }
      }
      p.note(
        chans[i],
        notes[i].row,
        notes[i].note!,
        until - notes[i].row,
        inst: vibes,
        vol: vol,
        end: '=',
        gap: true,
      );
    }
  }

  // The tease in the intro: the hook's first half, an octave up.
  bells(
    [
      for (final n in line(_hook, barRow(intro + 4)))
        if (n.row < barRow(secA)) n,
    ],
    11,
    up: 12,
  );
  bells(line(_answers, barRow(secA)), 12);
  // Bridge: the chords broken upwards, two notes a beat.
  for (var b = bridge; b < secA2; b++) {
    final c = chordAt(chords, barRow(b));
    final v = voice(c, 4, 67, 86, null, rootless: true);
    bells([
      N(barRow(b) + 2, v[0], 2),
      N(barRow(b) + 4, v[1], 2),
      N(barRow(b) + 6, v[2], 2),
      N(barRow(b) + 10, v[3], 4),
    ], 9);
  }
  // B and B': a sparkle on the soli's long notes.
  for (final start in [secB, secB2]) {
    for (final b in [0, 2, 4, 6]) {
      final c = chordAt(chords, barRow(start + b) + 8);
      final v = voice(c, 3, 72, 88, null, rootless: true);
      bells([
        for (var k = 0; k < 3; k++) N(barRow(start + b) + 8 + k * 2, v[k], 2),
      ], 9);
    }
  }
  // Outro: the hook on the vibes, then the top of the last chord.
  bells(
    [
      for (final n in line(_hook, barRow(outro)))
        if (n.row < barRow(outro + 4)) n,
    ],
    11,
    up: 12,
  );
  bells(line('A5:2 C6:2 E6:2 G6:10', barRow(outro + 6)), 11);
  return p;
}

/// Every part of the track, in mixing order.
List<Part> parts() => [drumsPart(), chopsPart(), keysPart(), bandPart()];

double _s(num bar) => bar * secondsPerBar;

/// How each part's channels are recorded and mixed: pan, loudness while
/// playing (dBFS), EQ (low / mid / high dB), reverb and echo sends.
final List<Stem> stems = [
  // Drums: each Paula channel on its own (Paula hard-pans them L R R L).
  const Stem(
    'kick',
    'drums',
    {0},
    level: -9,
    eq: (2, -1.5, 0),
    reverb: 0.0,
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
    level: -22,
    eq: (-6, 0, 2.5),
    reverb: 0.04,
  ),
  const Stem(
    'ghosts',
    'drums',
    {3},
    pan: -0.2,
    level: -23,
    eq: (-4, 0, 1),
    reverb: 0.1,
  ),
  // The record: the loop (filter opening in the intro, closing at the
  // end), the scratches, the crackle.
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.05,
    level: -15,
    eq: (-1, 0.5, 0),
    reverb: 0.06,
    lowPass: [
      (0, 420),
      (_s(2), 900),
      (_s(3.5), 3500),
      (_s(4), 20000),
      (_s(endBar - 4), 20000),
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
    level: -15,
    eq: (-2, 1, 0.5),
    reverb: 0.16,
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
    'trumpet',
    'band',
    {1},
    pan: 0.12,
    level: -12,
    eq: (-4, 1, 0),
    reverb: 0.14,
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
    level: -15,
    eq: (-4, 0, 0.5),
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

/// A small warm room, a quarter-note echo, tape on the master.
const mixSettings = MixSettings(
  reverbSize: 0.45,
  reverbDamp: 0.65,
  echoMs: 60000 / tempoBpm,
  echoFeedback: 0.28,
  echoDamp: 0.7,
  masterEq: (1.5, 1, -0.5),
  masterMidHz: 320,
  tapeDrive: 6,
  tapeTone: 11000,
);

/// Bars of each section (for the level report).
const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B', secB, bridge),
  ('Bridge', bridge, secA2),
  ("A'", secA2, secB2),
  ("B'", secB2, outro),
  ('Outro', outro, endBar),
];
