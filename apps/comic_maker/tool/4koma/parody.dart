/// 4koma 3, "Another Castle": an affectionate parody of 8-bit side
/// scrollers. Original characters (Max in his yellow raincoat, a frog
/// butler in a fez, a kid with a cartridge) in NES colours, the page
/// palette-locked to the NES palette. Power-ups, warp pipes, the princess
/// in another castle, a glitch, and blowing in the cartridge.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'kit.dart';

// NES colours.
const _k = 0xFF000000,
    _w = 0xFFFCFCFC,
    _sky = 0xFF3CBCFC,
    _yel = 0xFFF8B800,
    _ochre = 0xFFAC7C00,
    _skin = 0xFFFCE0A8,
    _cheek = 0xFFF87858,
    _red = 0xFFE40058,
    _brick = 0xFFE45C10,
    _brickD = 0xFF881400,
    _green = 0xFF00A800,
    _greenL = 0xFFB8F818,
    _greenD = 0xFF005800,
    _bush = 0xFF00B800,
    _grey = 0xFFBCBCBC,
    _greyD = 0xFF7C7C7C,
    _blue = 0xFF0058F8,
    _cloudS = 0xFFA4E4FC;

const _maxPal = {
  'Y': _yel,
  'D': _ochre,
  's': _skin,
  'S': _cheek,
  'k': _k,
  'w': _w,
  'r': _red,
  'b': _blue,
};

final _maxBig = [
  '......YYYY......',
  '....YYYYYYYY....',
  '...YYYYYYYYYY...',
  '..YYYYYYYYYYYY..',
  '..YYYYDDDDDDYY..',
  '..YYYDssssssDY..',
  '..YYYDswksswkD..',
  '..YYYDswksswks..',
  '..YYYDsssssss...',
  '..DYYDsSsssSs...',
  '...DYYDssssss...',
  '...DDYYDDDDDY...',
  '...YYYYYYYYYY...',
  '..YYYYYkYYYYYs..',
  '..YDYYYYYYYYss..',
  '..YDYYYkYYYYY...',
  '..YDYYYYYYYYY...',
  '..YDYYYkYYYYY...',
  '..YDDYYYYYYYY...',
  '...DDDDDDDDDD...',
  '....bb....bb....',
  '....rrr...rrr...',
  '...rrrr..rrrr...',
  '................',
];

/// Max, powered up: 0 cheerful, 1 shocked, 2 furious.
Sprite maxSprite() => gridSprite(
  [
    _maxBig,
    rowsWith(_maxBig, {
      6: '..YYYDwwksswwkD.',
      7: '..YYYDwkksswkks.',
      9: '..DYYDssskksss..',
      10: '...DYYDsskkss...',
    }),
    rowsWith(_maxBig, {
      5: '..YYYDskssskkD..',
      6: '..YYYDsskssskD..',
      9: '..DYYDskkkkks...',
    }),
  ],
  _maxPal,
  outline: _k,
);

final _maxSmall = [
  '................',
  '......YYYY......',
  '....YYYYYYYY....',
  '...YYYYYYYYYY...',
  '...YYYDDDDDDY...',
  '...YYDswksswk...',
  '...YYDswksswk...',
  '...DYDsssssss...',
  '....DDDDDDDDY...',
  '....YYYYYYYYs...',
  '...YYYYYYYYYs...',
  '...YDYYYYYYY....',
  '...DDDDDDDDD....',
  '....rr...rr.....',
  '...rrr..rrr.....',
  '................',
];

/// Small Max: 0 standing, 1 jumping with a fist up.
Sprite maxSmallSprite() => gridSprite(
  [
    _maxSmall,
    rowsWith(_maxSmall, {
      0: '............s...',
      1: '......YYYY.ss...',
      2: '....YYYYYYYYs...',
      9: '....YYYYYYYY....',
      10: '...YYYYYYYYY....',
      13: '...rr.....rr....',
      14: '..rrr.....rrr...',
    }),
  ],
  _maxPal,
  outline: _k,
);

