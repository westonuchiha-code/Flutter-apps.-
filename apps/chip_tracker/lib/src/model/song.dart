// The song: patterns of cells (note / instrument / volume / effect), an order
// list, instruments with envelopes, and the master effect chain. Pure Dart:
// sent to the audio isolate and rendered offline.
import 'dart:convert';
import 'dart:typed_data';

import 'package:fx_kit/fx_kit.dart';

/// Special note values.
const noteNone = -1;

/// "===": release (envelopes go past their release point).
const noteOff = -2;

/// "---": cut (silence at once).
const noteCut = -3;

/// Lowest and highest notes (MIDI numbers: 12 = C-0, 60 = C-4, 119 = B-8).
const minNote = 12;
const maxNote = 119;

/// Effect letters, in the order they are listed in the help.
const effectLetters = '01234ABDFVSG';

const effectHelp = <String, String>{
  '0': '0xy  Arpeggio: note, +x, +y semitones, one per frame',
  '1': '1xx  Slide up xx/16 semitone per frame (100 stops)',
  '2': '2xx  Slide down xx/16 semitone per frame (200 stops)',
  '3': '3xx  Portamento to the note at speed xx (300 stops)',
  '4': '4xy  Vibrato: speed x, depth y (400 stops)',
  'A': 'Axy  Volume slide: up x/8, down y/8 a frame (A00 stops)',
  'B': 'Bxx  Jump to order xx after this row',
  'D': 'Dxx  Break: next order, starting at row xx',
  'F': 'Fxx  Speed (frames per row) below 20, tempo from 20 up',
  'V': 'Vxx  Duty cycle / wave / timbre xx',
  'S': 'Sxx  Cut the note after xx frames',
  'G': 'Gxx  Delay the row by xx frames',
};

const _names = [
  'C-',
  'C#',
  'D-',
  'D#',
  'E-',
  'F-',
  'F#',
  'G-',
  'G#',
  'A-',
  'A#',
  'B-',
];

String noteName(int n) => switch (n) {
  noteNone => '...',
  noteOff => '===',
  noteCut => '---',
  _ => '${_names[n % 12]}${n ~/ 12 - 1}',
};

int? parseNote(String s) {
  if (s == '...') return noteNone;
  if (s == '===') return noteOff;
  if (s == '---') return noteCut;
  if (s.length != 3) return null;
  final i = _names.indexOf(s.substring(0, 2));
  final o = int.tryParse(s.substring(2));
  if (i < 0 || o == null) return null;
  return ((o + 1) * 12 + i).clamp(minNote, maxNote);
}

String hex(int v, int digits) =>
    v.toRadixString(16).toUpperCase().padLeft(digits, '0');

/// One step of one channel. Immutable (shared between undo states).
class Cell {
  const Cell({
    this.note = noteNone,
    this.inst = -1,
    this.vol = -1,
    this.fx = '',
    this.param = 0,
  });

  static const empty = Cell();

  final int note;

  /// Instrument index (0–255) or -1.
  final int inst;

  /// Volume 0–15 or -1.
  final int vol;

  /// Effect letter (one of [effectLetters]) or ''.
  final String fx;
  final int param;

  bool get isEmpty => note == noteNone && inst < 0 && vol < 0 && fx.isEmpty;

  Cell copyWith({int? note, int? inst, int? vol, String? fx, int? param}) =>
      Cell(
        note: note ?? this.note,
        inst: inst ?? this.inst,
        vol: vol ?? this.vol,
        fx: fx ?? this.fx,
        param: param ?? this.param,
      );

  String get noteText => noteName(note);
  String get instText => inst < 0 ? '..' : hex(inst, 2);
  String get volText => vol < 0 ? '.' : hex(vol, 1);
  String get fxText => fx.isEmpty ? '...' : '$fx${hex(param, 2)}';

  /// "C-4 01 F 037", the format used in files and the clipboard.
  @override
  String toString() => '$noteText $instText $volText $fxText';

