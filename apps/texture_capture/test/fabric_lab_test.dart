import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:texture_capture/src/engine/fabric_lab.dart';
import 'package:texture_capture/src/engine/formats.dart';
import 'package:texture_capture/src/engine/metal_lab.dart';
import 'package:texture_capture/src/engine/pic.dart';

Fabric _fabric(String kind, {List<(int, int)>? sett, List<int>? pal}) {
  final master = Pic(256, 256);
  for (var i = 0; i < master.px.length; i++) {
    master.px[i] = rgb(60 + i % 90, 70 + i % 70, 80 + i % 50);
  }
  return Fabric(
    FabricSpec(
      photo: 0,
      name: kind,
      kind: kind,
      cx: .5,
      cy: .3,
      side: .2,
      sett: sett,
      pal: pal,
    ),
    master,
    [for (var i = 0; i < 5; i++) rgb(30 + i * 40, 30 + i * 35, 40 + i * 30)],
    0,
  );
}

void main() {
  test('every fabric kind redraws as a seamless tile', () {
    for (final k in [
      'knit',
      'knit_rib',
      'rib',
      'fleece',
      'sherpa',
      'twill',
      'twill_soft',
      'jersey_twill',
      'denim',
      'jersey',
      'jersey_light',
      'brushed',
      'taffeta',
      'crinkle',
      'mesh',
      'pointelle',
      'foam',
      'webbing',
      'plastic',
      'houndstooth',
    ]) {
      final t = renderRecipe(_fabric(k), 32);
      expect(t.width, 32, reason: k);
      // Wrapping: the pixel after the last column matches how the first
      // column continues, so the tile's edge difference is no bigger than
      // its typical neighbour difference (loosely).
      var edge = 0.0, inner = 0.0;
      for (var y = 0; y < 32; y++) {
        edge += (lumaOf(t.px[y * 32]) - lumaOf(t.px[y * 32 + 31])).abs();
        inner += (lumaOf(t.px[y * 32 + 15]) - lumaOf(t.px[y * 32 + 16])).abs();
      }
      expect(edge, lessThan(inner + 32 * 70), reason: k);
    }
  });

  test('pointelle has holes, others do not', () {
    expect(
      renderRecipe(_fabric('pointelle'), 32).px.any((c) => c >> 24 == 0),
      isTrue,
    );
    expect(
      renderRecipe(_fabric('knit'), 32).px.any((c) => c >> 24 == 0),
      isFalse,
    );
  });

  test('plaid weave follows its sett and thin bands stay solid', () {
    final f = _fabric(
      'plaid',
      pal: [rgb(200, 0, 0), rgb(0, 0, 200), rgb(0, 200, 0)],
      sett: [(0, 15), (2, 1), (0, 16)],
    );
    final t = renderRecipe(f, 32);
    // Column 15 is the 1-thread green band: solid green-ish down its length
    // where the weft is not itself green.
    var green = 0;
    for (var y = 0; y < 32; y++) {
      if (gOf(t.px[y * 32 + 15]) > 150) green++;
    }
    expect(green, greaterThan(28));
  });

  test('colourways keep alpha and change colour', () {
    final p = Pic(4, 4, Uint32List(16)..fillRange(0, 16, rgb(90, 90, 90)));
    p.px[3] = 0;
    final r = recolor(p, colourways.first);
    expect(r.px[3], 0);
    expect(r.px[0], isNot(p.px[0]));
  });

  test('formats keep holes through the 4-bit CLUT', () {
    final f = _fabric('pointelle');
    final t = f.redraw(32, format: clut4ps1);
    expect(t.px.any((c) => c >> 24 == 0), isTrue);
    expect(
      {
        for (final c in t.px)
          if (c >> 24 != 0) c,
      }.length,
      lessThanOrEqualTo(16),
    );
  });

  test('metal ramps run dark to light with a glint on top', () {
    final tex = Pic(64, 64);
    for (var i = 0; i < tex.px.length; i++) {
      tex.px[i] = rgb(80 + i % 100, 70 + i % 90, 40 + i % 60);
    }
    final m = Metal.build(tex, metalSpecs.first);
    expect(m.ramp.length, 6);
    expect(lumaOf(m.ramp[5]), greaterThan(lumaOf(m.ramp[0])));
    final shaded = shadeHardware(hardware.first, m, m.redraw(16));
    expect(shaded.px.any((c) => c >> 24 == 0), isTrue); // corners are empty
    expect(shaded.px.any((c) => c == m.ramp[5]), isTrue); // has a glint
  });
}
