// Motion capture -> Puppet Stage dance moves (see tool/MOCAP.md).
//
// Reads the per-step landmark files that the tracking scripts wrote (3D
// pose landmarks measured on every frame of a reference video), turns them
// into joint rotations for our skeleton, finds one clean cycle on the beat,
// plants the feet (contacts + leg IK for the puppet's own proportions) and
// writes the keys as lib/src/moves_dance_data.dart.
//
//   flutter test tool/mocap_retarget_test.dart \
//     --dart-define=STEPS=/path/steps.json[,/path2/steps.json]
//     [--dart-define=ONLY=wop,fila] [--dart-define=OUT=lib/src/moves_dance_data.dart]
//
// The reference is only measured: what comes out is our own move data.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show euler;
import 'package:puppet_stage/src/movie.dart' show toEuler;

import 'self_collision.dart';

// MediaPipe pose landmark numbers.
const _nose = 0, _earL = 7, _earR = 8;
const _shL = 11, _shR = 12, _elL = 13, _elR = 14, _wrL = 15, _wrR = 16;
const _hipL = 23, _hipR = 24, _knL = 25, _knR = 26, _anL = 27, _anR = 28;
const _heL = 29, _heR = 30, _toL = 31, _toR = 32;

/// Tempo the moves are written at (moves_dance.dart's danceBpm).
const outBpm = 100.0;

/// The joints of a key line, in order (after lift, slide x, slide z).
const dataJoints = [
  'hips', 'spine', 'chest', 'neck', 'head', //
  'upperArmL', 'lowerArmL', 'upperArmR', 'lowerArmR',
  'upperLegL', 'lowerLegL', 'footL', 'upperLegR', 'lowerLegR', 'footR',
];

// World-orientation channels of a [Feat].
const _qPelvis = 0, _qChest = 1, _qHead = 2;
const _qUaL = 3, _qFaL = 4, _qUaR = 5, _qFaR = 6, _qFootL = 7, _qFootR = 8;
const _qCount = 9;

/// What was measured at one moment, in the puppet's axes and size.
class Feat {
  Feat(this.q, this.v, this.s);
  final List<Quaternion> q;

  /// Ankles relative to the middle of the hips (L, R), knee directions
  /// (L, R).
  final List<Vector3> v;

  /// Hips sideways (from the picture), foot pitch L and R (radians, toes
  /// down positive), how far the lowest foot is off the ground.
  final List<double> s;

  Feat mirrored() {
    Quaternion m(Quaternion a) => Quaternion(a.x, -a.y, -a.z, a.w);
    Vector3 mv(Vector3 a) => Vector3(-a.x, a.y, a.z);
    return Feat(
      [
        m(q[_qPelvis]), m(q[_qChest]), m(q[_qHead]), //
        m(q[_qUaR]), m(q[_qFaR]), m(q[_qUaL]), m(q[_qFaL]),
        m(q[_qFootR]), m(q[_qFootL]),
      ],
      [mv(v[1]), mv(v[0]), mv(v[3]), mv(v[2])],
      [-s[0], s[2], s[1], s[3]],
    );
  }
}

Quaternion _nlerp(Quaternion a, Quaternion b, double t) {
  final d = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w;
  final k = d < 0 ? -t : t;
  return Quaternion(
    a.x * (1 - t) + b.x * k,
    a.y * (1 - t) + b.y * k,
    a.z * (1 - t) + b.z * k,
    a.w * (1 - t) + b.w * k,
  )..normalize();
}

Feat mixFeat(Feat a, Feat b, double t) => Feat(
  [for (var i = 0; i < a.q.length; i++) _nlerp(a.q[i], b.q[i], t)],
  [for (var i = 0; i < a.v.length; i++) a.v[i] + (b.v[i] - a.v[i]) * t],
  [for (var i = 0; i < a.s.length; i++) a.s[i] + (b.s[i] - a.s[i]) * t],
);

Feat meanFeat(List<Feat> l) {
  var out = l.first;
  for (var i = 1; i < l.length; i++) {
    out = mixFeat(out, l[i], 1 / (i + 1));
  }
  return out;
}

/// [q] turned by [g] times its angle.
Quaternion _pow(Quaternion q, double g) {
  var w = q.w, x = q.x, y = q.y, z = q.z;
  if (w < 0) {
    w = -w;
    x = -x;
    y = -y;
    z = -z;
  }
  final s = math.sqrt(x * x + y * y + z * z);
  if (s < 1e-9) return Quaternion.identity();
  final half = math.atan2(s, w) * g;
  final k = math.sin(half) / s;
  return Quaternion(x * k, y * k, z * k, math.cos(half));
}

/// [v] turned by [q] (vector_math's own `rotated` turns the other way).
Vector3 _rot(Quaternion q, Vector3 v) => q.asRotationMatrix().transformed(v);

Quaternion _inv(Quaternion q) => Quaternion(-q.x, -q.y, -q.z, q.w);

Vector3 _unit(Vector3 v, [Vector3? fallback]) {
  final l = v.length;
  if (l < 1e-9) return fallback ?? Vector3(0, 0, 1);
  return v / l;
}

/// The part of [v] square to the unit vector [axis].
Vector3 _perp(Vector3 v, Vector3 axis) => v - axis * v.dot(axis);

/// A rotation whose y axis is [up] and whose z axis is as near [forward]
/// as that allows.
Quaternion _frame(Vector3 up, Vector3 forward) {
  final y = _unit(up);
  final z = _unit(_perp(forward, y), _perp(Vector3(0.3, 0.2, 1), y));
  final x = y.cross(z);
  return Quaternion.fromRotation(
    Matrix4(
      x.x,
      x.y,
      x.z,
      0,
      y.x,
      y.y,
      y.z,
      0,
      z.x,
      z.y,
      z.z,
      0,
      0,
      0,
      0,
      1, //
    ).getRotation(),
  )..normalize();
}

/// The rotation from the bind frame (bone [bind], forward +z) to the
/// frame of the bone pointing along [dir] with [forward].
Quaternion _aim(Vector3 bind, Vector3 dir, Vector3 forward) =>
    _frame(-dir, forward) * _inv(_frame(-bind, Vector3(0, 0, 1)));

double _smooth(double x) {
  final c = x.clamp(0.0, 1.0);
  return c * c * (3 - 2 * c);
}

/// The puppet the motion is fitted to.
class Skeleton {
  Skeleton(this.bind, this.liftRef, {this.toe = 0.15, this.heel = 0.065}) {
    for (final s in ['L', 'R']) {
      hipOffset[s] = bind['upperLeg$s']! - bind['hips']!;
      thigh[s] = bind['lowerLeg$s']! - bind['upperLeg$s']!;
      shin[s] = bind['foot$s']! - bind['lowerLeg$s']!;
    }
  }
  final Map<String, Vector3> bind;
  final double liftRef;
  final hipOffset = <String, Vector3>{};
  final thigh = <String, Vector3>{};
  final shin = <String, Vector3>{};
  double get hipsY => bind['hips']!.y;
  double get ankleY => bind['footL']!.y;
  double get leg => thigh['L']!.length + shin['L']!.length;
  double get size => hipsY / liftRef;

  /// How far in front of / behind the ankle the sole reaches.
  final double toe, heel;

