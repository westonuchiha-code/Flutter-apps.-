// Track 7, "Haunted Hollow": the ghost-house level, as spooky jazz with a
// grin. C minor, 84 BPM (timer driver at 56 Hz, 10 frames a row) with a
// lazy 62 % swing, 62 bars:
//
//   bar  0 Intro    a door creaks, the record needle-drops: our old upright
//                   piano and organ loop (Cm6 Ab7 Fm9 G7b9), warped and
//                   low-passed, opening up; a SID ghost glides "woo-ooo",
//                   ring-modulated bells; the dark kit and the walking
//                   upright bass from bar 4
//   bar  8 A        the hook on the SID theremin (portamento glides, a wide
//                   vibrato), eerie vibes answering; for the second eight
//                   the muted trumpet takes the hook and the theremin floats
//                   a counter-line an octave up
//   bar 24 B        the band swings: walking bass, the trumpet's tune over
//                   Fm9 Bb13 Ebmaj7 Abmaj7, the OPL2 organ comping, vibes
//   bar 32 Bridge   the haunted room: kick, rimshots and knocks only; the
//                   theremin's long gliding tune over sustained organ, ring
//                   bells on the changes, reversed record chops swelling
//                   into the bars ("rewinding ghosts")
//   bar 40 A'       the hook again, theremin and trumpet in octaves, the DJ
//                   cutting in the gaps; then trumpet hook and theremin
//                   counter-line once more
//   bar 56 Outro    the loop thins, the hook's first phrase, the ghost
//                   glides away, the door creaks and the record drags to a
//                   stop
//
// The order list loops back to A (bar 8).
import 'package:chip_tracker/src/model/song.dart';

import 'kit/mix.dart';
import 'kit/notation.dart';
import 'kit/samples.dart'
    show crackleSample, rootNote, trumpetSample, uprightSample, vibesSample;
import 'kit_ext/mid.dart';

const title = 'Haunted Hollow';
const trackNumber = 7;

const speed = 10, swing = 62;
const tempoBpm = 84.0;

const intro = 0, secA = 8, secB = 24, bridge = 32, secA2 = 40, outro = 56;
const endBar = 62;
const totalRows = endBar * rowsPerBar;
const loopRow = secA * rowsPerBar;

const _loop = 'Cm6 | Ab7 | Fm9 | G7b9';
const _bChords =
    'Fm9 | Bb13 | Ebmaj7 | Abmaj7 | Dm7b5 | G7b9 | Cm6 | Dm7b5 G7b9';
const _bridgeChords =
    'Dbmaj7 | C7b9 | Fm9 | Bb13 | Ebmaj7 | Abmaj7 | Dm7b5 | G7b9';

final chords = [
  for (var b = intro; b < secB; b += 4) ...chordBars(_loop, b),
  ...chordBars(_bChords, secB),
  ...chordBars(_bridgeChords, bridge),
  for (var b = secA2; b < outro + 4; b += 4) ...chordBars(_loop, b),
  ...chordBars('Cm6 | Cm6', outro + 4),
];

bool _isLoop(int bar) => bar < secB || bar >= secA2;

// --- Melodies ---------------------------------------------------------------

/// The hook: a tiptoeing, chromatic call and answer (the sixth and the
/// flat five of a ghost story), four two-bar phrases.
const _hook =
    'G4:2 r:1 G4:1 Ab4:2 A4:2 C5:4 Eb5:2 D5:2 '
    'Eb5:3 C5:3 Gb4:2 r:8 '
    'r:2 F4:2 Ab4:2 C5:2 Eb5:4 D5:2 C5:2 '
    'B4:4 D5:2 Ab5:6 G5:4 '
    'G4:2 r:1 G4:1 Ab4:2 A4:2 C5:4 G5:2 F#5:2 '
    'F5:3 Eb5:3 C5:2 Gb5:4 Eb5:4 '
    'r:2 Ab5:2 G5:2 F5:2 Eb5:4 C5:2 Ab4:2 '
    'B4:6 D5:2 F5:4 r:4';

