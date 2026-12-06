import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_kit/facet.dart' show FacetLook;
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/look_setting.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/row_panel.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_creator/src/text_entry.dart';
import 'package:character_creator/src/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

/// The creator on a screen of [size], on category [cat]'s page [sub].
Future<void> pumpCreator(
  WidgetTester tester, {
  int cat = 0,
  int sub = 0,
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('creator_test');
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
          startSub: sub,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

/// Where the cursor is: its row's index and id.
(int, String) cursorAt(CreatorHomeState home) {
  final rows = home.nav.rows();
  final i = home.nav.cursorIn(rows);
  return (i, i < 0 ? '' : rowKey(rows[i]));
}

/// Puts the cursor on the row called [id] with the d-pad.
Future<void> goToRow(WidgetTester tester, CreatorInput home, String id) async {
  final nav = home.panelNav;
  (int, String) at() {
    final rows = nav.rows();
    final i = nav.cursorIn(rows);
    return (i, i < 0 ? '' : rowKey(rows[i]));
  }

  for (var i = 0; i < 80 && at().$2 != id; i++) {
    final want = nav.rows().indexWhere((r) => rowKey(r) == id);
    expect(want, isNonNegative, reason: 'no row $id');
    home.handlePad(at().$1 < want ? PadButton.down : PadButton.up);
    await tester.pump();
  }
  expect(at().$2, id);
}

/// Things to tap that a finger would miss (under 48 dp either way).
List<String> tooSmallToTap(WidgetTester tester) {
  final small = <String>[];
  for (final e in find.byType(InkWell).evaluate()) {
    if ((e.widget as InkWell).onTap == null) continue;
    // (A Material button answers to more than its ink: measure it.)
    var s = e.size!;
    e.visitAncestorElements((a) {
      if (a.widget is IconButton || a.widget is ButtonStyleButton) {
        s = a.size!;
        return false;
      }
      return a.widget is! Scrollable;
    });
    if (s.width < fingerSize || s.height < fingerSize) {
      small.add('$s ${(e.widget as InkWell).child}');
    }
  }
  return small;
}

/// A few frames (the preview never stops moving, so nothing settles).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  for (final (ci, c) in categories.indexed) {
    for (final (si, s) in c.subs.indexed) {
      testWidgets('${c.label} › ${s.label} builds', (tester) async {
        await pumpCreator(tester, cat: ci, sub: si);
        expect(tester.takeException(), isNull);
        expect(find.text(s.label.toUpperCase()), findsWidgets);
      });
    }
  }

  for (final (name, size) in [
    ('Retroid', const Size(451, 393)),
    ('phone', const Size(390, 844)),
  ]) {
    testWidgets('lays out on a $name screen', (tester) async {
      await pumpCreator(tester, cat: 2, size: size);
      expect(tester.takeException(), isNull);
      expect(find.text('EYES'), findsWidgets);
    });
  }

  testWidgets('bumpers and keys switch categories; undo works', (tester) async {
    await pumpCreator(tester, cat: 1);
    expect(find.text('TYPE'), findsOneWidget);
    // C and Z: the categories (the triggers); E and Q: the pages.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    expect(find.text('EYES'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.pump();
    expect(find.text('TYPE'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.text('SHAPE'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
    await tester.pump();
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final before = home.ctl.design.toJson().toString();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(home.ctl.canUndo, isTrue);
    home.ctl.undo();
    await tester.pump();
    expect(home.ctl.design.toJson().toString(), before);
  });

  testWidgets('a controller previews an option, then wears it', (tester) async {
    await pumpCreator(tester, cat: 5);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final top = home.ctl.design.top;
    // A opens the grid of looks; the cursor there shows each on the model.
    home.handlePad(PadButton.south);
    await tester.pump();
    expect(home.nav.layer, isNotNull);
    home.handlePad(PadButton.right);
    await tester.pump();
    expect(home.ctl.preview, isNotNull);
    expect(home.ctl.design.top, top);
    home.handlePad(PadButton.south);
    await tester.pump();
    expect(home.nav.layer, isNull);
    expect(home.ctl.preview, isNull);
    expect(home.ctl.design.top, isNot(top));
    // B in a grid puts the model back as it was.
    final now = home.ctl.design.toJson().toString();
    home.handlePad(PadButton.south);
    home.handlePad(PadButton.right);
    await tester.pump();
    home.handlePad(PadButton.east);
    await tester.pump();
    expect(home.nav.layer, isNull);
    expect(home.ctl.preview, isNull);
    expect(home.ctl.design.toJson().toString(), now);
    // (Round the end of the bar and back to the start.)
    for (var i = 5; i < categories.length; i++) {
      home.handlePad(PadButton.r2);
      await tester.pump();
    }
    expect(find.text('ORIGINS'), findsOneWidget);
  });

  testWidgets('a controller edits on Windows (each press also sent as a '
      'game-button key)', (tester) async {
    await pumpCreator(tester, cat: 1, size: const Size(1920, 1080));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    Future<void> press(PadButton b, LogicalKeyboardKey windowsKey) async {
      home.handlePad(b);
      await tester.pump();
      // (What Windows sends on top: VK_GAMEPAD_* as gameButton8 and up;
      // the d-pad is gameButton16-19.)
      await tester.sendKeyDownEvent(windowsKey);
      await tester.sendKeyUpEvent(windowsKey);
      await tester.pump();
    }

    for (final cat in [1, 2, 5]) {
      home.goCategory(cat);
      await tester.pump();
      final before = home.ctl.design.toJson().toString();
      await press(PadButton.down, const LogicalKeyboardKey(0x00200000311));
      await press(PadButton.down, const LogicalKeyboardKey(0x00200000311));
      await press(PadButton.right, const LogicalKeyboardKey(0x00200000313));
      await press(PadButton.south, LogicalKeyboardKey.gameButton8);
      expect(home.inputMode, InputMode.pad);
      expect(home.ctl.design.toJson().toString(), isNot(before));
      home.handlePad(PadButton.east);
      await tester.pump();
    }
  });

  testWidgets('the legend shows the pad\'s symbols and hides for fingers', (
    tester,
  ) async {
    await pumpCreator(tester, cat: 3);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    home.setInputMode(InputMode.keys);
    await tester.pump();
    expect(find.byType(KeyGlyph), findsWidgets);
    expect(find.byType(PadGlyph), findsNothing);
    home.handlePad(PadButton.down);
    await tester.pump();
    expect(home.inputMode, InputMode.pad);
    expect(find.byType(PadGlyph), findsWidgets);
    expect(find.byType(KeyGlyph), findsNothing);
    // A finger on the screen: no hints at all.
    final g = await tester.startGesture(const Offset(300, 400));
    await g.up();
    await tester.pump();
    expect(home.inputMode, InputMode.touch);
    expect(find.byType(PadGlyph), findsNothing);
    expect(find.byType(KeyGlyph), findsNothing);
    // A key brings the key hints back.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    expect(home.inputMode, InputMode.keys);
    expect(find.byType(KeyGlyph), findsWidgets);
  });

  testWidgets(
    'RB steps pages, Select switches the look, H is the help; camera mode steers',
    (tester) async {
      await pumpCreator(tester, cat: 2);
      final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
      final second = categories[2].subs[1].label.toUpperCase();
      home.handlePad(PadButton.r1);
      await tester.pump();
      expect(home.sub, categories[2].subs[1]);
      expect(find.text(second), findsWidgets);
      expect(home.look, FacetLook.ps1);
      home.handlePad(PadButton.select);
      await tester.pump();
      expect(home.look, FacetLook.r360);
      // (Remembered for the next run.)
      final settings = Shell.of(tester.element(find.byType(CreatorHome)))
          .settings;
      expect(savedLook(settings), FacetLook.r360);
      // Every look in order, then round from Clean to PS1.
      for (final want in FacetLook.values.skip(2)) {
        home.handlePad(PadButton.select);
        await tester.pump();
        expect(home.look, want);
      }
      expect(savedLook(settings), FacetLook.clean);
      home.handlePad(PadButton.select);
      await tester.pump();
      expect(home.look, FacetLook.ps1);
      expect(savedLook(settings), FacetLook.ps1);
      // Older saves ('ps1', 'clean') still load.
      settings.set(lookSetting, 'clean');
      expect(savedLook(settings), FacetLook.clean);
      settings.set(lookSetting, 'ps1');
      expect(savedLook(settings), FacetLook.ps1);
      // The setting's choices are the looks, in order.
      expect(lookSetting.choices, {
        for (final l in FacetLook.values) l.name: l.label,
      });
      expect(home.helpOpen, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
      await tester.pump();
      expect(home.helpOpen, isTrue);
      expect(find.byType(PadHelp), findsOneWidget);
      // (Any button closes it, and does nothing else.)
      home.handlePad(PadButton.r1);
      await tester.pump();
      expect(home.helpOpen, isFalse);
      expect(home.sub, categories[2].subs[1]);
      // Camera mode: the d-pad turns the model, it doesn't move the cursor.
      home.handlePad(PadButton.north);
      await tester.pump();
      expect(home.camMode, isTrue);
      final yaw = home.cam.yaw;
      final row = home.nav.current;
      home.handlePad(PadButton.left);
      home.handlePad(PadButton.down);
      await tester.pump(const Duration(milliseconds: 400));
      expect(home.cam.yaw, isNot(yaw));
      expect(home.nav.current?.id, row?.id);
      home.handlePad(PadButton.east);
      await tester.pump();
      expect(home.camMode, isFalse);
      // In camera mode a held trigger zooms until it is let go.
      home.handlePad(PadButton.north);
      home.handlePad(PadButton.r2);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(home.cam.zoomRate, greaterThan(0));
      expect(home.category, categories[2], reason: 'no category step');
      home.onPadRelease(PadButton.r2);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(home.cam.zoomRate, 0);
      home.handlePad(PadButton.east);
      // R3 steps the shots; L3 goes back to the page's own.
      home.handlePad(PadButton.r3);
      home.handlePad(PadButton.r3);
      await tester.pump();
      expect(home.cam.shot, Framing.full);
      home.handlePad(PadButton.r3);
      await tester.pump();
      expect(home.cam.shot, Framing.face);
      home.handlePad(PadButton.l3);
      await tester.pump();
      expect(home.cam.shot, home.sub.framing);
      expect(tester.takeException(), isNull);
    },
  );

  test('Android stick and trigger values become camera axes', () {
    final a = AndroidPadAxes.read([1.0, 1.0, 0.0, 1.0]);
    expect(a.rx, 1);
    expect(a.ry, -1, reason: 'Android gives down as positive');
    expect(a.lt, 0);
    expect(a.rt, 1);
    expect(AndroidPadAxes.read([0.05, -0.05, 0.02, 0.0]).idle, isTrue);
    expect(AndroidPadAxes.read(null).idle, isTrue);
  });

  for (final kind in PadKind.values) {
    testWidgets('every button has a ${kind.name} symbol', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            children: [for (final b in PadButton.values) PadGlyph(b, kind)],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(PadGlyph), findsNWidgets(PadButton.values.length));
    });
  }

  for (final (name, size) in [
    ('Retroid', const Size(450, 390)),
    ('phone', const Size(390, 844)),
    ('phone on its side', const Size(844, 390)),
  ]) {
    testWidgets('every page is finger sized on a $name', (tester) async {
      for (final (ci, c) in categories.indexed) {
        await pumpCreator(tester, cat: ci, size: size);
        final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
        for (var si = 0; si < c.subs.length; si++) {
          home.goSub(si);
          await tester.pump(const Duration(milliseconds: 50));
          expect(
            tooSmallToTap(tester),
            isEmpty,
            reason: '${c.label} › ${c.subs[si].label}',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('LT and RT walk through every category and back round', (
    tester,
  ) async {
    await pumpCreator(tester);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final seen = <String>[];
    for (var i = 0; i < categories.length; i++) {
      seen.add(home.category.id);
      home.handlePad(PadButton.r2);
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(seen, [for (final c in categories) c.id]);
    expect(home.cat, 0);
    home.handlePad(PadButton.l2);
    await tester.pump(const Duration(milliseconds: 200));
    expect(home.category.id, categories.last.id);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LB and RB walk through every page and back round', (
    tester,
  ) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    await pumpCreator(tester, cat: face);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final subs = categories[face].subs;
    final seen = <String>[];
    for (var i = 0; i < subs.length; i++) {
      seen.add(home.sub.label);
      home.handlePad(PadButton.r1);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(seen, [for (final s in subs) s.label]);
    expect(home.sub, subs.first);
    home.handlePad(PadButton.l1);
    await tester.pump(const Duration(milliseconds: 50));
    expect(home.sub, subs.last);
    // (One page only: LB and RB stay put.)
    home.goCategory(0);
    await tester.pump();
    home.handlePad(PadButton.r1);
    await tester.pump();
    expect(home.cat, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chosen page is scrolled into view on a Retroid', (
    tester,
  ) async {
    final face = categories.indexWhere((c) => c.id == 'face');
    await pumpCreator(tester, cat: face, size: const Size(450, 390));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    // (The options panel is the left 11/20 of the Retroid's screen.)
    const panel = Rect.fromLTRB(0, 0, 450 * 11 / 20, 390);
    for (var i = 0; i < categories[face].subs.length; i++) {
      home.handlePad(PadButton.r1);
      for (var k = 0; k < 8; k++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final label = home.sub.label.toUpperCase();
      final r = tester.getRect(find.text(label).first);
      expect(r.left, greaterThanOrEqualTo(panel.left), reason: label);
      expect(r.right, lessThanOrEqualTo(panel.right), reason: label);
    }
  });

  testWidgets('a controller names the character on the on-screen keyboard', (
    tester,
  ) async {
    await pumpCreator(tester);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    home.handlePad(PadButton.down);
    await tester.pump();
    final old = home.ctl.design.name;
    home.rename();
    await settle(tester);
    final keys = tester.state<PadKeyboardState>(find.byType(PadKeyboard));
    expect(keys.text, old);
    for (var i = 0; i < old.length; i++) {
      home.handlePad(PadButton.west);
    }
    await tester.pump();
    expect(keys.text, '');
    // The cursor starts on DONE (A keeps the name); the d-pad walks the
    // keys, up to the letters and left to Q.
    for (final b in [..._n(PadButton.up, 3), ..._n(PadButton.left, 12)]) {
      home.handlePad(b);
      await tester.pump();
    }
    home.handlePad(PadButton.south);
    await tester.pump();
    home.handlePad(PadButton.right);
    await tester.pump();
    home.handlePad(PadButton.south);
    await tester.pump();
    home.handlePad(PadButton.north);
    home.handlePad(PadButton.down);
    await tester.pump();
    home.handlePad(PadButton.south);
    await tester.pump();
    expect(keys.text, 'Qw S');
    home.handlePad(PadButton.start);
    await settle(tester);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, 'Qw S');
    // East cancels: the name stays.
    home.rename();
    await settle(tester);
    home.handlePad(PadButton.south);
    home.handlePad(PadButton.east);
    await settle(tester);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, 'Qw S');
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(450, 390), const Size(1920, 1080)]) {
    testWidgets('the on-screen keyboard fits ${size.width.round()} wide', (
      tester,
    ) async {
      await pumpCreator(tester, size: size);
      final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
      home.handlePad(PadButton.down);
      home.rename();
      await settle(tester);
      expect(tester.takeException(), isNull);
      final r = tester.getRect(find.byType(Dialog));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(size.width));
      expect(r.bottom, lessThanOrEqualTo(size.height));
    });
  }
}

List<PadButton> _n(PadButton b, int n) => List.filled(n, b);
