import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show cursorAt, goToRow;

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
  CreatorHomeState home(WidgetTester t) =>
      t.state<CreatorHomeState>(find.byType(CreatorHome));
  final face = categories.indexWhere((c) => c.id == 'face');

  testWidgets('every face row steps both ways, with no errors', (t) async {
    for (var sub = 0; sub < faceSubTabs.length; sub++) {
      await _pumpCreator(t, cat: face, sub: sub, size: const Size(451, 393));
      final h = home(t);
      for (var i = 0; i < 40; i++) {
        h.handlePad(PadButton.right);
        h.handlePad(PadButton.left);
        await t.pump();
        expect(t.takeException(), isNull, reason: '$sub ${cursorAt(h).$2}');
        final before = cursorAt(h);
        h.handlePad(PadButton.down);
        await t.pump();
        if (cursorAt(h) == before) break;
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Position: arrows, the pad and Reset place the eyes', (t) async {
    await _pumpCreator(t, cat: face, sub: 1);
    final h = home(t);
    final rest = h.ctl.design.face;
    await goToRow(t, h, 'place-eyeTilt');

    // Touch: an arrow beside the bar is one small step, 48 dp wide.
    final right = find.byKey(const ValueKey('next:place-eyeTilt'));
    expect(t.getSize(right).width, 48);
    await t.ensureVisible(right);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(right);
    await t.pump();
    expect(
      h.ctl.design.face.eyeTilt,
      closeTo(2 / placeSteps, 1e-9),
      reason: 'one step right',
    );

    // A controller: left nudges it back.
    h.handlePad(PadButton.left);
    await t.pump();
    h.handlePad(PadButton.left);
    await t.pump();
    expect(
      h.ctl.design.face.eyeTilt,
      closeTo(-2 / placeSteps, 1e-9),
      reason: 'two steps left',
    );

    // The ends hold.
    for (var i = 0; i < 60; i++) {
      h.handlePad(PadButton.left);
      await t.pump();
    }
    expect(h.ctl.design.face.eyeTilt, -1);
    expect(cursorAt(h).$2, 'place-eyeTilt');

    final reset = find.byKey(const ValueKey('reset-eyes'));
    await t.ensureVisible(reset);
    await t.pump();
    await t.tap(reset);
    await t.pump();
    expect(h.ctl.design.face.eyeTilt, 0);
    expect(h.ctl.design.face.eyeY, const FaceDesign().eyeY);
    expect(h.ctl.design.face.eyes, rest.eyes);
  });

  testWidgets('a piercing is put on, given a material, and taken off', (
    t,
  ) async {
    await _pumpCreator(t, cat: face, sub: 2);
    final h = home(t);
    final plain = h.ctl.design.face.browStyle;
    await goToRow(t, h, 'piercing-browStyle');
    h.handlePad(PadButton.right);
    await t.pump();
    expect(browPiercing(h.ctl.design.face.browStyle), isNotNull);
    // The jewel's row comes in under it.
    await goToRow(t, h, 'jewel-browJewel');
    for (var i = 0; i < JewelMaterial.values.length; i++) {
      if (h.ctl.design.face.browJewel?.material == JewelMaterial.gold) break;
      h.handlePad(PadButton.right);
      await t.pump();
    }
    expect(h.ctl.design.face.browJewel?.material, JewelMaterial.gold);
    await goToRow(t, h, 'piercing-browStyle');
    h.handlePad(PadButton.left);
    await t.pump();
    expect(browPiercing(h.ctl.design.face.browStyle), isNull);
    expect(h.ctl.design.face.browStyle, plain);
  });

  testWidgets('a whole face is one pick, and keeps the colours', (t) async {
    await _pumpCreator(t, cat: face);
    final h = home(t);
    final before = h.ctl.design;
    expect(cursorAt(h).$2, 'Whole face');
    h.handlePad(PadButton.south);
    await t.pump();
    final f = find.text('Sharp').first;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pump();
    expect(h.ctl.design.face.eyeTilt, 0.6);
    expect(h.ctl.design.colors, before.colors);
    expect(h.ctl.design.face.marks, before.face.marks);
    expect(h.nav.layer, isNull);
  });
}
