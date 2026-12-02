// A small animated GIF writer for the clip tools: one shared palette (so
// colours never flicker) and only the part of each frame that changed
// (so a still camera makes small files).
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A palette of up to 255 colours (index 255 is the transparent one) built
/// from sample frames, with a cache for turning pixels into indices.
class GifPalette {
  GifPalette(List<Uint8List> samples, int w, int h) {
    // One montage of every sample, so the quantiser sees them all.
    final montage = img.Image(
      width: w,
      height: h * samples.length,
      numChannels: 3,
    );
    for (var s = 0; s < samples.length; s++) {
      final p = samples[s];
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x += 2) {
          final i = (y * w + x) * 4;
          montage.setPixelRgb(x, s * h + y, p[i], p[i + 1], p[i + 2]);
        }
      }
    }
    final q = img.NeuralQuantizer(
      montage,
      numberOfColors: 255,
      samplingFactor: 4,
    );
    final pal = q.palette;
    for (var i = 0; i < 255; i++) {
      colors.add((
        pal.getRed(i).toInt(),
        pal.getGreen(i).toInt(),
        pal.getBlue(i).toInt(),
      ));
    }
  }

  final colors = <(int, int, int)>[];
  final _cache = Int16List(1 << 18)..fillRange(0, 1 << 18, -1);

  int indexOf(int r, int g, int b) {
    final key = ((r >> 2) << 12) | ((g >> 2) << 6) | (b >> 2);
    final c = _cache[key];
    if (c >= 0) return c;
    var best = 0, bestD = 1 << 30;
    final rr = (r & 0xFC) + 2, gg = (g & 0xFC) + 2, bb = (b & 0xFC) + 2;
    for (var i = 0; i < colors.length; i++) {
      final (cr, cg, cb) = colors[i];
      final d =
          (cr - rr) * (cr - rr) * 3 +
          (cg - gg) * (cg - gg) * 4 +
          (cb - bb) * (cb - bb) * 2;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    _cache[key] = best;
    return best;
  }

  /// RGBA bytes -> palette indices.
  Uint8List map(Uint8List rgba, int w, int h) {
    final out = Uint8List(w * h);
    for (var i = 0; i < w * h; i++) {
      out[i] = indexOf(rgba[i * 4], rgba[i * 4 + 1], rgba[i * 4 + 2]);
    }
    return out;
  }
}

/// Writes [frames] (palette indices, w×h) as a looping GIF, each shown for
/// [delayCs] hundredths of a second.
Uint8List writeGif(
  List<Uint8List> frames,
  int w,
  int h,
  GifPalette pal,
  int delayCs, {
  int? lastDelay,
}) {
  final out = BytesBuilder();
  void u16(int v) => out.add([v & 255, (v >> 8) & 255]);
  out.add('GIF89a'.codeUnits);
  u16(w);
  u16(h);
  out.add([0xF7, 0, 0]); // global table, 256 entries
  for (var i = 0; i < 256; i++) {
    if (i < pal.colors.length) {
      final (r, g, b) = pal.colors[i];
      out.add([r, g, b]);
    } else {
      out.add([0, 0, 0]);
    }
  }
  out.add([0x21, 0xFF, 11, ...'NETSCAPE2.0'.codeUnits, 3, 1, 0, 0, 0]);
  final lzw = _Lzw();
  Uint8List? prev;
  for (final (fi, f) in frames.indexed) {
    final delay = fi == frames.length - 1 ? (lastDelay ?? delayCs) : delayCs;
    var x0 = 0, y0 = 0, x1 = w, y1 = h;
    Uint8List data = f;
    if (prev != null) {
      x0 = w;
      y0 = h;
      x1 = 0;
      y1 = 0;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (f[y * w + x] != prev[y * w + x]) {
            if (x < x0) x0 = x;
            if (x >= x1) x1 = x + 1;
            if (y < y0) y0 = y;
            if (y >= y1) y1 = y + 1;
          }
        }
      }
      if (x1 <= x0 || y1 <= y0) {
        x0 = y0 = 0;
        x1 = y1 = 1;
      }
      final fw = x1 - x0, fh = y1 - y0;
      data = Uint8List(fw * fh);
      for (var y = 0; y < fh; y++) {
        for (var x = 0; x < fw; x++) {
          final i = (y0 + y) * w + x0 + x;
          data[y * fw + x] = f[i] == prev[i] ? 255 : f[i];
        }
      }
    }
    final fw = x1 - x0, fh = y1 - y0;
    out.add([0x21, 0xF9, 4, 0x05, delay & 255, delay >> 8, 255, 0]);
    out.add([0x2C]);
    u16(x0);
    u16(y0);
    u16(fw);
    u16(fh);
    out.add([0]);
    out.add([8]);
    final bytes = lzw.encode(data);
    for (var i = 0; i < bytes.length; i += 255) {
      final n = bytes.length - i < 255 ? bytes.length - i : 255;
      out.addByte(n);
      out.add(Uint8List.sublistView(bytes, i, i + n));
    }
    out.addByte(0);
    prev = f;
  }
  out.addByte(0x3B);
  return out.toBytes();
}

class _Lzw {
  final _table = Int32List(1 << 20);
  final _stamp = Int32List(1 << 20);
  int _gen = 0;

  Uint8List encode(Uint8List data) {
    final out = BytesBuilder(copy: false);
    var acc = 0, bits = 0;
    void put(int code, int size) {
      acc |= code << bits;
      bits += size;
      while (bits >= 8) {
        out.addByte(acc & 255);
        acc >>= 8;
        bits -= 8;
      }
    }

    const clear = 256, end = 257;
    var size = 9, next = 258;
    _gen++;
    put(clear, size);
    var prefix = data[0];
    for (var i = 1; i < data.length; i++) {
      final b = data[i];
      final key = (prefix << 8) | b;
      if (_stamp[key] == _gen) {
        prefix = _table[key];
        continue;
      }
      put(prefix, size);
      if (next < 4096) {
        _stamp[key] = _gen;
        _table[key] = next;
        if (next == (1 << size)) size++;
        next++;
      } else {
        put(clear, size);
        _gen++;
        size = 9;
        next = 258;
      }
      prefix = b;
    }
    put(prefix, size);
    put(end, size);
    if (bits > 0) out.addByte(acc & 255);
    return out.toBytes();
  }
}