  static Cell parse(String s) {
    final p = s.trim().split(RegExp(r'\s+'));
    if (p.isEmpty) return empty;
    final note = parseNote(p[0]) ?? noteNone;
    final inst = p.length > 1 ? int.tryParse(p[1], radix: 16) ?? -1 : -1;
    final vol = p.length > 2 ? int.tryParse(p[2], radix: 16) ?? -1 : -1;
    var fx = '';
    var param = 0;
    if (p.length > 3 && p[3].length == 3 && p[3] != '...') {
      final l = p[3][0].toUpperCase();
      if (effectLetters.contains(l)) {
        fx = l;
        param = int.tryParse(p[3].substring(1), radix: 16) ?? 0;
      }
    }
    return Cell(
      note: note,
      inst: inst.clamp(-1, 255),
      vol: vol.clamp(-1, 15),
      fx: fx,
      param: param.clamp(0, 255),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Cell &&
      other.note == note &&
      other.inst == inst &&
      other.vol == vol &&
      other.fx == fx &&
      other.param == param;

  @override
  int get hashCode => Object.hash(note, inst, vol, fx, param);
}

/// Rows × channels of cells.
class Pattern {
  Pattern(int channels, int length)
    : cells = [
        for (var c = 0; c < channels; c++)
          List<Cell>.filled(length, Cell.empty, growable: true),
      ];

  Pattern._(this.cells);

  /// `cells[channel][row]`.
  final List<List<Cell>> cells;

  int get length => cells.isEmpty ? 0 : cells.first.length;
  int get channels => cells.length;

  Cell at(int ch, int row) =>
      ch < cells.length && row < cells[ch].length ? cells[ch][row] : Cell.empty;

  Pattern clone() => Pattern._([for (final c in cells) List.of(c)]);

  /// Changes the number of rows (new rows are empty).
  void resize(int rows) {
    for (var c = 0; c < cells.length; c++) {
      final old = cells[c];
      cells[c] = [
        for (var r = 0; r < rows; r++) r < old.length ? old[r] : Cell.empty,
      ];
    }
  }

  /// Changes the number of channels (keeps what fits).
  void setChannels(int n) {
    final rows = length;
    while (cells.length > n) {
      cells.removeLast();
    }
    while (cells.length < n) {
      cells.add(List<Cell>.filled(rows, Cell.empty, growable: true));
    }
  }

  Map<String, Object?> toJson() => {
    'rows': length,
    'cells': [
      for (var c = 0; c < cells.length; c++)
        for (var r = 0; r < cells[c].length; r++)
          if (!cells[c][r].isEmpty) [c, r, cells[c][r].toString()],
    ],
  };

  static Pattern fromJson(Object? j, int channels) {
    final m = j is Map ? j : const {};
    final rows = ((m['rows'] as num?)?.toInt() ?? 64).clamp(1, 256);
    final p = Pattern(channels, rows);
    for (final e in (m['cells'] as List?) ?? const []) {
      if (e is! List || e.length < 3) continue;
      final c = (e[0] as num).toInt(), r = (e[1] as num).toInt();
      if (c < 0 || c >= channels || r < 0 || r >= rows) continue;
      p.cells[c][r] = Cell.parse(e[2].toString());
    }
    return p;
  }
}

/// A sequence of values stepped once per frame, with an optional loop and
/// release point (like FamiTracker's sequences).
class Envelope {
  Envelope([List<int>? values, this.loop = -1, this.release = -1])
    : values = values ?? [];

  final List<int> values;

  /// Index the sequence loops back to at its end (or at [release] while the
  /// note is held, when the loop is before it); -1 = no loop.
  int loop;

  /// Index the sequence waits at (or loops up to) until the note is
  /// released; -1 = none.
  int release;

  bool get isEmpty => values.isEmpty;

  Envelope clone() => Envelope(List.of(values), loop, release);

  Map<String, Object?> toJson() => {
    'v': values,
    if (loop >= 0) 'loop': loop,
    if (release >= 0) 'rel': release,
  };

  static Envelope fromJson(Object? j) {
    if (j is! Map) return Envelope();
    final v = [
      for (final x in (j['v'] as List?) ?? const [])
        if (x is num) x.toInt(),
    ];
    int idx(String k) {
      final i = (j[k] as num?)?.toInt() ?? -1;
      return i < v.length ? i : -1;
    }

    return Envelope(v, idx('loop'), idx('rel'));
  }

  /// Text form: "15 12 | 10 8 / 4 0" (| = loop, / = release).
  String toText() {
    final b = StringBuffer();
    for (var i = 0; i < values.length; i++) {
      if (i == loop) b.write('| ');
      b.write(values[i]);
      if (i == release) b.write(' /');
      if (i < values.length - 1) b.write(' ');
    }
    return b.toString();
  }

  static Envelope parse(String text, {int min = -128, int max = 127}) {
    final v = <int>[];
    var loop = -1, release = -1;
    for (final t
        in text
            .replaceAll('|', ' | ')
            .replaceAll('/', ' / ')
            .split(RegExp(r'[\s,]+'))) {
      if (t.isEmpty) continue;
      if (t == '|') {
        loop = v.length;
      } else if (t == '/') {
        release = v.length - 1;
      } else {
        final n = int.tryParse(t);
        if (n != null) v.add(n.clamp(min, max));
      }
    }
    if (loop >= v.length) loop = -1;
    if (release >= v.length) release = -1;
    return Envelope(v, loop, release);
  }
}

/// Where an envelope is and what it gives each frame.
class EnvelopeState {
  Envelope env = Envelope();
  int pos = 0;
  bool released = false;

  void start(Envelope e) {
    env = e;
    pos = 0;
    released = false;
  }

  void release() {
    if (released) return;
    released = true;
    if (env.release >= 0 && env.release + 1 < env.values.length) {
      pos = env.release + 1;
    }
  }

  /// The value for this frame (or [fallback] for an empty envelope); then
  /// moves on.
  int next(int fallback) {
    final v = env.values;
    if (v.isEmpty) return fallback;
    final value = v[pos.clamp(0, v.length - 1)];
    final rel = env.release, loop = env.loop;
    if (!released && rel >= 0 && pos >= rel) {
      // Held: loop back inside the sustain part, or wait at the release.
      if (loop >= 0 && loop <= rel) pos = loop;
    } else if (pos + 1 < v.length) {
      pos++;
    } else if (loop >= 0 && (rel < 0 || loop > rel)) {
      pos = loop;
    }
    return value;
  }
}

/// A drawn single-cycle wave from the Asset Locker (Waveform Painter).
class CustomWave {
  const CustomWave(this.name, this.points);
  final String name;

  /// One cycle, any length, -1..1.
  final List<double> points;

  Map<String, Object?> toJson() => {
    'name': name,
    'points': [for (final p in points) double.parse(p.toStringAsFixed(4))],
  };

  static CustomWave? fromJson(Object? j) {
    if (j is! Map) return null;
    final pts = [
      for (final v in (j['points'] as List?) ?? const [])
        if (v is num) v.toDouble(),
    ];
    if (pts.isEmpty) return null;
    return CustomWave(j['name'] as String? ?? 'Wave', pts);
  }
}

/// A sample (from a Locker WAV) for sample-playing chips: 8-bit, mono.
class SampleData {
  SampleData(
    this.name,
    this.pcm,
    this.rate, {
    this.root = 60,
    this.loop = -1,
    this.adsr1 = defaultAdsr1,
    this.adsr2 = defaultAdsr2,
    this.echo = false,
  });

  /// The S-DSP's envelope registers for a sample nobody set them for: fast
  /// attack, a short decay to 7/8 and no sustain fade.
  static const defaultAdsr1 = 0xAE, defaultAdsr2 = 0xC0;

  final String name;
  final Int8List pcm;
  final int rate;

  /// Note that plays the sample at its own rate.
  final int root;

  /// Loop start in samples (-1 = one shot).
  final int loop;

  /// S-DSP only: the voice's ADSR registers (ADSR1: enable bit, decay rate
  /// 0-7 in bits 4-6, attack rate 0-15; ADSR2: sustain level 0-7 in bits
  /// 5-7, sustain rate 0-31) and whether the voice feeds the echo (EON).
  final int adsr1, adsr2;
  final bool echo;

  int get attackRate => adsr1 & 0x0F;
  int get decayRate => (adsr1 >> 4) & 7;
  int get sustainLevel => adsr2 >> 5;
  int get sustainRate => adsr2 & 0x1F;

  SampleData copyWith({
    int? root,
    int? loop,
    int? attackRate,
    int? decayRate,
    int? sustainLevel,
    int? sustainRate,
    bool? echo,
  }) => SampleData(
    name,
    pcm,
    rate,
    root: root ?? this.root,
    loop: loop ?? this.loop,
    adsr1:
        0x80 |
        ((decayRate ?? this.decayRate).clamp(0, 7) << 4) |
        (attackRate ?? this.attackRate).clamp(0, 15),
    adsr2:
        ((sustainLevel ?? this.sustainLevel).clamp(0, 7) << 5) |
        (sustainRate ?? this.sustainRate).clamp(0, 31),
    echo: echo ?? this.echo,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'rate': rate,
    'root': root,
    'loop': loop,
    if (adsr1 != defaultAdsr1 || adsr2 != defaultAdsr2) 'adsr': [adsr1, adsr2],
    if (echo) 'echo': true,
    'pcm': base64Encode(pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.length)),
  };

  static SampleData? fromJson(Object? j) {
    if (j is! Map || j['pcm'] is! String) return null;
    final bytes = base64Decode(j['pcm'] as String);
    final adsr = j['adsr'];
    int reg(int i, int d) => adsr is List && adsr.length > i && adsr[i] is num
        ? (adsr[i] as num).toInt() & 0xFF
        : d;
    return SampleData(
      j['name'] as String? ?? 'Sample',
      Int8List.fromList(bytes.map((b) => b > 127 ? b - 256 : b).toList()),
      (j['rate'] as num?)?.toInt() ?? 16000,
      root: (j['root'] as num?)?.toInt() ?? 60,
      loop: (j['loop'] as num?)?.toInt() ?? -1,
      adsr1: reg(0, defaultAdsr1) | 0x80,
      adsr2: reg(1, defaultAdsr2),
      echo: j['echo'] == true,
    );
  }
}

class Instrument {
  Instrument({
    this.name = 'Instrument',
    this.patch = '',
    Envelope? volume,
    Envelope? arp,
    Envelope? pitch,
    Envelope? duty,
    this.wave,
    this.sample,
  }) : volume = volume ?? Envelope(),
       arp = arp ?? Envelope(),
       pitch = pitch ?? Envelope(),
       duty = duty ?? Envelope();

