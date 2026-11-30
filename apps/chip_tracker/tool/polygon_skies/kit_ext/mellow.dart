// Helpers for the mellow side of "Polygon Skies" (tracks 1, 2, 4 and 12),
// next to the shared kit (which stays as it is):
//
// * mainTheme: the album's main theme (melody + chords), stated on Track 1
//   and brought back later in the album.
// * TrackDef: what a track hands the runner (make_mellow_test.dart).
// * Samples made for any tempo (the kit's chops and scratches are cut for
//   90 BPM): drum kits of different characters, record chops in several
//   colours (Rhodes + strings, jazz guitar, harp under water, warm keys),
//   tempo-locked scratches, bubbles; and more SNES instruments sized for
//   its sound RAM (flugelhorn, trombone, finger and fretless bass, harp,
//   strings).
// * Arranging helpers: envelopes, a drummer, a bass player, a comping
//   keyboard player, round-robin mallets, horn soli.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/model/song.dart';

import '../kit/mix.dart';
import '../kit/notation.dart';
import '../kit/samples.dart';

// ---------------------------------------------------------------------------
// The main theme
// ---------------------------------------------------------------------------

/// A tune with its chords, written in [key] (rows = 16th notes, 16 a bar).
class Theme {
  const Theme({
    required this.name,
    required this.key,
    required this.bpm,
    required this.chords,
    required this.melody,
    required this.bridgeChords,
    required this.bridge,
    required this.motif,
  });

  final String name;

  /// Key it is written in, and the tempo it was introduced at.
  final String key;
  final double bpm;

  /// Eight bars: chords ("|" between bars) and the tune over them.
  final String chords;
  final String melody;

  /// The eight-bar middle section (in the relative minor's colours).
  final String bridgeChords;
  final String bridge;

  /// The first bar's motif on its own (a pickup into the long note), for
  /// quotes and teases.
  final String motif;

  /// The tune from row [start], moved [transpose] semitones.
  List<N> melodyAt(int start, {int transpose = 0}) =>
      line(melody, start, transpose: transpose);

  List<ChordSpan> chordsAt(int bar, {int transpose = 0}) =>
      chordBars(chords, bar, transpose: transpose);

  List<N> bridgeAt(int start, {int transpose = 0}) =>
      line(bridge, start, transpose: transpose);

  List<ChordSpan> bridgeChordsAt(int bar, {int transpose = 0}) =>
      chordBars(bridgeChords, bar, transpose: transpose);

  List<N> motifAt(int start, {int transpose = 0}) =>
      line(motif, start, transpose: transpose);
}

/// "Polygon Skies" main theme (Track 1, Title Screen), D major, 86 BPM.
///
/// It opens on the IV chord (Gmaj9), so it sounds like a door opening
/// rather than a full stop, and climbs: a rest, then the pickup A-D-E up to
/// a held F#, leaping to A (the "come in" gesture, the motif). Bars 1-4
/// end on a half cadence (A13); bars 5-8 repeat the motif reaching a step
/// higher (B, then a leap to C#6) and come home to D on Dmaj9.
const mainTheme = Theme(
  name: 'Polygon Skies (main theme)',
  key: 'D',
  bpm: 86,
  chords: 'Gmaj9 | F#m7 Bm9 | Em9 | A13 | Gmaj9 | F#m7 Bm9 | Em9 A13 | Dmaj9',
  melody:
      'r:2 A4:2 D5:2 E5:2 F#5:4 A5:4 '
      'A5:3 F#5:3 E5:2 D5:4 C#5:4 '
      'B4:2 D5:2 E5:2 F#5:4 G5:2 F#5:2 E5:2 '
      'F#5:6 E5:2 C#5:4 r:4 '
      'r:2 A4:2 D5:2 E5:2 F#5:4 B5:4 '
      'A5:3 F#5:3 E5:2 D5:2 F#5:2 C#6:4 '
      'B5:3 A5:3 G5:2 F#5:3 E5:3 C#5:2 '
      'D5:10 r:6',
  bridgeChords: 'Em9 | A13 | F#m7 | Bm9 | Gmaj9 | F#m7 B7b9 | Em9 | A13sus A13',
  bridge:
      'G5:6 F#5:2 E5:4 D5:4 '
      'C#5:4 E5:4 F#5:4 A5:4 '
      'A5:6 G#5:2 F#5:4 E5:4 '
      'D5:8 r:2 B4:2 C#5:2 D5:2 '
      'E5:4 F#5:4 A5:4 B5:4 '
      'A5:3 F#5:3 C#5:2 D#5:3 F#5:3 A5:2 '
      'G5:6 F#5:2 E5:4 B4:4 '
      'D5:4 E5:4 C#5:4 E5:4',
  motif: 'r:2 A4:2 D5:2 E5:2 F#5:4 A5:4',
);

// ---------------------------------------------------------------------------
// A track, for the runner
// ---------------------------------------------------------------------------

class TrackDef {
  const TrackDef({
    required this.slug,
    required this.title,
    required this.number,
    required this.speed,
    required this.swing,
    required this.timerHz,
    required this.endBar,
    required this.loopBar,
    required this.parts,
    required this.stems,
    required this.mixSettings,
    required this.sections,
    this.key = '',
  });

