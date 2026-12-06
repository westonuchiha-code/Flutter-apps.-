// Copied unchanged from apps/puppet_stage/lib/src/dance_cleanup.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// The clean-up every measured dance goes through before it is played
// (moves_dance.dart), on top of what the retarget tool wrote: the motion
// capture's mechanical faults taken out, the jitter smoothed, lifted feet
// pointed and the keys made twice as fine.
//
//  * Twists and flips: where the tracker lost which way an elbow (or a
//    knee) pointed, the limb turns about its own length in a moment, or
//    swings its hinge over to the other side. Each upper arm, fore arm and
//    thigh is split into where it points and how far it is turned about
//    itself; that turn is unwrapped round the loop, its spikes taken out
//    (median), smoothed and held to what a shoulder or hip does, and the
//    limb turned back by the difference. Where it points is kept.
//  * Arms behind the back: an upper arm no further behind the chest than a
//    shoulder reaches ([_behindLimit]).
//  * Jitter: the upper body's keys are smoothed, more where a joint zig-
//    zags from key to key (tracker noise) than where it changes once (a
//    hit on the beat), round the loop so seams still close.
//  * Lifted feet: a foot off the floor points its toes down the higher it
//    is (a real foot drops its toes as it leaves the floor and reaches for
//    it on the way down), never into the floor.
//  * Finer keys: twice as many keys, put on a smooth curve through the old
//    ones (Catmull-Rom), so the joints do not change speed in jolts at
//    every key.
//
// Only the motion is changed, not the timing: every key stays where it
// was and the loop stays as long.
import 'dart:math' as math;

/// Euler angles (degrees), as the moves keep them.
typedef Euler = (double, double, double);

/// A pose: joint to [Euler] (and the hips' lift and slide).
typedef PoseAngles = Map<String, (double, double, double)>;

// ------------------------------------------------------------ rotations

/// A rotation (w, x, y, z).
typedef Quat = (double, double, double, double);
typedef Vec = (double, double, double);

const _d2r = math.pi / 180;

Quat quatOfEuler(Euler e) {
  const k = math.pi / 360;
  final (cx, sx) = (math.cos(e.$1 * k), math.sin(e.$1 * k));
  final (cy, sy) = (math.cos(e.$2 * k), math.sin(e.$2 * k));
  final (cz, sz) = (math.cos(e.$3 * k), math.sin(e.$3 * k));
  // Ry * Rx * Rz, as cast.dart's euler.
  return (
    cy * cx * cz + sy * sx * sz,
    cy * sx * cz + sy * cx * sz,
    sy * cx * cz - cy * sx * sz,
    cy * cx * sz - sy * sx * cz,
  );
}

Euler eulerOfQuat(Quat q) {
  final (w, x, y, z) = q;
  const d = 180 / math.pi;
  final m12 = 2 * (y * z - w * x);
  final m02 = 2 * (x * z + w * y), m22 = 1 - 2 * (x * x + y * y);
  final m10 = 2 * (x * y + w * z), m11 = 1 - 2 * (x * x + z * z);
  return (
    math.asin((-m12).clamp(-1.0, 1.0)) * d,
    math.atan2(m02, m22) * d,
    math.atan2(m10, m11) * d,
  );
}

Quat qMul(Quat a, Quat b) => (
  a.$1 * b.$1 - a.$2 * b.$2 - a.$3 * b.$3 - a.$4 * b.$4,
  a.$1 * b.$2 + a.$2 * b.$1 + a.$3 * b.$4 - a.$4 * b.$3,
  a.$1 * b.$3 - a.$2 * b.$4 + a.$3 * b.$1 + a.$4 * b.$2,
  a.$1 * b.$4 + a.$2 * b.$3 - a.$3 * b.$2 + a.$4 * b.$1,
);

Quat qConj(Quat q) => (q.$1, -q.$2, -q.$3, -q.$4);

Vec qRot(Quat q, Vec v) {
  final p = qMul(qMul(q, (0, v.$1, v.$2, v.$3)), qConj(q));
  return (p.$2, p.$3, p.$4);
}

Quat qAxis(Vec axis, double rad) {
  final s = math.sin(rad / 2);
  return (math.cos(rad / 2), axis.$1 * s, axis.$2 * s, axis.$3 * s);
}

