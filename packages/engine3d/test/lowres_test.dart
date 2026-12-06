// The PS1 look's low-resolution picture, drawn through a layer (no image
// made each frame), must match the old per-frame image pixel for pixel
// (or nearly: a few edge pixels may round differently) and stay
// hard-edged. Set SHOTS=<dir> to also write both pictures as PNGs.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Scene> _scene() async {
  final s = Scene(sky: 0xFF203048, ambient: 0xFF606060)
    ..fogNear = 4
    ..fogFar = 14
    ..fogColor = 0xFF203048;
  final tex = await checkerTexture(0xFFE0C040, 0xFF3060C0, cells: 4);
  s.root
    ..add(
      Node(
        mesh: planeMesh(20, 20),
        material: Surface(texture: tex),
        position: Vector3(0, -1, -6),
      )..layer = -1,
    )
    ..add(
      Node(
        mesh: boxMesh(1.6, 1.6, 1.6),
        material: Surface(texture: tex),
        position: Vector3(-0.8, 0, -5),
        rotation: Quaternion.axisAngle(Vector3(0, 1, 0), 0.6),
      ),
    )
    ..add(
      Node(
        mesh: sphereMesh(0.8),
        material: Surface(color: 0xFFE04060),
        position: Vector3(1.4, 0.2, -4.5),
      ),
    );
  return s;
}

Future<Uint8List> _shot(
  Scene scene,
  LowResMode mode, {
  int w = 320,
  int h = 240,
  double zoom = 1,
  RenderOptions o = const RenderOptions(lowRes: 60),
}) async {
  final was = Renderer.lowResMode;
  Renderer.lowResMode = mode;
  try {
    final r = Renderer();
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)..scale(zoom);
    r.paint(
      canvas,
      ui.Size(w / zoom, h / zoom),
      scene,
      Camera(position: Vector3(0, 0.5, 0), pitch: -0.15),
      o,
    );
    expect(r.stats.images, mode == LowResMode.image ? 1 : 0);
    final img = await rec.endRecording().toImage(w, h);
    final data = (await img.toByteData())!.buffer.asUint8List();
    final dir = const String.fromEnvironment('SHOTS').isNotEmpty
        ? const String.fromEnvironment('SHOTS')
        : Platform.environment['SHOTS'];
    if (dir != null && dir.isNotEmpty) {
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/lowres_${mode.name}_x$zoom.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    }
    img.dispose();
    return data;
  } finally {
    Renderer.lowResMode = was;
  }
}

/// Share of pixels that differ by more than [tolerance] in any channel.
double _diff(Uint8List a, Uint8List b, {int tolerance = 2}) {
  var bad = 0;
  for (var i = 0; i < a.length; i += 4) {
    for (var c = 0; c < 4; c++) {
      if ((a[i + c] - b[i + c]).abs() > tolerance) {
        bad++;
        break;
      }
    }
  }
  return bad / (a.length / 4);
}

/// How many distinct colours a row of 4×4 blocks has inside each block
/// (1 everywhere: hard-edged, unfiltered enlargement).
int _blurredBlocks(Uint8List px, int w, int h, int block) {
  var blurred = 0;
  for (var by = 0; by + block <= h; by += block) {
    for (var bx = 0; bx + block <= w; bx += block) {
      final o0 = (by * w + bx) * 4;
      var same = true;
      for (var y = by; y < by + block && same; y++) {
        for (var x = bx; x < bx + block && same; x++) {
          final o = (y * w + x) * 4;
          for (var c = 0; c < 4; c++) {
            if (px[o + c] != px[o0 + c]) same = false;
          }
        }
      }
      if (!same) blurred++;
    }
  }
  return blurred;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the layer path matches the per-frame image path', () async {
    final scene = await _scene();
    final a = await _shot(scene, LowResMode.image);
    final b = await _shot(scene, LowResMode.layer);
    final d = _diff(a, b);
    // ignore: avoid_print
    print('lowres layer vs image: ${(d * 100).toStringAsFixed(2)}% differ');
    expect(d, lessThan(0.01));
  });

  test('the layer path stays hard-edged (4×4 blocks of one colour)', () async {
    final scene = await _scene();
    final b = await _shot(scene, LowResMode.layer);
    // 240 / 60 = 4 screen pixels per picture pixel.
    final blurred = _blurredBlocks(b, 320, 240, 4);
    // ignore: avoid_print
    print('blocks with more than one colour: $blurred of ${80 * 60}');
    expect(blurred, lessThan(80 * 60 * 0.01));
  });

  test('a canvas already scaled (a zoomed thumbnail) matches too', () async {
    final scene = await _scene();
    final a = await _shot(scene, LowResMode.image, zoom: 2);
    final b = await _shot(scene, LowResMode.layer, zoom: 2);
    expect(_diff(a, b), lessThan(0.01));
  });

  test('stats count draw calls, batches and textures', () async {
    final scene = await _scene();
    final r = Renderer();
    final rec = ui.PictureRecorder();
    r.paint(
      ui.Canvas(rec),
      const ui.Size(320, 240),
      scene,
      Camera(position: Vector3(0, 0.5, 0), pitch: -0.15),
      const RenderOptions(lowRes: 60),
    );
    rec.endRecording().dispose();
    expect(r.stats.textures, 1);
    expect(r.stats.batches, greaterThan(0));
    // Sky + the layer + at least one call per batch.
    expect(r.stats.drawCalls, greaterThanOrEqualTo(r.stats.batches + 2));
  });

  test('a low resolution counts device pixels, not logical ones', () async {
    // A 4x screen (a phone, the Retroid) with an 80×60 view: 120 lines is
    // below its 240 device pixels, so it is drawn at 120, not at full size.
    final scene = await _scene();
    final r = Renderer();
    final rec = ui.PictureRecorder();
    r.paint(
      ui.Canvas(rec),
      const ui.Size(80, 60),
      scene,
      Camera(position: Vector3(0, 0.5, 0), pitch: -0.15),
      const RenderOptions(lowRes: 120),
      pixelRatio: 4,
    );
    rec.endRecording().dispose();
    expect(r.stats.height, 120);
    // At or above the device pixels: drawn at full size.
    final rec2 = ui.PictureRecorder();
    r.paint(
      ui.Canvas(rec2),
      const ui.Size(80, 60),
      scene,
      Camera(position: Vector3(0, 0.5, 0), pitch: -0.15),
      const RenderOptions(lowRes: 240),
      pixelRatio: 4,
    );
    rec2.endRecording().dispose();
    expect(r.stats.height, 60);
  });

  test('a smaller wobble step wobbles less', () async {
    final scene = await _scene();
    const base = RenderOptions(lowRes: 0, fog: false);
    final steady = await _shot(
      scene,
      LowResMode.layer,
      o: base.copyWith(wobble: false),
    );
    Future<double> off(double step) async => _diff(
      steady,
      await _shot(scene, LowResMode.layer, o: base.copyWith(wobbleStep: step)),
    );
    final whole = await off(1), half = await off(0.5), big = await off(4);
    // ignore: avoid_print
    print('wobble vs steady: 4 px $big, 1 px $whole, 0.5 px $half');
    expect(whole, greaterThan(0));
    expect(half, lessThan(whole));
    expect(big, greaterThan(whole));
    expect(const RenderOptions().wobbleStep, 1, reason: 'the PS1 look');
  });
}
