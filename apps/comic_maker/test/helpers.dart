import 'dart:io';

import 'package:comic_maker/src/fonts.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:flutter/services.dart';

/// Registers the app's own pixel fonts (from assets/fonts) with the test
/// engine, plus nicer UI fonts where this machine has them.
Future<void> loadFonts({bool ui = false}) async {
  final sets = [
    ('PixelifySans', ['assets/fonts/PixelifySans.ttf']),
    ('DotGothic16', ['assets/fonts/DotGothic16-Regular.ttf']),
    if (ui) ...[
      (
        'Roboto',
        [
          '/usr/share/fonts/opentype/inter/Inter-Regular.otf',
          '/usr/share/fonts/opentype/inter/Inter-Medium.otf',
          '/usr/share/fonts/opentype/inter/Inter-SemiBold.otf',
        ],
      ),
      (
        'MaterialIcons',
        [
          '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}'
              '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ],
      ),
    ],
  ];
  for (final (fam, files) in sets) {
    final present = files.where((f) => File(f).existsSync()).toList();
    if (present.isEmpty) continue;
    final l = FontLoader(fam);
    for (final f in present) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }
}

/// The pixel fonts sampled into bitmaps.
Future<Map<String, GlyphFont>> pixelFontsForTests() async {
  await loadFonts();
  final bank = FontBank();
  await bank.warmUp();
  return bank.fonts;
}
