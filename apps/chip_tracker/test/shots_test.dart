// The tracker at a desktop (1920×1080), the Retroid Pocket Classic
// (1240×1080 at density 2.75, about 450×390 dp) and a phone (390×844 dp),
// with the demo songs. Saved to build/shots/ for a look check; fails on any
// overflow or paint error.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:chip_tracker/src/controller.dart';
import 'package:chip_tracker/src/demos.dart';
import 'package:chip_tracker/src/ui/home.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const out = 'build/shots';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _save(WidgetTester tester, String name) async {
  final b = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: 1);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The pane's button on the navigation bar (phone) or rail (Retroid).
Finder _nav(Pane p) => find.descendant(
  of: find.byWidgetPredicate((w) => w is NavigationBar || w is NavigationRail),
  matching: find.byIcon(p.icon),
);

void main() {
  for (final (name, size, dpr, theme) in [
    ('desktop', const Size(1920, 1080), 1.0, 'dark'),
    ('retroid', const Size(1240, 1080), 2.75, 'dark'),
    ('phone', const Size(1170, 2532), 3.0, 'light'),
  ]) {
    testWidgets('shots $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final (c, out, _) = await pumpTracker(
        tester,
        gameBoyDemo(),
        fonts: true,
        theme: theme,
      );
      // Somewhere in the verse, a few rows in, with a selection.
      c.setCursor(order: 1, row: 6, ch: 0, col: Col.note);
      c.moveRow(1, select: true);
      c.moveRow(1, select: true);
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_pattern');

      // Playing: the play row follows, the scopes fill.
      c.clearSelection();
      c.playSong();
      out.pump(7 * 20);
      c.scopes = out.engine.scopes();
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _save(tester, '${name}_playing');
      c.stop();

      if (name == 'desktop') {
        for (final p in [Pane.instruments, Pane.effects, Pane.help]) {
          await tester.tap(find.text(p.short).first);
          await _settle(tester);
          expect(tester.takeException(), isNull);
          await _save(tester, '${name}_${p.name}');
        }
        // A NES song in the instrument editor.
        c.load(nesDemo());
        c.setInstrument(3);
        await _settle(tester);
        await _save(tester, '${name}_nes');
        // The SID's three voices.
        c.load(sidDemo());
        await tester.tap(find.text(Pane.song.short).first);
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await _save(tester, '${name}_sid_song');
      } else {
        for (final p in [Pane.song, Pane.instruments, Pane.effects]) {
          await tester.tap(_nav(p));
          await _settle(tester);
          expect(tester.takeException(), isNull);
          await _save(tester, '${name}_${p.name}');
        }
        await tester.tap(_nav(Pane.pattern));
        c.setCursor(col: Col.fx);
        await _settle(tester);
        await _save(tester, '${name}_fxkeys');
        // Genesis: six FM channels scroll sideways.
        c.load(c.machine.newSong());
        c.setMachine('fm');
        c.setCursor(ch: 5);
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await _save(tester, '${name}_fm');
      }
    });
  }
}
