/// Knitted-in pictures for the chunky patterned knit (the "ugly sweater"):
/// every dot is a stitch, so the clean version is the same grid of
/// squares as the PS1 one.
library;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesQ = <PrintDesign>[_knightBeat, _dragonCrest];

/// Works [shape] into the knitting in [colour]: one whole stitch (a
/// design unit) for each one whose middle is inside it.
void _knit(Pen p, Shape shape, int colour) {
  for (var y = 0; y < p.unitsH; y++) {
    for (var x = 0; x < p.unitsW; x++) {
      if (shape(x + .5, y + .5)) p.cell(x, y, colour);
    }
  }
}

/// [word] in the small capitals, a stitch a dot, its left at [x].
Shape _word(String word, double x, double y) {
  final b = font3.text(word);
  return (wx, wy) => b.at((wx - x).floor(), (wy - y).floor());
}

double _wide(String word) => font3.text(word).w.toDouble();

// ------------------------------------------------------------ the knight

final _knightBeat = PrintDesign(
  id: 'knit_knight_beat',
  title: 'PRAISE THE BEAT (a knight with drumsticks, knitted in)',
  catalog: 'knit_crewneck_chunky',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1C1C22),
    Ink('gold', 0xFFC83A),
    Ink('goldD', 0xF08A2A),
    Ink('steel', 0xC4CED8),
    Ink('steelD', 0x7A8A9C),
    Ink('red', 0xE2362E),
    Ink('cream', 0xF4EBD2),
  ],
  bestOn: const ['red', 'blue', 'black'],
  notes:
      'Knitted into the chest of the ugly sweater, a stitch a dot: a '
      'knight in a bucket helm with a pair of big red headphones over it, '
      'both arms thrown up in a Y with a drumstick in each fist, a round '
      'sun with rays behind his head; under him PRAISE / THE BEAT in '
      'knitted capitals. Our own knight and our own words.',
  draw: (p) {
    final gold = p.c('gold'), steel = p.c('steel'), ink = p.c('ink');
    final cream = p.c('cream');
    // The sun and its rays.
    for (final (x0, y0, x1, y1) in [
      (16.0, -1.0, 16.0, 19.0),
      (5.0, 9.0, 27.0, 9.0),
      (8.0, 1.0, 24.0, 17.0),
      (24.0, 1.0, 8.0, 17.0),
    ]) {
      _knit(p, capsule(x0, y0, x1, y1, .6), p.c('goldD'));
    }
    _knit(p, ellipse(16, 9, 7.6, 7.6), gold);
    // Arms up, a drumstick in each fist.
    for (final sx in [-1.0, 1.0]) {
      _knit(p, capsule(16 + sx * 3.6, 11.4, 16 + sx * 8, 5, 1.1), steel);
      _knit(p, capsule(16 + sx * 8.6, 4.4, 16 + sx * 11.4, 0.4, .55), cream);
      _knit(
        p,
        rectS(16 + sx * 8 - 1, 3.6, 16 + sx * 8 + 1, 5.6),
        p.c('steelD'),
      );
    }
    // Helm, body, legs.
    _knit(p, rectS(13, 3, 19, 10), steel);
    _knit(p, rectS(14, 6, 18, 7), ink);
    _knit(p, rectS(16, 7, 17, 9), p.c('steelD'));
    _knit(p, rectS(12, 10, 20, 17), steel);
    _knit(p, rectS(14, 11, 18, 16), p.c('red'));
    _knit(p, rectS(15.5, 12, 16.5, 15), cream);
    _knit(p, rectS(14.5, 13, 17.5, 14), cream);
    _knit(p, rectS(13, 17, 15, 20), p.c('steelD'));
    _knit(p, rectS(17, 17, 19, 20), p.c('steelD'));
    // The headphones: a band over the helm, a cup each side.
    _knit(p, rectS(12, 2, 20, 3), ink);
    _knit(p, rectS(11, 4, 13, 8), p.c('red'));
    _knit(p, rectS(19, 4, 21, 8), p.c('red'));
    _knit(p, rectS(11, 3, 12, 4), ink);
    _knit(p, rectS(20, 3, 21, 4), ink);
    // The words.
    _knit(p, _word('PRAISE', (32 - _wide('PRAISE')) / 2, 21), cream);
    _knit(p, _word('THE BEAT', (32 - _wide('THE BEAT')) / 2, 27), gold);
  },
);

