import 'dart:io';
import 'dart:typed_data';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/saves.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart';

void main() {
  test('a name that is taken gets the next free number', () {
    expect(freeName('Juno', ['Kit']), 'Juno');
    expect(freeName('Juno', ['Juno']), 'Juno 2');
    expect(freeName('Juno 2', ['Juno', 'Juno 2', 'Juno 3']), 'Juno 4');
    expect(
      savedThumbFile('c', 'A/B'),
      isNot(savedThumbFile('c', 'A?B')),
      reason: 'names that differ only in signs keep their own pictures',
    );
    expect(savedThumbFile('c', '../x'), isNot(contains('/')));
  });

  testWidgets('saves keep their pictures; the screen loads and deletes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('creator_saves');
    addTearDown(() => dir.deleteSync(recursive: true));
    late CharacterLibrary chars;
    late RideLibrary rides;
    final juno = CharacterDesign.random(5).copyWith(name: 'Juno');
    final board = skateboardPresets.first.copyWith(name: 'My board');
    await tester.runAsync(() async {
      final services = await ShellServices.create(appConfig, root: dir);
      chars = CharacterLibrary(services.storage);
      rides = RideLibrary(services.storage);
      await chars.save(juno, thumb: [1, 2, 3]);
      await rides.save(board, thumb: [4, 5]);
      expect(await chars.thumb('Juno'), [1, 2, 3]);
      expect(await rides.thumb('My board'), [4, 5]);
      expect(await chars.thumb('Nobody'), isNull);
      // Read back from the files.
      final again = CharacterLibrary(services.storage);
      await again.load();
      expect(again.has('Juno'), isTrue);
    });

    SavePick? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await showSaves(
              context,
              characters: chars,
              rides: rides,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // A tab each; rides are the second.
    expect(find.text('Juno'), findsOneWidget);
    expect(find.text('CHARACTERS 1'), findsOneWidget);
    await tester.tap(find.text('RIDES 1'));
    await tester.pumpAndSettle();
    expect(find.text('Juno'), findsNothing);
    expect(find.text('My board'), findsOneWidget);
    // Everything to tap is finger sized.
    for (final e in find.byType(InkWell).evaluate()) {
      if ((e.widget as InkWell).onTap == null) continue;
      var s = e.size!;
      e.visitAncestorElements((a) {
        if (a.widget is IconButton || a.widget is ButtonStyleButton) {
          s = a.size!;
          return false;
        }
        return true;
      });
      expect(s.shortestSide, greaterThanOrEqualTo(48));
    }
    await tester.tap(find.text('My board'));
    await tester.pumpAndSettle();
    expect((picked! as PickRide).design.name, 'My board');

    // Delete asks first, then the save and its picture go.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Delete').last);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(chars.has('Juno'), isFalse);
    expect(find.text('Juno'), findsNothing);
    // (The files go a moment after the list does.)
    Uint8List? left = Uint8List(1);
    for (var i = 0; i < 40 && left != null; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        left = await chars.thumb('Juno');
      });
      await tester.pump();
    }
    expect(left, isNull);
  });
}
