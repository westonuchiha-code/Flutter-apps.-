import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

import 'color.dart';
import 'sprite.dart';

/// A small picture someone painted, kept inside the design that wears it
/// (a deck graphic, a tee print): ARGB pixels, not premultiplied, 0 where
/// nothing is painted. In JSON the pixels are zlib-packed and base64'd,
/// so a design stays a small text file.
class PaintedArt {
  PaintedArt(this.width, this.height, [Uint32List? pixels])
    : pixels = pixels ?? Uint32List(width * height),
      assert(pixels == null || pixels.length == width * height);

  /// The widest and tallest a painting kept in a design may be.
  static const maxSize = 256;

  final int width, height;
  final Uint32List pixels;

  bool get isBlank => pixels.every((p) => alphaOf(p) == 0);

  /// The colour at ([x], [y]), 0 outside.
  int at(int x, int y) =>
      x < 0 || y < 0 || x >= width || y >= height ? 0 : pixels[y * width + x];

  /// This picture at another size (nearest pixel; the whole of it fits
  /// inside, centred, its shape kept unless [stretch]).
  PaintedArt resized(int w, int h, {bool stretch = false}) {
    if (w == width && h == height) return this;
    final out = PaintedArt(w, h);
    final k = stretch
        ? null
        : (w / width < h / height ? w / width : h / height);
    final dw = k == null ? w : (width * k).round().clamp(1, w);
    final dh = k == null ? h : (height * k).round().clamp(1, h);
    final ox = (w - dw) ~/ 2, oy = (h - dh) ~/ 2;
    for (var y = 0; y < dh; y++) {
      final sy = ((y + 0.5) * height / dh).floor().clamp(0, height - 1);
      for (var x = 0; x < dw; x++) {
        final sx = ((x + 0.5) * width / dw).floor().clamp(0, width - 1);
        out.pixels[(oy + y) * w + ox + x] = pixels[sy * width + sx];
      }
    }
    return out;
  }

  /// A frame of [s] (all its visible layers) as a painting.
  factory PaintedArt.fromSprite(Sprite s, {int frame = 0}) => PaintedArt(
    s.width,
    s.height,
    s.flatten(frame.clamp(0, s.frames.length - 1)),
  );

  /// A one-layer sprite of it, for Pixel Forge.
  Sprite toSprite() {
    final s = Sprite.blank(width, height);
    s.cel(0, 0).setAll(0, pixels);
    return s;
  }

  late final String _packed = base64Encode(zlib.encode(_bytes()));

  /// Little-endian ARGB words, whatever the machine.
  Uint8List _bytes() {
    final b = ByteData(pixels.length * 4);
    for (var i = 0; i < pixels.length; i++) {
      b.setUint32(i * 4, pixels[i], Endian.little);
    }
    return b.buffer.asUint8List();
  }

  Map<String, Object?> toJson() => {'w': width, 'h': height, 'px': _packed};

  /// Reads [j] back; null if it is not a painting (or is damaged).
  static PaintedArt? fromJson(Object? j) {
    if (j is! Map) return null;
    final w = j['w'], h = j['h'], px = j['px'];
    if (w is! int || h is! int || px is! String) return null;
    if (w < 1 || h < 1 || w > maxSize || h > maxSize) return null;
    try {
      final bytes = Uint8List.fromList(zlib.decode(base64Decode(px)));
      if (bytes.length != w * h * 4) return null;
      final data = ByteData.sublistView(bytes);
      final out = Uint32List(w * h);
      for (var i = 0; i < out.length; i++) {
        out[i] = data.getUint32(i * 4, Endian.little);
      }
      return PaintedArt(w, h, out);
    } on FormatException {
      return null;
    }
  }
}
