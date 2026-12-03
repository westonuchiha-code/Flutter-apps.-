// The row cursor, console style: it never leaves the list, stays put
// after any change, and each page (and each grid) remembers where it was.
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/row_panel.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show cursorAt, goToRow, pumpCreator;

int _cat(String id) => categories.indexWhere((c) => c.id == id);
int _sub(String cat, String label) =>
    categories[_cat(cat)].subs.indexWhere((s) => s.label == label);

void main() {
  testWidgets('on entering a page the cursor is on its first row', (
    tester,
  ) async {
    await pumpCreator(tester, cat: _cat('body'));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    for (var i = 0; i < categories.length; i++) {
      final rows = home.nav.rows();
      final first = rows.indexWhere((r) => r.selectable);
      expect(cursorAt(home).$1, first, reason: home.category.label);
      home.handlePad(PadButton.r2);
      await tester.pump();
    }
  });

  testWidgets('the cursor stops at the ends of the list', (tester) async {
    await pumpCreator(tester, cat: _cat('body'), sub: _sub('body', 'Shape'));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final rows = home.nav.rows();
    for (var i = 0; i < rows.length + 3; i++) {
      home.handlePad(PadButton.down);
      await tester.pump();
    }
    final last = rows.lastIndexWhere((r) => r.selectable);
    expect(cursorAt(home).$1, last);
    for (var i = 0; i < rows.length + 3; i++) {
      home.handlePad(PadButton.up);
      await tester.pump();
    }
    expect(cursorAt(home).$1, rows.indexWhere((r) => r.selectable));
    expect(home.cat, _cat('body'), reason: 'the cursor never left the panel');
  });

  testWidgets('the skin tone answers the controller, and right at the end '
      'of the swatches stays on the row', (tester) async {
    await pumpCreator(tester, cat: _cat('body'), sub: _sub('body', 'Skin'));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    expect(cursorAt(home).$2, 'skin');
    final natural = (home.nav.rows().first as ColourRow).cells.length;
    final seen = <int?>{};
    for (var i = 0; i < natural + 2; i++) {
      home.handlePad(PadButton.right);
      await tester.pump();
      seen.add(home.ctl.design.colors[ColorChannel.skin]);
      expect(cursorAt(home).$2, 'skin');
    }
    // (Every tone came round, and it wrapped back to the start.)
    expect(seen.length, natural);
    home.handlePad(PadButton.left);
    await tester.pump();
    expect(cursorAt(home).$2, 'skin');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the cursor stays put after every kind of change', (
    tester,
  ) async {
    // (Pages with each kind of row: choices, colours, numbers, switches,
    // buttons.)
    final pages = [
      ('body', 'Type'),
      ('body', 'Shape'),
      ('face', 'Eyes'),
      ('hair', 'Colour'),
      ('clothes', 'Top'),
    ];
    for (final (cat, sub) in pages) {
      await pumpCreator(tester, cat: _cat(cat), sub: _sub(cat, sub));
      final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
      final ids = [
        for (final r in home.nav.rows())
          if (r.selectable && r is! ActionRow) rowKey(r),
      ];
      for (final id in ids) {
        // (Changing a part can change the rows after it: a top with other
        // colours.)
        if (!home.nav.rows().any((r) => rowKey(r) == id)) continue;
        await goToRow(tester, home, id);
        final at = cursorAt(home);
        final why = '$cat › $sub › $id';
        // Left and right.
        for (final b in [PadButton.right, PadButton.right, PadButton.left]) {
          home.handlePad(b);
          await tester.pump();
          expect(cursorAt(home).$2, at.$2, reason: '$why: ${b.name}');
        }
        final row = home.nav.rows()[at.$1];
        // A grid: a cell picked.
        if (row is ChoiceRow && row.opensGrid || row is ColourRow) {
          home.handlePad(PadButton.south);
          await tester.pump();
          expect(home.nav.layer, isA<GridLayer>(), reason: why);
          home.handlePad(PadButton.right);
          home.handlePad(PadButton.south);
          await tester.pump();
          if (home.nav.layer is PickerLayer) {
            // (The custom colour: the mixer, then "Use this colour".)
            home.handlePad(PadButton.right);
            for (var i = 0; i < 3; i++) {
              home.handlePad(PadButton.down);
            }
            home.handlePad(PadButton.south);
            await tester.pump();
          }
          if (home.nav.layer != null) home.handlePad(PadButton.east);
          await tester.pump();
          expect(home.nav.layer, isNull, reason: why);
          expect(cursorAt(home).$2, at.$2, reason: '$why: picked in the grid');
        }
      }
      // A button (a reset) leaves it where it was too.
      final reset = home.nav.rows().whereType<ActionRow>().firstOrNull;
      if (reset != null) {
        await goToRow(tester, home, rowKey(reset));
        final at = cursorAt(home);
        home.handlePad(PadButton.south);
        await tester.pump();
        expect(cursorAt(home), at, reason: '$cat › $sub › reset');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the colour mixer is driven with the d-pad', (tester) async {
    await pumpCreator(
      tester,
      cat: _cat('clothes'),
      sub: _sub('clothes', 'Top'),
    );
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final row = home.nav.rows().whereType<ColourRow>().first;
    await goToRow(tester, home, rowKey(row));
    final ch = row.id.replaceFirst('colour:', '');
    home.handlePad(PadButton.south);
    await tester.pump();
    // (The custom cell comes first.)
    for (var i = 0; i < 40; i++) {
      home.handlePad(PadButton.up);
      home.handlePad(PadButton.left);
    }
    home.handlePad(PadButton.south);
    await tester.pump();
    final l = home.nav.layer;
    expect(l, isA<PickerLayer>());
    final mixer = l! as PickerLayer;
    final hue = mixer.h;
    home.handlePad(PadButton.right);
    home.handlePad(PadButton.right);
    expect(mixer.h, isNot(hue));
    home.handlePad(PadButton.down);
    home.handlePad(PadButton.left);
    home.handlePad(PadButton.down);
    home.handlePad(PadButton.right);
    await tester.pump();
    // The model shows it before it is used.
    expect(home.ctl.preview?.colorsIn(ColorScope.top)[ch], mixer.color);
    home.handlePad(PadButton.down);
    home.handlePad(PadButton.south);
    await tester.pump();
    expect(home.nav.layer, isNull);
    expect(home.ctl.design.colorsIn(ColorScope.top)[ch], mixer.color);
    expect(cursorAt(home).$2, rowKey(row));
    // B in the mixer goes back to the swatches, B again to the list.
    home.handlePad(PadButton.south);
    for (var i = 0; i < 40; i++) {
      home.handlePad(PadButton.up);
      home.handlePad(PadButton.left);
    }
    home.handlePad(PadButton.south);
    home.handlePad(PadButton.right);
    await tester.pump();
    home.handlePad(PadButton.east);
    await tester.pump();
    expect(home.nav.layer, isA<GridLayer>());
    home.handlePad(PadButton.east);
    await tester.pump();
    expect(home.nav.layer, isNull);
    expect(home.ctl.preview, isNull);
    expect(home.ctl.design.colorsIn(ColorScope.top)[ch], mixer.color);
    expect(tester.takeException(), isNull);
  });

  testWidgets('coming back to a page restores its cursor; a grid opens on '
      'the chosen cell', (tester) async {
    await pumpCreator(tester, cat: _cat('face'), sub: _sub('face', 'Eyes'));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    for (var i = 0; i < 4; i++) {
      home.handlePad(PadButton.down);
    }
    await tester.pump();
    final eyes = cursorAt(home);
    expect(eyes.$1, greaterThan(0));
    // Another page, another category, and back.
    home.handlePad(PadButton.r1);
    await tester.pump();
    home.handlePad(PadButton.down);
    await tester.pump();
    final brows = cursorAt(home);
    home.handlePad(PadButton.r2);
    await tester.pump();
    home.handlePad(PadButton.l2);
    await tester.pump();
    expect(home.sub.label, 'Brows');
    expect(cursorAt(home), brows);
    home.handlePad(PadButton.l1);
    await tester.pump();
    expect(home.sub.label, 'Eyes');
    expect(cursorAt(home), eyes);
    // A grid opens on the chosen cell, even after browsing and B.
    await goToRow(tester, home, 'Eye shape');
    home.handlePad(PadButton.south);
    await tester.pump();
    final start = (home.nav.layer! as GridLayer).at;
    home.handlePad(PadButton.right);
    home.handlePad(PadButton.right);
    await tester.pump();
    final left = (home.nav.layer! as GridLayer).at;
    expect(left, start + 2);
    home.handlePad(PadButton.east);
    await tester.pump();
    home.handlePad(PadButton.r1);
    home.handlePad(PadButton.l1);
    await tester.pump();
    expect(cursorAt(home).$2, 'Eye shape');
    home.handlePad(PadButton.south);
    await tester.pump();
    expect(left, isNot(start));
    expect((home.nav.layer! as GridLayer).at, start);
    // B on the list harms nothing.
    home.handlePad(PadButton.east);
    final before = home.ctl.design.toJson().toString();
    home.handlePad(PadButton.east);
    home.handlePad(PadButton.east);
    await tester.pump();
    expect(home.ctl.design.toJson().toString(), before);
    expect(home.sub.label, 'Eyes');
    expect(tester.takeException(), isNull);
  });

  testWidgets('LB and RB jump three lines in a long grid', (tester) async {
    await pumpCreator(tester, cat: _cat('hair'));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final before = home.ctl.design.toJson().toString();
    home.handlePad(PadButton.south);
    await tester.pump();
    final grid = home.nav.layer! as GridLayer;
    final n = PanelNav.cellCount(home.nav.rowOf(home.nav.rows(), grid)!);
    expect(n, greaterThan(grid.cols * 6));
    final start = grid.at;
    final page = home.sub.label;
    home.handlePad(PadButton.r1);
    await tester.pump();
    expect(grid.at, (start + grid.cols * 3).clamp(0, n - 1));
    expect(home.sub.label, page, reason: 'the page stays put');
    for (var i = 0; i < n; i++) {
      home.handlePad(PadButton.r1);
    }
    await tester.pump();
    expect(grid.at, n - 1);
    for (var i = 0; i < n; i++) {
      home.handlePad(PadButton.l1);
    }
    await tester.pump();
    expect(grid.at, 0);
    expect(home.legendItems.any((it) => it.label == 'Jump'), isTrue);
    home.handlePad(PadButton.east);
    await tester.pump();
    expect(home.nav.layer, isNull);
    expect(home.ctl.design.toJson().toString(), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finger taps a row\'s arrows, its value and the tabs', (
    tester,
  ) async {
    await pumpCreator(
      tester,
      cat: _cat('body'),
      sub: _sub('body', 'Skin'),
      size: const Size(451, 393),
    );
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final skin = home.ctl.design.colors[ColorChannel.skin];
    await tester.tap(find.byKey(const ValueKey('next:skin')));
    await tester.pump();
    expect(home.ctl.design.colors[ColorChannel.skin], isNot(skin));
    await tester.tap(find.byKey(const ValueKey('value:skin')));
    await tester.pump();
    expect(home.nav.layer, isA<GridLayer>());
    await tester.tap(find.byKey(const Key('gridBack')));
    await tester.pump();
    expect(home.nav.layer, isNull);
    await tester.tap(find.text('SHAPE'));
    await tester.pump();
    expect(home.sub.label, 'Shape');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Start menu closes with B, Start and Resume, and the '
      'page works again where it was', (tester) async {
    // (The owner got stuck in the menu with a controller.)
    await pumpCreator(
      tester,
      cat: _cat('clothes'),
      sub: _sub('clothes', 'Top'),
    );
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    home.setInputMode(InputMode.pad);
    await tester.pump();
    Future<void> press(PadButton b) async {
      home.handlePad(b);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
    }

    await press(PadButton.down);
    await press(PadButton.down);
    final where = cursorAt(home);
    for (final how in ['B', 'Start', 'Resume', 'mashed, then B']) {
      await press(PadButton.start);
      expect(find.text('MENU'), findsOneWidget, reason: how);
      expect(padScopes, isNotEmpty, reason: how);
      switch (how) {
        case 'B':
          await press(PadButton.east);
        case 'Start':
          await press(PadButton.start);
        case 'Resume':
          // (The cursor starts on Resume, the first item.)
          expect(find.text('Resume'), findsOneWidget);
          await press(PadButton.south);
        default:
          for (final b in [
            ...List.filled(20, PadButton.down),
            PadButton.left,
            PadButton.right,
            PadButton.l1,
            PadButton.r2,
            PadButton.select,
            ...List.filled(20, PadButton.up),
          ]) {
            await press(b);
          }
          expect(find.text('MENU'), findsOneWidget, reason: how);
          await press(PadButton.east);
      }
      expect(find.text('MENU'), findsNothing, reason: '$how closes it');
      expect(padScopes, isEmpty, reason: '$how hands the pad back');
      expect(home.sub.label, 'Top', reason: how);
      expect(cursorAt(home), where, reason: '$how: the cursor is where it was');
      // The page answers the d-pad and the bumpers again.
      await press(PadButton.down);
      expect(cursorAt(home).$1, isNot(where.$1), reason: how);
      await press(PadButton.up);
      expect(cursorAt(home), where, reason: how);
      await press(PadButton.r1);
      expect(home.sub.label, 'Jacket', reason: how);
      await press(PadButton.l1);
      expect(home.sub.label, 'Top', reason: how);
      expect(cursorAt(home), where, reason: how);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the left stick zooms and turns the camera and never moves '
      'the cursor; the d-pad does', (tester) async {
    await pumpCreator(tester, cat: _cat('body'), sub: _sub('body', 'Shape'));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final where = cursorAt(home);
    final design = home.ctl.design.toJson().toString();
    addTearDown(() => AndroidPadAxes.value = PadAxes.zero);
    // (Android's left stick, as MainActivity sends it: x, y down positive.)
    AndroidPadAxes.value = AndroidPadAxes.read([0, 0, 0, 0, 0.0, -1.0]);
    expect(AndroidPadAxes.value.ly, 1, reason: 'pushed up');
    await tester.pump(const Duration(milliseconds: 16));
    expect(home.orbitCam.zoomRate, greaterThan(0), reason: 'up zooms in');
    AndroidPadAxes.value = AndroidPadAxes.read([0, 0, 0, 0, 0.0, 1.0]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(home.orbitCam.zoomRate, lessThan(0), reason: 'down zooms out');
    AndroidPadAxes.value = AndroidPadAxes.read([0, 0, 0, 0, 1.0, 0.0]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(home.orbitCam.spin, isNot(0), reason: 'left/right turns');
    expect(home.orbitCam.zoomRate, 0);
    // A little off centre is the dead zone.
    AndroidPadAxes.value = AndroidPadAxes.read([0, 0, 0, 0, 0.1, -0.1]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(home.orbitCam.zoomRate, 0);
    expect(home.orbitCam.spin, 0);
    AndroidPadAxes.value = PadAxes.zero;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(cursorAt(home), where, reason: 'the stick never moves the cursor');
    expect(home.ctl.design.toJson().toString(), design);
    home.handlePad(PadButton.down);
    await tester.pump();
    expect(cursorAt(home), isNot(where), reason: 'the d-pad does');
    expect(tester.takeException(), isNull);
  });
}
