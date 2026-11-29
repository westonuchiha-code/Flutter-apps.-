/// Asset Locker work: bringing in sprites, pictures, tile maps and palettes,
/// saving comic projects and exports.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:app_shell/app_shell.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'model.dart';

const pictureExtensions = ['png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'];

class ComicLibrary {
  ComicLibrary(this.locker);
  final AssetLocker locker;

  Future<Uint8List> _bytes(AssetInfo info) async {
    final b = await locker.read(info);
    if (b == null) {
      throw StateError('The file is missing from the Asset Locker.');
    }
    return b;
  }

  /// A Pixel Forge sprite (all frames) or a picture used as a sprite.
  Future<Art> sprite(AssetInfo info) async {
    final bytes = await _bytes(info);
    if (info.extension == 'json') {
      return Art.sprite(
        info.name,
        Sprite.fromJson(jsonDecode(utf8.decode(bytes))),
      );
    }
    final pic = decodePicture(bytes);
    if (pic == null) {
      throw const FormatException('That picture could not be read.');
    }
    final fit = fitPicture(pic, Sprite.maxSize, Sprite.maxSize);
    return Art.picture(info.name, fit.width, fit.height, fit.pixels);
  }

  /// A picture for a background, shrunk (never enlarged) to at most twice
  /// the page so photos stay manageable.
  Future<Art> picture(AssetInfo info, Comic comic) async {
    final bytes = await _bytes(info);
    if (info.extension == 'json') {
      // A sprite used as a background: its first frame.
      final s = Sprite.fromJson(jsonDecode(utf8.decode(bytes)));
      return Art.picture(info.name, s.width, s.height, s.flatten(0));
    }
    final pic = decodePicture(bytes);
    if (pic == null) {
      throw const FormatException('That picture could not be read.');
    }
    final fit = fitPicture(pic, comic.width * 2, comic.height * 2);
    return Art.picture(info.name, fit.width, fit.height, fit.pixels);
  }

  Future<Art> tileMap(AssetInfo info) async {
    final bytes = await _bytes(info);
    return Art.tileMap(
      info.name,
      TileMap.fromJson(jsonDecode(utf8.decode(bytes))),
    );
  }

  Future<Palette> palette(AssetInfo info) async {
    final text = utf8.decode(await _bytes(info), allowMalformed: true);
    if (info.extension == 'gpl') return Palette.fromGpl(text, name: info.name);
    return Palette.fromJson(jsonDecode(text));
  }

  // ---- Comic projects (kind "comic", in Other) ----

  static const tag = 'comic';

  Future<List<AssetInfo>> comics() async {
    if (!locker.ready) return const [];
    final all = await locker.list(type: AssetType.other);
    return [
      for (final a in all)
        if (a.extension == 'json' &&
            (a.tags.contains(tag) || a.extra['kind'] == Comic.kind))
          a,
    ];
  }

  Future<Comic> openComic(AssetInfo info) async =>
      Comic.fromJson(jsonDecode(utf8.decode(await _bytes(info))));

  /// Saves [comic] as a new asset, or over [replace].
  Future<AssetInfo> saveComic(
    Comic comic,
    Uint8List thumbnail, {
    AssetInfo? replace,
  }) async {
    final bytes = utf8.encode(jsonEncode(comic.toJson()));
    final extra = {'kind': Comic.kind, 'pages': comic.pages.length};
    if (replace != null) {
      final next = await locker.replace(
        replace,
        bytes,
        thumbnail: thumbnail,
        extra: extra,
      );
      final named = next.copyWith(name: comic.name);
      await locker.update(named);
      return named;
    }
    return locker.save(
      type: AssetType.other,
      name: comic.name,
      bytes: bytes,
      extension: 'json',
      thumbnail: thumbnail,
      tags: const [tag],
      extra: extra,
    );
  }

  Future<AssetInfo?> find(String id) async {
    if (!locker.ready) return null;
    for (final a in await locker.list(type: AssetType.other)) {
      if (a.id == id) return a;
    }
    return null;
  }
}
