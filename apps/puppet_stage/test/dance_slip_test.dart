import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

void main() {
  test('halfway between two rotations', () {
    final h = halfway((10, 0, 0), (30, 0, 0));
    expect(h.$1, closeTo(20, 1e-6));
    expect(h.$2, closeTo(0, 1e-6));
    expect(h.$3, closeTo(0, 1e-6));
    final t = halfway((0, 20, 0), (0, 60, 0));
    expect(t.$2, closeTo(40, 1e-6));
  });

  test("Dance 2's tracker slip is smoothed (legs halfway at key 2)", () {
    final m = moveById('rogerRabbit')!;
    final k = [for (final key in m.keys) key.$2];
    for (final j in ['upperLegL', 'lowerLegL', 'upperLegR', 'lowerLegR']) {
      final h = halfway(k[1][j]!, k[3][j]!);
      expect(k[2][j]!.$1, closeTo(h.$1, 1e-6), reason: j);
      expect(k[2][j]!.$2, closeTo(h.$2, 1e-6), reason: j);
      expect(k[2][j]!.$3, closeTo(h.$3, 1e-6), reason: j);
    }
  });
}
