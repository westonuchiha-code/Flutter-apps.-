import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'era.dart';
import 'geometry.dart';
import 'rig.dart';
import 'spec.dart';

/// Where the clothes start and end on the body, and how far they stand
/// off the skin. Coordinates along the body: torso s 0 (crotch) .. 1 (top
/// of the neck); arms 0 (shoulder) .. 1 (elbow) .. 2 (wrist); legs 0 (hip)
/// .. 1 (knee) .. 2 (ankle). Shared by the geometry and the painter.
class Wardrobe {
  Wardrobe(this.spec, this.p) {
    final k = p.height / 1.75;
    final top = spec.top;
    final fur = spec.bottom == Bottom.fur;
    final bb = p.shoulderLine;
    belt = p.torsoS(p.hipsY + 0.045 * bb);
    collar = p.torsoS(p.neckY + 0.012 * bb);
    chestS = p.torsoS(p.chestY + 0.04 * bb);
    // Top: (hem below / above the belt, thickness, sleeve end, sleeve).
    final (hemOff, tt, se, st) = switch (top) {
      Top.none => (2.0, 0.0, 0.0, 0.0),
      Top.tee => (-0.035, 0.007, 0.5, 0.012),
      Top.tank => (-0.035, 0.005, 0.0, 0.0),
      Top.crop => (0.17, 0.005, 0.42, 0.008),
      Top.jersey => (-0.1, 0.016, 0.62, 0.018),
      Top.hoodie => (-0.11, 0.024, 2.0, 0.017),
      Top.bomber => (-0.02, 0.028, 2.0, 0.022),
      Top.leather => (-0.06, 0.014, 2.0, 0.013),
      Top.tracksuit => (-0.05, 0.013, 2.0, 0.013),
      Top.armour => (-0.035, 0.006, 2.0, 0.007),
    };
    topHem = (belt + hemOff).clamp(0.05, 1.0);
    topThick = tt * k;
    sleeveEnd = se;
    sleeveThick = st * k;
    // Bottoms.
    final (pe, pt) = switch (spec.bottom) {
      Bottom.jeans => (2.0, 0.006),
      Bottom.baggy => (2.06, 0.02),
      Bottom.cargo => (2.0, 0.013),
      Bottom.track => (1.98, 0.011),
      Bottom.skirt => (0.0, 0.0),
      Bottom.shorts => (0.85, 0.016),
      Bottom.armour => (2.0, 0.007),
      Bottom.fur => (0.0, 0.0),
    };
    pantsEnd = pe;
    pantsThick = pt * k;
    if (fur) belt = 0;
    shoeTop = switch (spec.shoes) {
      Shoes.boots => 1.5,
      Shoes.highTops => 1.8,
      _ => 2.0,
    };
    gloves =
        spec.has(Accessory.gloves) ||
        spec.has(Accessory.fingerless) ||
        spec.plan == BodyPlan.mascot;
  }

  final CharacterSpec spec;
  final Proportions p;

  late double topHem, topThick, sleeveEnd, sleeveThick;

  /// Torso s of the collar and the chest line.
  late double collar, chestS;
  late double belt, pantsEnd, pantsThick, shoeTop;
  late bool gloves;

  bool get baggy => spec.bottom == Bottom.baggy;

  /// Extra radius of the clothes on the torso at [s].
  double torso(double s) {
    var t = 0.0;
    if (s < belt + 0.02 && pantsEnd > 0) t = pantsThick * 0.6 + 0.002;
    if (s >= topHem && s <= collar && spec.top != Top.none) {
      // Loose tops hang off the chest, closer at the collar.
      final near = s > chestS
          ? 1 - ((s - chestS) / (collar - chestS)).clamp(0.0, 1.0) * 0.75
          : 1.0;
      t = math.max(t, topThick * near);
    }
    return t;
  }

  /// Hem positions on the torso (geometry steps there).
  List<double> get torsoHems => [
    if (spec.top != Top.none && topHem > 0.05 && topHem < 0.8) topHem,
    if (pantsEnd > 0 && spec.top == Top.crop) belt + 0.02,
  ];

  double arm(double s) {
    if (s > sleeveEnd) return 0;
    // Cuffs gather at the wrist.
    if (sleeveEnd >= 2 && s > 1.82) return sleeveThick * 0.45;
    return sleeveThick * (1 + (s > sleeveEnd - 0.15 ? 0.25 : 0));
  }