// ------------------------------------------------------------ dragon crest

final _dragonCrest = PrintDesign(
  id: 'knit_dragon_crest',
  title: 'Dragon crest (a monster\'s face on a shield, knitted in)',
  catalog: 'knit_crewneck_chunky',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1C1C22),
    Ink('cream', 0xF4EBD2),
    Ink('shield', 0x7A3AD0),
    Ink('scale', 0x4FC04A),
    Ink('scaleD', 0x2A8A3A),
    Ink('gold', 0xFFC83A),
    Ink('red', 0xE2362E),
  ],
  bestOn: const ['green', 'black', 'red'],
  notes:
      'Knitted into the chest, a stitch a dot: a shield with a cream '
      'border and on it the face of our own dragon, head on: two cream '
      'horns, heavy brows over gold slit eyes, a long green snout with '
      'two fangs over the lip. A knitted snowflake each side of the '
      'shield\'s point and a small cross each side of its top.',
  draw: (p) {
    final cream = p.c('cream'), ink = p.c('ink'), scale = p.c('scale');
    final shield = poly([5, 1, 27, 1, 27, 17, 16, 30, 5, 17]);
    _knit(p, shield, cream);
    _knit(p, poly([7, 3, 25, 3, 25, 16, 16, 27, 7, 16]), p.c('shield'));
    // The head, horns, brows, eyes, snout.
    _knit(p, poly([9, 8, 23, 8, 22, 15, 19, 23, 13, 23, 10, 15]), scale);
    _knit(p, poly([20, 8, 23, 8, 22, 15, 19, 23, 18, 23]), p.c('scaleD'));
    for (final sx in [-1.0, 1.0]) {
      _knit(p, poly([16 + sx * 4, 8, 16 + sx * 8, 3, 16 + sx * 7, 8]), cream);
      _knit(p, rectS(16 + sx * 4.5 - 2.5, 10, 16 + sx * 4.5 + 2.5, 11), ink);
      _knit(
        p,
        rectS(16 + sx * 4.5 - 1.5, 11, 16 + sx * 4.5 + 1.5, 13),
        p.c('gold'),
      );
      _knit(p, rectS(16 + sx * 4.5 - .5, 11, 16 + sx * 4.5 + .5, 13), ink);
      _knit(p, rectS(16 + sx * 1.5 - .5, 19, 16 + sx * 1.5 + .5, 20), ink);
      _knit(p, rectS(16 + sx * 2.5 - .5, 22, 16 + sx * 2.5 + .5, 25), cream);
      // A snowflake by the point, a cross by the top.
      final fx = 16 + sx * 12.5, fy = 25.5;
      _knit(p, rectS(fx - 2.5, fy - .5, fx + 2.5, fy + .5), cream);
      _knit(p, rectS(fx - .5, fy - 2.5, fx + .5, fy + 2.5), cream);
      _knit(p, rectS(fx - 1.5, fy - 1.5, fx - .5, fy - .5), p.c('gold'));
      _knit(p, rectS(fx + .5, fy + .5, fx + 1.5, fy + 1.5), p.c('gold'));
      _knit(p, rectS(fx + .5, fy - 1.5, fx + 1.5, fy - .5), p.c('gold'));
      _knit(p, rectS(fx - 1.5, fy + .5, fx - .5, fy + 1.5), p.c('gold'));
    }
    _knit(p, rectS(13, 22, 19, 23), p.c('red'));
  },
);
