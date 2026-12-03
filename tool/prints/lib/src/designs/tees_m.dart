/// Hoodie prints: a one-ink stencil emblem and a pixel title screen.
library;

import 'dart:math' as m;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesM = <PrintDesign>[_stencilBolt, _titleScreen];

// ------------------------------------------------------------ stencil emblem

final _stencilBolt = PrintDesign(
  id: 'stencil_bolt_emblem',
  title: 'Stencil emblem (a bolt in a broken ring)',
  catalog: 'print_hoodie',
  width: 32,
  height: 32,
  inks: const [Ink('paint', 0xF2F0E8, 'contrast')],
  bestOn: const ['grey', 'black', 'white'],
  notes:
      'One ink, cut like a spray stencil: a heavy ring broken into three '
      'arcs by the stencil\'s bridges, a solid disc inside it, and a '
      'lightning bolt knocked out of the disc. Dark on pale cloth, pale on '
      'dark. Our own emblem (it stands for nothing).',
  draw: (p) {
    final c = p.c('paint');
    p.fill(ring(16, 16, 15, 15, 3), c);
    for (final deg in [90.0, 210.0, 330.0]) {
      final a = deg * m.pi / 180;
      p.erase(
        capsule(16, 16, 16 + m.cos(a) * 20, 16 + m.sin(a) * 20, p.by(1.3, 1.1)),
      );
    }
    p.fill(ellipse(16, 16, 10, 10), c);
    p.erase(
      poly([
        18.6,
        7.6,
        11.2,
        17.2,
        15.2,
        17.2,
        13.2,
        24.6,
        20.8,
        14.6,
        16.8,
        14.6,
      ]),
    );
  },
);

// ------------------------------------------------------------ title screen

final _titleScreen = PrintDesign(
  id: 'title_screen_gloop',
  title: 'GLOOP title screen (START / CONTINUE)',
  catalog: 'print_hoodie',
  width: 32,
  height: 32,
  inks: const [
    Ink('dark', 0x0E2A14),
    Ink('slime', 0x7CFF3A),
    Ink('slimeD', 0x2FA82A),
    Ink('white', 0xFFFDF4),
  ],
  bestOn: const ['black', 'white'],
  notes:
      'The title screen of a game that was never made: a skull melting '
      'in green slime, the title GLOOP in fat dripping capitals, and a '
      'menu under it (START with the cursor on it, CONTINUE), all in '
      'square pixels. Slime green and white on black. Our own title.',
  draw: (p) {
    final slime = p.c('slime'), slimeD = p.c('slimeD'), white = p.c('white');
    // The skull, dripping.
    final skull = union([
      ellipse(16, 4.8, 5.4, 4.2),
      rrect(13, 6.6, 19, 10.4, .8),
      capsule(11.2, 5.6, 11.2, 9.4, .75),
      capsule(20.8, 5.6, 20.8, 8, .75),
    ]);
    p.paint(skull, (x, y) => x > 18.4 || y > 9.2 ? slimeD : slime);
    p.erase(ellipse(13.9, 5, 1.5, 1.6));
    p.erase(ellipse(18.1, 5, 1.5, 1.6));
    p.erase(poly([16, 6.4, 15.2, 7.8, 16.8, 7.8]));
    for (final x in [14.0, 16.0, 18.0]) {
      p.erase(rectS(x - p.by(0.0, .2), 9, x + p.by(1.0, .2), 10.4));
    }
    // The title, lit from above, dripping below.
    final title = p.bitsShape(font5.text('GLOOP'), 1.5, 11.6);
    p.paint(title, (x, y) => y < 14 ? white : (y > 17.4 ? slimeD : slime));
    for (final (x, len) in [
      (4.0, 1.6),
      (15.0, 2.0),
      (21.0, 1.0),
      (27.0, 1.8),
    ]) {
      p.fill(capsule(x, 18.2, x, 18.2 + len, .55), slimeD);
    }
    p.outlineAll(p.c('dark'), px: p.by(1, 2));
    // The menu.
    p.fill(p.bitsShape(font3.text('START'), 8, 21), white);
    p.fill(poly([3.6, 21, 6.4, 23.5, 3.6, 26]), slime);
    // (CONTINUE is a dot too wide for the chest: its I is one dot.)
    final go = Bits.join([
      for (final ch in 'CONTINUE'.split(''))
        ch == 'I'
            ? Bits.rows(const ['#', '#', '#', '#', '#'])
            : font3.glyph(ch),
    ]);
    p.fill(p.bitsShape(go, p.by(0.0, .5), 27), slimeD);
  },
);
