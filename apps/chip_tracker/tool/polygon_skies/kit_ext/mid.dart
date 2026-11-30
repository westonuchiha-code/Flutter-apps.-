// Helpers for the middle of "Polygon Skies" (06 Snowcap Summit, 07 Haunted
// Hollow, 10 Starlight Speedway), on top of ../kit (read-only there):
//
// * Envelope shapes the tracks share (sustain, tremolo, a sine vibrato with
//   its own speed, a record's wow) and arrangement helpers: a round robin of
//   ringing voices, bass lines (boom bap, walking, two-feel, funk octaves)
//   and a "tracker echo" (a line copied onto another channel a few rows late
//   and quieter, the way tracker musicians faked a delay).
// * Drum kits synthesized for Paula at the SP-1200's 26 kHz: a brushed kit
//   (soft kick, brush taps and sweeps, a jingle stick), a dark one (boomy
//   kick, a rattly snare in a bigger room, a hollow knock) and a tight funk
//   breakbeat kit (punchy kick, a cracking snare, a crash).
// * Our own "records" for the second Amiga, at any tempo: chords struck on
//   celesta, strings, old upright piano, organ, brass..., then cut and
//   filtered like a producer's chop; scratches of different stabs; a door
//   creak; a reversed chop.
// * SNES samples in the S-DSP's own form (short attack + whole-cycle loop):
//   a round fingered bass, celesta, glockenspiel and an airy ensemble pad
//   whose loop holds whole cycles of three detuned voices (so it beats like
//   a real section without a seam).
//
// No outside recordings: everything is synthesized here.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/model/song.dart';

import '../kit/mix.dart' show MixSettings, Stem;
import '../kit/notation.dart';
import '../kit/samples.dart' show chopRate, drumRate, rootNote, snesRate;

// ---------------------------------------------------------------------------
// A track, as make_mid_test.dart records it
// ---------------------------------------------------------------------------

class TrackDef {
  const TrackDef({
    required this.number,
    required this.title,
    required this.slug,
    required this.bpm,
    required this.speed,
    required this.swing,
    required this.key,
    required this.totalRows,
    required this.loopRow,
    required this.parts,
    required this.stems,
    required this.mix,
    required this.sections,
    required this.labels,
  });

  final int number;
  final String title, slug, key;
  final double bpm;

  /// Frames per row and swing (%); the timer runs at the rate that makes
  /// [speed] frames a 16th at [bpm].
  final int speed, swing;
  final int totalRows, loopRow;
  final List<Part> Function() parts;
  final List<Stem> stems;
  final MixSettings mix;
  final List<(String, int, int)> sections;

  /// Part name -> (title label, file label).
  final Map<String, (String, String)> labels;

  double get timerHz => speed * bpm * 4 / 60;
  double get secondsPerBar => rowsPerBar * speed / timerHz;
}

/// Frames a row lasts at [speed] with [swing] (as Part.framesOf).
double rowSeconds(TrackDef t) => t.speed / t.timerHz;

// ---------------------------------------------------------------------------
// Envelopes
// ---------------------------------------------------------------------------

Envelope envOf(List<int> v, {int loop = -1, int release = -1}) =>
    Envelope(v, loop, release);

/// Held at [hold], then a release tail down to zero over [tail] frames.
Envelope sustainEnv(int hold, int tail, {List<int> attack = const []}) {
  final rel = [for (var i = 1; i <= tail; i++) (hold * (1 - i / tail)).round()];
  final at = attack.length;
  return envOf([...attack, hold, ...rel], loop: at, release: at);
}

/// A decaying note: [values] once (no hold), the last value held.
Envelope decayEnv(List<int> values) => envOf(values);

/// A looped tremolo while held, then [tail] frames down to zero.
Envelope tremoloEnv(List<int> cycle, int tail) {
  final top = cycle.first;
  final rel = [for (var i = 1; i <= tail; i++) (top * (1 - i / tail)).round()];
  return envOf([...cycle, ...rel], loop: 0, release: cycle.length - 1);
}

/// A sine vibrato (in 1/16 semitones, stepped once a frame like a driver),
/// [depth] sixteenths either side, one cycle every [period] frames, after
/// [delay] frames; [scoop] sixteenths up into the note first.
Envelope sineVibrato({
  int delay = 16,
  double depth = 3,
  int period = 10,
  int scoop = 0,
}) {
  final head = [for (var s = scoop; s > 0; s = s * 2 ~/ 3) -s, 0];
  while (head.length < delay) {
    head.add(0);
  }
  // The vibrato fades in over its first cycle.
  final intro = [
    for (var i = 0; i < period; i++)
      (depth * i / period * math.sin(2 * math.pi * i / period)).round(),
  ];
  final cycle = [
    for (var i = 0; i < period; i++)
      (depth * math.sin(2 * math.pi * i / period)).round(),
  ];
  return envOf([...head, ...intro, ...cycle], loop: head.length + period);
}

