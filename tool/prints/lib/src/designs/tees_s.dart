/// Knitted all-over patterns for the chunky patterned knit: tiles, a
/// stitch to a dot (the clean version is the same grid of squares),
/// repeating every 32 stitches both ways with no seam. The ground is the
/// sweater's own colour; `accent` and `under` inks take its other two
/// colours, so a colourway of the sweater recolours the whole pattern.
/// Shapes are kept big: the wide flat chest has few texels across.
library;

import 'dart:math' as m;

import '../design.dart';
import '../pen.dart';

final teesS = <PrintDesign>[
  _patchwork,
  _shards,
  _diamond,
  _fairIsle,
  _drift,
  _chevron,
  _burst,
];

/// Knits the tile: [ink] names each stitch's colour (null: the ground).
void _knit(Pen p, String? Function(int x, int y) ink) {
  for (var y = 0; y < 32; y++) {
    for (var x = 0; x < 32; x++) {
      final c = ink(x, y);
      if (c != null) p.cell(x, y, p.c(c));
    }
  }
}

const _accent = Ink('accent', 0xF4EBD2, 'accent');
const _under = Ink('under', 0x1F5A41, 'under');

final _patchwork = PrintDesign(
  id: 'knit_patchwork_ridge',
  title: 'Patchwork knit: ridges, waves and blobs (all-over)',
  catalog: 'knit_patchwork_ridge',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [
    _accent,
    _under,
    Ink('pink', 0xFF4F9A),
    Ink('teal', 0x16A6A0),
    Ink('yellow', 0xF6D32A),
    Ink('orange', 0xF27A1E),
    Ink('navy', 0x1E2452),
    Ink('violet', 0x7A46D0),
  ],
  bestOn: const ['red', 'navy', 'green'],
  notes:
      'A patchwork sweater, knitted in: panels that do not line up, each '
      'its own pattern (ridged stripes, blobs, waves, upright ridges, '
      'checks), dark seams between them, eight yarns and the ground. No '
      'two panels alike.',
  draw: (p) => _knit(p, (x, y) {
    // The seams.
    if (x == 0 || x == 14) return y < 18 || x == 0 || y >= 24 ? 'navy' : null;
    if (x < 14 && (y == 0 || y == 12 || y == 24)) return 'navy';
    if (x > 14 && (y == 0 || y == 18)) return 'navy';
    if (x < 14) {
      if (y < 12) return y % 4 < 2 ? 'pink' : 'accent';
      if (y < 24) {
        final wave = (y + (m.sin(x * m.pi / 3.5) * 1.6).round()) % 4;
        return wave < 2 ? 'under' : 'yellow';
      }
      return (x ~/ 3 + y ~/ 3).isEven ? 'violet' : 'accent';
    }
    if (y < 18) {
      for (final (cx, cy) in const [(20, 5), (27, 11), (19, 13)]) {
        final dx = x - cx, dy = y - cy;
        if (dx * dx + dy * dy <= 7) return 'yellow';
      }
      return 'teal';
    }
    return x % 4 < 2 ? 'orange' : null;
  }),
);

final _shards = PrintDesign(
  id: 'knit_shard_intarsia',
  title: 'Intarsia knit in diagonal shards (all-over)',
  catalog: 'knit_shard_intarsia',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [_accent, _under, Ink('cream', 0xFFF6E2), Ink('ink', 0x1A1826)],
  bestOn: const ['blue', 'red', 'orange'],
  notes:
      'Big angled colour shards crossing each other, as intarsia: two '
      'sets of diagonal bands of uneven widths, one over the other, in '
      'the sweater\'s three colours with cream slivers and thin dark '
      'lines where they cross.',
  draw: (p) => _knit(p, (x, y) {
    final a = (x + y) % 32, b = ((x - y) % 32 + 32) % 32;
    if (a < 9) return b == 12 || b == 13 ? 'ink' : 'accent';
    if (b < 7) return 'under';
    if (a >= 20 && a < 23) return 'cream';
    if (b >= 22 && b < 28 && a >= 23) return 'accent';
    if (a == 9 || b == 7) return 'ink';
    return null;
  }),
);

final _diamond = PrintDesign(
  id: 'knit_diamond_grey',
  title: 'Diamonds on marled yarn (all-over)',
  catalog: 'knit_diamond_grey',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [
    _accent,
    _under,
    Ink('fleckD', 0x6E727C, 'cloth_dark'),
    Ink('fleckL', 0xC8CCD4, 'cloth_light'),
    Ink('ink', 0x1E1E28),
  ],
  bestOn: const ['grey', 'pink', 'green'],
  notes:
      'A marled ground (the sweater\'s colour flecked darker and '
      'lighter, like two yarns twisted together) with one big solid '
      'diamond, a small one inside it, a dark line round it, and little '
      'diamonds where four tiles meet.',
  draw: (p) => _knit(p, (x, y) {
    final d = (x - 15.5).abs() + (y - 15.5).abs();
    if (d < 4.5) return 'under';
    if (d < 11) return 'accent';
    if (d < 12.5) return 'ink';
    final cx = x < 16 ? x : x - 32, cy = y < 16 ? y : y - 32;
    if ((cx + .5).abs() + (cy + .5).abs() < 3.5) return 'under';
    final h = hash(x, y, 7);
    return h < .26 ? 'fleckD' : (h > .84 ? 'fleckL' : null);
  }),
);

