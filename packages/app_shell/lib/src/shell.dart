import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:asset_locker/asset_locker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'breadcrumbs.dart';
import 'crash_catcher.dart';
import 'crash_dialog.dart';
import 'crash_log.dart';
import 'crash_report.dart';
import 'exporter.dart';
import 'pages.dart';
import 'settings.dart';
import 'storage.dart';

/// Everything that identifies an app built on the shell.
class AppShellConfig {
  const AppShellConfig({
    required this.id,
    required this.name,
    this.version = '0.1.0',
    this.description = '',
    this.accent = const Color(0xFF4F8CFF),
    this.settings = const [],
    this.defaultThemeMode = ThemeMode.system,
    this.appBuilder,
  });

  /// Folder name for the app's data (letters, digits, underscores).
  final String id;
  final String name;
  final String version;
  final String description;

  /// Seed colour for the theme.
  final Color accent;

  /// The app's own settings (the shell adds theme and vibration).
  final List<Setting<Object?>> settings;
  final ThemeMode defaultThemeMode;

  /// Wraps every page and dialog of the app (MaterialApp's `builder`):
  /// an app that sizes its whole interface to the screen does it here.
  final Widget Function(BuildContext context, Widget? child)? appBuilder;
}

/// Services the shell gives every app; get it with `Shell.of(context)`.
class ShellServices {
  ShellServices({
    required this.config,
    required this.storage,
    required this.settings,
    required this.crashLog,
    required this.locker,
    this.exporter = const Exporter(),
  });

  final AppShellConfig config;
  final AppStorage storage;
  final SettingsStore settings;
  final CrashLog crashLog;
  final Exporter exporter;

  /// The crash catcher, once runShellApp started it (null in tests).
  CrashCatcher? crashCatcher;

  /// What the last run left when it ended badly (found at start), if
  /// anything.
  CrashReport? lastCrash;

  /// Shared library for every app's creations (see packages/asset_locker).
  final AssetLocker locker;

  /// Light haptic tick, if the user has vibration feedback on.
  void tick() {
    if (settings.get(hapticsSetting)) HapticFeedback.selectionClick();
  }

  /// Creates the services, using the app's support folder on the device.
  /// [root] replaces the device folders (tests); the locker then lives in
  /// `root/Asset Locker`.
  static Future<ShellServices> create(
    AppShellConfig config, {
    Directory? root,
  }) async {
    final base = root ?? await getApplicationSupportDirectory();
    final storage = AppStorage(Directory(p.join(base.path, config.id)));
    final settings = SettingsStore(storage, [
      themeModeSetting,
      hapticsSetting,
      ...config.settings,
    ]);
    await settings.load();
    final locker = root != null
        ? AssetLocker.atDirectory(
            config.id,
            Directory(p.join(root.path, AssetLocker.folderName)),
          )
        : await AssetLocker.open(config.id, settingsDir: storage.directory);
    final services = ShellServices(
      config: config,
      storage: storage,
      settings: settings,
      crashLog: CrashLog(storage),
      locker: locker,
    );
    services.crashLog.onChanged = services.publishErrors;
    // Publish once now too (e.g. errors logged before the locker connected).
    var wasReady = locker.ready;
    locker.addListener(() {
      if (locker.ready && !wasReady) unawaited(services._publishCurrent());
      wasReady = locker.ready;
    });
    unawaited(services._publishCurrent());
    return services;
  }

  Future<void> _publishCurrent() async {
    try {
      await publishErrors(await crashLog.entries());
    } catch (_) {}
  }

  /// Copies this app's error log into the Asset Locker for the Dev Dashboard.
  Future<void> publishErrors(List<CrashEntry> entries) async {
    if (!locker.ready) return;
    if (entries.isEmpty) {
      await locker.clearErrorReport(config.id);
      return;
    }
    await locker.writeErrorReport({
      'app': config.id,
      'name': config.name,
      'version': config.version,
      'platform': Platform.operatingSystem,
      'entries': [for (final e in entries) e.toJson()],
    });
  }
}

class Shell extends InheritedWidget {
  const Shell({super.key, required this.services, required super.child});

  final ShellServices services;

  static ShellServices of(BuildContext context) {
    final shell = context.dependOnInheritedWidgetOfExactType<Shell>();
    assert(shell != null, 'No Shell above this widget. Use runShellApp.');
    return shell!.services;
  }

  @override
  bool updateShouldNotify(Shell old) => old.services != services;
}

