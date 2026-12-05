// A cast of characters built the way the owner builds them: controller
// presses alone, every page, every row, every kind of option, reached
// through grids, the d-pad, the colour mixer, shuffles with undo and
// redo, and saved and loaded back. Every press is logged and checked
// against pictures of the character (see test/cast/cast_harness.dart).
//
//   flutter test tool/build_cast_test.dart
//   ONLY=3,7 (just those, by number)  OUT=exports/built_cast (the default)
//
// Writes, for each character, NN_name.glb, NN_name.character.json and
// NN_name.inputs.txt (every press), and summary.md (every BROKEN press,
// rows never used), contact_sheet.png and broken/*.png (the before and
// after pictures of each BROKEN press: front, back, face).
import 'dart:convert';
import 'dart:io';

import 'package:character_creator/src/render.dart';
import 'package:engine3d/engine3d.dart' show TextureCache;
import 'package:material_ui/material_ui.dart' show Size;
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../test/cast/cast_harness.dart';

/// The cast: each body type in many outfits, the same items on other
/// bodies and with other clothes, numbers to both ends, every colour.
const cast = <Persona>[
  Persona(
    'Ivy',
    'Juno',
    seed: 11,
    bias: 1,
    steps: 6,
    outfit: 0,
    hue: 330,
    prefs: {
      'Top': 'cropped tee',
      'Bottoms': 'overalls',
      'Socks': 'crew',
      'Jacket': 'bomber',
      'Hair': 'bun',
    },
    flags: {'revisit', 'backforth', 'undo'},
  ),
  Persona(
    'Brick',
    'Kei',
    seed: 12,
    bias: -1,
    steps: 6,
    outfit: 1,
    hue: 20,
    prefs: {
      'Body': 'chunky',
      'Top': 'hoodie',
      'Bottoms': 'cargo',
      'Shoes': 'boots',
      'Jacket': 'puffer',
    },
    flags: {'reset', 'twice', 'mychars'},
  ),
  Persona(
    'Pip',
    'Bo',
    seed: 13,
    steps: 3,
    outfit: 2,
    hue: 120,
    prefs: {
      'Top': 'tube',
      'Bottoms': 'mini skirt',
      'Socks': 'crew',
      'Body': 'slim',
    },
    flags: {'revisit', 'words', 'jacketoff'},
  ),
  Persona(
    'Lex',
    'Random 2',
    seed: 14,
    bias: 1,
    steps: 8,
    outfit: 3,
    hue: 200,
    prefs: {
      'Body': 'tall',
      'Top': 'jersey',
      'Bottoms': 'track',
      'Shoes': 'high-tops',
    },
    flags: {'random', 'undo', 'backforth'},
  ),
  Persona(
    'Mona',
    'Juno',
    seed: 15,
    bias: -1,
    steps: 4,
    outfit: 0,
    hue: 270,
    prefs: {
      'Body': 'chunky',
      'Top': 'crop tank',
      'Bottoms': 'short shorts',
      'Jacket': 'moto',
    },
    flags: {'revisit', 'twice'},
  ),
  Persona(
    'Odo',
    'Kei',
    seed: 16,
    steps: 5,
    outfit: 1,
    hue: 60,
    prefs: {
      'Top': 'button',
      'Bottoms': 'flared',
      'Shoes': 'platform',
      'Body': 'slim',
    },
    flags: {'reset', 'backforth', 'words'},
  ),
  Persona(
    'Tess',
    'Bo',
    seed: 17,
    bias: 1,
    steps: 7,
    outfit: 2,
    hue: 160,
    prefs: {
      'Body': 'tall',
      'Top': 'cropped hoodie',
      'Bottoms': 'one strap',
      'Socks': 'crew',
    },
    flags: {'undo', 'mychars', 'revisit'},
  ),
  Persona(
    'Rook',
    'Random 5',
    seed: 18,
    steps: 4,
    outfit: 3,
    hue: 0,
    prefs: {'Top': 'knit', 'Bottoms': 'leggings', 'Jacket': 'windbreaker'},
    flags: {'random', 'twice', 'jacketoff'},
  ),
  Persona(
    'Zia',
    'Juno',
    seed: 19,
    bias: 1,
    steps: 5,
    outfit: 0,
    hue: 300,
    prefs: {'Top': 'tied-front', 'Bottoms': 'pleated', 'Shoes': 'chunky'},
    flags: {'backforth', 'revisit', 'reset'},
  ),
  Persona(
    'Gus',
    'Kei',
    seed: 20,
    bias: -1,
    steps: 8,
    outfit: 1,
    hue: 90,
    prefs: {
      'Body': 'chunky',
      'Top': 'oversized',
      'Bottoms': 'baggy wide',
      'Socks': 'crew',
      'Jacket': 'track',
    },
    flags: {'undo', 'words'},
  ),
  Persona(
    'Nell',
    'Bo',
    seed: 21,
    steps: 6,
    outfit: 2,
    hue: 240,
    prefs: {
      'Body': 'slim',
      'Top': 'cropped sweater',
      'Bottoms': 'long flowy',
      'Jacket': 'shrug',
    },
    flags: {'revisit', 'mychars', 'twice'},
  ),
  Persona(
    'Vic',
    'Random 8',
    seed: 22,
    bias: 1,
    steps: 4,
    outfit: 3,
    hue: 30,
    prefs: {'Top': 'puffer vest', 'Bottoms': 'parachute', 'Shoes': 'work'},
    flags: {'random', 'backforth', 'reset'},
  ),
  Persona(
    'Amos',
    'Juno',
    seed: 23,
    bias: -1,
    steps: 5,
    outfit: 0,
    hue: 180,
    prefs: {
      'Body': 'tall',
      'Top': 'raglan',
      'Bottoms': 'denim mini',
      'Socks': 'crew',
    },
    flags: {'undo', 'revisit', 'jacketoff'},
  ),
  Persona(
    'Kiki',
    'Kei',
    seed: 24,
    steps: 3,
    outfit: 1,
    hue: 345,
    prefs: {'Top': 'cropped denim', 'Bottoms': 'bike', 'Shoes': 'heel'},
    flags: {'backforth', 'twice', 'words'},
  ),
  Persona(
    'Duke',
    'Bo',
    seed: 25,
    bias: 1,
    steps: 8,
    outfit: 2,
    hue: 45,
    prefs: {'Top': 'shooting', 'Bottoms': 'skater', 'Body': 'chunky'},
    flags: {'reset', 'mychars', 'undo'},
  ),
  Persona(
    'Sable',
    'Random 3',
    seed: 26,
    bias: -1,
    steps: 4,
    outfit: 3,
    hue: 210,
    prefs: {'Top': 'two-tone', 'Bottoms': 'plaid', 'Jacket': 'cropped track'},
    flags: {'random', 'revisit', 'backforth'},
  ),
  Persona(
    'Fox',
    'Juno',
    seed: 27,
    steps: 6,
    outfit: 0,
    hue: 15,
    prefs: {
      'Body': 'slim',
      'Top': 'cropped long',
      'Bottoms': 'capri',
      'Socks': 'crew',
      'Jacket': 'denim',
    },
    flags: {'twice', 'undo', 'words'},
  ),
  Persona(
    'Moe',
    'Kei',
    seed: 28,
    bias: 1,
    steps: 5,
    outfit: 1,
    hue: 135,
    prefs: {'Body': 'chunky', 'Top': 'chambray', 'Bottoms': 'skinny'},
    flags: {'revisit', 'reset', 'jacketoff'},
  ),
  Persona(
    'Lulu',
    'Bo',
    seed: 29,
    bias: -1,
    steps: 7,
    outfit: 2,
    hue: 285,
    prefs: {
      'Top': 'cropped puffer',
      'Bottoms': 'striped leggings',
      'Shoes': 'quilted',
    },
    flags: {'backforth', 'mychars', 'nomixer'},
  ),
  Persona(
    'Jett',
    'Random 9',
    seed: 30,
    steps: 4,
    outfit: 3,
    hue: 75,
    prefs: {'Top': 'hockey', 'Bottoms': 'joggers', 'Shoes': 'grind'},
    flags: {'random', 'undo', 'twice'},
  ),
  Persona(
    'Rhea',
    'Juno',
    seed: 31,
    bias: 1,
    steps: 3,
    outfit: 0,
    hue: 225,
    prefs: {
      'Body': 'tall',
      'Top': 'cropped bomber',
      'Bottoms': 'long shorts',
      'Socks': 'crew',
    },
    flags: {'revisit', 'backforth', 'reset'},
  ),
  Persona(
    'Bram',
    'Kei',
    seed: 32,
    bias: -1,
    steps: 6,
    outfit: 1,
    hue: 0,
    prefs: {'Top': 'tee over', 'Bottoms': 'slouch', 'Shoes': 'suede'},
    flags: {'undo', 'words', 'mychars'},
  ),
  Persona(
    'Yoyo',
    'Bo',
    seed: 33,
    steps: 5,
    outfit: 2,
    hue: 165,
    prefs: {
      'Body': 'tall',
      'Top': 'cropped track',
      'Bottoms': 'cargo pants',
      'Jacket': 'cropped puffer',
    },
    flags: {'twice', 'revisit', 'jacketoff'},
  ),
  Persona(
    'Quin',
    'Random 6',
    seed: 34,
    bias: 1,
    steps: 6,
    outfit: 3,
    hue: 255,
    prefs: {'Top': 'pocket', 'Bottoms': 'baggy overalls', 'Shoes': 'mid'},
    flags: {'random', 'backforth', 'undo', 'reset'},
  ),
];