  /// File names: "01_title_screen".
  final String slug;
  final String title;
  final int number;
  final String key;

  /// Frames per row, swing (percent), driver timer rate.
  final int speed, swing;
  final double timerHz;
  final int endBar, loopBar;
  final List<Part> Function() parts;
  final List<Stem> stems;
  final MixSettings mixSettings;
  final List<(String, int, int)> sections;

  int get totalRows => endBar * rowsPerBar;
  int get loopRow => loopBar * rowsPerBar;
  double get tempoBpm => 15 * timerHz / speed;
  double get secondsPerBar => rowsPerBar * speed / timerHz;
}

/// The timer rate for [bpm] at [speed] frames a row, 4 rows a beat.
double timerFor(double bpm, int speed) => bpm * speed / 15;

// ---------------------------------------------------------------------------
// DSP (the kit's recipes, here for any rate)
// ---------------------------------------------------------------------------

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

List<double> _noise(int n, int seed) {
  final rng = Rng(seed);
  return [for (var i = 0; i < n; i++) rng.next()];
}

// ---------------------------------------------------------------------------
// Drum kits (Amiga, SP-1200 rate)
// ---------------------------------------------------------------------------

SampleData _drum(String name, List<double> x, {double peak = 0.97}) =>
    SampleData(name, to8(x, peak: peak), drumRate, root: rootNote);

/// A kick: [body] Hz with a pitch drop of [drop] Hz over [dropTime] s,
/// [decay] s of boom, a beater click of [click], saturated by [drive].
SampleData kickOf(
  String name, {
  double body = 52,
  double drop = 135,
  double dropTime = 0.028,
  double decay = 0.19,
  double click = 0.45,
  double drive = 2.2,
  double tone = 5000,
  double len = 0.42,
  int seed = 7,
}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  var phase = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    final f = body + drop * math.exp(-t / dropTime);
    phase += f / drumRate;
    final b = math.sin(2 * math.pi * phase) * math.exp(-t / decay);
    final c = rng.next() * math.exp(-t / 0.0018) * click;
    x.add(tanh((b + c) * drive));
  }
  final y = lp(x, tone, drumRate);
  fadeEnd(y, drumRate, 50);
  rise(y, 10);
  return _drum(name, y);
}

/// A snare: drum tones, wires and a crack, a small room; [clap] layers
/// three hand claps on it, [brush] makes it a brush slap instead.
SampleData snareOf(
  String name, {
  double tone = 180,
  double crackHz = 2100,
  double crack = 2.2,
  double wires = 1.1,
  double wireDecay = 0.075,
  double tail = 0.12,
  double tailDecay = 0.11,
  double drive = 1.3,
  double len = 0.36,
  bool clap = false,
  bool brush = false,
  int seed = 11,
}) {
  final n = (drumRate * len).round();
  final noise = _noise(n, seed);
  final w = hp(noise, brush ? 700 : 1200, drumRate);
  final cr = bp(noise, crackHz, 1.2, drumRate);
  final cl = bp(_noise(n, seed + 3), 1150, 1.6, drumRate);
  var p1 = 0.0, p2 = 0.0;
  final dry = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    p1 += (tone + 50 * math.exp(-t / 0.008)) / drumRate;
    p2 += tone * 1.86 / drumRate;
    final body =
        (math.sin(2 * math.pi * p1) * 0.9 + math.sin(2 * math.pi * p2) * 0.3) *
        math.exp(-t / 0.05) *
        (brush ? 0.35 : 1);
    var snap = brush
        ? w[i] * 0.9 * (t < 0.004 ? t / 0.004 : math.exp(-(t - 0.004) / 0.09))
        : w[i] * wires * math.exp(-t / wireDecay) +
              cr[i] * crack * math.exp(-t / 0.012);
    if (clap) {
      for (final (at, g) in [(0.0, 1.0), (0.009, 0.8), (0.019, 1.0)]) {
        final u = t - at;
        if (u < 0) continue;
        snap += cl[i] * 2.4 * g * math.exp(-u / (at > 0.01 ? 0.05 : 0.006));
      }
    }
    dry.add(body + snap);
  }
  final x = List<double>.of(dry);
  for (final (ms, g) in [(9.0, 0.32), (17.0, 0.22), (29.0, 0.16)]) {
    final d = (drumRate * ms / 1000).round();
    for (var i = d; i < n; i++) {
      x[i] += dry[i - d] * g;
    }
  }
  final tl = lp(hp(noise, 600, drumRate), 6000, drumRate);
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x[i] = tanh((x[i] + tl[i] * tail * math.exp(-t / tailDecay)) * drive);
  }
  fadeEnd(x, drumRate, 40);
  rise(x, 8);
  return _drum(name, x);
}

/// A rimshot: woody click and knock at [knock] Hz.
SampleData rimOf(String name, {double knock = 830, double click = 2600}) {
  const len = 0.12;
  final n = (drumRate * len).round();
  final b = bp(_noise(n, 4), click, 3, drumRate);
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x.add(
      (b[i] * 2.0 +
              math.sin(2 * math.pi * knock * t) * 0.8 +
              math.sin(2 * math.pi * knock * 2.03 * t) * 0.25) *
          math.exp(-t / 0.016),
    );
  }
  fadeEnd(x, drumRate, 15);
  rise(x, 4);
  return _drum(name, x);
}

