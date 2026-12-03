import 'dart:math' as math;

/// The right stick and the triggers as amounts (the left stick and the
/// d-pad are directions: see `PadButton`). [rx] grows to the right and
/// [ry] upward, both -1..1 with the dead zone taken out; [lt] and [rt]
/// are 0..1.
class PadAxes {
  const PadAxes({this.rx = 0, this.ry = 0, this.lt = 0, this.rt = 0});
  final double rx, ry, lt, rt;

  static const zero = PadAxes();

  /// Nothing is pushed or squeezed.
  bool get idle => rx == 0 && ry == 0 && lt == 0 && rt == 0;

  /// How far anything is pushed (to pick the pad in use).
  double get amount => math.max(math.max(rx.abs(), ry.abs()), math.max(lt, rt));

  /// A stick axis from its raw reading: [value] off centre, out of
  /// [full], with [dead] of it ignored round the middle.
  static double stick(num value, num full, [double dead = 0.24]) {
    final v = (value / full).clamp(-1.0, 1.0);
    if (v.abs() <= dead) return 0;
    return (v.abs() - dead) / (1 - dead) * v.sign;
  }

  /// A trigger from its raw reading, with a little slack at rest.
  static double trigger(num value, num full, [double dead = 0.12]) {
    final v = (value / full).clamp(0.0, 1.0);
    return v <= dead ? 0 : (v - dead) / (1 - dead);
  }

  @override
  String toString() => 'PadAxes(rx $rx, ry $ry, lt $lt, rt $rt)';
}

/// A `PadSource` that can also say how far the right stick and the
/// triggers are pushed (asked after each read).
abstract class PadAxesSource {
  /// The pad pushed furthest, or null if none is.
  PadAxes? axes();
}
