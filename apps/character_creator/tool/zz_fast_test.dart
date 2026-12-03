import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../test/cast/cast_harness.dart';

void main() {
  testWidgets('fast A', (tester) async {
    final home = await pumpCast(tester);
    final b = CastBuilder(tester, home, const Persona('Fast A', 'Juno', seed: 501, bias: 1, steps: 1, outfit: -1,
        prefs: {'Top': 'cropped tee', 'Bottoms': 'overalls', 'Socks': 'crew', 'Jacket': 'bomber'}, flags: {'revisit', 'backforth'}),
        fast: true, shotsDir: Directory('/tmp/claude-0/-home-user/3fce3537-3e16-5f69-b391-f9530f050ea4/scratchpad/fastA'));
    await b.build();
    for (final s in b.steps) {
      if (s.broken != null && s.justified == null) {
        // ignore: avoid_print
        print('BAD $s');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
