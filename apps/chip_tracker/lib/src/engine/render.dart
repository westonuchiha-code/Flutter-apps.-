// Offline rendering of a whole song (for WAV/MP3 export and tests). The
// entry points are top-level so they can run in runInBackground.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_kit/audio_kit.dart' show encodeWavStereo16;
import 'package:mp3_kit/mp3_kit.dart';

import '../model/song.dart';
import 'tracker_engine.dart';

/// Rate for playback and export (MP3 needs 44.1 kHz).
const renderRate = 44100;

class RenderJob {
  const RenderJob(
    this.song, {
    this.loops = 1,
    this.tailSeconds = 1.5,
    this.maxSeconds = 600,
    this.muted = const {},
  });
  final Song song;

  /// Times through the song (it stops when it loops back for the last time).
  final int loops;
  final double tailSeconds;
  final double maxSeconds;
  final Set<int> muted;
}

/// Frames of the song once through (or [maxFrames]).
int songFrames(Song song, {int loops = 1, int maxFrames = 60 * 60 * 10}) {
  final e = TrackerEngine(renderRate.toDouble())..setSong(song);
  e.play();
  while (e.loops < loops && e.frames < maxFrames) {
    e.stepFrame();
  }
  return e.frames;
}

double songSeconds(Song song) {
  final e = TrackerEngine(renderRate.toDouble())..setSong(song);
  return songFrames(song) / e.fps;
}

/// Interleaved stereo float samples of the whole song plus a tail.
Float32List renderSong(RenderJob job) {
  final e = TrackerEngine(renderRate.toDouble())..setSong(job.song);
  e.muted.addAll(job.muted);
  e.play();
  final max = (job.maxSeconds * renderRate).toInt();
  final chunks = <Float32List>[];
  const chunk = 1024;
  var total = 0;
  while (e.loops < job.loops && total < max) {
    final buf = Float32List(chunk * 2);
    e.render(buf, chunk);
    chunks.add(buf);
    total += chunk;
  }
  // Let notes ring out (and echoes fade) after the song ends.
  e.stop();
  final tail = (job.tailSeconds * renderRate).toInt();
  for (var t = 0; t < tail; t += chunk) {
    final buf = Float32List(chunk * 2);
    e.render(buf, chunk);
    chunks.add(buf);
    total += chunk;
  }
  final out = Float32List(total * 2);
  var o = 0;
  for (final c in chunks) {
    out.setAll(o, c);
    o += c.length;
  }
  // Short fade at the very end so the file doesn't stop on a click.
  final fade = math.min(total, renderRate ~/ 50);
  for (var i = 0; i < fade; i++) {
    final g = i / fade;
    final k = (total - 1 - i) * 2;
    out[k] *= g;
    out[k + 1] *= g;
  }
  return out;
}

Uint8List renderWav(RenderJob job) =>
    encodeWavStereo16(renderSong(job), renderRate);

Uint8List renderMp3(RenderJob job) {
  final f = renderSong(job);
  final pcm = Int16List(f.length);
  for (var i = 0; i < f.length; i++) {
    pcm[i] = (f[i] * 32767).round().clamp(-32768, 32767);
  }
  return encodeMp3Song(pcm, job.song);
}

Uint8List encodeMp3Song(Int16List pcm, Song song) => encodeMp3(
  pcm,
  kbps: 192,
  tags: Mp3Tags(
    title: song.name,
    artist: song.author.isEmpty ? null : song.author,
  ),
);
