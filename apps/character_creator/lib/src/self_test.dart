// The creator's self-test: the app drives itself through the controller
// path (PadInput.inject), mashing like integration_test/chaos_test.dart,
// writes a log and exits with a code. For reproducing a graphics-driver
// crash on real hardware without anyone at the controls; see SELF_TEST.md.
//
// Started by CREATOR_SELF_TEST=1 or the argument --self-test.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming, PlatformDispatcher;

import 'package:engine3d/engine3d.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:pad_input/pad_input.dart';
import 'package:path/path.dart' as p;

import 'graphics_safety.dart';
import 'home.dart';
import 'stage.dart';
import 'subject.dart';
import 'tabs.dart';

/// Exit codes: 0 passed, 1 errors were reported, 2 the app never showed
/// its screen, 3 the picture froze (no frame for [SelfTest.freezeLimit]),
/// 4 the run took too long, 5 the self-test itself broke.
abstract final class SelfTest {
  static const freezeLimit = Duration(seconds: 20);

  /// Applies the CREATOR_* switches (always) and starts the self-test if
  /// CREATOR_SELF_TEST=1 or [args] has --self-test. Call before the app
  /// runs.
  static void boot(List<String> args) {
    GraphicsSafety.loadEnvironment();
    CreatorRecovery.source ??= () =>
        findState<CreatorHomeState>()?.ctl.design.toJson();
    final env = Platform.environment;
    final on =
        args.contains('--self-test') ||
        const {
          '1',
          'true',
          'yes',
          'on',
        }.contains((env['CREATOR_SELF_TEST'] ?? '').toLowerCase());
    if (!on) return;
    final quick =
        args.contains('--quick') ||
        (env['CREATOR_SELF_TEST_QUICK'] ?? '') == '1';
    final rounds = int.tryParse(env['CREATOR_SELF_TEST_ROUNDS'] ?? '') ?? 1;
    final run = _Run(
      _openLog(env['CREATOR_SELF_TEST_LOG']),
      quick: quick,
      rounds: math.max(1, rounds),
    );
    unawaited(run.start());
  }

  static File _openLog(String? wanted) {
    final candidates = [
      if (wanted != null && wanted.isNotEmpty) wanted,
      p.join(p.dirname(Platform.resolvedExecutable), 'creator_self_test.log'),
      p.join(Directory.systemTemp.path, 'creator_self_test.log'),
    ];
    for (final c in candidates) {
      try {
        final f = File(c)..writeAsStringSync('');
        return f;
      } catch (_) {}
    }
    return File(candidates.last);
  }
}

class _Run {
  _Run(this.log, {required this.quick, required this.rounds});
  final File log;
  final bool quick;
  final int rounds;

  /// The whole run's limit (CREATOR_SELF_TEST_MINUTES, default 30).
  Duration get timeLimit => Duration(
    minutes:
        int.tryParse(Platform.environment['CREATOR_SELF_TEST_MINUTES'] ?? '') ??
        30,
  );
  final _clock = Stopwatch();
  final _errors = <String>[];

  // Frame numbers since the last phase line (and in all).
  int _frames = 0, _framesAll = 0;
  int _slow = 0, _slowAll = 0; // frames over 50 ms (build or raster)
  double _buildMs = 0, _rasterMs = 0, _maxRaster = 0, _maxBuild = 0;
  final _rasterAll = <double>[];
  DateTime _lastFrame = DateTime.now();
  Duration _longestGap = Duration.zero;
  bool _savedForFreeze = false;
  Timer? _watchdog;
  int _phaseStart = 0;
  int _uploads0 = 0, _hits0 = 0;

