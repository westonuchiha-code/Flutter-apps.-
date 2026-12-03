// The Character Creator's menu loop and UI sounds, made with the album's
// own instruments (no samples): a lo-fi study beat with a pleasant,
// warm sound and a little playful weirdness (chip sparkles, a bouncy bass
// with octave pops, tape wobble, a short DJ cut on the turnaround).
//   dart run bin/creator_theme.dart [out]
// Writes creator_theme.wav/.mp3 (a seamless 16-bar loop), sfx_<name>.wav
// and sfx_reel.wav (every UI sound in a row, to listen to).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:album/dsp.dart';
import 'package:album/instruments.dart';
import 'package:album/scratch.dart';
import 'package:album/song.dart' show Mix;
import 'package:chip_synth/chip_synth.dart';
import 'package:mp3_kit/mp3_kit.dart';

const bpm = 84.0;
const beat = 60 / bpm;
const bar = beat * 4;
const bars = 16;

/// Swung 16th position inside a beat (0..3).
double at(int b, num beatInBar, [int sixteenth = 0]) {
  final swing = sixteenth.isOdd ? 0.06 * beat : 0.0;
  return b * bar + beatInBar * beat + sixteenth * beat / 4 + swing;
}

// Bbmaj9 | Am7 | Gm9 | C9sus, twice per 8 bars.
const chords = [
  [58, 62, 65, 69, 72],
  [57, 60, 64, 67, 71],
  [55, 58, 62, 65, 69],
  [58, 62, 65, 67, 72],
];
const roots = [46, 45, 43, 48];

/// A tape-wobble: slow, slightly uneven pitch drift (wow).
Float32List wobble(Float32List b, {double depth = 0.0035, int seed = 3}) {
  final out = Float32List(b.length);
  final r = Rng(seed);
  final rate = 0.55 + r.next * 0.2;
  var pos = 0.0;
  for (var i = 0; i < b.length; i++) {
    final t = i / sr;
    final w = math.sin(tau * rate * t) + 0.4 * math.sin(tau * rate * 2.7 * t);
    pos += 1 + depth * w;
    out[i] = readAt(b, pos);
  }
  return out;
}

Float32List lowpass(Float32List b, double hz) {
  final f = Biquad.lowPass(hz, 0.6);
  return Float32List.fromList([for (final x in b) f.run(x)]);
}

/// A chip sparkle note: Game Boy pulse, envelope stepping down per frame.
Float32List chipNote(double hz, double seconds, {double level = 0.6}) {
  final b = buf(seconds + 0.02);
  final v = GbPulse(sr, fixedDuty: 1);
  final perFrame = (sr / 60).round();
  for (var i = 0; i < b.length; i++) {
    final frame = i ~/ perFrame;
    if (i % perFrame == 0) {
      v.latch(hz, math.max(0, level - frame * 0.06), 0.25);
    }
    b[i] = v.next() * 0.3;
  }
  // Round the edges a little: pleasant, not harsh.
  return lowpass(b, 5200);
}

