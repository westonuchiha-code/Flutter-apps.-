// The music video's song map (tool/polygon_skies/kit_ext/hard.dart): sections
// from the track's own list, energy from what plays and how loud it is, DJ
// bars from the DJ part, and the timing check (drum hits against audio).
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../tool/polygon_skies/kit/mix.dart' show MixSettings, sr;
import '../tool/polygon_skies/kit/notation.dart';
import '../tool/polygon_skies/kit_ext/hard.dart';

void main() {
  const bpm = 92.0, swing = 55;
  final drums = Part('drums', 'paula', speed: hardSpeed, swing: swing);
  final dj = Part('dj', 'paula', speed: hardSpeed, swing: swing);
  // 8 bars: kick on every beat row and an odd-row kick (swung), hats; the DJ
  // plays in bars 4-5 only.
  for (var b = 0; b < 8; b++) {
    for (final r in [0, 4, 8, 12, 7]) {
      drums.put(0, b * rowsPerBar + r, note: 48, inst: 0, vol: 15);
    }
    if (b >= 4 && b < 6) {
      for (var r = 0; r < 6; r++) {
        dj.put(0, b * rowsPerBar + r, note: 48, inst: 0, vol: 12);
      }
    }
  }
  final track = HardTrack(
    title: 'Test',
    number: 1,
    slug: '01_test',
    bpm: bpm,
    swing: swing,
    endBar: 8,
    loopBar: 0,
    parts: () => [drums, dj],
    stems: const [],
    mixSettings: const MixSettings(),
    sections: const [('Intro', 0, 2), ('A', 2, 6), ('Outro', 6, 8)],
    labels: const {},
    videoSections: const {'Intro': 'intro', 'A': 'verse', 'Outro': 'outro'},
  );

  /// Clicks at every kick, [shift] ms late, [gain] louder in loud bars.
  Float32List clicks(int swingPct, double shift, {int fromBar = 0}) {
    final n = (8 * 240 / bpm * sr).round() + sr;
    final out = Float32List(n * 2);
    for (var r = fromBar * rowsPerBar; r < 8 * rowsPerBar; r++) {
      if (!drums.hasNote(0, r)) continue;
      final at = ((rowStart(r, bpm, swingPct) + shift / 1000) * sr).round();
      final g = r ~/ rowsPerBar >= 2 ? 0.8 : 0.2;
      for (var k = 0; k < 600; k++) {
        final v = g * math.exp(-k / 120) * (k.isEven ? 1 : -1);
        out[(at + k) * 2] += v;
        out[(at + k) * 2 + 1] += v;
      }
    }
    return out;
  }

  test('row times follow the swing', () {
    final bar = 240 / bpm;
    expect(rowStart(rowsPerBar, bpm, swing), closeTo(bar, 1e-9));
    // Even rows on the grid, odd rows late by (swing - 50) % of a pair.
    final pair = bar / 8;
    expect(rowStart(2, bpm, swing), closeTo(pair, 1e-9));
    expect(
      rowStart(1, bpm, swing) - rowStart(0, bpm, swing),
      closeTo(pair * 0.55, 1e-9),
    );
  });

  test('the song map: sections, energy, DJ bars, timing', () {
    final master = clicks(swing, 0);
    final r = songMapFor(
      track,
      {'drums': drums, 'dj': dj},
      master,
      drumChannels: {0: master},
    );
    final bars = r.json['bars'] as List;
    expect(bars, hasLength(8));
    expect(
      [for (final b in bars) (b as Map)['s']],
      ['intro', 'intro', 'verse', 'verse', 'verse', 'verse', 'outro', 'outro'],
    );
    expect(r.json['bpm'], bpm);
    expect(r.json['offset'], 0);
    // The DJ part plays in bars 4 and 5.
    expect(
      [for (final b in bars) (b as Map)['dj'] == true],
      [false, false, false, false, true, true, false, false],
    );
    // Louder bars (2+) are more energetic than the quiet intro.
    final e = [for (final b in bars) ((b as Map)['e'] as num).toDouble()];
    expect(e[3], greaterThan(e[0]));
    expect(e.every((v) => v >= 0.1 && v <= 1.0), isTrue);
    // Timing: audio on the rows, within a few ms; the mix adds no delay.
    expect(r.json['timingWorstMs'] as double, lessThanOrEqualTo(3));
    expect(r.json['timingMixLagMs'], 0);
  });

  test('the timing check tells a late or straight beat from the right one', () {
    final late = clicks(swing, 40);
    final r = songMapFor(
      track,
      {'drums': drums, 'dj': dj},
      late,
      drumChannels: {0: late},
    );
    expect(r.json['timingWorstMs'] as double, greaterThan(30));
    final straight = clicks(50, 0);
    final s = songMapFor(
      track,
      {'drums': drums, 'dj': dj},
      straight,
      drumChannels: {0: straight},
    );
    // The odd-row kick (row 7) sits 16 ms early on a straight grid.
    expect(s.json['timingWorstMs'] as double, greaterThan(5));
    expect(
      s.json['timingWorstMs'] as double,
      lessThan(r.json['timingWorstMs'] as double),
    );
  });
}
