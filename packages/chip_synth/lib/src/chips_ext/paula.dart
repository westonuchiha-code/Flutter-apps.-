// Commodore Amiga "Paula" (8364) audio. Sources: Amiga Hardware Reference
// Manual (audio chapter); filter component values from the A500/A1200
// schematics, as measured and used by 8bitbubsy's pt2-clone.
//  * 4 DMA channels of signed 8-bit samples, hard-panned L R R L.
//  * Each channel steps to its next sample every PERIOD colour clocks
//    (3546895 Hz PAL, 3579545 Hz NTSC): rate = clock / period. There is no
//    interpolation: every sample is held until the next, and the
//    resulting aliasing is part of the sound. ProTracker's period table
//    runs 856 (C-1) to 113 (B-3).
//  * Volume 0-64, linear (6 bits + the "64" bit).
//  * Output: a fixed one-pole RC low-pass (A500: 360 ohm / 0.1 uF,
//    about 4421 Hz; A1200: 680 ohm / 6.8 nF, about 34 kHz), the optional
//    "LED" filter (a 2-pole Sallen-Key, 10k/10k, 6800 pF / 3900 pF:
//    3091 Hz, Q 0.660), and the output coupling high-pass (about 5 Hz).
import 'dart:math' as math;
import 'dart:typed_data';

import '../chips.dart';
import '../dsp.dart';
import '../machine.dart';

const paulaPalClock = 3546895.0;
const paulaNtscClock = 3579545.0;

/// ProTracker periods (finetune 0), C-1 to B-3.
const protrackerPeriods = [
  856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453, //
  428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226,
  214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113,
];

const paulaMinPeriod = 113;

/// A sample for Paula: signed 8-bit data with an optional loop.
class PaulaSample {
  PaulaSample(
    this.data, {
    this.loopStart = 0,
    this.loopLength = 0,
    this.samplesPerCycle = 32,
  });

  /// Converts -1..1 audio to 8-bit (rounded, no dither, like a tracker's
  /// sample loader). [samplesPerCycle] is the recording's sample rate
  /// divided by its root note's frequency.
  factory PaulaSample.fromFloat(
    List<double> pcm, {
    int loopStart = 0,
    int loopLength = 0,
    double samplesPerCycle = 32,
  }) => PaulaSample(
    Int8List.fromList([
      for (final v in pcm) (v.clamp(-1.0, 1.0) * 127).round().clamp(-128, 127),
    ]),
    loopStart: loopStart,
    loopLength: loopLength,
    samplesPerCycle: samplesPerCycle,
  );

  final Int8List data;

  /// Loop start and length in bytes (ProTracker: a length of 2 or less is
  /// "no loop").
  final int loopStart, loopLength;

  /// Samples per cycle of the sample's root pitch (pitch -> period).
  final double samplesPerCycle;

  bool get loops => loopLength > 2;
}

Int8List _cycle8(int n, double Function(double p) f) => Int8List.fromList([
  for (var i = 0; i < n; i++)
    (f(i / n).clamp(-1.0, 1.0) * 120).round().clamp(-128, 127),
]);

/// Designed sample loops (single cycles, as in classic "chip" modules).
final Map<String, PaulaSample> paulaSamples = {
  'square': PaulaSample(_cycle8(32, (p) => p < 0.5 ? 1 : -1), loopLength: 32),
  'pulse': PaulaSample(_cycle8(32, (p) => p < 0.25 ? 1 : -1), loopLength: 32),
  'saw': PaulaSample(_cycle8(32, (p) => 1 - 2 * p), loopLength: 32),
  'bass': PaulaSample(
    _cycle8(64, (p) => 0.6 * (1 - 2 * p) + (p < 0.5 ? 0.4 : -0.4)),
    loopLength: 64,
    samplesPerCycle: 64,
  ),
  'organ': PaulaSample(
    _cycle8(
      64,
      (p) =>
          0.5 * math.sin(2 * math.pi * p) +
          0.3 * math.sin(4 * math.pi * p) +
          0.2 * math.sin(8 * math.pi * p),
    ),
    loopLength: 64,
    samplesPerCycle: 64,
  ),
  'noise': () {
    final n = LfsrNoise(bits: 15, taps: [0, 1], seed: 0x1234);
    final data = Int8List(4096);
    for (var i = 0; i < data.length; i++) {
      n.step();
      data[i] = ((n.register & 0xff) - 128).clamp(-128, 127);
    }
    return PaulaSample(data, loopLength: 4096, samplesPerCycle: 256);
  }(),
};

