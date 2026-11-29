/// Built-in placeholder art drawn in code (no outside art): a few sprites
/// and two backgrounds, so the app is usable before anything is in the
/// Asset Locker. Plus a sample page made from them (placeholder words).
library;

import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart' as px;

import 'layout.dart';
import 'model.dart';

const _k = 0xFF16161D;

px.Sprite _grid(
  List<String> rows,
  Map<String, int> pal, {
  List<List<String>> more = const [],
}) {
  final w = rows.first.length, h = rows.length;
  for (final r in [...rows, for (final f in more) ...f]) {
    assert(r.length == w, 'row "$r" is not $w wide');
  }
  final s = px.Sprite.blank(w, h);
  _paint(s.cel(0, 0), w, rows, pal);
  for (var f = 0; f < more.length; f++) {
    s.addFrame(copy: false);
    _paint(s.cel(f + 1, 0), w, more[f], pal);
  }
  for (final f in s.frames) {
    f.durationMs = 400;
  }
  return s;
}

void _paint(Uint32List cel, int w, List<String> rows, Map<String, int> pal) {
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < rows[y].length; x++) {
      final c = pal[rows[y][x]];
      if (c != null) cel[y * w + x] = c;
    }
  }
}

px.Sprite heroSprite() => _grid(
  const [
    '................',
    '.....kkkkkk.....',
    '....krrrrrrk....',
    '...krrrwrrrrk...',
    '..kkkkkkkkkkkk..',
    '...kssssssssk...',
    '...kskssssksk...',
    '...kskssssksk...',
    '...kssssssssk...',
    '....ksskkssk....',
    '.....kssssk.....',
    '....kbbbbbbk....',
    '...ksbbbbbbsk...',
    '...kkbbbbbbkk...',
    '....kjjkkjjk....',
    '....kkk..kkk....',
  ],
  const {
    'k': _k,
    'r': 0xFFE04A4A,
    'w': 0xFFF4F4F4,
    's': 0xFFF2C29B,
    'b': 0xFF3A7BD5,
    'j': 0xFF2B3A67,
  },
  more: const [
    [
      '................',
      '.....kkkkkk.....',
      '....krrrrrrk....',
      '...krrrwrrrrk...',
      '..kkkkkkkkkkkk..',
      '...kssssssssk...',
      '...kssssssssk...',
      '...kkksssskkk...',
      '...kssssssssk...',
      '....kssrrssk....',
      '.....kssssk.....',
      '..sk.kbbbbk.ks..',
      '..skkbbbbbbkks..',
      '....kbbbbbbk....',
      '....kjjkkjjk....',
      '....kkk..kkk....',
    ],
  ],
);

px.Sprite robotSprite() => _grid(
  const [
    '.......kk.......',
    '.......ky.......',
    '....kkkkkkkk....',
    '...kggggggggk...',
    '...kgccggccgk...',
    '...kgccggccgk...',
    '...kggggggggk...',
    '...kgkkkkkkgk...',
    '....kkkkkkkk....',
    '..kkkggggggkkk..',
    '..kgkgrrrrgkgk..',
    '..kgkggggggkgk..',
    '..kk.kggggk.kk..',
    '.....kgkkgk.....',
    '.....kgkkgk.....',
    '....kkkkkkkk....',
  ],
  const {
    'k': _k,
    'y': 0xFFFFD23F,
    'g': 0xFFA8B0BC,
    'c': 0xFF40D0E0,
    'r': 0xFFE04A4A,
  },
);

px.Sprite catSprite() => _grid(
  const [
    '................',
    '..k..........k..',
    '..kk........kk..',
    '..kpk......kpk..',
    '..kookkkkkkook..',
    '..kooooooooook..',
    '..koyyooooyyok..',
    '..kokyooookyok..',
    '..kooooppooook..',
    '..koookookoook..',
    '...kooooooook...',
    '...kwwwwwwwwk...',
    '..koowwwwwwook..',
    '..kooooooooook..',
    '..kowoooooowok..',
    '...kkkkkkkkkk...',
  ],
  const {
    'k': _k,
    'o': 0xFFF0A040,
    'p': 0xFFF0A0B0,
    'y': 0xFF7AD060,
    'w': 0xFFF4F4F4,
  },
);

px.Sprite cloudSprite() => _grid(
  const [
    '.....kkkk.......',
    '...kkwwwwk......',
    '..kwwwwwwwkkk...',
    '.kwwwwwwwwwwwk..',
    'kwwwwwwwwwwwwwk.',
    'kwwwwwwwwwwwwwk.',
    '.kkwwwwwwwwwkk..',
    '...kkkkkkkkk....',
  ],
  const {'k': 0xFF8A94A8, 'w': 0xFFFFFFFF},
);

/// Rolling hills under a blue sky (160×96).
({int w, int h, Uint32List px}) hillsPicture() {
  const w = 160, h = 96;
  final p = Uint32List(w * h);
  final c = px.Canvas(p, w, h);
  const bands = [0xFF6EB4E8, 0xFF84C2EE, 0xFF9CD0F2, 0xFFB6DEF6];
  for (var i = 0; i < bands.length; i++) {
    c.rect(0, i * 14, w - 1, (i + 1) * 14 + 13, bands[i], filled: true);
  }
  c.ellipse(118, 10, 138, 30, 0xFFFFE27A, filled: true);
  c.ellipse(-30, 48, 90, 110, 0xFF4E9A52, filled: true);
  c.ellipse(60, 52, 200, 118, 0xFF5DAE5A, filled: true);
  c.rect(0, 76, w - 1, 79, 0xFF6CC060, filled: true);
  c.rect(0, 80, w - 1, h - 1, 0xFF8A5A3A, filled: true);
  for (var x = 3; x < w; x += 9) {
    c.plot(x, 84 + (x * 7) % 9, 0xFF6E4630);
    c.plot((x * 5) % w, 90 + (x % 4), 0xFF6E4630);
  }
  return (w: w, h: h, px: p);
}

