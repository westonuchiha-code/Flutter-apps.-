import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'era.dart';
import 'geometry.dart';
import 'rig.dart';
import 'spec.dart';

/// Where the clothes start and end on the body, how far they stand off the
/// skin and how they hang and fold. Coordinates along the body: torso s 0
/// (crotch) .. 1 (top of the neck); arms 0 (shoulder) .. 1 (elbow) .. 2
/// (wrist); legs 0 (hip) .. 1 (knee) .. 2 (ankle). Shared by the geometry
/// and the painter.
class Wardrobe {
  Wardrobe(this.spec, this.p) {
    k = p.height / 1.75;
    final top = spec.top;
    final fur = spec.bottom == Bottom.fur;
    final bb = p.shoulderLine;
    belt = p.torsoS(p.hipsY + 0.045 * bb);
    // Stand-up collars are the top of the garment itself, up the neck.
    standCollar = top == Top.bomber || top == Top.tracksuit;
    collar = p.torsoS(
      p.neckY +
          (top == Top.tracksuit ? 0.058 : (top == Top.bomber ? 0.044 : 0.012)) *
              bb,
    );
    chestS = p.torsoS(p.chestY + 0.04 * bb);
    // Top: hem below / above the belt, thickness, sleeve end, sleeve
    // thickness, how much it hangs off the chest instead of following the
    // waist, how much it narrows on the way down, flare at the hem.
    final (hemOff, tt, se, st, lo, tp, fl) = switch (top) {
      Top.none => (2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
      Top.tee => (-0.035, 0.007, 0.5, 0.008, 0.6, 0.1, 0.004),
      Top.tank => (-0.035, 0.005, 0.0, 0.0, 0.3, 0.14, 0.0),
      Top.crop => (0.16, 0.005, 0.3, 0.005, 0.0, 0.0, 0.007),
      Top.jersey => (-0.105, 0.011, 0.72, 0.012, 1.0, 0.0, 0.012),
      Top.hoodie => (-0.095, 0.019, 2.0, 0.014, 1.0, 0.0, 0.0),
      Top.bomber => (-0.012, 0.018, 2.0, 0.014, 1.0, 0.06, 0.0),
      Top.leather => (-0.05, 0.011, 2.0, 0.009, 0.5, 0.14, 0.004),
      Top.tracksuit => (-0.05, 0.011, 2.0, 0.009, 0.85, 0.07, 0.0),
      Top.armour => (-0.035, 0.006, 2.0, 0.007, 0.0, 0.0, 0.0),
    };
    topHem = (belt + hemOff).clamp(0.05, 1.0);
    topThick = tt * k;
    sleeveEnd = se;
    sleeveThick = st * k;
    loose = lo;
    taper = tp;
    flare = fl * k;
    band = top == Top.hoodie || top == Top.bomber || top == Top.tracksuit;
    // Sleeve folds: (arm s, metres added). Elbow creases, then the cloth
    // bunching above the cuff.
    final fold = switch (top) {
      Top.hoodie => 1.0,
      Top.bomber => 1.35,
      Top.tracksuit => 0.7,
      Top.leather => 0.45,
      _ => 0.0,
    };
    armFolds = fold == 0
        ? const []
        : [
            for (final (s, a) in const [
              (0.74, 0.0),
              (0.86, 0.005),
              (0.95, -0.002),
              (1.05, 0.006),
              (1.15, -0.001),
              (1.34, 0.002),
              (1.52, 0.007),
              (1.66, 0.012),
              (1.77, 0.014),
              (1.84, 0.009),
            ])
              (s, a * fold * k),
          ];
    // Bottoms.
    final (pe, pt) = switch (spec.bottom) {
      Bottom.jeans => (2.0, 0.007),
      Bottom.baggy => (2.1, 0.014),
      Bottom.cargo => (2.0, 0.013),
      Bottom.track => (1.98, 0.011),
      Bottom.skirt => (0.0, 0.0),
      Bottom.shorts => (0.85, 0.016),
      Bottom.armour => (2.0, 0.007),
      Bottom.fur => (0.0, 0.0),
    };
    pantsEnd = pe;
    pantsThick = pt * k;
    legFolds = [
      for (final (s, a) in switch (spec.bottom) {
        // Stacked at the ankle, over the shoes.
        Bottom.baggy => const [
          (0.84, 0.0),
          (0.94, 0.004),
          (1.06, -0.002),
          (1.2, 0.001),
          (1.5, 0.0),
          (1.61, 0.007),
          (1.7, -0.003),
          (1.79, 0.009),
          (1.88, -0.003),
          (1.97, 0.011),
          (2.05, 0.004),
        ],
        Bottom.jeans => const [
          (1.6, 0.0),
          (1.72, 0.003),
          (1.82, -0.001),
          (1.92, 0.004),
        ],
        Bottom.cargo => const [
          (0.86, 0.0),
          (0.95, 0.004),
          (1.06, -0.001),
          (1.5, 0.0),
          (1.66, 0.006),
          (1.78, 0.012),
          (1.88, 0.01),
          (1.95, 0.0),
        ],
        Bottom.track => const [
          (1.5, 0.0),
          (1.66, 0.005),
          (1.78, 0.009),
          (1.86, 0.007),
        ],
        _ => const <(double, double)>[],
      })
        (s, a * k),
    ];
    if (fur) belt = 0;
    shoeTop = switch (spec.shoes) {
      Shoes.boots => 1.5,
      // Long trousers hang over high-tops (track pants tuck in).
      Shoes.highTops => pantsEnd >= 2 ? 2.0 : 1.8,
      _ => 2.0,
    };
    gloves =
        spec.has(Accessory.gloves) ||
        spec.has(Accessory.fingerless) ||
        spec.plan == BodyPlan.mascot;
  }

  final CharacterSpec spec;
  final Proportions p;

  /// Metres per "designed for 1.75 m" metre.
  late double k;

  late double topHem, topThick, sleeveEnd, sleeveThick;
  late double loose, taper, flare;

  /// A ribbed band gathers the hem (the body blouses over it).
  late bool band;

  /// The collar stands up the neck (a step at its top edge).
  late bool standCollar;

  /// Torso s of the collar and the chest line.
  late double collar, chestS;
  late double belt, pantsEnd, pantsThick, shoeTop;
  late bool gloves;
  late List<(double, double)> armFolds, legFolds;

  bool get baggy => spec.bottom == Bottom.baggy;

  /// Long sleeves end in a cuff from here.
  static const cuff = 1.87;

  /// Open jackets: half the width of the gap (texture u) for [sides]
  /// torso sides.
  double openHalf(int sides) => sides >= 12 ? 1 / sides : 0.045;

  /// What the folds in [f] add at [s].
  static double foldAt(List<(double, double)> f, double s) {
    if (f.isEmpty || s <= f.first.$1 || s >= f.last.$1) return 0;
    for (var i = 0; i + 1 < f.length; i++) {
      if (s <= f[i + 1].$1) {
        final t = (s - f[i].$1) / (f[i + 1].$1 - f[i].$1);
        return f[i].$2 + (f[i + 1].$2 - f[i].$2) * t;
      }
    }
    return 0;
  }

  /// Extra half width, front and back reach of the clothes on the torso
  /// at [s], where the body measures [rx], [zf], [zb].
  (double, double, double) torso(double s, double rx, double zf, double zb) {
    var dx = 0.0, df = 0.0, db = 0.0;
    if (s < belt + 0.02 && pantsEnd > 0) {
      dx = df = db = pantsThick * 0.6 + 0.002 + (baggy ? 0.006 * k : 0);
    }
    if (spec.top != Top.none && s >= topHem && s <= collar) {
      // Closer at the collar.
      final near = s > chestS
          ? 1 - ((s - chestS) / (collar - chestS)).clamp(0.0, 1.0) * 0.8
          : 1.0;
      final t = standCollar && s > chestS
          ? math.max(topThick * near, 0.011 * k)
          : topThick * near;
      var tx = t, tf = t, tb = t;
      if (s < chestS) {
        // Below the chest the cloth hangs instead of hugging the waist.
        final d = ((chestS - s) / (chestS - topHem)).clamp(0.0, 1.0);
        var g = loose;
        var extra = flare * d * d;
        if (band) {
          final e = ((d - 0.78) / 0.22).clamp(0.0, 1.0);
          g *= 1 - e * e * 0.8;
          extra += 0.006 * k * math.exp(-math.pow((d - 0.7) / 0.16, 2));
        }
        final n = 1 - taper * d;
        tx = math.max(t, lerp(rx + t, p.chestW * n + t, g) - rx) + extra;
        tf =
            math.max(
              t,
              lerp(zf + t, (p.chestFront + p.bust * 0.7) * n + t, g) - zf,
            ) +
            extra;
        tb = math.max(t, lerp(zb + t, p.chestBack * n + t, g) - zb) + extra;
      }
      // Over the trousers where they overlap.
      final over = dx > 0 ? dx + 0.004 * k : 0.0;
      dx = math.max(over, tx);
      df = math.max(over, tf);
      db = math.max(over, tb);
    }
    return (dx, df, db);
  }

  /// Hem positions on the torso (geometry steps there).
  List<double> get torsoHems => [
    if (spec.top != Top.none && topHem > 0.05 && topHem < 0.8) topHem,
    if (pantsEnd > 0 && spec.top == Top.crop) belt + 0.02,
    if (standCollar) collar,
  ];

  /// Extra torso rings (the blouse above a waistband).
  List<double> get torsoRings => [
    if (band) ...[topHem + 0.045, topHem + 0.1],
    if (!band && loose > 0.5 && spec.top != Top.none) topHem + 0.06,
  ];

  double arm(double s) {
    if (s > sleeveEnd) return 0;
    if (sleeveEnd >= 2) {
      if (s > cuff) return math.max(0.0035 * k, sleeveThick * 0.3);
      final puff = spec.top == Top.bomber
          ? 0.004 * k * math.exp(-math.pow((s - 0.3) / 0.3, 2))
          : 0.0;
      return sleeveThick + puff + foldAt(armFolds, s);
    }
    // Short sleeves open out towards their hem.
    final bell = switch (spec.top) {
      Top.jersey => 1.1,
      Top.tee => 0.6,
      _ => 0.4,
    };
    final t = (s / sleeveEnd).clamp(0.0, 1.0);
    return sleeveThick * (1 + bell * t * t);
  }

  List<double> get armHems => [
    if (sleeveEnd > 0.05 && sleeveEnd < 1.9) sleeveEnd,
    if (sleeveEnd >= 2) cuff,
  ];

  List<double> get armRings => [
    for (final f in armFolds)
      if (f.$2.abs() > 0.0016 * k) f.$1,
  ];

  double leg(double s) {
    var t = 0.0;
    if (s <= pantsEnd) {
      t = pantsThick;
      switch (spec.bottom) {
        case Bottom.baggy:
          // Wide all the way down.
          t += 0.036 * k * math.pow((s / 2).clamp(0.0, 1.0), 0.9);
        case Bottom.track:
          if (s > 1.88) t *= 0.45; // cuffed
        case Bottom.jeans:
          if (s > 1.5) t += 0.006 * k * (s - 1.5) / 0.5; // a little flare
        case Bottom.shorts:
          t *= 1 + 0.7 * s;
        case _:
      }
      t += foldAt(legFolds, s);
    }
    if (s >= shoeTop) {
      final boot = spec.shoes == Shoes.boots ? 0.016 : 0.012;
      t = math.max(t, boot * k);
    }
    return t;
  }

  List<double> get legHems => [
    if (pantsEnd > 0.05 && pantsEnd < 1.95) pantsEnd,
    if (shoeTop < 1.95 && pantsEnd < shoeTop) shoeTop,
  ];

  List<double> get legRings => [
    for (final f in legFolds)
      if (f.$2.abs() > 0.0016 * k) f.$1,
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

/// One ring ready to loft: the body's key plus its clothes.
class _Row {
  _Row(this.s, this.ts, this.key, this.dx, this.df, this.db, this.alt);

  /// Where it is along the part, and the s its texture row comes from.
  final double s, ts;
  final _Key key;

  /// What the clothes add to the half width, front and back.
  final double dx, df, db;

  /// The partner ring's s when this is the thin side of a hem (NaN
  /// otherwise).
  final double alt;

  double get y => key.y;
  double get rx => key.rx + dx;
  double get zf => key.zf + df;
  double get zb => key.zb + db;

  /// Under a hem's ledge: baked a little darker.
  bool get under => !alt.isNaN;
}

typedef _Cloth = (double, double, double) Function(
  double s,
  double rx,
  double zf,
  double zb,
);

_Cloth _even(double Function(double) f) => (s, rx, zf, zb) {
  final t = f(s);
  return (t, t, t);
};

/// Rings sampled from [keys] at their own s values (those the era keeps),
/// at [extra] ones (fold rings) and a step at each hem, swollen by [cloth].
List<_Row> _sample(
  List<_Key> keys,
  int detail,
  List<double> hems,
  _Cloth cloth, {
  List<double> extra = const [],
}) {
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

  double thick(double s) {
    final k = at(s);
    return cloth(s, k.rx, k.zf, k.zb).$1;
  }

  // (s, cloth s, the partner ring's s when this is the thin side of a hem)
  final list = <(double, double, double)>[];
  for (final k in kept) {
    list.add((k.s, k.s, double.nan));
  }
  bool ends(double s) => s == keys.first.s || s == keys.last.s;
  for (final x in extra) {
    if (x <= keys.first.s || x >= keys.last.s) continue;
    list.removeWhere((q) => (q.$1 - x).abs() < 0.045 && !ends(q.$1));
    list.add((x, x, double.nan));
  }
  const e = 0.018;
  for (final h in hems) {
    // Drop kept rings too close to the hem so the step stays crisp.
    list.removeWhere((x) => (x.$1 - h).abs() < e * 1.6 && !ends(x.$1));
    // A step: one ring at each side of the hem, each with its own size.
    // The thinner one also knows its partner, so the hem's underside can
    // take the garment's colour.
    // (Their texture rows sit a few texels into each side so the painted
    // edge never falls across a triangle.)
    final lowThin = thick(h - e) < thick(h + e);
    list.add((h - e * 0.4, h - e, lowThin ? h + e * 1.6 : double.nan));
    list.add((h + e * 0.4, h + e, lowThin ? double.nan : h - e * 1.6));
  }
  list.sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (s, cs, alt) in list)
      () {
        final k = at(s);
        final (dx, df, db) = cloth(cs, k.rx, k.zf, k.zb);
        // A step ring's own texture row: pushed into its side of the hem.
        final ts = cs == s ? s : s + (cs - s) * 1.6 / 0.6;
        return _Row(s, ts, k, dx, df, db, alt);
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
  final spec = p.spec;
  _Key key(
    double y,
    double rx,
    double zf,
    double zb, {
    double pp = 2,
    double zc = 0,
    int min = 0,
  }) => _Key(s(y), y, rx, zf, zb, p: pp, zc: zc, min: min);
  final keys = <_Key>[
    _Key(0, crotch, p.hipW * 0.5, p.hipFront * 0.55, p.hipBack * 0.6, p: 2),
    key(
      p.legTopY - 0.022 * bb,
      p.hipW * 0.9,
      p.hipFront * 0.85,
      p.hipBack * 1.0,
      pp: 2.4,
      zc: -0.004,
      min: 2,
    ),
    key(p.legTopY + 0.02 * bb, p.hipW, p.hipFront, p.hipBack, pp: 2.5),
    key(
      p.hipsY + 0.045 * bb,
      lerp(p.hipW, p.waistW, 0.6),
      lerp(p.hipFront, p.waistFront, 0.6) + p.belly * 0.4,
      lerp(p.hipBack, p.waistBack, 0.65),
      pp: 2.3,
    ),
    // The waist: narrowest, the small of the back drawn in.
    key(
      p.spineY + 0.015 * bb,
      p.waistW,
      p.waistFront + p.belly,
      p.waistBack,
      pp: 2.2,
      zc: 0.003,
    ),
    key(
      lerp(p.spineY, p.chestY, 0.62),
      lerp(p.waistW, p.chestW, 0.72),
      lerp(p.waistFront, p.chestFront, 0.7) + p.belly * 0.5,
      lerp(p.waistBack, p.chestBack, 0.8),
      pp: 2.3,
      min: 2,
    ),
    // The chest at its fullest.
    key(
      p.chestY + 0.04 * bb,
      p.chestW,
      p.chestFront + p.bust * 0.55 + (mascot ? p.belly * 0.3 : 0),
      p.chestBack,
      pp: 2.5,
      zc: 0.004,
    ),
    key(
      p.shoulderY - 0.014 * bb,
      p.chestW * 0.99,
      p.chestFront * 0.9 + p.bust * 0.15,
      p.chestBack * 1.02,
      pp: 2.6,
      zc: 0.002,
      min: 2,
    ),
    // Shoulder tops, then the trapezius sloping up into the neck.
    key(
      p.shoulderY + 0.016 * bb,
      p.shoulderX * 0.9,
      p.chestFront * 0.66,
      p.chestBack * 0.86,
      pp: 2.5,
      zc: -0.003,
    ),
    key(
      p.shoulderY + 0.036 * bb,
      lerp(p.neckR * 1.3, p.shoulderX, 0.4),
      lerp(p.neckR, p.chestFront, 0.3),
      lerp(p.neckR * 1.2, p.chestBack, 0.55),
      pp: 2.1,
      zc: -0.007,
      min: 1,
    ),
    key(
      p.neckY + 0.02 * bb,
      p.neckR * 1.2,
      p.neckR * 1.04,
      p.neckR * 1.2,
      pp: 2.0,
      zc: -0.008,
    ),
    key(
      lerp(p.neckY, p.headY, 0.55),
      p.neckR,
      p.neckR * 0.98,
      p.neckR * 1.02,
      zc: -0.005,
      min: 2,
    ),
    _Key(1, top, p.neckR * 0.94, p.neckR * 0.9, p.neckR, zc: -0.008),
  ];
  final fine = era.detail >= 2;
  final rows = _sample(
    keys,
    era.detail,
    fine ? wd.torsoHems : const [],
    wd.torso,
    extra: fine ? wd.torsoRings : const [],
  );
  final sYneck = s(p.neckY);
  final open = spec.top.open && era.torsoSides >= 12;
  final pocket = spec.top == Top.hoodie && fine;
  final st = <Station>[];
  for (final row in rows) {
    final sv = row.ts, alt = row.alt;
    Weights w;
    Weights Function(double, double)? at;
    final yy = row.y;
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
    } else if (row.s <= sYneck + 0.05) {
      w = _w({J.chest: 0.55, J.neck: 0.45});
    } else if (yy < p.headY - 0.005) {
      w = _w({J.neck: 1});
    } else {
      w = _w({J.neck: 0.45, J.head: 0.55});
    }
    final shade = yy > p.headY - 0.01
        ? 0.8
        : (yy < p.legTopY - 0.03 * bb ? 0.86 : (row.under ? 0.8 : 1.0));
    // Shapes a plain ring can't make: the bust, an open jacket's gap with
    // the shirt set back in it, a hoodie's pouch pocket.
    final inTop =
        spec.top != Top.none &&
        row.s > wd.topHem + 0.01 &&
        row.s < wd.collar - 0.01;
    final bust = p.bust <= 0
        ? 0.0
        : p.bust *
              0.6 *
              math.exp(
                -math.pow((yy - p.chestY - 0.035 * bb) / (0.045 * bb), 2),
              );
    final gap = open && inTop ? row.df - 0.002 : 0.0;
    final pouch = pocket && row.s > wd.topHem + 0.03 && row.s < wd.topHem + 0.19
        ? 0.011 * wd.k
        : 0.0;
    double Function(double)? radial;
    if (bust > 0.0005 || gap > 0 || pouch > 0) {
      final half = math.pi / era.torsoSides;
      radial = (a) {
        var r = 0.0;
        final f = a.abs();
        if (bust > 0 && f < 1.4) {
          r +=
              bust *
              (math.exp(-math.pow((f - 0.5) / 0.3, 2)) -
                  0.55 * math.exp(-math.pow(f / 0.2, 2)));
        }
        if (gap > 0 && f < half) r -= gap;
        if (pouch > 0 && f < 0.85) r += pouch;
        return r;
      };
    }
    st.add(
      Station(
        Vector3(0, yy, row.key.zc),
        row.rx,
        row.zf,
        zb: row.zb,
        p: row.key.p,
        w: w,
        v: 1 - (alt.isNaN || alt > sv ? sv : alt),
        v2: alt.isNaN || alt < sv ? null : 1 - alt,
        shade: shade,
        weightAt: at,
        radial: radial,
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
  final d = p.deltoidR, bi = p.bicepR, el = p.elbowR;
  final fo = p.forearmR, wr = p.wristR;
  final keys = <_Key>[
    // Tucked into the shoulder.
    _Key(-0.16, 0.022 * bb, d * 0.5, d * 0.62, d * 0.62, xc: -0.34 * d, min: 2),
    _Key(-0.07, 0.013 * bb, d * 0.84, d * 0.92, d * 0.9, xc: -0.12 * d, min: 2),
    // The deltoid: fullest just below the shoulder joint, pushed outward.
    _Key(0.0, 0.0, d, d * 1.04, d * 0.98, p: 2.1),
    _Key(
      0.2,
      -ul * 0.2,
      lerp(d, bi, 0.45),
      lerp(d, bi, 0.3) * 1.02,
      lerp(d, bi, 0.4),
      xc: 0.06 * d,
      min: 2,
    ),
    // Where it runs into the arm, then the biceps and triceps.
    _Key(0.36, -ul * 0.36, bi * 0.94, bi * 1.0, bi * 0.98, min: 2),
    _Key(0.56, -ul * 0.56, bi * 0.96, bi * 1.12, bi * 1.04, min: 1),
    _Key(0.84, -ul * 0.84, el * 1.02, el * 1.0, el * 1.06, min: 2),
    // The elbow: narrow, its point at the back.
    _Key(1.0, -ul, el, el * 0.94, el * 1.14),
    // The forearm swells below the elbow and narrows to a flat wrist.
    _Key(1.22, -ul - fl * 0.22, fo * 1.02, fo * 1.05, fo * 1.0),
    _Key(1.56, -ul - fl * 0.56, fo * 0.84, fo * 0.9, fo * 0.86, min: 2),
    _Key(1.92, -ul - fl * 0.92, wr * 0.84, wr * 1.18, wr * 1.14),
    _Key(2.07, -ul - fl * 1.07, wr * 0.7, wr * 1.0, wr * 0.95, min: 2),
  ];
  final fine = era.detail >= 2;
  final rows = _sample(
    keys,
    era.detail,
    fine ? wd.armHems : const [],
    _even(wd.arm),
    extra: fine ? wd.armRings : const [],
  );
  for (final side in [1.0, -1.0]) {
    final base = Vector3(side * p.shoulderX, p.shoulderY, -0.005);
    final st = <Station>[];
    for (final row in rows) {
      final s = row.s, ts = row.ts, alt = row.alt;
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
          base + Vector3(side * row.key.xc, row.y, row.key.zc),
          row.rx,
          row.zf,
          zb: row.zb,
          p: row.key.p,
          w: w,
          v: ((alt.isNaN || alt > ts ? ts : alt) / 2).clamp(0.0, 1.0),
          v2: alt.isNaN || alt < ts ? null : (alt / 2).clamp(0.0, 1.0),
          shade: s < -0.05 ? 0.88 : (row.under ? 0.78 : 1),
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
      p.thighR * 1.08,
      xc: 0.002,
    ),
    _Key(
      0.38,
      -tl * 0.38,
      p.thighR * 0.9,
      p.thighR * 1.0,
      p.thighR * 0.88,
      min: 2,
    ),
    _Key(
      0.76,
      -tl * 0.76,
      p.kneeR * 1.16,
      p.kneeR * 1.24,
      p.kneeR * 1.06,
      min: 1,
    ),
    _Key(1.0, -tl, p.kneeR, p.kneeR * 1.12, p.kneeR * 0.96),
    _Key(
      1.26,
      -tl - sl * 0.26,
      p.calfR * 0.92,
      p.calfR * 0.84,
      p.calfR * 1.3,
      zc: -0.004,
    ),
    _Key(
      1.55,
      -tl - sl * 0.55,
      p.calfR * 0.74,
      p.calfR * 0.74,
      p.calfR * 0.96,
      min: 2,
    ),
    _Key(
      1.8,
      -tl - sl * 0.8,
      p.ankleR * 1.1,
      p.ankleR * 1.12,
      p.ankleR * 1.22,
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
  final fine = era.detail >= 2;
  final rows = _sample(
    keys,
    era.detail,
    fine ? wd.legHems : const [],
    _even(wd.leg),
    extra: fine ? wd.legRings : const [],
  );
  for (final side in [1.0, -1.0]) {
    final base = Vector3(side * p.legX, p.legTopY, 0);
    final st = <Station>[];
    final up = J.upperLeg(side), lo = J.lowerLeg(side);
    for (final row in rows) {
      final s = row.s, ts = row.ts, alt = row.alt;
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
          base + Vector3(side * row.key.xc, row.y, row.key.zc),
          row.rx,
          row.zf,
          zb: row.zb,
          p: row.key.p,
          w: w,
          v: ((alt.isNaN || alt > ts ? ts : alt) / 2).clamp(0.0, 1.0),
          v2: alt.isNaN || alt < ts ? null : (alt / 2).clamp(0.0, 1.0),
          shade: s < 0.02 ? 0.86 : (row.under ? 0.78 : 1),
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

/// How thick the thing a hand closes round is (metres at 1.75 m).
double gripRadius(HeldProp prop) => switch (prop) {
  HeldProp.none => 0,
  HeldProp.mic || HeldProp.micCable => 0.017,
  HeldProp.record => 0.006,
  HeldProp.boombox => 0.012,
  HeldProp.sprayCan => 0.03,
};

/// The middle of what the hand on [side] holds (bind pose): the grip's
/// axis runs front to back through here, the thumb side to the front.
Vector3 gripCentre(Proportions p, double side) {
  final r = gripRadius(p.spec.held(side)) * p.height / 1.75;
  final wrist = Vector3(
    side * p.shoulderX,
    p.shoulderY - p.upperArmLen - p.foreArmLen,
    -0.005,
  );
  final fr = p.handW * 0.22;
  return wrist +
      Vector3(-side * (p.handT * 0.3 + r + fr * 0.4), -p.handLen * 0.5, 0.002);
}

/// Hands: a mitten with a thumb, or separate fingers (PS2). A hand that
/// holds something is a fist closed round it.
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
    final prop = p.spec.held(side);
    final fist = prop != HeldProp.none;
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
        wrist + Vector3(inward * ht * 0.1, -hl * (fist ? 0.5 : 0.56), 0.002),
        ht * 0.88,
        hw * 0.98,
        zb: hw * 0.92,
        p: 3,
        w: {h: 1},
        v: 0.6,
        minDetail: fingers || fist ? 0 : 2,
      ),
      if (!fingers && !fist) ...[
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
    loft(
      b,
      st,
      sides: era.handSides,
      rect: rect,
      detail: era.rings,
      capEndBulge: fingers || fist ? 0.0 : hl * 0.06,
    );
    final fingerRect = UvRect(
      rect.u0,
      rect.v0 + rect.h * 0.62,
      rect.u1,
      rect.v1,
    );
    final thumbRect = UvRect(
      rect.u0,
      rect.v0 + rect.h * 0.55,
      rect.u1,
      rect.v1,
    );
    final tr = ht * (big ? 0.75 : 0.55);
    if (fist) {
      // Fingers wrapped round the grip: from the knuckles down, under
      // and back up the palm side.
      final g = gripCentre(p, side);
      final fr = hw * (fingers ? 0.215 : 0.25);
      final rc = gripRadius(prop) * wd.k + fr;
      Vector3 round(double deg, double z) {
        final a = deg * math.pi / 180;
        return Vector3(
          g.x + inward * rc * math.cos(a),
          g.y + rc * math.sin(a),
          wrist.z + z,
        );
      }

      final angles = era.detail == 0
          ? const [190.0, 290.0, 395.0]
          : const [185.0, 235.0, 290.0, 345.0, 398.0];
      List<(Vector3, double)> path(double z, double r) => [
        (wrist + Vector3(-inward * ht * 0.3, -hl * 0.44, z), r * 1.1),
        for (final (i, a) in angles.indexed)
          (round(a, z), r * (i == angles.length - 1 ? 0.8 : 1.0)),
      ];
      if (fingers) {
        for (final z in const [0.7, 0.24, -0.22, -0.66]) {
          strand(
            b,
            path(z * hw, fr * (z < -0.5 ? 0.9 : 1)),
            {h: 1},
            sides: 5,
            uv: rect.at(0.5, 0.85),
            rect: fingerRect,
            pointed: false,
            up: Vector3(0, 0, 1),
          );
        }
      } else {
        strand(
          b,
          path(0, fr),
          {h: 1},
          sides: era.detail == 0 ? 4 : 6,
          uv: rect.at(0.5, 0.85),
          rect: fingerRect,
          flatten: hw * 0.95 / fr,
          pointed: false,
          up: Vector3(0, 0, 1),
        );
      }
      // The thumb closes over the front of the fingers.
      strand(
        b,
        [
          (
            wrist + Vector3(inward * ht * 0.2, -hl * 0.14, hw * 0.55),
            tr * 1.15,
          ),
          (wrist + Vector3(inward * ht * 1.3, -hl * 0.3, hw * 1.0), tr * 1.05),
          (
            Vector3(
              g.x + inward * rc * 0.5,
              g.y + rc * 0.9,
              wrist.z + hw * 0.95,
            ),
            tr * 0.9,
          ),
          (
            Vector3(
              g.x + inward * rc * 1.0,
              g.y + rc * 0.2,
              wrist.z + hw * 0.8,
            ),
            tr * 0.6,
          ),
        ],
        {h: 1},
        sides: era.detail == 0 ? 3 : (era.fingers ? 5 : 4),
        uv: rect.at(0.5, 0.7),
        rect: thumbRect,
        pointed: false,
      );
      continue;
    }
    // Thumb: from the front edge of the palm, down and forward.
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
      rect: thumbRect,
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
          rect: fingerRect,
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
