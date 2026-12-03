import 'dart:math' as math;

import 'spec.dart';

/// A body type without its clothes: the bare outline of the torso at the
/// hips, waist, chest and shoulders, and how thick the limbs are. Clothes
/// are cut from this ([TopPart.fit], [BottomPart.fit], [ShoePart.fit]), so
/// one definition of a garment dresses every body type: its rings are the
/// body's own, with ease added, at heights between the body's own joints.
class BodyForm {
  const BodyForm({
    required this.base,
    required this.hips,
    required this.waist,
    required this.chest,
    required this.shoulders,
    required this.upperArmR,
    required this.elbowR,
    required this.foreArmR,
    required this.wristR,
    required this.thighR,
    required this.kneeR,
    required this.calfR,
    required this.ankleR,
  });

  /// The body type's measured character: read for its joints and feet.
  final FacetSpec base;

  /// Half width, and depth to the front and back, at the height of the
  /// hips, spine (the waist), chest and shoulder joints.
  final ({double w, double front, double back}) hips, waist, chest, shoulders;
  final double upperArmR, elbowR, foreArmR, wristR;
  final double thighR, kneeR, calfR, ankleR;

  /// A length that goes with the body's size (hips to neck): what cloth
  /// thickness, hems and collars are measured in.
  double get unit => base.neckY - base.hipsY;

  /// Heights by landmark: 0 the top of the legs, 1 the hips, 2 the waist,
  /// 3 the chest, 4 the shoulders, 5 the neck; fractions lie between
  /// (below 0: toward the knees, in the same steps as 0..1).
  double y(double k) {
    final b = base;
    final ys = [b.legTopY, b.hipsY, b.spineY, b.chestY, b.shoulderY, b.neckY];
    if (k <= 0) return ys[0] + k * (ys[1] - ys[0]);
    if (k >= 5) return ys[5] + (k - 5) * (ys[5] - ys[4]);
    final i = k.floor();
    return ys[i] + (k - i) * (ys[i + 1] - ys[i]);
  }

  /// Where the crotch is (the lowest ring of a torso).
  double get crotchY => base.legTopY - 0.14 * unit;

  /// The bare outline at height [at] (metres).
  ({double w, double front, double back}) outline(double at) {
    final b = base;
    final levels = [
      (b.hipsY, hips),
      (b.spineY, waist),
      (b.chestY, chest),
      (b.shoulderY, shoulders),
    ];
    if (at <= levels.first.$1) return hips;
    for (var i = 0; i + 1 < levels.length; i++) {
      final (y0, a) = levels[i];
      final (y1, c) = levels[i + 1];
      if (at <= y1) {
        final t = (at - y0) / (y1 - y0);
        return (
          w: a.w + (c.w - a.w) * t,
          front: a.front + (c.front - a.front) * t,
          back: a.back + (c.back - a.back) * t,
        );
      }
    }
    return shoulders;
  }

  /// A ring of cloth at height [at]: the bare outline there, [ease] times
  /// as wide ([easeZ] as deep; the same if not given), plus [add] units
  /// ([unit]) all round.
  TorsoRing ring(
    double at, {
    double ease = 1,
    double? easeZ,
    double add = 0,
    double square = 0.35,
    double z = 0,
    double? v,
  }) {
    final o = outline(at);
    final ez = easeZ ?? ease, a = add * unit;
    return TorsoRing(
      at,
      o.w * ease + a,
      o.front * ez + a,
      o.back * ez + a,
      square: square,
      z: z,
      v: v,
    );
  }

  /// A guess at the form of a body that gives none: from its joints.
  factory BodyForm.estimate(FacetSpec b) {
    final sx = b.shoulderX, n = b.neckR;
    return BodyForm(
      base: b,
      hips: (w: sx * 0.68, front: sx * 0.48, back: sx * 0.52),
      waist: (w: sx * 0.6, front: sx * 0.44, back: sx * 0.44),
      chest: (w: sx * 0.72, front: sx * 0.52, back: sx * 0.5),
      shoulders: (w: sx * 0.74, front: sx * 0.44, back: sx * 0.45),
      upperArmR: n * 1.2,
      elbowR: n * 1.03,
      foreArmR: n * 1.06,
      wristR: n * 0.88,
      thighR: b.legX * 0.94,
      kneeR: b.legX * 0.65,
      calfR: b.legX * 0.67,
      ankleR: b.legX * 0.47,
    );
  }
}