/// A record's wow: a slow pitch wobble, frame-stepped in 1/16 semitones.
Envelope wowEnv({double depth = 2, int period = 48}) => envOf([
  for (var i = 0; i < period; i++)
    (depth * math.sin(2 * math.pi * i / period) +
            depth * 0.3 * math.sin(2 * math.pi * (i * 3 / period + 0.3)))
        .round(),
], loop: 0);

// ---------------------------------------------------------------------------
// Arrangement helpers
// ---------------------------------------------------------------------------

/// Voices that ring over each other (vibes, bells, celesta): each note goes
/// to the next channel of [chans] and rings until that channel is needed
/// again (or [ring] rows).
class RoundRobin {
  RoundRobin(this.part, this.chans, this.inst);
  final Part part;
  final List<int> chans;
  final int inst;
  int _turn = 0;

  void play(List<N> l, int vol, {int up = 0, int ring = 24, int? inst}) {
    final notes = [
      for (final n in l)
        if (n.note != null) n.shifted(semis: up),
    ];
    final ch = [
      for (var i = 0; i < notes.length; i++) chans[_turn++ % chans.length],
    ];
    for (var i = 0; i < notes.length; i++) {
      var until = notes[i].row + ring;
      for (var j = i + 1; j < notes.length; j++) {
        if (ch[j] == ch[i]) {
          until = math.min(until, notes[j].row);
          break;
        }
      }
      // Leave the channel alone if something is already written there.
      part.note(
        ch[i],
        notes[i].row,
        notes[i].note!,
        until - notes[i].row,
        inst: inst ?? this.inst,
        vol: vol,
        end: '=',
        gap: true,
      );
    }
  }
}

/// Frames each of the first [n] rows really lasts in the driver at [speed]
/// and [swing]: with a swing that doesn't divide the row pair evenly (58 %
/// of 20 frames = 11.6) the driver's row clock makes rows of 11 and 12
/// frames in turn, not the rounded 12.
List<int> rowFrames(int speed, int swing, int n) {
  final out = <int>[];
  var clock = 0.0;
  for (var r = 0; r < n; r++) {
    final len = swing == 50
        ? speed.toDouble()
        : speed * 2 * (r.isEven ? swing : 100 - swing) / 100;
    var f = 0;
    while (true) {
      f++;
      clock += 1;
      if (clock >= len - 1e-9) {
        clock -= len;
        break;
      }
    }
    out.add(f);
  }
  return out;
}

/// Re-times every note cut (Sxx) that [Part.note]'s gap wrote to the last
/// frame of its row as the driver plays it, so the key-off always lands a
/// frame before the next note (a key-on over a sounding S-DSP or FM voice
/// clicks). Returns [p].
Part fixGaps(Part p, int totalRows) {
  final frames = rowFrames(p.speed, p.swing, totalRows);
  for (var ch = 0; ch < p.channels; ch++) {
    for (var r = 0; r < totalRows; r++) {
      if (p.at(ch, r).fx == 'S') {
        p.put(ch, r, fx: 'S', param: frames[r] - 1);
      }
    }
  }
  return p;
}

/// A tracker echo: [l] again on [ch], [rows] later and [drop] volume steps
/// quieter (each note released before the next).
void trackerEcho(
  Part p,
  int ch,
  List<N> l, {
  required int inst,
  required int vol,
  int rows = 3,
  bool gap = true,
}) {
  p.play(
    ch,
    [for (final n in l) n.shifted(rows: rows)],
    inst: inst,
    vol: vol,
    gap: gap,
  );
}

/// The lowest octave of a bass line: [lo] .. [lo] + 11.
int bassLow(int pc, int lo) => lo + ((pc - lo) % 12 + 12) % 12;

/// The chord spans that start in [bar].
List<ChordSpan> spansIn(List<ChordSpan> chords, int bar) => [
  for (final c in chords)
    if (c.row >= barRow(bar) && c.row < barRow(bar + 1)) c,
];

