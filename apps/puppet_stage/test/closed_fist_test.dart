// The closed fist is kept as a hand shape for gripping later (weapons):
// it still builds into a clip that closes the hand, and no move in the
// pickers uses it.
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart';
import 'package:puppet_stage/src/moves.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a closed fist builds and closes the hand', () {
    final c = buildCharacter(Kind.woman, defaultLooks[Kind.woman]!);
    final hand = c.joints['handR']!;
    final other = c.joints['handL']!;
    restPose(c);
    final open = hand.scale.clone();
    final openL = other.scale.clone();
    final grip = Move('grip', 'Grip', 1, [
      (0, {'lowerArmR': (-90, 0, 0), ...closedFistR}),
      (1, {'lowerArmR': (-90, 0, 0), ...closedFistR}),
    ]);
    final clip = buildClip(grip, c);
    clip.apply(0.5);
    expect(hand.scale.x, closeTo(open.x * 1.75, 1e-4));
    expect(hand.scale.y, closeTo(open.y * 0.58, 1e-4));
    expect(other.scale.x, closeTo(openL.x, 1e-6));
    // Both hands.
    final both = Move('grip2', 'Grip', 1, [
      (0, {...closedFistL, ...closedFistR}),
      (1, {...closedFistL, ...closedFistR}),
    ]);
    buildClip(both, c).apply(0.5);
    expect(other.scale.x, greaterThan(openL.x * 1.5));
  });

  test('no move in the pickers closes a hand', () {
    for (final m in moves) {
      for (final k in m.keys) {
        expect(k.$2.containsKey('fistL'), isFalse, reason: m.id);
        expect(k.$2.containsKey('fistR'), isFalse, reason: m.id);
      }
    }
  });
}
