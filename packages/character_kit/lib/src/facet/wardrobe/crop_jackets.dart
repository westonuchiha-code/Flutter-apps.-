import 'dart:math' as math;

import '../body.dart';
import '../fit.dart';
import '../layer.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'crop_tops.dart' show paintMidriff, waistbandRow;
import 'fabric.dart';
import 'jacket_paint.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;

/// Cropped jackets: short ones that stop at or above the waist. Worn open
/// they are a shell over the top (`layer.dart`), and what shows of the top
/// under the hem runs on down to the waistband (`fillWaist`); zipped they
/// are the top, the midriff bare below them (the bolero, which does not
/// close, over a cami of the under colour).
enum _Kind { denim, bomber, bolero, moto, track, puffer }

class _Jacket {
  const _Jacket(
    this.kind, {
    required this.hem,
    required this.ease,
    this.band = 0,
    this.collar = true,
    this.cuff = 1.82,
  });
  final _Kind kind;

  /// The hem's height ([BodyForm.y]: 2 the waist, 3 the chest).
  final double hem;

  /// How loose the body is round the chest.
  final double ease;

  /// A gathered band at the hem this deep (units); 0: a straight hem.
  final double band;

  /// Whether it has a collar standing up round the neck.
  final bool collar;

  /// Where the sleeve's cuff starts along the arm (2: the wrist).
  final double cuff;
}

TopFit _fit(BodyForm f, _Jacket k) {
  final b = f.base, u = f.unit;
  final hemY = f.y(k.hem);
  final sh = f.shoulders;
  final chest = f.ring(f.y(3.1), ease: k.ease, add: 0.012, square: 0.45);
  final under = f.outline(hemY);
  // Short jackets hang straight from the chest.
  final hem = TorsoRing(
    hemY,
    math.max(chest.w * 0.97, under.w * k.ease),
    math.max(chest.front * 0.96, under.front * k.ease),
    math.max(chest.back * 0.97, under.back * k.ease),
    square: 0.48,
  );
  final puff = k.kind == _Kind.puffer ? 1.12 : 1.0;
  final loose = switch (k.kind) {
    _Kind.puffer => 2.15,
    _Kind.bomber => 1.85,
    _Kind.track => 1.75,
    _Kind.denim => 1.6,
    _Kind.moto => 1.45,
    _Kind.bolero => 1.35,
  };
  return (
    torso: [
      if (k.band > 0) ...[
        TorsoRing(hemY, hem.w * 0.93, hem.front * 0.93, hem.back * 0.93),
        TorsoRing(
          hemY + k.band * u,
          hem.w * 1.04 * puff,
          hem.front * 1.05 * puff,
          hem.back * 1.05 * puff,
          square: 0.48,
        ),
      ] else
        hem,
      TorsoRing(
        chest.y,
        chest.w * puff,
        chest.front * puff,
        chest.back * puff,
        square: chest.square,
      ),
      TorsoRing(
        b.shoulderY - 0.012 * u,
        sh.w * (1.06 + (k.ease - 1) * 0.55) * puff,
        sh.front * (1.1 + (k.ease - 1) * 0.5) * puff,
        sh.back * (1.1 + (k.ease - 1) * 0.5) * puff,
      ),
      TorsoRing(
        b.neckY + 0.03 * u,
        b.neckR * (k.collar ? 2.2 : 2.6) * puff,
        b.neckR * (k.collar ? 2.1 : 2.4) * puff,
        b.neckR * (k.collar ? 2.0 : 2.2) * puff,
      ),
      if (k.collar)
        TorsoRing(
          math.max(
            b.neckY + 0.075 * u,
            math.min(b.neckY + 0.12 * u, b.chinY + 0.005),
          ),
          b.neckR * 2.35 * puff,
          b.neckR * 2.2 * puff,
          b.neckR * 2.15 * puff,
        ),
    ],
    arm: [
      LimbRing(-0.1, f.upperArmR * 0.75, x: -0.05 * u),
      LimbRing(0.12, f.upperArmR * (loose * 0.85)),
      LimbRing(1, f.elbowR * loose),
      if (k.cuff < 1.6) ...[
        // Three-quarter sleeves: the forearm bare below.
        LimbRing(k.cuff, f.foreArmR * loose * 0.95),
        LimbRing(k.cuff + 0.02, f.foreArmR * 1.02),
        LimbRing(2, f.wristR),
      ] else ...[
        // (Banded ones spend a ring at the hem: one less down the arm.)
        if (k.band == 0) LimbRing(1.62, f.foreArmR * loose * 1.03),
        LimbRing(k.cuff, f.wristR * loose * 0.95),
        LimbRing(k.cuff + 0.02, f.wristR * 1.34),
        LimbRing(2, f.wristR * 1.26),
      ],
    ],
  );
}