/// The golden acorn power-up.
Sprite acornSprite() => gridSprite(
  [
    [
      '.....kk.....',
      '....DDDD....',
      '..DDRDDRDD..',
      '.DRDDRDDRDD.',
      '.DDDDDDDDDD.',
      '..YYYYYYYY..',
      '..YwYYYYYY..',
      '..YwYYYYYD..',
      '..YYYYYYYD..',
      '...YYYYYD...',
      '....YYDD....',
      '.....YD.....',
    ],
  ],
  {'D': _brickD, 'R': _brick, 'Y': _yel, 'w': _w, 'k': _k},
  outline: _k,
);

/// The frog butler in a fez and bow tie: 0 polite, 1 eyes shut.
Sprite frogSprite() {
  const rows = [
    '......rr........',
    '.....rrrr.......',
    '..GG.rrrr.GG....',
    '.GwkGGGGGGwkG...',
    '.GwkGGGGGGwkG...',
    '.GGGGGGGGGGGG...',
    '.GGkkkkkkkkGG...',
    '..GGGGGGGGGG....',
    '...LLLrrLLL.....',
    '..GLLLLrLLLG....',
    '.GGLLLLLLLLGG...',
    '.G.LLLLLLLL.G...',
    '...LLLLLLLL.....',
    '...GGG..GGG.....',
    '..GGGG..GGGG....',
    '................',
  ];
  return gridSprite(
    [
      rows,
      rowsWith(rows, {3: '.GGGGGGGGGGGG...', 4: '.GkkGGGGGGkkG...'}),
    ],
    {'r': _red, 'G': _green, 'w': _w, 'k': _k, 'L': _greenL},
    outline: _k,
  );
}

/// The kid on the rug, blowing into a cartridge (facing right).
Sprite kidSprite() => gridSprite(
  [
    [
      '........................',
      '.......hhhhh............',
      '.....hhhhhhhh...........',
      '....hhhhhhhhhh..........',
      '....hhhhhhhhhhh.........',
      '....hhhhhhhssss.........',
      '....hhhhhhsskss.........',
      '....hhhhhsssssSS.GGGGk..',
      '.....hhhssssssSSkGGGGk..',
      '.....hhsssssssSSkggggk..',
      '......sssssssssskGGGGk..',
      '.......sssssss...GGGGk..',
      '......RRWWRRWWRRssGGk...',
      '.....RRWWRRWWRRWWss.....',
      '.....RRWWRRWWRRWW.......',
      '....RRWWRRWWRRWWR.......',
      '....RRWWRRWWRRWWR.......',
      '....RRWWRRWWRRWWR.......',
      '...bbbbbbbbbbbbbbbbbbb..',
      '..bbbbbbbbbbbbbbbbbbbbb.',
      '..bbbbbbbbbbbbbbbbbbbbb.',
      '..bbbbbbbbbbbbbbbbbbbbb.',
      '...bbbbbbbbbbbbbbbbaaa..',
      '........................',
    ],
  ],
  {
    'h': _brickD,
    's': _skin,
    'S': _cheek,
    'k': _k,
    'G': _grey,
    'g': _greyD,
    'R': _red,
    'W': _w,
    'b': _blue,
    'a': _w,
  },
  outline: _k,
);

/// A wood-cased TV with the game on: blue sky, a strip of bricks and a
/// tiny Max in the middle.
Sprite tvSprite() {
  const w = 40, h = 34;
  final s = Sprite.blank(w, h);
  final c = Canvas(s.cel(0, 0), w, h);
  c.rect(0, 0, w - 1, h - 5, _k, filled: true);
  c.rect(1, 1, w - 2, h - 6, _brickD, filled: true);
  c.rect(2, 2, w - 3, 3, _brick);
  c.rect(3, 3, 28, h - 9, _k, filled: true);
  c.rect(4, 4, 27, h - 10, _sky, filled: true);
  c.rect(4, h - 14, 27, h - 10, _brick, filled: true);
  c.line(4, h - 14, 27, h - 14, _k);
  c.line(4, h - 12, 27, h - 12, _brickD);
  // Tiny Max.
  c.rect(14, 12, 18, 19, _yel, filled: true);
  c.rect(15, 13, 17, 15, _skin, filled: true);
  c.plot(16, 14, _k);
  c.rect(14, 20, 15, 20, _red, filled: true);
  c.rect(17, 20, 18, 20, _red, filled: true);
  // Knobs and grille.
  c.ellipse(31, 5, 35, 9, _grey, filled: true);
  c.ellipse(31, 12, 35, 16, _grey, filled: true);
  for (var y = 19; y < h - 8; y += 2) {
    c.line(31, y, 36, y, _k);
  }
  // Feet.
  c.rect(3, h - 4, 6, h - 1, _k, filled: true);
  c.rect(w - 7, h - 4, w - 4, h - 1, _k, filled: true);
  return s;
}

