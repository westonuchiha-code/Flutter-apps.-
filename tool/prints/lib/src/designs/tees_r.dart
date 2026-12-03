/// A plain tee's one detail: a chest pocket with a small woven patch on
/// it.
library;

import '../design.dart';
import '../pen.dart';

final teesR = <PrintDesign>[_pocketPatch];

final _pocketPatch = PrintDesign(
  id: 'pocket_patch_mark',
  title: 'Chest pocket with a small woven patch',
  catalog: 'tee_boxy_oversized',
  width: 32,
  height: 32,
  inks: const [
    Ink('stitch', 0x8A8A92, 'cloth_dark'),
    Ink('sheen', 0xE0E0E6, 'cloth_light'),
    Ink('patch', 0xFF6A2A),
    Ink('patchD', 0xC8421A),
    Ink('white', 0xFFFDF4),
    Ink('ink', 0x17131C),
  ],
  bestOn: const ['white', 'black', 'cream'],
  notes:
      'For a plain oversized tee: a chest pocket on the wearer\'s left, '
      'stitched in the cloth\'s own colour (a turned top, a point at the '
      'bottom), and sewn across its top corner a small woven patch, orange '
      'with a white four-point star and a stitch at each corner. The rest '
      'of the chest is bare. Our own mark.',
  draw: (p) {
    final stitch = p.c('stitch');
    final pocket = poly([18, 7, 31, 7, 31, 19, 24.5, 22.4, 18, 19]);
    p.edge(pocket, stitch, px: p.by(1, 2), outside: false);
    p.fill(inter(pocket, rectS(18, 9.6, 31, 9.6 + p.by(1.0, .45))), stitch);
    p.fill(inter(pocket, rectS(19, 8, 30, 8 + p.by(1.0, .4))), p.c('sheen'));
    // The patch.
    final patch = rectS(20, 11.6, 27, 16.6);
    p.fill(patch, p.c('patch'));
    p.fill(inter(patch, rectS(20, 15.6, 27, 16.6)), p.c('patchD'));
    p.fill(star(23.5, 14, 2, .7, n: 4), p.c('white'));
    p.edge(patch, p.c('ink'), px: p.by(1, 1));
    if (p.hi) {
      for (final (x, y) in [
        (20.5, 12.1),
        (26.5, 12.1),
        (20.5, 16.1),
        (26.5, 16.1),
      ]) {
        p.fill(ellipse(x, y, .22, .22), p.c('white'));
      }
    }
  },
);