void main() {
  final env = Platform.environment;
  final out = Directory(env['OUT'] ?? 'exports/built_cast');
  final only = env['ONLY'];
  final picked = only == null || only == 'summary'
      ? null
      : only.split(',').map(int.parse).toSet();
  final results = Directory(p.join('build', 'built_cast_results'));
  final broken = Directory(p.join(out.path, 'broken'));
  final size = env['SCREEN'] == 'tv'
      ? const Size(1280, 800)
      : const Size(451, 393);

  setUpAll(() {
    out.createSync(recursive: true);
    results.createSync(recursive: true);
  });

  for (final (i, persona) in cast.indexed) {
    final n = i + 1;
    if (only == 'summary' || (picked != null && !picked.contains(n))) continue;
    testWidgets('builds ${persona.name}', (tester) async {
      final file =
          '${n.toString().padLeft(2, '0')}_${persona.name.toLowerCase()}';
      for (final f in broken.existsSync() ? broken.listSync() : const []) {
        if (p.basename(f.path).startsWith('${persona.name.toLowerCase()}_')) {
          f.deleteSync();
        }
      }
      final home = await pumpCast(tester, size: size);
      final b = CastBuilder(tester, home, persona, shotsDir: broken);
      Object? error;
      try {
        await b.build();
      } catch (e, st) {
        error = '$e\n$st';
      }
      final d = home.ctl.design;
      File(p.join(out.path, '$file.glb'))
          .writeAsBytesSync(facetGlbJob((d.toJson(), FacetLook.ps1.index)));
      File(p.join(out.path, '$file.character.json')).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(d.toJson()),
      );
      File(p.join(out.path, '$file.inputs.txt')).writeAsStringSync(
        [
          '${persona.name} (from ${persona.origin}): ${b.steps.length} presses',
          if (error != null) 'STOPPED: $error',
          ...b.steps.map((s) => '$s'),
        ].join('\n'),
      );
      File(p.join(results.path, '$file.json')).writeAsStringSync(
        jsonEncode({
          'n': n,
          'name': persona.name,
          'origin': persona.origin,
          'error': error?.toString(),
          'steps': [for (final s in b.steps) s.toJson()],
          'seen': {for (final e in b.seen.entries) e.key: e.value.toList()},
          'touched': {
            for (final e in b.touched.entries) e.key: e.value.toList(),
          },
        }),
      );
      if (error != null) fail('${persona.name}: $error');
    }, timeout: const Timeout(Duration(minutes: 60)));
  }

  if (only == 'summary' || only == null) {
    testWidgets('contact sheet and summary', (tester) async {
      final all = [
        for (final f
            in results.listSync().whereType<File>().toList()
              ..sort((a, b) => a.path.compareTo(b.path)))
          if (f.path.endsWith('.json'))
            jsonDecode(f.readAsStringSync()) as Map<String, Object?>,
      ];
      final designs = <(String, CharacterDesign)>[
        for (final r in all)
          (
            r['name']! as String,
            CharacterDesign.fromJson(
              jsonDecode(
                File(
                  p.join(
                    out.path,
                    '${(r['n']! as int).toString().padLeft(2, '0')}_'
                    '${(r['name']! as String).toLowerCase()}'
                    '.character.json',
                  ),
                ).readAsStringSync(),
              ) as Map<String, Object?>,
            ),
          ),
      ];
      TextureCache.instance.enabled = false;
      if (designs.isNotEmpty) {
        File(p.join(out.path, 'contact_sheet.png'))
            .writeAsBytesSync(await contactSheet(tester, designs));
      }
      File(p.join(out.path, 'summary.md')).writeAsStringSync(_summary(all));
    });
  }
}

