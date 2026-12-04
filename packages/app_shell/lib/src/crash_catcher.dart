import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' show AppExitResponse, FrameTiming;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pad_input/pad_input.dart';
import 'package:path/path.dart' as p;

import 'background.dart';
import 'breadcrumbs.dart';
import 'crash_report.dart';
import 'frame_watchdog.dart';

/// Android's reasons for a process ending (ApplicationExitInfo.REASON_*)
/// that are worth a report even when the app was not in front.
const _androidCrashReasons = {4, 5, 6}; // CRASH, CRASH_NATIVE, ANR

/// Android's reasons for a process ending that the user chose (swiped away
/// from recents, or force-stopped): not a crash, whatever the marker says.
const _androidUserReasons = {10, 11}; // USER_REQUESTED, USER_STOPPED

/// Catches what Dart's error handlers can't: the app dying below Dart (a
/// native crash, a hard exit) or its picture freezing.
///
/// * A "running" marker is written at start and removed on a clean exit
///   (on Android also while the app is in the background); if the next
///   start finds it, the last run ended badly.
/// * [Breadcrumbs] go to a file on every note.
/// * On Windows, the runner's crash_handler.cpp writes native reports
///   (native-*.txt + .dmp) into the same folder; it tells Dart where with
///   the APP_SHELL_CRASH_DIR environment variable. With no native report,
///   the Windows Event Log's "Application Error" entry is read instead.
/// * On Android, app_shell's plugin answers `app_shell/exit_info` with
///   ApplicationExitInfo's reasons (crash, native crash, ANR...); an app
///   the user swiped away is not reported.
/// * A [FrameWatchdog] notes when the picture freezes (flag file
///   "frozen.txt", and on Windows a native hang report of every thread).
///
/// [start] returns what the last run left ([CrashReport]); [consume]
/// deletes it once it is recorded in the CrashLog.
class CrashCatcher with WidgetsBindingObserver {
  CrashCatcher({
    required this.dir,
    required this.appName,
    required this.version,
    this.build = '',
    String? platform,
    this.exitInfo,
    this.eventLog,
    DateTime Function()? clock,
  }) : platform = platform ?? _platformName(),
       _clock = clock ?? DateTime.now;

  /// Where the marker, breadcrumbs and reports live.
  final Directory dir;
  final String appName;
  final String version;
  final String build;
  final String platform;

  /// Android's last exits, newest first (see [androidExitInfo]).
  final Future<List<Map<String, Object?>>> Function()? exitInfo;

  /// The Windows Event Log's entries for this app since a time (see
  /// [windowsEventLog]).
  final Future<String?> Function(DateTime since)? eventLog;

  final DateTime Function() _clock;

  static const markerName = 'running';
  static const breadcrumbsName = 'breadcrumbs.txt';
  static const frozenName = 'frozen.txt';
  static const exitSeenName = 'android_exit_seen.txt';

  /// The build's commit (`--dart-define=BUILD_SHA=...`, set by CI).
  static const buildSha = String.fromEnvironment('BUILD_SHA');

  final List<File> _pending = [];
  FrameWatchdog? _watchdog;
  Timer? _timer;
  bool _watching = false;

  File _file(String name) => File(p.join(dir.path, name));

  /// The folder for an app whose data is in [appDir]: the native crash
  /// handler's (APP_SHELL_CRASH_DIR) when there is one, else
  /// `<appDir>/crash`.
  static Directory folderFor(Directory appDir) {
    final native = Platform.environment['APP_SHELL_CRASH_DIR'];
    if (native != null && native.isNotEmpty) return Directory(native);
    return Directory(p.join(appDir.path, 'crash'));
  }

  static String _platformName() {
    try {
      return '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    } catch (_) {
      return 'unknown';
    }
  }

  /// Reads what the last run left, then starts this run: its marker and
  /// its breadcrumbs file. Returns null when the last run ended cleanly.
  Future<CrashReport?> start() async {
    await dir.create(recursive: true);
    final now = _clock();
    final marker = _file(markerName);
    var unclean = marker.existsSync();
    DateTime? lastStart;
    if (unclean) {
      lastStart = DateTime.tryParse(_read(marker)?.trim() ?? '');
    }
    final crumbsFile = _file(breadcrumbsName);
    final crumbs = Breadcrumbs.parse(_read(crumbsFile) ?? '');
    final frozenFile = _file(frozenName);
    final frozen = _read(frozenFile);
    if (frozen != null) _pending.add(frozenFile);

    final natives = _reports('native-');
    final hangs = _reports('hang-');

    String? exit;
    if (exitInfo != null) {
      try {
        exit = await _androidExit(unclean);
      } catch (_) {}
      // (Swiped away: the marker was left, but nothing went wrong.)
      if (_userClosed) {
        unclean = false;
        exit = null;
      }
    }
    String? events;
    if (unclean && natives.isEmpty && eventLog != null) {
      try {
        events = await eventLog!(
          lastStart ?? now.subtract(const Duration(days: 2)),
        );
      } catch (_) {}
    }

    // This run.
    _markRunning(now);
    Breadcrumbs.attach(crumbsFile);
    Breadcrumbs.note('start $appName $version $build'.trim());

    if (!unclean &&
        natives.isEmpty &&
        hangs.isEmpty &&
        frozen == null &&
        exit == null) {
      return null;
    }
    return CrashReport(
      appName: appName,
      version: version,
      build: build,
      platform: platform,
      foundAt: now,
      lastStart: lastStart,
      unclean: unclean,
      nativeReports: natives,
      hangReports: hangs,
      exitInfo: exit,
      eventLog: events,
      frozen: frozen,
      breadcrumbs: crumbs,
    );
  }

