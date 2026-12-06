// Copied unchanged from apps/puppet_stage/lib/src/hand_place.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// Hands put where they have to be. A hand posed by angles lands somewhere
// else on every body: a kid's short arm puts a mic on top of the head, and
// two hands that clap on one figure pass through each other on the next.
// Here the arms of such a move are solved, key by key, on the figure the
// clip is built for:
//
//  * a mic held to the mouth: the fist a little in front of the lips and
//    just under them, the grip pointing at them, riding with every nod;
//  * clapping: the palms turned to face each other, the fingers side by
//    side, meeting flat and exactly at their surfaces, a short way apart
//    again after the hit and wide before the next.
//  * folded arms: one fore arm lying over the other, the under one
//    against the chest, each hand out past the other elbow, so the arms
//    rest on each other instead of passing through;
//  * fore arms on the knees (a low squat), the hands hanging;
//  * two hands on one grip (a sword): they go where the keys send them,
//    but round the head, never through it, elbows out.
import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

/// The moves whose right hand holds a mic to the mouth.
const _micMoves = {'rapMic'};

/// Clapping: the phases (0 to 1 round the loop) of the hits, and whether
/// the hands are over the head.
const _clapMoves = <String, (List<double>, bool)>{
  'clap': ([0.5], false),
  'clapHigh': ([0.25, 0.75], true),
};

/// Moves that stand with the arms folded, that rest the fore arms on the
/// knees, and that hold one thing in both hands.
const _foldMoves = {'stance'};
const _kneeMoves = {'squatLow'};
const _gripMoves = {'swordCut'};

/// The hand joints [placeHands] turns in move [id] (a clip of it needs
/// their channels).
Set<String> placedHands(String id) => _micMoves.contains(id)
    ? const {'handR'}
    : _clapMoves.containsKey(id) ||
          _foldMoves.contains(id) ||
          _kneeMoves.contains(id) ||
          _gripMoves.contains(id)
    ? const {'handL', 'handR'}
    : const {};

/// From the lips to the middle of the fist that holds the mic (metres).
const _lipsToGrip = 0.085;

Quaternion _arc(Vector3 from, Vector3 to) {
  final d = from.dot(to);
  if (d > 0.999999) return Quaternion.identity();
  if (d < -0.999999) {
    var side = from.cross(Vector3(1, 0, 0));
    if (side.length2 < 1e-6) side = from.cross(Vector3(0, 1, 0));
    return Quaternion.axisAngle(side.normalized(), math.pi);
  }
  final axis = from.cross(to).normalized();
  return Quaternion.axisAngle(axis, math.acos(d.clamp(-1.0, 1.0)));
}

Quaternion _turn(Matrix4 world) =>
    Quaternion.fromRotation(world.getRotation())..normalize();

Quaternion _frame(Vector3 x, Vector3 y, Vector3 z) => _turn(
  Matrix4(x.x, x.y, x.z, 0, y.x, y.y, y.z, 0, z.x, z.y, z.z, 0, 0, 0, 0, 1),
);

Map<String, Matrix4> _worlds(Node root) {
  final out = <String, Matrix4>{};
  for (final child in root.children) {
    child.visit(Matrix4.identity(), (n, w) {
      if (n.name.isNotEmpty) out[n.name] = w.clone();
    });
  }
  return out;
}

