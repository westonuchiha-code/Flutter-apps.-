import 'package:flutter_test/flutter_test.dart';

import '../test/cast/cast_harness.dart';

void main() {
  testWidgets('dbg', (tester) async {
    final home = await pumpCast(tester);
    print('pumped');
    final v = await renderViews(
      tester,
      home.ctl.design,
      frame: home.ctl.design.toSpec(),
    );
    print('rendered ${v.px[0].length}');
  });
}
