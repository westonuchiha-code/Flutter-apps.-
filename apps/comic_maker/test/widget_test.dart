import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:comic_maker/main.dart';
import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/editor.dart';
import 'package:comic_maker/src/fonts.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/ui/page_canvas.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<(Editor, ShellServices)> _pump(
  WidgetTester tester, {
  Editor? editor,
}) async {
  final dir = Directory.systemTemp.createTempSync('comic_maker_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final services = (await tester.runAsync(
    () => ShellServices.create(appConfig, root: dir),
  ))!;
  final e = editor ?? Editor(demoComic());
  await tester.pumpWidget(
    ShellApp(
      services: services,
      home: (_) => HomePage(editor: e, fonts: FontBank()),
    ),
  );
  await tester.pump();
  return (e, services);
}

void main() {
  testWidgets('editor opens on the sample comic', (tester) async {
    await _pump(tester);
    expect(find.text('Sample comic'), findsOneWidget);
    expect(find.byType(PageCanvas), findsOneWidget);
    expect(find.text('Page'), findsOneWidget);
  });

  testWidgets('first run loads the sample page, then the autosave', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('comic_maker_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final services = (await tester.runAsync(() async {
      final s = await ShellServices.create(appConfig, root: dir);
      await s.storage.writeJson(
        'autosave.json',
        Comic(name: 'Saved one').toJson(),
      );
      return s;
    }))!;
    await tester.pumpWidget(
      ShellApp(services: services, home: (_) => const HomePage()),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.text('Saved one'), findsOneWidget);
  });

  testWidgets('tapping a panel and adding a caption; keys undo/redo/delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (e, _) = await _pump(tester);
    // Tap the bottom panel (middle of the canvas, lower part).
    final canvas = tester.getRect(find.byType(PageCanvas));
    await tester.tapAt(
      Offset(canvas.center.dx, canvas.top + canvas.height * 0.75),
    );
    await tester.pump();
    expect(e.selection.panel, 2);
    await tester.tap(find.text('Caption'));
    await tester.pump();
    expect(e.letter?.kind, LetterKind.caption);
    final count = e.page.panels[2].letters.length;
    // Delete key removes it, Ctrl+Z brings it back, Ctrl+Y removes again.
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(e.page.panels[2].letters.length, count - 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(e.page.panels[2].letters.length, count);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(e.page.panels[2].letters.length, count - 1);
  });

  testWidgets('dragging a gutter resizes panels (one undo step)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (e, _) = await _pump(tester);
    final before = e.geometry.panels[0].h;
    // The row gutter sits between the top panels and the bottom one.
    final canvas = tester.getRect(find.byType(PageCanvas));
    final c = e.comic;
    final g = e.geometry.gutters.firstWhere((g) => g.rows);
    final scale = (canvas.height / c.height * 0.97 >= 2)
        ? (canvas.height / c.height * 0.97).floorToDouble()
        : canvas.height / c.height * 0.97;
    final origin = Offset(
      canvas.left + (canvas.width - c.width * scale) / 2,
      canvas.top + (canvas.height - c.height * scale) / 2,
    );
    final at =
        origin +
        Offset(
          (g.rect.x + g.rect.w / 2) * scale,
          (g.rect.y + g.rect.h / 2) * scale,
        );
    await tester.dragFrom(at, Offset(0, 30 * scale));
    await tester.pump();
    expect(e.geometry.panels[0].h, greaterThan(before + 20));
    e.undo();
    expect(e.geometry.panels[0].h, before);
  });

  testWidgets('typing lettering is one undo step', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = Editor(demoComic())
      ..select(const Selection(SelKind.letter, panel: 0, index: 0));
    await _pump(tester, editor: e);
    await tester.enterText(find.byType(TextField), 'New words');
    await tester.pump();
    expect(e.letter!.text, 'New words');
    // Backspace while typing edits the text, not the balloon.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(e.page.panels[0].letters.length, 1);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    e.undo();
    expect(e.letter!.text, 'Speech text goes here');
  });
}
