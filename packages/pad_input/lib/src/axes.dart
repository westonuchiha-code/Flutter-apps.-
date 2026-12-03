import 'dart:math' as math;

/// Whether the left stick also moves like the d-pad (true, the default:
/// it sends `PadButton.up` and the rest). An app that wants the left
/// stick for something else (a camera) sets it false: then only the
/// d-pad gives directions, and the stick is read from [PadAxes.lx] and
/// [PadAxes.ly].
bool leftStickAsDpad = true;

/// The sticks and the triggers as amounts (the d-pad, and the left stick
/// while [leftStickAsDpad], are directions too: see `PadButton`). [lx],
/// [rx] grow to the right and [ly], [ry] upward, all -1..1 with the dead
/// zone taken out; [lt] and [rt] are 0..1.
class PadAxes {
  const PadAxes({
    this.rx = 0,
    this.ry = 0,
    this.lt = 0,
    this.rt = 0,
    this.lx = 0,
    this.ly = 0,
  });
  final double rx, ry, lt, rt, lx, ly;

  static const zero = PadAxes();

  /// Nothing is pushed or squeezed.
  bool get idle =>
      rx == 0 && ry == 0 && lt == 0 && rt == 0 && lx == 0 && ly == 0;

  /// How far anything is pushed (to pick the pad in use).
  double get amount =>
      [rx.abs(), ry.abs(), lt, rt, lx.abs(), ly.abs()].reduce(math.max);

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
  String toString() =>
      'PadAxes(lx $lx, ly $ly, rx $rx, ry $ry, lt $lt, rt $rt)';
}

/// A `PadSource` that can also say how far the right stick and the
/// triggers are pushed (asked after each read).
abstract class PadAxesSource {
  /// The pad pushed furthest, or null if none is.
  PadAxes? axes();
}