  /// Deletes the last run's report files (after they are recorded); keeps
  /// only the newest minidump of each kind for a later look.
  Future<void> consume() async {
    for (final f in _pending) {
      try {
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    _pending.clear();
    for (final prefix in ['native-', 'hang-']) {
      final dumps = _list(prefix, '.dmp');
      for (final f in dumps.take(dumps.length > 1 ? dumps.length - 1 : 0)) {
        try {
          f.deleteSync();
        } catch (_) {}
      }
    }
  }

  List<File> _list(String prefix, String ext) {
    try {
      return dir.listSync().whereType<File>().where((f) {
        final n = p.basename(f.path);
        return n.startsWith(prefix) && n.endsWith(ext);
      }).toList()..sort((a, b) => a.path.compareTo(b.path));
    } catch (_) {
      return [];
    }
  }

  List<String> _reports(String prefix) {
    final out = <String>[];
    for (final f in _list(prefix, '.txt')) {
      final text = _read(f);
      if (text != null && text.trim().isNotEmpty) out.add(text);
      _pending.add(f);
    }
    return out;
  }

  static String? _read(File f) {
    try {
      return f.existsSync() ? f.readAsStringSync() : null;
    } catch (_) {
      return null;
    }
  }

  bool _userClosed = false;

  Future<String?> _androidExit(bool unclean) async {
    final list = await exitInfo!();
    if (list.isEmpty) return null;
    final newest = list.first;
    final at = (newest['timestamp'] as num?)?.toInt() ?? 0;
    final seenFile = _file(exitSeenName);
    final seen = int.tryParse(_read(seenFile)?.trim() ?? '');
    try {
      seenFile.writeAsStringSync('$at');
    } catch (_) {}
    if (seen != null && at <= seen) return null;
    final reason = (newest['reason'] as num?)?.toInt() ?? 0;
    if (_androidUserReasons.contains(reason)) {
      _userClosed = true;
      return null;
    }
    // A crash while in the background (no marker then) still counts, but
    // not on the very first start (an old exit, never seen before).
    if (!unclean && (seen == null || !_androidCrashReasons.contains(reason))) {
      return null;
    }
    return formatAndroidExit(newest);
  }

  /// One ApplicationExitInfo (as `app_shell/exit_info` sends it) as text.
  static String formatAndroidExit(Map<String, Object?> e) {
    final at = (e['timestamp'] as num?)?.toInt();
    final b = StringBuffer(
      'Android: ${e['reasonName'] ?? 'exit'} (reason ${e['reason']}, '
      'status ${e['status']})',
    );
    if (at != null) {
      b.write(
        '\nat ${DateTime.fromMillisecondsSinceEpoch(at).toIso8601String()}',
      );
    }
    for (final k in ['description', 'importance', 'pss', 'rss']) {
      final v = e[k];
      if (v != null && '$v'.isNotEmpty) b.write('\n$k: $v');
    }
    final trace = e['trace'];
    if (trace is String && trace.trim().isNotEmpty) {
      b.write('\ntrace:\n${trace.trim()}');
    }
    return b.toString();
  }

  // ------------------------------------------------------------ this run

  void _markRunning([DateTime? at]) {
    try {
      _file(markerName)
          .writeAsStringSync((at ?? _clock()).toIso8601String(), flush: true);
    } catch (_) {}
  }

  /// This run is ending (or going to the background) normally.
  void markClean() {
    try {
      final m = _file(markerName);
      if (m.existsSync()) m.deleteSync();
    } catch (_) {}
  }

  /// Listens for the app's lifecycle, the user's input (breadcrumbs) and
  /// frames (the watchdog). The real app only (runShellApp).
  void watch() {
    if (_watching) return;
    _watching = true;
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    final previousPad = PadInput.onAnyPress;
    PadInput.onAnyPress = (b) {
      Breadcrumbs.noteInput('pad ${b.name}');
      previousPad?.call(b);
    };
    final dog = _watchdog = FrameWatchdog(now: _clock());
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    SchedulerBinding.instance.addPersistentFrameCallback(
      (_) => dog.frameBuilt(_clock()),
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _check());
  }

  bool _onKey(KeyEvent e) {
    if (e is KeyDownEvent) {
      final k = e.logicalKey;
      Breadcrumbs.noteInput(
        'key ${k.keyLabel.isEmpty ? k.debugName ?? k.keyId : k.keyLabel}',
      );
    }
    return false;
  }

  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent) {
      final at = e.position;
      Breadcrumbs.noteInput(
        'tap ${at.dx.round()},${at.dy.round()} (${e.kind.name})',
      );
    }
  }

