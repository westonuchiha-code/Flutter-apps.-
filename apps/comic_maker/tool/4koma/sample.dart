/// 4koma 2, "Chosen": the sample page's cast (the built-in Hero, Robot,
/// Cat, cloud, hills and night town) continued. The robot meets the cat,
/// the cat falls asleep on it, and the robot will not move. A few extra
/// sprites in the built-ins' style: the cat asleep, the hero asleep, the
/// robot running low, a battery.
library;

import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'kit.dart';

const _k = 0xFF16161D;

/// The built-in cat with its eyes shut.
Sprite catNapSprite() {
  final s = catSprite();
  final cel = s.cel(0, 0);
  for (var i = 0; i < cel.length; i++) {
    if (cel[i] == 0xFF7AD060) {
      final y = i ~/ 16;
      cel[i] = y == 6 ? 0xFFF0A040 : _k;
    }
  }
  return s;
}

/// The built-in robot with dim eyes and a dark chest light.
Sprite robotLowSprite() {
  final s = robotSprite();
  final cel = s.cel(0, 0);
  for (var i = 0; i < cel.length; i++) {
    if (cel[i] == 0xFF40D0E0) cel[i] = 0xFF2A6A78;
    if (cel[i] == 0xFFE04A4A) cel[i] = 0xFF5A2A30;
    if (cel[i] == 0xFFFFD23F) cel[i] = 0xFF6A5A30;
  }
  return s;
}

/// The hero sitting, fast asleep (built-in palette).
Sprite heroNapSprite() => gridSprite(
  [
    [
      '................',
      '................',
      '................',
      '.....kkkkkk.....',
      '....krrrrrrk....',
      '...krrrwrrrrk...',
      '..kkkkkkkkkkkk..',
      '...kssssssssk...',
      '...kkksssskkk...',
      '...kssssssssk...',
      '....ksssskssk...',
      '...kbbbbbbbbk...',
      '..ksbbbbbbbbsk..',
      '..kkbbbbbbbbkk..',
      '.kjjjjjjjjjjjjk.',
      '.kkkkkkkkkkkkkk.',
    ],
  ],
  {
    'k': _k,
    'r': 0xFFE04A4A,
    'w': 0xFFF4F4F4,
    's': 0xFFF2C29B,
    'b': 0xFF3A7BD5,
    'j': 0xFF2B3A67,
  },
);

/// A battery on its last bar.
Sprite batterySprite() {
  final s = Sprite.blank(15, 8);
  final c = Canvas(s.cel(0, 0), 15, 8);
  c.rect(0, 0, 12, 7, _k, filled: true);
  c.rect(13, 2, 14, 5, _k, filled: true);
  c.rect(1, 1, 11, 6, 0xFFF4F4F4, filled: true);
  c.rect(2, 2, 3, 5, 0xFFE04A4A, filled: true);
  return s;
}

const _robotFace = IRect(3, 2, 10, 7);
const _heroFace = IRect(3, 5, 10, 6);
const _catFace = IRect(2, 4, 12, 8);