/// The rotation as a vector (axis times angle, radians).
Vec qLog(Quat q) {
  var (w, x, y, z) = q;
  if (w < 0) (w, x, y, z) = (-w, -x, -y, -z);
  final s = math.sqrt(x * x + y * y + z * z);
  if (s < 1e-12) return (0, 0, 0);
  final a = 2 * math.atan2(s, w) / s;
  return (x * a, y * a, z * a);
}

Quat qExp(Vec v) {
  final a = math.sqrt(v.$1 * v.$1 + v.$2 * v.$2 + v.$3 * v.$3);
  if (a < 1e-12) return (1, 0, 0, 0);
  return qAxis((v.$1 / a, v.$2 / a, v.$3 / a), a);
}

Vec _add(Vec a, Vec b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
Vec _sc(Vec a, double k) => (a.$1 * k, a.$2 * k, a.$3 * k);
double _dot(Vec a, Vec b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;
Vec _cross(Vec a, Vec b) => (
  a.$2 * b.$3 - a.$3 * b.$2,
  a.$3 * b.$1 - a.$1 * b.$3,
  a.$1 * b.$2 - a.$2 * b.$1,
);
double _len(Vec a) => math.sqrt(_dot(a, a));
Vec _unit(Vec a) {
  final l = _len(a);
  return l < 1e-12 ? (0, 0, 0) : _sc(a, 1 / l);
}

/// The smallest rotation taking the unit vector [a] to [b].
Quat _swing(Vec a, Vec b) {
  final c = _dot(a, b);
  final ax = _cross(a, b);
  final s = _len(ax);
  if (s < 1e-9) {
    if (c > 0) return (1, 0, 0, 0);
    // Half a turn about any square axis.
    final p = _unit(_cross(a, a.$1.abs() < 0.9 ? (1, 0, 0) : (0, 0, 1)));
    return qAxis(p, math.pi);
  }
  return qAxis(_sc(ax, 1 / s), math.atan2(s, c));
}

/// The angle (radians) [q] turns about the unit [axis].
double _twistAbout(Quat q, Vec axis) {
  var (w, x, y, z) = q;
  if (w < 0) (w, x, y, z) = (-w, -x, -y, -z);
  return 2 * math.atan2(_dot((x, y, z), axis), w);
}

double _wrap(double a) {
  while (a > math.pi) {
    a -= 2 * math.pi;
  }
  while (a <= -math.pi) {
    a += 2 * math.pi;
  }
  return a;
}

// --------------------------------------------------------------- loops

List<double> _circ(List<double> a, int passes) {
  var x = a;
  final n = a.length;
  for (var p = 0; p < passes; p++) {
    x = [
      for (var i = 0; i < n; i++)
        0.25 * x[(i + n - 1) % n] + 0.5 * x[i] + 0.25 * x[(i + 1) % n],
    ];
  }
  return x;
}

List<double> _median(List<double> a, int half) {
  final n = a.length;
  return [
    for (var i = 0; i < n; i++)
      () {
        final w = [for (var k = -half; k <= half; k++) a[(i + k + n) % n]]
          ..sort();
        return w[half];
      }(),
  ];
}

// ------------------------------------------------------------- the pass

/// How far (degrees) an upper arm turns about itself from hanging (with
/// the elbow bending forwards) at most; the shoulder's own range is a
/// little more than a quarter turn each way.
const _armTwistLimit = 105.0;

/// The same for a fore arm against its upper arm (the wrist's roll).
const _foreTwistLimit = 80.0;

/// How far (degrees) a knee points in or out from straight ahead.
const _kneeLimit = 45.0;

/// How far (degrees) an upper arm reaches behind the chest: freely up to
/// [_behindSoft], then held under [_behindLimit]; a swing back past
/// [_reflectAt] was really in front.
const _behindSoft = 35.0;
const _behindLimit = 50.0;
const _reflectAt = 55.0;

/// A turn about the bone of more than this (degrees) from one key to the
/// next is not a person's.
const _twistStep = 28.0;

/// Settings for one measured step.
class CleanCfg {
  const CleanCfg({
    this.flips = true,
    this.smooth = true,
    this.feet = true,
    this.spacing = true,
    this.mirrorArm,
    this.mirrorShift = 0.0,
  });

  /// Take out twists and flips.
  final bool flips;

  /// Smooth the jitter.
  final bool smooth;

  /// Point lifted feet.
  final bool feet;

  /// Keep the arms and legs clear of the body (dance_spacing_data.dart).
  final bool spacing;

  /// 'R': the right arm is the left arm's mirror image ('L' the other
  /// way), [mirrorShift] of the loop later; for an arm the tracker lost
  /// for good.
  final String? mirrorArm;
  final double mirrorShift;
}

/// The measured keys [poses] (evenly spaced round a loop; [plants]: which
/// feet stand planted at each) cleaned up.
List<PoseAngles> cleanMeasured(
  List<PoseAngles> poses,
  List<(bool, bool)> plants, [
  CleanCfg cfg = const CleanCfg(),
]) {
  final n = poses.length;
  if (n < 4) return poses;
  final q = <String, List<Quat>>{};
  for (final j in poses.first.keys) {
    if (j == 'lift' || j == 'slide') continue;
    q[j] = [for (final p in poses) quatOfEuler(p[j]!)];
  }
  final mirror = cfg.mirrorArm;
  if (mirror != null) {
    final from = mirror == 'R' ? 'L' : 'R';
    final shift = (cfg.mirrorShift * n).round();
    for (final part in ['upperArm', 'lowerArm']) {
      final src = q['$part$from'];
      if (src == null) continue;
      q['$part$mirror'] = [
        for (var i = 0; i < n; i++)
          () {
            final s = src[(i - shift + n) % n];
            // Mirror left to right: x stays, y and z turn the other way.
            return (s.$1, s.$2, -s.$3, -s.$4);
          }(),
      ];
    }
  }
  if (cfg.flips) {
    for (final s in ['L', 'R']) {
      _arm(q, s);
      _pole(q, s, leg: true);
    }
  }
  if (cfg.smooth) {
    for (final j in const [
      'spine', 'chest', 'neck', 'head', //
      'upperArmL', 'lowerArmL', 'upperArmR', 'lowerArmR',
    ]) {
      final l = q[j];
      if (l != null) q[j] = _dejitter(l);
    }
    // The seam: the upper body only (the hips and legs carry the planted
    // feet).
    for (final j in const [
      'spine', 'chest', 'neck', 'head', //
      'upperArmL', 'lowerArmL', 'handL', 'upperArmR', 'lowerArmR', 'handR',
    ]) {
      final l = q[j];
      if (l != null) q[j] = _seam(l);
    }
  }
  if (cfg.flips) {
    for (final s in ['L', 'R']) {
      // An arm brought round to the front is untwisted again.
      if (_behind(q['upperArm$s'])) _arm(q, s);
    }
  }
  if (cfg.feet) _pointFeet(q, poses, plants);
  return [
    for (var i = 0; i < n; i++)
      {
        for (final e in poses[i].entries)
          e.key: q.containsKey(e.key) ? eulerOfQuat(q[e.key]![i]) : e.value,
      },
  ];
}

/// An arm's turn about itself (upper arm and fore arm) put right.
void _arm(Map<String, List<Quat>> q, String s) {
  _untwist(q['upperArm$s'], _armTwistLimit);
  _untwist(q['lowerArm$s'], _foreTwistLimit);
}

/// The bone of every limb points down its joint's -y.
const Vec _bone = (0, -1, 0);

/// Takes the jumps out of how far each key of [l] turns about its own
/// bone, holds it within [limit] degrees of hanging straight, and turns
/// the keys back by what changed (where it points stays).
void _untwist(List<Quat>? l, double limit, [List<double>? scale]) {
  if (l == null) return;
  final n = l.length;
  // The turn about the bone: from the key before, unwrapped, and from
  // hanging (to hold it in range).
  final rel = <double>[0];
  for (var i = 1; i <= n; i++) {
    final a = l[i - 1], b = l[i % n];
    final axis = qRot(a, _bone);
    rel.add(rel[i - 1] + _wrap(_twistAbout(qMul(b, qConj(a)), axis)));
  }
  // What is left over going once round the loop (a turn that is not
  // undone) is spread over it.
  final drift = rel[n];
  final tw = [for (var i = 0; i < n; i++) rel[i] - drift * i / n];
  // Where the bone points, and its turn from hanging.
  final abs = <double>[];
  for (var i = 0; i < n; i++) {
    final d = qRot(l[i], _bone);
    final t = qMul(qConj(_swing(_bone, d)), l[i]);
    abs.add(_twistAbout(t, _bone));
  }
  // Put the unwrapped curve on the absolute one where the bone points
  // well away from straight up (there "from hanging" means nothing).
  var off = 0.0, weight = 0.0;
  for (var i = 0; i < n; i++) {
    final d = qRot(l[i], _bone);
    final w = (0.6 - d.$2).clamp(0.0, 1.0);
    off += _wrap(abs[i] - tw[i]) * w;
    weight += w;
  }
  final base = weight > 0 ? off / weight : 0.0;
  final cur = [for (final t in tw) t + base];
  // The spikes out, then smooth, then within the joint's range and no
  // faster than a person turns.
  var want = _circ(_median(cur, 2), 2);
  final lim = limit * _d2r;
  want = [for (final t in want) t.clamp(-lim, lim)];
  final step = _twistStep * _d2r;
  for (var pass = 0; pass < 4; pass++) {
    for (var i = 0; i < n; i++) {
      final a = want[(i + n - 1) % n];
      want[i] = want[i].clamp(a - step, a + step);
    }
    for (var i = n - 1; i >= 0; i--) {
      final a = want[(i + 1) % n];
      want[i] = want[i].clamp(a - step, a + step);
    }
  }
  final fix = [
    for (var i = 0; i < n; i++)
      (want[i] - cur[i]) * (scale == null ? 1.0 : scale[i]),
  ];
  for (var i = 0; i < n; i++) {
    if (fix[i].abs() < 1e-6) continue;
    l[i] = qMul(l[i], qAxis(_bone, fix[i]));
  }
}

/// An upper arm that goes round behind the chest. A single camera cannot
/// tell in front from behind: an arm that swings far round behind the
/// back (further than [_reflectAt]) was in front of it, and is put there
/// for that whole swing. Smaller swings back are held to [_behindLimit].
bool _behind(List<Quat>? l) {
  if (l == null) return false;
  final n = l.length;
  final dirs = [for (final q in l) qRot(q, _bone)];
  double back(Vec d) => math.asin((-d.$3).clamp(-1.0, 1.0)) / _d2r;
  final want = List.of(dirs);
  var changed = false;
  // Runs of keys behind the chest (round the loop).
  final behind = [for (final d in dirs) d.$3 < 0];
  if (behind.every((b) => b)) return false;
  var start = 0;
  while (!behind[start] || behind[(start + n - 1) % n]) {
    start++;
    if (start >= n) return false;
  }
  final i = start;
  for (var guard = 0; guard < n; guard++) {
    final k = (i + guard) % n;
    if (!behind[k] || behind[(k + n - 1) % n]) continue;
    final run = <int>[];
    for (var j = k; behind[j % n] && run.length < n; j++) {
      run.add(j % n);
    }
    final peak = run.map((j) => back(dirs[j])).reduce(math.max);
    for (final j in run) {
      final d = dirs[j];
      if (peak > _reflectAt) {
        want[j] = (d.$1, d.$2, -d.$3);
        changed = true;
      } else {
        final b = back(d);
        if (b <= _behindSoft) continue;
        // Softly held under the limit.
        final room = _behindLimit - _behindSoft;
        final nb = _behindSoft + room * _tanh((b - _behindSoft) / room);
        final flat = math.sqrt(d.$1 * d.$1 + d.$2 * d.$2);
        final c = math.cos(nb * _d2r) / math.max(flat, 1e-9);
        want[j] = (d.$1 * c, d.$2 * c, -math.sin(nb * _d2r));
        changed = true;
      }
    }
  }
  if (!changed) return false;
  for (var j = 0; j < n; j++) {
    l[j] = qMul(_swing(dirs[j], _unit(want[j])), l[j]);
  }
  return true;
}

double _tanh(double x) {
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

/// The angles [a] round a loop unwrapped through the keys that are
/// [sure] (the others filled in between them), the turn left over after
/// once round spread over the loop; null when none is sure.
List<double>? _unwrapSure(List<double> a, List<bool> sure) {
  final n = a.length;
  final idx = [
    for (var i = 0; i < n; i++)
      if (sure[i]) i,
  ];
  if (idx.isEmpty) return null;
  final m = idx.length;
  final v = <double>[a[idx[0]]];
  for (var k = 1; k <= m; k++) {
    v.add(v[k - 1] + _wrap(a[idx[k % m]] - a[idx[k - 1]]));
  }
  final drift = v[m] - v[0];
  final out = List<double>.filled(n, 0);
  for (var k = 0; k < m; k++) {
    final i0 = idx[k], i1 = k + 1 < m ? idx[k + 1] : idx[0] + n;
    final v0 = v[k] - drift * i0 / n, v1 = v[k + 1] - drift * i1 / n;
    for (var i = i0; i < i1; i++) {
      out[i % n] = v0 + (v1 - v0) * (i - i0) / (i1 - i0);
    }
  }
  return out;
}

/// Juno's arm (metres): the elbow from the shoulder, the wrist from the
/// elbow.
const Vec _upperArm = (0, -0.21, 0);
const Vec _foreArm = (0, -0.20, 0);

/// Which way each elbow or knee points (about the line from the shoulder
/// to the wrist, the hip to the ankle), with its jumps taken out and
/// smoothed (and for a knee held within [_kneeLimit] of straight ahead).
/// The limb turns about that line, so the hand or the ankle stays where
/// it was, and the foot is turned back: a planted foot stays put. Returns
/// the bend at each key (radians).
List<double> _pole(
  Map<String, List<Quat>> q,
  String side, {
  required bool leg,
}) {
  final ul = q[leg ? 'upperLeg$side' : 'upperArm$side'];
  final ll = q[leg ? 'lowerLeg$side' : 'lowerArm$side'];
  final ft = leg ? q['foot$side'] : null;
  if (ul == null || ll == null) return const [];
  final n = ul.length;
  final k = side == 'L' ? 1.0 : -1.0;
  final top = leg ? (_thighL.$1 * k, _thighL.$2, 0.0) : _upperArm;
  final low = leg ? (_shinL.$1 * k, _shinL.$2, 0.0) : _foreArm;
  // A knee points forward; an elbow is measured from straight back.
  final Vec ref = leg ? (0, 0, 1) : (0, 0, -1);
  final axes = <Vec>[];
  final pole = <double>[];
  final bend = <double>[];
  for (var i = 0; i < n; i++) {
    final mid = qRot(ul[i], top);
    final lowV = qRot(qMul(ul[i], ll[i]), low);
    final end = _add(mid, lowV);
    final u = _unit(end);
    axes.add(u);
    final off = _add(mid, _sc(u, -_dot(mid, u)));
    final r = _unit(_add(ref, _sc(u, -_dot(ref, u))));
    final p = _unit(off);
    pole.add(math.atan2(_dot(_cross(r, p), u), _dot(r, p)));
    bend.add(math.acos(_dot(_unit(mid), _unit(lowV)).clamp(-1.0, 1.0)));
  }
  // Where the limb is nearly straight the way it points means little:
  // those keys are filled in from the bent ones round them. Unwrapped
  // round the loop, the drift spread over it.
  final sure = [for (final b in bend) b > 15 * _d2r];
  final un = _unwrapSure(pole, sure);
  if (un == null) return bend;
  var want = _circ(_median(un, leg ? 3 : 2), 2);
  if (leg) {
    final lim = _kneeLimit * _d2r;
    // Round the nearest whole turn of where it was, then held in range.
    want = [
      for (final w in want)
        () {
          final turns = (w / (2 * math.pi)).roundToDouble() * 2 * math.pi;
          return turns + (w - turns).clamp(-lim, lim);
        }(),
    ];
  }
  final step = _twistStep * _d2r;
  for (var pass = 0; pass < 4; pass++) {
    for (var i = 0; i < n; i++) {
      final a = want[(i + n - 1) % n];
      want[i] = want[i].clamp(a - step, a + step);
    }
    for (var i = n - 1; i >= 0; i--) {
      final a = want[(i + 1) % n];
      want[i] = want[i].clamp(a - step, a + step);
    }
  }
  // Only where it is clearly off (small changes are dropped), and where
  // the limb is bent enough for it to show.
  final fix = _circ([
    for (var i = 0; i < n; i++)
      () {
        final f = want[i] - (un[i] + _wrap(pole[i] - un[i]));
        final x = ((f.abs() - 8 * _d2r) / (12 * _d2r)).clamp(0.0, 1.0);
        final b = ((bend[i] - 6 * _d2r) / (10 * _d2r)).clamp(0.0, 1.0);
        return f * x * x * (3 - 2 * x) * b;
      }(),
  ], 1);
  for (var i = 0; i < n; i++) {
    if (fix[i].abs() < 1e-6) continue;
    final turn = qAxis(axes[i], fix[i]);
    final limb = qMul(ul[i], ll[i]);
    ul[i] = qMul(turn, ul[i]);
    // The foot keeps its turn in the hips' frame.
    if (ft != null) {
      ft[i] = qMul(qMul(qMul(qConj(limb), qConj(turn)), limb), ft[i]);
    }
  }
  return bend;
}

/// Jitter out of a joint's keys round the loop.
List<Quat> _dejitter(List<Quat> l) {
  final n = l.length;
  var cur = l;
  for (var pass = 0; pass < 2; pass++) {
    // Half the second difference at each key, in its own tangent space.
    final d = <Vec>[
      for (var i = 0; i < n; i++)
        () {
          final b = cur[i];
          final va = qLog(qMul(qConj(b), cur[(i + n - 1) % n]));
          final vc = qLog(qMul(qConj(b), cur[(i + 1) % n]));
          return _sc(_add(va, vc), 0.5);
        }(),
    ];
    cur = [
      for (var i = 0; i < n; i++)
        () {
          final a = d[(i + n - 1) % n], c = d[(i + 1) % n];
          // A zig-zag: this key pulls one way, both neighbours the other.
          final zig = _dot(d[i], a) < 0 && _dot(d[i], c) < 0;
          final k = zig ? 0.8 : 0.3;
          return qMul(cur[i], qExp(_sc(d[i], k * 0.5)));
        }(),
    ];
  }
  return cur;
}

/// [l] eased through the loop's seam: the measured loop was cut out of a
/// longer take, so its last key does not always run on into its first.
/// The keys either side of the cut are smoothed (most at the cut, fading
/// out over [_seamKeys] keys).
List<Quat> _seam(List<Quat> l) {
  final n = l.length;
  if (n < 4 * _seamKeys) return l;
  var cur = l;
  for (var pass = 0; pass < 4; pass++) {
    cur = [
      for (var i = 0; i < n; i++)
        () {
          final away = math.min(i, n - 1 - i);
          if (away >= _seamKeys) return cur[i];
          final b = cur[i];
          final va = qLog(qMul(qConj(b), cur[(i + n - 1) % n]));
          final vc = qLog(qMul(qConj(b), cur[(i + 1) % n]));
          final k = 0.5 * (1 - away / _seamKeys);
          return qMul(b, qExp(_sc(_add(va, vc), k * 0.5)));
        }(),
    ];
  }
  return cur;
}

const _seamKeys = 4;

// ---------------------------------------------------------- lifted feet

/// Juno's legs (metres; the measured steps were fitted to her): the hip
/// joints from the hips, the knee from the hip, the ankle from the knee,
/// the ankle's height and the toe's reach in front of it.
const Vec _hipL = (0.076, -0.040, 0);
const Vec _thighL = (0.010, -0.365, 0);
const Vec _shinL = (0.010, -0.355, 0);
const _ankleY = 0.105;
const _toe = 0.15;

/// Metres of hips lift per unit of a key's 'lift' (Juno's hips height
/// over the moves' reference height).
const _liftScale = 0.865 / 0.95;

/// How far (degrees) a lifted foot points its toes down at most, and how
/// high (metres) it is when it does.
const _footDrop = 38.0;
const _footFull = 0.11;

void _pointFeet(
  Map<String, List<Quat>> q,
  List<PoseAngles> poses,
  List<(bool, bool)> plants,
) {
  final n = poses.length;
  for (final s in ['L', 'R']) {
    final k = s == 'L' ? 1.0 : -1.0;
    final hip = q['hips'], ul = q['upperLeg$s'], ll = q['lowerLeg$s'];
    final ft = q['foot$s'];
    if (hip == null || ul == null || ll == null || ft == null) continue;
    final add = <double>[];
    final room = <double>[];
    for (var i = 0; i < n; i++) {
      final lift = poses[i]['lift']!.$1 * _liftScale;
      final h0 = hip[i];
      final h1 = qMul(h0, ul[i]);
      final h2 = qMul(h1, ll[i]);
      final h3 = qMul(h2, ft[i]);
      var p = (0.0, 0.865 + lift, 0.0);
      p = _add(p, qRot(h0, (_hipL.$1 * k, _hipL.$2, 0)));
      p = _add(p, qRot(h1, (_thighL.$1 * k, _thighL.$2, 0)));
      p = _add(p, qRot(h2, (_shinL.$1 * k, _shinL.$2, 0)));
      final height = p.$2 - _ankleY;
      final planted = s == 'L' ? plants[i].$1 : plants[i].$2;
      final fwd = qRot(h3, (0, 0, 1));
      final pitch = math.asin((-fwd.$2).clamp(-1.0, 1.0));
      // How far the toes can go down before the tip touches the floor
      // (the sole is the ankle's height under it).
      final tip = _add(p, qRot(h3, (0, -_ankleY, _toe)));
      final toeRoom = (tip.$2 - 0.01) / _toe;
      final maxAdd = planted || toeRoom <= 0
          ? 0.0
          : math.asin(toeRoom.clamp(0.0, 1.0)) * 0.9;
      final x = (height / _footFull).clamp(0.0, 1.0);
      final want = _footDrop * _d2r * x * x * (3 - 2 * x);
      add.add(planted ? 0 : math.max(0, want - pitch));
      room.add(maxAdd);
    }
    final eased = _circ(add, 2);
    for (var i = 0; i < n; i++) {
      final a = math.min(eased[i], room[i]);
      if (a <= 1e-4) continue;
      ft[i] = qMul(ft[i], qAxis((1, 0, 0), a));
    }
  }
}

// -------------------------------------------------------- finer keys

/// Twice the keys round a loop of [poses]: the old ones, and between each
/// two a key on a Catmull-Rom curve through the four around it.
List<PoseAngles> doubleKeys(List<PoseAngles> poses) {
  final n = poses.length;
  final out = <PoseAngles>[];
  for (var i = 0; i < n; i++) {
    final a = poses[(i + n - 1) % n], b = poses[i];
    final c = poses[(i + 1) % n], d = poses[(i + 2) % n];
    out.add(b);
    out.add({
      for (final e in b.entries)
        e.key: e.key == 'lift' || e.key == 'slide'
            ? (
                _mid(a[e.key]!.$1, e.value.$1, c[e.key]!.$1, d[e.key]!.$1),
                _mid(a[e.key]!.$2, e.value.$2, c[e.key]!.$2, d[e.key]!.$2),
                0.0,
              )
            : _midTurn(a[e.key]!, e.value, c[e.key]!, d[e.key]!),
    });
  }
  return out;
}

double _mid(double a, double b, double c, double d) =>
    (-a + 9 * b + 9 * c - d) / 16;

Euler _midTurn(Euler a, Euler b, Euler c, Euler d) {
  final qb = quatOfEuler(b);
  final inv = qConj(qb);
  final va = qLog(qMul(inv, quatOfEuler(a)));
  final vc = qLog(qMul(inv, quatOfEuler(c)));
  final vd = qLog(qMul(inv, quatOfEuler(d)));
  final v = _sc(_add(_add(_sc(va, -1), _sc(vc, 9)), _sc(vd, -1)), 1 / 16);
  return eulerOfQuat(qMul(qb, qExp(v)));
}

// ------------------------------------------------------------ spacing

/// [poses] with the turns of [room] added: per key, joints turned in their
/// parent's frame (degrees, as an axis times an angle), written by
/// tool/dance_spacing_test.dart as lines of "key joint x y z".
List<PoseAngles> applySpacing(List<PoseAngles> poses, String room) {
  final out = [for (final p in poses) Map.of(p)];
  for (final line in room.split(RegExp('[;\n]'))) {
    final f = line.trim().split(' ');
    if (f.length != 5) continue;
    final i = int.parse(f[0]);
    if (i >= out.length) continue;
    final j = f[1];
    final e = out[i][j];
    if (e == null) continue;
    final v = (
      double.parse(f[2]) * _d2r,
      double.parse(f[3]) * _d2r,
      double.parse(f[4]) * _d2r,
    );
    out[i][j] = eulerOfQuat(qMul(qExp(v), quatOfEuler(e)));
  }
  return out;
}
