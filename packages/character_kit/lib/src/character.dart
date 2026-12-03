import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'body.dart';
import 'era.dart';
import 'geometry.dart';
import 'hair.dart';
import 'head.dart';
import 'paint.dart';
import 'pieces.dart';
import 'props.dart';
import 'rig.dart';
import 'spec.dart';

/// One skinned piece of a character (body, hair, clothes, things worn).
class ModelPart {
  ModelPart(this.name, this.mesh, this.depthBias);
  final String name;
  final SkinnedMesh mesh;

  /// Metres this piece sorts nearer than it is (worn on top of the body).
  final double depthBias;
}

/// A character as plain data: skinned meshes and texture pixels, the same
/// every time for the same spec and era (build images with [instantiate]).
class CharacterModel {
  CharacterModel._(
    this.spec,
    this.era,
    this.proportions,
    this.parts,
    this.atlas,
    this.heads,
  );

  final CharacterSpec spec;
  final Era era;
  final Proportions proportions;
  final List<ModelPart> parts;

  /// Body texture page, ARGB, [EraStyle.atlasSize] square.
  final Uint32List atlas;

  /// Head textures by expression, ARGB, [EraStyle.faceSize] square.
  final Map<Expression, Uint32List> heads;

  int get triangleCount =>
      parts.fold(0, (n, p) => n + p.mesh.mesh.triangleCount);

  /// Joint bind positions (character space).
  Map<String, Vector3> get bindJoints => proportions.joints();

  /// Builds [spec] for [era].
  factory CharacterModel.build(CharacterSpec spec, Era era) {
    final style = era.style;
    final p = Proportions.of(spec);
    final wd = Wardrobe(spec, p);
    final shape = HeadShape(
      spec.plan,
      p.headH,
      fem: spec.plan == BodyPlan.human ? spec.body.shape : 0,
    );
    final sw = Swatches();
    final body = SkinBuilder(detail: style.detail);
    final hard = SkinBuilder(flat: true, detail: style.detail);
    final cloth = SkinBuilder(detail: style.detail);
    final hair = SkinBuilder(detail: style.detail);
    final acc = SkinBuilder(detail: style.detail);
    final face = SkinBuilder(detail: style.detail);
    final glow = SkinBuilder(detail: style.detail);
    final robot = spec.plan == BodyPlan.robot;
    if (robot) {
      buildRobot(hard, glow, p, shape, style, sw);
    } else {
      buildTorso(body, p, wd, style);
      buildArms(body, p, wd, style);
      buildLegs(body, p, wd, style);
      buildHead(body, p, shape, style, sw);
      if (spec.plan.animal) buildTail(body, p, style, sw);
      buildHair(hair, p, shape, style, spec.accessories.any((a) => a.hat), sw);
      buildGarmentPieces(cloth, hard, body, p, wd, style, sw);
    }
    buildHands(body, p, wd, style);
    buildFeet(body, p, wd, style);
    buildAccessories(acc, face, hard, p, shape, style, sw);
    buildProps(acc, hard, p, style, sw);
    final k = p.height / 1.75;
    final parts = <ModelPart>[
      for (final (name, b, bias) in [
        ('body', body, 0.0),
        ('hard', hard, robot ? 0.0 : 0.012),
        ('cloth', cloth, 0.008),
        ('hair', hair, 0.014),
        ('accessories', acc, 0.024),
        ('face', face, 0.035),
        ('glow', glow, 0.006),
      ])
        if (b.triangleCount > 0) ModelPart(name, b.build(), bias * k),
    ];
    final atlas = paintAtlas(spec, wd, style, sw);
    final heads = paintHeads(spec, shape, style);
    return CharacterModel._(spec, era, p, parts, atlas, heads);
  }
}

/// A character ready for a scene: [root] stands on the ground facing +Z;
/// [joints] are named as Puppet Stage's people, so its moves play on it.
class BuiltCharacter {
  BuiltCharacter._(
    this.model,
    this.root,
    this.joints,
    this._atlas,
    this._heads,
    this._headSurface,
    this._headGlowSurface,
  );

  final CharacterModel model;
  final Node root;
  final Map<String, Node> joints;
  final ui.Image _atlas;
  final Map<Expression, ui.Image> _heads;
  final Surface _headSurface, _headGlowSurface;
  Expression _expression = Expression.neutral;

  /// Resting height of the hips (moves lift and lower them from here).
  double get hipsY => model.proportions.hipsY;

  /// Hips height Puppet Stage's moves were written for.
  static const liftRef = 0.95;

