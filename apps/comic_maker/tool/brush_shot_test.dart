// Screenshots of the brush-art tools in Pixel Comic Maker: a page drawn in
// the owner's painting style (wobbly thick strokes with a coloured echo,
// dry-brush hatching, crayon grain, doodle stamps, hand-painted borders and
// lettering), then the editor at a desktop (1920×1080), the Retroid Pocket
// Classic (1240×1080 at 2.75, ~450×390 dp) and a phone (390×844 dp).
//
//   flutter test tool/brush_shot_test.dart
//   (BRUSH_SHOTS=<folder> picks where the PNGs go; default build/brush_shots)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:comic_maker/main.dart';
import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/editor.dart';
import 'package:comic_maker/src/fonts.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/render.dart';
import 'package:comic_maker/src/ui/inspector.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' hide Rect;

import '../test/helpers.dart';

final out = Platform.environment['BRUSH_SHOTS'] ?? 'build/brush_shots';

const ink = 0xFF16161D,
    red = 0xFFE04A4A,
    cream = 0xFFFFF4C2,
    yellow = 0xFFFFD23F,
    cyan = 0xFF40D0E0,
    pink = 0xFFFF77A8,
    navy = 0xFF1D2340;

void _stroke(Editor e, int pi, PaintTool t, List<(int, int)> pts) {
  e.setPaintTool(t);
  e.paintStart(pi, pts.first.$1, pts.first.$2);
  for (final p in pts.skip(1)) {
    e.paintMove(p.$1, p.$2);
  }
  e.paintEnd();
}