  void _onTimings(List<FrameTiming> timings) =>
      _watchdog?.framesDrawn(timings, _clock());

  void _check() {
    final dog = _watchdog;
    if (dog == null) return;
    final state = WidgetsBinding.instance.lifecycleState;
    final visible =
        state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    final frozen = dog.check(
      _clock(),
      scheduled: SchedulerBinding.instance.hasScheduledFrame,
      visible: visible,
      lastInput: Breadcrumbs.lastInputAt,
      onThawed: (d) {
        final msg = 'picture back after ${d.inMilliseconds / 1000} s';
        Breadcrumbs.note(msg);
        _appendFrozen(msg);
      },
    );
    if (frozen == null) return;
    Breadcrumbs.note('FROZEN: $frozen');
    _appendFrozen('${_clock().toIso8601String()} $frozen');
    if (Platform.isWindows) {
      unawaited(
        runInBackground(writeNativeHangReport, 0).then(
          (r) => Breadcrumbs.note(
            r == 1
                ? 'hang report written'
                : r == 2
                ? 'hang report still going after 8 s'
                : 'no hang report (no native crash handler)',
          ),
        ),
      );
    }
  }

  void _appendFrozen(String line) {
    try {
      _file(frozenName)
          .writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    Breadcrumbs.note('app ${state.name}');
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // In the background Android may end the process at any time;
        // that is not a crash.
        markClean();
      case AppLifecycleState.resumed:
        _markRunning();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Future<AppExitResponse> didRequestAppExit() async {
    Breadcrumbs.note('closing');
    markClean();
    // If something else keeps the app open after all, it is running again.
    Timer(const Duration(seconds: 10), _markRunning);
    return AppExitResponse.exit;
  }

  /// Stops [watch] (tests).
  void dispose() {
    _timer?.cancel();
    if (_watching) {
      WidgetsBinding.instance.removeObserver(this);
      HardwareKeyboard.instance.removeHandler(_onKey);
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    }
    _watching = false;
  }
}

/// Asks the Windows runner's crash handler (crash_handler.cpp) for a hang
/// report: every thread's stack and a minidump. 1: written, 2: still
/// going after 8 s, 0: no handler in this app. Runs in the background.
int writeNativeHangReport(int _) {
  if (!Platform.isWindows) return 0;
  const name = 'AppShellWriteHangReport';
  for (final open in [
    DynamicLibrary.executable,
    () => DynamicLibrary.open(Platform.resolvedExecutable),
  ]) {
    try {
      final f = open().lookupFunction<Int32 Function(), int Function()>(name);
      return f();
    } catch (_) {}
  }
  return 0;
}

/// Android's last process exits (ApplicationExitInfo, API 30+), newest
/// first, from the app's MainActivity (`app_shell/exit_info`, method
/// `lastExits`); empty where the app has no such channel.
Future<List<Map<String, Object?>>> androidExitInfo() async {
  if (!Platform.isAndroid) return [];
  try {
    final list = await const MethodChannel('app_shell/exit_info')
        .invokeListMethod<Object?>('lastExits');
    return [
      for (final e in list ?? const [])
        if (e is Map) e.cast<String, Object?>(),
    ];
  } on MissingPluginException {
    return [];
  }
}

/// The Windows Event Log's newest "Application Error" entry for
/// [exeName] since [since] (written by Windows for every crash, even the
/// ones no handler inside the app can catch), or null.
Future<String?> windowsEventLog(String exeName, DateTime since) async {
  if (!Platform.isWindows) return null;
  final ms = DateTime.now()
      .difference(since)
      .inMilliseconds
      .clamp(60000, 14 * 24 * 3600 * 1000);
  final query =
      "*[System[Provider[@Name='Application Error'] and "
      'TimeCreated[timediff(@SystemTime) <= $ms]]]';
  final r = await Process.run('wevtutil', [
    'qe',
    'Application',
    '/q:$query',
    '/c:10',
    '/rd:true',
    '/f:text',
  ]).timeout(const Duration(seconds: 8));
  final out = '${r.stdout}';
  final name = exeName.toLowerCase();
  for (final event in out.split(RegExp(r'^Event\[', multiLine: true))) {
    if (!event.toLowerCase().contains(name)) continue;
    final lines = [
      for (final l in event.split(RegExp(r'\r?\n')))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    return lines.skip(1).take(30).join('\n');
  }
  return null;
}
