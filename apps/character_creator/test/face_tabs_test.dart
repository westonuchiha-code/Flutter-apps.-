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

  Future<void> tapKey(WidgetTester t, String key) async {
    final f = find.byKey(ValueKey(key));
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pump();
  }

  testWidgets('every face page has its sections, with no errors', (t) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    for (var sub = 0; sub < faceSubTabs.length; sub++) {
      await _pumpCreator(t, cat: face, sub: sub, size: const Size(451, 393));
      for (final s in FaceSection.values) {
        final f = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.endsWith('-${s.name}') &&
              (w.key! as ValueKey<String>).value.startsWith('face-'),
        );
        if (f.evaluate().isEmpty) continue;
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await t.pump();
        expect(t.takeException(), isNull, reason: '$sub ${s.name}');
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Position: arrows, the pad and Reset place the eyes', (t) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    await _pumpCreator(t, cat: face, sub: 1);
    await tapKey(t, 'face-eyes-position');
    final h = home(t);
    final rest = h.ctl.design.face;

    // Touch: an arrow beside the slider is one small step, 48 dp wide.
    final row = find.byKey(const ValueKey('place-eyeTilt'));
    final right = find.descendant(
      of: row,
      matching: find.byIcon(Icons.chevron_right),
    );
    expect(
      t
          .getSize(
            find.ancestor(of: right, matching: find.byType(InkWell)).first,
          )
          .width,
      48,
    );
    await t.tap(right);
    await t.pump();
    expect(
      h.ctl.design.face.eyeTilt,
      closeTo(2 / PlaceRow.steps, 1e-9),
      reason: 'one step right',
    );

    // A controller: the cursor on the row, left nudges it back.
    final slider = t.widget<Slider>(
      find.descendant(of: row, matching: find.byType(Slider)),
    );
    slider.focusNode!.requestFocus();
    await t.pump();
    h.handlePad(PadButton.left);
    await t.pump();
    h.handlePad(PadButton.left);
    await t.pump();
    expect(
      h.ctl.design.face.eyeTilt,
      closeTo(-2 / PlaceRow.steps, 1e-9),
      reason: 'two steps left',
    );

    // The ends hold.
    for (var i = 0; i < 60; i++) {
      h.handlePad(PadButton.left);
      await t.pump();
    }
    expect(h.ctl.design.face.eyeTilt, -1);

    await tapKey(t, 'reset-eyes');
    expect(h.ctl.design.face.eyeTilt, 0);
    expect(h.ctl.design.face.eyeY, const FaceDesign().eyeY);
    expect(h.ctl.design.face.eyes, rest.eyes);
  });

  testWidgets('a piercing is put on, given a material, and taken off', (
    t,
  ) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    await _pumpCreator(t, cat: face, sub: 2, size: const Size(1280, 2400));
    final h = home(t);
    final plain = h.ctl.design.face.browStyle;
    Future<void> tapText(String s) async {
      final f = find.text(s).first;
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await t.pump();
    }

    // (The page remembers its section while the app runs.)
    await tapKey(t, 'face-brows-type');
    await tapText('Brow ring');
    expect(browPiercing(h.ctl.design.face.browStyle), 'browRing');
    await tapText(JewelMaterial.gold.label);
    expect(h.ctl.design.face.browJewel?.material, JewelMaterial.gold);
    await tapText('None');
    expect(browPiercing(h.ctl.design.face.browStyle), isNull);
    expect(h.ctl.design.face.browStyle, plain);
  });

  testWidgets('a whole face is one tap, and keeps the colours', (t) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    await _pumpCreator(t, cat: face);
    final h = home(t);
    final before = h.ctl.design;
    final f = find.text('Sharp').first;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pump();
    expect(h.ctl.design.face.eyeTilt, 0.6);
    expect(h.ctl.design.colors, before.colors);
    expect(h.ctl.design.face.marks, before.face.marks);
  });
}
