import 'package:character_creator/src/frame_cap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android draws at most 60 frames a second; elsewhere every frame', () {
    Duration ms(double v) => Duration(microseconds: (v * 1000).round());
    // A 120 Hz screen: every other frame is skipped.
    expect(skipFrame(ms(108.3), ms(100), capped: true), isTrue);
    expect(skipFrame(ms(116.7), ms(100), capped: true), isFalse);
    // A 60 Hz screen keeps every frame (even a little early).
    expect(skipFrame(ms(116.0), ms(100), capped: true), isFalse);
    // The first frame is always drawn.
    expect(skipFrame(ms(5), Duration.zero, capped: true), isFalse);
    // Not capped (Windows, Linux): nothing skipped.
    expect(skipFrame(ms(108.3), ms(100), capped: false), isFalse);
  });
}
