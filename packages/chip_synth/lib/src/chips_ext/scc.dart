// Konami SCC (K051649, MSX cartridges: Nemesis 2/3, Salamander, Space
// Manbow). Sources: Sean Young / BiFi's "SCC sound chip" notes and the
// openMSX SCC documentation.
//  * 5 channels, each a 32-byte wave of signed 8-bit samples.
//  * f = clock / (32 (P + 1)), 12-bit P, clock 3.579545 MHz (MSX).
//  * 4-bit linear volume: output = (sample * volume) >> 4.
//  * On the original SCC, channels 4 and 5 share one wave RAM (the SCC+
//    K052539 gave channel 5 its own); writing either changes both.
//  * The five outputs are summed into the cartridge's DAC.
// The built-in waves are original designs, not copies of game data.
import 'dart:math' as math;
import 'dart:typed_data';

import '../chips.dart';
import '../machine.dart';

const sccClock = 3579545.0;

Int8List _wave8(double Function(double p) f) => Int8List.fromList([
  for (var i = 0; i < 32; i++)
    (f(i / 32).clamp(-1.0, 1.0) * 127).round().clamp(-128, 127),
]);

/// Designed 32-byte signed waves for the SCC.
final List<Int8List> sccWaves = [
  _wave8((p) => math.sin(2 * math.pi * p)), // sine
  _wave8((p) => 1 - 2 * p), // saw
  _wave8((p) => p < 0.5 ? 0.9 : -0.9), // square
  _wave8(
    (p) =>
        0.55 * math.sin(2 * math.pi * p) +
        0.3 * math.sin(4 * math.pi * p) +
        0.15 * math.sin(8 * math.pi * p),
  ), // organ
  _wave8((p) => p < 0.25 ? 0.9 : -0.3), // thin pulse
  _wave8((p) => (1 - 2 * p) * 0.7 + 0.3 * math.sin(6 * math.pi * p)), // brass
  _wave8((p) => 1 - 4 * (p - 0.5).abs()), // triangle
  _wave8(
    (p) => math.sin(2 * math.pi * p + 1.8 * math.sin(4 * math.pi * p)),
  ), // bell
];

/// One SCC channel.
class SccVoice extends ChipVoice {
  SccVoice(super.sampleRate, {this.fixedWave}) {
    wave.setAll(0, sccWaves[fixedWave ?? 0]);
  }

  final int? fixedWave;

  /// The channel's 32-byte wave RAM. Channels 4 and 5 of an SCC machine
  /// hold the same list, as on the hardware.
  Int8List wave = Int8List(32);
  int period = 0xff;
  int volume = 0;
  bool enabled = true;

  double _pos = 0;
  int _lastWave = -1;

  static double hzFor(int period) => sccClock / (32 * (period + 1));
  static int periodFor(double hz) =>
      (sccClock / (32 * hz) - 1).round().clamp(0, 4095);

  @override
  void latch(double hz, double level, double timbre) {
    period = periodFor(hz);
    volume = vol4(level);
    final w = fixedWave ?? (timbre * (sccWaves.length - 0.001)).floor();
    if (w != _lastWave) {
      // Written into the (maybe shared) wave RAM.
      wave.setAll(0, sccWaves[w]);
      _lastWave = w;
    }
  }

  @override
  double sub() {
    _pos += sccClock / (period + 1) / subRate;
    if (_pos >= 32) _pos -= (_pos / 32).floorToDouble() * 32;
    if (!enabled) return 0;
    return ((wave[_pos.toInt() & 31] * volume) >> 4) / 128;
  }
}

/// The five SCC channels; channel 5 shares channel 4's wave RAM unless
/// [sccPlus] (K052539) is set.
class SccMachine extends ChipMixer {
  SccMachine(super.chip, super.sampleRate, {this.sccPlus = false}) {
    _link();
  }

  final bool sccPlus;

  @override
  void onVoiceCreated(int channel, ChipVoice voice) => _link();

  void _link() {
    if (sccPlus || voices.length < 5) return;
    final a = voices[3], b = voices[4];
    if (a is SccVoice && b is SccVoice) b.wave = a.wave;
  }

  SccVoice voice(int channel) => voices[channel] as SccVoice;
}