  List<double> get armHems => [
    if (sleeveEnd > 0.05 && sleeveEnd < 1.9) sleeveEnd,
  ];

  double leg(double s) {
    var t = 0.0;
    if (s <= pantsEnd) {
      t = pantsThick;
      if (baggy) t *= 0.7 + s * 0.45; // wider down to the shoes
      if (spec.bottom == Bottom.track && s > 1.85) t *= 0.4; // cuffed
      if (spec.bottom == Bottom.jeans && s > 1.6) t *= 1.5; // a little flare
    }
    if (s >= shoeTop) {
      final boot = spec.shoes == Shoes.boots ? 0.016 : 0.012;
      t = math.max(t, boot * p.height / 1.75);
    }
    return t;
  }

  List<double> get legHems => [
    if (pantsEnd > 0.05 && pantsEnd < 1.95) pantsEnd,
    if (shoeTop < 1.95 && pantsEnd < shoeTop) shoeTop,
  ];
}

/// One key ring of a limb or the torso, before clothes.
class _Key {
  const _Key(
    this.s,
    this.y,
    this.rx,
    this.zf,
    this.zb, {
    this.p = 2,
    this.zc = 0,
    this.xc = 0,
    this.min = 0,
  });
  final double s, y, rx, zf, zb, p, zc, xc;
  final int min;
}

/// Rings sampled from [keys] at their own s values (those the era keeps)
/// plus a step at each hem, swollen by [cloth] (s → extra radius).
List<
  (
    double s,
    double y,
    double rx,
    double zf,
    double zb,
    double p,
    double zc,
    double xc,
    double alt,
  )
>
_sample(
  List<_Key> keys,
  int detail,
  List<double> hems,
  double Function(double) cloth,
) {
  final kept = [
    for (final k in keys)
      if (k.min <= detail) k,
  ];
  _Key at(double s) {
    for (var i = 0; i + 1 < keys.length; i++) {
      final a = keys[i], b = keys[i + 1];
      if (s >= a.s && s <= b.s) {
        final t = b.s == a.s ? 0.0 : (s - a.s) / (b.s - a.s);
        double l(double x, double y) => x + (y - x) * t;
        return _Key(
          s,
          l(a.y, b.y),
          l(a.rx, b.rx),
          l(a.zf, b.zf),
          l(a.zb, b.zb),
          p: l(a.p, b.p),
          zc: l(a.zc, b.zc),
          xc: l(a.xc, b.xc),
        );
      }
    }
    return s < keys.first.s ? keys.first : keys.last;
  }

  // (s, cloth s, the partner ring's s when this is the thin side of a hem)
  final list = <(double, double, double)>[];
  for (final k in kept) {
    list.add((k.s, k.s, double.nan));
  }
  const e = 0.018;
  for (final h in hems) {
    // Drop kept rings too close to the hem so the step stays crisp.
    list.removeWhere(
      (x) =>
          (x.$1 - h).abs() < e * 1.6 &&
          x.$1 != keys.first.s &&
          x.$1 != keys.last.s,
    );
    // A step: one ring at each side of the hem, each with its own size.
    // The thinner one also knows its partner, so the hem's underside can
    // take the garment's colour.
    // (Their texture rows sit a few texels into each side so the painted
    // edge never falls across a triangle.)
    final lowThin = cloth(h - e) < cloth(h + e);
    list.add((h - e * 0.4, h - e, lowThin ? h + e * 1.6 : double.nan));
    list.add((h + e * 0.4, h + e, lowThin ? double.nan : h - e * 1.6));
  }
  list.sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (s, cs, alt) in list)
      () {
        final k = at(s);
        final c = cloth(cs);
        // A step ring's own texture row: pushed into its side of the hem.
        final ts = cs == s ? s : s + (cs - s) * 1.6 / 0.6;
        return (ts, k.y, k.rx + c, k.zf + c, k.zb + c, k.p, k.zc, k.xc, alt);
      }(),
  ];
}

Weights _w(Map<int, double> m) => m;

