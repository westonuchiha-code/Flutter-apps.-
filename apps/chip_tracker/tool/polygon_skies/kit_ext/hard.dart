// The hard side of "Polygon Skies" (tracks 5, 8, 9 and 11): what the
// grimier, hardcore boom bap tracks need on top of the shared kit.
//
// * HardTrack: a track's settings (tempo through the 60 Hz-ish timer
//   driver at 10 frames a row, swing, sections, parts, stems, mix) so one
//   runner (make_hard_test.dart) builds them all.
// * Heavier Amiga drums at the SP-1200's 26 kHz: kicks with more body and
//   beater, cracking snares (with a clap layer), struck metal (anvils,
//   pipes, gears), tight hats, a reversed cymbal swell.
// * A dark "record" to chop: our own ominous piano, string section,
//   brass, celesta, pizzicato and Rhodes, played in time at the track's
//   tempo, then cut like a producer (bass filtered out, old top end, a
//   little room and saturation).
// * The turntable, extended: a hand moving a record along strokes (eased,
//   linear, rippled hydroplanes, played-out releases, backspins), its
//   speed bending pitch and level, friction hiss, and a crossfader with
//   real cut times. Moves: baby, scrub, forward, backward, stab, chirp,
//   transform, flare, flare2 (two-click), orbit, crab, twiddle, tear,
//   tear3, scribble, hydro, drag, release, backspin, chirpflare,
//   transformer (fast) - each baked into an Amiga sample of exactly the
//   rows it lasts (swing included).
// * Dj: the scratch sequencer. "chirp:2 crab:2 r:2 orbit:4" (lengths in
//   rows) writes a routine onto a Paula channel, one sample per move and
//   length, so solos, hooks and cut-ups are tracker rows you can edit.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/model/song.dart';

import '../kit/mix.dart';
import '../kit/notation.dart';
import '../kit/samples.dart'
    show chopRate, drumRate, paulaBytes, rootNote, snesRate;

// ---------------------------------------------------------------------------
// The track
// ---------------------------------------------------------------------------

/// Frames per row of every hard track (the timer rate sets the tempo).
const hardSpeed = 10;

/// One track: what the runner needs to build, check, mix and tag it.
class HardTrack {
  const HardTrack({
    required this.title,
    required this.number,
    required this.slug,
    required this.bpm,
    required this.swing,
    required this.endBar,
    required this.loopBar,
    required this.parts,
    required this.stems,
    required this.mixSettings,
    required this.sections,
    required this.labels,
    this.videoSections = const {},
    this.videoWeights = const {},
  });

  final String title, slug;
  final int number;
  final double bpm;
  final int swing;
  final int endBar, loopBar;
  final List<Part> Function() parts;
  final List<Stem> stems;
  final MixSettings mixSettings;
  final List<(String, int, int)> sections;

  /// Part name -> (title label, file label).
  final Map<String, (String, String)> labels;

  /// Section name (in [sections]) -> the music video's section (intro,
  /// verse, hook, break, outro). A track that has them gets a
  /// `<slug>.songmap.json` for Puppet Stage's music video pipeline.
  final Map<String, String> videoSections;

  /// How much each part's note density counts towards a bar's energy
  /// (parts not listed: 1).
  final Map<String, double> videoWeights;

  int get speed => hardSpeed;

  /// The driver's timer: 4 rows a beat at [speed] frames a row.
  double get timerHz => timerFor(bpm);
  double get secondsPerBar => 240 / bpm;
  int get totalRows => endBar * rowsPerBar;
  int get loopRow => loopBar * rowsPerBar;
}

/// Seconds from the start of the song to the start of row [row].
double rowStart(int row, double bpm, int swing) =>
    rowSeconds(0, row, bpm, swing);

double timerFor(double bpm) => bpm * hardSpeed * 4 / 60;

/// Seconds rows [row]..[row]+[rows] last at [bpm] with [swing].
double rowSeconds(int row, int rows, double bpm, int swing) {
  var frames = 0.0;
  for (var r = row; r < row + rows; r++) {
    frames += hardSpeed * 2 * (r.isEven ? swing : 100 - swing) / 100;
  }
  return frames / timerFor(bpm);
}

/// Chip file names.
const chipFileNames = {
  'paula': 'amiga',
  'fm': 'ym2612',
  'opl2': 'opl2',
  'sid': 'c64_sid',
  'scc': 'scc',
  'snes': 'snes',
  'pokey': 'pokey',
  'ay': 'ay8910',
  'vrc6': 'vrc6',
};

// ---------------------------------------------------------------------------
// DSP basics (sample synthesis only; the chips do the playing)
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
  final out = List<double>.filled(x.length, 0);
  for (var i = 0; i < x.length; i++) {
    y = a * (y + x[i] - prevX);
    prevX = x[i];
    out[i] = y;
  }
  return out;
}

List<double> lp(List<double> x, double hz, int rate) {
  final a = 1 - math.exp(-2 * math.pi * hz / rate);
  var y = 0.0;
  final out = List<double>.filled(x.length, 0);
  for (var i = 0; i < x.length; i++) {
    y += (x[i] - y) * a;
    out[i] = y;
  }
  return out;
}

/// Two-pole resonant band-pass.
List<double> bp(List<double> x, double hz, double q, int rate) {
  final w = 2 * math.pi * hz / rate;
  final al = math.sin(w) / (2 * q);
  final a0 = 1 + al;
  final b0 = al / a0, b2 = -al / a0;
  final a1 = -2 * math.cos(w) / a0, a2 = (1 - al) / a0;
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  final out = List<double>.filled(x.length, 0);
  for (var i = 0; i < x.length; i++) {
    final v = x[i];
    final y = b0 * v + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = v;
    y2 = y1;
    y1 = y;
    out[i] = y;
  }
  return out;
}

double tanh(double x) {
  final e = math.exp(2 * x.clamp(-9.0, 9.0));
  return (e - 1) / (e + 1);
}

double mtof(num n) => 440 * math.pow(2, (n - 69) / 12).toDouble();

/// Adds [x] plus delayed copies ((ms, gain)) of it: a small room.
List<double> room(List<double> x, int rate, List<(double, double)> refl) {
  final out = List<double>.of(x);
  for (final (ms, g) in refl) {
    final d = (rate * ms / 1000).round();
    for (var i = d; i < x.length; i++) {
      out[i] += x[i - d] * g;
    }
  }
  return out;
}

/// PolyBLEP correction for a saw at phase [p] (0..1) and increment [dt].
double _blep(double p, double dt) {
  if (p < dt) {
    final t = p / dt;
    return t + t - t * t - 1;
  }
  if (p > 1 - dt) {
    final t = (p - 1) / dt;
    return t * t + t + t + 1;
  }
  return 0;
}

// ---------------------------------------------------------------------------
// Amiga drums (SP-1200 rate)
// ---------------------------------------------------------------------------

SampleData drum(String name, List<double> x, {double peak = 0.97}) =>
    SampleData(name, to8(x, peak: peak), drumRate, root: rootNote);

