// "Polygon Skies", the hard tracks (5 Clockwork Canyon, 8 Boss Battle,
// 9 Lava Works, 11 Final Ascent): grimier boom bap with more scratching.
// Each track is a set of Chip Tracker songs (one per chip, written in
// <track>.dart) that the app opens and edits; this records every chip's
// channels through the tracker's own driver, mixes them and writes WAV +
// MP3 (mp3_kit, ID3 album tags), like make_polygon_skies_test.dart.
// Run from apps/chip_tracker:
//
//   flutter test tool/polygon_skies/make_hard_test.dart
//
// OUT=<dir> sets where the audio, the stem cache and the reports go
// (default build/polygon_skies); TRACKS=05,09 builds only those. The part
// songs are written to samples/polygon_skies/<NN_track>/. The run fails if
// a part clips, the parts don't line up, a machine's sample memory
// overflows or the master breaks its peak ceiling.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_kit/audio_kit.dart' show encodeWavStereo16;
import 'package:chip_tracker/src/model/machines.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mp3_kit/mp3_kit.dart';
// ignore: implementation_imports
import 'package:mp3_kit/src/check_decoder.dart' show decodeOwnMp3, snr;

import 'boss_battle.dart' as t08;
import 'clockwork_canyon.dart' as t05;
import 'final_ascent.dart' as t11;
import 'kit/mix.dart';
import 'kit/samples.dart';
import 'kit_ext/hard.dart';
import 'lava_works.dart' as t09;

const album = 'Polygon Phishing';
const artist = 'Professor Polyangle';
// (A little under the main runner's -1.2: MP3 decoding overshoots by up to
// 0.3 dB, and the MP3s should stay under -1 dBFS too.)
const ceilingDb = -1.4;
const targetLufs = -14.0;

void main() {
  final only = Platform.environment['TRACKS']?.split(',').toSet();
  for (final t in [t05.track, t08.track, t09.track, t11.track]) {
    if (only != null && !only.contains(t.slug.substring(0, 2))) continue;
    test(
      'track ${t.number}: ${t.title}',
      () => build(t),
      timeout: const Timeout(Duration(minutes: 90)),
    );
  }
}

