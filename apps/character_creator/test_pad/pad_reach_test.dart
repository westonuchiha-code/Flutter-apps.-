// Every page works with a controller alone (the owner plays on a TV with
// a controller only): for each page of the character and the ride, on a
// TV and on the Retroid,
// - up and down reach every row (and stop at the ends);
// - left and right change a row's value, the character with it, and the
//   cursor stays on the row;
// - A opens the row's grid, every cell can be reached, A on a cell picks
//   it, and B closes a grid leaving the design as it was;
// - A on a button does its thing, and B gets back from whatever it opened;
// - the Start menu: LB and RB flip its pages, the d-pad reaches every row
//   of every page (each one whole on the screen, a 4K TV included), left
//   and right change its settings on the spot;
// - nothing throws.
// (Slow: run by chaos.yml, not with the other tests:
//   flutter test test_pad)
import 'dart:convert';
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/moves_picker.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/rides/ride_tabs.dart';
import 'package:character_creator/src/row_panel.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_creator/src/weapons/weapon_controller.dart';
import 'package:character_creator/src/weapons/weapon_tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:ride_kit/ride_kit.dart';

Future<CreatorHomeState> _pump(
  WidgetTester tester, {
  required int cat,
  required int sub,
  required Size size,
  SubjectKind subject = SubjectKind.character,
  List<WeaponDesign> weapons = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('reach_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final services = (await tester.runAsync(
    () => ShellServices.create(appConfig, root: dir),
  ))!;
  final factory = ModelFactory(inline: true);
  await tester.pumpWidget(
    ShellApp(
      services: services,
      home: (_) => CreatorApp(
        factory: factory,
        thumbs: ThumbCache(factory, enabled: false),
        home: CreatorHome(
          sfx: Sfx(enabled: false),
          library: CharacterLibrary(services.storage)..loaded = true,
          rideLibrary: RideLibrary(services.storage)..loaded = true,
          weaponLibrary: WeaponLibrary(services.storage)
            ..loaded = true
            ..items.addAll(weapons),
          startCategory: cat,
          startSub: sub,
          startSubject: subject,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return tester.state<CreatorHomeState>(find.byType(CreatorHome));
}

/// What a row shows as its value.
String _value(PageRow r) => switch (r) {
  ChoiceRow() => '${r.value} ${r.position}',
  ColourRow() => '${r.value}',
  NumberRow() => r.text,
  SwitchRow() => '${r.value}',
  ActionRow() => '${r.value}',
  _ => '',
};

/// Drives one page with the controller and checks it.
class _Driver {
  _Driver(this.tester, this.input, this.state, this.where);
  final WidgetTester tester;
  final CreatorInput input;

  /// Everything a row can change: the design and what is only shown.
  final String Function() state;
  final String where;

  PanelNav get nav => input.panelNav;
  List<PageRow> get rows => nav.rows();

  (int, String) get cursor {
    final r = rows;
    final i = nav.cursorIn(r);
    return (i, i < 0 ? '' : rowKey(r[i]));
  }

  PageRow? get row {
    final r = rows;
    final i = nav.cursorIn(r);
    return i < 0 ? null : r[i];
  }

  Future<void> press(PadButton b, [int frames = 1]) async {
    input.handlePad(b);
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Backs out of anything on top (a grid, a dialog, a page).
  Future<void> backOut() async {
    for (var i = 0; i < 6; i++) {
      if (!input.mounted) return;
      final open =
          nav.layer != null ||
          padScopes.isNotEmpty ||
          Navigator.of(input.context).canPop();
      if (!open) return;
      await press(PadButton.east, 6);
    }
  }

  /// Up and down reach every row, and stop at the ends.
  Future<void> reach() async {
    final all = [
      for (final r in rows)
        if (r.selectable) rowKey(r),
    ];
    if (all.isEmpty) return;
    for (var i = 0; i < all.length + 2; i++) {
      await press(PadButton.up);
    }
    expect(cursor.$2, all.first, reason: '$where: up stops at the top');
    final seen = <String>[cursor.$2];
    for (var i = 0; i < all.length + 2; i++) {
      await press(PadButton.down);
      if (cursor.$2 != seen.last) seen.add(cursor.$2);
    }
    expect(seen, all, reason: '$where: down reaches every row in order');
    for (var i = 0; i < all.length + 2; i++) {
      await press(PadButton.up);
    }
  }

  /// Every row in turn: left/right, its grid, its button.
  Future<void> everyRow() async {
    final done = <String>{};
    for (var guard = 0; guard < 200; guard++) {
      final r = row;
      if (r == null) break;
      final key = cursor.$2;
      if (done.add(key)) await _check(r);
      await backOut();
      final was = cursor;
      await press(PadButton.down);
      if (cursor == was) break;
    }
  }

  Future<void> _check(PageRow r) async {
    final key = cursor.$2;
    final why = '$where › $key';
    if (r.steps) {
      final before = '${state()} ${_value(r)}';
      await press(PadButton.right, 2);
      var now = row;
      if ('${state()} ${now == null ? '' : _value(now)}' == before) {
        // (A number at its top end: left moves it.)
        await press(PadButton.left, 2);
        now = row;
      }
      expect(
        '${state()} ${now == null ? '' : _value(now)}',
        isNot(before),
        reason: '$why: left/right change it',
      );
      // (Unless the row went with the change: a page of prints in place
      // of "change into a top that takes them".)
      if (rows.any((r) => rowKey(r) == key)) {
        expect(cursor.$2, key, reason: '$why: the cursor stays on the row');
      } else {
        return;
      }
    }
    final opens =
        (r is ChoiceRow && r.opensGrid && r.choices.isNotEmpty) ||
        r is ColourRow;
    if (opens) await _grid(key, why);
    if (r is ActionRow && r.enabled) {
      // (A dialog or a page it opens is backed out of.)
      await press(PadButton.south, 8);
      await backOut();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(nav.layer, isNull, reason: why);
    }
    expect(tester.takeException(), isNull, reason: why);
  }

  Future<void> _grid(String key, String why) async {
    // B closes it, and the design is as it was.
    final before = state();
    await press(PadButton.south, 2);
    expect(nav.layer, isA<GridLayer>(), reason: '$why: A opens the grid');
    await press(PadButton.right);
    await press(PadButton.east, 2);
    expect(nav.layer, isNull, reason: '$why: B closes the grid');
    expect(state(), before, reason: '$why: B leaves the design as it was');
    expect(cursor.$2, key, reason: '$why: the cursor stays on the row');
    // Every cell is reached (right goes through them in order).
    await press(PadButton.south, 2);
    final grid = nav.layer! as GridLayer;
    final n = PanelNav.cellCount(nav.rowOf(rows, grid)!);
    for (var i = 0; i < n + 1; i++) {
      await press(PadButton.left, 0);
      await press(PadButton.up, 0);
    }
    await tester.pump();
    expect(grid.at, 0, reason: '$why: up and left reach the first cell');
    final seen = {grid.at};
    for (var i = 0; i < n + 1; i++) {
      await press(PadButton.right, 0);
      seen.add(grid.at);
    }
    await tester.pump();
    expect(seen.length, n, reason: '$why: right reaches every cell');
    // Up goes a line up.
    if (n > grid.cols) {
      final at = grid.at;
      await press(PadButton.up);
      expect(grid.at, at - grid.cols, reason: '$why: up goes a line up');
      await press(PadButton.down);
      expect(grid.at, at, reason: '$why: down goes a line down');
    }
    await press(PadButton.east, 2);
    // A on a cell picks it: the first, the middle and the last.
    for (final cell in {0, n ~/ 2, n - 1}) {
      final r = rows.where((r) => rowKey(r) == key).firstOrNull;
      if (r == null) break;
      final was = '${state()} ${_value(r)}';
      await press(PadButton.south, 2);
      if (nav.layer is! GridLayer) break;
      nav.setCell(cell);
      await tester.pump();
      await press(PadButton.south, 3);
      final l = nav.layer;
      if (l is PickerLayer) {
        // The custom colour: the mixer, driven with the d-pad.
        final hue = l.h;
        await press(PadButton.right);
        await press(PadButton.right);
        expect(l.h, isNot(hue), reason: '$why: the mixer turns the hue');
        // (More colour and a little darker: a white or black start
        // changes too.)
        await press(PadButton.down);
        await press(PadButton.right);
        await press(PadButton.right);
        await press(PadButton.down);
        await press(PadButton.left);
        await press(PadButton.down);
        await press(PadButton.south, 2);
        expect(nav.layer, isNull, reason: '$why: "Use this colour" closes');
      }
      final many = r is ChoiceRow && r.kind == ChoiceKind.many;
      if (many) {
        expect(nav.layer, isA<GridLayer>(), reason: '$why: stays open');
        await press(PadButton.east, 2);
      }
      expect(nav.layer, isNull, reason: '$why: A on cell $cell picks it');
      final after = rows.where((r) => rowKey(r) == key).firstOrNull;
      final picked = r is ChoiceRow && r.choices[cell].selected;
      if (!picked && !(r is ColourRow && r.cells.length <= 1)) {
        expect(
          '${state()} ${after == null ? '' : _value(after)}',
          isNot(was),
          reason: '$why: A on cell $cell changes it',
        );
      }
      await backOut();
      if (after != null) {
        expect(cursor.$2, key, reason: '$why: the cursor stays on the row');
      }
      expect(tester.takeException(), isNull, reason: '$why: cell $cell');
    }
  }
}

void main() {
  tearDown(() {
    stagePlay
      ..move = StagePlay.rest
      ..pose = null
      ..posing = false;
  });

  for (final (screen, size) in [
    ('TV', const Size(1280, 720)),
    ('Retroid', const Size(451, 393)),
  ]) {
    for (final (ci, c) in categories.indexed) {
      for (final (si, s) in c.subs.indexed) {
        testWidgets('$screen: the pad drives ${c.label} › ${s.label}', (
          tester,
        ) async {
          final home = await _pump(tester, cat: ci, sub: si, size: size);
          final d = _Driver(
            tester,
            home,
            () => [
              jsonEncode(home.ctl.design.toJson()),
              home.ctl.mood,
              home.ctl.moodStrength,
              home.ctl.expression,
              stagePlay.move,
              stagePlay.pose,
            ].join('|'),
            '$screen ${c.label} › ${s.label}',
          );
          home.handlePad(PadButton.down);
          await tester.pump();
          if (c.id == 'body' && s.label == 'Shape') {
            // (Every body slider is a row here, so the walk reaches it.)
            final keys = {for (final r in d.rows) r.id};
            for (final id in BodyTweaks.ids) {
              expect(keys, contains('tweak.$id'), reason: '$screen $id');
            }
          }
          await d.reach();
          await d.everyRow();
          await d.backOut();
          expect(home.cat, ci, reason: 'the page never left');
          expect(tester.takeException(), isNull);
        });
      }
    }

    final rideCats = rideCategories(skateboardType);
    for (final (ci, c) in rideCats.indexed) {
      for (final (pi, p) in c.pages.indexed) {
        testWidgets('$screen: the pad drives ride ${c.label} › ${p.label}', (
          tester,
        ) async {
          await _pump(
            tester,
            cat: ci,
            sub: pi,
            size: size,
            subject: SubjectKind.rides,
          );
          final ride = tester.state<RideHomeState>(find.byType(RideHome));
          // (The stickers page starts with two on, to have rows to move.)
          if (c.pages[pi].label == 'Stickers') {
            final t = skateboardType.stickers;
            ride.ctl.set(
              ride.ctl.design.copyWith(
                decals: [
                  ItemDecal(
                    part: skateboardType.surfaces.last.id,
                    art: t[0].$1,
                  ),
                  ItemDecal(
                    part: skateboardType.surfaces.last.id,
                    art: t[1].$1,
                  ),
                ],
              ),
            );
            ride.ctl.selectDecal(0);
            await tester.pump();
          }
          final d = _Driver(
            tester,
            ride,
            () => '${jsonEncode(ride.ctl.design.toJson())}|${ride.ctl.decal}',
            '$screen ride ${c.label} › ${p.label}',
          );
          ride.handlePad(PadButton.down);
          await tester.pump();
          await d.reach();
          await d.everyRow();
          await d.backOut();
          expect(ride.category.id, c.id, reason: 'the page never left');
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final (kind, shown) in const [
      (WeaponKind.sword, WeaponDesign('glassPaddle', '', 'Club')),
      (WeaponKind.shield, WeaponDesign('gunShield', '', 'Bang')),
    ]) {
      for (final (ci, c) in weaponCategoriesFor(kind).indexed) {
        for (final (pi, p) in c.pages.indexed) {
          testWidgets('$screen: the pad drives ${kind.name} ${c.label} › '
              '${p.label}', (tester) async {
            // (A saved weapon, so the Start page has its My weapons row.)
            await _pump(
              tester,
              cat: ci,
              sub: pi,
              size: size,
              subject: SubjectKind.weapons,
              weapons: const [WeaponDesign('kiteShield', 'moss', 'Old guard')],
            );
            final w = tester.state<WeaponHomeState>(find.byType(WeaponHome));
            w.ctl.load(shown);
            w.goCategory(ci, pageIndex: pi);
            await tester.pump();
            final d = _Driver(
              tester,
              w,
              () => jsonEncode(w.ctl.design.toJson()),
              '$screen ${kind.name} ${c.label} › ${p.label}',
            );
            w.handlePad(PadButton.down);
            await tester.pump();
            await d.reach();
            await d.everyRow();
            await d.backOut();
            expect(w.category.id, c.id, reason: 'the page never left');
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    for (final subject in SubjectKind.values) {
      testWidgets('$screen: the pad drives every page of the Start menu '
          '(${subject.name})', (tester) async {
        await _pump(tester, cat: 1, sub: 0, size: size, subject: subject);
        final CreatorInput input = switch (subject) {
          SubjectKind.rides => tester.state<RideHomeState>(
            find.byType(RideHome),
          ),
          SubjectKind.weapons => tester.state<WeaponHomeState>(
            find.byType(WeaponHome),
          ),
          SubjectKind.character => tester.state<CreatorHomeState>(
            find.byType(CreatorHome),
          ),
        };
        input.setInputMode(InputMode.pad);
        await _menuPages(tester, input, size, subject: subject);
      });
    }

    testWidgets('$screen: the Start menu closes with B, Start and Resume', (
      tester,
    ) async {
      final clothes = categories.indexWhere((c) => c.id == 'clothes');
      final home = await _pump(tester, cat: clothes, sub: 0, size: size);
      home.setInputMode(InputMode.pad);
      await _menuEachWay(tester, home, '$screen character', () {
        return home.sub.label;
      });
    });

    testWidgets('$screen: the ride\'s Start menu closes with B, Start and '
        'Resume', (tester) async {
      await _pump(
        tester,
        cat: 1,
        sub: 0,
        size: size,
        subject: SubjectKind.rides,
      );
      final ride = tester.state<RideHomeState>(find.byType(RideHome));
      ride.setInputMode(InputMode.pad);
      await _menuEachWay(
        tester,
        ride,
        '$screen ride',
        () => ride.panelNav.page,
      );
    });
  }
}

/// The Start menu's pages with the pad alone: every row of every page is
/// reached (and is whole on the screen), LB and RB flip the pages round,
/// left and right change each setting and put it back.
Future<void> _menuPages(
  WidgetTester tester,
  CreatorInput input,
  Size screen, {
  required SubjectKind subject,
}) async {
  final what = switch (subject) {
    SubjectKind.character => 'character',
    SubjectKind.rides => 'ride',
    SubjectKind.weapons => 'weapon',
  };
  Future<void> press(PadButton b) async {
    input.handlePad(b);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  /// The texts of the row with the cursor: its name, then its value.
  List<String> row() {
    final c = FocusManager.instance.primaryFocus?.context;
    final out = <String>[];
    void look(Element e) {
      if (e.widget case final Text t) out.add(t.data ?? '');
      e.visitChildren(look);
    }

    (c as Element?)?.visitChildren(look);
    return out;
  }

  void onScreen(String what) {
    final box =
        FocusManager.instance.primaryFocus!.context!.findRenderObject()!
            as RenderBox;
    final r = box.localToGlobal(Offset.zero) & box.size;
    final view = Offset.zero & screen;
    expect(
      r.left >= 0 &&
          r.top >= 0 &&
          r.right <= view.right + 0.5 &&
          r.bottom <= view.bottom + 0.5,
      isTrue,
      reason: '$what is at $r: not whole on the $screen screen',
    );
  }

  // (Something to undo, and then to redo, so both rows are there.)
  await press(PadButton.west);
  await press(PadButton.west);
  await press(PadButton.start);
  expect(find.text('MENU'), findsOneWidget);
  await press(PadButton.down);
  expect(row().first, 'Undo');
  await press(PadButton.south);
  expect(find.text('MENU'), findsNothing, reason: 'Undo closes the menu');

  await press(PadButton.start);
  expect(row().first, 'Resume', reason: 'the cursor starts on Resume');
  // Down from the first row to the last, over every page.
  final seen = <String>[];
  for (var i = 0; i < 40; i++) {
    final name = row().first;
    if (seen.isNotEmpty && seen.last == name) break;
    seen.add(name);
    onScreen(name);
    await press(PadButton.down);
  }
  final want = [
    'Resume', 'Undo', 'Redo', 'Name: ', 'Randomise everything', //
    if (subject != SubjectKind.character) 'Character Creator',
    if (subject != SubjectKind.rides) 'Ride Creator',
    if (subject != SubjectKind.weapons) 'Weapon Creator',
    'Save $what',
    'My saves', 'Load from Asset Locker',
    if (subject != SubjectKind.weapons) 'Export 3D model',
    'Export picture', 'Look', 'Backdrop', 'Camera', 'Text size',
    if (subject == SubjectKind.character) 'Moves and poses',
    'Controls', 'Settings', 'About',
  ];
  expect(seen.length, want.length, reason: 'the rows: $seen');
  for (final (i, w) in want.indexed) {
    expect(seen[i], startsWith(w), reason: 'row $i of $seen');
  }
  // And back up to the first.
  for (var i = 0; i < 40; i++) {
    await press(PadButton.up);
  }
  expect(row().first, 'Resume', reason: 'up reaches the top again');

  // RB flips the pages round; LB the other way.
  final firsts = <String>[];
  for (var i = 0; i < 4; i++) {
    await press(PadButton.r1);
    firsts.add(row().first);
  }
  expect(firsts[0], startsWith('Save'));
  expect(firsts[1], 'Look');
  expect(firsts[2], 'Controls');
  expect(firsts[3], 'Resume', reason: 'RB wraps round');
  await press(PadButton.l1);
  expect(row().first, 'Controls', reason: 'LB wraps round');
  await press(PadButton.l1);
  expect(row().first, 'Look');

  // The settings: right changes each, left puts it back, A changes it
  // too; the menu stays open throughout.
  for (final name in ['Look', 'Backdrop', 'Camera', 'Text size']) {
    expect(row().first, name);
    final was = row().last;
    await press(PadButton.right);
    expect(row().first, name, reason: 'the cursor stays on $name');
    expect(row().last, isNot(was), reason: '$name: right changes it');
    onScreen('$name, changed');
    await press(PadButton.left);
    expect(row().last, was, reason: '$name: left puts it back');
    await press(PadButton.south);
    expect(row().last, isNot(was), reason: '$name: A changes it');
    await press(PadButton.left);
    expect(row().last, was, reason: name);
    expect(find.text('MENU'), findsOneWidget, reason: name);
    await press(PadButton.down);
  }
  await press(PadButton.east);
  expect(find.text('MENU'), findsNothing, reason: 'B closes it');
  expect(padScopes, isEmpty);
  expect(tester.takeException(), isNull);
}

/// Opens the Start menu and closes it each way (B, Start, Resume, and B
/// after mashing everything in it): every time the pad comes back to the
/// page, with the cursor where it was, and up/down and the bumpers work.
Future<void> _menuEachWay(
  WidgetTester tester,
  CreatorInput input,
  String where,
  String Function() page,
) async {
  Future<void> press(PadButton b) async {
    input.handlePad(b);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  (int, String) cursor() {
    final rows = input.panelNav.rows();
    final i = input.panelNav.cursorIn(rows);
    return (i, i < 0 ? '' : rowKey(rows[i]));
  }

  await press(PadButton.down);
  final at = cursor();
  final onPage = page();
  expect(at.$1, isNonNegative, reason: '$where: a row to stand on');
  for (final how in ['B', 'Start', 'Resume', 'mashed, then B']) {
    await press(PadButton.start);
    expect(find.text('MENU'), findsOneWidget, reason: '$where $how');
    switch (how) {
      case 'B':
        await press(PadButton.east);
      case 'Start':
        await press(PadButton.start);
      case 'Resume':
        expect(find.text('Resume'), findsOneWidget);
        await press(PadButton.south);
      default:
        for (final b in [
          for (var i = 0; i < 20; i++) PadButton.down,
          PadButton.left,
          PadButton.right,
          PadButton.l1,
          PadButton.r1,
          PadButton.l2,
          PadButton.r2,
          PadButton.select,
          PadButton.north,
          PadButton.west,
          for (var i = 0; i < 20; i++) PadButton.up,
        ]) {
          await press(b);
        }
        expect(find.text('MENU'), findsOneWidget, reason: '$where $how');
        await press(PadButton.east);
    }
    expect(find.text('MENU'), findsNothing, reason: '$where: $how closes it');
    expect(padScopes, isEmpty, reason: '$where: $how hands the pad back');
    expect(page(), onPage, reason: '$where $how');
    expect(cursor(), at, reason: '$where: $how, the cursor where it was');
    await press(PadButton.r1);
    expect(page(), isNot(onPage), reason: '$where: $how, RB turns the page');
    await press(PadButton.l1);
    expect(page(), onPage, reason: '$where $how');
    expect(cursor(), at, reason: '$where $how');
    // (Up, or down if the cursor is on the first row.)
    final rows = input.panelNav.rows();
    final first = rows.indexWhere((r) => r.selectable);
    final last = rows.lastIndexWhere((r) => r.selectable);
    if (first != last) {
      final up = at.$1 != first;
      await press(up ? PadButton.up : PadButton.down);
      expect(cursor(), isNot(at), reason: '$where: $how, the d-pad moves');
      await press(up ? PadButton.down : PadButton.up);
      expect(cursor(), at, reason: '$where $how');
    }
  }
  expect(tester.takeException(), isNull);
}
