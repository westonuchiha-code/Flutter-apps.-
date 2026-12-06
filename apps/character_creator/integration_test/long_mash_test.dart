// A long randomised controller mash through the real app (chaos.yml runs
// it on Windows for ~18 minutes): pages, rows, grids, randomise, undo,
// the Start menu and everything in it, rides, and quick toggling between
// them, in random order. Fails on any Flutter error, any uncaught
// exception, or a frame stall longer than 3 s.
//   flutter test integration_test/long_mash_test.dart -d windows \
//     --dart-define=MASH_MINUTES=18
// (MASH_MINUTES also comes from the environment; default 2. MASH_SEED
// picks the run; default: a new one, printed.)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming, PlatformDispatcher;

import 'package:app_shell/app_shell.dart' show Breadcrumbs;
import 'package:character_creator/main.dart' as app;
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

const _stall = Duration(seconds: 3);

double _minutes() {
  const defined = String.fromEnvironment('MASH_MINUTES');
  final s = defined.isNotEmpty
      ? defined
      : Platform.environment['MASH_MINUTES'] ?? '';
  return double.tryParse(s) ?? 2;
}

int _seed() {
  const defined = String.fromEnvironment('MASH_SEED');
  final s = defined.isNotEmpty
      ? defined
      : Platform.environment['MASH_SEED'] ?? '';
  return int.tryParse(s) ?? DateTime.now().millisecondsSinceEpoch % 1000000;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('long mash', (tester) async {
    final minutes = _minutes();
    final seed = _seed();
    final rnd = math.Random(seed);
    debugPrint('long mash: $minutes min, seed $seed');
    final errors = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      debugPrint('ERROR: ${d.exceptionAsString()}\n${d.stack}');
    };
    addTearDown(() => FlutterError.onError = before);
    final errorWidget = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = errorWidget);

    // Frame stalls: a frame that took longer than [_stall] to make, or a
    // step that waited that long for one.
    final stalls = <String>[];
    var phase = 'start';
    void timings(List<FrameTiming> ts) {
      for (final t in ts) {
        if (t.totalSpan > _stall) {
          stalls.add('$phase: a frame took ${t.totalSpan.inMilliseconds} ms');
          debugPrint('STALL: ${stalls.last}');
        }
      }
    }

    SchedulerBinding.instance.addTimingsCallback(timings);
    addTearDown(() => SchedulerBinding.instance.removeTimingsCallback(timings));

    Future<void> wait(int ms) async {
      final w = Stopwatch()..start();
      await tester.pump();
      final pumped = w.elapsed;
      if (pumped > _stall) {
        stalls.add('$phase: no frame for ${pumped.inMilliseconds} ms');
        debugPrint('STALL: ${stalls.last}');
      }
      if (ms > 0) await Future<void>.delayed(Duration(milliseconds: ms));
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
    final shellOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, st) {
      errors.add('$e');
      debugPrint('ERROR (uncaught): $e\n$st');
      return shellOnError?.call(e, st) ?? false;
    };
    addTearDown(() => PlatformDispatcher.instance.onError = shellOnError);
    await wait(3000);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));

    // (On a ride or a weapon: not the character.)
    bool onRides() => home.subject != SubjectKind.character;
    void pad(PadButton b) {
      final ride = find.byType(RideHome, skipOffstage: false);
      final weapon = find.byType(WeaponHome, skipOffstage: false);
      if (ride.evaluate().isNotEmpty) {
        tester.state<RideHomeState>(ride).handlePad(b);
      } else if (weapon.evaluate().isNotEmpty) {
        tester.state<WeaponHomeState>(weapon).handlePad(b);
      } else {
        home.handlePad(b);
      }
    }

    int gap() => switch (rnd.nextInt(6)) {
      0 => 0,
      1 => 5,
      2 || 3 => 25,
      4 => 60,
      _ => 150,
    };

    Future<void> press(PadButton b) async {
      pad(b);
      await wait(gap());
    }

    const dpad = [
      PadButton.up,
      PadButton.down,
      PadButton.left,
      PadButton.right,
    ];
    PadButton any() => PadButton.values[rnd.nextInt(PadButton.values.length)];

    /// Back to the page with nothing on top: B out of dialogs, pages on
    /// top, grids, camera mode and help.
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        // (A page on top puts the creator offstage: its own context.)
        final nav = Navigator.of(home.context);
        final route = ModalRoute.of(home.context);
        final onTop = !(route?.isCurrent ?? true);
        final busy =
            padScopes.isNotEmpty ||
            onTop ||
            home.helpOpen ||
            home.camMode ||
            home.panelNav.layer != null;
        if (!busy) break;
        if (i >= 8 && onTop) {
          // (Something B doesn't close: the test closes it.)
          nav.pop();
        } else {
          pad(PadButton.east);
        }
        await wait(250);
      }
      await wait(200);
    }

    final phases = <String, Future<void> Function()>{
      'pages': () async {
        for (var i = 0; i < 12; i++) {
          switch (rnd.nextInt(4)) {
            case 0:
              await press(rnd.nextBool() ? PadButton.l2 : PadButton.r2);
            case 1:
              await press(rnd.nextBool() ? PadButton.l1 : PadButton.r1);
            case 2:
              if (!onRides()) {
                final c = rnd.nextInt(categories.length);
                home.goCategory(
                  c,
                  subIndex: rnd.nextInt(categories[c].subs.length),
                );
                await wait(gap());
              }
            default:
              await press(dpad[rnd.nextInt(4)]);
          }
        }
      },
      'rows': () async {
        for (var i = 0; i < 40; i++) {
          await press(
            rnd.nextInt(5) == 0 ? PadButton.south : dpad[rnd.nextInt(4)],
          );
        }
      },
      'grids': () async {
        for (var g = 0; g < 3; g++) {
          await press(PadButton.down);
          await press(PadButton.south);
          for (var i = 0; i < 10; i++) {
            await press(dpad[rnd.nextInt(4)]);
          }
          await press(rnd.nextBool() ? PadButton.south : PadButton.east);
        }
      },
      'randomise': () async {
        final n = 3 + rnd.nextInt(10);
        for (var i = 0; i < n; i++) {
          await press(PadButton.west);
        }
        if (!onRides() && rnd.nextBool()) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await wait(gap());
        }
      },
      'undo': () async {
        for (var i = 0; i < 6; i++) {
          final redo = rnd.nextInt(3) == 0;
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(
            redo ? LogicalKeyboardKey.keyY : LogicalKeyboardKey.keyZ,
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await wait(gap());
        }
        // And from the menu (Undo is near its top when there is one).
        await press(PadButton.start);
        await wait(300);
        await press(PadButton.down);
        await press(PadButton.south);
        await wait(300);
      },
      'menu': () async {
        await press(PadButton.start);
        await wait(300);
        final downs = rnd.nextInt(16);
        for (var i = 0; i < downs; i++) {
          await press(PadButton.down);
        }
        await press(PadButton.south);
        await wait(400 + rnd.nextInt(800));
        // Mash whatever it opened (the keyboard, saves, the Locker,
        // Settings, About...).
        for (var i = 0; i < 20; i++) {
          final b = any();
          if (b == PadButton.start && rnd.nextBool()) continue;
          await press(b);
        }
      },
      'camera': () async {
        await press(PadButton.north);
        for (var i = 0; i < 10; i++) {
          await press([...dpad, PadButton.south, PadButton.l3][rnd.nextInt(6)]);
        }
        await press(PadButton.east);
      },
      'mash': () async {
        for (var i = 0; i < 60; i++) {
          await press(any());
        }
      },
      'rides': () async {
        home.setSubject(
          onRides()
              ? SubjectKind.character
              : rnd.nextBool()
              ? SubjectKind.rides
              : SubjectKind.weapons,
        );
        await wait(400 + rnd.nextInt(1200));
        for (var i = 0; i < 40; i++) {
          await press(any());
        }
      },
      'toggle': () async {
        // Character and ride flicked back and forth fast.
        for (var i = 0; i < 8 + rnd.nextInt(8); i++) {
          await settle();
          home.setSubject(
            onRides() ? SubjectKind.character : SubjectKind.rides,
          );
          await wait(rnd.nextInt(3) == 0 ? 0 : rnd.nextInt(300));
          if (rnd.nextBool()) await press(PadButton.west);
        }
      },
    };
    // (The menu and the flicking between character and ride twice as often.)
    final names = [...phases.keys, 'menu', 'toggle'];
    final counts = {for (final n in phases.keys) n: 0};
    final clock = Stopwatch()..start();
    final end = Duration(milliseconds: (minutes * 60000).round());
    var lastReport = Duration.zero;
    while (clock.elapsed < end) {
      phase = names[rnd.nextInt(names.length)];
      Breadcrumbs.note('mash: $phase');
      await phases[phase]!();
      counts[phase] = counts[phase]! + 1;
      await settle();
      if (!home.mounted) errors.add('$phase: the creator is gone');
      if (errors.isNotEmpty || stalls.isNotEmpty) {
        debugPrint('stopped after $phase (${clock.elapsed})');
        break;
      }
      if (clock.elapsed - lastReport > const Duration(minutes: 1)) {
        lastReport = clock.elapsed;
        debugPrint('${clock.elapsed.inMinutes} min: $counts');
      }
    }
    if (onRides()) home.setSubject(SubjectKind.character);
    await wait(2000);
    debugPrint('long mash done (seed $seed): $counts');
    // (Handed back before expect, so a failure ends the run at once.)
    FlutterError.onError = before;
    PlatformDispatcher.instance.onError = shellOnError;
    expect(errors, isEmpty, reason: 'seed $seed');
    expect(stalls, isEmpty, reason: 'seed $seed');
  }, timeout: const Timeout(Duration(minutes: 40)));
}
