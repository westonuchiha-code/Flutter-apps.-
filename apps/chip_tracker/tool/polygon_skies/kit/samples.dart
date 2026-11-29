// Samples for "Polygon Skies", synthesized here (no outside recordings):
//
// * Amiga drums at 26 kHz (Paula period 136, the SP-1200's own rate),
//   8-bit and dusty: a punchy kick, a snare with a little room, rimshot,
//   loose hats, shaker.
// * "Record" chops for the Amiga: our own jazz record (Rhodes chords with
//   a vibraphone on top, high-passed the way producers filtered the bass
//   out of a loop, band-limited and lightly saturated like vinyl), one per
//   chord, at 16.7 kHz.
// * Turntable scratches of a horn stab (a virtual record pushed and pulled
//   by a hand, with a crossfader), and a looped vinyl crackle.
// * SNES instruments in the size its 64 KB sound RAM allows (short attacks
//   plus a loop of whole cycles, as SNES composers did, BRR-encoded by the
//   app): upright bass, vibraphone, Harmon-muted trumpet, flute.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/model/song.dart';

/// Paula clock (PAL) and the periods the samples are made for.
const paulaClock = 3546895;

/// Period 136: 26080 Hz, the SP-1200's sample rate.
const drumRate = paulaClock ~/ 136;

/// Period 212: 16730 Hz, for the record chops and scratches.
const chopRate = paulaClock ~/ 212;

/// Period 403: 8801 Hz, for the crackle (it has nothing up high).
const crackleRate = paulaClock ~/ 403;

/// SNES samples are made at the S-DSP's own 32 kHz (no resampling).
const snesRate = 32000;

/// Root note of the SNES melodic samples: A-4 (440 Hz), so 11 cycles are
/// exactly 800 samples at 32 kHz and loops close on whole cycles.
const rootNote = 69;

/// The beat the chops and scratches are made for (90 BPM).
const beatSeconds = 60 / 90;

Int8List _to8(List<double> x, {double peak = 0.97}) {
  var m = 1e-9;
  for (final v in x) {
    m = math.max(m, v.abs());
  }
  final g = peak / m;
  return Int8List.fromList([
    for (final v in x) (v * g * 127).round().clamp(-128, 127),
  ]);
}

class _Rng {
  _Rng(this._s);
  int _s;

  /// -1..1.
  double next() {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s / 0x3fffffff - 1;
  }

  /// 0..1.
  double unit() => (next() + 1) / 2;
}

/// Fades the last [ms] milliseconds to zero (one-shots end in silence).
void _fadeEnd(List<double> x, int rate, double ms) {
  final n = math.min(x.length, (rate * ms / 1000).round());
  for (var i = 0; i < n; i++) {
    x[x.length - 1 - i] *= i / n;
  }
}

/// A short rise so a hit never starts on a jump.
void _rise(List<double> x, int samples) {
  for (var i = 0; i < samples && i < x.length; i++) {
    x[i] *= i / samples;
  }
}

