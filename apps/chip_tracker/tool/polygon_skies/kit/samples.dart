// Samples for "Polygon Skies", synthesized here (no outside recordings):
// Amiga drum hits (8-bit, one-shot, at a ProTracker A-3 rate) and SNES
// instruments in the size a 64 KB sound RAM allows (short attacks plus a
// loop of whole cycles, as SNES composers did, BRR-encoded by the app).
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/model/song.dart';

/// Paula period 127 (A-3 in ProTracker): 3546895 / 127.
const paulaRate = 27928;

/// SNES samples are made at the S-DSP's own 32 kHz (no resampling).
const snesRate = 32000;

/// Root note of every sample: A-4 (440 Hz), so 11 cycles are exactly 800
/// samples at 32 kHz and loops close on whole cycles.
const rootNote = 69;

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
  double next() {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s / 0x3fffffff - 1;
  }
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

// ---------------------------------------------------------------------------
// Amiga drums
// ---------------------------------------------------------------------------

SampleData _paula(String name, List<double> x) =>
    SampleData(name, _to8(x), paulaRate, root: rootNote);

SampleData kickSample() {
  const len = 0.38;
  final n = (paulaRate * len).round();
  final rng = _Rng(7);
  var phase = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / paulaRate;
    final f = 46 + 120 * math.exp(-t / 0.032);
    phase += f / paulaRate;
    final body = math.sin(2 * math.pi * phase) * math.exp(-t / 0.22);
    final click = rng.next() * math.exp(-t / 0.0025) * 0.35;
    x.add(body + click);
  }
  final y = _lp(x, 3500, paulaRate);
  _fadeEnd(y, paulaRate, 40);
  _rise(y, 8);
  return _paula('PS Kick', y);
}

SampleData snareSample() {
  const len = 0.30;
  final n = (paulaRate * len).round();
  final rng = _Rng(11);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final bright = _hp(noise, 1800, paulaRate);
  var p1 = 0.0, p2 = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / paulaRate;
    p1 += (185 + 40 * math.exp(-t / 0.01)) / paulaRate;
    p2 += 330 / paulaRate;
    final tone =
        (math.sin(2 * math.pi * p1) * 0.8 + math.sin(2 * math.pi * p2) * 0.35) *
        math.exp(-t / 0.045);
    final snap = bright[i] * 1.6 * math.exp(-t / 0.085);
    x.add(tone + snap);
  }
  _fadeEnd(x, paulaRate, 30);
  _rise(x, 10);
  return _paula('PS Snare', x);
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
          s += ((i * f * 1.7 / paulaRate) % 1) < 0.5 ? 1 : -1;
        }
        return s / 6 * 0.6 + rng.next() * 0.55;
      }(),
  ];
}

SampleData hatSample({bool open = false}) {
  final len = open ? 0.42 : 0.07;
  final n = (paulaRate * len).round();
  var x = _hp(_hp(_metal(n, open ? 5 : 3), 5000, paulaRate), 3000, paulaRate);
  final decay = open ? 0.13 : 0.017;
  x = [for (var i = 0; i < n; i++) x[i] * math.exp(-(i / paulaRate) / decay)];
  _fadeEnd(x, paulaRate, open ? 60 : 12);
  _rise(x, 4);
  return _paula(open ? 'PS Open Hat' : 'PS Hat', x);
}

SampleData crashSample() {
  const len = 1.6;
  final n = (paulaRate * len).round();
  final rng = _Rng(23);
  final metal = _metal(n, 29);
  var x = [for (var i = 0; i < n; i++) metal[i] * 0.5 + rng.next() * 0.7];
  x = _hp(x, 2500, paulaRate);
  x = [
    for (var i = 0; i < n; i++)
      x[i] *
          (math.exp(-(i / paulaRate) / 0.55) * 0.8 +
              math.exp(-(i / paulaRate) / 0.05) * 0.4),
  ];
  _fadeEnd(x, paulaRate, 300);
  _rise(x, 20);
  return _paula('PS Crash', x);
}

/// Made at half the drum rate (period 254) so it can be played higher up
/// the keyboard for high and mid toms (Paula stops at period 113).
SampleData tomSample() {
  const len = 0.45;
  const rate = paulaRate ~/ 2;
  final n = (rate * len).round();
  var phase = 0.0;
  final rng = _Rng(31);
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / rate;
    phase += (150 + 70 * math.exp(-t / 0.05)) / rate;
    x.add(
      math.sin(2 * math.pi * phase) * math.exp(-t / 0.16) +
          rng.next() * 0.25 * math.exp(-t / 0.01),
    );
  }
  _fadeEnd(x, rate, 40);
  _rise(x, 8);
  return SampleData('PS Tom', _to8(x), rate, root: rootNote);
}