/// Where the body's pictures have their landmarks.
class _Rows {
  _Rows(FacetSpec s, List<TorsoRing> rings, this.row)
    : hem = row(rings.first.y),
      top = row(rings.last.y),
      neck = row(s.neckY + 0.03 * (s.neckY - s.hipsY)),
      chest = row(s.chestY);
  final double Function(double y) row;
  final double hem, top, neck, chest;
}

int _deep(FacetPalette c) => mixColor(c.outerShade, c.line, 0.4);
int _light(FacetPalette c) => mixColor(c.outer, _white, 0.45);

/// The jacket's body, collar to hem, on either picture.
void _body(JacketLay l, FacetSpec s, _Jacket k, _Rows r) {
  final c = s.palette, p = l.p;
  final light = _light(c), deep = _deep(c);
  final hem = r.hem, top = r.top, neck = r.neck, chest = r.chest;
  p.rect(0, top, p.w, hem, c.outer);
  switch (k.kind) {
    case _Kind.denim:
      if (!clothOver(
        p,
        s,
        'outer',
        isDark(c.outer) ? 'denim_black' : 'denim_blue',
        0,
        top,
        p.w,
        hem,
        c.outer,
        c.outerShade,
        light,
      )) {
        denimWeave(p, 0, top, p.w, hem, light, c.outerShade);
      }
    case _Kind.bomber || _Kind.track:
      clothOver(
        p,
        s,
        'outer',
        'taffeta_smooth',
        0,
        top,
        p.w,
        hem,
        c.outer,
        c.outerShade,
        light,
        strength: 0.6,
      );
    case _Kind.puffer:
      clothOver(
        p,
        s,
        'outer',
        'nylon_crinkle',
        0,
        top,
        p.w,
        hem,
        c.outer,
        c.outerShade,
        light,
        strength: 0.5,
      );
    case _Kind.bolero:
      clothOver(
        p,
        s,
        'outer',
        'jersey_dark_b',
        0,
        top,
        p.w,
        hem,
        c.outer,
        c.outerShade,
        light,
        strength: 0.4,
      );
      ribKnit(p, neck, hem, c.outerShade, max: 0.25);
    case _Kind.moto:
      break;
  }
  l.backPrint(s, (neck + hem) / 2, c.outer);
  // Shade down the sides.
  l.tint(
    top,
    hem,
    c.outerShade,
    (a, y) => 1 - ((a - 0.25).abs() - 0.035) / 0.09,
    max: 0.9,
  );
  switch (k.kind) {
    case _Kind.denim:
      final thread = mixColor(c.trim, _white, 0.3);
      // The yoke across the chest and back, stitched; seams down to the
      // hem; flap pockets with a button.
      final yoke = neck + (chest - neck) * 0.55;
      l.line(0.02, yoke, 0.48, yoke, c.outerShade);
      l.each(
        (x) => paintStitch(
          p,
          x(0.02),
          yoke + 0.9,
          x(0.48),
          yoke + 0.9,
          thread,
          on: 1.5,
        ),
      );
      for (final a in [0.11, 0.38]) {
        l.line(a, yoke, a, hem, c.outerShade);
        l.each(
          (x) => paintStitch(
            p,
            x(a) + 0.8,
            yoke,
            x(a) + 0.8,
            hem,
            thread,
            on: 1.5,
          ),
        );
      }
      l.band(0.06, 0.16, yoke + 1, yoke + 3.6, shadeColor(c.outer, 1.08));
      l.line(0.06, yoke + 3.6, 0.16, yoke + 3.6, deep);
      l.band(0.106, 0.114, yoke + 2, yoke + 3, c.trim);
      // The waistband with its two button tabs.
      l.band(0, 0.5, hem - 3, hem, shadeColor(c.outer, 1.05));
      l.line(0, hem - 3, 0.5, hem - 3, c.outerShade);
      l.each(
        (x) =>
            paintStitch(p, x(0), hem - 1.5, x(0.5), hem - 1.5, thread, on: 1.5),
      );
      l.band(0.2, 0.208, hem - 2.2, hem - 1, c.trim);
    case _Kind.bomber:
      nylonSheen(p, neck + 2, hem - 4, light, (x, y) {
        final a = l.around(x);
        return math.max(
          1 - (a - 0.12).abs() / 0.025,
          1 - (a - 0.4).abs() / 0.03,
        );
      });
      // Bloused over the rib: folds gathering into it.
      for (final a in [0.06, 0.15, 0.22, 0.32, 0.42]) {
        l.line(a, hem - 9, a + 0.01, hem - 4, c.outerShade, width: 0.8);
      }
      _rib(l, hem - 4, hem, c, stripes: true);
    case _Kind.track:
      nylonSheen(p, neck + 2, hem - 4, light, (x, y) {
        final a = l.around(x);
        return 1 - (a - 0.12).abs() / 0.025;
      });
      // A panel of the trim down each side, piped.
      l.band(0.22, 0.28, chest - 2, hem, c.trim);
      l.band(0.215, 0.222, chest - 2, hem, c.outerShade);
      l.band(0.278, 0.285, chest - 2, hem, c.outerShade);
      _rib(l, hem - 3.5, hem, c, stripes: false);
    case _Kind.puffer:
      // Quilted: puffs between stitched channels, lit on their tops.
      final puff = mixColor(c.outer, _white, 0.25);
      for (var y = neck + 3.5; y < hem - 1; y += 4) {
        p.rect(0, y, p.w, y + 0.7, c.outerShade);
        p.rect(0, y - 2.6, p.w, y - 1.4, puff, opacity: 0.5);
        p.rect(0, y - 0.8, p.w, y, c.outerShade, opacity: 0.4);
      }
      p.rect(0, hem - 2, p.w, hem, mixColor(c.outerShade, c.line, 0.2));
    case _Kind.bolero:
      break;
    case _Kind.moto:
      // Leather: hard light down the chest and back, a shine at the
      // shoulders; zipped pockets aslant; a belted hem.
      l.tint(
        top,
        hem,
        light,
        (a, y) {
          final d = math.min((a - 0.1).abs(), (a - 0.42).abs());
          return 1 - d / 0.03;
        },
        max: 0.6,
        levels: 2,
      );
      l.band(0, 0.5, neck, neck + 1.2, light, opacity: 0.35);
      final metal = mixColor(c.trim, _white, 0.2);
      l.line(0.08, chest + 2, 0.16, chest + 6, c.line, width: 1.1);
      l.line(0.08, chest + 2.8, 0.16, chest + 6.8, metal, width: 0.6);
      l.band(0, 0.5, hem - 3, hem, c.outerShade);
      l.band(0, 0.5, hem - 3, hem - 2.4, light, opacity: 0.4);
      l.band(0.18, 0.21, hem - 3.4, hem + 0.4, metal);
      l.band(0.188, 0.202, hem - 2.6, hem - 0.4, c.outerShade);
      // Epaulettes with a snap.
      l.band(0.23, 0.27, neck, neck + 2.6, c.outerShade);
      l.band(0.245, 0.255, neck + 0.8, neck + 1.8, metal);
  }
  // The collar.
  if (k.collar) {
    final collar = switch (k.kind) {
      _Kind.denim => shadeColor(c.outer, 0.92),
      _Kind.puffer => c.outer,
      _ => c.trim,
    };
    p.rect(0, top, p.w, neck, collar);
    if (k.kind == _Kind.bomber || k.kind == _Kind.track) {
      ribKnit(p, top, neck, c.trimShade);
    }
    if (k.kind == _Kind.denim) {
      // A shirt collar's points over the chest.
      l.each(
        (x) => p.poly([
          (x(0.015), neck),
          (x(0.1), neck),
          (x(0.03), neck + 4.5),
        ], collar),
      );
      l.line(0.015, neck, 0.03, neck + 4.5, deep);
    }
    p.rect(0, neck, p.w, neck + 0.7, c.outerShade);
    paintCast(p, neck + 0.7, 2, c.outerShade, max: 0.5);
  } else if (k.kind == _Kind.moto) {
    // Wide lapels folded back, a snap at each point.
    l.each(
      (x) => p.poly([
        (x(0.0), neck),
        (x(0.09), neck),
        (x(0.13), neck + 4),
        (x(0.06), chest),
        (x(0.0), chest - 1),
      ], shadeColor(c.outer, 1.12)),
    );
    l.line(0.09, neck, 0.13, neck + 4, deep);
    l.line(0.13, neck + 4, 0.06, chest, deep);
    l.band(0.1, 0.11, neck + 3, neck + 4, mixColor(c.trim, _white, 0.2));
  } else {
    // The bolero's ribbed edge all round the opening.
    p.rect(0, top, p.w, neck, c.trim);
    ribKnit(p, top, neck, c.trimShade);
    _rib(l, hem - 2.5, hem, c, stripes: false);
  }
}

