/// Prints 1-5: airbrush raccoons, halftone animal, bubble word, cartoon
/// racer, cup squiggle.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesA = <PrintDesign>[
  _raccoons,
  _halftoneBear,
  _bubbleWord,
  _cartoonRacer,
  _cupSquiggle,
];

// ------------------------------------------------------------ raccoons

/// One raccoon face looking up (local frame: head radius ~1, snout down).
void _raccoon(
  Pen p,
  double cx,
  double cy,
  double size,
  double angle, {
  bool snarl = false,
  double flip = 1,
}) {
  final fur = [p.c('furD'), p.c('furM'), p.c('furL')];
  p.frame(cx, cy, angle: angle, sx: size * flip, sy: size, () {
    // ears
    for (final sgn in [-1.0, 1.0]) {
      p.fill(
        poly([sgn * .98, -.2, sgn * .82, -1.05, sgn * .28, -.68]),
        p.c('furD'),
      );
      p.fill(
        poly([sgn * .8, -.35, sgn * .74, -.85, sgn * .45, -.64]),
        p.c('mask'),
      );
    }
    final head = union([
      ellipse(0, 0, 1, .82),
      // cheek tufts
      poly([-.92, .1, -1.22, .62, -.55, .72]),
      poly([.92, .1, 1.22, .62, .55, .72]),
    ]);
    p.paint(
      head,
      p.dome(0, 0, 1.1, .9, fur, lx: -.5, ly: -.7, hard: !p.hi, bias: .08),
    );
    p.edge(
      union([head, ellipse(0, 0, 1, .82)]),
      p.c('mask'),
      px: p.by(1, 2),
      emptyOnly: true,
    );
    // forehead blaze and eye mask
    p.fill(capsule(0, -.74, 0, -.28, .11), p.c('furC'));
    p.fill(capsule(-.68, -.08, .68, -.08, .24), p.c('mask'));
    p.fill(ellipse(-.46, -.08, .3, .3), p.c('mask'));
    p.fill(ellipse(.46, -.08, .3, .3), p.c('mask'));
    // snout
    p.paint(
      ellipse(0, .38, .46, .36),
      p.dome(0, .38, .5, .4, [p.c('furL'), p.c('furC')], ly: -.8, hard: !p.hi),
    );
    p.fill(ellipse(0, .52, .17, .12), p.c('mask'));
    if (snarl) {
      p.fill(ellipse(0, .72, .3, .2), p.c('mask'));
      p.fill(rectS(-.2, .6, .2, .66), p.c('furC'));
    }
    // eyes looking up
    for (final sgn in [-1.0, 1.0]) {
      p.fill(
        ellipse(sgn * .43, -.1, p.by(.16, .2), p.by(.16, .2)),
        p.c('furC'),
      );
      if (p.hi) p.fill(ellipse(sgn * .43, -.17, .09, .09), p.c('mask'));
    }
    if (p.hi) {
      // fur strokes and whiskers
      for (var i = 0; i < 34; i++) {
        final a = hash(i, 1, 4) * m.pi * 2, r = .45 + hash(i, 2, 4) * .5;
        final x = m.cos(a) * r * .95, y = m.sin(a) * r * .75;
        if (y > .3 || (y > -.35 && y < .25 && x.abs() < .8)) continue;
        p.fill(
          capsule(x, y, x * 1.12, y * 1.12 + .05, .035),
          hash(i, 3, 4) > .5 ? p.c('furC') : p.c('furD'),
        );
      }
      for (final sgn in [-1.0, 1.0]) {
        for (var k = 0; k < 3; k++) {
          p.fill(
            capsule(sgn * .3, .45, sgn * (1.0 + k * .08), .35 + k * .13, .02),
            p.c('furC'),
          );
        }
      }
    }
  });
}

