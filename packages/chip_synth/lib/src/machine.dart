// A whole sound chip: its channel set, the machine's own mixer and its
// output stage. Used by apps that play several channels at once (the
// tracker); the single-voice apps keep using ChipInfo.create directly.
import 'dart:math' as math;
import 'dart:typed_data';

import 'catalog.dart';
import 'chips.dart';
import 'dsp.dart';

/// What a hardware channel produces.
enum ChannelKind {
  pulse,
  triangle,
  sawtooth,
  wavetable,
  noise,
  fm,
  rhythm,
  sample,
  speech,
}

/// One hardware channel of a chip.
class ChannelInfo {
  const ChannelInfo({
    required this.name,
    required this.kind,
    required this.patch,
    this.patches,
    this.pan = 0,
    this.level = 1,
    this.peak = 1,
    this.note,
  });

  /// e.g. "Pulse 1", "VRC6 Saw".
  final String name;
  final ChannelKind kind;

  /// Patch (PatchInfo id) this channel plays by default.
  final String patch;

  /// Patches this channel can play (null: any of the chip's patches).
  final List<String>? patches;

  /// -1 = hard left, 0 = both sides, 1 = hard right.
  final double pan;

  /// Full-scale loudness of this channel relative to the machine's other
  /// channels (the hardware's own mixing levels).
  final double level;

  /// Largest absolute value the voice's output reaches (some voices are
  /// unipolar 0..2, like the 2A03's).
  final double peak;

  /// Hardware quirk of this channel.
  final String? note;

  bool allows(String patchId) => patches == null || patches!.contains(patchId);
}

/// A voice whose loudness differs between the left and right outputs
/// (e.g. the PC Engine's balance registers). The mixer multiplies the
/// voice's output by these gains.
abstract interface class StereoChipVoice {
  double get gainLeft;
  double get gainRight;
}

/// A whole chip playing all of its channels.
abstract class ChipMachine {
  ChipMachine(this.chip, this.sampleRate);

  final ChipInfo chip;
  final double sampleRate;

  /// Gain after the output filter. The digital mix of every channel at full
  /// volume is exactly full scale; the coupling capacitor (high-pass) can
  /// swing a full-scale low square up to twice that (the low-pass adds a
  /// up to ten percent), so the analog stage keeps this much headroom: the
  /// output can never clip, with no limiter.
  double outputGain = 0.45;

  int get channelCount => chip.channels.length;

  /// Patch currently on [channel].
  String patchOf(int channel);

  /// Puts [patchId] on [channel] (ignored if the channel can't play it).
  void setPatch(int channel, String patchId);

  /// Writes [channel]'s registers for this frame, like [ChipVoice.latch].
  void latch(int channel, double hz, double level, double timbre);

  /// Renders [frames] stereo frames (interleaved L, R) into [out], through
  /// the machine's mixer and output filter. With [filtered] false the raw
  /// mixer output (the DAC, before any analog stage) is written instead.
  void render(
    Float32List out,
    int frames, {
    int offset = 0,
    bool filtered = true,
  });
}

/// Generic machine: one independent [ChipVoice] per channel, summed with
/// the hardware's channel levels and panning, then the machine's output
/// filter. The sum is scaled so every channel at full volume is exactly
/// full scale (the DAC's range), so it can never clip.
class ChipMixer extends ChipMachine {
  ChipMixer(super.chip, super.sampleRate) {
    for (final c in chip.channels) {
      _patches.add(c.patch);
      voices.add(chip.create(c.patch, sampleRate));
      _gl.add(c.level * math.min(1.0, 1 - c.pan));
      _gr.add(c.level * math.min(1.0, 1 + c.pan));
    }
    var sumL = 0.0, sumR = 0.0;
    for (var i = 0; i < chip.channels.length; i++) {
      sumL += _gl[i] * chip.channels[i].peak;
      sumR += _gr[i] * chip.channels[i].peak;
    }
    final full = math.max(sumL, sumR);
    _scale = full > 0 ? 1 / full : 1;
    _hpL = HighPass(chip.highPassHz, sampleRate);
    _hpR = HighPass(chip.highPassHz, sampleRate);
    _lpL = LowPass(chip.lowPassHz, sampleRate);
    _lpR = LowPass(chip.lowPassHz, sampleRate);
  }

  /// The channels' voices, for register-level access (cast to the chip's
  /// voice class, e.g. `Vrc6Pulse`).
  final List<ChipVoice> voices = [];
  final List<String> _patches = [];
  final List<double> _gl = [], _gr = [];
  late final double _scale;
  late final HighPass _hpL, _hpR;
  late final LowPass _lpL, _lpR;

