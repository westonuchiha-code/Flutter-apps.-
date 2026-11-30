// Screenshots of the second round of brush-art tools (splatter, drips,
// watercolour wash, ink scribble, palette knife, puffy paint, multi-echo):
// the 96x96 piece from brush2_piece.dart on a desktop window, the Retroid
// Pocket Classic (450x390 dp) and a phone, plus each tool's settings.
//
//   flutter test tool/brush2_shot_test.dart --dart-define=OUT=<folder>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixel_forge/main.dart';
import 'package:pixel_forge/src/editor.dart';
import 'package:pixel_forge/src/ui/home.dart';

import 'brush2_piece.dart';

Future<ShellServices> _services(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('forge_art_shot');
  return (await tester.runAsync(() async {
    for (final (fam, files) in [
      (
        'Roboto',
        [
          'Regular',
          'Medium',
          'SemiBold',
        ].map((w) => '/usr/share/fonts/opentype/inter/Inter-$w.otf'),
      ),
      (
        'MaterialIcons',
        [
          '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ],
      ),
    ]) {
      final l = FontLoader(fam);
      for (final f in files) {
        l.addFont(
          Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
        );
      }
      await l.load();
    }
    final s = await ShellServices.create(appConfig, root: dir);
    s.settings.set(themeModeSetting, 'dark');
    return s;
  }))!;
}

void main() {
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  for (final (name, size, dpr) in [
    ('b2_desktop', const Size(1920, 1080), 1.0),
    ('b2_retroid', const Size(1240, 1080), 2.75),
    ('b2_phone', const Size(1170, 2532), 3.0),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final services = await _services(tester);
      final e = brush2Piece();
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('s'),
          child: ShellApp(
            services: services,
            home: (_) => HomePage(editor: e),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      Future<void> shot(String n) async {
        final b = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('s')),
        );
        await tester.runAsync(() async {
          final img = await b.toImage(pixelRatio: 1);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$out/$n.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      await settle();
      final wide = size.width / dpr >= 900;
      e.setArt((a) {
        a.splatMix = true;
        a.mixColors = [teal, pinkW, purple, lime];
        a.echo = true;
        a.echo2 = true;
        a.echoColor2 = red;
      });
      for (final t in [
        Tool.splatter,
        Tool.drips,
        Tool.wash,
        Tool.scribble,
        Tool.knife,
        Tool.puffy,
        Tool.brush,
        Tool.stamp,
      ]) {
        e.setTool(t);
        await settle();
        if (wide) {
          await shot('${name}_${t.name}');
        } else {
          await tester.tap(find.byIcon(Icons.tune));
          await settle();
          await shot('${name}_${t.name}_settings');
          Navigator.of(tester.element(find.byType(HomePage))).pop();
          await settle();
          if (t == Tool.splatter) await shot('${name}_piece');
        }
        expect(tester.takeException(), isNull, reason: t.name);
      }
    });
  }
}
