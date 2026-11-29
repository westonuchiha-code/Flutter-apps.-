/// Exports, run with `runInBackground`: PNG pages, a .cbz comic book
/// (PNG pages with zero-padded names plus ComicInfo.xml, the layout the
/// XMB Frontend's reader opens) and an animated GIF of pages or panels.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'glyphs.dart';
import 'model.dart';
import 'render.dart';

/// Plain data for a background export.
class ExportJob {
  const ExportJob(this.comic, this.fonts, {this.pages, this.page = 0});
  final Comic comic;
  final Map<String, GlyphFont> fonts;

  /// Pages to export (null = all).
  final List<int>? pages;

  /// The page whose panels a panel GIF shows.
  final int page;

  List<int> get pageList =>
      pages ?? [for (var i = 0; i < comic.pages.length; i++) i];
}

/// Page file names: 001.png, 002.png… (wider if there are 1000+ pages).
String pageFileName(int index, int count) =>
    '${(index + 1).toString().padLeft(count.toString().length.clamp(3, 9), '0')}.png';

String _xml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String comicInfoXml(Comic c) =>
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<ComicInfo xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xmlns:xsd="http://www.w3.org/2001/XMLSchema">\n'
    '  <Title>${_xml(c.name)}</Title>\n'
    '  <PageCount>${c.pages.length}</PageCount>\n'
    '  <Manga>${c.rtl ? 'YesAndRightToLeft' : 'No'}</Manga>\n'
    '  <Notes>Made with Pixel Comic Maker</Notes>\n'
    '</ComicInfo>\n';

/// One page as PNG at the comic's export scale.
Uint8List pagePng(ExportJob j, int index) {
  final c = j.comic;
  final px = renderPage(c, index, j.fonts);
  return toPng(px, c.width, c.height, scale: c.exportScale);
}

/// Every page of [j] as PNG.
List<Uint8List> exportPagePngs(ExportJob j) => [
  for (final i in j.pageList) pagePng(j, i),
];

/// The comic as a .cbz.
Uint8List exportCbz(ExportJob j) {
  final archive = Archive();
  final pages = j.pageList;
  for (var k = 0; k < pages.length; k++) {
    archive.addFile(
      ArchiveFile.bytes(pageFileName(k, pages.length), pagePng(j, pages[k])),
    );
  }
  archive.addFile(
    ArchiveFile.bytes('ComicInfo.xml', utf8.encode(comicInfoXml(j.comic))),
  );
  return ZipEncoder().encodeBytes(archive);
}

/// Animated GIF: every page in turn, or (with [panels]) the panels of
/// page [ExportJob.page] one after another, centred on the gutter colour.
Uint8List exportGif(({ExportJob job, bool panels}) a) {
  final j = a.job, c = j.comic;
  final frames = <(Uint32List, int, int)>[];
  if (a.panels) {
    final page = c.pages[j.page];
    final rects = panelRects(c, j.page);
    for (var i = 0; i < rects.length && i < page.panels.length; i++) {
      final r = rects[i];
      frames.add((renderPanel(c, page.panels[i], r.w, r.h, j.fonts), r.w, r.h));
    }
  } else {
    for (final i in j.pageList) {
      frames.add((renderPage(c, i, j.fonts), c.width, c.height));
    }
  }
  if (frames.isEmpty) throw StateError('Nothing to put in the GIF');
  var w = 0, h = 0;
  for (final (_, fw, fh) in frames) {
    if (fw > w) w = fw;
    if (fh > h) h = fh;
  }
  final m = a.panels ? c.gutter : 0;
  w += 2 * m;
  h += 2 * m;
  final sprite = Sprite.blank(w, h);
  for (var f = 1; f < frames.length; f++) {
    sprite.addFrame(copy: false);
  }
  final bg =
      (c.palette?.nearest(c.gutterColor | 0xFF000000) ?? c.gutterColor) |
      0xFF000000;
  for (var f = 0; f < frames.length; f++) {
    final (px, fw, fh) = frames[f];
    final cel = sprite.cel(f, 0)..fillRange(0, w * h, bg);
    final ox = (w - fw) ~/ 2, oy = (h - fh) ~/ 2;
    for (var y = 0; y < fh; y++) {
      cel.setRange((oy + y) * w + ox, (oy + y) * w + ox + fw, px, y * fw);
    }
    sprite.frames[f].durationMs = c.gifDelayMs;
  }
  return spriteToGif(sprite, scale: c.exportScale);
}

/// Page [ExportJob.page] as PNG (export scale).
Uint8List exportOnePage(ExportJob j) => pagePng(j, j.page);

/// A small preview of page [ExportJob.page] for the Locker (1×).
Uint8List exportThumbnail(ExportJob j) {
  final c = j.comic;
  return toPng(renderPage(c, j.page, j.fonts), c.width, c.height);
}