/// A tambourine: jingles shaken against each other (a few quick hits).
SampleData tambourineSample() {
  const len = 0.2;
  final n = (drumRate * len).round();
  final noise = _noise(n, 23);
  final j1 = bp(noise, 7600, 5, drumRate);
  final j2 = bp(noise, 10200, 6, drumRate);
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    var env = 0.0;
    for (final (at, g) in [(0.0, 1.0), (0.011, 0.6), (0.024, 0.35)]) {
      final u = t - at;
      if (u >= 0) env += g * math.exp(-u / 0.045);
    }
    x.add((j1[i] + j2[i] * 0.8) * env);
  }
  final y = hp(x, 5000, drumRate);
  fadeEnd(y, drumRate, 30);
  rise(y, 4);
  return _drum('Tambourine', y);
}

/// A brush swept across the head (it swells, then fades).
SampleData brushSwishSample() {
  const len = 0.34;
  final n = (drumRate * len).round();
  var x = bp(_noise(n, 31), 3200, 0.6, drumRate);
  x = [
    for (var i = 0; i < n; i++)
      () {
        final t = i / drumRate;
        final env = t < 0.12
            ? math.sin(t / 0.12 * math.pi / 2)
            : math.exp(-(t - 0.12) / 0.07);
        return x[i] * env;
      }(),
  ];
  fadeEnd(x, drumRate, 30);
  return _drum('Brush Swish', x);
}

/// Hats from six detuned squares and noise; [tone] moves the metal up or
/// down, [decay] lets it ring.
SampleData hatOf(
  String name, {
  double decay = 0.028,
  double len = 0.11,
  double tone = 1.7,
  double cut = 6500,
  int seed = 3,
}) {
  final n = (drumRate * len).round();
  const freqs = [317.0, 465.0, 563.0, 798.0, 822.0, 1218.0];
  final rng = Rng(seed);
  var x = [
    for (var i = 0; i < n; i++)
      () {
        var s = 0.0;
        for (final f in freqs) {
          s += ((i * f * tone / drumRate) % 1) < 0.5 ? 1 : -1;
        }
        return s / 6 * 0.5 + rng.next() * 0.7;
      }(),
  ];
  x = hp(hp(x, cut, drumRate), 4000, drumRate);
  x = [for (var i = 0; i < n; i++) x[i] * math.exp(-(i / drumRate) / decay)];
  fadeEnd(x, drumRate, decay > 0.1 ? 80 : 20);
  rise(x, 4);
  return _drum(name, x);
}

// ---------------------------------------------------------------------------
// The records: chops in several colours, for any tempo
// ---------------------------------------------------------------------------

double rhodesV(double f, double t, double vel) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final idx = (1.1 * math.exp(-t / 0.22) + 0.22) * (0.6 + 0.4 * vel);
  final env = math.exp(-t / 1.6) * (0.75 + 0.25 * math.exp(-t / 0.12)) * vel;
  final bell = math.sin(w * 14) * math.exp(-t / 0.025) * 0.12 * vel;
  final r = t < 0.002 ? t / 0.002 : 1.0;
  return (math.sin(w + math.sin(w) * idx) + bell) * env * r;
}

double vibeV(double f, double t, double vel) {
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

/// A bowed string section: two slightly detuned sawtooth-ish voices, a
/// slow bow attack.
double stringsV(double f, double t, double vel) {
  if (t < 0) return 0;
  final a = 1 - math.exp(-t / 0.13);
  var v = 0.0;
  for (final d in const [0.997, 1.003]) {
    final w = 2 * math.pi * f * d * t + 0.15 * math.sin(2 * math.pi * 5.3 * t);
    for (var h = 1; h <= 8; h++) {
      v += math.sin(w * h) / h * math.exp(-h * f / 4500);
    }
  }
  return v * 0.32 * a * vel;
}

/// An archtop jazz guitar: plucked near the neck (warm), the upper
/// harmonics dying first; [damp] shortens it (a muted stab).
double guitarV(double f, double t, double vel, {double damp = 1}) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  var v = 0.0;
  for (var h = 1; h <= 10; h++) {
    v +=
        math.sin(w * h) *
        math.sin(math.pi * h * 0.21) /
        h *
        math.exp(-t * (1.1 + 0.8 * h) * damp);
  }
  final r = t < 0.0015 ? t / 0.0015 : 1.0;
  return v * vel * r;
}

/// A concert harp: round, ringing, a little bright at the pluck.
double harpV(double f, double t, double vel) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final v =
      math.sin(w) * math.exp(-t / 1.4) +
      0.4 * math.sin(2 * w) * math.exp(-t / 0.5) +
      0.2 * math.sin(3 * w) * math.exp(-t / 0.22) +
      0.1 * math.sin(5 * w) * math.exp(-t / 0.08);
  final r = t < 0.0015 ? t / 0.0015 : 1.0;
  return v * vel * r;
}

