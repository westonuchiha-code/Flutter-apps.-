// The Height row really changes how tall the character stands in the
// preview (the owner: "it makes them bounce a little and their height
// doesn't actually change"): Juno, slim with long legs, as the owner
// tried it, in the whole-body shot.
import 'dart:ui' as ui;

import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/stage.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show cursorAt, pumpCreator;

/// How many pixels tall the character is in a [size] picture through the
/// preview's camera (the rows with anything drawn).
Future<int> _pixelHeight(
  WidgetTester tester,
  CreatorHomeState home,
  ui.Size size,
) async {
  final stage = tester.state<CharacterStageState>(find.byType(CharacterStage));
  final scene = Scene(sky: 0x00000000)..root.add(stage.character!.root);
  home.cam.aspect = size.width / size.height;
  final rec = ui.PictureRecorder();
  Renderer().paint(
    ui.Canvas(rec),
    size,
    scene,
    home.cam.camera,
    RenderOptions.clean.copyWith(fog: false),
  );
  final rows = (await tester.runAsync(() async {
    final img = await rec.endRecording().toImage(
      size.width.round(),
      size.height.round(),
    );
    final data = (await img.toByteData())!;
    final w = img.width;
    final lit = <int>[];
    for (var y = 0; y < img.height; y++) {
      for (var x = 0; x < w; x++) {
        if (data.getUint8((y * w + x) * 4 + 3) > 0) {
          lit.add(y);
          break;
        }
      }
    }
    return lit;
  }))!;
  expect(rows, isNotEmpty);
  return rows.last - rows.first + 1;
}

Future<void> _settle(WidgetTester tester, CreatorHomeState home) async {
  // (The model is built, then the camera's glide, if any, ends.)
  for (var i = 0; i < 80; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('the Height row changes Juno\'s height on screen, and the '
      'camera stays put', (tester) async {
    final body = categories.indexWhere((c) => c.id == 'body');
    final shape = categories[body].subs.indexWhere((s) => s.label == 'Shape');
    await pumpCreator(tester, cat: body, sub: shape);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    expect(home.ctl.design.name, 'Juno');
    expect(home.ctl.design.body, 'slim');
    await _settle(tester, home);
    expect(cursorAt(home).$2, isNotEmpty);
    final rowsNow = home.nav.rows();
    expect(rowsNow[cursorAt(home).$1].label, 'Height');

    const size = ui.Size(600, 800);
    final heights = <double, int>{};
    final cams = <double, String>{};
    for (final h in [0.85, 1.0, 1.15]) {
      home.ctl.set(
        home.ctl.design.copyWith(proportions: Proportions(height: h)),
      );
      await _settle(tester, home);
      final spec = tester
          .state<CharacterStageState>(find.byType(CharacterStage))
          .character!
          .model
          .spec;
      expect(spec.height, closeTo(1.56 * h, 0.02), reason: 'built at $h');
      heights[h] = await _pixelHeight(tester, home, size);
      final c = home.cam.camera;
      cams[h] = '${c.position} ${c.yaw} ${c.pitch}';
    }
    // Taller on screen, by about the slider's share.
    expect(heights[1.15]!, greaterThan(heights[1.0]! * 1.1));
    expect(heights[0.85]!, lessThan(heights[1.0]! * 0.9));
    // The whole-body shot doesn't move with the height.
    expect(cams[0.85], cams[1.0]);
    expect(cams[1.15], cams[1.0]);
    // And the tallest still fits in the picture.
    expect(heights[1.15]!, lessThan(size.height * 0.95));

    // Using the d-pad on the row works the same way.
    final before = home.ctl.design.proportions.height;
    home.handlePad(PadButton.left);
    await _settle(tester, home);
    expect(home.ctl.design.proportions.height, lessThan(before));
    expect(tester.takeException(), isNull);
  });

  test('heights read in metres and in feet and inches', () {
    expect(heightText(1.72), '1.72 m · 5\'8"');
    expect(heightText(1.56), '1.56 m · 5\'1"');
  });
}
