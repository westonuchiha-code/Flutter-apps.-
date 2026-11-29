// Drawn waves and Locker samples in the form each chip stores them.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_synth/chip_synth.dart';

import '../model/machines.dart';
import '../model/song.dart';

/// Resamples a drawn cycle to [length] steps of [bits] bits (levels
/// 0..2^bits-1), DC removed and scaled to full range.
List<int> waveSteps(List<double> points, {int length = 32, int bits = 4}) {
  final top = (1 << bits) - 1;
  final n = points.length;
  var peak = 0.0, mean = 0.0;
  for (final p in points) {
    mean += p;
  }
  mean = n == 0 ? 0 : mean / n;
  for (final p in points) {
    peak = math.max(peak, (p - mean).abs());
  }
  if (peak < 1e-6) peak = 1;
  return [
    for (var i = 0; i < length; i++)
      () {
        if (n == 0) return top ~/ 2;
        // Average the drawn points that fall in this step.
        final a = i * n / length, b = (i + 1) * n / length;
        var sum = 0.0, count = 0;
        for (var k = a.floor(); k < math.max(a.floor() + 1, b.ceil()); k++) {
          sum += points[k % n];
          count++;
        }
        final v = ((sum / count - mean) / peak).clamp(-1.0, 1.0);
        return ((v + 1) / 2 * top).round();
      }(),
  ];
}

/// SCC wave RAM: 32 signed bytes.
Int8List sccWave(List<double> points) =>
    Int8List.fromList([for (final v in waveSteps(points, bits: 8)) v - 128]);

/// PC Engine wave RAM: 32 five-bit values.
Uint8List hucWave(List<double> points) =>
    Uint8List.fromList(waveSteps(points, bits: 5));

/// A wave channel playing a drawn wave, for chips whose wave RAM chip_synth
/// keeps inside its voice (Game Boy, Namco WSG).
class CustomWaveVoice extends ChipVoice {
  CustomWaveVoice(super.sampleRate, List<double> points, this.hw)
    : _top = ((1 << hw.bits) - 1).toDouble(),
      _osc = TableOsc([
        for (final v in waveSteps(points, length: hw.length, bits: hw.bits))
          v.toDouble(),
      ]);

  final WaveHw hw;
  final double _top;
  final TableOsc _osc;
  double _amp = 0;

  @override
  void latch(double hz, double level, double timbre) {
    _osc.setFrequency(hw.quantize?.call(hz) ?? hz, subRate);
    final steps = hw.volumeSteps;
    if (steps == 4) {
      // Game Boy: mute, 25 %, 50 %, 100 %.
      const shifts = [0.0, 0.25, 0.5, 1.0];
      _amp = shifts[(level * 3).round().clamp(0, 3)];
    } else {
      _amp = (level * (steps - 1)).round().clamp(0, steps - 1) / (steps - 1);
    }
  }

  @override
  double sub() => (_osc.tick() / _top * 2 - 1) * _amp;
}

double _rootHz(SampleData s) =>
    440 * math.pow(2, (s.root - 69) / 12).toDouble();

/// The sample as Paula plays it (8-bit, the sample's own rate).
PaulaSample paulaSample(SampleData s) => PaulaSample(
  s.pcm,
  loopStart: s.loop < 0 ? 0 : s.loop,
  loopLength: s.loop < 0 ? 0 : s.pcm.length - s.loop,
  samplesPerCycle: s.rate / _rootHz(s),
);

/// The sample BRR-encoded for the S-DSP (resampled to its 32 kHz).
SnesInstrument snesInstrument(SampleData s) {
  const rate = 32000;
  final n = (s.pcm.length * rate / s.rate).floor();
  final pcm = <int>[
    for (var i = 0; i < n; i++)
      () {
        final p = i * s.rate / rate;
        final i0 = p.floor().clamp(0, s.pcm.length - 1);
        final i1 = math.min(i0 + 1, s.pcm.length - 1);
        final v = s.pcm[i0] + (s.pcm[i1] - s.pcm[i0]) * (p - p.floor());
        return (v * 256).round();
      }(),
  ];
  return SnesInstrument(
    adsr1: s.adsr1,
    adsr2: s.adsr2,
    echo: s.echo,
    sample: BrrSample.encode(
      pcm,
      loopStart: s.loop < 0 ? null : (s.loop * rate / s.rate).floor(),
      samplesPerCycle: rate / _rootHz(s),
    ),
  );
}
