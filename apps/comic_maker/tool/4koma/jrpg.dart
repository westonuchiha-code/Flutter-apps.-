/// 4koma 1, "Save Point": a JRPG party (hero, mage, healer) at the final
/// boss's door, and a hero who cannot stop saving. Original characters,
/// 16×24 sprites like a 16-bit RPG's, a dungeon tile map.
library;

import 'dart:typed_data';

import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'kit.dart';

const _o = 0xFF1C1424; // outline
const _skin = {
  's': 0xFFF6CDA6,
  'S': 0xFFD8967C,
  'k': 0xFF2A1E36,
  'w': 0xFFFAF8F0,
  'z': 0xFF7FD4FF, // sweat
};

final _heroRows = [
  '........h..h....',
  '......hhhhhh.h..',
  '.....hlllhhhhh..',
  '....hhllhhhhhhh.',
  '...hhhhhhhhhhhh.',
  '..hhhhhhhhhhhhh.',
  '..hhhhhhshhshh..',
  '..hhhhhssssssh..',
  '...hhhsskssks...',
  '...hhhsskssks...',
  '....hhsssssss...',
  '.....hSssssS....',
  '.....rrrrrrrr...',
  '....rRRbbbbbRr..',
  '...rR.bbBbbbbss.',
  '..rR..bbBbbbbss.',
  '......bbBbbbb...',
  '......yyyyyyy...',
  '......bbBbbbb...',
  '......ppppppp...',
  '......ppp.ppp...',
  '......ppp.ppp...',
  '.....PPPP.PPPP..',
  '................',
];

Sprite heroSprite() => gridSprite(
  [
    _heroRows,
    // Surprised: open mouth, sweat drop.
    rowsWith(_heroRows, {
      0: '........h..h..z.',
      1: '......hhhhhh.hz.',
      2: '.....hlllhhhhhz.',
      10: '....hhsssskss...',
      11: '.....hSssksS....',
    }),
    // Happy: eyes shut, smiling.
    rowsWith(_heroRows, {
      8: '...hhhsssssss...',
      9: '...hhhskkskks...',
      10: '....hhsSsssSs...',
    }),
  ],
  {
    ..._skin,
    'h': 0xFF9A5A2E,
    'l': 0xFFD08C4C,
    'r': 0xFFD8443C,
    'R': 0xFF8E2430,
    'b': 0xFF3E78D0,
    'B': 0xFF26468C,
    'y': 0xFFE8B83E,
    'm': 0xFFB8C2D8,
    'p': 0xFF6A4A32,
    'P': 0xFF3A2818,
  },
  outline: _o,
);

final _mageRows = [
  '..........cc....',
  '.........ccC....',
  '........cccC....',
  '.......ccccCC...',
  '......cccccCC...',
  '.....gggggggg...',
  'cccccccccccccccc',
  '..CCaaasssssCCC.',
  '...aaassssssa...',
  '...aasskssksa...',
  '...aasskssksa...',
  '...aaassssssa...',
  '....aaaSssSa....',
  '.....vvvvvvv....',
  '....vvVvvvvvv.t.',
  '...vvVvvvvvvsst.',
  '...vvVvvvvvvsst.',
  '...vvVvvvvvvv.t.',
  '..vvvVvvvvvvv.t.',
  '..vvVvvvvvvvvvt.',
  '.vvvVvvvvvvvvvt.',
  '.vvVvvvvvvvvvvt.',
  '....PP...PP...t.',
  '..............t.',
];

Sprite mageSprite() => gridSprite(
  [
    _mageRows,
    // Unimpressed: flat lids over the eyes, flat mouth.
    rowsWith(_mageRows, {
      9: '...aaskksskksa..',
      10: '...aasskssksa...',
      11: '...aaasskkssa...',
    }),
    // Startled.
    rowsWith(_mageRows, {
      7: '..CCaaasssssCCCz',
      8: '...aaassssssa..z',
      11: '...aaassskssa...',
    }),
  ],
  {
    ..._skin,
    'c': 0xFF6A3E9E,
    'C': 0xFF3E2266,
    'g': 0xFFE8B83E,
    'a': 0xFF9CE0D6,
    'v': 0xFF8A56C8,
    'V': 0xFF573488,
    't': 0xFF8C5A36,
    'P': 0xFF3A2818,
  },
  outline: _o,
);