/// A soft sine pad (an organ-ish wash with a slow swell).
double padV(double f, double t, double vel) {
  if (t < 0) return 0;
  final w = 2 * math.pi * f * t;
  final a = 1 - math.exp(-t / 0.3);
  return (math.sin(w) + 0.25 * math.sin(2 * w + 0.3 * math.sin(2.1 * t))) *
      a *
      vel;
}

enum ChopColour {
  /// Rhodes chord, strings behind, vibes on top (Title Screen).
  rhodesStrings,

  /// Jazz guitar comping, vibes on top (Hub World).
  guitar,

  /// A rolled harp chord over a pad, the Rhodes answering, all under
  /// water: dark and wobbling (Coral Cove).
  harp,

  /// Rhodes and strings, warm and worn (Credits Roll).
  warm,
}

/// One chop of a record made for [bpm] (two beats long): [chord] (MIDI
/// notes) and the top line answering up to [answer], in the [colour]'s
/// instruments, then filtered like a producer would cut it. [root] is the
/// note that plays it at its own speed.
SampleData chopOf(
  String name,
  List<int> chord,
  int answer,
  int root, {
  required double bpm,
  required int swing,
  required ChopColour colour,
}) {
  final beat = 60 / bpm;
  final len = beat * 2 - 0.05;
  final n = (chopRate * len).round();
  final sorted = chord.toList()..sort();
  final top = sorted.last, second = sorted[sorted.length - 2];
  final tAnd = beat * swing / 100;
  final x = List<double>.filled(n, 0);
  void add(double Function(double t) f) {
    for (var i = 0; i < n; i++) {
      x[i] += f(i / chopRate);
    }
  }

  switch (colour) {
    case ChopColour.rhodesStrings || ChopColour.warm:
      final warm = colour == ChopColour.warm;
      add((t) {
        var v = 0.0;
        for (final c in chord) {
          final roll = c < 60 ? 0.0 : 0.009;
          v += rhodesV(mtof(c), t - roll, c == top ? 0.85 : 0.68) * 0.3;
        }
        for (final c in sorted.skip(sorted.length - 3)) {
          v += stringsV(mtof(c), t, warm ? 0.5 : 0.42) * 0.22;
        }
        final ta = warm ? beat : tAnd;
        v += rhodesV(mtof(answer), t - ta, 0.55) * 0.3;
        v += rhodesV(mtof(second), t - ta, 0.45) * 0.24;
        v += rhodesV(mtof(top), t - beat * 1.6, 0.48) * 0.26;
        v += vibeV(mtof(top + 12), t, warm ? 0.45 : 0.6) * 0.17;
        v += vibeV(mtof(answer + 12), t - ta, 0.42) * 0.13;
        return v;
      });
    case ChopColour.guitar:
      add((t) {
        var v = 0.0;
        for (var k = 0; k < sorted.length; k++) {
          final c = sorted[k];
          final f = mtof(c);
          // A downstroke on the beat, a muted stab on the swung "and", the
          // chord again on beat two's "and".
          v += guitarV(f, t - k * 0.011, 0.8) * 0.3;
          if (k >= sorted.length - 3) {
            v += guitarV(f, t - tAnd - k * 0.006, 0.5, damp: 6) * 0.3;
          }
          v += guitarV(f, t - beat - tAnd - k * 0.009, 0.62) * 0.28;
        }
        v += vibeV(mtof(top + 12), t, 0.5) * 0.15;
        v += vibeV(mtof(answer + 12), t - beat - tAnd, 0.4) * 0.12;
        return v;
      });
    case ChopColour.harp:
      add((t) {
        var v = 0.0;
        for (var k = 0; k < sorted.length; k++) {
          final c = sorted[k];
          v += harpV(mtof(c), t - k * 0.07, 0.7) * 0.3;
          v += padV(mtof(c), t, 0.35) * 0.14;
        }
        v += rhodesV(mtof(answer), t - beat, 0.45) * 0.28;
        v += rhodesV(mtof(second), t - beat, 0.35) * 0.22;
        v += vibeV(mtof(answer + 12), t - beat * 1.55, 0.4) * 0.14;
        return v;
      });
  }
  // A room on the record.
  final room = List<double>.of(x);
  for (final (ms, g) in [(23.0, 0.18), (37.0, 0.12)]) {
    final d = (chopRate * ms / 1000).round();
    for (var i = d; i < n; i++) {
      room[i] += x[i - d] * g;
    }
  }
  var y = hp(
    hp(room, colour == ChopColour.harp ? 140 : 170, chopRate),
    120,
    chopRate,
  );
  if (colour == ChopColour.harp) {
    // Under water: dark, and a slowly swaying delay (the loop "breathes").
    y = lp(lp(y, 2600, chopRate), 3400, chopRate);
    final dry = List<double>.of(y);
    for (var i = 0; i < n; i++) {
      final t = i / chopRate;
      final d = (0.009 + 0.004 * math.sin(2 * math.pi * 0.7 * t)) * chopRate;
      final pos = i - d;
      if (pos > 1) {
        final k = pos.floor();
        final fr = pos - k;
        y[i] += (dry[k] + (dry[k + 1] - dry[k]) * fr) * 0.55;
      }
    }
  } else {
    final top = colour == ChopColour.warm ? 5600.0 : 7000.0;
    y = lp(lp(y, top, chopRate), 9000, chopRate);
  }
  final sat = colour == ChopColour.warm ? 2.0 : 1.6;
  y = [for (final v in y) tanh(v * sat) / sat];
  fadeEnd(y, chopRate, 140);
  rise(y, 12);
  return SampleData(name, to8(y), chopRate, root: root);
}

