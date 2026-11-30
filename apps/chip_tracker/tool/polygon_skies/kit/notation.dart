// Writing music for Chip Tracker songs in a compact form: chord symbols,
// melody lines ("A4:2 D5:2 F#5:3", lengths in rows), voice-led chord
// voicings, and a Part that collects cells on an absolute row timeline and
// becomes a Song of 64-row patterns (identical patterns shared, as a
// tracker musician would reuse them).
import 'dart:convert';
import 'dart:math' as math;

import 'package:chip_tracker/src/model/machines.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:fx_kit/fx_kit.dart';

const rowsPerBar = 16;
const patternRows = 64;

const _pc = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};

int _pitchClass(String s) {
  var v = _pc[s[0]]!;
  for (final c in s.substring(1).split('')) {
    if (c == '#') v++;
    if (c == 'b') v--;
  }
  return v % 12;
}

/// "F#5" → 78 (C4 = 60, Chip Tracker's C-4).
int pitch(String s) {
  final m = RegExp(r'^([A-G][#b]?)(-?\d)$').firstMatch(s);
  if (m == null) throw FormatException('bad note $s');
  final name = m.group(1)!;
  var v = _pc[name[0]]!;
  if (name.length > 1) v += name[1] == '#' ? 1 : -1;
  return (int.parse(m.group(2)!) + 1) * 12 + v;
}

class Chord {
  Chord(this.symbol, this.root, this.intervals, this.bass);

  factory Chord.parse(String sym) {
    final parts = sym.split('/');
    final m = RegExp(r'^([A-G][#b]?)(.*)$').firstMatch(parts[0])!;
    final root = _pitchClass(m.group(1)!);
    final q = m.group(2)!;
    final iv = switch (q) {
      '' => [0, 4, 7],
      'm' => [0, 3, 7],
      '7' => [0, 4, 7, 10],
      'maj7' => [0, 4, 7, 11],
      'm7' => [0, 3, 7, 10],
      'sus' => [0, 5, 7],
      '7sus' => [0, 5, 7, 10],
      'm6' => [0, 3, 7, 9],
      '6' => [0, 4, 7, 9],
      'm7b5' => [0, 3, 6, 10],
      'add9' => [0, 4, 7, 14],
      'm9' => [0, 3, 7, 10, 14],
      'm11' => [0, 3, 7, 10, 14, 17],
      'maj9' => [0, 4, 7, 11, 14],
      '9' => [0, 4, 7, 10, 14],
      '13' => [0, 4, 7, 10, 14, 21],
      '13sus' => [0, 5, 7, 10, 14, 21],
      '7b9' => [0, 4, 7, 10, 13],
      '7#9' => [0, 4, 7, 10, 15],
      _ => throw FormatException('chord quality $q'),
    };
    final bass = parts.length > 1 ? _pitchClass(parts[1]) : root;
    return Chord(sym, root, iv, bass);
  }

  final String symbol;
  final int root;
  final List<int> intervals;
  final int bass;

  Set<int> get pcs => {for (final i in intervals) (root + i) % 12};

  Chord transposed(int semis) =>
      Chord(symbol, (root + semis) % 12, intervals, (bass + semis) % 12);

  /// A jazz pianist's rootless voicing of [n] notes (the bass has the
  /// root): third (or the sus fourth), seventh (or sixth), the ninth
  /// (natural, flat or sharp), then the thirteenth, eleventh and fifth.
  List<int> rootless(int n) {
    final iv = intervals.toSet();
    final order = [
      for (final group in const [
        [4, 3, 5],
        [10, 11, 9, 6],
        [14, 13, 15],
        [21],
        [17],
        [7],
        [0],
      ])
        for (final i in group)
          if (iv.contains(i)) i,
    ];
    final seen = <int>{};
    final out = <int>[];
    for (final i in order) {
      final pc = (root + i) % 12;
      if (seen.add(pc)) out.add(pc);
      if (out.length == n) break;
    }
    return out;
  }

  /// Pitch classes in order of importance for a voicing of [n] notes
  /// (the fifth is dropped first, then the root).
  List<int> forVoices(int n) {
    final tones = [for (final i in intervals) (root + i) % 12];
    if (tones.length <= n) {
      final out = [...tones];
      while (out.length < n) {
        out.add(root % 12);
      }
      return out;
    }
    final fifth = (root + 7) % 12;
    final drop = [...tones]..remove(fifth);
    if (drop.length <= n) return drop;
    return drop.where((p) => p != root % 12).take(n).toList();
  }
}

/// A chord over a span of rows.
class ChordSpan {
  ChordSpan(this.row, this.len, this.chord);
  final int row, len;
  final Chord chord;
}