final _healerRows = [
  '..............y.',
  '......wwwww..y.y',
  '.....wwwwwwww.y.',
  '....wwwWwwwwww.n',
  '...wwwWffffffw.n',
  '...wwWffffffff.n',
  '...wwfffsfffsf.n',
  '...wwffssssssf.n',
  '...wwfsskssksf.n',
  '...wwfsskssksf.n',
  '...wwffsssssss.n',
  '...wwwffSsssS..n',
  '...wwwwwwwwwww.n',
  '..wwwwwwgwwwwwsn',
  '..wwWwwwgwwwwwsn',
  '..wwWwwwgwwwww.n',
  '..wwWwwwgwwwww.n',
  '.wwWwwwwgwwwwwwn',
  '.wwWwwwwgwwwwwwn',
  '.wwWwwwwgwwwwwwn',
  'wwwWwwwwgwwwwwwn',
  'wwWwwwwwgwwwwwwn',
  '....PP...PP....n',
  '...............n',
];

Sprite healerSprite() => gridSprite(
  [
    _healerRows,
    // Startled.
    rowsWith(_healerRows, {
      0: '..............yz',
      1: '......wwwww..y.z',
      11: '...wwwffSsksS..n',
    }),
    // Weary half-lidded eyes.
    rowsWith(_healerRows, {8: '...wwfskkskksf.n', 9: '...wwfsskssksf.n'}),
  ],
  {
    ..._skin,
    'w': 0xFFF6F4FA,
    'W': 0xFFB8B0D8,
    'f': 0xFFF2D46A,
    'g': 0xFFE8B83E,
    'y': 0xFFF0CC48,
    'n': 0xFF9A6A40,
    'P': 0xFF6A5040,
  },
  outline: _o,
);

final _lordRows = [
  '..b..................b..',
  '..bb................bb..',
  '...bb..............bb...',
  '...bbb...xxxxxx...bbb...',
  '....bbbxxxxxxxxxxbbb....',
  '.....bbxxxxxxxxxxbb.....',
  '......xxxqqqqqqxxx......',
  '......xxqqqqqqqqxx......',
  '......xqqYYqqqYYqqx.....',
  '......xqqkYqqqkYqqx.....',
  '......xqqqqqqqqqqqx.....',
  '.......qqqqqQqqqqq......',
  '.......qqqqkkkkqqq......',
  '........qqqqqqqqq.......',
  '.....RRRRyyqqqyyRRRR....',
  '...RRRRRaayyyyyaaRRRRR..',
  '..RRRxxaaaaaaaaaaaxxRRR.',
  '..RRxxaAaaayaaaaAaaxxRR.',
  '..RRxqqAaaayaaaaAaqqxRR.',
  '.RRRxqqAaaaaaaaaAaqqxRRR',
  '.RRxxqqAAaaaaaaAAaqqxxRR',
  '.RRxx..yyyyyyyyyy...xxRR',
  '.RRxx..AAaaaaaaAA...xxRR',
  '.RRxx..AAaaaaaaAA...xxRR',
  'RRRxx..AAaa..aaAA...xxRR',
  'RRxxx..AAaa..aaAA...xxxR',
  'RRxxx..AAaa..aaAA...xxxR',
  'RRxxx..AAaa..aaAA...xxxR',
  'RRxxx.xxxxx..xxxxx..xxxR',
  'RRxxxxxxxxx..xxxxxxxxxxR',
  'RRxxxxxxxxx..xxxxxxxxxxR',
  '........................',
];

/// The Demon Lord: horns, cape, tired eyes of a boss kept waiting.
Sprite lordSprite() => gridSprite(
  [
    _lordRows,
    // Thinking it over (eyes to the side, mouth small).
    rowsWith(_lordRows, {
      8: '......xqqqYYqqqYYqx.....',
      9: '......xqqqYkqqqYkqx.....',
      12: '.......qqqqqkkqqqq......',
    }),
  ],
  {
    'b': 0xFFE8DCC0,
    'x': 0xFF241C30,
    'q': 0xFF8E9CC0,
    'Q': 0xFF66749C,
    'Y': 0xFFFFE24A,
    'k': 0xFF1A1220,
    'R': 0xFF9A1E2E,
    'a': 0xFF4E3C6E,
    'A': 0xFF332650,
    'y': 0xFFE8B83E,
  },
  outline: _o,
);

