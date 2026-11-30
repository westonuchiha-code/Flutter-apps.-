// Brush-art screenshots (layout check): a little face in the style of the
// owner's paintings, made only with the new tools, on a desktop window, the
// Retroid Pocket Classic (450x390 dp) and a phone, plus the settings panel.
//
//   flutter test tool/art_shot_test.dart --dart-define=OUT=<folder>
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixel_forge/main.dart';
import 'package:pixel_forge/src/editor.dart';
import 'package:pixel_forge/src/ui/home.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

final ink = px.rgb(0x14110F),
    navy = px.rgb(0x1C2A6B),
    cobalt = px.rgb(0x1F4FB5),
    sky = px.rgb(0x4FA3D8),
    skyL = px.rgb(0xA9D8F0),
    teal = px.rgb(0x1E9A8A),
    lime = px.rgb(0x8CC63F),
    sun = px.rgb(0xF5C518),
    orange = px.rgb(0xF08A20),
    pink = px.rgb(0xF0508C),
    pinkL = px.rgb(0xF79AB8),
    paper = px.rgb(0xF2D4AC),
    paperD = px.rgb(0xE3BC8C),
    cream = px.rgb(0xFFF3DC),
    brown = px.rgb(0x8A6A4A),
    purple = px.rgb(0x7A2F86);