/// One Paula channel.
class PaulaVoice extends ChipVoice {
  PaulaVoice(
    super.sampleRate, {
    this.sample,
    this.clock = paulaPalClock,
    this.a1200 = false,
    bool led = false,
  }) : _rc = OnePoleLowPass(a1200 ? 34419 : 4421, sampleRate),
       _led = LowPass(3091, sampleRate, q: 0.660),
       ledFilter = led;

  PaulaSample? sample;
  final double clock;
  final bool a1200;

  /// The power-LED filter.
  bool ledFilter;

  /// Registers.
  int period = 428;
  int volume = 0;

  final OnePoleLowPass _rc;
  final LowPass _led;
  int _pos = 0;
  int _end = 0;
  double _counter = 0;
  int _held = 0;
  bool _playing = false;
  bool _gate = false;

  /// Samples per second at [period].
  static double rateFor(int period, {double clock = paulaPalClock}) =>
      clock / period;

  /// Period that plays [hz] for a sample with [samplesPerCycle].
  static int periodFor(
    double hz,
    double samplesPerCycle, {
    double clock = paulaPalClock,
  }) => (clock / (hz * samplesPerCycle)).round().clamp(paulaMinPeriod, 65535);

  /// Starts the sample from the beginning (DMA restart).
  void trigger([PaulaSample? s]) {
    if (s != null) sample = s;
    final smp = sample;
    if (smp == null || smp.data.isEmpty) return;
    _pos = 0;
    _end = smp.data.length;
    _counter = 0;
    _playing = true;
  }

  @override
  void latch(double hz, double level, double timbre) {
    final gate = level > 0.02;
    if (gate && !_gate) trigger();
    _gate = gate;
    final smp = sample;
    if (smp != null) {
      period = periodFor(hz, smp.samplesPerCycle, clock: clock);
    }
    volume = (level * 64).round().clamp(0, 64);
  }

  @override
  double sub() {
    final smp = sample;
    if (_playing && smp != null) {
      _counter += clock / subRate;
      while (_counter >= period) {
        _counter -= period;
        if (_pos >= _end) {
          if (smp.loops) {
            _pos = smp.loopStart;
            _end = math.min(smp.data.length, smp.loopStart + smp.loopLength);
          } else {
            // One-shot: ProTracker's convention is a silent 2-byte loop.
            _playing = false;
            _held = 0;
            break;
          }
        }
        _held = smp.data[_pos++];
      }
    }
    return _held * volume / (128 * 64);
  }

  @override
  double next() {
    var y = _rc.process(super.next());
    if (ledFilter) y = _led.process(y);
    return y;
  }
}

/// The four channels, hard-panned L R R L, with a shared LED filter switch.
class PaulaMachine extends ChipMixer {
  PaulaMachine(super.chip, super.sampleRate);

  bool _led = false;

  bool get ledFilter => _led;
  set ledFilter(bool on) {
    _led = on;
    for (final v in voices) {
      if (v is PaulaVoice) v.ledFilter = on;
    }
  }

  @override
  void onVoiceCreated(int channel, ChipVoice voice) {
    if (voice is PaulaVoice) voice.ledFilter = _led;
  }

  /// Gives [channel] a sample of its own (e.g. from the Asset Locker).
  void setSample(int channel, PaulaSample sample) {
    final v = voices[channel];
    if (v is PaulaVoice) v.sample = sample;
  }

  PaulaVoice voice(int channel) => voices[channel] as PaulaVoice;
}