/// The torso and neck: one loft from the crotch to inside the head.
void buildTorso(SkinBuilder b, Proportions p, Wardrobe wd, EraStyle era) {
  final bb = p.shoulderLine;
  final crotch = p.crotchY, top = p.torsoTopY;
  double s(double y) => p.torsoS(y);
  final mascot = p.plan == BodyPlan.mascot;
  final keys = <_Key>[
    _Key(0, crotch, p.hipW * 0.5, p.hipFront * 0.55, p.hipBack * 0.6, p: 2),
    _Key(
      s(p.legTopY - 0.022 * bb),
      p.legTopY - 0.022 * bb,
      p.hipW * 0.9,
      p.hipFront * 0.85,
      p.hipBack * 1.0,
      p: 2.4,
      zc: -0.004,
      min: 2,
    ),
    _Key(
      s(p.legTopY + 0.02 * bb),
      p.legTopY + 0.02 * bb,
      p.hipW,
      p.hipFront,
      p.hipBack,
      p: 2.6,
    ),
    _Key(
      s(p.hipsY + 0.045 * bb),
      p.hipsY + 0.045 * bb,
      lerp(p.hipW, p.waistW, 0.65),
      lerp(p.hipFront, p.waistFront, 0.6) + p.belly * 0.4,
      lerp(p.hipBack, p.waistBack, 0.6),
      p: 2.4,
    ),
    _Key(
      s(p.spineY + 0.015 * bb),
      p.spineY + 0.015 * bb,
      p.waistW,
      p.waistFront + p.belly,
      p.waistBack,
      p: 2.2,
      zc: 0.002,
    ),
    _Key(
      s(lerp(p.spineY, p.chestY, 0.62)),
      lerp(p.spineY, p.chestY, 0.62),
      lerp(p.waistW, p.chestW, 0.8),
      lerp(p.waistFront, p.chestFront, 0.75) + p.belly * 0.5,
      lerp(p.waistBack, p.chestBack, 0.8),
      p: 2.4,
      min: 2,
    ),
    _Key(
      s(p.chestY + 0.04 * bb),
      p.chestY + 0.04 * bb,
      p.chestW,
      p.chestFront + p.bust + (mascot ? p.belly * 0.3 : 0),
      p.chestBack,
      p: 2.6,
      zc: 0.004,
    ),
    _Key(
      s(p.shoulderY - 0.01 * bb),
      p.shoulderY - 0.01 * bb,
      p.chestW * 1.02,
      p.chestFront * 0.92 + p.bust * 0.35,
      p.chestBack * 1.02,
      p: 2.9,
      zc: 0.002,
      min: 2,
    ),
    _Key(
      s(p.shoulderY + 0.028 * bb),
      p.shoulderY + 0.028 * bb,
      p.shoulderX * 0.86,
      p.chestFront * 0.62,
      p.chestBack * 0.84,
      p: 3.4,
      zc: -0.004,
    ),
    _Key(
      s(p.neckY + 0.018 * bb),
      p.neckY + 0.018 * bb,
      p.neckR * 1.45,
      p.neckR * 1.15,
      p.neckR * 1.35,
      p: 2.2,
      zc: -0.008,
    ),
    _Key(
      s(lerp(p.neckY, p.headY, 0.55)),
      lerp(p.neckY, p.headY, 0.55),
      p.neckR,
      p.neckR * 1.0,
      p.neckR * 1.05,
      zc: -0.006,
      min: 2,
    ),
    _Key(1, top, p.neckR * 0.92, p.neckR * 0.9, p.neckR, zc: -0.012),
  ];
  final rows = _sample(
    keys,
    era.detail,
    era.detail < 2 ? const [] : wd.torsoHems,
    wd.torso,
  );
  final sYneck = s(p.neckY);
  final st = <Station>[];
  for (final (sv, y, rx, zf, zb, pp, zc, _, alt) in rows) {
    Weights w;
    Weights Function(double, double)? at;
    final yy = y;
    if (yy < p.hipsY + 0.02 * bb) {
      // Pelvis: hips, with a little of each leg low on its side.
      final low = ((p.legTopY + 0.03 * bb - yy) / (0.09 * bb)).clamp(0.0, 1.0);
      w = _w({J.hips: 1});
      at = (side, front) {
        final k = low * side.abs() * 0.45;
        return {J.hips: 1 - k, J.upperLeg(side): k};
      };
    } else if (yy < p.spineY) {
      final t = (yy - p.hipsY) / (p.spineY - p.hipsY);
      w = _w({J.hips: 1 - t * 0.6, J.spine: t * 0.6});
    } else if (yy < p.chestY) {
      final t = (yy - p.spineY) / (p.chestY - p.spineY);
      w = _w({J.spine: 1 - t * 0.7 + 0.0, J.chest: t * 0.7, J.hips: 0.0});
      if (t < 0.25) w = _w({J.spine: 0.75, J.hips: 0.1, J.chest: 0.15});
    } else if (yy < p.shoulderY) {
      w = _w({J.chest: 1});
    } else if (yy < p.neckY + 0.005) {
      // Shoulder tops follow the arms a little (so raised arms keep a
      // shoulder instead of a dent).
      w = _w({J.chest: 1});
      at = (side, front) {
        final k = math.max(0.0, side.abs() - 0.45) / 0.55 * 0.35;
        return {J.chest: 1 - k, J.upperArm(side): k};
      };
    } else if (sv <= sYneck + 0.05) {
      w = _w({J.chest: 0.55, J.neck: 0.45});
    } else if (yy < p.headY - 0.005) {
      w = _w({J.neck: 1});
    } else {
      w = _w({J.neck: 0.45, J.head: 0.55});
    }
    final shade = yy > p.headY - 0.01
        ? 0.82
        : (yy < p.legTopY - 0.03 * bb ? 0.9 : 1.0);
    st.add(
      Station(
        Vector3(0, yy, zc),
        rx,
        zf,
        zb: zb,
        p: pp,
        w: w,
        v: 1 - (alt.isNaN || alt > sv ? sv : alt),
        v2: alt.isNaN || alt < sv ? null : 1 - alt,
        shade: shade,
        weightAt: at,
      ),
    );
  }
  loft(
    b,
    st,
    sides: era.torsoSides,
    rect: Atlas.torso.inset(0.6, era.atlasSize),
    capStartBulge: -0.01 * bb,
    capEnd: era.detail >= 2, // inside the head
    capEndBulge: 0.0,
  );
}

