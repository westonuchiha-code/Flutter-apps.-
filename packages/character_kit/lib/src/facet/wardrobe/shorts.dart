import '../body.dart';
import '../fit.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'legwear.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;

/// Shorts and leggings: long baggy skater shorts, short shorts with a
/// curved split and binding, bike shorts, and leggings (plain and
/// striped). Bare legs below the hem are painted round like the base
/// set's (`paintLegSkin`); the hem's underside is dark.
enum _Kind { skater, short, bike, leggings, striped }

double _hemT(_Kind k) => switch (k) {
  _Kind.skater => 1.12,
  _Kind.short => 0.14,
  _Kind.bike => 0.6,
  _ => 2.0,
};

Cloth _cloth(_Kind k) => switch (k) {
  _Kind.skater => Cloth.twill,
  _Kind.short => Cloth.nylon,
  _ => Cloth.lycra,
};

List<LimbRing> _fit(BodyForm f, _Kind k) {
  final r = f.thighR;
  LimbRing ring(double t, double rr, {double z = 0, bool apart = false}) =>
      legRing(f, t, rr, z: z, apart: apart, v: (t / 2).clamp(0.0, 1.0));
  final hem = _hemT(k);
  List<LimbRing> bare(List<double> ts) => [
    for (final t in ts) ring(t, bareLegR(f, t)),
  ];
  switch (k) {
    case _Kind.skater:
      // Long and baggy, past the knee, standing off the leg.
      return [
        ring(-0.12, r * 0.95),
        ring(0.3, r * 1.3, z: -0.004, apart: true),
        ring(0.75, r * 1.34, z: 0.006, apart: true),
        ring(hem, r * 1.3, apart: true),
        ring(hem, bareLegR(f, hem)),
        ...bare([1.45, 2.0]),
      ];
    case _Kind.short:
      return [
        ring(-0.12, r * 0.94),
        ring(hem, r * 1.12, z: 0.003),
        ring(hem, bareLegR(f, hem)),
        ...bare([0.6, 1.0, 1.45, 2.0]),
      ];
    case _Kind.bike:
      return [
        ring(-0.12, r * 0.92),
        ring(0.3, r * 1.04),
        ring(hem, bareLegR(f, hem) * 1.07),
        ring(hem, bareLegR(f, hem)),
        ...bare([1.0, 1.45, 2.0]),
      ];
    case _Kind.leggings || _Kind.striped:
      return [
        ring(-0.12, r * 0.92),
        for (final t in [0.3, 1.0, 1.4, 1.72, 2.0])
          ring(t, bareLegR(f, t) * 1.05),
      ];
  }
}

