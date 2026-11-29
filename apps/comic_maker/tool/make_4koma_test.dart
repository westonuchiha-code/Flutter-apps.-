// Makes the four 4koma sample comics (samples/4koma/) with the app's own
// project model, editor, renderer and exporters, from art drawn here with
// pixel_kit. Run from apps/comic_maker:
//
//   flutter test tool/make_4koma_test.dart
//
// KOMA=jrpg (or sample, parody, real) makes just that one. PREVIEW=<dir>
// also writes ×3 copies of the pages there (960×1440). The run fails if a
// balloon covers a face, leaves its panel or overlaps another one.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:comic_maker/src/export.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/render.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../test/helpers.dart';
import '4koma/jrpg.dart';
import '4koma/kit.dart';
import '4koma/parody.dart';
import '4koma/realistic.dart';
import '4koma/sample.dart';

const outDir = 'samples/4koma';

/// Key (for KOMA=), file name, maker.
final makers = <(String, String, Koma Function())>[
  ('jrpg', '1_save_point', jrpgKoma),
  ('sample', '2_chosen', sampleKoma),
  ('parody', '3_another_castle', parodyKoma),
  ('real', '4_saturday', realisticKoma),
];

void main() {
  late Map<String, GlyphFont> fonts;
  setUpAll(() async {
    fonts = await pixelFontsForTests();
  });

  test('make the 4koma', () async {
    final only = Platform.environment['KOMA'];
    final preview = Platform.environment['PREVIEW'];
    Directory(outDir).createSync(recursive: true);
    final made = <String, Comic>{};
    final problems = <String>[];
    for (final (key, file, maker) in makers) {
      if (only != null && only != key) continue;
      final k = maker();
      final c = k.comic;
      final found = k.check(fonts);
      problems.addAll([for (final pr in found) '$key: $pr']);
      // Save the project, then reopen it and export from the reopened copy
      // (what opening it from the Locker would do).
      final json = jsonEncode(c.toJson());
      File(p.join(outDir, '$file.comic.json')).writeAsStringSync(json);
      final reopened = Comic.fromJson(jsonDecode(json));
      final png = exportOnePage(ExportJob(reopened, fonts));
      File(p.join(outDir, '$file.png')).writeAsBytesSync(png);
      if (preview != null) {
        Directory(preview).createSync(recursive: true);
        final px = renderPage(reopened, 0, fonts);
        File(p.join(preview, '$file.png'))
            .writeAsBytesSync(toPng(px, c.width, c.height, scale: 3));
      }
      made[key] = reopened;
      print(
        '$file: ${c.width}×${c.height} ×${c.exportScale}, '
        '${found.length} problems',
      );
    }
    expect(problems, isEmpty);
    if (only == null) {
      final book = collect(made.values.toList());
      File(p.join(outDir, '4koma.comic.json'))
          .writeAsStringSync(jsonEncode(book.toJson()));
      final cbz = exportCbz(ExportJob(book, fonts));
      File(p.join(outDir, '4koma.cbz')).writeAsBytesSync(cbz);
      final zip = ZipDecoder().decodeBytes(cbz);
      expect(
        zip.files.where((f) => f.name.endsWith('.png')).length,
        made.length,
      );
    }
  });
}

/// One comic book of every page (art ids kept apart by prefix).
Comic collect(List<Comic> comics) {
  final book = Comic(
    name: '4koma',
    size: comics.first.size,
    gutter: comics.first.gutter,
    border: comics.first.border,
    exportScale: comics.first.exportScale,
  );
  book.pages.clear();
  for (var i = 0; i < comics.length; i++) {
    final c = comics[i];
    final pre = 'k${i + 1}:';
    for (final e in c.library.entries) {
      book.library['$pre${e.key}'] = e.value;
    }
    final page = jsonDecode(jsonEncode(c.pages.first.toJson())) as Map;
    for (final panel in page['panels'] as List) {
      final bg = panel['background'] as Map;
      if (bg['asset'] != null) bg['asset'] = '$pre${bg['asset']}';
      for (final s in panel['sprites'] as List) {
        s['asset'] = '$pre${s['asset']}';
      }
    }
    book.pages.add(ComicPage.fromJson(page));
  }
  return book;
}