/// Both arms (to the wrist).
void buildArms(SkinBuilder b, Proportions p, Wardrobe wd, EraStyle era) {
  final bb = p.shoulderLine;
  final ul = p.upperArmLen, fl = p.foreArmLen;
  final keys = <_Key>[
    _Key(
      -0.14,
      0.04 * bb,
      p.deltoidR * 0.55,
      p.deltoidR * 0.6,
      p.deltoidR * 0.6,
      xc: -0.012,
      min: 2,
    ),
    _Key(0.0, 0.0, p.deltoidR, p.deltoidR * 1.02, p.deltoidR * 0.96, p: 2.1),
    _Key(
      0.25,
      -ul * 0.25,
      p.bicepR * 1.02,
      p.bicepR * 1.0,
      p.bicepR * 1.0,
      min: 2,
    ),
    _Key(
      0.52,
      -ul * 0.52,
      p.bicepR * 0.93,
      p.bicepR * 1.06,
      p.bicepR * 0.98,
      min: 1,
    ),
    _Key(
      0.82,
      -ul * 0.82,
      p.elbowR * 1.12,
      p.elbowR * 1.05,
      p.elbowR * 1.12,
      min: 2,
    ),
    _Key(1.0, -ul, p.elbowR, p.elbowR * 0.95, p.elbowR * 1.12),
    _Key(
      1.25,
      -ul - fl * 0.25,
      p.forearmR,
      p.forearmR * 1.06,
      p.forearmR * 0.98,
    ),
    _Key(
      1.6,
      -ul - fl * 0.6,
      p.forearmR * 0.82,
      p.forearmR * 0.9,
      p.forearmR * 0.86,
      min: 2,
    ),
    _Key(
      1.96,
      -ul - fl * 0.96,
      p.wristR * 0.78,
      p.wristR * 1.2,
      p.wristR * 1.15,
    ),
    _Key(
      2.08,
      -ul - fl * 1.08,
      p.wristR * 0.62,
      p.wristR * 0.95,
      p.wristR * 0.9,
      min: 2,
    ),
  ];
  final rows = _sample(
    keys,
    era.detail,
    era.detail < 2 ? const [] : wd.armHems,
    wd.arm,
  );
  for (final side in [1.0, -1.0]) {
    final base = Vector3(side * p.shoulderX, p.shoulderY, -0.005);
    final st = <Station>[];
    for (final (s, y, rx, zf, zb, pp, zc, xc, alt) in rows) {
      final Weights w;
      final up = J.upperArm(side), lo = J.lowerArm(side);
      if (s < -0.05) {
        w = {J.chest: 0.6, up: 0.4};
      } else if (s < 0.12) {
        w = {J.chest: 0.22, up: 0.78};
      } else if (s < 0.7) {
        w = {up: 1};
      } else if (s < 1.3) {
        final t = ((s - 0.7) / 0.6).clamp(0.0, 1.0);
        final k = t * t * (3 - 2 * t);
        w = {up: 1 - k, lo: k};
      } else if (s < 1.9) {
        w = {lo: 1};
      } else {
        w = {lo: 0.75, J.hand(side): 0.25};
      }
      st.add(
        Station(
          base + Vector3(side * xc, y, zc),
          rx,
          zf,
          zb: zb,
          p: pp,
          w: w,
          v: ((alt.isNaN || alt > s ? s : alt) / 2).clamp(0.0, 1.0),
          v2: alt.isNaN || alt < s ? null : (alt / 2).clamp(0.0, 1.0),
          shade: s < 0.05 ? 0.92 : 1,
        ),
      );
    }
    // The upper half of the texture is the upper arm, the lower half the
    // forearm (so short sleeves end where they should).
    loft(
      b,
      st,
      sides: era.limbSides,
      rect: Atlas.arm.inset(0.6, era.atlasSize),
      phase: math.pi / era.limbSides,
      mirrorU: side < 0,
      // The ends sit inside the shoulder and the hand.
      capStart: era.detail >= 2,
      capEnd: era.detail >= 2,
      capStartBulge: 0.01 * bb,
    );
  }
}

