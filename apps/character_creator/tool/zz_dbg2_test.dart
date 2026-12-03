import 'dart:convert';
import 'dart:io';

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/paint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dbg', () {
    final a = CharacterDesign.fromJson(
      jsonDecode(
        File(
          '/tmp/claude-0/-home-user/3fce3537-3e16-5f69-b391-f9530f050ea4/scratchpad/b784.json',
        ).readAsStringSync(),
      ) as Map<String, Object?>,
    );
    final b = a.copyWith(colors: {...a.colors, 'bottom:bottom': 0xFF4F78B5});
    final sb = b.toSpec();
    print('keys ${b.colors.keys} has ${b.hasScope('bottom')}');
    print(
      'scopes ${sb.scopes.keys} legPart ${sb.legPart} pal ${sb.inScope('bottom').palette.bottom.toRadixString(16)} validate ${b.validate()}',
    );
    final pa = paintBody(a.toSpec(), 1), pb = paintBody(sb, 1);
    var n = 0;
    for (var i = 0; i < pa.length; i++) {
      if (pa[i] != pb[i]) n++;
    }
    print('diff $n');
    final c = a.copyWith(colors: {...a.colors, 'bottom': 0xFF4F78B5});
    final pc = paintBody(c.toSpec(), 1);
    n = 0;
    for (var i = 0; i < pa.length; i++) {
      if (pa[i] != pc[i]) n++;
    }
    print('diff global $n');
  });
}
