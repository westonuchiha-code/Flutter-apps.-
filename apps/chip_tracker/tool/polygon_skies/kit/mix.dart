// The "studio" for Polygon Skies: every chip part is recorded channel
// group by channel group (stems, the chips' own output through Chip
// Tracker's driver and chip.machine()), then mixed like a multitrack:
// gain staging, fx_kit EQ / chorus per stem, constant-power panning,
// reverb and echo sends, and a master bus (EQ, glue compressor, a fast
// compressor as the limiter) set for about -14 LUFS with peaks under
// -1 dBFS. Also the listening tests by analysis: loudness, peaks, RMS,
// spectrum balance and stereo width per section, and isolated jumps
// (clicks) in each stem.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_tracker/src/engine/tracker_engine.dart';
import 'package:chip_tracker/src/model/song.dart';
import 'package:fx_kit/fx_kit.dart';

const sr = 44100;

/// One channel group of a part, and how it sits in the mix.
class Stem {
  const Stem(
    this.name,
    this.part,
    this.channels, {
    this.pan = 0,
    this.level = -14,
    this.eq = (0, 0, 0),
    this.reverb = 0.15,
    this.echo = 0,
    this.chorus = false,
    this.width = 0,
    this.highPass = 0,
    this.lowPass = const [],
  });

  final String name;

  /// Part (song) name and the channels heard in this stem.
  final String part;
  final Set<int> channels;

  /// -1 left .. 1 right.
  final double pan;

  /// Loudness while it plays (RMS of its active half-seconds), dBFS.
  final double level;

  /// Low shelf (150 Hz), mid (1 kHz) and high shelf (5 kHz) in dB.
  final (double, double, double) eq;

  /// Send levels (linear) to the reverb and the dotted-eighth echo.
  final double reverb, echo;

  /// Stereo chorus on the stem (pads).
  final bool chorus;

  /// 0 = mono source; 1 = keep the chorus width.
  final double width;

  /// High-pass (Hz) to keep rumble out of the low end; 0 = none.
  final double highPass;

  /// An automated low-pass: (seconds, cutoff Hz) points, the cutoff glided
  /// between them on a log scale (a sampler's filter knob). Empty = none.
  final List<(double, double)> lowPass;
}

/// The shared effects and the master bus.
class MixSettings {
  const MixSettings({
    this.reverbSize = 0.82,
    this.reverbDamp = 0.45,
    this.echoMs = 300,
    this.echoFeedback = 0.33,
    this.echoDamp = 0.55,
    this.masterEq = (1, -1, 0.5),
    this.masterMidHz = 450,
    this.tapeDrive = 0,
    this.tapeTone = 12000,
  });

  final double reverbSize, reverbDamp;
  final double echoMs, echoFeedback, echoDamp;

  /// Master low shelf / mid ([masterMidHz]) / high shelf in dB.
  final (double, double, double) masterEq;
  final double masterMidHz;

  /// Tape saturation on the master before the glue compressor (dB of
  /// drive; 0 = none) and its top-end roll-off.
  final double tapeDrive, tapeTone;
}

/// The cutoff at [t] seconds along [points].
double cutoffAt(List<(double, double)> points, double t) {
  if (t <= points.first.$1) return points.first.$2;
  for (var i = 0; i + 1 < points.length; i++) {
    final (t0, f0) = points[i];
    final (t1, f1) = points[i + 1];
    if (t < t1) {
      final u = (t - t0) / (t1 - t0);
      return math.exp(math.log(f0) + (math.log(f1) - math.log(f0)) * u);
    }
  }
  return points.last.$2;
}

void _sweep(List<(double, double)> points, Float32List st) {
  var spec = EffectSpec(
    EffectKind.filter,
    values: {'mode': 0, 'cutoff': cutoffAt(points, 0), 'resonance': 0.1},
  );
  final fx = Effect.create(spec, sr.toDouble());
  const chunk = 256;
  final frames = st.length ~/ 2;
  for (var f = 0; f < frames; f += chunk) {
    final n = math.min(chunk, frames - f);
    final hz = cutoffAt(points, f / sr);
    if (hz >= 19000) continue; // wide open: leave it alone
    spec = spec.withValue('cutoff', hz);
    fx.set(spec);
    fx.process(Float32List.sublistView(st, f * 2, (f + n) * 2), n);
  }
}