/// The skin that follows [joint] (nearly) alone, as the figure stands at
/// rest; [only] keeps to the meshes whose name has it, if any does.
List<Vector3> _skinOf(Node root, Node joint, {String? only}) {
  List<Vector3> scan(bool named) {
    final out = <Vector3>[];
    for (final child in root.children) {
      child.visit(Matrix4.identity(), (n, _) {
        final mesh = n.mesh, skin = n.skin;
        if (mesh == null || skin == null) return;
        if (named && !n.name.toLowerCase().contains(only!)) return;
        final at = skin.joints.indexOf(joint);
        if (at < 0) return;
        final per = skin.jointIndices.length ~/ mesh.vertexCount;
        for (var v = 0; v < mesh.vertexCount; v++) {
          var w = 0.0;
          for (var k = 0; k < per; k++) {
            if (skin.jointIndices[v * per + k] == at) {
              w += skin.weights[v * per + k];
            }
          }
          if (w < 0.9) continue;
          out.add(
            Vector3(
              skin.bindPositions[v * 3],
              skin.bindPositions[v * 3 + 1],
              skin.bindPositions[v * 3 + 2],
            ),
          );
        }
      });
    }
    return out;
  }

  if (only != null) {
    final named = scan(true);
    if (named.isNotEmpty) return named;
  }
  return scan(false);
}

/// Where the lips are (the figure standing at rest): read off the front
/// of the head's own skin, a sixth of the way up from the chin. A figure
/// without a skinned head gets a guess from its size.
Vector3 _lips(Node root, Node head, Vector3 at, double size) {
  final skin = _skinOf(root, head, only: 'head');
  var top = at.y;
  final front = <(double, double)>[];
  for (final p in skin) {
    top = math.max(top, p.y);
    if ((p.x - at.x).abs() < 0.025 * size && p.z > at.z) {
      front.add((p.y, p.z - at.z));
    }
  }
  if (front.length < 4) return at + Vector3(0, 0.06 * size, 0.11 * size);
  var reach = 0.0;
  for (final p in front) {
    reach = math.max(reach, p.$2);
  }
  var chin = top;
  for (final p in front) {
    if (p.$2 > reach * 0.5) chin = math.min(chin, p.$1);
  }
  final tall = top - chin;
  final y = chin + tall * 0.17;
  var z = 0.0;
  for (final p in front) {
    if ((p.$1 - y).abs() < tall * 0.05) z = math.max(z, p.$2);
  }
  if (z == 0) z = reach * 0.88;
  return Vector3(at.x, y, at.z + z);
}

/// One arm of the figure, as it is made: its joints, their channels in
/// the clip, and how long its bones are.
class _Arm {
  _Arm(this.side, this.upper, this.lower, this.hand, this.cu, this.cl, this.ch);

  static _Arm? of(String side, Map<String, Node> joints, AnimationClip clip) {
    final upper = joints['upperArm$side'];
    final lower = joints['lowerArm$side'];
    final hand = joints['hand$side'];
    if (upper == null || lower == null || hand == null) return null;
    Channel? of(Node n) {
      for (final ch in clip.channels) {
        if (ch.target == n && ch.path == AnimPath.rotation) return ch;
      }
      return null;
    }

    final cu = of(upper), cl = of(lower), ch = of(hand);
    if (cu == null || cl == null || ch == null) return null;
    return _Arm(side, upper, lower, hand, cu, cl, ch);
  }

  final String side;
  final Node upper, lower, hand;
  final Channel cu, cl, ch;
  late double l1, l2;
  late Quaternion ru, rl, rh;

  /// 1 for the figure's left arm (at +x), -1 for its right.
  double get sign => side == 'L' ? 1 : -1;

  void measure(Map<String, Matrix4> rest) {
    final s = rest[upper.name]!.getTranslation();
    final e = rest[lower.name]!.getTranslation();
    final w = rest[hand.name]!.getTranslation();
    l1 = (e - s).length;
    l2 = (w - e).length;
    ru = _turn(rest[upper.name]!);
    rl = _turn(rest[lower.name]!);
    rh = _turn(rest[hand.name]!);
  }

  /// How thick the fore arm is (its skin's distance from the bone).
  double thick(Node root, Map<String, Matrix4> rest) {
    final a = rest[lower.name]!.getTranslation();
    final b = rest[hand.name]!.getTranslation();
    final skin = _skinOf(root, lower);
    if (skin.length < 6) return 0.035 * l2 / 0.235;
    final ab = b - a;
    final d = [
      for (final p in skin)
        (p - (a + ab * ((p - a).dot(ab) / ab.length2).clamp(0.0, 1.0))).length,
    ]..sort();
    return d[(d.length * 0.6).floor()];
  }

