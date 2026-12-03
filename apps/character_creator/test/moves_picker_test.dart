import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/moves/moves.dart';
import 'package:character_creator/src/moves_picker.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/stage.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  tearDown(() {
    stagePlay
      ..move = StagePlay.rest
      ..pose = null;
  });

  test('every move and dance step is on the Moves page, once', () {
    final shown = [for (final g in moveGroups) ...g.$2];
    expect({for (final m in shown) m.id}.length, shown.length);
    expect(
      {for (final m in shown) m.id},
      {for (final m in movesFor('human')) m.id},
    );
    for (final g in moveGroups) {
      expect(g.$2, isNotEmpty, reason: g.$1);
    }
  });

  test('portrait poses are moments of real moves', () {
    expect({for (final p in portraitPoses) p.id}.length, portraitPoses.length);
    for (final p in portraitPoses) {
      final m = moveById(p.move);
      expect(m, isNotNull, reason: p.id);
      expect(p.at, inInclusiveRange(0, m!.duration), reason: p.id);
    }
    stagePlay.pose = 'nothing';
    expect(stagePlay.pose, isNull);
    stagePlay.move = 'nothing';
    expect(stagePlay.move, StagePlay.rest);
  });

  testWidgets('a move is picked by touch or the pad and plays on the stage', (
    t,
  ) async {
    final cat = categories.indexWhere((c) => c.id == 'moves');
    await _pumpCreator(t, cat: cat, size: const Size(1280, 4000));
    final h = t.state<CreatorHomeState>(find.byType(CreatorHome));
    String onStage() =>
        t.widget<CharacterStage>(find.byType(CharacterStage)).move;
    expect(onStage(), StagePlay.rest);
    final b = find.byKey(const ValueKey('move-runningMan'));
    expect(t.getSize(b).height, greaterThanOrEqualTo(48));
    await t.tap(b);
    await t.pump();
    expect(onStage(), 'runningMan');
    // The counted row steps through them all (left and right on a pad).
    final all = [for (final g in moveGroups) ...g.$2];
    final at = all.indexWhere((m) => m.id == 'runningMan');
    expect(find.text('${at + 1}/${all.length}'), findsOneWidget);
    // A pad: down onto the page, A picks what the cursor is on.
    h.handlePad(PadButton.down);
    await t.pump();
    h.handlePad(PadButton.down);
    await t.pump();
    h.handlePad(PadButton.south);
    await t.pump();
    expect(onStage(), isNot('runningMan'));
    // A portrait in a pose: the picture is taken, and the move goes on.
    final stage = t.state<CharacterStageState>(find.byType(CharacterStage));
    for (
      var i = 0;
      i < 40 && find.text('LOADING…').evaluate().isNotEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('LOADING…'), findsNothing);
    final plain = await t.runAsync(() async {
      final i = await stage.snapshot(const Size(96, 96));
      return (await i.toByteData())!.buffer.asUint8List();
    });
    final posed = await t.runAsync(() async {
      final i = await stage.snapshot(
        const Size(96, 96),
        pose: portraitPoseById('cheer'),
      );
      return (await i.toByteData())!.buffer.asUint8List();
    });
    expect(posed, isNot(plain));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
    // A few frames of every kind of move, the ones that end too.
    for (final id in ['bow', 'sit', 'wop', 'idleLong']) {
      stagePlay.move = id;
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(onStage(), id);
      expect(t.takeException(), isNull, reason: id);
    }
  });

  testWidgets('the Pose page picks the portrait pose', (t) async {
    final cat = categories.indexWhere((c) => c.id == 'moves');
    for (final size in const [Size(451, 393), Size(390, 844)]) {
      await _pumpCreator(t, cat: cat, sub: 1, size: size);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
    await _pumpCreator(t, cat: cat, sub: 1, size: const Size(1280, 3000));
    for (final p in portraitPoses) {
      expect(find.byKey(ValueKey('pose-${p.id}')), findsOneWidget);
    }
    await t.tap(find.byKey(const ValueKey('pose-cheer')));
    await t.pump();
    expect(stagePlay.portrait?.move, 'cheer');
    // While the page is open the stage holds the pose still.
    expect(stagePlay.held?.id, 'cheer');
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    await t.tap(find.byKey(const ValueKey('pose-stage')));
    await t.pump();
    expect(stagePlay.portrait, isNull);
    // Leaving the page lets the move go on.
    stagePlay.pose = 'kick';
    t.state<CreatorHomeState>(find.byType(CreatorHome)).goSub(0);
    await t.pump();
    expect(stagePlay.portrait?.id, 'kick');
    expect(stagePlay.held, isNull);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
  });
}
