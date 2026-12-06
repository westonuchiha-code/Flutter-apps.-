// Copied unchanged from apps/puppet_stage/lib/src/spacing.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// Room between the arms and the body. A move is posed, or measured, on
// one figure; on another (a kid with short arms and a wide jacket) the
// same angles put a fore arm through the stomach or a hand inside the
// hip. Here every key of a clip is checked on the figure it is built
// for: the elbow, the fore arm, the wrist and the hand keep a small
// distance from the hips, the belly, the chest, the head and the legs,
// each as wide as that figure really is (measured from its own skin).
// Where a key breaks that, the arm is turned out at the shoulder and the
// elbow just far enough, the way a hand slides out along what it rests
// on: a hand on the hip ends up on the hip's surface, crossed arms lie on
// the chest. What already touches when the figure simply stands (a
// chunky body's arms on its sides) is left alone.
//
// Arms against each other are not changed (a clap, crossed arms and
// folded hands are meant to touch), nor are the legs (the feet are
// planted).
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';

/// A part of the trunk as wide as its skin: half widths to the side, to
/// the front and to the back, between two heights, all in its joint's
/// own space.
class _Slab {
  _Slab(this.joint, this.rx, this.front, this.back, this.y0, this.y1);
  final String joint;
  final double rx, front, back, y0, y1;
}

class _Room {
  final slabs = <_Slab>[];
  Vector3? headCentre;
  double headR = 0;
  double arm = 0.035, hand = 0.08, thigh = 0.07, shin = 0.05;
  double size = 1;

  /// What each point already overlaps standing (side, point, obstacle):
  /// how deep, and which way out of it.
  final resting = <String, (double, Vector3)>{};

  /// How much of [depth] (found pushing out along [out]) is more than the
  /// point [key] is in standing: what it rests in is forgiven only where
  /// it meets the body from the same side as at rest (an arm hanging in a
  /// wide jacket's side is not free to lie in its front).
  double over(String key, double depth, Vector3 out) {
    final r = resting[key];
    if (r == null) return depth;
    final same = ((r.$2.dot(out) - 0.6) / 0.3).clamp(0.0, 1.0);
    return depth - r.$1 * same;
  }
}

final _rooms = Expando<_Room>();

Map<String, Matrix4> _worlds(Node root) {
  final out = <String, Matrix4>{};
  for (final child in root.children) {
    child.visit(Matrix4.identity(), (n, w) {
      if (n.name.isNotEmpty) out[n.name] = w.clone();
    });
  }
  return out;
}

double _part(List<double> v, double share) {
  if (v.isEmpty) return 0;
  v.sort();
  return v[((v.length - 1) * share).round()];
}

