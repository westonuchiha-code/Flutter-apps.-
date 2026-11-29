// Konami VRC6 (Famicom cartridge expansion: Akumajou Densetsu, Madara,
// Esper Dream 2). Source: NESdev wiki, "VRC6 audio".
//  * 2 pulse channels: $9000 MDDD VVVV (mode, duty 0-7, volume 0-15),
//    12-bit period, f = CPU / (16 (P + 1)); high for D + 1 of 16 steps.
//    Mode 1 ignores the duty and outputs the volume constantly (used for
//    4-bit sample playback).
//  * sawtooth: $B000 --AA AAAA accumulator rate, 12-bit period,
//    f = CPU / (14 (P + 1)). Every second divider clock A is added to an
//    8-bit accumulator; on the 14th clock it resets. The output is the
//    accumulator's top 5 bits, so A above 42 overflows (a harsh distortion
//    some tracks use on purpose).
//  * The three are summed linearly (a 6-bit sum) and mixed with the 2A03.
//    Relative level: one VRC6 volume step is taken as one 2A03 pulse step
//    (NESdev's measured cartridge levels vary a little between boards).
import '../chips.dart';

/// NTSC 2A03 / Famicom CPU clock.
const vrc6Clock = 1789773.0;

/// VRC6 pulse: 8 duty steps, 4-bit volume, 12-bit period.
class Vrc6Pulse extends ChipVoice {
  Vrc6Pulse(super.sampleRate, {this.fixedDuty});

  final int? fixedDuty;

  /// Registers (write them directly for tracker effects).
  int period = 0x1ff;
  int duty = 7;
  int volume = 0;
  bool digitized = false;
  bool enabled = true;

  int _step = 15;
  double _clock = 0;

  static double hzFor(int period) => vrc6Clock / (16 * (period + 1));
  static int periodFor(double hz) =>
      (vrc6Clock / (16 * hz) - 1).round().clamp(0, 4095);

  @override
  void latch(double hz, double level, double timbre) {
    period = periodFor(hz);
    duty = fixedDuty ?? (timbre * 7.999).floor();
    volume = vol4(level);
  }

  @override
  double sub() {
    _clock += vrc6Clock / subRate;
    final p = period + 1;
    while (_clock >= p) {
      _clock -= p;
      _step = (_step - 1) & 15;
    }
    if (!enabled) return 0;
    return (digitized || _step <= duty) ? volume / 15 : 0;
  }
}

/// VRC6 sawtooth: 6-bit accumulator rate, 5-bit output, 12-bit period.
class Vrc6Saw extends ChipVoice {
  Vrc6Saw(super.sampleRate, {this.overflow = false});

  /// Lets the level reach rates above 42, where the accumulator wraps.
  final bool overflow;

  int period = 0x1ff;

  /// Accumulator rate (0-63). The saw's loudness: 42 is the cleanest peak.
  int rate = 0;
  bool enabled = true;

  int _acc = 0;
  int _tick = 0;
  double _clock = 0;

  static double hzFor(int period) => vrc6Clock / (14 * (period + 1));
  static int periodFor(double hz) =>
      (vrc6Clock / (14 * hz) - 1).round().clamp(0, 4095);

  @override
  void latch(double hz, double level, double timbre) {
    period = periodFor(hz);
    rate = overflow
        ? (level * 63).round().clamp(0, 63)
        : (level * 42).round().clamp(0, 42);
  }

  @override
  double sub() {
    _clock += vrc6Clock / subRate;
    final p = period + 1;
    while (_clock >= p) {
      _clock -= p;
      if (++_tick == 14) {
        _tick = 0;
        _acc = 0;
      } else if (_tick.isEven) {
        _acc = (_acc + rate) & 0xff;
      }
    }
    if (!enabled) return 0;
    return (_acc >> 3) / 31;
  }
}

/// Full-scale level of a lone 2A03 pulse at volume 15 on the APU's mixer
/// curve (95.88 / (8128 / 15 + 100)); one VRC6 volume step is 1/15 of it.
const nesPulseFull = 0.1494;
const nesTriangleFull = 0.2464;
const nesNoiseFull = 0.1744;
