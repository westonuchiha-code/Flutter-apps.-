import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'patterns.dart';
import 'sweats.dart' show buildHoodDown, hoodRows;

const _white = 0xFFFFFFFF;

/// Half shirts and crop tops: tops whose hem stops above the waist, the
/// midriff bare down to the waistband of whatever is worn below (the
/// body's own waist; a shade under the hem, `buildHemShade`, keeps the
/// background from showing up into it).
///
/// One cut ([_Crop]) and one painter, per style: how far down the hem
/// comes, how loose it is, the sleeves, the neck.
enum _Kind { tee, hoodie, tube, tank, tied, longSleeve, sweater }

enum _Sleeve { none, short, rolled, long }

class _Crop {
  const _Crop(
    this.kind, {
    required this.hem,
    required this.ease,
    required this.sleeve,
    this.band = 0,
    this.neck = 1.8,
  });
  final _Kind kind;

  /// The hem's height ([BodyForm.y]: 2 the waist, 3 the chest).
  final double hem;

  /// How loose it is round the chest (1: skin tight).
  final double ease;
  final _Sleeve sleeve;

  /// A ribbed band at the hem this deep (units), gathered in under a
  /// bloused body; 0: a plain turned hem.
  final double band;

  /// The neck ring's size (neck radii).
  final double neck;

  bool get bareShoulders => kind == _Kind.tube;
}

/// Where along the arm a sleeve of each kind ends (1: the elbow).
double _sleeveEnd(_Sleeve s) => switch (s) {
  _Sleeve.none => 0.14,
  _Sleeve.short => 0.62,
  _Sleeve.rolled => 0.5,
  _Sleeve.long => 1.82,
};

TopFit _fit(BodyForm f, _Crop k) {
  final b = f.base, u = f.unit;
  final hemY = f.y(k.hem);
  final sh = f.shoulders;
  final chest = f.ring(f.y(3.05), ease: k.ease, add: 0.008);
  // The body at the hem: loose ones hang straight from the chest, tight
  // ones follow the ribs in.
  final under = f.outline(hemY);
  final hang = (k.ease - 1).clamp(0.0, 0.5) / 0.5;
  double toward(double tight, double loose) => tight + (loose - tight) * hang;
  final hem = TorsoRing(
    hemY,
    toward(under.w * k.ease + 0.008 * u, chest.w * 0.98),
    toward(under.front * k.ease + 0.008 * u, chest.front * 0.97),
    toward(under.back * k.ease + 0.008 * u, chest.back * 0.97),
    square: 0.42,
  );
  final rings = <TorsoRing>[
    if (k.band > 0) ...[
      // The band, snug, and the body bloused out over it.
      TorsoRing(hemY, hem.w * 0.9, hem.front * 0.9, hem.back * 0.9),
      TorsoRing(
        hemY + k.band * u,
        hem.w * 1.04,
        hem.front * 1.05,
        hem.back * 1.05,
        square: 0.42,
      ),
    ] else
      hem,
    chest,
    if (k.bareShoulders)
      // Over the chest it stops: above it is skin, close to the body.
      f.ring(f.y(3.5), ease: 1.03, add: 0.004)
    else if (k.kind == _Kind.tank)
      f.ring(f.y(3.42), ease: 1.06, add: 0.005),
    TorsoRing(
      b.shoulderY - 0.012 * u,
      sh.w * (k.bareShoulders ? 1.0 : (k.kind == _Kind.tank ? 1.03 : 1.1)),
      sh.front * (k.bareShoulders ? 1.02 : 1.1),
      sh.back * (k.bareShoulders ? 1.02 : 1.1),
    ),
    TorsoRing(
      b.neckY + 0.035 * u,
      b.neckR * k.neck,
      b.neckR * (k.neck - 0.1),
      b.neckR * (k.neck - 0.15),
    ),
  ];
  final end = _sleeveEnd(k.sleeve);
  final loose = k.kind == _Kind.sweater || k.kind == _Kind.hoodie ? 1.7 : 1.3;
  return (
    torso: rings,
    arm: switch (k.sleeve) {
      _Sleeve.none => [
        LimbRing(-0.1, f.upperArmR * 0.72, x: -0.05 * u),
        LimbRing(0.12, f.upperArmR * 1.04),
        ...bareArm(f, 0.3),
      ],
      _Sleeve.short || _Sleeve.rolled => [
        LimbRing(-0.1, f.upperArmR * 0.72, x: -0.05 * u),
        LimbRing(0.12, f.upperArmR * 1.32),
        LimbRing(end, f.upperArmR * (k.sleeve == _Sleeve.rolled ? 1.42 : 1.3)),
        ...bareArm(f, end),
      ],
      _Sleeve.long => [
        LimbRing(-0.1, f.upperArmR * 0.72, x: -0.05 * u),
        LimbRing(0.12, f.upperArmR * (loose * 0.85 + 0.1)),
        LimbRing(1, f.elbowR * loose),
        LimbRing(1.6, f.foreArmR * loose * 1.02),
        LimbRing(end, f.wristR * loose * 0.98),
        LimbRing(end + 0.02, f.wristR * 1.3),
        LimbRing(2, f.wristR * 1.22),
      ],
    },
  );
}

