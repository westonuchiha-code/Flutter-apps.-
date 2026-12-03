// Long-session soak: step face options (lip colours, mouth styles with
// piercings) thousands of times the way the preview does (build, swap,
// draw, let the old one go) and check that pictures and memory stay
// bounded. SOAK_STEPS sets the count (default 2000).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'stepping face options 2000 times: textures and memory stay flat',
    () async {
      final steps =
          int.tryParse(Platform.environment['SOAK_STEPS'] ?? '') ?? 2000;
      final releaser = ImageReleaser.instance..flushAll();
      final cache = TextureCache.instance..clear();
      releaser.flushAll();
      var now = DateTime(2026, 12, 3);
      final realClock = releaser.clock;
      releaser.clock = () => now;
      addTearDown(() {
        releaser
          ..clock = realClock
          ..flushAll();
        cache.clear();
        releaser.flushAll();
      });
      final factory = ModelFactory(inline: true);
      final renderer = Renderer();
      final scene = Scene(sky: 0x00000000);
      final camera = Camera(yaw: 0.3, pitch: -0.05, fov: 30)
        ..position = Vector3(0, 1.5, 3);
      final face = junoDesign.face.toJson();
      // Many lip colours (each a new face picture), round the mouth styles.
      const lipColours = 97;
      CharacterDesign designAt(int i) => junoDesign.copyWith(
        face: FaceDesign.fromJson({
          ...face,
          'lipColor':
              0xFF000000 | ((i % lipColours) * 0x020A13 + 0x401020) & 0xFFFFFF,
          'mouthStyle': mouthStyles[(i ~/ lipColours) % mouthStyles.length].id,
        }),
      );
      FacetCharacter? shown;
      var peakCache = 0, peakHeld = 0, peakPending = 0;
      int? rssWarm;
      var rssPeak = 0;
      final watch = Stopwatch()..start();
      for (var i = 0; i < steps; i++) {
        final model = await factory.build(designAt(i), FacetLook.ps1);
        final c = await instantiateFacet(model);
        // The stage's swap: out of the scene, let go (late), shaders too.
        final old = shown;
        if (old != null) {
          scene.root.children.remove(old.root);
          old.dispose();
          renderer.clearCache();
        }
        scene.root.add(c.root);
        shown = c;
        final rec = ui.PictureRecorder();
        renderer.paint(
          ui.Canvas(rec),
          const ui.Size(64, 64),
          scene,
          camera,
          const RenderOptions(),
        );
        rec.endRecording().dispose();
        // About a press a second at 60 frames a second.
        now = now.add(const Duration(seconds: 1));
        for (var f = 0; f < 60; f++) {
          releaser.frame();
        }
        if (cache.bytes > peakCache) peakCache = cache.bytes;
        if (releaser.bytes > peakHeld) peakHeld = releaser.bytes;
        if (releaser.pending > peakPending) peakPending = releaser.pending;
        final rss = ProcessInfo.currentRss;
        if (i == steps ~/ 4) rssWarm = rss;
        if (rss > rssPeak) rssPeak = rss;
      }
      shown?.dispose();
      String mb(int b) => (b / (1 << 20)).toStringAsFixed(1);
      // ignore: avoid_print
      print(
        'soak: $steps steps in ${watch.elapsed.inSeconds} s; '
        'cache peak ${mb(peakCache)} MB (${cache.length} kept, '
        '${cache.uploads} uploads, ${cache.hits} hits); held peak '
        '${mb(peakHeld)} MB, $peakPending pending at most; '
        'disposed ${releaser.disposed}; rss warm ${mb(rssWarm ?? 0)} MB, '
        'peak ${mb(rssPeak)} MB',
      );
      expect(peakCache, lessThanOrEqualTo(cache.maxBytes));
      // Held pictures: within the budget plus what is still young (at most
      // minAge of steps).
      expect(peakHeld, lessThanOrEqualTo(releaser.budgetBytes + (8 << 20)));
      // Bounded by the age limit: at most maxAge's worth of steps waiting.
      expect(peakPending, lessThan((releaser.maxAge.inSeconds + 2) * 64));
      if (steps > releaser.maxAge.inSeconds + 10) {
        expect(releaser.disposed, greaterThan(0));
      }
      // Memory: after the warm-up quarter it may grow only by the caches'
      // budgets, not with the number of steps.
      if (steps >= 400) {
        expect(
          rssPeak - rssWarm!,
          lessThan(cache.maxBytes + releaser.budgetBytes),
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 40)),
  );
}
