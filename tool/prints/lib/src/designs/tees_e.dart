/// SLACKR: our own parody of the 90s "attitude tee" brands. A slouchy
/// stick-figure slacker with messy spikes of hair and his hands in his
/// pockets, a boxy logo with a tagline under it, slogans that cannot be
/// bothered, and a back print of him falling off a skateboard.
library;

import '../design.dart';
import '../font.dart';
import '../pen.dart';

final teesE = <PrintDesign>[_logo, _brbNever, _notTrying, _skateBack];

const _inks = [
  Ink('bone', 0xE9E3CF),
  Ink('lime', 0xB7D36A),
  Ink('knock', 0x1E1B26, 'cloth'),
];

const _cloths = ['black', 'cream'];

/// The slacker, about 15 units tall, his feet at (0, 0) of the frame at
/// ([ox], [oy]), [k] times as big, turned by [angle]. [flail]: arms and
/// legs thrown out (falling).
void _slacker(
  Pen p,
  double ox,
  double oy,
  int ink, {
  double k = 1,
  double angle = 0,
  bool flail = false,
  bool lying = false,
}) {
  p.frame(ox, oy, angle: angle, sx: k, () {
    final r = p.hi ? .62 : .5;
    void limb(List<double> pts) => p.fill(strokePath(pts, r), ink);
    if (lying) {
      // Flat out: hands behind his head, one knee up.
      limb([0, -9.6, 0, -4.6]);
      limb([0, -9, -2.4, -10.6, -.6, -12.6]);
      limb([0, -4.6, .2, -.8]);
      limb([0, -4.6, -3, -2.6, -.4, -.6]);
      p.fill(ellipse(-.9, -.4, 1.7, .9), ink);
    } else {
      // Slumped: the head and shoulders forward, the hips back.
      limb([1.2, -9.6, -1, -7, .2, -4.6]);
    }
    if (flail) {
      limb([1, -9, -3, -10.4, -4.6, -12.4]);
      limb([1, -9, 3.8, -8.2, 5.4, -10.2]);
      limb([.2, -4.6, -2.8, -2.6, -4.4, -.6]);
      limb([.2, -4.6, 2.8, -3.4, 4.8, -4.2]);
      p.fill(ellipse(-5, -.2, 1.6, .9), ink);
      p.fill(ellipse(5.8, -4.4, .9, 1.6), ink);
    } else if (!lying) {
      // Hands in his pockets: elbows out, wrists at the hips.
      limb([1, -9, -3.4, -6.6, -.8, -4.8]);
      limb([1.2, -9, 3.6, -6.4, 1.2, -4.8]);
      limb([.2, -4.6, -1.8, -1]);
      limb([.2, -4.6, 2.2, -1]);
      p.fill(ellipse(-2.6, -.6, 1.8, .9), ink);
      p.fill(ellipse(3, -.6, 1.8, .9), ink);
    }
    // Head, and hair in uneven spikes.
    final hx = lying ? 0.0 : 1.8;
    p.fill(ellipse(hx, -12.2, 2.6, 2.5), ink);
    for (final (x0, x1, y1) in [
      (-1.9, -4.6, -15.0),
      (-1.0, -2.2, -17.4),
      (0.0, .4, -16.2),
      (1.0, 2.8, -17.6),
      (1.9, 4.6, -14.6),
    ]) {
      limb([hx + x0, -13.4, hx + x1, y1]);
    }
    if (p.hi) {
      // Half-shut eyes and a flat mouth.
      p.erase(rectS(hx - 1.3, -12.8, hx - .3, -12.3));
      p.erase(rectS(hx + .6, -12.8, hx + 1.6, -12.3));
      p.erase(rectS(hx - .6, -11.1, hx + 1.2, -10.8));
    }
  });
}

/// The logo: a box with the name knocked out of it.
void _box(Pen p, double x, double y, int ink, {bool small = false}) {
  final t = (small ? font3 : font4).text('SLACKR');
  final h = t.h + 4.0, w = t.w + 4.0;
  p.fill(rectS(x, y, x + w, y + h), ink);
  p.erase(p.bitsShape(t, x + 2, y + 2));
}

