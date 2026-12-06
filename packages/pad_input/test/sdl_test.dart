import 'package:flutter_test/flutter_test.dart';
import 'package:pad_input/pad_input.dart';

import 'fakes.dart';

/// SDL3 with no hardware: tests plug in pads and set their state.
class FakeSdl implements SdlGamepadApi {
  bool initOk = true;
  Map<String, String>? hints;
  bool quitted = false;
  bool changed = false;
  final Map<int, int> plugged = {}; // id -> SDL_GamepadType
  final Set<int> opened = {};
  final Map<int, Set<int>> held = {};
  final Map<int, Map<int, int>> axes = {};

  @override
  bool init(Map<String, String> hints) {
    this.hints = hints;
    return initOk;
  }

  @override
  bool update() {
    final c = changed;
    changed = false;
    return c;
  }

  @override
  List<int> gamepads() => plugged.keys.toList();

  @override
  bool open(int id) => opened.add(id);

  @override
  void close(int id) => opened.remove(id);

  @override
  int type(int id) => plugged[id] ?? 0;

  @override
  bool button(int id, int button) => held[id]?.contains(button) ?? false;

  @override
  int axis(int id, int axis) => axes[id]?[axis] ?? 0;

  @override
  String name(int id) => 'pad $id';

  @override
  String get version => '3.4.20';

  @override
  String lastError() => 'nope';

  @override
  void quit() => quitted = true;
}

