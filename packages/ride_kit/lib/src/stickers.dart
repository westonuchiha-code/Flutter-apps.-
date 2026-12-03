/// Stickers and decals: our own little pictures, word labels, the
/// characters' prints (character_kit's `PrintArt` ids) and pictures
/// handed in by the app (Asset Locker pictures), each sampled where an
/// [ItemDecal] puts it.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart' show printArt, PrintArt;

import 'design.dart';
import 'pix.dart';

/// A picture handed to the builder for a decal whose art is its id
/// (ARGB, not premultiplied; clear where its alpha is under half).
class RidePicture {
  const RidePicture(this.width, this.height, this.pixels);
  final int width, height;
  final Uint32List pixels;
}

/// Something a decal can show: a colour at (u, v) (0..1 across and
/// down), or null where it is clear.
abstract class StickerArt {
  const StickerArt();

  /// Width over height.
  double get aspect => 1;
  int? at(double u, double v, bool fine);
}

/// One of our own stickers, drawn on a 16 x 16 grid (finer for the
/// clean look), with a black outline round its shape.
class DrawnSticker extends StickerArt {
  const DrawnSticker(this.id, this.label, this._shape, this._fill);
  final String id, label;
  final bool Function(double x, double y) _shape;
  final int Function(double x, double y) _fill;

  @override
  int? at(double u, double v, bool fine) {
    final n = fine ? 64 : 16;
    final x = ((u * n).floor() + 0.5) * 16 / n,
        y = ((v * n).floor() + 0.5) * 16 / n;
    if (_shape(x, y)) return _fill(x, y);
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (_shape(x + dx * 0.9, y + dy * 0.9)) return inkBlack;
    }
    return null;
  }
}

const _yellow = 0xFFFFD21F, _red = 0xFFFF3B6B, _teal = 0xFF19B5C8;
const _pink = 0xFFFF7ACB, _lime = 0xFFB6F032, _violet = 0xFF7A3FE0;
const _orange = 0xFFFF7A1A, _green = 0xFF1FCB8B;

bool _petals(double x, double y) {
  for (var p = 0; p < 5; p++) {
    final a = p * math.pi * 2 / 5;
    if (inEllipse(
      x,
      y,
      8 + math.sin(a) * 3.6,
      8 - math.cos(a) * 3.6,
      2.7,
      2.7,
    )) {
      return true;
    }
  }
  return inEllipse(x, y, 8, 8, 2, 2);
}

bool _ringed(double x, double y) {
  final a = (x - 8) * 0.94 + (y - 8) * 0.34,
      b = (-(x - 8) * 0.34 + (y - 8) * 0.94) * 3;
  final r = math.sqrt(a * a + b * b);
  return inEllipse(x, y, 8, 8, 4.3, 4.3) || (r > 5.6 && r < 7.4);
}

bool _drip(double x, double y) =>
    inEllipse(x, y, 8, 5.5, 6.2, 3.6) ||
    (x > 2.8 && x < 5.2 && y > 5 && y < 11) ||
    (x > 6.8 && x < 9.4 && y > 5 && y < 14.2) ||
    (x > 10.8 && x < 12.8 && y > 5 && y < 9.6);

bool _cherry(double x, double y) =>
    inEllipse(x, y, 5, 11.4, 2.9, 2.9) ||
    inEllipse(x, y, 11.2, 11.8, 2.9, 2.9) ||
    toLine(x, y, 5, 9, 9, 2.6) < 0.55 ||
    toLine(x, y, 11.2, 9.4, 9, 2.6) < 0.55 ||
    inEllipse(x, y, 11.6, 3.6, 2.6, 1.4);