/// A heavy boom bap kick: a low body with a hard pitch drop, a knock an
/// octave and a bit up, a beater click, driven into saturation.
SampleData hardKick(
  String name, {
  double f0 = 48,
  double sweep = 160,
  double sweepMs = 24,
  double decay = 0.22,
  double knock = 0.35,
  double click = 0.6,
  double drive = 3,
  double len = 0.48,
  double lpHz = 5500,
  int seed = 7,
}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  final clickNoise = bp(
    [for (var i = 0; i < n; i++) rng.next()],
    3200,
    0.9,
    drumRate,
  );
  var phase = 0.0;
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    final f = f0 + sweep * math.exp(-t / (sweepMs / 1000));
    phase += f / drumRate;
    final body = math.sin(2 * math.pi * phase) * math.exp(-t / decay);
    final kn =
        math.sin(2 * math.pi * phase * 2.3) * math.exp(-t / 0.03) * knock;
    final cl = clickNoise[i] * math.exp(-t / 0.0022) * click * 2.5;
    x.add(tanh((body + kn + cl) * drive));
  }
  final y = lp(x, lpHz, drumRate);
  fadeEnd(y, drumRate, 50);
  rise(y, 8);
  return drum(name, y);
}

/// A cracking snare: tone, wires, a hard crack, an optional clap layered
/// in (three quick bursts and a tail) and a room off the record.
SampleData hardSnare(
  String name, {
  double tone = 185,
  double crackHz = 2200,
  double crack = 2.6,
  double wires = 1.1,
  double wireDecay = 0.085,
  double clap = 0,
  double roomAmt = 0.25,
  double drive = 1.5,
  double len = 0.42,
  int seed = 11,
}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  final noise = [for (var i = 0; i < n; i++) rng.next()];
  final wire = hp(noise, 1300, drumRate);
  final cr = bp(noise, crackHz, 1.1, drumRate);
  final cl = bp(noise, 1250, 1.6, drumRate);
  var p1 = 0.0, p2 = 0.0;
  final dry = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    p1 += (tone + 60 * math.exp(-t / 0.007)) / drumRate;
    p2 += tone * 1.82 / drumRate;
    final body =
        (math.sin(2 * math.pi * p1) + math.sin(2 * math.pi * p2) * 0.35) *
        math.exp(-t / 0.055);
    var clapEnv = 0.0;
    for (final t0 in const [0.0, 0.009, 0.018]) {
      if (t >= t0) clapEnv += math.exp(-(t - t0) / 0.0035);
    }
    if (t >= 0.026) clapEnv += 0.8 * math.exp(-(t - 0.026) / 0.06);
    dry.add(
      body * 0.9 +
          wire[i] * wires * math.exp(-t / wireDecay) +
          cr[i] * crack * math.exp(-t / 0.013) +
          cl[i] * clap * 2.2 * clapEnv,
    );
  }
  final x = room(dry, drumRate, [
    (9, roomAmt * 1.2),
    (17, roomAmt * 0.9),
    (31, roomAmt * 0.6),
    (47, roomAmt * 0.35),
  ]);
  final tail = lp(hp(noise, 700, drumRate), 6500, drumRate);
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    x[i] = tanh((x[i] + tail[i] * roomAmt * 0.5 * math.exp(-t / 0.13)) * drive);
  }
  fadeEnd(x, drumRate, 45);
  rise(x, 6);
  return drum(name, x);
}

/// Struck metal: inharmonic partials of a bar or plate ([ratios] of [f]),
/// the higher ones dying first, a hard transient, a little drive.
SampleData metalHit(
  String name, {
  double f = 310,
  List<double> ratios = const [1, 2.76, 5.40, 8.93, 13.34],
  double decay = 0.5,
  double noise = 0.5,
  double drive = 1.3,
  double len = 0.8,
  double hpHz = 150,
  int seed = 23,
}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  final tr = hp([for (var i = 0; i < n; i++) rng.next()], 2500, drumRate);
  final x = <double>[];
  for (var i = 0; i < n; i++) {
    final t = i / drumRate;
    var v = 0.0;
    for (var k = 0; k < ratios.length; k++) {
      final fk = f * ratios[k];
      if (fk > drumRate * 0.45) continue;
      final a = 1 / math.pow(k + 1, 0.7);
      final d = decay / (1 + k * 0.7);
      // Each mode as a pair a hair apart (a real casting beats).
      v +=
          a *
          (math.sin(2 * math.pi * fk * t) +
              0.6 * math.sin(2 * math.pi * fk * 1.004 * t + k)) *
          math.exp(-t / d);
    }
    v += tr[i] * noise * 3 * math.exp(-t / 0.006);
    x.add(tanh(v * drive));
  }
  final y = hp(x, hpHz, drumRate);
  fadeEnd(y, drumRate, 60);
  rise(y, 4);
  return drum(name, y);
}

/// Hats from six detuned squares and noise; [decay] in seconds.
SampleData hardHat(
  String name, {
  double decay = 0.03,
  double len = 0.12,
  double hpHz = 6800,
  int seed = 3,
}) {
  const freqs = [317.0, 465.0, 563.0, 798.0, 822.0, 1218.0];
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  var x = [
    for (var i = 0; i < n; i++)
      () {
        var s = 0.0;
        for (final f in freqs) {
          s += ((i * f * 1.7 / drumRate) % 1) < 0.5 ? 1 : -1;
        }
        return s / 6 * 0.5 + rng.next() * 0.7;
      }(),
  ];
  x = hp(hp(x, hpHz, drumRate), 4200, drumRate);
  x = [for (var i = 0; i < n; i++) x[i] * math.exp(-(i / drumRate) / decay)];
  fadeEnd(x, drumRate, math.min(len * 300, 60));
  rise(x, 3);
  return drum(name, x);
}

/// A reversed cymbal: swells up to its end (cut with a 12 ms fade, as a
/// producer would trim it into the downbeat).
SampleData reverseCymbal(String name, {double len = 1.3, int seed = 31}) {
  final n = (drumRate * len).round();
  final rng = Rng(seed);
  final metal = hardHat('x', decay: 0.6, len: len, hpHz: 4000, seed: seed).pcm;
  final x = hp([for (var i = 0; i < n; i++) rng.next()], 3500, drumRate);
  final y = <double>[];
  for (var i = 0; i < n; i++) {
    final t = (n - i) / drumRate; // time before the end
    y.add((x[i] * 0.6 + metal[n - 1 - i] / 127 * 0.8) * math.exp(-t / 0.4));
  }
  fadeEnd(y, drumRate, 12);
  return drum(name, y, peak: 0.9);
}

// ---------------------------------------------------------------------------
// The record: our own dark band, chopped
// ---------------------------------------------------------------------------

enum Voice { piano, strings, stab, brass, bell, pluck, rhodes, organ }

/// One note (or chord) of the record: at [beat], for [beats], [vel] 0..1.
class RecNote {
  const RecNote(
    this.beat,
    this.notes,
    this.beats,
    this.voice, [
    this.vel = 0.8,
  ]);
  final double beat, beats, vel;
  final List<int> notes;
  final Voice voice;
}