  /// The arm with its wrist at [wrist] (as near as it reaches), the elbow
  /// towards [pole], the hand turned by [turn] from how it hangs at rest.
  /// Returns the three joints' turns in the world, and how far the wrist
  /// is bent (radians).
  (Quaternion, Quaternion, Quaternion, double) solve(
    Map<String, Matrix4> w,
    Vector3 wrist,
    Vector3 pole,
    Quaternion? turn,
  ) {
    final shoulder = w[upper.name]!.getTranslation();
    var to = wrist - shoulder;
    var d = to.length;
    final most = (l1 + l2) * 0.985;
    if (d > most) {
      to = to * (most / d);
      d = most;
    }
    final along = to / d;
    final x = (d * d + l1 * l1 - l2 * l2) / (2 * d);
    final high = math.sqrt(math.max(0, l1 * l1 - x * x));
    var out = pole - along * pole.dot(along);
    if (out.length2 < 1e-8) out = Vector3(0, -1, 0) - along * -along.y;
    out.normalize();
    final elbow = along * x + out * high;
    final u = elbow.normalized();
    final f = (to - elbow).normalized();
    final yu = -u, zu = -out;
    final xu = yu.cross(zu).normalized();
    final yl = -f;
    final zl = xu.cross(yl).normalized();
    final fore = _frame(xu, yl, zl);
    // (no turn given: the hand goes on straight from the fore arm)
    final hand = turn ?? fore;
    return (
      _frame(xu, yu, zu),
      fore,
      hand,
      math.acos(f.dot(hand.rotated(Vector3(0, -1, 0))).clamp(-1.0, 1.0)),
    );
  }

  void _put(Channel c, int i, Quaternion q) {
    if (i > 0) {
      final v = c.values;
      final dot =
          v[i * 4 - 4] * q.x +
          v[i * 4 - 3] * q.y +
          v[i * 4 - 2] * q.z +
          v[i * 4 - 1] * q.w;
      if (dot < 0) q = Quaternion(-q.x, -q.y, -q.z, -q.w);
    }
    c.values.setAll(i * 4, [q.x, q.y, q.z, q.w]);
  }

  /// Writes what [solve] found into key [i].
  void put(
    int i,
    Map<String, Matrix4> w,
    (Quaternion, Quaternion, Quaternion, double) got,
  ) {
    // What the shoulder hangs from, as it is turned in this key.
    final above = _turn(w[upper.name]!) * upper.rotation.conjugated();
    final uw = got.$1 * ru, lw = got.$2 * rl, hw = got.$3 * rh;
    _put(cu, i, (above.conjugated() * uw)..normalize());
    _put(cl, i, (uw.conjugated() * lw)..normalize());
    _put(ch, i, (lw.conjugated() * hw)..normalize());
  }
}

/// Solves the arms of move [id], if it is one whose hands are placed, in
/// every one of the [count] keys of [clip] for the figure under [root].
/// [toRest] stands the figure as it was made.
void placeHands(
  String id,
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest,
) {
  final clap = _clapMoves[id];
  if (placedHands(id).isEmpty) return;
  final was = {for (final e in joints.entries) e.key: e.value.rotation.clone()};
  final hips = joints['hips'];
  final at = hips?.position.clone();
  if (clap != null) {
    _clap(root, joints, clip, count, toRest, clap.$1, clap.$2);
  } else if (_foldMoves.contains(id)) {
    _fold(root, joints, clip, count, toRest);
  } else if (_kneeMoves.contains(id)) {
    _onKnees(root, joints, clip, count, toRest);
  } else if (_gripMoves.contains(id)) {
    _grip(root, joints, clip, count, toRest);
  } else {
    _mic(root, joints, clip, count, toRest);
  }
  for (final e in was.entries) {
    joints[e.key]!.rotation = e.value;
  }
  if (hips != null && at != null) hips.position = at;
}