/// The part of a torso under a top's hem: the seat of whatever is worn
/// below, from the crotch up to [upTo] (just under the hem), no wider
/// than [within] of the hem ring [hem]. [ease] is how loose the bottom
/// sits on the hips.
List<TorsoRing> seatRings(
  BodyForm f,
  double upTo,
  TorsoRing hem, {
  double ease = 1.12,
  double within = 0.8,
}) {
  final b = f.base;
  final crotch = TorsoRing(
    f.crotchY,
    b.legX * 0.72,
    b.legX * 0.72,
    b.legX * 0.72,
  );
  // The seat's widest ring sits a little under the hip joints.
  final hipY = b.hipsY - 0.04 * f.unit;
  TorsoRing at(double y) {
    if (y <= hipY) {
      // Swelling out fast from the crotch.
      final t = math.sqrt(
        ((y - f.crotchY) / (hipY - f.crotchY)).clamp(0.0, 1.0),
      );
      double l(double a, double c) => a + (c - a) * t;
      return TorsoRing(
        y,
        l(crotch.w, f.hips.w * ease),
        l(crotch.front, f.hips.front * ease),
        l(crotch.back, f.hips.back * ease),
      );
    }
    // Above the hips it closes in on the waist (a waistband sits snug).
    final t = ((y - hipY) / (b.spineY - hipY)).clamp(0.0, 1.0);
    final e = ease + (1.04 - ease) * t;
    return f.ring(y, ease: e);
  }

  final out = <TorsoRing>[crotch];
  for (final y in [hipY, b.spineY - 0.05 * f.unit]) {
    if (y < upTo - 0.03 * f.unit) out.add(at(y));
  }
  final last = at(upTo);
  out.add(
    TorsoRing(
      upTo,
      math.min(last.w, hem.w * within),
      math.min(last.front, hem.front * within),
      math.min(last.back, hem.back * within),
    ),
  );
  return out;
}

/// A bare arm from [from] (along the arm: 1 the elbow, 2 the wrist) down.
List<LimbRing> bareArm(BodyForm f, double from) => [
  LimbRing(
    from,
    from < 1 ? f.upperArmR + (f.elbowR - f.upperArmR) * from : f.elbowR,
  ),
  if (from < 0.9) LimbRing(1, f.elbowR),
  LimbRing(1.3, f.foreArmR),
  LimbRing(2, f.wristR),
];

/// Whether the legs of [s] come down over its shoes (long, wide trousers):
/// shoes then need not build what is hidden inside them.
bool trousersCoverShoe(FacetSpec s) {
  if (s.leg.length < 2) return false;
  // The hem: the widest of the last rings.
  var hem = s.leg.last;
  final before = s.leg[s.leg.length - 2];
  if (before.rx > hem.rx) hem = before;
  final y = s.kneeY - (hem.t - 1) * (s.kneeY - s.ankleY);
  return y < s.shoeH * 0.75 && hem.rx > s.footW * 0.55;
}

/// Whether the legs of [s] are wider than a boot's shaft where its top
/// would be ([shaft]: the collar's radius): trousers that come down over
/// the boot, so its shaft and collar need not be built.
bool trousersOverShaft(FacetSpec s, double shaft) {
  final t = 2 - (s.shoeH - s.ankleY) / (s.kneeY - s.ankleY);
  var widest = 0.0;
  for (var i = 0; i + 1 < s.leg.length; i++) {
    final a = s.leg[i], c = s.leg[i + 1];
    if (c.t - a.t < 1e-9 || t < a.t || t > c.t) continue;
    final r = a.rx + (c.rx - a.rx) * (t - a.t) / (c.t - a.t);
    if (r > widest) widest = r;
  }
  return widest > shaft * 0.95;
}

