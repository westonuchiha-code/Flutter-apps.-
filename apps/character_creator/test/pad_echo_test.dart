// The owner's Wii U Pro on Windows, seen twice by SDL: once by position
// (SDL's own driver: the top button is north) and once by the letters on
// it (an Xbox-style driver: Nintendo's X, on top, is the Xbox pad's X,
// which is west). Y showed the camera and then shuffled on the next press;
// X shuffled and showed the camera; A also pressed B. The creator must see
// one button per press, through the real controller path.
import 'package:character_creator/src/home.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show pumpCreator;

class _TwoReadingsOfOnePad implements SdlGamepadApi {
  /// 3: the Xbox-style driver's copy (XBOX360), 5: SDL's Wii U Pro driver.
  final plugged = {3: 2, 5: 7};
  final held = <int, Set<int>>{};
  bool _new = true;

  /// The physical button at [position] (an SDL position: 0 bottom,
  /// 1 right, 2 left, 3 top), as both readings report it.
  void press(int? position) {
    held.clear();
    if (position == null) return;
    // By the letters: B (bottom) is the Xbox B (right), A (right) the
    // Xbox A (bottom), Y (left) the Xbox Y (top), X (top) the Xbox X.
    const byLetter = {0: 1, 1: 0, 2: 3, 3: 2};
    held[5] = {position};
    held[3] = {byLetter[position]!};
  }

  @override
  bool init(Map<String, String> hints) => true;
  @override
  bool update() {
    final n = _new;
    _new = false;
    return n;
  }

  @override
  List<int> gamepads() => plugged.keys.toList();
  @override
  bool open(int id) => true;
  @override
  void close(int id) {}
  @override
  int type(int id) => plugged[id] ?? 0;
  // No vendor/product ids: the echo backstop alone keeps one press one
  // button (the raw-Wii rule needs SDL's ids; see pad_input's sdl_test).
  @override
  int vendor(int id) => 0;
  @override
  int product(int id) => 0;
  @override
  bool button(int id, int button) => held[id]?.contains(button) ?? false;
  @override
  int axis(int id, int axis) => 0;
  @override
  String name(int id) => 'pad $id';
  @override
  String get version => '3.4.0';
  @override
  String lastError() => '';
  @override
  void quit() {}
}

void main() {
  testWidgets('Wii U Pro seen twice: Y is the camera, never a shuffle', (
    tester,
  ) async {
    final sdl = _TwoReadingsOfOnePad();
    PadInput.instance = PadInput(
      sources: [SdlPadSource(load: () => sdl)],
      isActive: () => true,
    );
    addTearDown(() => PadInput.instance = null);
    await pumpCreator(tester, cat: 2);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final start = home.ctl.design.toJson().toString();

    Future<void> tap(int position) async {
      sdl.press(position);
      await tester.pump(GamepadInput.tick);
      sdl.press(null);
      await tester.pump(GamepadInput.tick * 2);
    }

    // Y (top): camera on, camera off, camera on; nothing shuffled.
    for (final on in [true, false, true]) {
      await tap(3);
      expect(home.camMode, on);
      expect(home.ctl.design.toJson().toString(), start, reason: 'shuffled');
    }
    await tap(3);
    expect(home.camMode, isFalse);
    // X (left): a shuffle, and no camera.
    await tap(2);
    expect(home.camMode, isFalse);
    expect(home.ctl.design.toJson().toString(), isNot(start));
    // Let the reader's timer go with the screen.
    await tester.pumpWidget(const SizedBox());
  });
}
