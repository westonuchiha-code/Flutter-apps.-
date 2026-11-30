// Screenshots of the second round of brush-art tools in Pixel Comic Maker:
// a page painted with splatter, watercolour wash, multi-echo brush, drips,
// ink scribble, palette knife, puffy loops and the new doodles, then the
// Paint tab at a desktop, the Retroid Pocket Classic and a phone.
//
//   flutter test tool/brush2_shot_test.dart
//   (BRUSH_SHOTS=<folder> picks where the PNGs go; default build/brush2_shots)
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

final out = Platform.environment['BRUSH_SHOTS'] ?? 'build/brush2_shots';

const ink = 0xFF16161D,
    red = 0xFFE04A4A,
    yellow = 0xFFFFD23F,
    cyan = 0xFF40D0E0,
    pink = 0xFFFF77A8,
    purple = 0xFF8E3FC0,
    lime = 0xFF8CC63F,
    ochre = 0xFFC8962A,
    white = 0xFFFFFFFF;

Editor paintedEditor() {
  final c = demoComic();
  final e = Editor(c)..setPainting(true);
  final page = c.pages[0];
  final geo = pageGeometry(page.layout, c.width, c.height, c.gutter);

  void go(int pi, PaintTool t, int col, int col2, List<(double, double)> f) {
    final r = geo.panels[pi];
    final pts = [
      for (final (x, y) in f) ((x * r.w).round(), (y * r.h).round()),
    ];
    e.setPaintTool(t);
    e.setPaint(() {
      e.paintColor = col;
      e.paintColor2 = col2;
    });
    e.paintStart(pi, pts.first.$1, pts.first.$2);
    for (final p in pts.skip(1)) {
      e.paintMove(p.$1, p.$2);
    }
    e.paintEnd();
  }

  // Panel 0: confetti, a pink wash, a black brush with two echoes, drips,
  // a C spiral and X, puffy loops along the bottom.
  e.setPaint(() {
    e.art
      ..reset()
      ..splatMix = true
      ..mixColors = [cyan, pink, purple, lime]
      ..splatSize = 14
      ..splatSpecks = 0.9;
  });
  for (final (x, y) in [(0.12, 0.2), (0.85, 0.15), (0.9, 0.7), (0.1, 0.78)]) {
    go(0, PaintTool.splatter, ink, red, [(x, y)]);
  }
  e.setPaint(() {
    e.art
      ..areaSize = 22
      ..washBlooms = 0.8
      ..washRough = 0.6;
  });
  go(0, PaintTool.wash, pink, ink, [(0.3, 0.45), (0.5, 0.5), (0.7, 0.45)]);
  e.setPaint(() {
    e.art
      ..width = 6
      ..echo = true
      ..echoDx = 3
      ..echoDy = 3
      ..echo2 = true
      ..echo2Dx = 6
      ..echo2Dy = 6
      ..echoColor2 = red;
  });
  go(0, PaintTool.brush, ink, yellow, [
    (0.2, 0.3),
    (0.25, 0.7),
    (0.5, 0.78),
    (0.75, 0.7),
    (0.8, 0.3),
  ]);
  e.setPaint(() {
    e.art
      ..echo = false
      ..dripCount = 3
      ..dripLength = 14
      ..dripThick = 3;
  });
  go(0, PaintTool.drips, ink, red, [(0.3, 0.8), (0.7, 0.8)]);
  e.setPaint(() {
    e.art
      ..echo = true
      ..echo2 = false
      ..stampScale = 2
      ..stamp = DoodleKind.cSpiral;
  });
  go(0, PaintTool.stamp, ink, yellow, [(0.36, 0.44)]);
  e.setPaint(() => e.art.stamp = DoodleKind.xMark);
  go(0, PaintTool.stamp, ink, yellow, [(0.64, 0.44)]);
  e.setPaint(() {
    e.art
      ..puffyLoop = 5
      ..puffyTube = 3
      ..puffyShine = 1;
  });
  go(0, PaintTool.puffy, cyan, ink, [(0.05, 0.92), (0.4, 0.92), (0.95, 0.92)]);

  // Panel 1: white and black splats, a knife slab with scribble shading.
  e.setPaint(() => e.art.splatMix = false);
  go(1, PaintTool.splatter, white, ink, [(0.3, 0.4)]);
  e.setPaint(() => e.art.splatSize = 22);
  go(1, PaintTool.splatter, ink, white, [(0.7, 0.6)]);
  e.setPaint(() {
    e.art
      ..knifeWidth = 11
      ..knifeStreaks = 0.6
      ..knifeRagged = 0.5;
  });
  go(1, PaintTool.knife, ochre, ink, [(0.1, 0.2), (0.9, 0.22)]);
  e.setPaint(() {
    e.art
      ..areaSize = 10
      ..scribbleDensity = 0.7
      ..onFilled = true;
  });
  go(1, PaintTool.scribble, ink, red, [(0.15, 0.2), (0.85, 0.22)]);

  // Panel 2: a slab and a puffy squiggle.
  go(2, PaintTool.knife, ink, red, [(0.1, 0.4), (0.9, 0.5)]);
  go(2, PaintTool.puffy, cyan, ink, [(0.1, 0.8), (0.5, 0.8), (0.9, 0.8)]);
  e.setPaintTool(PaintTool.splatter);
  e.setPaint(() {
    e.art
      ..splatMix = true
      ..echo = true
      ..echo2 = true;
  });
  e.select(const Selection(SelKind.panel, panel: 0));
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
      final dir = Directory.systemTemp.createTempSync('comic_brush2_shot');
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
      await tester.tap(find.byTooltip(InspectorTab.paint.label));
      await _settle(tester);
      for (final t in [
        PaintTool.splatter,
        PaintTool.wash,
        PaintTool.knife,
        PaintTool.puffy,
        PaintTool.brush,
      ]) {
        editor.setPaintTool(t);
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: t.name);
        await _save(tester, '${name}_${t.name}');
      }
    });
  }
}