/// A bass line for one bar of [chords] on channel [ch]:
///
/// * 'boom': round, syncopated with the boom bap kick
/// * 'walk': walking quarters (root, chord tone, fifth / passing, approach)
/// * 'two':  half notes (root, fifth) with a pickup
/// * 'long': a long root, the fifth, an approach
/// * 'funk': sixteenth octaves and ghost notes (slap bass)
void bassBar(
  Part p,
  int ch,
  List<ChordSpan> chords,
  int bar,
  String style, {
  required int inst,
  int vol = 14,
  int lo = 31,
  bool gap = true,
}) {
  int approach(int from, int toRoot, {bool above = false}) {
    var target = bassLow(toRoot, lo);
    if ((target + 12 - from).abs() < (target - from).abs()) target += 12;
    if (target == from) return from + 7;
    if (above) return target + 1;
    return target > from ? target - 1 : target + 1;
  }

  for (final sp in spansIn(chords, bar)) {
    final c = sp.chord;
    final r = bassLow(c.bass, lo);
    final third =
        r + (c.intervals.contains(3) ? 3 : (c.intervals.contains(5) ? 5 : 4));
    final fifth = r + (c.intervals.contains(6) ? 6 : 7);
    final sixth =
        r + (c.intervals.contains(9) || c.intervals.contains(21) ? 9 : 8);
    final next = chordAt(chords, sp.row + sp.len).bass;
    final a = approach(r, next);
    final au = approach(r, next, above: bar.isOdd);
    final List<(int, int, int, int)> hits = switch ((style, sp.len)) {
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
      ('walk', 16) when bar % 4 == 1 => [
        (0, r, 4, vol),
        (4, r + 2, 4, vol - 2),
        (8, third, 4, vol - 1),
        (12, au, 4, vol - 2),
      ],
      ('walk', 16) when bar % 4 == 2 => [
        (0, r, 4, vol),
        (4, fifth, 4, vol - 2),
        (8, sixth, 4, vol - 1),
        (12, a, 4, vol - 2),
      ],
      ('walk', 16) => [
        (0, r, 4, vol),
        (4, third, 4, vol - 2),
        (8, fifth, 4, vol - 1),
        (12, au, 4, vol - 2),
      ],
      ('walk', _) => [(0, r, 4, vol), (4, a, 4, vol - 2)],
      ('two', 16) => [
        (0, r, 7, vol),
        (8, fifth, 5, vol - 2),
        (14, a, 2, vol - 3),
      ],
      ('funk', 16) => [
        (0, r, 2, vol),
        (3, r + 12, 1, vol - 3),
        (4, r, 1, vol - 5),
        (6, r + 12, 2, vol - 1),
        (8, r, 2, vol - 1),
        (10, fifth, 1, vol - 4),
        (11, r + 12, 2, vol - 2),
        (14, a, 2, vol - 2),
      ],
      ('funk', _) => [
        (0, r, 2, vol),
        (3, r + 12, 1, vol - 3),
        (4, r, 2, vol - 2),
        (6, a, 2, vol - 2),
      ],
      ('boom', _) || ('two', _) => [(0, r, 5, vol), (6, a, 2, vol - 2)],
      _ => [(0, r, 10, vol), (10, fifth, 4, vol - 2), (14, a, 2, vol - 3)],
    };
    for (final (off, n, len, v) in hits) {
      if (off >= sp.len) continue;
      p.note(
        ch,
        sp.row + off,
        n,
        math.min(len, sp.len - off),
        inst: inst,
        vol: v,
        gap: gap,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// DSP for the samples
// ---------------------------------------------------------------------------

Int8List to8(List<double> x, {double peak = 0.97}) {
  var m = 1e-9;
  for (final v in x) {
    m = math.max(m, v.abs());
  }
  final g = peak / m;
  return Int8List.fromList([
    for (final v in x) (v * g * 127).round().clamp(-128, 127),
  ]);
}

class Rng {
  Rng(this._s);
  int _s;

  /// -1..1.
  double next() {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s / 0x3fffffff - 1;
  }

  /// 0..1.
  double unit() => (next() + 1) / 2;
}

void fadeEnd(List<double> x, int rate, double ms) {
  final n = math.min(x.length, (rate * ms / 1000).round());
  for (var i = 0; i < n; i++) {
    x[x.length - 1 - i] *= i / n;
  }
}

void rise(List<double> x, int samples) {
  for (var i = 0; i < samples && i < x.length; i++) {
    x[i] *= i / samples;
  }
}

List<double> hp(List<double> x, double hz, int rate) {
  final a = math.exp(-2 * math.pi * hz / rate);
  var prevX = 0.0, y = 0.0;
  return [
    for (final v in x)
      () {
        y = a * (y + v - prevX);
        prevX = v;
        return y;
      }(),
  ];
}

List<double> lp(List<double> x, double hz, int rate) {
  final a = 1 - math.exp(-2 * math.pi * hz / rate);
  var y = 0.0;
  return [for (final v in x) y += (v - y) * a];
}

/// Two-pole resonant band-pass.
List<double> bp(List<double> x, double hz, double q, int rate) {
  final w = 2 * math.pi * hz / rate;
  final al = math.sin(w) / (2 * q);
  final a0 = 1 + al;
  final b0 = al / a0, b2 = -al / a0;
  final a1 = -2 * math.cos(w) / a0, a2 = (1 - al) / a0;
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  return [
    for (final v in x)
      () {
        final y = b0 * v + b2 * x2 - a1 * y1 - a2 * y2;
        x2 = x1;
        x1 = v;
        y2 = y1;
        y1 = y;
        return y;
      }(),
  ];
}

double tanh(double x) {
  final e = math.exp(2 * x.clamp(-9.0, 9.0));
  return (e - 1) / (e + 1);
}

double mtof(num n) => 440 * math.pow(2, (n - 69) / 12).toDouble();

/// Early reflections of a small room added to [x] (ms, gain).
List<double> room(List<double> x, int rate, List<(double, double)> taps) {
  final y = List<double>.of(x);
  for (final (ms, g) in taps) {
    final d = (rate * ms / 1000).round();
    for (var i = d; i < x.length; i++) {
      y[i] += x[i - d] * g;
    }
  }
  return y;
}

// ---------------------------------------------------------------------------
// Drums (Paula at 26 kHz)
// ---------------------------------------------------------------------------

SampleData _drum(String name, List<double> x, {double peak = 0.97}) =>
    SampleData(name, to8(x, peak: peak), drumRate, root: rootNote);

/// A kick: a [f0] Hz body with a pitch drop from [f0] + [sweep], a beater
/// click, saturated.
SampleData kick(
  String name, {
  double f0 = 52,
  double sweep = 135,
  double sweepT = 0.028,
  double decay = 0.19,
  double click = 0.45,
  double drive = 2.2,
  double lpHz = 5000,
  double len = 0.42,
  int seed = 7,
}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  var phase = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    final f = f0 + sweep * math.exp(-t / sweepT);
    phase += f / drumRate;
    final body = math.sin(2 * math.pi * phase) * math.exp(-t / decay);
    final c = rng.next() * math.exp(-t / 0.0018) * click;
    x.add(tanh((body + c) * drive));
  }
  final y = lp(x, lpHz, drumRate);
  fadeEnd(y, drumRate, 50);
  rise(y, 10);
  return _drum(name, y);
}

/// A snare: drum tones, wires, the stick's crack, a room.
SampleData snare(
  String name, {
  double tone = 180,
  double tone2 = 335,
  double crackHz = 2100,
  double crack = 2.2,
  double wires = 1.1,
  double wiresHz = 1200,
  double wireDecay = 0.075,
  double len = 0.36,
  double lpHz = 9000,
  double tail = 0.12,
  double drive = 1.3,
  List<(double, double)> taps = const [(9, 0.32), (17, 0.22), (29, 0.16)],
  int seed = 11,
}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final w = hp(noise, wiresHz, drumRate);
  final cr = bp(noise, crackHz, 1.2, drumRate);
  var p1 = 0.0, p2 = 0.0;
  final dry = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    p1 += (tone + 50 * math.exp(-t / 0.008)) / drumRate;
    p2 += tone2 / drumRate;
    final body =
        (math.sin(2 * math.pi * p1) * 0.9 + math.sin(2 * math.pi * p2) * 0.3) *
        math.exp(-t / 0.05);
    final snap =
        w[i] * wires * math.exp(-t / wireDecay) +
        cr[i] * crack * math.exp(-t / 0.012);
    dry.add(body + snap);
  }
  final x = room(dry, drumRate, taps);
  final tl = lp(hp(noise, 600, drumRate), 6000, drumRate);
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x[i] = tanh((x[i] + tl[i] * tail * math.exp(-t / 0.11)) * drive);
  }
  final y = lp(x, lpHz, drumRate);
  fadeEnd(y, drumRate, 40);
  rise(y, 8);
  return _drum(name, y);
}

/// A brush tapped on the snare: a soft "tsh" with a little drum under it.
SampleData brushTap() {
  const len = 0.22;
  final n = (drumRate * len).round();
  final rng = Rng(23);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final hiss = lp(hp(noise, 2200, drumRate), 9000, drumRate);
  final x = <double>[];
  var ph = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    // The bristles land over a few milliseconds.
    final env = t < 0.004 ? t / 0.004 : math.exp(-(t - 0.004) / 0.055);
    ph += 190 / drumRate;
    x.add(
      hiss[i] * env * 1.4 +
          math.sin(2 * math.pi * ph) * 0.35 * math.exp(-t / 0.04),
    );
  }
  final y = room(x, drumRate, const [(11, 0.25), (23, 0.15)]);
  fadeEnd(y, drumRate, 30);
  return _drum('Brush Tap', y);
}

