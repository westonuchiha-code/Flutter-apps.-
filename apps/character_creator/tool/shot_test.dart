// Screenshots (look check) of the creator: a TV (1280×720, the owner
// plays there with a controller; 'tv1080' and 'tv4k' are the same at
// 1920×1080 and 3840×2160), the Retroid Pocket Classic (1240×1080
// px at 2.75: ~451×393 dp) and a phone (390×844 dp). Names say the screen,
// what drives it ('pad' Xbox symbols, 'ps' PlayStation ones, 'keys' a
// keyboard, 'touch' fingers) and the page; 'ride' is ride mode (the
// category and page are then the ride's; 'weapon' the Weapon Creator's,
// 'gear' the character carrying a sword and a shield). [_steps] are the
// buttons pressed
// before each picture.
//
// 'page_tv_…' and 'page_retroid_…' are every page of the character and
// the ride as it opens (the controller's cursor on its first row).
//
//   flutter test tool/shot_test.dart --dart-define=OUT=build/shots
//   (--dart-define=ONLY=tv_pad_top_grid to take one, ONLY=page_ for every
//   page, ONLY=touch for fingers on a phone and the Retroid, ONLY=shots
//   for the others)
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/paint/paint_editor.dart';
import 'package:character_creator/src/paint/paint_page.dart';
import 'package:character_creator/src/paint/paint_print.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/rides/ride_tabs.dart';
import 'package:character_creator/src/saves.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_creator/src/weapons/weapon_controller.dart';
import 'package:character_creator/src/weapons/weapon_tabs.dart';
import 'package:character_creator/src/moves_picker.dart' show stagePlay;
import 'package:character_kit/facet.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:ride_kit/ride_kit.dart';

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

List<String> _pad(String b, [int n = 1]) => [for (var i = 0; i < n; i++) b];

/// To the custom colour cell of an open swatch grid, and into the mixer.
final _toMixer = [..._pad('up', 8), ..._pad('left', 12), 'south'];

final _bodySliders = [
  ..._pad('down', 7),
  ..._pad('right', 4),
  ..._pad('down', 2),
  ..._pad('right', 5),
  ..._pad('down', 4),
  ..._pad('left', 3),
];

