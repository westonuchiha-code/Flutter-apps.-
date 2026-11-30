import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/look.dart';
import 'package:puppet_stage/src/movie.dart';
import 'package:puppet_stage/src/mv/director.dart';
import 'package:puppet_stage/src/mv/song_map.dart';
import 'package:puppet_stage/src/mv/styles.dart';

SongMap _map() => SongMap(
  bpm: 86,
  bars: [
    for (var i = 0; i < 4; i++) const BarInfo('intro', energy: 0.3),
    for (var i = 0; i < 8; i++) BarInfo('verse', energy: 0.55, dj: i == 7),
    for (var i = 0; i < 8; i++)
      BarInfo('hook', energy: 0.9, vocal: i.isEven, dj: i.isOdd),
    for (var i = 0; i < 4; i++) const BarInfo('outro', energy: 0.3),
  ],
);

void main() {
  test('song maps: from audio, and saved', () {
    // 16 bars at 120 BPM: quiet, loud, quiet, loud (4 bars each).
    const bpm = 120.0;
    final bar = (240 / bpm * 44100).round();
    final pcm = Int16List(bar * 16 * 2);
    for (var i = 0; i < bar * 16; i++) {
      final loud = (i ~/ (bar * 4)).isOdd;
      final v = (math.sin(i * 0.05) * (loud ? 20000 : 2000)).round();
      pcm[i * 2] = v;
      pcm[i * 2 + 1] = v;
    }
    final m = SongMap.fromAudio(pcm, bpm);
    expect(m.bars, hasLength(16));
    expect(m.bars[0].section, 'intro');
    expect(m.bars[5].section, 'hook');
    expect(m.bars[9].section, isNot('hook'));
    expect(m.bars[15].section, 'outro');
    final back = SongMap.fromJson(jsonDecode(jsonEncode(m.toJson())));
    expect(back.bars.length, 16);
    expect(back.bpm, bpm);
    expect(back.timeOf(2), closeTo(4, 1e-9));
  });

  test('tempo from taps', () {
    expect(tempoFromTaps([0, 0.5, 1.0, 1.5, 2.0]), 120);
    expect(tempoFromTaps([0, 1.4, 2.8, 4.2]), closeTo(85.7, 0.1));
    expect(tempoFromTaps([0, 1]), isNull);
  });

  test('every style directs a movie cut on the bar', () {
    final map = _map();
    for (final style in styles) {
      final m = Director(map, style, seed: 3).direct();
      expect(m.shots, isNotEmpty, reason: style.id);
      for (final s in m.shots) {
        // On a half bar at least.
        final bars = s.time / map.barSeconds;
        expect((bars * 2 - (bars * 2).round()).abs(), lessThan(1e-6));
        expect(s.place, inInclusiveRange(0, m.placeCount - 1));
        expect(s.x.isFinite && s.y.isFinite && s.yaw.isFinite, isTrue);
      }
      // Everyone's actions cover the song.
      for (final a in m.actors.where((a) => a.prop == null)) {
        final len = plan(a).last.end;
        expect(
          len,
          closeTo(map.seconds, 0.01),
          reason: '${style.id} ${a.name}',
        );
      }
      // The leads mouth the vocal bars.
      final lead = m.actors.firstWhere(
        (a) => a.name == style.cast.firstWhere((c) => c.role == 'lead').name,
      );
      final s0 = stateAt(lead, map.timeOf(12) + 0.5);
      expect(s0.move, 'rapMic', reason: style.id);
      // It saves and loads.
      final back = Movie.fromJson(jsonDecode(jsonEncode(m.toJson())));
      expect(back.shots.length, m.shots.length);
      expect(back.placeCount, m.placeCount);
    }
  });

  test('cameras keep clear of people and props', () {
    final m = Director(_map(), styleById('backyard'), seed: 2).direct();
    for (final s in m.shots.where((s) => s.place == 0)) {
      for (final a in m.actors.where((a) => a.place == 0)) {
        final d = math.sqrt(math.pow(s.x - a.x, 2) + math.pow(s.z - a.z, 2));
        if (s.y < 2.5) expect(d, greaterThan(0.3), reason: a.name);
      }
    }
  });

  test('moods and the new looks survive saving', () {
    const p = Place(
      name: 'Night',
      mood: Mood(
        sky: 0xFF000000,
        sunDir: [0, -1, 0],
        lamps: [(x: 1, y: 2, z: 3, color: 0xFFFF0000, range: 5, power: 1)],
      ),
    );
    final back = Place.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(back.mood!.sky, 0xFF000000);
    expect(back.mood!.lamps.single.range, 5);
    final look = FilmLook.presets['Bile']!;
    final l2 = FilmLook.fromJson(jsonDecode(jsonEncode(look.toJson())));
    expect(l2.hold, 2);
    expect(l2.tint, 5);
    final px = Uint32List(16)..fillRange(0, 16, 0xFF808080);
    expect(applyLook(px, 4, 4, FilmLook.presets['Cosmic']!, 10), isNot(px));
  });

  test('Lava Works: grinding hook, quick break, DJ share, power-down', () {
    final style = styleById('foundry');
    expect(style.id, 'foundry');
    // A song shaped like the track: intro, verse, hook, break, verse, outro.
    final map = SongMap(
      bpm: 92,
      bars: [
        for (var i = 0; i < 8; i++) const BarInfo('intro', energy: 0.3),
        for (var i = 0; i < 16; i++) BarInfo('verse', energy: 0.7, dj: i.isOdd),
        for (var i = 0; i < 8; i++)
          const BarInfo('hook', energy: 0.9, dj: true),
        for (var i = 0; i < 8; i++)
          const BarInfo('break', energy: 0.7, dj: true),
        for (var i = 0; i < 16; i++) const BarInfo('verse', energy: 0.8),
        for (var i = 0; i < 8; i++) const BarInfo('outro', energy: 0.3),
      ],
    );
    final m = Director(map, style, seed: 5).direct();
    double bars(Shot s) => s.time / map.barSeconds;
    List<Shot> within(num a, num b) => [
      for (final s in m.shots)
        if (bars(s) >= a - 1e-6 && bars(s) < b - 1e-6) s,
    ];
    // The hook cuts every bar at 15 pictures a second, the break twice a
    // bar, and the intro cuts rarely.
    expect(within(24, 32), hasLength(8));
    expect(within(24, 32).every((s) => s.look?.hold == 1), isTrue);
    expect(within(32, 40), hasLength(16));
    expect(within(0, 8).length, lessThanOrEqualTo(4));
    // The outro drains: each shot darker and flatter than the one before.
    final outro = within(56, 64);
    expect(outro, hasLength(8));
    for (var i = 1; i < outro.length; i++) {
      expect(
        outro[i].look!.exposure,
        lessThan(outro[i - 1].look!.exposure),
        reason: 'outro shot $i',
      );
      expect(
        outro[i].look!.saturation,
        lessThan(outro[i - 1].look!.saturation),
      );
    }
    // Not every DJ bar is filmed on the DJ (the guitars and the workers get
    // the furnace), but the DJ is on the turntables on the break.
    final dj = m.actors.firstWhere((a) => a.name == 'DJ at the anvil');
    final onDj = within(32, 40).where((s) {
      final d = math.sqrt(math.pow(s.x - dj.x, 2) + math.pow(s.z - dj.z, 2));
      return s.place == 0 && d < 4.5;
    });
    expect(onDj.length, greaterThanOrEqualTo(6));
    expect(style.places.length, 3);
    // Other styles never power down.
    expect(
      styles.where((s) => s.id != 'foundry').every((s) => !s.powerDown),
      isTrue,
    );
  });
}