/// The save crystal, slowly glowing (3 frames).
Sprite crystalSprite() {
  const rows = [
    '.....c......',
    '....cLc.....',
    '....cLc.....',
    '...cLLcC....',
    '...cLccC....',
    '..cLLccCC...',
    '..cLcccCC...',
    '.cLLcccCCC..',
    '.cLccccCCC..',
    'cLLccccCCCD.',
    '.cLcccCCCD..',
    '.cLcccCCCD..',
    '..cLccCCD...',
    '..cLcCCD....',
    '...cLCD.....',
    '...cCCD.....',
    '....cD......',
    '....cD......',
    '.....D......',
    '............',
  ];
  Map<String, int> pal(double glow) => {
    'L': shade(0xFF9FF0FF, glow),
    'c': shade(0xFF48C8F0, glow * 0.8),
    'C': shade(0xFF2A84D0, glow * 0.6),
    'D': shade(0xFF1C4C9C, glow * 0.4),
  };
  final frames = [
    for (final g in [0.0, 0.35, 0.7]) gridSprite([rows], pal(g), outline: _o),
  ];
  final s = frames.first;
  for (var f = 1; f < frames.length; f++) {
    s.addFrame(copy: false);
    s.cel(f, 0).setAll(0, frames[f].cel(0, 0));
  }
  return s;
}

/// Sparkles round the crystal when saving.
Sprite sparkleSprite() => gridSprite(
  [
    [
      '....y...........',
      '...yWy..........',
      '....y.......y...',
      '...........yWy..',
      '............y...',
      '..y.............',
      '.yWy............',
      '..y.........y...',
      '...........yWy..',
      '............y...',
    ],
  ],
  {'y': 0xFFFFF0A0, 'W': 0xFFFFFFFF},
);

// ----------------------------------------------------------- the dungeon