  static const kind = 'chip_instrument';

  String name;

  /// Catalog patch id (chip_synth's [PatchInfo.id]).
  String patch;

  /// Volume 0–15 per frame (empty = 15).
  Envelope volume;

  /// Semitones added per frame.
  Envelope arp;

  /// 1/16 semitones added per frame.
  Envelope pitch;

  /// Duty cycle / wave / timbre per frame (empty = 0 or the Vxx value).
  Envelope duty;

  CustomWave? wave;
  SampleData? sample;

  Instrument clone() => Instrument(
    name: name,
    patch: patch,
    volume: volume.clone(),
    arp: arp.clone(),
    pitch: pitch.clone(),
    duty: duty.clone(),
    wave: wave,
    sample: sample,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'patch': patch,
    'volume': volume.toJson(),
    'arp': arp.toJson(),
    'pitch': pitch.toJson(),
    'duty': duty.toJson(),
    if (wave != null) 'wave': wave!.toJson(),
    if (sample != null) 'sample': sample!.toJson(),
  };

  static Instrument fromJson(Object? j) {
    final m = j is Map ? j : const {};
    return Instrument(
      name: m['name'] as String? ?? 'Instrument',
      patch: m['patch'] as String? ?? '',
      volume: Envelope.fromJson(m['volume']),
      arp: Envelope.fromJson(m['arp']),
      pitch: Envelope.fromJson(m['pitch']),
      duty: Envelope.fromJson(m['duty']),
      wave: CustomWave.fromJson(m['wave']),
      sample: SampleData.fromJson(m['sample']),
    );
  }