/// A brush swept round the head for [beats] beats at [bpm]: a swelling
/// "shhh" that swirls (the brush's speed changes as it turns).
SampleData brushSweep(double bpm, {double beats = 2}) {
  final len = beats * 60 / bpm;
  final n = (drumRate * len).round();
  final rng = Rng(29);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final band = lp(hp(noise, 1800, drumRate), 7000, drumRate);
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final u = i / n;
    final swirl = 0.65 + 0.35 * math.sin(2 * math.pi * (u * beats * 1.0));
    final env = math.sin(math.pi * math.min(1.0, u * 1.15)).clamp(0.0, 1.0);
    x.add(band[i] * env * swirl);
  }
  fadeEnd(x, drumRate, 60);
  rise(x, 200);
  return _drum('Brush Sweep', x, peak: 0.8);
}

/// A jingle stick (a little sleigh bell shaken once): bright, inharmonic
/// bells that land a few ms apart.
SampleData jingle() {
  const len = 0.24;
  final n = (drumRate * len).round();
  final rng = Rng(53);
  final x = List<double>.filled(n, 0);
  const bells = [5200.0, 6150.0, 7030.0, 8210.0, 9370.0, 6620.0];
  for (var b = 0; b < bells.length; b++) {
    final start = (rng.unit() * 0.018 * drumRate).round();
    final f = bells[b] * (1 + rng.next() * 0.01);
    for (var i = start; i < n; i++) {
      final t = (i - start) / drumRate;
      x[i] += math.sin(2 * math.pi * f * t) * math.exp(-t / 0.05) * 0.5;
    }
  }
  final noise = hp([for (var i = 0; i < n; i++) rng.next()], 6000, drumRate);
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x[i] += noise[i] * 0.4 * math.exp(-t / 0.03);
  }
  fadeEnd(x, drumRate, 40);
  rise(x, 6);
  return _drum('Jingle Stick', x);
}