/// The hem's row on the torso picture of [s]: the ring the seat's last
/// one sits just under.
double _hemY(FacetSpec s) {
  var hemY = s.spineY;
  for (var i = 1; i < s.torso.length; i++) {
    if ((s.torso[i].y - s.torso[i - 1].y).abs() < 0.012) hemY = s.torso[i].y;
  }
  return hemY;
}

/// Bare skin from the hem's row [hem] down to the waistband (the
/// bottom's own, painted by [paintSeatOf]), with the navel and the light
/// down the middle; and the hem's shadow on it.
void paintMidriff(Painter p, FacetSpec s, double hem, double band) {
  if (band <= hem) return;
  final c = s.palette;
  final w = p.w;
  const tf = Tex.torsoFront;
  final fx = tf * w;
  p.rect(0, hem, w, band, c.skin);
  paintSideShade(p, tf, hem, band, c.skinShade);
  final skinLight = mixColor(c.skin, _white, 0.3);
  paintWrapped(p, (o) {
    p.rect(o + fx - 2.6, hem + 1.5, o + fx - 1.2, band - 0.5, skinLight);
    final navel = math.min(band - 2, hem + (band - hem) * 0.62);
    p.ellipse(o + fx, navel, 0.7, 1, c.skinShade);
    p.rect(
      o + fx - 0.4,
      navel - 0.3,
      o + fx + 0.4,
      navel + 0.6,
      c.line,
      opacity: 0.5,
    );
  });
  paintCast(p, hem, 2.2, c.skinShade, max: 0.7);
}

/// The waistband's row on the torso picture of [s] (the bottoms paint
/// theirs this far down: on the hips).
double waistbandRow(FacetSpec s, double Function(double y) row) =>
    row(s.spineY - 0.1 * (s.neckY - s.hipsY));

Painter _knit(Painter p, FacetSpec s, double y0, double y1, double strength) {
  clothOver(
    p,
    s,
    'top',
    'jersey_dark_b',
    0,
    y0,
    p.w,
    y1,
    s.palette.top,
    s.palette.topShade,
    mixColor(s.palette.top, _white, 0.42),
    strength: strength,
  );
  return p;
}