/// What is pressed on a page before its picture is taken: a controller's
/// buttons, or "menu", "rename" and "help".
final _steps = <String, List<String>>{
  'tv_pad_body': ['down'],
  // Select / View: the clean look.
  'tv_pad_clean': ['select'],
  'tv_pad_shape': [..._pad('down', 2), ..._pad('right', 3)],
  // Juno (slim, long legs) at the shortest and the tallest, the ruler up.
  // The part by part body sliders (a few moved, the cursor down among
  // them).
  'tv_pad_body_sliders': _bodySliders,
  'retroid_pad_body_sliders': _bodySliders,
  'tv_pad_height_short': _pad('left', 30),
  'tv_pad_height_normal': [],
  'tv_pad_height_tall': _pad('right', 30),
  'retroid_pad_height_short': _pad('left', 30),
  'retroid_pad_height_tall': _pad('right', 30),
  'tv_pad_skin_grid': ['south', 'right', 'right'],
  'tv_pad_top_grid': ['south', 'right', 'down'],
  'tv_pad_top_colours': [..._pad('down', 3)],
  'tv_pad_picker': [..._pad('down', 2), 'south', ..._toMixer, 'right', 'right'],
  'tv_pad_eyes': [..._pad('down', 4), 'right'],
  'tv_ps_hair': ['down', 'right'],
  'tv_pad_mood_grid': ['south', 'right', 'right', 'down'],
  'tv_pad_pose_grid': ['south', 'right'],
  'tv_pad_moves': [..._pad('down', 3)],
  'tv_pad_help': ['help'],
  'tv_pad_menu': ['menu'],
  'tv_pad_menu_save': ['menu', 'r1', 'down'],
  'tv_pad_menu_view': ['menu', 'r1', 'r1', 'down', 'down'],
  'tv_pad_menu_more': ['menu', 'l1'],
  'tv_pad_camera': ['north', 'south'],
  'retroid_pad_menu': ['menu'],
  'tv_pad_saves': ['saves'],
  'tv_pad_locker': ['locker'],
  'retroid_pad_saves': ['saves'],
  'retroid_pad_locker': ['locker'],
  'phone_touch_saves': ['saves'],
  'tv_pad_moves_grid': ['down', 'south', 'down', 'right'],
  'retroid_pad_moves': ['down'],
  'retroid_pad_moves_grid': ['down', 'south', 'down'],
  'retroid_pad_pose_grid': ['south', 'right'],
  'retroid_pad_mood_grid': ['south', 'right'],
  'retroid_pad_keyboard': ['rename'],
  'retroid_pad_ride_shape': ['south', 'right'],
  'retroid_pad_ride_stickers': [..._pad('down', 3), 'right'],
  'retroid_pad_ride_colours': [..._pad('down', 2), 'south'],
  'phone_touch_keyboard': ['rename'],
  'retroid_pad_help': ['help'],
  'phone_touch_menu': ['menu'],
  'tv_pad_keyboard': ['rename'],
  'tv1080_pad_paint': ['paint'],
  'tv1080_pad_paint_tools': ['paint', 'paintTools'],
  'tv1080_pad_paint_brush': ['paint', 'brush', 'paintTools', 'page1'],
  'tv1080_pad_paint_colours': ['paint', 'paintTools', 'page2'],
  'tv1080_pad_paint_picture': ['paint', 'paintTools', 'page3'],
  'tv1080_touch_paint': ['paint'],
  'retroid_pad_paint_brush': ['paint', 'brush', 'paintTools', 'page1'],
  'retroid_pad_paint_picture': ['paint', 'paintTools', 'page3'],
  'retroid_touch_paint': ['paint'],
  'phone_touch_paint_tools': ['paint', 'paintTools'],
  'retroid_pad_paint': ['paint'],
  'retroid_pad_paint_tools': ['paint', 'paintTools'],
  'phone_touch_paint': ['paint'],
  'tv_pad_neck': ['down', 'down'],
  'tv_pad_ride_shape': ['south', 'right'],
  'tv_pad_ride_stickers': [..._pad('down', 3), 'right'],
  'tv_pad_ride_colours': [..._pad('down', 2), 'south'],
  'retroid_pad_body': ['down'],
  'retroid_pad_top_grid': ['south', 'right'],
  'retroid_pad_picker': [
    ..._pad('down', 2),
    'south',
    ..._toMixer,
    'right',
    'right',
  ],
  'retroid_ps_skin_grid': ['down', 'south'],
  'retroid_pad_eyes': [..._pad('down', 5), 'left'],
  'retroid_pad_ride_graphic': ['down'],
  'phone_touch_top_grid': ['south'],
  'tv_pad_weapon_start': ['down'],
  'tv_pad_weapon_colours': ['down', 'south', 'right'],
  'retroid_pad_weapon_start': ['down'],
  'retroid_pad_weapon_type': ['down', 'right'],
  'retroid_pad_weapon_colours': ['down', 'south', 'right'],
  'tv_pad_weapon_menu': ['menu'],
  'tv_pad_gear': ['arm', 'down'],
  'tv_pad_gear_moving': ['arm', 'move', 'down'],
  'tv_pad_gear_grid': ['arm', 'down', 'south'],
  'retroid_pad_gear': ['arm', 'down'],
};