/// A hollow knock (a woodblock, or a knock on a big wooden door).
SampleData knock() {
  const len = 0.16;
  final n = (drumRate * len).round();
  final rng = Rng(61);
  final imp = [
    for (var i = 0; i < n; i++) i < 30 ? rng.next() * math.exp(-i / 6) : 0.0,
  ];
  final a = bp(imp, 720, 14, drumRate);
  final b = bp(imp, 1630, 10, drumRate);
  final c = bp(imp, 310, 8, drumRate);
  final x = [for (var i = 0; i < n; i++) a[i] * 1.0 + b[i] * 0.5 + c[i] * 0.8];
  fadeEnd(x, drumRate, 30);
  return _drum('Knock', x);
}

/// Hats from the six detuned squares plus noise; [decay] in seconds.
SampleData hat(
  String name, {
  double decay = 0.028,
  double len = 0.11,
  int seed = 3,
  double hpHz = 6500,
}) {
  final n = (drumRate * len).round();
  const freqs = [317.0, 465.0, 563.0, 798.0, 822.0, 1218.0];
  final rng = Rng(seed);
  final m = [
    for (var i = 0; i < n; i++)
      () {
        var s = 0.0;
        for (final f in freqs) {
          s += ((i * f * 1.7 / drumRate) % 1) < 0.5 ? 1 : -1;
        }
        return s / 6 * 0.5 + rng.next() * 0.7;
      }(),
  ];
  var x = hp(hp(m, hpHz, drumRate), 4000, drumRate);
  x = [for (var i = 0; i < n; i++) x[i] * math.exp(-(i / drumRate) / decay)];
  fadeEnd(x, drumRate, math.min(80, len * 400));
  rise(x, 4);
  return _drum(name, x);
}

/// A crash for the big hits.
SampleData crash() {
  const len = 1.3;
  final n = (drumRate * len).round();
  final rng = Rng(83);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  var x = hp(noise, 3500, drumRate);
  final ring = bp(noise, 5200, 3, drumRate);
  x = [
    for (var i = 0; i < n; i++)
      () {
        final t = i / drumRate;
        final env =
            (t < 0.003 ? t / 0.003 : 1.0) *
            (0.55 * math.exp(-t / 0.06) + 0.45 * math.exp(-t / 0.55));
        return (x[i] + ring[i] * 0.8) * env;
      }(),
  ];
  x = lp(x, 11000, drumRate);
  fadeEnd(x, drumRate, 300);
  return _drum('Crash', x);
}

// ---------------------------------------------------------------------------
// Instruments of our records (time-domain voices)
// ---------------------------------------------------------------------------

/// A voice of a record: frequency, time since the strike, velocity and how
/// long the key is held (seconds).
typedef RecVoice = double Function(double f, double t, double vel, double held);

double _rel(double t, double held, double r) =>
    t < held ? 1.0 : math.exp(-(t - held) / r);

double recRhodes(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final idx = (1.1 * math.exp(-t / 0.22) + 0.22) * (0.6 + 0.4 * vel);
  final env = math.exp(-t / 1.6) * (0.75 + 0.25 * math.exp(-t / 0.12)) * vel;
  final bell = math.sin(w * 14) * math.exp(-t / 0.025) * 0.12 * vel;
  final r = t < 0.002 ? t / 0.002 : 1.0;
  return (math.sin(w + math.sin(w) * idx) + bell) *
      env *
      r *
      _rel(t, held, 0.15);
}

/// Celesta: hammered steel bars over wooden resonators: a pure tone, a
/// quickly dying metallic tink.
double recCelesta(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final env = math.exp(-t / 0.9) * (t < 0.0015 ? t / 0.0015 : 1.0) * vel;
  return (math.sin(w) +
          0.18 * math.sin(2 * w) * math.exp(-t / 0.2) +
          0.22 * math.sin(4.07 * w) * math.exp(-t / 0.03)) *
      env;
}

/// Glockenspiel: bright, ringing, the bar's inharmonic partials.
double recGlock(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final env = math.exp(-t / 1.8) * (t < 0.001 ? t / 0.001 : 1.0) * vel;
  return (math.sin(w) +
          0.35 * math.sin(2.76 * w) * math.exp(-t / 0.35) +
          0.15 * math.sin(5.4 * w) * math.exp(-t / 0.07)) *
      env;
}

double recVibe(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final env = math.exp(-t / 1.3) * (t < 0.002 ? t / 0.002 : 1.0) * vel;
  final trem = 0.78 + 0.22 * math.sin(2 * math.pi * 5.2 * t);
  return (math.sin(w) +
          0.25 * math.sin(4 * w) * math.exp(-t / 0.25) +
          0.08 * math.sin(10 * w) * math.exp(-t / 0.05)) *
      env *
      trem;
}

