// A chaos run through the real app (run on Windows by chaos.yml): the
// owner's way of playing, a controller only, mashed fast. Randomise
// hammered, every category and page, every button, rides and weapons too. Fails on
// any error the app reports, and the job fails if the app dies.
//   flutter test integration_test/chaos_test.dart -d windows
import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher;

import 'package:character_creator/main.dart' as app;
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('chaos run', (tester) async {
    final errors = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      debugPrint('ERROR: ${d.exceptionAsString()}\n${d.stack}');
    };
    addTearDown(() => FlutterError.onError = before);
    // (The app shell puts in its own error screen.)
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
    expect(find.byType(CreatorHome), findsOneWidget);
    // Uncaught errors outside the widgets (background work) too.
    final shellOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, st) {
      errors.add('$e');
      debugPrint('ERROR (uncaught): $e\n$st');
      return shellOnError?.call(e, st) ?? false;
    };
    addTearDown(() => PlatformDispatcher.instance.onError = shellOnError);
    await wait(3000);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final rnd = math.Random(20261203);

    // 1. Randomise, six or seven times fast, then a lot more.
    for (final (n, gap) in [(7, 40), (7, 10), (40, 15), (40, 0)]) {
      for (var i = 0; i < n; i++) {
        home.handlePad(PadButton.west);
        await wait(gap);
      }
      await wait(800);
      debugPrint('randomise x$n every ${gap}ms: ok');
    }
    // The big Randomise button (whole character), mashed.
    for (var i = 0; i < 30; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      if (i.isEven) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      }
      await wait(5);
    }
    await wait(1500);
    debugPrint('Randomize button mashed: ok');

    // 2. Every category and page: fast random buttons.
    const mash = [
      PadButton.up, PadButton.down, PadButton.left, PadButton.right, //
      PadButton.up, PadButton.down, PadButton.left, PadButton.right,
      PadButton.down, PadButton.right, PadButton.south, PadButton.south,
      PadButton.south, PadButton.east, PadButton.west, PadButton.select,
      PadButton.north, PadButton.l3, PadButton.r3, PadButton.l1,
      PadButton.r1, PadButton.l2, PadButton.r2, PadButton.start,
    ];
    for (var ci = 0; ci < categories.length; ci++) {
      for (var si = 0; si < categories[ci].subs.length; si++) {
        home.goCategory(ci, subIndex: si);
        await wait(150);
        for (var i = 0; i < 70; i++) {
          final b = mash[rnd.nextInt(mash.length)];
          // (Bumpers and triggers rarely: stay on this page mostly.)
          const away = {
            PadButton.l1,
            PadButton.r1,
            PadButton.l2,
            PadButton.r2,
            PadButton.start,
          };
          if (away.contains(b) && rnd.nextInt(4) > 0) continue;
          _pad(tester, b);
          await wait(rnd.nextInt(3) == 0 ? 0 : 25);
        }
        // Out of any page or dialog the mashing opened.
        for (var i = 0; i < 4; i++) {
          _pad(tester, PadButton.east);
          await wait(120);
        }
        if (home.camMode) _pad(tester, PadButton.east);
        await wait(300);
        debugPrint(
          '${categories[ci].id} > ${categories[ci].subs[si].label}: ok '
          '(${errors.length} errors)',
        );
      }
    }

    // 3. The menu (Start) opened and closed fast, then each way (B,
    // Start, Resume, B after mashing inside): the owner got stuck in it.
    for (var i = 0; i < 6; i++) {
      _pad(tester, PadButton.start);
      await wait(60);
      _pad(tester, PadButton.east);
      await wait(60);
    }
    await wait(500);
    final clothes = categories.indexWhere((c) => c.id == 'clothes');
    home.goCategory(clothes, subIndex: 0);
    await wait(300);
    _pad(tester, PadButton.down);
    await wait(100);
    int cursor() => home.panelNav.cursorIn(home.panelNav.rows());
    final at = cursor();
    for (final how in ['B', 'Start', 'Resume', 'mashed']) {
      _pad(tester, PadButton.start);
      await wait(400);
      expect(find.text('MENU'), findsOneWidget, reason: how);
      switch (how) {
        case 'B':
          _pad(tester, PadButton.east);
        case 'Start':
          _pad(tester, PadButton.start);
        case 'Resume':
          // (The cursor starts on Resume.)
          _pad(tester, PadButton.south);
        default:
          for (var i = 0; i < 60; i++) {
            _pad(tester, mash[rnd.nextInt(mash.length)]);
            await wait(rnd.nextInt(3) == 0 ? 0 : 20);
          }
          // (Out of anything the mashing opened from the menu.)
          for (var i = 0; i < 6 && padScopes.isNotEmpty; i++) {
            _pad(tester, PadButton.east);
            await wait(400);
          }
          // (And whatever it left on the page: help, camera mode, a grid.)
          for (var i = 0; i < 4; i++) {
            if (!home.helpOpen &&
                !home.camMode &&
                home.panelNav.layer == null) {
              break;
            }
            _pad(tester, PadButton.east);
            await wait(200);
          }
          // (The menu's Ride or Weapon Creator may have been pressed.)
          if (home.subject != SubjectKind.character) {
            home.setSubject(SubjectKind.character);
            await wait(1500);
          }
          home.goCategory(clothes, subIndex: 0);
      }
      await wait(500);
      expect(find.text('MENU'), findsNothing, reason: '$how closes it');
      expect(padScopes, isEmpty, reason: '$how hands the pad back');
      if (how != 'mashed') {
        expect(home.cat, clothes, reason: how);
        expect(cursor(), at, reason: '$how: the cursor where it was');
      }
      // Pages and rows answer again.
      final page = home.sub.label;
      _pad(tester, PadButton.r1);
      await wait(200);
      expect(home.sub.label, isNot(page), reason: '$how: RB turns the page');
      _pad(tester, PadButton.l1);
      await wait(200);
      expect(home.sub.label, page, reason: how);
      debugPrint('menu closed by $how: ok');
    }

    // 4. Rides: the same mashing.
    home.setSubject(SubjectKind.rides);
    await wait(1500);
    for (var i = 0; i < 400; i++) {
      final b = mash[rnd.nextInt(mash.length)];
      _pad(tester, b);
      await wait(rnd.nextInt(3) == 0 ? 0 : 20);
    }
    for (var i = 0; i < 4; i++) {
      _pad(tester, PadButton.east);
      await wait(120);
    }
    debugPrint('rides: ok');
    // 4b. The Weapon Creator: the same mashing.
    home.setSubject(SubjectKind.weapons);
    await wait(1500);
    for (var i = 0; i < 400; i++) {
      final b = mash[rnd.nextInt(mash.length)];
      _pad(tester, b);
      await wait(rnd.nextInt(3) == 0 ? 0 : 20);
    }
    for (var i = 0; i < 4; i++) {
      _pad(tester, PadButton.east);
      await wait(120);
    }
    debugPrint('weapons: ok');
    home.setSubject(SubjectKind.character);
    await wait(1500);

    // 5. Categories (LT/RT) and pages (LB/RB) flicked as fast as
    // possible both ways, a grid opened now and then.
    for (var i = 0; i < 60; i++) {
      _pad(tester, i % 7 < 4 ? PadButton.r2 : PadButton.l2);
      if (i % 5 == 0) _pad(tester, PadButton.south);
      await wait(0);
      _pad(tester, i % 3 == 0 ? PadButton.l1 : PadButton.r1);
      await wait(0);
    }
    for (var i = 0; i < 4; i++) {
      _pad(tester, PadButton.east);
      await wait(120);
    }
    await wait(2000);

    expect(find.byType(CreatorHome), findsOneWidget);
    debugPrint('chaos done: ${errors.length} errors');
    expect(errors, isEmpty);
  });
}

/// A controller button to whichever screen is in front.
void _pad(WidgetTester tester, PadButton b) {
  // (Offstage too: a page pushed on top, such as Paint, hides the home.)
  final ride = find.byType(RideHome, skipOffstage: false);
  if (ride.evaluate().isNotEmpty) {
    tester.state<RideHomeState>(ride).handlePad(b);
    return;
  }
  final weapon = find.byType(WeaponHome, skipOffstage: false);
  if (weapon.evaluate().isNotEmpty) {
    tester.state<WeaponHomeState>(weapon).handlePad(b);
    return;
  }
  // (A dialog or page on top — the menu, the keyboard, Paint — takes the
  // buttons: the home's handler routes them there through padScopes or
  // the navigator.)
  tester
      .state<CreatorHomeState>(find.byType(CreatorHome, skipOffstage: false))
      .handlePad(b);
}