/// One note of [v] lasting [dur] seconds (plus its release) at [rate].
List<double> _note(Voice v, int midi, double dur, double vel, int rate) {
  final f = mtof(midi);
  final rel = switch (v) {
    Voice.piano => 0.12,
    Voice.bell => 1.2,
    Voice.pluck => 0.05,
    Voice.rhodes => 0.15,
    Voice.stab => 0.08,
    _ => 0.16,
  };
  final n = ((dur + rel) * rate).round();
  final out = List<double>.filled(n, 0);
  double off(double t) =>
      t < dur ? 1.0 : math.exp(-(t - dur) / (rel / 3)).toDouble();
  switch (v) {
    case Voice.piano:
      // Stretched partials of a struck string (B = 0.0004), the upper ones
      // dying first, two strings a hair apart; the hammer's thump.
      const b = 0.0004;
      final rng = Rng(midi * 7 + 1);
      final thump = lp([for (var i = 0; i < 600; i++) rng.next()], 900, rate);
      for (var k = 1; k <= 18; k++) {
        final fk = f * k * math.sqrt(1 + b * k * k);
        if (fk > rate * 0.42) break;
        final a = math.pow(k, -(1.45 - 0.55 * vel)).toDouble();
        final tau = 2.6 / (1 + 0.32 * k) * (midi < 52 ? 1.4 : 1);
        for (final det in const [1.0, 1.0008]) {
          final w = 2 * math.pi * fk * det / rate;
          for (var i = 0; i < n; i++) {
            final t = i / rate;
            final env =
                (0.55 * math.exp(-t / (tau * 0.18)) +
                0.45 * math.exp(-t / tau));
            out[i] += math.sin(w * i + k) * a * env * off(t) * 0.5;
          }
        }
      }
      for (var i = 0; i < 600 && i < n; i++) {
        out[i] += thump[i] * 0.8 * vel * math.exp(-i / rate / 0.008);
      }
    case Voice.strings || Voice.stab || Voice.brass:
      // Detuned band-limited saws; strings bow in slowly with vibrato,
      // stabs bite, brass opens its tone with the breath.
      final stab = v == Voice.stab;
      final brass = v == Voice.brass;
      final dets = brass ? const [-0.05, 0.05] : const [-0.08, 0.0, 0.09];
      final attack = stab ? 0.006 : (brass ? 0.035 : 0.12);
      var y = 0.0;
      final ph = List<double>.filled(dets.length, 0);
      final ratio = [for (final d in dets) math.pow(2, d / 12).toDouble()];
      for (var i = 0; i < n; i++) {
        final t = i / rate;
        final vib =
            1 +
            0.0028 *
                math.sin(2 * math.pi * 5.3 * t) *
                (t > 0.25 ? 1 : t / 0.25);
        var s = 0.0;
        for (var d = 0; d < dets.length; d++) {
          final fd = f * ratio[d] * vib;
          final dt = fd / rate;
          ph[d] += dt;
          if (ph[d] >= 1) ph[d] -= 1;
          s += 2 * ph[d] - 1 - _blep(ph[d], dt);
        }
        s /= dets.length;
        final env =
            (t < attack ? t / attack : 1.0) *
            (stab
                ? (0.35 + 0.65 * math.exp(-t / 0.09))
                : (brass ? (0.8 + 0.2 * math.exp(-t / 0.15)) : 1.0)) *
            off(t);
        // Tone: the cutoff follows the envelope (brass and stabs open up).
        final cut = brass
            ? 500 + 3800 * env * (0.6 + 0.4 * math.exp(-t / 0.3)) * vel
            : (stab ? 900 + 4200 * math.exp(-t / 0.12) : 2600 + 900 * vel);
        final a = 1 - math.exp(-2 * math.pi * cut / rate);
        y += (s - y) * a;
        out[i] = y * env;
      }
    case Voice.bell:
      // Celesta / music box: FM at an inharmonic ratio, ringing.
      for (var i = 0; i < n; i++) {
        final t = i / rate;
        final w = 2 * math.pi * f * t;
        final idx = 2.2 * math.exp(-t / 0.08) + 0.25;
        final env = math.exp(-t / 0.9) * (t < 0.001 ? t / 0.001 : 1) * off(t);
        out[i] = math.sin(w + idx * math.sin(w * 3.5)) * env;
      }
    case Voice.pluck:
      // Pizzicato strings: harmonics dying fast, the top ones faster.
      for (var k = 1; k <= 10; k++) {
        final fk = f * k;
        if (fk > rate * 0.42) break;
        final w = 2 * math.pi * fk / rate;
        for (var i = 0; i < n; i++) {
          final t = i / rate;
          out[i] += math.sin(w * i) / k * math.exp(-t * (5 + 3.5 * k)) * off(t);
        }
      }
    case Voice.rhodes:
      for (var i = 0; i < n; i++) {
        final t = i / rate;
        final w = 2 * math.pi * f * t;
        final idx = (1.1 * math.exp(-t / 0.22) + 0.22) * (0.6 + 0.4 * vel);
        final env = math.exp(-t / 1.6) * (0.75 + 0.25 * math.exp(-t / 0.12));
        final bell = math.sin(w * 14) * math.exp(-t / 0.025) * 0.12;
        final r = t < 0.002 ? t / 0.002 : 1.0;
        out[i] = (math.sin(w + math.sin(w) * idx) + bell) * env * r * off(t);
      }
    case Voice.organ:
      // A drawbar organ (8', 4', 2 2/3') with a touch of key click.
      for (var i = 0; i < n; i++) {
        final t = i / rate;
        final w = 2 * math.pi * f * t;
        final env = (t < 0.004 ? t / 0.004 : 1.0) * off(t);
        out[i] =
            (math.sin(w) + 0.6 * math.sin(2 * w) + 0.4 * math.sin(3 * w)) *
            env *
            0.6;
      }
  }
  return [for (final s in out) s * vel];
}

/// Our record's audio: [notes] at [bpm] for [beats], then cut like a
/// producer would (bass filtered out, top end of an old pressing, a room,
/// a little saturation). Raw doubles at [chopRate], ending in silence.
List<double> recordAudio(
  List<RecNote> notes,
  double beats,
  double bpm, {
  double hpHz = 160,
  double lpHz = 6800,
  double drive = 1.7,
  double roomAmt = 0.16,
  double fadeMs = 90,
}) {
  const rate = chopRate;
  final beat = 60 / bpm;
  final n = (beats * beat * rate).round();
  final x = List<double>.filled(n, 0);
  for (final e in notes) {
    for (final m in e.notes) {
      final roll = m < 55 ? 0.0 : 0.006;
      final start = ((e.beat * beat + roll) * rate).round();
      if (start >= n) continue;
      final y = _note(e.voice, m, e.beats * beat, e.vel, rate);
      final g = switch (e.voice) {
        Voice.piano => 0.36,
        Voice.strings => 0.34,
        Voice.stab => 0.4,
        Voice.brass => 0.36,
        Voice.bell => 0.22,
        Voice.pluck => 0.5,
        Voice.rhodes => 0.3,
        Voice.organ => 0.25,
      };
      for (var i = 0; i < y.length && start + i < n; i++) {
        x[start + i] += y[i] * g;
      }
    }
  }
  var y = room(x, rate, [
    (23, roomAmt),
    (37, roomAmt * 0.7),
    (53, roomAmt * 0.4),
  ]);
  y = hp(hp(y, hpHz, rate), hpHz * 0.7, rate);
  y = lp(lp(y, lpHz, rate), lpHz * 1.3, rate);
  y = [for (final v in y) tanh(v * drive) / drive];
  fadeEnd(y, rate, fadeMs);
  rise(y, 10);
  return y;
}

