// GPU work of the creator's preview, measured: draw calls, vertex batches,
// textures and off-screen images per frame, for Juno and a few random
// characters, in the PS1 and clean looks. Also writes the PS1 frame drawn
// both ways (layer / old per-frame image) to compare.
//
//   flutter test tool/gpu_stats_test.dart [--dart-define=OUT=/some/dir]
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = String.fromEnvironment('OUT');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('draw calls and batches per frame', () async {
    final designs = <String, CharacterDesign>{
      'juno': junoDesign,
      for (final s in [3, 11, 42]) 'random$s': CharacterDesign.random(s),
    };
    const size = ui.Size(640, 720);
    final lines = <String>[];
    final reference = <String, List<Uint8List>>{};
    for (final look in FacetLook.values) {
      for (final MapEntry(key: name, value: d) in designs.entries) {
        final model = FacetModel.build(d.toSpec(), look);
        final c = await instantiateFacet(model);
        relaxArms(c);
        final scene = Scene(sky: 0x00000000, fogNear: 60, fogFar: 90)
          ..root.add(c.root);
        for (final (mode, merge) in [
          (LowResMode.image, false),
          (LowResMode.layer, false),
          (LowResMode.layer, true),
        ]) {
          final was = Renderer.lowResMode;
          Renderer.lowResMode = mode;
          Renderer.mergeBatches = merge;
          final pixels = <Uint8List>[];
          final r = Renderer();
          // Average over a turn of the turntable.
          var calls = 0, batches = 0, tex = 0, images = 0;
          const frames = 12;
          ui.Image? last;
          for (var f = 0; f < frames; f++) {
            final cam = frameCamera(model.spec, Framing.full)
              ..yaw = f / frames * 2 * math.pi;
            final cam2 = Camera(yaw: cam.yaw, pitch: cam.pitch, fov: cam.fov)
              ..position =
                  Vector3(0, model.spec.height * 0.5, 0) -
                  Camera(yaw: cam.yaw, pitch: cam.pitch).forward * 4.2;
            final rec = ui.PictureRecorder();
            r.paint(ui.Canvas(rec), size, scene, cam2, look.render);
            calls += r.stats.drawCalls;
            batches += r.stats.batches;
            tex = math.max(tex, r.stats.textures);
            images += r.stats.images;
            final pic = rec.endRecording();
            if (f % 3 == 0) {
              final img = await pic.toImage(640, 720);
              pixels.add((await img.toByteData())!.buffer.asUint8List());
              if (f == 0 && _out.isNotEmpty && name == 'juno') {
                last = img;
              } else {
                img.dispose();
              }
            }
            pic.dispose();
          }
          Renderer.lowResMode = was;
          Renderer.mergeBatches = true;
          final key = '${look.name}/$name';
          var differ = '';
          final ref = reference[key];
          if (ref == null) {
            reference[key] = pixels;
          } else {
            var bad = 0, all = 0;
            for (var k = 0; k < pixels.length; k++) {
              for (var i = 0; i < pixels[k].length; i += 4) {
                all++;
                for (var ch = 0; ch < 4; ch++) {
                  if ((pixels[k][i + ch] - ref[k][i + ch]).abs() > 2) {
                    bad++;
                    break;
                  }
                }
              }
            }
            differ =
                '  differ from old: ${(bad / all * 100).toStringAsFixed(3)}%';
            expect(bad / all, lessThan(0.01));
          }
          if (last != null) {
            final png = await last.toByteData(format: ui.ImageByteFormat.png);
            File(
              '$_out/stage_${look.name}_${mode.name}${merge ? '_merged' : ''}.png',
            ).writeAsBytesSync(png!.buffer.asUint8List());
            last.dispose();
          }
          lines.add(
            '${look.name.padRight(5)} ${mode.name.padRight(5)} '
            '${merge ? 'merged' : 'sorted'} ${name.padRight(9)} draw calls ${(calls / frames).toStringAsFixed(1)}'
            '  batches ${(batches / frames).toStringAsFixed(1)}'
            '  textures $tex  images/frame ${images / frames}$differ',
          );
        }
        c.dispose();
      }
    }
    // ignore: avoid_print
    print(lines.join('\n'));
  });
}