void _paw(Pen p, double x0, double y0, double x1, double y1, double r) {
  final fur = [p.c('furD'), p.c('furM'), p.c('furL')];
  p.fill(capsule(x0, y0, x1, y1, r + p.by(.45, .4)), p.c('mask'));
  p.paint(
    capsule(x0, y0, x1, y1, r),
    p.dome(
      (x0 + x1) / 2,
      (y0 + y1) / 2,
      r * 3,
      r * 3,
      fur,
      lx: -.7,
      ly: -.3,
      hard: !p.hi,
    ),
  );
  p.fill(ellipse(x1, y1, r * 1.5, r * 1.5), p.c('mask'));
  p.fill(ellipse(x1, y1, r * 1.2, r * 1.2), p.c('furL'));
  // fingers
  final (ux, uy) = (x1 - x0, y1 - y0);
  final l = m.sqrt(ux * ux + uy * uy);
  for (var k = -1; k <= 1; k++) {
    final px = x1 + ux / l * r * 1.3 - uy / l * k * r * .8,
        py = y1 + uy / l * r * 1.3 + ux / l * k * r * .8;
    p.fill(ellipse(px, py, r * .4, r * .4), p.c('mask'));
  }
}

void _can(Pen p, double cx, double cy, double angle) {
  p.frame(cx, cy, angle: angle, () {
    final body = rrect(-8.5, -3.8, 8.5, 3.8, 1.5);
    p.paint(body, (x, y) {
      final t = (y + 3.8) / 7.6;
      return t < .22 ? p.c('canL') : (t > .78 ? p.c('canD') : p.c('canG'));
    });
    // lemon-lime wave band
    p.paint(
      inter(
        body,
        (x, y) => (y - (m.sin(x * .8) * 1.1)).abs() < 1.15 + (p.hi ? 0 : 0),
      ),
      (x, y) => p.c('canW'),
    );
    p.fill(ellipse(-2.5, -.2, .9, .9), p.c('canY'));
    p.fill(ellipse(2.3, .5, .7, .7), p.c('canY'));
    // rims
    p.fill(rectS(-8.5, -3.3, -7.5, 3.3), p.c('canL'));
    p.fill(rectS(7.5, -3.3, 8.5, 3.3), p.c('canD'));
    p.edge(body, p.c('mask'), px: p.by(1, 2));
    if (p.hi) {
      p.fill(rectS(-6, -3.1, 6, -2.6), p.c('canW'));
      p.fill(rectS(-6.2, 2.6, 6.2, 3.1), p.c('canD'));
    }
  });
}

const _raccoonInks = [
  Ink('moonD', 0x3E3A55),
  Ink('moonL', 0x5E5A78),
  Ink('canG', 0x2EB36B),
  Ink('canD', 0x14683F),
  Ink('canL', 0x8CE6A8),
  Ink('canW', 0xF4F4EC),
  Ink('canY', 0xFFD43B),
  Ink('furD', 0x3B2414),
  Ink('furM', 0x86532A),
  Ink('furL', 0xD09A55),
  Ink('furC', 0xF0D8A8),
  Ink('mask', 0x130E0C),
  Ink('glow', 0xFFF0B0),
];