Map<String, Uint32List> _tiles() {
  const mortar = 0xFF2A2338, stone = 0xFF4C4262, hi = 0xFF655A80;
  const lo = 0xFF3A3150;
  Uint32List wall({bool torch = false, bool banner = false}) => tile(16, (c) {
    c.rect(0, 0, 15, 15, mortar, filled: true);
    for (var row = 0; row < 2; row++) {
      final off = row.isEven ? 0 : 8;
      for (var b = -1; b < 2; b++) {
        final x0 = b * 16 + off, y0 = row * 8;
        c.rect(x0 + 1, y0 + 1, x0 + 15, y0 + 7, stone, filled: true);
        c.line(x0 + 1, y0 + 1, x0 + 14, y0 + 1, hi);
        c.line(x0 + 1, y0 + 7, x0 + 15, y0 + 7, lo);
      }
    }
    c.plot(5, 4, lo);
    c.plot(12, 11, lo);
    if (banner) {
      c.rect(4, 0, 11, 13, 0xFF8E2232, filled: true);
      c.line(5, 0, 5, 12, 0xFFB43444);
      c.rect(4, 0, 11, 0, 0xFFE8B83E, filled: true);
      c.plot(4, 14, 0xFF8E2232);
      c.plot(6, 14, 0xFF8E2232);
      c.plot(9, 14, 0xFF8E2232);
      c.plot(11, 14, 0xFF8E2232);
      c.ellipse(6, 4, 9, 7, 0xFFE8B83E);
    }
    if (torch) {
      c.rect(7, 9, 8, 13, 0xFF6A4A2A, filled: true);
      c.rect(6, 9, 9, 9, 0xFF8C8C9C, filled: true);
      c.ellipse(5, 3, 10, 9, 0xFFFF9A2E, filled: true);
      c.ellipse(6, 5, 9, 9, 0xFFFFD24A, filled: true);
      c.plot(7, 2, 0xFFFF9A2E);
      c.rect(7, 7, 8, 8, 0xFFFFF6C0, filled: true);
    }
  });
  Uint32List floor({bool edge = false}) => tile(16, (c) {
    c.rect(0, 0, 15, 15, 0xFF5E5470, filled: true);
    c.line(0, 7, 15, 7, 0xFF453C58);
    c.line(0, 15, 15, 15, 0xFF453C58);
    c.line(7, 0, 7, 7, 0xFF453C58);
    c.line(13, 8, 13, 15, 0xFF453C58);
    c.line(1, 1, 6, 1, 0xFF6E6482);
    c.line(8, 9, 12, 9, 0xFF6E6482);
    c.plot(3, 11, 0xFF453C58);
    if (edge) {
      c.rect(0, 0, 15, 2, 0xFF2A2338, filled: true);
      c.line(0, 3, 15, 3, 0xFF3E3550);
    }
  });
  // The double door, 32×32, cut into four tiles; open: darkness and steps.
  Uint32List door(bool open) {
    final px = Uint32List(32 * 32);
    final c = Canvas(px, 32, 32);
    c.rect(0, 0, 31, 31, mortar, filled: true);
    c.ellipse(0, 0, 31, 23, 0xFF7A6E92, filled: true);
    c.rect(0, 12, 31, 31, 0xFF7A6E92, filled: true);
    c.ellipse(2, 2, 29, 23, 0xFF1A1424, filled: true);
    c.rect(2, 13, 29, 31, 0xFF1A1424, filled: true);
    if (!open) {
      c.ellipse(3, 3, 28, 23, 0xFF7A4A2A, filled: true);
      c.rect(3, 13, 28, 31, 0xFF7A4A2A, filled: true);
      for (final x in [7, 11, 20, 24]) {
        c.line(x, 5, x, 31, 0xFF5E3820);
      }
      c.line(15, 3, 15, 31, 0xFF2A1A14);
      c.line(16, 3, 16, 31, 0xFF2A1A14);
      for (final y in [9, 22]) {
        c.rect(3, y, 28, y + 1, 0xFF3A3A4A, filled: true);
      }
      c.rect(12, 16, 13, 18, 0xFFE8B83E, filled: true);
      c.rect(18, 16, 19, 18, 0xFFE8B83E, filled: true);
    } else {
      c.ellipse(9, 14, 22, 24, 0xFF2E1A2A, filled: true);
      c.ellipse(12, 16, 19, 22, 0xFF4A2438, filled: true);
      c.rect(2, 28, 29, 31, 0xFF2A2236, filled: true);
    }
    return px;
  }

  final shut = door(false), open = door(true);
  return {
    'W': wall(),
    'T': wall(torch: true),
    'R': wall(banner: true),
    'E': floor(edge: true),
    'F': floor(),
    'A': cutTile(shut, 32, 0, 0, 16),
    'B': cutTile(shut, 32, 16, 0, 16),
    'C': cutTile(shut, 32, 0, 16, 16),
    'D': cutTile(shut, 32, 16, 16, 16),
    'a': cutTile(open, 32, 0, 0, 16),
    'b': cutTile(open, 32, 16, 0, 16),
    'c': cutTile(open, 32, 0, 16, 16),
    'd': cutTile(open, 32, 16, 16, 16),
  };
}

TileMap dungeonMap({bool open = false}) => tileMapOf(16, _tiles(), [
  'WWWWWWWWWWWW',
  'WRWTWW${open ? 'ab' : 'AB'}WTWR',
  'WWWWWW${open ? 'cd' : 'CD'}WWWW',
  'EEEEEEEEEEEE',
  'FFFFFFFFFFFF',
]);

// ----------------------------------------------------------------- page

/// Face boxes (sprite pixels, outline included).
const heroFace = IRect(6, 6, 9, 7);
const mageFace = IRect(4, 7, 10, 7);
const healerFace = IRect(5, 6, 10, 7);
const lordFace = IRect(7, 7, 13, 8);

