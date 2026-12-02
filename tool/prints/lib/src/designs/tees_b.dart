/// Prints 6-10: YO mascots, grin skull, shoe jump, wire dunk, sitcom grid.
library;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesB = <PrintDesign>[
  _yoMascots,
  _grinSkull,
  _shoeJump,
  _wireDunk,
  _sitcomGrid,
];

// ------------------------------------------------------------ YO! mascots

void _critter(Pen p, String kind, double cx) {
  final ink = p.c('ink');
  const cy = 23.6;
  p.frame(cx, cy, () {
    switch (kind) {
      case 'frog':
        final shirt = rrect(-3.6, 3.2, 3.6, 7.6, 1.2);
        p.fill(shirt, p.c('gold'));
        p.edge(shirt, ink, px: p.by(1, 2));
        final head = ellipse(0, 0, 4.7, 3.7);
        p.paint(
          head,
          p.dome(
            0,
            0,
            5,
            4,
            [p.c('greenD'), p.c('green')],
            hard: !p.hi,
            bias: .1,
          ),
        );
        for (final sx in [-2.7, 2.7]) {
          final eye = ellipse(sx, -2.9, 1.8, 1.8);
          p.fill(eye, p.c('green'));
          p.edge(eye, ink, px: p.by(1, 2));
          p.fill(ellipse(sx, -2.9, 1.15, 1.15), p.c('white'));
          p.fill(ellipse(sx + .3, -2.7, p.by(.5, .55), p.by(.5, .55)), ink);
        }
        p.edge(head, ink, px: p.by(1, 2), emptyOnly: false);
        // wide mouth
        p.ppath([-3.4, 1.0, -1.6, 2.2, 1.6, 2.2, 3.4, 1.0], ink);
        if (p.hi) {
          p.fill(ellipse(0, 1.6, 1.8, .6), p.c('hot'));
          p.fill(ellipse(-1.4, -.4, .4, .4), p.c('greenD'));
          p.fill(ellipse(1.4, -.4, .4, .4), p.c('greenD'));
        }
        // cap between the eyes, brim sideways
        p.fill(
          poly([-1.8, -3.6, 1.8, -3.6, 1.4, -5.8, -1.4, -5.8]),
          p.c('hot'),
        );
        p.fill(rectS(-2.6, -3.9, 4.0, -3.1), p.c('hotD'));
        p.edge(
          union([
            poly([-1.8, -3.6, 1.8, -3.6, 1.4, -5.8, -1.4, -5.8]),
            rectS(-2.6, -3.9, 4.0, -3.1),
          ]),
          ink,
          px: p.by(1, 2),
        );
      case 'cat':
        final shirt = rrect(-3.6, 3.2, 3.6, 7.6, 1.2);
        p.fill(shirt, p.c('green'));
        p.edge(shirt, ink, px: p.by(1, 2));
        for (final sg in [-1.0, 1.0]) {
          final ear = poly([sg * 4.4, -.8, sg * 3.9, -5.4, sg * 1.2, -3.2]);
          p.fill(ear, p.c('gold'));
          p.fill(
            poly([sg * 3.7, -1.6, sg * 3.5, -4.0, sg * 2.3, -3.0]),
            p.c('hotD'),
          );
          p.edge(ear, ink, px: p.by(1, 2));
        }
        final head = ellipse(0, 0, 4.6, 3.8);
        p.paint(
          head,
          p.dome(
            0,
            0,
            5,
            4,
            [p.c('goldD'), p.c('gold')],
            hard: !p.hi,
            bias: .12,
          ),
        );
        p.edge(head, ink, px: p.by(1, 2));
        for (final sx in [-1.9, 1.9]) {
          p.fill(ellipse(sx, .2, 1.1, 1.3), p.c('white'));
          p.fill(ellipse(sx, .4, p.by(.55, .5), p.by(.55, .75)), ink);
        }
        p.fill(ellipse(0, 1.7, .8, .55), p.c('hot'));
        p.ppath([-4.8, 1.4, -2.4, 2.0], ink);
        p.ppath([4.8, 1.4, 2.4, 2.0], ink);
        if (p.hi) {
          p.ppath([0, 2.3, 0, 3.0], ink, hi: 2);
          p.ppath([0, 3.0, -1.2, 3.4], ink, hi: 2);
          p.ppath([0, 3.0, 1.2, 3.4], ink, hi: 2);
        }
        // cap, tilted, ears out the side
        final cap = union([
          ellipse(.4, -3.3, 3.0, 1.9),
          rectS(-3.4, -3.3, 4.6, -2.7),
        ]);
        p.fill(cap, p.c('green'));
        p.fill(rectS(-3.4, -3.3, 4.6, -2.7), p.c('greenD'));
        p.edge(cap, ink, px: p.by(1, 2));
      default: // pigeon
        final shirt = rrect(-3.6, 3.2, 3.6, 7.6, 1.2);
        p.fill(shirt, p.c('hot'));
        p.edge(shirt, ink, px: p.by(1, 2));
        p.fill(ellipse(0, 3.6, 3.7, 2.0), p.c('greenD'));
        p.fill(ellipse(0, 3.2, 2.8, 1.2), p.c('green'));
        final head = ellipse(0, -.2, 3.9, 3.7);
        p.paint(
          head,
          p.dome(
            0,
            0,
            4,
            4,
            [p.c('grey'), p.c('cream')],
            hard: !p.hi,
            bias: .2,
          ),
        );
        p.edge(head, ink, px: p.by(1, 2));
        for (final sx in [-2.0, 2.0]) {
          p.fill(ellipse(sx, -.6, 1.0, 1.0), p.c('gold'));
          p.fill(ellipse(sx, -.6, p.by(.5, .5), p.by(.5, .5)), ink);
        }
        final beak = poly([-1.2, .6, 1.2, .6, 0, 3.2]);
        p.fill(beak, p.c('gold'));
        p.edge(beak, ink, px: p.by(1, 2));
        // cap worn backwards: brim behind
        final cap = ellipse(0, -3.4, 3.1, 1.9);
        p.fill(cap, p.c('hot'));
        p.fill(rectS(-4.6, -3.4, 3.0, -2.7), p.c('hotD'));
        p.edge(union([cap, rectS(-4.6, -3.4, 3.0, -2.7)]), ink, px: p.by(1, 2));
    }
  });
}

