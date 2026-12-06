// Mechanical faults of measured motion, found on a played clip: a limb
// that flips or twists round its own length in a moment (the tracker lost
// which way an elbow or a knee pointed), an elbow or knee bending the
// wrong way, an arm swung round behind the back past what a shoulder
// does, and a joint that jumps (a lost or slipping landmark).
//
// Every check is on the real figure, sampled at 60 frames a second:
//  * twist: how far a bone turns about its own length (relative to its
//    parent) within a tenth of a second while its direction hardly
//    moves; an arm rolls a little in a dance, never half a turn;
//  * pole: which way a bent elbow or knee points (round the line from the
//    shoulder to the wrist, the hip to the ankle) turning over within a
//    tenth of a second;
//  * knee: a knee bent backwards (the shin in front of the thigh's line);
//  * behind: an upper arm more than [behindLimit] degrees behind the
//    chest's side-to-side plane;
//  * jump: a joint's speed changing faster than any person's does
//    ([jumpLimit] degrees a second, per frame).
import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';

const twistLimit = 75.0;
const poleLimit = 100.0;
const kneeLimit = 0.3;
const behindLimit = 62.0;
const jumpLimit = 2400.0;

class Fault {
  Fault(this.kind, this.joint, this.time, this.size);
  final String kind, joint;
  final double time, size;

  @override
  String toString() =>
      '$kind $joint ${size.toStringAsFixed(kind == 'knee' ? 2 : 0)} '
      'at ${time.toStringAsFixed(2)} s';
}

const _limbs = ['upperArmL', 'lowerArmL', 'upperArmR', 'lowerArmR'];
const _legs = ['upperLegL', 'lowerLegL', 'upperLegR', 'lowerLegR'];

double _deg(double r) => r * 180 / math.pi;

/// Angle (degrees) of the turn [q], and its part about the unit [axis].
(double, double) _turn(Quaternion q, Vector3 axis) {
  final s = q.w < 0 ? -1.0 : 1.0;
  final v = Vector3(q.x, q.y, q.z) * s;
  final w = q.w * s;
  final all = 2 * math.atan2(v.length, w);
  final tw = 2 * math.atan2(v.dot(axis), w);
  return (_deg(all), _deg(tw));
}

/// Plays [clip] of [m] on [c] and lists what is wrong, worst of each kind
/// and joint first (one fault per kind and joint).
List<Fault> scanClip(
  Move m,
  AnimationClip clip,
  Character c, {
  int fps = 60,
  bool all = false,
}) {
  final n = (m.duration * fps).round();
  final locals = <Map<String, Quaternion>>[];
  final worlds = <Map<String, Matrix4>>[];
  for (var i = 0; i < n; i++) {
    restPose(c);
    clip.apply(m.duration * i / n);
    locals.add({
      for (final j in [..._limbs, ..._legs])
        j: Quaternion.copy(c.joints[j]!.rotation),
    });
    final w = <String, Matrix4>{};
    for (final child in c.root.children) {
      child.visit(Matrix4.identity(), (nd, mw) {
        if (nd.name.isNotEmpty) w[nd.name] = mw.clone();
      });
    }
    worlds.add(w);
  }
  final worst = <String, Fault>{};
  void note(String kind, String joint, int i, double size) {
    final k = '$kind $joint';
    if (size > (worst[k]?.size ?? 0)) {
      worst[k] = Fault(kind, joint, m.duration * i / n, size);
    }
  }

  final win = math.max(2, fps ~/ 10);
  final dt = m.duration / n;
  // Twist about the bone, within a tenth of a second.
  for (final j in [..._limbs, ..._legs]) {
    for (var i = 0; i < n; i++) {
      final a = locals[i][j]!, b = locals[(i + win) % n][j]!;
      final axis = a.asRotationMatrix().transformed(Vector3(0, -1, 0))
        ..normalize();
      final (whole, tw) = _turn(b * a.conjugated(), axis);
      final swing = math.sqrt(math.max(0, whole * whole - tw * tw));
      if (all || tw.abs() > twistLimit && swing < tw.abs() * 0.8) {
        note('twist', j, i, tw.abs());
      }
    }
  }
  // Which way the elbows and knees point, and backward knees.
  Vector3 at(int i, String j) => worlds[i][j]!.getTranslation();
  for (final (side, top, mid, end, isArm) in [
    ('L', 'upperArmL', 'lowerArmL', 'handL', true),
    ('R', 'upperArmR', 'lowerArmR', 'handR', true),
    ('L', 'upperLegL', 'lowerLegL', 'footL', false),
    ('R', 'upperLegR', 'lowerLegR', 'footR', false),
  ]) {
    (Vector3, double)? pole(int i) {
      final s = at(i, top), e = at(i, mid), w = at(i, end);
      final line = w - s;
      if (line.length < 1e-6) return null;
      final u = line.normalized();
      final off = (e - s) - u * (e - s).dot(u);
      final a = (e - s).normalized(), f = (w - e).normalized();
      final bend = _deg(math.acos(a.dot(f).clamp(-1.0, 1.0)));
      return (off.normalized(), bend);
    }

    for (var i = 0; i < n; i++) {
      final p = pole(i), q = pole((i + win) % n);
      if (p == null || q == null) continue;
      if (p.$2 > 25 && q.$2 > 25) {
        final ang = _deg(math.acos(p.$1.dot(q.$1).clamp(-1.0, 1.0)));
        if (all || ang > poleLimit) note('pole', mid, i, ang);
      }
      if (!isArm && p.$2 > 12) {
        // The shin in the thigh's own frame: a bending knee sends it back
        // (-z); forward means the knee bends the wrong way.
        final thigh = worlds[i][top]!;
        final shin = Matrix4.inverted(thigh).transformed3(at(i, end)) -
            Matrix4.inverted(thigh).transformed3(at(i, mid));
        final fwd = shin.normalized().z;
        if (all || fwd > kneeLimit) note('knee', mid, i, fwd);
      }
      if (isArm) {
        // The upper arm behind the chest's side-to-side plane.
        final chest = worlds[i]['chest']!;
        final inv = Matrix4.inverted(chest);
        final d = (inv.transformed3(at(i, mid)) - inv.transformed3(at(i, top)))
            .normalized();
        final back = _deg(math.asin((-d.z).clamp(-1.0, 1.0)));
        if (all || back > behindLimit) note('behind', top, i, back);
      }
    }
  }
  // Jumps: the change of a joint's turning speed from one frame to the
  // next (degrees a second, per frame... over the frame time).
  for (final j in [..._limbs, ..._legs]) {
    Vector3 vel(int i) {
      final a = locals[i][j]!, b = locals[(i + 1) % n][j]!;
      final q = b * a.conjugated();
      final s = q.w < 0 ? -1.0 : 1.0;
      final v = Vector3(q.x, q.y, q.z) * s;
      final l = v.length;
      if (l < 1e-9) return Vector3.zero();
      return v * (_deg(2 * math.atan2(l, q.w * s)) / l / dt);
    }

    for (var i = 0; i < n; i++) {
      final acc = (vel((i + 1) % n) - vel(i)).length;
      if (all || acc > jumpLimit) note('jump', j, i, acc);
    }
  }
  final out = worst.values.toList()..sort((a, b) => b.size.compareTo(a.size));
  return out;
}
