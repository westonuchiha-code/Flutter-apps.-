/// Punk and DIY tees, part 1: a skull with paint poured over it (for the
/// distressed tee) and a framed pair of dragons in line (for the tie-dye
/// one).
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesN = <PrintDesign>[_skullDrip, _dragonPair];

// ------------------------------------------------------------ skull, dripping

final _skullDrip = PrintDesign(
  id: 'skull_paint_drip',
  title: 'Big skull, paint poured over it',
  catalog: 'print_punk_diy',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x15131C),
    Ink('bone', 0xF4F0E4),
    Ink('boneD', 0xB9B4A6),
    Ink('paint', 0xE2262E),
    Ink('paintD', 0x9A1420),
  ],
  bestOn: const ['black', 'white'],
  notes:
      'A skull face filling the chest, our own: a round dome, big round '
      'hollow sockets, a heart for a nose, a '
      'long grin of square teeth with one missing. Red paint has been '
      'poured over the top of it and runs down in drips across one eye, '
      'the cheek and off the jaw. Flat white and red, like a home screen '
      'print. For the distressed black tee.',
  draw: (p) {
    final bone = p.c('bone'), paint = p.c('paint');
    final skull = union([
      ellipse(16, 12, 11.4, 10.4),
      rrect(8.6, 16, 23.4, 29.4, 3.2),
    ]);
    p.fill(skull, bone);
    p.fill(
      inter(skull, diff(rectS(19, 0, 32, 32), ellipse(13, 12, 9.6, 12))),
      p.c('boneD'),
    );
    // The paint: over the top, a wavy edge, long drips.
    final drips = <(double, double, double)>[
      (7.4, 10.6, .9),
      (10.6, 24.6, .85),
      (15.4, 8.6, 1.1),
      (20.6, 11.6, .8),
      (23.6, 30.6, 1.0),
    ];
    final pour = union([
      inter(skull, rectS(0, 0, 32, 6.6)),
      for (final (x, y, r) in drips) ...[
        capsule(x, 5, x, y, r),
        ellipse(x, y + .4, r * 1.25, r * 1.5),
      ],
    ]);
    p.fill(pour, paint);
    p.fill(
      inter(
        pour,
        (x, y) => drips.any(
          (d) => x > d.$1 + d.$3 * .35 && x < d.$1 + d.$3 * 1.4 && y > 6.6,
        ),
      ),
      p.c('paintD'),
    );
    // Sockets (the cloth shows) and the nose.
    for (final sx in [-1.0, 1.0]) {
      p.erase(ellipse(16 + sx * 5, 13.4, 3.5, 3.6));
      p.erase(ellipse(16 + sx * 1.1, 19.2, 1.2, 1.1));
    }
    p.erase(poly([14.2, 19.4, 17.8, 19.4, 16, 21.6]));
    // The grin: a dark band, square teeth in it, one gone.
    p.erase(rrect(9.6, 23, 22.4, 28, 1));
    for (var i = 0; i < 6; i++) {
      if (i == 4) continue;
      final x = 10.2 + i * 2.05;
      p.fill(rectS(x, 23.4, x + p.by(1.0, 1.6), 27.6), bone);
    }
    // The drip that crosses the left eye runs on over the socket.
    p.fill(capsule(10.6, 9, 10.6, 24.6, .85), paint);
    p.fill(ellipse(10.6, 25, 1.1, 1.4), paint);
    p.outlineAll(p.c('ink'), px: p.by(1, 2));
  },
);

// ------------------------------------------------------------ dragon pair

/// [word] reading down the page (turned a quarter turn clockwise), its
/// top at ([x], [y]), [k] dots per unit of the font.
Shape _turned(Pen p, Bits word, double x, double y) {
  final b = p.hi ? word.smooth(2) : word;
  final per = p.hi ? 4.0 : 1.0;
  return (wx, wy) {
    final lx = wy - y, ly = x + word.h - wx;
    if (lx < 0 || ly < 0 || lx >= word.w || ly >= word.h) return false;
    return b.at((lx * per).floor(), (ly * per).floor());
  };
}

final _dragonPair = PrintDesign(
  id: 'dragon_pair_frame',
  title: 'Two dragons in a frame (line art)',
  catalog: 'print_punk_diy',
  width: 32,
  height: 32,
  inks: const [Ink('line', 0xF2F0E8, 'contrast')],
  bestOn: const ['grey', 'white', 'black'],
  notes:
      'One ink: a tall thin frame with two dragons curled round each '
      'other inside it, head to tail like a yin and yang, spines down '
      'their backs, jaws open; down the outside of the frame, turned on '
      'its side, the word TWINS. Dark line on pale cloth, pale on '
      'dark. For the tie-dye tee.',
  draw: (p) {
    final c = p.c('line');
    final w = p.by(1, 2);
    // The frame, and the words down its right side.
    final frame = rectS(1.5, 1, 24.5, 31);
    p.edge(frame, c, px: w, outside: false);
    p.fill(_turned(p, font3.text('TWINS'), 26.6, 4), c);
    // A dragon: a body tapering from the neck to the tail's tip, spines
    // down its back, a horned head with its jaws open. The two
    // are the same dragon, one turned half way round: they nest head to
    // tail without touching.
    void dragon(double angle) => p.frame(13, 16, angle: angle, () {
      const body = <double>[
        -4.5, -10.5, -8, -6.5, -8.2, -0.5, -5.5, 4.5, -1, 6.5, 1.5, 4, //
      ];
      const n = 5;
      for (var i = 0; i < n; i++) {
        final x0 = body[i * 2], y0 = body[i * 2 + 1];
        final x1 = body[i * 2 + 2], y1 = body[i * 2 + 3];
        final r = 2.3 - 1.7 * (i + .5) / n;
        p.fill(capsule(x0, y0, x1, y1, r), c);
        // A spine at each joint, on the outside of the bend.
        if (i == 0) continue;
        final l = m.sqrt(x0 * x0 + y0 * y0);
        final nx = x0 / l, ny = y0 / l;
        p.fill(
          poly([
            x0 + nx * (r - .3) - ny * 1.1,
            y0 + ny * (r - .3) + nx * 1.1,
            x0 + nx * (r + 1.7),
            y0 + ny * (r + 1.7),
            x0 + nx * (r - .3) + ny * 1.1,
            y0 + ny * (r - .3) - nx * 1.1,
          ]),
          c,
        );
      }
      // The head: long jaws open, two horns swept back, an eye.
      p.fill(ellipse(-3.8, -11, 2.6, 2.3), c);
      p.fill(poly([-2.4, -13.2, 3, -11.8, -2, -10.7]), c);
      p.fill(poly([-2.8, -10.5, 2, -9.3, -3.2, -8.7]), c);
      p.fill(capsule(-5, -12.6, -7.8, -14, p.by(.6, .5)), c);
      p.fill(capsule(-5.6, -11.4, -8.6, -11.8, p.by(.6, .5)), c);
      p.erase(ellipse(-3.3, -11.7, .65, .6));
    });

    dragon(0);
    dragon(180);
    // (Keep the dragons inside the frame's line.)
    p.edge(frame, c, px: w, outside: false);
  },
);