// --- Turntable --------------------------------------------------------------

List<double> _stab(List<int> notes) {
  const len = 0.42;
  final n = (chopRate * len).round();
  final x = List<double>.filled(n, 0);
  for (final note in notes) {
    for (final det in [-0.07, 0.06]) {
      final f = mtof(note + det);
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
  var y = bp(x, 1400, 0.8, chopRate);
  y = hp(y, 300, chopRate);
  fadeEnd(y, chopRate, 60);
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
    'drag' => const [_Stroke(1, 0, 0.18), _Stroke(0.5, 0.18, 0.34)],
    _ => throw ArgumentError(name),
  };
}

/// A scratch routine of a horn stab ([stab] notes) at [bpm], baked into
/// an Amiga sample as MOD musicians sampled their DJ.
SampleData scratchOf(
  String name, {
  required double bpm,
  List<int> stab = const [65, 69, 72, 75],
}) {
  final beat = 60 / bpm;
  final s = _stab(stab);
  final rng = Rng(name.codeUnits.fold(5, (a, c) => a * 31 + c) & 0xffff);
  final out = <double>[];
  var fade = 0.0, hiss = 0.0;
  for (final k in _strokes(name)) {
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
      out.add((_readAt(s, pos) + hiss * 0.05 * speed.clamp(0, 3)) * fade);
    }
  }
  final y = hp(out, 80, chopRate);
  fadeEnd(y, chopRate, 20);
  return SampleData(
    'Scratch ${name[0].toUpperCase()}${name.substring(1)}',
    to8(y),
    chopRate,
    root: rootNote,
  );
}

/// An air bubble rising: a blip sweeping up, with a soft pop.
SampleData bubbleSample() {
  const len = 0.11;
  final n = (chopRate * len).round();
  var ph = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / chopRate;
    final f = 380 + 1500 * math.pow(t / len, 1.6);
    ph += f / chopRate;
    final env = (t < 0.004 ? t / 0.004 : 1) * math.exp(-t / 0.035);
    x.add(math.sin(2 * math.pi * ph) * env);
  }
  fadeEnd(x, chopRate, 15);
  return SampleData('Bubble', to8(x), chopRate, root: rootNote);
}

// ---------------------------------------------------------------------------
// More SNES instruments (32 kHz, whole-cycle loops)
// ---------------------------------------------------------------------------

/// A flugelhorn: rounder and darker than the trumpet (a broad 700 Hz
/// body), a soft breath at the start.
SampleData flugelSample() {
  const attack = 1600, loopLen = 800;
  const f = 440.0;
  final breath = bp(_noise(attack, 83), 1200, 0.8, snesRate);
  double formant(double hz) =>
      0.15 +
      math.exp(-math.pow((hz - 700) / 600, 2)) +
      0.45 * math.exp(-math.pow((hz - 2500) / 900, 2));
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = 0.0;
    for (var h = 1; h * f < 9000; h++) {
      final open = 1 - math.exp(-t / (0.008 + 0.004 * h));
      v += math.sin(w * h) * formant(h * f) * open / math.pow(h, 0.65);
    }
    if (i < attack) v += breath[i] * 0.3 * math.exp(-tt / 0.03);
    x.add(v);
  }
  rise(x, 24);
  return SampleData(
    'Flugelhorn',
    to8(x, peak: 0.9),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 14,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}

/// A trombone: root A-3, a warm 520 Hz body and a brassy 1.25 kHz edge.
SampleData tromboneSample() {
  const attack = 3200, loopLen = 1600;
  const f = 220.0;
  final breath = bp(_noise(attack, 91), 900, 0.9, snesRate);
  double formant(double hz) =>
      0.08 +
      math.exp(-math.pow((hz - 520) / 380, 2)) +
      0.6 * math.exp(-math.pow((hz - 1250) / 500, 2));
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = 0.0;
    for (var h = 1; h * f < 8000; h++) {
      final open = 1 - math.exp(-t / (0.012 + 0.005 * h));
      v += math.sin(w * h) * formant(h * f) * open / math.sqrt(h);
    }
    if (i < attack) v += breath[i] * 0.35 * math.exp(-tt / 0.025);
    x.add(v);
  }
  rise(x, 32);
  return SampleData(
    'Trombone',
    to8(x, peak: 0.9),
    snesRate,
    root: 57,
    loop: attack,
  ).copyWith(
    attackRate: 14,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}