void _mic(
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest,
) {
  final head = joints['head'];
  final body = joints['chest'] ?? joints['spine'];
  final arm = _Arm.of('R', joints, clip);
  if (head == null || arm == null) return;
  toRest();
  final rest = _worlds(root);
  arm.measure(rest);
  final size = arm.l2 / 0.235;
  final headRest = rest[head.name]!;
  final lips = Matrix4.inverted(headRest)
      .transformed3(_lips(root, head, headRest.getTranslation(), size));
  // In the fist (the figure at rest, arms down): the mic runs forward and
  // a little up through the grip, which is below the wrist.
  final mic = Vector3(0, 0.15, 1).normalized();
  final grip = Vector3(0, -0.085 * size, 0.02 * size);
  final pole = Vector3(-0.6, -0.75, -0.15);

  (Quaternion, Quaternion, Quaternion, double) solve(
    Map<String, Matrix4> w,
    double roll,
  ) {
    final hw = w[head.name]!;
    // The fist goes where the lips go, and turns half as far as the head
    // does on the body (a nod does not swing the whole arm).
    final hq = _turn(hw);
    var bq = body == null ? hq : _turn(w[body.name]!);
    if (hq.x * bq.x + hq.y * bq.y + hq.z * bq.z + hq.w * bq.w < 0) {
      bq = Quaternion(-bq.x, -bq.y, -bq.z, -bq.w);
    }
    final hr = Quaternion(hq.x + bq.x, hq.y + bq.y, hq.z + bq.z, hq.w + bq.w)
      ..normalize();
    Vector3 dir(double x, double y, double z) =>
        hr.asRotationMatrix().transformed(Vector3(x, y, z)).normalized();
    final a = dir(0.3, 0.2, -1);
    // (the middle of the fist sits a little above the grip: brought
    // down so the fist, not the wrist, is level with the mouth)
    final g =
        hw.transformed3(lips.clone()) -
        a * _lipsToGrip -
        dir(0, 1, 0) * (0.04 * size);
    final r = Quaternion.axisAngle(a, roll) * _arc(mic, a);
    return arm.solve(w, g - r.asRotationMatrix().transformed(grip), pole, r);
  }

  // How the fist is turned round the mic: the turn that bends the wrist
  // least in the first key, kept for the whole move.
  clip.apply(arm.cu.times[0]);
  final first = _worlds(root);
  var roll = 0.0, least = double.infinity;
  for (var k = 0; k < 72; k++) {
    final t = k * math.pi / 36;
    final bend = solve(first, t).$4;
    if (bend < least) {
      least = bend;
      roll = t;
    }
  }
  for (var i = 0; i < count; i++) {
    clip.apply(arm.cu.times[i]);
    final w = _worlds(root);
    arm.put(i, w, solve(w, roll));
  }
}

/// How far apart the palms are, 0 to 1 of wide open, [u] of the way from
/// one hit to the next: they stay together a moment, come apart quickly
/// (the rebound) and ease out wide, then swing in faster and faster.
double _apart(double u, double period) {
  final hold = math.min(0.2, 0.03 / period);
  const open = 0.56;
  if (u < hold) return 0;
  if (u < open) {
    final v = (u - hold) / (open - hold);
    return 1 - (1 - v) * (1 - v);
  }
  final v = (u - open) / (1 - open);
  return 1 - v * v;
}