Float32List theme() {
  final loop = bars * bar;
  final m = Mix(loop + 3);
  final drums = Mix(loop + 3);
  final k = kick(tone: 0.9), s = lowpass(snare(tone: 0.85, snap: 0.7), 6000);
  final h = hat(), ho = hat(open: true), sh = shaker(), rm = rim();

  for (var b = 0; b < bars; b++) {
    final c = b % 4;
    final fill = b % 8 == 7;
    // ---- Drums: lazy, swung, soft ----
    {
      drums.add(k, at(b, 0), 0.85);
      drums.add(k, at(b, 1, 2), 0.55);
      if (b.isOdd) drums.add(k, at(b, 2, 3), 0.45);
      drums.add(k, at(b, 2, 2), 0.6);
      drums.add(s, at(b, 1), 0.5, 0.05);
      drums.add(s, at(b, 3), 0.5, 0.05);
      if (fill) {
        drums.add(rm, at(b, 3, 2), 0.35, -0.3);
        drums.add(rm, at(b, 3, 3), 0.3, 0.3);
      }
      for (var e = 0; e < 8; e++) {
        final open = e == 7 && b % 2 == 1;
        drums.add(
          open ? ho : h,
          at(b, e ~/ 2, (e % 2) * 2),
          (e.isEven ? 0.3 : 0.2),
          0.35,
        );
      }
      for (var q = 0; q < 4; q++) {
        drums.add(sh, at(b, q, 1), 0.22, -0.4);
        drums.add(sh, at(b, q, 3), 0.16, -0.4);
      }
    }

    // ---- Rhodes: chords pushed a 16th early on some bars, tape wobble ----
    final push = b % 4 == 2 ? -beat / 4 : 0.0;
    final rh = wobble(rhodes(chords[c], bar * 0.9, vel: 0.85), seed: b);
    m.addWide(rh, b * bar + push + 0.012, 0.9);
    // A soft re-strike on the "and" of 3.
    final rs = rhodes(chords[c].sublist(2), beat * 0.8, vel: 0.5);
    m.add(rs, at(b, 2, 2), 0.55, 0.25);

    // ---- Bass: bouncy, with octave pops (the playful part) ----
    final r = roots[c];
    m.add(bass(r, beat * 0.9), at(b, 0), 0.95);
    m.add(bass(r + 12, beat * 0.2, vel: 0.7), at(b, 1, 1), 0.6);
    m.add(bass(r, beat * 0.5), at(b, 1, 3), 0.7);
    m.add(bass(r + 7, beat * 0.4, vel: 0.8), at(b, 2, 2), 0.7);
    if (b.isOdd) {
      // Walk up into the next chord.
      final next = roots[(c + 1) % 4];
      m.add(bass(next - 1, beat * 0.25, vel: 0.7), at(b, 3, 2), 0.6);
    } else {
      m.add(bass(r + 12, beat * 0.2, vel: 0.6), at(b, 3, 1), 0.5);
      m.add(bass(r + 10, beat * 0.3, vel: 0.6), at(b, 3, 3), 0.5);
    }
  }

  // ---- Melody: vibes, a gentle F major pentatonic tune (bars 4-7, 12-15) ----
  const tune = [
    // (bar offset, beat, 16th, note, length in beats)
    (0, 0, 0, 77, 1.5), (0, 1, 2, 74, 0.5), (0, 2, 0, 72, 1.0),
    (0, 3, 0, 74, 1.0),
    (1, 0, 0, 72, 1.5), (1, 1, 2, 69, 0.5), (1, 2, 2, 67, 1.0),
    (2, 0, 0, 70, 0.5), (2, 0, 2, 72, 0.5), (2, 1, 0, 74, 1.0),
    (2, 2, 2, 77, 0.5), (2, 3, 0, 79, 1.0),
    (3, 0, 0, 77, 2.0), (3, 2, 2, 72, 0.5), (3, 3, 0, 74, 1.0),
  ];
  for (final start in [4, 12]) {
    for (final (bo, bt, six, n, len) in tune) {
      final v = vibes([n], len * beat);
      m.add(v, at(start + bo, bt.toDouble(), six), 0.55, -0.2);
    }
  }
  // A breathy flute answer on the second pass.
  for (final (bo, bt, six, n, len) in tune.take(7)) {
    if (bo > 1) continue;
    m.add(
      flute(n - 12, len * beat * 0.9),
      at(14 + bo, bt.toDouble(), six),
      0.35,
      0.3,
    );
  }

  // ---- DJ cuts (the odd, fun bit): short scratch phrases on a vibes
  // chord and the "ahh", where a bar ends (owner's choice over chip
  // arpeggios) ----
  final stab = vibes([65, 69, 72], 0.4);
  final vox = lowpass(ahh(), 6000);
  Float32List cuts(Float32List rec, List<String> names) =>
      lowpass(routine(rec, names, bpm * 2), 7000);
  m.add(cuts(stab, ['baby', 'chirp', 'baby', 'chirp']), at(3, 2), 0.4, -0.3);
  m.add(cuts(vox, ['transform', 'chirp', 'tear', 'stab']), at(7, 2), 0.35, 0.2);
  m.add(cuts(stab, ['chirp', 'baby', 'chirp', 'stab']), at(11, 2), 0.4, 0.3);
  m.add(
    cuts(vox, ['scribble', 'chirp', 'flare', 'stab']),
    at(15, 2),
    0.35,
    -0.2,
  );
  // Single stabs answering the snare now and then.
  for (final (b, pan) in [(1, 0.6), (5, -0.6), (9, 0.6), (13, -0.6)]) {
    m.add(cuts(stab, ['stab']), at(b, 3, 2), 0.35, pan);
  }

  // Drums through the SP-1200, then into the mix.
  for (final ch in [drums.l, drums.r]) {
    sp1200(ch, filterHz: 9000);
  }
  mixInto(m.l, drums.l, 0, 0.9);
  mixInto(m.r, drums.r, 0, 0.9);

  // Vinyl surface, and a gentle overall low-pass (study-beat warmth).
  mixInto(m.l, vinyl(loop + 3, 21, crackle: 0.6, hiss: 0.8), 0, 1);
  mixInto(m.r, vinyl(loop + 3, 22, crackle: 0.6, hiss: 0.8), 0, 1);
  final l = room(lowpass(m.l, 8500), size: 0.35, mix: 0.18);
  final rr = room(lowpass(m.r, 8500), size: 0.36, mix: 0.18);

  // Seamless loop: fold the tail past the loop's end back onto its start.
  final n = (loop * sr).round();
  for (final ch in [l, rr]) {
    for (var i = n; i < ch.length; i++) {
      ch[i - n] += ch[i];
    }
  }
  final mix = Mix(loop)
    ..l.setAll(0, l.sublist(0, n))
    ..r.setAll(0, rr.sublist(0, n));
  return masterQuiet(mix, n);
}

