// Fingers only, on a phone (portrait and on its side) and the Retroid
// Pocket (~451×393 dp): on every page of the character and the ride each
// row's arrows and value take a tap, grids open and a tile in them takes
// a tap, the camera turns with a drag, and the Start menu's dialogs are
// all tappable. Nothing needs a controller.
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/rides/ride_tabs.dart';
import 'package:character_creator/src/row_panel.dart';
import 'package:character_creator/src/saves.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/stage.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_creator/src/widgets.dart';
import 'package:character_kit/facet.dart' show WeaponKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:character_creator/src/weapons/weapon_tabs.dart';
import 'package:ride_kit/ride_kit.dart';

const _screens = [
  ('phone', Size(390, 844)),
  ('phone on its side', Size(844, 390)),
  ('Retroid', Size(451, 393)),
];

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  int cat = 0,
  SubjectKind subject = SubjectKind.character,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('creator_touch');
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
          startCategory: cat,
          startSubject: subject,
          rideLibrary: RideLibrary(services.storage)..loaded = true,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _frames(WidgetTester tester, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// The keys of the rows' [kind] ('prev', 'next', 'value') on the page.
List<ValueKey<String>> _keys(String kind) => [
  for (final e
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('$kind:'),
          )
          .evaluate())
    e.widget.key! as ValueKey<String>,
];

/// Brings [f] on screen and checks a finger at its middle lands on it,
/// and that it is big enough for one.
Future<void> _reachable(WidgetTester tester, Finder f, String what) async {
  await tester.ensureVisible(f);
  // (The panel's own scroll to the cursor's row: pointers wait for it.)
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 200));
  expect(f.hitTestable(), findsOneWidget, reason: '$what: a tap lands on it');
  final s = tester.getSize(f);
  expect(
    s.width >= fingerSize - 0.5 && s.height >= fingerSize - 0.5,
    isTrue,
    reason: '$what is $s: too small for a finger',
  );
}

/// No "Can't wear that" (an edit the creator refused): every step a
/// finger takes is one the character can be built with.
void _noRefusal(String what) {
  for (final e in find.byType(SnackBar).evaluate()) {
    final t = (e.widget as SnackBar).content;
    if (t is Text && (t.data ?? '').startsWith("Can't")) {
      fail('$what: ${t.data}');
    }
  }
}

final _gridTiles = find.byWidgetPredicate(
  (w) =>
      const {'_ChoiceTile', '_SwatchTile'}.contains(w.runtimeType.toString()),
);