/// A string section: three detuned, soft saws with a slow bow attack.
double recStrings(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  final att = t < 0.18 ? math.pow(t / 0.18, 1.5).toDouble() : 1.0;
  var v = 0.0;
  for (final d in const [-0.006, 0.0, 0.0071]) {
    final w = 2 * math.pi * f * (1 + d) * t;
    for (var h = 1; h <= 8; h++) {
      if (f * h > 7000) break;
      v += math.sin(w * h + d * 400 * h) / math.pow(h, 1.6);
    }
  }
  return v / 3 * att * vel * _rel(t, held, 0.25);
}

/// An old upright piano, a little out of tune with itself (each note's
/// strings beat), hammer thump included.
double recPiano(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  var v = 0.0;
  for (final d in const [-0.0035, 0.0042]) {
    final w = 2 * math.pi * f * (1 + d) * t;
    for (var h = 1; h <= 9; h++) {
      if (f * h > 8000) break;
      v +=
          math.sin(w * h * (1 + 0.0004 * h * h)) *
          math.exp(-t * (0.9 + h * 0.7)) /
          h;
    }
  }
  final thump = math.sin(2 * math.pi * 90 * t) * math.exp(-t / 0.015) * 0.4;
  final r = t < 0.002 ? t / 0.002 : 1.0;
  return (v * 0.5 + thump) * vel * r * _rel(t, held, 0.2);
}

/// A drawbar organ (8', 4', 2 2/3', 2') through a slow rotary speaker.
double recOrgan(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final rot = 0.85 + 0.15 * math.sin(2 * math.pi * 0.8 * t);
  final v =
      math.sin(w) +
      0.6 * math.sin(2 * w) +
      0.35 * math.sin(3 * w) +
      0.25 * math.sin(4 * w) +
      0.12 * math.sin(6 * w);
  final att = t < 0.008 ? t / 0.008 : 1.0;
  return v * 0.5 * rot * att * vel * _rel(t, held, 0.06);
}

/// A brass section stab: detuned saws through a horn's formant, a fast
/// "blat" of brightness at the front.
double recBrass(double f, double t, double vel, double held) {
  if (t < 0) return 0;
  var v = 0.0;
  final bright = 0.45 + 0.55 * math.exp(-t / 0.08);
  for (final d in const [-0.004, 0.0035]) {
    final w = 2 * math.pi * f * (1 + d) * t;
    for (var h = 1; h <= 12; h++) {
      final fh = f * h;
      if (fh > 7500) break;
      final formant = 0.35 + math.exp(-math.pow((fh - 1300) / 800, 2));
      v += math.sin(w * h) / h * formant * math.pow(bright, (h - 1) * 0.35);
    }
  }
  final att = t < 0.012 ? t / 0.012 : 1.0;
  return v * 0.5 * att * vel * _rel(t, held, 0.07);
}

/// One strike on a record: [notes] at [beat], held [beats].
class Strike {
  const Strike(
    this.beat,
    this.notes,
    this.voice, {
    this.vel = 0.7,
    this.gain = 0.3,
    this.beats = 8,
    this.roll = 0.0,
  });
  final double beat;
  final List<int> notes;
  final RecVoice voice;
  final double vel, gain, beats;

  /// Seconds between the notes of a rolled chord (lowest first).
  final double roll;
}

/// One chop of our record at [bpm]: [strikes] rendered over [beats] beats
/// (it ends in silence), then cut like a producer would: the bass filtered
/// out ([hpHz]), the top of an old pressing ([lpHz]), a little saturation.
/// [reverse] plays it backwards (a "rewind" ghost).
SampleData recordChop(
  String name,
  List<Strike> strikes, {
  required double bpm,
  required int root,
  double beats = 2,
  double hpHz = 170,
  double lpHz = 7000,
  double drive = 1.6,
  bool reverse = false,
  int rate = chopRate,
}) {
  final beat = 60 / bpm;
  final len = beats * beat - 0.05;
  final n = (rate * len).round();
  final x = List<double>.filled(n, 0);
  for (final s in strikes) {
    final sorted = [...s.notes]..sort();
    for (var k = 0; k < sorted.length; k++) {
      final f = mtof(sorted[k]);
      final t0 = s.beat * beat + k * s.roll;
      final held = s.beats * beat;
      for (var i = (t0 * rate).floor().clamp(0, n); i < n; i++) {
        x[i] += s.voice(f, i / rate - t0, s.vel, held) * s.gain;
      }
    }
  }
  var y = room(x, rate, const [(23, 0.18), (37, 0.12)]);
  y = hp(hp(y, hpHz, rate), hpHz * 0.7, rate);
  y = lp(lp(y, lpHz, rate), lpHz * 1.3, rate);
  y = [for (final v in y) tanh(v * drive) / drive];
  fadeEnd(y, rate, 140);
  rise(y, 12);
  if (reverse) {
    y = y.reversed.toList();
    rise(y, 400);
    fadeEnd(y, rate, 30);
  }
  return SampleData(name, to8(y), rate, root: root);
}