final _yoMascots = PrintDesign(
  id: 'yo_mascots',
  title: 'YO! mascots',
  catalog: 'print_yo_mascots',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1B1A1F),
    Ink('hot', 0xD93A2B),
    Ink('hotD', 0x8E1E1E),
    Ink('gold', 0xF4B71F),
    Ink('goldD', 0xB97A12),
    Ink('green', 0x2F9E4B),
    Ink('greenD', 0x16642D),
    Ink('cream', 0xF4EAD0),
    Ink('grey', 0xA9AEB8),
    Ink('white', 0xFAFAF5),
  ],
  bestOn: const ['cream', 'white'],
  notes:
      'Full-colour fixed ink (red / gold / green). Keep it on light cloth. '
      'The title bands (green, gold, red) are one print layer; to recolour '
      'for a team, swap hot / gold / green in the palette.',
  draw: (p) {
    final ink = p.c('ink');
    final y0 = 1.2, y1 = 13.6;
    final letterY = poly([
      1,
      y0,
      5.6,
      y0,
      7.2,
      4.8,
      8.8,
      y0,
      13.2,
      y0,
      9.3,
      7.6,
      9.3,
      y1,
      4.9,
      y1,
      4.9,
      7.6,
    ]);
    final letterO = diff(
      rrect(14.2, y0, 25.6, y1, 3.6),
      rrect(17.8, y0 + 3.6, 22, y1 - 3.6, 1.4),
    );
    final bang = union([
      rectS(27.2, y0, 30.8, 9.4),
      rectS(27.2, 11.2, 30.8, y1),
    ]);
    final sh = union([letterY, letterO, bang]);
    final third = (y1 - y0) / 3;
    p.paint(
      sh,
      (x, y) => y < y0 + third
          ? p.c('green')
          : (y < y0 + third * 2 ? p.c('gold') : p.c('hot')),
    );
    p.fill(
      inter(sh, (x, y) => y >= y0 + third && y < y0 + third + p.by(1.0, .5)),
      p.c('greenD'),
    );
    p.outlineAll(ink, px: p.by(1, 2));
    p.dropShadow(p.c('hotD'), p.by(1.0, .75), p.by(1.0, .75));
    if (p.hi) {
      // bevel highlights on the letters
      for (final r in [
        rectS(5.4, y0 + .5, 6.4, y0 + 2),
        rectS(15.4, y0 + .8, 22, y0 + 1.6),
        rectS(27.6, y0 + .6, 28.4, 8.8),
      ]) {
        p.fill(inter(sh, r), p.c('white'));
      }
    }
    _critter(p, 'frog', 6.6);
    _critter(p, 'cat', 16);
    _critter(p, 'pigeon', 25.4);
  },
);

