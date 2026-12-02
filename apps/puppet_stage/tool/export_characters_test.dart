// Writes Juno, Kei and Bo as .glb files (PS1 and clean looks) with every
// Puppet Stage move as an animation, plus their face pictures, for another
// engine (three.js): exports/characters/<name>/...
//
//   flutter test tool/export_characters_test.dart
//   (--dart-define=OUT=/some/dir  --dart-define=ONLY=Juno)
import 'dart:convert';
import 'dart:io';

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

import 'character_export.dart';
import 'character_readme.dart';

const _out = String.fromEnvironment(
  'OUT',
  defaultValue: '/home/user/Flutter-apps.-/exports/characters',
);
const _only = String.fromEnvironment('ONLY');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final summary = <String, CharacterExport>{};

  for (final spec in facetBaseSet) {
    if (_only.isNotEmpty && _only != spec.name) continue;
    test('export ${spec.name}', () async {
      final name = spec.name.toLowerCase();
      final dir = Directory('$_out/$name')..createSync(recursive: true);
      final sizes = <String, int>{};
      late List<BakeStats> stats;
      late List<FacetClip> clips;
      late double height;
      for (final look in FacetLook.values) {
        final model = FacetModel.build(spec, look);
        final actor = await FacetActor.build(spec, look);
        final baked = bakeAll(actor);
        actor.dispose();
        clips = baked.clips;
        stats = baked.stats;
        final info = exportFacetGlbInfo(model, clips: clips);
        File('${dir.path}/${name}_${look.name}.glb')
            .writeAsBytesSync(info.bytes);
        sizes['${name}_${look.name}.glb'] = info.bytes.length;
        height = (info.json['extras'] as Map)['height'] as double;

        // The face pictures.
        final faceDir = Directory('${dir.path}/faces/${look.name}')
          ..createSync(recursive: true);
        for (final f in faceDir.listSync()) {
          f.deleteSync();
        }
        final pngs = facePngs(model);
        var total = 0;
        pngs.forEach((file, bytes) {
          File('${faceDir.path}/$file').writeAsBytesSync(bytes);
          total += bytes.length;
        });
        sizes['faces/${look.name}/ (${pngs.length} PNGs)'] = total;
      }
      File('${dir.path}/clips.json').writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({for (final c in clips) c.name: c.extras})}\n',
      );
      File('${dir.path}/faces.json').writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(facesJson(spec))}\n',
      );
      summary[spec.name] = CharacterExport(
        name: spec.name,
        folder: name,
        height: height,
        sizes: sizes,
        clips: clips,
        stats: stats,
      );
      // ignore: avoid_print
      print('${spec.name}: ${sizes.entries.map((e) => '${e.key} ${e.value}')}');
    });
  }

  tearDownAll(() {
    if (_only.isNotEmpty || summary.length != facetBaseSet.length) return;
    File('$_out/README.md').writeAsStringSync(readmeText(summary));
    File('$_out/joint_map.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(jointMap)}\n',
    );
  });
}
