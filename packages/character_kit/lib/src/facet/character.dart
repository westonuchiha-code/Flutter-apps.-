import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'emotion.dart';
import 'face.dart';
import 'accessories.dart';
import 'layer.dart';
import 'mesh.dart';
import 'paint.dart';
import 'parts.dart';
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
  /// 'outer' (the shell of a jacket worn open over the top) and 'under'
  /// (what shows of the top under it), 'acc' (accessories other than
  /// hats),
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

  /// Paints the face picture for [state] ([faceSize] square, ARGB), with
  /// its numbers rounded as [FaceState.key] rounds them: states with the
  /// same key give the same pixels.
  Uint32List paintState(FaceState state) =>
      paintFaceState(spec, state.quantised, look.textureScale);

  factory FacetModel.build(FacetSpec spec, [FacetLook look = FacetLook.ps1]) {
    final body = FacetBuilder(Tex.page.toDouble());
    final under = FacetBuilder(Tex.page.toDouble());
    buildTorso(body, spec, under);
    final outer = FacetBuilder(Tex.page.toDouble());
    buildOuterShell(outer, spec);
    buildTopExtras(body, outer, spec);
    for (final side in [1.0, -1.0]) {
      buildArm(body, spec, side);
      buildLeg(body, spec, side);
      buildHand(body, spec, side);
      buildShoe(body, spec, side);
      FacetParts.sockOf(spec)?.build?.call(body, spec, side);
    }
    final head = FacetBuilder(Tex.facePage.toDouble());
    final skull = FacetBuilder(Tex.page.toDouble());
    buildHead(head, spec, skull);
    final hair = FacetBuilder(Tex.page.toDouble());
    final hat = FacetBuilder(Tex.page.toDouble());
    final acc = FacetBuilder(Tex.page.toDouble());
    buildHairAndAccessories(hair, hat, acc, spec);
    return FacetModel._(
      spec,
      look,
      {
        'body': body.build(),
        'head': head.build(),
        if (skull.triangleCount > 0) 'skull': skull.build(),
        'hair': hair.build(),
        if (hat.triangleCount > 0) 'hat': hat.build(),
        if (acc.triangleCount > 0) 'acc': acc.build(),
        if (under.triangleCount > 0) 'under': under.build(),
        if (outer.triangleCount > 0) 'outer': outer.build(),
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
  FaceState _state = FaceState.neutral;

  /// Face pictures painted for [FaceState]s, by [FaceState.key].
  final _stateImages = <String, ui.Image>{};
  final _stateOf = <String, FaceState>{};
  final _baking = <String, Future<ui.Image>>{};
  String? _wanted;
  bool _disposed = false;

  /// How many state pictures are kept before the oldest are dropped.
  static const faceCacheSize = 160;

  /// How many face pictures have been painted for states so far (the
  /// cache at work: showing a state again paints nothing).
  int bakedFaces = 0;

  /// How many state pictures are ready now.
  int get cachedFaces => _stateImages.length;

  /// The face showing now, part by part (after [setFace] too).
  FaceState get faceState => _state;

  /// Whether [state]'s picture is ready ([showFace] would be exact).
  bool hasFace(FaceState state) => _stateImages.containsKey(state.key);

  Future<ui.Image> _bake(FaceState state) {
    final key = state.key;
    final ready = _stateImages[key];
    if (ready != null) return Future.value(ready);
    return _baking[key] ??= () async {
      final image = await imageFromArgb(
        model.paintState(state),
        model.faceSize,
        model.faceSize,
      );
      _baking.remove(key);
      if (_disposed) {
        image.dispose();
        return image;
      }
      bakedFaces++;
      _stateImages[key] = image;
      _stateOf[key] = state.quantised;
      // Drop the oldest pictures that are not on show.
      while (_stateImages.length > faceCacheSize) {
        final old = _stateImages.keys.firstWhere(
          (k) => !identical(_stateImages[k], _headSurface.texture),
        );
        _stateImages.remove(old)!.dispose();
        _stateOf.remove(old);
      }
      return image;
    }();
  }

  /// Paints the pictures for [states] ahead of time (a cutscene's faces,
  /// the steps of a blend), so [showFace] finds them ready.
  Future<void> prepareFaces(Iterable<FaceState> states) async {
    for (final s in states) {
      await _bake(s);
    }
  }

  /// Paints [moods] (all of them if not given) at [steps] strengths each
  /// (the last one in full), for [setMood].
  Future<void> prepareMoods({Iterable<Mood>? moods, int steps = 1}) =>
      prepareFaces([
        for (final m in moods ?? Mood.values)
          for (var i = 1; i <= steps; i++) FaceState.mood(m, i / steps),
      ]);

  /// Shows [state] and waits until its own picture is on (painting it if
  /// it is new).
  Future<void> setFaceState(FaceState state) async {
    _state = state;
    _wanted = state.key;
    final image = await _bake(state);
    if (!_disposed && _wanted == state.key) _headSurface.texture = image;
  }

  /// Shows [state] now, without waiting: its own picture if that is ready
  /// (returns true); if not, the nearest one that is (or the face already
  /// showing), while the right one is painted and put on as soon as it is
  /// done. Animation can call this every frame.
  bool showFace(FaceState state) {
    _state = state;
    final key = state.key;
    _wanted = key;
    final ready = _stateImages[key];
    if (ready != null) {
      _headSurface.texture = ready;
      return true;
    }
    String? best;
    var bestD = double.infinity;
    for (final e in _stateOf.entries) {
      final d = e.value.distanceTo(state);
      if (d < bestD) {
        bestD = d;
        best = e.key;
      }
    }
    // (A named face may be nearer than anything painted for a state.)
    for (final f in FacetFace.values) {
      final d = faceStateOf(f).distanceTo(state);
      if (d < bestD) {
        bestD = d;
        best = null;
        _headSurface.texture = _faces[f];
      }
    }
    if (best != null) _headSurface.texture = _stateImages[best];
    _bake(state).then((image) {
      if (!_disposed && _wanted == key) _headSurface.texture = image;
    });
    return false;
  }

  /// Shows [mood] at [intensity] (0: neutral .. 1: in full); see
  /// [showFace] ([prepareMoods] makes it exact at once).
  bool setMood(Mood mood, [double intensity = 1]) =>
      showFace(FaceState.mood(mood, intensity));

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
    _state = faceStateOf(f);
    _wanted = null;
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
    _disposed = true;
    for (final i in _stateImages.values) {
      i.dispose();
    }
    _stateImages.clear();
    _stateOf.clear();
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
    'under': Surface(texture: page, lit: lit, name: 'under'),
    'acc': Surface(texture: page, lit: lit, doubleSided: true, name: 'acc'),
    // (An open jacket shows its inside too.)
    'outer': Surface(texture: page, lit: lit, doubleSided: true, name: 'outer'),
  };
  const bias = {
    'body': 0.0,
    'head': 0.012,
    'skull': 0.012,
    'hair': 0.03,
    'hat': 0.045,
    // (Chains and the like lie on the clothes.)
    'acc': 0.02,
    // (What an open jacket covers of the top always loses to the jacket
    // and its sleeves; the jacket itself sorts with the body.)
    'under': -0.03,
    'outer': 0.0,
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