// ---------------------------------------------------------------------------
// Turntable
// ---------------------------------------------------------------------------

/// The stab a DJ scratches, made from [voice] playing [notes] (0.42 s).
List<double> stabOf(
  RecVoice voice,
  List<int> notes, {
  double hpHz = 300,
  double lpHz = 6000,
}) {
  const len = 0.42;
  const rate = chopRate;
  final n = (rate * len).round();
  final x = List<double>.filled(n, 0);
  for (final note in notes) {
    final f = mtof(note);
    for (var i = 0; i < n; i++) {
      x[i] += voice(f, i / rate, 0.8, 0.25) * 0.3;
    }
  }
  var y = hp(x, hpHz, rate);
  y = lp(y, lpHz, rate);
  fadeEnd(y, rate, 60);
  return y;
}

double _readAt(List<double> s, double pos) {
  if (pos < 0 || pos >= s.length - 1) return 0;
  final i = pos.floor();
  final f = pos - i;
  return s[i] + (s[i + 1] - s[i]) * f;
}

class _Stroke {
  const _Stroke(this.beats, this.from, this.to, [this.fader]);
  final double beats, from, to;
  final bool Function(double u)? fader;
}

List<_Stroke> _strokes(String name) {
  const a = 0.26;
  bool clicks(double u) => !((u > 0.3 && u < 0.38) || (u > 0.62 && u < 0.7));
  return switch (name) {
    'baby' => const [_Stroke(0.5, 0, a), _Stroke(0.5, a, 0)],
    'chirp' => [
      _Stroke(0.25, 0, a, (u) => u < 0.55),
      _Stroke(0.25, a, 0, (u) => u > 0.45),
      _Stroke(0.25, 0, a, (u) => u < 0.55),
      _Stroke(0.25, a, 0, (u) => u > 0.45),
    ],
    'transform' => [
      _Stroke(1, 0, 0.36, (u) => (u * 8).floor().isEven),
      _Stroke(1, 0.36, 0, (u) => (u * 6).floor().isEven),
    ],
    'flare' => [_Stroke(0.5, 0, a, clicks), _Stroke(0.5, a, 0, clicks)],
    'tear' => const [
      _Stroke(0.25, 0, a * 0.5),
      _Stroke(0.25, a * 0.5, a),
      _Stroke(0.5, a, 0),
    ],
    'stab' => [_Stroke(0.25, 0, a), _Stroke(0.75, a, 0, (u) => false)],
    // Quick cuts: two forward stabs on the 16ths, faded out on the way back.
    'cut' => [
      _Stroke(0.25, 0, a * 0.6),
      _Stroke(0.25, a * 0.6, 0, (u) => false),
      _Stroke(0.25, 0, a * 0.6),
      _Stroke(0.25, a * 0.6, 0, (u) => false),
    ],
    // A slow drag back and forth (a ghostly moan of the stab).
    'drag' => const [_Stroke(1, 0, 0.18), _Stroke(1, 0.18, 0)],
    _ => throw ArgumentError(name),
  };
}

/// A scratch routine of [stab] baked into an Amiga sample at [bpm].
SampleData scratchOf(
  String name,
  List<double> stab,
  double bpm, {
  String label = '',
}) {
  final beat = 60 / bpm;
  final strokes = _strokes(name);
  final rng = Rng(name.codeUnits.fold(5, (a, c) => a * 31 + c) & 0xffff);
  final out = <double>[];
  var fade = 0.0, hiss = 0.0;
  for (final k in strokes) {
    final dur = k.beats * beat;
    final n = (dur * chopRate).round();
    for (var i = 0; i < n; i++) {
      final u = i / n;
      final e = 0.5 - 0.5 * math.cos(math.pi * u);
      final pos = (k.from + (k.to - k.from) * e) * chopRate;
      final speed =
          ((k.to - k.from) * math.pi / 2 * math.sin(math.pi * u) / dur).abs();
      final target = (k.fader?.call(u) ?? true) ? 1.0 : 0.0;
      fade += (target - fade) * 0.2;
      hiss += (rng.next() - hiss) * 0.5;
      out.add((_readAt(stab, pos) + hiss * 0.05 * speed.clamp(0, 3)) * fade);
    }
  }
  final y = hp(out, 80, chopRate);
  fadeEnd(y, chopRate, 20);
  final cap = '${name[0].toUpperCase()}${name.substring(1)}';
  return SampleData('Scratch $cap$label', to8(y), chopRate, root: rootNote);
}

/// A door (or a floorboard) creaking: stick-slip pulses whose rate drifts,
/// each ringing the wood's resonances.
SampleData creak({double seconds = 1.3}) {
  const rate = chopRate;
  final n = (rate * seconds).round();
  final rng = Rng(101);
  final imp = List<double>.filled(n, 0);
  var pos = 0.0;
  while (pos < n) {
    final u = pos / n;
    // 35 Hz .. 140 Hz .. 60 Hz: the hinge speeds up, then drags.
    final hz = 35 + 105 * math.sin(math.pi * math.pow(u, 0.7)) + rng.next() * 6;
    final amp =
        math.sin(math.pi * u).clamp(0.0, 1.0) * (0.7 + 0.3 * rng.unit());
    imp[pos.floor()] = amp;
    pos += rate / hz;
  }
  final a = bp(imp, 480, 9, rate);
  final b = bp(imp, 1150, 12, rate);
  final c = bp(imp, 2600, 10, rate);
  final x = [for (var i = 0; i < n; i++) a[i] + b[i] * 0.7 + c[i] * 0.35];
  rise(x, 300);
  fadeEnd(x, rate, 120);
  return SampleData('Creak', to8(x, peak: 0.9), rate, root: rootNote);
}