void _torso(Painter p, FacetSpec s, _Crop k) {
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  const tf = Tex.torsoFront;
  final fx = tf * w, bx = ((tf + 0.5) % 1) * w;
  final hem = row(_hemY(s)), chest = row(s.chestY);
  final band = waistbandRow(s, row);
  paintSeatOf(p, s, math.max(hem + 1.8, band));
  paintMidriff(p, s, hem, band);
  final light = mixColor(c.top, _white, 0.42);
  final deep = mixColor(c.topShade, c.line, 0.35);
  // Where the cloth starts: the neck, or over the bust for a tube top.
  final from = k.bareShoulders
      ? row(s.chestY + 0.45 * (s.shoulderY - s.chestY))
      : 0.0;
  p.rect(0, from, w, hem, c.top);
  switch (k.kind) {
    case _Kind.sweater:
      // Chunky rib all over, and a cable down the front and the back.
      _knit(p, s, from, hem, 0.45);
      ribKnit(p, from, hem, c.topShade, max: 0.25);
      paintWrapped(p, (o) {
        for (final x in [fx, bx]) {
          for (var y = chest - 6; y < hem - 4; y += 3) {
            p.line(o + x - 2, y, o + x + 2, y + 2, light, width: 0.8);
            p.line(o + x + 2, y, o + x - 2, y + 2, c.topShade, width: 0.8);
          }
          p.rect(o + x - 3.2, chest - 6, o + x - 2.6, hem - 4, c.topShade);
          p.rect(o + x + 2.6, chest - 6, o + x + 3.2, hem - 4, c.topShade);
        }
      });
    case _Kind.tied:
      // Gingham: the accent in checks, darker where the stripes cross.
      for (var y = from; y < hem; y += 3) {
        p.rect(0, y, w, y + 1.5, c.accent, opacity: 0.55);
      }
      for (var x = 0.0; x < w; x += 3) {
        p.rect(x, from, x + 1.5, hem, c.accent, opacity: 0.55);
      }
    case _Kind.tank:
      ribKnit(p, from, hem, c.topShade, max: 0.3);
    case _Kind.tube:
      // Shirred: rows of elastic gathering the cloth.
      for (var y = from + 2; y < hem - 1; y += 2.2) {
        p.rect(0, y, w, y + 0.6, c.topShade, opacity: 0.6);
        p.rect(0, y + 0.6, w, y + 1.1, light, opacity: 0.3);
      }
    default:
      _knit(p, s, from, hem, k.kind == _Kind.longSleeve ? 0.2 : 0.35);
  }
  paintSideShade(p, tf, from, hem, c.topShade);
  // Folds: pulled from the arms across the chest, gathering at the hem.
  if (k.kind != _Kind.tube) {
    paintWrapped(p, (o) {
      for (final d in [-1.0, 1.0]) {
        paintFold(
          p,
          o + fx + d * 12,
          chest - 2,
          o + fx + d * 8,
          chest + 4,
          c.topShade,
          light,
        );
        paintFold(
          p,
          o + bx + d * 11,
          chest + 1,
          o + bx + d * 8,
          hem - 2.5,
          c.topShade,
          light,
        );
      }
      p.rect(
        o + fx - 7,
        chest - 3,
        o + fx - 4,
        chest - 1.5,
        light,
        opacity: 0.5,
      );
    });
  }
  // The neck.
  switch (k.kind) {
    case _Kind.tube:
      // The bound top edge, a little bow at the middle.
      p.rect(0, from, w, from + 1.4, c.accent);
      p.rect(0, from + 1.4, w, from + 1.9, c.accentShade);
      paintWrapped(p, (o) {
        p.poly([
          (o + fx - 2.2, from - 0.6),
          (o + fx, from + 1),
          (o + fx - 2.2, from + 2.6),
        ], c.accent);
        p.poly([
          (o + fx + 2.2, from - 0.6),
          (o + fx, from + 1),
          (o + fx + 2.2, from + 2.6),
        ], c.accent);
        p.rect(
          o + fx - 0.6,
          from + 0.2,
          o + fx + 0.6,
          from + 1.8,
          c.accentShade,
        );
      });
      // Bare above: collar bones and the shade under the arms.
      final skinLight = mixColor(c.skin, _white, 0.35);
      paintWrapped(p, (o) {
        p.rect(o + fx - 4, 2.4, o + fx - 1, 3.2, skinLight);
        p.rect(o + fx + 1, 2.4, o + fx + 4, 3.2, skinLight);
        for (final d in [-1.0, 1.0]) {
          p.ellipse(
            o + fx + d * w / 4,
            from * 0.55,
            2.4,
            from * 0.35,
            c.skinShade,
            opacity: 0.6,
          );
        }
      });
      paintCast(p, 0, 1.6, c.skinShade, max: 0.6);
    case _Kind.tank:
      final arm = row(s.chestY + 0.42 * (s.shoulderY - s.chestY));
      void hole(double cx, double rx, double ry) => paintWrapped(p, (o) {
        p.ellipse(o + cx, 0, rx + 1.2, ry + 1.2, c.accent);
        p.ellipse(o + cx, 0, rx, ry, c.skin);
      });
      for (final d in [-1.0, 1.0]) {
        hole(fx + d * w / 4, 5.2, arm);
      }
      hole(fx, 6, 8.5);
      hole(bx, 5, 4.5);
      paintWrapped(p, (o) {
        for (final d in [-1.0, 1.0]) {
          p.ellipse(
            o + fx + d * w / 4,
            arm * 0.6,
            2.6,
            arm * 0.3,
            c.skinShade,
            opacity: 0.6,
          );
        }
      });
      paintCast(p, 0, 1.6, c.skinShade, max: 0.6);
    case _Kind.tied:
      // A camp collar opening in a V, buttons down the front.
      paintWrapped(p, (o) {
        p.poly([(o + fx - 5, 0), (o + fx + 5, 0), (o + fx, 7)], c.skin);
        for (final d in [-1.0, 1.0]) {
          p.poly([
            (o + fx + d * 5, 0),
            (o + fx + d * 9.5, 0.5),
            (o + fx + d * 6, 7),
            (o + fx + d * 0.6, 7.2),
          ], shadeColor(c.top, 1.06));
          p.line(o + fx + d * 9.5, 0.5, o + fx + d * 6, 7, deep);
        }
        p.line(o + fx, 7, o + fx, hem - 3, c.topShade);
        for (var y = 9.0; y < hem - 5; y += 4) {
          p.rect(o + fx - 0.6, y, o + fx + 0.6, y + 1, c.under);
        }
      });
    case _Kind.hoodie:
      // The hood's edges meeting in a V, a cord each side.
      p.rect(0, 0, w, 1.3, deep);
      paintWrapped(p, (o) {
        for (final d in [-1.0, 1.0]) {
          p.line(
            o + fx + d * 5.4,
            0.6,
            o + fx + d * 0.6,
            6.8,
            c.topShade,
            width: 1.2,
          );
          p.line(
            o + fx + d * 2.2,
            5,
            o + fx + d * 2.6,
            13,
            c.accent,
            width: 0.8,
          );
          p.rect(
            o + fx + d * 2.6 - 0.6,
            13,
            o + fx + d * 2.6 + 0.6,
            14.4,
            c.accentShade,
          );
        }
      });
    default:
      // A ribbed crew neck.
      final rib = k.kind == _Kind.longSleeve || k.kind == _Kind.sweater
          ? c.accent
          : shadeColor(c.top, 1.08);
      p.rect(0, 0, w, 1.1, deep);
      p.rect(0, 1.1, w, 3.2, rib);
      ribKnit(p, 1.1, 3.2, c.topShade);
      p.rect(0, 3.2, w, 3.8, c.topShade);
      paintCast(p, 3.8, 2.2, c.topShade, max: 0.5);
  }
  // The hem.
  if (k.band > 0 || k.kind == _Kind.hoodie) {
    final top0 = k.band > 0
        ? hem - math.max(3.0, k.band / (top - bottom) * h * 0.95)
        : hem - 3.6;
    final bandColor = switch (k.kind) {
      _Kind.hoodie => shadeColor(c.top, 0.94),
      _Kind.sweater => c.accent,
      _ => c.top,
    };
    p.rect(0, top0, w, hem, bandColor);
    ribKnit(p, top0, hem, c.topShade, max: 0.55);
    p.rect(0, top0 - 0.6, w, top0, c.topShade);
  } else if (k.kind == _Kind.tied) {
    // The fronts knotted at the middle, their tails hanging.
    paintWrapped(p, (o) {
      p.ellipse(o + fx, hem - 2.5, 3.2, 2.4, c.top);
      p.ellipse(o + fx, hem - 2.5, 3.2, 2.4, c.accent, opacity: 0.4);
      p.ellipse(o + fx - 0.8, hem - 3.2, 1.2, 0.8, light);
      p.line(o + fx - 3, hem - 2.6, o + fx + 3, hem - 2.2, deep);
      for (final d in [-1.0, 1.0]) {
        p.poly([
          (o + fx + d * 2, hem - 1.5),
          (o + fx + d * 5.5, hem + 2.4),
          (o + fx + d * 3, hem + 3),
          (o + fx + d * 0.6, hem - 0.5),
        ], c.top);
        p.line(o + fx + d * 2, hem - 1, o + fx + d * 4.2, hem + 2.6, deep);
        // The fronts pulled toward the knot.
        p.line(o + fx + d * 10, hem - 7, o + fx + d * 3.5, hem - 3, c.topShade);
      }
    });
    p.rect(0, hem - 0.9, w, hem, c.topShade);
  } else {
    p.rect(0, hem - 1.1, w, hem, c.topShade);
    paintStitch(p, 0, hem - 2.4, w, hem - 2.4, c.topShade, on: 1.5);
  }
  p.rect(0, hem, w, hem + 0.8, mixColor(c.topShade, c.line, 0.5));
}

