import 'dart:ui' as ui;

import 'package:character_creator/src/backdrops/backdrop.dart';
import 'package:character_creator/src/backdrops/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the setting lists every backdrop, in order', () {
    expect(backdropSetting.choices, {
      for (final b in Backdrop.values) b.name: b.label,
    });
    expect(backdropSetting.defaultValue, Backdrop.dark.name);
    // The two it always had still load; anything unknown is Dark.
    expect(Backdrop.named('dark'), Backdrop.dark);
    expect(Backdrop.named('light'), Backdrop.light);
    expect(Backdrop.named('nope'), Backdrop.dark);
    expect(Backdrop.named(null), Backdrop.dark);
  });

  test('stepping goes through them all and wraps', () {
    var b = Backdrop.dark;
    final seen = <Backdrop>{};
    for (var i = 0; i < Backdrop.values.length; i++) {
      seen.add(b);
      b = b.step(1);
    }
    expect(seen, Backdrop.values.toSet());
    expect(b, Backdrop.dark);
    expect(Backdrop.dark.step(-1), Backdrop.values.last);
  });

  test('only the studio backdrops have no painted art', () {
    for (final b in Backdrop.values) {
      expect(
        b.art == null,
        b == Backdrop.dark || b == Backdrop.light,
        reason: b.name,
      );
    }
  });

  test('the plates are painted in steps of width', () {
    expect(BackdropCache.widthFor(const ui.Size(1920, 1080)), 480);
    expect(BackdropCache.widthFor(const ui.Size(1921, 1080)), 504);
    expect(BackdropCache.widthFor(const ui.Size(100, 1000)), 120);
    expect(BackdropCache.widthFor(const ui.Size(9000, 100)), 960);
    expect(BackdropCache.widthFor(ui.Size.zero), 480);
  });

  testWidgets('every backdrop paints, wide, square and narrow', (tester) async {
    await tester.runAsync(() async {
      for (final b in Backdrop.values) {
        for (final size in const [
          ui.Size(640, 360),
          ui.Size(400, 400),
          ui.Size(200, 420),
        ]) {
          // Before its plates are there (the wash), and with them.
          for (final ready in [false, true]) {
            if (ready) await BackdropCache.instance.ensure(b, size, 270);
            final rec = ui.PictureRecorder();
            paintBackdrop(ui.Canvas(rec), size, b, t: 3.7);
            final pic = rec.endRecording();
            final img = await pic.toImage(64, 36);
            final px = (await img.toByteData())!;
            // (Something was painted everywhere.)
            expect(px.getUint8(3), 255, reason: '${b.name} $size');
            img.dispose();
            pic.dispose();
          }
          final plates = BackdropCache.instance.plates(b, size, 270);
          expect(plates?.ready ?? true, isTrue, reason: b.name);
          if (plates != null) expect(plates.size.height, designHeight);
        }
      }
      BackdropCache.instance.clear();
    });
  });
}