void main() {
  group('sdlPadPressed', () {
    Set<PadButton> press(Set<int> buttons, [Map<int, int> axes = const {}]) =>
        sdlPadPressed(button: buttons.contains, axis: (a) => axes[a] ?? 0);

    test('face buttons are positional: south is confirm', () {
      expect(press({0}), {PadButton.south});
      expect(press({1}), {PadButton.east});
      expect(press({2}), {PadButton.west});
      expect(press({3}), {PadButton.north});
    });

    test('the rest of the buttons', () {
      expect(press({4, 6}), {PadButton.select, PadButton.start});
      expect(press({7, 8}), {PadButton.l3, PadButton.r3});
      expect(press({9, 10}), {PadButton.l1, PadButton.r1});
      expect(press({11}), {PadButton.up});
      expect(press({12}), {PadButton.down});
      expect(press({13}), {PadButton.left});
      expect(press({14}), {PadButton.right});
      expect(press({5, 15, 16, 20}), isEmpty, reason: 'guide, extras unused');
    });

    test('triggers past the threshold are L2 / R2', () {
      expect(press({}, {sdlAxisLeftTrigger: 5000}), isEmpty);
      expect(press({}, {sdlAxisLeftTrigger: 20000}), {PadButton.l2});
      expect(press({}, {sdlAxisRightTrigger: 32767}), {PadButton.r2});
    });

    test('the left stick is a direction (SDL: down is positive)', () {
      expect(press({}, {sdlAxisLeftY: -30000}), {PadButton.up});
      expect(press({}, {sdlAxisLeftY: 30000}), {PadButton.down});
      expect(press({}, {sdlAxisLeftX: -30000}), {PadButton.left});
      expect(press({}, {sdlAxisLeftX: 30000}), {PadButton.right});
      expect(press({}, {sdlAxisLeftX: 8000, sdlAxisLeftY: -8000}), isEmpty);
    });
  });

  test('sdlPadAxes: right stick up is positive, triggers 0..1', () {
    final a = sdlPadAxes(
      (x) => switch (x) {
        sdlAxisRightX => 32767,
        sdlAxisRightY => -32768,
        sdlAxisLeftTrigger => 32767,
        _ => 0,
      },
    );
    expect(a.rx, 1);
    expect(a.ry, 1);
    expect(a.lt, 1);
    expect(a.rt, 0);
    expect(sdlPadAxes((_) => 0).idle, isTrue);
  });

  test('sdlPadKind: PS3/PS4/PS5 are PlayStation, the rest Xbox', () {
    expect(sdlPadKind(4), PadKind.playstation);
    expect(sdlPadKind(5), PadKind.playstation);
    expect(sdlPadKind(6), PadKind.playstation);
    for (final t in [0, 1, 2, 3, 7, 10, 11, 12]) {
      expect(sdlPadKind(t), PadKind.xbox);
    }
  });

  group('SdlPadSource', () {
    test('sets the hints, opens pads as they come and go', () {
      final sdl = FakeSdl();
      final logs = <String>[];
      final source = SdlPadSource(load: () => sdl, log: logs.add);
      expect(source.open(), isTrue);
      expect(sdl.hints!['SDL_JOYSTICK_HIDAPI_WII'], '1');
      expect(sdl.hints!['SDL_JOYSTICK_HIDAPI_PS3'], '1');
      expect(sdl.hints!['SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS'], '1');

      sdl.plugged[7] = 5; // a DualShock 4
      sdl.changed = true;
      final pressed = <PadButton>{};
      expect(source.read(false, pressed), isNull);
      expect(sdl.opened, {7});
      expect(source.count(), (sony: 1, others: 0));

      sdl.held[7] = {0};
      expect(source.read(false, pressed), PadKind.playstation);
      expect(pressed, {PadButton.south});

      sdl.plugged[9] = 7; // a Switch-style pad (Wii U Pro through SDL)
      source.read(true, {});
      // (Later than an echo would come: a second player.)
      for (var i = 0; i < SdlPadSource.echoReads; i++) {
        source.read(false, {});
      }
      expect(source.count(), (sony: 1, others: 1));
      sdl.held[9] = {13};
      final both = <PadButton>{};
      source.read(false, both);
      expect(both, {PadButton.south, PadButton.left});

      sdl.plugged.remove(7);
      sdl.changed = true;
      source.read(false, {});
      expect(sdl.opened, {9});
      expect(source.count(), (sony: 0, others: 1));

      sdl.axes[9] = {sdlAxisRightX: 32767};
      source.read(false, {});
      expect(source.axes()!.rx, 1);

      source.close();
      expect(sdl.quitted, isTrue);
    });

    // The owner's Wii U Pro on Windows: Y (the top button) showed the
    // camera and then shuffled, X shuffled and showed the camera. One pad
    // seen twice, once by position (SDL's own driver: top = north) and
    // once by the letters on it (an Xbox-style driver: Nintendo's X, on
    // top, becomes the Xbox X, which is west), presses both at once.
    group('one pad seen twice', () {
      late FakeSdl sdl;
      late SdlPadSource source;
      final logs = <String>[];
      setUp(() {
        logs.clear();
        sdl = FakeSdl()
          ..plugged[3] =
              2 // the Xbox-style driver's copy (XBOX360)
          ..plugged[5] =
              7 // SDL's own Wii U Pro driver
          ..changed = true;
        source = SdlPadSource(load: () => sdl, log: logs.add)..open();
        source.read(false, {});
      });

      Set<PadButton> tap(Map<int, Set<int>> held) {
        sdl.held
          ..clear()
          ..addAll(held);
        final p = <PadButton>{};
        source.read(false, p);
        return p;
      }

      test('the top button is north only, every time', () {
        for (var i = 0; i < 3; i++) {
          expect(
            tap({
              5: {3},
              3: {2},
            }),
            {PadButton.north},
          );
          expect(tap({}), isEmpty);
        }
        // The bottom one: south only (not also east, back).
        expect(
          tap({
            5: {0},
            3: {1},
          }),
          {PadButton.south},
        );
        expect(logs.where((l) => l.contains('echo')), hasLength(1));
      });

      test('an echo a read later is ignored until it is let go', () {
        expect(
          tap({
            5: {3},
          }),
          {PadButton.north},
        );
        expect(
          tap({
            5: {3},
            3: {2},
          }),
          {PadButton.north},
        );
        // The real press let go first: the echo still held stays quiet.
        expect(
          tap({
            3: {2},
          }),
          isEmpty,
        );
        expect(tap({}), isEmpty);
        // A slow echo after a quick tap.
        expect(
          tap({
            5: {2},
          }),
          {PadButton.west},
        );
        expect(tap({}), isEmpty);
        expect(
          tap({
            3: {3},
          }),
          isEmpty,
        );
        expect(tap({}), isEmpty);
      });

      test('a second pad used later still works', () {
        expect(
          tap({
            5: {0},
          }),
          {PadButton.south},
        );
        expect(tap({}), isEmpty);
        for (var i = 0; i < SdlPadSource.echoReads; i++) {
          tap({});
        }
        expect(
          tap({
            3: {1},
          }),
          {PadButton.east},
        );
      });

      test('through GamepadInput: one press, one button', () {
        final got = <PadButton>[];
        final input = GamepadInput(
          onButton: got.add,
          isActive: () => true,
          sources: [source],
        )..start();
        for (var i = 0; i < 2; i++) {
          sdl.held
            ..clear()
            ..addAll({
              5: {3},
              3: {2},
            });
          input.poll();
          sdl.held.clear();
          input.poll();
        }
        expect(got, [PadButton.north, PadButton.north]);
        input.stop();
      });
    });

    test('does not open when SDL3 is missing or fails to start', () {
      expect(SdlPadSource(load: () => null).open(), isFalse);
      expect(
        SdlPadSource(load: () => FakeSdl()..initOk = false).open(),
        isFalse,
      );
      expect(
        SdlPadSource(load: () => throw StateError('boom')).open(),
        isFalse,
      );
    });

    test('the real loader fails quietly where SDL3 is not installed', () {
      final source = SdlPadSource();
      final opened = source.open();
      // This container has no SDL3; a machine that has it may open it.
      if (opened) source.close();
      expect(source.read(true, {}), isNull);
    });
  });

  group('FirstWorkingPadSource', () {
    test('reads only the first source that opens', () {
      final sdl = FakeAxesSource()..held = {PadButton.south};
      final old = FakeSource()..held = {PadButton.west};
      final first = FirstWorkingPadSource([sdl, old]);
      expect(first.open(), isTrue);
      expect(old.opened, isFalse, reason: 'never opened: no double reads');
      final pressed = <PadButton>{};
      first.read(false, pressed);
      expect(pressed, {PadButton.south});
      sdl.pushed = const PadAxes(rx: 0.5);
      expect(first.axes()!.rx, 0.5);
      first.close();
      expect(sdl.closed, isTrue);
    });

    test('falls back when the first cannot open', () {
      final sdl = FakeSource(available: false);
      final old = FakeSource()..held = {PadButton.west};
      final first = FirstWorkingPadSource([sdl, old]);
      expect(first.open(), isTrue);
      expect(first.used, old);
      final pressed = <PadButton>{};
      first.read(false, pressed);
      expect(pressed, {PadButton.west});
      expect(first.axes(), isNull);
      expect(
        FirstWorkingPadSource([FakeSource(available: false)]).open(),
        isFalse,
      );
    });
  });

  group('WindowsPadSource double reads', () {
    const sony = 0x054C, microsoft = 0x045E, nintendo = 0x057E;

    test('with XInput in use, every non-Sony joystick is skipped', () {
      for (final maker in [microsoft, nintendo, 0, 0x2DC8]) {
        expect(
          WindowsPadSource.skipJoystick(maker: maker, xinputActive: true),
          isTrue,
        );
        expect(
          WindowsPadSource.skipJoystick(maker: maker, xinputActive: false),
          isFalse,
        );
      }
      expect(
        WindowsPadSource.skipJoystick(maker: sony, xinputActive: true),
        isFalse,
      );
    });

    test('counts skipped joysticks once', () {
      expect(WindowsPadSource.countPads(xinput: 1, makers: [nintendo]), (
        sony: 0,
        others: 1,
      ));
      expect(WindowsPadSource.countPads(xinput: 1, makers: [sony, microsoft]), (
        sony: 1,
        others: 1,
      ));
      expect(WindowsPadSource.countPads(xinput: 0, makers: [sony, nintendo]), (
        sony: 1,
        others: 1,
      ));
    });
  });
}