/// A town at night: stars, a moon, windows lit (160×96).
({int w, int h, Uint32List px}) nightTownPicture() {
  const w = 160, h = 96;
  final p = Uint32List(w * h);
  final c = px.Canvas(p, w, h);
  c.rect(0, 0, w - 1, h - 1, 0xFF1D2340, filled: true);
  c.rect(0, 40, w - 1, h - 1, 0xFF262C52, filled: true);
  for (var i = 0; i < 40; i++) {
    c.plot((i * 37) % w, (i * 23) % 44, i.isEven ? 0xFFF4F4F4 : 0xFF9AA4D0);
  }
  c.ellipse(20, 8, 34, 22, 0xFFF4EEC0, filled: true);
  c.ellipse(25, 6, 39, 20, 0xFF1D2340, filled: true);
  var x = 0, i = 0;
  while (x < w) {
    final bw = 18 + (i * 13) % 16, bh = 30 + (i * 29) % 34;
    c.rect(x, h - bh, x + bw - 2, h - 1, 0xFF3A3F66, filled: true);
    for (var wy = h - bh + 4; wy < h - 6; wy += 7) {
      for (var wx = x + 3; wx < x + bw - 5; wx += 5) {
        if ((wx * 3 + wy * 7 + i) % 5 < 2) {
          c.rect(wx, wy, wx + 1, wy + 2, 0xFFFFD86A, filled: true);
        }
      }
    }
    x += bw;
    i++;
  }
  return (w: w, h: h, px: p);
}

/// Built-in art as library entries (ids start with "demo:").
Map<String, Art> demoArt() {
  final hills = hillsPicture(), town = nightTownPicture();
  return {
    'demo:hero': Art.sprite('Hero (built-in)', heroSprite()),
    'demo:robot': Art.sprite('Robot (built-in)', robotSprite()),
    'demo:cat': Art.sprite('Cat (built-in)', catSprite()),
    'demo:cloud': Art.sprite('Cloud (built-in)', cloudSprite()),
    'demo:hills': Art.picture('Hills (built-in)', hills.w, hills.h, hills.px),
    'demo:town': Art.picture('Night town (built-in)', town.w, town.h, town.px),
  };
}

/// A sample page made from the built-in art, with placeholder words.
Comic demoComic() {
  final c = Comic(name: 'Sample comic', library: demoArt());
  final page = ComicPage(layout: templateFor('2 + 1'));
  c.pages
    ..clear()
    ..add(page);
  final geo = pageGeometry(page.layout, c.width, c.height, c.gutter);
  final r0 = geo.panels[0], r1 = geo.panels[1], r2 = geo.panels[2];
  page.panels[0]
    ..background = Background(
      kind: BackgroundKind.picture,
      asset: 'demo:hills',
      scale: 2,
      dx: -40,
      dy: r0.h - 192,
    )
    ..sprites.addAll([
      SpriteItem(asset: 'demo:cloud', x: 8, y: 10),
      SpriteItem(asset: 'demo:hero', x: r0.w ~/ 2 - 16, y: r0.h - 56, scale: 2),
    ])
    ..letters.add(
      Lettering(
        kind: LetterKind.speech,
        text: 'Speech text goes here',
        cx: r0.w ~/ 2,
        cy: 34,
        tx: r0.w ~/ 2 - 4,
        ty: r0.h - 58,
        wrap: r0.w - 24,
      ),
    );
  page.panels[1]
    ..background = Background(
      kind: BackgroundKind.picture,
      asset: 'demo:town',
      scale: 2,
      dx: -60,
      dy: r1.h - 192,
    )
    ..sprites.add(
      SpriteItem(
        asset: 'demo:robot',
        x: r1.w ~/ 2 - 16,
        y: r1.h - 40,
        scale: 2,
      ),
    )
    ..letters.add(
      Lettering(
        kind: LetterKind.thought,
        text: 'A thought',
        cx: r1.w ~/ 2,
        cy: 30,
        tx: r1.w ~/ 2 + 6,
        ty: r1.h - 46,
        wrap: r1.w - 30,
      ),
    );
  page.panels[2]
    ..background = Background(color: 0xFFF6C177)
    ..sprites.addAll([
      SpriteItem(asset: 'demo:cat', x: 24, y: r2.h - 52, scale: 3),
      SpriteItem(
        asset: 'demo:hero',
        x: r2.w - 80,
        y: r2.h - 72,
        scale: 4,
        flipX: true,
        frame: 1,
      ),
    ])
    ..letters.addAll([
      Lettering(
        kind: LetterKind.caption,
        text: 'Caption text',
        cx: 52,
        cy: 14,
        wrap: 90,
      ),
      Lettering(
        kind: LetterKind.sfx,
        text: 'SFX!',
        cx: r2.w ~/ 2,
        cy: r2.h ~/ 2 - 10,
        size: 3,
      ),
    ]);
  return c;
}
