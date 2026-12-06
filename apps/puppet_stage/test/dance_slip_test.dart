import 'package:flutter_test/flutter_test.dart';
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
}
