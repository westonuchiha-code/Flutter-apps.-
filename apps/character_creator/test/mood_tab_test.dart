import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/mood_preview.dart';
import 'package:character_creator/src/mood_thumbs.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
  test('the preview face talks and blinks over a mood', () {
    final still = FaceState.mood(Mood.joy, 0.5);
    expect(moodFaceAt(Mood.joy, 0.5, 1).key, still.key);
    // Talking: the mouth runs through the lip-sync shapes, the rest
    // of the face stays the mood's.
    final keys = {
      for (var t = 1.0; t < 2; t += 1 / 6.5)
        moodFaceAt(Mood.joy, 0.5, t, talking: true).key,
    };
    expect(keys.length, greaterThanOrEqualTo(4));
    final talk = moodFaceAt(Mood.joy, 0.5, 1, talking: true);
    expect(talk.eyeL.open, still.eyeL.open);
    expect(talk.blush, still.blush);
    // Blinking: open eyes shut for a moment, every few seconds.
    final wide = Mood.values.firstWhere(
      (m) =>
          m.face.eyeL.swap == EyeSwap.none &&
          m.face.eyeL.open > 0.6 &&
          m.face.eyeL.happy < 0.5,
    );
    final open = moodFaceAt(wide, 1, 1, blinking: true);
    final shut = moodFaceAt(wide, 1, blinkEvery + 0.05, blinking: true);
    expect(open.eyeL.open, greaterThan(0.25));
    expect(shut.eyeL.open, 0);
    expect(shut.mouth, open.mouth);
    // Every mood, talking and blinking, is a face that can be painted.
    for (final m in Mood.values) {
      for (final t in [0.0, 0.05, 0.3, 1.0]) {
        expect(
          moodFaceAt(m, 1, t, talking: true, blinking: true).key,
          isNotEmpty,
        );
      }
    }
  });

  test('every mood is painted in one background job', () {
    final json = junoDesign.toJson();
    final moods = [Mood.joy.index, Mood.rage.index, Mood.bawling.index];
    final faces = paintMoodFacesJob((json, FacetLook.ps1.index, moods));
    expect(faces.length, 3);
    expect(faces[0], isNot(faces[1]));
    final model = buildModelJob((json, FacetLook.ps1.index));
    expect(faces[2], model.paintState(Mood.bawling.face));
  });

  testWidgets('the Mood page: every mood, strength, talk and blink', (t) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    final sub = categories[face].subs.indexWhere((s) => s.label == 'Mood');
    for (final size in const [Size(1280, 6000), Size(451, 393)]) {
      await _pumpCreator(t, cat: face, sub: sub, size: size);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
    await _pumpCreator(t, cat: face, sub: sub, size: const Size(1280, 6000));
    final h = t.state<CreatorHomeState>(find.byType(CreatorHome));
    for (final m in Mood.values) {
      expect(find.byKey(ValueKey('mood-${m.name}')), findsOneWidget);
    }
    await t.tap(find.byKey(const ValueKey('mood-sharkRage')));
    await t.pump();
    expect(h.ctl.mood, Mood.sharkRage);
    // Tiles are big enough to tap.
    expect(
      t.getSize(find.byKey(const ValueKey('mood-sharkRage'))).width,
      greaterThanOrEqualTo(48),
    );
    // Strength: an arrow is a small step down from full.
    final row = find.byKey(const ValueKey('mood-strength'));
    await t.tap(
      find.descendant(of: row, matching: find.byIcon(Icons.chevron_left)),
    );
    await t.pump();
    expect(h.ctl.moodStrength, closeTo(1 - 1 / PlaceRow.steps, 1e-9));
    expect(h.ctl.mood, Mood.sharkRage);
    // Talk and blink are switches of the preview.
    addTearDown(() {
      moodPreview
        ..talking = false
        ..blinking = false;
    });
    await t.tap(
      find.descendant(
        of: find.byKey(const ValueKey('mood-talk')),
        matching: find.byType(Switch),
      ),
    );
    await t.pump();
    expect(moodPreview.talking, isTrue);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(t.takeException(), isNull);
    // Neutral takes the mood off.
    await t.tap(find.byKey(const ValueKey('mood-neutral')));
    await t.pump();
    expect(h.ctl.mood, isNull);
  });
}
