import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_synth/chip_synth.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

/// The menu's sounds: Game Boy pulse blips rendered by chip_synth (the
/// register-quantised pitch and 4-bit volume steps of the real chip, the
/// driver updating it 60 times a second), played through SoLoud.
enum Blip { move, select, back, tab, random, save, error }

/// Notes of each blip: (Hz, 4-bit level, frames), one row per frame step.
const _notes = <Blip, List<(double, double, int)>>{
  Blip.move: [(1760, 0.5, 2)],
  Blip.select: [(1046.5, 0.7, 2), (1568, 0.7, 3)],
  Blip.back: [(1174.7, 0.6, 2), (784, 0.6, 3)],
  Blip.tab: [(1318.5, 0.6, 2), (1760, 0.5, 2)],
  Blip.random: [
    (523.3, 0.6, 2), (784, 0.6, 2), (1046.5, 0.6, 2), (1568, 0.6, 2), //
    (2093, 0.5, 3),
  ],
  Blip.save: [(784, 0.7, 3), (1046.5, 0.7, 3), (1568, 0.7, 6)],
  Blip.error: [(220, 0.7, 4), (196, 0.7, 6)],
};

/// One blip as a WAV file (mono pulse, duplicated to stereo).
Uint8List renderBlip(Blip b, {int sampleRate = 44100}) {
  const fps = 60.0;
  final perFrame = (sampleRate / fps).round();
  final steps = _notes[b]!;
  final frames = steps.fold(0, (n, s) => n + s.$3) + 2;
  final out = Float32List(frames * perFrame * 2);
  final v = GbPulse(sampleRate.toDouble(), fixedDuty: 1);
  var i = 0, f = 0;
  for (final (hz, level, n) in steps) {
    for (var k = 0; k < n; k++, f++) {
      // The level falls one 4-bit step a frame, as the envelope does.
      v.latch(hz, math.max(0, level - k * 0.07), 0.25);
      for (var s = 0; s < perFrame; s++, i += 2) {
        final x = v.next() * 0.35;
        out[i] = x;
        out[i + 1] = x;
      }
    }
  }
  return encodeWav16(out, sampleRate);
}

/// Plays the blips (quietly does nothing if sound cannot start).
class Sfx {
  Sfx({this.enabled = true});
  bool enabled;
  final _sources = <Blip, AudioSource>{};
  bool _starting = false, _ready = false;

  Future<void> _start() async {
    if (_ready || _starting) return;
    _starting = true;
    try {
      final s = SoLoud.instance;
      if (!s.isInitialized) await s.init(bufferSize: 512);
      for (final b in Blip.values) {
        _sources[b] = await s.loadMem('blip_${b.name}.wav', renderBlip(b));
      }
      _ready = true;
    } catch (_) {
      enabled = false;
    } finally {
      _starting = false;
    }
  }

  void play(Blip b) {
    if (!enabled) return;
    if (!_ready) {
      _start();
      return;
    }
    final src = _sources[b];
    if (src == null) return;
    try {
      SoLoud.instance.play(src, volume: 0.6);
    } catch (_) {}
  }
}
