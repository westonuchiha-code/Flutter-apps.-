import 'dart:convert';
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/paint/paint_deck.dart';
import 'package:character_creator/src/paint/paint_editor.dart';
import 'package:character_creator/src/paint/paint_page.dart';
import 'package:character_creator/src/paint/paint_print.dart';
import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/controller.dart';
import 'package:character_kit/facet.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/widgets.dart' show AdjustNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;
import 'package:ride_kit/ride_kit.dart';

void main() {
  group('the paint editor', () {
    test('pencil, line, fill, eraser and the eyedropper; undo and redo', () {
      final e = PaintEditor(40, 128)..setColor(0xFFFF0000);
      e
        ..strokeStart(2, 2)
        ..strokeMove(10, 2)
        ..strokeEnd();
      expect(e.pixels[2 * 40 + 6], 0xFFFF0000);
      e
        ..tool = PaintTool.line
        ..setColor(0xFF00FF00)
        ..strokeStart(0, 10)
        ..strokeMove(39, 10)
        ..strokeEnd();
      expect(e.pixels[10 * 40 + 20], 0xFF00FF00);
      e
        ..tool = PaintTool.fill
        ..setColor(0xFF0000FF)
        ..strokeStart(20, 60);
      expect(e.pixels[100 * 40 + 5], 0xFF0000FF);
      expect(e.pixels[5 * 40 + 5], 0, reason: 'the line holds the fill back');
      e
        ..tool = PaintTool.eraser
        ..strokeStart(20, 60)
        ..strokeEnd();
      expect(e.pixels[60 * 40 + 20], 0);
      e
        ..tool = PaintTool.picker
        ..strokeStart(6, 2);
      expect(e.color, 0xFFFF0000);
      e.undo();
      expect(e.pixels[60 * 40 + 20], 0xFF0000FF);
      e
        ..undo()
        ..undo()
        ..undo();
      expect(e.pixels.every((p) => p == 0), isTrue);
      expect(e.canUndo, isFalse);
      e.redo();
      expect(e.pixels[2 * 40 + 6], 0xFFFF0000);
    });

    test('every brush-art tool paints, and is one undo step', () {
      for (final t in PaintTool.values) {
        if (t.art == null || t == PaintTool.echo) continue;
        final e = PaintEditor(40, 128)
          ..tool = t
          ..strokeStart(12, 40)
          ..strokeMove(20, 60)
          ..strokeMove(28, 80)
          ..strokeEnd();
        expect(e.pixels.any((p) => p != 0), isTrue, reason: t.label);
        e.undo();
        expect(e.pixels.every((p) => p == 0), isTrue, reason: t.label);
      }
    });

    test('the controller: the cursor paints while A is held', () {
      final e = PaintEditor(40, 128)
        ..cx = 5
        ..cy = 5;
      e.strokeStart(e.cx, e.cy);
      e
        ..moveCursor(1, 0)
        ..moveCursor(1, 0)
        ..strokeEnd()
        ..moveCursor(1, 0);
      expect(e.pixels[5 * 40 + 7], e.color);
      expect(e.pixels[5 * 40 + 8], 0);
      e.bumpSize(1);
      expect(e.size, 2);
    });

    test('a painting goes to a Pixel Forge sprite and back', () {
      final e = PaintEditor(40, 128)
        ..strokeStart(3, 3)
        ..strokeEnd();
      final bytes = utf8.encode(jsonEncode(e.toArt().toSprite().toJson()));
      final back = artFromBytes(bytes, 'json')!;
      expect(back.width, 40);
      expect(back.pixels, e.pixels);
      // (Any picture fits the page, its shape kept.)
      final png = px.spriteToPng(
        px.Sprite.blank(64, 64)..cel(0, 0)[0] = 0xFFFFFFFF,
      );
      final pic = artFromBytes(png, 'png')!.resized(40, 128);
      expect(pic.pixels[44 * 40], 0xFFFFFFFF);
      expect(artFromBytes(utf8.encode('nope'), 'png'), isNull);
    });
  });

  testWidgets('the deck: paint with a controller, see it, use it, save it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1240, 1080);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('paint_test');
    final services = (await tester.runAsync(
      () => ShellServices.create(appConfig, root: dir),
    ))!;
    final ctl = RideController();
    final shown = <px.PaintedArt>[];
    final start = withDeckArt(ctl.design);
    px.PaintedArt? result;
    await tester.pumpWidget(
      ShellApp(
        services: services,
        home: (_) => Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<px.PaintedArt>(
                MaterialPageRoute(
                  builder: (_) => PaintPage(
                    title: 'Paint your deck',
                    template: deckPaintTemplate(start),
                    preview: const SizedBox(),
                    onChanged: shown.add,
                    saveName: 'Test deck',
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final st = tester.state<PaintPageState>(find.byType(PaintPage));
    // The d-pad (the left stick) moves the cursor; A paints while held.
    final (x, y) = (st.e.cx, st.e.cy);
    st.onPad(PadButton.south);
    st.onPad(PadButton.right);
    st.onPad(PadButton.right);
    st.onPadRelease(PadButton.south);
    // (The page lies on its side here: right is towards the nose.)
    expect(st.e.pixels[(y - 2) * 40 + x], st.e.color);
    st.onPad(PadButton.r2);
    expect(st.e.size, 2);
    st.onPad(PadButton.west);
    expect(st.e.pixels[(y - 2) * 40 + x], 0);
    st.onPad(PadButton.select);
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown, isNotEmpty, reason: 'the model is told as it is painted');
    expect(tester.takeException(), isNull);
    // A finger paints too.
    await tester.drag(
      find.byKey(const Key('paintCanvas')),
      const Offset(30, 0),
    );
    await tester.pump(const Duration(milliseconds: 200));
    // Y: the tools.
    st.onPad(PadButton.north);
    await tester.pumpAndSettle();
    // A menu of pages: the tools first, the cursor on the one in hand.
    final menu = tester.state<ToolsMenuState>(find.byType(ToolsMenu));
    String? focused() {
      final c = FocusManager.instance.primaryFocus?.context;
      if (c == null) return null;
      final t = find.descendant(
        of: find.byElementPredicate((el) => el == c),
        matching: find.byType(Text),
      );
      return t.evaluate().isEmpty ? null : tester.widget<Text>(t.first).data;
    }

    expect(menu.page, 0);
    expect(focused(), 'Pencil');
    // A on a tool picks it and goes back to painting.
    menu.onPad(PadButton.right);
    await tester.pump();
    expect(focused(), 'Eraser');
    menu.onPad(PadButton.south);
    await tester.pumpAndSettle();
    expect(find.byType(ToolsMenu), findsNothing);
    expect(st.e.tool, PaintTool.eraser);
    st.e.tool = PaintTool.brush;
    // The bumpers flip the pages; the cursor lands on each one's first
    // thing, and left and right change a setting there and then.
    st.onPad(PadButton.north);
    await tester.pumpAndSettle();
    final menu2 = tester.state<ToolsMenuState>(find.byType(ToolsMenu));
    menu2.onPad(PadButton.r1);
    await tester.pumpAndSettle();
    expect(menu2.page, 1);
    expect(find.text('Mirror left and right'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, isA<AdjustNode>());
    final width = st.e.art.width;
    menu2.onPad(PadButton.right);
    await tester.pump();
    expect(st.e.art.width, greaterThan(width));
    // Every row of the page can be walked to.
    final seen = <FocusNode?>{};
    for (var i = 0; i < 12; i++) {
      seen.add(FocusManager.instance.primaryFocus);
      menu2.onPad(PadButton.down);
      await tester.pump();
    }
    expect(seen.length, greaterThanOrEqualTo(5));
    menu2.onPad(PadButton.r1);
    await tester.pumpAndSettle();
    expect(menu2.page, 2);
    expect(FocusManager.instance.primaryFocus, isA<AdjustNode>());
    final palette = st.e.palette;
    menu2.onPad(PadButton.right);
    await tester.pump();
    expect(st.e.palette, isNot(palette));
    // A colour of the palette can be picked there.
    menu2.onPad(PadButton.down);
    await tester.pump();
    menu2.onPad(PadButton.right);
    await tester.pump();
    menu2.onPad(PadButton.south);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isNot(isA<AdjustNode>()));
    expect(st.e.palette.colors, contains(st.e.color));
    menu2.onPad(PadButton.r1);
    await tester.pumpAndSettle();
    expect(menu2.page, 3);
    expect(focused(), 'Load art from the Locker');
    // (Round again to the tools, and back.)
    menu2.onPad(PadButton.r1);
    await tester.pumpAndSettle();
    expect(menu2.page, 0);
    menu2.onPad(PadButton.l1);
    await tester.pumpAndSettle();
    expect(menu2.page, 3);
    // B closes it.
    menu2.onPad(PadButton.east);
    await tester.pumpAndSettle();
    expect(find.byType(ToolsMenu), findsNothing);
    // With a controller nothing to press is on the page itself.
    expect(find.byKey(const Key('paintUse')), findsNothing);
    expect(find.byKey(const Key('paintTools')), findsNothing);
    st.e.tool = PaintTool.pencil;
    await tester.runAsync(st.saveToLocker);
    await tester.pump();
    final saved = (await tester.runAsync(
      () => services.locker.list(type: AssetType.sprite),
    ))!;
    expect(saved, hasLength(1));
    final bytes = (await tester.runAsync(
      () => services.locker.read(saved.single),
    ))!;
    final sprite = px.Sprite.fromJson(jsonDecode(utf8.decode(bytes)));
    expect((sprite.width, sprite.height), (40, 128));
    // Start: use it.
    st.onPad(PadButton.start);
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    // The design carries it through a save and a load.
    ctl.set(withDeckArt(start, result));
    final back = rideFromBytes(rideBytes(ctl.design));
    expect(back.parts['graphic'], ownArt);
    expect(back.art[deckArt]!.pixels, result!.pixels);
    await tester.pumpWidget(const SizedBox());
    dir.deleteSync(recursive: true);
  });

  group('tee prints of your own', () {
    CharacterDesign tee() =>
        repair(junoDesign.copyWith(top: 'tee_boxy_oversized'));

    test('the painting is worn on the chest and back, and saved', () {
      final d0 = tee();
      expect(takesPrints(d0), isTrue);
      final chest = px.PaintedArt(32, 32)..pixels[5 * 32 + 5] = 0xFFFF0000;
      final back = px.PaintedArt(40, 24)..pixels[3] = 0xFF00FF00;
      var d = withPrintArt(d0, back: false, art: chest);
      d = withPrintArt(d, back: true, art: back);
      expect((d.print, d.backPrint), (ownPrint, ownPrint));
      expect(d.validate(), isEmpty);
      // (Repairs and other changes keep it.)
      d = repair(d.copyWith(name: 'Painter'));
      final again = CharacterDesign.fromJson(jsonDecode(jsonEncode(d)));
      expect(again.art[ownChestArt]!.pixels, chest.pixels);
      expect(again.art[ownBackArt]!.pixels, back.pixels);
      final spec = again.toSpec();
      expect(frontArtOf(spec)!.palette, [0xFFFF0000]);
      expect(backArtOf(spec)!.palette, [0xFF00FF00]);
      // Picked before anything is painted: no print, and it can be built.
      final empty = withPrintArt(d0, back: false);
      expect(empty.validate(), isEmpty);
      expect(frontArtOf(empty.toSpec()), isNull);
      // The page is the print's own size, on the top's colour.
      final t = printPaintTemplate(d0, back: true);
      expect((t.width, t.height), backPrintSize);
      expect(t.base, d0.colors[ColorChannel.top] ?? 0xFFF1E6CF);
      expect(t.sideways, isFalse);
    });

    test('shuffles never pick "your own"', () {
      final d = withPrintArt(
        tee(),
        back: false,
        art: px.PaintedArt(32, 32)..pixels[0] = 0xFFFFFFFF,
      );
      for (var seed = 1; seed <= 40; seed++) {
        final s = shuffle(d, Shuffle.prints, seed);
        expect(s.print, isNot(ownPrint), reason: '$seed');
        expect(s.backPrint, isNot(ownPrint), reason: '$seed');
        expect(CharacterDesign.random(seed).print, isNot(ownPrint));
      }
    });

    testWidgets('the page paints at the print size and updates the model', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1240, 1080);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final ctl = CreatorController(tee());
      final start = withPrintArt(ctl.design, back: false);
      px.PaintedArt? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<px.PaintedArt>(
                  MaterialPageRoute(
                    builder: (_) => PaintPage(
                      title: 'Paint your chest print',
                      template: printPaintTemplate(start, back: false),
                      preview: const SizedBox(),
                      onChanged: (a) => ctl.startPreview(
                        withPrintArt(start, back: false, art: a),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final st = tester.state<PaintPageState>(find.byType(PaintPage));
      expect((st.e.width, st.e.height), (32, 32));
      // The page is upright: right is right.
      final (x, y) = (st.e.cx, st.e.cy);
      st.onPad(PadButton.south);
      st.onPad(PadButton.right);
      st.onPadRelease(PadButton.south);
      expect(st.e.pixels[y * 32 + x + 1], st.e.color);
      await tester.pump(const Duration(milliseconds: 200));
      expect(ctl.preview?.print, ownPrint);
      expect(ctl.preview?.art[ownChestArt], isNotNull);
      st.onPad(PadButton.start);
      await tester.pumpAndSettle();
      expect(result!.width, 32);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
