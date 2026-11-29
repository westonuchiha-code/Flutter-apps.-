import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/export.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/render.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pixel_kit/pixel_kit.dart';

Comic _threePages() {
  final c = demoComic()
    ..name = 'Test <Comic> & "Co"'
    ..exportScale = 2;
  c.pages.add(ComicPage(layout: templateFor('2 × 3')));
  c.pages.add(ComicPage(layout: templateFor('4-panel strip')));
  return c;
}

void main() {
  final fonts = {
    'pixelify': boxFont(id: 'pixelify'),
    'dotgothic': boxFont(id: 'dotgothic'),
  };

  test('page file names are zero-padded and sort naturally', () {
    expect(pageFileName(0, 3), '001.png');
    expect(pageFileName(41, 120), '042.png');
    expect(pageFileName(9, 1200), '0010.png');
  });

  test('.cbz: PNG pages in order plus ComicInfo.xml', () {
    final c = _threePages()..rtl = true;
    final zip = ZipDecoder().decodeBytes(exportCbz(ExportJob(c, fonts)));
    final names = [for (final f in zip.files) f.name];
    expect(names, ['001.png', '002.png', '003.png', 'ComicInfo.xml']);
    for (var i = 0; i < 3; i++) {
      final png = img.decodePng(zip.files[i].readBytes()!)!;
      expect(png.width, c.width * 2);
      expect(png.height, c.height * 2);
    }
    // Page 1 in the book is exactly what the editor draws.
    final first = img.decodePng(zip.files[0].readBytes()!)!;
    final px = renderPage(c, 0, fonts);
    for (final (x, y) in [(0, 0), (40, 60), (120, 200), (255, 383)]) {
      final p = first.getPixel(x * 2, y * 2);
      final want = px[y * c.width + x];
      expect([p.r, p.g, p.b], [redOf(want), greenOf(want), blueOf(want)]);
    }
    final info = utf8.decode(zip.files.last.readBytes()!);
    expect(
      info,
      contains('<Title>Test &lt;Comic&gt; &amp; &quot;Co&quot;</Title>'),
    );
    expect(info, contains('<PageCount>3</PageCount>'));
    expect(info, contains('<Manga>YesAndRightToLeft</Manga>'));
  });

  test('chosen pages only', () {
    final c = _threePages();
    final zip = ZipDecoder().decodeBytes(
      exportCbz(ExportJob(c, fonts, pages: [2])),
    );
    expect(zip.files.where((f) => f.name.endsWith('.png')).length, 1);
  });

  test('GIF of pages: one frame each, at the export scale', () {
    final c = _threePages()..gifDelayMs = 700;
    final gif = img.decodeGif(
      exportGif((job: ExportJob(c, fonts), panels: false)),
    )!;
    expect(gif.numFrames, 3);
    expect(gif.width, c.width * 2);
    expect(gif.frames.first.frameDuration, 700); // ms
  });

  test('GIF of panels: one frame per panel, sized to the biggest', () {
    final c = _threePages();
    final rects = panelRects(c, 0);
    final gif = img.decodeGif(
      exportGif((job: ExportJob(c, fonts, page: 0), panels: true)),
    )!;
    expect(gif.numFrames, rects.length);
    final maxW = rects.map((r) => r.w).reduce((a, b) => a > b ? a : b);
    expect(gif.width, (maxW + 2 * c.gutter) * 2);
  });

  test('scaleUp is exact nearest neighbour', () {
    final c = demoComic();
    final px = renderPage(c, 0, fonts);
    final big = scaleUp(px, c.width, c.height, 3);
    expect(big.length, px.length * 9);
    expect(big[(7 * 3 + 2) * c.width * 3 + 11 * 3 + 1], px[7 * c.width + 11]);
  });
}