  /// A file of its own (kind `chip_instrument`), with the machine it was
  /// made on.
  Map<String, Object?> toFile(String machine) => {
    'kind': kind,
    'version': 1,
    'machine': machine,
    ...toJson(),
  };
}

/// Video timing the sound driver runs at.
enum Region {
  native('Machine'),
  ntsc('NTSC 60 Hz'),
  pal('PAL 50 Hz'),

  /// A timer interrupt at [Song.timerHz] instead of the video frame (as
  /// SNES, AdLib, Amiga CIA, Genesis and PC Engine drivers could run), so
  /// songs for different machines can share one exact tempo.
  timer('Timer');

  const Region(this.label);
  final String label;

  static Region byName(Object? n) =>
      values.firstWhere((r) => r.name == n, orElse: () => native);
}

class Song {
  Song({
    this.name = 'Untitled',
    this.author = '',
    required this.machine,
    this.region = Region.native,
    this.timerHz = 60,
    this.speed = 6,
    this.tempo = 150,
    this.swing = 50,
    this.rows = 64,
    this.highlight = 4,
    this.highlightBar = 16,
    required this.patterns,
    required this.order,
    this.loopTo = 0,
    required this.instruments,
    List<EffectSpec>? fx,
    this.master = 1.0,
  }) : fx = fx ?? [];

  static const kind = 'chip_song';

  /// Tempo at which a row lasts exactly [speed] frames.
  static const baseTempo = 150;