/// The theremin's counter-line (an octave above the hook's register).
const _counter =
    'G5:12 A5:4 Gb5:16 Ab5:8 G5:4 F5:4 F5:8 Ab5:8 '
    'G5:12 A5:4 C6:16 Ab5:12 G5:4 B4:8 D5:4 F5:4';

/// Vibes answering in the hook's gaps.
const _answers =
    'r:16 r:8 C6:2 Eb6:2 Gb5:4 '
    'r:16 r:16 r:16 r:16 r:16 r:16 '
    'r:12 F5:2 Ab5:2';

const _bTune =
    'C5:6 Eb5:2 G5:4 F5:4 '
    'Ab5:4 G5:4 F5:3 D5:3 Bb4:2 '
    'D5:8 r:2 Bb4:2 C5:2 D5:2 '
    'Eb5:4 G5:4 C6:3 Bb5:3 G5:2 '
    'Ab5:6 F5:2 D5:4 C5:4 '
    'B4:4 D5:4 F5:3 Ab5:3 G5:2 '
    'G5:6 Eb5:2 C5:4 A4:4 '
    'Ab4:4 C5:4 B4:4 D5:4';

const _bridgeTune =
    'C5:8 F5:4 Ab5:4 '
    'G5:8 E5:4 Db5:4 '
    'C5:12 Eb5:4 '
    'D5:8 F5:4 G5:4 '
    'Bb5:8 G5:4 D5:4 '
    'C6:8 Bb5:4 G5:4 '
    'Ab5:8 F5:4 D5:4 '
    'B4:6 D5:2 F5:4 Ab5:2 r:2';

/// [l] with every note after the first of each phrase sliding (a theremin
/// never stops between notes, only at rests).
List<N> glide(List<N> l) {
  final out = <N>[];
  var inPhrase = false;
  for (final n in l) {
    if (n.note == null) {
      inPhrase = false;
      out.add(n);
    } else {
      out.add(N(n.row, n.note, n.len, slide: inPhrase));
      inPhrase = true;
    }
  }
  return out;
}

Part _part(String name, String machine) =>
    Part(name, machine, speed: speed, swing: swing);

// --- Parts ------------------------------------------------------------------

