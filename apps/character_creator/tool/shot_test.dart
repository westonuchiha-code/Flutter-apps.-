// Screenshots (look check) of the creator: desktop 1920×1080, the Retroid
// Pocket Classic (~450×390 dp) and a phone (390×844 dp), several tabs;
// names with 'ride' are ride mode (the category and page are the ride's).
// Desk shots are driven with keys, the others with fingers; '_pad' is a
// controller (Xbox symbols), '_ps' a PlayStation one, '_cam' camera mode.
//
//   flutter test tool/shot_test.dart --dart-define=OUT=/some/dir
//   (--dart-define=ONLY=desk_hair to take one)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

const out = String.fromEnvironment('OUT', defaultValue: '.');
const only = String.fromEnvironment('ONLY');

Future<void> _fonts() async {
  for (final (fam, files) in [
    ('PixelifySans', ['assets/fonts/PixelifySans.ttf']),
    ('Barlow', ['assets/fonts/Barlow-600.ttf', 'assets/fonts/Barlow-700.ttf']),
    (
      'MaterialIcons',
      [
        '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ],
    ),
    ('Roboto', ['/usr/share/fonts/opentype/inter/Inter-Regular.otf']),
  ]) {
    final l = FontLoader(fam);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }
}

void main() {
  const desk = (Size(1920, 1080), 1.0);
  const retroid = (Size(1240, 1080), 2.75);
  const phone = (Size(1080, 2340), 2.77);
  const widePhone = (Size(2340, 1080), 2.77);
  for (final (name, screen, cat, sub) in [
    ('desk_start', desk, 0, 0),
    ('desk_body', desk, 1, 0),
    ('desk_eyes', desk, 2, 0),
    ('desk_mouth', desk, 2, 3),
    ('desk_hair', desk, 3, 0),
    ('desk_top', desk, 4, 0),
    ('desk_prints', desk, 4, 1),
    ('desk_shoes', desk, 4, 4),
    ('desk_outfits', desk, 5, 0),
    ('retroid_hair', retroid, 3, 0),
    ('retroid_eyes', retroid, 2, 0),
    ('retroid_top', retroid, 4, 0),
    ('retroid_body', retroid, 1, 1),
    ('phone_hair', phone, 3, 0),
    ('phone_eyes', phone, 2, 0),
    ('phone_top', phone, 4, 0),
    ('desk_ride_start', desk, 0, 0),
    ('desk_ride_shape', desk, 1, 0),
    ('desk_ride_material', desk, 1, 1),
    ('desk_ride_graphic', desk, 2, 0),
    ('desk_ride_word', desk, 2, 1),
    ('desk_ride_grip', desk, 3, 0),
    ('desk_ride_trucks', desk, 4, 0),
    ('desk_ride_wheels', desk, 5, 0),
    ('desk_ride_addons', desk, 6, 0),
    ('desk_ride_stickers', desk, 6, 1),
    ('desk_ride_colours', desk, 7, 0),
    ('retroid_ride_start', retroid, 0, 0),
    ('retroid_ride_graphic', retroid, 2, 0),
    ('retroid_ride_trucks', retroid, 4, 0),
    ('retroid_ride_stickers', retroid, 6, 1),
    ('phone_ride_shape', phone, 1, 0),
    ('phone_ride_graphic', phone, 2, 0),
    ('phone_ride_wheels', phone, 5, 0),
    ('phone_ride_stickers', phone, 6, 1),
    ('desk_pad_hair', desk, 3, 0),
    ('desk_ps_ride_graphic', desk, 2, 0),
    ('desk_pad_cam_ride_shape', desk, 1, 0),
    ('retroid_pad_hair', retroid, 3, 0),
    ('retroid_ps_ride_wheels', retroid, 5, 0),
    ('phone_pad_top', phone, 4, 0),
    ('wide_phone_hair', widePhone, 3, 0),
    ('wide_phone_ride_graphic', widePhone, 2, 0),
  ]) {
    if (only.isNotEmpty && !only.split(',').contains(name)) continue;
    testWidgets(name, (tester) async {
      tester.view.physicalSize = screen.$1;
      tester.view.devicePixelRatio = screen.$2;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('creator_shot');
      final services = (await tester.runAsync(() async {
        await _fonts();
        return ShellServices.create(appConfig, root: dir);
      }))!;
      final library = CharacterLibrary(services.storage)..loaded = true;
      final ride = name.contains('ride');
      final rides = RideLibrary(services.storage)..loaded = true;
      final rideCtl = ride ? RideController() : null;
      if (name.endsWith('stickers')) rideCtl!.selectDecal(0);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('s'),
          child: ShellApp(
            services: services,
            home: (_) => CreatorApp(
              home: CreatorHome(
                sfx: Sfx(enabled: false),
                library: library,
                startCategory: cat,
                startSub: sub,
                startSubject: ride ? SubjectKind.rides : SubjectKind.character,
                rideLibrary: rides,
                rideController: rideCtl,
              ),
            ),
          ),
        ),
      );
      final CreatorInput input = ride
          ? tester.state<RideHomeState>(find.byType(RideHome))
          : tester.state<CreatorHomeState>(find.byType(CreatorHome));
      final ps = name.contains('_ps_');
      if (name.contains('_pad_') || ps) {
        input.padKindOverride = ps ? PadKind.playstation : PadKind.xbox;
        input.handlePad(PadButton.down);
        if (name.contains('_cam_')) input.handlePad(PadButton.north);
      } else if (screen == desk) {
        input.setInputMode(InputMode.keys);
      }
      // Let the models and pictures be built (off the UI thread).
      // (Each step of a picture's making waits for a pump here.)
      for (var i = 0; i < 700; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 12)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      final b = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('s')),
      );
      await tester.runAsync(() async {
        final img = await b.toImage(pixelRatio: 1);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(out).createSync(recursive: true);
        File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
      dir.deleteSync(recursive: true);
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