void _arm(Painter p, FacetSpec s, _Crop k) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w;
  final light = mixColor(c.top, _white, 0.42);
  if (k.sleeve == _Sleeve.none) {
    paintArmSkin(p, s, 0);
    p.rect(0, 0, w, 2.2, mixColor(c.skin, _white, 0.35), opacity: 0.5);
    if (k.kind == _Kind.tank) {
      // The strap over the shoulder's top.
      paintWrapped(p, (o) {
        p.rect(o + outer - 2, 0, o + outer + 2, 1.6, c.top);
      });
    }
    return;
  }
  final end = _sleeveEnd(k.sleeve) / 2 * h;
  paintArmSkin(p, s, end);
  p.rect(0, 0, w, end, c.top);
  if (k.kind == _Kind.tied) {
    for (var y = 0.0; y < end; y += 3) {
      p.rect(0, y, w, y + 1.5, c.accent, opacity: 0.55);
    }
    for (var x = 0.0; x < w; x += 3) {
      p.rect(x, 0, x + 1.5, end, c.accent, opacity: 0.55);
    }
  } else {
    _knit(p, s, 0, end, k.kind == _Kind.longSleeve ? 0.2 : 0.35);
    if (k.kind == _Kind.sweater) ribKnit(p, 0, end, c.topShade, max: 0.25);
  }
  paintSideShade(p, af, 0, end, c.topShade, inner: true, both: false);
  paintWrapped(p, (o) {
    p.rect(o + fx - 3, 4, o + fx - 1.8, end - 4, light, opacity: 0.6);
    if (k.sleeve == _Sleeve.long) {
      paintFold(
        p,
        o + fx - 4,
        h * 0.46,
        o + fx + 3,
        h * 0.5,
        c.topShade,
        light,
      );
      paintFold(
        p,
        o + fx - 3,
        h * 0.74,
        o + fx + 4,
        h * 0.71,
        c.topShade,
        light,
      );
    }
  });
  switch (k.sleeve) {
    case _Sleeve.long:
      // A ribbed cuff.
      final cuffColor = k.kind == _Kind.longSleeve || k.kind == _Kind.sweater
          ? c.accent
          : shadeColor(c.top, 1.06);
      p.rect(0, end - 5, w, end, cuffColor);
      ribKnit(p, end - 5, end, c.topShade, max: 0.5);
      p.rect(0, end - 5.6, w, end - 5, c.topShade);
    case _Sleeve.rolled:
      // Turned up twice.
      p.rect(0, end - 3.4, w, end, shadeColor(c.top, 1.08));
      p.rect(0, end - 3.4, w, end - 2.8, c.topShade);
      p.rect(0, end - 1.6, w, end - 1.1, c.topShade, opacity: 0.6);
    default:
      p.rect(0, end - 2.2, w, end, shadeColor(c.top, 1.06));
      if (k.kind == _Kind.longSleeve || k.kind == _Kind.tee) {
        p.rect(0, end - 2.2, w, end - 1.2, c.accent);
      }
  }
  p.tint(
    0,
    end,
    w,
    end + 2.5,
    c.skinShade,
    (x, y) => 1 - (y - end) / 2.5,
    max: 0.6,
  );
  if (k.kind == _Kind.hoodie) {
    // (The hood is cut from the sleeve's top rows.)
    final rows = hoodRows * h;
    p.rect(0, 0, w, rows, c.top);
    p.rect(0, rows * 0.7, w, rows, c.topShade, opacity: 0.5);
    p.rect(0, 0, w, 0.8, mixColor(c.topShade, c.line, 0.5));
  }
}