List<double> _hp(List<double> x, double hz, int rate) {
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

List<double> _lp(List<double> x, double hz, int rate) {
  final a = 1 - math.exp(-2 * math.pi * hz / rate);
  var y = 0.0;
  return [for (final v in x) y += (v - y) * a];
}

/// A two-pole resonant band-pass (for snare crack, rim and formants).
List<double> _bp(List<double> x, double hz, double q, int rate) {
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

double _tanh(double x) {
  final e = math.exp(2 * x.clamp(-9.0, 9.0));
  return (e - 1) / (e + 1);
}

double _mtof(num n) => 440 * math.pow(2, (n - 69) / 12).toDouble();

// ---------------------------------------------------------------------------
// Amiga drums (SP-1200 rate)
// ---------------------------------------------------------------------------

SampleData _drum(String name, List<double> x, {double peak = 0.97}) =>
    SampleData(name, _to8(x, peak: peak), drumRate, root: rootNote);

/// A short, punchy boom bap kick: a 52 Hz body with a fast pitch drop and
/// a beater click, pushed into soft saturation.
SampleData kickSample() {
  const len = 0.42;
  final n = (drumRate * len).round();
  final rng = _Rng(7);
  var phase = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    final f = 52 + 135 * math.exp(-t / 0.028);
    phase += f / drumRate;
    final body = math.sin(2 * math.pi * phase) * math.exp(-t / 0.19);
    final click = rng.next() * math.exp(-t / 0.0018) * 0.45;
    x.add(_tanh((body + click) * 2.2));
  }
  final y = _lp(x, 5000, drumRate);
  _fadeEnd(y, drumRate, 50);
  _rise(y, 10);
  return _drum('Dusty Kick', y);
}

/// A cracking snare with some body and a small room (a few early
/// reflections and a short tail, as if sampled off a record).
SampleData snareSample() {
  const len = 0.36;
  final n = (drumRate * len).round();
  final rng = _Rng(11);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final wires = _hp(noise, 1200, drumRate);
  final crack = _bp(noise, 2100, 1.2, drumRate);
  var p1 = 0.0, p2 = 0.0;
  final dry = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    p1 += (180 + 50 * math.exp(-t / 0.008)) / drumRate;
    p2 += 335 / drumRate;
    final tone =
        (math.sin(2 * math.pi * p1) * 0.9 + math.sin(2 * math.pi * p2) * 0.3) *
        math.exp(-t / 0.05);
    final snap =
        wires[i] * 1.1 * math.exp(-t / 0.075) +
        crack[i] * 2.2 * math.exp(-t / 0.012);
    dry.add(tone + snap);
  }
  // The room: early reflections, then a soft tail.
  final x = List<double>.of(dry);
  for (final (ms, g) in [(9.0, 0.32), (17.0, 0.22), (29.0, 0.16)]) {
    final d = (drumRate * ms / 1000).round();
    for (var i = d; i < n; i++) {
      x[i] += dry[i - d] * g;
    }
  }
  final tail = _lp(_hp(noise, 600, drumRate), 6000, drumRate);
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x[i] = _tanh((x[i] + tail[i] * 0.12 * math.exp(-t / 0.11)) * 1.3);
  }
  _fadeEnd(x, drumRate, 40);
  _rise(x, 8);
  return _drum('Dusty Snare', x);
}

/// A rimshot (side stick): a woody click with a ringing knock.
SampleData rimSample() {
  const len = 0.12;
  final n = (drumRate * len).round();
  final rng = _Rng(4);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final b = _bp(noise, 2600, 3, drumRate);
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x.add(
      (b[i] * 2.4 +
              math.sin(2 * math.pi * 830 * t) * 0.7 +
              math.sin(2 * math.pi * 1660 * t) * 0.25) *
          math.exp(-t / 0.014),
    );
  }
  _fadeEnd(x, drumRate, 15);
  _rise(x, 4);
  return _drum('Rimshot', x);
}

List<double> _metal(int n, int seed) {
  // Six detuned square waves (the classic analog hi-hat recipe) plus noise.
  const freqs = [317.0, 465.0, 563.0, 798.0, 822.0, 1218.0];
  final rng = _Rng(seed);
  return [
    for (var i = 0; i < n; i++)
      () {
        var s = 0.0;
        for (final f in freqs) {
          s += ((i * f * 1.7 / drumRate) % 1) < 0.5 ? 1 : -1;
        }
        return s / 6 * 0.5 + rng.next() * 0.7;
      }(),
  ];
}

/// Loose hats: the closed one is left to ring a little.
SampleData hatSample({bool open = false}) {
  final len = open ? 0.45 : 0.11;
  final n = (drumRate * len).round();
  var x = _hp(_hp(_metal(n, open ? 5 : 3), 6500, drumRate), 4000, drumRate);
  final decay = open ? 0.15 : 0.028;
  x = [for (var i = 0; i < n; i++) x[i] * math.exp(-(i / drumRate) / decay)];
  _fadeEnd(x, drumRate, open ? 80 : 20);
  _rise(x, 4);
  return _drum(open ? 'Open Hat' : 'Hat', x);
}