/// Our own stickers, by id.
final rideStickers = <DrawnSticker>[
  DrawnSticker(
    'star',
    'Star',
    (x, y) => inStar(x, y, 8, 8.6, 6.8),
    (x, y) => _yellow,
  ),
  DrawnSticker(
    'heart',
    'Heart',
    (x, y) => inHeart(x, y, 8, 8, 5.2),
    (x, y) => inEllipse(x, y, 5.6, 5.8, 1.2, 1) ? paperWhite : _red,
  ),
  DrawnSticker(
    'bolt',
    'Lightning',
    (x, y) => inPoly(x, y, const [
      (9.5, 1),
      (3.8, 9.2),
      (7.4, 9.2),
      (5.8, 15),
      (12.4, 6.4),
      (8.8, 6.4),
      (11, 1),
    ]),
    (x, y) => _yellow,
  ),
  DrawnSticker(
    'eye',
    'Eye',
    (x, y) =>
        inEllipse(x, y, 8, 9.6, 6.8, 5) && inEllipse(x, y, 8, 6.4, 6.8, 5),
    (x, y) => inEllipse(x, y, 7.2, 7.2, 0.8, 0.8)
        ? paperWhite
        : inEllipse(x, y, 8, 8, 1.3, 1.3)
        ? inkBlack
        : inEllipse(x, y, 8, 8, 2.9, 2.9)
        ? _teal
        : paperWhite,
  ),
  DrawnSticker(
    'flower',
    'Flower',
    _petals,
    (x, y) => inEllipse(x, y, 8, 8, 2, 2) ? _yellow : _pink,
  ),
  DrawnSticker('smiley', 'Smiley', (x, y) => inEllipse(x, y, 8, 8, 6.4, 6.4), (
    x,
    y,
  ) {
    if (inEllipse(x, y, 5.8, 6.4, 0.9, 1.4) ||
        inEllipse(x, y, 10.2, 6.4, 0.9, 1.4)) {
      return inkBlack;
    }
    final d = math.sqrt((x - 8) * (x - 8) + (y - 7.4) * (y - 7.4));
    return y > 9 && (d - 3.6).abs() < 0.6 ? inkBlack : _yellow;
  }),
  DrawnSticker(
    'flame',
    'Flame',
    (x, y) =>
        inEllipse(x, y, 8, 10.2, 4.3, 4.6) ||
        inPoly(x, y, const [(4.2, 8.6), (8.8, 1.2), (11.8, 8.6)]),
    (x, y) => inEllipse(x, y, 8, 11.2, 2.2, 2.9) ? _yellow : _orange,
  ),
  DrawnSticker(
    'planet',
    'Planet',
    _ringed,
    (x, y) => inEllipse(x, y, 8, 8, 4.3, 4.3)
        ? (y > 8.6 ? 0xFF5A2CB0 : _violet)
        : paperWhite,
  ),
  DrawnSticker(
    'checks',
    'Checks',
    (x, y) => inEllipse(x, y, 8, 8, 6.4, 6.4),
    (x, y) =>
        ((x / 3.2).floor() + (y / 3.2).floor()).isEven ? inkBlack : paperWhite,
  ),
  DrawnSticker(
    'skull',
    'Little skull',
    (x, y) =>
        inEllipse(x, y, 8, 7, 5.2, 4.8) ||
        (x > 5.4 && x < 10.6 && y > 9 && y < 13.4),
    (x, y) =>
        inEllipse(x, y, 5.9, 7.4, 1.5, 1.7) ||
            inEllipse(x, y, 10.1, 7.4, 1.5, 1.7) ||
            (y > 11.2 && ((x - 5.4) % 1.75) < 0.5)
        ? inkBlack
        : paperWhite,
  ),
  DrawnSticker(
    'cherry',
    'Cherries',
    _cherry,
    (x, y) => y < 9.2 && !inEllipse(x, y, 5, 11.4, 2.9, 2.9)
        ? _green
        : inEllipse(x, y, 4.2, 10.4, 0.8, 0.8) ||
              inEllipse(x, y, 10.4, 10.8, 0.8, 0.8)
        ? paperWhite
        : _red,
  ),
  DrawnSticker('drip', 'Drip', _drip, (x, y) => _lime),
];

/// A decal art id for a word label ('word:ZORBO'; our chunky capitals
/// and digits, up to ten).
const wordSticker = 'word:';

