import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chip_tracker/src/model/song.dart';
import 'package:chip_tracker/src/song_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a .chip_song file from samples/ loads and round-trips', () {
    final f = File(
      'samples/polygon_skies/03_grassland_glide/3_rhodes_ym2612.chip_song',
    );
    final song = songFromBytes(f.readAsBytesSync());
    expect(song.machine, 'fm');
    final again = songFromBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(song.toJson()))),
    );
    expect(jsonEncode(again.toJson()), jsonEncode(song.toJson()));
  });

  test('invalid files give a clear FormatException', () {
    Uint8List b(String s) => Uint8List.fromList(utf8.encode(s));
    expect(
      () => songFromBytes(b('not json {')),
      throwsA(
        isA<FormatException>().having((e) => e.message, 'm', contains('JSON')),
      ),
    );
    expect(
      () => songFromBytes(b('{"kind":"wavetable"}')),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'm',
          contains('not a Chip Tracker song'),
        ),
      ),
    );
    expect(
      () => songFromBytes(Uint8List.fromList([0xff, 0xfe, 0x00])),
      throwsFormatException,
    );
    expect(Song.kind, 'chip_song');
  });

  test('the examples list loads from the app assets', () async {
    final list = await listExamples();
    // every part of all 12 tracks
    expect(list.length, greaterThan(40));
    expect(list.first.album, 'Polygon Phishing');
    expect(list.map((e) => e.track).toSet(), contains('Grassland Glide'));
    final s = await loadExample(list.first);
    expect(s.patterns, isNotEmpty);
  });
}
