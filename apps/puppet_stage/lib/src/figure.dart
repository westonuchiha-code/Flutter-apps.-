import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';
import 'package:ride_kit/ride_kit.dart' as rk;

import 'cast.dart';
import 'movie.dart';
import 'props.dart';
import 'moves.dart';
import 'retarget.dart';

/// A move the Actions tab offers for a figure.
typedef MoveChoice = ({String id, String label});

/// Prefix of a model's own animations in move ids.
const ownPrefix = 'own:';

/// Something on the stage that actions drive: a built-in person or an
/// imported model.
abstract class Figure {
  /// Placed in the scene; moved and turned by the actions.
  Node get root;

  /// Joints that moves and stop-motion poses turn (null: nothing to pose).
  Character? get rig;

  /// What the Actions tab offers (not walk/run: those are actions).
  List<MoveChoice> get moves;

  /// Places and poses the figure for [st].
  void apply(ActorState st);

  /// [apply], standing on ground at [groundY], with the movie's clock at
  /// [now] (records spin, flames flicker).
  void show(ActorState st, {double groundY = 0, double now = 0}) {
    final board = _board;
    if (board != null && !_boardHeld) {
      // On a board: walking and running roll it along (the rider stands
      // still on it, sideways), and the actor's facing is the board's.
      bool rolls(String? m) => m == 'walk' || m == 'run';
      apply(
        rolls(st.move) || rolls(st.previous)
            ? st.withMove(
                rolls(st.move) ? 'idle' : st.move,
                rolls(st.previous) ? 'idle' : st.previous,
              )
            : st,
      );
      _stance();
      root.rotation =
          root.rotation * Quaternion.axisAngle(Vector3(0, 1, 0), -math.pi / 2);
      root.position.y += _lift * root.scale.y;
      board.travel(
        rolls(st.move) && st.pose == null
            ? st.moveTime *
                  (st.move == 'run' ? Movie.runSpeed : Movie.walkSpeed)
            : 0,
      );
    } else {
      apply(st);
    }
    root.position.y += groundY;
    for (final d in _decks) {
      // 33⅓ rpm.
      d.rotation = Quaternion.axisAngle(Vector3(0, 1, 0), now * 3.49);
    }
  }

  late final List<Node> _decks = [
    for (final n in _all(root))
      if (n.name == 'deck') n,
  ];

  Node? _held, _hand;
  Prop? _heldProp;

  /// Puts [prop] in the right hand (null: empty hands). Figures without a
  /// hand ignore it.
  void hold(Prop? prop, [Look? look]) {
    if (prop == _heldProp) return;
    _hand?.children.remove(_held);
    _held = _hand = null;
    _heldProp = prop;
    final hand = rig?.joints['handR'];
    if (prop == null || hand == null) return;
    final grip = Node(
      name: 'held',
      // (a mic is held just under its head, the handle out behind the
      // fist: its head is then where a hand at the mouth wants it)
      position: Vector3(0, -0.08, prop == Prop.mic ? -0.145 : 0.02),
      // Grips run along +Y: turn them to point forward out of the fist.
      rotation: Quaternion.axisAngle(Vector3(1, 0, 0), math.pi / 2),
    )..add(buildProp(prop, look ?? propLooks[prop]!));
    for (final n in _all(grip)) {
      n.depthBias = math.max(n.depthBias, 0.02);
    }
    hand.add(grip);
    _held = grip;
    _hand = hand;
  }

  rk.Ride? _board;
  bool _boardHeld = false;
  Node? _boardNode, _boardParent;
  double _lift = 0;

  /// The leg spread that puts the feet over the board's bolts (degrees
  /// about Z for the left and right thigh).
  double _spreadL = 0, _spreadR = 0;

  /// The ride on show (under the feet or in the left hand).
  rk.Ride? get board => _board;