Koma sampleKoma() {
  final k = Koma('Chosen');
  for (final e in demoArt().entries) {
    k.art(e.key, e.value);
  }
  k.art('catNap', Art.sprite('Cat asleep', catNapSprite()));
  k.art('robotLow', Art.sprite('Robot, battery low', robotLowSprite()));
  k.art('heroNap', Art.sprite('Hero asleep', heroNapSprite()));
  k.art('battery', Art.sprite('Battery', batterySprite()));
  final h = k.rects.first.h;
  // The built-in pictures are 160×96: at ×2 they only just cover a
  // 312-pixel panel, so they can slide up and down but hardly sideways.
  const feet = 98, town = 108;

  void bg(int p, String asset, int dy) => k.background(
    p,
    kind: BackgroundKind.picture,
    asset: asset,
    scale: 2,
    dx: -4,
    dy: dy,
  );

  // The robot talks in capitals, in pale blue balloons.
  void robot(
    int p,
    String text, {
    required int cx,
    required int cy,
    required int tx,
    required int ty,
    int wrap = 100,
  }) => k.letter(
    p,
    LetterKind.speech,
    text,
    cx: cx,
    cy: cy,
    tx: tx,
    ty: ty,
    wrap: wrap,
    fill: 0xFFDDF3FA,
  );

  void zzz(int p, String z, int cx, int cy) => k.letter(
    p,
    LetterKind.sfx,
    z,
    cx: cx,
    cy: cy,
    textColor: 0xFFF4F4F4,
    outline: 0xFF2B3A67,
  );

  // 1 (ki): meet the cat.
  bg(0, 'demo:hills', h - 192);
  k.sprite(0, 'demo:cloud', x: 112, y: 8);
  k.sprite(0, 'demo:hero', x: 36, y: feet - 32, frame: 1, face: _heroFace);
  k.sprite(0, 'demo:cat', x: 140, y: feet - 32, face: _catFace);
  k.sprite(0, 'demo:robot', x: 236, y: feet - 32, face: _robotFace);
  k.say(0, 'Robot, meet Cat!', cx: 62, cy: 26, tx: 54, ty: 62, wrap: 90);
  robot(
    0,
    'SCANNING... SMALL. ORANGE. FLUFFY.',
    cx: 234,
    cy: 28,
    tx: 250,
    ty: 62,
    wrap: 90,
  );

  // 2 (sho): the cat on the robot's head.
  bg(1, 'demo:hills', h - 192);
  k.sprite(1, 'demo:robot', x: 56, y: feet - 32, face: _robotFace);
  k.sprite(1, 'demo:cat', x: 56, y: feet - 60, face: _catFace);
  k.sprite(1, 'demo:hero', x: 246, y: feet - 32, flip: true, face: _heroFace);
  k.letter(1, LetterKind.sfx, 'prrr', cx: 30, cy: 52, textColor: 0xFFF0A0B0);
  robot(
    1,
    'IT IS VIBRATING. IS IT OVERHEATING?',
    cx: 156,
    cy: 24,
    tx: 90,
    ty: 76,
    wrap: 96,
  );
  k.say(
    1,
    "That's purring. It likes you!",
    cx: 256,
    cy: 34,
    tx: 262,
    ty: 64,
    wrap: 76,
  );

  // 3 (ten): hours later, it still has not moved.
  bg(2, 'demo:town', h - 192);
  k.sprite(2, 'demo:robot', x: 56, y: town - 32, face: _robotFace);
  k.sprite(2, 'catNap', x: 56, y: town - 60, face: _catFace);
  k.sprite(2, 'demo:hero', x: 246, y: town - 32, flip: true, face: _heroFace);
  k.letter(2, LetterKind.caption, 'Six hours later', cx: 50, cy: 14);
  zzz(2, 'z', 46, 42);
  zzz(2, 'z', 40, 30);
  robot(
    2,
    'IT HAS CHOSEN ME. I MUST NOT MOVE.',
    cx: 156,
    cy: 34,
    tx: 90,
    ty: 86,
    wrap: 90,
  );
  k.say(
    2,
    'You can just put it down, you know.',
    cx: 258,
    cy: 38,
    tx: 262,
    ty: 74,
    wrap: 80,
  );

  // 4 (ketsu): sunrise. Still there.
  bg(3, 'demo:hills', h - 192);
  k.sprite(3, 'heroNap', x: 112, y: feet - 32, face: _heroFace);
  k.sprite(3, 'robotLow', x: 146, y: feet - 32, face: _robotFace);
  k.sprite(3, 'catNap', x: 146, y: feet - 60, face: _catFace);
  k.sprite(3, 'battery', x: 16, y: 32, scale: 2);
  k.letter(3, LetterKind.caption, 'Sunrise', cx: 30, cy: 14);
  zzz(3, 'z', 134, 40);
  zzz(3, 'z', 140, 28);
  zzz(3, 'z', 112, 60);
  robot(
    3,
    'BATTERY: 2%. ...WORTH IT.',
    cx: 246,
    cy: 34,
    tx: 180,
    ty: 78,
    wrap: 90,
  );
  return k;
}