/// Both legs (to the ankle; shoes cover the rest).
void buildLegs(SkinBuilder b, Proportions p, Wardrobe wd, EraStyle era) {
  final bb = p.shoulderLine;
  final tl = p.legTopY - p.kneeY, sl = p.kneeY - p.ankleY;
  final keys = <_Key>[
    _Key(
      -0.16,
      0.05 * bb,
      p.thighR * 0.78,
      p.thighR * 0.8,
      p.thighR * 0.85,
      xc: -0.01,
      min: 2,
    ),
    _Key(
      0.05,
      -tl * 0.05,
      p.thighR,
      p.thighR * 1.02,
      p.thighR * 1.06,
      xc: 0.002,
    ),
    _Key(
      0.38,
      -tl * 0.38,
      p.thighR * 0.9,
      p.thighR * 0.98,
      p.thighR * 0.86,
      min: 2,
    ),
    _Key(
      0.76,
      -tl * 0.76,
      p.kneeR * 1.22,
      p.kneeR * 1.28,
      p.kneeR * 1.08,
      min: 1,
    ),
    _Key(1.0, -tl, p.kneeR, p.kneeR * 1.12, p.kneeR * 0.96),
    _Key(
      1.26,
      -tl - sl * 0.26,
      p.calfR * 0.9,
      p.calfR * 0.84,
      p.calfR * 1.28,
      zc: -0.004,
    ),
    _Key(
      1.55,
      -tl - sl * 0.55,
      p.calfR * 0.76,
      p.calfR * 0.74,
      p.calfR * 0.98,
      min: 2,
    ),
    _Key(
      1.8,
      -tl - sl * 0.8,
      p.ankleR * 1.12,
      p.ankleR * 1.12,
      p.ankleR * 1.25,
      min: 2,
    ),
    _Key(2.0, -tl - sl, p.ankleR, p.ankleR, p.ankleR * 1.1),
    _Key(
      2.1,
      -tl - sl * 1.1,
      p.ankleR * 0.8,
      p.ankleR * 0.8,
      p.ankleR * 0.9,
      min: 2,
    ),
  ];
  final rows = _sample(
    keys,
    era.detail,
    era.detail < 2 ? const [] : wd.legHems,
    wd.leg,
  );
  for (final side in [1.0, -1.0]) {
    final base = Vector3(side * p.legX, p.legTopY, 0);
    final st = <Station>[];
    final up = J.upperLeg(side), lo = J.lowerLeg(side);
    for (final (s, y, rx, zf, zb, pp, zc, xc, alt) in rows) {
      final Weights w;
      if (s < -0.05) {
        w = {J.hips: 0.6, up: 0.4};
      } else if (s < 0.15) {
        w = {J.hips: 0.22, up: 0.78};
      } else if (s < 0.68) {
        w = {up: 1};
      } else if (s < 1.32) {
        final t = ((s - 0.68) / 0.64).clamp(0.0, 1.0);
        final k = t * t * (3 - 2 * t);
        w = {up: 1 - k, lo: k};
      } else if (s < 1.9) {
        w = {lo: 1};
      } else {
        w = {lo: 0.8, J.foot(side): 0.2};
      }
      st.add(
        Station(
          base + Vector3(side * xc, y, zc),
          rx,
          zf,
          zb: zb,
          p: pp,
          w: w,
          v: ((alt.isNaN || alt > s ? s : alt) / 2).clamp(0.0, 1.0),
          v2: alt.isNaN || alt < s ? null : (alt / 2).clamp(0.0, 1.0),
          shade: s < 0.02 ? 0.88 : 1,
        ),
      );
    }
    loft(
      b,
      st,
      sides: era.limbSides,
      rect: Atlas.leg.inset(0.6, era.atlasSize),
      phase: math.pi / era.limbSides,
      mirrorU: side < 0,
      capStart: era.detail >= 2,
      capEnd: era.detail >= 2,
    );
  }
}

