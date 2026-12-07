import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:engine3d/engine3d.dart';

import 'ankle.dart';
import 'body.dart';
import 'clear.dart';
import 'emotion.dart';
import 'face.dart';
import 'accessories.dart';
import 'layer.dart';
import 'mesh.dart';
import 'paint.dart';
import 'parts.dart';
import 'spec.dart';

/// How a character is presented, from the PS1 to clean, in order. The
/// model is the same; [ps1] has the console's small 15-bit texture pages
/// and is drawn at 240 lines with the wobble, [clean] has the same
/// pictures drawn finer and is drawn steady at the screen's resolution.
/// The steps between raise the resolution and calm the wobble.
enum FacetLook {
  ps1('PS1', 1, RenderOptions()),
  r360('360', 2, RenderOptions(lowRes: 360)),
  r480('480', 2, RenderOptions(lowRes: 480, wobbleStep: 0.5)),
  r720('720', 4, RenderOptions(lowRes: 720, wobble: false, drawDistance: 120)),
  r1080(
    '1080',
    4,
    RenderOptions(
      lowRes: 1080,
      wobble: false,
      smoothTextures: true,
      drawDistance: 120,
    ),
  ),
  clean('Clean', 4, RenderOptions.clean);

  const FacetLook(this.label, this.textureScale, this.render);

  /// The short name to show ('PS1', '480', 'Clean').
  final String label;

  /// Device pixels per PS1 texel in the texture pages.
  final int textureScale;

  /// How to draw scenes with these characters.
  final RenderOptions render;

  /// Whether textures are drawn unfiltered (their pixels are the look).
  bool get nearest => !render.smoothTextures;

  /// The look [step] places on, wrapping round from [clean] to [ps1].
  FacetLook step(int step) {
    final n = FacetLook.values.length;
    return FacetLook.values[((index + step) % n + n) % n];
  }

  /// The look saved as [name] (its [Enum.name]), or [ps1].
  static FacetLook named(String? name) {
    for (final l in FacetLook.values) {
      if (l.name == name) return l;
    }
    return FacetLook.ps1;
  }
}

/// A character as plain data: faceted, skinned pieces and texture pixels;
/// the same every time for the same spec and look.
class FacetModel {
  FacetModel._(
    this.spec,
    this.look,
    this.parts,
    this.bodyPage,
    this.faces,
    this.movers, [
    this.gearPage,
    this.moverSlots = const [],
  ]);

  final FacetSpec spec;
  final FacetLook look;

  /// 'body' (torso, limbs, hands, shoes), 'head', 'hair', 'hat' if worn,
  /// 'gear' (accessories on the gear page: glasses),
  /// 'outer' (the shell of a jacket worn open over the top) and 'under'
  /// (what shows of the top under it), 'skirt' (what a bottom builds
  /// besides its legs: `BottomPart.buildExtra`), 'hem' (the ends of
  /// trouser legs that lie on the shoes, drawn over them), 'shade' (the dark underside of a
  /// hem that stands off the body: [buildHemShade]), 'acc' (accessories
  /// other than hats),
  /// and 'skull' (the head's sides and back) if they have their own paint;
  /// `clear:<slot>` for what is see-through at an accessory slot
  /// ([FacetSpec.clear]: glasses' lenses, jewellery), drawn in its
  /// [ClearTint] (its texels are not read).
  final Map<String, FacetMesh> parts;

  /// The accessory slot each of [movers] comes from (null: the hair's);
  /// a see-through slot's are drawn see-through.
  final List<String?> moverSlots;

  /// Body texture page, ARGB, [pageSize] square.
  final Uint32List bodyPage;

  /// The gear page (the small accessories' own: `AccessoryPart.gear`),
  /// ARGB, [gearSize] square; null if nothing worn is on it. The 'gear'
  /// part is textured from it.
  final Uint32List? gearPage;
  int get gearSize => Tex.gearPage * look.textureScale;

  /// Face pictures, ARGB, [faceSize] square.
  final Map<FacetFace, Uint32List> faces;

  int get pageSize => Tex.page * look.textureScale;
  int get faceSize => Tex.facePage * look.textureScale;

  /// The moving parts of what it wears (a propeller, antennae), each
  /// with its facets in the bind pose; they follow the body page.
  final List<(FacetMover, FacetMesh)> movers;

  /// Every moving part in one piece, at rest (for exports, which have
  /// them standing still); null if there are none.
  FacetMesh? get moversAtRest => _atRest(false);

  /// The same, for the moving parts on the gear page (earrings).
  FacetMesh? get gearMoversAtRest => _atRest(true);

