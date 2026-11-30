import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';
import 'package:test/test.dart';

Canvas blank() => Canvas(Uint32List(48 * 32), 48, 32);

void main() {
  const path = <BrushPoint>[(6, 20), (14, 10), (24, 24), (40, 12)];

  test('stroke() is deterministic for every tool and draws something', () {
    for (final t in [
      ArtTool.brush,
      ArtTool.hatch,
      ArtTool.crayon,
      ArtTool.stamp,
    ]) {
      Uint32List run(int seed) {
        final c = blank();
        ArtSettings().stroke(c, t, path, 0xFF000000, 0xFFFF77A8, seed);
        return c.pixels;
      }

      expect(run(2), run(2), reason: t.label);
      expect(run(2).where((v) => v != 0), isNotEmpty, reason: t.label);
    }
  });

  test('echo tool draws nothing through stroke()', () {
    final c = blank();
    ArtSettings().stroke(c, ArtTool.echo, path, 1, 2, 1);
    expect(c.pixels.every((v) => v == 0), isTrue);
  });

  test('controls edit the settings and reset() restores them', () {
    final a = ArtSettings();
    for (final t in ArtTool.values) {
      for (final ctl in a.controls(t)) {
        switch (ctl) {
          case ArtSlider():
            ctl.set(ctl.max);
            expect(ctl.get(), ctl.max);
            expect(ctl.unit.show(ctl.max), isNotEmpty);
          case ArtSwitch():
            ctl.set(true);
            expect(ctl.get(), isTrue);
          case ArtChoice():
            ctl.set(ctl.options.length - 1);
            expect(ctl.get(), ctl.options.length - 1);
          case ArtNote():
            expect(ctl.text, isNotEmpty);
          case ArtSwatches():
            expect(ctl.colors, isNotEmpty);
            ctl.pick(ctl.colors.first);
            expect(ctl.selected(), isNotNull);
        }
      }
    }
    expect(a.width, 24);
    a.reset();
    expect(a.width, 4);
    expect(a.echo, isFalse);
    expect(a.stamp, DoodleKind.star);
  });

  test('echo controls appear only when the echo is on', () {
    final a = ArtSettings();
    final off = a.controls(ArtTool.brush).length;
    a.echo = true;
    expect(a.controls(ArtTool.brush).length, off + 3);
  });
}