void main() {
  for (final (name, size) in _screens) {
    for (final subject in SubjectKind.values) {
      testWidgets('every ${subject.name} row takes a finger on a $name', (
        tester,
      ) async {
        await _pump(tester, size, subject: subject);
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
        input.setInputMode(InputMode.touch);
        final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
        Object design() => switch (subject) {
          SubjectKind.rides => home.rides.ctl.design.toJson().toString(),
          SubjectKind.weapons => home.weapons.ctl.design.toJson().toString(),
          SubjectKind.character => home.ctl.design.toJson().toString(),
        };
        final pages = switch (subject) {
          SubjectKind.rides => [
            for (final (ci, c) in rideCategories(skateboardType).indexed)
              for (var pi = 0; pi < c.pages.length; pi++)
                (ci, pi, '${c.label} › ${c.pages[pi].label}'),
          ],
          SubjectKind.weapons => [
            for (final (ci, c) in weaponCategoriesFor(WeaponKind.sword).indexed)
              for (var pi = 0; pi < c.pages.length; pi++)
                (ci, pi, '${c.label} › ${c.pages[pi].label}'),
          ],
          SubjectKind.character => [
            for (final (ci, c) in categories.indexed)
              for (var si = 0; si < c.subs.length; si++)
                (ci, si, '${c.label} › ${c.subs[si].label}'),
          ],
        };
        var grids = 0, arrows = 0;
        for (final (ci, pi, label) in pages) {
          if (subject == SubjectKind.rides) {
            (input as RideHomeState).goCategory(ci, pageIndex: pi);
          } else if (subject == SubjectKind.weapons) {
            (input as WeaponHomeState).goCategory(ci, pageIndex: pi);
          } else {
            home.goCategory(ci, subIndex: pi);
          }
          await _frames(tester);
          expect(tester.takeException(), isNull, reason: label);
          for (final k in _keys('next')) {
            final id = k.value.substring(5);
            final next = find.byKey(k);
            if (next.evaluate().isEmpty) continue; // (the page changed)
            await _reachable(tester, next, '$label: $id ▶');
            final before = design();
            await tester.tap(next);
            await _frames(tester, 2);
            _noRefusal('$label: $id ▶');
            // (Some rows step the camera or a view, not the design.)
            if (design() != before) arrows++;
            final prev = find.byKey(ValueKey('prev:$id'));
            if (prev.evaluate().isEmpty) {
              // (The step changed which rows the page has.)
              debugPrint('$label: $id is gone after ▶');
              continue;
            }
            await _reachable(tester, prev, '$label: $id ◀');
            await tester.tap(prev);
            await _frames(tester, 2);
            expect(tester.takeException(), isNull, reason: '$label: $id');
            _noRefusal('$label: $id');
          }
          for (final k in _keys('value')) {
            final id = k.value.substring(6);
            final value = find.byKey(k);
            if (value.evaluate().isEmpty) continue;
            await _reachable(tester, value, '$label: $id value');
            await tester.tap(value);
            await _frames(tester, 6);
            expect(tester.takeException(), isNull, reason: '$label: $id');
            _noRefusal('$label: $id');
            final nav = input.panelNav;
            if (nav.layer is GridLayer) {
              grids++;
              final tiles = _gridTiles.hitTestable();
              expect(tiles, findsWidgets, reason: '$label: $id grid');
              final tile = tiles.at(tiles.evaluate().length > 1 ? 1 : 0);
              final s = tester.getSize(tile);
              expect(
                s.shortestSide,
                greaterThanOrEqualTo(fingerSize - 0.5),
                reason: '$label: $id grid tile $s',
              );
              await tester.tap(tile);
              await _frames(tester, 6);
              _noRefusal('$label: $id grid tile');
              if (nav.layer != null) {
                final back = find.byKey(const Key('gridBack'));
                await _reachable(tester, back, '$label: $id grid back');
                await tester.tap(back);
                await _frames(tester, 6);
              }
              expect(nav.layer, isNull, reason: '$label: $id grid closes');
            } else if (nav.layer != null) {
              // (A picker of its own: closed by its back.)
              nav.closeLayers();
              await _frames(tester);
            }
            // (A page or dialog the value opened.)
            final route = ModalRoute.of(
              tester.element(find.byType(CreatorHome)),
            );
            if (!(route?.isCurrent ?? true)) {
              Navigator.of(tester.element(find.byType(CreatorHome))).pop();
              await _frames(tester, 10);
            }
            expect(tester.takeException(), isNull, reason: '$label: $id');
            _noRefusal('$label: $id');
          }
        }
        // (The weapon's pages have a row each.)
        expect(
          arrows,
          subject == SubjectKind.weapons
              ? greaterThanOrEqualTo(pages.length)
              : greaterThan(pages.length),
          reason: 'arrows changed it',
        );
        expect(grids, greaterThan(0));
      }, timeout: const Timeout(Duration(minutes: 8)));
    }

    testWidgets('a finger turns the camera and taps the menu on a $name', (
      tester,
    ) async {
      await _pump(tester, size);
      final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
      home.setInputMode(InputMode.touch);
      await _frames(tester);
      final cam = home.orbitCam as StageCam;
      final yaw = cam.yaw;
      final stage = find.byType(CharacterStage);
      await tester.dragFrom(tester.getCenter(stage), const Offset(120, 0));
      await _frames(tester, 10);
      expect(cam.yaw, isNot(yaw), reason: 'a drag turns the camera');
      expect(tester.takeException(), isNull);

      // The menu button, then each dialog's buttons by finger.
      final menu = find.byKey(const Key('menuButton'));
      await _reachable(tester, menu, 'Menu');
      await tester.tap(menu);
      await _frames(tester, 10);
      expect(find.text('MENU'), findsOneWidget);
      // Each page of the menu: its rows are finger sized.
      for (final page in ['CHARACTER', 'SAVE', 'VIEW', 'MORE']) {
        // (The page names scroll where they don't all fit.)
        await tester.ensureVisible(find.text(page));
        await _frames(tester, 2);
        await tester.tap(find.text(page));
        await _frames(tester, 5);
        final rows = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && '${w.key}'.contains('menu:'),
        );
        expect(rows, findsWidgets);
        for (final e in rows.evaluate()) {
          expect(
            e.size!.height,
            greaterThanOrEqualTo(fingerSize),
            reason: 'menu rows',
          );
        }
      }
      // A setting changes on the spot, and the menu stays.
      final backdrop = home.backdrop;
      await tester.ensureVisible(find.text('VIEW'));
      await tester.tap(find.text('VIEW'));
      await _frames(tester, 5);
      await tester.tap(find.text('Backdrop'));
      await _frames(tester, 5);
      expect(home.backdrop, backdrop.step(1));
      expect(find.text('MENU'), findsOneWidget);
      await tester.ensureVisible(find.text('SAVE'));
      await tester.tap(find.text('SAVE'));
      await _frames(tester, 5);
      await tester.tap(find.text('My saves'));
      await _frames(tester, 10);
      expect(find.byType(SavesDialog), findsOneWidget);
      await _reachable(
        tester,
        find.byKey(const Key('pickClose')),
        'saves: Close',
      );
      for (final t in ['pickTab1', 'pickTab2', 'pickTab0']) {
        await _reachable(tester, find.byKey(ValueKey(t)), 'saves: $t');
        await tester.tap(find.byKey(ValueKey(t)));
        await _frames(tester, 5);
      }
      await tester.tap(find.byKey(const Key('pickClose')));
      await _frames(tester, 10);
      expect(find.byType(SavesDialog), findsNothing);
      expect(padScopes, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
