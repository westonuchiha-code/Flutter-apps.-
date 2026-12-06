// Copied unchanged from apps/puppet_stage/lib/src/moves_gait.dart (Character Creator's
// minimal move player; keep in step with Puppet Stage).
// Walk and run, worked out from where the feet go. Posing a walk by leg
// angles leaves the standing foot sliding and floating: here each foot's
// path comes first (on the floor it goes straight back at the speed the
// stage moves the figure, rolling from the heel to the ball; in the air it
// swings forward), the pelvis rides at the height the legs can reach,
// turning with the leading leg, and the leg angles follow from those (two
// bone IK). The chest turns against the pelvis, the arms swing against the
// legs with the fore arms a moment behind, and the head stays on its line.
//
// The lengths are those of the base figure (the angles suit any figure of
// about its build; 'lift' scales with size as in every move).
import 'dart:math' as math;

import 'moves.dart';

const _thigh = 0.365, _shin = 0.355;

/// The hip joints: height standing, and how far out from the middle.
const _hipY = 0.825, _hipX = 0.076;

/// The ankle above the floor standing; the tip of the shoe (what the foot
/// rolls over as the heel comes up) ahead of the ankle and above the floor.
const _ankleY = 0.105, _ballZ = 0.21, _ballY = 0.0;

/// Metres of 'lift' per metre (the base figure's size).
const _size = 0.865 / 0.95;

const _deg = 180 / math.pi;

class Gait {
  const Gait({
    required this.speed,
    required this.onFloor,
    required this.reach,
    required this.heelOff,
    required this.strike,
    required this.clearance,
    required this.high,
    required this.dip,
    required this.dipAt,
    required this.turn,
    required this.lean,
    required this.armSwing,
    required this.elbow,
    required this.elbowSwing,
    required this.armOut,
    required this.kick,
    required this.pullBack,
  });

  /// Metres the floor goes by in one cycle (two steps).
  final double speed;

  /// The part of the cycle a foot is on the floor.
  final double onFloor;

  /// How far ahead of the hips the ankle lands, metres.
  final double reach;

  /// Foot pitch in degrees (toes down) as it leaves the floor, and as the
  /// heel lands (toes up: negative).
  final double heelOff, strike;

  /// How high the ankle swings, metres.
  final double clearance;

  /// The hip joints' height at its highest, how far it dips, and where in
  /// the step it is lowest (0 = as the heel lands, 0.5 = mid step).
  final double high, dip, dipAt;

  /// Degrees the pelvis turns with the leading leg.
  final double turn;

  /// Degrees the body leans forward.
  final double lean;

  /// Degrees the upper arms swing; the elbow's bend and how much it opens
  /// and closes; how far the arms are held out.
  final double armSwing, elbow, elbowSwing, armOut;

  /// How much the heel kicks up behind in the swing (0 walk, 1 run).
  final double kick;

  /// How much of the floor's speed the foot has picked up as it lands.
  final double pullBack;
}

const walkGait = Gait(
  speed: 1.3,
  onFloor: 0.56,
  reach: 0.27,
  heelOff: 34,
  strike: -14,
  clearance: 0.055,
  high: 0.815,
  dip: 0.035,
  dipAt: 0.08,
  turn: 5,
  lean: 2,
  armSwing: 20,
  elbow: 16,
  elbowSwing: 9,
  armOut: 6,
  kick: 0.15,
  pullBack: 0.5,
);

const runGait = Gait(
  speed: 3.6 * 0.62,
  onFloor: 0.3,
  reach: 0.2,
  heelOff: 44,
  strike: -4,
  clearance: 0.12,
  high: 0.8,
  dip: 0.055,
  dipAt: 0.5,
  turn: 8,
  lean: 11,
  armSwing: 36,
  elbow: 82,
  elbowSwing: 14,
  armOut: 8,
  kick: 1,
  pullBack: 0.85,
);

double _ease(double u) => u * u * (3 - 2 * u);