void build(HardTrack t) {
  final out = Directory(Platform.environment['OUT'] ?? 'build/polygon_skies')
    ..createSync(recursive: true);
  final slug = t.slug;
  final songsDir = Directory('samples/polygon_skies/$slug');
  // The part songs are rewritten from scratch (an old version's parts go).
  if (songsDir.existsSync()) songsDir.deleteSync(recursive: true);
  songsDir.createSync(recursive: true);

  // 1. The part songs, as the app saves them.
  final songs = <String, Song>{};
  final parts = t.parts();
  parts.forEach(quietStart);
  final memory = <String>[];
  for (var i = 0; i < parts.length; i++) {
    final p = parts[i];
    final m = machineById(p.machine);
    expect(m.id, p.machine, reason: 'machine ${p.machine} exists');
    final (label, file) = t.labels[p.name]!;
    final song = p.toSong(
      title: '${t.title} - $label (${m.name})',
      totalRows: t.totalRows,
      loopToRow: t.loopRow,
      timerHz: t.timerHz,
    );
    for (final inst in song.instruments) {
      expect(m.hasPatch(inst.patch) || inst.patch.isEmpty, isTrue);
    }
    final json = const JsonEncoder.withIndent(null).convert(song.toJson());
    final back = Song.fromJson(jsonDecode(json), channelsFor);
    expect(jsonEncode(back.toJson()), jsonEncode(song.toJson()));
    File(
      '${songsDir.path}/${i + 1}_${file}_${chipFileNames[p.machine]}.chip_song',
    ).writeAsStringSync(json);
    songs[p.name] = back;
    print(
      '${song.name}: ${song.patterns.length} patterns, '
      '${song.order.length} in the order, ${song.instruments.length} '
      'instruments',
    );
    if (p.machine == 'paula') memory.add(paulaCheck(p));
  }
  final lengths = songs.values.map(songSamples).toSet();
  expect(lengths.length, 1, reason: 'parts must line up: $lengths');
  for (final s in songs.values) {
    expect(s.swing, t.swing);
    expect(s.speed, t.speed);
  }
  final snesSamples = {
    for (final s in songs.values)
      if (s.machine == 'snes')
        for (final i in s.instruments) ?i.sample,
  };
  if (snesSamples.isNotEmpty) {
    final brr = brrBytes(snesSamples);
    memory.add('S-DSP sound RAM: ${brr ~/ 1024} KB of samples + 8 KB echo');
    expect(brr + 8192, lessThan(64 * 1024 - 8192));
  }
  memory.forEach(print);

  // 2. Record the stems (cached between runs).
  final cache = Directory('${out.path}/cache');
  final sw = Stopwatch()..start();
  final stems = [
    for (final s in t.stems)
      (s, recordCached(songs[s.part]!, s.channels, cache)),
  ];
  print('Recorded ${stems.length} stems in ${sw.elapsed.inSeconds} s');
  File('${out.path}/$slug.stems.json').writeAsStringSync(
    jsonEncode({
      for (final s in t.stems)
        s.name: cacheFile(songs[s.part]!, s.channels, cache).path,
    }),
  );

  // 3. Mix and master.
  final res = mix(
    stems,
    targetLufs: targetLufs,
    ceilingDb: ceilingDb,
    settings: t.mixSettings,
  );
  var peak = 0.0;
  for (final v in res.out) {
    peak = math.max(peak, v.abs());
  }
  expect(db(peak), lessThanOrEqualTo(ceilingDb + 0.01));

  // Trim the silent tail (keep 0.5 s after the reverb dies), fade it.
  var end = res.out.length ~/ 2;
  while (end > 0 &&
      res.out[end * 2 - 2].abs() < 1e-4 &&
      res.out[end * 2 - 1].abs() < 1e-4) {
    end--;
  }
  end = math.min(res.out.length ~/ 2, end + sr ~/ 2);
  final master = Float32List.sublistView(res.out, 0, end * 2);
  final fade = sr ~/ 2;
  for (var i = 0; i < fade; i++) {
    final g = i / fade;
    master[(end - 1 - i) * 2] *= g;
    master[(end - 1 - i) * 2 + 1] *= g;
  }

  final report =
      '${t.title}: ${t.bpm} BPM (timer ${t.timerHz.toStringAsFixed(2)} Hz, '
      '${t.speed} frames a row), swing ${t.swing} %\n'
      '${memory.join('\n')}\n'
      '${res.report}\n'
      '${analyse(master, t.sections, t.secondsPerBar)}';
  print(report);

  // 4. WAV (with the music video's song map, if the track has one) and MP3.
  File('${out.path}/$slug.wav').writeAsBytesSync(encodeWavStereo16(master, sr));
  var mapReport = '';
  if (t.videoSections.isNotEmpty) {
    // The drum channels on their own (the stems of the drums part).
    final drumChannels = <int, Float32List>{
      for (final (s, audio) in stems)
        if (s.part == 'drums')
          for (final ch in s.channels) ch: audio,
    };
    final map = songMapFor(
      t,
      {for (final p in parts) p.name: p},
      master,
      drumChannels: drumChannels,
    );
    print(map.report);
    mapReport = map.report;
    File('${out.path}/$slug.songmap.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(map.json));
    // Bar 1 starts at 0 s: every drum hit must start within a frame
    // (16 ms) of its row, the mix must not move it, and the swing must fit
    // better than a straight beat.
    final worst = map.json['timingWorstMs'] as double?;
    if (worst != null) {
      expect(worst, lessThanOrEqualTo(16));
      expect(map.json['timingMixLagMs'] as int, inInclusiveRange(-5, 5));
      expect(worst, lessThan(map.json['timingStraightMs'] as double));
    }
  }
  final pcm = Int16List(master.length);
  for (var i = 0; i < master.length; i++) {
    pcm[i] = (master[i] * 32767).round().clamp(-32768, 32767);
  }
  final mp3 = encodeMp3(
    pcm,
    kbps: 320,
    tags: Mp3Tags(
      title: t.title,
      artist: artist,
      album: album,
      track: '${t.number}',
      year: '2026',
      coverPng: _coverPng(),
    ),
  );
  File('${out.path}/$slug.mp3').writeAsBytesSync(mp3);
  final back = decodeOwnMp3(mp3);
  var mp3Peak = 0;
  for (final v in back) {
    mp3Peak = math.max(mp3Peak, v.abs());
  }
  final check =
      'MP3: ${mp3.length ~/ 1024} KB, decoded peak '
      '${db(mp3Peak / 32768).toStringAsFixed(2)} dBFS, '
      'SNR ${snr(pcm, back, 2).toStringAsFixed(1)} dB';
  print(check);
  File('${out.path}/$slug.txt').writeAsStringSync('$report$check\n$mapReport');
  expect(mp3Peak, lessThan(32767));
}

/// The album cover (tool/polygon_skies/cover/make_cover.dart), if it was drawn.
Uint8List? _coverPng() {
  final f = File('tool/polygon_skies/cover/cover_1280.png');
  return f.existsSync() ? f.readAsBytesSync() : null;
}