/// A chop of the record for Paula, its root note [root].
SampleData chopOf(String name, List<double> audio, {int root = rootNote}) =>
    SampleData(name, to8(audio), chopRate, root: root);

// ---------------------------------------------------------------------------
// The turntable
// ---------------------------------------------------------------------------

/// Sources the DJ scratches (at [chopRate]): stabs from our own band.
List<double> stabSource(List<int> notes, Voice voice, {double len = 0.5}) {
  final x = recordAudio(
    [RecNote(0, notes, len * 1.5, voice, 0.95)],
    len * 1.5 * 2,
    120,
    hpHz: 220,
    lpHz: 7500,
    drive: 2.2,
    roomAmt: 0.08,
    fadeMs: 60,
  );
  final y = x.sublist(0, (len * chopRate).round());
  fadeEnd(y, chopRate, 40);
  return y;
}

/// An orchestra hit: strings, brass and a stab over a low piano, at once.
List<double> orchHitSource(List<int> notes, {double len = 0.55}) {
  final hit = [
    RecNote(0, notes, 0.6, Voice.stab, 1),
    RecNote(0, notes, 0.6, Voice.brass, 0.9),
    RecNote(0, [notes.first - 12, notes.first], 0.6, Voice.piano, 1),
  ];
  final x = recordAudio(
    hit,
    2,
    120,
    hpHz: 200,
    lpHz: 7800,
    drive: 2.6,
    roomAmt: 0.1,
    fadeMs: 50,
  );
  final y = x.sublist(0, (len * chopRate).round());
  fadeEnd(y, chopRate, 40);
  return y;
}

/// Struck metal (for scratching an anvil): a [metalHit] at [chopRate].
List<double> clangSource({double f = 240, double len = 0.5}) {
  final s = metalHit('src', f: f, decay: 0.35, len: len + 0.1, drive: 1.6);
  final raw = [for (final v in s.pcm) v / 127.0];
  // Resample 26 kHz -> 16.7 kHz.
  final n = (len * chopRate).round();
  return [
    for (var i = 0; i < n; i++)
      () {
        final p = i * drumRate / chopRate;
        final k = p.floor();
        if (k + 1 >= raw.length) return 0.0;
        return raw[k] + (raw[k + 1] - raw[k]) * (p - k);
      }(),
  ];
}

typedef Fader = bool Function(double u);

/// One stroke of the hand: [share] of the move's time, from [from] to
/// [to] (in spans of the source's sweet spot), the fader open where
/// [fader] says. [curve]: 'ease' (a hand's push), 'lin', 'ripple'
/// (hydroplane friction), 'play' (let go: normal speed from [from]),
/// 'spin' (a backspin from [from], slowing down), 'stop' (the
/// turntable switched off: slowing from normal speed to a standstill).
class Stroke {
  const Stroke(
    this.share,
    this.from,
    this.to, {
    this.fader,
    this.curve = 'ease',
  });
  final double share, from, to;
  final Fader? fader;
  final String curve;
}

bool _closed(double u) => false;

/// Open except [k] short cuts (a one-click flare has k = 1).
Fader _clicks(int k, {double width = 0.09}) => (u) {
  for (var i = 1; i <= k; i++) {
    final c = i / (k + 1);
    if ((u - c).abs() < width / 2) return false;
  }
  return true;
};

/// Closed except [k] quick taps open (crab: 4, twiddle: 2).
Fader _taps(int k, {double width = 0.11}) => (u) {
  for (var i = 0; i < k; i++) {
    final c = (i + 0.5) / k;
    if ((u - c).abs() < width / 2) return true;
  }
  return false;
};

/// The strokes of each move (shares add up to 1).
List<Stroke> moveStrokes(String name) => switch (name) {
  'baby' => const [Stroke(0.5, 0, 1), Stroke(0.5, 1, 0)],
  'scrub' => const [
    Stroke(0.25, 0, 0.55),
    Stroke(0.25, 0.55, 0),
    Stroke(0.25, 0, 0.55),
    Stroke(0.25, 0.55, 0),
  ],
  'forward' => const [Stroke(0.4, 0, 1), Stroke(0.6, 1, 0, fader: _closed)],
  'backward' => const [Stroke(0.4, 0, 1, fader: _closed), Stroke(0.6, 1, 0)],
  'stab' => const [Stroke(0.22, 0, 0.8), Stroke(0.78, 0.8, 0, fader: _closed)],
  'chirp' => [
    Stroke(0.5, 0, 1, fader: (u) => u < 0.55),
    Stroke(0.5, 1, 0, fader: (u) => u > 0.45),
  ],
  'chirpflare' => [
    Stroke(0.5, 0, 1, fader: (u) => u < 0.3 || (u > 0.45 && u < 0.6)),
    Stroke(0.5, 1, 0, fader: (u) => u > 0.7 || (u > 0.4 && u < 0.55)),
  ],
  'transform' => [
    Stroke(0.5, 0, 1.3, fader: (u) => (u * 8).floor().isEven),
    Stroke(0.5, 1.3, 0, fader: (u) => (u * 6).floor().isEven),
  ],
  'transformer' => [
    Stroke(0.5, 0, 1.2, fader: (u) => (u * 12).floor().isEven),
    Stroke(0.5, 1.2, 0, fader: (u) => (u * 12).floor().isOdd),
  ],
  'flare' => [
    Stroke(0.5, 0, 1, fader: _clicks(1)),
    Stroke(0.5, 1, 0, fader: _clicks(1)),
  ],
  'flare2' => [
    Stroke(0.5, 0, 1.2, fader: _clicks(2)),
    Stroke(0.5, 1.2, 0, fader: _clicks(2)),
  ],
  'orbit' => [
    Stroke(0.25, 0, 1, fader: _clicks(1, width: 0.12)),
    Stroke(0.25, 1, 0, fader: _clicks(1, width: 0.12)),
    Stroke(0.25, 0, 1, fader: _clicks(1, width: 0.12)),
    Stroke(0.25, 1, 0, fader: _clicks(1, width: 0.12)),
  ],
  'crab' => [
    Stroke(0.5, 0, 1.1, fader: _taps(4)),
    Stroke(0.5, 1.1, 0, fader: _taps(4)),
  ],
  'twiddle' => [
    Stroke(0.5, 0, 1, fader: _taps(2, width: 0.2)),
    Stroke(0.5, 1, 0, fader: _taps(2, width: 0.2)),
  ],
  'tear' => const [
    Stroke(0.25, 0, 0.5),
    Stroke(0.25, 0.5, 1),
    Stroke(0.5, 1, 0),
  ],
  'tear3' => const [
    Stroke(0.34, 0, 1),
    Stroke(0.33, 1, 0.45),
    Stroke(0.33, 0.45, 0),
  ],
  'scribble' => [
    for (var i = 0; i < 12; i++)
      Stroke(1 / 12, i.isEven ? 0.15 : 0.32, i.isEven ? 0.32 : 0.15),
  ],
  'hydro' => const [
    Stroke(0.72, 0, 1.6, curve: 'ripple'),
    Stroke(0.28, 1.6, 0, fader: _closed),
  ],
  'drag' => const [
    Stroke(0.8, 0, 0.7, curve: 'lin'),
    Stroke(0.2, 0.7, 0, fader: _closed),
  ],
  'release' => const [Stroke(1, 0, 0, curve: 'play')],
  'backspin' => const [Stroke(1, 1, 0, curve: 'spin')],
  'powerdown' => const [Stroke(1, 0, 0, curve: 'stop')],
  _ => throw ArgumentError('scratch move $name'),
};