/// The console on the rug.
Sprite consoleSprite() => gridSprite(
  [
    [
      '..................',
      '.GGGGGGGGGGGGGGGG.',
      '.GgggggggggggggG..',
      '.GGGGGGGGGGGGGGGG.',
      '.GkkkkkkkGGGrGrGG.',
      '.GGGGGGGGGGGGGGGG.',
    ],
  ],
  {'G': _grey, 'g': _greyD, 'k': _k, 'r': _red},
  outline: _k,
);

// --------------------------------------------------------------- worlds

Uint32List _brickTile() => tile(16, (c) {
  c.rect(0, 0, 15, 15, _brick, filled: true);
  for (final y in [0, 4, 8, 12]) {
    c.line(0, y, 15, y, _k);
  }
  for (var row = 0; row < 4; row++) {
    final x = row.isEven ? 7 : 15;
    c.line(x, row * 4, x, row * 4 + 3, _k);
    c.line(
      row.isEven ? 0 : 8,
      row * 4 + 1,
      row.isEven ? 6 : 14,
      row * 4 + 1,
      0xFFFCA044,
    );
  }
});

Uint32List _groundTile() => tile(16, (c) {
  c.rect(0, 0, 15, 15, _brick, filled: true);
  c.rect(0, 0, 15, 1, _greenL, filled: true);
  c.rect(0, 2, 15, 2, _green, filled: true);
  c.line(0, 9, 15, 9, _brickD);
  for (final x in [3, 11]) {
    c.line(x, 3, x, 8, _brickD);
  }
  c.line(7, 10, 7, 15, _brickD);
  c.plot(5, 5, 0xFFFCA044);
  c.plot(13, 12, 0xFFFCA044);
});

Uint32List _blockTile({bool used = false}) => tile(16, (c) {
  c.rect(0, 0, 15, 15, _k, filled: true);
  c.rect(1, 1, 14, 14, used ? _ochre : _yel, filled: true);
  for (final (x, y) in [(2, 2), (13, 2), (2, 13), (13, 13)]) {
    c.plot(x, y, _k);
  }
  if (!used) {
    // An exclamation mark, not a question mark.
    c.rect(7, 3, 8, 9, _brickD, filled: true);
    c.rect(7, 11, 8, 12, _brickD, filled: true);
    c.line(1, 1, 14, 1, 0xFFFCA044);
  }
});

Uint32List _skyTile() =>
    tile(16, (c) => c.rect(0, 0, 15, 15, _sky, filled: true));

/// Pipe (2 tiles wide): lip and body, left and right halves.
Uint32List _pipe(bool lip, bool left) => tile(16, (c) {
  c.rect(0, 0, 15, 15, _sky, filled: true);
  final x0 = left ? (lip ? 0 : 2) : 0, x1 = left ? 15 : (lip ? 15 : 13);
  c.rect(x0, 0, x1, 15, _green, filled: true);
  if (left) {
    c.line(x0, 0, x0, 15, _k);
    c.rect(x0 + 2, 0, x0 + 3, 15, _greenL, filled: true);
  } else {
    c.line(x1, 0, x1, 15, _k);
    c.rect(x1 - 4, 0, x1 - 1, 15, _greenD, filled: true);
  }
  if (lip) {
    c.line(0, 0, 15, 0, _k);
    c.line(0, 15, 15, 15, _k);
  }
});

