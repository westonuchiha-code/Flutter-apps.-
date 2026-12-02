// Draws every print with pixel_kit and writes, per print:
//   <id>.pixel_sprite.json        the Pixel Forge sprite (PS1 size)
//   <id>.png                      the same as a PNG
//   <id>_clean.pixel_sprite.json  the 4x "clean" version (more detail)
//   <id>_clean.png
// plus prints.json (palettes, roles, notes) and prints_sheet.png.
//
//   dart run tool/prints/bin/make_prints.dart [--out DIR] [id ...]
import 'dart:convert';
import 'dart:io';

import 'package:pixel_kit/pixel_kit.dart';
import 'package:prints_maker/prints.dart';

void main(List<String> args) {
  var out = 'tool/prints/out';
  final ids = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--out') {
      out = args[++i];
    } else {
      ids.add(args[i]);
    }
  }
  Directory(out).createSync(recursive: true);
  final chosen = [
    for (final d in allPrints)
      if (ids.isEmpty || ids.contains(d.id)) d,
  ];
  final manifest = <String, Object?>{};
  for (final d in chosen) {
    for (final clean in [false, true]) {
      final sp = d.sprite(clean: clean);
      final stem = '$out/${d.id}${clean ? '_clean' : ''}';
      File(
        '$stem.pixel_sprite.json',
      ).writeAsStringSync(jsonEncode(sp.toJson()));
      File('$stem.png').writeAsBytesSync(spriteToPng(sp));
    }
    final lo = d.sprite(clean: false), hi = d.sprite(clean: true);
    manifest[d.id] = {
      'title': d.title,
      'catalog': d.catalog,
      'kind': d.kind,
      'size': [d.width, d.height],
      'cleanSize': [
        d.width * PrintDesign.cleanScale,
        d.height * PrintDesign.cleanScale,
      ],
      'bestOn': d.bestOn,
      'colorsPs1': lo.usedColors().length,
      'colorsClean': hi.usedColors().length,
      'palette': [
        for (final i in d.inks)
          {
            'name': i.name,
            'hex': '#${i.rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}',
            'role': i.role,
          },
      ],
      'notes': d.notes,
    };
    stdout.writeln(
      '${d.id}: ${lo.usedColors().length} / ${hi.usedColors().length} colours',
    );
  }
  if (ids.isEmpty) {
    File(
      '$out/prints.json',
    ).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(manifest));
  }
  File('$out/prints_sheet.png').writeAsBytesSync(contactSheet(chosen).png());
  stdout.writeln('wrote $out');
}
