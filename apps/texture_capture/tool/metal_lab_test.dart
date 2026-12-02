// Metal Lab: photo textures of metal -> tiny PS1 tiles, shine ramps and
// tiny hardware, with a sheet.
//
//   METAL_TEXTURES=<folder of metal photos> METAL_OUT=<dir> \
//   flutter test tool/metal_lab_test.dart
//
// The textures are only read. Writes <out>/sheet_metals.png and
// <out>/tiles/metal_<name>_{A,B}_{8,16,64}.png, <name>_ramp.png and
// <name>_<shape>_{tiny,clean}.png.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:texture_capture/src/engine/fabric_lab.dart';
import 'package:texture_capture/src/engine/fabric_sheets.dart';
import 'package:texture_capture/src/engine/metal_lab.dart';
import 'package:texture_capture/src/engine/pic.dart';

/// [name] under folder [dir] (uri resolution: no hard-coded separators).
String _at(String dir, String name) =>
    Directory(dir).uri.resolve(name).toFilePath();

void main() {
  final env = Platform.environment;
  test('metal lab', timeout: Timeout.none, () {
    final dir = env['METAL_TEXTURES'];
    if (dir == null) return;
    final out = env['METAL_OUT'] ?? Directory.systemTemp.path;
    Directory(_at(out, 'tiles')).createSync(recursive: true);
    void save(String name, Pic pic) =>
        File(_at(out, 'tiles/$name.png')).writeAsBytesSync(encodePng(pic));

    final metals = <Metal>[
      for (final s in metalSpecs)
        if (File(_at(dir, s.file)).existsSync())
          Metal.build(decodePhoto(File(_at(dir, s.file)).readAsBytesSync()), s),
    ];
    const rowH = 150;
    final sheet = Sheet(1900, metals.length * rowH + 70);
    sheet.text(
      'Metals: tiny PS1 tiles, shine ramps and hardware',
      14,
      8,
      big: true,
    );
    sheet.text(
      'texture | shine ramp (shadow..glint) | photo tile 8, 16 (4-bit CLUT) | redrawn 8, 16 | clean 64 | tiny hardware 1:1 | 4x | clean (6x, smooth)',
      14,
      38,
    );
    for (var i = 0; i < metals.length; i++) {
      final m = metals[i], y0 = 66 + i * rowH;
      sheet.fillRect(6, y0 - 2, 1888, rowH - 4, 0xFF262930);
      sheet.text(m.name, 12, y0 + 2);
      if (m.spec.note.isNotEmpty) {
        sheet.text(
          m.spec.note.length > 22
              ? '${m.spec.note.substring(0, 22)}..'
              : m.spec.note,
          12,
          y0 + 20,
          color: 0xFF9AA0AA,
        );
      }
      var x = 190;
      sheet.blit(resizeTile(m.master, 96, 96), x, y0 + 4);
      x += 104;
      sheet.swatches(m.ramp, x, y0 + 4, 18, 96);
      x += 6 * 18 + 8;
      final a8 = m.direct(8),
          a16 = m.direct(16),
          b8 = m.redraw(8),
          b16 = m.redraw(16);
      final b64 = m.redraw(64), a64 = m.direct(64);
      sheet.blit(a8, x, y0 + 4, k: 6);
      x += 54;
      sheet.blit(a16, x, y0 + 4, k: 4);
      x += 70;
      sheet.blit(b8, x, y0 + 4, k: 6);
      x += 54;
      sheet.blit(b16, x, y0 + 4, k: 4);
      x += 70;
      sheet.blit(b64, x, y0 + 4, k: 2);
      x += 136;
      for (final e in {
        'A_8': a8,
        'A_16': a16,
        'B_8': b8,
        'B_16': b16,
        'B_64': b64,
        'A_64': a64,
      }.entries) {
        save('metal_${m.name}_${e.key}', e.value);
      }
      save('metal_${m.name}_ramp', Pic(6, 1, Uint32List.fromList(m.ramp)));
      // hardware: grain from the redrawn 16 tile (tiny) / 64 tile (clean)
      var hx = x, cx = x + 120;
      var zx = x + 120 + 380;
      var rowY = y0 + 6;
      for (final h in hardware) {
        final tiny = shadeHardware(h, m, b16),
            clean = shadeHardware(h, m, b64, scale: 6);
        sheet.blit(tiny, hx, rowY);
        sheet.blit(tiny, cx, y0 + 4, k: 4);
        sheet.blit(clean, zx, y0 + 4);
        save('metal_${m.name}_${h.name.replaceAll(' ', '_')}_tiny', tiny);
        save('metal_${m.name}_${h.name.replaceAll(' ', '_')}_clean', clean);
        hx += 0;
        rowY += tiny.height + 2;
        cx += tiny.width * 4 + 6;
        zx += clean.width + 6;
        if (rowY > y0 + 140) rowY = y0 + 6;
      }
    }
    File(_at(out, 'sheet_metals.png')).writeAsBytesSync(encodePng(sheet.pic));
  });
}