// ---------------------------------------------------------------------------
// SNES samples
// ---------------------------------------------------------------------------

/// A round fingered electric bass: a warm, nearly sine tone with a soft
/// finger "puh"; root A-2 (11 cycles = 3200 samples).
SampleData roundBassSample() {
  const f = 110.0;
  const attack = 6400, loopLen = 3200;
  const tl = attack / snesRate;
  final rng = Rng(37);
  final thump = lp(
    [for (var i = 0; i < attack; i++) rng.next()],
    300,
    snesRate,
  );
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final t = i / snesRate;
    final tt = math.min(t, tl);
    final w = 2 * math.pi * f * t;
    var v =
        math.sin(w) +
        0.42 * math.sin(2 * w) * math.exp(-tt * 1.5) +
        0.2 * math.sin(3 * w) * math.exp(-tt * 3) +
        0.08 * math.sin(4 * w) * math.exp(-tt * 5) +
        0.12 * math.sin(2 * w + 1) * 0.0;
    if (i < attack) v += thump[i] * 3 * math.exp(-t / 0.01);
    x.add(v);
  }
  rise(x, 24);
  return SampleData(
    'Round Bass',
    to8(x),
    snesRate,
    root: 45,
    loop: attack,
  ).copyWith(attackRate: 15, decayRate: 4, sustainLevel: 5, sustainRate: 14);
}

/// Celesta: the tink and the second harmonic die in the attack, then whole
/// cycles of the bar's tone loop; the S-DSP decays it quickly, as a
/// celesta's short bars do.
SampleData celestaSample() {
  const attack = 4800, loopLen = 800;
  const f = 440.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v =
        math.sin(w) +
        0.16 * math.sin(2 * w) * math.exp(-t / 0.04) +
        0.02 * math.sin(2 * w);
    if (i < attack) {
      // 4.07 x f is inharmonic, so it must be gone before the loop.
      v += 0.3 * math.sin(4.07 * w) * math.exp(-tt / 0.012);
    }
    x.add(v);
  }
  rise(x, 8);
  return SampleData(
    'Celesta',
    to8(x),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 3,
    sustainLevel: 2,
    sustainRate: 17,
    echo: true,
  );
}

/// Glockenspiel, root A-6 (44 cycles = 800 samples), so the S-DSP's 4x
/// pitch limit is no limit; long ring.
SampleData glockSample() {
  const attack = 4800, loopLen = 800;
  const f = 1760.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = math.sin(w);
    if (i < attack) {
      v +=
          0.4 * math.sin(2.76 * w) * math.exp(-tt / 0.03) +
          0.2 * math.sin(5.4 * w) * math.exp(-tt / 0.008);
    }
    x.add(v);
  }
  rise(x, 4);
  return SampleData(
    'Glockenspiel',
    to8(x),
    snesRate,
    root: rootNote + 24,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 1,
    sustainLevel: 3,
    sustainRate: 12,
    echo: true,
  );
}

/// An airy ensemble pad: three voices 20 cents apart, each a whole number
/// of cycles in the 6400-sample loop (88 +- 1 cycles of A-4), soft
/// harmonics and a breath of "air" (high partials at random phases, also
/// whole cycles), so the whole sample is one seamless loop.
SampleData airyPadSample() {
  const loopLen = 6400;
  final rng = Rng(211);
  final x = List<double>.filled(loopLen, 0);
  for (final cycles in const [87, 88, 89]) {
    final ph = rng.unit() * 2 * math.pi;
    for (var h = 1; h <= 10; h++) {
      final amp = 1 / math.pow(h, 1.8) * (h == 2 ? 1.3 : 1);
      final k = cycles * h;
      final p = ph * h + rng.unit();
      for (var i = 0; i < loopLen; i++) {
        x[i] += amp * math.sin(2 * math.pi * k * i / loopLen + p);
      }
    }
  }
  // Air: 60 partials between 4 and 9 kHz at random phases.
  for (var j = 0; j < 60; j++) {
    final k = (4000 + rng.unit() * 5000) * loopLen ~/ snesRate;
    final p = rng.unit() * 2 * math.pi;
    for (var i = 0; i < loopLen; i++) {
      x[i] += 0.035 * math.sin(2 * math.pi * k * i / loopLen + p);
    }
  }
  return SampleData(
    'Airy Pad',
    to8(x, peak: 0.9),
    snesRate,
    root: rootNote,
    loop: 0,
  ).copyWith(
    attackRate: 5,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}
