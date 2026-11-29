// The editor at a desktop (1920×1080), the Retroid Pocket Classic
// (1240×1080 at density 2.75, about 450×390 dp) and a phone (390×844 dp),
// with the sample page made from the built-in art. Saved to build/shots/
// for a look check; fails on any overflow or paint error.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:comic_maker/main.dart';
import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/editor.dart';
import 'package:comic_maker/src/fonts.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/render.dart';
import 'package:comic_maker/src/ui/inspector.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const out = 'build/shots';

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
  for (final (name, size, dpr) in [
    ('desktop', const Size(1920, 1080), 1.0),
    ('retroid', const Size(1240, 1080), 2.75),
    ('phone', const Size(1170, 2532), 3.0),
  ]) {
    testWidgets('shots $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('comic_shot');
      addTearDown(() => dir.deleteSync(recursive: true));
      final fonts = FontBank();
      final services = (await tester.runAsync(() async {
        await loadFonts(ui: true);
        await fonts.warmUp();
        final s = await ShellServices.create(appConfig, root: dir);
        s.settings.set(themeModeSetting, name == 'phone' ? 'light' : 'dark');
        return s;
      }))!;
      final editor = Editor(demoComic());
      // The speech balloon selected: its outline and tail dot show.
      editor.select(const Selection(SelKind.letter, panel: 0, index: 0));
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
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_item');

      // Other inspector tabs.
      for (final t in [
        InspectorTab.page,
        InspectorTab.panel,
        InspectorTab.comic,
      ]) {
        if (t == InspectorTab.panel) {
          editor.select(const Selection(SelKind.panel, panel: 2));
        }
        if (t == InspectorTab.comic) {
          editor.setComic((c) => c.finish = const Finish('gbcam'));
        }
        await tester.tap(find.byTooltip(t.label));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await _save(tester, '${name}_${t.name}');
      }
    });
  }

  test('sample page', () async {
    final fonts = await pixelFontsForTests();
    final c = demoComic();
    final px = renderPage(c, 0, fonts);
    Directory(out).createSync(recursive: true);
    File('$out/sample_page.png')
        .writeAsBytesSync(toPng(px, c.width, c.height, scale: 2));
    c
      ..finish = const Finish('gbcam')
      ..palette = null;
    File('$out/sample_page_gameboy.png').writeAsBytesSync(
      toPng(renderPage(c, 0, fonts), c.width, c.height, scale: 2),
    );
  });
}