  /// Stands the figure on [ride] (or puts it in the left hand when
  /// [held]); null takes it away. Figures without legs ignore it.
  void setBoard(rk.Ride? ride, {bool held = false}) {
    if (identical(ride, _board) && held == _boardHeld) return;
    _boardParent?.children.remove(_boardNode);
    _boardNode = _boardParent = null;
    _board = ride;
    _boardHeld = held;
    _lift = _spreadL = _spreadR = 0;
    final c = rig;
    if (ride == null || c == null) {
      _board = null;
      return;
    }
    final at = ride.attach;
    final mid = Vector3(
      (at.frontFoot.x + at.backFoot.x) / 2,
      0,
      (at.frontFoot.z + at.backFoot.z) / 2,
    );
    if (held) {
      final hand = c.joints['handL'];
      if (hand == null) {
        _board = null;
        return;
      }
      // Carried by the nose, hanging along the leg: wheels out, grip tape
      // in.
      var nose = 0.0;
      for (final p in ride.model.pieces) {
        nose = math.max(nose, p.mesh.bounds[3] + p.position.x);
      }
      final node =
          Node(
            name: 'board',
            position: Vector3(0.03, -0.05, 0),
            rotation: Quaternion.axisAngle(Vector3(0, 0, 1), math.pi / 2),
          )..add(
            Node(
              name: 'boardIn',
              position: Vector3(-(nose - 0.1), -at.standY, 0),
            )..add(ride.root),
          );
      for (final n in _all(node)) {
        n.depthBias = math.max(n.depthBias, 0.02);
      }
      hand.add(node);
      _boardNode = node;
      _boardParent = hand;
      return;
    }
    // Feet apart over the bolts: each thigh turns out (or in) so its foot
    // lands over its truck, and the hips come down by what that costs.
    final legL = c.joints['upperLegL'], legR = c.joints['upperLegR'];
    double len(String side) =>
        (c.joints['lowerLeg$side']?.position.length ?? 0.4) +
        (c.joints['foot$side']?.position.length ?? 0.4);
    double spread(Node? leg, double target, double length) => leg == null
        ? 0
        : math.asin(
            ((target - leg.position.x) / length).clamp(-0.7, 0.7).toDouble(),
          );
    final lenL = len('L'), lenR = len('R');
    _spreadL = spread(legL, at.frontFoot.x - mid.x, lenL);
    _spreadR = spread(legR, at.backFoot.x - mid.x, lenR);
    _lift =
        at.standY -
        math.max(
          lenL * (1 - math.cos(_spreadL)),
          lenR * (1 - math.cos(_spreadR)),
        );
    final node = Node(name: 'board', position: Vector3(-mid.x, -_lift, -mid.z))
      ..add(ride.root);
    root.add(node);
    _boardNode = node;
    _boardParent = root;
  }

  /// Spreads the legs over the board (after the move has posed them).
  void _stance() {
    final c = rig;
    if (c == null) return;
    for (final (side, a) in [('L', _spreadL), ('R', _spreadR)]) {
      if (a == 0) continue;
      final leg = c.joints['upperLeg$side'], foot = c.joints['foot$side'];
      if (leg != null) {
        leg.rotation = Quaternion.axisAngle(Vector3(0, 0, 1), a) * leg.rotation;
      }
      if (foot != null) {
        foot.rotation =
            Quaternion.axisAngle(Vector3(0, 0, 1), -a) * foot.rotation;
      }
    }
  }

  void _place(ActorState st) => root
    ..position = Vector3(st.x, 0, st.z)
    ..rotation = Quaternion.axisAngle(
      Vector3(0, 1, 0),
      st.facing * math.pi / 180,
    );
}

List<MoveChoice> _humanMoves() => [
  for (final m in moves)
    if (m.id != 'walk' && m.id != 'run') (id: m.id, label: m.label),
];

/// One of the blocky people or animals.
class BuiltFigure extends Figure {
  BuiltFigure(this.character, {this.labels = const {}})
    : clips = clipsFor(character);
  final Character character;
  final Map<String, AnimationClip> clips;

  /// Move names for this figure (e.g. 'call' → 'Bark').
  final Map<String, String> labels;

  @override
  Node get root => character.root;
  @override
  Character get rig => character;
  @override
  List<MoveChoice> get moves => [
    for (final m in movesFor(character.rig))
      if (m.id != 'walk' && m.id != 'run')
        (id: m.id, label: labels[m.id] ?? m.label),
  ];
  @override
  void apply(ActorState st) => applyState(character, clips, st);
}

/// A plant or a thing: no moves, but plants sway, a car's wheels turn and
/// a ball rolls when they move along.
class PropFigure extends Figure {
  PropFigure(this.root, {this.scale = 1})
    : _sway = root.find('sway'),
      _wheels = [
        for (final n in _all(root))
          if (n.name == 'wheel') n,
      ],
      _spin = root.find('spin');

  @override
  final Node root;
  final double scale;
  final Node? _sway, _spin;
  final List<Node> _wheels;

  @override
  Character? get rig => null;
  @override
  List<MoveChoice> get moves => const [];

  @override
  void apply(ActorState st) {
    _place(st);
    final sway = _sway;
    if (sway != null) {
      // A gentle breeze (it is a puppet show: always a little wind).
      final t = st.moveTime + st.x * 0.7 + st.z * 0.4;
      sway.rotation =
          Quaternion.axisAngle(Vector3(0, 0, 1), math.sin(t * 1.3) * 0.025) *
          Quaternion.axisAngle(Vector3(1, 0, 0), math.sin(t * 0.9) * 0.02);
    }
    final moving = st.move == 'walk' || st.move == 'run';
    final speed = st.move == 'run' ? Movie.runSpeed : Movie.walkSpeed;
    final distance = moving ? st.moveTime * speed : 0.0;
    for (final w in _wheels) {
      w.rotation = Quaternion.axisAngle(Vector3(1, 0, 0), distance / 0.34);
    }
    _spin?.rotation = Quaternion.axisAngle(
      Vector3(1, 0, 0),
      distance / (0.15 * scale),
    );
  }
}