  void say(String line) {
    final t = (_clock.elapsedMilliseconds / 1000).toStringAsFixed(1);
    final text = '[${t.padLeft(6)}s] $line';
    // ignore: avoid_print
    print('SELF-TEST $text');
    try {
      log.writeAsStringSync('$text\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  Future<void> start() async {
    try {
      await _start();
    } catch (e, st) {
      say('CRASH in the self-test itself: $e\n$st');
      _finish(5, 'the self-test failed: $e');
    }
  }

  Future<void> _start() async {
    _clock.start();
    // (Never hangs for good: a run that takes far too long ends.)
    Timer(timeLimit, () => _finish(4, 'took over ${timeLimit.inMinutes} min'));
    say('Character Creator self-test');
    say('log: ${log.absolute.path}');
    say(
      'platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}'
      ' · cores ${Platform.numberOfProcessors}',
    );
    say('exe: ${Platform.resolvedExecutable}');
    say(
      'quick: $quick · rounds: $rounds · '
      'freeze limit ${SelfTest.freezeLimit.inSeconds}s',
    );
    // (Waits for the app's binding: boot runs before runApp.)
    bool ready() {
      try {
        return WidgetsBinding.instance.rootElement != null;
      } catch (_) {
        return false; // no binding yet
      }
    }

    for (var i = 0; i < 1200 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!ready()) return _finish(2, 'the app never started');
    SchedulerBinding.instance.addTimingsCallback(_timings);
    _watchdog = Timer.periodic(const Duration(seconds: 1), (_) => _check());

    CreatorHomeState? home;
    for (var i = 0; i < 600 && home == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      home = findState<CreatorHomeState>();
    }
    if (home == null) return _finish(2, 'the creator never showed its screen');
    // Errors from now on (after the shell put in its own handlers).
    final flutterOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      _errors.add(d.exceptionAsString());
      say('ERROR: ${d.exceptionAsString()}');
      flutterOnError?.call(d);
    };
    final platformOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, st) {
      _errors.add('$e');
      say('ERROR (uncaught): $e');
      return platformOnError?.call(e, st) ?? false;
    };
    say('toggles: ${GraphicsSafety.toggles.describe()}');
    say(
      'engine: lowResMode=${Renderer.lowResMode.name} '
      'mergeBatches=${Renderer.mergeBatches} '
      'textureCache=${TextureCache.instance.enabled} '
      'maxUploads=${TextureCache.instance.maxUploads}',
    );
    await _wait(2500);
    _phase('start-up');
    for (var round = 1; round <= rounds; round++) {
      if (rounds > 1) say('round $round of $rounds');
      await _script();
    }
    await _wait(2000);
    _phase('settle');
    final sorted = [..._rasterAll]..sort();
    double pct(double q) =>
        sorted.isEmpty ? 0 : sorted[(q * (sorted.length - 1)).round()];
    final secs = _clock.elapsedMilliseconds / 1000;
    say(
      'SUMMARY frames $_framesAll in ${secs.toStringAsFixed(1)}s '
      '(${(_framesAll / secs).toStringAsFixed(1)} fps average) · '
      'raster median ${pct(0.5).toStringAsFixed(1)} ms, '
      'p95 ${pct(0.95).toStringAsFixed(1)} ms, '
      'max ${(sorted.isEmpty ? 0 : sorted.last).toStringAsFixed(1)} ms · '
      'frames over 50 ms: $_slowAll · longest gap between frames '
      '${_longestGap.inMilliseconds} ms',
    );
    say(
      'SUMMARY textures uploaded ${TextureCache.instance.uploads}, '
      'reused ${TextureCache.instance.hits} · errors ${_errors.length}',
    );
    say('toggles: ${GraphicsSafety.toggles.describe()}');
    _finish(_errors.isEmpty ? 0 : 1, _errors.isEmpty ? 'passed' : 'errors');
  }

  bool _finished = false;

  void _finish(int code, String why) {
    if (_finished) return;
    _finished = true;
    _watchdog?.cancel();
    say('RESULT ${code == 0 ? 'PASS' : 'FAIL'} (exit code $code: $why)');
    // (Lets the log and stdout reach the disk before the process ends.)
    Timer(const Duration(milliseconds: 300), () => exit(code));
  }

