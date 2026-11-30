// Opening `.chip_song` files from anywhere, and the bundled example songs.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'model/machines.dart';
import 'model/song.dart';

/// Folder of the bundled example songs (Polygon Skies, track 03).
const exampleAssetRoot = 'samples/polygon_skies/';

/// Parses the bytes of a `.chip_song` file. Throws a [FormatException] with a
/// message fit to show the owner when it isn't a Chip Tracker song.
Song songFromBytes(Uint8List bytes) {
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const FormatException('This file is not valid song data (not JSON).');
  }
  try {
    return Song.fromJson(json, channelsFor);
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException('This song file is damaged.');
  }
}

class ExampleSong {
  const ExampleSong(this.asset, this.album, this.track, this.title);
  final String asset;
  final String album;
  final String track;
  final String title;
}

String _pretty(String s) => s
    .split('_')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// The example songs shipped as app assets, in track and file order.
Future<List<ExampleSong>> listExamples([AssetBundle? bundle]) async {
  final manifest = await AssetManifest.loadFromAssetBundle(
    bundle ?? rootBundle,
  );
  final out = <ExampleSong>[];
  for (final a in manifest.listAssets()) {
    if (!a.startsWith(exampleAssetRoot) || !a.endsWith('.chip_song')) continue;
    final parts = p.posix.split(a.substring(exampleAssetRoot.length));
    if (parts.length != 2) continue;
    final track = parts[0].replaceFirst(RegExp(r'^\d+_'), '');
    final file = p.posix.basenameWithoutExtension(parts[1]);
    out.add(
      ExampleSong(
        a,
        'Polygon Phishing',
        _pretty(track),
        _pretty(file.replaceFirst(RegExp(r'^\d+_'), '')),
      ),
    );
  }
  out.sort((a, b) => a.asset.compareTo(b.asset));
  return out;
}

Future<Song> loadExample(ExampleSong e, [AssetBundle? bundle]) async {
  final data = await (bundle ?? rootBundle).load(e.asset);
  return songFromBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}
