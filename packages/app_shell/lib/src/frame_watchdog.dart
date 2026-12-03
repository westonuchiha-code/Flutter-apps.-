import 'dart:ui' show FrameTiming;

/// Notices when the picture stops updating while the app is still alive:
/// the user keeps pressing buttons (and Dart keeps running) but no frame
/// reaches the screen.
///
/// Two ways it shows (both only count while the user is doing things):
/// * frames are asked for but none starts ([scheduled] stays true with no
///   [frameBuilt]): the engine's pipeline is full because the raster
///   thread (GPU side) is stuck, so Dart is not even asked to build;
/// * frames are built but none is reported drawn ([framesDrawn]) for
///   longer than the engine's 1 s batching of frame timings.
///
/// Pure logic, fed by [CrashCatcher] (SchedulerBinding's timings callback
/// and persistent frame callback, a timer calling [check]).
class FrameWatchdog {
  FrameWatchdog({
    required DateTime now,
    this.limit = const Duration(seconds: 4),
  }) : _lastBuilt = now,
       _lastDrawnReport = now;

  /// How long the picture may stand still while the user is busy.
  final Duration limit;

  /// The engine sends frame timings in batches, up to this late.
  static const batching = Duration(milliseconds: 1200);

  DateTime _lastBuilt;
  DateTime _lastDrawnReport;
  DateTime? _firstUnreported;
  DateTime? _scheduledSince;
  DateTime? _frozenAt;
  final List<String> _recent = [];

  /// Whether the picture is frozen now (since [check] said so).
  bool get frozen => _frozenAt != null;

  /// A frame started (the persistent frame callback).
  void frameBuilt(DateTime at) {
    _lastBuilt = at;
    _firstUnreported ??= at;
  }

  /// Frame timings arrived: those frames reached the screen.
  void framesDrawn(List<FrameTiming> timings, DateTime at) {
    _lastDrawnReport = at;
    _firstUnreported = null;
    for (final t in timings) {
      _recent.add(describe(t));
    }
    if (_recent.length > 5) _recent.removeRange(0, _recent.length - 5);
  }

  /// The last few frames drawn, as "build 3.1 ms, raster 12.0 ms".
  List<String> get recentFrames => List.unmodifiable(_recent);

  static String describe(FrameTiming t) {
    String ms(Duration d) => (d.inMicroseconds / 1000).toStringAsFixed(1);
    return 'build ${ms(t.buildDuration)} ms, raster ${ms(t.rasterDuration)} '
        'ms, total ${ms(t.totalSpan)} ms';
  }

  /// Checks (about once a second). [scheduled]: a frame is asked for
  /// (SchedulerBinding.hasScheduledFrame); [visible]: the app is in front;
  /// [lastInput]: when the user last did something. Returns a description
  /// when the picture has just frozen, else null; [onThawed] hears when
  /// frames come back.
  String? check(
    DateTime now, {
    required bool scheduled,
    required bool visible,
    required DateTime? lastInput,
    void Function(Duration frozenFor)? onThawed,
  }) {
    if (scheduled) {
      _scheduledSince ??= now;
    } else {
      _scheduledSince = null;
    }
    final frozenAt = _frozenAt;
    if (frozenAt != null) {
      if (_lastBuilt.isAfter(frozenAt) && _lastDrawnReport.isAfter(frozenAt)) {
        _frozenAt = null;
        onThawed?.call(now.difference(frozenAt));
      }
      return null;
    }
    if (!visible || lastInput == null) return null;

    // 1. Asked for frames, none started.
    final since = _scheduledSince;
    final noStart =
        since != null &&
        now.difference(_lastBuilt) > limit &&
        now.difference(since) > limit;
    // 2. Built frames, none drawn.
    final first = _firstUnreported;
    final noDraw = first != null && now.difference(first) > limit + batching;

    if (!noStart && !noDraw) return null;
    // Only while the user is doing things (and has done something since
    // the picture stopped): otherwise nobody is looking.
    final stall = noStart ? _lastBuilt : first!;
    if (!lastInput.isAfter(stall)) return null;
    if (now.difference(lastInput) > limit + const Duration(seconds: 6)) {
      return null;
    }
    _frozenAt = now;
    final secs = (now.difference(_lastDrawnReport).inMilliseconds / 1000)
        .toStringAsFixed(1);
    final why = noStart
        ? 'frames asked for but none started (the raster thread looks stuck)'
        : 'frames built but none drawn';
    return 'no frame drawn for $secs s while input kept coming: $why; '
        'last frames: ${_recent.isEmpty ? 'none' : _recent.join(' | ')}';
  }
}
