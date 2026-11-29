// Hudson HuC6280 PSG (PC Engine / TurboGrafx-16). Sources: Charles
// MacDonald's pcetech.txt, Paul Clifford's PSG notes and the behaviour
// documented by Mednafen's PCE PSG (volume, balance, noise, LFO details).
//  * 6 channels, each a 32-sample wave of 5-bit (0-31) values.
//  * 12-bit frequency register F: f = 3.579545 MHz / (32 F) (F = 0 acts
//    as 4096).
//  * Attenuation in 1.5 dB steps (2^-1/4): 5-bit channel volume, 4-bit
//    left/right channel balance and 4-bit main balance (each balance step
//    about 3 dB). The three add up; 31 or more steps is silence.
//  * Channels 5 and 6 can play noise: an 18-bit LFSR clocked every
//    (31 - NF) * 64 clocks (NF = 31: every 32 clocks).
//  * LFO: channel 2's wave modulates channel 1's frequency register:
//    F1 + ((ch2 sample - 16) << shift), shift 0 / 2 / 4 for modes 1-3,
//    while channel 2 runs at its frequency times the 8-bit LFO divider.
//  * The original HuC6280 output each sample as 0..62 (with a DC offset
//    that thumps on volume changes); the HuC6280A (later consoles)
//    centred it. Both are available; the A revision is the default.
// DDA (direct 5-bit sample output) is not emulated.
import 'dart:math' as math;
import 'dart:typed_data';

import '../chips.dart';
import '../machine.dart';

const hucClock = 3579545.0;

/// Linear gain for [steps] of 1.5 dB attenuation (31+ = silent).
double hucAttenuation(int steps) =>
    steps >= 31 ? 0 : math.pow(2, -steps / 4).toDouble();

/// 4-bit balance value -> 5-bit attenuation scale (Mednafen's table).
const hucBalanceScale = [
  0x00, 0x03, 0x05, 0x07, 0x09, 0x0B, 0x0D, 0x0F, //
  0x10, 0x13, 0x15, 0x17, 0x19, 0x1B, 0x1D, 0x1F,
];

Uint8List _wave5(double Function(double p) f) => Uint8List.fromList([
  for (var i = 0; i < 32; i++)
    ((f(i / 32).clamp(-1.0, 1.0) + 1) * 15.5).round().clamp(0, 31),
]);

/// Designed 5-bit waves for the PC Engine.
final List<Uint8List> hucWaves = [
  _wave5((p) => math.sin(2 * math.pi * p)), // sine
  _wave5((p) => 1 - 2 * p), // saw
  _wave5((p) => p < 0.5 ? 1 : -1), // square
  _wave5((p) => p < 0.125 ? 1 : -1), // thin pulse
  _wave5(
    (p) => 0.6 * math.sin(2 * math.pi * p) + 0.4 * math.sin(6 * math.pi * p),
  ), // hollow
  _wave5(
    (p) =>
        0.5 * math.sin(2 * math.pi * p) +
        0.3 * math.sin(4 * math.pi * p) +
        0.2 * math.sin(8 * math.pi * p),
  ), // organ
  _wave5((p) => 1 - 4 * (p - 0.5).abs()), // triangle
  _wave5(
    (p) => math.sin(2 * math.pi * p + 2 * math.sin(2 * math.pi * p)),
  ), // brass
];

/// One HuC6280 channel.
class HucVoice extends ChipVoice implements StereoChipVoice {
  HucVoice(
    super.sampleRate, {
    this.fixedWave,
    this.noise = false,
    this.revisionA = true,
    bool lfo = false,
  }) {
    wave.setAll(0, hucWaves[fixedWave ?? 0]);
    if (lfo) {
      // Self-contained LFO patch: a private channel 2 as the modulator.
      lfoSource = HucVoice(sampleRate, fixedWave: 6, revisionA: revisionA)
        ..frequency = 0x200;
      _ownsSource = true;
      lfoMode = 1;
    }
  }

  final int? fixedWave;
  final bool revisionA;

  /// Registers.
  final Uint8List wave = Uint8List(32);
  int frequency = 0x200;
  int volume = 0; // 5-bit
  int balanceLeft = 15, balanceRight = 15;
  int mainLeft = 15, mainRight = 15; // set by the machine
  bool on = true;
  bool noise;
  int noiseFrequency = 0; // 5-bit NF

  /// LFO (channel 1 only): [lfoSource] is channel 2, [lfoMode] 0-3, and
  /// [lfoDivider] is set on channel 2 (the LFO frequency register; 0 = 256).
  HucVoice? lfoSource;
  int lfoMode = 0;
  int lfoDivider = 1;
  bool _ownsSource = false;
  int _lastWave = -1;

  int _index = 0;
  double _counter = 0;
  double _noiseCounter = 0;
  int _lfsr = 1;