/// Song length in samples (rows x speed frames at the timer rate).
int songSamples(Song s) {
  var rows = 0;
  for (final o in s.order) {
    rows += s.patterns[o].length;
  }
  return (rows * s.speed / s.timerHz * sr).round();
}

/// Records [channels] of [song] (others muted) for its whole length plus
/// [tail] seconds, sample-exact (it stops where the song loops).
Float32List record(Song song, Set<int> channels, {double tail = 4}) {
  final e = TrackerEngine(sr.toDouble())..setSong(song);
  for (var c = 0; c < e.channelCount; c++) {
    if (!channels.contains(c)) e.muted.add(c);
  }
  e.play();
  final n = songSamples(song);
  final t = (tail * sr).round();
  final out = Float32List((n + t) * 2);
  const chunk = 4096;
  for (var i = 0; i < n; i += chunk) {
    e.render(out, math.min(chunk, n - i), offset: i);
  }
  e.stop();
  for (var i = n; i < n + t; i += chunk) {
    e.render(out, math.min(chunk, n + t - i), offset: i);
  }
  if (e.clipped > 0) {
    throw StateError('${song.name} channels $channels clipped ${e.clipped}');
  }
  return out;
}

/// Stems cached by the song + channels they were recorded from.
File cacheFile(Song song, Set<int> channels, Directory cache) {
  final key = _hash(
    '${jsonEncode(song.toJson())}|${(channels.toList()..sort()).join(',')}',
  );
  return File('${cache.path}/$key.f32');
}

Float32List recordCached(Song song, Set<int> channels, Directory cache) {
  final f = cacheFile(song, channels, cache);
  if (f.existsSync()) {
    return Float32List.sublistView(f.readAsBytesSync());
  }
  final x = record(song, channels);
  cache.createSync(recursive: true);
  f.writeAsBytesSync(x.buffer.asUint8List(x.offsetInBytes, x.lengthInBytes));
  return x;
}

String _hash(String s) {
  // FNV-1a, 64-bit (two 32-bit halves), enough for a cache name.
  var h1 = 0x811c9dc5, h2 = 0x01000193;
  for (final c in utf8.encode(s)) {
    h1 = ((h1 ^ c) * 0x01000193) & 0xffffffff;
    h2 = ((h2 ^ c) * 0x811c9dc5 + 7) & 0xffffffff;
  }
  return h1.toRadixString(16).padLeft(8, '0') +
      h2.toRadixString(16).padLeft(8, '0');
}

/// Mono of a chip stem: L+R where one side is silent (Paula's hard
/// panning), else their mean.
Float32List toMono(Float32List st) {
  final n = st.length ~/ 2;
  var el = 0.0, er = 0.0;
  for (var i = 0; i < n; i++) {
    el += st[i * 2] * st[i * 2];
    er += st[i * 2 + 1] * st[i * 2 + 1];
  }
  final oneSided = math.min(el, er) < math.max(el, er) * 0.01;
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    final s = st[i * 2] + st[i * 2 + 1];
    out[i] = oneSided ? s : s / 2;
  }
  return out;
}

double db(double x) => 20 * math.log(math.max(x, 1e-12)) / math.ln10;
double fromDb(double d) => math.pow(10, d / 20).toDouble();

/// RMS (dB) over the half-seconds where the signal plays (above -60 dB).
double activeRms(Float32List mono) {
  const w = sr ~/ 2;
  var sum = 0.0, count = 0;
  for (var s = 0; s + w <= mono.length; s += w) {
    var e = 0.0;
    for (var i = s; i < s + w; i++) {
      e += mono[i] * mono[i];
    }
    e /= w;
    if (e > 1e-6) {
      sum += e;
      count++;
    }
  }
  return count == 0 ? -120 : 10 * math.log(sum / count) / math.ln10;
}

void _run(EffectKind kind, Map<String, double> values, Float32List st) {
  final fx = Effect.create(EffectSpec(kind, values: values), sr.toDouble());
  const chunk = 4096;
  final frames = st.length ~/ 2;
  for (var f = 0; f < frames; f += chunk) {
    final n = math.min(chunk, frames - f);
    fx.process(Float32List.sublistView(st, f * 2, (f + n) * 2), n);
  }
}

