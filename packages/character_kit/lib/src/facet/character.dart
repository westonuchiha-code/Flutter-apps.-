import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'face.dart';
import 'hair.dart';
import 'mesh.dart';
import 'paint.dart';
import 'spec.dart';

/// How a character is presented. The model is the same; [ps1] has the
/// console's small 15-bit texture pages and is drawn with the wobble,
/// [clean] has the same pictures drawn finer and is drawn steady.
enum FacetLook {
  ps1(1, RenderOptions()),
  clean(4, RenderOptions.clean);

  const FacetLook(this.textureScale, this.render);

  /// Device pixels per PS1 texel in the texture pages.
  final int textureScale;

  /// How to draw scenes with these characters.
  final RenderOptions render;
}

/// A character as plain data: faceted, skinned pieces and texture pixels;
/// the same every time for the same spec and look.
class FacetModel {
  FacetModel._(this.spec, this.look, this.parts, this.bodyPage, this.faces);

  final FacetSpec spec;
  final FacetLook look;

  /// 'body' (torso, limbs, hands, shoes), 'head', 'hair', 'hat' if worn,
  /// and 'skull' (the head's sides and back) if they have their own paint.
  final Map<String, FacetMesh> parts;

  /// Body texture page, ARGB, [pageSize] square.
  final Uint32List bodyPage;

  /// Face pictures, ARGB, [faceSize] square.
  final Map<FacetFace, Uint32List> faces;

  int get pageSize => Tex.page * look.textureScale;
  int get faceSize => Tex.facePage * look.textureScale;

  int get triangleCount =>
      parts.values.fold(0, (n, p) => n + p.mesh.triangleCount);

  Map<String, Vector3> get bindJoints => facetBindJoints(spec);

  factory FacetModel.build(FacetSpec spec, [FacetLook look = FacetLook.ps1]) {
    final body = FacetBuilder(Tex.page.toDouble());
    buildTorso(body, spec);
    for (final side in [1.0, -1.0]) {
      buildArm(body, spec, side);
      buildLeg(body, spec, side);
      buildHand(body, spec, side);
      buildShoe(body, spec, side);
    }
    final head = FacetBuilder(Tex.facePage.toDouble());
    final skull = FacetBuilder(Tex.page.toDouble());
    buildHead(head, spec, skull);
    final hair = FacetBuilder(Tex.page.toDouble());
    final hat = FacetBuilder(Tex.page.toDouble());
    buildHair(hair, hat, spec);
    return FacetModel._(
      spec,
      look,
      {
        'body': body.build(),
        'head': head.build(),
        if (skull.triangleCount > 0) 'skull': skull.build(),
        'hair': hair.build(),
        if (hat.triangleCount > 0) 'hat': hat.build(),
      },
      paintBody(spec, look.textureScale),
      {
        for (final f in FacetFace.values)
          f: paintFace(spec, f, look.textureScale),
      },
    );
  }
}

/// A character ready for a scene: [root] stands on the ground facing +Z;
/// [joints] are named as Puppet Stage's people, so its moves play on it.
class FacetCharacter {
  FacetCharacter._(
    this.model,
    this.root,
    this.joints,
    this._page,
    this._faces,
    this._headSurface,
  );

  final FacetModel model;
  final Node root;
  final Map<String, Node> joints;
  final ui.Image _page;
  final Map<FacetFace, ui.Image> _faces;
  final Surface _headSurface;
  FacetFace _face = FacetFace.neutral;

  /// Resting height of the hips (moves lift and lower them from here).
  double get hipsY => model.spec.hipsY;

  /// Hips height Puppet Stage's moves were written for.
  static const liftRef = 0.95;

  /// Resting joint angles (none: the bind pose is the rest pose).
  Map<String, (double, double, double)> get rest => const {};

  FacetFace get face => _face;

  /// Changes the face (swaps the head's picture).
  void setFace(FacetFace f) {
    _face = f;
    _headSurface.texture = _faces[f];
  }