void _clap(
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest,
  List<double> hits,
  bool high,
) {
  final body = joints['chest'] ?? joints['spine'];
  final head = joints['head'];
  final left = _Arm.of('L', joints, clip), right = _Arm.of('R', joints, clip);
  if (body == null || left == null || right == null) return;
  toRest();
  final rest = _worlds(root);
  left.measure(rest);
  right.measure(rest);
  final reach = left.l1 + left.l2;
  final size = left.l2 / 0.235;
  // The hands as they hang: how long, and how far the palm stands in from
  // the wrist's middle.
  var long = 0.17 * size, thick = 0.02 * size;
  final wrist = rest[left.hand.name]!.getTranslation();
  final skin = _skinOf(root, left.hand);
  if (skin.length >= 8) {
    var low = wrist.y;
    for (final p in skin) {
      low = math.min(low, p.y);
    }
    long = wrist.y - low;
    var inner = 0.0;
    for (final p in skin) {
      final down = (wrist.y - p.y) / long;
      if (down > 0.3 && down < 0.75 && p.z < wrist.z + 0.01) {
        inner = math.max(inner, wrist.x - p.x);
      }
    }
    if (inner > 0) thick = inner;
  }
  final sl = rest[left.upper.name]!.getTranslation();
  final sr = rest[right.upper.name]!.getTranslation();
  final mid = (sl + sr) * 0.5;
  // Where the palms meet, the way the fingers point there, how wide the
  // hands open and where the elbows go (all for the figure at rest).
  Vector3 meet, fingers, pole;
  double wide;
  if (!high) {
    meet = mid + Vector3(0, -0.24 * reach, 0.6 * reach);
    fingers = Vector3(0, 0.34, 0.94).normalized();
    wide = 0.4 * reach;
    pole = Vector3(0.75, -0.65, 0);
  } else {
    // Over the head if the arms reach that far; if not (a kid's big head
    // and short arms) as high as they do, in front of it.
    var top = mid.y + 0.3 * reach, front = mid.z + 0.2 * reach, back = mid.z;
    if (head != null) {
      final all = _skinOf(root, head);
      if (all.isNotEmpty) {
        top = all.map((p) => p.y).reduce(math.max);
        front = all.map((p) => p.z).reduce(math.max);
        back = all.map((p) => p.z).reduce(math.min);
      }
    }
    fingers = Vector3(0, 1, 0.08).normalized();
    // (the wrists as high as nearly straight arms put them)
    double up(double z) {
      final across = sl.x - thick, deep = z - sl.z;
      final r = reach * 0.96;
      return sl.y +
          math.sqrt(math.max(0, r * r - across * across - deep * deep));
    }

    var z = (front + back) / 2;
    var y = up(z);
    if (y < top + 0.02) {
      z = front + 0.04 * size;
      y = up(z);
      fingers = Vector3(0, 0.85, 0.53).normalized();
    }
    meet = Vector3(0, y, z) + fingers * (long * 0.5);
    wide = 0.62 * reach;
    pole = Vector3(1, -0.15, -0.3);
  }
  final bodyRest = rest[body.name]!;
  final meetIn = Matrix4.inverted(bodyRest).transformed3(meet.clone());
  final restTurn = _turn(bodyRest);
  // The hand hangs fingers down, palm in: turned about the line through
  // both shoulders it points its fingers along [fingers], palm still in.
  final point = Quaternion.axisAngle(
    Vector3(1, 0, 0),
    math.atan2(-fingers.z, -fingers.y),
  );
  final n = count - 1;
  for (var i = 0; i < count; i++) {
    clip.apply(left.cu.times[i]);
    final w = _worlds(root);
    final phase = clip.loop && i == n ? 0.0 : i / n;
    final period = 1 / hits.length;
    var open = 1.0;
    for (final hit in hits) {
      final u = ((phase - hit) / period) % 1;
      open = math.min(open, _apart(u, clip.duration * period));
    }
    final by = _turn(w[body.name]!) * restTurn.conjugated();
    final centre = w[body.name]!.transformed3(meetIn.clone());
    for (final arm in [left, right]) {
      final s = arm.sign;
      // Open hands lean apart at the finger tips.
      final fan = Quaternion.axisAngle(
        fingers.cross(Vector3(s, 0, 0)).normalized(),
        open * (high ? 0.3 : 0.2),
      );
      final turn = by * fan * point;
      final palm =
          centre +
          by.rotated(Vector3(s * (open * wide / 2 + thick), 0, 0)) -
          by.rotated(fingers) * (open * (high ? 0.1 : 0.04) * reach);
      final at = palm - turn.rotated(Vector3(0, -long * 0.5, 0));
      arm.put(
        i,
        w,
        arm.solve(w, at, by.rotated(Vector3(s * pole.x, pole.y, pole.z)), turn),
      );
    }
  }
}