void _paintLeg(Painter p, FacetSpec s, _Kind k) {
  final c = s.palette;
  p.region(Tex.leg);
  final w = p.w, h = p.h;
  const lf = Tex.legFront;
  final fx = lf * w, outer = (lf - 0.25) * w, back = (lf + 0.5) * w;
  final inner = (lf + 0.25) * w;
  double row(double t) => t / 2 * h;
  final cloth = _cloth(k);
  final light = clothLight(cloth, c.bottom);
  final deep = mixColor(c.bottomShade, c.line, 0.45);
  final trim = bottomTrimOf(s, switch (k) {
    _Kind.skater => shadeColor(c.bottom, 0.8),
    _Kind.short => _white,
    _Kind.bike => mixColor(c.bottom, c.line, 0.6),
    _ => mixColor(c.bottom, _white, 0.7),
  });
  final knee = row(1), hem = row(_hemT(k));
  final bareLeg = hem < h - 1;
  if (bareLeg) paintLegSkin(p, s, hem + 1.7, h, kneeRow: knee);
  p.rect(0, 0, w, hem, c.bottom);
  paintCloth(p, s, cloth, 0, 0, w, hem);
  paintSideShade(p, lf, 0, hem, c.bottomShade);
  if (cloth != Cloth.twill) {
    nylonSheen(p, 2, hem - 2, light, (x, y) {
      final d = ((x - fx + 2) / w) % 1;
      return 1 - (d > 0.5 ? 1 - d : d) / 0.05;
    }, max: cloth == Cloth.nylon ? 0.5 : 0.35);
  }
  switch (k) {
    case _Kind.skater:
      paintWrapped(p, (o) {
        // A broad tape down the outside, a side pocket, soft folds.
        p.rect(o + outer - 1.5, 0, o + outer + 1.5, hem, trim);
        p.rect(o + outer - 1.5, 0, o + outer - 1, hem, shadeColor(trim, 0.7));
        p.line(
          o + outer + 2.5,
          row(0.06),
          o + outer + 4,
          row(0.36),
          c.bottomShade,
        );
        p.rect(o + inner - 0.5, 0, o + inner + 0.5, hem, c.bottomShade);
        paintKnee(p, o, fx, back, knee - 1, c.bottomShade);
        for (final (dx, t0, t1) in [(-4.0, 0.2, 0.8), (3.0, 0.4, 1.0)]) {
          paintFold(
            p,
            o + fx + dx,
            row(t0),
            o + fx + dx + 1.5,
            row(t1),
            c.bottomShade,
            light,
          );
        }
      });
      p.rect(0, hem - 2.2, w, hem, shadeColor(c.bottom, 1.1));
      paintStitch(p, 0, hem - 2.5, w, hem - 2.5, bottomThread(c), on: 1.5);
      paintHemUnder(p, s, hem);
    case _Kind.short:
      paintWrapped(p, (o) {
        // The curved split up the outside, bound in the trim, and the
        // binding round the hem.
        p.poly([
          (o + outer - 3, hem),
          (o + outer - 1.6, hem - 4),
          (o + outer, hem - 5),
          (o + outer + 1.6, hem - 4),
          (o + outer + 3, hem),
        ], c.skin);
        p.path(
          [
            (o + outer - 3.6, hem),
            (o + outer - 2.2, hem - 4.2),
            (o + outer, hem - 5.4),
            (o + outer + 2.2, hem - 4.2),
            (o + outer + 3.6, hem),
          ],
          trim,
          width: 1.1,
        );
        p.rect(o + inner - 0.5, 0, o + inner + 0.5, hem - 1, c.bottomShade);
      });
      p.rect(0, hem - 1.2, w, hem, trim);
      paintHemUnder(p, s, hem, trim);
    case _Kind.bike:
      paintWrapped(p, (o) {
        // A panel down the outside, seamed both sides.
        p.rect(o + outer - 2.5, 0, o + outer + 2.5, hem, trim);
        p.rect(o + outer - 2.8, 0, o + outer - 2.2, hem, c.bottomShade);
        p.rect(o + outer + 2.2, 0, o + outer + 2.8, hem, c.bottomShade);
        p.rect(o + inner - 0.4, 0, o + inner + 0.4, hem, c.bottomShade);
      });
      // The gripper hem.
      p.rect(0, hem - 2, w, hem, shadeColor(c.bottom, 0.85));
      p.rect(0, hem - 2, w, hem - 1.5, light, opacity: 0.5);
      paintHemUnder(p, s, hem);
    case _Kind.leggings || _Kind.striped:
      if (k == _Kind.striped) {
        // Bold stripes round the leg, a fine one between.
        for (var y = 2.0; y < h - 2; y += 5) {
          p.rect(0, y, w, y + 2, trim);
          p.rect(0, y + 3.2, w, y + 3.7, mixColor(trim, c.bottom, 0.5));
        }
        paintSideShade(p, lf, 0, h, c.bottomShade, max: 0.6);
      }
      paintWrapped(p, (o) {
        p.rect(o + inner - 0.4, 0, o + inner + 0.4, h, c.bottomShade);
        for (final d in [-1.2, 1.2]) {
          p.line(
            o + fx - 3,
            knee + d,
            o + fx + 3,
            knee + d + 0.5,
            c.bottomShade,
          );
        }
        p.line(o + back - 3, knee, o + back + 3, knee, c.bottomShade);
      });
      p.rect(0, h - 1.4, w, h, c.line);
  }
  paintCast(p, 0, 5, deep, max: 0.7);
}

SeatLook _seatLook(_Kind k) => switch (k) {
  _Kind.skater => const SeatLook(cloth: Cloth.twill, rise: -0.02),
  _Kind.short => const SeatLook(
    cloth: Cloth.nylon,
    waist: Waist.cord,
    fly: false,
    pockets: false,
    backPockets: false,
    ridge: false,
  ),
  _ => const SeatLook(
    cloth: Cloth.lycra,
    waist: Waist.flat,
    fly: false,
    pockets: false,
    backPockets: false,
    ridge: false,
    rise: 0.03,
  ),
};

void _seat(Painter p, FacetSpec s, double from, _Kind k) {
  final c = s.palette;
  paintBottomSeat(p, s, from, _seatLook(k));
  final w = p.w, h = p.h;
  final row = torsoRowOf(s, h);
  final band = seatBandRow(s, _seatLook(k), row);
  final trim = bottomTrimOf(s, mixColor(c.bottom, _white, 0.7));
  if (k == _Kind.striped) {
    for (var y = band + 6; y < h - 1; y += 5) {
      p.rect(0, y, w, y + 2, trim);
    }
  }
  if (k == _Kind.bike) {
    // The side panels run up to the band.
    final fx = Tex.torsoFront * w;
    paintWrapped(p, (o) {
      for (final d in [-1.0, 1.0]) {
        final x = o + fx + d * w * 0.25;
        p.rect(x - 2.5, band + 3.9, x + 2.5, h, trim);
      }
    });
  }
  if (k == _Kind.short) {
    p.rect(0, band, w, band + 2.6, trim);
    ribKnit(p, band, band + 2.6, shadeColor(trim, 0.8));
  }
}

