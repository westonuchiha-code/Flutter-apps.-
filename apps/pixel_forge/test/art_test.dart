import 'package:app_shell/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixel_forge/main.dart';
import 'package:pixel_forge/src/editor.dart';
import 'package:pixel_forge/src/ui/home.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'dart:io';

const black = 0xFF000000, pink = 0xFFFF77A8, red = 0xFFFF0000;

Editor make([int w = 48, int h = 32]) => Editor(sprite: Sprite.blank(w, h))
  ..setPrimary(black)
  ..setBrushSecondary(pink);

extension on Editor {
  void setBrushSecondary(int c) => secondary = c;
}

void drag(Editor e, List<(int, int)> pts) {
  e.strokeStart(pts.first.$1, pts.first.$2);
  for (final p in pts.skip(1)) {
    e.strokeMove(p.$1, p.$2);
  }
  e.strokeEnd();
}

int painted(Editor e) => e.cel.where((v) => v != 0).length;

void main() {
  const line = [(4, 16), (14, 8), (26, 20), (42, 10)];

  for (final t in [
    Tool.brush,
    Tool.hatch,
    Tool.crayon,
    Tool.splatter,
    Tool.drips,
    Tool.wash,
    Tool.scribble,
    Tool.knife,
    Tool.puffy,
  ]) {
    test('${t.label}: draws, is one undo step, and redo restores it', () {
      final e = make()..setTool(t);
      e.art.areaSize = 8;
      drag(e, line);
      final n = painted(e);
      expect(n, greaterThan(20));
      final snapshot = List.of(e.cel);
      e.undo();
      expect(painted(e), 0);
      e.redo();
      expect(e.cel, snapshot);
      expect(e.canUndo, isTrue);
    });
  }

  test('a drag previews live and the same stroke re-renders identically', () {
    final a = make()..setTool(Tool.brush);
    final b = make()..setTool(Tool.brush);
    drag(a, line);
    // Same points through more events: the live stroke is re-rendered from
    // the start, so the result depends only on the path.
    b.strokeStart(4, 16);
    b.strokeMove(4, 16);
    for (final p in line.skip(1)) {
      b.strokeMove(p.$1, p.$2);
    }
    b.strokeEnd();
    expect(b.cel, a.cel);
  });

  test('each stroke gets its own seed', () {
    final e = make()..setTool(Tool.crayon);
    drag(e, [(4, 8), (40, 8)]);
    final first = List.of(e.cel);
    e.undo();
    drag(e, [(4, 8), (40, 8)]);
    expect(e.cel, isNot(first));
  });

  test('brush echo uses the second colour and sits underneath', () {
    final e = make()
      ..setTool(Tool.brush)
      ..setArt((a) {
        a.echo = true;
        a.echoDx = 4;
        a.echoDy = 3;
        a.dry = 0;
      });
    drag(e, [(6, 8), (36, 8)]);
    expect(e.cel.where((v) => v == pink).length, greaterThan(0));
    expect(e.cel.where((v) => v == black).length, greaterThan(0));
    expect(e.cel.toSet().difference({0, black, pink}), isEmpty);
  });

  test('tools stay inside the selection and on the current layer', () {
    final e = make()
      ..setTool(Tool.select)
      ..strokeStart(10, 5)
      ..strokeMove(30, 25);
    e.strokeEnd();
    expect(e.selection, isNotNull);
    final sel = e.selection!;
    e
      ..addLayer()
      ..setTool(Tool.brush);
    final top = e.layer;
    drag(e, [(0, 15), (47, 15)]);
    for (var y = 0; y < 32; y++) {
      for (var x = 0; x < 48; x++) {
        if (e.cel[y * 48 + x] != 0) {
          expect(sel.contains(x, y), isTrue, reason: '$x,$y');
        }
      }
    }
    expect(e.sprite.cel(e.frame, 0).every((v) => v == 0), isTrue);
    expect(top, 1);
    e.setTool(Tool.hatch);
    e.fillSelectionWith(Tool.hatch);
    expect(painted(e), greaterThan(40));
    e.undo();
  });

  test('hatch, crayon, wash and scribble "fill selection": one undo step', () {
    for (final t in [Tool.hatch, Tool.crayon, Tool.wash, Tool.scribble]) {
      final e = make()
        ..setTool(Tool.select)
        ..strokeStart(2, 2)
        ..strokeMove(20, 20);
      e.strokeEnd();
      e.setTool(t);
      e.fillSelectionWith(t);
      expect(painted(e), greaterThan(10));
      e.undo();
      expect(painted(e), 0);
    }
  });

  test('mirror drawing mirrors art strokes', () {
    final e = make()
      ..setTool(Tool.brush)
      ..toggleMirrorX();
    e.art.dry = 0;
    drag(e, [(4, 10), (14, 10)]);
    for (var y = 0; y < 32; y++) {
      for (var x = 0; x < 48; x++) {
        expect(e.cel[y * 48 + x] != 0, e.cel[y * 48 + 47 - x] != 0);
      }
    }
  });

  test('stamps place on tap, follow a drag, and turn', () {
    final e = make()..setTool(Tool.stamp);
    e.art
      ..stamp = DoodleKind.crown
      ..stampScale = 2
      ..stampTurn = 1;
    e.strokeStart(10, 10);
    e.strokeMove(30, 20); // dragging moves the stamp: nothing is left behind
    e.strokeEnd();
    var left = 48, right = 0;
    for (var i = 0; i < e.cel.length; i++) {
      if (e.cel[i] != 0) {
        left = left < i % 48 ? left : i % 48;
        right = right > i % 48 ? right : i % 48;
      }
    }
    expect(left, greaterThan(18));
    expect(right, lessThan(42));
    e.undo();
    expect(painted(e), 0);
    e.art.stampTurn = 4; // random turn per stamp
    for (var i = 0; i < 4; i++) {
      e.strokeStart(10 + i * 8, 14);
      e.strokeEnd();
    }
    expect(painted(e), greaterThan(60));
  });

  test('echo tool copies a line beside itself, under the art', () {
    final e = make();
    e.art
      ..echoDx = 3
      ..echoDy = 2
      ..width = 3
      ..dry = 0;
    e.setTool(Tool.brush);
    drag(e, [(4, 8), (30, 8)]);
    final before = painted(e);
    e.setTool(Tool.echo);
    e.strokeStart(10, 8); // tap the line
    e.strokeEnd();
    expect(painted(e), greaterThan(before));
    expect(e.cel.where((v) => v == pink).length, greaterThan(20));
    e.undo();
    expect(painted(e), before);
    // Tapping outside the sprite is harmless.
    e.strokeStart(-5, 100);
    e.strokeEnd();
  });

  test('every art tool survives points outside the sprite', () {
    for (final t in Tool.values.where((t) => t.artTool != null)) {
      final e = make()..setTool(t);
      drag(e, [(-10, -10), (20, 10), (100, 80)]);
    }
  });

  testWidgets('settings panel: sliders change the tool, sheet opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(450, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('forge_art');
    addTearDown(() => dir.deleteSync(recursive: true));
    final services = (await tester.runAsync(
      () => ShellServices.create(appConfig, root: dir),
    ))!;
    final e = Editor(sprite: Sprite.blank(32, 32));
    await tester.pumpWidget(
      ShellApp(
        services: services,
        home: (_) => HomePage(editor: e),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Brush (P)'));
    await tester.pump();
    expect(e.tool, Tool.brush);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Wobble'), findsOneWidget);
    await tester.drag(find.byType(Slider).first, const Offset(300, 0));
    await tester.pump();
    expect(e.art.width, 24);
    for (final k in Tool.values.where((t) => t.isArt && t != Tool.brush)) {
      e.setTool(k);
      await tester.pump();
      expect(
        find.byType(Slider).evaluate().isNotEmpty ||
            find.byType(ChoiceChip).evaluate().isNotEmpty,
        isTrue,
        reason: k.label,
      );
      expect(tester.takeException(), isNull, reason: k.label);
    }
  });
}