/// Hands: a mitten with a thumb, or separate fingers (PS2).
void buildHands(SkinBuilder b, Proportions p, Wardrobe wd, EraStyle era) {
  final hl = p.handLen, hw = p.handW, ht = p.handT;
  final rect = Atlas.hand.inset(0.6, era.atlasSize);
  final big = p.plan == BodyPlan.mascot;
  for (final side in [1.0, -1.0]) {
    final wrist = Vector3(
      side * p.shoulderX,
      p.shoulderY - p.upperArmLen - p.foreArmLen,
      -0.005,
    );
    final h = J.hand(side), lo = J.lowerArm(side);
    final inward = -side; // towards the body (the palm side)
    final fingers = era.fingers && !big;
    final st = <Station>[
      Station(
        wrist + Vector3(0, 0.012, 0),
        ht * 0.85,
        hw * 0.72,
        w: {h: 0.7, lo: 0.3},
        v: 0,
      ),
      Station(
        wrist + Vector3(0, -hl * 0.16, 0.002),
        minDetail: 2,
        ht * 0.98,
        hw * 0.92,
        zb: hw * 0.86,
        p: 2.6,
        w: {h: 1},
        v: 0.2,
      ),
      Station(
        wrist + Vector3(inward * ht * 0.05, -hl * 0.38, 0.003),
        ht,
        hw,
        zb: hw * 0.95,
        p: 2.8,
        w: {h: 1},
        v: 0.42,
      ),
      Station(
        wrist + Vector3(inward * ht * 0.1, -hl * 0.56, 0.002),
        ht * 0.88,
        hw * 0.98,
        zb: hw * 0.92,
        p: 3,
        w: {h: 1},
        v: 0.6,
        minDetail: fingers ? 0 : 2,
      ),
      if (!fingers) ...[
        Station(
          wrist + Vector3(inward * ht * 0.32, -hl * 0.78, 0.0),
          ht * 0.72,
          hw * 0.9,
          zb: hw * 0.84,
          p: 2.6,
          w: {h: 1},
          v: 0.8,
          minDetail: 2,
        ),
        Station(
          wrist + Vector3(inward * ht * 0.55, -hl * 0.93, -0.002),
          ht * 0.5,
          hw * 0.72,
          zb: hw * 0.66,
          p: 2.2,
          w: {h: 1},
          v: 0.95,
        ),
      ],
    ];
    final k = big ? 1.0 : 1.0;
    loft(
      b,
      [for (final s in st) s.scaled(k)],
      sides: era.handSides,
      rect: rect,
      detail: era.rings,
      capEndBulge: fingers ? 0.0 : hl * 0.06,
    );
    // Thumb: from the front edge of the palm, down and forward.
    final tr = ht * (big ? 0.75 : 0.55);
    strand(
      b,
      [
        (wrist + Vector3(inward * ht * 0.2, -hl * 0.14, hw * 0.55), tr * 1.15),
        if (era.detail >= 2)
          (wrist + Vector3(inward * ht * 0.75, -hl * 0.36, hw * 1.02), tr),
        (wrist + Vector3(inward * ht * 1.05, -hl * 0.55, hw * 1.02), tr * 0.8),
        (wrist + Vector3(inward * ht * 1.05, -hl * 0.64, hw * 0.92), tr * 0.35),
      ],
      {h: 1},
      sides: era.detail == 0 ? 3 : (era.fingers ? 5 : 4),
      uv: rect.at(0.5, 0.7),
      rect: UvRect(rect.u0, rect.v0 + rect.h * 0.55, rect.u1, rect.v1),
      flatten: 0.85,
      pointed: false,
    );
    if (fingers) {
      final zs = [0.68, 0.23, -0.23, -0.66];
      final lens = [0.36, 0.4, 0.38, 0.3];
      for (var f = 0; f < 4; f++) {
        final r = hw * 0.215;
        final z = zs[f] * hw;
        final l = lens[f] * hl;
        final rootY = -hl * 0.56;
        strand(
          b,
          [
            (wrist + Vector3(inward * ht * 0.1, rootY + 0.01, z), r * 1.05),
            (wrist + Vector3(inward * ht * 0.32, rootY - l * 0.5, z * 0.98), r),
            (
              wrist + Vector3(inward * ht * 0.75, rootY - l * 0.92, z * 0.95),
              r * 0.85,
            ),
            (
              wrist + Vector3(inward * ht * 1.0, rootY - l * 1.08, z * 0.95),
              r * 0.45,
            ),
          ],
          {h: 1},
          sides: 5,
          uv: rect.at(0.5, 0.85),
          rect: UvRect(rect.u0, rect.v0 + rect.h * 0.62, rect.u1, rect.v1),
          pointed: false,
        );
      }
    }
  }
}