  FacetMesh? _atRest(bool gear) {
    final size = (gear ? Tex.gearPage : Tex.page).toDouble();
    final b = FacetBuilder(size);
    for (final (m, _) in movers) {
      if (m.gear != gear) continue;
      final own = FacetBuilder(size);
      m.build(own);
      own.follow(Wt(m.joint));
      b.addAll(own);
    }
    return b.triangleCount == 0 ? null : b.build();
  }

  int get triangleCount =>
      parts.values.fold(0, (n, p) => n + p.mesh.triangleCount) +
      movers.fold(0, (n, m) => n + m.$2.mesh.triangleCount);

  Map<String, Vector3> get bindJoints => facetBindJoints(spec);

  /// Paints the face picture for [state] ([faceSize] square, ARGB), with
  /// its numbers rounded as [FaceState.key] rounds them: states with the
  /// same key give the same pixels.
  Uint32List paintState(FaceState state) =>
      paintFaceState(spec, state.quantised, look.textureScale);

  factory FacetModel.build(FacetSpec spec, [FacetLook look = FacetLook.ps1]) =>
      FacetModel.holding(spec, look);

  /// [build], with a hand that holds something (a sword's grip) closed
  /// into a fist round `fistGrip`.
  factory FacetModel.holding(
    FacetSpec spec,
    FacetLook look, {
    bool left = false,
    bool right = false,
  }) {
    final body = FacetBuilder(Tex.page.toDouble());
    final under = FacetBuilder(Tex.page.toDouble());
    buildTorso(body, spec, under);
    final outer = FacetBuilder(Tex.page.toDouble());
    buildOuterShell(outer, spec);
    final shade = FacetBuilder(Tex.page.toDouble());
    buildHemShade(shade, spec);
    buildTopExtras(body, outer, spec);
    final hem = FacetBuilder(Tex.page.toDouble());
    for (final side in [1.0, -1.0]) {
      buildArm(body, spec, side);
      buildLeg(body, spec, side, hem: hem);
      buildHand(body, spec, side, fist: side > 0 ? left : right);
      buildShoe(body, spec, side);
      FacetParts.sockOf(spec)?.build?.call(body, spec, side);
    }
    final skirt = FacetBuilder(Tex.page.toDouble());
    FacetParts.bottomOf(spec)?.buildExtra?.call(skirt, shade, spec);
    final head = FacetBuilder(Tex.facePage.toDouble());
    final skull = FacetBuilder(Tex.page.toDouble());
    buildHead(head, spec, skull);
    final hair = FacetBuilder(Tex.page.toDouble());
    final hat = FacetBuilder(Tex.page.toDouble());
    final acc = FacetBuilder(Tex.page.toDouble());
    final gear = FacetBuilder(Tex.gearPage.toDouble());
    final clear = <String, FacetBuilder>{};
    buildHairAndAccessories(hair, hat, acc, spec, gear: gear, clear: clear);
    final moving = FacetParts.moverSlotsOf(spec);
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
        if (gear.triangleCount > 0) 'gear': gear.build(),
        if (under.triangleCount > 0) 'under': under.build(),
        if (skirt.triangleCount > 0) 'skirt': skirt.build(),
        if (hem.triangleCount > 0) 'hem': hem.build(),
        if (outer.triangleCount > 0) 'outer': outer.build(),
        if (shade.triangleCount > 0) 'shade': shade.build(),
        for (final e in clear.entries)
          if (e.value.triangleCount > 0) 'clear:${e.key}': e.value.build(),
      },
      paintBody(spec, look.textureScale),
      {
        for (final f in FacetFace.values)
          f: paintFace(spec, f, look.textureScale),
      },
      [
        for (final (m, _) in moving)
          () {
            final b = FacetBuilder(
              (m.gear ? Tex.gearPage : Tex.page).toDouble(),
            );
            m.build(b);
            return (m, b.build());
          }(),
      ],
      paintGear(spec, look.textureScale),
      [for (final (_, slot) in moving) slot],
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
    this._movers, [
    this._gear,
  ]);

  final FacetModel model;
  final Node root;
  final Map<String, Node> joints;
  final ui.Image _page;
  final ui.Image? _gear;
  final Map<FacetFace, ui.Image> _faces;
  final Surface _headSurface;
  final List<_Moving> _movers;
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

  Future<ui.Image> _bake(FaceState state, [Uint32List? painted]) {
    final key = state.key;
    final ready = _stateImages[key];
    if (ready != null) return Future.value(ready);
    return _baking[key] ??= () async {
      final image = await imageFromArgb(
        painted ?? model.paintState(state),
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
        releaseImage(_stateImages.remove(old));
        _stateOf.remove(old);
      }
      return image;
    }();
  }

  /// Takes [state]'s picture painted somewhere else: [pixels] from
  /// [FacetModel.paintState] of the same model (in a background isolate,
  /// say, for a whole page of faces), so nothing is painted here.
  Future<void> adoptFace(FaceState state, Uint32List pixels) =>
      _bake(state, pixels);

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

  /// Moves the moving parts of what the character wears (a propeller
  /// turns, antennae wobble after the head) to where they are at [time]
  /// seconds. Call it once a frame, after posing, with a clock that runs
  /// forward; a jump back or far ahead starts the springs again at rest.
  void animate(double time) {
    if (_movers.isEmpty && posed.isEmpty) return;
    final worlds = <Node, Matrix4>{};
    root.visit(Matrix4.identity(), (n, w) => worlds[n] = w.clone());
    for (final m in _movers) {
      m.update(time, worlds[m.parent]!, worlds[root]!);
    }
    for (final f in [...posed]) {
      f(worlds);
    }
  }

  /// Called by [animate] with every node's place in the scene, for things
  /// carried that settle to the pose (a long shield hangs point down).
  final posed = <void Function(Map<Node, Matrix4> worlds)>[];

  /// Puts every joint back to the bind pose.
  void restPose() {
    for (final name in facetJoints) {
      joints[name]!.rotation = Quaternion.identity();
    }
    joints['hips']!.position = model.bindJoints['hips']!;
  }

  void dispose() {
    _disposed = true;
    // (Late, through engine3d's ImageReleaser: the driver may still be
    // drawing a frame that used them.)
    for (final i in _stateImages.values) {
      releaseImage(i);
    }
    _stateImages.clear();
    _stateOf.clear();
    releaseImage(_page);
    releaseImage(_gear);
    for (final i in _faces.values) {
      releaseImage(i);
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
  final gearPage = model.gearPage;
  final gear = gearPage == null
      ? null
      : await imageFromArgb(gearPage, model.gearSize, model.gearSize);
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
    'skirt': Surface(texture: page, lit: lit, name: 'skirt'),
    'hem': Surface(texture: page, lit: lit, name: 'hem'),
    'acc': Surface(texture: page, lit: lit, doubleSided: true, name: 'acc'),
    'gear': Surface(texture: gear, lit: lit, doubleSided: true, name: 'gear'),
    // (An open jacket shows its inside too.)
    'outer': Surface(texture: page, lit: lit, doubleSided: true, name: 'outer'),
    // (Under the hems: the cloth darkened, baked in or, lit, by its colour.)
    'shade': Surface(
      texture: page,
      lit: lit,
      color: lit ? hemShadeColor : 0xFFFFFFFF,
      name: 'shade',
    ),
  };
  const bias = {
    'body': 0.0,
    'head': 0.012,
    'skull': 0.012,
    'hair': 0.03,
    'hat': 0.045,
    // (Chains and the like lie on the clothes.)
    'acc': 0.02,
    // (Glasses and masks: over the face, under the hair and hats.)
    'gear': 0.025,
    // (What an open jacket covers of the top always loses to the jacket
    // and its sleeves; the jacket itself sorts with the body.)
    'under': -0.03,
    // (A skirt sorts with the legs inside it, a little ahead of the seat
    // it covers: that lies within a few centimetres of it.)
    'skirt': 0.025,
    // (Trousers lie over the shoes they come down on: where the two
    // still meet, cloth shows and not shards of shoe.)
    'hem': hemBias,
    'outer': 0.0,
    // (The shade under a hem fills only what would be background: it
    // loses to the body, the top under a jacket and the jacket.)
    'shade': -0.08,
  };
  // See-through slots: one surface each, in their tint (untextured).
  final clearSurfaces = <String, Surface>{};
  Surface? clearSurface(String? slot) {
    final t = clearTint(model.spec.clear[slot]);
    if (slot == null || t == null) return null;
    return clearSurfaces[slot] ??= Surface(
      color: t.color,
      lit: lit,
      // (Its far side shows through its near one.)
      doubleSided: true,
      clear: t.kind.look,
      name: 'clear $slot',
    );
  }

  // What is worn at [slot] is on the gear page (its bias is the gear's).
  bool onGear(String slot) =>
      FacetParts.accessoryOf(
        model.spec,
        PartSlot.values.firstWhere((p) => p.name == slot),
      )?.gear ??
      true;
  for (final entry in model.parts.entries) {
    final fm = entry.value;
    final clearSlot = entry.key.startsWith('clear:')
        ? entry.key.substring(6)
        : null;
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
          material: clearSurface(clearSlot) ?? surfaces[entry.key],
          // (Lenses lie in their frames, a hair over them.)
          depthBias:
              (clearSlot == null
                  ? bias[entry.key]!
                  : clearSlot == PartSlot.face.name
                  ? bias['gear']! + 0.002
                  : bias[onGear(clearSlot) ? 'gear' : 'acc']!) *
              k,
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
  // Moving parts: rigid pieces on their joints, turning about a pivot.
  final moving = <_Moving>[];
  for (final (mi, (m, fm)) in model.movers.indexed) {
    final p = Float32List.fromList(fm.mesh.positions);
    for (var i = 0; i < p.length; i += 3) {
      p[i] -= m.pivot.x;
      p[i + 1] -= m.pivot.y;
      p[i + 2] -= m.pivot.z;
    }
    final parent = joints[facetJoints[m.joint]]!;
    final node = Node(
      name: 'move:${m.name}',
      mesh: Mesh(
        positions: p,
        normals: Float32List.fromList(fm.mesh.normals),
        uvs: fm.mesh.uvs,
        indices: fm.mesh.indices,
        colors: lit ? null : fm.mesh.colors,
      ),
      material:
          clearSurface(
            mi < model.moverSlots.length ? model.moverSlots[mi] : null,
          ) ??
          surfaces[m.gear ? 'gear' : 'acc'],
      // (Earrings hang under the hair; a hat's parts stand over it.)
      depthBias: (m.gear ? 0.025 : 0.05) * k,
      position: m.pivot - at[facetJoints[m.joint]]!,
    );
    parent.add(node);
    moving.add(_Moving(m, node, parent));
  }
  return FacetCharacter._(
    model,
    root,
    joints,
    page,
    faces,
    headSurface,
    moving,
    gear,
  );
}

/// Builds [spec] in one step.
Future<FacetCharacter> buildFacet(
  FacetSpec spec, {
  FacetLook look = FacetLook.ps1,
  bool lit = false,
}) => instantiateFacet(FacetModel.build(spec, look), lit: lit);

/// A moving part in a scene, and where its spring is.
class _Moving {
  _Moving(this.mover, this.node, this.parent) : rest = node.position.clone();
  final FacetMover mover;
  final Node node, parent;
  final Vector3 rest;
  double? _time;
  Vector3 _tip = Vector3.zero(), _vel = Vector3.zero();

  void update(double time, Matrix4 joint, Matrix4 base) {
    final m = mover;
    switch (m.kind) {
      case MoverKind.spin:
        node.rotation = Quaternion.axisAngle(
          m.axis,
          2 * math.pi * (m.rate * time + m.phase),
        );
      case MoverKind.bob:
        node.position =
            rest +
            m.axis *
                (m.length * math.sin(2 * math.pi * (m.rate * time + m.phase)));
      case MoverKind.spring || MoverKind.hang:
        final turn = joint.getRotation();
        final pivot = joint.transformed3(rest);
        // Where its heavy end would be at rest, with a slow idle sway.
        final side = turn.transformed(_across(m.axis));
        final sway =
            math.sin(2 * math.pi * (0.7 * time + m.phase)) * m.length * 0.07;
        // (What hangs keeps mostly to the body's upright, not the
        // joint's.)
        final along = m.kind == MoverKind.hang
            ? (base.getRotation().transformed(m.axis) * 0.8 +
                      turn.transformed(m.axis) * 0.2)
                  .normalized()
            : turn.transformed(m.axis);
        final home = pivot + along * m.length + side * sway;
        final last = _time;
        final dt = last == null ? -1.0 : time - last;
        if (dt <= 0 || dt > 0.25) {
          _tip = home;
          _vel = Vector3.zero();
        } else {
          // A soft, underdamped spring toward home, in small steps.
          final w = 2 * math.pi * m.rate, steps = (dt / 0.008).ceil();
          final h = dt / steps;
          for (var i = 0; i < steps; i++) {
            final a = (home - _tip) * (w * w) - _vel * (2 * 0.16 * w);
            _vel += a * h;
            _tip += _vel * h;
          }
          // (It is a rod: its end stays at arm's length from the pivot.)
          final arm = _tip - pivot;
          if (arm.length > 1e-6) _tip = pivot + arm.normalized() * m.length;
        }
        _time = time;
        final local = turn.transposed().transformed(
          (_tip - pivot).normalized(),
        );
        node.rotation = Quaternion.fromTwoVectors(m.axis, local);
    }
  }

  static Vector3 _across(Vector3 axis) {
    final a = axis.cross(Vector3(0, 0, 1));
    return a.length < 0.1 ? Vector3(1, 0, 0) : a.normalized();
  }
}