// --------------------------------------------------------------- styles

const _tee = _Crop(_Kind.tee, hem: 2.45, ease: 1.14, sleeve: _Sleeve.short);
// (Its ribbed hem is painted: a ring more would take it over the top's
// triangle budget, with the hood.)
const _hoodie = _Crop(
  _Kind.hoodie,
  hem: 2.35,
  ease: 1.34,
  sleeve: _Sleeve.long,
  neck: 2.05,
);
const _tube = _Crop(_Kind.tube, hem: 2.55, ease: 1.04, sleeve: _Sleeve.none);
const _tank = _Crop(_Kind.tank, hem: 2.5, ease: 1.06, sleeve: _Sleeve.none);
const _tied = _Crop(_Kind.tied, hem: 2.4, ease: 1.2, sleeve: _Sleeve.rolled);
const _long = _Crop(
  _Kind.longSleeve,
  hem: 2.4,
  ease: 1.06,
  sleeve: _Sleeve.long,
);
const _sweater = _Crop(
  _Kind.sweater,
  hem: 2.3,
  ease: 1.36,
  sleeve: _Sleeve.long,
  band: 0.09,
  neck: 1.9,
);

TopPart _part(
  String id,
  String label,
  _Crop k,
  TopFit Function(BodyForm) fit,
  PartPaint torso,
  PartPaint arm,
  List<Colorway> colorways, {
  void Function(FacetBuilder b, FacetSpec s)? extra,
  List<String> channels = const [ColorChannel.top, ColorChannel.accent],
}) => TopPart(
  id: id,
  label: label,
  fit: fit,
  paintTorso: torso,
  paintArm: arm,
  buildExtra: extra,
  channels: channels,
  colorways: colorways,
  defaultFinish: FabricFinish.redraw,
);