  /// The wave sample being output (0-31).
  int get currentSample => wave[_index];

  static double hzFor(int f) => hucClock / (32 * (f == 0 ? 4096 : f));
  static int frequencyFor(double hz) =>
      (hucClock / (32 * hz)).round().clamp(1, 4095);

  double get _volAmp => hucAttenuation(31 - volume);

  double _side(int balance, int main) {
    final amp = _volAmp;
    if (amp == 0) return 0;
    final steps =
        (31 - volume) +
        (31 - hucBalanceScale[balance & 15]) +
        (31 - hucBalanceScale[main & 15]);
    return hucAttenuation(math.min(31, steps)) / amp;
  }

  @override
  double get gainLeft => _side(balanceLeft, mainLeft);
  @override
  double get gainRight => _side(balanceRight, mainRight);

  @override
  void latch(double hz, double level, double timbre) {
    volume = (level * 31).round().clamp(0, 31);
    if (noise) {
      // Noise clock = hz * 8 (as the other chips' noise patches).
      final want = hz * 8;
      var best = 0;
      var bestErr = double.infinity;
      for (var nf = 0; nf < 32; nf++) {
        final err = (math.log(hucClock / _noisePeriod(nf) / want)).abs();
        if (err < bestErr) {
          bestErr = err;
          best = nf;
        }
      }
      noiseFrequency = best;
      return;
    }
    frequency = frequencyFor(hz);
    final w = fixedWave ?? (timbre * (hucWaves.length - 0.001)).floor();
    if (w != _lastWave) {
      wave.setAll(0, hucWaves[w]);
      _lastWave = w;
    }
    if (_ownsSource) {
      // Shape = LFO speed (about 5 Hz up to 55 Hz); depth mode 1 (finest).
      lfoSource!
        ..frequency = 0x400
        ..lfoDivider = (20 - timbre * 18).round();
    }
  }

  static int _noisePeriod(int nf) => nf >= 31 ? 32 : (31 - nf) * 64;

  /// Advances the wave by one sub-sample (also used for a private LFO).
  void _advance(int f) {
    _counter += hucClock / subRate;
    final period = (f == 0 ? 4096 : f) * (lfoDivider == 0 ? 256 : lfoDivider);
    if (_counter >= period) {
      final steps = (_counter / period).floor();
      _counter -= steps * period;
      _index = (_index + steps) & 31;
    }
  }

  @override
  double sub() {
    int s;
    if (noise) {
      _noiseCounter += hucClock / subRate;
      final period = _noisePeriod(noiseFrequency);
      while (_noiseCounter >= period) {
        _noiseCounter -= period;
        final bit =
            (_lfsr ^
                (_lfsr >> 1) ^
                (_lfsr >> 11) ^
                (_lfsr >> 12) ^
                (_lfsr >> 17)) &
            1;
        _lfsr = (_lfsr >> 1) | (bit << 17);
      }
      s = (_lfsr & 1) != 0 ? 31 : 0;
    } else {
      var f = frequency;
      final src = lfoSource;
      if (src != null && lfoMode > 0) {
        f =
            (frequency + ((src.currentSample - 16) << ((lfoMode - 1) * 2))) &
            0xFFF;
        if (_ownsSource) src._advance(src.frequency);
      }
      _advance(f);
      s = wave[_index];
    }
    if (!on) return 0;
    final x = revisionA ? (s * 2 - 31) / 31 : s * 2 / 62;
    return x * _volAmp;
  }
}

/// The six PC Engine channels with the main balance and the LFO
/// (channel 2 modulating channel 1).
class HucMachine extends ChipMixer {
  HucMachine(super.chip, super.sampleRate);

  /// Main balance (4-bit each).
  int mainLeft = 15, mainRight = 15;

  /// LFO control (0 = off, 1-3 = depth shift 0 / 2 / 4) and frequency
  /// (8-bit divider of channel 2's rate; 0 = 256).
  int lfoMode = 0;
  int lfoFrequency = 1;

  HucVoice voice(int channel) => voices[channel] as HucVoice;

  void _sync() {
    for (final v in voices) {
      if (v is HucVoice) {
        v
          ..mainLeft = mainLeft
          ..mainRight = mainRight;
      }
    }
    final a = voices[0], b = voices[1];
    if (a is HucVoice && b is HucVoice && !a._ownsSource) {
      a
        ..lfoSource = lfoMode > 0 ? b : null
        ..lfoMode = lfoMode;
      b.lfoDivider = lfoMode > 0 ? lfoFrequency : 1;
    }
  }

  @override
  void render(
    Float32List out,
    int frames, {
    int offset = 0,
    bool filtered = true,
  }) {
    _sync();
    super.render(out, frames, offset: offset, filtered: filtered);
  }
}
