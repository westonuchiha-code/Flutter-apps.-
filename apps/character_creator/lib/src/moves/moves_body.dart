// Copied unchanged from apps/puppet_stage/lib/src/moves_body.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// Moves written from where the weight is. A move posed joint by joint has
// legs that only bend: the feet slide and float, nothing carries the body.
// Here a move is scored as tracks of
//
//  * the pelvis: where it is (px to the figure's left, py up, pz forward,
//    metres from standing) and how it is turned (pp pitch, pyaw, pr roll,
//    degrees, as the 'hips' key);
//  * each foot: where its ankle is from where it stands (lx ly lz / rx ry
//    rz), its pitch (lp / rp, toes down positive: a foot on the floor
//    rolls up over its toe tip or back over its heel by itself) and how far
//    the toes turn out (lyaw / ryaw);
//  * the knees: turned out by lk / rk degrees; kf = 1 lowers the pelvis
//    until the knees rest on the floor (kneeling);
//  * the upper body's joints, as usual.
//
// Every track has its own key times, so the parts of the body can lead and
// follow each other. The leg angles come from those (two bone IK): a foot
// that is not told to move stays exactly where it stands, however the hips
// travel. [humanMove] then adds the follow-through of the spine and arms.
//
// The lengths are the base figure's, as in moves_gait.dart.
import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'moves.dart';
import 'moves_human.dart';

const _thigh = 0.365, _shin = 0.355;
const _hipsY = 0.865, _hipDrop = 0.04, _hipX = 0.076;
const _ankleY = 0.105, _tip = 0.22, _heel = 0.07, _kneeY = 0.055;
const _size = 0.865 / 0.95;
const _rad = math.pi / 180;

typedef _J = (double, double, double, double);

class _Score {
  const _Score({this.s = const {}, this.j = const {}});

  /// Tracks of one number: time, value, time, value...
  final Map<String, List<double>> s;

  /// Joint tracks: (time, x, y, z).
  final Map<String, List<_J>> j;
}

Matrix4 _turn(double x, double y, double z) => Matrix4.rotationY(y * _rad)
  ..rotateX(x * _rad)
  ..rotateZ(z * _rad);

/// The angles (x, y, z) that [euler] turns into [m]; x runs all the way
/// round (a thigh lifted past level stays one smooth number).
(double, double, double) _angles(Matrix4 m) {
  final r02 = m.entry(0, 2), r22 = m.entry(2, 2);
  final y = r22.abs() < 1e-9 && r02.abs() < 1e-9 ? 0.0 : math.atan(r02 / r22);
  final n = Matrix4.rotationY(-y) * m as Matrix4;
  final z = math.atan2(-n.entry(0, 1), n.entry(0, 0));
  final x = math.atan2(-n.entry(1, 2), n.entry(2, 2));
  return (x / _rad, y / _rad, z / _rad);
}

class _Foot {
  _Foot(this.at, this.pitch, this.yaw, this.kneeOut);
  final Vector3 at;
  final double pitch, yaw, kneeOut;
}

/// One leg: its three joints' angles, and where the knee ends up.
({
  (double, double, double) upper,
  double knee,
  (double, double, double) foot,
  double kneeY,
})
_solve(Matrix4 pelvis, Vector3 hips, double side, _Foot f) {
  final hip = hips + pelvis.transformed3(Vector3(side * _hipX, -_hipDrop, 0));
  final back = Matrix4.inverted(pelvis);
  final v = back.transformed3(f.at - hip);
  const reach = _thigh + _shin - 0.003;
  final d = v.length.clamp(0.08, reach);
  final u = v.normalized();
  final k = (f.kneeOut + f.yaw) * _rad;
  var hint = Vector3(side * math.sin(k), 0, math.cos(k));
  var n = hint - u * hint.dot(u);
  if (n.length < 1e-4) {
    hint = Vector3(0, 1, 0);
    n = hint - u * hint.dot(u);
  }
  n.normalize();
  final inside = math.acos(
    ((_thigh * _thigh + d * d - _shin * _shin) / (2 * _thigh * d)).clamp(
      -1.0,
      1.0,
    ),
  );
  final t = u * math.cos(inside) + n * math.sin(inside);
  final x = n.cross(u)..normalize();
  final yAxis = -t;
  final z = x.cross(yAxis);
  final r = Matrix4(
    x.x,
    x.y,
    x.z,
    0, //
    yAxis.x,
    yAxis.y,
    yAxis.z,
    0,
    z.x,
    z.y,
    z.z,
    0,
    0,
    0,
    0,
    1,
  );
  final bend =
      math.pi -
      math.acos(
        ((_thigh * _thigh + _shin * _shin - d * d) / (2 * _thigh * _shin))
            .clamp(-1.0, 1.0),
      );
  final shin = pelvis * r * Matrix4.rotationX(bend) as Matrix4;
  final want = Matrix4.rotationY(side * f.yaw * _rad)..rotateX(f.pitch * _rad);
  final knee = hip + pelvis.transformed3(t * _thigh);
  return (
    upper: _angles(r),
    knee: bend / _rad,
    foot: _angles(Matrix4.inverted(shin) * want as Matrix4),
    kneeY: knee.y,
  );
}