void _rib(
  JacketLay l,
  double y0,
  double y1,
  FacetPalette c, {
  required bool stripes,
}) {
  final p = l.p;
  p.rect(0, y0, p.w, y1, c.trim);
  ribKnit(p, y0, y1, c.trimShade, max: 0.6);
  if (stripes) {
    final h = y1 - y0;
    p.rect(0, y0 + h * 0.3, p.w, y0 + h * 0.3 + 0.7, c.outer);
    p.rect(0, y0 + h * 0.6, p.w, y0 + h * 0.6 + 0.7, c.outer);
  }
  p.rect(0, y0 - 0.6, p.w, y0, c.outerShade);
}

/// Zipped: the jacket on the torso picture, and under its hem the midriff
/// (a cami, for the bolero) down to the waistband.
void _torso(Painter p, FacetSpec s, _Jacket k) {
  final c = s.palette;
  p.region(Tex.torso);
  final w = p.w, h = p.h;
  final top = s.torso.last.y, bottom = s.torso.first.y;
  double row(double y) => (top - y) / (top - bottom) * h;
  final rings = jacketRings(s);
  final r = _Rows(s, rings, row);
  final hem = r.hem;
  final band = waistbandRow(s, row);
  paintSeatOf(p, s, math.max(hem + 1.8, band));
  if (k.kind == _Kind.bolero) {
    p.rect(0, hem, w, band, c.under);
    paintSideShade(p, Tex.torsoFront, hem, band, shadeColor(c.under, 0.8));
    paintCast(p, hem, 2, shadeColor(c.under, 0.7), max: 0.7);
  } else {
    paintMidriff(p, s, hem, band);
  }
  final l = JacketLay(p, false, row);
  _body(l, s, k, r);
  final metal = mixColor(c.trim, _white, 0.4);
  switch (k.kind) {
    case _Kind.denim:
      // The button placket.
      l.band(0, 0.012, r.neck, hem, c.outerShade);
      for (var y = r.neck + 3; y < hem - 1; y += 4.5) {
        l.band(0.018, 0.03, y, y + 1.2, c.trim);
      }
    case _Kind.bolero:
      // Open over a cami: its straps and neckline between the edges.
      l.band(0, 0.1, r.neck, hem, c.under);
      l.band(0, 0.1, r.neck, r.neck + (r.chest - r.neck) * 0.5, c.skin);
      l.band(0.06, 0.08, r.neck, r.chest, c.under);
      l.band(0.1, 0.12, r.top, hem, c.trim);
    case _Kind.moto:
      // The zip runs aslant, from the hem near the side to the collar.
      l.line(0.12, hem, 0.04, r.chest, c.line, width: 1.2);
      l.line(0.04, r.chest, 0.0, r.neck, c.line, width: 1.2);
      l.line(0.12, hem - 0.5, 0.04, r.chest - 0.5, metal, width: 0.5);
    default:
      l.band(0, 0.016, r.top, hem, c.trimShade);
      l.each((x) {
        for (var y = r.top + 0.5; y < hem; y += 2) {
          p.rect(x(0) - 0.5, y, x(0) + 0.5, y + 1, metal);
        }
      });
  }
  p.rect(0, 0, w, 0.9, mixColor(c.outerShade, c.line, 0.6));
  p.rect(0, hem, w, hem + 1.2, mixColor(c.outerShade, c.line, 0.6));
}

