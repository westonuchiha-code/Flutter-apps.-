// Three short instrumental demo songs, written note by note for the real
// channels of each machine (no speech: the vocals rule).
import 'package:fx_kit/fx_kit.dart';

import 'model/song.dart';

/// Helpers that write into a pattern.
class _P {
  _P(int channels, [int rows = 64]) : p = Pattern(channels, rows);
  final Pattern p;

  void put(int ch, int row, Cell c) {
    if (row < p.length) p.cells[ch][row] = c;
  }

  /// A line of "note:rows" tokens ("r" = release, "x" = cut). A trailing
  /// "~" adds vibrato to that note (stopped on the next one); a trailing
  /// "^" slides into it (portamento).
  void melody(
    int ch,
    int inst,
    int start,
    String seq, {
    int vib = 0x43,
    int porta = 0x18,
    int? vol,
  }) {
    var r = start;
    var vibOn = false, portaOn = false;
    for (final tok in seq.split(RegExp(r'\s+'))) {
      if (tok.isEmpty) continue;
      final parts = tok.split(':');
      var name = parts[0];
      final len = int.parse(parts[1]);
      final v = name.endsWith('~');
      final sl = name.endsWith('^');
      if (v || sl) name = name.substring(0, name.length - 1);
      var fx = '';
      var param = 0;
      if (v) {
        fx = '4';
        param = vib;
      } else if (sl) {
        fx = '3';
        param = porta;
      } else if (portaOn) {
        fx = '3';
      } else if (vibOn) {
        fx = '4';
      }
      if (name == 'r' || name == 'x') {
        put(
          ch,
          r,
          Cell(note: name == 'r' ? noteOff : noteCut, fx: fx, param: param),
        );
      } else {
        put(
          ch,
          r,
          Cell(
            note: parseNote(name)!,
            inst: inst,
            vol: vol ?? -1,
            fx: fx,
            param: param,
          ),
        );
      }
      vibOn = v;
      portaOn = sl;
      r += len;
    }
  }

  /// An arpeggiated chord every [every] rows across a bar of 16 rows.
  void chord(
    int ch,
    int inst,
    int bar,
    String root,
    int arp, {
    int every = 16,
    List<int> vols = const [],
    int length = 16,
  }) {
    final n = parseNote(root)!;
    for (var i = 0, r = 0; r < length; r += every, i++) {
      put(
        ch,
        bar * 16 + r,
        Cell(
          note: n,
          inst: inst,
          vol: vols.isEmpty ? -1 : vols[i % vols.length],
          fx: '0',
          param: arp,
        ),
      );
    }
  }

  /// A bass bar from a pattern of semitone offsets (one per 2 rows; null =
  /// rest).
  void bass(int ch, int inst, int bar, String root, List<int?> steps) {
    final n = parseNote(root)!;
    for (var i = 0; i < steps.length; i++) {
      final s = steps[i];
      put(
        ch,
        bar * 16 + i * 2,
        s == null ? const Cell(note: noteCut) : Cell(note: n + s, inst: inst),
      );
    }
  }

  /// Drums from a 16-character bar ("k" kick, "s" snare, "h" hat, "o" open
  /// hat, "." nothing), with each sound's instrument and note.
  void drums(
    int ch,
    int bar,
    String hits,
    Map<String, (int inst, String note, int vol)> kit,
  ) {
    for (var i = 0; i < hits.length && i < 16; i++) {
      final d = kit[hits[i]];
      if (d == null) continue;
      put(
        ch,
        bar * 16 + i,
        Cell(note: parseNote(d.$2)!, inst: d.$1, vol: d.$3),
      );
    }
  }
}

Envelope _env(List<int> v, {int loop = -1, int release = -1}) =>
    Envelope(v, loop, release);

// ---------------------------------------------------------------------------
// Game Boy: "Pocket Sunrise" (A minor, 128 BPM)
// ---------------------------------------------------------------------------