class _Label extends StickerArt {
  _Label(String text)
    : text = text.length > 10 ? text.substring(0, 10) : text,
      ink =
          _labelInks[text.codeUnits.fold(0, (a, c) => a + c) %
              _labelInks.length];
  final String text;
  final (int, int) ink;
  static const _labelInks = [
    (_yellow, inkBlack),
    (_red, paperWhite),
    (inkBlack, _lime),
    (_teal, paperWhite),
    (paperWhite, _violet),
    (_orange, inkBlack),
  ];
  int get _cols => textCells(text) + 4;

  @override
  double get aspect => _cols / 9;

  @override
  int? at(double u, double v, bool fine) {
    final x = u * _cols, y = v * 9;
    if (x < 0.5 || y < 0.5 || x > _cols - 0.5 || y > 8.5) return inkBlack;
    return textInk(text, x - 2, y - 2) ? ink.$2 : ink.$1;
  }
}

class _Print extends StickerArt {
  const _Print(this.art);
  final PrintArt art;

  @override
  double get aspect => art.w / art.h;

  @override
  int? at(double u, double v, bool fine) {
    final i = art.at(u, v, fine);
    if (i == 255 || i >= art.palette.length) return null;
    // Only what is printed: where the cloth showed, the deck does.
    final role = i < art.roles.length ? art.roles[i] : 'i';
    return role == 'i' || role == 'k' ? 0xFF000000 | art.palette[i] : null;
  }
}

class _Picture extends StickerArt {
  const _Picture(this.p);
  final RidePicture p;

  @override
  double get aspect => p.width / p.height;

  @override
  int? at(double u, double v, bool fine) {
    final x = (u * p.width).floor().clamp(0, p.width - 1),
        y = (v * p.height).floor().clamp(0, p.height - 1);
    final c = p.pixels[y * p.width + x];
    return (c >> 24) & 255 < 128 ? null : 0xFF000000 | c;
  }
}

/// The art a decal's id names: a picture handed in, one of ours, a word
/// label, or a character print; null if nothing has that id (the decal
/// is then left off).
StickerArt? stickerArt(String id, Map<String, RidePicture> pictures) {
  final own = pictures[id];
  if (own != null && own.width > 0 && own.height > 0) return _Picture(own);
  for (final s in rideStickers) {
    if (s.id == id) return s;
  }
  if (id.startsWith(wordSticker)) {
    final text = id.substring(wordSticker.length).trim();
    return text.isEmpty ? null : _Label(text);
  }
  final print = printArt(id);
  return print == null ? null : _Print(print);
}

/// A decal ready to be sampled on a surface [texelsWide] x [texelsLong]
/// texels standing for [metresWide] x [metresLong].
class DecalStamp {
  DecalStamp(
    ItemDecal d,
    this.art, {
    required double texelsWide,
    required double texelsLong,
    required double metresWide,
    required double metresLong,
  }) : _cx = d.u * texelsWide,
       _cy = d.v * texelsLong,
       _mx = metresWide / texelsWide,
       _my = metresLong / texelsLong,
       _cos = math.cos(d.turn),
       _sin = math.sin(d.turn),
       _mirror = d.mirror,
       // Its longer side is [ItemDecal.size] of the surface's width.
       _w = d.size * metresWide * (art.aspect >= 1 ? 1 : art.aspect),
       _h = d.size * metresWide / (art.aspect >= 1 ? art.aspect : 1);
  final StickerArt art;
  final double _cx, _cy, _mx, _my, _cos, _sin, _w, _h;
  final bool _mirror;

  /// Its colour at the texel point ([x], [y]), or null off it.
  int? at(double x, double y, bool fine) {
    final dx = (x - _cx) * _mx, dy = (y - _cy) * _my;
    var u = (dx * _cos + dy * _sin) / _w + 0.5;
    final v = (-dx * _sin + dy * _cos) / _h + 0.5;
    if (u < 0 || u >= 1 || v < 0 || v >= 1) return null;
    if (_mirror) u = 1 - u;
    return art.at(u, v, fine);
  }
}