final _raccoons = PrintDesign(
  id: 'airbrush_raccoons',
  title: 'Airbrush raccoons',
  catalog: 'print_airbrush_raccoons',
  width: 32,
  height: 32,
  inks: _raccoonInks,
  bestOn: const ['black', 'cream'],
  notes:
      'All fixed ink: the airbrush gradients are dithered ramps, so the '
      'cloth must be dark (washed black). Moon colours are the only ones that '
      'may take a cloth_light role if you want it to follow the garment.',
  draw: (p) {
    // faded moon
    p.paint(ellipse(16, 16.5, 14, 14), (x, y) {
      final d = m.sqrt((x - 16) * (x - 16) + (y - 16.5) * (y - 16.5)) / 14;
      return p.ramp([p.c('moonL'), p.c('moonD')], d * d * 1.1, smooth: false);
    });
    if (p.hi) {
      for (final (cx, cy, r) in [
        (10.0, 21.0, 2.2),
        (22.0, 24.0, 1.6),
        (21.0, 10.0, 1.3),
      ]) {
        p.edge(ellipse(cx, cy, r, r), p.c('moonD'), px: 3, outside: false);
      }
    }
    _can(p, 16.5, 7, 6);
    // paws up to the can
    _paw(p, 9.5, 13.4, 11, 10.8, 1.25);
    _paw(p, 14.4, 21.5, 13.8, 14.6, 1.25);
    _paw(p, 20.4, 21.5, 20.6, 14.6, 1.25);
    _paw(p, 25, 14.8, 23, 10.8, 1.25);
    _raccoon(p, 7.3, 17.8, 5.0, 18, snarl: true);
    _raccoon(p, 17.3, 26.2, 5.0, -4);
    _raccoon(p, 26.2, 19.3, 4.6, -15);
    // stardust
    for (final (x, y) in [
      (9.0, 3.0),
      (27.0, 3.0),
      (15.5, 11.5),
      (29.0, 14.0),
      (3.0, 21.0),
      (17.0, 29.5),
      (30.0, 28.0),
    ]) {
      p.sparkle(x, y, p.by(.0, 1.2), p.c('glow'));
      p.cell(x.floor(), y.floor(), p.c('glow'));
    }
    if (p.hi) {
      // a little airbrush speckle
      for (var i = 0; i < 90; i++) {
        final x = hash(i, 5, 9) * 32, y = hash(i, 6, 9) * 32;
        final c = p.buf[(y * 4).floor() * p.w + (x * 4).floor()];
        if (c == 0) continue;
        p.fill(ellipse(x, y, .12, .12), p.c('glow'));
      }
    }
  },
);

// ------------------------------------------------------------ halftone bear

final _halftoneBear = PrintDesign(
  id: 'halftone_animal',
  title: 'Halftone bear',
  catalog: 'print_halftone_animal',
  width: 32,
  height: 32,
  inks: const [Ink('ink', 0x1F1D26), Ink('inkSoft', 0x6A6874)],
  bestOn: const ['cream', 'white'],
  notes:
      'One-colour print: ink is fixed (charcoal), everything else is the '
      'cloth showing through. inkSoft is only the nose / eye glints and can '
      'be the cloth colour darkened (cloth_dark) if you prefer.',
  draw: (p) {
    final ink = p.c('ink');
    final pitch = p.by(3.0, 1.35);
    final earL = ellipse(5.8, 7.6, 4.6, 4.6),
        earR = ellipse(26.2, 7.6, 4.6, 4.6);
    final head = ellipse(16, 17.8, 12.6, 11.4);
    final muzzle = ellipse(16, 21.8, 5.6, 4.3);
    final all = union([head, earL, earR]);
    // tone: 0 = bare cloth, 1 = solid ink. Light from the upper left.
    double tone(double x, double y) {
      if (muzzle(x, y)) return .08;
      for (final ex in [10.6, 21.4]) {
        if (ellipse(ex, 14.6, 3.2, 3.6)(x, y)) return .04;
      }
      for (final (ex, ey) in [(5.8, 7.6), (26.2, 7.6)]) {
        final d = m.sqrt((x - ex) * (x - ex) + (y - ey) * (y - ey));
        if (d < 2.5) return .1;
      }
      final d = m.sqrt((x - 9) * (x - 9) + (y - 8) * (y - 8)) / 25;
      return ((d - p.by(.46, .3)) * p.by(1.9, 1.5)).clamp(.0, p.by(.5, .8)) +
          p.by(.0, .06);
    }

    p.halftone(all, tone, ink, pitch: pitch, angle: p.by(0.0, 45.0));
    p.edge(all, ink, px: p.by(1, 2), outside: false);
    if (p.hi) p.edge(muzzle, ink, px: 2, outside: false);
    for (final (ex, ey) in [(5.8, 7.6), (26.2, 7.6)]) {
      p.edge(ellipse(ex, ey, 2.5, 2.5), ink, px: p.by(1, 2), outside: false);
    }
    // eyes, nose, mouth: solid
    for (final ex in [10.6, 21.4]) {
      p.fill(ellipse(ex, 14.6, 1.7, 2.0), ink);
      p.fill(
        poly([ex - 2.4, 11.4, ex + 2.4, 11.9, ex + 2.4, 12.6, ex - 2.4, 12.1]),
        ink,
      );
    }
    p.fill(ellipse(16, 19.4, 2.5, 1.7), ink);
    p.ppath([16, 21, 16, 23.2], ink);
    p.ppath([16, 23.2, 13.6, 24.6], ink);
    p.ppath([16, 23.2, 18.4, 24.6], ink);
    if (p.hi) {
      for (final ex in [10.6, 21.4]) {
        p.fill(ellipse(ex - .6, 13.9, .5, .5), p.c('inkSoft'));
      }
      p.fill(ellipse(15, 18.8, .8, .45), p.c('inkSoft'));
      // fur ticks on the cheeks
      for (final sgn in [-1.0, 1.0]) {
        for (var k = 0; k < 3; k++) {
          p.ppath(
            [
              16 + sgn * (10.4 + k * .3),
              21 + k * 1.6,
              16 + sgn * (12.1 + k * .3),
              20.2 + k * 1.6,
            ],
            ink,
            hi: 3,
          );
        }
      }
    } else {
      p.cell(15, 18, p.c('inkSoft'));
      p.cell(10, 14, p.c('inkSoft'));
      p.cell(21, 14, p.c('inkSoft'));
    }
    // stars
    for (final (x, y, r) in [
      (3.0, 20.5, 2.0),
      (29.2, 22.5, 2.3),
      (4.5, 28.4, 1.6),
      (27.0, 29.0, 1.5),
      (16.0, 2.4, 1.6),
      (29.5, 13.5, 1.3),
    ]) {
      p.fill(star(x, y, r, r * .45), ink);
    }
  },
);