final _logo = PrintDesign(
  id: 'slackr_logo',
  title: 'SLACKR logo with the slacker',
  catalog: 'print_slackr',
  width: 32,
  height: 32,
  inks: _inks,
  bestOn: _cloths,
  notes:
      'Our own attitude-tee parody brand. The slacker over a boxy logo '
      '(the letters are knocked out: the cloth shows) and a small line '
      'under it. One ink (bone) with a lime line: for faded '
      'purple, forest green or charcoal cloth.',
  draw: (p) {
    final bone = p.c('bone');
    _slacker(p, 14.5, 17.2, bone, k: .98);
    _box(p, 0, 17.4, bone);
    // The small line under it.
    p.fill(rectS(0, 29.6, 33, 30.6), p.c('lime'));
  },
);

final _brbNever = PrintDesign(
  id: 'slackr_brb_never',
  title: 'SLACKR: BRB NEVER',
  catalog: 'print_slackr',
  width: 32,
  height: 32,
  inks: _inks,
  bestOn: _cloths,
  notes: 'Slogan tee: BRB big, NEVER under it in lime, the small logo box.',
  draw: (p) {
    final bone = p.c('bone');
    final brb = font4.text('BRB');
    p.fill(p.bitsShape(brb, 2, 0, k: 2), bone);
    final never = font5.text('NEVER');
    p.fill(p.bitsShape(never, 1, 15.5), p.c('lime'));
    _box(p, 2.5, 23.8, bone, small: true);
  },
);

final _notTrying = PrintDesign(
  id: 'slackr_not_trying',
  title: 'SLACKR: TOTALLY NOT TRYING',
  catalog: 'print_slackr',
  width: 32,
  height: 32,
  inks: _inks,
  bestOn: _cloths,
  notes:
      'Slogan tee: three stacked lines, NOT in lime in a bar, the '
      'slacker lying flat along the bottom, hands behind his head.',
  draw: (p) {
    final bone = p.c('bone');
    final a = font4.text('TOTALLY'), b = font4.text('NOT');
    final c = font4.text('TRYING');
    p.fill(p.bitsShape(a, ((32 - a.w) / 2).floorToDouble(), 0), bone);
    p.fill(rectS(0, 8, 32, 17), p.c('lime'));
    p.erase(p.bitsShape(b, ((32 - b.w) / 2).floorToDouble(), 9));
    p.fill(p.bitsShape(c, ((32 - c.w) / 2).floorToDouble(), 18), bone);
    // Lying down: his feet to the left, his head to the right.
    _slacker(p, 6, 30, bone, angle: 90, lying: true, k: 1.1);
    p.fill(rectS(0, 31.2, 32, 32), bone);
  },
);

final _skateBack = PrintDesign(
  id: 'slackr_skate_back',
  title: 'SLACKR back print: falling off the board',
  catalog: 'print_slackr',
  kind: 'back',
  width: 40,
  height: 24,
  inks: _inks,
  bestOn: _cloths,
  notes:
      'Back print: the slacker in mid-air, upside down, his skateboard '
      'flying the other way, and the logo in an oval.',
  draw: (p) {
    final bone = p.c('bone'), lime = p.c('lime');
    // The logo in an oval, bottom right.
    final t = font3.text('SLACKR');
    p.fill(ellipse(26, 18.5, 14, 5.5), bone);
    p.erase(p.bitsShape(t, 26 - t.w / 2, 16));
    p.fill(ring(26, 18.5, 14, 5.5, p.by(.0, .0)), bone);
    // The fall: tipped over, limbs everywhere.
    _slacker(p, 3.5, 2.4, bone, angle: 145, flail: true, k: 1.05);
    // The board, spinning away, and its wheels.
    p.frame(28, 6, angle: -24, () {
      p.fill(rrect(-7, -1, 7, .8, .9), lime);
      p.fill(ellipse(-4.4, 1.6, 1.1, 1.1), bone);
      p.fill(ellipse(4.4, 1.6, 1.1, 1.1), bone);
    });
    // Speed lines and a couple of stars.
    for (final (x, y, l) in [(17.0, 1.5, 4.0), (19.0, 9.5, 3.0)]) {
      p.fill(rectS(x, y, x + l, y + p.by(1.0, .5)), bone);
    }
    p.fill(star(37, 2.5, 1.8, .8), lime);
    p.fill(star(1.8, 20.5, 1.6, .7), lime);
  },
);
