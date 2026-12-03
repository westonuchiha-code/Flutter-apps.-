import 'dart:convert';
import 'dart:io';

import 'crash_log.dart';

/// What the last run left behind when it did not end cleanly: a native
/// crash report (Windows), Android's exit reason, the Windows Event Log's
/// entry, a frozen picture, and the last actions ([Breadcrumbs]).
class CrashReport {
  CrashReport({
    required this.appName,
    required this.version,
    this.build = '',
    required this.platform,
    required this.foundAt,
    this.lastStart,
    this.unclean = true,
    this.nativeReports = const [],
    this.hangReports = const [],
    this.exitInfo,
    this.eventLog,
    this.frozen,
    this.breadcrumbs = const [],
  });

  final String appName;
  final String version;

  /// The commit the app was built from (BUILD_SHA), if known.
  final String build;

  /// The operating system and its version.
  final String platform;
  final DateTime foundAt;

  /// When the run that ended badly started.
  final DateTime? lastStart;

  /// The run never got to close normally (its "running" marker stayed).
  final bool unclean;

  /// Native crash reports (crash_handler.cpp's native-*.txt), oldest first.
  final List<String> nativeReports;

  /// Native hang reports (hang-*.txt: every thread's stack), oldest first.
  final List<String> hangReports;

  /// Android's reason for the last exit (ApplicationExitInfo).
  final String? exitInfo;

  /// The Windows Event Log's "Application Error" entry for the app.
  final String? eventLog;

  /// What the frame watchdog wrote when the picture froze.
  final String? frozen;

  /// The last actions, oldest first.
  final List<String> breadcrumbs;

  /// Notes the app adds for the dialog (what it did about the crash),
  /// shown first.
  final notes = <String>[];

  /// The module (file name, lower case) the crash happened in: the native
  /// report's `at: module.dll+0x...`, or the Event Log's faulting module.
  String? get faultingModule {
    String? clean(String? m) {
      final s = m?.trim().toLowerCase();
      return s == null || s.isEmpty || s.startsWith('(') ? null : s;
    }

    if (nativeReports.isNotEmpty) {
      final at = _field(nativeReports.last, 'at');
      if (at != null && at.contains('+')) {
        final m = clean(at.substring(0, at.indexOf('+')));
        if (m != null) return m;
      }
    }
    final events = eventLog;
    if (events != null) {
      return clean(_field(events, 'Faulting module name')?.split(',').first);
    }
    return null;
  }

  /// The newest hang report's threads' top frames' modules (lower case),
  /// one per thread with a stack: the code each thread was in when the
  /// picture froze. A thread waiting idles in ntdll/kernelbase; one busy
  /// inside a driver shows the driver's file here.
  List<String> get hangTopModules {
    if (hangReports.isEmpty) return const [];
    final out = <String>[];
    var top = false;
    for (final l in const LineSplitter().convert(hangReports.last)) {
      if (l.startsWith('thread ')) {
        top = true;
      } else if (top && l.trimLeft().startsWith('#')) {
        top = false;
        final m = RegExp(r'#\s*\d+\s+([^\s+]+)\+').firstMatch(l);
        if (m != null) out.add(m.group(1)!.toLowerCase());
      }
    }
    return out;
  }

  /// The QR code's limit (version 35 at the lowest error correction: 2303
  /// bytes; less makes a code that is easier to scan off a TV).
  static const qrBytes = 2300;

  /// A crash (as opposed to only a frozen picture that came back).
  bool get crashed =>
      unclean ||
      nativeReports.isNotEmpty ||
      exitInfo != null ||
      eventLog != null;

  String get title => crashed
      ? 'The app closed unexpectedly last time'
      : 'The picture froze last time';

  static String? _field(String text, String key) {
    for (final l in const LineSplitter().convert(text)) {
      if (l.startsWith('$key:')) return l.substring(key.length + 1).trim();
    }
    return null;
  }

  /// One line: what happened.
  String get headline {
    if (nativeReports.isNotEmpty) {
      final r = nativeReports.last;
      final ex = _field(r, 'exception') ?? 'native crash';
      final at = _field(r, 'at');
      return at == null ? ex : '$ex at $at';
    }
    final exit = exitInfo;
    if (exit != null) return const LineSplitter().convert(exit).first;
    final events = eventLog;
    if (events != null) {
      final module = _field(events, 'Faulting module name')?.split(',').first;
      final code = _field(events, 'Exception code');
      final offset = _field(events, 'Fault offset');
      return 'Windows: exception ${code ?? '?'} in ${module ?? '?'}'
          '${offset == null ? '' : '+$offset'}';
    }
    if (frozen != null) {
      return unclean
          ? 'The picture froze, then the app closed'
          : 'The picture froze';
    }
    return 'Closed without a report (no native crash was caught)';
  }

  /// A few lines for the dialog: what happened and the last actions.
  List<String> summary({int actions = 10}) {
    final out = <String>[...notes, headline];
    if (nativeReports.isNotEmpty) {
      final r = nativeReports.last;
      for (final k in ['detail', 'thread', 'kind']) {
        final v = _field(r, k);
        if (v != null) out.add('$k: $v');
      }
    }
    if (frozen != null && (nativeReports.isNotEmpty || crashed)) {
      out.add('The picture had frozen first.');
    }
    if (breadcrumbs.isNotEmpty) {
      out.add('Last actions:');
      final from = breadcrumbs.length > actions
          ? breadcrumbs.length - actions
          : 0;
      out.addAll(breadcrumbs.sublist(from));
    }
    return out;
  }