void _fold(
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest,
) {
  final body = joints['chest'] ?? joints['spine'];
  final left = _Arm.of('L', joints, clip), right = _Arm.of('R', joints, clip);
  if (body == null || left == null || right == null) return;
  toRest();
  final rest = _worlds(root);
  left.measure(rest);
  right.measure(rest);
  final reach = left.l1 + left.l2;
  final r = left.thick(root, rest);
  final sl = rest[left.upper.name]!.getTranslation();
  final sr = rest[right.upper.name]!.getTranslation();
  final mid = (sl + sr) * 0.5;
  final y = mid.y - 0.74 * left.l1;
  // How far forward the body comes at that height (clothes and all).
  final arms = {
    for (final a in [left, right]) ...[a.upper, a.lower, a.hand],
  };
  double frontAt(double height) {
    var front = mid.z + 0.1 * reach;
    var found = false;
    for (final child in root.children) {
      child.visit(Matrix4.identity(), (n, _) {
        final mesh = n.mesh, skin = n.skin;
        if (mesh == null || skin == null) return;
        final per = skin.jointIndices.length ~/ mesh.vertexCount;
        for (var v = 0; v < mesh.vertexCount; v++) {
          final py = skin.bindPositions[v * 3 + 1];
          final px = skin.bindPositions[v * 3] - mid.x;
          if ((py - height).abs() > 0.07 * reach || px.abs() > sl.x * 0.75) {
            continue;
          }
          var best = 0;
          for (var k = 1; k < per; k++) {
            if (skin.weights[v * per + k] > skin.weights[v * per + best]) {
              best = k;
            }
          }
          if (arms.contains(skin.joints[skin.jointIndices[v * per + best]])) {
            continue;
          }
          final pz = skin.bindPositions[v * 3 + 2];
          front = found ? math.max(front, pz) : pz;
          found = true;
        }
      });
    }
    return front;
  }

  final front = math.max(frontAt(y), frontAt(y - 0.1 * reach));
  final gap = 0.008 * reach / 0.49;
  // The right fore arm lies in front, the left one under it on the chest:
  // (the wrist, where the elbow wants to be).
  (Vector3, Vector3) lie(_Arm arm, bool over) {
    final s = arm.sign;
    final shoulder = arm == left ? sl : sr;
    final z = front + (over ? 4.2 * r + 2 * gap : r + gap);
    final elbow = Vector3(
      s * (sl.x + r * (over ? 1.5 : 0.9)),
      y - (over ? 0.1 : 0.13) * reach,
      over ? front * 0.6 + 2 * r : front * 0.3,
    );
    var wrist = Vector3(0, y, z);
    // Across the middle, as far as the arm reaches: the hand ends on the
    // other upper arm.
    for (var across = 0.22; across > -0.5; across -= 0.04) {
      wrist = Vector3(-s * sl.x * across, y + (over ? 0.05 : 0.0) * reach, z);
      if ((wrist - shoulder).length <= reach * 0.9) break;
    }
    return (wrist, elbow);
  }

  final back = Matrix4.inverted(rest[body.name]!);
  final plan = [
    for (final (arm, over) in [(left, false), (right, true)])
      () {
        final (wrist, elbow) = lie(arm, over);
        return (arm, back.transformed3(wrist), back.transformed3(elbow));
      }(),
  ];
  for (var i = 0; i < count; i++) {
    clip.apply(left.cu.times[i]);
    final w = _worlds(root);
    final m = w[body.name]!;
    for (final (arm, wrist, elbow) in plan) {
      final shoulder = w[arm.upper.name]!.getTranslation();
      arm.put(
        i,
        w,
        arm.solve(
          w,
          m.transformed3(wrist.clone()),
          m.transformed3(elbow.clone()) - shoulder,
          null,
        ),
      );
    }
  }
}