/// Open: half the jacket on the shell's picture, the facing turned in.
void _shell(Painter p, FacetSpec s, _Jacket k) {
  final c = s.palette;
  p.region(Tex.outer);
  final rings = s.outer;
  final top = rings.last.y, bottom = rings.first.y;
  double row(double y) => (top - y) / (top - bottom) * p.h;
  final l = JacketLay(p, true, row);
  _body(l, s, k, _Rows(s, rings, row));
  final edge = shellEdgeU * p.w;
  p.rect(edge, 0, p.w, p.h, mixColor(c.outerShade, c.line, 0.3));
  final edgeColor = switch (k.kind) {
    _Kind.bolero => c.trim,
    _Kind.denim => shadeColor(c.outer, 1.06),
    _Kind.moto => shadeColor(c.outer, 1.12),
    _ => c.trimShade,
  };
  p.rect(edge - 1.6, 0, edge + 0.4, p.h, edgeColor);
  if (k.kind == _Kind.denim) {
    for (var y = 3.0; y < p.h - 1; y += 4.5) {
      p.rect(edge - 1.2, y, edge, y + 1.2, c.trim);
    }
  }
}

void _arm(Painter p, FacetSpec s, _Jacket k) {
  final c = s.palette;
  p.region(Tex.arm);
  final w = p.w, h = p.h;
  const af = Tex.armFront;
  final fx = af * w, outer = (af - 0.25) * w, back = (af + 0.5) * w;
  final light = _light(c);
  final cuff = k.cuff / 2 * h;
  if (k.cuff < 1.6) paintArmSkin(p, s, cuff + 2);
  p.rect(0, 0, w, cuff + 2, c.outer);
  final material = switch (k.kind) {
    _Kind.denim => isDark(c.outer) ? 'denim_black' : 'denim_blue',
    _Kind.puffer => 'nylon_crinkle',
    _Kind.bolero => 'jersey_dark_b',
    _Kind.moto => null,
    _ => 'taffeta_smooth',
  };
  if (material != null) {
    if (!clothOver(
          p,
          s,
          'outer',
          material,
          0,
          0,
          w,
          cuff + 2,
          c.outer,
          c.outerShade,
          light,
          strength: 0.55,
        ) &&
        k.kind == _Kind.denim) {
      denimWeave(p, 0, 0, w, cuff + 2, light, c.outerShade);
    }
  }
  paintSideShade(p, af, 0, cuff + 2, c.outerShade, inner: true, both: false);
  paintWrapped(p, (o) {
    paintFold(
      p,
      o + fx - 4,
      h * 0.46,
      o + fx + 3,
      h * 0.5,
      c.outerShade,
      light,
    );
    p.line(o + back - 3, h * 0.47, o + back + 3, h * 0.5, c.outerShade);
    switch (k.kind) {
      case _Kind.track:
        p.rect(o + outer - 1.6, 1, o + outer + 1.6, cuff, c.trim);
      case _Kind.bomber:
        // The utility pocket on the upper sleeve.
        p.rect(
          o + outer - 2.5,
          h * 0.12,
          o + outer + 2.5,
          h * 0.2,
          shadeColor(c.outer, 1.08),
        );
        p.rect(
          o + outer - 2.5,
          h * 0.12,
          o + outer + 2.5,
          h * 0.13,
          c.outerShade,
        );
        p.rect(o + outer - 0.4, h * 0.14, o + outer + 0.4, h * 0.19, c.trim);
      case _Kind.moto:
        p.rect(o + outer - 0.5, 2, o + outer + 0.5, cuff, light, opacity: 0.4);
        p.line(o + back, cuff - 7, o + back, cuff, c.line, width: 1.1);
      default:
        break;
    }
  });
  if (k.kind == _Kind.puffer) {
    final puff = mixColor(c.outer, _white, 0.25);
    for (var y = 5.0; y < cuff - 2; y += 4.5) {
      p.rect(0, y, w, y + 0.7, c.outerShade);
      p.rect(0, y - 2.6, w, y - 1.6, puff, opacity: 0.45);
    }
  }
  // The cuff.
  switch (k.kind) {
    case _Kind.bomber || _Kind.track || _Kind.bolero:
      p.rect(0, cuff, w, cuff + 2, c.trim);
      ribKnit(p, cuff, cuff + 2, c.trimShade);
      p.rect(0, cuff - 0.6, w, cuff, c.outerShade);
      if (k.cuff >= 1.6) {
        p.rect(0, cuff + 2, w, h, c.trim);
        ribKnit(p, cuff + 2, h, c.trimShade);
      }
    case _Kind.denim:
      p.rect(0, cuff - 3, w, cuff + 2, shadeColor(c.outer, 1.05));
      p.rect(0, cuff - 3, w, cuff - 2.4, c.outerShade);
      paintWrapped(p, (o) {
        p.rect(o + back - 0.6, cuff - 1.5, o + back + 0.6, cuff - 0.4, c.trim);
      });
      p.rect(0, cuff + 2, w, h, c.outer);
    default:
      p.rect(0, cuff, w, h, mixColor(c.outerShade, c.line, 0.2));
  }
  if (k.cuff < 1.6) {
    p.tint(
      0,
      cuff + 2,
      w,
      cuff + 4.5,
      c.skinShade,
      (x, y) => 1 - (y - cuff - 2) / 2.5,
      max: 0.6,
    );
  }
}

