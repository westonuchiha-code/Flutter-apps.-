import 'package:flutter_test/flutter_test.dart';
import 'package:pad_input/pad_input.dart';

import 'fakes.dart';

void main() {
  test('sticks have a dead zone and reach full travel', () {
    expect(PadAxes.stick(3000, 32767), 0);
    expect(PadAxes.stick(32767, 32767), 1);
    expect(PadAxes.stick(-32767, 32767), -1);
    expect(PadAxes.stick(20000, 32767), closeTo(0.49, 0.02));
    expect(PadAxes.trigger(10, 255), 0);
    expect(PadAxes.trigger(255, 255), 1);
  });

  test('Linux pads: right stick on axes 3 and 4, triggers rest low', () {
    expect(linuxPadAxes(const {}, sony: false).idle, isTrue);
    final a = linuxPadAxes(const {
      3: 32767,
      4: -32767,
      2: -32767,
      5: 32767,
    }, sony: false);
    expect(a.rx, 1);
    expect(a.ry, 1); // up
    expect(a.lt, 0);
    expect(a.rt, 1);
  });

  test('Windows joysticks: Z and R are the right stick', () {
    final a = WindowsPadSource.joystickAxes(z: 65535, r: 65535);
    expect(a.rx, closeTo(1, 0.001));
    expect(a.ry, closeTo(-1, 0.001)); // down
    expect(WindowsPadSource.joystickAxes(z: 32767, r: 32767).idle, isTrue);
  });

  test('the reader passes on the pad pushed furthest, only in front', () {
    final a = FakeAxesSource(), b = FakeAxesSource();
    var front = true;
    final pad = GamepadInput(
      onButton: (_) {},
      isActive: () => front,
      sources: [a, b, FakeSource()],
    )..start();
    addTearDown(pad.stop);
    pad.poll();
    expect(pad.axes.idle, isTrue);
    a.pushed = const PadAxes(rx: 0.3);
    b.pushed = const PadAxes(ry: -0.8, rt: 0.2);
    pad.poll();
    expect(pad.axes.ry, -0.8);
    front = false;
    pad.poll();
    expect(pad.axes.idle, isTrue);
  });

  group('the left stick off the d-pad (leftStickAsDpad = false)', () {
    tearDown(() => leftStickAsDpad = true);

    test('no source turns it into directions, the d-pad still does', () {
      leftStickAsDpad = false;
      // SDL: left stick hard up; then the d-pad up.
      expect(
        sdlPadPressed(button: (_) => false, axis: (a) => a == 1 ? -32767 : 0),
        isEmpty,
      );
      expect(sdlPadPressed(button: (b) => b == 11, axis: (_) => 0), {
        PadButton.up,
      });
      // Linux joystick: axis 1 is the stick, axis 7 the d-pad.
      expect(linuxPadPressed({}, {1: -32767}, sony: false), isEmpty);
      expect(linuxPadPressed({}, {7: -32767}, sony: false), {PadButton.up});
      // winmm: the stick pushed right, the hat centred.
      expect(
        WindowsPadSource.joystickPressed(
          buttons: 0,
          pov: 0xFFFF,
          x: 65535,
          y: 32767,
        ),
        isEmpty,
      );
      leftStickAsDpad = true;
      expect(
        sdlPadPressed(button: (_) => false, axis: (a) => a == 1 ? -32767 : 0),
        {PadButton.up},
      );
    });

    test('the left stick is read as amounts, up and right positive', () {
      final sdl = sdlPadAxes((a) => a == 0 ? 32767 : (a == 1 ? -32767 : 0));
      expect(sdl.lx, 1);
      expect(sdl.ly, 1);
      final linux = linuxPadAxes({0: -32767, 1: 32767}, sony: false);
      expect(linux.lx, -1);
      expect(linux.ly, -1);
      final joy = WindowsPadSource.joystickAxes(x: 65535, y: 0);
      expect(joy.lx, closeTo(1, 0.01));
      expect(joy.ly, closeTo(1, 0.01));
      expect(joy.rx, 0);
      // (Inside the dead zone: nothing.)
      expect(sdlPadAxes((a) => a == 0 ? 5000 : 0).lx, 0);
      expect(const PadAxes(ly: -0.5).amount, 0.5);
      expect(const PadAxes(lx: 0.2).idle, isFalse);
    });
  });
}