/// A cloud (3 tiles wide) or a bush, drawn once and cut into tiles.
Map<String, Uint32List> _puffs(String keys, int fill, int shade, int base) {
  final px = Uint32List(48 * 16);
  final c = Canvas(px, 48, 16);
  c.rect(0, 0, 47, 15, base, filled: true);
  c.ellipse(2, 5, 20, 15, _k, filled: true);
  c.ellipse(12, 0, 34, 15, _k, filled: true);
  c.ellipse(26, 4, 45, 15, _k, filled: true);
  c.ellipse(3, 6, 19, 15, fill, filled: true);
  c.ellipse(13, 1, 33, 15, fill, filled: true);
  c.ellipse(27, 5, 44, 15, fill, filled: true);
  c.ellipse(16, 4, 22, 9, shade, filled: true);
  c.ellipse(17, 4, 23, 8, fill, filled: true);
  return {for (var i = 0; i < 3; i++) keys[i]: cutTile(px, 48, i * 16, 0, 16)};
}

Map<String, Uint32List> _worldTiles() => {
  '.': _skyTile(),
  'G': _groundTile(),
  'B': _brickTile(),
  '!': _blockTile(),
  'u': _blockTile(used: true),
  '[': _pipe(true, true),
  ']': _pipe(true, false),
  '{': _pipe(false, true),
  '}': _pipe(false, false),
  ..._puffs('abc', _w, _cloudS, _sky),
  ..._puffs('xyz', _bush, _green, _sky),
};

TileMap worldMap() => tileMapOf(16, _worldTiles(), [
  '..abc.......abc.',
  '....Bu!B.....[].',
  '.xyz.........{}.',
  'GGGGGGGGGGGGGGGG',
]);

/// The same world, garbled: tiles from the wrong places, torn rows, junk.
TileMap glitchMap() {
  final good = worldMap();
  final tiles = [...good.tileSet.tiles];
  final rnd = math.Random(8);
  // Junk tiles: stripes of whatever colours.
  for (var j = 0; j < 4; j++) {
    final t = Uint32List(256);
    final cols = [_sky, _brick, _k, _red, _yel, _green, _w];
    for (var y = 0; y < 16; y++) {
      final a = cols[rnd.nextInt(cols.length)];
      final b = cols[rnd.nextInt(cols.length)];
      final split = rnd.nextInt(16);
      for (var x = 0; x < 16; x++) {
        t[y * 16 + x] = x < split ? a : b;
      }
    }
    tiles.add(t);
  }
  final set = TileSet(16, tiles);
  final m = TileMap(good.cols, good.rows, set);
  for (var r = 0; r < good.rows; r++) {
    for (var c = 0; c < good.cols; c++) {
      var t = good.get(c, r);
      final roll = rnd.nextDouble();
      if (roll < 0.25) {
        t = 1 + rnd.nextInt(tiles.length - 1);
      } else if (roll < 0.4) {
        t = good.get((c + 5) % good.cols, (r + 1) % good.rows);
      }
      m.set(c, r, t);
    }
  }
  return m;
}

/// Max with his rows torn sideways and a few colours swapped.
Sprite maxGlitchSprite() {
  final s = maxSprite();
  final w = s.width, h = s.height;
  final src = s.flatten(2);
  final out = Uint32List(w * h);
  final shifts = {3: 3, 4: 3, 5: 3, 12: -4, 13: -4, 19: 2, 20: 2};
  for (var y = 0; y < h; y++) {
    final d = shifts[y] ?? 0;
    for (var x = 0; x < w; x++) {
      final sx = x - d;
      if (sx < 0 || sx >= w) continue;
      var c = src[y * w + sx];
      if (y >= 12 && y <= 15 && c == _yel) c = _red;
      out[y * w + x] = c;
    }
  }
  return spriteOf(w, h, out);
}