// --------------------------------------------------------------- styles

const _denim = _Jacket(_Kind.denim, hem: 2.15, ease: 1.24);
const _bomber = _Jacket(_Kind.bomber, hem: 2.1, ease: 1.34, band: 0.08);
const _bolero = _Jacket(
  _Kind.bolero,
  hem: 2.82,
  ease: 1.1,
  collar: false,
  cuff: 1.45,
);
const _moto = _Jacket(_Kind.moto, hem: 2.2, ease: 1.16, collar: false);
const _track = _Jacket(_Kind.track, hem: 2.2, ease: 1.26, band: 0.07);
const _puffer = _Jacket(_Kind.puffer, hem: 2.2, ease: 1.42, band: 0.06);

TopPart _part(
  String id,
  String label,
  _Jacket k,
  TopFit Function(BodyForm) fit,
  PartPaint torso,
  PartPaint arm,
  PartPaint shell,
  List<Colorway> colorways,
) => TopPart(
  id: id,
  label: label,
  fit: fit,
  paintTorso: torso,
  paintArm: arm,
  paintShell: shell,
  channels: const [ColorChannel.outer, ColorChannel.trim, ColorChannel.under],
  colorways: colorways,
  defaultFinish: FabricFinish.redraw,
);

TopFit _denimFit(BodyForm f) => _fit(f, _denim);
TopFit _bomberFit(BodyForm f) => _fit(f, _bomber);
TopFit _boleroFit(BodyForm f) => _fit(f, _bolero);
TopFit _motoFit(BodyForm f) => _fit(f, _moto);
TopFit _trackFit(BodyForm f) => _fit(f, _track);
TopFit _pufferFit(BodyForm f) => _fit(f, _puffer);