/// The ankle of the foot that lands at phase 0: (z ahead of the hips, y
/// above the floor, foot pitch in degrees with toes down positive).
(double, double, double) _foot(Gait g, double p) {
  final d = g.onFloor;
  (double, double) ankleOverBall(double pitch) {
    final a = pitch / _deg, c = math.cos(a), s = math.sin(a);
    const y = _ankleY - _ballY;
    return (y * s - _ballZ * c, _ballY + y * c + _ballZ * s);
  }

  // Where the ball of the foot is while it stands.
  double ball(double q) => g.reach + _ballZ - g.speed * q;
  // The heel comes off the floor over the last part of the stance.
  double pitchOnFloor(double q) {
    final u = q / d;
    if (u < 0.14) return g.strike * (1 - _ease(u / 0.14));
    if (u < 0.58) return 0;
    final v = (u - 0.58) / 0.42;
    return g.heelOff * v * v;
  }

  if (p < d) {
    final pitch = pitchOnFloor(p);
    if (pitch <= 0) {
      // Flat, or rolling down from the heel (which is 5 cm behind the
      // ankle: the ankle rides a little higher).
      return (
        ball(p) - _ballZ,
        _ankleY + 0.05 * math.sin(-pitch / _deg),
        pitch,
      );
    }
    final (z, y) = ankleOverBall(pitch);
    return (ball(p) + z, y, pitch);
  }
  // In the air: from where it left the floor to where it lands.
  final (z0, y0) = ankleOverBall(g.heelOff);
  final from = (ball(d) + z0, y0);
  final to = (g.reach, _ankleY + 0.05 * math.sin(-g.strike / _deg));
  final u = (p - d) / (1 - d);
  // It leaves the floor going back with it, swings through, and is drawn
  // back again before it lands, so it meets the floor at the floor's speed
  // (a foot still swinging forward as it lands skids).
  final span = to.$1 - from.$1;
  final off = -g.speed * (1 - d) * 0.45, on = -g.speed * (1 - d) * g.pullBack;
  final u2 = u * u, u3 = u2 * u;
  final along =
      ((u3 - 2 * u2 + u) * off + (-2 * u3 + 3 * u2) * span + (u3 - u2) * on) /
      span;
  final up =
      g.clearance * math.pow(math.sin(math.pi * u), 1.3) +
      g.kick *
          0.2 *
          math.pow(math.sin(math.pi * math.pow(u, 0.6)), 2) *
          (1 - u);
  final pitch =
      g.heelOff + (g.strike - g.heelOff) * _ease(math.pow(u, 0.7).toDouble());
  return (
    from.$1 + (to.$1 - from.$1) * along,
    from.$2 + (to.$2 - from.$2) * u + up,
    pitch,
  );
}

/// Upper and lower leg bend in degrees for an ankle [dz] ahead of and [dy]
/// below its hip joint.
(double, double) _leg(double dz, double dy) {
  const reach = _thigh + _shin - 0.002;
  final d = math.min(math.sqrt(dz * dz + dy * dy), reach);
  final knee = math.acos(
    ((_thigh * _thigh + _shin * _shin - d * d) / (2 * _thigh * _shin)).clamp(
      -1.0,
      1.0,
    ),
  );
  final toAnkle = math.atan2(dz, dy);
  final inside = math.acos(
    ((_thigh * _thigh + d * d - _shin * _shin) / (2 * _thigh * d)).clamp(
      -1.0,
      1.0,
    ),
  );
  return (-(toAnkle + inside) * _deg, 180 - knee * _deg);
}

