import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final cache = TextureCache.instance;

  setUp(() {
    cache
      ..clear()
      ..enabled = true
      ..maxUploads = 0
      ..maxBytes = 96 << 20;
  });

  Uint32List pixels(int seed, [int n = 16]) => Uint32List.fromList([
    for (var i = 0; i < n * n; i++) 0xFF000000 | (i * seed),
  ]);

  test('the same pixels upload once; each caller owns its handle', () async {
    final up = cache.uploads;
    final a = await imageFromArgb(pixels(3), 16, 16);
    final b = await imageFromArgb(pixels(3), 16, 16);
    expect(cache.uploads - up, 1);
    expect(a.isCloneOf(b), isTrue);
    a.dispose();
    // (b still works after a is gone.)
    expect(b.width, 16);
    final c = await imageFromArgb(pixels(5), 16, 16);
    expect(cache.uploads - up, 2);
    expect(c.isCloneOf(b), isFalse);
    b.dispose();
    c.dispose();
  });

  test('asked twice at once: one upload', () async {
    final up = cache.uploads;
    final both = await Future.wait([
      imageFromArgb(pixels(7), 16, 16),
      imageFromArgb(pixels(7), 16, 16),
    ]);
    expect(cache.uploads - up, 1);
    for (final i in both) {
      i.dispose();
    }
  });

  test('keeps at most maxBytes; uploads limited to maxUploads', () async {
    cache
      ..maxBytes = 16 * 16 * 4 * 2
      ..maxUploads = 1;
    final images = await Future.wait([
      for (var s = 1; s <= 5; s++) imageFromArgb(pixels(s * 11), 16, 16),
    ]);
    expect(cache.length, 2);
    expect(cache.bytes, lessThanOrEqualTo(cache.maxBytes));
    for (final i in images) {
      expect(i.width, 16);
      i.dispose();
    }
  });

  test('switched off: every call uploads', () async {
    cache.enabled = false;
    final up = cache.uploads;
    final a = await imageFromArgb(pixels(9), 16, 16);
    final b = await imageFromArgb(pixels(9), 16, 16);
    expect(cache.uploads - up, 2);
    a.dispose();
    b.dispose();
  });
}