  /// The face for [time] seconds into a scene: blinks every few seconds,
  /// and when [talking] the mouth opens and closes.
  FacetFace faceAt(
    double time, {
    bool talking = false,
    FacetFace base = FacetFace.neutral,
  }) {
    final blink = (time + model.spec.name.length * 0.37) % 3.7;
    if (blink < 0.12) return FacetFace.blink;
    if (talking) return (time * 6.5).floor().isEven ? FacetFace.talk : base;
    return base;
  }

  /// Puts every joint back to the bind pose.
  void restPose() {
    for (final name in facetJoints) {
      joints[name]!.rotation = Quaternion.identity();
    }
    joints['hips']!.position = model.bindJoints['hips']!;
  }

  void dispose() {
    _page.dispose();
    for (final i in _faces.values) {
      i.dispose();
    }
  }
}

const _parents = {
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

/// Builds [model]'s textures and nodes. By default the characters carry
/// their own light, like many PS1 games: the paint and the light baked
/// into the facets, the same in every scene (the look the base set was
/// painted for). [lit] true takes the scene's sun and ambient light
/// instead (for scenes whose lighting must show on them: night, dusk).
Future<FacetCharacter> instantiateFacet(
  FacetModel model, {
  bool lit = false,
}) async {
  final page = await imageFromArgb(
    model.bodyPage,
    model.pageSize,
    model.pageSize,
  );
  final faces = <FacetFace, ui.Image>{
    for (final f in FacetFace.values)
      f: await imageFromArgb(model.faces[f]!, model.faceSize, model.faceSize),
  };
  final at = model.bindJoints;
  final root = Node(name: 'actor');
  final joints = <String, Node>{};
  for (final name in facetJoints) {
    final up = _parents[name];
    final n = Node(
      name: name,
      position: up == null ? at[name]! : at[name]! - at[up]!,
    );
    (up == null ? root : joints[up]!).add(n);
    joints[name] = n;
  }
  final ordered = [for (final n in facetJoints) joints[n]!];
  final inverse = [for (final n in facetJoints) Matrix4.translation(-at[n]!)];
  final k = model.spec.head.height / 0.265;
  final headSurface = Surface(
    texture: faces[FacetFace.neutral],
    lit: lit,
    name: 'face',
  );
  final surfaces = {
    'body': Surface(texture: page, lit: lit, name: 'body'),
    'head': headSurface,
    'skull': Surface(texture: page, lit: lit, name: 'skull'),
    'hair': Surface(texture: page, lit: lit, doubleSided: true, name: 'hair'),
    'hat': Surface(texture: page, lit: lit, name: 'hat'),
  };
  const bias = {
    'body': 0.0,
    'head': 0.012,
    'skull': 0.012,
    'hair': 0.03,
    'hat': 0.045,
  };
  for (final entry in model.parts.entries) {
    final fm = entry.value;
    // Each node owns its mesh (skinning rewrites the positions).
    final mesh = Mesh(
      positions: Float32List.fromList(fm.mesh.positions),
      normals: Float32List.fromList(fm.mesh.normals),
      uvs: fm.mesh.uvs,
      indices: fm.mesh.indices,
      // (The baked light stands in for the scene's.)
      colors: lit ? null : fm.mesh.colors,
    );
    root.add(
      Node(
          name: 'skin:${entry.key}',
          mesh: mesh,
          material: surfaces[entry.key],
          depthBias: bias[entry.key]! * k,
        )
        ..skin = Skin(
          joints: ordered,
          inverseBind: inverse,
          jointIndices: fm.joints,
          weights: fm.weights,
          mesh: mesh,
        ),
    );
  }
  return FacetCharacter._(model, root, joints, page, faces, headSurface);
}

/// Builds [spec] in one step.
Future<FacetCharacter> buildFacet(
  FacetSpec spec, {
  FacetLook look = FacetLook.ps1,
  bool lit = false,
}) => instantiateFacet(FacetModel.build(spec, look), lit: lit);