  /// Height of the ankle when the foot, pitched by [p], rests on the floor.
  double ankleOnFloor(double p) =>
      ankleY * math.cos(p) + math.max(toe * math.sin(p), -heel * math.sin(p));
}

/// One step's landmark file.
class Track {
  Track(Map<String, dynamic> j)
    : fps = (j['fps'] as num).toDouble(),
      start = (j['start'] as num).toDouble(),
      world = [
        for (final f in j['world'] as List)
          [
            for (final p in f as List)
              Vector3(
                (p[0] as num).toDouble(),
                (p[1] as num).toDouble(),
                (p[2] as num).toDouble(),
              ),
          ],
      ],
      image = [
        for (final f in j['image'] as List)
          [
            for (final p in f as List)
              [(p[0] as num).toDouble(), (p[1] as num).toDouble()],
          ],
      ],
      lost = [for (final b in j['lost'] as List) b as bool];
  final double fps, start;
  final List<List<Vector3>> world;
  final List<List<List<double>>> image;
  final List<bool> lost;
  int get length => world.length;

  /// Metres per pixel, from the limbs that lie flat in the picture.
  late final double metresPerPixel = () {
    final ratios = <double>[];
    for (var f = 0; f < length; f++) {
      var w = 0.0, p = 0.0;
      for (final (a, b) in [
        (_shL, _hipL),
        (_shR, _hipR),
        (_shL, _shR),
        (_hipL, _knL),
        (_hipR, _knR),
        (_knL, _anL),
        (_knR, _anR),
      ]) {
        final d = world[f][a] - world[f][b];
        w += math.sqrt(d.x * d.x + d.y * d.y);
        final dx = image[f][a][0] - image[f][b][0];
        final dy = image[f][a][1] - image[f][b][1];
        p += math.sqrt(dx * dx + dy * dy);
      }
      if (p > 1) ratios.add(w / p);
    }
    ratios.sort();
    return ratios[ratios.length ~/ 2];
  }();

  late final double legLength = () {
    final l = <double>[];
    for (final f in world) {
      l.add((f[_knL] - f[_hipL]).length + (f[_anL] - f[_knL]).length);
      l.add((f[_knR] - f[_hipR]).length + (f[_anR] - f[_knR]).length);
    }
    l.sort();
    return l[l.length ~/ 2];
  }();
}

/// The settings of one step (steps.json).
class StepCfg {
  StepCfg(this.j, this.dir);
  final Map<String, dynamic> j;
  final String dir;
  String get id => j['id'] as String;
  String get label => j['label'] as String;
  String get file => j['file'] as String;
  String get dancer => (j['dancer'] ?? 'B') as String;
  double n(String k, double d) => ((j[k] ?? d) as num).toDouble();
  double gain(String k, [double d = 1]) =>
      (((j['gain'] as Map?)?[k] ?? d) as num).toDouble();
}

class Cycle {
  Cycle(this.t0, this.period, this.count, this.cost);

  /// First frame (fractional), frames per cycle, cycles averaged.
  final double t0, period;
  final int count;
  final double cost;
}

/// The pose as plain numbers (the main joints about the hips, plus where
/// the hips are in the picture), to compare moments with.
List<double> _signature(Track t, int f) {
  final w = t.world[f];
  final out = <double>[];
  for (final i in [
    _shL, _shR, _elL, _elR, _wrL, _wrR, _knL, _knR, _anL, _anR, //
  ]) {
    out.addAll([w[i].x, w[i].y, w[i].z * 0.5]);
  }
  final k = t.metresPerPixel;
  out.add((t.image[f][_hipL][0] + t.image[f][_hipR][0]) / 2 * k);
  out.add((t.image[f][_hipL][1] + t.image[f][_hipR][1]) / 2 * k);
  return out;
}

Cycle findCycle(Track t, StepCfg c, double beatFrames) {
  final sig = [for (var f = 0; f < t.length; f++) _signature(t, f)];
  List<double> at(double x) {
    final i = x.floor().clamp(0, t.length - 2);
    final u = x - i;
    return [
      for (var k = 0; k < sig[i].length; k++)
        sig[i][k] * (1 - u) + sig[i + 1][k] * u,
    ];
  }

  double dist(List<double> a, List<double> b) {
    var s = 0.0;
    for (var k = 0; k < a.length; k++) {
      s += (a[k] - b[k]).abs();
    }
    return s / a.length;
  }

  final beats = c.n('beats', 2);
  final want = c.n('cycles', 0).round();
  final from = c.j['at'] == null ? null : (c.n('at', 0) - t.start) * t.fps;
  Cycle? best;
  for (var scale = 0.94; scale <= 1.0601; scale += 0.01) {
    final period = c.j['period'] == null
        ? beats * beatFrames * scale
        : c.n('period', 0) * t.fps;
    final room = ((t.length - 3) / period).floor();
    if (room < 1) continue;
    final count = want > 0 ? math.min(want, room) : math.min(room, 2);
    final span = count * period;
    for (var t0 = 1.0; t0 + span < t.length - 2; t0 += 0.5) {
      if (from != null && (t0 - from).abs() > 0.26) continue;
      var lostFrames = false;
      for (var f = t0.floor(); f <= (t0 + span).ceil(); f++) {
        if (t.lost[f]) lostFrames = true;
      }
      if (lostFrames) continue;
      final a = at(t0), b = at(t0 + span);
      final va = at(t0 + 1), vb = at(t0 + span + 1);
      final pa = at(t0 - 1), pb = at(t0 + span - 1);
      var cost = dist(a, b);
      // The speed across the seam too.
      var vel = 0.0;
      for (var k = 0; k < a.length; k++) {
        vel += ((va[k] - pa[k]) - (vb[k] - pb[k])).abs();
      }
      cost += 0.5 * vel / a.length;
      if (count > 1) {
        var per = 0.0;
        var n = 0;
        for (var x = t0; x + period < t0 + span; x += 1) {
          per += dist(at(x), at(x + period));
          n++;
        }
        cost += per / n;
      }
      if (best == null || cost < best.cost) {
        best = Cycle(t0, period, count, cost);
      }
    }
    if (c.j['period'] != null) break;
  }
  if (best == null) throw StateError('${c.id}: no room for a cycle');
  return best;
}

/// The measured pose of frame [f] as world orientations for the puppet.
class Measurer {
  Measurer(this.t, this.sk, this.cfg) {
    k = sk.leg / t.legLength;
    final xs = [
      for (var f = 0; f < t.length; f++)
        (t.image[f][_hipL][0] + t.image[f][_hipR][0]) / 2,
    ]..sort();
    midX = xs[xs.length ~/ 2];
    // The floor in the picture: where the feet are at their lowest.
    final ys = [for (var f = 0; f < t.length; f++) _feetPx(f)]..sort();
    floorPx = ys[(ys.length * 0.9).floor()];
    // The head's resting pitch: on average they look straight ahead.
    final pitches = [for (var f = 0; f < t.length; f++) _headPitch(f)]..sort();
    headRest = pitches[pitches.length ~/ 2];
    // The soles' resting pitch: flat on the floor most of the time (the
    // tracker sees them tipped).
    for (final (he, to) in [(_heL, _toL), (_heR, _toR)]) {
      final p = [
        for (var f = 0; f < t.length; f++)
          if (!t.lost[f]) _solePitch(t.world[f][he], t.world[f][to]),
      ]..sort();
      soleRest.add(p.isEmpty ? 0 : p[p.length ~/ 2]);
    }
  }