double _readAt(List<double> s, double pos) {
  if (pos < 0 || pos >= s.length - 1) return 0;
  final i = pos.floor();
  final f = pos - i;
  return s[i] + (s[i + 1] - s[i]) * f;
}

/// Bakes [move] over [seconds] of a hand on a record holding [source]: the
/// record follows the strokes, its speed bending pitch (and level: a slow
/// drag is quiet and dull), friction hissing with it, the crossfader
/// cutting it in about half a millisecond. [span] is the length (s) of
/// the sound the hand works on; [start] where it begins.
List<double> bakeMove(
  List<double> source,
  String move,
  double seconds, {
  double span = 0.22,
  double start = 0,
  int seed = 1,
}) {
  const rate = chopRate;
  final strokes = moveStrokes(move);
  final rng = Rng(
    seed + move.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0xffff),
  );
  final out = <double>[];
  var fade = 0.0, gain = 0.0, hiss = 0.0;
  var prevPos = start * rate;
  for (final k in strokes) {
    final dur = k.share * seconds;
    final n = math.max(1, (dur * rate).round());
    for (var i = 0; i < n; i++) {
      final u = i / n;
      final double pos;
      switch (k.curve) {
        case 'play':
          pos = (start + k.from * span) * rate + i;
        case 'stop':
          // The platter powered off: from normal speed down to a stop in
          // 85 % of the move (constant braking), then still.
          final t = i / rate;
          final tb = dur * 0.85;
          final tt = math.min(t, tb);
          pos = (start + k.from * span + tt - tt * tt / (2 * tb)) * rate;
        case 'spin':
          // Thrown backwards at 4x, slowing (friction) to a stop.
          final t = i / rate;
          const v0 = 4.0, tau = 0.35;
          pos =
              (start + k.from * span) * rate -
              v0 * tau * (1 - math.exp(-t / tau)) * rate;
        case 'lin':
          pos = (start + span * (k.from + (k.to - k.from) * u)) * rate;
        case 'ripple':
          final e = 0.5 - 0.5 * math.cos(math.pi * u);
          final rip = 0.012 * math.sin(2 * math.pi * 38 * u * dur);
          pos = (start + span * (k.from + (k.to - k.from) * e) + rip) * rate;
        default:
          final e = 0.5 - 0.5 * math.cos(math.pi * u);
          pos = (start + span * (k.from + (k.to - k.from) * e)) * rate;
      }
      final v = (pos - prevPos).abs(); // speed (1 = normal)
      prevPos = pos;
      final open = (k.fader?.call(u) ?? true) ? 1.0 : 0.0;
      fade += (open - fade) * 0.1;
      final target = math.pow(math.min(1.2, v / 0.8), 0.6).toDouble();
      gain += (target - gain) * 0.05;
      hiss += (rng.next() - hiss) * 0.45;
      final s = _readAt(source, pos) * gain + hiss * 0.035 * math.min(v, 3);
      out.add(s * fade);
    }
  }
  final y = lp(hp(out, 90, rate), 7600, rate);
  fadeEnd(y, rate, 5);
  rise(y, 3);
  return y;
}

/// The DJ on a Paula part: writes scratch moves on rows, one sample per
/// move and length (shared when they repeat).
class Dj {
  Dj(this.p, {required this.bpm, required this.decks, this.span = 0.22});

  final Part p;
  final double bpm;

  /// Sources by name (each a deck with its own record).
  final Map<String, List<double>> decks;
  final double span;
  final _inst = <String, int>{};

  /// Rows written so far (for the report).
  int moves = 0;
  final used = <String>{};

  int _instrument(String deck, String move, double seconds, double spanX) {
    final ms = (seconds * 1000).round();
    final key = '$deck/$move/$ms/$spanX';
    return _inst.putIfAbsent(key, () {
      final src = decks[deck]!;
      final x = bakeMove(src, move, seconds, span: span * spanX, seed: ms);
      final name = '$deck ${move[0].toUpperCase()}${move.substring(1)} ${ms}ms';
      return p.instrument(
        Instrument(
          name: name,
          sample: SampleData(
            name,
            to8(x, peak: 0.95),
            chopRate,
            root: rootNote,
          ),
        ),
      );
    });
  }

  /// One move at [row] lasting [rows] rows (swing included).
  void cut(
    int ch,
    int row,
    String move,
    int rows, {
    String? deck,
    int vol = 13,
    double spanX = 1,
    int note = rootNote,
  }) {
    final d = deck ?? decks.keys.first;
    final secs = rowSeconds(row, rows, bpm, p.swing);
    p.put(
      ch,
      row,
      note: note,
      inst: _instrument(d, move, secs, spanX),
      vol: vol,
    );
    moves++;
    used.add(move);
  }

  /// A routine from [row]: "chirp:2 crab:2 r:2 orbit:4 deck=orch tear:2"
  /// (lengths in rows; r = rest; "deck=x" switches records; "v=n" sets
  /// the volume; "chirp@3" plays the record 3 semitones faster; a move
  /// ending in "+" is pushed further into the sound). Returns the row
  /// after it.
  int routine(int ch, int row, String text, {String? deck, int vol = 13}) {
    var r = row;
    var d = deck;
    var v = vol;
    for (final tok in text.trim().split(RegExp(r'\s+'))) {
      if (tok.isEmpty) continue;
      if (tok.startsWith('deck=')) {
        d = tok.substring(5);
        continue;
      }
      if (tok.startsWith('v=')) {
        v = int.parse(tok.substring(2));
        continue;
      }
      final parts = tok.split(':');
      final len = int.parse(parts[1]);
      var name = parts[0];
      var note = rootNote;
      if (name.contains('@')) {
        // A pitch offset: the record sped up or slowed down (the platter's
        // pitch control), which also shortens or stretches the move.
        note += int.parse(name.split('@')[1]);
        name = name.split('@')[0];
      }
      var spanX = 1.0;
      if (name.endsWith('+')) {
        name = name.substring(0, name.length - 1);
        spanX = 1.6;
      }
      if (name == 'r') {
        if (!p.hasNote(ch, r)) p.put(ch, r, note: noteCut);
      } else {
        cut(ch, r, name, len, deck: d, vol: v, spanX: spanX, note: note);
      }
      r += len;
    }
    if (!p.hasNote(ch, r)) p.put(ch, r, note: noteCut);
    return r;
  }
}