// ------------------------------------------------------------ grin skull

final _grinSkull = PrintDesign(
  id: 'grin_skull',
  title: 'VELVET MOTORS grin skull',
  catalog: 'print_grin_skull',
  width: 32,
  height: 32,
  inks: const [
    Ink('bone', 0xEAE3CC),
    Ink('boneD', 0xA79D84),
    Ink('void', 0x17171B, 'cloth'),
  ],
  bestOn: const ['black'],
  notes:
      'One-colour print drawn for a washed-black tee: bone + boneD are '
      'fixed ink, void is the garment colour showing through (eyes, mouth, '
      'cracks, worn patches), so it works on any dark cloth. The wear is '
      'knocked out of the picture itself (transparent pixels).',
  draw: (p) {
    final bone = p.c('bone'), dark = p.c('boneD'), v = p.c('void');
    // (The skull a little smaller, to leave room for taller letters.)
    p.frame(3.2, 0, sx: .8, () {
      final cranium = ellipse(16, 9.6, 11.4, 8.8);
      final jaw = rrect(5.2, 11.5, 26.8, 20.4, 3.2);
      final head = union([cranium, jaw]);
      p.paint(head, (x, y) {
        final t = ((x - 6) / 20 * .5 + (y - 2) / 18 * .6);
        return p.ramp([bone, dark], (t - .55) * 3, hard: !p.hi);
      });
      // eyes (cartoon sockets with a bright dot), nose, brow cracks
      for (final ex in [11.2, 20.8]) {
        p.fill(ellipse(ex, 9.8, 3.5, 3.9), v);
        p.fill(
          ellipse(
            ex + (ex < 16 ? .9 : -.9),
            10.6,
            p.by(1.0, 1.1),
            p.by(1.0, 1.1),
          ),
          bone,
        );
      }
      p.fill(poly([14.6, 13.4, 17.4, 13.4, 16, 15.6]), v);
      // grin: wide mouth with two rows of teeth
      final mouth = rrect(6.6, 15.3, 25.4, 19.6, 1.8);
      p.fill(mouth, v);
      for (var i = 0; i < 6; i++) {
        final x = 7.3 + i * 3.0;
        p.fill(rectS(x, 15.3, x + 2, 17.6), bone);
        p.fill(rectS(x + 1.5, 17.7, x + 3.5 > 25 ? 25 : x + 3.5, 19.6), bone);
      }
      if (p.hi) {
        // cheekbone hatching and tooth shading
        for (var i = 0; i < 5; i++) {
          p.ppath(
            [6.8 + i * .7, 12.6 + i * .5, 8.2 + i * .7, 13.2 + i * .5],
            dark,
            hi: 2,
          );
          p.ppath(
            [25.2 - i * .7, 12.6 + i * .5, 23.8 - i * .7, 13.2 + i * .5],
            dark,
            hi: 2,
          );
        }
        for (var i = 0; i < 6; i++) {
          final x = 7.3 + i * 3.0;
          p.fill(rectS(x + 1.4, 15.3, x + 2, 17.6), dark);
        }
      }
      // cracks
      p.ppath([20, 1.6, 18.6, 3.6, 19.6, 5, 18.2, 6.6], v, hi: 2);
      p.ppath([8, 4.4, 9.6, 5.8, 8.8, 7.6], v, hi: 2);
    });
    // title
    for (final (t, x, y) in [
      (font4.text('VELVET'), 2.0, 17.0),
      (font4.text('MOTORS'), 1.0, 25.0),
    ]) {
      p.fill(p.bitsShape(t, x, y, k: 1), bone);
    }
    // worn print: knock noise out (the skull; the words only a little)
    p.distress(
      rectS(0, 0, 32, 16.6),
      freq: p.by(.5, .55),
      threshold: p.by(.82, .74),
      seed: 5,
      fine: p.by(.15, .2),
    );
    p.distress(
      rectS(0, 16.6, 32, 32),
      freq: .7,
      threshold: p.by(.93, .85),
      seed: 9,
      fine: p.by(0.0, .25),
    );
  },
);