  void _timings(List<FrameTiming> timings) {
    for (final t in timings) {
      final b = t.buildDuration.inMicroseconds / 1000,
          r = t.rasterDuration.inMicroseconds / 1000;
      _frames++;
      _framesAll++;
      _buildMs += b;
      _rasterMs += r;
      _maxRaster = math.max(_maxRaster, r);
      _maxBuild = math.max(_maxBuild, b);
      _rasterAll.add(r);
      if (b > 50 || r > 50) {
        _slow++;
        _slowAll++;
      }
    }
    final now = DateTime.now();
    final gap = now.difference(_lastFrame);
    if (gap > _longestGap) _longestGap = gap;
    _lastFrame = now;
    _savedForFreeze = false;
  }

  /// Every second: has the picture stopped?
  void _check() {
    final gap = DateTime.now().difference(_lastFrame);
    if (gap > const Duration(seconds: 3) && !_savedForFreeze) {
      _savedForFreeze = true;
      say(
        'WARNING: no frame for ${gap.inMilliseconds} ms (saving the '
        'character in case it froze)',
      );
      unawaited(CreatorRecovery.saveNow(reason: 'self-test: no frame'));
    }
    if (gap > SelfTest.freezeLimit) {
      _finish(3, 'no frame for ${gap.inSeconds}s: the picture froze');
    }
  }

  /// One line for what happened since the last one.
  void _phase(String name) {
    final ms = _clock.elapsedMilliseconds - _phaseStart;
    final s = StageStats.last;
    final cache = TextureCache.instance;
    say(
      '$name: ok · ${(ms / 1000).toStringAsFixed(1)}s · $_frames frames '
      '(${(_frames / math.max(0.001, ms / 1000)).toStringAsFixed(1)} fps) · '
      'build ${(_buildMs / math.max(1, _frames)).toStringAsFixed(1)} ms avg '
      '/ ${_maxBuild.toStringAsFixed(1)} max · raster '
      '${(_rasterMs / math.max(1, _frames)).toStringAsFixed(1)} ms avg / '
      '${_maxRaster.toStringAsFixed(1)} max · slow $_slow · '
      '${s == null ? '' : 'preview ${s.drawCalls} draw calls, ${s.batches} batches, ${s.textures} textures, ${s.images} images · '}'
      'uploads +${cache.uploads - _uploads0} reused +${cache.hits - _hits0} '
      '(kept ${cache.length}, ${(cache.bytes / 1048576).toStringAsFixed(1)} MB) · '
      'errors ${_errors.length}',
    );
    _phaseStart = _clock.elapsedMilliseconds;
    _frames = _slow = 0;
    _buildMs = _rasterMs = _maxRaster = _maxBuild = 0;
    _uploads0 = cache.uploads;
    _hits0 = cache.hits;
  }