// ---------------------------------------------------------------------------
// Tracker helpers
// ---------------------------------------------------------------------------

Envelope env(List<int> v, {int loop = -1, int release = -1}) =>
    Envelope(v, loop, release);

/// Held at [hold], then a release tail down to zero over [tail] frames.
Envelope sustainEnv(int hold, int tail, {List<int> attack = const []}) {
  final rel = [for (var i = 1; i <= tail; i++) (hold * (1 - i / tail)).round()];
  final at = attack.length;
  return env([...attack, hold, ...rel], loop: at, release: at);
}

/// Delayed vibrato (1/16 semitones) after [delay] frames, a scoop up into
/// the note of [scoop] sixteenths.
Envelope vibratoEnv({int delay = 16, int depth = 3, int scoop = 0}) {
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

/// A record's wow, frame-stepped in 1/16 semitones.
Envelope wowEnv({double depth = 2}) => env([
  for (var i = 0; i < 48; i++)
    (depth * math.sin(2 * math.pi * i / 48) +
            depth * 0.3 * math.sin(2 * math.pi * (i * 3 / 48 + 0.3)))
        .round(),
], loop: 0);

/// Writes a stutter of [inst] on [ch]: hits at [rows] (offsets from
/// [row]), each cut after [frames] frames (the classic SP-1200 gate).
void stutter(
  Part p,
  int ch,
  int row,
  int inst,
  int note,
  List<int> rows, {
  int vol = 13,
  int frames = 5,
  int fall = 0,
}) {
  for (var i = 0; i < rows.length; i++) {
    p.put(
      ch,
      row + rows[i],
      note: note,
      inst: inst,
      vol: math.max(1, vol - i * fall),
      fx: 'S',
      param: frames,
    );
  }
}

/// Checks a Paula part's samples fit the hardware: each under 128 KB
/// (64K words) and all of them in 512 KB of chip RAM.
String paulaCheck(Part p) {
  final samples = [for (final i in p.instruments) ?i.sample];
  for (final s in samples) {
    if (s.pcm.length >= 131072) {
      throw StateError(
        '${s.name}: ${s.pcm.length} bytes is too long for Paula',
      );
    }
  }
  final bytes = paulaBytes(samples);
  if (bytes >= 512 * 1024) {
    throw StateError('${p.name}: $bytes bytes of samples over 512 KB');
  }
  return '${p.name}: ${samples.length} samples, ${bytes ~/ 1024} KB of chip RAM';
}

/// SNES samples made here: a string section, a brass section, timpani,
/// a celesta and a low piano note, looped on whole cycles like the
/// kit's (root A-4 unless noted, 800-sample loops at 32 kHz).
SampleData snesStrings() {
  const attack = 3200, loopLen = 16000; // loop: 220 cycles of A-4
  const f = 440.0;
  final x = <double>[];
  // Three detuned "players" whose detune is a whole number of cycles over
  // the loop (1 and 2 extra cycles), so the ensemble loops cleanly.
  const extra = [0.0, 1.0, -1.0];
  for (var i = 0; i < attack + loopLen; i++) {
    final t = i / snesRate;
    var v = 0.0;
    for (final e in extra) {
      final fe = f + e * snesRate / loopLen;
      for (var h = 1; h * fe < 9000; h++) {
        v +=
            math.sin(2 * math.pi * fe * h * t + h * (1 + e)) /
            h *
            (h < 6 ? 1 : 0.6);
      }
    }
    x.add(v);
  }
  final y = lp(x, 4200, snesRate);
  rise(y, 400);
  return SampleData(
    'Strings',
    to8(y, peak: 0.9),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 10,
    decayRate: 0,
    sustainLevel: 7,
    sustainRate: 0,
    echo: true,
  );
}

/// A brass section: bright saw-like harmonics with a nasal formant and a
/// breathy attack.
SampleData snesBrass() {
  const attack = 1600, loopLen = 800;
  const f = 440.0;
  final rng = Rng(77);
  final breath = bp(
    [for (var i = 0; i < attack; i++) rng.next()],
    1400,
    1,
    snesRate,
  );
  double formant(double hz) =>
      0.5 * math.exp(-math.pow((hz - 600) / 400, 2)) +
      math.exp(-math.pow((hz - 1300) / 600, 2)) +
      0.5 * math.exp(-math.pow((hz - 2800) / 1200, 2));
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = 0.0;
    for (var h = 1; h * f < 12000; h++) {
      final open = 1 - math.exp(-t / (0.005 + 0.004 * h));
      v += math.sin(w * h) * (0.3 + formant(h * f)) * open / h;
    }
    if (i < attack) v += breath[i] * 0.4 * math.exp(-tt / 0.02);
    x.add(v);
  }
  rise(x, 16);
  return SampleData(
    'Brass',
    to8(x, peak: 0.9),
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

/// Timpani: a tuned drum, root A-2; the S-DSP's decay rings it out.
SampleData snesTimpani() {
  const n = 9600; // 0.3 s attack, then a 3200-sample loop (11 cycles)
  const loopLen = 3200;
  const f = 110.0;
  final rng = Rng(5);
  final thud = lp([for (var i = 0; i < n; i++) rng.next()], 400, snesRate);
  const modes = [1.0, 1.5, 1.99, 2.44];
  final x = <double>[];
  for (var i = 0; i < n + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, n) / snesRate;
    var v = 0.0;
    for (var k = 0; k < modes.length; k++) {
      // The upper modes are gone by the loop (it holds the fundamental).
      final gone = i < n ? math.pow(1 - i / n, 2).toDouble() : 0.0;
      final a = k == 0 ? 1.0 : 0.5 * math.exp(-t / (0.08 / k)) / (k + 1) * gone;
      v += math.sin(2 * math.pi * f * modes[k] * tt) * a;
    }
    if (i < n) v += thud[i] * 3 * math.exp(-tt / 0.015);
    x.add(v);
  }
  rise(x, 8);
  return SampleData(
    'Timpani',
    to8(x),
    snesRate,
    root: 45,
    loop: n,
  ).copyWith(attackRate: 15, decayRate: 4, sustainLevel: 2, sustainRate: 14);
}

/// A celesta: bright bell partials over the first 120 ms, then whole cycles
/// of its tone (the S-DSP rings it out).
SampleData snesCelesta() {
  const attack = 3200, loopLen = 800;
  const f = 440.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    final w = 2 * math.pi * f * tt;
    var v = math.sin(w) + 0.2 * math.sin(2 * w) * math.exp(-t / 0.1);
    if (i < attack) {
      final gone = math.pow(1 - i / attack, 2);
      v +=
          (0.5 * math.sin(4 * w) * math.exp(-tt / 0.04) +
              0.3 * math.sin(7 * w) * math.exp(-tt / 0.015)) *
          gone;
    }
    x.add(v);
  }
  rise(x, 6);
  return SampleData(
    'Celesta',
    to8(x, peak: 0.9),
    snesRate,
    root: rootNote,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 3,
    sustainLevel: 2,
    sustainRate: 16,
    echo: true,
  );
}

