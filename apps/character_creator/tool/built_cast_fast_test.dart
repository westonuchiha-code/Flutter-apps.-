// (In tool/ until it runs clean; then it moves to test/.)
// The fast lane of tool/build_cast_test.dart: two characters built with
// controller presses on the main pages (see test/cast/cast_harness.dart),
// every press checked against front, back and face pictures. A press that
// changes an option or a colour must change the picture, a picked colour
// must be on the model, the row must show what was picked, going back to
// what was on must give it back, and saving and loading back must too.
import 'package:flutter_test/flutter_test.dart';

import '../test/cast/cast_harness.dart';

const _fast = [
  Persona(
    'Fast A',
    'Juno',
    seed: 501,
    bias: 1,
    steps: 1,
    outfit: -1,
    prefs: {
      'Top': 'cropped tee',
      'Bottoms': 'overalls',
      'Socks': 'crew',
      'Jacket': 'bomber',
    },
    flags: {'revisit', 'backforth'},
  ),
  Persona(
    'Fast B',
    'Bo',
    seed: 502,
    bias: -1,
    steps: 1,
    outfit: -1,
    prefs: {
      'Body': 'tall',
      'Top': 'hoodie',
      'Bottoms': 'mini skirt',
      'Jacket': 'moto',
    },
    flags: {'revisit', 'mychars'},
  ),
];

void main() {
  for (final persona in _fast) {
    testWidgets('every press on ${persona.name} shows on the model', (
      tester,
    ) async {
      final home = await pumpCast(tester);
      final b = CastBuilder(tester, home, persona, fast: true);
      await b.build();
      final bad = [
        for (final s in b.steps)
          if (s.broken != null && s.justified == null) '$s',
      ];
      expect(b.steps.where((s) => s.kind == 'change').length, greaterThan(40));
      expect(bad, isEmpty, reason: bad.join('\n'));
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(minutes: 8)));
  }
}
