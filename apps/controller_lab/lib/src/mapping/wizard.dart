import '../model/controls.dart';
import 'kinds.dart';
import 'mapping.dart';

/// What a step got.
class Captured {
  const Captured(this.input, this.binding, this.step);
  final RawInput input;
  final Binding binding;
  final MapStep step;
}

/// The mapping wizard, without any UI: "press <button>" one step at a
/// time, read from the raw joystick ([PadState.buttons], axes, hats).
/// [begin] notes how everything rests; each [feed] looks for something
/// new; after each capture it waits until everything is let go.
class MappingWizard {
  MappingWizard({
    required this.kind,
    required this.guid,
    required this.name,
    this.platform = '',
  }) : steps = kind.steps,
       captured = List.filled(kind.steps.length, null);

  /// How far an axis must move from rest to count (half of a stick).
  static const moveThreshold = 16000;

  /// How close to rest everything must come back before the next step.
  static const restSlack = 8000;

  final PadKind kind;
  final String guid, name, platform;
  final List<MapStep> steps;
  final List<Captured?> captured;
  int index = 0;

  /// What just happened ("Heard button 3", "Already used for A").
  String? message;

  List<bool>? _restButtons;
  List<int>? _restAxes, _restHats;
  bool _armed = false;

  bool get started => _restAxes != null;
  bool get done => index >= steps.length;
  MapStep? get step => done ? null : steps[index];

  /// A press was heard and the wizard waits for everything to be let go.
  bool get waitingForRelease => started && !done && !_armed;

  Iterable<Captured> get bound => captured.whereType<Captured>();

  /// Notes the rest position (nothing should be held) and starts.
  void begin(PadState s) {
    _restButtons = List.of(s.buttons);
    _restAxes = List.of(s.axes);
    _restHats = List.of(s.hats);
    index = 0;
    captured.fillRange(0, captured.length, null);
    message = null;
    _armed = _atRest(s);
  }

  /// Reads [s]; true when something changed (a step done, a message).
  bool feed(PadState s) {
    if (!started || done) return false;
    if (!_armed) {
      _fixRestingTrigger(s);
      if (!_atRest(s)) return false;
      _armed = true;
      // Nothing is held now, so there is nothing new to detect either.
      return true;
    }
    final st = steps[index];
    final (input, why) = _detect(s, st);
    if (input == null) {
      if (why != null && why != message) {
        message = why;
        return true;
      }
      return false;
    }
    for (final c in bound) {
      if (_clash(c, input, st)) {
        final m = 'Already used for ${c.step.name}: press another, or Skip.';
        if (m == message) return false;
        message = m;
        return true;
      }
    }
    captured[index] = Captured(input, Binding(st.field, _value(st, input)), st);
    message = 'Heard ${input.label}';
    index++;
    _armed = false;
    return true;
  }

  void skip() {
    if (done) return;
    captured[index] = null;
    message = 'Skipped ${steps[index].name}';
    index++;
  }

  void back() {
    if (index == 0) return;
    index--;
    captured[index] = null;
    message = null;
  }

  /// The mapping so far (only the steps that were bound).
  GamepadMapping mapping() => GamepadMapping(
    guid: guid,
    name: name,
    platform: platform,
    bindings: [for (final c in bound) c.binding],
  );

  bool _atRest(PadState s) {
    final rb = _restButtons!, ra = _restAxes!, rh = _restHats!;
    for (var i = 0; i < s.buttons.length; i++) {
      if (s.buttons[i] && !(i < rb.length && rb[i])) return false;
    }
    for (var i = 0; i < s.hats.length; i++) {
      if (s.hats[i] != (i < rh.length ? rh[i] : 0)) return false;
    }
    for (var i = 0; i < s.axes.length; i++) {
      if ((s.axes[i] - (i < ra.length ? ra[i] : 0)).abs() > restSlack) {
        return false;
      }
    }
    return true;
  }

  /// Some drivers report a trigger at 0 until it's first touched, then
  /// rest it at -32768. If the axis just bound as "+half" now sits at the
  /// far end, it is really a full-range trigger: rebind it that way.
  void _fixRestingTrigger(PadState s) {
    if (index == 0) return;
    final c = captured[index - 1];
    final in_ = c?.input;
    if (c == null || in_ is! RawAxis || in_.full) return;
    if (c.step.kind != StepKind.trigger && c.step.kind != StepKind.button) {
      return;
    }
    final v = s.axes[in_.index];
    final atFar = in_.positive ? v < -24000 : v > 24000;
    if (!atFar) return;
    _restAxes![in_.index] = v;
    final full = RawAxis(in_.index, positive: in_.positive, full: true);
    captured[index - 1] = Captured(
      full,
      Binding(c.step.field, _value(c.step, full)),
      c.step,
    );
  }

  /// What was moved, or why nothing counts yet.
  (RawInput?, String?) _detect(PadState s, MapStep st) {
    final rb = _restButtons!, ra = _restAxes!, rh = _restHats!;
    RawButton? button;
    RawHat? hat;
    RawAxis? axis, centred;
    var best = 0, bestCentred = 0;
    for (var i = 0; i < s.buttons.length; i++) {
      if (s.buttons[i] && !(i < rb.length && rb[i])) {
        button = RawButton(i);
        break;
      }
    }
    for (var i = 0; i < s.hats.length && hat == null; i++) {
      final fresh = s.hats[i] & ~(i < rh.length ? rh[i] : 0);
      for (final bit in const [1, 2, 4, 8]) {
        if (fresh & bit != 0) {
          hat = RawHat(i, bit);
          break;
        }
      }
    }
    for (var i = 0; i < s.axes.length; i++) {
      final rest = i < ra.length ? ra[i] : 0;
      final d = s.axes[i] - rest;
      if (d.abs() <= moveThreshold) continue;
      final full = rest.abs() > 24000;
      final a = RawAxis(i, positive: d > 0, full: full);
      if (d.abs() > best) {
        best = d.abs();
        axis = a;
      }
      if (!full && d.abs() > bestCentred) {
        bestCentred = d.abs();
        centred = a;
      }
    }
    switch (st.kind) {
      case StepKind.stickX || StepKind.stickY:
        if (centred != null) return (centred, null);
        if (button != null || hat != null || axis != null) {
          return (null, 'That was a button: move the ${st.name}.');
        }
        return (null, null);
      case StepKind.trigger:
        return (axis ?? button ?? hat, null);
      case StepKind.button:
        return (button ?? hat ?? axis, null);
    }
  }

  static bool _clash(Captured c, RawInput input, MapStep st) {
    if (c.input == input) return true;
    final a = c.input, b = input;
    if (a is RawAxis && b is RawAxis && a.index == b.index) {
      final stick = {StepKind.stickX, StepKind.stickY};
      return stick.contains(c.step.kind) ||
          stick.contains(st.kind) ||
          a.full ||
          b.full;
    }
    return false;
  }

  static String _value(MapStep st, RawInput input) {
    switch (input) {
      case RawButton(:final index):
        return 'b$index';
      case RawHat(:final index, :final bit):
        return 'h$index.$bit';
      case RawAxis(:final index, :final positive, :final full):
        switch (st.kind) {
          case StepKind.stickX:
            return positive ? 'a$index' : 'a$index~';
          case StepKind.stickY:
            // Asked to push up, which is negative in SDL.
            return positive ? 'a$index~' : 'a$index';
          case StepKind.trigger || StepKind.button:
            if (full) return positive ? 'a$index' : 'a$index~';
            return positive ? '+a$index' : '-a$index';
        }
    }
  }
}
