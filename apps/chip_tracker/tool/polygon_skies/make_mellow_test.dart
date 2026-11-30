// "Polygon Skies", the mellow side: tracks 1 (Title Screen), 2 (Hub World),
// 4 (Coral Cove) and 12 (Credits Roll). As make_polygon_skies_test.dart:
// each track is a set of Chip Tracker songs, one per chip (written in
// ../polygon_skies/<track>.dart), recorded through the tracker's own
// driver, mixed and written as WAV + MP3 (mp3_kit, ID3 album tags).
// Run from apps/chip_tracker:
//
//   flutter test tool/polygon_skies/make_mellow_test.dart
//   flutter test tool/polygon_skies/make_mellow_test.dart --plain-name 'track 04'
//
// OUT=<dir> sets where the audio, the stem cache and the reports go
// (default build/polygon_skies). The part songs are written to
// samples/polygon_skies/<NN_track>/. A run fails if a part clips, the
// parts don't line up, a chip's sample memory overflows, or the master
// breaks its peak ceiling.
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

import 'coral_cove.dart' as t04;
import 'credits_roll.dart' as t12;
import 'hub_world.dart' as t02;
import 'kit/mix.dart';
import 'kit/samples.dart';
import 'kit_ext/mellow.dart';
import 'title_screen.dart' as t01;

const album = 'Polygon Phishing';
const artist = 'Professor Polyangle';
const ceilingDb = -1.2;
const targetLufs = -14.0;

const _labels = {
  'drums': ('Drums', 'drums'),
  'chops': ('Chops & Scratches', 'chops'),
  'keys': ('Rhodes', 'rhodes'),
  'bells': ('Bells', 'bells'),
  'organ': ('Organ', 'organ'),
  'band': ('Band', 'band'),
};

const _chipNames = {
  'paula': 'amiga',
  'fm': 'ym2612',
  'opl2': 'opl2',
  'sid': 'c64_sid',
  'scc': 'scc',
  'snes': 'snes',
};

void main() {
  for (final t in [t01.track, t02.track, t04.track, t12.track]) {
    test(
      'track ${t.number.toString().padLeft(2, '0')}: ${t.title}',
      () => _make(t),
      timeout: const Timeout(Duration(minutes: 60)),
    );
  }
}

void _make(TrackDef t) {
  final out = Directory(Platform.environment['OUT'] ?? 'build/polygon_skies')
    ..createSync(recursive: true);
  final slug = t.slug;
  final songsDir = Directory('samples/polygon_skies/$slug');
  if (songsDir.existsSync()) songsDir.deleteSync(recursive: true);
  songsDir.createSync(recursive: true);

  // 1. The part songs, as the app saves them.
  final songs = <String, Song>{};
  final parts = t.parts();
  for (var i = 0; i < parts.length; i++) {
    final p = parts[i];
    final m = machineById(p.machine);
    final song = p.toSong(
      title: '${t.title} - ${_labels[p.name]!.$1} (${m.name})',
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
      '${songsDir.path}/${i + 1}_${_labels[p.name]!.$2}_'
      '${_chipNames[p.machine]}.chip_song',
    ).writeAsStringSync(json);
    songs[p.name] = back;
    print(
      '${song.name}: ${song.patterns.length} patterns, '
      '${song.order.length} in the order, ${song.instruments.length} '
      'instruments',
    );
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
  final brr = brrBytes(snesSamples);
  print('S-DSP sound RAM: ${brr ~/ 1024} KB of samples + 8 KB echo buffer');
  expect(brr + 8192, lessThan(64 * 1024 - 8192));
  for (final s in songs.values) {
    if (s.machine != 'paula') continue;
    final bytes = paulaBytes([for (final i in s.instruments) ?i.sample]);
    print('${s.name}: ${bytes ~/ 1024} KB of Amiga chip RAM');
    expect(bytes, lessThan(512 * 1024));
  }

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

  // Trim the silent tail (keep 0.5 s after the reverb dies) and fade it...
  var end = res.out.length ~/ 2;
  while (end > 0 &&
      res.out[end * 2 - 2].abs() < 1e-4 &&
      res.out[end * 2 - 1].abs() < 1e-4) {
    end--;
  }
  end = math.min(res.out.length ~/ 2, end + sr ~/ 2);
  // ...but no more than 2 s past the last bar (a song that ends mid-pattern
  // records silent rows and a long, faint reverb tail).
  end = math.min(end, ((t.endBar * t.secondsPerBar + 2) * sr).round());
  final master = Float32List.sublistView(res.out, 0, end * 2);
  final fade = sr;
  for (var i = 0; i < fade; i++) {
    final g = i / fade;
    master[(end - 1 - i) * 2] *= g;
    master[(end - 1 - i) * 2 + 1] *= g;
  }

  final report =
      '${t.title}: ${t.tempoBpm.toStringAsFixed(1)} BPM, ${t.key}, '
      'swing ${t.swing} % (speed ${t.speed} at ${t.timerHz.toStringAsFixed(2)} '
      'Hz)\n'
      '${res.report}\n'
      '${analyse(master, t.sections, t.secondsPerBar)}';
  print(report);

  // 4. WAV and MP3.
  File('${out.path}/$slug.wav').writeAsBytesSync(encodeWavStereo16(master, sr));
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
  File('${out.path}/$slug.txt').writeAsStringSync('$report$check\n');
  expect(mp3Peak, lessThan(32767));
}

/// The album cover (tool/polygon_skies/cover/make_cover.dart), if it was drawn.
Uint8List? _coverPng() {
  final f = File('tool/polygon_skies/cover/cover_1280.png');
  return f.existsSync() ? f.readAsBytesSync() : null;
}