/// The castle hall: grey blocks, a dark doorway, a red carpet.
TileMap castleMap() {
  Uint32List wall() => tile(16, (c) {
    c.rect(0, 0, 15, 15, _greyD, filled: true);
    c.line(0, 0, 15, 0, _k);
    c.line(0, 8, 15, 8, _k);
    c.line(4, 0, 4, 7, _k);
    c.line(12, 8, 12, 15, _k);
    c.line(0, 1, 3, 1, _grey);
    c.line(5, 1, 15, 1, _grey);
    c.line(0, 9, 11, 9, _grey);
  });
  Uint32List floor() => tile(16, (c) {
    c.rect(0, 0, 15, 15, _grey, filled: true);
    c.rect(0, 0, 15, 15, _k);
    c.line(1, 1, 14, 1, _w);
    c.line(1, 1, 1, 14, _w);
    c.line(14, 2, 14, 14, _greyD);
    c.line(2, 14, 14, 14, _greyD);
  });
  Uint32List carpet() => tile(16, (c) {
    c.rect(0, 0, 15, 15, _red, filled: true);
    c.line(0, 1, 15, 1, _yel);
    c.line(0, 14, 15, 14, _yel);
  });
  Uint32List window(bool top) => tile(16, (c) {
    c.rect(0, 0, 15, 15, _greyD, filled: true);
    if (top) {
      c.ellipse(3, 2, 12, 15, _k, filled: true);
    } else {
      c.rect(3, 0, 12, 12, _k, filled: true);
      c.line(3, 13, 12, 13, _grey);
    }
    c.plot(6, top ? 8 : 4, _w);
  });
  Uint32List torch() => tile(16, (c) {
    c.rect(0, 0, 15, 15, _greyD, filled: true);
    c.line(0, 8, 15, 8, _k);
    c.rect(7, 8, 8, 13, _brickD, filled: true);
    c.ellipse(5, 2, 10, 9, _brick, filled: true);
    c.ellipse(6, 4, 9, 8, _yel, filled: true);
  });
  return tileMapOf(
    16,
    {
      'W': wall(),
      'F': floor(),
      'C': carpet(),
      'n': window(true),
      'N': window(false),
      'T': torch(),
    },
    ['WnWWTWWWnWWW', 'WNWWWWWTNWWW', 'WWWWWWWWWWWW', 'CCCCCCCCCCCC'],
  );
}

/// The living room: wallpaper, a window, a rug.
({int w, int h, Uint32List px}) roomPicture() {
  const w = 160, h = 60;
  final p = Uint32List(w * h);
  final c = Canvas(p, w, h);
  c.rect(0, 0, w - 1, h - 1, 0xFFF0D0B0, filled: true);
  for (var x = 4; x < w; x += 8) {
    c.line(x, 0, x, 40, 0xFFFCE0A8);
  }
  // Window with the evening outside.
  c.rect(64, 6, 100, 30, _k, filled: true);
  c.rect(65, 7, 99, 29, 0xFF6844FC, filled: true);
  c.rect(65, 20, 99, 29, 0xFF9878F8, filled: true);
  c.ellipse(86, 10, 92, 16, _yel, filled: true);
  c.line(82, 7, 82, 29, _k);
  c.line(65, 18, 99, 18, _k);
  c.rect(60, 4, 63, 34, _red, filled: true);
  c.rect(101, 4, 104, 34, _red, filled: true);
  // Skirting board and floor.
  c.rect(0, 40, w - 1, 42, _brickD, filled: true);
  c.rect(0, 43, w - 1, h - 1, _ochre, filled: true);
  for (var y = 46; y < h; y += 4) {
    c.line(0, y, w - 1, y, 0xFF881400);
  }
  // Rug.
  c.ellipse(4, 46, 96, h + 6, 0xFF00A844, filled: true);
  c.ellipse(10, 49, 90, h + 3, 0xFF58D854, filled: true);
  return (w: w, h: h, px: p);
}

// ----------------------------------------------------------------- page

const _maxFace = IRect(5, 4, 10, 8);
const _frogFace = IRect(1, 2, 14, 7);
const _kidFace = IRect(8, 3, 9, 10);

