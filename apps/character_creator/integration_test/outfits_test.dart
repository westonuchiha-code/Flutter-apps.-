// Every outfit on every Outfits page picked fast, in the real app (run on
// Windows by chaos.yml): the owner had a crash switching outfits. On
// each page's row: right through them all, then each from the grid.
//   flutter test integration_test/outfits_test.dart -d windows
import 'dart:ui' show PlatformDispatcher;

import 'package:character_creator/main.dart' as app;
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every outfit, fast', (tester) async {
    final errors = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      debugPrint('ERROR: ${d.exceptionAsString()}\n${d.stack}');
    };
    addTearDown(() => FlutterError.onError = before);
    final errorWidget = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = errorWidget);

    Future<void> wait(int ms) async {
      await tester.pump();
      await Future<void>.delayed(Duration(milliseconds: ms));
    }

    app.main();
    for (
      var i = 0;
      i < 300 && find.byType(CreatorHome).evaluate().isEmpty;
      i++
    ) {
      await wait(100);
    }
    final shellOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, st) {
      errors.add('$e');
      debugPrint('ERROR (uncaught): $e\n$st');
      return shellOnError?.call(e, st) ?? false;
    };
    addTearDown(() => PlatformDispatcher.instance.onError = shellOnError);
    await wait(2000);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final ci = categories.indexWhere((c) => c.id == 'outfits');

    for (final gap in [120, 30, 0]) {
      for (var si = 0; si < categories[ci].subs.length; si++) {
        home.goCategory(ci, subIndex: si);
        await wait(300);
        final rows = home.panelNav.rows();
        final row = rows[home.panelNav.cursorIn(rows)] as ChoiceRow;
        final n = row.choices.length;
        // Every outfit with right (on the row), then every one picked
        // from the grid: A opens it, right moves on, A picks.
        for (var k = 0; k < n; k++) {
          home.handlePad(PadButton.right);
          await wait(gap);
        }
        for (var k = 0; k < n; k++) {
          home.handlePad(PadButton.south);
          await wait(gap);
          home.handlePad(PadButton.right);
          await wait(gap);
          home.handlePad(PadButton.south);
          await wait(gap);
        }
        // (Anything left open closes.)
        while (home.panelNav.layer != null) {
          home.handlePad(PadButton.east);
          await wait(gap);
        }
        await wait(800);
        debugPrint(
          '${categories[ci].subs[si].label} every ${gap}ms: '
          '$n outfits twice, ${errors.length} errors',
        );
      }
    }
    await wait(3000);
    expect(find.byType(CreatorHome), findsOneWidget);
    expect(errors, isEmpty);
  });
}