SampleData shakerSample() {
  const len = 0.09;
  final n = (paulaRate * len).round();
  final rng = _Rng(41);
  var x = _hp([for (var i = 0; i < n; i++) rng.next()], 4500, paulaRate);
  x = _lp(x, 9000, paulaRate);
  x = [
    for (var i = 0; i < n; i++)
      () {
        final t = i / paulaRate;
        final env = t < 0.012 ? t / 0.012 : math.exp(-(t - 0.012) / 0.025);
        return x[i] * env;
      }(),
  ];
  _fadeEnd(x, paulaRate, 10);
  return _paula('PS Shaker', x);
}

// ---------------------------------------------------------------------------
// SNES instruments
// ---------------------------------------------------------------------------

/// A bowed-string ensemble: three band-limited saws whose 110, 109 and
/// 111 cycles all fit 8000 samples, so the whole sample loops seamlessly
/// while the detuned copies beat like a section (about +-16 cents).
SampleData stringsSample() {
  const n = 8000;
  final rng = _Rng(53);
  final x = List<double>.filled(n, 0);
  for (final (cycles, amp) in [(110, 1.0), (109, 0.8), (111, 0.8)]) {
    for (var h = 1; h * cycles * snesRate / n < 9000; h++) {
      final ph = rng.next() * math.pi;
      final a = amp * math.pow(h, -1.25) * (h == 1 ? 0.8 : 1);
      final w = 2 * math.pi * h * cycles / n;
      for (var i = 0; i < n; i++) {
        x[i] += a * math.sin(w * i + ph);
      }
    }
  }
  return SampleData(
    'PS Strings',
    _to8(x),
    snesRate,
    root: rootNote,
    loop: 0,
  ).copyWith(attackRate: 6, decayRate: 0, sustainLevel: 7, sustainRate: 0);
}

/// A celesta: a struck attack with inharmonic partials that die away in
/// 150 ms, then whole cycles of the remaining tone looped; the S-DSP's
/// decay and sustain rates make the long ring.
///
/// Its root is A-5 (22 cycles in the 800-sample loop): the S-DSP plays at
/// most 4x a sample's rate, so the bell reaches A-7.
SampleData celestaSample() {
  const attack = 4800, loopLen = 800;
  const f = 880.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final t = math.min(i, attack) / snesRate;
    final tt = i / snesRate;
    final w = 2 * math.pi * f * tt;
    var v =
        math.sin(w) * (0.75 + 0.25 * math.exp(-t / 0.05)) +
        math.sin(2 * w) * (0.18 + 0.3 * math.exp(-t / 0.04));
    if (i < attack) {
      v +=
          math.sin(2 * math.pi * f * 3.93 * tt) * 0.5 * math.exp(-tt / 0.025) +
          math.sin(2 * math.pi * f * 6.7 * tt) * 0.3 * math.exp(-tt / 0.012);
      // (These inharmonic partials have died by the loop, so it closes
      // on whole cycles of the tone.)
    }
    x.add(v);
  }
  _rise(x, 12);
  return SampleData(
    'PS Celesta',
    _to8(x),
    snesRate,
    root: rootNote + 12,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 3,
    sustainLevel: 2,
    sustainRate: 13,
    echo: true,
  );
}

/// A soft flute: a breathy "chiff" over the first 50 ms, then 11 looped
/// cycles of an almost pure tone.
SampleData fluteSample() {
  const attack = 1600, loopLen = 800;
  const f = 440.0;
  final rng = _Rng(61);
  final breath = _lp(
    _hp([for (var i = 0; i < attack; i++) rng.next()], 1500, snesRate),
    6000,
    snesRate,
  );
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = math.sin(w) + 0.16 * math.sin(2 * w) + 0.06 * math.sin(3 * w);
    if (i < attack) {
      final t = tt;
      final rise =
          (1 - math.exp(-t / 0.012)) /
          (1 - math.exp(-attack / snesRate / 0.012));
      v = v * rise + breath[i] * 0.5 * math.exp(-t / 0.02) * (1 - i / attack);
    }
    x.add(v);
  }
  return SampleData(
    'PS Flute',
    _to8(x, peak: 0.9),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 11,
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