/// "D | G/D | F#m7 B7" from [bar]: one chord a bar, or two a bar (8 rows
/// each).
List<ChordSpan> chordBars(String text, int bar, {int transpose = 0}) {
  final out = <ChordSpan>[];
  final bars = text.split('|').map((b) => b.trim()).toList();
  for (var i = 0; i < bars.length; i++) {
    final names = bars[i].split(RegExp(r'\s+'));
    final len = rowsPerBar ~/ names.length;
    for (var k = 0; k < names.length; k++) {
      out.add(
        ChordSpan(
          (bar + i) * rowsPerBar + k * len,
          len,
          Chord.parse(names[k]).transposed(transpose),
        ),
      );
    }
  }
  return out;
}

/// One note of a line (null [note] = rest).
class N {
  N(this.row, this.note, this.len, {this.slide = false});
  final int row, len;
  final int? note;
  final bool slide;
  N shifted({int rows = 0, int semis = 0}) =>
      N(row + rows, note == null ? null : note! + semis, len, slide: slide);
}

/// "A4:2 D5:2 r:4 F#5^:2" from row [start] ("^" = slide into the note).
List<N> line(String text, int start, {int transpose = 0}) {
  final out = <N>[];
  var r = start;
  for (final tok in text.trim().split(RegExp(r'\s+'))) {
    if (tok.isEmpty) continue;
    final p = tok.split(':');
    var name = p[0];
    final len = int.parse(p[1]);
    final slide = name.endsWith('^');
    if (slide) name = name.substring(0, name.length - 1);
    out.add(
      N(r, name == 'r' ? null : pitch(name) + transpose, len, slide: slide),
    );
    r += len;
  }
  return out;
}

/// Rows a line lasts.
int lineRows(List<N> l) =>
    l.isEmpty ? 0 : l.last.row + l.last.len - l.first.row;

/// Chord at [row] in [chords].
Chord chordAt(List<ChordSpan> chords, int row) {
  for (final c in chords) {
    if (row >= c.row && row < c.row + c.len) return c.chord;
  }
  return chords.last.chord;
}

/// Voice-led voicing: [n] notes in [lo]..[hi] covering the chord, as close
/// as possible to [prev] (no clusters low down).
List<int> voice(
  Chord c,
  int n,
  int lo,
  int hi,
  List<int>? prev, {
  bool rootless = false,
}) {
  final pcs = rootless ? c.rootless(n) : c.forVoices(n);
  final options = [
    for (final pc in pcs)
      [
        for (var m = lo; m <= hi; m++)
          if (m % 12 == pc) m,
      ],
  ];
  List<int>? best;
  var bestCost = double.infinity;
  void search(int i, List<int> chosen) {
    if (i == options.length) {
      final v = [...chosen]..sort();
      if (v.toSet().length != v.length) return;
      var cost = 0.0;
      for (var k = 0; k + 1 < v.length; k++) {
        final gap = v[k + 1] - v[k];
        if (gap < 3 && v[k] < 62) cost += 6;
        if (gap <= 1) cost += 4;
        if (gap > 9) cost += (gap - 9) * 1.5;
      }
      if (prev != null && prev.length == v.length) {
        final p = [...prev]..sort();
        for (var k = 0; k < v.length; k++) {
          cost += (v[k] - p[k]).abs();
        }
      } else {
        final centre = (lo + hi) / 2;
        for (final x in v) {
          cost += (x - centre).abs() * 0.3;
        }
      }
      if (cost < bestCost) {
        bestCost = cost;
        best = v;
      }
      return;
    }
    for (final m in options[i]) {
      chosen.add(m);
      search(i + 1, chosen);
      chosen.removeLast();
    }
  }

  search(0, []);
  return best!;
}

/// Highest note of [pcs] at or below [note].
int below(int note, Set<int> pcs) {
  var n = note;
  while (!pcs.contains(n % 12)) {
    n--;
  }
  return n;
}

/// A note a third or so under [mel]: the nearest chord tone 3-5 semitones
/// below, else the scale third below.
int harmonyBelow(int mel, Chord c, Set<int> scale) {
  for (var d = 3; d <= 5; d++) {
    if (c.pcs.contains((mel - d) % 12)) return mel - d;
  }
  var n = mel - 1, steps = 0;
  while (true) {
    if (scale.contains(n % 12) || c.pcs.contains(n % 12)) {
      steps++;
      if (steps == 2) return n;
    }
    n--;
  }
}

Set<int> majorScale(String key) {
  final r = _pitchClass(key);
  return {
    for (final i in [0, 2, 4, 5, 7, 9, 11]) (r + i) % 12,
  };
}

/// Cells of one chip part on an absolute row timeline.
class Part {
  Part(this.name, this.machine, {this.speed = 6, this.swing = 50})
    : channels = channelsFor(machine);

