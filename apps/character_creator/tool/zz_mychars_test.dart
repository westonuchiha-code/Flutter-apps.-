import 'dart:convert';
import 'dart:io';

import 'package:character_creator/src/rows.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pad_input/pad_input.dart';

import '../test/cast/cast_harness.dart';

void main() {
  testWidgets('mychars', (tester) async {
    final home = await pumpCast(tester);
    final j = jsonDecode(
      File('exports/built_cast/02_brick.character.json').readAsStringSync(),
    );
    home.ctl.load(CharacterDesign.fromJson(j).copyWith(name: 'Brick'));
    await tester.pump();
    final b = CastBuilder(
      tester,
      home,
      const Persona('Brick', 'Juno', flags: {'mychars'}),
    );
    await b.saveAndLoad();
    home.ctl.load(CharacterDesign.random(5));
    await tester.pump();
    await b.go(PadButton.right, meant: true);
    await b.go(PadButton.right, meant: true);
    for (final s in b.steps) {
      // ignore: avoid_print
      print('STEP $s');
    }
    final rows = b.nav.rows();
    final r = rows.whereType<ChoiceRow>().firstWhere(
      (r) => r.label == 'My characters',
    );
    // ignore: avoid_print
    print(
      'CHOICES ${r.choices.map((c) => '${c.label}:${c.selected}').join(', ')} problem=${home.ctl.problem}',
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
