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

/// The menu's sounds and music. The UI sounds and the menu loop were made
/// with the album tool (`tool/album/bin/creator_theme.dart`: soft mallets
/// and vibes in the loop's key, with chip glints) and ship as assets; the
/// chip blips above stand in if an asset cannot load. Quietly does nothing
/// if sound cannot start.
class Sfx {
  /// An Sfx made with [enabled] false (as the tests do) never plays music.
  Sfx({this.enabled = true}) : _silent = !enabled;
  bool enabled;
  final bool _silent;
  final _sources = <Blip, AudioSource>{};
  final _lastPlayed = <Blip, DateTime>{};
  final _playing = <SoundHandle>[];
  AudioSource? _theme;
  SoundHandle? _music;
  bool _starting = false, _ready = false, _failed = false;
  bool _musicOn = false, _paused = false;
  double _musicVolume = 0.5;

  Future<void> _start() async {
    if (_ready || _starting || _failed) return;
    _starting = true;
    try {
      final s = SoLoud.instance;
      if (!s.isInitialized) await s.init(bufferSize: 2048);
      for (final b in Blip.values) {
        try {
          _sources[b] = await s.loadAsset('assets/sound/sfx_${b.name}.wav');
        } catch (_) {
          _sources[b] = await s.loadMem('blip_${b.name}.wav', renderBlip(b));
        }
      }
      try {
        // (In memory, not streamed from disk: the creator is the only app
        // that streamed, and the only one whose window closed on Windows
        // under heavy use. About 16 MB decoded.)
        _theme = await s.loadAsset(
          'assets/sound/creator_theme.mp3',
          mode: LoadMode.memory,
        );
      } catch (_) {}
      _ready = true;
      _syncMusic();
    } catch (_) {
      _failed = true;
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
    // Mashed buttons: the same sound at most every 45 ms, and only a few
    // at once (older ones are cut), so voices never pile up.
    final now = DateTime.now();
    final last = _lastPlayed[b];
    if (last != null && now.difference(last).inMilliseconds < 45) return;
    _lastPlayed[b] = now;
    try {
      final s = SoLoud.instance;
      _playing.removeWhere((h) => !s.getIsValidVoiceHandle(h));
      while (_playing.length >= 6) {
        s.stop(_playing.removeAt(0));
      }
      _playing.add(s.play(src, volume: 0.6));
    } catch (_) {}
  }

  /// Turns the menu loop on or off and sets its volume (0..1).
  void setMusic(bool on, double volume) {
    if (_silent) return;
    _musicOn = on;
    _musicVolume = volume;
    if (!_ready) {
      if (on) _start();
      return;
    }
    _syncMusic();
  }

  /// Pauses the loop while the app is in the background.
  void setPaused(bool paused) {
    _paused = paused;
    if (_ready) _syncMusic();
  }

  void _syncMusic() {
    final theme = _theme;
    if (theme == null) return;
    try {
      final s = SoLoud.instance;
      final want = _musicOn && _musicVolume > 0;
      final h = _music;
      if (!want) {
        if (h != null) s.stop(h);
        _music = null;
        return;
      }
      final vol = _musicVolume * 0.7;
      if (h == null || !s.getIsValidVoiceHandle(h)) {
        _music = s.play(theme, volume: vol, looping: true, paused: _paused);
      } else {
        s.setVolume(h, vol);
        s.setPause(h, _paused);
      }
    } catch (_) {}
  }
}