void _onKnees(
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest,
) {
  final left = _Arm.of('L', joints, clip), right = _Arm.of('R', joints, clip);
  if (left == null || right == null) return;
  toRest();
  final rest = _worlds(root);
  left.measure(rest);
  right.measure(rest);
  final size = left.l2 / 0.235;
  final r = left.thick(root, rest);
  // The fingers hang forward and down from the wrist.
  final hang = Quaternion.axisAngle(Vector3(1, 0, 0), -0.75);
  for (var i = 0; i < count; i++) {
    clip.apply(left.cu.times[i]);
    final w = _worlds(root);
    for (final arm in [left, right]) {
      final s = arm.sign;
      final knee = w['lowerLeg${arm.side}'];
      if (knee == null) continue;
      final k = knee.getTranslation();
      // The fore arm lies over the knee, the wrist out in front of it
      // and a little to the inside.
      final wrist =
          k + Vector3(-s * 0.06 * size, 0.085 * size + r, 0.15 * size);
      arm.put(i, w, arm.solve(w, wrist, Vector3(s * 0.9, -0.5, -0.2), hang));
    }
  }
}

void _grip(
  Node root,
  Map<String, Node> joints,
  AnimationClip clip,
  int count,
  void Function() toRest,
) {
  final head = joints['head'];
  final left = _Arm.of('L', joints, clip), right = _Arm.of('R', joints, clip);
  if (head == null || left == null || right == null) return;
  toRest();
  final rest = _worlds(root);
  left.measure(rest);
  right.measure(rest);
  final size = left.l2 / 0.235;
  // The head as a ball (hair and hat with it).
  final skin = _skinOf(root, head);
  if (skin.length < 8) return;
  var lo = skin.first.clone(), hi = skin.first.clone();
  for (final p in skin) {
    lo = Vector3(math.min(lo.x, p.x), math.min(lo.y, p.y), math.min(lo.z, p.z));
    hi = Vector3(math.max(hi.x, p.x), math.max(hi.y, p.y), math.max(hi.z, p.z));
  }
  final centre = Matrix4.inverted(rest[head.name]!)
      .transformed3((lo + hi) * 0.5);
  final ball =
      math.max(hi.x - lo.x, math.max(hi.y - lo.y, hi.z - lo.z) * 0.9) / 2;
  final clear = ball + 0.07 * size;
  for (var i = 0; i < count; i++) {
    clip.apply(left.cu.times[i]);
    final w = _worlds(root);
    final wl = w[left.hand.name]!.getTranslation();
    final wr = w[right.hand.name]!.getTranslation();
    final c = w[head.name]!.transformed3(centre.clone());
    final mid = (wl + wr) * 0.5;
    var from = mid - c;
    var shift = Vector3.zero();
    if (from.length < clear) {
      if (from.length2 < 1e-8) from = Vector3(0, 1, 0);
      shift = from.normalized() * (clear - from.length);
    }
    for (final arm in [left, right]) {
      final s = arm.sign;
      final turn = _turn(w[arm.hand.name]!) * arm.rh.conjugated();
      final at = (arm == left ? wl : wr) + shift;
      arm.put(i, w, arm.solve(w, at, Vector3(s * 0.9, -0.35, 0.15), turn));
    }
  }
}
