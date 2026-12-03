import 'dart:convert';
import 'dart:io';

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dump', () {
    for (final d in facetBaseDesigns) {
      File(
        '/tmp/claude-0/-home-user/3fce3537-3e16-5f69-b391-f9530f050ea4/scratchpad/${d.name.toLowerCase()}.json',
      ).writeAsStringSync(jsonEncode(d.toJson()));
    }
  });
}