/// Measures [root]'s body (standing at rest) from its skinned meshes.
_Room _measure(Node root, Map<String, Matrix4> rest) {
  final room = _Room();
  final hips = rest['hips'];
  if (hips == null) return room;
  room.size = hips.getTranslation().y / 0.865;
  final byJoint = <String, List<Vector3>>{};
  for (final n in root.children) {
    final skin = n.skin;
    if (skin == null || n.mesh == null || n.name.contains('hair')) continue;
    final p = skin.bindPositions;
    for (var v = 0; v < p.length ~/ 3; v++) {
      var best = 0;
      for (var k = 1; k < 4; k++) {
        if (skin.weights[v * 4 + k] > skin.weights[v * 4 + best]) best = k;
      }
      if (skin.weights[v * 4 + best] < 0.55) continue;
      final joint = skin.joints[skin.jointIndices[v * 4 + best]].name;
      (byJoint[joint] ??= []).add(
        Vector3(p[v * 3], p[v * 3 + 1], p[v * 3 + 2]),
      );
    }
  }
  double toAxis(Vector3 p, Vector3 a, Vector3 b) {
    final ab = b - a, t = ((p - a).dot(ab) / ab.length2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).length;
  }

  double limb(String from, String to, double share, double or) {
    final a = rest[from]?.getTranslation(), b = rest[to]?.getTranslation();
    final verts = byJoint[from];
    if (a == null || b == null || verts == null || verts.length < 6) return or;
    return _part([for (final v in verts) toAxis(v, a, b)], share);
  }

  final s = room.size;
  room
    ..arm = limb('lowerArmL', 'handL', 0.6, 0.035 * s)
    ..thigh = limb('upperLegL', 'lowerLegL', 0.6, 0.07 * s)
    ..shin = limb('lowerLegL', 'footL', 0.6, 0.05 * s);
  final hand = rest['handL']?.getTranslation();
  final handVerts = byJoint['handL'];
  if (hand != null && handVerts != null && handVerts.length > 5) {
    room.hand = _part([for (final v in handVerts) (v - hand).length], 0.9);
  } else {
    room.hand = 0.08 * s;
  }
  for (final joint in ['hips', 'spine', 'chest']) {
    final w = rest[joint];
    final verts = byJoint[joint];
    if (w == null || verts == null || verts.length < 8) continue;
    final back = Matrix4.inverted(w);
    var local = [for (final v in verts) back.transformed3(v)];
    var widest = double.infinity;
    if (joint == 'chest') {
      // Not the shoulders: the arms hang from there.
      final shoulder = rest['upperArmL'];
      if (shoulder != null) {
        final x = back.transformed3(shoulder.getTranslation()).x.abs();
        local = [
          for (final v in local)
            if (v.x.abs() < x * 0.9) v,
        ];
        widest = x - room.arm * 0.6;
      }
    }
    if (local.length < 8) continue;
    room.slabs.add(
      _Slab(
        joint,
        math.min(_part([for (final v in local) v.x.abs()], 0.95), widest),
        _part([for (final v in local) v.z], 0.95),
        _part([for (final v in local) -v.z], 0.95),
        _part([for (final v in local) v.y], 0.03),
        _part([for (final v in local) v.y], 0.97),
      ),
    );
  }
  final head = rest['head'];
  final headVerts = byJoint['head'];
  if (head != null && headVerts != null && headVerts.length > 8) {
    final back = Matrix4.inverted(head);
    final local = [for (final v in headVerts) back.transformed3(v)];
    final c = Vector3.zero();
    for (final v in local) {
      c.add(v);
    }
    c.scale(1 / local.length);
    room
      ..headCentre = c
      ..headR = _part([for (final v in local) (v - c).length], 0.75);
  }
  return room;
}

/// How deep a ball at [p] (radius [r]) is in each part of the body as
/// posed in [w], with the way out of it.
List<(String, double, Vector3)> _depths(
  _Room room,
  Map<String, Matrix4> w,
  Vector3 p,
  double r, {
  required bool head,
  bool legs = true,
}) {
  final out = <(String, double, Vector3)>[];
  for (final slab in room.slabs) {
    final m = w[slab.joint];
    if (m == null) continue;
    final k = m.getColumn(0).xyz.length;
    final q = Matrix4.inverted(m).transformed3(p);
    final rl = r / k;
    final inY = math.min(q.y - (slab.y0 - rl), slab.y1 + rl - q.y);
    if (inY <= 0) continue;
    final a = slab.rx + rl, b = (q.z >= 0 ? slab.front : slab.back) + rl;
    final g = math.sqrt(q.x * q.x / (a * a) + q.z * q.z / (b * b));
    if (g >= 1) continue;
    final flat = math.sqrt(q.x * q.x + q.z * q.z);
    final dir = g < 1e-6
        ? Vector3(1, 0, 0)
        : (Vector3(q.x / (a * a), 0, q.z / (b * b))..normalize());
    final depth =
        (g < 1e-6 ? a : flat * (1 / g - 1)) * (inY / rl).clamp(0.0, 1.0) * k;
    final n = m.transformed3(dir) - m.transformed3(Vector3.zero());
    out.add((slab.joint, depth, n..normalize()));
  }
  final centre = room.headCentre, hm = w['head'];
  if (head && centre != null && hm != null) {
    final c = hm.transformed3(centre);
    final k = hm.getColumn(0).xyz.length;
    final d = (p - c).length;
    final depth = room.headR * k + r - d;
    if (depth > 0 && d > 1e-6) out.add(('head', depth, (p - c) / d));
  }
  for (final side in legs ? ['L', 'R'] : const <String>[]) {
    for (final (from, to, rad) in [
      ('upperLeg$side', 'lowerLeg$side', room.thigh),
      ('lowerLeg$side', 'foot$side', room.shin),
    ]) {
      final a = w[from]?.getTranslation(), b = w[to]?.getTranslation();
      if (a == null || b == null) continue;
      final ab = b - a;
      final t = ((p - a).dot(ab) / ab.length2).clamp(0.0, 1.0);
      final c = a + ab * t;
      final d = (p - c).length;
      final depth = rad + r - d;
      if (depth <= 0) continue;
      // The way out of a leg is to its outside: straight from the bone a
      // hand near it would be sent now to the front, now to the back.
      final hips = w['hips'];
      final outside = hips == null
          ? Vector3.zero()
          : (hips.getColumn(0).xyz..normalize()) * (side == 'L' ? 1.0 : -1.0);
      final n =
          (d > 1e-6 ? (p - c) / d : Vector3.zero()) +
          outside * (1.5 * (1 - d / rad).clamp(0.0, 1.0));
      if (n.length > 1e-6) out.add((from, depth, n..normalize()));
    }
  }
  return out;
}

