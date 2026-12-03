import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

ui.Image _image(int w, int h) {
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
  return rec.endRecording().toImageSync(w, h);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an image is disposed only after both the time and the frames', () {
    var now = DateTime(2026);
    final r = ImageReleaser(clock: () => now)..budgetBytes = 0;
    final a = _image(4, 4);
    r.releaseImage(a);
    expect(r.pending, 1);
    // Plenty of frames, too little time.
    for (var i = 0; i < 500; i++) {
      r.frame();
    }
    expect(a.debugDisposed, isFalse);
    // Plenty of time; the frames counted from now on must pass too.
    final b = _image(4, 4);
    r.releaseImage(b);
    now = now.add(const Duration(seconds: 3));
    r.frame();
    expect(a.debugDisposed, isTrue, reason: 'old enough on both counts');
    expect(b.debugDisposed, isFalse, reason: 'only one frame since');
    for (var i = 0; i < 118; i++) {
      r.frame();
    }
    expect(b.debugDisposed, isFalse);
    r.frame();
    expect(b.debugDisposed, isTrue);
    expect(r.pending, 0);
    expect(r.bytes, 0);
  });

  test('within the budget old images stay until the longest age', () {
    var now = DateTime(2026);
    final r = ImageReleaser(clock: () => now)
      ..budgetBytes = 1 << 20
      ..maxAge = const Duration(seconds: 30);
    final a = _image(8, 8);
    r.releaseImage(a);
    now = now.add(const Duration(seconds: 5));
    for (var i = 0; i < 200; i++) {
      r.frame();
    }
    expect(a.debugDisposed, isFalse, reason: 'fits in the budget');
    now = now.add(const Duration(seconds: 30));
    r.frame();
    expect(a.debugDisposed, isTrue);
  });

  test('over the budget the oldest old ones go first', () {
    var now = DateTime(2026);
    final r = ImageReleaser(clock: () => now)
      ..budgetBytes = 16 * 16 * 4 * 2; // two of them
    final images = [for (var i = 0; i < 3; i++) _image(16, 16)];
    for (final i in images) {
      r.releaseImage(i);
    }
    // Over the budget but young: nothing goes.
    r.frame();
    expect(images.where((i) => i.debugDisposed), isEmpty);
    now = now.add(const Duration(seconds: 3));
    for (var i = 0; i < 130; i++) {
      r.frame();
    }
    expect(images[0].debugDisposed, isTrue);
    expect(images[1].debugDisposed, isFalse);
    expect(images[2].debugDisposed, isFalse);
  });

  test('the shared releaser counts real frames; flushAll empties it', () {
    final r = ImageReleaser.instance;
    final a = _image(2, 2);
    releaseImage(a);
    expect(r.pending, greaterThan(0));
    expect(a.debugDisposed, isFalse);
    r.flushAll();
    expect(a.debugDisposed, isTrue);
  });

  test('the texture cache lets go of evicted pictures late', () async {
    final cache = TextureCache.instance;
    final r = ImageReleaser.instance..flushAll();
    final before = r.pending;
    cache.clear();
    await imageFromArgb(Uint32List(16)..fillRange(0, 16, 0xFF808080), 4, 4);
    expect(cache.length, 1);
    cache.clear();
    expect(r.pending, before + 1, reason: 'held, not disposed at once');
    r.flushAll();
  });

  test('clearCache hands the shaders to the releaser', () {
    final renderer = Renderer();
    final r = ImageReleaser.instance..flushAll();
    renderer.clearCache();
    expect(r.pending, 0);
  });

  test('an image let go twice is disposed once', () {
    var now = DateTime(2026);
    final r = ImageReleaser(clock: () => now)
      ..budgetBytes = 0
      ..minFrames = 0;
    final a = _image(4, 4);
    r.releaseImage(a);
    r.releaseImage(a);
    expect(r.pending, 1);
    now = now.add(const Duration(seconds: 3));
    r.frame();
    expect(a.debugDisposed, isTrue);
    expect(r.disposed, 1);
  });

  // Image.debugDisposed throws in profile and release builds (asserts
  // off): read straight, it made every release build's 3D pictures fail.
  test('debugDisposed is read only inside asserts in the engine', () {
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//') || !line.contains('.debugDisposed')) {
          continue;
        }
        final before = lines.sublist((i - 3).clamp(0, i), i).join('\n');
        expect(
          before.contains('assert('),
          isTrue,
          reason: '${f.path}:${i + 1} reads debugDisposed outside an assert',
        );
      }
    }
  });
}