  String name;
  String author;

  /// chip_synth catalog id (e.g. 'gb').
  String machine;
  Region region;

  /// Driver rate with [Region.timer] (Hz).
  double timerHz;

  static const minTimerHz = 10.0, maxTimerHz = 300.0;

  /// Frames per row at the start.
  int speed;

  /// 150 = rows last exactly [speed] frames; higher plays faster.
  int tempo;

  /// Swing in percent (50 = straight, up to [maxSwing]): each pair of
  /// rows keeps its length, the even row taking [swing] % of it and the odd
  /// row the rest (an MPC / SP-1200 style 16th-note swing at 4 rows a beat).
  int swing;

  static const minSwing = 50, maxSwing = 75;

  /// Rows of new patterns.
  int rows;
  int highlight, highlightBar;
  List<Pattern> patterns;
  List<int> order;

  /// Order position the song loops back to.
  int loopTo;
  List<Instrument> instruments;
  List<EffectSpec> fx;

  /// Output level, 0–4 (1 = the machine's own level).
  double master;

  Pattern patternAt(int orderPos) =>
      patterns[order[orderPos.clamp(0, order.length - 1)]];

  Song clone() => Song(
    name: name,
    author: author,
    machine: machine,
    region: region,
    timerHz: timerHz,
    speed: speed,
    tempo: tempo,
    swing: swing,
    rows: rows,
    highlight: highlight,
    highlightBar: highlightBar,
    patterns: [for (final p in patterns) p.clone()],
    order: List.of(order),
    loopTo: loopTo,
    instruments: [for (final i in instruments) i.clone()],
    fx: List.of(fx),
    master: master,
  );

  Map<String, Object?> toJson() => {
    'kind': kind,
    'version': 1,
    'name': name,
    'author': author,
    'machine': machine,
    'region': region.name,
    if (region == Region.timer) 'timerHz': timerHz,
    'speed': speed,
    'tempo': tempo,
    if (swing != minSwing) 'swing': swing,
    'rows': rows,
    'highlight': [highlight, highlightBar],
    'order': order,
    'loopTo': loopTo,
    'master': master,
    'instruments': [for (final i in instruments) i.toJson()],
    'patterns': [for (final p in patterns) p.toJson()],
    'fx': [for (final f in fx) f.toJson()],
  };

  /// Reads a song; [channelsFor] gives the channel count of a machine id.
  static Song fromJson(Object? j, int Function(String machine) channelsFor) {
    if (j is! Map || j['kind'] != kind) {
      throw const FormatException('This is not a Chip Tracker song.');
    }
    final machine = j['machine'] as String? ?? 'gb';
    final channels = channelsFor(machine);
    final patterns = [
      for (final p in (j['patterns'] as List?) ?? const [])
        Pattern.fromJson(p, channels),
    ];
    if (patterns.isEmpty) patterns.add(Pattern(channels, 64));
    final order = [
      for (final o in (j['order'] as List?) ?? const [])
        if (o is num) o.toInt().clamp(0, patterns.length - 1),
    ];
    if (order.isEmpty) order.add(0);
    final hl = j['highlight'];
    int i(String k, int d, int lo, int hi) =>
        ((j[k] as num?)?.toInt() ?? d).clamp(lo, hi);
    return Song(
      name: j['name'] as String? ?? 'Untitled',
      author: j['author'] as String? ?? '',
      machine: machine,
      region: Region.byName(j['region']),
      timerHz: ((j['timerHz'] as num?)?.toDouble() ?? 60.0).clamp(
        minTimerHz,
        maxTimerHz,
      ),
      speed: i('speed', 6, 1, 31),
      tempo: i('tempo', 150, 32, 255),
      swing: i('swing', minSwing, minSwing, maxSwing),
      rows: i('rows', 64, 1, 256),
      highlight: hl is List && hl.isNotEmpty ? (hl[0] as num).toInt() : 4,
      highlightBar: hl is List && hl.length > 1 ? (hl[1] as num).toInt() : 16,
      patterns: patterns,
      order: order,
      loopTo: i('loopTo', 0, 0, order.length - 1),
      instruments: [
        for (final x in (j['instruments'] as List?) ?? const [])
          Instrument.fromJson(x),
      ],
      fx: [
        for (final f in (j['fx'] as List?) ?? const []) ?EffectSpec.fromJson(f),
      ],
      master: ((j['master'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 4.0),
    );
  }
}