/// Linked bus compression and a level a menu can sit under.
Float32List masterQuiet(Mix m, int n) {
  final l = m.l, r = m.r;
  compress(l, threshold: 0.35, ratio: 2.5, makeup: 1);
  compress(r, threshold: 0.35, ratio: 2.5, makeup: 1);
  final p = math.max(peak(l), peak(r));
  final g = 0.8 / p;
  final out = Float32List(n * 2);
  for (var i = 0; i < n; i++) {
    out[i * 2] = l[i] * g;
    out[i * 2 + 1] = r[i] * g;
  }
  return out;
}

// ---- UI sounds: soft vibes/marimba tones in the theme's key, chip glints ----

/// A soft mallet note (sine with a woody attack), [len] seconds.
Float32List mallet(int note, double len, {double vel = 1}) {
  final b = buf(len);
  final f = mtof(note);
  for (var i = 0; i < b.length; i++) {
    final t = i / sr;
    final env = math.exp(-t / (len * 0.35)) * math.min(1, t / 0.002);
    final body =
        math.sin(tau * f * t) +
        0.25 * math.sin(tau * f * 3.98 * t) * math.exp(-t / 0.02);
    b[i] = body * env * 0.5 * vel;
  }
  // Fade the last 10 ms so nothing clicks.
  final fade = (0.01 * sr).round();
  for (var i = 0; i < fade && i < b.length; i++) {
    b[b.length - 1 - i] *= i / fade;
  }
  return b;
}

Float32List seq(List<(Float32List, double, double)> parts, double len) {
  final b = buf(len);
  for (final (p, t, g) in parts) {
    mixInto(b, p, t, g);
  }
  return b;
}