/// The points of an arm that are kept clear, each with its radius: the
/// elbow, along the fore arm, the wrist and the middle of the hand.
List<(Vector3, double)> _points(
  _Room room,
  Vector3 elbow,
  Vector3 wrist,
  double gap,
) {
  final along = wrist - elbow;
  final dir = along.normalized();
  return [
    (elbow, room.arm * 1.1 + gap),
    (elbow + along * 0.4, room.arm + gap),
    (elbow + along * 0.75, room.arm + gap),
    (wrist, room.arm + gap),
    (wrist + dir * (room.hand * 0.7), room.arm * 1.05 + gap),
  ];
}

/// Notes what the arms already overlap when the figure just stands.
void _standing(_Room room, Map<String, Matrix4> rest) {
  if (room.resting.isNotEmpty) return;
  room.resting['-'] = (0, Vector3.zero());
  final gap = 0.012 * room.size;
  for (final side in ['L', 'R']) {
    final e = rest['lowerArm$side']?.getTranslation();
    final w = rest['hand$side']?.getTranslation();
    if (e == null || w == null) continue;
    for (final (i, (p, r)) in _points(room, e, w, gap).indexed) {
      for (final (part, depth, out) in _depths(room, rest, p, r, head: true)) {
        room.resting['$side$i$part'] = (depth, out);
      }
    }
  }
}

/// How far (metres) the arms of the figure under [root] are inside its
/// body as it is posed now, and where ('L3 chest': the left arm's fourth
/// point in the chest), beyond what they are standing at rest. For the
/// test of the rule; [spaceArms] must have measured the figure (any clip
/// built for it has).
(double, String) armOverlap(Node root, {bool head = true, bool legs = true}) {
  final room = _rooms[root];
  if (room == null || room.slabs.isEmpty) return (0, '');
  final w = _worlds(root);
  var worst = 0.0, where = '';
  for (final side in ['L', 'R']) {
    final e = w['lowerArm$side']?.getTranslation();
    final h = w['hand$side']?.getTranslation();
    if (e == null || h == null) continue;
    for (final (k, (p, r)) in _points(room, e, h, 0).indexed) {
      for (final (part, depth, out) in _depths(
        room,
        w,
        p,
        r,
        head: head,
        legs: legs,
      )) {
        final over = room.over('$side$k$part', depth, out);
        if (over > worst) (worst, where) = (over, '$side$k $part');
      }
    }
  }
  return (worst, where);
}

Quaternion _rotationOf(Matrix4 m) {
  final r = m.getRotation();
  final k = r.getColumn(0).length;
  if (k > 0) r.scale(1 / k);
  return Quaternion.fromRotation(r)..normalize();
}

// (Quaternion.rotated turns the other way round from the matrix a node
// builds of the same quaternion)
Vector3 _about(Vector3 p, Vector3 pivot, Quaternion q) =>
    pivot + q.asRotationMatrix().transformed(p - pivot);