// ------------------------------------------------------------ shoe jump

final _shoeJump = PrintDesign(
  id: 'shoe_jump',
  title: 'Big-head kid over a giant shoe',
  catalog: 'print_shoe_jump',
  width: 32,
  height: 32,
  inks: const [
    Ink('ink', 0x1A1A24),
    Ink('skin', 0xF2B58A),
    Ink('skinD', 0xD58B63),
    Ink('hair', 0x5A2E18),
    Ink('hairL', 0xB8662A),
    Ink('shirt', 0x2F6FE0),
    Ink('shirtD', 0x1E48A0),
    Ink('short', 0xF2C230),
    Ink('soleW', 0xF3EFE4),
    Ink('soleG', 0x9A9CAA),
    Ink('tread', 0x3A3C48),
    Ink('pop', 0xE5502C),
    Ink('white', 0xFFFFFF),
  ],
  bestOn: const ['white', 'cream'],
  notes:
      'Fixed full-colour ink. The sole\'s white (soleW) and the kid\'s eye '
      'white may take cloth_light if you want the shoe to look printed in '
      'one colour on coloured tees.',
  draw: (p) {
    final ink = p.c('ink');
    // giant shoe sole across the bottom
    final sole = rrect(.8, 20.4, 31.2, 31.2, 3.4);
    p.fill(sole, p.c('soleG'));
    p.fill(rrect(.8, 20.4, 31.2, 25, 3.0), p.c('soleW'));
    p.fill(rectS(.8, 24.6, 31.2, 25.6), p.c('pop'));
    // tread: lugs and chevrons
    if (p.hi) {
      for (var x = 2.0; x < 30; x += 3.0) {
        p.ppath([x, 26.4, x + 1.5, 28.2, x + 3.0, 26.4], p.c('tread'), hi: 3);
        p.ppath([x, 28.6, x + 1.5, 30.4, x + 3.0, 28.6], p.c('tread'), hi: 3);
      }
      p.ppath([3, 22.8, 29, 22.8], p.c('soleG'), hi: 2);
    } else {
      for (var x = 2; x < 30; x += 3) {
        p.fill(rectS(x.toDouble(), 26.4, x + 1.6, 30.0), p.c('tread'));
      }
    }
    p.edge(sole, ink, px: p.by(1, 3));
    // dust under the sole's toe
    // kid: legs, body, arms, head
    for (final (x0, y0, x1, y1) in [
      (14.2, 18.0, 10.8, 19.2),
      (17.8, 18.0, 21.4, 19.0),
    ]) {
      p.fill(capsule(x0, y0, x1, y1, 1.2 + p.by(.45, .35)), ink);
      p.fill(capsule(x0, y0, x1, y1, 1.2), p.c('skin'));
    }
    for (final sx in [10.0, 22.4]) {
      final shoe = ellipse(sx, 19.3, 2.0, 1.2);
      p.fill(shoe, p.c('white'));
      p.edge(shoe, ink, px: p.by(1, 2));
      p.fill(rectS(sx - 1.6, 19.9, sx + 1.6, 20.3), p.c('pop'));
    }
    for (final (x0, y0, x1, y1) in [
      (13.3, 15.2, 8.2, 11.4),
      (18.7, 15.2, 23.8, 10.8),
    ]) {
      p.fill(capsule(x0, y0, x1, y1, 1.15 + p.by(.45, .35)), ink);
      p.fill(capsule(x0, y0, x1, y1, 1.15), p.c('skin'));
      p.fill(ellipse(x1, y1, 1.5, 1.5), p.c('skin'));
      p.edge(ellipse(x1, y1, 1.5, 1.5), ink, px: p.by(1, 2), emptyOnly: true);
    }
    final torso = rrect(12.6, 13.6, 19.4, 18.8, 1.6);
    p.paint(torso, (x, y) => x > 17.4 ? p.c('shirtD') : p.c('shirt'));
    p.fill(rectS(12.6, 17.2, 19.4, 18.8), p.c('short'));
    p.edge(torso, ink, px: p.by(1, 2));
    // big head
    final head = ellipse(16, 8.4, 6.2, 5.8);
    p.paint(
      head,
      p.dome(
        16,
        8.4,
        6.2,
        5.8,
        [p.c('skinD'), p.c('skin')],
        hard: !p.hi,
        bias: .22,
      ),
    );
    final hair = poly([
      9.4,
      8,
      9.6,
      5,
      10.6,
      2.6,
      12.6,
      4.6,
      14.2,
      1.6,
      16,
      4.4,
      17.8,
      1.6,
      19.4,
      4.6,
      21.4,
      2.6,
      22.4,
      5,
      22.6,
      8,
      21,
      6,
      16,
      5.2,
      11,
      6,
    ]);
    p.edge(union([head, hair]), ink, px: p.by(1, 2));
    p.fill(hair, p.c('hair'));
    p.fill(poly([13, 4.4, 14.2, 1.6, 15.2, 4.2]), p.c('hairL'));
    // face
    for (final ex in [13.4, 18.6]) {
      p.fill(ellipse(ex, 9.2, p.by(.85, .95), 1.3), p.c('white'));
      p.fill(ellipse(ex + .15, 9.4, p.by(.6, .6), p.by(.9, .95)), ink);
    }
    p.fill(ellipse(16, 12.1, 2.1, 1.25), ink);
    p.fill(rectS(14.6, 11.3, 17.4, 12.0), p.c('white'));
    p.fill(ellipse(11.8, 11.4, .9, .6), p.c('pop'));
    p.fill(ellipse(20.2, 11.4, .9, .6), p.c('pop'));
    p.cell(16, 10, p.c('skinD'));
    // jump lines
    for (final (x0, y0, x1, y1) in [
      (2.0, 4.0, 5.0, 4.0),
      (1.0, 8.0, 5.0, 8.0),
      (27.0, 4.5, 30.5, 4.5),
      (28.0, 14.0, 31.0, 14.0),
    ]) {
      p.pline(x0, y0, x1, y1, ink);
    }
    if (p.hi) {
      p.sparkle(5, 14, 1.5, p.c('short'));
      p.sparkle(27.5, 8.5, 1.2, p.c('pop'));
    }
  },
);

