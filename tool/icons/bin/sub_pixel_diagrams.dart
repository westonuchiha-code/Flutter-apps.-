// Draws the small diagrams for docs/inspiration/sub_pixel_art.md with
// pixel_kit's Canvas (our own drawings, nothing taken from any video).
//
// Run from the repo root:  dart run tool/icons/bin/sub_pixel_diagrams.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pixel_kit/pixel_kit.dart';

const bg = 0xFF12121A;
const red = 0xFFFF2A2A, green = 0xFF2AFF2A, blue = 0xFF3A3AFF;
const dimRed = 0xFF3A1414, dimGreen = 0xFF143A14, dimBlue = 0xFF14143A;
const white = 0xFFF2F2F2;
const out = 'docs/inspiration/sub_pixel_art';

class Pic {
  Pic(this.w, this.h) : px = Uint32List(w * h)..fillRange(0, w * h, bg) {
    c = Canvas(px, w, h);
  }
  final int w, h;
  final Uint32List px;
  late final Canvas c;
  void box(int x, int y, int bw, int bh, int col) =>
      c.rect(x, y, x + bw - 1, y + bh - 1, col, filled: true);

  void save(String name, int scale) {
    final im = img.Image(width: w * scale, height: h * scale, numChannels: 4);
    for (var y = 0; y < h * scale; y++) {
      for (var x = 0; x < w * scale; x++) {
        final v = px[(y ~/ scale) * w + (x ~/ scale)];
        im.setPixelRgba(x, y, redOf(v), greenOf(v), blueOf(v), 255);
      }
    }
    File('$out/$name').writeAsBytesSync(img.encodePng(im));
  }
}

int mix(bool r, bool g, bool b) =>
    0xFF000000 | (r ? 0xFF0000 : 0) | (g ? 0x00FF00 : 0) | (b ? 0x0000FF : 0);

/// 1. The pixel's colour decides which of its three boxes glow.
void layout() {
  const combos = [
    (true, false, false),
    (false, true, false),
    (false, false, true),
    (true, true, false),
    (false, true, true),
    (true, false, true),
    (true, true, true),
    (false, false, false),
  ];
  final p = Pic(8 * 11 + 3, 25);
  for (var i = 0; i < combos.length; i++) {
    final (r, g, b) = combos[i];
    final x = 3 + i * 11;
    p.box(x, 2, 8, 6, mix(r, g, b)); // the pixel's colour
    p.box(x, 11, 2, 10, r ? red : dimRed); // its three boxes
    p.box(x + 3, 11, 2, 10, g ? green : dimGreen);
    p.box(x + 6, 11, 2, 10, b ? blue : dimBlue);
  }
  p.save('01_pixel_colour_to_boxes.png', 8);
}

/// 2. Turning a 1-bit picture three times as wide as the screen into
/// ordinary coloured pixels.
void conversion() {
  const w = 24, h = 9;
  final bits = Pic(w, h);
  bits.c.ellipse(1, 0, 22, 8, white);
  bits.c.line(4, 4, 19, 4, white);
  bool on(int x, int y) => bits.px[y * w + x] == white;
  final p = Pic(w, h * 3 + 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (on(x, y)) p.c.plot(x, y, white); // A: the 1-bit picture
      // C: the same bits tinted by the box they belong to.
      if (on(x, y)) p.c.plot(x, y + 2 * h + 4, [red, green, blue][x % 3]);
    }
    for (var px = 0; px < w ~/ 3; px++) {
      // B: ordinary pixels: red from the 1st bit, green 2nd, blue 3rd.
      p.box(
        px * 3,
        y + h + 2,
        3,
        1,
        mix(on(px * 3, y), on(px * 3 + 1, y), on(px * 3 + 2, y)),
      );
    }
  }
  p.save('02_one_bit_picture_to_pixels.png', 14);
}

const font = {
  'H': ['x.x', 'x.x', 'xxx', 'x.x', 'x.x'],
  'E': ['xxx', 'x..', 'xx.', 'x..', 'xxx'],
  'L': ['x..', 'x..', 'x..', 'x..', 'xxx'],
  'O': ['xxx', 'x.x', 'x.x', 'x.x', 'xxx'],
};

/// 3. Text drawn on the boxes: coloured confetti as pixels, legible when
/// the colour is dropped and the picture is read three times wider.
void hidden() {
  const word = 'HELLO';
  const w = 21; // 7 pixels of 3 boxes
  final bits = List.generate(5, (_) => List.filled(w, false));
  for (var i = 0; i < word.length; i++) {
    for (var y = 0; y < 5; y++) {
      for (var x = 0; x < 3; x++) {
        if (font[word[i]]![y][x] == 'x') bits[y][1 + i * 4 + x] = true;
      }
    }
  }
  final p = Pic(w, 5 + 3 + 5);
  for (var y = 0; y < 5; y++) {
    for (var px = 0; px < 7; px++) {
      p.box(
        px * 3,
        y,
        3,
        1,
        mix(bits[y][px * 3], bits[y][px * 3 + 1], bits[y][px * 3 + 2]),
      );
    }
    for (var x = 0; x < w; x++) {
      if (bits[y][x]) p.c.plot(x, y + 8, white);
    }
  }
  p.save('03_hidden_message.png', 14);
}

/// 4. Stripe layout versus the camera sensor's Bayer mosaic.
void layouts() {
  final p = Pic(6 + 2 + 6, 6);
  for (var y = 0; y < 6; y++) {
    for (var x = 0; x < 6; x++) {
      p.c.plot(x, y, [red, green, blue][x % 3]); // RGB stripes
      final cell = (y % 2 == 0)
          ? (x % 2 == 0 ? red : green)
          : (x % 2 == 0 ? green : blue);
      p.c.plot(8 + x, y, cell); // Bayer: R G / G B
    }
  }
  p.save('04_stripes_vs_bayer.png', 24);
}

void main() {
  Directory(out).createSync(recursive: true);
  layout();
  conversion();
  hidden();
  layouts();
  stdout.writeln('wrote diagrams to $out');
}