Song gameBoyDemo() {
  final inst = [
    Instrument(
      name: 'Lead 50%',
      patch: 'pulse',
      volume: _env([15, 14, 13, 12, 11, 10, 8, 6, 4, 2, 0], release: 5),
      duty: _env([2]),
    ),
    Instrument(
      name: 'Chord 25%',
      patch: 'pulse',
      volume: _env([11, 10, 9, 8, 7, 7, 6, 6, 5, 5, 4]),
      duty: _env([1]),
    ),
    Instrument(name: 'Wave Bass', patch: 'wave', duty: _env([3])),
    Instrument(
      name: 'Kick',
      patch: 'noise',
      volume: _env([15, 13, 10, 7, 4, 2, 0]),
      arp: _env([0, -7, -14, -19, -24]),
    ),
    Instrument(
      name: 'Snare',
      patch: 'noise',
      volume: _env([15, 13, 11, 9, 7, 5, 4, 3, 2, 1, 0]),
    ),
    Instrument(
      name: 'Hat',
      patch: 'noise',
      volume: _env([10, 6, 3, 1, 0]),
      duty: _env([1]),
    ),
  ];
  const kit = {
    'k': (3, 'C-4', 15),
    's': (4, 'A-6', 14),
    'h': (5, 'C-8', 9),
    'o': (5, 'C-8', 12),
  };
  const chords = [
    ['A-4', 0x37],
    ['F-4', 0x47],
    ['C-4', 0x47],
    ['G-4', 0x47],
  ];
  const chorusChords = [
    ['F-4', 0x47],
    ['G-4', 0x47],
    ['E-4', 0x37],
    ['A-4', 0x37],
  ];
  const bassRoots = ['A-2', 'F-2', 'C-3', 'G-2'];
  const chorusRoots = ['F-2', 'G-2', 'E-2', 'A-2'];
  const groove = [0, 0, 12, 0, 0, 7, 12, 10];

  _P base(List<List<Object>> ch, List<String> roots, {bool fill = false}) {
    final b = _P(4);
    for (var bar = 0; bar < 4; bar++) {
      b.chord(
        1,
        1,
        bar,
        ch[bar][0] as String,
        ch[bar][1] as int,
        every: 4,
        vols: const [13, 9, 11, 9],
      );
      b.bass(2, 2, bar, roots[bar], groove);
      final last = bar == 3 && fill;
      b.drums(3, bar, last ? 'k.h.s.h.k.s.ssss' : 'k.h.s.hok.h.s.ho', kit);
    }
    return b;
  }

  // Intro: chords, bass and drums, a little lead pickup at the end.
  final intro = base(chords, bassRoots, fill: true);
  intro.melody(0, 0, 56, 'E-5:2 G-5:2 A-5:2 B-5:2');
  intro.put(0, 0, const Cell(fx: 'F', param: 7));

  final verse = base(chords, bassRoots);
  verse.melody(0, 0, 0, '''
    C-6:4 B-5:2 A-5:2 E-5:6 G-5:2
    A-5:6 G-5:2 F-5:2 E-5:2 C-5:4
    E-5:4 G-5:4 C-6:6 B-5:2
    D-6~:8 B-5:4 G-5:3 r:1''');

  final chorus = base(chorusChords, chorusRoots, fill: true);
  chorus.melody(0, 0, 0, '''
    A-5:2 C-6:2 A-5:2 G-5:2 F-5:6 A-5:2
    B-5:4 D-6:2 B-5:2 G-5:8
    G-5:2 B-5:2 E-6:4 D-6:2 B-5:2 G-5:4
    A-5~:8 E-5:2 G-5:2 A-5^:4''');

  return Song(
    name: 'Pocket Sunrise',
    author: 'Chip Tracker demo',
    machine: 'gb',
    speed: 7,
    patterns: [intro.p, verse.p, chorus.p],
    order: [0, 1, 2, 1, 2],
    loopTo: 1,
    instruments: inst,
    master: 1.6,
  );
}