// ------------------------------------------------------------ bubble word

Shape _bubbleLetter(
  String ch, {
  double w = 6.8,
  double h = 9.8,
  double t = 1.5,
}) {
  switch (ch) {
    case 'Z':
      return union([
        capsule(t, t, w - t, t, t),
        capsule(w - t, t + .5, t, h - t - .5, t),
        capsule(t, h - t, w - t, h - t, t),
      ]);
    case 'O':
      return diff(
        ellipse(w / 2, h / 2, w / 2, h / 2),
        ellipse(w / 2, h / 2, w / 2 - t * 1.25, h / 2 - t * 1.5),
      );
    default: // T
      return union([
        capsule(t, t, w - t, t, t),
        capsule(w / 2, t, w / 2, h - t, t),
      ]);
  }
}

final _bubbleWord = PrintDesign(
  id: 'bubble_word',
  title: 'ZOOT bubble letters',
  catalog: 'print_bubble_word',
  width: 32,
  height: 32,
  inks: const [
    Ink('black', 0x17151C),
    Ink('cloth', 0xF2EFE6, 'cloth'),
    Ink('clothD', 0xB9B3A2, 'cloth_dark'),
    Ink('clothL', 0xFFFFFF, 'cloth_light'),
    Ink('pop', 0xFF6B2C),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'Black oval is fixed ink. The letters are knock-outs: cloth (the '
      'garment colour), clothD (bubble shade) and clothL (shine) follow the '
      'garment, and pop (orange offset) is fixed. Looks wrong on a black tee '
      '(the oval disappears): use light cloth.',
  draw: (p) {
    final oval = ellipse(16, 16, 15.9, 10.6);
    p.fill(oval, p.c('black'));
    if (p.hi) {
      p.edge(oval, p.c('pop'), px: 2, outside: false);
      p.edge(oval, p.c('black'), px: 2, outside: false);
      p.edge(oval, p.c('black'), px: 1, outside: false);
    }
    // letters: Z O O T
    const word = ['Z', 'O', 'O', 'T'];
    final xs = [1.7, 8.9, 16.1, 23.3];
    final tilt = [-5.0, 3.0, -3.0, 5.0];
    final dy = [11.1, 10.7, 11.3, 10.8];
    final shapes = <Shape>[];
    for (var i = 0; i < 4; i++) {
      final (ox, oy) = (xs[i] + 3.4, dy[i] + 4.9);
      p.frame(ox, oy, angle: p.by(0.0, tilt[i]), () {
        final sh = (x, y) => _bubbleLetter(word[i])(x + 3.4, y + 4.9);
        shapes.add(moved(sh, 0, 0));
        // orange offset shadow first
        final o = p.by(1.0, .75);
        p.fill(
          union([
            for (final a in [0.0, o, o * 2])
              for (final b in [0.0, o, o * 2]) moved(sh, a, b),
          ]),
          p.c('pop'),
        );
      });
    }
    for (var i = 0; i < 4; i++) {
      final (ox, oy) = (xs[i] + 3.4, dy[i] + 4.9);
      p.frame(ox, oy, angle: p.by(0.0, tilt[i]), () {
        final sh = (double x, double y) =>
            _bubbleLetter(word[i])(x + 3.4, y + 4.9);
        p.edge(sh, p.c('black'), px: p.by(1, 3), emptyOnly: false);
        p.fill(sh, p.c('cloth'));
        // bubble shade bottom-right, shine top-left
        p.fill(
          diff(sh, moved(sh, p.by(0.0, -.9), p.by(-1.0, -.6))),
          p.c('clothD'),
        );
        p.fill(inter(sh, moved(sh, p.by(.9, .9), p.by(.9, .9))), p.c('cloth'));
        if (p.hi) {
          p.fill(capsule(-2.6, -3.9, -1.0, -3.9, .35), p.c('clothL'));
          p.fill(ellipse(-2.9, -2.8, .35, .35), p.c('clothL'));
        } else {
          p.cell((xs[i] + 1.4).floor(), (dy[i] + 1.2).floor(), p.c('clothL'));
        }
      });
    }
    if (p.hi) {
      for (final (x, y) in [(3.6, 7.2), (28.6, 24.6)]) {
        p.sparkle(x, y, 1.0, p.c('cloth'));
      }
    }
  },
);

// ------------------------------------------------------------ cartoon racer

final _cartoonRacer = PrintDesign(
  id: 'cartoon_racer',
  title: 'TURBO SNAIL racer',
  catalog: 'print_cartoon_racer',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1A1530),
    Ink('red', 0xE0382B),
    Ink('redD', 0x9E1F2A),
    Ink('yel', 0xFFD23A),
    Ink('yelD', 0xE08A14),
    Ink('white', 0xF6F2E8),
    Ink('plate', 0x5B2A86),
    Ink('glass', 0x8FDDF2),
    Ink('tire', 0x2B2833),
    Ink('dust', 0xD2C2A2),
    Ink('dustD', 0x9C8B70),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'All fixed ink (it is a full-colour print): white cloth shows through '
      'only around the dust. A red tee would swallow the car: keep it on '
      'white / cream.',
  draw: (p) {
    final ink = p.c('ink');
    // title plate with a lightning-cut edge
    final plate = poly([
      1,
      3,
      12,
      1.5,
      15,
      3.5,
      20,
      1.2,
      31,
      2.5,
      30,
      8,
      31.5,
      13.5,
      2,
      15,
      3,
      9,
    ]);
    p.fill(plate, p.c('plate'));
    p.edge(plate, ink, px: p.by(1, 3), outside: true);
    final t1 = font3.text('TURBO'), t2 = font3.text('SNAIL');
    for (final (t, x, y) in [(t1, 6.5, 3.5), (t2, 6.0, 9.0)]) {
      final sh = p.bitsShape(t, x, y);
      p.edge(sh, ink, px: p.by(1, 2));
      p.fill(sh, p.c('yel'));
      p.fill(p.bitsShape(t, x, y + p.by(1.0, .6)), p.c('yelD'));
      p.fill(sh, p.c('yel'));
    }
    // lightning bolts on the plate ends
    p.fill(
      poly([
        29.4,
        3.2,
        27.8,
        7.4,
        29.0,
        7.4,
        27.4,
        12.2,
        30.6,
        6.2,
        29.6,
        6.2,
        30.8,
        3.2,
      ]),
      p.c('yel'),
    );
    p.fill(
      poly([
        2.0,
        3.4,
        1.4,
        6.8,
        2.6,
        6.8,
        1.4,
        10.8,
        4.6,
        5.8,
        3.6,
        5.8,
        4.6,
        3.4,
      ]),
      p.c('yel'),
    );
    // dust clouds
    for (final (x, y, r) in [
      (3.0, 27.0, 3.0),
      (6.0, 29.5, 2.6),
      (1.5, 30.0, 2.0),
      (29.0, 27.0, 3.0),
      (26.0, 29.5, 2.6),
      (30.5, 30.0, 2.0),
    ]) {
      p.paint(
        ellipse(x, y, r, r * .85),
        p.dome(x, y, r, r, [p.c('dustD'), p.c('dust')], lx: -.3, ly: -.6),
      );
    }
    // wheels
    p.fill(rrect(5.5, 24, 10.5, 30.6, 1.2), p.c('tire'));
    p.fill(rrect(21.5, 24, 26.5, 30.6, 1.2), p.c('tire'));
    // body
    final body = union([
      rrect(6, 19.5, 26, 28, 2.4),
      rrect(9, 16.5, 23, 21, 2.5),
    ]);
    p.edge(body, ink, px: p.by(1, 3));
    p.fill(body, p.c('red'));
    p.fill(rectS(6, 25.5, 26, 28), p.c('redD'));
    // windscreen with eyes
    final glass = rrect(10, 17.2, 22, 21.2, 1.4);
    p.fill(glass, p.c('glass'));
    for (final ex in [13.2, 18.8]) {
      p.fill(ellipse(ex, 19.2, 2.4, 1.9), p.c('white'));
      p.fill(ellipse(ex + .5, 19.5, .9, .9), ink);
    }
    p.fill(rectS(10, 17.2, 22, 18), ink);
    // grin with teeth
    p.fill(rrect(9, 22.2, 23, 25.8, 1.2), ink);
    for (var x = 10; x < 22; x += 2) {
      p.fill(rectS(x.toDouble(), 22.4, x + 1.0, 23.6), p.c('white'));
      p.fill(rectS(x + 1.0, 24.4, x + 2.0, 25.6), p.c('white'));
    }
    // headlights + bumper
    p.fill(ellipse(7.6, 22.4, 1.3, 1.3), p.c('yel'));
    p.fill(ellipse(24.4, 22.4, 1.3, 1.3), p.c('yel'));
    p.fill(rectS(8, 26, 24, 27.2), p.c('white'));
    if (p.hi) {
      // racing stripes, number plate, hub caps, shine
      p.fill(rectS(15, 13.2, 17, 16.6), p.c('white'));
      p.fill(rectS(15, 16.5, 17, 17.2), p.c('white'));
      p.fill(
        poly([12.5, 20.6, 19.5, 20.6, 18.5, 21.2, 13.5, 21.2]),
        p.c('red'),
      );
      p.fill(capsule(9, 20.4, 13.5, 20.4, .35), p.c('white'));
      p.fill(capsule(7.5, 21.6, 8.8, 20.8, .3), p.c('white'));
      p.fill(ellipse(7.6, 22.4, .5, .5), p.c('white'));
      p.fill(ellipse(24.4, 22.4, .5, .5), p.c('white'));
      p.fill(rectS(13, 26.9, 19, 27.1), p.c('white'));
    } else {
      p.cell(8, 21, p.c('white'));
    }
    // snail shell badge on the roof
    p.fill(ellipse(16, 15.2, 2.0, 1.7), p.c('yelD'));
    p.fill(ellipse(16, 15.2, 1.1, .9), p.c('yel'));
    // speed lines
    p.pline(0.5, 21, 4, 21, ink);
    p.pline(28, 21, 31.5, 21, ink);
  },
);