  Future<void> _wait(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// A press and release, as a controller would.
  Future<void> _tap(PadButton b, [int gap = 25]) async {
    PadInput.instance.tap(b);
    await _wait(gap);
  }

  CreatorHomeState get _home => findState<CreatorHomeState>()!;

  Future<void> _script() async {
    final rnd = math.Random(20261203);
    final q = quick;

    // 1. Randomise, fast and faster.
    for (final (n, gap) in [
      (7, 40),
      (7, 10),
      (q ? 15 : 40, 15),
      (q ? 15 : 40, 0),
    ]) {
      for (var i = 0; i < n; i++) {
        await _tap(PadButton.west, gap);
      }
      await _wait(600);
    }
    _phase('randomise (west, mashed)');

    // 2. Every outfit, then hats and clothes: walk each page's options,
    // choosing each (A) quickly.
    Future<void> walk(int ci, int si, int gap, int limit) async {
      _home.goCategory(ci, subIndex: si);
      await _wait(250);
      await _tap(PadButton.down, gap);
      final seen = <FocusNode>{};
      for (var step = 0; step < limit; step++) {
        final f = FocusManager.instance.primaryFocus;
        if (f == null || !seen.add(f)) {
          await _tap(PadButton.down, gap);
          if (FocusManager.instance.primaryFocus == f) break;
          continue;
        }
        await _tap(PadButton.south, gap);
        await _tap(PadButton.right, gap);
      }
      // Then quick picks all over the page (options that open their own
      // choices, a hat's textures say, get chosen too).
      const picks = [
        PadButton.south, PadButton.right, PadButton.right, PadButton.down, //
        PadButton.south, PadButton.left, PadButton.up, PadButton.south,
      ];
      final rnd = math.Random(ci * 100 + si);
      for (var i = 0; i < (quick ? 30 : 120); i++) {
        await _tap(picks[rnd.nextInt(picks.length)], gap);
      }
      // (Out of anything the walk opened.)
      for (var i = 0; i < 3; i++) {
        await _tap(PadButton.east, 80);
      }
      await _wait(400);
      say(
        '  ${categories[ci].id} > ${categories[ci].subs[si].label}: '
        '${seen.length} options',
      );
    }

    final outfits = categories.indexWhere((c) => c.id == 'outfits');
    for (final gap in q ? [20] : [120, 30, 0]) {
      for (var si = 0; si < categories[outfits].subs.length; si++) {
        await walk(outfits, si, gap, q ? 60 : 400);
      }
    }
    _phase('every outfit');

    for (var ci = 0; ci < categories.length; ci++) {
      final c = categories[ci];
      for (var si = 0; si < c.subs.length; si++) {
        final label = c.subs[si].label;
        if (label == 'Hats' || c.id == 'clothes') {
          await walk(ci, si, q ? 15 : 10, q ? 40 : 300);
        }
      }
    }
    _phase('hats and clothes');

    // 3. Every page: fast random buttons.
    const mash = [
      PadButton.up, PadButton.down, PadButton.left, PadButton.right, //
      PadButton.up, PadButton.down, PadButton.left, PadButton.right,
      PadButton.down, PadButton.right, PadButton.south, PadButton.south,
      PadButton.south, PadButton.east, PadButton.west, PadButton.select,
      PadButton.north, PadButton.l3, PadButton.r3,
    ];
    for (var ci = 0; ci < categories.length; ci++) {
      for (var si = 0; si < categories[ci].subs.length; si++) {
        _home.goCategory(ci, subIndex: si);
        await _wait(150);
        for (var i = 0; i < (q ? 20 : 70); i++) {
          await _tap(
            mash[rnd.nextInt(mash.length)],
            rnd.nextInt(3) == 0 ? 0 : 25,
          );
        }
        for (var i = 0; i < 4; i++) {
          await _tap(PadButton.east, 120);
        }
        if (_home.camMode) await _tap(PadButton.east, 120);
        await _wait(250);
      }
    }
    _phase('every page mashed');

    // 4. The menu (Start) opened and closed fast.
    for (var i = 0; i < 6; i++) {
      await _tap(PadButton.start, 60);
      await _tap(PadButton.east, 60);
    }
    _phase('menu');

    // 5. Rides: the same mashing.
    _home.setSubject(SubjectKind.rides);
    await _wait(1500);
    for (var i = 0; i < (q ? 120 : 400); i++) {
      await _tap(mash[rnd.nextInt(mash.length)], rnd.nextInt(3) == 0 ? 0 : 20);
    }
    for (var i = 0; i < 4; i++) {
      await _tap(PadButton.east, 120);
    }
    _home.setSubject(SubjectKind.character);
    await _wait(1500);
    _phase('rides');

    // 6. Categories flicked both ways as fast as possible, randomising.
    for (var i = 0; i < 60; i++) {
      await _tap(i % 7 < 4 ? PadButton.r1 : PadButton.l1, 0);
      if (i % 5 == 0) await _tap(PadButton.west, 0);
    }
    await _wait(2000);
    _phase('categories flicked');
  }
}