// ---------------------------------------------------------------------------
// NES: "Castle Stairs" (E minor, 150 BPM)
// ---------------------------------------------------------------------------

Song nesDemo() {
  final inst = [
    Instrument(
      name: 'Lead 25%',
      patch: 'pulse',
      volume: _env([13, 12, 11, 10, 9, 9, 8, 6, 4, 2, 0], release: 5),
      duty: _env([1]),
    ),
    Instrument(
      name: 'Echo 12.5%',
      patch: 'pulse',
      volume: _env([7, 6, 5, 4, 4, 3, 3, 2], release: 4),
      duty: _env([0]),
    ),
    Instrument(name: 'Triangle', patch: 'triangle'),
    Instrument(
      name: 'Kick',
      patch: 'triangle',
      volume: _env([15, 15, 15, 0]),
      arp: _env([24, 12, 5, 0]),
    ),
    Instrument(
      name: 'Snare',
      patch: 'noise',
      volume: _env([15, 12, 10, 8, 6, 5, 4, 3, 2, 1, 0]),
    ),
    Instrument(
      name: 'Hat',
      patch: 'noise',
      volume: _env([8, 5, 3, 1, 0]),
      duty: _env([1]),
    ),
    Instrument(
      name: 'Arp 50%',
      patch: 'pulse',
      volume: _env([11, 10, 9, 8, 7, 6]),
      duty: _env([2]),
    ),
  ];
  const kit = {'s': (4, 'C-6', 13), 'h': (5, 'C-8', 9)};
  const roots = ['E-2', 'C-2', 'D-2', 'B-1'];
  const chords = [
    ['E-4', 0x37],
    ['C-4', 0x47],
    ['D-4', 0x47],
    ['B-3', 0x47],
  ];

  _P base({bool lead = true}) {
    final b = _P(4);
    for (var bar = 0; bar < 4; bar++) {
      // Triangle: bass in eighths with a kick thump on the beats.
      final r = parseNote(roots[bar])! + 12;
      for (var i = 0; i < 16; i += 2) {
        final kick = i % 8 == 0;
        b.put(
          2,
          bar * 16 + i,
          kick
              ? Cell(note: r, inst: 3)
              : Cell(note: r + (i % 4 == 2 ? 0 : 7), inst: 2),
        );
        b.put(2, bar * 16 + i + 1, const Cell(note: noteCut));
      }
      b.drums(3, bar, bar == 3 ? 'h.h.s.h.h.s.s.ss' : 'h.h.s.h.h.h.s.hh', kit);
      if (!lead) {
        b.chord(
          1,
          6,
          bar,
          chords[bar][0] as String,
          chords[bar][1] as int,
          every: 4,
          vols: const [12, 8, 10, 8],
        );
      }
    }
    return b;
  }

  final intro = base(lead: false);
  intro.put(0, 0, const Cell(fx: 'F', param: 6));

  final a = base();
  const tune = '''
    E-5:2 F#5:2 G-5:4 B-5:4 A-5:2 G-5:2
    E-5:6 G-5:2 C-6:4 B-5:2 A-5:2
    F#5:4 A-5:4 D-6:4 C-6:2 B-5:2
    B-5~:12 D#5:2 F#5:2''';
  a.melody(0, 0, 0, tune);
  // The second pulse echoes the lead three rows late, quieter.
  a.melody(1, 1, 3, tune);

  final b = base();
  const tune2 = '''
    G-5:2 A-5:2 B-5:4 E-6:4 D-6:2 B-5:2
    C-6:6 B-5:2 A-5:4 G-5:2 E-5:2
    D-5:4 F#5:4 A-5:4 G-5:2 F#5:2
    E-5~:12 r:4''';
  b.melody(0, 0, 0, tune2);
  for (var bar = 0; bar < 4; bar++) {
    b.chord(
      1,
      6,
      bar,
      chords[bar][0] as String,
      chords[bar][1] as int,
      every: 8,
      vols: const [9, 7],
    );
  }

  return Song(
    name: 'Castle Stairs',
    author: 'Chip Tracker demo',
    machine: 'nes',
    speed: 6,
    patterns: [intro.p, a.p, b.p],
    order: [0, 1, 2, 1, 2],
    loopTo: 1,
    instruments: inst,
    master: 3.0,
  );
}