  /// Resting joint angles (none: the bind pose is the rest pose).
  Map<String, (double, double, double)> get rest => const {};

  Expression get expression => _expression;

  /// Changes the face (swaps the head texture).
  void setExpression(Expression e) {
    _expression = e;
    _headSurface.texture = _heads[e];
    _headGlowSurface.texture = _heads[e];
  }

  /// The face for [time] seconds into a scene: blinks every few seconds,
  /// and when [talking] the mouth opens and closes.
  Expression faceAt(double time, {bool talking = false, Expression? base}) {
    final b = base ?? model.spec.expression;
    final blink = (time + model.spec.name.length * 0.37) % 3.7;
    if (blink < 0.12) return Expression.blink;
    if (talking) {
      return (time * 6.5).floor().isEven ? Expression.shout : b;
    }
    return b;
  }

  /// Puts every joint back to the bind pose.
  void restPose() {
    final at = model.bindJoints;
    for (final name in jointNames) {
      final n = joints[name]!;
      n.rotation = Quaternion.identity();
    }
    joints['hips']!.position = at['hips']!;
  }

  void dispose() {
    releaseImage(_atlas);
    for (final i in _heads.values) {
      releaseImage(i);
    }
  }
}

/// Builds [model]'s textures and nodes (call once per character and era).
Future<BuiltCharacter> instantiate(CharacterModel model) async {
  final st = model.era.style;
  final atlas = await imageFromArgb(model.atlas, st.atlasSize, st.atlasSize);
  final heads = <Expression, ui.Image>{
    for (final e in Expression.values)
      e: await imageFromArgb(model.heads[e]!, st.faceSize, st.faceSize),
  };
  final (root, joints) = buildSkeleton(model.proportions);
  final surfaces = {
    Slot.atlas: Surface(texture: atlas, name: 'atlas'),
    Slot.head: Surface(texture: heads[model.spec.expression], name: 'head'),
    Slot.atlasTwoSided: Surface(
      texture: atlas,
      doubleSided: true,
      name: 'atlas2',
    ),
    Slot.glow: Surface(texture: atlas, lit: false, name: 'glow'),
    Slot.headGlow: Surface(
      texture: heads[model.spec.expression],
      lit: false,
      name: 'screen',
    ),
  };
  final at = model.bindJoints;
  final ordered = [for (final n in jointNames) joints[n]!];
  final inverse = [for (final n in jointNames) Matrix4.translation(-at[n]!)];
  for (final part in model.parts) {
    final sm = part.mesh;
    // Each node owns its mesh (skinning rewrites the positions).
    final mesh = Mesh(
      positions: Float32List.fromList(sm.mesh.positions),
      normals: Float32List.fromList(sm.mesh.normals),
      uvs: sm.mesh.uvs,
      indices: sm.mesh.indices,
      colors: sm.mesh.colors,
    );
    final node =
        Node(name: 'skin:${part.name}', mesh: mesh, depthBias: part.depthBias)
          ..parts = [
            for (final (start, count, slot) in sm.ranges)
              (start, count, surfaces[slot]!),
          ]
          ..skin = Skin(
            joints: ordered,
            inverseBind: inverse,
            jointIndices: sm.joints,
            weights: sm.weights,
            mesh: mesh,
          );
    root.add(node);
  }
  final b = BuiltCharacter._(
    model,
    root,
    joints,
    atlas,
    heads,
    surfaces[Slot.head]!,
    surfaces[Slot.headGlow]!,
  );
  b._expression = model.spec.expression;
  return b;
}

/// Builds [spec] for [era] in one step.
Future<BuiltCharacter> buildCharacter(CharacterSpec spec, Era era) =>
    instantiate(CharacterModel.build(spec, era));

/// Lights that suit [era] around a character at [target]: a warm key, and
/// for PS2 / GameCube a cool rim light behind for the shiny silhouette.
List<PointLight> eraLights(Era era, Vector3 target, {double facing = 0}) {
  final back = Vector3(-math.sin(facing), 0, -math.cos(facing));
  return [
    if (era.style.rimLight) ...[
      PointLight(
        position: target + back * 1.4 + Vector3(0.9, 1.6, 0),
        color: 0xFFB8D0FF,
        range: 3.2,
        intensity: 1.1,
      ),
      PointLight(
        position: target + back * 1.4 + Vector3(-0.9, 1.2, 0),
        color: 0xFFFFD8B0,
        range: 3.0,
        intensity: 0.8,
      ),
    ],
  ];
}