void main() {
  const tv = (Size(1280, 720), 1.0);
  const tv1080 = (Size(1920, 1080), 1.0);
  const tv4k = (Size(3840, 2160), 1.0);
  const retroid = (Size(1240, 1080), 2.75);
  const phone = (Size(1080, 2340), 2.77);
  const phoneSide = (Size(2340, 1080), 2.77);
  int cat(String id) => categories.indexWhere((c) => c.id == id);
  int sub(String c, String label) =>
      categories[cat(c)].subs.indexWhere((s) => s.label == label);
  final rideCats = rideCategories(skateboardType);
  int rcat(String id) => rideCats.indexWhere((c) => c.id == id);
  int wcat(String id) =>
      weaponCategoriesFor(WeaponKind.sword).indexWhere((c) => c.id == id);
  String slug(String s) =>
      s.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');
  final pages = [
    for (final (sn, screen) in [('tv', tv), ('retroid', retroid)]) ...[
      for (var c = 0; c < categories.length; c++)
        for (var p = 0; p < categories[c].subs.length; p++)
          (
            'page_${sn}_pad_${categories[c].id}_${slug(categories[c].subs[p].label)}',
            screen,
            c,
            p,
          ),
      for (var c = 0; c < rideCats.length; c++)
        for (var p = 0; p < rideCats[c].pages.length; p++)
          (
            'page_${sn}_pad_ride_${rideCats[c].id}_${slug(rideCats[c].pages[p].label)}',
            screen,
            c,
            p,
          ),
    ],
  ];
  // Fingers on a phone (both ways) and the Retroid: each category's
  // first page and each ride category ('touch_…', ONLY=touch).
  final touch = [
    for (final (sn, screen) in [
      ('phone', phone),
      ('phoneside', phoneSide),
      ('retroid', retroid),
    ]) ...[
      for (var c = 0; c < categories.length; c++)
        ('touch_${sn}_${categories[c].id}', screen, c, 0),
      for (var c = 0; c < rideCats.length; c++)
        ('touch_${sn}_ride_${rideCats[c].id}', screen, c, 0),
    ],
  ];
  final shots = [
    ('tv_pad_body', tv, cat('body'), 0),
    for (final (sn, screen) in [('tv1080', tv1080), ('tv4k', tv4k)]) ...[
      ('${sn}_pad_body', screen, cat('body'), 0),
      ('${sn}_pad_top_grid', screen, cat('clothes'), 0),
      ('${sn}_pad_menu', screen, cat('body'), 0),
      ('${sn}_keys_body', screen, cat('body'), 0),
    ],
    ('tv_touch_body', tv, cat('body'), 0),
    ('tv_pad_menu_save', tv, 0, 0),
    ('tv_pad_menu_view', tv, 0, 0),
    ('tv_pad_menu_more', tv, 0, 0),
    ('tv_pad_camera', tv, cat('body'), 0),
    ('tv1080_pad_paint', tv1080, cat('prints'), 0),
    ('tv1080_pad_paint_tools', tv1080, cat('prints'), 0),
    for (final n in ['pad_paint_brush', 'pad_paint_colours', 'touch_paint'])
      ('tv1080_$n', tv1080, cat('prints'), 0),
    ('tv1080_pad_paint_picture', tv1080, cat('prints'), 0),
    ('retroid_pad_paint_brush', retroid, cat('prints'), 0),
    ('retroid_pad_paint_picture', retroid, cat('prints'), 0),
    ('retroid_touch_paint', retroid, cat('prints'), 0),
    ('phone_touch_paint_tools', phone, cat('prints'), 0),
    ('retroid_pad_paint', retroid, cat('prints'), 0),
    ('retroid_pad_paint_tools', retroid, cat('prints'), 0),
    ('phone_touch_paint', phone, cat('prints'), 0),
    ('retroid_pad_menu', retroid, cat('body'), 0),
    ('retroid_pad_help', retroid, cat('body'), 0),
    ('phone_touch_menu', phone, cat('clothes'), 0),
    ('phone_touch_body', phone, cat('body'), 0),
    ('tv_pad_clean', tv, cat('body'), 0),
    ('tv_keys_body', tv, cat('body'), 0),
    ('tv_pad_shape', tv, cat('body'), sub('body', 'Shape')),
    ('tv_pad_body_sliders', tv, cat('body'), sub('body', 'Shape')),
    ('retroid_pad_body_sliders', retroid, cat('body'), sub('body', 'Shape')),
    ('tv_pad_height_short', tv, cat('body'), sub('body', 'Shape')),
    ('tv_pad_height_normal', tv, cat('body'), sub('body', 'Shape')),
    ('tv_pad_height_tall', tv, cat('body'), sub('body', 'Shape')),
    ('retroid_pad_height_short', retroid, cat('body'), sub('body', 'Shape')),
    ('retroid_pad_height_tall', retroid, cat('body'), sub('body', 'Shape')),
    ('tv_pad_skin_grid', tv, cat('body'), sub('body', 'Skin')),
    ('tv_pad_top_grid', tv, cat('clothes'), 0),
    ('tv_pad_top_colours', tv, cat('clothes'), 0),
    ('tv_pad_picker', tv, cat('clothes'), 0),
    ('tv_pad_eyes', tv, cat('face'), sub('face', 'Eyes')),
    ('tv_ps_hair', tv, cat('hair'), 0),
    ('tv_pad_mood_grid', tv, cat('face'), sub('face', 'Mood')),
    ('tv_pad_pose_grid', tv, cat('moves'), 1),
    ('tv_pad_moves', tv, cat('moves'), 0),
    ('tv_pad_help', tv, cat('hair'), 0),
    ('tv_pad_menu', tv, 0, 0),
    ('tv_pad_keyboard', tv, 0, 0),
    ('tv_pad_neck', tv, cat('jewels'), 1),
    ('tv_pad_ride_shape', tv, rcat('deck'), 0),
    ('tv_pad_ride_stickers', tv, rcat('extras'), 1),
    ('tv_pad_ride_colours', tv, rcat('colours'), 0),
    ('retroid_pad_body', retroid, cat('body'), 0),
    ('retroid_pad_top_grid', retroid, cat('clothes'), 0),
    ('retroid_pad_picker', retroid, cat('clothes'), 0),
    ('retroid_ps_skin_grid', retroid, cat('body'), sub('body', 'Skin')),
    ('retroid_pad_eyes', retroid, cat('face'), sub('face', 'Eyes')),
    ('retroid_touch_eyes', retroid, cat('face'), sub('face', 'Eyes')),
    ('retroid_pad_ride_graphic', retroid, rcat('graphic'), 0),
    ('phone_touch_top', phone, cat('clothes'), 0),
    ('phone_touch_top_grid', phone, cat('clothes'), 0),
    ('tv_pad_saves', tv, 0, 0),
    ('tv_pad_locker', tv, 0, 0),
    ('retroid_pad_saves', retroid, 0, 0),
    ('retroid_pad_locker', retroid, 0, 0),
    ('phone_touch_saves', phone, 0, 0),
    ('tv_pad_moves_grid', tv, cat('moves'), 0),
    ('retroid_pad_moves', retroid, cat('moves'), 0),
    ('retroid_pad_moves_grid', retroid, cat('moves'), 0),
    ('retroid_pad_pose_grid', retroid, cat('moves'), 1),
    ('retroid_pad_mood_grid', retroid, cat('face'), sub('face', 'Mood')),
    ('retroid_pad_keyboard', retroid, 0, 0),
    ('phone_touch_keyboard', phone, 0, 0),
    ('retroid_pad_ride_shape', retroid, rcat('deck'), 0),
    ('retroid_pad_ride_stickers', retroid, rcat('extras'), 1),
    ('retroid_pad_ride_colours', retroid, rcat('colours'), 0),
    ('tv_pad_weapon_start', tv, wcat('start'), 0),
    ('tv_pad_weapon_colours', tv, wcat('colours'), 0),
    ('tv_pad_weapon_menu', tv, wcat('parts'), 0),
    ('retroid_pad_weapon_start', retroid, wcat('start'), 0),
    ('retroid_pad_weapon_type', retroid, wcat('parts'), 0),
    ('retroid_pad_weapon_colours', retroid, wcat('colours'), 0),
    ('tv_pad_gear', tv, cat('gear'), 0),
    ('tv_pad_gear_moving', tv, cat('gear'), 0),
    ('tv_pad_gear_grid', tv, cat('gear'), 0),
    ('retroid_pad_gear', retroid, cat('gear'), 0),
  ];
  // (Every TV picture can also be taken at 1920×1080: 'tv1080_…'.)
  final names = {for (final s in shots) s.$1};
  for (final (name, screen, c, p) in [
    ...pages,
    ...touch,
    ...shots,
    for (final (name, screen, c, p) in shots)
      if (screen == tv && !names.contains(name.replaceFirst('tv_', 'tv1080_')))
        (name.replaceFirst('tv_', 'tv1080_'), tv1080, c, p),
  ]) {
    if (only.isNotEmpty &&
        !only
            .split(',')
            .any(
              (o) =>
                  o == name ||
                  (o == 'page_' && name.startsWith(o)) ||
                  (o == 'touch' && name.startsWith('touch_')) ||
                  (o == 'shots' &&
                      !name.startsWith('page_') &&
                      !name.startsWith('touch_')),
            )) {
      continue;
    }
    testWidgets(name, (tester) async {
      tester.view.physicalSize = screen.$1;
      tester.view.devicePixelRatio = screen.$2;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('creator_shot');
      final services = (await tester.runAsync(() async {
        await _fonts();
        return ShellServices.create(appConfig, root: dir);
      }))!;
      final ride = name.contains('ride');
      final weapon = name.contains('weapon');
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
                library: CharacterLibrary(services.storage)..loaded = true,
                startCategory: c,
                startSub: p,
                startSubject: ride
                    ? SubjectKind.rides
                    : weapon
                    ? SubjectKind.weapons
                    : SubjectKind.character,
                rideLibrary: RideLibrary(services.storage)..loaded = true,
                rideController: rideCtl,
                // (A saved one, so the Start page shows My weapons.)
                weaponLibrary: WeaponLibrary(services.storage)
                  ..loaded = true
                  ..items.add(
                    const WeaponDesign('longSword', 'sunforge', 'Dawnbreaker'),
                  ),
              ),
            ),
          ),
        ),
      );
      final CreatorInput input = ride
          ? tester.state<RideHomeState>(find.byType(RideHome))
          : weapon
          ? tester.state<WeaponHomeState>(find.byType(WeaponHome))
          : tester.state<CreatorHomeState>(find.byType(CreatorHome));
      Future<void> wait(int n) async {
        for (var i = 0; i < n; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      final ps = name.contains('_ps_');
      if (name.contains('_pad_') || ps) {
        input.padKindOverride = ps ? PadKind.playstation : PadKind.xbox;
        input.setInputMode(InputMode.pad);
      } else if (name.contains('_keys_')) {
        input.setInputMode(InputMode.keys);
      } else {
        input.setInputMode(InputMode.touch);
      }
      // Let the models and pictures be built (off the UI thread).
      await wait(500);
      final steps =
          _steps[name] ??
          _steps[name.replaceFirst(RegExp(r'^tv(1080|4k)_'), 'tv_')];
      for (final step in steps ?? const <String>[]) {
        switch (step) {
          case 'menu':
            input.handlePad(PadButton.start);
          case 'rename':
            (input as dynamic).rename();
          case 'arm':
            // A sword in the right hand, a shield on the left arm.
            final ctl = (input as CreatorHomeState).ctl;
            ctl.set(
              ctl.design
                  .withWeapon(
                    WeaponCarry.rightHand,
                    const WeaponDesign('longSword', 'sunforge', 'Dawnbreaker'),
                  )
                  .withWeapon(
                    WeaponCarry.leftForearm,
                    const WeaponDesign('kiteShield', 'royal'),
                  ),
            );
            await wait(200);
          case 'move':
            // (The sword cut, caught mid-swing.)
            stagePlay.tryMove('swordCut');
          case 'saves' || 'locker':
            // A few saves with their pictures, then the screen.
            final home = input as CreatorHomeState;
            final lib = CharacterLibrary(services.storage)..loaded = true;
            await tester.runAsync(() async {
              final locker = services.locker;
              if (step == 'locker' && !locker.ready) await locker.connect();
              for (final n in [
                'Juno',
                'Captain Marmalade',
                'Rex',
                'Mina the Brave',
                'Old Tom',
                'Pixel',
                'DJ Low Battery',
              ]) {
                final d = home.ctl.design.copyWith(name: n);
                final thumb = await home.picture(256);
                await lib.save(d, thumb: thumb);
                if (step == 'locker') {
                  await locker.save(
                    type: AssetType.preset,
                    name: n,
                    bytes: characterBytes(d),
                    extension: 'json',
                    tags: const ['character', 'character creator'],
                    thumbnail: thumb,
                    extra: const {'kind': CharacterDesign.kind},
                  );
                }
              }
            });
            if (step == 'saves') {
              unawaited(
                showSaves(
                  // ignore: use_build_context_synchronously
                  home.context,
                  characters: lib,
                  rides: RideLibrary(services.storage)..loaded = true,
                  pad: home.inputMode == InputMode.pad ? home.padKind : null,
                ),
              );
            } else {
              unawaited(
                pickCreation(
                  // ignore: use_build_context_synchronously
                  home.context,
                  services.locker,
                  pad: home.inputMode == InputMode.pad ? home.padKind : null,
                ),
              );
            }
            await wait(40);
          case 'paint':
            // The Paint page, opened from its row; the pad's hints on.
            final ctl = (input as CreatorHomeState).ctl;
            // (A top that takes prints, wearing its own painting.)
            final top = partsFor(
              ctl.design,
              PartSlot.top,
            ).whereType<TopPart>().firstWhere((t) => t.prints != null);
            ctl.load(
              withPrintArt(
                repair(ctl.design.copyWith(top: top.id)),
                back: false,
              ),
            );
            await wait(30);
            final row = find.byKey(const Key('paintChest'));
            await tester.ensureVisible(row);
            await wait(10);
            await tester.tap(row);
            await wait(60);
            if (name.contains('_pad_')) {
              tester.state<PaintPageState>(find.byType(PaintPage))
                ..mode = InputMode.pad
                // ignore: invalid_use_of_protected_member
                ..setState(() {});
            }
          case 'paintTools':
            unawaited(
              tester.state<PaintPageState>(find.byType(PaintPage)).openTools(),
            );
          case 'brush':
            tester.state<PaintPageState>(find.byType(PaintPage)).e.tool =
                PaintTool.brush;
          case 'page1' || 'page2' || 'page3':
            tester
                .state<ToolsMenuState>(find.byType(ToolsMenu))
                .goPage(int.parse(step.substring(4)));
          case 'help':
            input.helpOpen = true;
            // ignore: invalid_use_of_protected_member
            input.setState(() {});
          default:
            input.handlePad(PadButton.values.byName(step));
        }
        // (Grids picture each choice: give them time.)
        await wait(step == 'south' ? 300 : 30);
      }
      await wait(120);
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
