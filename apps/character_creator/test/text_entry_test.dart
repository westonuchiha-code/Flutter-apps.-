// Typing a name: Backspace rubs out a letter and nothing else. Escape and
// the controller's B are what cancel.
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/text_entry.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show pumpCreator;

Future<void> idle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  Future<CreatorHomeState> open(WidgetTester tester, InputMode mode) async {
    await pumpCreator(tester);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    home.setInputMode(mode);
    home.ctl.rename('Juno');
    await tester.pump();
    home.rename();
    await idle(tester);
    return home;
  }

  String typed(WidgetTester tester) =>
      tester.state<PadKeyboardState>(find.byType(PadKeyboard)).text;

  testWidgets('on-screen keyboard: the Backspace key only rubs out', (
    tester,
  ) async {
    final home = await open(tester, InputMode.pad);
    expect(typed(tester), 'Juno');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await idle(tester);
    expect(find.byType(PadKeyboard), findsOneWidget);
    expect(typed(tester), 'Jun');
    // (Held down: it goes on rubbing out, and still stays open.)
    await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
    await idle(tester);
    expect(typed(tester), 'J');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await idle(tester);
    expect(find.byType(PadKeyboard), findsOneWidget);
    expect(typed(tester), '');
    // The keyboard's letters type too; Enter is done.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB, character: 'b');
    await idle(tester);
    expect(typed(tester), 'ab');
    // Escape cancels: the name stays.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await idle(tester);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, 'Juno');
    expect(tester.takeException(), isNull);
  });

  testWidgets('on-screen keyboard: its rub-out key, with A and clicked', (
    tester,
  ) async {
    final home = await open(tester, InputMode.pad);
    // (The cursor starts on DONE; the rub-out key is left of it.)
    home.handlePad(PadButton.left);
    await idle(tester);
    home.handlePad(PadButton.south);
    await idle(tester);
    expect(find.byType(PadKeyboard), findsOneWidget);
    expect(typed(tester), 'Jun');
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await idle(tester);
    expect(find.byType(PadKeyboard), findsOneWidget);
    expect(typed(tester), 'Ju');
    // Start is done.
    home.handlePad(PadButton.start);
    await idle(tester);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, 'Ju');
    expect(tester.takeException(), isNull);
  });

  testWidgets('on-screen keyboard: B cancels', (tester) async {
    final home = await open(tester, InputMode.pad);
    home.handlePad(PadButton.west);
    await idle(tester);
    expect(typed(tester), 'Jun');
    home.handlePad(PadButton.east);
    await idle(tester);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, 'Juno');
    expect(tester.takeException(), isNull);
  });

  testWidgets('text box: Backspace only rubs out, Escape cancels', (
    tester,
  ) async {
    final home = await open(tester, InputMode.keys);
    final box = find.byKey(const Key('askText'));
    expect(box, findsOneWidget);
    final field = tester.widget<TextField>(box).controller!;
    // (The name starts selected: put the caret at its end.)
    field.selection = const TextSelection.collapsed(offset: 4);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await idle(tester);
    expect(box, findsOneWidget, reason: 'Backspace closed the box');
    expect(field.text, 'Jun');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await idle(tester);
    expect(box, findsOneWidget);
    expect(field.text, 'Ju');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await idle(tester);
    expect(box, findsNothing);
    expect(home.ctl.design.name, 'Juno');
    // Enter keeps what was typed.
    home.rename();
    await idle(tester);
    await tester.enterText(box, 'Mina');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await idle(tester);
    expect(box, findsNothing);
    expect(home.ctl.design.name, 'Mina');
    expect(tester.takeException(), isNull);
  });

  // The other things typed (a sticker's word, a print's text and number)
  // are asked for the same way: capitals only, a few signs.
  for (final pad in [PadKind.xbox, null]) {
    testWidgets('a sticker word (${pad == null ? 'text box' : 'on-screen'}): '
        'Backspace only rubs out', (tester) async {
      String? got = 'unset';
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => got = await askText(
                context,
                title: 'Sticker word',
                initial: 'YO',
                maxLength: 10,
                allowed: RegExp('[A-Za-z0-9!? ]'),
                upper: true,
                pad: pad,
              ),
              child: const Text('ask'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ask'));
      await idle(tester);
      String now() => pad != null
          ? typed(tester)
          : tester
                .widget<TextField>(find.byKey(const Key('askText')))
                .controller!
                .text;
      if (pad == null) {
        tester
            .widget<TextField>(find.byKey(const Key('askText')))
            .controller!
            .selection = const TextSelection.collapsed(
          offset: 2,
        );
        await tester.pump();
      }
      for (final left in ['Y', '', '', '']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await idle(tester);
        expect(now(), left);
        expect(got, 'unset', reason: 'Backspace closed it');
      }
      if (pad != null) {
        // (Small letters come out as capitals; a sign that is not allowed
        // is left out.)
        await tester.sendKeyEvent(LogicalKeyboardKey.keyH, character: 'h');
        await tester.sendKeyEvent(LogicalKeyboardKey.period, character: '.');
        await tester.sendKeyEvent(LogicalKeyboardKey.keyI, character: 'i');
        await idle(tester);
        expect(now(), 'HI');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await idle(tester);
        expect(got, 'HI');
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await idle(tester);
        expect(got, isNull);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