/// Amiga Paula, the dark kit: a boomy kick, a rattly snare in a bigger
/// room, rimshot-like knocks, dusty hats and a shaker.
Part drumsPart() {
  final p = _part('drums', 'paula');
  final kickI = p.instrument(
    Instrument(
      name: 'Boom Kick',
      sample: kick(
        'Boom Kick',
        f0: 46,
        sweep: 110,
        sweepT: 0.03,
        decay: 0.27,
        click: 0.3,
        drive: 2.6,
        lpHz: 3000,
        len: 0.5,
        seed: 17,
      ),
    ),
  );
  final snareI = p.instrument(
    Instrument(
      name: 'Rattle Snare',
      sample: snare(
        'Rattle Snare',
        tone: 165,
        tone2: 300,
        crackHz: 1700,
        crack: 1.8,
        wires: 1.5,
        wiresHz: 900,
        wireDecay: 0.11,
        len: 0.45,
        lpHz: 6500,
        tail: 0.22,
        taps: const [(13, 0.35), (27, 0.28), (43, 0.2)],
        seed: 31,
      ),
    ),
  );
  final knockI = p.instrument(Instrument(name: 'Knock', sample: knock()));
  final hatI = p.instrument(
    Instrument(
      name: 'Dusty Hat',
      sample: hat('Dusty Hat', decay: 0.032, len: 0.12, seed: 21, hpHz: 5000),
    ),
  );
  final ohatI = p.instrument(
    Instrument(
      name: 'Open Hat',
      sample: hat('Open Hat', decay: 0.16, len: 0.45, seed: 27, hpHz: 5000),
    ),
  );
  final shakerI = p.instrument(
    Instrument(
      name: 'Shaker',
      sample: hat('Shaker', decay: 0.04, len: 0.1, seed: 41, hpHz: 7000),
    ),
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
  void s(int row, [int vol = 15]) => hit(1, row, snareI, vol, late: 2);
  void kn(int row, [int vol = 11]) => hit(1, row, knockI, vol, late: 1);
  void h(int row, int vol, {bool open = false, int late = 0}) =>
      hit(2, row, open ? ohatI : hatI, vol, late: late);
  void g(int row, int vol) => hit(3, row, snareI, vol, late: 2);
  void sh(int row, int vol) => hit(3, row, shakerI, vol, late: 1);
  void k3(int row, int vol) => hit(3, row, knockI, vol, late: 1);

  void groove(int bar, {bool busy = false, bool fill = false}) {
    final r0 = barRow(bar);
    final second = bar.isOdd;
    final turn = bar % 4 == 3;
    k(r0);
    if (!second) {
      k(r0 + 8, 11);
      k(r0 + 11, 14);
    } else {
      k(r0 + 3, 10);
      k(r0 + 10, 14);
    }
    s(r0 + 4);
    s(r0 + 12, fill ? 13 : 15);
    for (var i = 0; i < 16; i += 2) {
      final off = i % 4 == 2;
      if (turn && i == 14 && !fill) {
        h(r0 + i, 8, open: true);
      } else {
        h(r0 + i, off ? 6 : 9, late: off ? 1 : 0);
      }
    }
    if (busy) {
      for (final i in [4, 12]) {
        sh(r0 + i, 6);
      }
      g(r0 + 7, 4);
      g(r0 + 15, 4);
    } else {
      g(r0 + (second ? 9 : 6), 4);
      if (second) g(r0 + 15, 3);
    }
    // Knock knock: two knocks on the 4-and every fourth bar.
    if (turn && !fill) {
      k3(r0 + 13, 9);
      k3(r0 + 15, 10);
    }
    if (fill) {
      g(r0 + 13, 6);
      g(r0 + 14, 8);
      s(r0 + 15, 12);
    }
  }

  /// The haunted room: kick, knocks for the backbeat, soft hats.
  void breakdown(int bar) {
    final r0 = barRow(bar);
    k(r0, 13);
    k(r0 + 11, 11);
    kn(r0 + 4, 11);
    kn(r0 + 12, 12);
    if (bar.isOdd) kn(r0 + 15, 7);
    for (var i = 0; i < 16; i += 4) {
      h(r0 + i + 2, 5, late: 1);
    }
  }

  // Intro: nothing for two bars (creak, record, ghost), then knocks and
  // hats, then the beat.
  for (var b = intro + 2; b < intro + 4; b++) {
    final r0 = barRow(b);
    for (var i = 0; i < 16; i += 4) {
      h(r0 + i + 2, 6, late: 1);
    }
    kn(r0 + 4, 9);
    kn(r0 + 12, 10);
  }
  k(barRow(intro + 3) + 13, 11);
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
  final r39 = barRow(bridge + 7);
  k(r39);
  k(r39 + 11, 12);
  s(r39 + 4, 12);
  for (var i = 8; i < 16; i++) {
    g(r39 + i, 3 + i - 8);
  }
  s(r39 + 12, 14);
  for (var b = secA2; b < outro; b++) {
    groove(b, busy: b >= secA2 + 8, fill: b == secA2 + 7 || b == outro - 1);
  }
  for (var b = outro; b < outro + 3; b++) {
    groove(b);
  }
  for (var b = outro + 3; b < outro + 5; b++) {
    breakdown(b);
  }
  final last = barRow(outro + 5);
  k(last);
  s(last, 13);
  h(last, 8, open: true);
  return p;
}

/// The record on a second Amiga: old upright piano and organ, chopped
/// (with a deep warp), reversed chops for the bridge, a creaking door,
/// the DJ's scratches and the crackle.
Part chopsPart() {
  final p = _part('chops', 'paula');
  final wow = wowEnv(depth: 3, period: 70);

  SampleData chop(
    String name,
    List<int> chord,
    (int, int) answer,
    int root, {
    bool reverse = false,
  }) => recordChop(
    reverse ? 'Rewind $name' : 'Chop $name',
    [
      Strike(0, chord, recPiano, gain: 0.26, vel: 0.8, roll: 0.012),
      Strike(
        0,
        [chord.first + 12, ...chord.sublist(2)],
        recOrgan,
        gain: 0.1,
        beats: 1.8,
      ),
      Strike(0.62, [answer.$1], recPiano, gain: 0.24, vel: 0.7),
      Strike(1.0, chord.sublist(1, 4), recPiano, gain: 0.16, vel: 0.5),
      Strike(1.62, [answer.$2], recPiano, gain: 0.2, vel: 0.6),
    ],
    bpm: tempoBpm,
    root: root,
    hpHz: 160,
    lpHz: 5200,
    drive: 1.9,
    reverse: reverse,
  );

  final specs = {
    'Cm6': ([48, 55, 60, 63, 69], (72, 67), 48),
    'Ab7': ([44, 54, 60, 63, 66], (72, 66), 44),
    'Fm9': ([41, 56, 60, 63, 67], (68, 72), 41),
    'G7b9': ([43, 53, 59, 62, 68], (71, 68), 43),
  };
  final roots = {for (final e in specs.entries) e.key: e.value.$3};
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
  final rewind = {
    'Fm9': p.instrument(
      Instrument(
        name: 'Rewind Fm9',
        sample: chop('Fm9', [41, 56, 60, 63, 67], (68, 72), 41, reverse: true),
      ),
    ),
    'Ebmaj7': p.instrument(
      Instrument(
        name: 'Rewind Ebmaj7',
        sample: chop(
          'Ebmaj7',
          [39, 55, 58, 62, 67],
          (70, 74),
          39,
          reverse: true,
        ),
      ),
    ),
    'Cm6': p.instrument(
      Instrument(
        name: 'Rewind Cm6',
        sample: chop('Cm6', [48, 55, 60, 63, 69], (72, 67), 48, reverse: true),
      ),
    ),
  };
  final stab = stabOf(
    (f, t, v, h) => recOrgan(f, t, v, h) * 0.8 + recPiano(f, t, v, h) * 0.9,
    [60, 63, 66, 69],
    lpHz: 4500,
  );
  final scratch = {
    for (final n in ['baby', 'chirp', 'flare', 'tear', 'drag', 'stab'])
      n: p.instrument(
        Instrument(name: 'Scratch $n', sample: scratchOf(n, stab, tempoBpm)),
      ),
  };
  final creakI = p.instrument(Instrument(name: 'Creak', sample: creak()));
  final vinyl = p.instrument(
    Instrument(name: 'Vinyl', sample: crackleSample()),
  );

  void chopBar(int bar, {int vol = 14, bool stutter = true}) {
    final r0 = barRow(bar);
    final c = chordAt(chords, r0).symbol;
    p.put(0, r0, note: roots[c], inst: chop0[c], vol: vol);
    p.put(0, r0 + 8, note: roots[c], inst: chop0[c], vol: vol - 1);
    if (stutter && bar % 4 == 1) {
      // The Ab7's answer chopped twice on the other channel.
      for (final (row, v) in [(12, vol - 3), (14, vol - 4)]) {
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
  void creakAt(int bar, int row, [int vol = 12, int note = rootNote]) =>
      p.put(2, barRow(bar) + row, note: note, inst: creakI, vol: vol);

  p.put(3, 0, note: rootNote, inst: vinyl, vol: 12);
  p.put(3, barRow(secA), note: rootNote, inst: vinyl, vol: 12);
  creakAt(intro, 0, 13);

  for (var b = 0; b < endBar - 2; b++) {
    if (_isLoop(b)) chopBar(b, stutter: b >= intro + 4 && b < outro + 2);
  }
  // Rewinding ghosts: reversed chops swell into bridge bars (they end on
  // the downbeat).
  p.put(1, barRow(bridge + 1) + 8, note: 41, inst: rewind['Fm9'], vol: 12);
  p.put(1, barRow(bridge + 3) + 8, note: 39, inst: rewind['Ebmaj7'], vol: 12);
  p.put(1, barRow(bridge + 7) + 8, note: 48, inst: rewind['Cm6'], vol: 13);
  creakAt(bridge, 0, 11, rootNote - 3);
  creakAt(bridge + 4, 0, 10, rootNote + 2);

  // The end: one more Cm6, then it drags to a stop (slower than a deck:
  // a hand on the platter) and the door creaks shut.
  final stop = barRow(endBar - 1);
  p.put(0, barRow(endBar - 2), note: 48, inst: chop0['Cm6'], vol: 14);
  const slide = [1, 2, 3, 4, 6, 8, 10, 13, 16, 20, 24, 28];
  for (var i = 0; i < slide.length; i++) {
    p.put(
      0,
      stop + i,
      note: i == 0 ? 48 : null,
      inst: i == 0 ? chop0['Cm6'] : null,
      vol: 14 - i,
      fx: '2',
      param: slide[i],
    );
  }
  p.put(0, stop + slide.length, note: noteCut);
  creakAt(endBar - 1, 4, 12, rootNote - 5);
  for (var i = 0; i < 8; i++) {
    p.put(3, stop + 8 + i, vol: 11 - i);
  }
  p.put(3, stop + 15, note: noteCut);

  scr(intro + 7, 8, 'drag', 11);
  scr(secA + 15, 12, 'chirp');
  scr(secB - 1, 8, 'baby');
  scr(secB - 1, 12, 'tear');
  scr(secA2 + 1, 8, 'baby');
  scr(secA2 + 1, 12, 'flare');
  scr(secA2 + 3, 12, 'stab');
  scr(secA2 + 7, 12, 'tear');
  scr(secA2 + 9, 8, 'drag', 11);
  scr(secA2 + 15, 12, 'chirp');
  scr(outro + 1, 8, 'baby', 11);
  return p;
}

/// The C64 SID: the theremin (a low-passed saw, wide vibrato, portamento
/// glides) on voice 1, the ghost / second theremin on voice 2, ring-
/// modulated bells on voice 3.
Part sidPart() {
  final p = _part('sid', 'sid');
  final theremin = p.instrument(
    Instrument(
      name: 'Theremin',
      patch: 'saw',
      volume: sustainEnv(14, 14, attack: [3, 5, 7, 9, 11, 12, 13]),
      pitch: sineVibrato(delay: 8, depth: 6, period: 9),
      duty: envOf([5]),
    ),
  );
  final high = p.instrument(
    Instrument(
      name: 'Theremin High',
      patch: 'saw',
      volume: sustainEnv(13, 18, attack: [2, 4, 6, 8, 10, 11, 12]),
      pitch: sineVibrato(delay: 10, depth: 7, period: 10),
      duty: envOf([8]),
    ),
  );
  final ghost = p.instrument(
    Instrument(
      name: 'Ghost',
      patch: 'saw',
      volume: sustainEnv(12, 24, attack: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
      pitch: sineVibrato(delay: 4, depth: 9, period: 13),
      duty: envOf([3]),
    ),
  );
  final bell = p.instrument(
    Instrument(
      name: 'Ring Bell',
      patch: 'ring',
      volume: decayEnv([
        15,
        13,
        11,
        10,
        9,
        8,
        7,
        6,
        6,
        5,
        5,
        4,
        4,
        3,
        3,
        3,
        2,
        2,
        2,
        1,
        1,
        1,
        1,
        0,
      ]),
      duty: envOf([4]),
    ),
  );

  void lead(int ch, List<N> l, int inst, {int vol = 15, int porta = 0x0C}) {
    final g = glide(l);
    p.play(ch, g, inst: inst, vol: vol, gap: true, porta: porta);
    // A phrase's first note stops the portamento (300), or it would glide
    // from the released last note instead of starting a new one.
    for (final n in g) {
      if (n.note != null && !n.slide) p.put(ch, n.row, fx: '3', param: 0);
    }
  }

  // Intro: the ghost's "woo-ooo" glides, a bell on each change.
  lead(
    1,
    line(
      'C5:6 Eb5:6 D5:4 B4:12 G4:4 r:8 Ab4:6 C5:6 Gb5:12 F5:10 r:4',
      barRow(intro + 1),
    ),
    ghost,
    vol: 13,
    porta: 0x06,
  );
  void bellAt(int row, int note, [int vol = 12]) =>
      p.note(2, row, note, 12, inst: bell, vol: vol, end: '-');
  for (var b = intro; b < secA; b += 2) {
    final c = chordAt(chords, barRow(b));
    bellAt(barRow(b), 72 + c.root % 12, 10);
  }

  // A: the hook; then the counter-line, an octave up.
  lead(0, line(_hook, barRow(secA)), theremin);
  lead(0, line(_counter, barRow(secA + 8)), high, vol: 13, porta: 0x08);
  // Bridge: the long gliding tune, bells on the changes.
  lead(0, line(_bridgeTune, barRow(bridge)), theremin, porta: 0x07);
  for (var b = bridge; b < secA2; b++) {
    final c = chordAt(chords, barRow(b));
    bellAt(barRow(b), 72 + c.root % 12, 11);
  }
  // The ghost under the bridge tune: the chord's third, long.
  lead(
    1,
    [
      for (var b = bridge; b < secA2; b++)
        N(
          barRow(b),
          voice(
            chordAt(chords, barRow(b)),
            2,
            55,
            67,
            null,
            rootless: true,
          ).first,
          16,
        ),
    ],
    ghost,
    vol: 10,
    porta: 0x04,
  );
  // A': hook an octave up over the trumpet, then the counter-line.
  lead(
    0,
    line(_hook, barRow(secA2), transpose: 12),
    high,
    vol: 14,
    porta: 0x0E,
  );
  lead(0, line(_counter, barRow(secA2 + 8)), high, vol: 13, porta: 0x08);
  // Outro: the hook's first phrase, then the ghost glides away down.
  lead(
    0,
    line(
      'G4:2 r:1 G4:1 Ab4:2 A4:2 C5:4 Eb5:2 D5:2 Eb5:3 C5:3 Gb4:2 r:8',
      barRow(outro + 2),
    ),
    theremin,
    vol: 13,
  );
  lead(
    1,
    line('G5:6 Eb5:6 C5:6 G4:6 C4:12', barRow(endBar - 3) + 8),
    ghost,
    vol: 11,
    porta: 0x03,
  );
  bellAt(barRow(endBar - 2), 72, 10);
  return p;
}

/// The S-DSP band: upright bass, the muted trumpet (and a second for the
/// harmony), eerie vibes with a fast motor.
Part bandPart() {
  final p = _part('band', 'snes');
  final bass = p.instrument(
    Instrument(
      name: 'Upright Bass',
      sample: uprightSample(),
      volume: sustainEnv(15, 6),
    ),
  );
  final trumpet = p.instrument(
    Instrument(
      name: 'Muted Trumpet',
      sample: trumpetSample(),
      volume: sustainEnv(14, 10, attack: [11, 13]),
      pitch: sineVibrato(delay: 18, depth: 3, period: 10, scoop: 12),
    ),
  );
  final second = p.instrument(
    Instrument(
      name: 'Second Trumpet',
      sample: trumpetSample(),
      volume: sustainEnv(12, 8, attack: [9, 11]),
      pitch: sineVibrato(delay: 22, depth: 2, period: 10, scoop: 6),
    ),
  );
  final vibes = p.instrument(
    Instrument(
      name: 'Eerie Vibes',
      sample: vibesSample(),
      volume: tremoloEnv([15, 13, 11, 10, 11, 13], 18),
    ),
  );

  for (var b = intro + 4; b < endBar - 1; b++) {
    final style = switch (b) {
      < secA => 'walk',
      < secA + 8 => b.isEven ? 'boom' : 'walk',
      < bridge => 'walk',
      < secA2 - 1 => 'long',
      < secA2 => 'walk',
      < outro => b.isEven ? 'boom' : 'walk',
      _ => 'two',
    };
    bassBar(p, 0, chords, b, style, inst: bass, vol: b < secA ? 13 : 14);
  }
  p.note(0, barRow(endBar - 1), 36, 12, inst: bass, vol: 14);

  void tp(List<N> l, {int vol = 15}) =>
      p.play(1, l, inst: trumpet, vol: vol, gap: true);

  tp(line(_hook, barRow(secA + 8)));
  final bt = line(_bTune, barRow(secB));
  tp(bt);
  // The second trumpet a sixth or a third under the tune.
  p.play(
    2,
    [
      for (final n in bt)
        if (n.note == null)
          n
        else
          N(n.row, below(n.note! - 3, chordAt(chords, n.row).pcs), n.len),
    ],
    inst: second,
    vol: 12,
    gap: true,
  );
  tp(line(_hook, barRow(secA2)));
  tp(line(_hook, barRow(secA2 + 8)), vol: 14);

  final rr = RoundRobin(p, [3, 4, 5], vibes);
  // Intro: the tease of the hook's first phrase.
  rr.play(
    line(
      'G4:2 r:1 G4:1 Ab4:2 A4:2 C5:4 Eb5:2 D5:2 Eb5:3 C5:3 Gb4:2 r:8',
      barRow(intro + 4),
    ),
    9,
    up: 12,
    ring: 8,
  );
  rr.play(line(_answers, barRow(secA)), 11);
  rr.play(line(_answers, barRow(secA + 8)), 10);
  // B: comping on the 2-and and 4 (two notes, rootless).
  for (var b = secB; b < bridge; b++) {
    for (final off in [6, 12]) {
      final c = chordAt(chords, barRow(b) + off);
      final v = voice(c, 2, 65, 79, null, rootless: true);
      rr.play(
        [N(barRow(b) + off, v[0], 2), N(barRow(b) + off, v[1], 2)],
        8,
        ring: 5,
      );
    }
  }
  // Bridge: chords broken upwards, eerie and slow.
  for (var b = bridge; b < secA2; b++) {
    final c = chordAt(chords, barRow(b));
    final v = voice(c, 4, 67, 86, null, rootless: true);
    rr.play([
      N(barRow(b) + 2, v[0], 2),
      N(barRow(b) + 5, v[1], 2),
      N(barRow(b) + 8, v[2], 2),
      N(barRow(b) + 11, v[3], 4),
    ], 9);
  }
  rr.play(line(_answers, barRow(secA2 + 8)), 10);
  rr.play(line('C5:2 Eb5:2 G5:2 A5:2 D6:10', barRow(endBar - 2)), 10, ring: 14);
  return p;
}

/// The OPL2 organ: a haunted drawbar sound with a slow vibrato, held low
/// in the intro and bridge, short stabs in B; two banks of four voices.
Part organPart() {
  final p = _part('organ', 'opl2');
  final organ = p.instrument(
    Instrument(
      name: 'Haunted Organ',
      patch: 'organ',
      // The OPL2's own envelope attacks and releases it (a driver
      // stepping the level would click).
      pitch: sineVibrato(delay: 12, depth: 2, period: 16),
      duty: envOf([7]),
    ),
  );
  final stab = p.instrument(
    Instrument(name: 'Organ Stab', patch: 'organ', duty: envOf([9])),
  );
  List<int>? prev;
  var bank = 0;
  void hit(int row, int len, int vol, int inst, {int lo = 55, int hi = 74}) {
    final v = voice(chordAt(chords, row), 4, lo, hi, prev, rootless: true);
    prev = v;
    final base = 4 * (bank++ % 2);
    for (var k = 0; k < 4; k++) {
      p.note(base + k, row, v[k], len, inst: inst, vol: vol);
    }
  }

  void held(int from, int to, {int vol = 11}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      hit(sp.row, sp.len - 1, vol, organ, lo: 51, hi: 70);
    }
  }

  held(intro + 2, secA, vol: 9);
  for (var b = secB; b < bridge; b++) {
    for (final off in [0, 7, 10]) {
      hit(barRow(b) + off, off == 0 ? 3 : 2, off == 0 ? 11 : 9, stab);
    }
  }
  held(bridge, secA2, vol: 11);
  held(outro + 4, endBar - 1, vol: 9);
  hit(barRow(endBar - 1), 14, 10, organ, lo: 51, hi: 70);
  return p;
}

/// Every part, in mixing order (note cuts timed to the driver's rows).
List<Part> parts() => [
  for (final p in [
    drumsPart(),
    chopsPart(),
    sidPart(),
    bandPart(),
    organPart(),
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
    level: -9,
    eq: (1.5, -2, -1),
    reverb: 0,
    highPass: 30,
  ),
  const Stem(
    'snare',
    'drums',
    {1},
    pan: 0.06,
    level: -12.5,
    eq: (0, 1, 0.5),
    reverb: 0.2,
  ),
  const Stem(
    'hats',
    'drums',
    {2},
    pan: 0.3,
    level: -23,
    eq: (-6, 0, 1.5),
    reverb: 0.06,
  ),
  const Stem(
    'ghosts',
    'drums',
    {3},
    pan: -0.22,
    level: -22,
    eq: (-4, 0, 0.5),
    reverb: 0.15,
  ),
  Stem(
    'chops',
    'chops',
    {0, 1},
    pan: -0.06,
    level: -15,
    eq: (-1, 0.5, -0.5),
    reverb: 0.12,
    lowPass: [
      (0, 350),
      (_s(2), 700),
      (_s(3.5), 2800),
      (_s(4), 20000),
      (_s(endBar - 3), 20000),
      (_s(endBar - 1), 1200),
      (_s(endBar), 450),
    ],
  ),
  const Stem(
    'scratch',
    'chops',
    {2},
    pan: 0.3,
    level: -16,
    eq: (-3, 1, 0),
    reverb: 0.16,
    echo: 0.12,
  ),
  const Stem('crackle', 'chops', {3}, level: -32, eq: (-6, 0, -2), reverb: 0),
  const Stem(
    'theremin',
    'sid',
    {0},
    pan: 0.14,
    level: -12,
    eq: (-3, 0.5, -1),
    reverb: 0.24,
    echo: 0.16,
  ),
  const Stem(
    'ghost',
    'sid',
    {1},
    pan: -0.35,
    level: -19,
    eq: (-4, 0, -2),
    reverb: 0.4,
    echo: 0.2,
  ),
  const Stem(
    'bells',
    'sid',
    {2},
    pan: 0.4,
    level: -22,
    eq: (-6, -1, -2),
    reverb: 0.35,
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
    'trumpet',
    'band',
    {1},
    pan: -0.1,
    level: -12.5,
    eq: (-4, 1, 0),
    reverb: 0.16,
    echo: 0.1,
  ),
  const Stem(
    'second',
    'band',
    {2},
    pan: -0.32,
    level: -17,
    eq: (-4, 0.5, 0),
    reverb: 0.2,
  ),
  const Stem(
    'vibes',
    'band',
    {3, 4, 5},
    pan: 0.36,
    level: -17.5,
    eq: (-4, 0, 1),
    reverb: 0.26,
    echo: 0.1,
  ),
  const Stem(
    'organ',
    'organ',
    {0, 1, 2, 3, 4, 5, 6, 7},
    pan: -0.15,
    level: -18,
    eq: (-3, 0, -1),
    reverb: 0.22,
    chorus: true,
    width: 0.7,
  ),
];

/// A dark, damp hall, a dotted-8th echo for the ghosts, tape.
const mixSettings = MixSettings(
  reverbSize: 0.72,
  reverbDamp: 0.7,
  echoMs: 60000 / tempoBpm * 0.75,
  echoFeedback: 0.36,
  echoDamp: 0.72,
  masterEq: (0.5, 0.5, 0),
  masterMidHz: 300,
  tapeDrive: 7,
  tapeTone: 10000,
);

const sections = <(String, int, int)>[
  ('Intro', intro, secA),
  ('A', secA, secB),
  ('B', secB, bridge),
  ('Bridge', bridge, secA2),
  ("A'", secA2, outro),
  ('Outro', outro, endBar),
];

final track = TrackDef(
  number: trackNumber,
  title: title,
  slug: '07_haunted_hollow',
  key: 'C minor',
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
    'drums': ('Dark Drums', 'drums'),
    'chops': ('Record, Creaks & Scratches', 'chops'),
    'sid': ('Theremin & Ghosts', 'theremin'),
    'band': ('Band', 'band'),
    'organ': ('Haunted Organ', 'organ'),
  },
);