// ---------------------------------------------------------------------------
// Commodore 64: "Datasette Dreams" (D minor, PAL, 125 BPM)
// ---------------------------------------------------------------------------

Song sidDemo() {
  final inst = [
    Instrument(
      name: 'PWM Lead',
      patch: 'pwm',
      volume: _env([15, 15, 14, 13, 12, 12, 10, 8, 6, 4, 2, 0], release: 5),
      duty: _env([6]),
    ),
    Instrument(
      name: 'Saw Arp',
      patch: 'saw',
      volume: _env([13, 12, 11, 10, 10, 9, 9, 8, 8, 7]),
      duty: _env([12, 11, 10, 9, 8, 7, 6, 6, 5, 5, 4]),
    ),
    Instrument(
      name: 'Filter Bass',
      patch: 'bass',
      volume: _env([13, 12, 11, 10, 10], release: 4),
      duty: _env([9, 7, 6, 5, 4, 4, 3]),
    ),
    Instrument(
      name: 'Ring Bell',
      patch: 'ring',
      volume: _env([13, 11, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]),
      duty: _env([5]),
    ),
  ];
  const roots = ['D-2', 'A#1', 'C-2', 'A-1'];
  const chords = [
    ['D-4', 0x37],
    ['A#3', 0x47],
    ['C-4', 0x47],
    ['A-3', 0x47],
  ];
  const groove = [0, 12, 0, 12, 0, 12, 10, 12];

  _P base() {
    final b = _P(3);
    for (var bar = 0; bar < 4; bar++) {
      b.chord(
        1,
        1,
        bar,
        chords[bar][0] as String,
        chords[bar][1] as int,
        every: 4,
        vols: const [15, 11, 13, 11],
      );
      b.bass(2, 2, bar, roots[bar], groove);
    }
    return b;
  }

  final intro = base();
  intro.put(0, 0, const Cell(fx: 'F', param: 6));
  intro.melody(0, 3, 0, '''
    A-5:4 F-5:4 D-5:8
    F-5:4 D-5:4 A#4:8
    G-5:4 E-5:4 C-5:8
    E-5:4 C#5:4 A-4:4 r:4''');

  final verse = base();
  verse.melody(0, 0, 0, '''
    D-5:4 F-5:2 A-5:6 G-5:2 F-5:2
    F-5:4 D-5:2 A#4:6 C-5:2 D-5:2
    E-5:4 G-5:2 C-6:6 A#5:2 A-5:2
    A-5~:10 G-5:2 F-5:2 E-5:2''');

  final chorus = base();
  chorus.melody(0, 0, 0, '''
    A-5:2 D-6:6 C-6:4 A-5:4
    A#5:2 F-5:6 G-5:4 A-5:4
    C-6:2 G-5:6 A#5:4 C-6:4
    C#6~:8 E-6^:4 r:4''');

  return Song(
    name: 'Datasette Dreams',
    author: 'Chip Tracker demo',
    machine: 'sid',
    speed: 6,
    patterns: [intro.p, verse.p, chorus.p],
    order: [0, 1, 2, 1, 2],
    loopTo: 1,
    instruments: inst,
    master: 2.8,
    fx: [
      EffectSpec(
        EffectKind.echo,
        values: {'mix': 0.18, 'time': 360, 'feedback': 0.3},
      ),
    ],
  );
}

/// (title, machine, builder).
final demoSongs = <(String, String, Song Function())>[
  ('Pocket Sunrise', 'Game Boy', gameBoyDemo),
  ('Castle Stairs', 'NES', nesDemo),
  ('Datasette Dreams', 'Commodore 64', sidDemo),
];
