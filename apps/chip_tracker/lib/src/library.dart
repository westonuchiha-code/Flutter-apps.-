// Songs, instruments, waves, samples and exports in the Asset Locker.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:app_shell/app_shell.dart';
import 'package:audio_kit/audio_kit.dart';
import 'package:fx_kit/fx_kit.dart';

import 'engine/render.dart';
import 'model/machines.dart';
import 'model/song.dart';

/// Longest sample loaded into an instrument, and the rate it's kept at.
const maxSampleSeconds = 4.0;
const sampleKeepRate = 22050;

class Exported {
  const Exported(this.bytes, this.peaks, this.seconds);
  final Uint8List bytes;
  final Float32List peaks;
  final double seconds;
}

Exported _peaksOf(Uint8List bytes, Float32List samples) {
  final mono = Float32List(samples.length ~/ 2);
  for (var i = 0; i < mono.length; i++) {
    mono[i] = (samples[i * 2] + samples[i * 2 + 1]) / 2;
  }
  return Exported(
    bytes,
    floatPeaks(mono, math.max(1, mono.length ~/ 256)),
    mono.length / renderRate,
  );
}

Exported exportWav(RenderJob job) {
  final f = renderSong(job);
  return _peaksOf(encodeWavStereo16(f, renderRate), f);
}

Exported exportMp3(RenderJob job) {
  final f = renderSong(job);
  final pcm = Int16List(f.length);
  for (var i = 0; i < f.length; i++) {
    pcm[i] = (f[i] * 32767).round().clamp(-32768, 32767);
  }
  final mp3 = encodeMp3Song(pcm, job.song);
  return _peaksOf(mp3, f);
}

/// A Locker WAV as an 8-bit instrument sample.
SampleData sampleFromWav((String, Uint8List) arg) {
  final mono = decodeWavMono(
    arg.$2,
    targetRate: sampleKeepRate,
    maxSeconds: maxSampleSeconds,
  );
  var peak = 1e-6;
  for (final v in mono) {
    peak = math.max(peak, v.abs());
  }
  final pcm = Int8List(mono.length);
  for (var i = 0; i < mono.length; i++) {
    pcm[i] = (mono[i] / peak * 127).round().clamp(-128, 127);
  }
  return SampleData(arg.$1, pcm, sampleKeepRate);
}

/// Reads a drawn wave from a Waveform Painter wavetable (or a sound preset
/// with waves): its first cycle.
CustomWave? waveFromJson(Object? json) {
  if (json is! Map) return null;
  final kind = json['kind'];
  if (kind != 'wavetable' && kind != SoundPreset.kind) return null;
  for (final w in (json['waves'] as List?) ?? const []) {
    if (w is List && w.isNotEmpty) {
      return CustomWave((json['name'] as String?) ?? 'Wave', [
        for (final v in w) v is num ? v.toDouble() : 0.0,
      ]);
    }
  }
  return null;
}

class TrackerLibrary {
  TrackerLibrary(this.locker);

  final AssetLocker locker;

  Future<Object?> _json(AssetInfo info) async {
    final bytes = await locker.read(info);
    if (bytes == null) throw StateError('The file is missing.');
    return jsonDecode(utf8.decode(bytes));
  }

  List<int> _encode(Object json) =>
      utf8.encode(const JsonEncoder.withIndent(' ').convert(json));

  Future<List<AssetInfo>> songs() async => [
    for (final a in await locker.list(type: AssetType.other))
      if (a.extra['kind'] == Song.kind) a,
  ];

  Future<List<AssetInfo>> instruments() async => [
    for (final a in await locker.list(type: AssetType.preset))
      if (a.extra['kind'] == Instrument.kind) a,
  ];

  Future<List<AssetInfo>> waves() async => [
    for (final a in await locker.list(type: AssetType.preset))
      if (a.extra['kind'] == 'wavetable' ||
          (a.extra['kind'] == SoundPreset.kind && a.extension == 'json'))
        a,
  ];

  Future<List<AssetInfo>> samples() async => [
    for (final t in [AssetType.sample, AssetType.recording])
      for (final a in await locker.list(type: t))
        if (a.extension == 'wav') a,
  ];

  /// Saves (or, with [over], replaces) a song.
  Future<AssetInfo> saveSong(Song s, {AssetInfo? over}) {
    final bytes = _encode(s.toJson());
    final extra = {
      'kind': Song.kind,
      'machine': s.machine,
      'patterns': s.patterns.length,
    };
    if (over != null) return locker.replace(over, bytes, extra: extra);
    return locker.save(
      type: AssetType.other,
      name: s.name,
      bytes: bytes,
      extension: 'json',
      tags: ['chip tracker', 'song', machineById(s.machine).name],
      extra: extra,
    );
  }

  Future<Song> loadSong(AssetInfo info) async =>
      Song.fromJson(await _json(info), channelsFor);

  Future<AssetInfo> saveInstrument(Instrument i, String machine) => locker.save(
    type: AssetType.preset,
    name: i.name,
    bytes: _encode(i.toFile(machine)),
    extension: 'json',
    tags: ['chip tracker', 'instrument', machineById(machine).name],
    extra: {'kind': Instrument.kind, 'machine': machine, 'patch': i.patch},
  );

  Future<Instrument> loadInstrument(AssetInfo info) async {
    final j = await _json(info);
    if (j is! Map || j['kind'] != Instrument.kind) {
      throw const FormatException('This is not a Chip Tracker instrument.');
    }
    return Instrument.fromJson(j);
  }

  Future<CustomWave> loadWave(AssetInfo info) async {
    final w = waveFromJson(await _json(info));
    if (w == null) throw const FormatException('No drawn wave in this file.');
    return CustomWave(info.name, w.points);
  }

  Future<SampleData> loadSample(AssetInfo info) async {
    if (info.extension != 'wav') {
      throw FormatException('Only WAV files (this is .${info.extension}).');
    }
    final bytes = await locker.read(info);
    if (bytes == null) throw StateError('The file is missing.');
    return runInBackground(sampleFromWav, (info.name, bytes));
  }

  /// Renders the song off the UI thread and saves it to Recordings.
  Future<(AssetInfo, Exported)> exportSong(
    Song s, {
    required bool mp3,
    int loops = 1,
  }) async {
    final job = RenderJob(s.clone(), loops: loops);
    final e = await runInBackground(mp3 ? exportMp3 : exportWav, job);
    final info = await locker.save(
      type: AssetType.recording,
      name: s.name,
      bytes: e.bytes,
      extension: mp3 ? 'mp3' : 'wav',
      thumbnail: await waveformPng(e.peaks),
      tags: ['chip tracker', 'song', machineById(s.machine).name],
      extra: {'seconds': e.seconds, 'machine': s.machine},
    );
    return (info, e);
  }
}