/// The cropped jackets, in the order the creator lists them.
final List<TopPart> cropJackets = [
  _part(
    'jacket_crop_denim',
    'Cropped denim jacket',
    _denim,
    _denimFit,
    (p, s) => _torso(p, s, _denim),
    (p, s) => _arm(p, s, _denim),
    (p, s) => _shell(p, s, _denim),
    const [
      Colorway('Pink wash, gold buttons', {
        ColorChannel.outer: 0xFFF0A0C0,
        ColorChannel.trim: 0xFFE0B040,
      }),
      Colorway('Lilac wash, silver buttons', {
        ColorChannel.outer: 0xFFB0A0E8,
        ColorChannel.trim: 0xFFD8DCE4,
      }),
      Colorway('Seafoam, copper buttons', {
        ColorChannel.outer: 0xFF7ED8C0,
        ColorChannel.trim: 0xFFC06A30,
      }),
      Colorway('Classic blue wash', {
        ColorChannel.outer: 0xFF6F92C0,
        ColorChannel.trim: 0xFFC8A050,
      }),
    ],
  ),
  _part(
    'jacket_crop_bomber',
    'Cropped bomber',
    _bomber,
    _bomberFit,
    (p, s) => _torso(p, s, _bomber),
    (p, s) => _arm(p, s, _bomber),
    (p, s) => _shell(p, s, _bomber),
    const [
      Colorway('Satin lilac, mint rib', {
        ColorChannel.outer: 0xFFB89AE8,
        ColorChannel.trim: 0xFF8AF0C8,
      }),
      Colorway('Cherry, black rib', {
        ColorChannel.outer: 0xFFC8203A,
        ColorChannel.trim: 0xFF1C1C22,
      }),
      Colorway('Mustard, cobalt rib', {
        ColorChannel.outer: 0xFFE0A82A,
        ColorChannel.trim: 0xFF2A48C8,
      }),
      Colorway('Flight olive, orange rib', {
        ColorChannel.outer: 0xFF5A6A3A,
        ColorChannel.trim: 0xFFF07A2A,
      }),
    ],
  ),
  _part(
    'jacket_bolero',
    'Bolero shrug',
    _bolero,
    _boleroFit,
    (p, s) => _torso(p, s, _bolero),
    (p, s) => _arm(p, s, _bolero),
    (p, s) => _shell(p, s, _bolero),
    const [
      Colorway('Peach, raspberry edge', {
        ColorChannel.outer: 0xFFFFC0A0,
        ColorChannel.trim: 0xFFD02A6A,
        ColorChannel.under: 0xFF2A2A3A,
      }),
      Colorway('Sky, lemon edge', {
        ColorChannel.outer: 0xFF9AD0FF,
        ColorChannel.trim: 0xFFF8E04A,
        ColorChannel.under: 0xFFF4F2EC,
      }),
      Colorway('Black, red edge', {
        ColorChannel.outer: 0xFF1E1E24,
        ColorChannel.trim: 0xFFE0283A,
        ColorChannel.under: 0xFFE0283A,
      }),
      Colorway('Cream, rose cami', {
        ColorChannel.outer: 0xFFF2EAD8,
        ColorChannel.trim: 0xFFE4DAC4,
        ColorChannel.under: 0xFFD88A9A,
      }),
    ],
  ),
  _part(
    'jacket_crop_moto',
    'Cropped moto jacket',
    _moto,
    _motoFit,
    (p, s) => _torso(p, s, _moto),
    (p, s) => _arm(p, s, _moto),
    (p, s) => _shell(p, s, _moto),
    const [
      Colorway('Oxblood, brass', {
        ColorChannel.outer: 0xFF6A1A24,
        ColorChannel.trim: 0xFFD8A83A,
      }),
      Colorway('Bubblegum patent, silver', {
        ColorChannel.outer: 0xFFFF7AB8,
        ColorChannel.trim: 0xFFD8DCE4,
      }),
      Colorway('Cobalt, gunmetal', {
        ColorChannel.outer: 0xFF1E3AA8,
        ColorChannel.trim: 0xFF6A6E78,
      }),
      Colorway('Black, silver', {
        ColorChannel.outer: 0xFF1A1A20,
        ColorChannel.trim: 0xFFD0D4DC,
      }),
    ],
  ),
  _part(
    'jacket_crop_track',
    'Cropped track top',
    _track,
    _trackFit,
    (p, s) => _torso(p, s, _track),
    (p, s) => _arm(p, s, _track),
    (p, s) => _shell(p, s, _track),
    const [
      Colorway('Lime, purple panels', {
        ColorChannel.outer: 0xFFB0E83A,
        ColorChannel.trim: 0xFF5A2AB8,
      }),
      Colorway('Sky, cherry panels', {
        ColorChannel.outer: 0xFF8AC8F8,
        ColorChannel.trim: 0xFFD02040,
      }),
      Colorway('Teal, salmon panels', {
        ColorChannel.outer: 0xFF0E8A8A,
        ColorChannel.trim: 0xFFFF9A80,
      }),
      Colorway('Black, white panels', {
        ColorChannel.outer: 0xFF1E1E24,
        ColorChannel.trim: 0xFFF2F2F2,
      }),
    ],
  ),
  _part(
    'jacket_crop_puffer',
    'Cropped puffer',
    _puffer,
    _pufferFit,
    (p, s) => _torso(p, s, _puffer),
    (p, s) => _arm(p, s, _puffer),
    (p, s) => _shell(p, s, _puffer),
    const [
      Colorway('Highlighter, black trim', {
        ColorChannel.outer: 0xFFE8F040,
        ColorChannel.trim: 0xFF1C1C22,
      }),
      Colorway('Ultraviolet, pink trim', {
        ColorChannel.outer: 0xFF5A2AE0,
        ColorChannel.trim: 0xFFFF7AC0,
      }),
      Colorway('Silver, orange trim', {
        ColorChannel.outer: 0xFFC8CCD6,
        ColorChannel.trim: 0xFFFF7A1E,
      }),
      Colorway('Black, black trim', {
        ColorChannel.outer: 0xFF1E1E24,
        ColorChannel.trim: 0xFF2A2A32,
      }),
    ],
  ),
];