  final soleRest = <double>[];
  static double _solePitch(Vector3 heel, Vector3 toe) =>
      -math.asin(_unit(toe - heel).y.clamp(-1.0, 1.0));
  final Track t;
  final Skeleton sk;
  final StepCfg cfg;
  late final double k, midX, floorPx, headRest;
  Vector3? _lastHingeL, _lastHingeR;

  double _feetPx(int f) => [
    for (final i in [_heL, _heR, _toL, _toR]) t.image[f][i][1],
  ].reduce(math.max);

  Vector3 _chestUp(int f) {
    final w = t.world[f];
    return _unit((w[_shL] + w[_shR]) * 0.5 - (w[_hipL] + w[_hipR]) * 0.5);
  }

  Quaternion _chest(int f) {
    final w = t.world[f];
    final x = _unit(w[_shL] - w[_shR]);
    final up = _unit(_perp(_chestUp(f), x));
    return _frame(up, x.cross(up));
  }

  (Vector3, Vector3) _headAxes(int f) {
    final w = t.world[f];
    final x = _unit(w[_earL] - w[_earR]);
    final fwd = _unit(_perp(w[_nose] - (w[_earL] + w[_earR]) * 0.5, x));
    return (x, fwd);
  }

  double _headPitch(int f) {
    // Relative to the chest, about the ear line.
    final (x, fwd) = _headAxes(f);
    final c = _chest(f);
    final cf = _unit(_perp(_rot(c, Vector3(0, 0, 1)), x));
    final s = cf.cross(fwd).dot(x);
    return math.atan2(s, cf.dot(fwd));
  }

  Feat at(int f) {
    final w = t.world[f];
    // Pelvis: the hip line gives its turn and roll; it leans with part of
    // the torso's lean.
    final hx = _unit(w[_hipL] - w[_hipR]);
    final torso = _chestUp(f);
    final lean = cfg.n('pelvisLean', 0.35);
    final up0 = _unit(Vector3(0, 1, 0) * (1 - lean) + torso * lean);
    final pUp = _unit(_perp(up0, hx));
    final pelvis = _frame(pUp, hx.cross(pUp));
    final chest = _chest(f);

    // Head: ears and nose.
    final (ex, fwd0) = _headAxes(f);
    // Take out the resting pitch of the nose under the ear line.
    final fwd = _rot(Quaternion.axisAngle(ex, -headRest), fwd0);
    final head = _frame(ex.cross(fwd) * -1, fwd);

    final q = List<Quaternion>.filled(_qCount, Quaternion.identity());
    q[_qPelvis] = pelvis;
    q[_qChest] = chest;
    q[_qHead] = head;

    // Arms: the upper arm points at the elbow and is twisted so that the
    // elbow's hinge takes the fore arm there.
    for (final (side, sh, el, wr, qa, qf) in [
      ('L', _shL, _elL, _wrL, _qUaL, _qFaL),
      ('R', _shR, _elR, _wrR, _qUaR, _qFaR),
    ]) {
      final d1 = _unit(w[el] - w[sh]);
      final d2 = _unit(w[wr] - w[el]);
      final bendDir = _perp(d2, d1);
      final bend = bendDir.length; // sine of the elbow's bend
      // With a straight arm: the least twist from hanging at rest.
      final down = _rot(chest, Vector3(0, -1, 0));
      final axis = down.cross(d1);
      final swing = axis.length < 1e-6
          ? Quaternion.identity()
          : Quaternion.axisAngle(
              _unit(axis),
              math.atan2(axis.length, down.dot(d1)),
            );
      var rest = _unit(_perp(_rot(swing, _rot(chest, Vector3(0, 0, 1))), d1));
      final last = side == 'L' ? _lastHingeL : _lastHingeR;
      if (last != null && bend < 0.2) {
        rest = _unit(_perp(last, d1), rest);
      }
      final wgt = _smooth((bend - 0.15) / 0.3);
      final fwd = _unit(rest * (1 - wgt) + _unit(bendDir, rest) * wgt, rest);
      if (side == 'L') {
        _lastHingeL = fwd;
      } else {
        _lastHingeR = fwd;
      }
      q[qa] = _frame(-d1, fwd);
      // The fore arm keeps the same hinge axis.
      final hinge = (-d1).cross(fwd);
      final y2 = -d2;
      q[qf] = _frame(y2, _unit(_perp(hinge, y2), hinge).cross(y2));
    }

    // Legs: where the ankles are from the puppet's own hip joints, and
    // which way the knees point.
    final v = <Vector3>[
      Vector3.zero(),
      Vector3.zero(),
      Vector3.zero(),
      Vector3.zero(),
    ];
    final pitch = [0.0, 0.0];
    for (final (i, side, hip, kn, an, he, to, qfoot) in [
      (0, 'L', _hipL, _knL, _anL, _heL, _toL, _qFootL),
      (1, 'R', _hipR, _knR, _anR, _heR, _toR, _qFootR),
    ]) {
      final legVec = (w[an] - w[hip]) * k;
      v[i] = _rot(pelvis, sk.hipOffset[side]!) + legVec;
      final axis = _unit(legVec);
      final pole = _perp(w[kn] - w[hip], axis);
      final fwd = _unit(_perp(_rot(pelvis, Vector3(0, 0, 1)), axis));
      final pw = _smooth(pole.length / 0.07);
      v[2 + i] = _unit(fwd * (1 - pw) + _unit(pole, fwd) * pw, fwd);
      // The foot: heading over the floor and pitch.
      final sole = _unit(w[to] - w[he]);
      final flat = Vector3(sole.x, 0, sole.z);
      var yaw = flat.length < 0.2 ? 0.0 : math.atan2(flat.x, flat.z);
      // Never turned in or out past what an ankle does.
      final bodyYaw = math.atan2(hx.z * -1, hx.x);
      var rel = yaw - bodyYaw;
      while (rel > math.pi) {
        rel -= 2 * math.pi;
      }
      while (rel < -math.pi) {
        rel += 2 * math.pi;
      }
      yaw = bodyYaw + rel.clamp(-1.0, 1.0);
      final p = _solePitch(w[he], w[to]) - soleRest[i];
      pitch[i] = p;
      q[qfoot] =
          Quaternion.axisAngle(Vector3(0, 1, 0), yaw) *
          Quaternion.axisAngle(Vector3(1, 0, 0), p);
    }
    final hipPx = (t.image[f][_hipL][0] + t.image[f][_hipR][0]) / 2;
    final air = math.max(
      0.0,
      (floorPx - _feetPx(f)) * t.metresPerPixel * k - 0.03,
    );
    return Feat(q, v, [
      (hipPx - midX) * t.metresPerPixel * k,
      pitch[0],
      pitch[1],
      air,
    ]);
  }
}

/// One finished key.
class Key {
  Key(
    this.lift,
    this.slideX,
    this.slideZ,
    this.rot,
    this.plantL,
    this.plantR,
    this.ankles,
  );
  final List<Vector3> ankles;
  final double lift, slideX, slideZ;
  final Map<String, (double, double, double)> rot;
  final bool plantL, plantR;
}

class Result {
  Result(this.cfg, this.cycle, this.keys, this.beats, this.notes);
  final StepCfg cfg;
  final Cycle cycle;
  final List<Key> keys;
  final int beats;
  final String notes;
}