/// The move [m] played from its score, if it has one.
Move bodyMove(Move m) {
  final score = _scores[m.id];
  if (score == null) return m;
  final d = m.duration;
  EaseCurve curve(List<double> t, List<double> v) {
    if (m.loop && t.length > 1) {
      // A loop's track goes round: the keys of the round before and of
      // the round after stand either side, so the curve runs through the
      // seam as it runs through any other moment.
      final n = t.length;
      final last = t.last >= d ? n - 2 : n - 1;
      t = [t[last - 1 < 0 ? last : last - 1] - d, t[last] - d, ...t];
      v = [v[last - 1 < 0 ? last : last - 1], v[last], ...v];
      if (t[0] >= t[1]) {
        t.removeAt(0);
        v.removeAt(0);
      }
      final lead = t.length - n;
      final first = t[lead] <= 0 && t.last >= d ? lead + 1 : lead;
      t.addAll([t[first] + d, t[first + 1] + d]);
      v.addAll([v[first], v[first + 1]]);
      return EaseCurve(t, v, wrap: false);
    }
    return EaseCurve(t, v, wrap: false);
  }

  final s = {
    for (final e in score.s.entries)
      e.key: curve(
        [for (var i = 0; i < e.value.length; i += 2) e.value[i]],
        [for (var i = 1; i < e.value.length; i += 2) e.value[i]],
      ),
  };
  final j = {
    for (final e in score.j.entries)
      e.key: [
        for (var axis = 0; axis < 3; axis++)
          curve(
            [for (final k in e.value) k.$1],
            [
              for (final k in e.value)
                axis == 0
                    ? k.$2
                    : axis == 1
                    ? k.$3
                    : k.$4,
            ],
          ),
      ],
  };
  final n = (d * 60).ceil();
  final keys = <(double, Pose)>[];
  for (var i = 0; i <= n; i++) {
    final t = i == n ? d : d * i / n;
    final at = m.loop && i == n ? 0.0 : t;
    double c(String name, [double other = 0]) => s[name]?.at(at) ?? other;
    final pelvis = _turn(c('pp'), c('pyaw'), c('pr'));
    _Foot foot(String p, double side) {
      final pitch = c('${p}p'), yaw = c('${p}yaw');
      // On the floor a pitched foot rolls over its toe tip, or its heel.
      final a = pitch * _rad;
      final (up, along) = pitch >= 0
          ? (
              _ankleY * math.cos(a) + _tip * math.sin(a) - _ankleY,
              _ankleY * math.sin(a) - _tip * math.cos(a) + _tip,
            )
          : (
              _ankleY * math.cos(a) - _heel * math.sin(a) - _ankleY,
              _ankleY * math.sin(a) + _heel * math.cos(a) - _heel,
            );
      final w = side * yaw * _rad;
      return _Foot(
        Vector3(
          side * _hipX + c('${p}x') + along * math.sin(w),
          _ankleY + c('${p}y') + up,
          c('${p}z') + along * math.cos(w),
        ),
        pitch,
        yaw,
        c('${p}k'),
      );
    }

    final left = foot('l', 1), right = foot('r', -1);
    var py = c('py');
    final kneel = c('kf');
    if (kneel > 0) {
      // The pelvis height that rests the lower knee on the floor.
      double knees(double y) {
        final hips = Vector3(c('px'), _hipsY + y, c('pz'));
        return math.min(
          _solve(pelvis, hips, 1, left).kneeY,
          _solve(pelvis, hips, -1, right).kneeY,
        );
      }

      // (the first height on the way down where they touch)
      var hi = py, lo = py;
      if (knees(hi) > _kneeY) {
        while (lo > -0.86 && knees(lo) > _kneeY) {
          hi = lo;
          lo -= 0.02;
        }
        for (var k = 0; k < 24; k++) {
          final mid = (lo + hi) / 2;
          if (knees(mid) > _kneeY) {
            hi = mid;
          } else {
            lo = mid;
          }
        }
      }
      py += (hi - py) * kneel;
    }
    final hips = Vector3(c('px'), _hipsY + py, c('pz'));
    final l = _solve(pelvis, hips, 1, left),
        r = _solve(pelvis, hips, -1, right);
    keys.add((
      t,
      {
        'lift': (py / _size, 0, 0),
        'slide': (hips.x / _size, hips.z / _size, 0),
        'hips': (c('pp'), c('pyaw'), c('pr')),
        'upperLegL': l.upper,
        'lowerLegL': (l.knee, 0, 0),
        'footL': l.foot,
        'upperLegR': r.upper,
        'lowerLegR': (r.knee, 0, 0),
        'footR': r.foot,
        for (final e in j.entries)
          e.key: (e.value[0].at(at), e.value[1].at(at), e.value[2].at(at)),
      },
    ));
  }
  return Move(m.id, m.label, d, keys, loop: m.loop, rig: m.rig);
}

