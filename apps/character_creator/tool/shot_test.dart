// Screenshots (look check) of the creator: desktop 1920×1080, the Retroid
// Pocket Classic (~450×390 dp) and a phone (390×844 dp), several tabs;
// names with 'ride' are ride mode (the category and page are the ride's).
// Desk shots are driven with keys, the others with fingers; '_pad' is a
// controller (Xbox symbols), '_ps' a PlayStation one, '_cam' camera mode.
//
//   flutter test tool/shot_test.dart --dart-define=OUT=/some/dir
//   (--dart-define=ONLY=desk_hair to take one)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/paint/paint_editor.dart';
import 'package:character_creator/src/paint/paint_page.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

/// A deck painted with several of the tools, as a hand would.
void _demoPainting(PaintEditor e) {
  void drag(PaintTool t, int c, List<(int, int)> pts, {int size = 1}) {
    e
      ..tool = t
      ..setColor(c)
      ..size = size
      ..strokeStart(pts.first.$1, pts.first.$2);
    for (final (x, y) in pts.skip(1)) {
      e.strokeMove(x, y);
    }
    e.strokeEnd();
  }

  e.tool = PaintTool.wash;
  e
    ..setColor(0xFF2B6CFF)
    ..tool = PaintTool.wash
    ..fillAll();
  e.mirror = true;
  drag(PaintTool.brush, 0xFFFF4FA3, [(6, 24), (12, 40), (8, 60), (14, 84)]);
  drag(PaintTool.pencil, 0xFFFFC23A, [(20, 44), (12, 58), (20, 72)], size: 2);
  e.mirror = false;
  drag(PaintTool.line, 0xFFF2F0FF, [(8, 100), (32, 100)], size: 2);
  drag(PaintTool.stamp, 0xFFF7F06A, [(20, 58)]);
  drag(PaintTool.spray, 0xFF3CE6FF, [(20, 90)]);
  drag(PaintTool.crayon, 0xFF7BE05A, [(10, 108), (30, 112), (14, 116)]);
  e.tool = PaintTool.pencil;
  e.setColor(0xFFFF4FA3);
}

/// A tee print painted as a hand would: a disc, a bolt over it, stars.
void _demoPrint(PaintEditor e) {
  final w = e.width, h = e.height;
  final cx = w / 2, cy = h / 2, r = math.min(w, h) * 0.4;
  void dot(int c, int x, int y, {int size = 1}) {
    e
      ..tool = PaintTool.pencil
      ..setColor(c)
      ..size = size
      ..strokeStart(x, y)
      ..strokeEnd();
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final d = math.sqrt(
        math.pow(x + 0.5 - cx, 2) + math.pow(y + 0.5 - cy, 2),
      );
      if (d < r) dot(d > r - 1.6 ? 0xFF1A1030 : 0xFFFF4FA3, x, y);
    }
  }
  e
    ..tool = PaintTool.line
    ..setColor(0xFF1A1030)
    ..size = 4;
  final bolt = [
    (cx + r * 0.25, cy - r * 0.9),
    (cx - r * 0.35, cy + r * 0.1),
    (cx + r * 0.2, cy + r * 0.05),
    (cx - r * 0.25, cy + r * 0.9),
  ];
  for (final (c, size) in [(0xFF1A1030, 4), (0xFFFFD23A, 2)]) {
    e
      ..setColor(c)
      ..size = size;
    for (var i = 0; i + 1 < bolt.length; i++) {
      e
        ..strokeStart(bolt[i].$1.round(), bolt[i].$2.round())
        ..strokeMove(bolt[i + 1].$1.round(), bolt[i + 1].$2.round())
        ..strokeEnd();
    }
  }
  for (final (x, y) in [
    (0.12, 0.15),
    (0.86, 0.22),
    (0.18, 0.82),
    (0.9, 0.85),
  ]) {
    dot(0xFF3CE6FF, (x * w).round(), (y * h).round(), size: 2);
  }
  e.tool = PaintTool.pencil;
}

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

