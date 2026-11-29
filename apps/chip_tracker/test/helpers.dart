import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:chip_tracker/main.dart';
import 'package:chip_tracker/src/audio/output.dart';
import 'package:chip_tracker/src/controller.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:chip_tracker/src/ui/home.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Loads real fonts where this machine has them (screenshots read better);
/// without them the test font is used.
Future<void> loadFonts() async {
  for (final (fam, files) in [
    (
      'Roboto',
      [
        '/usr/share/fonts/opentype/inter/Inter-Regular.otf',
        '/usr/share/fonts/opentype/inter/Inter-Medium.otf',
        '/usr/share/fonts/opentype/inter/Inter-SemiBold.otf',
      ],
    ),
    ('monospace', ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf']),
    (
      'MaterialIcons',
      [
        '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}'
            '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ],
    ),
  ]) {
    final present = files.where((f) => File(f).existsSync()).toList();
    if (present.isEmpty) continue;
    final l = FontLoader(fam);
    for (final f in present) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }
}

/// Puts the app on screen with [song] and a silent output.
Future<(TrackerController, SilentOutput, ShellServices)> pumpTracker(
  WidgetTester tester,
  Song song, {
  bool fonts = false,
  String theme = 'dark',
}) async {
  final dir = Directory.systemTemp.createTempSync('chip_tracker_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final services = (await tester.runAsync(() async {
    if (fonts) await loadFonts();
    final s = await ShellServices.create(appConfig, root: dir);
    s.settings.set(themeModeSetting, theme);
    return s;
  }))!;
  final out = SilentOutput();
  final c = TrackerController(song, out);
  addTearDown(c.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const Key('shot'),
      child: ShellApp(
        services: services,
        home: (_) => HomePage(controller: c),
      ),
    ),
  );
  await tester.pump();
  return (c, out, services);
}