  final String name;
  final String machine;
  final int channels;

  /// Frames per row and swing (percent) the song plays at.
  final int speed, swing;

  /// Frames row [row] lasts (swing lengthens the even rows).
  int framesOf(int row) =>
      (speed * 2 * (row.isEven ? swing : 100 - swing) / 100).round();
  final instruments = <Instrument>[];
  final _cells = <(int, int), Cell>{};
  final fx = <EffectSpec>[];

  int instrument(Instrument i) {
    instruments.add(i);
    return instruments.length - 1;
  }

  Cell at(int ch, int row) => _cells[(ch, row)] ?? Cell.empty;

  void put(
    int ch,
    int row, {
    int? note,
    int? inst,
    int? vol,
    String? fx,
    int? param,
  }) {
    assert(ch < channels);
    final c = at(ch, row);
    _cells[(ch, row)] = c.copyWith(
      note: note,
      inst: inst,
      vol: vol,
      fx: fx,
      param: param,
    );
  }

  bool hasNote(int ch, int row) => at(ch, row).note != noteNone;

  /// A note of [len] rows; [end] is what ends it: '=' release, '-' cut,
  /// '' nothing (it rings until the next note). [gap] cuts it one frame
  /// before its end so a chip with its own envelope (S-DSP, FM) keys off
  /// before the next note instead of jumping to it.
  void note(
    int ch,
    int row,
    int n,
    int len, {
    required int inst,
    int? vol,
    String end = '=',
    bool gap = false,
    String? fx,
    int? param,
  }) {
    put(ch, row, note: n, inst: inst, vol: vol, fx: fx, param: param);
    final stop = row + len;
    if (end.isNotEmpty && !hasNote(ch, stop)) {
      put(ch, stop, note: end == '=' ? noteOff : noteCut);
    }
    // (A one-row note gets its cut on its own row.)
    if (gap && at(ch, stop - 1).fx.isEmpty) {
      put(ch, stop - 1, fx: 'S', param: framesOf(stop - 1) - 1);
    }
  }

  /// Writes a line on [ch]. Slides use portamento ([porta] speed).
  void play(
    int ch,
    List<N> l, {
    required int inst,
    int? vol,
    String end = '=',
    bool gap = false,
    int porta = 0x30,
    bool releaseLast = true,
  }) {
    for (var i = 0; i < l.length; i++) {
      final x = l[i];
      if (x.note == null) {
        if (!hasNote(ch, x.row)) put(ch, x.row, note: noteOff);
        continue;
      }
      final nextIsNote =
          i + 1 < l.length &&
          l[i + 1].note != null &&
          l[i + 1].row == x.row + x.len;
      final nextSlides = nextIsNote && l[i + 1].slide;
      note(
        ch,
        x.row,
        x.note!,
        x.len,
        inst: inst,
        vol: vol,
        end: nextIsNote || (!releaseLast && i == l.length - 1) ? '' : end,
        gap: gap && nextIsNote && !nextSlides,
        fx: x.slide ? '3' : (i > 0 && l[i - 1].slide ? '3' : null),
        param: x.slide ? porta : (i > 0 && l[i - 1].slide ? 0 : null),
      );
    }
  }

  /// The song: 64-row patterns over [totalRows], identical ones shared.
  Song toSong({
    required String title,
    required int totalRows,
    required int loopToRow,
    double timerHz = 60,
    double master = 1,
  }) {
    final count = (totalRows / patternRows).ceil();
    final patterns = <Pattern>[];
    final seen = <String, int>{};
    final order = <int>[];
    for (var p = 0; p < count; p++) {
      final pat = Pattern(channels, patternRows);
      for (var ch = 0; ch < channels; ch++) {
        for (var r = 0; r < patternRows; r++) {
          final c = _cells[(ch, p * patternRows + r)];
          if (c != null) pat.cells[ch][r] = c;
        }
      }
      final key = jsonEncode(pat.toJson());
      final idx = seen.putIfAbsent(key, () {
        patterns.add(pat);
        return patterns.length - 1;
      });
      order.add(idx);
    }
    return Song(
      name: title,
      author: 'Professor Polyangle',
      machine: machine,
      region: Region.timer,
      timerHz: timerHz,
      speed: speed,
      tempo: Song.baseTempo,
      swing: swing,
      rows: patternRows,
      highlight: 4,
      highlightBar: 16,
      patterns: patterns,
      order: order,
      loopTo: loopToRow ~/ patternRows,
      instruments: instruments,
      fx: fx,
      master: master,
    );
  }
}

/// Song-wide arrangement helpers.
int barRow(int bar) => bar * rowsPerBar;

double clampD(double v, double lo, double hi) => math.min(hi, math.max(lo, v));
