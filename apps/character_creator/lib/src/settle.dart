/// Waits for input to go quiet before heavy work (a character rebuilt
/// with new textures): stepping through options with the d-pad shows each
/// label at once, but the model is built once the presses stop for
/// [quiet], with the latest value. Driven by a ticker's time (no timers,
/// so widget tests' fake time drives it too).
class Settle {
  Settle([this.quiet = defaultQuiet]);

  /// How long input must stay quiet.
  Duration quiet;

  /// The creator's: about a quarter of a second.
  static const defaultQuiet = Duration(milliseconds: 250);

  Duration? _since;
  Duration _now = Duration.zero;

  /// Whether work is waiting for quiet.
  bool get pending => _since != null;

  /// The clock moves on (a ticker's elapsed time).
  void time(Duration now) => _now = now;

  /// Something changed: wait [quiet] from now (again).
  void poke() => _since = _now;

  /// Whether the waiting work should run now: pending, and quiet for
  /// long enough. Clears it when it says yes.
  bool due() {
    final s = _since;
    if (s == null || _now - s < quiet) return false;
    _since = null;
    return true;
  }

  /// Forgets what was waiting (run it now instead).
  void clear() => _since = null;
}
