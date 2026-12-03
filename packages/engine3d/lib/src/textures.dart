import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'release.dart';

/// A texture from ARGB pixels (premultiplied).
///
/// The same pixels give the same texture again without a new upload while
/// [TextureCache] keeps it: each call returns its own handle
/// ([ui.Image.clone]), so callers dispose theirs as usual.
Future<ui.Image> imageFromArgb(Uint32List argb, int width, int height) =>
    TextureCache.instance.fromArgb(argb, width, height);

/// Uploads [argb] as a new image, no cache.
Future<ui.Image> _upload(Uint32List argb, int width, int height) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    argb.buffer.asUint8List(argb.offsetInBytes, argb.lengthInBytes),
    width,
    height,
    ui.PixelFormat.bgra8888,
    c.complete,
  );
  return c.future;
}

/// Textures by their pixels: decoding and uploading the same picture again
/// (switching back to an outfit, a thumbnail of the character on show)
/// reuses the GPU image already made. Keeps up to [maxBytes] of pictures
/// nobody else may hold (the oldest go first; an image still in use stays
/// alive through its clones). Also limits how many uploads run at once
/// ([maxUploads]), and can space them out ([uploadGap]): gentler on
/// graphics drivers that trip over many uploads together.
class TextureCache {
  TextureCache._();

  /// The one every [imageFromArgb] uses.
  static final instance = TextureCache._();

  /// False: every call uploads anew (as before the cache).
  bool enabled = true;

  /// Bytes of pictures kept (4 a pixel). Generous: the pictures are
  /// small, and kept ones are never disposed mid-session unless over it.
  int maxBytes = 256 << 20;

  /// Uploads in flight at most (0: no limit).
  int maxUploads = 0;

  /// The longest an upload waits for [maxUploads] before it goes anyway.
  Duration maxWait = const Duration(seconds: 2);

  /// A pause after each upload before the next may start.
  Duration uploadGap = Duration.zero;

  final _kept = <String, ui.Image>{};
  final _sizes = <String, int>{};
  final _pending = <String, Future<ui.Image>>{};
  int _bytes = 0;
  int _running = 0;
  final _queue = <Completer<void>>[];

  /// Uploads done and uses served from the cache (for tests and logs).
  int uploads = 0, hits = 0;

  /// Bytes kept now.
  int get bytes => _bytes;

  /// How many pictures are kept now.
  int get length => _kept.length;

  Future<ui.Image> fromArgb(Uint32List argb, int width, int height) async {
    if (!enabled) return _throttled(argb, width, height);
    final key = _keyOf(argb, width, height);
    final have = _kept.remove(key);
    if (have != null) {
      _kept[key] = have; // newest last
      hits++;
      return have.clone();
    }
    final busy = _pending[key];
    if (busy != null) {
      await busy;
      final kept = _kept[key];
      if (kept == null) return fromArgb(argb, width, height);
      hits++;
      return kept.clone();
    }
    final f = _throttled(argb, width, height);
    _pending[key] = f;
    try {
      final image = await f;
      final size = width * height * 4;
      if (enabled && size <= maxBytes) {
        _kept[key] = image;
        _sizes[key] = size;
        _bytes += size;
        _trim();
        return image.clone();
      }
      return image;
    } finally {
      _pending.remove(key);
    }
  }

  Future<ui.Image> _throttled(Uint32List argb, int width, int height) async {
    if (maxUploads > 0) {
      // (The limit only slows uploads down: one that waited [maxWait] goes
      // anyway, so an upload that never finishes can't hold up the rest.)
      final waited = Stopwatch()..start();
      while (_running >= maxUploads && waited.elapsed < maxWait) {
        final wait = Completer<void>();
        _queue.add(wait);
        await wait.future.timeout(
          maxWait - waited.elapsed,
          onTimeout: () {
            _queue.remove(wait);
          },
        );
      }
    }
    _running++;
    try {
      uploads++;
      return await _upload(argb, width, height);
    } finally {
      if (uploadGap > Duration.zero) await Future<void>.delayed(uploadGap);
      _running--;
      if (_queue.isNotEmpty) _queue.removeAt(0).complete();
    }
  }

  void _trim() {
    while (_bytes > maxBytes && _kept.isNotEmpty) {
      final k = _kept.keys.first;
      // (Late: a frame being drawn may still read it.)
      releaseImage(_kept.remove(k));
      _bytes -= _sizes.remove(k) ?? 0;
    }
  }

  /// Lets go of every kept picture (images in use stay alive).
  void clear() {
    for (final i in _kept.values) {
      releaseImage(i);
    }
    _kept.clear();
    _sizes.clear();
    _bytes = 0;
  }

  /// Two independent 32-bit hashes of the pixels plus the size: a
  /// collision would need both to agree.
  static String _keyOf(Uint32List px, int w, int h) {
    var a = 0x811C9DC5, b = 0x9747B28C;
    for (var i = 0; i < px.length; i++) {
      final v = px[i];
      a = ((a ^ v) * 0x01000193) & 0xFFFFFFFF;
      b = ((b + v) * 0x5BD1E995 + (b >> 15)) & 0xFFFFFFFF;
    }
    return '$w×$h:${a.toRadixString(16)}:${b.toRadixString(16)}';
  }
}

/// A texture from PNG/JPEG/GIF/WebP bytes.
Future<ui.Image> imageFromBytes(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

/// A [cells]×[cells] checkerboard, [size] pixels square.
Future<ui.Image> checkerTexture(int a, int b, {int size = 32, int cells = 2}) {
  final px = Uint32List(size * size);
  final cell = size ~/ cells;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      px[y * size + x] = ((x ~/ cell) + (y ~/ cell)).isEven ? a : b;
    }
  }
  return imageFromArgb(px, size, size);
}

/// Bricks, [size] pixels square (a handy wall texture).
Future<ui.Image> brickTexture({
  int brick = 0xFF9A4A3A,
  int mortar = 0xFFB8AFA0,
  int size = 32,
}) {
  final px = Uint32List(size * size);
  final bh = size ~/ 4, bw = size ~/ 2;
  for (var y = 0; y < size; y++) {
    final row = y ~/ bh;
    final off = row.isOdd ? bw ~/ 2 : 0;
    for (var x = 0; x < size; x++) {
      final m = y % bh == 0 || (x + off) % bw == 0;
      final shade = ((x * 7 + y * 13 + row * 5) % 9) - 4;
      int tweak(int c) {
        int ch(int v) => (v + shade * 3).clamp(0, 255);
        return 0xFF000000 |
            (ch((c >> 16) & 255) << 16) |
            (ch((c >> 8) & 255) << 8) |
            ch(c & 255);
      }

      px[y * size + x] = m ? mortar : tweak(brick);
    }
  }
  return imageFromArgb(px, size, size);
}