/// An imported model. People with a skeleton we understand do every
/// built-in move (through a hidden blocky stand-in, see [Retarget]); any
/// model also plays its own animations.
class ModelFigure extends Figure {
  ModelFigure._(this.root, this.model, this.own, this.retarget, this.ownWalk)
    : _bind = [
        for (final n in _all(model))
          (n, n.position.clone(), n.rotation.clone(), n.scale.clone()),
      ];

  @override
  final Node root;

  /// The loaded model (under [root]).
  final Node model;

  /// The model's own animations by name.
  final Map<String, AnimationClip> own;
  final Retarget? retarget;

  /// Use the model's own walk / run / idle (when it has them) instead of
  /// the built-in ones.
  final bool ownWalk;
  late final Map<String, AnimationClip> _proxyClips = retarget == null
      ? const {}
      : clipsFor(retarget!.proxy);
  final List<(Node, Vector3, Quaternion, Vector3)> _bind;

  bool get humanoid => retarget != null;

  @override
  Character? get rig => retarget?.proxy;

  @override
  List<MoveChoice> get moves => [
    if (humanoid) ..._humanMoves(),
    for (final name in own.keys) (id: '$ownPrefix$name', label: name),
  ];

  /// The model's own clip for a built-in move, if it has one.
  String? _ownFor(String move) {
    if (!ownWalk && humanoid) return null;
    final words = switch (move) {
      'walk' => ['walk'],
      'run' => ['run', 'sprint', 'jog'],
      'idle' => ['idle', 'stand', 'breath', 'survey'],
      _ => const <String>[],
    };
    for (final w in words) {
      for (final name in own.keys) {
        final n = name.toLowerCase();
        if (n.contains(w) &&
            !n.contains('back') &&
            !n.contains('left') &&
            !n.contains('right')) {
          return name;
        }
      }
    }
    return null;
  }

  AnimationClip? _clip(String move) {
    if (move.startsWith(ownPrefix)) {
      return own[move.substring(ownPrefix.length)];
    }
    final o = _ownFor(move);
    return o == null ? null : own[o];
  }

  void _resetBind() {
    for (final (n, p, r, s) in _bind) {
      n
        ..position = p.clone()
        ..rotation = r.clone()
        ..scale = s.clone();
    }
  }

  @override
  void apply(ActorState st) {
    _place(st);
    final clip = st.pose == null ? _clip(st.move) : null;
    if (clip != null) {
      _resetBind();
      final prev = st.previous == null ? null : _clip(st.previous!);
      if (prev != null && st.blend < 1) {
        prev.apply(st.previousTime);
        clip.blend(st.moveTime, st.blend);
      } else {
        clip.apply(st.moveTime);
      }
      return;
    }
    final r = retarget;
    if (r == null) {
      _resetBind();
      return;
    }
    final prevIsOwn = st.previous != null && _clip(st.previous!) != null;
    applyState(
      r.proxy,
      _proxyClips,
      prevIsOwn
          ? ActorState(
              0,
              0,
              0,
              st.move.startsWith(ownPrefix) ? 'idle' : st.move,
              st.moveTime,
              pose: st.pose,
            )
          : ActorState(
              0,
              0,
              0,
              st.move.startsWith(ownPrefix) ? 'idle' : st.move,
              st.moveTime,
              previous: st.previous,
              previousTime: st.previousTime,
              blend: st.blend,
              pose: st.pose,
            ),
    );
    r.apply();
  }
}

Iterable<Node> _all(Node n) sync* {
  yield n;
  for (final c in n.children) {
    yield* _all(c);
  }
}

/// Loads [bytes] (.glb, .gltf or .obj) as a figure [height] metres tall,
/// turned [turn] degrees inside (for models that face away).
Future<ModelFigure> loadModelFigure(
  Uint8List bytes,
  String extension, {
  double height = 1.75,
  double turn = 0,
  bool ownWalk = true,
  String name = 'model',
}) async {
  Node node;
  var own = <String, AnimationClip>{};
  if (extension.toLowerCase() == 'obj') {
    node = loadObj(utf8.decode(bytes, allowMalformed: true), name: name);
  } else {
    final m = await loadGltfModel(bytes, name: name);
    node = m.node;
    own = m.animations;
  }
  updateSkins(node);
  final fitted = fitModel(node, height: height);
  final bones = findHumanBones(node);
  if (bones != null) {
    // Facing +Z, a person's left arm is on the +X side; some files face
    // the other way.
    final worlds = <Node, Matrix4>{};
    fitted.visit(Matrix4.identity(), (n, w) => worlds[n] = w);
    final l = worlds[bones['upperArmL']]!.getTranslation();
    final r = worlds[bones['upperArmR']]!.getTranslation();
    if ((l - r).x < 0) turn += 180;
  }
  final turnNode = Node(
    name: 'turn',
    rotation: Quaternion.axisAngle(Vector3(0, 1, 0), turn * math.pi / 180),
    children: [fitted],
  );
  final root = Node(name: 'actor', children: [turnNode]);
  final retarget = bones == null
      ? null
      : Retarget(
          buildCharacter(Kind.man, defaultLooks[Kind.man]!),
          turnNode,
          bones,
        );
  return ModelFigure._(root, turnNode, own, retarget, ownWalk);
}