const _keys = {
  'down': LogicalKeyboardKey.arrowDown,
  'up': LogicalKeyboardKey.arrowUp,
  'left': LogicalKeyboardKey.arrowLeft,
  'right': LogicalKeyboardKey.arrowRight,
};

/// What to do on a page before its picture is taken.
const _steps = <String, List<String>>{
  // (The keys are a controller's d-pad: the cursor lands on a row and
  // right nudges it.)
  'desk_eyes_place': [
    'tap:face-eyes-position',
    'key:down',
    'key:down',
    'key:right',
    'key:right',
    'key:right',
  ],
  'desk_brows_pierce': ['txt:Brow barbell'],
  'desk_mouth_colour': ['tap:face-mouth-colour'],
  'retroid_eyes_place': ['tap:face-eyes-position', 'key:down', 'key:right'],
  'retroid_mouth_place': ['tap:face-mouth-position'],
  'retroid_brows_colour': ['tap:face-brows-colour'],
  'phone_eyes_place': ['tap:face-eyes-position'],
  'phone_brows_pierce': ['txt:Brow barbell'],
  'phone_mouth_colour': ['tap:face-mouth-colour'],
  'land_eyes_place': ['tap:face-eyes-position'],
  'desk_mood_talk': [
    'tap:mood-sharkRage',
    'tap:mood-talk',
    'tap:mood-blink',
    'key:down',
  ],
  'retroid_mood': ['tap:mood-smugGlow'],
  'desk_moves': ['tap:move-wop', 'key:down', 'key:down'],
  'desk_pose': ['tap:pose-kick'],
  'retroid_moves': ['tap:move-cheer'],
  'retroid_pose': ['tap:pose-bboy'],
  'phone_moves': ['tap:move-runningMan'],
  'phone_pose': ['tap:pose-cheer'],
  'phone_mood': ['tap:mood-bawling'],
  'land_mood': ['tap:mood-cheer'],
};