/// The move [id] ([duration] seconds a cycle) walked or run as [g].
Move gaitMove(String id, String label, double duration, Gait g) {
  const n = 48;
  const tau = 2 * math.pi;
  // The pelvis: its turn, and the height both legs can reach.
  double turnAt(double p) => -g.turn * math.cos(tau * p);
  final feet = [
    for (var i = 0; i < n; i++) (_foot(g, i / n), _foot(g, (i / n + 0.5) % 1)),
  ];
  var height = <double>[];
  for (var i = 0; i < n; i++) {
    final p = i / n;
    var h =
        g.high - g.dip * (0.5 + 0.5 * math.cos(2 * tau * (p - g.dipAt * 0.5)));
    final back = _hipX * math.sin(turnAt(p) / _deg);
    for (final (f, side, q) in [
      (feet[i].$1, -1.0, p),
      (feet[i].$2, 1.0, (p + 0.5) % 1),
    ]) {
      // A foot in the air does not hold the pelvis down.
      if (q > g.onFloor + 0.04 && q < 0.97) continue;
      final dz = f.$1 - side * back;
      const reach = _thigh + _shin - 0.004;
      if (dz.abs() < reach) {
        h = math.min(h, f.$2 + math.sqrt(reach * reach - dz * dz));
      }
    }
    height.add(h);
  }
  // Round off the corners where a leg ran out of reach.
  for (var pass = 0; pass < 3; pass++) {
    height = [
      for (var i = 0; i < n; i++)
        math.min(
          height[i],
          (height[(i + n - 1) % n] + 2 * height[i] + height[(i + 1) % n]) / 4,
        ),
    ];
  }
  final keys = <(double, Pose)>[];
  for (var i = 0; i <= n; i++) {
    final k = i % n, p = k / n;
    final turn = turnAt(p);
    final back = _hipX * math.sin(turn / _deg);
    final (l, r) = feet[k];
    final (ul, ll) = _leg(l.$1 + back, height[k] - l.$2);
    final (ur, lr) = _leg(r.$1 - back, height[k] - r.$2);
    // Arms against the legs (the left arm is back as the left foot lands),
    // the fore arms a moment behind, bending more as they come forward.
    double arm(double q) => g.armSwing * math.cos(tau * q);
    double fore(double q) =>
        -(g.elbow + g.elbowSwing * math.cos(tau * (q - 0.07)));
    final step = math.cos(2 * tau * (p - 0.06));
    keys.add((
      i == n ? duration : duration * p,
      {
        'lift': ((height[k] - _hipY) / _size, 0, 0),
        'hips': (0, turn, 0),
        'spine': (g.lean * 0.6, -turn * 1.5, 0),
        'chest': (g.lean * 0.4 + 0.8 * step, -turn * 0.7, 0),
        'neck': (-g.lean * 0.3 - 0.5 * step, turn * 0.7, 0),
        'head': (-g.lean * 0.3, turn * 0.5, 0),
        'upperLegL': (ul, -turn, 0),
        'lowerLegL': (ll, 0, 0),
        'footL': (l.$3 - ul - ll, 0, 0),
        'upperLegR': (ur, -turn, 0),
        'lowerLegR': (lr, 0, 0),
        'footR': (r.$3 - ur - lr, 0, 0),
        'upperArmL': (arm(p - 0.02), 0, g.armOut),
        'upperArmR': (arm(p + 0.48), 0, -g.armOut),
        'lowerArmL': (fore(p + 0.5), 0, 0),
        'lowerArmR': (fore(p), 0, 0),
      },
    ));
  }
  return Move(id, label, duration, keys, grounded: true, floorSlack: 0.012);
}

/// Leg and foot angles that keep both feet standing where they are while
/// the hips are [lift] up and slid [x] to the side and [z] forward (in the
/// units of a pose's 'lift' and 'slide'). Hips above the legs' reach bring
/// the heels up. [level]: the move levels its feet itself.
Pose plantedLegs(double lift, double x, double z, {bool level = false}) {
  const reach = _thigh + _shin - 0.004;
  final dx = x * _size, dz = -z * _size;
  var down = math.sqrt(math.pow(_hipY + lift * _size - _ankleY, 2) + dx * dx);
  final most = math.sqrt(reach * reach - dz * dz);
  var heel = 0.0;
  if (down > most) {
    heel = math.asin(((down - most) / _ballZ).clamp(0.0, 0.9));
    down = most;
  }
  final (upper, lower) = _leg(dz, down);
  final side = math.atan2(dx, _hipY + lift * _size - _ankleY) * _deg;
  final foot = heel * _deg - (level ? 0 : upper + lower);
  return {
    for (final s in ['L', 'R']) ...{
      'upperLeg$s': (upper, 0, -side),
      'lowerLeg$s': (lower, 0, 0),
      'foot$s': (foot, 0, side),
    },
  };
}