TopFit _teeFit(BodyForm f) => _fit(f, _tee);
TopFit _hoodieFit(BodyForm f) => _fit(f, _hoodie);
TopFit _tubeFit(BodyForm f) => _fit(f, _tube);
TopFit _tankFit(BodyForm f) => _fit(f, _tank);
TopFit _tiedFit(BodyForm f) => _fit(f, _tied);
TopFit _longFit(BodyForm f) => _fit(f, _long);
TopFit _sweaterFit(BodyForm f) => _fit(f, _sweater);

/// The crop tops, in the order the creator lists them.
final List<TopPart> cropTops = [
  _part(
    'top_crop_tee',
    'Cropped tee',
    _tee,
    _teeFit,
    (p, s) => _torso(p, s, _tee),
    (p, s) => _arm(p, s, _tee),
    const [
      Colorway('Acid lime, violet trim', {
        ColorChannel.top: 0xFFC8F03A,
        ColorChannel.accent: 0xFF6A2AD8,
      }),
      Colorway('Coral, teal trim', {
        ColorChannel.top: 0xFFFF7A5C,
        ColorChannel.accent: 0xFF0E8C8A,
      }),
      Colorway('Ink, hot pink trim', {
        ColorChannel.top: 0xFF20203A,
        ColorChannel.accent: 0xFFFF3E9A,
      }),
      Colorway('White, black trim', {
        ColorChannel.top: 0xFFF4F2EC,
        ColorChannel.accent: 0xFF22222A,
      }),
    ],
  ),
  _part(
    'top_crop_hoodie',
    'Cropped hoodie',
    _hoodie,
    _hoodieFit,
    (p, s) => _torso(p, s, _hoodie),
    (p, s) => _arm(p, s, _hoodie),
    extra: buildHoodDown,
    const [
      Colorway('Lilac, lemon cords', {
        ColorChannel.top: 0xFFB59AF0,
        ColorChannel.accent: 0xFFF5E03A,
      }),
      Colorway('Tomato, sky cords', {
        ColorChannel.top: 0xFFE8442E,
        ColorChannel.accent: 0xFF8AD4FF,
      }),
      Colorway('Moss, tangerine cords', {
        ColorChannel.top: 0xFF5E7A2A,
        ColorChannel.accent: 0xFFFF8A2A,
      }),
      Colorway('Heather grey', {
        ColorChannel.top: 0xFFA8A8B0,
        ColorChannel.accent: 0xFFF2F2F2,
      }),
    ],
  ),
  _part(
    'top_tube',
    'Tube top',
    _tube,
    _tubeFit,
    (p, s) => _torso(p, s, _tube),
    (p, s) => _arm(p, s, _tube),
    const [
      Colorway('Cherry, pink bow', {
        ColorChannel.top: 0xFFD0203A,
        ColorChannel.accent: 0xFFFFA8C8,
      }),
      Colorway('Turquoise, orange bow', {
        ColorChannel.top: 0xFF1EC8C0,
        ColorChannel.accent: 0xFFFF7A1E,
      }),
      Colorway('Gold lamé, black bow', {
        ColorChannel.top: 0xFFE0B040,
        ColorChannel.accent: 0xFF1C1C22,
      }),
      Colorway('Black', {
        ColorChannel.top: 0xFF1E1E24,
        ColorChannel.accent: 0xFF3A3A44,
      }),
    ],
  ),
  _part(
    'top_crop_tank',
    'Crop tank',
    _tank,
    _tankFit,
    (p, s) => _torso(p, s, _tank),
    (p, s) => _arm(p, s, _tank),
    const [
      Colorway('Mint, plum binding', {
        ColorChannel.top: 0xFF9EF0C8,
        ColorChannel.accent: 0xFF6A1E5A,
      }),
      Colorway('Tangerine, navy binding', {
        ColorChannel.top: 0xFFFF9A2E,
        ColorChannel.accent: 0xFF1E2A5A,
      }),
      Colorway('Electric blue, lime binding', {
        ColorChannel.top: 0xFF2E5AFF,
        ColorChannel.accent: 0xFFB8F02A,
      }),
      Colorway('White rib', {
        ColorChannel.top: 0xFFF2F0EA,
        ColorChannel.accent: 0xFFD8D4CA,
      }),
    ],
  ),
  _part(
    'top_tied_shirt',
    'Tied-front shirt',
    _tied,
    _tiedFit,
    (p, s) => _torso(p, s, _tied),
    (p, s) => _arm(p, s, _tied),
    channels: const [ColorChannel.top, ColorChannel.accent, ColorChannel.under],
    const [
      Colorway('Lilac and lime check', {
        ColorChannel.top: 0xFFF0E8FF,
        ColorChannel.accent: 0xFF9A6AF0,
        ColorChannel.under: 0xFF8AE03A,
      }),
      Colorway('Teal and mustard check', {
        ColorChannel.top: 0xFFF4EED8,
        ColorChannel.accent: 0xFF14807E,
        ColorChannel.under: 0xFFE0A81E,
      }),
      Colorway('Black and hot pink check', {
        ColorChannel.top: 0xFFFF6AB0,
        ColorChannel.accent: 0xFF1C1C22,
        ColorChannel.under: 0xFFF4F2EC,
      }),
      Colorway('Red gingham', {
        ColorChannel.top: 0xFFF6F2EC,
        ColorChannel.accent: 0xFFD02A2A,
        ColorChannel.under: 0xFFF6F2EC,
      }),
    ],
  ),
  _part(
    'top_crop_longsleeve',
    'Cropped long-sleeve',
    _long,
    _longFit,
    (p, s) => _torso(p, s, _long),
    (p, s) => _arm(p, s, _long),
    const [
      Colorway('Butter, cobalt ringer', {
        ColorChannel.top: 0xFFF8E58A,
        ColorChannel.accent: 0xFF2244C8,
      }),
      Colorway('Rust, aqua ringer', {
        ColorChannel.top: 0xFFB8502A,
        ColorChannel.accent: 0xFF5AE0D8,
      }),
      Colorway('Bubblegum, cherry ringer', {
        ColorChannel.top: 0xFFFFB0D0,
        ColorChannel.accent: 0xFFC8102E,
      }),
      Colorway('Black, white ringer', {
        ColorChannel.top: 0xFF202026,
        ColorChannel.accent: 0xFFF2F2F2,
      }),
    ],
  ),
  _part(
    'top_crop_sweater',
    'Cropped sweater',
    _sweater,
    _sweaterFit,
    (p, s) => _torso(p, s, _sweater),
    (p, s) => _arm(p, s, _sweater),
    const [
      Colorway('Pistachio', {
        ColorChannel.top: 0xFFB8D88A,
        ColorChannel.accent: 0xFFF4F0E0,
      }),
      Colorway('Marigold and plum', {
        ColorChannel.top: 0xFFF0A020,
        ColorChannel.accent: 0xFF6A2A5A,
      }),
      Colorway('Periwinkle', {
        ColorChannel.top: 0xFF8A9AF0,
        ColorChannel.accent: 0xFFF2E8A8,
      }),
      Colorway('Oatmeal', {
        ColorChannel.top: 0xFFE2D6BE,
        ColorChannel.accent: 0xFFB8A888,
      }),
    ],
  ),
];