  @override
  String patchOf(int channel) => _patches[channel];

  @override
  void setPatch(int channel, String patchId) {
    if (_patches[channel] == patchId) return;
    if (!chip.channels[channel].allows(patchId)) return;
    _patches[channel] = patchId;
    voices[channel] = chip.create(patchId, sampleRate);
    onVoiceCreated(channel, voices[channel]);
  }

  /// Lets machines link voices that share hardware (e.g. the SCC's shared
  /// wave RAM).
  void onVoiceCreated(int channel, ChipVoice voice) {}

  @override
  void latch(int channel, double hz, double level, double timbre) =>
      voices[channel].latch(hz, level, timbre);

  @override
  void render(
    Float32List out,
    int frames, {
    int offset = 0,
    bool filtered = true,
  }) {
    final n = voices.length;
    for (var f = 0; f < frames; f++) {
      var l = 0.0, r = 0.0;
      for (var i = 0; i < n; i++) {
        final v = voices[i];
        final x = v.next();
        final Object o = v;
        if (o is StereoChipVoice) {
          l += x * _gl[i] * o.gainLeft;
          r += x * _gr[i] * o.gainRight;
        } else {
          l += x * _gl[i];
          r += x * _gr[i];
        }
      }
      l *= _scale;
      r *= _scale;
      if (filtered) {
        l = _lpL.process(_hpL.process(l)) * outputGain;
        r = _lpR.process(_hpR.process(r)) * outputGain;
      }
      out[(offset + f) * 2] = l;
      out[(offset + f) * 2 + 1] = r;
    }
  }
}

/// Machine for chips emulated as one object with shared state (OPL2 rhythm
/// mode, the S-DSP's echo, POKEY's AUDCTL): subclasses produce the DAC
/// output in [nextRaw]; this applies the output filter.
abstract class SharedChipMachine extends ChipMachine {
  SharedChipMachine(super.chip, super.sampleRate)
    : _hpL = HighPass(chip.highPassHz, sampleRate),
      _hpR = HighPass(chip.highPassHz, sampleRate),
      _lpL = LowPass(chip.lowPassHz, sampleRate),
      _lpR = LowPass(chip.lowPassHz, sampleRate) {
    _patches.addAll([for (final c in chip.channels) c.patch]);
  }

  final HighPass _hpL, _hpR;
  final LowPass _lpL, _lpR;
  final List<String> _patches = [];

  /// Left and right DAC output, each within -1..1.
  double rawLeft = 0, rawRight = 0;

  /// Computes the next output sample into [rawLeft] / [rawRight].
  void nextRaw();

  @override
  String patchOf(int channel) => _patches[channel];

  @override
  void setPatch(int channel, String patchId) {
    if (!chip.channels[channel].allows(patchId)) return;
    _patches[channel] = patchId;
    patchChanged(channel);
  }

  void patchChanged(int channel) {}

  @override
  void render(
    Float32List out,
    int frames, {
    int offset = 0,
    bool filtered = true,
  }) {
    for (var f = 0; f < frames; f++) {
      nextRaw();
      var l = rawLeft, r = rawRight;
      if (filtered) {
        l = _lpL.process(_hpL.process(l)) * outputGain;
        r = _lpR.process(_hpR.process(r)) * outputGain;
      }
      out[(offset + f) * 2] = l;
      out[(offset + f) * 2 + 1] = r;
    }
  }
}

/// Plays a chip's native-rate output at another sample rate (linear
/// interpolation between the chip's own samples, as a simple DAC model).
class NativeRateResampler {
  NativeRateResampler(this.nativeRate, this.sampleRate);

  final double nativeRate;
  final double sampleRate;
  double _pos = 1;
  double _a = 0, _b = 0;
  double _al = 0, _bl = 0, _ar = 0, _br = 0;

  /// Mono: [produce] returns the next native sample.
  double next(double Function() produce) {
    _pos += nativeRate / sampleRate;
    while (_pos >= 1) {
      _pos -= 1;
      _a = _b;
      _b = produce();
    }
    return _a + (_b - _a) * _pos;
  }

  /// Stereo: [produce] computes the next native frame, then [left] and
  /// [right] read it.
  (double, double) nextStereo(
    void Function() produce,
    double Function() l,
    double Function() r,
  ) {
    _pos += nativeRate / sampleRate;
    while (_pos >= 1) {
      _pos -= 1;
      produce();
      _al = _bl;
      _ar = _br;
      _bl = l();
      _br = r();
    }
    return (_al + (_bl - _al) * _pos, _ar + (_br - _ar) * _pos);
  }
}
