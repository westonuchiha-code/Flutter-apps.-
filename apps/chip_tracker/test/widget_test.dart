import 'package:chip_tracker/src/audio/output.dart';
import 'package:chip_tracker/src/controller.dart';
import 'package:chip_tracker/src/demos.dart';
import 'package:chip_tracker/src/keys.dart';
import 'package:chip_tracker/src/model/machines.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chip_tracker/src/ui/pattern_view.dart';

import 'helpers.dart';

void main() {
  test('keyboard piano: Z row and Q row, octave', () {
    expect(noteForKey(PhysicalKeyboardKey.keyZ, 4), 60); // C-4
    expect(noteForKey(PhysicalKeyboardKey.keyS, 4), 61);
    expect(noteForKey(PhysicalKeyboardKey.keyM, 4), 71);
    expect(noteForKey(PhysicalKeyboardKey.keyQ, 4), 72); // C-5
    expect(noteForKey(PhysicalKeyboardKey.digit2, 4), 73);
    expect(noteForKey(PhysicalKeyboardKey.keyP, 4), 88); // E-6
    expect(noteForKey(PhysicalKeyboardKey.keyZ, 2), 36);
    expect(noteForKey(PhysicalKeyboardKey.keyA, 4), isNull);
    expect(noteForKey(PhysicalKeyboardKey.keyP, 8), isNull); // above B-8
    expect(hexForKey(LogicalKeyboardKey.keyB), 11);
    expect(hexForKey(LogicalKeyboardKey.digit7), 7);
    expect(hexForKey(LogicalKeyboardKey.keyG), isNull);
  });

  group('editing', () {
    late TrackerController c;
    setUp(
      () => c = TrackerController(machineById('gb').newSong(), SilentOutput()),
    );
    tearDown(() => c.dispose());

    test('notes, hex fields, undo / redo', () {
      c.enterNote(60);
      expect(c.pattern.at(0, 0).toString(), 'C-4 00 . ...');
      expect(c.row, 1);
      c.setCursor(row: 0, col: Col.vol);
      c.enterHex(12);
      c.setCursor(row: 0, col: Col.fx);
      c.enterFx('4');
      c.enterHex(4);
      c.enterHex(3);
      expect(c.pattern.at(0, 0).toString(), 'C-4 00 C 443');
      c.undo();
      expect(c.pattern.at(0, 0).toString(), 'C-4 00 C 440');
      c
        ..undo()
        ..undo()
        ..undo();
      expect(c.pattern.at(0, 0).toString(), 'C-4 00 . ...');
      c.redo();
      expect(c.pattern.at(0, 0).toString(), 'C-4 00 C ...');
    });

    test('copy, paste, transpose, push / pull', () {
      c.enterNote(60);
      c.enterNote(64);
      c.setCursor(row: 0);
      c.moveRow(1, select: true);
      c.copy();
      c.transpose(12);
      expect(c.pattern.at(0, 0).note, 72);
      expect(c.pattern.at(0, 1).note, 76);
      c.clearSelection();
      c.setCursor(row: 8, ch: 1);
      c.paste();
      expect(c.pattern.at(1, 8).note, 60);
      expect(c.pattern.at(1, 9).note, 64);
      expect(c.clipText, 'C-4 00 . ...\nE-4 00 . ...');
      c.setCursor(row: 8);
      c.pushDown();
      expect(c.pattern.at(1, 9).note, 60);
      c.setCursor(row: 9);
      c.pullUp();
      expect(c.pattern.at(1, 8).note, 60);
    });

    test('order list and pattern length', () {
      c.addOrderNew();
      expect(c.song.order, [0, 1]);
      c.duplicatePattern();
      expect(c.song.order, [0, 1, 2]);
      c.addOrderSame();
      expect(c.song.order, [0, 1, 2, 2]);
      c.moveOrder(-1);
      c.removeOrder();
      expect(c.song.order.length, 3);
      c.setPatternLength(32);
      expect(c.pattern.length, 32);
    });

    test('changing machine keeps the notes that fit', () {
      c.enterNote(60);
      c.setMachine('sid');
      expect(c.channels, 3);
      expect(c.pattern.at(0, 0).note, 60);
      for (final i in c.song.instruments) {
        expect(c.machine.hasPatch(i.patch), isTrue);
      }
    });

    test('playing sends the song and follows the player', () async {
      final out = c.output as SilentOutput;
      c.load(gameBoyDemo());
      c.playSong();
      out.pump(7 * 5);
      await Future<void>.delayed(Duration.zero);
      expect(c.playRow, 5);
      expect(c.row, 5);
      c.stop();
      expect(out.engine.playing, isFalse);
      c.toggleSolo(2);
      expect(out.engine.muted, {0, 1, 3});
    });
  });

  testWidgets('typing in the grid writes notes; Ctrl+Z takes them back', (
    tester,
  ) async {
    final (c, _, _) = await pumpTracker(tester, machineById('nes').newSong());
    await tester.tap(find.byType(PatternView));
    c.setCursor(row: 0, ch: 0, col: Col.note);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(c.pattern.at(0, 0).note, 60);
    expect(c.pattern.at(0, 1).note, 76);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(c.pattern.at(0, 1).note, noteNone);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(c.col, Col.instHi);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(c.ch, 1);
    expect(tester.takeException(), isNull);
  });
}