SampleData shakerSample() {
  const len = 0.11;
  final n = (drumRate * len).round();
  final rng = _Rng(41);
  var x = _hp([for (var i = 0; i < n; i++) rng.next()], 5000, drumRate);
  x = _lp(x, 10000, drumRate);
  x = [
    for (var i = 0; i < n; i++)
      () {
        final t = i / drumRate;
        final env = t < 0.018 ? t / 0.018 : math.exp(-(t - 0.018) / 0.03);
        return x[i] * env;
      }(),
  ];
  _fadeEnd(x, drumRate, 12);
  return _drum('Shaker', x);
}

// ---------------------------------------------------------------------------
// The record: Rhodes and vibes, chopped
// ---------------------------------------------------------------------------

/// A suitcase Rhodes note: a sine phase-modulated by its own pitch (the
/// tine's bark fades as it rings), and a bell click.
double _rhodes(double f, double t, double vel) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final idx = (1.1 * math.exp(-t / 0.22) + 0.22) * (0.6 + 0.4 * vel);
  final env = math.exp(-t / 1.6) * (0.75 + 0.25 * math.exp(-t / 0.12)) * vel;
  final bell = math.sin(w * 14) * math.exp(-t / 0.025) * 0.12 * vel;
  final rise = t < 0.002 ? t / 0.002 : 1.0;
  return (math.sin(w + math.sin(w) * idx) + bell) * env * rise;
}

/// A vibraphone note (for the record): fundamental with the 4th and 10th
/// partials of a tuned bar, the motor's tremolo.
double _vibe(double f, double t, double vel) {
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

/// One chop of our jazz record: [chord] (MIDI notes) struck on the beat,
/// the top two notes answered on the swung "and" (the top one stepping up
/// to [answer]), a vibraphone doubling the top. Then cut like a producer
/// would: bass filtered out, top end of an old pressing, a little
/// saturation. It lasts just under two beats and ends in silence.
SampleData chopSample(String name, List<int> chord, int answer, int root) {
  const len = beatSeconds * 2 - 0.05;
  final n = (chopRate * len).round();
  final top = chord.reduce(math.max);
  final second = (chord.toList()..sort())[chord.length - 2];
  const tAnswer = beatSeconds * 0.6;
  const tRestrike = beatSeconds * 1.6;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / chopRate;
    var v = 0.0;
    for (final c in chord) {
      // A rolled chord: the left hand a hair early.
      final roll = c < 60 ? 0.0 : 0.008;
      v += _rhodes(_mtof(c), t - roll, c == top ? 0.9 : 0.7) * 0.32;
    }
    v += _rhodes(_mtof(answer), t - tAnswer, 0.55) * 0.3;
    v += _rhodes(_mtof(second), t - tAnswer, 0.45) * 0.25;
    v += _rhodes(_mtof(top), t - tRestrike, 0.5) * 0.28;
    v += _vibe(_mtof(top + 12), t, 0.6) * 0.18;
    v += _vibe(_mtof(answer + 12), t - tAnswer, 0.45) * 0.14;
    x.add(v);
  }
  // A room on the record (two quiet reflections).
  final room = List<double>.of(x);
  for (final (ms, g) in [(23.0, 0.18), (37.0, 0.12)]) {
    final d = (chopRate * ms / 1000).round();
    for (var i = d; i < n; i++) {
      room[i] += x[i - d] * g;
    }
  }
  var y = _hp(_hp(room, 170, chopRate), 120, chopRate);
  y = _lp(_lp(y, 7000, chopRate), 9000, chopRate);
  y = [for (final v in y) _tanh(v * 1.6) / 1.6];
  _fadeEnd(y, chopRate, 140);
  _rise(y, 12);
  return SampleData(name, _to8(y), chopRate, root: root);
}

// ---------------------------------------------------------------------------
// Turntable
// ---------------------------------------------------------------------------

/// The stab the DJ scratches: a muted horn chord, short.
List<double> _hornStab() {
  const len = 0.42;
  final n = (chopRate * len).round();
  final x = List<double>.filled(n, 0);
  for (final note in [65, 69, 72, 75]) {
    for (final det in [-0.07, 0.06]) {
      final f = _mtof(note + det);
      var ph = 0.0;
      for (var i = 0; i < n; i++) {
        final t = i / chopRate;
        ph += f / chopRate;
        final saw = 2 * (ph - ph.floorToDouble()) - 1;
        final env = (t < 0.015 ? t / 0.015 : 1) * math.exp(-t / 0.18);
        x[i] += saw * env * 0.2;
      }
    }
  }
  var y = _bp(x, 1400, 0.8, chopRate);
  y = _hp(y, 300, chopRate);
  _fadeEnd(y, chopRate, 60);
  return y;
}