// ------------------------------------------------------------ wire dunk

final _wireDunk = PrintDesign(
  id: 'wire_dunk',
  title: 'Wireframe dunk',
  catalog: 'print_wire_dunk',
  width: 32,
  height: 32,
  inks: const [
    Ink('cyan', 0x3FE8FF),
    Ink('cyanD', 0x18647F),
    Ink('mag', 0xFF3EC8),
    Ink('magD', 0x7A1B6B),
    Ink('white', 0xF4FBFF),
  ],
  bestOn: const ['black'],
  notes:
      'Neon on dark: every colour is fixed ink (glow halos are the darker '
      'cyanD / magD, which fade into dark cloth). Needs a dark garment.',
  draw: (p) {
    final cores = <(List<double>, int)>[];
    final halos = <(List<double>, int)>[];
    void wire(List<double> pts, String core, String halo, {bool glow = true}) {
      cores.add((pts, p.c(core)));
      if (glow) halos.add((pts, p.c(halo)));
    }

    // floor grid: horizon at y=19.5 with vanishing point (16, 19.5)
    for (var i = -5; i <= 5; i++) {
      wire(
        [16 + i * 2.8, 23.0, 16 + i * 7.5, 32.0],
        'mag',
        'magD',
        glow: false,
      );
    }
    for (final y in [21.4, 24.2, 28.2]) {
      wire([0, y, 32, y], 'mag', 'magD', glow: false);
    }
    // hoop: board, rim, net
    wire([21, 2.5, 30.5, 2.5, 30.5, 9, 21, 9, 21, 2.5], 'cyan', 'cyanD');
    wire([24, 5.5, 27.5, 5.5, 27.5, 8, 24, 8, 24, 5.5], 'cyan', 'cyanD');
    wire([19.5, 10.5, 24.5, 10.5], 'mag', 'magD');
    wire(
      [19.5, 10.5, 20.6, 15, 22, 17, 23.4, 15, 24.5, 10.5],
      'white',
      'magD',
      glow: p.hi,
    );
    wire([21.4, 10.5, 22, 17], 'white', 'magD', glow: false);
    wire([22.8, 10.5, 22.2, 17], 'white', 'magD', glow: false);
    // figure: head ring, spine, arms, legs
    final fig = <List<double>>[
      [10.6, 8.4, 12.2, 7.4, 13.6, 8.4, 12.2, 9.6, 10.6, 8.4], // head
      [12, 9.8, 10.6, 15.6], // spine
      [11.9, 10.8, 15.4, 8.4, 18.4, 6.6], // dunking arm up to the ball
      [11.7, 11.4, 7.6, 9.8, 5.2, 11.8], // back arm
      [10.6, 15.6, 7.0, 18.0, 3.6, 16.6], // back leg
      [10.6, 15.6, 14.2, 17.6, 16.6, 19.4], // front leg
    ];
    for (final f in fig) {
      wire(f, 'cyan', 'cyanD');
    }
    if (p.hi) {
      // second contour on the limbs: wire tubes
      for (final f in [
        [12.3, 10.4, 15.9, 8.0, 18.7, 6.2],
        [12.2, 11.9, 8.1, 10.4, 5.6, 12.4],
        [11.1, 15.9, 7.5, 18.6, 4.0, 17.2],
        [11.2, 15.9, 14.8, 18.1, 17.0, 19.9],
        [12.6, 9.9, 11.2, 15.6],
      ]) {
        wire(f, 'cyan', 'cyanD');
      }
    }
    // ball above the rim with meridians
    final bx = 20.2, by = 6.2;
    for (final (pts) in [
      [bx - 2.6, by, bx + 2.6, by],
      [bx, by - 2.6, bx, by + 2.6],
    ]) {
      wire(pts, 'mag', 'magD');
    }
    // halos first, then cores
    for (final (pts, c) in halos) {
      p.ppath(pts, c, lo: 3, hi: 9);
    }
    // re-cut: the halos must not cover the cores drawn so far
    for (final (pts, c) in cores) {
      p.ppath(pts, c, lo: 1, hi: 3);
    }
    // ball outline (a ring) in magenta with a white hotspot
    p.edge(
      ellipse(bx, by, 2.6, 2.6),
      p.c('mag'),
      px: p.by(1, 3),
      outside: false,
    );
    p.sparkle(bx - 1, by - 1, p.by(.0, 1.0), p.c('white'));
    p.cell(bx.floor() - 1, by.floor() - 1, p.c('white'));
    // glints
    p.cell(18, 7, p.c('white'));
    p.cell(1, 2, p.c('cyan'));
    p.cell(29, 14, p.c('mag'));
    p.sparkle(3.5, 5.5, p.by(0, 1.4), p.c('white'));
  },
);

