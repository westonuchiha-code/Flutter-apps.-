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
}