SampleData _bassOf(
  String name, {
  required double Function(int h, double t) amp,
  double thump = 4,
  required int decayRate,
  required int sustainLevel,
  required int sustainRate,
}) {
  const f = 110.0;
  const attack = 6400, loopLen = 3200;
  final th = lp(_noise(attack, 19), 250, snesRate);
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = 0.0;
    for (var h = 1; h <= 14; h++) {
      v += math.sin(w * h) * amp(h, t);
    }
    if (i < attack) v += th[i] * thump * math.exp(-tt / 0.012);
    x.add(v);
  }
  rise(x, 24);
  return SampleData(name, to8(x), snesRate, root: 45, loop: attack).copyWith(
    attackRate: 15,
    decayRate: decayRate,
    sustainLevel: sustainLevel,
    sustainRate: sustainRate,
  );
}

/// A finger-played electric bass (a P-bass with flats): punchier and
/// longer than the upright.
SampleData fingerBassSample() => _bassOf(
  'Finger Bass',
  amp: (h, t) {
    final body = switch (h) {
      1 => 1.0,
      2 => 0.8,
      3 => 0.5,
      4 => 0.33,
      _ => 0.4 / math.pow(h, 1.2),
    };
    final pluck = h >= 5 ? 1 + 1.5 * math.exp(-t / 0.03) : 1.0;
    return body * pluck * math.exp(-t * (h - 1) * 1.6);
  },
  thump: 3,
  decayRate: 4,
  sustainLevel: 5,
  sustainRate: 14,
);

/// A fretless bass: nearly pure, with the "mwah" of the string settling on
/// the fingerboard (the low harmonics swell after the pluck).
SampleData fretlessSample() => _bassOf(
  'Fretless Bass',
  amp: (h, t) {
    final body = switch (h) {
      1 => 1.0,
      2 => 0.42,
      3 => 0.24,
      4 => 0.12,
      5 => 0.07,
      _ => 0.0,
    };
    final mwah = h >= 2 && h <= 4 ? 0.6 + 0.7 * (1 - math.exp(-t / 0.07)) : 1.0;
    return body * mwah;
  },
  thump: 1.5,
  decayRate: 3,
  sustainLevel: 5,
  sustainRate: 11,
);

/// A harp: bright pluck settling to a round tone the S-DSP rings out.
SampleData harpSample() {
  const attack = 4800, loopLen = 800;
  const f = 440.0;
  final pl = hp(_noise(attack, 57), 2000, snesRate);
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v =
        math.sin(w) +
        (0.12 + 0.3 * math.exp(-t / 0.08)) * math.sin(2 * w) +
        0.2 * math.exp(-t / 0.05) * math.sin(3 * w);
    if (i < attack) {
      v += 0.1 * math.exp(-tt / 0.015) * math.sin(5 * w);
      v += pl[i] * 0.3 * math.exp(-tt / 0.003);
    }
    x.add(v);
  }
  rise(x, 8);
  return SampleData(
    'Harp',
    to8(x),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 3,
    sustainLevel: 2,
    sustainRate: 14,
    echo: true,
  );
}

/// A string section: a filtered sawtooth (whole cycles), bowed in slowly
/// by the S-DSP's attack.
SampleData stringsSample() {
  const attack = 800, loopLen = 800;
  const f = 440.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final w = 2 * math.pi * f * i / snesRate;
    var v = 0.0;
    for (var h = 1; h * f < 12000; h++) {
      v += math.sin(w * h) / h * math.exp(-h * f / 3500);
    }
    x.add(v);
  }
  rise(x, 32);
  return SampleData(
    'Strings',
    to8(x, peak: 0.85),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 9,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}

// ---------------------------------------------------------------------------
// Envelopes (frame-stepped, as a driver plays them)
// ---------------------------------------------------------------------------

Envelope env(List<int> v, {int loop = -1, int release = -1}) =>
    Envelope(v, loop, release);

/// Held at [hold], then a release tail down to zero over [tail] frames.
Envelope sustain(int hold, int tail, {List<int> attack = const []}) {
  final rel = [for (var i = 1; i <= tail; i++) (hold * (1 - i / tail)).round()];
  final at = attack.length;
  return env([...attack, hold, ...rel], loop: at, release: at);
}

/// A looped tremolo while held, then [tail] frames down to zero.
Envelope tremolo(List<int> cycle, int tail) {
  final top = cycle.first;
  final rel = [for (var i = 1; i <= tail; i++) (top * (1 - i / tail)).round()];
  return env([...cycle, ...rel], loop: 0, release: cycle.length - 1);
}

/// Delayed vibrato (1/16 semitones) after [delay] frames, a [scoop] up
/// into the note.
Envelope vibrato({int delay = 16, int depth = 3, int scoop = 0}) {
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
  return env([...head, ...cycle], loop: head.length);
}

/// A record's wow, [depth] sixteenths, over [frames] frames.
Envelope wow({double depth = 2, int frames = 48}) => env([
  for (var i = 0; i < frames; i++)
    (depth * math.sin(2 * math.pi * i / frames) +
            0.3 * depth * math.sin(2 * math.pi * (i * 3 / frames + 0.3)))
        .round(),
], loop: 0);

// ---------------------------------------------------------------------------
// Players
// ---------------------------------------------------------------------------

/// A sampler drummer on a 4-channel Amiga: kick (0), snare / rim (1), hats
/// (2), ghosts and percussion (3). Gxx lays hits back by a frame or two.
class Drummer {
  Drummer(
    this.p, {
    required this.kick,
    required this.snare,
    required this.rim,
    required this.hat,
    required this.ohat,
    required this.perc,
    int? ghost,
  }) : ghost = ghost ?? snare;