List<double> _circSmooth(List<double> a, int passes) {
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

/// Puts [k] on the real character.
void posePuppet(FacetCharacter b, Skeleton sk, Key k) {
  for (final name in dataJoints) {
    final e = k.rot[name]!;
    b.joints[name]!.rotation = euler(e.$1, e.$2, e.$3);
  }
  b.joints['hips']!.position = Vector3(
    k.slideX * sk.size,
    sk.hipsY + k.lift * sk.size,
    k.slideZ * sk.size,
  );
}

Result retarget(
  Track t,
  StepCfg c,
  Skeleton sk,
  double beatFrames, {
  FacetCharacter? puppet,
  BodyShape? shape,
}) {
  final cyc = findCycle(t, c, beatFrames);
  final m = Measurer(t, sk, c);
  final first = math.max(0, cyc.t0.floor() - 1);
  final last = math.min(
    t.length - 1,
    (cyc.t0 + cyc.count * cyc.period).ceil() + 1,
  );
  final feats = <int, Feat>{for (var f = first; f <= last; f++) f: m.at(f)};
  Feat at(double x) {
    final i = x.floor().clamp(first, last - 1);
    return mixFeat(feats[i]!, feats[i + 1]!, (x - i).clamp(0.0, 1.0));
  }

  final outBeats = c.n('outBeats', c.n('beats', 2)).round();
  final perBeat = c.n('keysPerBeat', 8).round();
  final n = outBeats * perBeat;
  // One cycle: the mean of the cycles measured, the seam closed by
  // spreading the difference between its two ends over the cycle.
  Feat mean(double phase) => meanFeat([
    for (var k = 0; k < cyc.count; k++) at(cyc.t0 + (k + phase) * cyc.period),
  ]);
  final a0 = mean(0), a1 = mean(1);
  var cycle = <Feat>[];
  for (var j = 0; j < n; j++) {
    final ph = j / n;
    final a = mean(ph);
    final u = 0.5 - ph;
    cycle.add(
      Feat(
        [
          for (var i = 0; i < a.q.length; i++)
            a.q[i] * _pow(_inv(a0.q[i]) * a1.q[i], u),
        ],
        [for (var i = 0; i < a.v.length; i++) a.v[i] + (a1.v[i] - a0.v[i]) * u],
        [for (var i = 0; i < a.s.length; i++) a.s[i] + (a1.s[i] - a0.s[i]) * u],
      ),
    );
  }
  // A step that does the same on the other side in its second half.
  if (c.j['mirror'] == true) {
    cycle = [
      for (var j = 0; j < n; j++)
        mixFeat(cycle[j], cycle[(j + n ~/ 2) % n].mirrored(), 0.5),
    ];
  }
  final smoothing = c.n('smooth', 1).round();
  if (smoothing > 0) {
    Feat blend(Feat a, Feat b, Feat d) => mixFeat(mixFeat(a, d, 0.5), b, 0.5);
    for (var p = 0; p < smoothing; p++) {
      cycle = [
        for (var j = 0; j < n; j++)
          blend(cycle[(j + n - 1) % n], cycle[j], cycle[(j + 1) % n]),
      ];
    }
  }

  // Face the front: on average over the loop she looks at the camera (a
  // dancer filmed from the side would otherwise dance in profile).
  if (c.j['face'] != false) {
    var sx = 0.0, sz = 0.0;
    for (final f in cycle) {
      final fwd = _rot(f.q[_qPelvis], Vector3(0, 0, 1));
      sx += fwd.x;
      sz += fwd.z;
    }
    final turn = Quaternion.axisAngle(Vector3(0, 1, 0), -math.atan2(sx, sz));
    for (final f in cycle) {
      for (var i = 0; i < f.q.length; i++) {
        f.q[i] = turn * f.q[i];
      }
      for (var i = 0; i < f.v.length; i++) {
        f.v[i] = _rot(turn, f.v[i]);
      }
    }
  }

  // Polish before the feet are planted: bigger where the low-poly puppet
  // needs it to read.
  final centre = meanFeat(cycle);
  Quaternion amp(int i, Feat f, double g) =>
      g == 1 ? f.q[i] : centre.q[i] * _pow(_inv(centre.q[i]) * f.q[i], g);
  final gArms = c.gain('arms', 1.15), gChest = c.gain('chest', 1.3);
  final gHips = c.gain('hips', 1.25), gHead = c.gain('head', 1.0);
  for (final f in cycle) {
    f.q[_qPelvis] = amp(_qPelvis, f, gHips);
    f.q[_qChest] = amp(_qChest, f, gChest);
    f.q[_qHead] = amp(_qHead, f, gHead);
    for (final i in [_qUaL, _qFaL, _qUaR, _qFaR]) {
      f.q[i] = amp(i, f, gArms);
    }
  }

  final dt = cyc.period / t.fps / n; // seconds of video per key
  final hipsY = sk.hipsY;
  // Foot pitch: flat unless clearly on the toes or the heel.
  List<double> pitchOf(int side) => _circSmooth([
    for (final f in cycle)
      () {
        final p = f.s[1 + side];
        final dead = c.n('footDead', 0.26);
        final g = c.gain('footPitch', 0.8);
        return (p.abs() < dead ? 0.0 : (p - dead * p.sign) * g).clamp(
          -0.5,
          0.9,
        );
      }(),
  ], 1);
  final pitch = [pitchOf(0), pitchOf(1)];
  // Hips height: the lower foot stands on the floor.
  final spread = c.gain('spread', 1);
  for (final f in cycle) {
    for (var s = 0; s < 2; s++) {
      final o = _rot(f.q[_qPelvis], sk.hipOffset[s == 0 ? 'L' : 'R']!);
      final rel = f.v[s] - o;
      f.v[s] = o + Vector3(rel.x * spread, rel.y, rel.z * spread);
    }
  }
  final jumps = c.j['jumps'] == true;
  final rawY = <double>[
    for (final (j, f) in cycle.indexed)
      -math.min(
            f.v[0].y - sk.ankleOnFloor(pitch[0][j]),
            f.v[1].y - sk.ankleOnFloor(pitch[1][j]),
          ) +
          (jumps ? f.s[3] : 0),
  ];
  // Each foot stands on the floor at some time in the step: where the
  // tracker has one leg shorter than the other, even them out.
  if (c.j['evenLegs'] != false) {
    for (var s = 0; s < 2; s++) {
      final hs = [
        for (final (j, f) in cycle.indexed)
          rawY[j] + f.v[s].y - sk.ankleOnFloor(pitch[s][j]),
      ]..sort();
      final bias = hs[(n * 0.12).floor()];
      if (bias > 0.004 && bias < 0.09) {
        for (final f in cycle) {
          f.v[s] = Vector3(f.v[s].x, f.v[s].y - bias, f.v[s].z);
        }
      }
    }
  }
  final meanY = rawY.reduce((a, b) => a + b) / n;
  final gBounce = c.gain('bounce', 1.4);
  final drop = c.n('drop', 0.0);
  final rootY = [for (final y in rawY) meanY + (y - meanY) * gBounce - drop];
  final gSlide = c.gain('slide', 1.0);
  final meanX = cycle.map((f) => f.s[0]).reduce((a, b) => a + b) / n;
  final rootX = [for (final f in cycle) (f.s[0] - meanX) * gSlide];

  // Which feet are on the floor (as measured, before the bounce is made
  // bigger), and how high the others are.
  double height(int s, int j) =>
      rawY[j] + cycle[j].v[s].y - sk.ankleOnFloor(pitch[s][j]);
  final band = c.n('floorBand', 0.035);
  final grounded = [
    for (var s = 0; s < 2; s++)
      [for (var j = 0; j < n; j++) height(s, j) < band],
  ];
  // Forward/back of the hips: a foot standing still on the floor moves the
  // hips, a foot sliding over it does not.
  double relVz(int s, int j) =>
      (cycle[(j + 1) % n].v[s].z - cycle[(j + n - 1) % n].v[s].z) / (2 * dt);
  final slideLimit = c.n('slideSpeed', 0.55);
  final vz = <double>[];
  for (var j = 0; j < n; j++) {
    final gl = grounded[0][j], gr = grounded[1][j];
    final a = relVz(0, j), b = relVz(1, j);
    if (gl && gr) {
      if ((a - b).abs() < slideLimit) {
        vz.add(-(a + b) / 2);
      } else {
        vz.add(a.abs() < b.abs() ? -a : -b);
      }
    } else if (gl || gr) {
      final v = gl ? a : b;
      vz.add(v.abs() < slideLimit ? -v : 0);
    } else {
      vz.add(0);
    }
  }
  var rootZ = <double>[0];
  for (var j = 1; j < n; j++) {
    rootZ.add(rootZ[j - 1] + (vz[j - 1] + vz[j]) / 2 * dt);
  }
  final driftZ = rootZ[n - 1] + (vz[n - 1] + vz[0]) / 2 * dt;
  final gZ = c.gain('travel', 1.0);
  rootZ = [for (var j = 0; j < n; j++) (rootZ[j] - driftZ * j / n) * gZ];
  // Stand over the middle of the feet.
  var midZ = 0.0;
  for (var j = 0; j < n; j++) {
    midZ += rootZ[j] + (cycle[j].v[0].z + cycle[j].v[1].z) / 2;
  }
  midZ /= n;
  rootZ = [for (final z in rootZ) z - midZ];

  // Ankle targets in the world, and the planted stretches.
  final gStep = c.gain('step', 1.25);
  final target = [
    for (var s = 0; s < 2; s++)
      [
        for (var j = 0; j < n; j++)
          Vector3(
            rootX[j] + cycle[j].v[s].x,
            sk.ankleOnFloor(pitch[s][j]) +
                math.max(0.0, height(s, j) - band * 0.4) * gStep,
            rootZ[j] + cycle[j].v[s].z,
          ),
      ],
  ];
  final plantSpeed = c.n('plantSpeed', 0.4);
  final planted = [
    for (var s = 0; s < 2; s++)
      [
        for (var j = 0; j < n; j++)
          () {
            if (!grounded[s][j]) return false;
            final d = target[s][(j + 1) % n] - target[s][(j + n - 1) % n];
            return math.sqrt(d.x * d.x + d.z * d.z) / (2 * dt) < plantSpeed;
          }(),
      ],
  ];
  for (var s = 0; s < 2; s++) {
    final p = planted[s];
    // Fill single gaps, drop single frames.
    for (var j = 0; j < n; j++) {
      if (!p[j] && p[(j + n - 1) % n] && p[(j + 1) % n] && grounded[s][j]) {
        p[j] = true;
      }
    }
    for (var j = 0; j < n; j++) {
      if (p[j] && !p[(j + n - 1) % n] && !p[(j + 1) % n]) p[j] = false;
    }
    if (c.j['plant'] == false) p.fillRange(0, n, false);
    if (p.every((x) => x)) {
      // Planted all the way round.
      var sum = Vector3.zero();
      for (final v in target[s]) {
        sum += v;
      }
      sum /= n.toDouble();
      for (var j = 0; j < n; j++) {
        target[s][j] = Vector3(sum.x, sk.ankleOnFloor(pitch[s][j]), sum.z);
      }
      continue;
    }
    if (!p.any((x) => x)) continue;
    // Runs of planted keys (round the loop).
    var start = 0;
    while (!(p[start] && !p[(start + n - 1) % n])) {
      start++;
    }
    final offsets = List<Vector3>.filled(n, Vector3.zero());
    final weight = List<double>.filled(n, 0);
    var j = start;
    var guard = 0;
    while (guard < n) {
      if (!p[j % n]) {
        j++;
        guard++;
        continue;
      }
      var len = 0;
      while (p[(j + len) % n] && len < n) {
        len++;
      }
      var sum = Vector3.zero();
      for (var q = 0; q < len; q++) {
        sum += target[s][(j + q) % n];
      }
      sum /= len.toDouble();
      for (var q = 0; q < len; q++) {
        final i = (j + q) % n;
        offsets[i] = Vector3(sum.x - target[s][i].x, 0, sum.z - target[s][i].z);
        weight[i] = 1;
      }
      // Ease in and out of the plant over the keys beside it.
      const ease = 2;
      for (var e = 1; e <= ease; e++) {
        final w = 1 - e / (ease + 1);
        final before = (j - e + n * 2) % n, after = (j + len - 1 + e) % n;
        final ob = offsets[j % n], oa = offsets[(j + len - 1) % n];
        if (!p[before] && w > weight[before]) {
          offsets[before] = ob * w;
          weight[before] = w;
        }
        if (!p[after] && w > weight[after]) {
          offsets[after] = oa * w;
          weight[after] = w;
        }
      }
      j += len;
      guard += len;
    }
    for (var i = 0; i < n; i++) {
      target[s][i] = target[s][i] + offsets[i];
      if (p[i]) target[s][i].y = sk.ankleOnFloor(pitch[s][i]);
    }
  }

  // ---- Solving the keys, and keeping her out of herself ----
  // Pushes found by the self-collision check, per key: the ankles (over
  // the floor), the knees' direction, the wrists and the elbows.
  List<List<Vector3>> zeros() => [
    for (var s = 0; s < 2; s++) [for (var j = 0; j < n; j++) Vector3.zero()],
  ];
  final ankleOff = zeros(), poleOff = zeros();
  final wristOff = zeros(), elbowOff = zeros();
  final rootYOut = List<double>.of(rootY);
  var worst = 0.0;
  final armA = sk.bind['lowerArmL']!.distanceTo(sk.bind['upperArmL']!);
  final armB = sk.bind['handL']!.distanceTo(sk.bind['lowerArmL']!);

  List<Key> build() {
    // The legs must reach: lower the hips where a foot on the floor is too
    // far, pull a foot in the air closer.
    final tg = [
      for (var s = 0; s < 2; s++)
        [for (var j = 0; j < n; j++) target[s][j] + ankleOff[s][j]],
    ];
    final ry = List<double>.of(rootY);
    final reach = sk.leg * c.n('reach', 0.985);
    final deficit = List<double>.filled(n, 0);
    for (var j = 0; j < n; j++) {
      for (var s = 0; s < 2; s++) {
        if (!grounded[s][j]) continue;
        final o = _rot(cycle[j].q[_qPelvis], sk.hipOffset[s == 0 ? 'L' : 'R']!);
        final h = Vector3(rootX[j], ry[j], rootZ[j]) + o;
        // (Before any push from the collision pass: a foot pushed aside
        // is pulled in by its leg rather than dropping the hips.)
        final at = planted[s][j] ? tg[s][j] : target[s][j];
        final dx = at.x - h.x, dz = at.z - h.z;
        final r2 = dx * dx + dz * dz;
        final maxDy = math.sqrt(math.max(0.0004, reach * reach - r2));
        final over = (h.y - at.y) - maxDy;
        if (over > deficit[j]) deficit[j] = over;
      }
    }
    var low = [
      for (var j = 0; j < n; j++)
        [
          deficit[(j + n - 1) % n],
          deficit[j],
          deficit[(j + 1) % n],
        ].reduce(math.max),
    ];
    low = _circSmooth(low, 1);
    for (var j = 0; j < n; j++) {
      ry[j] -= math.max(low[j], deficit[j]);
      rootYOut[j] = ry[j];
    }

    final keys = <Key>[];
    worst = 0.0;
    for (var j = 0; j < n; j++) {
      final f = cycle[j];
      final pelvis = f.q[_qPelvis];
      final chest = f.q[_qChest];
      final spine = slerp(pelvis, chest, 0.5);
      final head = f.q[_qHead];
      final neck = slerp(chest, head, 0.5);
      final rot = <String, (double, double, double)>{};
      void put(String name, Quaternion parent, Quaternion world) {
        rot[name] = toEuler(_inv(parent) * world);
      }

      put('hips', Quaternion.identity(), pelvis);
      put('spine', pelvis, spine);
      put('chest', spine, chest);
      put('neck', chest, neck);
      put('head', neck, head);
      final root = Vector3(rootX[j], ry[j], rootZ[j]);
      // Arms: as measured, unless a push asks for another place for the
      // wrist or the elbow; then the arm is solved again from the shoulder.
      final chestAt =
          root +
          _rot(pelvis, sk.bind['spine']! - sk.bind['hips']!) +
          _rot(spine, sk.bind['chest']! - sk.bind['spine']!);
      for (final (s, side, qa0, qf0) in [
        (0, 'L', f.q[_qUaL], f.q[_qFaL]),
        (1, 'R', f.q[_qUaR], f.q[_qFaR]),
      ]) {
        var qa = qa0, qf = qf0;
        if (wristOff[s][j].length2 > 0 || elbowOff[s][j].length2 > 0) {
          final sh =
              chestAt +
              _rot(chest, sk.bind['upperArm$side']! - sk.bind['chest']!);
          final d1 = _rot(qa0, Vector3(0, -1, 0));
          final d2 = _rot(qf0, Vector3(0, -1, 0));
          final elbow0 = sh + d1 * armA;
          var w = elbow0 + d2 * armB + wristOff[s][j];
          var d = (w - sh).length;
          final far = (armA + armB) * 0.999, near = (armA - armB).abs() + 0.03;
          if (d > far || d < near) {
            w = sh + _unit(w - sh, d1) * d.clamp(near, far);
            d = d.clamp(near, far);
          }
          final axis = _unit(w - sh, d1);
          final oldFwd = _rot(qa0, Vector3(0, 0, 1));
          final pole = _unit(
            _perp(elbow0 - sh + elbowOff[s][j], axis),
            _unit(_perp(-oldFwd, axis)),
          );
          final cosA = ((armA * armA + d * d - armB * armB) / (2 * armA * d))
              .clamp(-1.0, 1.0);
          final elbow =
              sh +
              axis * (armA * cosA) +
              pole * (armA * math.sqrt(1 - cosA * cosA));
          final n1 = _unit(elbow - sh, d1), n2 = _unit(w - elbow, d2);
          final bend = _perp(n2, n1);
          final rest = _unit(_perp(oldFwd, n1));
          final wgt = _smooth((bend.length - 0.15) / 0.3);
          final fwd = _unit(rest * (1 - wgt) + _unit(bend, rest) * wgt, rest);
          qa = _frame(-n1, fwd);
          final hinge = (-n1).cross(fwd);
          qf = _frame(-n2, _unit(_perp(hinge, -n2), hinge).cross(-n2));
        }
        put('upperArm$side', chest, qa);
        put('lowerArm$side', qa, qf);
      }
      final ankles = <Vector3>[];
      for (final (s, side) in [(0, 'L'), (1, 'R')]) {
        final h = root + _rot(pelvis, sk.hipOffset[side]!);
        var t2 = tg[s][j].clone();
        final a = sk.thigh[side]!.length, b = sk.shin[side]!.length;
        var d = (t2 - h).length;
        final far = (a + b) * 0.995;
        if (d > far) {
          worst = math.max(worst, d - far);
          t2 = h + (t2 - h) * (far / d);
          d = far;
        }
        d = math.max(d, (a - b).abs() + 0.02);
        ankles.add(t2);
        final axis = _unit(t2 - h, Vector3(0, -1, 0));
        final pole = _unit(
          _perp(f.v[2 + s] + poleOff[s][j], axis),
          _perp(_rot(pelvis, Vector3(0, 0, 1)), axis),
        );
        final cosA = ((a * a + d * d - b * b) / (2 * a * d)).clamp(-1.0, 1.0);
        final knee =
            h + axis * (a * cosA) + pole * (a * math.sqrt(1 - cosA * cosA));
        final thigh = _aim(sk.thigh[side]!, _unit(knee - h), pole);
        final shin = _aim(sk.shin[side]!, _unit(t2 - knee), pole);
        put('upperLeg$side', pelvis, thigh);
        put('lowerLeg$side', thigh, shin);
        // The foot: flat on the floor when planted, else as measured.
        final fq = f.q[s == 0 ? _qFootL : _qFootR];
        final e = toEuler(fq); // yaw in y
        final foot =
            Quaternion.axisAngle(Vector3(0, 1, 0), e.$2 * math.pi / 180) *
            Quaternion.axisAngle(Vector3(1, 0, 0), pitch[s][j]);
        put('foot$side', shin, foot);
      }
      keys.add(
        Key(
          (root.y - hipsY) / sk.size,
          root.x / sk.size,
          root.z / sk.size,
          rot,
          planted[0][j],
          planted[1][j],
          ankles,
        ),
      );
    }
    return keys;
  }

  var keys = build();
  final clipNotes = StringBuffer();
  if (puppet != null && shape != null && c.j['collide'] != false) {
    const margin = 0.009;
    int sideOf(String part) => part.endsWith('L') ? 0 : 1;
    bool isArm(String p) =>
        p.startsWith('hand') ||
        p.startsWith('foreArm') ||
        p.startsWith('elbow');
    // Checks every key and seven poses on the way to the next one (what
    // the player shows between keys); [each] gets the keys a hit belongs to.
    Map<String, double> scan(
      List<Key> ks,
      void Function(int, Hit, double)? each,
    ) {
      final deep = <String, double>{};
      for (var j = 0; j < n; j++) {
        final next = (j + 1) % n;
        for (var q = 0; q < 8; q++) {
          final u = q / 8;
          posePuppet(puppet, sk, ks[j]);
          if (u > 0) {
            final a = {
              for (final name in dataJoints)
                name: Quaternion.copy(puppet.joints[name]!.rotation),
            };
            final pa = puppet.joints['hips']!.position.clone();
            posePuppet(puppet, sk, ks[next]);
            for (final name in dataJoints) {
              final node = puppet.joints[name]!;
              node.rotation = slerp(a[name]!, node.rotation, u);
            }
            final hips = puppet.joints['hips']!;
            hips.position = pa + (hips.position - pa) * u;
          }
          for (final h in shape.check(jointWorlds(puppet.root), over: 0.002)) {
            deep[h.pair] = math.max(deep[h.pair] ?? 0, h.depth);
            if (each == null) continue;
            if (u > 0) {
              each(j, h, 1.2 * (1 - u));
              each(next, h, 1.2 * u);
            } else {
              each(j, h, 1);
            }
          }
        }
      }
      return deep;
    }

    String worstOf(Map<String, double> deep) {
      if (deep.isEmpty) return 'none';
      final e = deep.entries.reduce((p, q) => p.value >= q.value ? p : q);
      return '${e.key} ${(e.value * 100).toStringAsFixed(1)} cm';
    }

    // Pushes ease in and out over the keys beside them (a push that
    // jumps from key to key would itself swing the limb through her).
    void soften(List<Vector3> off, [List<bool>? fixed, double most = 0.3]) {
      final old = [for (final v in off) v.clone()];
      for (var j = 0; j < n; j++) {
        if (fixed != null && fixed[j]) continue;
        var v =
            old[(j + n - 1) % n] * 0.25 +
            old[j] * 0.5 +
            old[(j + 1) % n] * 0.25;
        // Never less than what the key itself needs.
        if (old[j].length > v.length) v = old[j];
        if (v.length > most) v = v * (most / v.length);
        off[j] = v;
      }
    }

    final before = scan(keys, null);
    var after = before;
    for (
      var iter = 0;
      iter < c.n('collideRounds', 200) && after.isNotEmpty;
      iter++
    ) {
      // Of all that is wrong at a key, the deepest of each kind is pushed
      // (the same fault shows as several overlapping pairs).
      final deepest = <(int, String), (Hit, double)>{};
      scan(keys, (j, h, share) {
        final kind = isArm(h.a) && isArm(h.b)
            ? 'arms'
            : isArm(h.a)
            ? '${h.a.startsWith('elbow') ? 'elbow' : 'arm'}${sideOf(h.a)}'
            : (h.a.startsWith('knee') || h.b.startsWith('knee'))
            ? 'knee'
            : 'leg';
        final amount = (h.depth + margin) * share;
        final old = deepest[(j, kind)];
        if (old == null || amount > old.$2) deepest[(j, kind)] = (h, amount);
      });
      deepest.forEach((key, value) {
        final j = key.$1;
        final (h, push) = value;
        final nh = _unit(
          Vector3(h.normal.x, 0, h.normal.z),
          Vector3(sideOf(h.a) == 0 ? 1 : -1, 0, 0),
        );
        if (isArm(h.a) && isArm(h.b)) {
          // Two arms through each other: each gives way.
          wristOff[sideOf(h.a)][j] += h.normal * (push * 0.6);
          wristOff[sideOf(h.b)][j] -= h.normal * (push * 0.6);
        } else if (isArm(h.a)) {
          final s = sideOf(h.a);
          if (h.a.startsWith('elbow')) {
            elbowOff[s][j] += h.normal * (push * 1.6);
            wristOff[s][j] += h.normal * (push * 0.9);
          } else if (h.a.startsWith('foreArm')) {
            wristOff[s][j] += h.normal * (push * 1.2);
            elbowOff[s][j] += h.normal * (push * 0.6);
          } else {
            wristOff[s][j] += h.normal * push;
          }
        } else {
          // Legs: the planted foot stays, the other gives way.
          final sa = sideOf(h.a), sb = sideOf(h.b);
          if (sa == sb) return;
          final pa = planted[sa][j], pb = planted[sb][j];
          final wa = pa && !pb ? 0.0 : (pb && !pa ? 1.0 : 0.5);
          final kneeA = h.a.startsWith('knee'), kneeB = h.b.startsWith('knee');
          if (kneeA) {
            poleOff[sa][j] += nh * (push * 4);
          } else {
            ankleOff[sa][j] += nh * (push * wa * 1.1);
          }
          if (kneeB) {
            poleOff[sb][j] -= nh * (push * 4);
          } else {
            ankleOff[sb][j] -= nh * (push * (1 - wa) * 1.1);
          }
        }
      });
      // A planted foot moves by the same amount for as long as it stands.
      for (var s = 0; s < 2; s++) {
        final p = planted[s];
        if (p.every((x) => x)) {
          var big = Vector3.zero();
          for (final v in ankleOff[s]) {
            if (v.length > big.length) big = v;
          }
          for (var j = 0; j < n; j++) {
            ankleOff[s][j] = big.clone();
          }
        } else if (p.any((x) => x)) {
          var j = 0;
          while (!(p[j] && !p[(j + n - 1) % n])) {
            j++;
          }
          var seen = 0;
          while (seen < n) {
            if (!p[j % n]) {
              j++;
              seen++;
              continue;
            }
            var len = 0;
            var big = Vector3.zero();
            while (p[(j + len) % n] && len < n) {
              final v = ankleOff[s][(j + len) % n];
              if (v.length > big.length) big = v;
              len++;
            }
            for (var q = 0; q < len; q++) {
              ankleOff[s][(j + q) % n] = big.clone();
            }
            j += len;
            seen += len;
          }
        }
        // Ease in and out over the keys beside a push.
        soften(ankleOff[s], p, 0.16);
        soften(poleOff[s], null, 1.2);
        soften(wristOff[s]);
        soften(elbowOff[s]);
      }
      keys = build();
      after = scan(keys, null);
      after.removeWhere((k, v) => v < 0.004);
    }
    after = scan(keys, null);
    clipNotes.write(
      '\n  self-collision: before ${worstOf(before)} '
      '(${before.values.where((v) => v > 0.01).length} pairs over 1 cm), '
      'after ${worstOf(after)}',
    );
  }

  String flags(List<bool> l) => l.map((b) => b ? '#' : '.').join();
  final notes =
      '${c.id}: dancer ${c.dancer}, from '
      '${(t.start + cyc.t0 / t.fps).toStringAsFixed(2)} s, '
      '${cyc.count} x ${(cyc.period / t.fps).toStringAsFixed(3)} s '
      '(${(cyc.period / beatFrames).toStringAsFixed(2)} beats), seam cost '
      '${cyc.cost.toStringAsFixed(3)}, hips y '
      '${rootYOut.reduce(math.min).toStringAsFixed(2)}..'
      '${rootYOut.reduce(math.max).toStringAsFixed(2)}, out of reach '
      '${worst.toStringAsFixed(3)}\n  L ${flags(planted[0])}  ground '
      '${flags(grounded[0])}\n  R ${flags(planted[1])}  ground '
      '${flags(grounded[1])}';
  return Result(c, cyc, keys, outBeats, '$notes$clipNotes');
}

/// A square round the dancer over the cycle, in pixels.
List<int> _box(Track t, Cycle c) {
  var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
  for (var f = c.t0.floor(); f <= (c.t0 + c.period).ceil(); f++) {
    for (final p in t.image[f]) {
      x0 = math.min(x0, p[0]);
      x1 = math.max(x1, p[0]);
      y0 = math.min(y0, p[1]);
      y1 = math.max(y1, p[1]);
    }
  }
  final half = math.max(x1 - x0, y1 - y0) * 0.6;
  final cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  return [
    (cx - half).round(),
    (cy - half).round(),
    (cx + half).round(),
    (cy + half).round(),
  ];
}

String _num(double v) {
  final s = v.toStringAsFixed(1);
  return s == '-0.0'
      ? '0'
      : (s.endsWith('.0') ? s.substring(0, s.length - 2) : s);
}

String encode(Result r) {
  final b = StringBuffer();
  for (final k in r.keys) {
    b.write(
      '${k.lift.toStringAsFixed(3)} ${k.slideX.toStringAsFixed(3)} '
      '${k.slideZ.toStringAsFixed(3)}',
    );
    for (final j in dataJoints) {
      final e = k.rot[j]!;
      b.write(' ${_num(e.$1)} ${_num(e.$2)} ${_num(e.$3)}');
    }
    b.writeln(' ${k.plantL ? 1 : 0}${k.plantR ? 1 : 0}');
  }
  return b.toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const stepsArg = String.fromEnvironment('STEPS');
  const out = String.fromEnvironment(
    'OUT',
    defaultValue: 'lib/src/moves_dance_data.dart',
  );
  const only = String.fromEnvironment('ONLY');

  test('retarget', () async {
    expect(stepsArg, isNotEmpty, reason: '--dart-define=STEPS=steps.json');
    final b = await buildFacet(juno);
    final sk = Skeleton(
      b.model.bindJoints,
      FacetCharacter.liftRef,
      toe: juno.footLen * 0.66,
      heel: juno.footLen * 0.3,
    );
    final shape = BodyShape.facet(juno)..calibrate(jointWorlds(b.root));

    // Moves already in the data file stay unless they are made again.
    final blocks = <String, String>{};
    final order = <String>[];
    final file = File(out);
    if (file.existsSync()) {
      final re = RegExp(
        r"  '(\w+)': \(\n    '[^\n]*',\n    \d+,\n    r'''\n[\s\S]*?''',\n  \),\n",
      );
      for (final m in re.allMatches(file.readAsStringSync())) {
        blocks[m[1]!] = m[0]!;
        order.add(m[1]!);
      }
    }
    final cycles = <String, dynamic>{};
    for (final path in stepsArg.split(',')) {
      final cfg = jsonDecode(File(path).readAsStringSync()) as Map;
      final dir = (cfg['dir'] ?? '${File(path).parent.path}/steps') as String;
      final bpm = (cfg['bpm'] as num).toDouble();
      final cycFile = File('${File(path).parent.path}/cycles.json');
      final known = cycFile.existsSync()
          ? jsonDecode(cycFile.readAsStringSync()) as Map<String, dynamic>
          : <String, dynamic>{};
      for (final s in cfg['steps'] as List) {
        final c = StepCfg((s as Map).cast<String, dynamic>(), dir);
        if (c.j['skip'] == true) continue;
        if (only.isNotEmpty && !only.split(',').contains(c.id)) continue;
        final t = Track(
          jsonDecode(File('$dir/${c.file}_${c.dancer}.json').readAsStringSync())
              as Map<String, dynamic>,
        );
        final stepBpm = c.n('bpm', bpm);
        if (const bool.fromEnvironment('SCAN')) {
          // Which cycle lengths fit this step, for either dancer.
          final names = [
            for (final f in Directory(dir).listSync())
              if (f.path.contains('/${c.file}_') && f.path.endsWith('.json'))
                f.path.substring(f.path.lastIndexOf('_') + 1).split('.').first,
          ]..sort();
          for (final d in names) {
            final tr = Track(
              jsonDecode(File('$dir/${c.file}_$d.json').readAsStringSync())
                  as Map<String, dynamic>,
            );
            final line = StringBuffer('${c.id.padRight(15)} $d');
            for (final beats in [1, 2, 4, 8]) {
              for (final count in [1, 2]) {
                try {
                  final cy = findCycle(
                    tr,
                    StepCfg({...c.j, 'beats': beats, 'cycles': count}, dir),
                    tr.fps * 60 / stepBpm,
                  );
                  if (cy.count != count) continue;
                  line.write(
                    '  ${beats}b x$count ${cy.cost.toStringAsFixed(3)}'
                    '@${(tr.start + cy.t0 / tr.fps).toStringAsFixed(1)}',
                  );
                } on StateError {
                  // No room.
                }
              }
            }
            // ignore: avoid_print
            print(line);
          }
          continue;
        }
        final r = retarget(
          t,
          c,
          sk,
          t.fps * 60 / stepBpm,
          puppet: b,
          shape: shape,
        );
        // Check on the real puppet: the keys put the ankles where meant.
        var err = 0.0;
        for (final k in r.keys) {
          for (final name in dataJoints) {
            final e = k.rot[name]!;
            b.joints[name]!.rotation = euler(e.$1, e.$2, e.$3);
          }
          b.joints['hips']!.position = Vector3(
            k.slideX * sk.size,
            sk.hipsY + k.lift * sk.size,
            k.slideZ * sk.size,
          );
          final at = <String, Vector3>{};
          b.root.visit(Matrix4.identity(), (n, w) {
            if (n.name.isNotEmpty && n.mesh == null) {
              at[n.name] = w.getTranslation();
            }
          });
          err = math.max(err, (at['footL']! - k.ankles[0]).length);
          err = math.max(err, (at['footR']! - k.ankles[1]).length);
        }
        // ignore: avoid_print
        print('${r.notes}\n  ankles off by up to ${err.toStringAsFixed(4)} m');
        if (!order.contains(c.id)) order.add(c.id);
        blocks[c.id] =
            "  '${c.id}': (\n    '${c.label}',\n    ${r.beats},\n    r'''\n"
            "${encode(r)}''',\n  ),\n";
        known[c.id] = {
          'file': c.file,
          'dancer': c.dancer,
          'start': t.start + r.cycle.t0 / t.fps,
          'period': r.cycle.period / t.fps,
          'count': r.cycle.count,
          'fps': t.fps,
          'frames': (r.cycle.period).round(),
          'beats': r.beats,
          'video': cfg['video'],
          'box': _box(t, r.cycle),
        };
      }
      cycFile.writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert(known),
      );
      cycles.addAll(known);
    }
    final sb = StringBuffer()
      ..writeln('// GENERATED by tool/mocap_retarget_test.dart (see')
      ..writeln('// tool/MOCAP.md): dance steps measured from reference')
      ..writeln('// videos and fitted to our skeleton. Do not edit the')
      ..writeln('// numbers by hand: change the step settings and run the')
      ..writeln('// tool again, or polish in moves_dance.dart.')
      ..writeln('//')
      ..writeln('// Per move: label, beats, and one line per key (the keys')
      ..writeln('// are evenly spaced over the loop): lift, slide x, slide')
      ..writeln('// z, then x y z degrees of')
      ..writeln('// ${dataJoints.take(8).join(' ')}')
      ..writeln('// ${dataJoints.skip(8).join(' ')},')
      ..writeln('// then which feet are planted (left, right).')
      ..writeln('const danceData = <String, (String, int, String)>{');
    for (final id in order) {
      sb.write(blocks[id]);
    }
    sb.writeln('};');
    file.writeAsStringSync(sb.toString());
    b.dispose();
  }, timeout: const Timeout(Duration(minutes: 20)));
}