/// Isolated jumps in a stem: a sample step much bigger than any within
/// 25 ms either side (a waveform's own edges repeat; a click doesn't).
List<double> clicks(Float32List mono, {double min = 0.02}) {
  final n = mono.length;
  final d = Float32List(n);
  for (var i = 1; i < n; i++) {
    d[i] = (mono[i] - mono[i - 1]).abs();
  }
  const w = sr * 25 ~/ 1000, gap = sr ~/ 1000;
  final out = <double>[];
  var last = -sr;
  for (var i = w; i < n - w; i++) {
    if (d[i] < min) continue;
    var before = 0.0, after = 0.0;
    for (var k = i - w; k < i - gap; k++) {
      before = math.max(before, d[k]);
    }
    for (var k = i + gap; k < i + w; k++) {
      after = math.max(after, d[k]);
    }
    if (d[i] > 3 * before && d[i] > 3 * after && i - last > gap * 10) {
      out.add(i / sr);
      last = i;
    }
  }
  return out;
}

class MixResult {
  MixResult(this.out, this.report);
  final Float32List out;
  final String report;
}

/// Mixes recorded stems (stereo chip output each) into the master.
MixResult mix(
  List<(Stem, Float32List)> stems, {
  required double targetLufs,
  required double ceilingDb,
  MixSettings settings = const MixSettings(),
}) {
  final report = StringBuffer();
  final n = stems.map((s) => s.$2.length ~/ 2).reduce(math.max);
  final bus = Float32List(n * 2);
  final verbSend = Float32List(n * 2);
  final echoSend = Float32List(n * 2);
  report.writeln('Stems (active RMS raw -> target, gain, clicks):');
  for (final (stem, st) in stems) {
    final mono = toMono(st);
    final raw = activeRms(mono);
    final gain = fromDb(stem.level - raw);
    // Clicks are judged at mix level (a jump of 2 % of full scale there).
    final jumps = clicks(
      Float32List.fromList([for (final v in mono) v * gain]),
    );
    // Mono -> stereo with EQ (and chorus).
    final x = Float32List(n * 2);
    for (var i = 0; i < mono.length; i++) {
      x[i * 2] = x[i * 2 + 1] = mono[i] * gain;
    }
    if (stem.highPass > 0) {
      _run(EffectKind.filter, {
        'mode': 1,
        'cutoff': stem.highPass,
        'resonance': 0,
      }, x);
    }
    if (stem.lowPass.isNotEmpty) _sweep(stem.lowPass, x);
    final (lo, mid, hi) = stem.eq;
    if (lo != 0 || mid != 0 || hi != 0) {
      _run(EffectKind.eq, {'low': lo, 'mid': mid, 'high': hi}, x);
    }
    if (stem.chorus) {
      _run(EffectKind.chorus, {'rate': 0.35, 'depth': 4, 'mix': 0.6}, x);
    }
    // Constant-power pan (a stereo stem is balanced and narrowed).
    final th = (stem.pan.clamp(-1.0, 1.0) + 1) * math.pi / 4;
    final gl = math.cos(th) * math.sqrt2, gr = math.sin(th) * math.sqrt2;
    for (var i = 0; i < n; i++) {
      final l = x[i * 2], r = x[i * 2 + 1];
      final m = (l + r) / 2, s = (l - r) / 2 * stem.width;
      final ol = (m + s) * gl, or = (m - s) * gr;
      bus[i * 2] += ol;
      bus[i * 2 + 1] += or;
      verbSend[i * 2] += ol * stem.reverb;
      verbSend[i * 2 + 1] += or * stem.reverb;
      echoSend[i * 2] += ol * stem.echo;
      echoSend[i * 2 + 1] += or * stem.echo;
    }
    report.writeln(
      '  ${stem.name.padRight(10)} ${raw.toStringAsFixed(1).padLeft(6)} -> '
      '${stem.level.toStringAsFixed(1).padLeft(6)} dB  '
      'gain ${db(gain).toStringAsFixed(1).padLeft(5)} dB  '
      'clicks ${jumps.length}'
      '${jumps.isEmpty ? '' : ' (${jumps.take(4).map((t) => t.toStringAsFixed(2)).join(', ')} s)'}',
    );
  }
  // Reverb return, its low end trimmed (no mud).
  final dry = Float32List.fromList(verbSend);
  _run(EffectKind.reverb, {
    'size': settings.reverbSize,
    'damp': settings.reverbDamp,
    'mix': 1,
  }, verbSend);
  for (var i = 0; i < verbSend.length; i++) {
    verbSend[i] -= dry[i] * 0.5; // the effect's dry share at mix 1
  }
  _run(EffectKind.eq, {'low': -9, 'mid': -1, 'high': 1}, verbSend);
  // Echo return: ping-pong, darkened.
  final echoDry = Float32List.fromList(echoSend);
  _run(EffectKind.echo, {
    'time': settings.echoMs,
    'feedback': settings.echoFeedback,
    'damp': settings.echoDamp,
    'pingpong': 1,
    'mix': 1,
  }, echoSend);
  for (var i = 0; i < echoSend.length; i++) {
    echoSend[i] -= echoDry[i];
  }
  for (var i = 0; i < bus.length; i++) {
    bus[i] += verbSend[i] * 0.9 + echoSend[i] * 0.8;
  }

  // Master: tone, tape, glue, then the limiter, driven to the loudness
  // target.
  final (mlo, mmid, mhi) = settings.masterEq;
  _run(EffectKind.eq, {
    'low': mlo,
    'mid': mmid,
    'midFreq': settings.masterMidHz,
    'high': mhi,
  }, bus);
  if (settings.tapeDrive > 0) {
    // Driven into the tape at the bus's own level: scale up to where the
    // curve bends, saturate, and back down (unity for quiet signals).
    var pk = 1e-9;
    for (final v in bus) {
      pk = math.max(pk, v.abs());
    }
    final into = 0.7 / pk;
    for (var i = 0; i < bus.length; i++) {
      bus[i] *= into;
    }
    _run(EffectKind.drive, {
      'drive': settings.tapeDrive,
      'tone': settings.tapeTone,
      'level': -settings.tapeDrive,
      'mix': 1,
    }, bus);
    for (var i = 0; i < bus.length; i++) {
      bus[i] /= into;
    }
  }
  _run(EffectKind.compressor, {
    'threshold': -16,
    'ratio': 2,
    'attack': 20,
    'release': 220,
    'makeup': 0,
  }, bus);
  Float32List master(double drive) {
    final y = Float32List.fromList(bus);
    final g = fromDb(drive);
    for (var i = 0; i < y.length; i++) {
      y[i] *= g;
    }
    _run(EffectKind.compressor, {
      'threshold': ceilingDb - 1.5,
      'ratio': 20,
      'attack': 0.1,
      'release': 90,
      'makeup': 0,
    }, y);
    var peak = 0.0;
    for (final v in y) {
      peak = math.max(peak, v.abs());
    }
    final norm = fromDb(ceilingDb) / peak;
    for (var i = 0; i < y.length; i++) {
      y[i] *= norm;
    }
    return y;
  }

  // Find the drive whose result is closest to the target loudness.
  var lo = -12.0, hi = 18.0;
  var out = master(0);
  var lufs = integratedLufs(out);
  for (var it = 0; it < 8; it++) {
    final mid = (lo + hi) / 2;
    out = master(mid);
    lufs = integratedLufs(out);
    if (lufs < targetLufs) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  report.writeln(
    'Master: drive ${((lo + hi) / 2).toStringAsFixed(1)} dB into the limiter, '
    '${lufs.toStringAsFixed(1)} LUFS integrated',
  );
  return MixResult(out, report.toString());
}

// --- Loudness (ITU-R BS.1770 / EBU R128) -----------------------------------

class _Bq {
  _Bq(this.b0, this.b1, this.b2, this.a1, this.a2);
  final double b0, b1, b2, a1, a2;
  double x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  double run(double x) {
    final y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    return y;
  }
}

/// The K-weighting pre-filter and RLB high-pass for [rate].
List<_Bq> _kWeighting(double rate) {
  // Shelf: f0 1681.97 Hz, G 3.99984 dB, Q 0.70717 (as in BS.1770's
  // 48 kHz coefficients, re-derived for this rate).
  const f0 = 1681.974450955533, g = 3.999843853973347, q = 0.7071752369554196;
  final k = math.tan(math.pi * f0 / rate);
  final vh = math.pow(10, g / 20).toDouble(),
      vb = math.pow(vh, 0.4996667741545416).toDouble();
  final a0 = 1 + k / q + k * k;
  final shelf = _Bq(
    (vh + vb * k / q + k * k) / a0,
    2 * (k * k - vh) / a0,
    (vh - vb * k / q + k * k) / a0,
    2 * (k * k - 1) / a0,
    (1 - k / q + k * k) / a0,
  );
  const f1 = 38.13547087602444, q1 = 0.5003270373238773;
  final k1 = math.tan(math.pi * f1 / rate);
  final a01 = 1 + k1 / q1 + k1 * k1;
  final hp = _Bq(
    1,
    -2,
    1,
    2 * (k1 * k1 - 1) / a01,
    (1 - k1 / q1 + k1 * k1) / a01,
  );
  return [shelf, hp];
}

/// Mean-square K-weighted power of each 400 ms block (75 % overlap).
List<double> _blocks(Float32List st, {int from = 0, int? to}) {
  final end = to ?? st.length ~/ 2;
  final fl = _kWeighting(sr.toDouble()), fr = _kWeighting(sr.toDouble());
  final z = Float64List(end - from);
  for (var i = from; i < end; i++) {
    final l = fl[1].run(fl[0].run(st[i * 2]));
    final r = fr[1].run(fr[0].run(st[i * 2 + 1]));
    z[i - from] = l * l + r * r;
  }
  const block = sr * 4 ~/ 10, hop = block ~/ 4;
  return [
    for (var s = 0; s + block <= z.length; s += hop)
      () {
        var e = 0.0;
        for (var i = s; i < s + block; i++) {
          e += z[i];
        }
        return e / block;
      }(),
  ];
}

double _lufsOf(double ms) =>
    -0.691 + 10 * math.log(math.max(ms, 1e-12)) / math.ln10;

/// Integrated loudness with the absolute (-70) and relative (-10) gates.
double integratedLufs(Float32List st, {int from = 0, int? to}) {
  final b = _blocks(st, from: from, to: to);
  final abs = [
    for (final x in b)
      if (_lufsOf(x) > -70) x,
  ];
  if (abs.isEmpty) return -70;
  final mean = abs.reduce((a, c) => a + c) / abs.length;
  final rel = _lufsOf(mean) - 10;
  final gated = [
    for (final x in abs)
      if (_lufsOf(x) > rel) x,
  ];
  return _lufsOf(gated.reduce((a, c) => a + c) / gated.length);
}

/// Loudest 3 s window (short-term loudness max).
double maxShortTerm(Float32List st) {
  final b = _blocks(st);
  // 3 s = 7.5 blocks of 400 ms at a 100 ms hop: average 27 hops.
  var best = -70.0;
  for (var i = 0; i + 27 <= b.length; i += 5) {
    var e = 0.0;
    for (var k = i; k < i + 27; k += 1) {
      e += b[k];
    }
    best = math.max(best, _lufsOf(e / 27));
  }
  return best;
}

// --- Spectrum and stereo ---------------------------------------------------

void _fft(Float64List re, Float64List im) {
  final n = re.length;
  for (var i = 1, j = 0; i < n; i++) {
    var bit = n >> 1;
    for (; j & bit != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final t = re[i];
      re[i] = re[j];
      re[j] = t;
      final u = im[i];
      im[i] = im[j];
      im[j] = u;
    }
  }
  for (var len = 2; len <= n; len <<= 1) {
    final ang = -2 * math.pi / len;
    final wr = math.cos(ang), wi = math.sin(ang);
    for (var i = 0; i < n; i += len) {
      var cr = 1.0, ci = 0.0;
      for (var k = 0; k < len ~/ 2; k++) {
        final a = i + k, b = a + len ~/ 2;
        final xr = re[b] * cr - im[b] * ci, xi = re[b] * ci + im[b] * cr;
        re[b] = re[a] - xr;
        im[b] = im[a] - xi;
        re[a] += xr;
        im[a] += xi;
        final t = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = t;
      }
    }
  }
}

const bands = <(String, double, double)>[
  ('sub <60', 20, 60),
  ('bass 60-250', 60, 250),
  ('lowmid 250-800', 250, 800),
  ('mid 0.8-2.5k', 800, 2500),
  ('presence 2.5-6k', 2500, 6000),
  ('air 6-16k', 6000, 16000),
];

/// Share of the energy in each band (dB relative to the total).
List<double> bandBalance(Float32List st, int from, int to) {
  const size = 4096;
  final acc = Float64List(bands.length);
  final win = [
    for (var i = 0; i < size; i++) 0.5 - 0.5 * math.cos(2 * math.pi * i / size),
  ];
  for (var s = from; s + size <= to; s += size) {
    final re = Float64List(size), im = Float64List(size);
    for (var i = 0; i < size; i++) {
      re[i] = (st[(s + i) * 2] + st[(s + i) * 2 + 1]) / 2 * win[i];
    }
    _fft(re, im);
    for (var k = 1; k < size ~/ 2; k++) {
      final f = k * sr / size;
      final p = re[k] * re[k] + im[k] * im[k];
      for (var b = 0; b < bands.length; b++) {
        if (f >= bands[b].$2 && f < bands[b].$3) acc[b] += p;
      }
    }
  }
  final total = acc.reduce((a, c) => a + c);
  return [for (final a in acc) 10 * math.log(a / total + 1e-12) / math.ln10];
}

/// Per-section levels, loudness, spectrum and width.
String analyse(
  Float32List st,
  List<(String, int, int)> sections,
  double secondsPerBar,
) {
  final b = StringBuffer();
  var peak = 0.0;
  var clipped = 0;
  for (final v in st) {
    peak = math.max(peak, v.abs());
    if (v.abs() >= 1) clipped++;
  }
  b.writeln(
    'Whole: ${integratedLufs(st).toStringAsFixed(1)} LUFS integrated, '
    'short-term max ${maxShortTerm(st).toStringAsFixed(1)} LUFS, '
    'peak ${db(peak).toStringAsFixed(2)} dBFS, clipped $clipped, '
    '${(st.length / 2 / sr).toStringAsFixed(1)} s',
  );
  b.writeln(
    '${'section'.padRight(8)} time      peak   rms   LUFS  corr  side  | '
    '${bands.map((x) => x.$1.split(' ').first.padLeft(8)).join()}',
  );
  for (final (name, from, to) in sections) {
    final a = (from * secondsPerBar * sr).round();
    final z = math.min(st.length ~/ 2, (to * secondsPerBar * sr).round());
    var pk = 0.0, e = 0.0, sl = 0.0, srr = 0.0, slr = 0.0, em = 0.0, es = 0.0;
    for (var i = a; i < z; i++) {
      final l = st[i * 2], r = st[i * 2 + 1];
      pk = math.max(pk, math.max(l.abs(), r.abs()));
      e += (l * l + r * r) / 2;
      sl += l * l;
      srr += r * r;
      slr += l * r;
      em += (l + r) * (l + r) / 4;
      es += (l - r) * (l - r) / 4;
    }
    final rms = 10 * math.log(e / (z - a)) / math.ln10;
    final corr = slr / math.sqrt(sl * srr + 1e-12);
    final side = 10 * math.log(es / (em + 1e-12) + 1e-12) / math.ln10;
    final bal = bandBalance(st, a, z);
    String t(double s) =>
        '${s ~/ 60}:${(s % 60).floor().toString().padLeft(2, '0')}';
    b.writeln(
      '${name.padRight(8)} ${t(a / sr)}-${t(z / sr)} '
      '${db(pk).toStringAsFixed(1).padLeft(5)} '
      '${rms.toStringAsFixed(1).padLeft(5)} '
      '${integratedLufs(st, from: a, to: z).toStringAsFixed(1).padLeft(6)} '
      '${corr.toStringAsFixed(2).padLeft(5)} '
      '${side.toStringAsFixed(1).padLeft(5)} | '
      '${bal.map((x) => x.toStringAsFixed(1).padLeft(8)).join()}',
    );
  }
  return b.toString();
}