BottomPart _part(
  _Kind k,
  String id,
  String label,
  double ease,
  List<String> channels,
  List<Colorway> colorways,
) => BottomPart(
  defaultFinish: FabricFinish.redraw,
  id: id,
  label: label,
  fit: (f) => _fit(f, k),
  seatEase: ease,
  paintLeg: (p, s) => _paintLeg(p, s, k),
  paintSeat: (p, s, from) => _seat(p, s, from, k),
  channels: channels,
  colorways: colorways,
);

const _two = [ColorChannel.bottom, ColorChannel.bottomTrim];

/// The shorts, in the order the creator lists them.
final List<BottomPart> shorts = [
  _part(
    _Kind.skater,
    'shorts_skater_baggy',
    'Skater shorts',
    1.18,
    _two,
    const [
      Colorway('Brick, sky tape', {
        ColorChannel.bottom: 0xFFA8442E,
        ColorChannel.bottomTrim: 0xFF8AD0FF,
      }),
      Colorway('Lime, purple tape', {
        ColorChannel.bottom: 0xFFA8D83A,
        ColorChannel.bottomTrim: 0xFF5A2A9A,
      }),
      Colorway('Charcoal, orange tape', {
        ColorChannel.bottom: 0xFF3A3C44,
        ColorChannel.bottomTrim: 0xFFFF7A1E,
      }),
      Colorway('Sand', {
        ColorChannel.bottom: 0xFFC8B48A,
        ColorChannel.bottomTrim: 0xFFAE9A70,
      }),
    ],
  ),
  _part(_Kind.short, 'shorts_short', 'Short shorts', 1.08, _two, const [
    Colorway('Cherry, white binding', {
      ColorChannel.bottom: 0xFFD8203A,
      ColorChannel.bottomTrim: 0xFFF6F4EE,
    }),
    Colorway('Turquoise, orange binding', {
      ColorChannel.bottom: 0xFF1EC0C0,
      ColorChannel.bottomTrim: 0xFFFF8A1E,
    }),
    Colorway('Lilac, black binding', {
      ColorChannel.bottom: 0xFFC0A4F0,
      ColorChannel.bottomTrim: 0xFF1C1C24,
    }),
    Colorway('Gold satin, white binding', {
      ColorChannel.bottom: 0xFFE8B83A,
      ColorChannel.bottomTrim: 0xFFF6F4EE,
    }),
  ]),
  _part(_Kind.bike, 'shorts_bike', 'Bike shorts', 1.03, _two, const [
    Colorway('Electric blue, neon yellow', {
      ColorChannel.bottom: 0xFF1E4AE8,
      ColorChannel.bottomTrim: 0xFFE8F82A,
    }),
    Colorway('Magenta, teal', {
      ColorChannel.bottom: 0xFFD81E8C,
      ColorChannel.bottomTrim: 0xFF1EB8B0,
    }),
    Colorway('Coral, navy', {
      ColorChannel.bottom: 0xFFFF7A62,
      ColorChannel.bottomTrim: 0xFF1E2A5A,
    }),
    Colorway('Black, grey', {
      ColorChannel.bottom: 0xFF1E1E24,
      ColorChannel.bottomTrim: 0xFF6A6C76,
    }),
  ]),
];

/// The leggings, in the order the creator lists them.
final List<BottomPart> leggings = [
  _part(
    _Kind.leggings,
    'leggings_plain',
    'Leggings',
    1.03,
    const [ColorChannel.bottom],
    const [
      Colorway('Grape', {ColorChannel.bottom: 0xFF5A2A8A}),
      Colorway('Acid lime', {ColorChannel.bottom: 0xFFB8E82A}),
      Colorway('Hot coral', {ColorChannel.bottom: 0xFFFF5A4A}),
      Colorway('Black', {ColorChannel.bottom: 0xFF1E1E24}),
    ],
  ),
  _part(
    _Kind.striped,
    'leggings_striped',
    'Striped leggings',
    1.03,
    _two,
    const [
      Colorway('Black and lemon', {
        ColorChannel.bottom: 0xFF1E1E24,
        ColorChannel.bottomTrim: 0xFFF5E03A,
      }),
      Colorway('Mint and raspberry', {
        ColorChannel.bottom: 0xFF9EE8C8,
        ColorChannel.bottomTrim: 0xFFD8205A,
      }),
      Colorway('Cobalt and tangerine', {
        ColorChannel.bottom: 0xFF1E3AC8,
        ColorChannel.bottomTrim: 0xFFFF8A2A,
      }),
      Colorway('Black and white', {
        ColorChannel.bottom: 0xFF1E1E24,
        ColorChannel.bottomTrim: 0xFFF2F0EA,
      }),
    ],
  ),
];
