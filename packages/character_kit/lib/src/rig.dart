import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'spec.dart';

/// Joint names, the same as Puppet Stage's people, so every one of its
/// moves plays on these characters unchanged.
const jointNames = [
  'hips', 'spine', 'chest', 'neck', 'head', //
  'upperArmL', 'lowerArmL', 'handL', 'upperArmR', 'lowerArmR', 'handR',
  'upperLegL', 'lowerLegL', 'footL', 'upperLegR', 'lowerLegR', 'footR',
];

/// Joint numbers (indices into [jointNames]).
abstract final class J {
  static const hips = 0, spine = 1, chest = 2, neck = 3, head = 4;
  static const upperArmL = 5, lowerArmL = 6, handL = 7;
  static const upperArmR = 8, lowerArmR = 9, handR = 10;
  static const upperLegL = 11, lowerLegL = 12, footL = 13;
  static const upperLegR = 14, lowerLegR = 15, footR = 16;

  static int upperArm(double side) => side > 0 ? upperArmL : upperArmR;
  static int lowerArm(double side) => side > 0 ? lowerArmL : lowerArmR;
  static int hand(double side) => side > 0 ? handL : handR;
  static int upperLeg(double side) => side > 0 ? upperLegL : upperLegR;
  static int lowerLeg(double side) => side > 0 ? lowerLegL : lowerLegR;
  static int foot(double side) => side > 0 ? footL : footR;
}

double lerp(double a, double b, double t) => a + (b - a) * t;

/// Every measurement of a character's body in metres (bind pose: standing,
/// arms straight down, facing +Z, its left side on +X).
class Proportions {
  Proportions._(this.spec);

  final CharacterSpec spec;
  BodyPlan get plan => spec.plan;

  // Heights.
  late double height, headH, neckLen, shoulderLine;
  late double ankleY, kneeY, legTopY, hipsY, spineY, chestY, neckY, headY;
  late double shoulderY;

  // Half widths and depths of the torso.
  late double shoulderX, chestW, waistW, hipW, legX;
  late double chestFront, chestBack, waistFront, waistBack, hipFront, hipBack;
  late double bust, belly;

  // Limbs.
  late double upperArmLen, foreArmLen, handLen, handW, handT;
  late double deltoidR, bicepR, elbowR, forearmR, wristR;
  late double thighR, kneeR, calfR, ankleR;
  late double neckR;
  late double footLen, footW, footH;

  /// 0 realistic .. 1 chibi (from the head-size slider and the plan).
  late double chibi;

  factory Proportions.of(CharacterSpec spec) {
    final p = Proportions._(spec);
    p._compute();
    return p;
  }

  void _compute() {
    final b = spec.body;
    final plan = spec.plan;
    height = b.height;
    var k = b.headSize;
    var build = b.build;
    var fem = b.shape;
    var limbs = b.limbs;
    switch (plan) {
      case BodyPlan.mascot:
        k = math.max(k, 0.8);
        build = math.max(build, 0.7);
        limbs *= 0.92;
      case BodyPlan.fox || BodyPlan.cat:
        k = math.max(k, 0.35);
      case BodyPlan.bear || BodyPlan.dog:
        k = math.max(k, 0.35);
        build = math.max(build, 0.65);
      case BodyPlan.robot:
        fem = 0;
      case BodyPlan.human:
    }
    chibi = k;
    final heavy = math.max(0.0, build - 0.5) * 2; // 0..1
    final slim = math.max(0.0, 0.5 - build) * 2; // 0..1
    final muscle = 1 - (build - 0.5).abs() * 2; // peaks at athletic
    final widthK = lerp(1, 1.28, k) * (1 - slim * 0.1 + heavy * 0.12);

    headH = height * lerp(0.128, 0.27, k);
    neckLen = height * lerp(0.058, 0.022, k);
    shoulderLine = height - neckLen - headH * 0.76;
    final bb = shoulderLine; // body unit
    final legK = lerp(1, 0.86, k) * limbs;
    ankleY = bb * lerp(0.055, 0.07, k);
    legTopY = bb * lerp(0.63, 0.53, k) * (0.9 + 0.1 * legK);
    kneeY = ankleY + (legTopY - ankleY) * lerp(0.505, 0.47, k);
    hipsY = legTopY + bb * 0.035;
    neckY = bb;
    chestY = bb - bb * lerp(0.15, 0.17, k);
    spineY = hipsY + (chestY - hipsY) * 0.38;
    headY = bb + neckLen;
    shoulderY = bb - bb * 0.04;

    // Ribcage, waist and hips: a V for the broad shape, an hourglass for
    // the narrow-waisted one (game proportions, a little idealised).
    chestW = bb * (0.104 + 0.008 * muscle - 0.014 * fem) * widthK;
    waistW =
        bb *
        (0.08 - 0.014 * fem - 0.003 * muscle + 0.055 * heavy) *
        widthK *
        (plan == BodyPlan.mascot ? 1.35 : 1);
    hipW = bb * (0.09 + 0.016 * fem + 0.022 * heavy) * widthK;
    chestFront = bb * (0.072 + 0.006 * muscle + 0.02 * heavy) * widthK;
    chestBack = bb * (0.064 + 0.01 * heavy) * widthK;
    waistFront = bb * (0.06 - 0.004 * fem + 0.06 * heavy) * widthK;
    waistBack = bb * (0.056 + 0.01 * heavy) * widthK;
    hipFront = bb * (0.064 + 0.02 * heavy) * widthK;
    hipBack = bb * (0.074 + 0.014 * fem + 0.02 * heavy) * widthK;
    bust = bb * 0.032 * fem * (plan == BodyPlan.human ? 1 : 0);
    belly = plan == BodyPlan.mascot ? bb * 0.06 : bb * 0.035 * heavy;

    final limbW = widthK * (1 + 0.1 * muscle * (1 - fem) + 0.22 * heavy);
    // Arms: a real deltoid, a biceps that tapers into the elbow, a forearm
    // that swells below it and narrows to the wrist.
    final toon = plan == BodyPlan.human ? 1.0 : 1.25;
    final armW = limbW * (1 - 0.14 * fem) * toon;
    deltoidR = bb * 0.035 * armW;
    bicepR = bb * 0.03 * armW;
    elbowR = bb * 0.0235 * armW;
    forearmR = bb * 0.027 * armW;
    wristR = bb * 0.0175 * armW;
    final legW = limbW * (plan == BodyPlan.human ? 1.0 : 1.2);
    thighR = bb * (0.05 + 0.005 * fem) * legW;
    kneeR = bb * 0.034 * legW;
    calfR = bb * 0.039 * legW;
    ankleR = bb * 0.023 * legW;
    neckR =
        bb *
        (0.033 - 0.006 * fem) *
        (1 + 0.15 * heavy + 0.08 * muscle * (1 - fem));
    if (plan == BodyPlan.mascot) neckR *= 1.05;

    shoulderX = chestW + deltoidR * 0.5;
    legX = math.max(hipW * 0.55, thighR * 0.92);

    final armK = lerp(1, 0.84, k) * limbs;
    upperArmLen = bb * 0.215 * armK;
    foreArmLen = bb * 0.19 * armK;
    final handK = plan == BodyPlan.mascot ? 1.5 : lerp(1.12, 1.3, k);
    handLen = bb * 0.116 * handK;
    handW = bb * 0.029 * handK * (1 - 0.1 * fem) * (1 + 0.15 * heavy);
    handT = handW * 0.42;
    final footK = switch (spec.shoes) {
      Shoes.big => 1.45,
      Shoes.boots || Shoes.highTops => 1.08,
      Shoes.sneakers => 1.06,
      Shoes.paws => 0.95,
    };
    footLen = bb * 0.18 * footK * lerp(1.05, 1.2, k);
    footW = bb * 0.039 * footK * lerp(1.05, 1.3, k);
    footH = ankleY;
  }

