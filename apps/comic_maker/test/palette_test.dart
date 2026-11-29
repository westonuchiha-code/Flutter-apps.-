import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/render.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart';

void main() {
  final fonts = {'pixelify': boxFont(id: 'pixelify')};

  for (final dither in [false, true]) {
    for (final pal in [
      builtInPalettes[0],
      builtInPalettes[2],
      builtInPalettes[3],
    ]) {
      test(
        '${pal.name}${dither ? ' dithered' : ''}: every pixel from the palette',
        () {
          final c = demoComic()
            ..palette = pal
            ..dither = dither;
          final px = renderPage(c, 0, fonts);
          final allowed = {for (final p in pal.colors) p | 0xFF000000};
          expect(px.every((p) => allowed.contains(p)), isTrue);
          // Gutters stay one plain colour (never dithered).
          final gutter = pal.nearest(c.gutterColor) | 0xFF000000;
          final geo = pageGeometry(
            c.pages[0].layout,
            c.width,
            c.height,
            c.gutter,
          );
          for (var y = 0; y < c.height; y++) {
            for (var x = 0; x < c.width; x++) {
              if (geo.panelAt(x, y) < 0) {
                expect(px[y * c.width + x], gutter, reason: 'gutter at $x,$y');
              }
            }
          }
        },
      );
    }
  }

  test('lettering is snapped but never dithered', () {
    final c = demoComic()
      ..palette = builtInPalettes[1]
      ..dither = true;
    final px = renderPage(c, 0, fonts);
    final r = pageGeometry(
      c.pages[0].layout,
      c.width,
      c.height,
      c.gutter,
    ).panels[2];
    final cap = c.pages[0].panels[2].letters.first;
    // The caption's paper is one colour.
    final paper = builtInPalettes[1].nearest(cap.fill) | 0xFF000000;
    expect(px[(r.y + cap.cy - 5) * c.width + r.x + cap.cx - 30], paper);
  });

  test('without a palette the page keeps its colours', () {
    final c = demoComic();
    final px = renderPage(c, 0, fonts);
    expect(px.toSet().length, greaterThan(16));
  });

  test('finishes only touch the panel art', () {
    final c = demoComic()..finish = const Finish('gbcam');
    final plain = renderPage(c, 0, fonts, finished: false);
    final done = renderPage(c, 0, fonts);
    final geo = pageGeometry(c.pages[0].layout, c.width, c.height, c.gutter);
    var changed = 0;
    for (var i = 0; i < done.length; i++) {
      final inPanel = geo.panelAt(i % c.width, i ~/ c.width) >= 0;
      if (!inPanel) expect(done[i], plain[i]);
      if (done[i] != plain[i]) changed++;
    }
    expect(changed, greaterThan(done.length ~/ 3));
  });
}
