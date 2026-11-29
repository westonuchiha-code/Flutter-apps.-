import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/engine/render.dart';
import 'package:chip_tracker/src/engine/tracker_engine.dart';
import 'package:chip_tracker/src/model/machines.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:flutter_test/flutter_test.dart';

/// A one-pattern Game Boy song with [cells] (channel, row, "C-4 00 . 037").
Song songWith(
  List<(int, int, String)> cells, {
  String machine = 'gb',
  int rows = 16,
  int speed = 6,
  List<Instrument>? instruments,
  List<Pattern>? extra,
  List<int>? order,
}) {
  final m = machineById(machine);
  final p = Pattern(m.channels.length, rows);
  for (final (c, r, t) in cells) {
    p.cells[c][r] = Cell.parse(t);
  }
  return Song(
    machine: machine,
    speed: speed,
    patterns: [p, ...?extra],
    order: order ?? [0],
    instruments:
        instruments ??
        [Instrument(name: 'P', patch: m.channels.first.defaultPatch)],
  );
}

TrackerEngine started(Song s) => TrackerEngine(renderRate.toDouble())
  ..setSong(s)
  ..play();

void main() {
  test('arpeggio steps note, +x, +y once per frame', () {
    final e = started(songWith([(0, 0, 'C-4 00 . 037')]));
    final got = <double>[];
    for (var i = 0; i < 6; i++) {
      e.stepFrame();
      got.add(e.channel(0).semis);
    }
    expect(got, [60, 63, 67, 60, 63, 67]);
  });

  test('slides move 1/16 semitone per unit per frame', () {
    final e = started(songWith([(0, 0, 'C-4 00 . 110')]));
    e.stepFrame();
    expect(e.channel(0).semis, 61); // 16/16 on the first frame
    e.stepFrame();
    expect(e.channel(0).semis, 62);
    final d = started(
      songWith([(0, 0, 'C-4 00 . 208'), (0, 1, '... .. . 200')]),
    );
    for (var i = 0; i < 6; i++) {
      d.stepFrame();
    }
    expect(d.channel(0).semis, 57); // 6 frames × 0.5 down
    d.stepFrame(); // row 1: 200 stops it
    expect(d.channel(0).semis, 57);
  });

  test('portamento glides to the new note and stops there', () {
    final e = started(
      songWith([(0, 0, 'C-4 00 . ...'), (0, 1, 'D-4 00 . 308')]),
    );
    for (var i = 0; i < 6; i++) {
      e.stepFrame();
    }
    expect(e.channel(0).semis, 60);
    final seen = <double>[];
    for (var i = 0; i < 6; i++) {
      e.stepFrame();
      seen.add(e.channel(0).semis);
    }
    expect(seen, [60.5, 61, 61.5, 62, 62, 62]);
  });

  test('vibrato is stepped at the frame rate with speed and depth', () {
    final e = started(songWith([(0, 0, 'A-4 00 . 484')], rows: 64));
    final got = <double>[];
    for (var i = 0; i < 32; i++) {
      e.stepFrame();
      got.add(e.channel(0).semis);
    }
    // Speed 8: a cycle every 8 frames; depth 4 = ±0.5 semitone.
    expect(got.reduce(math.max), closeTo(69.5, 1e-9));
    expect(got.reduce(math.min), closeTo(68.5, 1e-9));
    for (var i = 8; i < 32; i++) {
      expect(got[i], got[i - 8]);
    }
    // Values change only on frames: every value is a whole step (1/16).
    for (final g in got) {
      expect((g * 16) % 1, 0);
    }
  });

  test('speed and tempo set row length in frames', () {
    final e = started(songWith([(0, 0, '... .. . F03')]));
    var frames = 0;
    while (e.row == 0) {
      e.stepFrame();
      frames++;
    }
    expect(frames, 3);
    // Tempo 300 = twice as fast as 150: rows of 3 frames at speed 6.
    final t = started(songWith([(0, 0, '... .. . FFF')], speed: 6));
    t.stepFrame();
    expect(t.tempo, 255);
    final f = started(
      songWith([(1, 0, '... .. . F02'), (2, 0, '... .. . F96')]),
    );
    var n = 0;
    while (f.row < 4) {
      f.stepFrame();
      n++;
    }
    // speed 2 at tempo 150 (0x96): 2 frames per row.
    expect(n, 8);
  });

  test('swing makes even rows longer and odd rows shorter, in pairs', () {
    final s = songWith([], speed: 10)..swing = 60;
    final back = Song.fromJson(jsonDecode(jsonEncode(s.toJson())), channelsFor);
    expect(back.swing, 60);
    expect(Song.fromJson(songWith([]).toJson(), channelsFor).swing, 50);
    final e = started(back);
    final lengths = <int>[];
    var frames = 0, row = 0;
    while (lengths.length < 6) {
      e.stepFrame();
      frames++;
      if (e.row != row) {
        lengths.add(frames);
        frames = 0;
        row = e.row;
      }
    }
    // 60 % of a 20-frame pair: 12 frames, then 8.
    expect(lengths, [12, 8, 12, 8, 12, 8]);
    // Straight (50 %): every row lasts the speed.
    final st = started(songWith([], speed: 10));
    var n = 0;
    while (st.row < 4) {
      st.stepFrame();
      n++;
    }
    expect(n, 40);
  });

  test('Bxx jumps and Dxx breaks to the next order', () {
    final m = machineById('gb');
    final p1 = Pattern(m.channels.length, 16);
    final p2 = Pattern(m.channels.length, 16)
      ..cells[0][2] = Cell.parse('... .. . B00');
    final s = songWith(
      [(0, 1, '... .. . D05')],
      extra: [p1, p2],
      order: [0, 1, 2],
      speed: 1,
    );
    final e = started(s);
    e.stepFrame(); // row 0
    e.stepFrame(); // row 1 with D05
    expect((e.order, e.row), (1, 5));
    for (var i = 0; i < 11; i++) {
      e.stepFrame();
    }
    expect((e.order, e.row), (2, 0));
    e
      ..stepFrame()
      ..stepFrame()
      ..stepFrame(); // row 2: B00
    expect((e.order, e.row), (0, 0));
    expect(e.loops, 1);
  });

  test('note release, cut, delayed cut and delay', () {
    final inst = Instrument(
      patch: 'pulse',
      volume: Envelope([15, 12, 9, 6, 3, 0], -1, 1),
    );
    final e = started(
      songWith(
        [(0, 0, 'C-4 00 . ...'), (0, 2, '=== .. . ...')],
        instruments: [inst],
        speed: 4,
      ),
    );
    final levels = <int>[];
    for (var i = 0; i < 14; i++) {
      e.stepFrame();
      levels.add(e.channel(0).level);
    }
    // Holds at the release point (12) until "===" on row 2 (frame 8).
    expect(levels, [15, 12, 12, 12, 12, 12, 12, 12, 9, 6, 3, 0, 0, 0]);

    final c = started(songWith([(0, 0, 'C-4 00 . S02')]));
    final cut = [for (var i = 0; i < 4; i++) (c..stepFrame()).channel(0).level];
    expect(cut, [15, 15, 0, 0]);

    final g = started(songWith([(0, 0, 'C-4 00 . G03')]));
    final d = [for (var i = 0; i < 5; i++) (g..stepFrame()).channel(0).active];
    expect(d, [false, false, false, true, true]);
  });

  test('volume column scales the envelope with chip-style rounding', () {
    final e = started(songWith([(0, 0, 'C-4 00 8 ...')]));
    e.stepFrame();
    expect(e.channel(0).level, 8);
    final s = started(songWith([(0, 0, 'C-4 00 F A04')]));
    final v = [for (var i = 0; i < 4; i++) (s..stepFrame()).channel(0).level];
    expect(v, [15, 14, 14, 13]); // 4/8 of a step per frame
  });

  test('envelopes loop and release', () {
    final st = EnvelopeState()..start(Envelope([1, 2, 3, 4], 1, 2));
    final held = [for (var i = 0; i < 7; i++) st.next(0)];
    expect(held, [1, 2, 3, 2, 3, 2, 3]);
    st.release();
    expect([for (var i = 0; i < 3; i++) st.next(0)], [4, 4, 4]);
    final tail = EnvelopeState()..start(Envelope([5, 6, 7], 1));
    expect([for (var i = 0; i < 6; i++) tail.next(0)], [5, 6, 7, 6, 7, 6]);
    final empty = EnvelopeState()..start(Envelope());
    expect(empty.next(9), 9);
    expect(Envelope.parse('15 12 | 10 8 / 4 0').toText(), '15 12 | 10 8 / 4 0');
  });

  test('the driver ticks at the machine frame rate (NTSC / PAL)', () {
    final s = songWith([(0, 0, 'C-4 00 . ...')]);
    final gb = TrackerEngine(renderRate.toDouble())..setSong(s);
    expect(gb.fps, closeTo(59.73, 0.01));
    s.region = Region.pal;
    expect((TrackerEngine(44100)..setSong(s)).fps, 50);
    final sid = songWith([(0, 0, 'C-4 00 . ...')], machine: 'sid');
    expect((TrackerEngine(44100)..setSong(sid)).fps, closeTo(50.125, 0.01));
    sid.region = Region.ntsc;
    expect((TrackerEngine(44100)..setSong(sid)).fps, closeTo(59.94, 0.01));
    // One second of audio = one second of frames.
    final e = started(songWith([(0, 0, 'C-4 00 . ...')], rows: 64, speed: 1));
    e.render(Float32List(44100 * 2), 44100);
    expect(e.frames, inInclusiveRange(59, 60));
  });

  test('a timer-driven song runs at its timer rate on any machine', () {
    for (final id in ['snes', 'sid', 'opl2', 'paula', 'fm']) {
      final s = songWith([(0, 0, 'C-4 00 . ...')], machine: id)
        ..region = Region.timer
        ..timerHz = 60;
      expect((TrackerEngine(44100)..setSong(s)).fps, 60, reason: id);
      // Ten rows of six frames = exactly one second on every machine.
      expect(songSeconds(s), closeTo(16 * 6 / 60, 1e-9), reason: id);
    }
    final s = songWith([(0, 0, 'C-4 00 . ...')])
      ..region = Region.timer
      ..timerHz = 72.5;
    final back = Song.fromJson(s.toJson(), channelsFor);
    expect(back.region, Region.timer);
    expect(back.timerHz, 72.5);
  });

  test('a new note on a held one keys the chip again (FM, Paula)', () {
    // Two notes back to back with no gap: the second must restart the
    // FM envelopes, so its attack is heard again.
    double attackEnergy(String cells2) {
      final s = songWith(
        [(0, 0, 'C-3 00 F ...'), (0, 8, cells2)],
        machine: 'fm',
        instruments: [Instrument(name: 'B', patch: 'epiano')],
      );
      final e = started(s);
      final buf = Float32List(44100 * 2);
      e.render(buf, 44100);
      // Energy just after row 8 (8 rows x 6 frames at 59.92 Hz).
      final start = (8 * 6 / 59.92 * 44100).round();
      var sum = 0.0;
      for (var i = start; i < start + 2000; i++) {
        sum += buf[i * 2] * buf[i * 2];
      }
      return sum;
    }

    final retriggered = attackEnergy('C-3 00 F ...');
    final held = attackEnergy('... .. . ...');
    expect(retriggered, greaterThan(held * 1.2));
  });

  test('S-DSP samples keep their ADSR and echo registers', () {
    final pcm = Int8List.fromList([
      for (var i = 0; i < 640; i++) (math.sin(i * math.pi / 16) * 100).round(),
    ]);
    final d = SampleData('Pad', pcm, 32000, root: 69, loop: 0).copyWith(
      attackRate: 6,
      decayRate: 1,
      sustainLevel: 5,
      sustainRate: 3,
      echo: true,
    );
    expect(d.adsr1, 0x80 | 0x10 | 6);
    expect(d.adsr2, (5 << 5) | 3);
    final back = SampleData.fromJson(d.toJson())!;
    expect([back.adsr1, back.adsr2, back.echo], [d.adsr1, d.adsr2, true]);
    final plain = SampleData.fromJson(SampleData('P', pcm, 32000).toJson())!;
    expect([plain.adsr1, plain.adsr2, plain.echo], [0xAE, 0xC0, false]);
    // With echo on, the note keeps sounding after it is cut (the echo).
    double tail(bool echo) {
      final s = songWith(
        [(0, 0, 'A-4 00 F ...'), (0, 4, '--- .. . ...')],
        machine: 'snes',
        instruments: [
          Instrument(
            name: 'Pad',
            patch: 'lead',
            sample: d.copyWith(echo: echo),
          ),
        ],
      );
      final e = started(s);
      final buf = Float32List(44100 * 2);
      e.render(buf, 44100);
      final from = (4 * 6 / 60.10 * 44100).round() + 2000;
      var sum = 0.0;
      for (var i = from; i < from + 4000; i++) {
        sum += buf[i * 2] * buf[i * 2];
      }
      return sum;
    }

    expect(tail(true), greaterThan(tail(false) * 10 + 1e-6));
  });

  test('every catalog chip (but speech) is a machine with channels', () {
    final all = machines;
    expect(all.map((m) => m.id), containsAll(['gb', 'nes', 'sid', 'ay']));
    expect(all.any((m) => m.id == 'speech'), isFalse);
    expect(machineById('gb').channels.map((c) => c.name), [
      'Pulse 1',
      'Pulse 2',
      'Wave',
      'Noise',
    ]);
    expect(machineById('nes').channels.length, 4);
    expect(machineById('sid').channels.length, 3);
    for (final m in all) {
      expect(m.channels, isNotEmpty, reason: m.id);
      for (final c in m.channels) {
        for (final p in c.patches) {
          expect(m.hasPatch(p), isTrue, reason: '${m.id}/$p');
        }
      }
      // A note on each channel makes sound without errors.
      final s = m.newSong();
      for (var ch = 0; ch < m.channels.length; ch++) {
        s.patterns[0].cells[ch][0] = Cell(note: 60, inst: 0);
      }
      s.instruments = [
        for (var ch = 0; ch < m.channels.length; ch++)
          Instrument(patch: m.channels[ch].defaultPatch),
      ];
      for (var ch = 0; ch < m.channels.length; ch++) {
        s.patterns[0].cells[ch][0] = Cell(note: 60, inst: ch);
      }
      final out = renderSong(RenderJob(s, maxSeconds: 0.5, tailSeconds: 0));
      expect(out.any((v) => v.abs() > 0.01), isTrue, reason: m.id);
    }
  });

  test('drawn waves and Locker samples reach the chips', () {
    Float32List render(Song s) =>
        renderSong(RenderJob(s, maxSeconds: 0.4, tailSeconds: 0));
    double diff(Float32List a, Float32List b) {
      var d = 0.0;
      for (var i = 0; i < a.length && i < b.length; i++) {
        d += (a[i] - b[i]).abs();
      }
      return d;
    }

    const drawn = CustomWave('Spiky', [1, -1, -1, -1, 0.5, -1, -1, -1]);
    for (final (id, patch) in [
      ('gb', 'wave'),
      ('scc', 'wave'),
      ('pce', 'wave'),
      ('wsg', 'wave'),
    ]) {
      final m = machineById(id);
      final ch = m.channels.indexWhere((c) => c.patches.contains(patch));
      final plain = songWith(
        [(ch, 0, 'A-4 00 . ...')],
        machine: id,
        instruments: [Instrument(patch: patch)],
      );
      final own = songWith(
        [(ch, 0, 'A-4 00 . ...')],
        machine: id,
        instruments: [Instrument(patch: patch, wave: drawn)],
      );
      final a = render(plain), b = render(own);
      expect(b.any((v) => v.abs() > 0.01), isTrue, reason: id);
      expect(diff(a, b), greaterThan(1), reason: '$id plays the drawn wave');
    }
    final pcm = Int8List.fromList([
      for (var i = 0; i < 8000; i++)
        (math.sin(i / 8000 * 2 * math.pi * 220 * 0.5) * 100).round(),
    ]);
    final sample = SampleData('Tone', pcm, 8000, root: 57);
    for (final id in ['paula', 'snes']) {
      final s = songWith(
        [(0, 0, 'A-4 00 . ...')],
        machine: id,
        instruments: [
          Instrument(
            patch: machineById(id).channels[0].defaultPatch,
            sample: sample,
          ),
        ],
      );
      final out = render(s);
      expect(out.any((v) => v.abs() > 0.01), isTrue, reason: id);
    }
  });
}