  /// Bottom of the torso loft (between the legs).
  double get crotchY => legTopY - 0.055 * shoulderLine;

  /// Top of the torso loft (inside the head).
  double get torsoTopY => headY + 0.03 * shoulderLine;

  /// Height [y] as torso s (0 crotch .. 1 top of the neck).
  double torsoS(double y) => (y - crotchY) / (torsoTopY - crotchY);

  /// Bind-pose positions of every joint (character space).
  Map<String, Vector3> joints() {
    final out = <String, Vector3>{
      'hips': Vector3(0, hipsY, 0),
      'spine': Vector3(0, spineY, 0),
      'chest': Vector3(0, chestY, 0),
      'neck': Vector3(0, neckY, -0.004),
      'head': Vector3(0, headY, 0),
    };
    for (final (s, side) in [('L', 1.0), ('R', -1.0)]) {
      out['upperArm$s'] = Vector3(side * shoulderX, shoulderY, -0.005);
      out['lowerArm$s'] = Vector3(
        side * shoulderX,
        shoulderY - upperArmLen,
        -0.005,
      );
      out['hand$s'] = Vector3(
        side * shoulderX,
        shoulderY - upperArmLen - foreArmLen,
        -0.005,
      );
      out['upperLeg$s'] = Vector3(side * legX, legTopY, 0);
      out['lowerLeg$s'] = Vector3(side * legX, kneeY, 0.004);
      out['foot$s'] = Vector3(side * legX, ankleY, -0.004);
    }
    return out;
  }
}

/// Joint nodes for [p] (parented as Puppet Stage's people), under a root
/// standing on the ground.
(Node root, Map<String, Node> joints) buildSkeleton(Proportions p) {
  final at = p.joints();
  const parent = {
    'hips': null,
    'spine': 'hips',
    'chest': 'spine',
    'neck': 'chest',
    'head': 'neck',
    'upperArmL': 'chest',
    'lowerArmL': 'upperArmL',
    'handL': 'lowerArmL',
    'upperArmR': 'chest',
    'lowerArmR': 'upperArmR',
    'handR': 'lowerArmR',
    'upperLegL': 'hips',
    'lowerLegL': 'upperLegL',
    'footL': 'lowerLegL',
    'upperLegR': 'hips',
    'lowerLegR': 'upperLegR',
    'footR': 'lowerLegR',
  };
  final root = Node(name: 'actor');
  final joints = <String, Node>{};
  for (final name in jointNames) {
    final up = parent[name];
    final pos = up == null ? at[name]! : at[name]! - at[up]!;
    final n = Node(name: name, position: pos);
    (up == null ? root : joints[up]!).add(n);
    joints[name] = n;
  }
  return (root, joints);
}