Map<String, Float32List> uiSounds() {
  // The scratched record: a soft vibes chord in the loop's key (F major),
  // and the classic "ahh" for the bigger moments.
  final chord = vibes([65, 69, 72], 0.5);
  final vox = lowpass(ahh(), 6000);
  // One stroke list, played at [bpm] (a beat of 0.25 at 240 bpm = 62 ms).
  Float32List cut(Float32List rec, List<Stroke> strokes, double bpm) =>
      lowpass(scratch(rec, strokes, bpm), 7000);
  return {
    // Cursor move: a tiny forward nudge of the record.
    'move': seq([
      (cut(chord, const [Stroke(0.25, 0.02, 0.08)], 240), 0, 0.8),
    ], 0.1),
    // Confirm: a mallet note with a forward chirp of the chord.
    'select': seq([
      (mallet(77, 0.18), 0, 0.6),
      (cut(chord, pattern('chirp', 0.25), 300), 0.02, 0.9),
    ], 0.32),
    // Back: the record pulled backwards.
    'back': seq([
      (cut(chord, const [Stroke(0.5, 0.2, 0.0)], 220), 0, 0.9),
      (mallet(74, 0.18), 0.1, 0.4),
    ], 0.3),
    // Category (L/R): a quick baby scratch.
    'tab': seq([(cut(chord, pattern('baby', 0.2), 400), 0, 0.85)], 0.22),
    // Randomise: a scribble on the "ahh", landing on a mallet chord.
    'random': seq([
      (cut(vox, pattern('scribble', 0.3), 260), 0, 0.7),
      (cut(vox, pattern('tear', 0.3), 330), 0.23, 0.7),
      (mallet(77, 0.4), 0.42, 0.45),
      (mallet(81, 0.4), 0.42, 0.35),
      (mallet(84, 0.4), 0.42, 0.35),
    ], 0.85),
    // Saved: a vibes arpeggio up the chord, topped with a transformer cut.
    'save': seq([
      (vibes([77], 0.3), 0, 0.9),
      (vibes([81], 0.3), 0.08, 0.9),
      (vibes([84], 0.3), 0.16, 0.9),
      (vibes([89], 0.6), 0.24, 0.9),
      (cut(vox, pattern('transform', 0.4), 240), 0.3, 0.45),
    ], 1.2),
    // Can't do that: a soft low "uh-uh", never harsh.
    'error': seq([
      (lowpass(mallet(62, 0.14), 2500), 0, 0.9),
      (lowpass(mallet(61, 0.2), 2500), 0.12, 0.9),
    ], 0.36),
  };
}

Float32List stereo(Float32List mono, [double gain = 1]) {
  final out = Float32List(mono.length * 2);
  for (var i = 0; i < mono.length; i++) {
    out[i * 2] = out[i * 2 + 1] = mono[i] * gain;
  }
  return out;
}

void main(List<String> args) {
  final out = args.isNotEmpty ? args.first : 'out/creator';
  Directory(out).createSync(recursive: true);
  final t = theme();
  final wav = encodeWav16(t, sr.round());
  File('$out/creator_theme.wav').writeAsBytesSync(wav);
  File('$out/creator_theme.mp3').writeAsBytesSync(
    encodeMp3(
      Int16List.sublistView(wav, 44),
      kbps: 128,
      tags: Mp3Tags(title: 'Character Creator', album: 'Character Creator'),
    ),
  );
  // UI sounds, normalised together so their levels stay relative.
  final ui = uiSounds();
  final p = ui.values.map(peak).reduce(math.max);
  final reel = buf(ui.length * 1.0 + 0.5);
  var x = 0.3;
  for (final e in ui.entries) {
    final s = Float32List.fromList([for (final v in e.value) v / p * 0.7]);
    File(
      '$out/sfx_${e.key}.wav',
    ).writeAsBytesSync(encodeWav16(stereo(s), sr.round()));
    mixInto(reel, s, x);
    x += 1.0;
  }
  File(
    '$out/sfx_reel.wav',
  ).writeAsBytesSync(encodeWav16(stereo(reel), sr.round()));
  stdout.writeln(
    'wrote $out (${(t.length / 2 / sr).toStringAsFixed(1)} s loop)',
  );
}
