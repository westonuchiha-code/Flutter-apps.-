/// Embroidered patches for the chambray button shirt: a cartoon gag sewn
/// either side of the buttons, and a word on the pocket.
library;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesL = <PrintDesign>[_crashPatches];

final _crashPatches = PrintDesign(
  id: 'crash_patches',
  title: 'CRASH! (embroidered patches and a pocket word)',
  catalog: 'shirt_chambray_button',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1C2040),
    Ink('green', 0x4FB84A),
    Ink('greenD', 0x2F7F3A),
    Ink('belly', 0xFFF2B8),
    Ink('white', 0xFFFDF4),
    Ink('red', 0xE2362E),
    Ink('yellow', 0xFFD23A),
    Ink('blue', 0x2F5BD0),
    Ink('stitch', 0x5A6A8A, 'cloth_dark'),
    Ink('sheen', 0xC0D0F0, 'cloth_light'),
  ],
  bestOn: const ['chambray', 'white', 'black'],
  notes:
      'For the button shirt: small embroidered patches either side of the '
      'buttons (the middle is left clear for them). On the wearer\'s '
      'right a frog on tiptoe on a wobbling stack of three books, one arm '
      'stretched up after a fly; on the left the fly looping away above '
      'the chest pocket, and on the pocket, which is part of the print '
      '(stitched outline, turned top, pointed bottom), the word CRASH! in '
      'red thread edged in white. Our own frog and fly. At PS1 size the '
      'word is a red and white squiggle, as embroidery that small was.',
  draw: (p) {
    final ink = p.c('ink'), white = p.c('white');
    final green = p.c('green'), greenD = p.c('greenD');
    // The books, none of them level.
    for (final (y, x0, x1, dl, dr, col) in [
      (27.6, 1.2, 12.4, 0.0, 0.4, 'red'),
      (24.4, 2.4, 11.2, 0.5, -0.4, 'yellow'),
      (21.4, 1.0, 10.4, -0.5, 0.5, 'blue'),
    ]) {
      p.fill(
        poly([x0, y + dl, x1, y + dr, x1, y + dr + 2.7, x0, y + dl + 2.7]),
        p.c(col),
      );
      p.fill(
        poly([
          x1 - 1.7,
          y + dr + .6,
          x1 - .3,
          y + dr + .6,
          x1 - .3,
          y + dr + 2.1,
          x1 - 1.7,
          y + dr + 2.1,
        ]),
        white,
      );
    }
    // The frog: on tiptoe, one arm up after the fly, one out for balance.
    final limb = p.by(.8, .75);
    p.fill(capsule(5.6, 18.4, 4.6, 20.8, limb), greenD);
    p.fill(capsule(8.4, 18.4, 9.2, 20.8, limb), greenD);
    p.fill(ellipse(4.2, 21, 1.5, .8), green);
    p.fill(ellipse(9.6, 21, 1.5, .8), green);
    p.fill(capsule(4.6, 13.8, 1.6, 12.2, limb), greenD);
    p.fill(ellipse(1.4, 12, 1, 1), green);
    p.fill(ellipse(7, 15.4, 3.3, 3.8), green);
    p.fill(inter(ellipse(7, 15.4, 3.3, 3.8), rectS(8.6, 0, 32, 32)), greenD);
    p.fill(ellipse(7.2, 16.2, 1.9, 2.5), p.c('belly'));
    p.fill(capsule(9.4, 13.4, 12.2, 7.4, limb), green);
    p.fill(ellipse(12.4, 7, 1.1, 1.1), green);
    p.fill(ellipse(7.2, 10.6, 3.7, 2.6), green);
    for (final (x, y) in [(5.2, 8.4), (9.2, 8.2)]) {
      p.fill(ellipse(x, y, 1.5, 1.5), green);
      p.fill(ellipse(x, y, .95, .95), white);
      p.fill(ellipse(x + .25, y - .15, .45, .5), ink);
    }
    p.fill(capsule(5.2, 11.5, 9.6, 11.2, p.by(.4, .2)), ink);
    // The fly, clear of everything, above the pocket.
    p.fill(ellipse(22.2, 3.2, 1.3, 1), white);
    p.fill(ellipse(24.6, 2.6, 1.3, 1), white);
    p.fill(ellipse(23.6, 4.4, 1.5, 1.2), ink);
    p.outlineAll(ink, px: p.by(1, 2));
    // Its path: a looping line of single stitches from the frog's hand.
    for (final (x, y) in [
      (14.6, 5.6),
      (16.4, 4.2),
      (18.2, 3.6),
      (19.6, 5.0),
      (18.6, 6.6),
      (17.2, 5.6),
      (18.4, 3.8),
      (20.4, 4.6),
    ]) {
      final r = p.by(.5, .3);
      p.fill(ellipse(x, y, r, r), p.c('stitch'));
    }
    // Wobble marks beside the books, a spark where they tip.
    for (final (x, y) in [(13.2, 22.2), (13.6, 25.4), (13.2, 28.6)]) {
      p.fill(
        capsule(x - .5, y - 1, x + .3, y + 1, p.by(.45, .25)),
        p.c('stitch'),
      );
    }
    p.fill(star(11.8, 19.4, 1.6, .7, n: 4), p.c('yellow'));
    // The pocket: a stitched patch with a turned top and a point.
    final pocket = poly([
      19.6,
      9.4,
      31.4,
      9.4,
      31.4,
      20.4,
      25.5,
      23.4,
      19.6,
      20.4,
    ]);
    p.edge(pocket, p.c('stitch'), px: p.by(1, 2), outside: false);
    p.fill(
      inter(pocket, rectS(19.6, 11.6, 31.4, 11.6 + p.by(1.0, .4))),
      p.c('stitch'),
    );
    p.fill(
      inter(pocket, rectS(20.6, 10, 30.4, 10 + p.by(1.0, .4))),
      p.c('sheen'),
    );
    // The word on it.
    if (p.hi) {
      final word = p.bitsShape(
        font3.text('CRASH!'),
        19.9,
        14.6,
        k: .5,
        angle: -7,
      );
      p.fill(word, p.c('red'));
      p.edge(word, white, px: 1, emptyOnly: true);
    } else {
      for (var x = 21; x < 31; x++) {
        p.cell(x, x.isEven ? 15 : 16, p.c('red'));
        p.cell(x, x.isEven ? 16 : 15, white);
      }
    }
  },
);