const _scores = <String, _Score>{
  // Sitting down on a seat: the hips reach back and down while the body
  // leans forward over the feet to stay in balance, the seat takes the
  // weight, and the body rocks back upright and settles, hands on the
  // thighs.
  'sit': _Score(
    s: {
      'pz': [0, 0, 0.14, 0.012, 0.68, -0.3, 1.0, -0.3],
      'py': [0, 0, 0.14, -0.02, 0.66, -0.422, 0.8, -0.408, 1.0, -0.41],
      'pp': [0, 0, 0.42, 24, 0.66, 15, 0.86, -7, 1.0, -4],
      'lk': [0, 0, 0.6, 5],
      'rk': [0, 0, 0.6, 5],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.4, 15, 0, 0),
        (0.68, 10, 0, 0),
        (0.88, 0, 0, 0),
        (1.0, 4, 0, 0),
      ],
      'chest': [(0, 0, 0, 0), (0.44, 7, 0, 0), (0.9, 1, 0, 0), (1.0, 4, 0, 0)],
      'neck': [(0, 0, 0, 0), (0.42, -8, 0, 0), (0.9, 0, 0, 0)],
      'head': [
        (0, 0, 0, 0),
        (0.25, 6, 0, 0),
        (0.5, -12, 0, 0),
        (0.78, -3, 0, 0),
        (0.92, 5, 0, 0),
        (1.0, 0, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.16, 6, 0, 8),
        (0.5, -30, 0, 12),
        (0.8, -30, 0, 8),
        (1.0, -27, 0, 5),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.16, 6, 0, -8),
        (0.5, -30, 0, -12),
        (0.8, -30, 0, -8),
        (1.0, -27, 0, -5),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (0.5, -28, 0, 0),
        (0.82, -34, 0, 0),
        (1.0, -46, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (0.5, -28, 0, 0),
        (0.82, -34, 0, 0),
        (1.0, -46, 0, 0),
      ],
    },
  ),
  // Kneeling down (seiza): a squat onto the toes, the knees go forward to
  // the floor, the toes turn under and back, and the body sits back on its
  // heels.
  'kneel': _Score(
    s: {
      'pz': [0, 0, 0.12, -0.01, 0.6, 0.3, 0.86, 0.335, 1.08, 0.272, 1.2, 0.285],
      'py': [0, 0, 0.12, -0.025, 0.6, -0.5],
      'kf': [0.4, 0, 0.6, 1],
      'pp': [0, 0, 0.36, 15, 0.62, 10, 0.9, 5, 1.1, -3, 1.2, 0],
      'lp': [0, 0, 0.14, 0, 0.6, 68, 0.72, 75, 0.9, 150, 1.0, 165],
      'rp': [0, 0, 0.14, 0, 0.6, 68, 0.72, 75, 0.9, 150, 1.0, 165],
      'ly': [0.7, 0, 0.82, 0.075, 0.9, 0.115, 1.0, 0.135],
      'ry': [0.7, 0, 0.82, 0.075, 0.9, 0.115, 1.0, 0.135],
      'lz': [0.72, 0, 0.95, -0.21],
      'rz': [0.72, 0, 0.95, -0.21],
      'lk': [0, 0, 0.6, 7],
      'rk': [0, 0, 0.6, 7],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.36, 12, 0, 0),
        (0.62, 8, 0, 0),
        (0.9, 3, 0, 0),
        (1.1, -2, 0, 0),
        (1.2, 0, 0, 0),
      ],
      'chest': [(0, 0, 0, 0), (0.4, 5, 0, 0), (1.0, 0, 0, 0)],
      'head': [
        (0, 0, 0, 0),
        (0.3, 8, 0, 0),
        (0.62, -6, 0, 0),
        (0.95, 2, 0, 0),
        (1.2, 10, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.14, 8, 0, 9),
        (0.55, -32, 0, 16),
        (0.9, -24, 0, 10),
        (1.2, -22, 0, 5),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.14, 8, 0, -9),
        (0.55, -32, 0, -16),
        (0.9, -24, 0, -10),
        (1.2, -22, 0, -5),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (0.55, -30, 0, 0),
        (0.95, -30, 0, 0),
        (1.2, -42, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (0.55, -30, 0, 0),
        (0.95, -30, 0, 0),
        (1.2, -42, 0, 0),
      ],
    },
  ),
  // Leaning back to the beat (two beats): hips pushed forward over bent
  // knees, the body hung back from them, dropping into each beat with the
  // weight on one foot, then the other.
  'lean': _Score(
    s: {
      'lx': [0, 0.03],
      'rx': [0, -0.03],
      'lyaw': [0, 9],
      'ryaw': [0, 9],
      'pz': [0, 0.05, 0.4, 0.066, 0.7, 0.05, 1.1, 0.066],
      'py': [0, -0.078, 0.42, -0.036, 0.7, -0.078, 1.12, -0.036],
      'px': [0, -0.03, 0.7, 0.03],
      'pp': [0, -7, 0.4, -4, 0.7, -7, 1.1, -4],
      'pr': [0.1, -2.5, 0.8, 2.5],
      'pyaw': [0.05, -4, 0.75, 4],
    },
    j: {
      'spine': [
        (0, -11, 3, 2),
        (0.42, -16, 0, 0),
        (0.7, -11, -3, -2),
        (1.12, -16, 0, 0),
      ],
      'chest': [
        (0.08, -5, 3, 1),
        (0.5, -8, 0, 0),
        (0.78, -5, -3, -1),
        (1.2, -8, 0, 0),
      ],
      'neck': [(0, 4, 0, 0), (0.45, 0, 0, 0), (0.7, 4, 0, 0), (1.15, 0, 0, 0)],
      'head': [
        (0.06, 10, -2, 0),
        (0.48, -5, 0, 0),
        (0.76, 10, 2, 0),
        (1.18, -5, 0, 0),
      ],
      'upperArmL': [
        (0.1, 24, 0, 20),
        (0.5, 15, 0, 24),
        (0.8, 20, 0, 20),
        (1.2, 26, 0, 22),
      ],
      'upperArmR': [
        (0.1, 20, 0, -20),
        (0.5, 26, 0, -22),
        (0.8, 24, 0, -20),
        (1.2, 15, 0, -24),
      ],
      'lowerArmL': [
        (0.16, -24, 0, 0),
        (0.56, -12, 0, 0),
        (0.86, -20, 0, 0),
        (1.26, -14, 0, 0),
      ],
      'lowerArmR': [
        (0.16, -20, 0, 0),
        (0.56, -14, 0, 0),
        (0.86, -24, 0, 0),
        (1.26, -12, 0, 0),
      ],
    },
  ),
  // Falling over backwards: the knees give, the seat drops to the floor,
  // the back rolls down after it with the chin tucked, then the head, the
  // arms and the legs flop out and settle.
  'lie': _Score(
    s: {
      'pz': [0, 0, 0.16, -0.03, 0.6, -0.36, 1.0, -0.38, 1.4, -0.38],
      'py': [
        0,
        0,
        0.16,
        -0.06,
        0.58,
        -0.735,
        0.66,
        -0.725,
        0.9,
        -0.745,
        1.4,
        -0.745,
      ],
      'pp': [0, 0, 0.16, -9, 0.6, -36, 0.98, -93, 1.12, -89, 1.4, -90],
      'lz': [0.56, 0, 1.06, 0.5, 1.3, 0.52],
      'rz': [0.52, 0, 1.0, 0.4, 1.22, 0.43],
      'ly': [0.56, 0, 0.8, 0.035, 1.06, 0],
      'ry': [0.52, 0, 0.76, 0.03, 1.0, 0],
      'lp': [0.4, 0, 0.72, -22, 1.06, -64, 1.2, -52, 1.4, -56],
      'rp': [0.4, 0, 0.7, -22, 1.0, -62, 1.16, -48, 1.4, -52],
      'lyaw': [0.6, 0, 1.2, 24],
      'ryaw': [0.6, 0, 1.15, 36],
      'lx': [0.56, 0, 1.1, 0.07],
      'rx': [0.52, 0, 1.05, -0.09],
      'lk': [0.5, 0, 1.1, 10],
      'rk': [0.5, 0, 1.1, 30],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.18, 8, 0, 0),
        (0.6, 24, 0, 0),
        (1.0, 4, 0, 0),
        (1.15, 0, 0, 0),
      ],
      'chest': [(0, 0, 0, 0), (0.6, 12, 0, 0), (1.04, 0, 0, 0)],
      'neck': [(0, 0, 0, 0), (0.6, 12, 0, 0), (1.05, 6, 0, 0), (1.2, 0, 0, 0)],
      'head': [
        (0, 0, 0, 0),
        (0.14, -8, 0, 0),
        (0.6, 22, 0, 0),
        (1.02, 18, 0, 0),
        (1.12, -3, 4, 0),
        (1.24, 8, 6, 0),
        (1.4, 5, 6, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.2, -50, 0, 30),
        (0.6, -62, 0, 40),
        (0.95, -20, 0, 66),
        (1.1, 0, 0, 84),
        (1.22, 0, 0, 66),
        (1.4, 0, 0, 70),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.22, -44, 0, -34),
        (0.6, -56, 0, -44),
        (0.98, -16, 0, -70),
        (1.14, 0, 0, -86),
        (1.26, 0, 0, -68),
        (1.4, 0, 0, -72),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (0.3, -35, 0, 0),
        (0.7, -45, 0, 0),
        (1.1, -8, 0, 0),
        (1.25, -12, 0, 0),
        (1.4, -6, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (0.32, -30, 0, 0),
        (0.72, -40, 0, 0),
        (1.14, -6, 0, 0),
        (1.28, -14, 0, 0),
        (1.4, -8, 0, 0),
      ],
    },
  ),
  // B-boy stance (four beats): arms crossed, one foot forward and turned
  // out, the weight sat back on the other hip, a small bounce on the beat
  // and a slow look to the side.
  'stance': _Score(
    s: {
      'lx': [0, 0.05],
      'rx': [0, -0.05],
      'lz': [0, 0.07],
      'rz': [0, -0.04],
      'lyaw': [0, 24],
      'ryaw': [0, 12],
      'px': [0, -0.04, 1.4, -0.05],
      'pz': [0, -0.012],
      'py': [
        0,
        -0.04,
        0.4,
        -0.03,
        0.7,
        -0.04,
        1.1,
        -0.03,
        1.4,
        -0.04,
        1.8,
        -0.03,
        2.1,
        -0.04,
        2.5,
        -0.03,
      ],
      'pyaw': [0, -9, 1.4, -6],
      'pr': [0, -3.5, 1.4, -4.5],
      'pp': [0, -3],
    },
    j: {
      'spine': [(0, -4, 4, 3.5), (1.4, -5, 2, 4)],
      'chest': [(0, -2, 5, 1), (1.5, -4, 3, 1)],
      'neck': [(0, 0, 0, -2)],
      'head': [
        (0, -8, -6, -3),
        (0.42, -5, -6, -3),
        (0.7, -8, -4, -3),
        (1.5, -4, 10, 2),
        (2.2, -6, 6, 0),
        (2.5, -5, -4, -2),
      ],
      'upperArmL': [(0, -40, 0, -28), (1.4, -42, 0, -28)],
      'lowerArmL': [(0, -100, 0, -35)],
      'upperArmR': [(0, -45, 0, 28), (1.4, -47, 0, 28)],
      'lowerArmR': [(0, -100, 0, 35)],
    },
  ),
  // A kick: the weight goes onto the standing leg, the other swings back,
  // whips through low and up to waist height as the hips drive forward and
  // the body leans back, the arms going the other way; it folds, comes
  // down, and the standing knee takes the weight coming back.
  'kick': _Score(
    s: {
      'px': [0, 0, 0.16, 0.055, 0.7, 0.06, 0.86, 0.03, 1.0, 0],
      'py': [
        0,
        0,
        0.14,
        -0.02,
        0.3,
        -0.04,
        0.45,
        0.012,
        0.62,
        -0.01,
        0.86,
        -0.028,
        1.0,
        0,
      ],
      'pz': [0, 0, 0.3, -0.03, 0.45, 0.06, 0.7, 0, 1.0, 0],
      'pp': [0, 0, 0.3, 6, 0.45, -14, 0.66, -2, 1.0, 0],
      'pyaw': [0, 0, 0.3, -10, 0.45, 16, 0.7, 4, 1.0, 0],
      'pr': [0.14, 0, 0.3, -3, 0.45, -8, 0.7, -2, 0.9, 0],
      'rz': [
        0.12,
        0,
        0.3,
        -0.3,
        0.375,
        0.12,
        0.45,
        0.85,
        0.57,
        0.5,
        0.82,
        0.02,
        0.9,
        0,
      ],
      'ry': [
        0.12,
        0,
        0.3,
        0.26,
        0.375,
        0.1,
        0.45,
        0.66,
        0.57,
        0.42,
        0.82,
        0.008,
        0.87,
        0,
      ],
      'rp': [
        0.1,
        0,
        0.3,
        55,
        0.375,
        20,
        0.45,
        -45,
        0.6,
        -10,
        0.78,
        10,
        0.87,
        0,
      ],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.3, 8, 6, 0),
        (0.45, -10, -12, 3),
        (0.7, 2, -2, 0),
        (1.0, 0, 0, 0),
      ],
      'chest': [
        (0, 0, 0, 0),
        (0.32, 2, 4, 0),
        (0.47, -4, -8, 0),
        (0.75, 0, 0, 0),
      ],
      'head': [
        (0, 0, 0, 0),
        (0.3, -4, 2, 0),
        (0.46, 9, -4, 0),
        (0.72, 0, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.3, 22, 0, 14),
        (0.45, -48, 0, 18),
        (0.7, -10, 0, 14),
        (1.0, 0, 0, 6),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.3, -26, 0, -16),
        (0.45, 34, 0, -42),
        (0.7, 10, 0, -20),
        (1.0, 0, 0, -6),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (0.3, -25, 0, 0),
        (0.46, -40, 0, 0),
        (1.0, 0, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (0.3, -35, 0, 0),
        (0.46, -15, 0, 0),
        (1.0, 0, 0, 0),
      ],
    },
  ),
  // A hop: down into a crouch with the arms back, a push through the
  // toes as the arms throw up, a flight on the curve a body really
  // follows, toes first onto the floor, the knees soaking it up, and up.
  'jump': _Score(
    s: {
      'py': [
        0,
        0,
        0.24,
        -0.19,
        0.34,
        0.12,
        0.43,
        0.248,
        0.53,
        0.297,
        0.63,
        0.248,
        0.72,
        0.12,
        0.87,
        -0.15,
        1.03,
        0.006,
        1.1,
        0,
      ],
      'pz': [0, 0, 0.24, -0.03, 0.34, 0.01, 0.72, 0.01, 0.87, -0.025, 1.1, 0],
      'pp': [0, 0, 0.24, 14, 0.36, -3, 0.6, 2, 0.87, 12, 1.05, -1, 1.1, 0],
      'lp': [0.22, 0, 0.34, 50, 0.5, 32, 0.66, 34, 0.72, 26, 0.79, 0],
      'rp': [0.22, 0, 0.34, 50, 0.5, 32, 0.66, 34, 0.72, 26, 0.79, 0],
      'ly': [0.34, 0, 0.43, 0.13, 0.53, 0.27, 0.63, 0.14, 0.72, 0],
      'ry': [0.34, 0, 0.43, 0.13, 0.53, 0.27, 0.63, 0.14, 0.72, 0],
      'lk': [0, 0, 0.24, 7, 0.36, 0, 0.72, 0, 0.87, 8, 1.1, 0],
      'rk': [0, 0, 0.24, 7, 0.36, 0, 0.72, 0, 0.87, 8, 1.1, 0],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.24, 22, 0, 0),
        (0.36, -7, 0, 0),
        (0.55, 2, 0, 0),
        (0.86, 17, 0, 0),
        (1.04, -2, 0, 0),
        (1.1, 0, 0, 0),
      ],
      'chest': [
        (0, 0, 0, 0),
        (0.25, 6, 0, 0),
        (0.38, -5, 0, 0),
        (0.6, 0, 0, 0),
        (0.88, 6, 0, 0),
        (1.08, 0, 0, 0),
      ],
      'head': [
        (0, 0, 0, 0),
        (0.24, -14, 0, 0),
        (0.4, -8, 0, 0),
        (0.62, 8, 0, 0),
        (0.88, 4, 0, 0),
        (1.1, 0, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.24, 48, 0, 12),
        (0.38, -110, 0, 14),
        (0.5, -158, 0, 16),
        (0.66, -100, 0, 24),
        (0.86, -34, 0, 26),
        (1.1, 0, 0, 6),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.24, 48, 0, -12),
        (0.38, -110, 0, -14),
        (0.5, -158, 0, -16),
        (0.66, -100, 0, -24),
        (0.86, -34, 0, -26),
        (1.1, 0, 0, -6),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (0.24, -22, 0, 0),
        (0.4, -30, 0, 0),
        (0.52, -8, 0, 0),
        (0.86, -40, 0, 0),
        (1.1, 0, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (0.24, -22, 0, 0),
        (0.4, -30, 0, 0),
        (0.52, -8, 0, 0),
        (0.86, -40, 0, 0),
        (1.1, 0, 0, 0),
      ],
    },
  ),
  // Stomping (two beats, a foot down on each): the knee comes up with the
  // hip, the weight all on the other leg, the foot is driven down flat and
  // the body drops onto it, fists pumping down a moment after.
  'stomp': _Score(
    s: {
      'px': [
        0,
        -0.055,
        0.26,
        -0.045,
        0.5,
        0.05,
        0.7,
        0.055,
        0.96,
        0.045,
        1.2,
        -0.05,
      ],
      'py': [
        0,
        -0.008,
        0.3,
        -0.03,
        0.39,
        -0.062,
        0.7,
        -0.008,
        1.0,
        -0.03,
        1.09,
        -0.062,
      ],
      'pr': [0, 5, 0.34, 0, 0.7, -5, 1.04, 0],
      'pp': [0, 2, 0.35, 8, 0.7, 2, 1.05, 8],
      'ly': [0, 0.2, 0.2, 0.12, 0.3, 0, 1.08, 0, 1.25, 0.13],
      'lz': [0, 0.24, 0.3, 0, 1.08, 0],
      'lp': [0, 18, 0.27, -4, 0.31, 0, 1.08, 0, 1.2, 25],
      'ry': [0, 0, 0.38, 0, 0.55, 0.13, 0.7, 0.2, 0.9, 0.12, 1.0, 0],
      'rz': [0, 0, 0.38, 0, 0.7, 0.24, 1.0, 0],
      'rp': [0, 0, 0.38, 0, 0.5, 25, 0.7, 18, 0.97, -4, 1.01, 0],
      'lk': [0, 8],
      'rk': [0, 8],
    },
    j: {
      'spine': [
        (0, 6, 0, 3),
        (0.36, 14, 0, 0),
        (0.7, 6, 0, -3),
        (1.06, 14, 0, 0),
      ],
      'chest': [
        (0.04, 0, 0, 2),
        (0.4, 4, 0, 0),
        (0.74, 0, 0, -2),
        (1.1, 4, 0, 0),
      ],
      'head': [
        (0, -4, 0, 0),
        (0.37, 14, 0, 0),
        (0.7, -4, 0, 0),
        (1.07, 14, 0, 0),
      ],
      'upperArmL': [
        (0, -36, 0, 24),
        (0.33, 4, 0, 28),
        (0.7, -36, 0, 24),
        (1.03, 4, 0, 28),
      ],
      'upperArmR': [
        (0, -36, 0, -24),
        (0.33, 4, 0, -28),
        (0.7, -36, 0, -24),
        (1.03, 4, 0, -28),
      ],
      'lowerArmL': [
        (0.02, -78, 0, 0),
        (0.35, -30, 0, 0),
        (0.72, -78, 0, 0),
        (1.05, -30, 0, 0),
      ],
      'lowerArmR': [
        (0.02, -78, 0, 0),
        (0.35, -30, 0, 0),
        (0.72, -78, 0, 0),
        (1.05, -30, 0, 0),
      ],
    },
  ),
  // Swaying (four beats): the weight rolls onto one leg, that hip rides
  // up and out, the other knee lets go and its heel comes off the floor;
  // the body curves back over the hips, the arms trail.
  'sway': _Score(
    s: {
      'lx': [0, 0.04],
      'rx': [0, -0.04],
      'lyaw': [0, 8],
      'ryaw': [0, 8],
      'px': [0, -0.062, 1.4, 0.062],
      'py': [0, -0.012, 0.7, -0.032, 1.4, -0.012, 2.1, -0.032],
      'pr': [0.06, -5, 1.46, 5],
      'pyaw': [0.1, 3, 1.5, -3],
      'lp': [0, 17, 0.5, 0, 2.3, 0],
      'rp': [0, 0, 0.9, 0, 1.4, 17, 1.9, 0],
    },
    j: {
      'spine': [(0.08, 0, -4, 7), (1.48, 0, 4, -7)],
      'chest': [(0.2, 0, -3, 3), (1.6, 0, 3, -3)],
      'neck': [(0.3, 0, 0, -3), (1.7, 0, 0, 3)],
      'head': [(0.36, 2, 3, -5), (1.76, 2, -3, 5)],
      'upperArmL': [(0.22, 11, 0, 13), (1.62, -11, 0, 8)],
      'upperArmR': [(0.22, -11, 0, -8), (1.62, 11, 0, -13)],
      'lowerArmL': [(0.36, -12, 0, 0), (1.76, -24, 0, 0)],
      'lowerArmR': [(0.36, -24, 0, 0), (1.76, -12, 0, 0)],
    },
  ),
  // Two-step (two beats): a step out to the side, the weight follows and
  // sinks onto it, the other foot closes with a tap of the toe; then back.
  'twoStep': _Score(
    s: {
      'px': [
        0,
        -0.125,
        0.2,
        -0.1,
        0.6,
        0.115,
        0.7,
        0.125,
        0.9,
        0.1,
        1.3,
        -0.115,
      ],
      'py': [
        0,
        -0.022,
        0.18,
        -0.016,
        0.42,
        -0.058,
        0.7,
        -0.022,
        0.88,
        -0.016,
        1.12,
        -0.058,
      ],
      'pyaw': [0.3, 8, 1.0, -8],
      'pr': [0, -3, 0.7, 3],
      'lx': [0, -0.11, 0.06, -0.11, 0.32, 0.13, 1.08, 0.13, 1.36, -0.11],
      'ly': [0, 0, 0.06, 0, 0.18, 0.07, 0.32, 0, 1.08, 0, 1.22, 0.05, 1.36, 0],
      'lp': [0, 28, 0.18, 10, 0.3, -6, 0.36, 0, 1.04, 0, 1.14, 22, 1.3, 18],
      'rx': [0, -0.13, 0.38, -0.13, 0.66, 0.11, 0.76, 0.11, 1.02, -0.13],
      'ry': [0, 0, 0.38, 0, 0.52, 0.05, 0.66, 0, 0.76, 0, 0.88, 0.07, 1.02, 0],
      'rp': [
        0,
        0,
        0.34,
        0,
        0.44,
        22,
        0.6,
        18,
        0.7,
        28,
        0.88,
        10,
        1.0,
        -6,
        1.06,
        0,
      ],
      'lyaw': [0, 6],
      'ryaw': [0, 6],
    },
    j: {
      'spine': [
        (0.04, 2, 0, 6),
        (0.4, 6, 0, 0),
        (0.74, 2, 0, -6),
        (1.1, 6, 0, 0),
      ],
      'chest': [(0.1, 0, -4, 2), (0.8, 0, 4, -2)],
      'head': [
        (0.06, 6, 10, 0),
        (0.42, 12, 0, 0),
        (0.76, 6, -10, 0),
        (1.12, 12, 0, 0),
      ],
      'upperArmL': [
        (0.06, -20, 0, 20),
        (0.42, 2, 0, 15),
        (0.76, 25, 0, 15),
        (1.12, 2, 0, 15),
      ],
      'upperArmR': [
        (0.06, 25, 0, -15),
        (0.42, 2, 0, -15),
        (0.76, -20, 0, -20),
        (1.12, 2, 0, -15),
      ],
      'lowerArmL': [
        (0.12, -52, 0, 0),
        (0.48, -34, 0, 0),
        (0.82, -36, 0, 0),
        (1.18, -34, 0, 0),
      ],
      'lowerArmR': [
        (0.12, -36, 0, 0),
        (0.48, -34, 0, 0),
        (0.82, -52, 0, 0),
        (1.18, -34, 0, 0),
      ],
    },
  ),
  // Bouncing to the beat (one beat): the knees drop the body into the
  // beat and spring it back, the head nodding a moment behind, the arms
  // loose at the elbows.
  'bounce': _Score(
    s: {
      'lx': [0, 0.02],
      'rx': [0, -0.02],
      'lyaw': [0, 8],
      'ryaw': [0, 8],
      'py': [0, -0.062, 0.32, -0.006],
      'pz': [0, 0.012, 0.35, -0.006],
      'pp': [0, 4, 0.33, 0],
    },
    j: {
      'spine': [(0.02, 7, 0, 0), (0.35, -1, 0, 0)],
      'chest': [(0.06, 3, 0, 0), (0.4, -2, 0, 0)],
      'head': [(0.06, 13, 0, 0), (0.4, -5, 0, 0)],
      'upperArmL': [(0.08, -8, 0, 9), (0.42, 4, 0, 7)],
      'upperArmR': [(0.08, -8, 0, -9), (0.42, 4, 0, -7)],
      'lowerArmL': [(0.12, -30, 0, 0), (0.46, -14, 0, 0)],
      'lowerArmR': [(0.12, -30, 0, 0), (0.46, -14, 0, 0)],
    },
  ),
  // Dancing (four counts): the weight on one hip with the other toe
  // tapped out and that arm thrown high, up through the middle on the
  // toes with a twist, and over to the other side.
  'dance': _Score(
    s: {
      'px': [0, -0.075, 0.4, 0, 0.8, 0.075, 1.2, 0],
      'py': [0, -0.045, 0.4, 0.022, 0.8, -0.045, 1.2, 0.022],
      'pr': [0.04, -5, 0.84, 5],
      'pyaw': [0.4, -6, 1.2, 6],
      'lp': [0, 30, 0.25, 8, 0.4, 14, 0.6, 0, 1.0, 0, 1.2, 14, 1.45, 26],
      'lx': [0, 0.1, 0.36, 0, 1.24, 0],
      'ly': [0, 0, 0.18, 0.03, 0.36, 0, 1.24, 0, 1.42, 0.03],
      'rp': [
        0,
        0,
        0.2,
        0,
        0.4,
        14,
        0.65,
        26,
        0.8,
        30,
        1.05,
        8,
        1.2,
        14,
        1.4,
        0,
      ],
      'rx': [0, 0, 0.44, 0, 0.8, -0.1, 1.16, 0],
      'ry': [0, 0, 0.44, 0, 0.62, 0.03, 0.8, 0, 0.98, 0.03, 1.16, 0],
    },
    j: {
      'spine': [
        (0, 0, 0, 10),
        (0.4, 0, 15, 0),
        (0.8, 0, 0, -10),
        (1.2, 0, -15, 0),
      ],
      'chest': [
        (0.06, 0, 0, 3),
        (0.46, -3, 5, 0),
        (0.86, 0, 0, -3),
        (1.26, -3, -5, 0),
      ],
      'head': [
        (0.08, 4, 0, -8),
        (0.46, -4, 0, 0),
        (0.88, 4, 0, 8),
        (1.26, -4, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 140),
        (0.4, 0, 0, 60),
        (0.8, 0, 0, 40),
        (1.2, 0, 0, 60),
      ],
      'upperArmR': [
        (0, 0, 0, -40),
        (0.4, 0, 0, -60),
        (0.8, 0, 0, -140),
        (1.2, 0, 0, -60),
      ],
      'lowerArmL': [
        (0.05, -14, 0, 20),
        (0.45, -22, 0, 0),
        (0.85, -26, 0, 0),
        (1.25, -22, 0, 0),
      ],
      'lowerArmR': [
        (0.05, -26, 0, 0),
        (0.45, -22, 0, 0),
        (0.85, -14, 0, -20),
        (1.25, -22, 0, 0),
      ],
    },
  ),
  // Head banging (one beat): feet planted wide, the hips go back as the
  // body throws forward from them, the chest, neck and head each whipping
  // a moment after the one below; the arms hang and swing.
  'headbang': _Score(
    s: {
      'lx': [0, 0.06],
      'rx': [0, -0.06],
      'lyaw': [0, 14],
      'ryaw': [0, 14],
      'py': [0, -0.078, 0.25, -0.02],
      'pz': [0, -0.03, 0.25, 0.01],
      'pp': [0, 10, 0.25, -3],
      'lk': [0, 6],
      'rk': [0, 6],
    },
    j: {
      'spine': [(0, 22, 0, 0), (0.25, 2, 0, 0)],
      'chest': [(0.03, 13, 0, 0), (0.28, -3, 0, 0)],
      'neck': [(0.05, 14, 0, 0), (0.3, -8, 0, 0)],
      'head': [(0.07, 40, 0, 0), (0.32, -20, 0, 0)],
      'upperArmL': [(0.1, -30, 0, 8), (0.35, 6, 0, 7)],
      'upperArmR': [(0.1, -30, 0, -8), (0.35, 6, 0, -7)],
      'lowerArmL': [(0.12, -30, 0, 0), (0.38, -10, 0, 0)],
      'lowerArmR': [(0.12, -30, 0, 0), (0.38, -10, 0, 0)],
    },
  ),
  // Arm wave (two beats): a ripple from one hand through the shoulders
  // to the other, the weight leaning into the side it runs to, the knees
  // soft, the free heel coming up.
  'armWave': _Score(
    s: {
      'lx': [0, 0.03],
      'rx': [0, -0.03],
      'lyaw': [0, 8],
      'ryaw': [0, 8],
      'px': [0, 0.034, 0.7, -0.034],
      'py': [0, -0.026, 0.35, -0.008, 0.7, -0.026, 1.05, -0.008],
      'pr': [0.05, 3, 0.75, -3],
      'rp': [0, 11, 0.4, 0, 1.1, 0],
      'lp': [0, 0, 0.35, 0, 0.7, 11, 1.05, 0],
    },
    j: {
      'spine': [(0, 0, 0, 5), (0.7, 0, 0, -5)],
      'chest': [(0.2, 0, 3, 4), (0.9, 0, -3, -4)],
      'neck': [(0.28, 0, 0, -2), (0.98, 0, 0, 2)],
      'head': [(0.34, 0, 4, -4), (1.04, 0, -4, 4)],
      'upperArmL': [
        (0, 0, 0, 80),
        (0.35, 0, 0, 95),
        (0.7, 0, 0, 100),
        (1.05, 0, 0, 85),
      ],
      'lowerArmL': [
        (0, 0, 0, 40),
        (0.35, 0, 0, 0),
        (0.7, 0, 0, -20),
        (1.05, 0, 0, 20),
      ],
      'handL': [(0.2, 0, 0, 26), (0.9, 0, 0, -24)],
      'upperArmR': [
        (0, 0, 0, -100),
        (0.35, 0, 0, -85),
        (0.7, 0, 0, -80),
        (1.05, 0, 0, -95),
      ],
      'lowerArmR': [
        (0, 0, 0, -20),
        (0.35, 0, 0, 20),
        (0.7, 0, 0, -40),
        (1.05, 0, 0, 0),
      ],
      'handR': [(0.2, 0, 0, -8), (0.55, 0, 0, 24), (0.9, 0, 0, -26)],
    },
  ),
  // Rapping (two beats): one foot forward, the knees dropping into each
  // beat, the weight and the shoulders swinging side to side behind the
  // hand that chops the words out.
  'rap': _Score(
    s: {
      'lx': [0, 0.03],
      'rx': [0, -0.03],
      'rz': [0, 0.05],
      'lz': [0, -0.03],
      'lyaw': [0, 14],
      'ryaw': [0, 4],
      'py': [0, -0.056, 0.34, -0.012, 0.7, -0.056, 1.04, -0.012],
      'px': [0, -0.03, 0.7, 0.03],
      'pz': [0, 0.015, 0.35, 0, 0.7, 0.015, 1.05, 0],
      'pyaw': [0, 5, 0.7, -5],
      'pr': [0.04, -2, 0.74, 2],
      'pp': [0, 4, 0.35, 0, 0.7, 4, 1.05, 0],
    },
    j: {
      'spine': [
        (0, 7, 6, 0),
        (0.35, 2, 0, 0),
        (0.7, 7, -6, 0),
        (1.05, 2, 0, 0),
      ],
      'chest': [
        (0.05, 3, 3, 0),
        (0.4, 0, 0, 0),
        (0.75, 3, -3, 0),
        (1.1, 0, 0, 0),
      ],
      'head': [
        (0.05, 10, 0, 0),
        (0.4, -4, 0, 0),
        (0.75, 10, -4, 0),
        (1.1, -4, 0, 0),
      ],
      'upperArmR': [
        (0, -55, 0, -12),
        (0.35, -75, 0, -12),
        (0.7, -50, 0, -25),
        (1.05, -75, 0, -12),
      ],
      'lowerArmR': [
        (0.03, -70, 0, 10),
        (0.38, -45, 0, 10),
        (0.73, -75, 0, 25),
        (1.08, -45, 0, 10),
      ],
      'upperArmL': [
        (0.04, -15, 0, 10),
        (0.4, -10, 0, 11),
        (0.74, -20, 0, 12),
        (1.1, -12, 0, 11),
      ],
      'lowerArmL': [
        (0.08, -28, 0, 0),
        (0.44, -18, 0, 0),
        (0.78, -33, 0, 0),
        (1.14, -20, 0, 0),
      ],
    },
  ),
  // A bow from the hips: the seat goes back as the body folds forward
  // with a long back, the head following it down; a held moment, then up
  // from the hips with the head last.
  'bow': _Score(
    s: {
      'pp': [0, 0, 0.1, -1.5, 0.62, 36, 0.95, 38, 1.25, 37, 1.78, -2, 2.0, 0],
      'pz': [0, 0, 0.62, -0.075, 1.25, -0.078, 1.8, 0.004, 2.0, 0],
      'py': [0, 0, 0.62, -0.018, 1.25, -0.02, 1.8, 0, 2.0, 0],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.1, -2, 0, 0),
        (0.66, 14, 0, 0),
        (1.27, 14, 0, 0),
        (1.84, -2, 0, 0),
        (2.0, 0, 0, 0),
      ],
      'chest': [
        (0, 0, 0, 0),
        (0.7, 8, 0, 0),
        (1.3, 8, 0, 0),
        (1.88, -1, 0, 0),
        (2.0, 0, 0, 0),
      ],
      'neck': [(0, 0, 0, 0), (0.72, 8, 0, 0), (1.34, 6, 0, 0), (1.9, 0, 0, 0)],
      'head': [
        (0, 0, 0, 0),
        (0.3, 4, 0, 0),
        (0.76, 12, 0, 0),
        (1.4, 12, 0, 0),
        (1.7, 8, 0, 0),
        (1.95, -2, 0, 0),
        (2.0, 0, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.66, -14, 0, 4),
        (1.28, -14, 0, 4),
        (1.85, 2, 0, 6),
        (2.0, 0, 0, 6),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.66, -14, 0, -4),
        (1.28, -14, 0, -4),
        (1.85, 2, 0, -6),
        (2.0, 0, 0, -6),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (0.7, -8, 0, 0),
        (1.3, -8, 0, 0),
        (1.9, 0, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (0.7, -8, 0, 0),
        (1.3, -8, 0, 0),
        (1.9, 0, 0, 0),
      ],
    },
  ),
  // A small bow: a quick dip from the hips with the head leading it, the
  // hands left where they hang.
  'bowSmall': _Score(
    s: {
      'pp': [0, 0, 0.08, -1, 0.4, 15, 0.56, 15, 0.98, -1, 1.2, 0],
      'pz': [0, 0, 0.4, -0.032, 0.56, -0.032, 1.0, 0.002, 1.2, 0],
      'py': [0, 0, 0.4, -0.006, 0.56, -0.006, 1.0, 0, 1.2, 0],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.42, 3, 0, 0),
        (0.58, 3, 0, 0),
        (1.02, -1, 0, 0),
        (1.2, 0, 0, 0),
      ],
      'neck': [(0, 0, 0, 0), (0.28, 4, 0, 0), (0.56, 3, 0, 0), (0.96, 0, 0, 0)],
      'head': [
        (0, 0, 0, 0),
        (0.16, 7, 0, 0),
        (0.36, 10, 0, 0),
        (0.56, 8, 0, 0),
        (0.82, 1, 0, 0),
        (1.02, -2, 0, 0),
        (1.2, 0, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (0.44, -6, 0, 6),
        (0.6, -6, 0, 6),
        (1.06, 1, 0, 6),
        (1.2, 0, 0, 6),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (0.44, -6, 0, -6),
        (0.6, -6, 0, -6),
        (1.06, 1, 0, -6),
        (1.2, 0, 0, -6),
      ],
      'lowerArmL': [(0, 0, 0, 0), (0.5, -5, 0, 0), (1.1, 0, 0, 0)],
      'lowerArmR': [(0, 0, 0, 0), (0.5, -5, 0, 0), (1.1, 0, 0, 0)],
    },
  ),
  // A deep bow: slowly down from the hips with the back straight, the
  // seat well back over planted feet, the hands sliding down the front of
  // the thighs; held; slowly up, the head the last to rise.
  'bowDeep': _Score(
    s: {
      'pp': [0, 0, 0.16, -1.5, 1.35, 58, 1.85, 60, 2.45, 59, 3.6, -1.5, 4.2, 0],
      'pz': [0, 0, 1.35, -0.128, 2.45, -0.132, 3.62, 0.004, 4.2, 0],
      'py': [0, 0, 1.35, -0.03, 2.45, -0.032, 3.62, 0, 4.2, 0],
    },
    j: {
      'spine': [
        (0, 0, 0, 0),
        (0.16, -1, 0, 0),
        (1.4, 3, 0, 0),
        (2.5, 3, 0, 0),
        (3.7, -1, 0, 0),
        (4.2, 0, 0, 0),
      ],
      'neck': [(0, 0, 0, 0), (1.45, 3, 0, 0), (2.6, 3, 0, 0), (3.85, 0, 0, 0)],
      'head': [
        (0, 0, 0, 0),
        (0.5, 3, 0, 0),
        (1.5, 7, 0, 0),
        (2.6, 7, 0, 0),
        (3.45, 10, 0, 0),
        (3.98, -1.5, 0, 0),
        (4.2, 0, 0, 0),
      ],
      'upperArmL': [
        (0, 0, 0, 6),
        (1.4, -16, 0, 3),
        (2.5, -16, 0, 3),
        (3.7, 1, 0, 6),
        (4.2, 0, 0, 6),
      ],
      'upperArmR': [
        (0, 0, 0, -6),
        (1.4, -16, 0, -3),
        (2.5, -16, 0, -3),
        (3.7, 1, 0, -6),
        (4.2, 0, 0, -6),
      ],
      'lowerArmL': [
        (0, 0, 0, 0),
        (1.45, -8, 0, 0),
        (2.55, -8, 0, 0),
        (3.8, 0, 0, 0),
      ],
      'lowerArmR': [
        (0, 0, 0, 0),
        (1.45, -8, 0, 0),
        (2.55, -8, 0, 0),
        (3.8, 0, 0, 0),
      ],
    },
  ),
  // Shimmy (two shakes of the shoulders a beat): the hips turn against
  // the shoulders and sway from foot to foot, the knees soft and dropping
  // on each beat, the feet planted; the arms hang loose off the shoulders
  // and trail them.
  'shimmy': _Score(
    s: {
      'lx': [0, 0.03],
      'rx': [0, -0.03],
      'lyaw': [0, 8],
      'ryaw': [0, 8],
      'px': [0, 0.034, 0.35, -0.034],
      'py': [0, -0.046, 0.175, -0.026, 0.35, -0.046, 0.525, -0.026],
      'pyaw': [0, -10, 0.175, 10, 0.35, -10, 0.525, 10],
      'pr': [0.03, 2.5, 0.38, -2.5],
    },
    j: {
      'spine': [(0.02, 2, 0, -2.5), (0.37, 2, 0, 2.5)],
      'chest': [
        (0, 0, 18, 0),
        (0.175, 0, -18, 0),
        (0.35, 0, 18, 0),
        (0.525, 0, -18, 0),
      ],
      'neck': [
        (0.02, 0, -4, 0),
        (0.195, 0, 4, 0),
        (0.37, 0, -4, 0),
        (0.545, 0, 4, 0),
      ],
      'head': [
        (0.03, 0, -7, 1.5),
        (0.205, 0, 7, 0),
        (0.38, 0, -7, -1.5),
        (0.555, 0, 7, 0),
      ],
      'upperArmL': [
        (0.05, -46, 0, 34),
        (0.225, -32, 0, 42),
        (0.4, -46, 0, 34),
        (0.575, -32, 0, 42),
      ],
      'upperArmR': [
        (0.05, -32, 0, -42),
        (0.225, -46, 0, -34),
        (0.4, -32, 0, -42),
        (0.575, -46, 0, -34),
      ],
      'lowerArmL': [
        (0.09, -60, 0, 0),
        (0.265, -80, 0, 0),
        (0.44, -60, 0, 0),
        (0.615, -80, 0, 0),
      ],
      'lowerArmR': [
        (0.09, -80, 0, 0),
        (0.265, -60, 0, 0),
        (0.44, -80, 0, 0),
        (0.615, -60, 0, 0),
      ],
      'handL': [
        (0.12, 0, 0, 10),
        (0.295, 0, 0, -8),
        (0.47, 0, 0, 10),
        (0.645, 0, 0, -8),
      ],
      'handR': [
        (0.12, 0, 0, 8),
        (0.295, 0, 0, -10),
        (0.47, 0, 0, 8),
        (0.645, 0, 0, -10),
      ],
    },
  ),
  // A low squat on flat heels: the feet wide and turned out, the knees
  // out over them, the seat down between the heels, the back long and a
  // little forward. It breathes and sways a little from foot to foot.
  'squatLow': _Score(
    s: {
      'lx': [0, 0.11],
      'rx': [0, -0.11],
      'lyaw': [0, 34],
      'ryaw': [0, 34],
      'lk': [0, 10],
      'rk': [0, 10],
      'px': [0, 0.014, 2.0, -0.014],
      'py': [0, -0.595, 1.0, -0.588, 2.0, -0.595, 3.0, -0.588],
      'pz': [0, -0.16],
      'pp': [0, 16, 1.0, 14.5, 2.0, 16, 3.0, 14.5],
      'pr': [0.1, 1.2, 2.1, -1.2],
    },
    j: {
      'spine': [(0, 12, 0, -1), (2.0, 12, 0, 1)],
      'chest': [(0.3, 7, 0, 0), (1.3, 5, 0, 0), (2.3, 7, 0, 0), (3.3, 5, 0, 0)],
      'neck': [(0, -10, 0, 0)],
      'head': [(0.4, -16, 3, 0), (2.4, -16, -3, 0)],
    },
  ),
};
