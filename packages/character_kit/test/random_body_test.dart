import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('randomise: the kid comes up about a fifth as often', () {
    final count = <String, int>{};
    for (var seed = 0; seed < 3000; seed++) {
      final b = CharacterDesign.random(seed).body;
      count[b] = (count[b] ?? 0) + 1;
    }
    final adults = count.entries.where((e) => e.key != 'kid');
    final perAdult = adults.fold(0, (t, e) => t + e.value) / adults.length;
    final kid = count['kid'] ?? 0;
    expect(kid, greaterThan(0), reason: 'the kid still comes up');
    expect(kid / perAdult, inInclusiveRange(0.13, 0.27), reason: '$count');
  });
}
