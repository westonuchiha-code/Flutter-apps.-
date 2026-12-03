import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pad_input/pad_input.dart';

Future<void> _pumpCreator(
  WidgetTester tester, {
  int cat = 0,
  int sub = 0,
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('creator_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final services = (await tester.runAsync(
    () => ShellServices.create(appConfig, root: dir),
  ))!;
  final factory = ModelFactory(inline: true);
  await tester.pumpWidget(
    ShellApp(
      services: services,
      home: (_) => CreatorApp(
        factory: factory,
        thumbs: ThumbCache(factory, enabled: false),
        home: CreatorHome(
          sfx: Sfx(enabled: false),
          library: CharacterLibrary(services.storage)..loaded = true,
          startCategory: cat,
          startSub: sub,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  for (final (ci, c) in categories.indexed) {
    for (final (si, s) in c.subs.indexed) {
      testWidgets('${c.label} › ${s.label} builds', (tester) async {
        await _pumpCreator(tester, cat: ci, sub: si);
        expect(tester.takeException(), isNull);
        expect(find.text(s.label.toUpperCase()), findsWidgets);
      });
    }
  }

  for (final (name, size) in [
    ('Retroid', const Size(451, 393)),
    ('phone', const Size(390, 844)),
  ]) {
    testWidgets('lays out on a $name screen', (tester) async {
      await _pumpCreator(tester, cat: 2, size: size);
      expect(tester.takeException(), isNull);
      expect(find.text('EYES'), findsWidgets);
    });
  }

  testWidgets('bumpers and keys switch categories; undo works', (tester) async {
    await _pumpCreator(tester, cat: 1);
    expect(find.text('TYPE'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.text('EYES'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
    await tester.pump();
    expect(find.text('TYPE'), findsOneWidget);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final before = home.ctl.design.toJson().toString();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(home.ctl.canUndo, isTrue);
    home.ctl.undo();
    await tester.pump();
    expect(home.ctl.design.toJson().toString(), before);
  });

  testWidgets('a controller previews an option, then wears it', (tester) async {
    await _pumpCreator(tester, cat: 5);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final top = home.ctl.design.top;
    home.handlePad(PadButton.down);
    await tester.pump();
    expect(home.ctl.preview, isNotNull);
    expect(home.ctl.design.top, top);
    home.handlePad(PadButton.south);
    await tester.pump();
    expect(home.ctl.design.top, isNot(top));
    // (Round the end of the bar and back to the start.)
    for (var i = 5; i < categories.length; i++) {
      home.handlePad(PadButton.r1);
      await tester.pump();
    }
    expect(find.text('ORIGINS'), findsOneWidget);
  });
}
