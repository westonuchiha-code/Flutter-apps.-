import 'package:controller_lab/src/mapping/kinds.dart';
import 'package:controller_lab/src/mapping/mapping.dart';
import 'package:controller_lab/src/mapping/store.dart';
import 'package:controller_lab/src/model/controls.dart';
import 'package:controller_lab/src/model/lab.dart';
import 'package:controller_lab/src/sdl/sdl_backend.dart';
import 'package:controller_lab/src/ui/exports_page.dart';
import 'package:controller_lab/src/ui/test_view.dart';
import 'package:controller_lab/src/ui/wizard_page.dart';

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_sdl.dart';
import 'helpers.dart';

void main() {
  void size(WidgetTester tester, double w, double h) {
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('no controllers: says how to connect one', (tester) async {
    size(tester, 390, 844);
    final lab = ControllerLab(SdlBackend(FakeSdl()));
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    expect(find.text('No controllers yet'), findsOneWidget);
    expect(find.textContaining('SDL 3.4.20'), findsOneWidget);
  });

  testWidgets('SDL missing: says so and falls back', (tester) async {
    size(tester, 390, 844);
    final lab = ControllerLab(
      SdlBackend(null)..loadProblem = 'SDL3 not found. Put SDL3.dll there.',
      fallback: (r) => SdlBackend(FakeSdl()),
    );
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    expect(find.textContaining('SDL3 not found'), findsOneWidget);
  });

  testWidgets('phone: list, test page, hold B to go back', (tester) async {
    size(tester, 390, 844);
    final sdl = FakeSdl()..plug(FakeSdl.wiiUPro());
    final lab = ControllerLab(SdlBackend(sdl));
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    expect(find.text('Nintendo Wii U Pro Controller'), findsOneWidget);
    expect(find.textContaining('Wii U Pro Controller ·'), findsOneWidget);
    expect(find.text('0/19'), findsOneWidget);

    await tester.tap(find.text('Nintendo Wii U Pro Controller'));
    await tester.pumpAndSettle();
    expect(find.byType(TestView), findsOneWidget);
    expect(find.text('0 of 19 checked'), findsOneWidget);

    sdl.pads[1]!.down.add(GButton.east); // A
    await tickAndPump(tester, lab);
    expect(find.text('1 of 19 checked'), findsOneWidget);

    sdl.pads[1]!.down
      ..clear()
      ..add(GButton.south); // B (held)
    for (var i = 0; i <= holdToLeave; i++) {
      lab.tick();
    }
    await tester.pumpAndSettle();
    expect(find.byType(TestView), findsNothing);
    expect(find.text('2/19'), findsOneWidget); // A, and the B just held
  });

  testWidgets('a controller moves around the list and opens a pad', (
    tester,
  ) async {
    size(tester, 1600, 900);
    final sdl = FakeSdl()
      ..plug(FakeSdl.wiiUPro())
      ..plug(FakePad(id: 2, name: 'Xbox 360 Controller'));
    final lab = ControllerLab(SdlBackend(sdl));
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    final pad = sdl.pads[1]!;
    Future<void> press(GButton b) async {
      pad.down.add(b);
      await tickAndPump(tester, lab);
      pad.down.remove(b);
      await tickAndPump(tester, lab);
    }

    await press(GButton.dpadDown);
    await press(GButton.east); // Nintendo A
    await tester.pump();
    expect(find.byType(TestView), findsOneWidget);
    expect(find.text('Xbox 360 Controller'), findsNWidgets(2));
  });

  testWidgets('desktop: list and test side by side; unplug', (tester) async {
    size(tester, 1600, 900);
    final sdl = FakeSdl()..plug(FakeSdl.wiiUPro());
    final lab = ControllerLab(SdlBackend(sdl));
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    expect(find.text('Pick a controller to test it.'), findsOneWidget);
    await tester.tap(find.text('Nintendo Wii U Pro Controller'));
    await tester.pump();
    expect(find.byType(TestView), findsOneWidget);
    expect(find.text('Nintendo Wii U Pro Controller'), findsNWidgets(2));

    await tester.tap(find.text('Info'));
    await tester.pump();
    expect(find.text('057e:0330'), findsOneWidget);
    expect(find.text('Wireless'), findsOneWidget);

    sdl.unplug(1);
    await tickAndPump(tester, lab);
    expect(find.byType(TestView), findsNothing);
    expect(find.text('No controllers yet'), findsOneWidget);
  });

  testWidgets('wizard: map an unmapped pad, it is a gamepad at once', (
    tester,
  ) async {
    size(tester, 390, 844);
    final sdl = FakeSdl()
      ..plug(
        FakePad(
          id: 1,
          name: 'USB Gamepad',
          vendor: 0x0079,
          product: 0x0011,
          mapped: false,
          buttons: 10,
          axes: 2,
          hats: 1,
        ),
      );
    final lab = ControllerLab(SdlBackend(sdl));
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    await tester.tap(find.text('USB Gamepad'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Map buttons'));
    await tester.pumpAndSettle();
    expect(find.byType(WizardPage), findsOneWidget);
    await tester.tap(find.text('Super Nintendo'));
    await tester.pumpAndSettle();
    expect(find.text('Press B'), findsOneWidget);

    final pad = sdl.pads[1]!;
    Future<void> press(void Function(bool) set) async {
      set(true);
      await tickAndPump(tester, lab);
      set(false);
      await tickAndPump(tester, lab);
    }

    await press((v) => pad.rawButtons[1] = v); // B
    expect(find.text('Press A'), findsOneWidget);
    await press((v) => pad.rawButtons[1] = v); // the same again
    expect(find.textContaining('Already used for B'), findsOneWidget);
    await press((v) => pad.rawButtons[2] = v); // A
    await tester.tap(find.text('Skip')); // Y
    await tester.pump();
    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(find.text('Press Y'), findsOneWidget);
    await press((v) => pad.rawButtons[0] = v); // Y
    await press((v) => pad.rawButtons[3] = v); // X
    for (final bit in [1, 4, 8, 2]) {
      await press((v) => pad.rawHats[0] = v ? bit : 0);
    }
    expect(find.text('Press L'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Skip'));
      await tester.pump();
    }
    expect(find.textContaining('Done: 8 of 12'), findsOneWidget);
    await tester.tap(find.text('Save and use'));
    await tester.pump();
    expect(find.text('Saved, and SDL uses it now'), findsOneWidget);
    expect(
      sdl.added.single,
      endsWith(
        ',USB Gamepad,a:b1,b:b2,x:b0,y:b3,dpup:h0.1,dpdown:h0.4,'
        'dpleft:h0.8,dpright:h0.2,platform:${sdlPlatform()},',
      ),
    );
    await tester.tap(find.text('Back to the test'));
    await tester.pumpAndSettle();
    // Mapped now: the test page uses the gamepad drawing, and pressing
    // the button bound to SNES B lights SDL's south.
    expect(find.byType(TestView), findsOneWidget);
    expect(lab.devices.single.info.isGamepad, isTrue);
    pad.rawButtons[1] = true;
    await tickAndPump(tester, lab);
    expect(lab.devices.single.state.button(GButton.south), isTrue);
    expect(lab.mappings!.items.single.name, 'USB Gamepad');
  });

  testWidgets('saved mappings: list, delete; exports say where', (
    tester,
  ) async {
    size(tester, 390, 844);
    final docs = Directory.systemTemp.createTempSync('cl_docs');
    addTearDown(() => docs.deleteSync(recursive: true));
    final old = documentsDirectory;
    documentsDirectory = () async => docs;
    addTearDown(() => documentsDirectory = old);
    final sdl = FakeSdl();
    final lab = ControllerLab(SdlBackend(sdl));
    addTearDown(lab.dispose);
    await pumpApp(tester, lab);
    await tester.tap(find.byTooltip('Saved mappings and exports'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No mappings yet'), findsOneWidget);
    lab.mappings!.put(
      SavedMapping(
        GamepadMapping.parse(
          '03000000790000001100000000000000,USB Gamepad,a:b1,platform:Linux,',
        )!,
        kind: PadKind.snes,
      ),
    );
    lab.notifyListeners();
    await tester.pump();
    expect(find.text('USB Gamepad'), findsOneWidget);
    expect(find.textContaining('Super Nintendo · 0079:0011'), findsOneWidget);

    await tester.tap(find.text('Exports'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write gamecontrollerdb.txt'));
    await tester.pump();
    final path = p.join(docs.path, 'Controller Lab', 'gamecontrollerdb.txt');
    expect(find.text('Wrote 1 to $path'), findsOneWidget);
    expect(File(path).readAsStringSync(), contains('USB Gamepad,a:b1'));
    await tester.ensureVisible(find.text('Write .cfg files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write .cfg files'));
    await tester.pump();
    expect(find.textContaining('USB Gamepad.cfg'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // settings save timer

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No mappings yet'), findsOneWidget);
    expect(lab.mappings!.items, isEmpty);
  });
}
