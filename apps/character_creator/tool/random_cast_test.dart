// A cast of randomised characters exported as .glb (plus each design's
// JSON), for other projects to use:
//   flutter test tool/random_cast_test.dart
// COUNT=30 OUT=exports/random_cast SEED=1000 (the defaults).
import 'dart:convert';
import 'dart:io';

import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _names = [
  'Ash',
  'Bree',
  'Cato',
  'Dex',
  'Elio',
  'Fern',
  'Gus',
  'Hana',
  'Iggy',
  'Jules',
  'Kit',
  'Lark',
  'Milo',
  'Nova',
  'Otis',
  'Pip',
  'Quinn',
  'Rue',
  'Sol',
  'Tavi',
  'Uma',
  'Vex',
  'Wren',
  'Xan',
  'Yuki',
  'Zed',
  'Bo',
  'Cass',
  'Dot',
  'Ezra',
  'Fitz',
  'Gem',
  'Hux',
  'Ivy',
  'Jax',
  'Kai',
  'Lux',
  'Moss',
];

void main() {
  test('random cast', () {
    final env = Platform.environment;
    final count = int.parse(env['COUNT'] ?? '30');
    final seed = int.parse(env['SEED'] ?? '1000');
    final out = Directory(env['OUT'] ?? 'exports/random_cast')
      ..createSync(recursive: true);
    final base = facetBaseDesigns.first;
    final index = <Map<String, Object?>>[];
    var s = seed;
    for (var i = 0; i < count; i++) {
      CharacterDesign d;
      do {
        d = shuffle(base, Shuffle.all, ++s);
      } while (d.validate().isNotEmpty);
      final name = _names[i % _names.length];
      d = d.copyWith(name: name);
      final file =
          '${(i + 1).toString().padLeft(2, '0')}_${name.toLowerCase()}';
      final glb = facetGlbJob((d.toJson(), FacetLook.ps1.index));
      File(p.join(out.path, '$file.glb')).writeAsBytesSync(glb);
      File(p.join(out.path, '$file.character.json')).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(d.toJson()),
      );
      index.add({
        'name': name,
        'glb': '$file.glb',
        'seed': s,
        'bytes': glb.length,
      });
    }
    File(p.join(out.path, 'index.json'))
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(index));
    expect(index.length, count);
  });
}