  final Part p;
  final int kick, snare, rim, hat, ohat, perc, ghost;

  void hit(int ch, int row, int inst, int vol, {int late = 0}) => p.put(
    ch,
    row,
    note: rootNote,
    inst: inst,
    vol: vol,
    fx: late > 0 ? 'G' : null,
    param: late > 0 ? late : null,
  );

  void k(int row, [int vol = 15]) => hit(0, row, kick, vol);
  void s(int row, [int vol = 15, int late = 1]) =>
      hit(1, row, snare, vol, late: late);
  void r(int row, [int vol = 12]) => hit(1, row, rim, vol, late: 1);
  void h(int row, int vol, {bool open = false, int late = 0}) =>
      hit(2, row, open ? ohat : hat, vol, late: late);
  void g(int row, int vol) => hit(3, row, ghost, vol, late: 2);
  void pc(int row, int vol, {int late = 1}) =>
      hit(3, row, perc, vol, late: late);

  /// Eighth-note hats from [r0], the offbeats softer.
  void hats8(int r0, {int top = 10, int drag = 6}) {
    for (var i = 0; i < 16; i += 2) {
      final off = i % 4 == 2;
      h(r0 + i, off ? top - 3 : top, late: off && i == drag ? 1 : 0);
    }
  }

  /// Sixteenth hats: accents on the beat, the swung 16ths ghosted.
  void hats16(int r0, {int top = 10, bool openEnd = false}) {
    for (var i = 0; i < 16; i++) {
      final v = i.isOdd ? top - 5 : (i % 4 == 2 ? top - 2 : top);
      if (openEnd && i == 14) {
        h(r0 + i, top - 2, open: true);
      } else if (!(openEnd && i == 15)) {
        h(r0 + i, v, late: i.isOdd ? 1 : 0);
      }
    }
  }
}

List<ChordSpan> spansIn(List<ChordSpan> chords, int bar) => [
  for (final c in chords)
    if (c.row >= barRow(bar) && c.row < barRow(bar + 1)) c,
];

/// A bass player: lines from the chord chart. [base] is the lowest note
/// (roots sit in base..base+11).
class Bassist {
  Bassist(this.p, this.ch, this.inst, this.chords, {this.base = 31});
  final Part p;
  final int ch, inst;
  final List<ChordSpan> chords;
  final int base;

  int low(int pc) => base + ((pc - base) % 12 + 12) % 12;

  int approach(int from, int toRoot) {
    var target = low(toRoot);
    if ((target + 12 - from).abs() < (target - from).abs()) target += 12;
    if (target == from) return from + 7;
    return target > from ? target - 1 : target + 1;
  }

  /// Styles: boom (syncopated with the kick), walk (quarters), long
  /// (bridge), bounce (root-octave with a push), float (whole notes, a
  /// fifth and a pickup), two (half notes).
  void bar(int bar, String style, {int vol = 14}) {
    for (final sp in spansIn(chords, bar)) {
      final c = sp.chord;
      final r = low(c.bass);
      final third = r + (c.intervals.contains(3) ? 3 : 4);
      final fifth = r + (c.intervals.contains(6) ? 6 : 7);
      final seventh = r + (c.intervals.contains(11) ? 11 : 10);
      final next = chordAt(chords, sp.row + sp.len).bass;
      final a = approach(r, next);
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
        ('walk', 16) => [
          (0, r, 4, vol),
          (4, third, 4, vol - 2),
          (8, fifth, 4, vol - 1),
          (12, a, 4, vol - 2),
        ],
        ('bounce', 16) when bar.isEven => [
          (0, r, 5, vol),
          (6, r + 12, 2, vol - 3),
          (8, r, 3, vol - 1),
          (11, fifth, 3, vol - 2),
          (14, seventh, 2, vol - 3),
        ],
        ('bounce', 16) => [
          (0, r, 3, vol),
          (3, r, 3, vol - 2),
          (6, r + 12, 2, vol - 2),
          (8, fifth, 4, vol - 1),
          (13, third, 1, vol - 4),
          (14, a, 2, vol - 2),
        ],
        ('float', 16) => [
          (0, r, 11, vol),
          (11, fifth, 3, vol - 3),
          (14, a, 2, vol - 3),
        ],
        ('two', 16) => [
          (0, r, 7, vol),
          (8, fifth, 6, vol - 2),
          (14, a, 2, vol - 3),
        ],
        ('walk', _) ||
        ('boom', _) ||
        ('bounce', _) => [(0, r, 4, vol), (4, a, 4, vol - 2)],
        ('float', _) || ('two', _) => [(0, r, 6, vol), (6, a, 2, vol - 3)],
        _ => [(0, r, 10, vol), (10, fifth, 4, vol - 2), (14, a, 2, vol - 3)],
      };
      for (final (off, n, len, v) in hits) {
        p.note(ch, sp.row + off, n, len, inst: inst, vol: v, gap: true);
      }
    }
  }

  void bars(int from, int to, String style, {int vol = 14}) {
    for (var b = from; b < to; b++) {
      bar(b, style, vol: vol);
    }
  }
}