Koma parodyKoma() {
  final k = Koma('Another Castle');
  k.editor.setPalette(builtInPalettes.firstWhere((p) => p.name == 'NES'));
  k.art('max', Art.sprite('Max', maxSprite()));
  k.art('maxSmall', Art.sprite('Max (small)', maxSmallSprite()));
  k.art('maxGlitch', Art.sprite('Max (glitched)', maxGlitchSprite()));
  k.art('acorn', Art.sprite('Golden acorn', acornSprite()));
  k.art('frog', Art.sprite('Frog butler', frogSprite()));
  k.art('kid', Art.sprite('Kid', kidSprite()));
  k.art('tv', Art.sprite('TV', tvSprite()));
  k.art('console', Art.sprite('Console', consoleSprite()));
  k.art('world', Art.tileMap('World 8-1', worldMap()));
  k.art('glitch', Art.tileMap('World 8-1 (glitched)', glitchMap()));
  k.art('castle', Art.tileMap('Castle hall', castleMap()));
  final room = roomPicture();
  k.art('room', Art.picture('Living room', room.w, room.h, room.px));

  void black(int p, String text, {required int cx, required int cy}) =>
      k.letter(
        p,
        LetterKind.caption,
        text,
        cx: cx,
        cy: cy,
        textColor: _w,
        fill: _k,
        outline: _w,
        wrap: 200,
      );

  // 1 (ki): a power-up from the block.
  // Map rows at ×2 from y = -4: clouds, blocks (28-60), air, ground (92).
  k.background(
    0,
    kind: BackgroundKind.tileMap,
    asset: 'world',
    scale: 2,
    dx: -8,
    dy: -4,
  );
  // The block just hit is column 5 of the map: x = 5 * 32 - 8 = 152.
  k.sprite(0, 'maxSmall', x: 150, y: 58, frame: 1, face: _maxFace);
  k.sprite(0, 'acorn', x: 154, y: 0, scale: 2);
  k.letter(0, LetterKind.sfx, 'BONK!', cx: 120, cy: 34, size: 2);
  black(0, 'WORLD 8-1', cx: 36, cy: 12);
  k.say(
    0,
    'A golden acorn! Hang on, Princess!',
    cx: 250,
    cy: 56,
    tx: 188,
    ty: 60,
    wrap: 90,
  );

  // 2 (sho): the castle.
  k.background(
    1,
    kind: BackgroundKind.tileMap,
    asset: 'castle',
    scale: 2,
    dx: 0,
    dy: -4,
  );
  k.sprite(1, 'max', x: 64, y: 100 - 50, frame: 1, face: _maxFace);
  k.sprite(1, 'frog', x: 220, y: 100 - 34, flip: true, face: _frogFace);
  k.say(
    1,
    'Thank you, Max! But your princess is in another castle!',
    cx: 214,
    cy: 26,
    tx: 236,
    ty: 60,
    wrap: 130,
  );
  k.say(1, '...Again?', cx: 60, cy: 24, tx: 82, ty: 46, wrap: 80);

  // 3 (ten): Max has had enough. So has the game.
  k.background(
    2,
    kind: BackgroundKind.tileMap,
    asset: 'glitch',
    scale: 2,
    dx: -40,
    dy: -4,
  );
  k.sprite(2, 'maxGlitch', x: 120, y: 92 - 50, face: _maxFace);
  k.say(
    2,
    "That's EIGHT castles! I QUIT!",
    cx: 236,
    cy: 30,
    tx: 156,
    ty: 52,
    wrap: 100,
  );
  k.letter(2, LetterKind.sfx, 'BZZT', cx: 60, cy: 40, size: 3);

  // 4 (ketsu): the oldest fix there is.
  k.background(
    3,
    kind: BackgroundKind.picture,
    asset: 'room',
    scale: 2,
    dx: -4,
    dy: 115 - 120,
  );
  k.sprite(3, 'tv', x: 220, y: 115 - 80, face: const IRect(14, 12, 5, 9));
  k.sprite(3, 'console', x: 156, y: 92, scale: 2);
  k.sprite(3, 'kid', x: 40, y: 115 - 60, face: _kidFace);
  k.letter(
    3,
    LetterKind.sfx,
    'FWOOO',
    cx: 132,
    cy: 64,
    size: 2,
    textColor: _w,
    outline: _blue,
  );
  k.say(
    3,
    'Ew, gross! ...Fine. ONE more castle.',
    cx: 222,
    cy: 22,
    tx: 250,
    ty: 50,
    wrap: 120,
  );
  return k;
}
