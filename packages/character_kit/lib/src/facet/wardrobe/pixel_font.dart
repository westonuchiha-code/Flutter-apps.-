import 'dart:typed_data';

/// A small pixel font of our own for writing made when a character is
/// built (a name across the back of a jersey, a team word): 4 x 7
/// condensed capitals and digits, the same letters as `font4` in
/// `tool/prints`. Rows use '#' for ink.
const _glyphs = <String, String>{
  'A': '.##./#..#/#..#/####/#..#/#..#/#..#',
  'B': '###./#..#/#..#/###./#..#/#..#/###.',
  'C': '.###/#.../#.../#.../#.../#.../.###',
  'D': '###./#..#/#..#/#..#/#..#/#..#/###.',
  'E': '####/#.../#.../###./#.../#.../####',
  'F': '####/#.../#.../###./#.../#.../#...',
  'G': '.###/#.../#.../#.##/#..#/#..#/.###',
  'H': '#..#/#..#/#..#/####/#..#/#..#/#..#',
  'I': '###/.#./.#./.#./.#./.#./###',
  'J': '..##/...#/...#/...#/...#/#..#/.##.',
  'K': '#..#/#..#/#.#./##../#.#./#..#/#..#',
  'L': '#.../#.../#.../#.../#.../#.../####',
  'M': '#...#/##.##/#.#.#/#...#/#...#/#...#/#...#',
  'N': '#..#/##.#/##.#/#.##/#.##/#..#/#..#',
  'O': '.##./#..#/#..#/#..#/#..#/#..#/.##.',
  'P': '###./#..#/#..#/###./#.../#.../#...',
  'Q': '.##./#..#/#..#/#..#/#..#/#.#./.#.#',
  'R': '###./#..#/#..#/###./#.#./#..#/#..#',
  'S': '.###/#.../#.../.##./...#/...#/###.',
  'T': '###/.#./.#./.#./.#./.#./.#.',
  'U': '#..#/#..#/#..#/#..#/#..#/#..#/.##.',
  'V': '#...#/#...#/#...#/#...#/#...#/.#.#./..#..',
  'W': '#...#/#...#/#...#/#...#/#.#.#/##.##/#...#',
  'X': '#..#/#..#/.##./.##./.##./#..#/#..#',
  'Y': '#.#/#.#/#.#/.#./.#./.#./.#.',
  'Z': '####/...#/..#./.#../#.../#.../####',
  '0': '.##./#..#/#..#/#..#/#..#/#..#/.##.',
  '1': '.#./##./.#./.#./.#./.#./###',
  '2': '.##./#..#/...#/..#./.#../#.../####',
  '3': '###./...#/...#/.##./...#/...#/###.',
  '4': '#..#/#..#/#..#/####/...#/...#/...#',
  '5': '####/#.../#.../###./...#/...#/###.',
  '6': '.##./#.../#.../###./#..#/#..#/.##.',
  '7': '####/...#/...#/..#./.#../.#../.#..',
  '8': '.##./#..#/#..#/.##./#..#/#..#/.##.',
  '9': '.##./#..#/#..#/.###/...#/...#/.##.',
  '!': '#/#/#/#/#/./#',
  '-': '..../..../..../####/..../..../....',
};

/// A picture in ones and noughts, [w] x [h].
class Bitmap {
  Bitmap(this.w, this.h) : d = Uint8List(w * h);
  final int w, h;
  final Uint8List d;

  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && d[y * w + x] != 0;

  /// [o] put on this one with its corner at ([x], [y]), each of its dots
  /// [k] across.
  void stamp(Bitmap o, int x, int y, {int k = 1}) {
    for (var j = 0; j < o.h * k; j++) {
      for (var i = 0; i < o.w * k; i++) {
        final px = x + i, py = y + j;
        if (o.d[(j ~/ k) * o.w + i ~/ k] != 0 &&
            px >= 0 &&
            py >= 0 &&
            px < w &&
            py < h) {
          d[py * w + px] = 1;
        }
      }
    }
  }

  /// Twice the size with the stair steps rounded (Scale2x).
  Bitmap doubled() {
    final o = Bitmap(w * 2, h * 2);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = at(x, y);
        final a = at(x, y - 1), b = at(x + 1, y);
        final c = at(x - 1, y), e = at(x, y + 1);
        void put(int i, int j, bool v) =>
            o.d[(y * 2 + j) * o.w + x * 2 + i] = v ? 1 : 0;
        put(0, 0, c == a && c != e && a != b ? a : p);
        put(1, 0, a == b && a != c && b != e ? b : p);
        put(0, 1, e == c && e != b && c != a ? c : p);
        put(1, 1, b == e && b != a && e != c ? e : p);
      }
    }
    return o;
  }

  /// Everything within [r] dots of the picture.
  Bitmap grown(int r) {
    final o = Bitmap(w, h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (d[y * w + x] == 0) continue;
        for (var j = -r; j <= r; j++) {
          for (var i = -r; i <= r; i++) {
            final px = x + i, py = y + j;
            if (px >= 0 && py >= 0 && px < w && py < h) o.d[py * w + px] = 1;
          }
        }
      }
    }
    return o;
  }
}

/// The letters and digits of [text] that there are glyphs for, in
/// capitals (spaces kept).
String pixelText(String text) => [
  for (final ch in text.toUpperCase().split(''))
    if (ch == ' ' || _glyphs.containsKey(ch)) ch,
].join().trim();

/// One glyph ([bold]: every stroke two dots wide, one dot wider).
Bitmap _glyph(String ch, bool bold) {
  final rows = _glyphs[ch]!.split('/');
  final w = rows.first.length;
  final b = Bitmap(w + (bold ? 1 : 0), rows.length);
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < w; x++) {
      if (rows[y].codeUnitAt(x) != 0x23) continue;
      b.d[y * b.w + x] = 1;
      if (bold) b.d[y * b.w + x + 1] = 1;
    }
  }
  return b;
}

/// The glyphs of [text] (see [pixelText]) and where each starts across
/// the line, and the line's width; a space is two dots.
(List<(Bitmap, int)>, int) pixelLine(String text, {bool bold = false}) {
  final out = <(Bitmap, int)>[];
  var x = 0;
  for (final ch in text.split('')) {
    if (ch == ' ') {
      x += 3;
      continue;
    }
    final g = _glyph(ch, bold);
    out.add((g, x));
    x += g.w + 1;
  }
  return (out, x == 0 ? 0 : x - 1);
}