final _fairIsle = PrintDesign(
  id: 'knit_fairisle_southwest',
  title: 'Fair isle bands: stepped diamonds, zigzags, crosses (all-over)',
  catalog: 'knit_fairisle_southwest',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [
    Ink('accent', 0xC8552A, 'accent'),
    Ink('under', 0x1C8C8C, 'under'),
    Ink('cream', 0xF6ECD2),
    Ink('navy', 0x1C2450),
  ],
  bestOn: const ['navy', 'red', 'green'],
  notes:
      'Stacked bands, as fair isle: stepped diamonds with cream hearts '
      'on a dark band, cream rules, a fat zigzag on the ground, a band '
      'of crosses, a row of dots. Four yarns and the ground.',
  draw: (p) => _knit(p, (x, y) {
    final t = ((x % 16) - 7.5).abs();
    if (y < 2 || y == 11 || y == 12) return 'cream';
    if (y < 11) {
      // Stepped diamonds (steps two stitches deep).
      final d = (t / 2).floor() * 2 + ((y - 6.5).abs() / 2).floor() * 2;
      return d < 2 ? 'cream' : (d < 6 ? 'accent' : 'navy');
    }
    if (y < 20) {
      final z = (y - 13) - (7.5 - t) * 0.55;
      return z > 0 && z < 3 ? 'under' : null;
    }
    if (y == 20 || y == 29) return 'navy';
    if (y < 29) {
      final cx = (x % 8 - 3.5).abs(), cy = (y - 24.5).abs();
      return (cx < 1 && cy < 3.5) || (cy < 1 && cx < 3) ? 'cream' : 'under';
    }
    return x % 4 < 2 && y == 30 ? 'accent' : null;
  }),
);

final _drift = PrintDesign(
  id: 'knit_jacquard_drift',
  title: 'Jacquard in soft drifting shapes (all-over)',
  catalog: 'knit_jacquard_drift',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [
    Ink('accent', 0x8A5A2E, 'accent'),
    Ink('under', 0x4A3420, 'under'),
    Ink('deep', 0xA89878, 'cloth_dark'),
    Ink('pale', 0xEADFC4, 'cloth_light'),
  ],
  bestOn: const ['cream', 'green', 'pink'],
  notes:
      'Large soft shapes drifting across like camouflage, as jacquard: '
      'a darker and a lighter tone of the sweater\'s own colour and its '
      'two other colours, with a tweedy fleck in the ground.',
  draw: (p) => _knit(p, (x, y) {
    const k = 2 * m.pi / 32;
    final n =
        m.sin(k * x + 1.4 * m.sin(k * y)) +
        m.sin(2 * k * y + 1.8 * m.sin(k * x) + 1) +
        .5 * m.sin(k * (2 * x - y) + 2);
    if (n > 1.25) return 'under';
    if (n > .55) return 'accent';
    if (n < -1.2) return 'pale';
    if (n < -.5) return 'deep';
    final h = hash(x, y, 3);
    return h < .1 ? 'deep' : (h > .93 ? 'pale' : null);
  }),
);

final _chevron = PrintDesign(
  id: 'knit_chevron_mono',
  title: 'Bold zigzag chevrons in flecked yarn (all-over)',
  catalog: 'knit_chevron_mono',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [
    Ink('accent', 0xF4F0E6, 'accent'),
    Ink('fleckD', 0x50505A, 'cloth_dark'),
    Ink('fleck', 0xB4B0A8),
  ],
  bestOn: const ['black', 'navy', 'red'],
  notes:
      'Nested chevrons right across the body, four stitches deep, two '
      'points to a tile, in one colour on the ground; the yarn is '
      'flecked (specks of the other tone in each band).',
  draw: (p) => _knit(p, (x, y) {
    final t = ((x % 16) - 7.5).abs().floor();
    final band = (y + t) % 8 < 4;
    final h = hash(x, y, 11);
    if (band) return h < .07 ? 'fleck' : 'accent';
    return h > .93 ? 'fleckD' : null;
  }),
);

final _burst = PrintDesign(
  id: 'knit_burst',
  title: 'Firework bursts (all-over)',
  catalog: 'knit_burst',
  kind: 'tile',
  width: 32,
  height: 32,
  inks: const [
    Ink('accent', 0xF6ECD2, 'accent'),
    Ink('under', 0xE8B02A, 'under'),
    Ink('spark', 0xFF7AC0),
  ],
  bestOn: const ['navy', 'black', 'green'],
  notes:
      'Big radiating starbursts: eight fat rays from a bright heart, a '
      'spark beyond the tip of each, and a smaller burst where four '
      'tiles meet, its colours the other way round.',
  draw: (p) => _knit(p, (x, y) {
    String? burst(
      double dx,
      double dy,
      double reach,
      String ray,
      String heart,
    ) {
      final r = m.sqrt(dx * dx + dy * dy);
      if (r < reach * .24) return heart;
      // The nearest of the eight spokes, and how far off its line.
      final a = m.atan2(dy, dx);
      final n = (a / (m.pi / 4)).round();
      final off = (r * m.sin(a - n * m.pi / 4)).abs();
      // (The slanting rays are shorter.)
      final len = reach * (n.isEven ? 1 : .72);
      if (r < len && off < 1.6 * (1 - r / len * .45)) return ray;
      if (n.isEven && r > len + 1.2 && r < len + 3.4 && off < 1.1) {
        return 'spark';
      }
      return null;
    }

    final big = burst(x - 15.5, y - 15.5, 11, 'accent', 'under');
    if (big != null) return big;
    final cx = x < 16 ? x + .5 : x - 31.5, cy = y < 16 ? y + .5 : y - 31.5;
    return burst(cx, cy, 5.5, 'under', 'accent');
  }),
);