/// How much of a hem's width the waist under it keeps at least (see
/// [fillWaist]): a little narrower, so the hem still reads as a hem.
const waistFill = 0.86;

/// [torso] (bottom to top) with the waist under a short hem filled out.
///
/// A short top or jacket stands off the body at its hem; under it the
/// body (or a fitted top) pinches in to the waist before the bottom's
/// seat swells out again. Drawn without a depth buffer and seen from a
/// little below, that notch reads as an empty space between the hem and
/// the waistband. So every ring between a hem and the widest ring below
/// it (the seat) is let out to at least [fill] of the straight line from
/// the hem to that ring: the top, or the skin, runs on down to the
/// waistband. [over] is the hem of a jacket worn open over [torso] (its
/// shell's lowest ring), which counts as a hem too. Rings are only ever
/// let out, never taken in, and nothing changes where there is no notch.
List<TorsoRing> fillWaist(
  List<TorsoRing> torso, {
  TorsoRing? over,
  double fill = waistFill,
}) {
  if (torso.length < 3) return torso;
  final out = [...torso];
  // Hems: (the hem ring, the last index of the torso under it). A hem in
  // the torso is where it doubles back down: the ring after a higher one.
  final hems = <(TorsoRing, int)>[
    for (var i = 0; i + 1 < torso.length; i++)
      if (torso[i + 1].y < torso[i].y - 1e-6 && torso[i + 1].w > torso[i].w)
        (torso[i + 1], i),
    if (over != null)
      (
        over,
        () {
          // (The rings under the shell's hem: up to the highest below it.)
          var last = -1;
          for (var i = 0; i < torso.length; i++) {
            if (torso[i].y < over.y) last = i;
          }
          return last;
        }(),
      ),
  ];
  for (final (hem, upTo) in hems) {
    if (upTo < 1) continue;
    // The seat: the widest ring under the hem.
    var seat = -1;
    for (var i = 0; i <= upTo; i++) {
      if (out[i].y >= hem.y - 1e-6) continue;
      if (seat < 0 || out[i].w > out[seat].w) seat = i;
    }
    if (seat < 0) continue;
    final s = out[seat];
    var raised = false;
    TorsoRing? lastRaised;
    for (var i = seat + 1; i <= upTo; i++) {
      final r = out[i];
      if (r.y <= s.y || r.y >= hem.y - 1e-6) continue;
      final t = (hem.y - r.y) / (hem.y - s.y);
      double line(double a, double c) => fill * (a + (c - a) * t);
      final w = line(hem.w, s.w);
      final front = line(hem.front, s.front);
      final back = line(hem.back, s.back);
      if (w <= r.w && front <= r.front && back <= r.back) continue;
      raised = true;
      out[i] = lastRaised = TorsoRing(
        r.y,
        math.max(r.w, w),
        math.max(r.front, front),
        math.max(r.back, back),
        square: r.square,
        z: r.z,
        v: r.v,
      );
    }
    if (!raised) continue;
    // Above the waist, up inside the hem, the torso keeps at least that
    // width (so it does not taper back in under the hem): the rings up to
    // the hem's own, or under a jacket the first one inside it, no wider
    // than the ring over them.
    final last = over != null && identical(hem, over)
        ? math.min(upTo + 1, out.length - 2)
        : upTo;
    for (var i = seat + 1; i <= last; i++) {
      final r = out[i];
      if (r.y < hem.y - 1e-6) continue;
      final l = lastRaised!, next = out[i + 1];
      out[i] = TorsoRing(
        r.y,
        math.max(r.w, math.min(math.min(l.w, hem.w * fill), next.w)),
        math.max(
          r.front,
          math.min(math.min(l.front, hem.front * fill), next.front),
        ),
        math.max(
          r.back,
          math.min(math.min(l.back, hem.back * fill), next.back),
        ),
        square: r.square,
        z: r.z,
        v: r.v,
      );
    }
  }
  return out;
}