/// Shoes (or paws), lofted heel to toe with a flat sole on the ground.
void buildFeet(SkinBuilder b, Proportions p, Wardrobe wd, EraStyle era) {
  final fl = p.footLen, fw = p.footW, fh = p.footH;
  final shoes = p.spec.shoes;
  final chunky = shoes == Shoes.sneakers || shoes == Shoes.highTops;
  final big = shoes == Shoes.big;
  final paws = shoes == Shoes.paws;
  // (z along the foot, centre y, half width, up, down, squareness, detail)
  final rows = <(double, double, double, double, double, double, int)>[
    (-0.27, -0.56, 0.62, 0.3, 0.44, 2.4, 0),
    (-0.2, -0.42, 0.9, 0.55, 0.58, 2.8, 1),
    (-0.06, -0.38, 0.98, 0.58, 0.62, 3.0, 1),
    (0.14, -0.5, 1.02, 0.42, 0.5, 3.0, 2),
    (0.34, -0.62, 1.06, 0.3, 0.38, 3.0, 0),
    (0.52, -0.7, 1.0, 0.24, 0.3, 2.8, 1),
    (0.66, -0.74, 0.8, 0.18, 0.26, 2.4, 0),
  ];
  final rect = Atlas.shoe.inset(0.6, era.atlasSize);
  for (final side in [1.0, -1.0]) {
    final ankle = Vector3(side * p.legX, p.ankleY, -0.004);
    final f = J.foot(side), lo = J.lowerLeg(side);
    final st = <Station>[];
    final kept = [
      for (final r in rows)
        if (r.$7 <= era.rings) r,
    ];
    for (var i = 0; i < kept.length; i++) {
      final (z, _, hwk, up, down, sq, _) = kept[i];
      var w = fw * hwk * (chunky ? 1.1 : 1);
      var u = fh * up, d = fh * down;
      if (big) {
        w *= 1.1;
        u *= z > 0.1 ? 1.5 : 1.15;
      }
      if (paws) u *= 0.85;
      // The sole sits on the ground (centre - down = -fh).
      final yc = -fh + d;
      st.add(
        Station(
          ankle + Vector3(0, yc, z * fl),
          w,
          u,
          zb: d,
          p: big || paws ? sq - 0.4 : sq,
          w: z < -0.1 ? {f: 0.8, lo: 0.2} : {f: 1},
          v: i / (kept.length - 1),
        ),
      );
    }
    loft(
      b,
      st,
      sides: era.shoeSides,
      rect: rect,
      side: Vector3(1, 0, 0),
      front: Vector3(0, 1, 0),
      mirrorU: side < 0,
      capStartBulge: fl * 0.03,
      capEndBulge: fl * (big ? 0.1 : 0.05),
    );
  }
}