// ------------------------------------------------------------ cup squiggle

final _cupSquiggle = PrintDesign(
  id: 'cup_squiggle',
  title: 'Paper-cup swipe and squiggle',
  catalog: 'print_cup_squiggle',
  width: 32,
  height: 32,
  inks: const [
    Ink('teal', 0x1FB5B8),
    Ink('tealD', 0x0E8A97),
    Ink('tealL', 0x9BE6E4),
    Ink('purple', 0x6C3FB8),
    Ink('purpleD', 0x46268A),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'All fixed ink on light cloth; the dry-brush gaps are real cloth. '
      'The swipe is a chest band; tile it (all-over) by repeating the 32 x 32 '
      'wrapped horizontally: the band is not seamless, so for an all-over '
      'use `cup_squiggle` rows only.',
  draw: (p) {
    // three dry-brush swipes: bristle rows with ragged ends
    void swipe(double y0, double y1, double slant, List<int> cols, int seed) {
      final rows = p.by(1.0, 2.5); // bristle rows per unit
      final band = poly([
        -2,
        y0 + slant,
        34,
        y0 - slant,
        34,
        y1 - slant,
        -2,
        y1 + slant,
      ]);
      p.paint(band, (x, y) {
        final yy = y + (x - 16) * slant / 18; // straighten the slant
        final row = (yy * rows).floor();
        final jl = hash(row, 1, seed) * 7, jr = hash(row, 2, seed) * 7;
        if (x < jl - 1 || x > 33 - jr) return 0;
        // a few gaps (dry paint) near the ends
        final gap = hash((x * rows).floor(), row, seed);
        if ((x < jl + 3 || x > 30 - jr) && gap > .55) return 0;
        if (hash(row, 3, seed) > .86) return 0; // a bare bristle row
        final t = (yy - y0) / (y1 - y0);
        final r = hash(row, 4, seed) * .6 + (1 - t) * .55;
        return p.ramp(cols, r, hard: true);
      });
    }

    final cols = [p.c('tealD'), p.c('teal'), p.c('tealL')];
    swipe(4.5, 12.5, 2.5, cols, 3);
    swipe(11, 20, 2.2, cols, 7);
    swipe(19, 27.5, 1.8, cols, 11);
    // purple squiggle
    final pts = <double>[];
    for (var i = 0; i <= 7; i++) {
      pts
        ..add(1.5 + i * 4.2)
        ..add(i.isEven ? 20.0 : 11.5);
    }
    p.ppath(pts, p.c('purple'), lo: 2, hi: 6);
    if (p.hi) {
      final sh = [
        for (var i = 0; i < pts.length; i += 2) ...[pts[i], pts[i + 1] + .8],
      ];
      p.ppath(sh, p.c('purpleD'), hi: 2);
    }
    // confetti dashes
    final dashes = [
      (4.0, 4.0, 3.0, 1.0, 'purple'),
      (25.0, 3.0, 4.0, -2.0, 'teal'),
      (9.0, 29.0, 3.0, -1.5, 'purple'),
      (23.0, 28.0, 3.5, 1.0, 'tealD'),
      (14.0, 2.0, 2.0, 1.0, 'purpleD'),
      (29.0, 14.0, 2.0, 2.5, 'purple'),
      (1.5, 17.0, 2.0, -2.0, 'tealD'),
      (17.0, 30.0, 2.0, 0.0, 'teal'),
    ];
    for (final (x, y, dx, dyy, c) in dashes) {
      p.pline(x, y, x + dx, y + dyy, p.c(c), lo: 1, hi: 3);
    }
  },
);