/// A keyboard player comping on banks of channels (each chord rings over
/// the last one's release).
class Comper {
  Comper(
    this.p,
    this.inst,
    this.chords, {
    this.banks = const [
      [0, 1, 2],
      [3, 4, 5],
    ],
    this.lo = 55,
    this.hi = 75,
  });
  final Part p;
  final int inst;
  final List<ChordSpan> chords;
  final List<List<int>> banks;
  final int lo, hi;
  List<int>? prev;
  var _bank = 0;

  void hit(int row, int len, int vol) {
    final chans = banks[_bank++ % banks.length];
    final v = voice(
      chordAt(chords, row),
      chans.length,
      lo,
      hi,
      prev,
      rootless: true,
    );
    prev = v;
    for (var k = 0; k < chans.length; k++) {
      p.note(chans[k], row, v[k], len, inst: inst, vol: vol);
    }
  }

  /// Hits per full-bar chord ([full]) and per half-bar chord ([half]):
  /// (offset, length, volume change).
  void comp(
    int from,
    int to, {
    int vol = 12,
    List<(int, int, int)> full = const [(0, 4, 0), (6, 2, -2), (10, 3, -1)],
    List<(int, int, int)> half = const [(0, 4, 0), (6, 2, -2)],
  }) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      for (final (off, len, dv) in sp.len == 16 ? full : half) {
        hit(sp.row + off, len, vol + dv);
      }
    }
  }

  void pads(int from, int to, {int vol = 11}) {
    for (final sp in chords) {
      if (sp.row < barRow(from) || sp.row >= barRow(to)) continue;
      hit(sp.row, sp.len - 1, vol);
    }
  }
}

/// Mallets (or bells) round-robin over channels so notes ring over each
/// other; each keys off just before its channel is used again.
class Mallets {
  Mallets(this.p, this.chans, this.inst, {this.ring = 24});
  final Part p;
  final List<int> chans;
  final int inst;
  final int ring;
  var _turn = 0;

  void play(List<N> l, int vol, {int up = 0, int? ring}) {
    final notes = [
      for (final n in l)
        if (n.note != null) n.shifted(semis: up),
    ];
    final mine = [
      for (var i = 0; i < notes.length; i++) chans[_turn++ % chans.length],
    ];
    for (var i = 0; i < notes.length; i++) {
      var until = notes[i].row + (ring ?? this.ring);
      for (var j = i + 1; j < notes.length; j++) {
        if (mine[j] == mine[i]) {
          until = math.min(until, notes[j].row);
          break;
        }
      }
      p.note(
        mine[i],
        notes[i].row,
        notes[i].note!,
        until - notes[i].row,
        inst: inst,
        vol: vol,
        end: '=',
        gap: true,
      );
    }
  }
}

/// Horn soli: on [chans], the next chord tones under each note of [l].
void soliUnder(
  Part p,
  List<int> chans,
  List<N> l,
  List<ChordSpan> chords, {
  required int inst,
  required int vol,
}) {
  for (var d = 0; d < chans.length; d++) {
    p.play(
      chans[d],
      [
        for (final n in l)
          if (n.note == null)
            n
          else
            () {
              final pcs = chordAt(chords, n.row).rootless(4).toSet();
              var m = n.note!;
              for (var k = 0; k <= d; k++) {
                m = below(m - 1, pcs);
              }
              return N(n.row, m, n.len);
            }(),
      ],
      inst: inst,
      vol: vol,
      gap: true,
    );
  }
}

/// A line a third or so under [l] (chord tones, else the scale's).
List<N> thirdsUnder(List<N> l, List<ChordSpan> chords, Set<int> scale) => [
  for (final n in l)
    n.note == null
        ? n
        : N(n.row, harmonyBelow(n.note!, chordAt(chords, n.row), scale), n.len),
];

/// Only the notes of [l] from bar [from] up to bar [to].
List<N> between(List<N> l, int from, int to) => [
  for (final n in l)
    if (n.row >= barRow(from) && n.row < barRow(to)) n,
];

const _flatNames = [
  'C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B', //
];

/// The name of the chord as it sounds ([Chord.transposed] keeps the old
/// symbol): the symbol itself when it is untransposed, else respelled
/// with flats.
String chordName(Chord c) {
  final m = RegExp(r'^([A-G][#b]?)([^/]*)').firstMatch(c.symbol)!;
  if (Chord.parse(c.symbol).root == c.root) return c.symbol;
  final bass = c.bass == c.root ? '' : '/${_flatNames[c.bass]}';
  return '${_flatNames[c.root]}${m.group(2)}$bass';
}

/// Notes of [c] for a chop (a close voicing with the bass note at the
/// bottom between [lo] and lo+11) and the note the answer climbs to.
(List<int>, int) chopVoicing(Chord c, {int lo = 48}) {
  final root = lo + ((c.bass - lo) % 12 + 12) % 12;
  final upper = voice(c, 4, root + 7, root + 28, null, rootless: true);
  final top = upper.last;
  final pcs = c.pcs;
  var ans = top + 1;
  while (!pcs.contains(ans % 12)) {
    ans++;
  }
  return ([root, ...upper], ans);
}