/// A low, dark piano note for the S-DSP, root A-2 (11 cycles loop).
SampleData snesPiano() {
  const attack = 8000, loopLen = 3200;
  const f = 110.0;
  final x = <double>[];
  for (var i = 0; i < attack + loopLen; i++) {
    final tt = i / snesRate;
    final t = math.min(i, attack) / snesRate;
    var v = 0.0;
    for (var k = 1; k <= 20; k++) {
      final fk = f * k;
      final a = math.pow(k, -1.1) * math.exp(-t * k * 0.9);
      v += math.sin(2 * math.pi * fk * tt + k) * a;
    }
    x.add(v);
  }
  rise(x, 8);
  return SampleData(
    'Dark Piano',
    to8(x),
    snesRate,
    root: 45,
    loop: attack,
  ).copyWith(
    attackRate: 15,
    decayRate: 3,
    sustainLevel: 3,
    sustainRate: 12,
    echo: true,
  );
}

/// Delays a part's very first notes by three frames (~50 ms): the master
/// limiter's envelope starts at rest, so a sound right at sample 0 would
/// slip past it and its peak would set the whole master's level.
void quietStart(Part p) {
  for (var ch = 0; ch < p.channels; ch++) {
    final c = p.at(ch, 0);
    if (c.note >= 0 && c.fx.isEmpty) p.put(ch, 0, fx: 'G', param: 3);
  }
}

// ---------------------------------------------------------------------------
// Grinding guitars on the YM2612
// ---------------------------------------------------------------------------

/// A distorted guitar the way Mega Drive composers made one: the growl
/// patch (algorithm 0, the operators in series, feedback near the top)
/// with its brightness up for open power chords and down, short, for
/// palm-muted chugs. Two takes (the second a few cents sharp) for a
/// double-tracked rhythm guitar. The Model 1's 3.4 kHz output filter
/// keeps it from getting shrill.
class Guitars {
  Guitars(this.p, {this.vol = 14}) {
    open = p.instrument(
      Instrument(
        name: 'Power Chord',
        patch: 'growl',
        volume: sustainEnv(15, 4),
        duty: env([14, 13, 12, 12, 11]),
      ),
    );
    mute = p.instrument(
      Instrument(
        name: 'Palm Mute',
        patch: 'growl',
        volume: env([15, 12, 9, 6, 3, 1, 0]),
        duty: env([10, 8, 7, 6]),
      ),
    );
    openB = p.instrument(
      Instrument(
        name: 'Power Chord (double)',
        patch: 'growl',
        volume: sustainEnv(15, 4),
        duty: env([13, 13, 12, 11, 11]),
        pitch: env([2]),
      ),
    );
    muteB = p.instrument(
      Instrument(
        name: 'Palm Mute (double)',
        patch: 'growl',
        volume: env([15, 12, 9, 6, 3, 1, 0]),
        duty: env([9, 8, 7, 6]),
        pitch: env([2]),
      ),
    );
  }

  final Part p;
  final int vol;
  late final int open, mute, openB, muteB;

  /// The low E..D# power chord root for pitch class [pc].
  static int low(int pc) => 40 + ((pc - 40) % 12 + 12) % 12;

  /// A power chord (root, fifth, octave) on channels 0-2 and its double on
  /// 3-5 at [row] for [len] rows; [palm] = a muted chug.
  void chord(int row, int root, int len, {bool palm = false, int? v}) {
    final notes = [root, root + 7, root + 12];
    for (var k = 0; k < 3; k++) {
      p.note(
        k,
        row,
        notes[k],
        len,
        inst: palm ? mute : open,
        vol: v ?? vol,
        end: palm ? '' : '=',
      );
      p.note(
        3 + k,
        row,
        notes[k],
        len,
        inst: palm ? muteB : openB,
        vol: (v ?? vol) - 1,
        end: palm ? '' : '=',
      );
    }
  }

  /// A bar of riff: (row, rows, open?) hits on the chord's [root].
  void riff(int bar, int root, List<(int, int, bool)> pattern) {
    for (final (row, len, o) in pattern) {
      chord(barRow(bar) + row, root, len, palm: !o);
    }
  }
}

// ---------------------------------------------------------------------------
// The music video's song map (Puppet Stage lib/src/mv/song_map.dart)
// ---------------------------------------------------------------------------

/// Note-ons of [p] in each bar (all channels).
List<int> notesPerBar(Part p, int bars) {
  final out = List<int>.filled(bars, 0);
  for (var b = 0; b < bars; b++) {
    for (var ch = 0; ch < p.channels; ch++) {
      for (var r = b * rowsPerBar; r < (b + 1) * rowsPerBar; r++) {
        if (p.at(ch, r).note >= 0) out[b]++;
      }
    }
  }
  return out;
}

/// How late (ms) each hit of channel [ch] of [p] starts in [audio] (the
/// channel on its own, stereo), as the median over the hits that stand
/// alone: the first millisecond within -25..+45 ms of the row's time where
/// the level reaches a quarter of that window's peak (hits that start on
/// another sound's tail are left out). Even and odd rows
/// are reported apart (swing moves the odd rows).
({double even, double odd, int evenN, int oddN}) hitLag(
  Part p,
  HardTrack t,
  int ch,
  Float32List audio, {
  int swing = -1,
}) {
  final sw = swing < 0 ? t.swing : swing;
  final ms = sr ~/ 1000;
  // (44 samples a bin: a bin is 0.9977 ms.)
  final bin = ms * 1000 / sr;
  final n = audio.length ~/ 2 ~/ ms;
  final env = Float32List(n);
  for (var i = 0; i < n; i++) {
    var m = 0.0;
    for (var k = 0; k < ms; k++) {
      final j = (i * ms + k) * 2;
      m = math.max(m, math.max(audio[j].abs(), audio[j + 1].abs()));
    }
    env[i] = m;
  }
  final even = <double>[], odd = <double>[];
  var previous = -1.0;
  for (var r = 0; r < t.endBar * rowsPerBar; r++) {
    final c = p.at(ch, r);
    if (c.note < 0) continue;
    final at =
        (rowStart(r, t.bpm, sw) + (c.fx == 'G' ? c.param : 0) / t.timerHz) *
        1000;
    final alone = previous < 0 || at - previous > 250;
    previous = at;
    if (!alone) continue;
    final here = at / bin;
    final from = (here - 25).round(), to = (here + 45).round();
    if (from < 1 || to >= n) continue;
    var peak = 0.0;
    for (var i = from; i <= to; i++) {
      peak = math.max(peak, env[i]);
    }
    // (A hit that starts on another sound's tail has no clear start.)
    if (peak < 0.01 || env[from] >= peak * 0.1) continue;
    for (var i = from; i <= to; i++) {
      if (env[i] >= peak * 0.25) {
        (r.isEven ? even : odd).add((i - here) * bin);
        break;
      }
    }
  }
  double median(List<double> l) {
    if (l.isEmpty) return double.nan;
    final x = [...l]..sort();
    return x[x.length ~/ 2];
  }

  return (
    even: median(even),
    odd: median(odd),
    evenN: even.length,
    oddN: odd.length,
  );
}