double _readAt(List<double> s, double pos) {
  if (pos < 0 || pos >= s.length - 1) return 0;
  final i = pos.floor();
  final f = pos - i;
  return s[i] + (s[i + 1] - s[i]) * f;
}

/// One hand movement: from [from] to [to] seconds into the stab over
/// [beats] beats, the crossfader open where [fader] says.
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
    _ => throw ArgumentError(name),
  };
}

/// A scratch routine baked into an Amiga sample (as MOD musicians sampled
/// their DJ): the record follows the hand along eased curves, its speed
/// bends the pitch, vinyl friction hisses with it, the fader cuts it.
SampleData scratchSample(String name) {
  final stab = _hornStab();
  final strokes = _strokes(name);
  final rng = _Rng(name.codeUnits.fold(5, (a, c) => a * 31 + c) & 0xffff);
  final out = <double>[];
  var fade = 0.0;
  var hiss = 0.0;
  for (final k in strokes) {
    final dur = k.beats * beatSeconds;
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
      final v = _readAt(stab, pos) + hiss * 0.05 * speed.clamp(0, 3);
      out.add(v * fade);
    }
  }
  final y = _hp(out, 80, chopRate);
  _fadeEnd(y, chopRate, 20);
  return SampleData(
    'Scratch ${name[0].toUpperCase()}${name.substring(1)}',
    _to8(y),
    chopRate,
    root: rootNote,
  );
}

/// Vinyl crackle, looped: faint hiss and rumble-free pops of every size
/// (most small, a few loud), four seconds before it repeats.
SampleData crackleSample() {
  const len = 4.0;
  final n = (crackleRate * len).round();
  final rng = _Rng(97);
  final hiss = _lp([for (var i = 0; i < n; i++) rng.next()], 2500, crackleRate);
  final x = [for (final h in hiss) h * 0.05];
  var i = 0;
  while (true) {
    // About 22 pops a second.
    i += 1 + (-math.log(1 - rng.unit() * 0.999) * crackleRate / 22).round();
    if (i >= n - 8) break;
    final size = math.pow(rng.unit(), 3).toDouble() * 0.9 + 0.06;
    final sign = rng.next() < 0 ? -1.0 : 1.0;
    final width = 1 + (rng.unit() * 4).floor();
    for (var k = 0; k < width * 3; k++) {
      x[i + k] += sign * size * math.exp(-k / width) * (k.isEven ? 1 : -0.6);
    }
  }
  final y = _hp(x, 300, crackleRate);
  return SampleData('Vinyl', _to8(y), crackleRate, root: rootNote, loop: 0);
}

// ---------------------------------------------------------------------------
// SNES instruments
// ---------------------------------------------------------------------------

/// Upright bass: a plucked string whose upper harmonics die first, a
/// finger thump; root A-2 (11 cycles = 3200 samples). The S-DSP's decay
/// and sustain rates make the note die away like a real one.
SampleData uprightSample() {
  const f = 110.0;
  const attack = 6400, loopLen = 3200;
  const tl = attack / snesRate;
  final rng = _Rng(19);
  final thump = _lp(
    [for (var i = 0; i < attack; i++) rng.next()],
    250,
    snesRate,
  );
  // Harmonic amplitudes at time t (frozen at the loop start).
  double amp(int h, double t) {
    final tt = math.min(t, tl);
    final body = h == 1 ? 1.0 : (h == 2 ? 0.7 : 0.55 / math.pow(h - 1, 1.3));
    return body * math.exp(-tt * (h - 1) * 2.2) * (h > 1 ? 1 : 1);
  }

  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final t = i / snesRate;
    final w = 2 * math.pi * f * t;
    var v = 0.0;
    for (var h = 1; h <= 14; h++) {
      v += math.sin(w * h) * amp(h, t);
    }
    if (i < attack) {
      v += thump[i] * 6 * math.exp(-t / 0.012);
    }
    x.add(v);
  }
  _rise(x, 24);
  return SampleData(
    'Upright Bass',
    _to8(x),
    snesRate,
    root: 45,
    loop: attack,
  ).copyWith(attackRate: 15, decayRate: 5, sustainLevel: 4, sustainRate: 16);
}

