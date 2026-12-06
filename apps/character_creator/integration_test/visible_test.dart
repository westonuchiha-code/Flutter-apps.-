// The character really shows: the real app's preview and an option grid's
// pictures are read back as pixels and checked for the character, at
// start, after a while, after Kei / Tall and lean, after randomise and
// after stepping a face option, in Normal and in Gentle graphics (set as
// the crash catcher's auto-Gentle sets it). Run on Windows by chaos.yml,
// in debug and in profile (asserts off, as in the owner's builds):
//   flutter test integration_test/visible_test.dart -d windows
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/visible_test.dart
// Pictures go to VIS_DIR (--dart-define), else <temp>/visible_shots, with
// result.txt: PASS, or FAIL and what failed.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_creator/main.dart' as app;
import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/graphics_safety.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/backdrops/backdrop.dart';
import 'package:character_creator/src/stage.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:path/path.dart' as p;

const _dirDefine = String.fromEnvironment('VIS_DIR');

/// Share of the preview's centre that must differ from the backdrop.
const minStageShare = 0.04;

/// Share of an option picture that must be drawn (not see-through).
const minThumbShare = 0.04;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the character shows, Normal and Gentle', (tester) async {
    final dir = Directory(
      _dirDefine.isNotEmpty
          ? _dirDefine
          : p.join(Directory.systemTemp.path, 'visible_shots'),
    )..createSync(recursive: true);
    final errors = <String>[];
    final failures = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      debugPrint('ERROR: ${d.exceptionAsString()}\n${d.stack}');
    };
    addTearDown(() => FlutterError.onError = before);
    final errorWidget = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = errorWidget);

    Future<void> wait(int ms) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      do {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      } while (DateTime.now().isBefore(end));
    }

    app.main();
    for (
      var i = 0;
      i < 300 && find.byType(CreatorHome).evaluate().isEmpty;
      i++
    ) {
      await wait(100);
    }
    final shellOnError = ui.PlatformDispatcher.instance.onError;
    ui.PlatformDispatcher.instance.onError = (e, st) {
      errors.add('$e');
      debugPrint('ERROR (uncaught): $e\n$st');
      return shellOnError?.call(e, st) ?? false;
    };
    addTearDown(() => ui.PlatformDispatcher.instance.onError = shellOnError);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));

    Future<void> save(ui.Image image, String name) async {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) return;
      File(p.join(dir.path, '$name.png')).writeAsBytesSync(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
    }

    /// The preview's pixels and the share of its centre that isn't
    /// backdrop.
    Future<void> checkStage(String name) async {
      final stage = find.byType(CharacterStage);
      if (stage.evaluate().isEmpty) {
        failures.add('$name: no preview on screen');
        return;
      }
      final box = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(of: stage, matching: find.byType(RepaintBoundary))
            .first,
      );
      final dpr = tester.view.devicePixelRatio;
      final shot = await box.toImage(pixelRatio: dpr);
      await save(shot, name);
      // The backdrop alone at the same size: what an empty stage shows.
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec)..scale(dpr);
      paintBackdrop(canvas, box.size, Backdrop.dark);
      final empty = await rec.endRecording().toImage(shot.width, shot.height);
      final a = (await shot.toByteData())!.buffer.asUint8List();
      final b = (await empty.toByteData())!.buffer.asUint8List();
      final w = shot.width, h = shot.height;
      var n = 0, hit = 0;
      for (var y = (h * 0.15).round(); y < (h * 0.7).round(); y++) {
        for (var x = (w * 0.35).round(); x < (w * 0.65).round(); x++) {
          final i = (y * w + x) * 4;
          var d = 0;
          for (var k = 0; k < 3; k++) {
            final v = (a[i + k] - b[i + k]).abs();
            if (v > d) d = v;
          }
          n++;
          if (d > 40) hit++;
        }
      }
      final share = n == 0 ? 0.0 : hit / n;
      final ok = share >= minStageShare;
      debugPrint(
        'VISIBLE stage $name: ${(share * 100).toStringAsFixed(1)}% '
        'of the centre is character (${w}x$h) ${ok ? 'ok' : 'EMPTY'}',
      );
      if (!ok) {
        failures.add(
          '$name: preview centre only '
          '${(share * 100).toStringAsFixed(1)}% character',
        );
      }
      shot.dispose();
      empty.dispose();
    }

    /// Opens the Body page's grid and checks its first drawn picture.
    Future<void> checkThumb(String name) async {
      home.goCategory(
        categories.indexWhere((c) => c.id == 'body'),
        subIndex: 0,
      );
      await wait(400);
      home.handlePad(PadButton.south); // opens the row's grid
      ui.Image? image;
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (image == null && DateTime.now().isBefore(end)) {
        await wait(250);
        final raws = find.descendant(
          of: find.byType(CharThumb),
          matching: find.byType(RawImage),
        );
        for (final e in raws.evaluate()) {
          final img = (e.widget as RawImage).image;
          if (img != null) {
            image = img;
            break;
          }
        }
      }
      if (find.byType(CharThumb).evaluate().isEmpty) {
        failures.add('$name: no option pictures on the Body page');
      } else if (image == null) {
        failures.add('$name: no option picture was drawn in 20 s');
        debugPrint('VISIBLE thumb $name: NONE drawn');
      } else {
        await save(image, '${name}_thumb');
        final px = (await image.toByteData())!.buffer.asUint8List();
        var hit = 0;
        for (var i = 3; i < px.length; i += 4) {
          if (px[i] > 128) hit++;
        }
        final share = hit / (image.width * image.height);
        final ok = share >= minThumbShare;
        debugPrint(
          'VISIBLE thumb $name: ${(share * 100).toStringAsFixed(1)}% drawn '
          '${ok ? 'ok' : 'EMPTY'}',
        );
        if (!ok) {
          failures.add(
            '$name: option picture only '
            '${(share * 100).toStringAsFixed(1)}% drawn',
          );
        }
      }
      while (home.panelNav.layer != null) {
        home.handlePad(PadButton.east);
        await wait(150);
      }
    }

    /// Waits for the preview to finish building (Gentle is slower).
    Future<void> settle() async {
      await wait(600);
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (DateTime.now().isBefore(end)) {
        final s = tester.state<CharacterStageState>(
          find.byType(CharacterStage),
        );
        if (!s.busy && s.character != null) break;
        await wait(200);
      }
      await wait(1200);
    }

    for (final mode in ['normal', 'gentle']) {
      if (mode == 'gentle') {
        GraphicsSafety.enableGentle('visible test');
      } else {
        GraphicsSafety.disableGentle();
      }
      final ctl = home.ctl;
      await settle();
      await checkStage('${mode}_1_start');
      await wait(5000);
      await checkStage('${mode}_2_after5s');
      await checkThumb('${mode}_2');

      ctl.set(keiDesign.copyWith(name: 'Kei', body: 'lean'));
      await settle();
      await checkStage('${mode}_3_kei_lean');
      await checkThumb('${mode}_3');

      ctl.randomise(Shuffle.all);
      await settle();
      await checkStage('${mode}_4_random');

      final face = categories.indexWhere((c) => c.id == 'face');
      home.goCategory(face, subIndex: 0);
      await wait(400);
      home.handlePad(PadButton.right);
      await settle();
      await checkStage('${mode}_5_face_step');
      await checkThumb('${mode}_5');
    }
    GraphicsSafety.disableGentle();

    debugPrint('VISIBLE pictures in ${dir.path}');
    debugPrint('VISIBLE errors: ${errors.length}');
    for (final f in failures) {
      debugPrint('VISIBLE FAIL $f');
    }
    // (flutter drive on desktop doesn't hear the test's result: CI reads
    // this file.)
    File(p.join(dir.path, 'result.txt')).writeAsStringSync(
      failures.isEmpty && errors.isEmpty
          ? 'PASS\n'
          : 'FAIL\n${[...failures, ...errors.take(5)].join('\n')}\n',
    );
    expect(failures, isEmpty, reason: failures.join('\n'));
    expect(errors, isEmpty, reason: errors.take(5).join('\n'));
  });
}