/// Where the first loud sample of [a] and [b] (the master against a stem)
/// sit relative to each other: the lag (ms, -40..40) with the best match of
/// their 1 ms levels.
int bestLagBetween(Float32List a, Float32List b) {
  final ms = sr ~/ 1000;
  List<double> level(Float32List x) => [
    for (var i = 0; i + ms <= x.length ~/ 2; i += ms)
      () {
        var m = 0.0;
        for (var k = 0; k < ms; k++) {
          m = math.max(m, (x[(i + k) * 2].abs() + x[(i + k) * 2 + 1].abs()));
        }
        return m;
      }(),
  ];
  final la = level(a), lb = level(b);
  final n = math.min(la.length, lb.length) - 50;
  var best = 0;
  var bestScore = -1.0;
  for (var lag = -40; lag <= 40; lag++) {
    var s = 0.0;
    for (var i = 50; i < n; i++) {
      s += la[i] * lb[i + lag];
    }
    if (s > bestScore) {
      bestScore = s;
      best = lag;
    }
  }
  return best;
}

/// The song map of [t] for the music video: [bpm], where bar 1 starts in
/// [master] (0: nothing is added before the first row; the timing check
/// below proves it), and for each bar the video section (from the track's
/// own [HardTrack.sections]), the energy (half how many notes its parts
/// play, half how loud the master is) and whether the DJ cuts (the DJ part
/// plays three notes or more in the bar). Returns the JSON and a report.
({Map<String, Object?> json, String report}) songMapFor(
  HardTrack t,
  Map<String, Part> parts,
  Float32List master, {
  Map<int, Float32List>? drumChannels,
}) {
  final bars = t.endBar;
  // Section of each bar.
  final names = List<String>.filled(bars, '');
  final video = List<String>.filled(bars, 'verse');
  for (final (name, from, to) in t.sections) {
    for (var b = from; b < to && b < bars; b++) {
      names[b] = name;
      video[b] = t.videoSections[name] ?? 'verse';
    }
  }
  // Note density, per part normalised by its busiest bars.
  final density = List<double>.filled(bars, 0);
  var weights = 0.0;
  for (final e in parts.entries) {
    final n = notesPerBar(e.value, bars);
    final sorted = [...n]..sort();
    final top = math.max(1, sorted[(bars * 0.9).floor().clamp(0, bars - 1)]);
    final w = t.videoWeights[e.key] ?? 1.0;
    weights += w;
    for (var b = 0; b < bars; b++) {
      density[b] += w * math.min(1.0, n[b] / top);
    }
  }
  for (var b = 0; b < bars; b++) {
    density[b] /= math.max(weights, 1e-9);
  }
  // Loudness of each bar (RMS dB), 0..1 between the quietest and loudest.
  final barFrames = 240 / t.bpm * sr;
  final loud = List<double>.filled(bars, 0);
  for (var b = 0; b < bars; b++) {
    final a = (b * barFrames).round();
    final z = math.min(master.length ~/ 2, ((b + 1) * barFrames).round());
    var e = 1e-12;
    for (var i = a; i < z; i++) {
      e +=
          (master[i * 2] * master[i * 2] +
              master[i * 2 + 1] * master[i * 2 + 1]) /
          2;
    }
    loud[b] = z > a ? 10 * math.log(e / (z - a)) / math.ln10 : -90;
  }
  final lo = loud.reduce(math.min), hi = loud.reduce(math.max);
  final dj = parts['dj'] == null ? null : notesPerBar(parts['dj']!, bars);
  final energy = <double>[
    for (var b = 0; b < bars; b++)
      0.1 +
          0.9 *
              (0.5 * density[b] +
                  0.5 * (hi - lo < 1e-6 ? 0.5 : (loud[b] - lo) / (hi - lo))),
  ];
  final json = <String, Object?>{
    'kind': 'song_map',
    'title': t.title,
    'bpm': t.bpm,
    'swing': t.swing,
    'offset': 0,
    'bars': [
      for (var b = 0; b < bars; b++)
        {
          's': video[b],
          'e': double.parse(energy[b].toStringAsFixed(2)),
          if (dj != null && dj[b] >= 3) 'dj': true,
        },
    ],
  };
  // Timing. The drum channels on their own (before the mix) against the
  // notes: each hit must start on its row (swing and G delays included),
  // the odd rows as well as the even ones, and a straight grid must fit
  // worse; then the master against the drums (the mix adds no delay).
  final report = StringBuffer('Song map: ${t.bpm} BPM, $bars bars, ');
  report.writeln('${(bars * 240 / t.bpm).toStringAsFixed(2)} s');
  final drums = parts['drums'];
  if (drums != null && drumChannels != null) {
    var worst = 0.0;
    var straightWorst = 0.0;
    final sum = Float32List(master.length);
    for (final e in drumChannels.entries) {
      final lag = hitLag(drums, t, e.key, e.value);
      final flat = hitLag(drums, t, e.key, e.value, swing: 50);
      report.writeln(
        'Timing, drum channel ${e.key}: hits start '
        '${lag.even.toStringAsFixed(0)} ms (${lag.evenN} on even rows) / '
        '${lag.odd.toStringAsFixed(0)} ms (${lag.oddN} on odd rows) after '
        'their rows on the ${t.swing} % swing grid; on a straight grid '
        '${flat.even.toStringAsFixed(0)} / ${flat.odd.toStringAsFixed(0)} ms',
      );
      for (final v in [lag.even, lag.odd]) {
        if (!v.isNaN) worst = math.max(worst, v.abs());
      }
      for (final v in [flat.even, flat.odd]) {
        if (!v.isNaN) straightWorst = math.max(straightWorst, v.abs());
      }
      for (var i = 0; i < sum.length && i < e.value.length; i++) {
        sum[i] += e.value[i];
      }
    }
    final mixLag = bestLagBetween(sum, master);
    report.writeln(
      'Timing: the drums are within ${worst.toStringAsFixed(0)} ms of their '
      'rows (straight grid: ${straightWorst.toStringAsFixed(0)} ms); the '
      'master is $mixLag ms after the drums',
    );
    json['timingWorstMs'] = worst;
    json['timingStraightMs'] = straightWorst;
    json['timingMixLagMs'] = mixLag;
  }
  for (final (name, from, to) in t.sections) {
    final e = energy.sublist(from, math.min(to, bars));
    report.writeln(
      '  ${name.padRight(10)} bars $from-${to - 1} -> '
      '${t.videoSections[name] ?? 'verse'}, energy '
      '${e.map((x) => x.toStringAsFixed(2)).join(' ')}',
    );
  }
  return (json: json, report: report.toString());
}
