// Exported pages must split into the right panels in the XMB Frontend's
// comic reader, which finds panels by their gutters (see
// apps/xmb_frontend/lib/src/comics/panels.dart). This test does the same
// kind of search, written here from its description (not imported, so the
// apps stay independent): grey picture 320 wide, gutter colour from the
// page edge, "ink" = more than 16 % brighter or darker than it, then cut
// the page wherever whole lines are plain (at most 1.2 % ink, at least
// 0.6 % of the page wide), rows first, alternating, keeping pieces of at
// least 1.5 % of the page.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/export.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/render.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pixel_kit/pixel_kit.dart';

typedef R = ({int x, int y, int w, int h});

/// Grey 0..255 of a decoded page, shrunk (area average) to 320 wide.
(Uint8List, int, int) greyAt320(img.Image page) {
  const w = 320;
  final h = (page.height * w / page.width).round();
  final out = Uint8List(w * h);
  for (var ty = 0; ty < h; ty++) {
    final y0 = ty * page.height ~/ h,
        y1 = math.max(y0 + 1, (ty + 1) * page.height ~/ h);
    for (var tx = 0; tx < w; tx++) {
      final x0 = tx * page.width ~/ w,
          x1 = math.max(x0 + 1, (tx + 1) * page.width ~/ w);
      var sum = 0.0, n = 0;
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          final p = page.getPixel(x, y);
          sum += 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
          n++;
        }
      }
      out[ty * w + tx] = (sum / n).round();
    }
  }
  return (out, w, h);
}

List<({double x, double y, double w, double h})> findPanelsByGutters(
  Uint8List lum,
  int w,
  int h,
) {
  final buckets = List.filled(16, 0);
  for (var x = 0; x < w; x++) {
    buckets[lum[x] >> 4]++;
    buckets[lum[(h - 1) * w + x] >> 4]++;
  }
  for (var y = 0; y < h; y++) {
    buckets[lum[y * w] >> 4]++;
    buckets[lum[y * w + w - 1] >> 4]++;
  }
  var top = 0;
  for (var i = 1; i < 16; i++) {
    if (buckets[i] > buckets[top]) top = i;
  }
  final bg = (top * 16 + 8) / 255;
  final ink = Uint8List.fromList([
    for (final v in lum) (v / 255 - bg).abs() > 0.16 ? 1 : 0,
  ]);

  R trim(R r) {
    var x0 = 1 << 30, y0 = 1 << 30, x1 = -1, y1 = -1;
    for (var y = r.y; y < r.y + r.h; y++) {
      for (var x = r.x; x < r.x + r.w; x++) {
        if (ink[y * w + x] == 0) continue;
        x0 = math.min(x0, x);
        x1 = math.max(x1, x);
        y0 = math.min(y0, y);
        y1 = math.max(y1, y);
      }
    }
    return x1 < 0
        ? (x: r.x, y: r.y, w: 0, h: 0)
        : (x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1);
  }

  List<R> pieces(R r, bool rows) {
    final len = rows ? r.h : r.w, across = rows ? r.w : r.h;
    final minGap = math.max(1, (0.006 * (rows ? h : w)).floor());
    bool plain(int i) {
      var n = 0;
      for (var j = 0; j < across; j++) {
        n += rows ? ink[(r.y + i) * w + r.x + j] : ink[(r.y + j) * w + r.x + i];
      }
      return n <= 0.012 * across;
    }

    final out = <R>[];
    var start = 0, i = 0;
    while (i < len) {
      if (!plain(i)) {
        i++;
        continue;
      }
      var j = i;
      while (j < len && plain(j)) {
        j++;
      }
      if (i > start && j - i >= minGap) {
        out.add(
          rows
              ? (x: r.x, y: r.y + start, w: r.w, h: i - start)
              : (x: r.x + start, y: r.y, w: i - start, h: r.h),
        );
        start = j;
      } else if (i == start) {
        start = j;
      }
      i = j;
    }
    if (start < len) {
      out.add(
        rows
            ? (x: r.x, y: r.y + start, w: r.w, h: len - start)
            : (x: r.x + start, y: r.y, w: len - start, h: r.h),
      );
    }
    return out;
  }

  final found = <R>[];
  void cut(R r, bool rowsFirst, int depth) {
    r = trim(r);
    if (r.w <= 2 || r.h <= 2) return;
    if (depth <= 8) {
      for (final rows in [rowsFirst, !rowsFirst]) {
        final p = pieces(r, rows);
        if (p.length > 1) {
          for (final q in p) {
            cut(q, !rows, depth + 1);
          }
          return;
        }
      }
    }
    found.add(r);
  }

  cut((x: 0, y: 0, w: w, h: h), true, 0);
  return [
    for (final r in found)
      if (r.w * r.h >= 0.015 * w * h)
        (x: r.x / w, y: r.y / h, w: r.w / w, h: r.h / h),
  ];
}