// ------------------------------------------------------------ sitcom grid

/// One of the cast's faces on its tile (see [_face]), for other prints
/// that show them: with [castInks] in the design's palette.
void castFace(Pen p, int n, double ox, double oy) => _face(p, n, ox, oy);

void _face(Pen p, int n, double ox, double oy) {
  final ink = p.c('ink');
  p.frame(ox, oy, () {
    const bgs = ['bgA', 'bgB', 'bgC'];
    p.fill(rectS(0, 0, 10, 7), p.c(bgs[n % 3]));
    // 0 Juno (blue bob, amber eyes) 1 Kei (red) 2 Bo (brown) 3 grandpa
    // 4 cap kid 5 afro 6 pigtails 7 glasses 8 bald grin
    const skins = [
      'skinA',
      'skinA',
      'skinB',
      'skinA',
      'skinB',
      'skinC',
      'skinA',
      'skinB',
      'skinC',
    ];
    final skin = p.c(skins[n]);
    final face = ellipse(5, 4.4, 2.8, 2.7);
    final body = ellipse(5, 8.2, 3.6, 2.4);
    final tops = [
      p.c('hot'),
      p.c('white'),
      p.c('ink'),
      p.c('goldS'),
      p.c('hot'),
      p.c('bgB'),
      p.c('white'),
      p.c('ink'),
      p.c('hot'),
    ];
    p.fill(body, tops[n]);
    // hair behind
    switch (n) {
      case 0:
        p.fill(rrect(1.4, .7, 8.6, 6.8, 2.2), p.c('blue')); // bob
      case 1:
        p.fill(ellipse(5, 3.6, 3.4, 3.1), p.c('red'));
        p.fill(poly([2.4, 1.6, 3.4, -.2, 4.2, 1.2]), p.c('red'));
      case 2:
        p.fill(ellipse(5, 3.4, 3.1, 2.8), p.c('brown'));
      case 3:
        p.fill(ellipse(2.1, 4.4, 1.2, 1.8), p.c('grey'));
        p.fill(ellipse(7.9, 4.4, 1.2, 1.8), p.c('grey'));
      case 5:
        p.fill(ellipse(5, 2.8, 4.4, 3.3), p.c('ink'));
      case 6:
        p.fill(ellipse(1.6, 4.4, 1.3, 1.9), p.c('orange'));
        p.fill(ellipse(8.4, 4.4, 1.3, 1.9), p.c('orange'));
        p.fill(ellipse(5, 3.2, 3.0, 2.5), p.c('orange'));
      case 7:
        p.fill(ellipse(5, 3.0, 3.0, 2.2), p.c('ink'));
    }
    p.fill(face, skin);
    // fringe / hat on top
    switch (n) {
      case 0:
        p.fill(rectS(2.4, 1.2, 7.6, 3.0), p.c('blue'));
        p.fill(poly([2.4, 3.0, 4.4, 2.2, 3.4, 3.8]), p.c('blue'));
      case 1:
        p.fill(
          poly([
            2.2,
            3.0,
            3.6,
            1.6,
            5,
            2.8,
            6.6,
            1.5,
            7.8,
            3.0,
            7.4,
            2.0,
            5,
            .8,
            2.6,
            2.0,
          ]),
          p.c('red'),
        );
      case 2:
        p.fill(rectS(2.4, 1.6, 7.6, 2.8), p.c('brown'));
      case 3:
        p.fill(rectS(3.0, 3.2, 7.0, 3.6), p.c('bgA')); // bald dome shine
      case 4:
        p.fill(poly([2.0, 3.2, 2.6, 1.0, 7.4, 1.0, 8.0, 3.2]), p.c('hot'));
        p.fill(rectS(1.2, 3.0, 5.6, 3.8), p.c('hot'));
      case 5:
        p.fill(rectS(2.2, 1.6, 7.8, 2.6), p.c('ink'));
      case 6:
        p.fill(rectS(2.6, 1.8, 7.4, 2.8), p.c('orange'));
      case 7:
        p.fill(rectS(2.4, 1.6, 7.6, 2.8), p.c('ink'));
    }
    // eyes
    void eye(double x, double y, int c) {
      if (p.hi) {
        p.fill(ellipse(x + .5, y + .5, .75, .8), p.c('white'));
        p.fill(ellipse(x + .5, y + .6, .45, .55), c);
        p.fill(ellipse(x + .3, y + .35, .15, .15), p.c('white'));
      } else {
        p.fill(rectS(x, y, x + 1, y + 1), c);
      }
    }

    final ec = n == 0 ? p.c('amber') : ink;
    if (n == 7) {
      // round glasses
      for (final x in [3.2, 6.0]) {
        p.edge(
          ellipse(x + .5, 4.0, 1.3, 1.2),
          ink,
          px: p.by(1, 2),
          outside: false,
        );
        p.fill(ellipse(x + .5, 4.0, p.by(.5, .8), p.by(.5, .8)), p.c('white'));
        eye(x, 3.5, ink);
      }
      p.fill(rectS(4.5, 3.8, 5.5, 4.1), ink);
    } else {
      eye(3.6, 3.6, ec);
      eye(5.8, 3.6, ec);
    }
    // nose and mouth
    if (n == 3) {
      p.fill(rectS(3.6, 5.1, 6.4, 5.8), p.c('grey')); // moustache
    } else if (n == 8) {
      p.fill(ellipse(5, 5.4, 1.5, .9), ink); // big grin
      p.fill(rectS(4.0, 4.8, 6.0, 5.2), p.c('white'));
    } else {
      p.fill(rectS(4, 5, 6, 6), n % 2 == 0 ? p.c('hot') : ink);
      if (!p.hi && n % 2 == 0) p.fill(rectS(4, 5, 6, 6), ink);
    }
    if (p.hi) {
      p.fill(ellipse(5, 4.9, .45, .35), p.c('skinD'));
      p.fill(ellipse(3.0, 5.0, .6, .45), p.c('hot'));
      p.fill(ellipse(7.0, 5.0, .6, .45), p.c('hot'));
    }
    if (n == 4 || n == 2) {
      p.fill(rectS(2.4, 3.6, 2.8, 4.1), skin);
    }
  });
}