/// A face in the owner's style, made with the brush-art tools.
Editor artSample() {
  final e = Editor(sprite: px.Sprite.blank(96, 96))
    ..name = 'Brush face'
    ..setPalette(
      px.Palette('Brush paintings', [
        ink, navy, cobalt, sky, skyL, teal, lime, sun, //
        orange, pink, pinkL, paper, paperD, cream, brown, purple,
      ]),
    );
  // Coordinates below are on a 64 grid; the canvas is 96.
  int k(num v) => (v * 1.5).round();
  void pen(int c, [int? second]) {
    e.setPrimary(c);
    if (second != null) e.secondary = second;
  }

  void drag(List<(int, int)> pts) {
    e.strokeStart(k(pts.first.$1), k(pts.first.$2));
    for (final p in pts.skip(1)) {
      e.strokeMove(k(p.$1), k(p.$2));
    }
    e.strokeEnd();
  }

  void tap(int x, int y) => drag([(x, y)]);

  List<(int, int)> ring(double cx, double cy, double rx, double ry, int n) => [
    for (var i = 0; i <= n; i++)
      (
        (cx + math.cos(i / n * math.pi * 2 - 1.2) * rx).round(),
        (cy + math.sin(i / n * math.pi * 2 - 1.2) * ry).round(),
      ),
  ];

  // Paper, sky corner and crayon rubbing.
  e.setTool(Tool.fill);
  pen(paper);
  e.strokeStart(1, 1);
  e.strokeEnd();
  e
    ..setTool(Tool.crayon)
    ..setArt((a) {
      a.areaSize = 16;
      a.crayonDensity = 0.55;
      a.crayonGrain = 0.8;
    });
  pen(paperD);
  drag([(2, 56), (30, 60), (62, 54)]);
  drag([(40, 40), (62, 30)]);
  pen(skyL);
  drag([(2, 4), (14, 12), (6, 22)]);
  e
    ..setTool(Tool.hatch)
    ..setArt((a) {
      a.hatchAngle = 60;
      a.hatchDensity = 0.6;
      a.hatchRough = 0.7;
      a.areaSize = 10;
    });
  pen(sky);
  drag([(3, 6), (12, 14), (5, 24)]);
  pen(teal);
  drag([(52, 6), (60, 14), (54, 26)]);

  // Doodles around the edges.
  e.setTool(Tool.stamp);
  void doodle(
    px.DoodleKind kind,
    int x,
    int y,
    int c,
    int echo, {
    int scale = 2,
    int turn = 0,
    bool withEcho = true,
  }) {
    pen(c, echo);
    e.setArt((a) {
      a.stamp = kind;
      a.stampScale = scale;
      a.stampTurn = turn;
      a.echo = withEcho;
      a.echoDx = 2;
      a.echoDy = 1;
      a.stampLoose = 0.6;
    });
    tap(x, y);
  }

  doodle(px.DoodleKind.star, 8, 37, ink, pink);
  doodle(px.DoodleKind.circledX, 55, 49, ink, orange);
  doodle(px.DoodleKind.triangle, 56, 6, ink, sun, turn: 4);
  doodle(px.DoodleKind.squiggle, 13, 59, cobalt, pinkL);
  doodle(px.DoodleKind.loopChain, 47, 60, purple, sun);
  doodle(px.DoodleKind.dots, 6, 50, ink, pink, withEcho: false);
  doodle(px.DoodleKind.dashes, 58, 23, ink, skyL, turn: 1);
  doodle(px.DoodleKind.zigzag, 8, 28, orange, ink, turn: 4);
  doodle(px.DoodleKind.star, 56, 36, pink, ink, scale: 2, turn: 2);

  // The face: flat colour first, then texture, then the thick outline.
  e.setTool(Tool.ellipse);
  if (!e.shapeFilled) e.toggleFilled();
  pen(px.rgb(0xFFD2A8));
  e.strokeStart(k(15), k(15));
  e.strokeMove(k(48), k(54));
  e.strokeEnd();
  e
    ..setTool(Tool.crayon)
    ..setArt((a) {
      a.areaSize = 9;
      a.crayonDensity = 0.7;
      a.crayonGrain = 0.6;
      a.onFilled = true;
    });
  pen(pinkL);
  drag([(20, 38), (24, 40)]);
  drag([(40, 38), (44, 40)]);
  pen(px.rgb(0xFFB27F));
  drag([(26, 51), (38, 52)]);

  // Hair: brushed in purple, then dry-brush hatched in orange.
  final hair = [
    (14, 30),
    (13, 20),
    (19, 12),
    (32, 9),
    (45, 12),
    (50, 20),
    (49, 30),
  ];
  e
    ..setTool(Tool.brush)
    ..setArt((a) {
      a.width = 12;
      a.wobble = 0.6;
      a.dry = 0.45;
      a.taper = 0.7;
      a.echo = false;
    });
  pen(purple);
  drag(hair);
  e
    ..setTool(Tool.hatch)
    ..setArt((a) {
      a.hatchAngle = 100;
      a.hatchDensity = 0.8;
      a.hatchRough = 0.7;
      a.hatchThick = 2;
      a.areaSize = 9;
      a.onFilled = true;
    });
  pen(orange);
  drag(hair);

  // Outline with an echo line beside it.
  e
    ..setTool(Tool.brush)
    ..setArt((a) {
      a.width = 6;
      a.wobble = 0.7;
      a.dry = 0.35;
      a.taper = 0.5;
      a.echo = true;
      a.echoDx = 4;
      a.echoDy = 3;
    });
  pen(ink, pink);
  drag(ring(32, 34.5, 17, 20.5, 22));

  // Eyes: a circled X and a dot; nose; mouth.
  e.setTool(Tool.stamp);
  pen(ink, cobalt);
  e.setArt((a) {
    a.stamp = px.DoodleKind.circledX;
    a.stampScale = 1;
    a.stampTurn = 0;
    a.echo = true;
    a.echoDx = 2;
    a.echoDy = 1;
  });
  tap(24, 29);
  e
    ..setTool(Tool.brush)
    ..setArt((a) {
      a.width = 7;
      a.echo = false;
      a.wobble = 0.3;
      a.dry = 0.2;
    });
  pen(ink);
  tap(41, 29);
  e.setTool(Tool.stamp);
  pen(orange, ink);
  e.setArt((a) {
    a.stamp = px.DoodleKind.triangle;
    a.stampScale = 1;
    a.stampTurn = 2;
    a.echo = false;
  });
  tap(32, 38);
  e
    ..setTool(Tool.brush)
    ..setArt((a) {
      a.width = 4;
      a.taper = 0.8;
      a.wobble = 0.9;
      a.echo = true;
      a.echoDx = 1;
      a.echoDy = 3;
    });
  pen(pink, ink);
  drag([(24, 45), (28, 47), (32, 45), (36, 47), (40, 45)]);

  // A crown.
  e.setTool(Tool.stamp);
  pen(sun, ink);
  e.setArt((a) {
    a.stamp = px.DoodleKind.crown;
    a.stampScale = 3;
    a.stampTurn = 0;
    a.echo = true;
    a.echoDx = 3;
    a.echoDy = 2;
  });
  tap(32, 6);
  e
    ..art.reset()
    ..setTool(Tool.brush)
    ..setPrimary(ink)
    ..secondary = pink;
  return e;
}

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
    ('art_desktop', const Size(1920, 1080), 1.0),
    ('art_retroid', const Size(1240, 1080), 2.75),
    ('art_phone', const Size(1170, 2532), 3.0),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final services = await _services(tester);
      final e = artSample();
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
      await shot('${name}_brush');
      if (!wide) {
        await tester.tap(find.byIcon(Icons.tune));
        await settle();
        await shot('${name}_brush_settings');
        Navigator.of(tester.element(find.byType(HomePage))).pop();
        await settle();
      }
      for (final t in [Tool.hatch, Tool.crayon, Tool.stamp, Tool.echo]) {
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
        }
      }
    });
  }
}