/// Gives the arms of every key of [clip] ([count] keys) room from the
/// body of the figure under [root] (see the top of this file). [toRest]
/// puts the figure in its resting pose. [head]: false for a move whose
/// hand belongs at the face; [legs]: false for one whose hands lie on the
/// legs. Returns whether any key was changed.
bool spaceArms(
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest, {
  bool head = true,
  bool legs = true,
}) {
  if (count < 1 || joints['hips'] == null) return false;
  Channel? turning(Node? n) {
    if (n == null) return null;
    for (final ch in clip.channels) {
      if (ch.target == n && ch.path == AnimPath.rotation) return ch;
    }
    return null;
  }

  final arms = [
    for (final side in ['L', 'R'])
      if (joints['upperArm$side'] != null &&
          joints['lowerArm$side'] != null &&
          joints['hand$side'] != null &&
          turning(joints['upperArm$side']) != null)
        side,
  ];
  if (arms.isEmpty) return false;
  final was = {for (final e in joints.entries) e.key: e.value.rotation.clone()};
  final at = joints['hips']!.position.clone();
  var room = _rooms[root];
  toRest();
  final rest = _worlds(root);
  if (room == null) {
    room = _measure(root, rest);
    _rooms[root] = room;
  }
  if (room.slabs.isEmpty) {
    for (final e in was.entries) {
      joints[e.key]!.rotation = e.value;
    }
    joints['hips']!.position = at;
    return false;
  }
  final gap = 0.012 * room.size;
  List<(Vector3, double)> points(Vector3 elbow, Vector3 wrist) =>
      _points(room!, elbow, wrist, gap);
  _standing(room, rest);
  var changed = false;
  final loop = clip.loop && count > 2;
  final n = loop ? count - 1 : count;
  for (final side in arms) {
    final upper = joints['upperArm$side']!, lower = joints['lowerArm$side']!;
    final upperTurn = turning(upper)!, lowerTurn = turning(lower);
    final shoulderFix = List.generate(count, (_) => Quaternion.identity());
    final foreFix = List.generate(count, (_) => Quaternion.identity());
    final upperWas = <Quaternion>[], lowerWas = <Quaternion>[];
    final upperWorld = <Quaternion>[], lowerWorld = <Quaternion>[];
    var any = false;
    for (var i = 0; i < count; i++) {
      clip.apply(upperTurn.times[i]);
      final w = _worlds(root);
      upperWas.add(upper.rotation.clone());
      lowerWas.add(lower.rotation.clone());
      upperWorld.add(_rotationOf(w['upperArm$side']!));
      lowerWorld.add(_rotationOf(w['lowerArm$side']!));
      final shoulder = w['upperArm$side']!.getTranslation();
      var elbow = w['lowerArm$side']!.getTranslation();
      var wrist = w['hand$side']!.getTranslation();
      var cs = Quaternion.identity(), cf = Quaternion.identity();
      var bestCs = cs, bestCf = cf, best = double.infinity;
      // The other fore arm and hand: an arm given room from the body is
      // not sent into them (what the two arms overlap as posed stays).
      final other = side == 'L' ? 'R' : 'L';
      final oe = w['lowerArm$other']?.getTranslation();
      final ow = w['hand$other']?.getTranslation();
      final ot = oe == null || ow == null
          ? null
          : ow + (ow - oe).normalized() * room.hand;
      (double, Vector3) inOther(Vector3 p, double r) {
        if (oe == null || ot == null) return (0, Vector3.zero());
        final ab = ot - oe;
        final t = ((p - oe).dot(ab) / ab.length2).clamp(0.0, 1.0);
        final c = oe + ab * t;
        final d = (p - c).length;
        return (room!.arm + r - d, d > 1e-6 ? (p - c) / d : Vector3.zero());
      }

      final posed = [
        for (final (p, r) in points(elbow, wrist))
          math.max(0.0, inOther(p, r).$1),
      ];
      for (var step = 0; step < 24; step++) {
        var worst = 0.003 * room.size;
        Vector3? out, where;
        var which = 0;
        for (final (k, (p, r)) in points(elbow, wrist).indexed) {
          for (final (part, depth, normal) in _depths(
            room,
            w,
            p,
            r,
            head: head,
            legs: legs,
          )) {
            final over = room.over('$side$k$part', depth, normal);
            if (over > worst) (worst, out, where, which) = (over, normal, p, k);
          }
          if (k > 0 && step > 0) {
            final (depth, normal) = inOther(p, r);
            final over = depth - posed[k];
            if (over > worst) (worst, out, where, which) = (over, normal, p, k);
          }
        }
        // (the best of the steps is kept: an arm caught between two
        // parts can be pushed from one into the other)
        if (out == null || where == null) {
          (bestCs, bestCf) = (cs, cf);
          break;
        }
        if (worst < best) (best, bestCs, bestCf) = (worst, cs, cf);
        if (step == 23) break;
        Quaternion? turn(Vector3 pivot, double share, double most) {
          final arm = where! - pivot;
          final axis = arm.cross(out!);
          if (axis.length < 1e-6 || arm.length < 1e-4) return null;
          return Quaternion.axisAngle(
            axis.normalized(),
            math.min(worst * share / arm.length, most),
          );
        }

        final s = turn(shoulder, which == 0 ? 1.0 : 0.5, 0.07);
        if (s != null) {
          elbow = _about(elbow, shoulder, s);
          wrist = _about(wrist, shoulder, s);
          where = _about(where, shoulder, s);
          cs = s * cs;
          cf = s * cf;
        }
        if (which > 0 && lowerTurn != null) {
          final e = turn(elbow, 0.7, 0.12);
          if (e != null) {
            wrist = _about(wrist, elbow, e);
            cf = e * cf;
          }
        }
        any = true;
      }
      shoulderFix[i] = bestCs;
      foreFix[i] = bestCf;
    }
    if (!any) continue;
    changed = true;
    // Eased over the keys either side, so the arm does not twitch where
    // it starts to be moved.
    Quaternion eased(List<Quaternion> q, int i) {
      Quaternion get(int j) =>
          q[loop ? (j % n + n) % n : j.clamp(0, count - 1)];
      final a = get(i - 1), b = get(i), c = get(i + 1);
      double dot(Quaternion p) => p.x * b.x + p.y * b.y + p.z * b.z + p.w * b.w;
      final sa = dot(a) < 0 ? -1.0 : 1.0, sc = dot(c) < 0 ? -1.0 : 1.0;
      final mean = Quaternion(
        sa * a.x + 2 * b.x + sc * c.x,
        sa * a.y + 2 * b.y + sc * c.y,
        sa * a.z + 2 * b.z + sc * c.z,
        sa * a.w + 2 * b.w + sc * c.w,
      )..normalize();
      // (a key keeps all the room it needed: only its neighbours ease)
      return mean.w.abs() < b.w.abs() ? mean : b;
    }

    void write(Float32List values, int i, Quaternion q) {
      values[i * 4] = q.x;
      values[i * 4 + 1] = q.y;
      values[i * 4 + 2] = q.z;
      values[i * 4 + 3] = q.w;
    }

    // (twice: the room is given and taken away over a few keys)
    var sf = shoulderFix, ff = foreFix;
    for (var pass = 0; pass < 2; pass++) {
      sf = [for (var i = 0; i < count; i++) eased(sf, i)];
      ff = [for (var i = 0; i < count; i++) eased(ff, i)];
    }
    for (var i = 0; i < count; i++) {
      final k = loop && i == count - 1 ? 0 : i;
      final cs = sf[k], cf = ff[k];
      // Parent's world turn, from the joint's own before and after.
      final uw = upperWorld[k], lw = lowerWorld[k];
      final newUpperWorld = cs * uw;
      write(
        upperTurn.values,
        i,
        (upperWas[k] * uw.inverted() * newUpperWorld)..normalize(),
      );
      if (lowerTurn != null) {
        write(
          lowerTurn.values,
          i,
          (newUpperWorld.inverted() * (cf * lw))..normalize(),
        );
      }
    }
  }
  for (final e in was.entries) {
    joints[e.key]!.rotation = e.value;
  }
  joints['hips']!.position = at;
  return changed;
}