void main() {
  const desk = (Size(1920, 1080), 1.0);
  const retroid = (Size(1240, 1080), 2.75);
  const phone = (Size(1080, 2340), 2.77);
  const land = (Size(2340, 1080), 2.77);
  final extras = categories.indexWhere((c) => c.id == 'extras');
  final jewels = categories.indexWhere((c) => c.id == 'jewels');
  final prints = categories.indexWhere((c) => c.id == 'prints');
  final moves = categories.indexWhere((c) => c.id == 'moves');
  // What each Extras shot puts on first (so its colours show).
  const taps = {
    'hats': ['Bucket hat'],
    'glasses': ['Round wood glasses'],
    'masks': ['Pleated face mask'],
    'neck': ['Dog tags'],
    'own': ['+ Add a necklace'],
    'ears': ['Big hoops'],
    'wrists': ['Slap bracelet'],
    'rings': ['Mood ring'],
    'hairjewels': ['Beads on the ends'],
    'chest': ['Oversized tee', 'Tiger with'],
    'words': ['Oversized tee', 'RIVER RATS'],
    'backprint': ['Oversized tee', 'Name and number'],
    'sleeve': ['Pocket long', 'Sleeve print'],
    'allover': ['Chunky pattern', 'Firework'],
    'treatment': ['Oversized tee', 'Tie-dye'],
    'jacket': ['Stripe track'],
  };
  for (final (name, screen, cat, sub) in [
    ('desk_start', desk, 0, 0),
    ('desk_body', desk, 1, 0),
    ('desk_eyes', desk, 2, 1),
    ('desk_mouth', desk, 2, 4),
    ('desk_hair', desk, 3, 0),
    ('desk_top', desk, 4, 0),
    ('desk_prints', desk, prints, 0),
    ('desk_shoes', desk, 4, 3),
    ('desk_outfits', desk, 5, 0),
    ('retroid_hair', retroid, 3, 0),
    ('retroid_eyes', retroid, 2, 1),
    ('retroid_top', retroid, 4, 0),
    ('retroid_body', retroid, 1, 1),
    ('phone_hair', phone, 3, 0),
    ('phone_eyes', phone, 2, 1),
    ('phone_top', phone, 4, 0),
    // The Paint page on the deck: '_painted' is back on the Graphic page
    // with the painting used, '_painttools' the tools sheet.
    ('desk_ride_paint', desk, 2, 0),
    ('desk_pad_ride_paint', desk, 2, 0),
    ('desk_ride_painted', desk, 2, 0),
    ('desk_pad_ride_painttools', desk, 2, 0),
    ('retroid_ride_paint', retroid, 2, 0),
    ('retroid_ride_painttools', retroid, 2, 0),
    ('phone_ride_paint', phone, 2, 0),
    ('phone_ride_painted', phone, 2, 0),
    // Painting a tee print of one's own ('_paintchested': used, back on
    // the Chest page).
    ('desk_paintchest', desk, prints, 0),
    ('desk_pad_paintchest', desk, prints, 0),
    ('desk_paintchested', desk, prints, 0),
    ('desk_paintback', desk, prints, 2),
    ('retroid_paintchest', retroid, prints, 0),
    ('retroid_paintchested', retroid, prints, 0),
    ('phone_paintchest', phone, prints, 0),
    ('phone_paintback', phone, prints, 2),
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
    // The on-screen keyboard and the saves screen (see below).
    ('desk_pad_keyboard', desk, 0, 0),
    ('retroid_ps_keyboard', retroid, 0, 0),
    ('desk_pad_saves', desk, 0, 0),
    ('retroid_saves', retroid, 0, 0),
    ('phone_ride_saves', phone, 0, 0),
    ('desk_ps_ride_graphic', desk, 2, 0),
    ('desk_pad_cam_ride_shape', desk, 1, 0),
    ('retroid_pad_hair', retroid, 3, 0),
    ('retroid_ps_ride_wheels', retroid, 5, 0),
    ('phone_pad_top', phone, 4, 0),
    ('land_hair', land, 3, 0),
    ('land_ride_graphic', land, 2, 0),
    ('desk_faces', desk, 2, 0),
    ('retroid_faces', retroid, 2, 0),
    ('phone_faces', phone, 2, 0),
    // The face's Type / Position / Colour pages (see [_steps]).
    ('desk_eyes_place', desk, 2, 1),
    ('desk_brows_pierce', desk, 2, 2),
    ('desk_mouth_colour', desk, 2, 4),
    ('desk_beard', desk, 2, 5),
    ('desk_marks', desk, 2, 6),
    ('desk_shape', desk, 2, 7),
    ('retroid_eyes_place', retroid, 2, 1),
    ('retroid_mouth_place', retroid, 2, 4),
    ('retroid_brows_colour', retroid, 2, 2),
    ('phone_eyes_place', phone, 2, 1),
    ('phone_brows_pierce', phone, 2, 2),
    ('phone_mouth_colour', phone, 2, 4),
    ('land_eyes_place', land, 2, 1),
    // The Mood page (the last of the face's pages).
    ('desk_mood', desk, 2, 8),
    ('desk_mood_talk', desk, 2, 8),
    ('retroid_mood', retroid, 2, 8),
    ('phone_mood', phone, 2, 8),
    ('land_mood', land, 2, 8),
    // Moves and poses (the last category).
    ('desk_moves', desk, moves, 0),
    ('desk_pose', desk, moves, 1),
    ('retroid_moves', retroid, moves, 0),
    ('retroid_pose', retroid, moves, 1),
    ('phone_moves', phone, moves, 0),
    ('phone_pose', phone, moves, 1),
    for (final (size, screen) in [
      ('desk', desk),
      ('retroid', retroid),
      ('phone', phone),
    ])
      for (final (page, c, i) in [
        ('hats', extras, 0),
        ('glasses', extras, 1),
        ('masks', extras, 2),
        ('neck', jewels, 0),
        ('own', jewels, 1),
        ('ears', jewels, 2),
        ('wrists', jewels, 3),
        ('rings', jewels, 4),
        ('hairjewels', jewels, 5),
        ('chest', prints, 0),
        ('words', prints, 1),
        ('backprint', prints, 2),
        ('sleeve', prints, 3),
        ('allover', prints, 4),
        ('treatment', prints, 5),
        ('jacket', 4, 1),
      ])
        ('${size}_$page', screen, c, i),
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
      // Taps ("tap:<key>", "txt:<label>") and keys ("key:<name>") before the picture.
      for (final step in _steps[name] ?? const <String>[]) {
        final arg = step.substring(4);
        if (step.startsWith('tap:')) {
          final f = find.byKey(ValueKey(arg));
          await tester.ensureVisible(f);
          await tester.pump();
          await tester.tap(f);
        } else if (step.startsWith('txt:')) {
          final f = find.text(arg).first;
          await tester.ensureVisible(f);
          await tester.pump();
          await tester.tap(f);
        } else {
          await tester.sendKeyEvent(_keys[arg]!);
        }
        for (var i = 0; i < 150; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      final page = name.split('_').last;
      for (final tap
          in cat >= extras || page == 'jacket'
              ? taps[page] ?? const <String>[]
              : const <String>[]) {
        final tile = find.textContaining(tap);
        if (tile.evaluate().isNotEmpty) {
          await tester.ensureVisible(tile.first);
          await tester.tap(tile.first, warnIfMissed: false);
        }
        for (var i = 0; i < 600; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      if (name.endsWith('keyboard')) {
        (input as dynamic).rename();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        for (final b in [PadButton.down, PadButton.right, PadButton.right]) {
          input.handlePad(b);
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      if (name.endsWith('saves')) {
        // A few saves with their pictures, then the saves screen.
        final png = await tester.runAsync(
          () async => await (input as dynamic).picture(256) as Uint8List?,
        );
        final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
        await tester.runAsync(() async {
          for (final n in ['Juno', 'Night shift', 'Coach Bex']) {
            await library.save(
              home.ctl.design.copyWith(name: n),
              thumb: ride ? null : png,
            );
          }
          for (final n in ['Bubblegum Pop', 'Curb dog']) {
            await rides.save(
              home.rides.ctl.design.copyWith(name: n),
              thumb: ride ? png : null,
            );
          }
        });
        (input as dynamic).openSaves();
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      if (page.startsWith('paint')) {
        Future<void> wait(int n) async {
          for (var i = 0; i < n; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 12)),
            );
            await tester.pump(const Duration(milliseconds: 16));
          }
        }

        if (!ride) {
          final tee = find.textContaining('Oversized tee');
          await tester.ensureVisible(tee.first);
          await tester.pump();
          await tester.tap(tee.first, warnIfMissed: false);
          await wait(400);
        }
        final own = find.text('Paint your own').first;
        await tester.ensureVisible(own);
        await tester.pump();
        await tester.tap(own, warnIfMissed: false);
        await wait(200);
        final open = find.byKey(
          Key(
            ride
                ? 'paintDeck'
                : page.contains('back')
                ? 'paintBack'
                : 'paintChest',
          ),
        );
        await tester.ensureVisible(open);
        await tester.pump();
        await tester.tap(open);
        await wait(60);
        final st = tester.state<PaintPageState>(find.byType(PaintPage));
        ride ? _demoPainting(st.e) : _demoPrint(st.e);
        if (name.contains('_pad_')) {
          st.onPad(PadButton.down);
          st.onPad(PadButton.right);
        }
        await wait(400);
        if (page == 'painttools') {
          st.e.tool = PaintTool.brush;
          st.openTools();
          await wait(40);
        } else if (page == 'painted' || page == 'paintchested') {
          await tester.tap(find.byKey(const Key('paintUse')));
          await wait(500);
        }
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
