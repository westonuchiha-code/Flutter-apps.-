import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:chip_tracker/src/demos.dart';
import 'package:chip_tracker/src/engine/render.dart';
import 'package:chip_tracker/src/model/machines.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (title, _, build) in demoSongs) {
    test('demo "$title": length, no clipping, deterministic', () {
      final song = build();
      final job = RenderJob(song);
      final out = renderSong(job);
      final seconds = out.length / 2 / renderRate;
      final expected = songSeconds(song) + job.tailSeconds;
      expect(seconds, closeTo(expected, 0.1));
      expect(seconds, inInclusiveRange(20, 90));
      var peak = 0.0, sum = 0.0;
      for (final v in out) {
        peak = math.max(peak, v.abs());
        sum += v * v;
      }
      final rms = math.sqrt(sum / out.length);
      // ignore: avoid_print
      print(
        '$title: ${seconds.toStringAsFixed(1)} s, '
        'peak ${peak.toStringAsFixed(3)}, rms ${rms.toStringAsFixed(3)}',
      );
      expect(peak, lessThan(0.98), reason: 'no clipping');
      expect(peak, greaterThan(0.4), reason: 'not too quiet');
      expect(rms, greaterThan(0.05));
      // Same song, same samples.
      final again = renderSong(job);
      expect(again.length, out.length);
      for (var i = 0; i < out.length; i += 97) {
        expect(again[i], out[i]);
      }
      final dir = Directory('build/demos')..createSync(recursive: true);
      File('${dir.path}/${song.machine}.wav').writeAsBytesSync(renderWav(job));
    });
  }

  test('demo songs only use their machine\'s channels and sounds', () {
    for (final (_, _, build) in demoSongs) {
      final s = build();
      final m = machineById(s.machine);
      expect(m.id, s.machine);
      for (final p in s.patterns) {
        expect(p.channels, m.channels.length);
      }
      for (final i in s.instruments) {
        expect(m.hasPatch(i.patch), isTrue, reason: i.patch);
      }
    }
  });

  test('song JSON round trip', () {
    for (final (_, _, build) in demoSongs) {
      final s = build();
      s.instruments.first.wave = const CustomWave('Drawn', [0, 1, 0.5, -1]);
      final text = jsonEncode(s.toJson());
      final back = Song.fromJson(jsonDecode(text), channelsFor);
      expect(jsonEncode(back.toJson()), text);
      expect(back.patterns.length, s.patterns.length);
      expect(back.order, s.order);
      expect(back.patterns[1].at(0, 0), s.patterns[1].at(0, 0));
    }
    expect(
      () => Song.fromJson({'kind': 'other'}, channelsFor),
      throwsFormatException,
    );
  });

  test('cells print and parse', () {
    for (final t in [
      'C-4 01 F 037',
      'C#5 .. . ...',
      '=== .. . ...',
      '--- 1A 3 B02',
    ]) {
      expect(Cell.parse(t).toString(), t);
    }
    expect(Cell.parse('... .. . ...').isEmpty, isTrue);
    expect(noteName(60), 'C-4');
    expect(parseNote('A-4'), 69);
  });

  test('MP3 export encodes the render', () {
    final s = gameBoyDemo()..order = [1];
    final mp3 = renderMp3(RenderJob(s, tailSeconds: 0.2));
    expect(mp3.sublist(0, 3), 'ID3'.codeUnits);
    expect(mp3.length, greaterThan(20000));
  });
}