Koma jrpgKoma() {
  final k = Koma('Save Point');
  k.art('hero', Art.sprite('Hero', heroSprite()));
  k.art('mage', Art.sprite('Mage', mageSprite()));
  k.art('healer', Art.sprite('Healer', healerSprite()));
  k.art('lord', Art.sprite('Demon Lord', lordSprite()));
  k.art('crystal', Art.sprite('Save crystal', crystalSprite()));
  k.art('sparkle', Art.sprite('Sparkles', sparkleSprite()));
  k.art('dungeon', Art.tileMap('Dungeon', dungeonMap()));
  k.art(
    'dungeonOpen',
    Art.tileMap('Dungeon (door open)', dungeonMap(open: true)),
  );

  const floorY = 106; // feet line in every panel
  int top(int spriteH) => floorY - spriteH * 2;
  // JRPG message window: white words on blue, white frame.
  void window(int p, String text, {required int cx, required int cy}) =>
      k.letter(
        p,
        LetterKind.caption,
        text,
        cx: cx,
        cy: cy,
        textColor: 0xFFFFFFFF,
        fill: 0xFF2440A8,
        outline: 0xFFFFFFFF,
        wrap: 200,
      );

  // 1 (ki): the party at the boss door.
  k.background(
    0,
    kind: BackgroundKind.tileMap,
    asset: 'dungeon',
    scale: 2,
    dx: -16,
    dy: -20,
  );
  k.sprite(0, 'mage', x: 12, y: top(26), face: mageFace);
  k.sprite(0, 'healer', x: 50, y: top(26), face: healerFace);
  k.sprite(0, 'hero', x: 92, y: top(26), face: heroFace);
  k.sprite(0, 'crystal', x: 138, y: 44, frame: 1);
  window(0, 'SAVE POINT', cx: 40, cy: 13);
  k.say(
    0,
    'The final boss is behind that door! ...But let me save first.',
    cx: 214,
    cy: 28,
    tx: 118,
    ty: 54,
    wrap: 130,
  );

  // 2 (sho): saving. And saving.
  k.background(
    1,
    kind: BackgroundKind.tileMap,
    asset: 'dungeon',
    scale: 2,
    dx: -40,
    dy: -20,
  );
  k.sprite(1, 'mage', x: 22, y: top(26), frame: 1, face: mageFace);
  k.sprite(1, 'healer', x: 58, y: top(26), frame: 2, face: healerFace);
  k.sprite(1, 'crystal', x: 168, y: 44, frame: 2);
  k.sprite(1, 'sparkle', x: 150, y: 30, scale: 2);
  k.sprite(1, 'hero', x: 120, y: top(26), frame: 2, face: heroFace);
  window(1, 'Game saved.', cx: 268, cy: 14);
  k.say(
    1,
    'Okay, once more. Just in case!',
    cx: 172,
    cy: 22,
    tx: 146,
    ty: 54,
    wrap: 100,
  );
  k.say(1, "That's 47 times.", cx: 56, cy: 20, tx: 50, ty: 50, wrap: 80);

  // 3 (ten): the door opens.
  k.background(
    2,
    kind: BackgroundKind.tileMap,
    asset: 'dungeonOpen',
    scale: 2,
    dx: -16,
    dy: -20,
  );
  k.sprite(2, 'lord', x: 166, y: floorY - 68, flip: true, face: lordFace);
  k.sprite(2, 'mage', x: 12, y: top(26), frame: 2, face: mageFace);
  k.sprite(2, 'healer', x: 50, y: top(26), frame: 1, face: healerFace);
  k.sprite(2, 'hero', x: 92, y: top(26), frame: 1, face: heroFace);
  k.sprite(2, 'crystal', x: 138, y: 44);
  k.say(
    2,
    'Are you coming in, or WHAT?!',
    cx: 256,
    cy: 30,
    tx: 222,
    ty: 54,
    wrap: 80,
  );
  k.letter(2, LetterKind.sfx, '!!', cx: 104, cy: 30, size: 3);

  // 4 (ketsu): the boss has a think.
  k.background(
    3,
    kind: BackgroundKind.tileMap,
    asset: 'dungeonOpen',
    scale: 2,
    dx: -16,
    dy: -20,
  );
  k.sprite(3, 'mage', x: 12, y: top(26), face: mageFace);
  k.sprite(3, 'healer', x: 50, y: top(26), frame: 2, face: healerFace);
  k.sprite(3, 'hero', x: 88, y: top(26), frame: 1, face: heroFace);
  k.sprite(3, 'crystal', x: 152, y: 44, frame: 2);
  k.sprite(3, 'sparkle', x: 134, y: 30, scale: 2);
  k.sprite(
    3,
    'lord',
    x: 188,
    y: floorY - 68,
    flip: true,
    frame: 1,
    face: lordFace,
  );
  k.say(
    3,
    '...Actually, I should save too.',
    cx: 260,
    cy: 28,
    tx: 238,
    ty: 46,
    wrap: 76,
  );
  window(3, 'Game saved.', cx: 60, cy: 14);
  return k;
}