/// Starts an app on the shell: storage, settings, error logging and theme,
/// plus the crash catcher ([CrashCatcher]: breadcrumbs, a "running"
/// marker, native crash reports, a frozen-picture watchdog). If the last
/// run ended badly, that goes into the CrashLog and is shown at start.
///
/// [onLastCrash] lets the app react to that report before anything is
/// shown (switch to safer settings, say) and add [CrashReport.notes] for
/// the dialog.
Future<void> runShellApp(
  AppShellConfig config,
  Widget Function(BuildContext context) home, {
  void Function(CrashReport report, ShellServices services)? onLastCrash,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await ShellServices.create(config);
  installErrorHandlers(services.crashLog);
  final lastCrash = await startCrashCatcher(services);
  if (lastCrash != null && onLastCrash != null) {
    try {
      onLastCrash(lastCrash, services);
    } catch (e, st) {
      unawaited(services.crashLog.record(e, st, context: 'onLastCrash'));
    }
  }
  runApp(ShellApp(services: services, home: home, lastCrash: lastCrash));
}

/// Starts this run's [CrashCatcher] and records what the last run left
/// (if anything) in the CrashLog; returns it for the start-up dialog.
Future<CrashReport?> startCrashCatcher(ShellServices services) async {
  final config = services.config;
  try {
    final exe = p.basename(Platform.resolvedExecutable);
    final catcher = services.crashCatcher = CrashCatcher(
      dir: CrashCatcher.folderFor(services.storage.directory),
      appName: config.name,
      version: config.version,
      build: CrashCatcher.buildSha,
      exitInfo: Platform.isAndroid ? androidExitInfo : null,
      eventLog: Platform.isWindows
          ? (since) => windowsEventLog(exe, since)
          : null,
    );
    final report = services.lastCrash = await catcher.start();
    catcher.watch();
    if (report != null) {
      await services.crashLog.add(report.toEntry());
      await catcher.consume();
    }
    return report;
  } catch (e, st) {
    unawaited(services.crashLog.record(e, st, context: 'crash catcher'));
    return null;
  }
}

/// Sends uncaught Flutter and Dart errors to [log] (and still prints them).
void installErrorHandlers(CrashLog log) {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    unawaited(
      log.record(
        details.exception,
        details.stack,
        context: details.context?.toString(),
      ),
    );
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(log.record(error, stack, fatal: true));
    return false; // keep default handling (logs to console)
  };
  // A widget that fails to build shows what went wrong, readable on a
  // phone, instead of release mode's plain grey box (or nothing at all).
  ErrorWidget.builder = shellErrorWidget;
}

/// The stand-in for a widget that failed to build: the error, selectable
/// so it can be copied or screenshotted.
Widget shellErrorWidget(FlutterErrorDetails details) {
  final text = details.exceptionAsString();
  return Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFF5A1010),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Something on this screen failed to draw:\n$text',
          style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 13),
        ),
      ),
    ),
  );
}

ThemeData shellTheme(Color accent, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    visualDensity: VisualDensity.standard,
    appBarTheme: const AppBarTheme(centerTitle: false),
  );
}

class ShellApp extends StatefulWidget {
  const ShellApp({
    super.key,
    required this.services,
    required this.home,
    this.lastCrash,
  });

  final ShellServices services;
  final Widget Function(BuildContext context) home;

  /// What the last run left when it ended badly: shown once at start.
  final CrashReport? lastCrash;

  @override
  State<ShellApp> createState() => _ShellAppState();
}

class _ShellAppState extends State<ShellApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _crumbs = _BreadcrumbObserver();

  @override
  void initState() {
    super.initState();
    final report = widget.lastCrash;
    // Shown in the real app only (a test's binding would wait on it).
    if (report != null && WidgetsBinding.instance is WidgetsFlutterBinding) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        // Let the app's first screen come up underneath.
        await Future<void>.delayed(const Duration(milliseconds: 800));
        final context = _navigator.currentContext;
        if (!mounted || context == null || !context.mounted) return;
        await showCrashReportDialog(context, report);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final config = services.config;
    return Shell(
      services: services,
      child: ListenableBuilder(
        listenable: services.settings,
        builder: (context, _) {
          final mode = switch (services.settings.get(themeModeSetting)) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => config.defaultThemeMode,
          };
          return MaterialApp(
            title: config.name,
            navigatorKey: _navigator,
            navigatorObservers: [_crumbs],
            debugShowCheckedModeBanner: false,
            theme: shellTheme(config.accent, Brightness.light),
            darkTheme: shellTheme(config.accent, Brightness.dark),
            themeMode: mode,
            builder: config.appBuilder,
            home: Builder(builder: widget.home),
          );
        },
      ),
    );
  }
}

/// Notes pages and dialogs opening and closing.
class _BreadcrumbObserver extends NavigatorObserver {
  static String _name(Route<dynamic> r) =>
      r.settings.name ?? r.runtimeType.toString().split('<').first;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      Breadcrumbs.note('open ${_name(route)}');

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      Breadcrumbs.note('close ${_name(route)}');
}

/// App-bar actions most apps want: Settings and About.
List<Widget> shellActions(BuildContext context) => [
  IconButton(
    tooltip: 'Settings',
    icon: const Icon(Icons.settings_outlined),
    onPressed: () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
  ),
  IconButton(
    tooltip: 'About',
    icon: const Icon(Icons.info_outline),
    onPressed: () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AboutShellPage())),
  ),
];