/// Vibraphone: the mallet's bright partials fade in the first 150 ms, then
/// whole cycles of the bar's tone loop; the S-DSP rings it out.
SampleData vibesSample() {
  const attack = 4800, loopLen = 800;
  const f = 440.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = math.sin(w) + math.sin(4 * w) * (0.06 + 0.3 * math.exp(-t / 0.05));
    if (i < attack) {
      v += math.sin(10 * w) * 0.15 * math.exp(-tt / 0.012);
      // (The 10th partial has gone by the loop, so it closes on whole
      // cycles.)
    }
    x.add(v);
  }
  _rise(x, 10);
  return SampleData(
    'Vibraphone',
    _to8(x),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 2,
    sustainLevel: 3,
    sustainRate: 13,
    echo: true,
  );
}

/// A Harmon-muted trumpet: a thin fundamental, a nasal peak around
/// 1.6 kHz and a buzz up top; the lower harmonics speak first.
SampleData trumpetSample() {
  const attack = 1600, loopLen = 800;
  const f = 440.0;
  final rng = _Rng(73);
  final breath = _bp(
    [for (var i = 0; i < attack; i++) rng.next()],
    1800,
    1,
    snesRate,
  );
  double formant(double hz) =>
      0.22 * math.exp(-math.pow((hz - 440) / 300, 2)) +
      math.exp(-math.pow((hz - 1650) / 700, 2)) +
      0.35 * math.exp(-math.pow((hz - 4200) / 1500, 2));
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = 0.0;
    for (var h = 1; h * f < 14000; h++) {
      // Brightness opens over the first 40 ms.
      final open = 1 - math.exp(-t / (0.004 + 0.003 * h));
      v += math.sin(w * h) * formant(h * f) * open / math.sqrt(h);
    }
    if (i < attack) v += breath[i] * 0.5 * math.exp(-tt / 0.02);
    x.add(v);
  }
  _rise(x, 16);
  return SampleData(
    'Muted Trumpet',
    _to8(x, peak: 0.9),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}

/// A soft flute: a breathy "chiff" over the first 50 ms, then 22 looped
/// cycles of an almost pure tone. Its root is A-5 (the S-DSP plays at most
/// 4x a sample's rate, so it reaches the top of the flute).
SampleData fluteSample() {
  const attack = 1600, loopLen = 800;
  const f = 880.0;
  final rng = _Rng(61);
  final breath = _lp(
    _hp([for (var i = 0; i < attack; i++) rng.next()], 1500, snesRate),
    7000,
    snesRate,
  );
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = math.sin(w) + 0.12 * math.sin(2 * w) + 0.05 * math.sin(3 * w);
    if (i < attack) {
      final rise =
          (1 - math.exp(-tt / 0.014)) /
          (1 - math.exp(-attack / snesRate / 0.014));
      v = v * rise + breath[i] * 0.6 * math.exp(-tt / 0.025) * (1 - i / attack);
    }
    x.add(v);
  }
  return SampleData(
    'Flute',
    _to8(x, peak: 0.9),
    snesRate,
    root: rootNote + 12,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}

/// Bytes of S-DSP sound RAM the samples take as BRR (9 bytes per 16).
int brrBytes(Iterable<SampleData> samples) {
  var total = 0;
  for (final s in samples) {
    final n = (s.pcm.length * 32000 / s.rate).floor();
    total += ((n + 15) ~/ 16 + (s.loop < 0 ? 1 : 0)) * 9;
  }
  return total;
}

/// Bytes of Amiga chip RAM the samples take (8-bit, one byte each).
int paulaBytes(Iterable<SampleData> samples) =>
    samples.fold(0, (a, s) => a + s.pcm.length);
