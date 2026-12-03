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

import 'widget_test.dart' show goToRow;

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
    // A row per group of moves; A opens the group's list.
    final group = moveGroups.firstWhere(
      (g) => g.$2.any((m) => m.id == 'runningMan'),
    );
    await goToRow(t, h, 'moves-${group.$1}');
    h.handlePad(PadButton.south);
    await t.pump();
    final name = moveById('runningMan')!.label;
    final b = find.text(name).last;
    await t.ensureVisible(b);
    await t.pump();
    expect(
      t
          .getSize(find.ancestor(of: b, matching: find.byType(InkWell)).first)
          .height,
      greaterThanOrEqualTo(48),
    );
    await t.tap(b);
    await t.pump();
    expect(onStage(), 'runningMan');
    expect(h.nav.layer, isNull);
    // The counted row steps through its group (left and right on a pad).
    final at = group.$2.indexWhere((m) => m.id == 'runningMan');
    expect(find.text('${at + 1}/${group.$2.length}'), findsOneWidget);
    h.handlePad(PadButton.right);
    await t.pump();
    expect(onStage(), isNot('runningMan'));
    final now = onStage();
    // In the list the cursor plays each; B goes back to the one on.
    h.handlePad(PadButton.south);
    h.handlePad(PadButton.left);
    await t.pump();
    expect(onStage(), 'runningMan');
    h.handlePad(PadButton.east);
    await t.pump();
    expect(onStage(), now);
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
    await _pumpCreator(t, cat: cat, sub: 1, size: const Size(1280, 800));
    final h = t.state<CreatorHomeState>(find.byType(CreatorHome));
    expect(stagePlay.posing, isTrue);
    // A opens the poses: a picture of the character in each.
    h.handlePad(PadButton.south);
    await t.pump();
    expect(find.byType(PoseThumb), findsNWidgets(portraitPoses.length));
    // The cursor tries one on the stage; B goes back.
    h.handlePad(PadButton.right);
    await t.pump();
    expect(stagePlay.held?.id, portraitPoses.first.id);
    expect(stagePlay.portrait, isNull);
    h.handlePad(PadButton.east);
    await t.pump();
    expect(stagePlay.held, isNull);
    h.handlePad(PadButton.south);
    await t.pump();
    final cheer = find.text('Cheer');
    await t.ensureVisible(cheer);
    await t.pump();
    await t.tap(cheer);
    await t.pump();
    expect(stagePlay.portrait?.move, 'cheer');
    // While the page is open the stage holds the pose still.
    expect(stagePlay.held?.id, 'cheer');
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    // Left and right step through the poses on the spot.
    h.handlePad(PadButton.left);
    await t.pump();
    expect(stagePlay.portrait?.id, isNot('cheer'));
    stagePlay.pose = null;
    await t.pump();
    // Leaving the page lets the move go on.
    stagePlay.pose = 'kick';
    h.goSub(0);
    await t.pump();
    expect(stagePlay.portrait?.id, 'kick');
    expect(stagePlay.held, isNull);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
  });

  testWidgets('the Pose page keeps holding its pose after the character is '
      'built again', (t) async {
    final moves = categories.indexWhere((c) => c.id == 'moves');
    await _pumpCreator(t, cat: moves, sub: 1);
    final home = t.state<CreatorHomeState>(find.byType(CreatorHome));
    final stage = t.state<CharacterStageState>(find.byType(CharacterStage));
    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await t.runAsync(() async {
          stage.flushRebuild();
          await Future<void>.delayed(const Duration(milliseconds: 5));
        });
        await t.pump(const Duration(milliseconds: 30));
      }
    }

    String arm() => stage.character!.joints['upperArmR']!.rotation.storage
        .map((v) => v.toStringAsFixed(3))
        .join(',');
    await settle();
    final rest = arm();
    // A pose with a raised arm, picked on the page.
    stagePlay.pose = 'point';
    await t.pump();
    await settle();
    final posed = arm();
    expect(posed, isNot(rest));
    // Something else changes: a new character is built, still posed.
    final d = home.ctl.design;
    home.ctl.set(d.copyWith(hair: d.hair == 'bob' ? 'spikes' : 'bob'));
    await settle();
    expect(arm(), posed, reason: 'the pose is held on the new build');
    expect(t.takeException(), isNull);
  });
}