String _summary(List<Map<String, Object?>> all) {
  final s = StringBuffer('# Built cast: summary\n\n');
  var presses = 0, bad = 0, ok = 0;
  final seen = <String, Set<String>>{};
  final touched = <String, Set<String>>{};
  List<Step> stepsOf(Map<String, Object?> r) => [
    for (final x in r['steps']! as List)
      Step.fromJson(x as Map<String, Object?>),
  ];
  for (final r in all) {
    final steps = stepsOf(r);
    presses += steps.length;
    for (final st in steps) {
      if (st.broken != null) st.justified == null ? bad++ : ok++;
    }
    (r['seen']! as Map).forEach(
      (k, v) => (seen[k as String] ??= {}).addAll((v as List).cast<String>()),
    );
    (r['touched']! as Map).forEach(
      (k, v) =>
          (touched[k as String] ??= {}).addAll((v as List).cast<String>()),
    );
  }
  s.writeln(
    '${all.length} characters, $presses presses, $bad BROKEN, '
    '$ok explained (see below).\n',
  );
  s.writeln(
    'Each character\'s every press is in NN_name.inputs.txt; '
    'contact_sheet.png shows the cast; broken/ has the before and after '
    'pictures (front, back, face) of each BROKEN press.\n',
  );
  s.writeln('| # | Character | From | Presses | Changes | BROKEN |');
  s.writeln('|---|---|---|---|---|---|');
  for (final r in all) {
    final steps = stepsOf(r);
    s.writeln(
      '| ${r['n']} | ${r['name']} | ${r['origin']} | ${steps.length} | '
      '${steps.where((x) => x.kind == 'change').length} | '
      '${steps.where((x) => x.broken != null && x.justified == null).length}'
      '${r['error'] == null ? '' : ' (stopped)'} |',
    );
  }
  s.writeln('\n## BROKEN presses\n');
  if (bad == 0) s.writeln('None.');
  for (final r in all) {
    if (r['error'] != null) {
      s.writeln(
        '- ${r['name']}: the run stopped: '
        '${'${r['error']}'.split('\n').first}',
      );
    }
    for (final st in stepsOf(r)) {
      if (st.broken == null || st.justified != null) continue;
      s.writeln(
        '- **${r['name']}** #${st.n} `${st.input}` at ${st.where}: '
        '${st.broken}${st.diff.isEmpty ? '' : ' (change: ${st.diff})'}'
        '${st.png == null ? '' : ' [${st.png}]'}',
      );
    }
  }
  s.writeln('\n## Explained (not bugs)\n');
  final why = <String, int>{};
  for (final r in all) {
    for (final st in stepsOf(r)) {
      if (st.justified != null) {
        why[st.justified!] = (why[st.justified!] ?? 0) + 1;
      }
    }
  }
  if (why.isEmpty) s.writeln('None.');
  why.forEach((k, v) => s.writeln('- $v × $k'));
  s.writeln('\n## Rows never used\n');
  var none = true;
  for (final page in seen.keys) {
    final left = seen[page]!.difference(touched[page] ?? {});
    for (final r in left) {
      none = false;
      final reason = skippedRows[r];
      s.writeln('- $page › $r${reason == null ? '' : ' ($reason)'}');
    }
  }
  if (none) s.writeln('None.');
  s.writeln('\n## Pages not built on\n');
  skippedPages.forEach((k, v) => s.writeln('- $k: $v'));
  return s.toString();
}