  /// The whole report as text; the limits trim stack frames, modules,
  /// thread stacks, actions and other lines (null: everything).
  String fullText({
    int? stack,
    int? modules,
    int? threadLines,
    int? actions,
    int? extraLines,
    bool paths = true,
  }) {
    final b = StringBuffer()
      ..writeln('$appName $version${build.isEmpty ? '' : ' ($build)'}')
      ..writeln(platform)
      ..writeln('$title: $headline')
      ..writeln(
        'found ${foundAt.toIso8601String()}'
        '${lastStart == null ? '' : ', run started ${lastStart!.toIso8601String()}'}',
      );
    String trim(String text) => trimNative(
      text,
      stack: stack,
      modules: modules,
      threadLines: threadLines,
      paths: paths,
    );
    String cut(String text) {
      final lines = const LineSplitter().convert(text.trim());
      if (extraLines == null || lines.length <= extraLines) {
        return lines.join('\n');
      }
      return [
        ...lines.take(extraLines),
        '... ${lines.length - extraLines} more lines',
      ].join('\n');
    }

    for (final r in nativeReports) {
      b
        ..writeln('== native crash report')
        ..writeln(trim(r));
    }
    if (exitInfo != null) {
      b
        ..writeln('== android exit')
        ..writeln(cut(exitInfo!));
    }
    if (eventLog != null) {
      b
        ..writeln('== windows event log')
        ..writeln(cut(eventLog!));
    }
    if (frozen != null) {
      b
        ..writeln('== picture froze')
        ..writeln(cut(frozen!));
    }
    for (final r in hangReports) {
      b
        ..writeln('== hang report')
        ..writeln(trim(r));
    }
    b.writeln('== last actions (oldest first)');
    final crumbs = actions == null || breadcrumbs.length <= actions
        ? breadcrumbs
        : breadcrumbs.sublist(breadcrumbs.length - actions);
    if (crumbs.length < breadcrumbs.length) {
      b.writeln('... ${breadcrumbs.length - crumbs.length} earlier');
    }
    crumbs.forEach(b.writeln);
    return b.toString();
  }

  /// [text] (a native report) with at most [stack] stack frames,
  /// [modules] modules and [threadLines] lines of thread stacks; without
  /// [paths], the modules' folders are left out.
  static String trimNative(
    String text, {
    int? stack,
    int? modules,
    int? threadLines,
    bool paths = true,
  }) {
    final out = <String>[];
    String? section;
    var n = 0, dropped = 0;
    void flushDropped() {
      if (dropped > 0) out.add('... $dropped more');
      dropped = 0;
    }

    for (final raw in const LineSplitter().convert(text)) {
      var line = raw;
      if (line.startsWith('[') && line.endsWith(']')) {
        flushDropped();
        section = line;
        n = 0;
        out.add(line);
        continue;
      }
      final limit = switch (section) {
        '[stack]' => stack,
        '[modules]' => modules,
        '[threads]' => threadLines,
        _ => null,
      };
      if (section == '[modules]' && !paths) {
        final bar = line.indexOf(' | ');
        if (bar >= 0) line = line.substring(0, bar);
      }
      if (limit != null && n >= limit) {
        dropped++;
        continue;
      }
      n++;
      out.add(line);
    }
    flushDropped();
    return out.join('\n');
  }

  /// The report for the QR code: plain text when it fits in [maxBytes],
  /// else gzip + base64 behind "GZ1:" (`base64 -d | gunzip` reads it),
  /// trimming the module list and stacks first, then the actions, until
  /// it fits. Only ASCII, so every scanner reads it the same.
  String qrPayload({int maxBytes = qrBytes}) {
    const steps = <(int?, int?, int?, int?, int?)>[
      // stack, modules, thread lines, actions, other lines
      (null, null, null, null, null),
      (null, 24, 160, null, 60),
      (40, 12, 100, 60, 40),
      (24, 6, 60, 40, 30),
      (16, 0, 40, 30, 20),
      (10, 0, 24, 20, 12),
      (6, 0, 12, 10, 8),
    ];
    for (final (i, s) in steps.indexed) {
      final text = ascii(
        fullText(
          stack: s.$1,
          modules: s.$2,
          threadLines: s.$3,
          actions: s.$4,
          extraLines: s.$5,
          paths: i == 0,
        ),
      );
      if (text.length <= maxBytes) return text;
      final packed = pack(text);
      if (packed.length <= maxBytes) return packed;
    }
    final text = ascii(
      fullText(
        stack: 4,
        modules: 0,
        threadLines: 8,
        actions: 6,
        extraLines: 4,
        paths: false,
      ),
    );
    return text.length <= maxBytes ? text : text.substring(0, maxBytes);
  }

  /// gzip + base64, marked "GZ1:".
  static String pack(String text) =>
      'GZ1:${base64.encode(gzip.encode(utf8.encode(text)))}';

  /// Reads [pack]'s text back (tests, and anyone holding a scanned code).
  static String unpack(String payload) => payload.startsWith('GZ1:')
      ? utf8.decode(gzip.decode(base64.decode(payload.substring(4))))
      : payload;

  /// [s] with anything outside printable ASCII replaced.
  static String ascii(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      b.writeCharCode(r == 10 || (r >= 32 && r < 127) ? r : 0x3F);
    }
    return b.toString();
  }

  /// The entry for the app's CrashLog (the Dev Dashboard shows it).
  CrashEntry toEntry() => CrashEntry(
    time: foundAt,
    error: '$title: $headline',
    stack: fullText(),
    context: lastStart == null
        ? 'previous run'
        : 'previous run, started ${lastStart!.toIso8601String()}',
    fatal: crashed,
  );
}