void main() {
  final fonts = {
    'pixelify': boxFont(id: 'pixelify'),
    'dotgothic': boxFont(id: 'dotgothic'),
  };

  void expectPanels(Comic c, int page, String why) {
    final png = img.decodePng(pagePng(ExportJob(c, fonts), page))!;
    final (lum, w, h) = greyAt320(png);
    final found = findPanelsByGutters(lum, w, h);
    final want = pageGeometry(
      c.pages[page].layout,
      c.width,
      c.height,
      c.gutter,
    ).panels;
    expect(found.length, want.length, reason: '$why: $found');
    for (var i = 0; i < want.length; i++) {
      final r = want[i], f = found[i];
      const tol = 0.02;
      expect(
        (f.x - r.x / c.width).abs(),
        lessThan(tol),
        reason: '$why panel $i x',
      );
      expect(
        (f.y - r.y / c.height).abs(),
        lessThan(tol),
        reason: '$why panel $i y',
      );
      expect(
        (f.w - r.w / c.width).abs(),
        lessThan(tol),
        reason: '$why panel $i w',
      );
      expect(
        (f.h - r.h / c.height).abs(),
        lessThan(tol),
        reason: '$why panel $i h',
      );
    }
  }

  test('the sample page', () => expectPanels(demoComic(), 0, 'sample'));

  for (final name in templateNames.where((n) => n != '1 panel')) {
    for (final size in [PageSize.portrait, PageSize.strip]) {
      test('$name on ${size.label}, with art in every panel', () {
        final c = Comic(size: size, library: demoArt())..exportScale = 3;
        c.pages
          ..clear()
          ..add(
            ComicPage(layout: templateFor(name, landscape: size.landscape)),
          );
        final rects = pageGeometry(
          c.pages[0].layout,
          c.width,
          c.height,
          c.gutter,
        ).panels;
        for (var i = 0; i < rects.length; i++) {
          final p = c.pages[0].panels[i], r = rects[i];
          p.background = i.isEven
              ? Background(
                  kind: BackgroundKind.picture,
                  asset: 'demo:hills',
                  scale: 2,
                  dy: r.h - 192,
                  dx: -i * 7,
                )
              : Background(color: [0xFFFFFFFF, 0xFF1D2340, 0xFFFFE7B0][i % 3]);
          // Art hanging over every edge: clipped at the panel.
          p.sprites.add(
            SpriteItem(asset: 'demo:robot', x: -8, y: -8, scale: 2),
          );
          p.sprites.add(
            SpriteItem(asset: 'demo:cat', x: r.w - 10, y: r.h - 12, scale: 2),
          );
          p.letters.add(
            Lettering(
              kind: LetterKind.speech,
              text: 'Words words',
              cx: r.w ~/ 2,
              cy: 4,
              tx: r.w + 30,
              ty: r.h + 30,
            ),
          );
        }
        expectPanels(c, 0, name);
        // Also with a finish and a palette lock.
        c
          ..finish = const Finish('gbcam')
          ..palette = builtInPalettes[2]
          ..dither = true;
        expectPanels(c, 0, '$name finished');
      });
    }
  }

  test('wide gutters, dark gutters and thick borders', () {
    for (final (gutter, colour, border) in [
      (10, 0xFF16161D, 0),
      (2, 0xFFFFF4C2, 3),
      (6, 0xFFFFFFFF, 2),
    ]) {
      final c = demoComic()
        ..gutter = gutter
        ..gutterColor = colour
        ..border = border
        ..exportScale = 2;
      if (border == 0) {
        // No borders on dark gutters: panels need light art.
        for (final p in c.pages[0].panels) {
          p.background = Background(
            kind: BackgroundKind.picture,
            asset: 'demo:hills',
            scale: 2,
          );
        }
      }
      expectPanels(c, 0, 'gutter $gutter');
    }
  });

  test('the app warns about panels the reader would miss', () {
    final c = demoComic();
    expect(panelsLikeGutter(c, 0), isEmpty);
    c.gutterColor = 0xFFDDEEFF; // close to panel 3's colour
    expect(panelsLikeGutter(c, 0), [2]);
    c.pages[0].panels[2].background.color = 0xFF3A3F66;
    expect(panelsLikeGutter(c, 0), isEmpty);
    expectPanels(c, 0, 'after the warning');
  });
}
