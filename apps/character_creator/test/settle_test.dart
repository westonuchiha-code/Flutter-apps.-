import 'package:character_creator/src/settle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a run of presses makes one build, once input is quiet', () {
    final s = Settle(const Duration(milliseconds: 250));
    var builds = 0;
    void at(int ms) {
      s.time(Duration(milliseconds: ms));
      if (s.due()) builds++;
    }

    // Eight presses, 100 ms apart (a held d-pad).
    for (var i = 0; i < 8; i++) {
      at(i * 100);
      s.poke();
      at(i * 100 + 50);
    }
    expect(builds, 0);
    expect(s.pending, isTrue);
    at(700 + 200);
    expect(builds, 0, reason: 'only 200 ms of quiet');
    at(700 + 250);
    expect(builds, 1);
    expect(s.pending, isFalse);
    at(2000);
    expect(builds, 1, reason: 'nothing new asked for');
  });

  test('clear drops what was waiting (flushed by hand)', () {
    final s = Settle()..poke();
    expect(s.pending, isTrue);
    s.clear();
    s.time(const Duration(seconds: 5));
    expect(s.due(), isFalse);
  });
}
