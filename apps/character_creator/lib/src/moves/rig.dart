// The bits of apps/puppet_stage/lib/src/cast.dart the moves need: a built
// character (root, joints, rest pose, hips height) and Euler angles.
import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

/// A built character: its root (on the ground) and its joints.
class Character {
  Character(
    this.rig,
    this.root,
    this.joints,
    this.rest,
    this.hipsY, {
    this.liftRef = 0.95,
    this.span = 0,
    this.clearance = 0,
  });

  /// Four legs: hips-to-chest distance and the gap under the belly (unused
  /// by people; kept so the copied moves stay as they are).
  final double span, clearance;

  /// Which moves fit: 'human' only here.
  final String rig;

  /// Hips height the rig's moves were written for (their lifts scale).
  final double liftRef;
  final Node root;
  final Map<String, Node> joints;

  /// Resting angles in degrees (x, y, z) per joint.
  final Map<String, (double, double, double)> rest;

  /// Resting height of the hips (moves lift and lower them from here).
  final double hipsY;
}

/// Degrees about x (bend), y (twist), z (side), in Puppet Stage's order.
Quaternion euler(double x, double y, double z) {
  const k = math.pi / 180;
  return Quaternion.axisAngle(Vector3(0, 1, 0), y * k) *
      Quaternion.axisAngle(Vector3(1, 0, 0), x * k) *
      Quaternion.axisAngle(Vector3(0, 0, 1), z * k);
}