/// The sample page, painted over in the owner's style.
Editor paintedEditor() {
  final c = demoComic();
  final e = Editor(c)..setPainting(true);
  final page = c.pages[0];
  final geo = pageGeometry(page.layout, c.width, c.height, c.gutter);
  final r0 = geo.panels[0], r1 = geo.panels[1], r2 = geo.panels[2];
  page.borderArt = BorderArt(
    width: 3,
    wobble: 0.55,
    echo: true,
    echoColor: red,
  );

  // Panel 0: big ink swirls with a red echo, a hatched corner, stamps.
  e.setPaint(() {
    e.art
      ..reset()
      ..width = 6
      ..echo = true
      ..echoDx = 3
      ..echoDy = 3;
    e.paintColor = ink;
    e.paintColor2 = red;
  });
  _stroke(e, 0, PaintTool.brush, [
    (10, r0.h - 18),
    (r0.w ~/ 4, r0.h - 40),
    (r0.w ~/ 2, r0.h - 22),
    (r0.w * 3 ~/ 4, r0.h - 44),
    (r0.w - 14, r0.h - 24),
  ]);
  e.setPaint(() {
    e.art.hatchAngle = 60;
    e.art.areaSize = 14;
    e.paintColor = ink;
  });
  _stroke(e, 0, PaintTool.hatch, [
    (r0.w - 60, 12),
    (r0.w - 20, 40),
    (r0.w - 30, 60),
  ]);
  e.setPaint(() {
    e.art.stamp = DoodleKind.star;
    e.art.stampScale = 3;
    e.paintColor = yellow;
    e.paintColor2 = ink;
  });
  _stroke(e, 0, PaintTool.stamp, [(r0.w - 30, 30)]);
  e.setPaint(() => e.art.stamp = DoodleKind.circledX);
  _stroke(e, 0, PaintTool.stamp, [(22, 56)]);

  // Panel 1: crayon clouds, cyan scribble with a pink echo, doodles.
  e.setPaint(() {
    e.paintColor = yellow;
    e.art
      ..areaSize = 16
      ..crayonDensity = 0.7;
  });
  _stroke(e, 1, PaintTool.crayon, [(14, 30), (r1.w ~/ 2, 44), (r1.w - 20, 28)]);
  e.setPaint(() {
    e.paintColor = cyan;
    e.paintColor2 = pink;
    e.art
      ..width = 5
      ..echo = true;
  });
  _stroke(e, 1, PaintTool.brush, [
    (12, r1.h - 60),
    (r1.w ~/ 3, r1.h - 86),
    (r1.w ~/ 2, r1.h - 56),
    (r1.w - 16, r1.h - 90),
  ]);
  for (final (k, x, y, col) in [
    (DoodleKind.squiggle, 36, r1.h - 20, pink),
    (DoodleKind.zigzag, r1.w ~/ 2 + 6, r1.h - 18, yellow),
    (DoodleKind.crown, r1.w - 28, 70, yellow),
    (DoodleKind.triangle, 24, 90, cyan),
  ]) {
    e.setPaint(() {
      e.art
        ..stamp = k
        ..stampScale = 2;
      e.paintColor = col;
      e.paintColor2 = ink;
    });
    _stroke(e, 1, PaintTool.stamp, [(x, y)]);
  }
  page.panels[1].background = Background(color: navy);
  page.panels[1].sprites.clear();

  // Panel 2: hatch the corners, painted lettering.
  e.setPaint(() {
    e.paintColor = ink;
    e.art
      ..hatchAngle = 120
      ..areaSize = 16;
  });
  _stroke(e, 2, PaintTool.hatch, [(8, r2.h - 40), (50, r2.h - 12)]);
  for (final l in page.panels[0].letters) {
    l
      ..painted = true
      ..paintWidth = 2
      ..echo = true
      ..echoColor = red;
  }
  for (final l in page.panels[2].letters) {
    l
      ..painted = true
      ..paintWidth = l.kind == LetterKind.sfx ? 3 : 2
      ..echo = true
      ..echoColor = red;
    if (l.kind == LetterKind.sfx) {
      l
        ..doodle = DoodleKind.star
        ..doodleColor = ink
        ..textColor = yellow
        ..outline = ink;
    }
  }
  page.panels[1].letters.first
    ..painted = true
    ..echo = true
    ..echoColor = pink;
  e.select(const Selection(SelKind.panel, panel: 1));
  return e;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _save(WidgetTester tester, String name) async {
  final b = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: 1);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  test('the painted page', () async {
    final fonts = await pixelFontsForTests();
    final e = paintedEditor();
    Directory(out).createSync(recursive: true);
    File('$out/page_painted.png').writeAsBytesSync(
      toPng(
        renderPage(e.comic, 0, fonts),
        e.comic.width,
        e.comic.height,
        scale: 3,
      ),
    );
    // The same page under a palette lock.
    e.comic
      ..palette = builtInPalettes[2]
      ..dither = false;
    File('$out/page_painted_locked.png').writeAsBytesSync(
      toPng(
        renderPage(e.comic, 0, fonts),
        e.comic.width,
        e.comic.height,
        scale: 3,
      ),
    );
  });

  for (final (name, size, dpr) in [
    ('desktop', const Size(1920, 1080), 1.0),
    ('retroid', const Size(1240, 1080), 2.75),
    ('phone', const Size(1170, 2532), 3.0),
  ]) {
    testWidgets('shots $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('comic_brush_shot');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fonts = FontBank();
      final services = (await tester.runAsync(() async {
        await loadFonts(ui: true);
        await fonts.warmUp();
        final s = await ShellServices.create(appConfig, root: dir);
        s.settings.set(themeModeSetting, name == 'phone' ? 'light' : 'dark');
        return s;
      }))!;
      final editor = paintedEditor();
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('shot'),
          child: ShellApp(
            services: services,
            home: (_) => HomePage(editor: editor, fonts: fonts),
          ),
        ),
      );
      await _settle(tester);
      // Paint tab, brush with an echo, panel 2 selected.
      await tester.tap(find.byTooltip(InspectorTab.paint.label));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_paint');

      // Other tools' settings.
      editor.setPaintTool(PaintTool.stamp);
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_paint_stamp');
      editor.setPaintTool(PaintTool.hatch);
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_paint_hatch');

      // Page tab: painted borders.
      await tester.tap(find.byTooltip(InspectorTab.page.label));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_page');

      // Panel tab, border options.
      editor.select(const Selection(SelKind.panel, panel: 2));
      await tester.tap(find.byTooltip(InspectorTab.panel.label));
      await _settle(tester);
      editor.setPanelBorder(BorderArt(width: 5, echo: true, echoColor: cyan));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_panel');

      // The sound effect: painted outline and doodles.
      editor.select(const Selection(SelKind.letter, panel: 2, index: 1));
      await tester.tap(find.byTooltip(InspectorTab.item.label));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_item');
    });
  }
}