/// The colours the cast's faces are drawn in.
const castInks = [
  Ink('ink', 0x1B1A22),
  Ink('skinA', 0xF6CDA8),
  Ink('skinB', 0xD49A6C),
  Ink('skinC', 0x8A5A3C),
  Ink('skinD', 0xB97A58),
  Ink('blue', 0x3A5BE0),
  Ink('red', 0xE2384C),
  Ink('brown', 0x6A4630),
  Ink('orange', 0xF08A2E),
  Ink('grey', 0xC8C8D2),
  Ink('amber', 0xF09A1E),
  Ink('bgA', 0xF7D9C4),
  Ink('bgB', 0xCFE8D6),
  Ink('bgC', 0xD8D0F0),
  Ink('hot', 0xE8453C),
  Ink('white', 0xFAFAF5),
  Ink('goldS', 0xF4B71F),
];

final _sitcomGrid = PrintDesign(
  id: 'sitcom_grid',
  title: 'KOOKS sitcom grid',
  catalog: 'print_sitcom_grid',
  width: 32,
  height: 32,
  inks: castInks,

  bestOn: const ['white', 'cream'],
  notes:
      'Nine faces (Juno top left, Kei, Bo, then six originals) on pastel '
      'tiles with a KOOKS banner. 17 inks in the file only because goldS '
      '(grandpa shirt) is unused at PS1 size; drawn colours stay within 16.',
  draw: (p) {
    final ink = p.c('ink');
    for (var n = 0; n < 9; n++) {
      final cx = (n % 3) * 11.0, cy = (n ~/ 3) * 8.0;
      p.fill(rectS(cx - 1, cy - 1, cx + 11, cy + 8), ink);
    }
    for (var n = 0; n < 9; n++) {
      _face(p, n, (n % 3) * 11.0, (n ~/ 3) * 8.0);
    }
    // banner
    // (Tall 5x7 letters: 3x5 ones broke up at PS1 size.)
    final plate = rectS(0, 24.6, 32, 32);
    p.fill(plate, ink);
    p.fill(rectS(0, 25, 32, 32), p.c('hot'));
    final t = font5.text('KOOKS');
    final bx = ((32 - t.w) / 2).floorToDouble();
    if (p.hi) p.fill(p.bitsShape(t, bx + .5, 25.5), ink);
    p.fill(p.bitsShape(t, bx, 25.0), p.c('white'));
    // rounded print corners (the card is the whole tile)
    p.erase(diff(rectS(0, 0, 32, 32), rrect(0, 0, 32, 32, p.by(1.6, 1.4))));
  },
);
