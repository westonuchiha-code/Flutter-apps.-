// Atari POKEY (C012294; Atari 400/800/XL/XE, 5200, many arcade boards).
// Sources: the POKEY data sheet, De Re Atari, and Avery Lee's Altirra
// Hardware Reference Manual (distortion and high-pass behaviour).
//  * 4 channels with 8-bit dividers AUDF; pairs 1+2 and 3+4 can join into
//    16-bit dividers. Clock 1.78979 MHz (NTSC); base clocks 64 kHz
//    (CPU / 28) or 15 kHz (CPU / 114), and channels 1 and 3 can run at
//    the full 1.79 MHz.
//      64/15 kHz:      f = base / (2 (N + 1))
//      1.79 MHz 8-bit: f = CPU / (2 (N + 4))
//      1.79 MHz 16-bit: f = CPU / (2 (N + 7))
//  * AUDC: distortion (bits 7-5), volume-only (bit 4), 4-bit volume.
//    Each divider underflow is a pulse: unless bit 7 is set, the pulse
//    only passes when the 5-bit poly counter outputs 1; then the output
//    flip-flop toggles (bit 5 set: "pure") or takes the 4-bit poly's bit
//    (bit 6) or the 17-bit (or 9-bit, AUDCTL bit 7) poly's bit. The poly
//    counters run at the CPU clock all the time, so the pattern depends
//    on how the divider lines up with them - the famous POKEY timbres.
//  * High-pass: channel 1 (2) XORed with itself latched at channel 3's
//    (4's) rate (AUDCTL bits 2 and 1).
//  * Mixing: the four 4-bit outputs are summed. (The real chip's sum
//    compresses slightly at high totals; this sums linearly.)
// Poly polynomials: x^4+x^3+1, x^5+x^3+1, x^9+x^4+1, x^17+x^12+1
// (maximal-length; the exact tap positions of the die are not modelled).
import 'dart:math' as math;
import 'dart:typed_data';

import '../chips.dart';
import '../dsp.dart';
import '../machine.dart';

/// NTSC machine clock (PAL: 1773447 Hz).
const pokeyClock = 1789790.0;
const pokey64k = pokeyClock / 28;
const pokey15k = pokeyClock / 114;

/// One period of a maximal-length LFSR x^bits + x^tap + 1, as bits.
Uint8List pokeyPoly(int bits, int tap) {
  final length = (1 << bits) - 1;
  final out = Uint8List(length);
  var reg = (1 << bits) - 1;
  for (var i = 0; i < length; i++) {
    out[i] = reg & 1;
    final fb = (reg ^ (reg >> tap)) & 1;
    reg = (reg >> 1) | (fb << (bits - 1));
  }
  return out;
}

final Uint8List _poly4 = pokeyPoly(4, 1);
final Uint8List _poly5 = pokeyPoly(5, 2);
final Uint8List _poly9 = pokeyPoly(9, 5);
final Uint8List _poly17 = pokeyPoly(17, 5);

/// The whole chip, stepped once per sub-sample.
class Pokey {
  Pokey(this.subRate);

  final double subRate;
  final Uint8List audf = Uint8List(4);
  final Uint8List audc = Uint8List(4);
  int audctl = 0;

  int _cycle = 0;
  double _frac = 0;
  final _next = List<int>.filled(4, 0);
  final _ff = List<int>.filled(4, 0);
  int _hp1 = 0, _hp2 = 0;

  bool _fast(int ch) =>
      (ch == 0 && audctl & 0x40 != 0) || (ch == 2 && audctl & 0x20 != 0);

  /// Whether [ch] is the low half of a joined 16-bit pair (it then only
  /// clocks its partner; its own output is muted here).
  bool joinedLow(int ch) =>
      (ch == 0 && audctl & 0x10 != 0) || (ch == 2 && audctl & 0x08 != 0);

  bool _joinedHigh(int ch) =>
      (ch == 1 && audctl & 0x10 != 0) || (ch == 3 && audctl & 0x08 != 0);

  /// CPU cycles between [ch]'s divider pulses.
  int periodOf(int ch) {
    final base = audctl & 0x01 != 0 ? 114 : 28;
    if (_joinedHigh(ch)) {
      final n = audf[ch] << 8 | audf[ch - 1];
      return _fast(ch - 1) ? n + 7 : (n + 1) * base;
    }
    return _fast(ch) ? audf[ch] + 4 : (audf[ch] + 1) * base;
  }

  /// Output frequency of a pure tone with these settings.
  static double hzFor(
    int n, {
    bool fast = false,
    bool joined = false,
    bool clock15k = false,
  }) {
    if (fast) return pokeyClock / (2 * (n + (joined ? 7 : 4)));
    return (clock15k ? pokey15k : pokey64k) / (2 * (n + 1));
  }

  void _pulse(int ch, int cycle) {
    final c = audc[ch];
    if (c & 0x80 == 0 && _poly5[cycle % 31] == 0) {
      // Pulse dropped by the 5-bit poly.
    } else if (c & 0x20 != 0) {
      _ff[ch] ^= 1;
    } else if (c & 0x40 != 0) {
      _ff[ch] = _poly4[cycle % 15];
    } else {
      _ff[ch] = audctl & 0x80 != 0
          ? _poly9[cycle % 511]
          : _poly17[cycle % 131071];
    }
    if (ch == 2 && audctl & 0x04 != 0) _hp1 = _ff[0];
    if (ch == 3 && audctl & 0x02 != 0) _hp2 = _ff[1];
  }

  /// Advances one sub-sample.
  void step() {
    _frac += pokeyClock / subRate;
    final whole = _frac.floor();
    _frac -= whole;
    final end = _cycle + whole;
    for (;;) {
      var ch = 0;
      for (var i = 1; i < 4; i++) {
        if (_next[i] < _next[ch]) ch = i;
      }
      final t = _next[ch];
      if (t > end) break;
      _pulse(ch, t);
      _next[ch] = t + periodOf(ch);
    }
    _cycle = end;
  }

  /// Channel [ch]'s output level, 0-15.
  int output(int ch) {
    if (joinedLow(ch)) return 0;
    final c = audc[ch];
    final vol = c & 15;
    if (c & 0x10 != 0) return vol; // volume-only
    var bit = _ff[ch];
    if (ch == 0 && audctl & 0x04 != 0) bit ^= _hp1;
    if (ch == 1 && audctl & 0x02 != 0) bit ^= _hp2;
    return bit * vol;
  }
}

enum PokeyPatch { pure, shift, bass16, buzz, noise, filter }

/// Distortions from pure to noisiest, for the "shift" patch.
const pokeyDistortions = [0xA0, 0xC0, 0x20, 0x40, 0x00, 0x80];

/// Writes [patch] onto channel [ch] of [p] for this frame; returns the
/// AUDCTL bits the patch needs. Joined patches use [ch] as the high
/// channel (1 or 3) and [ch] - 1 as the low one; "filter" uses [ch] (0 or
/// 1) and [ch] + 2 as its clock.
int pokeyApplyPatch(
  Pokey p,
  int ch,
  PokeyPatch patch,
  double hz,
  double level,
  double timbre,
) {
  final vol = vol4(level);
  int n8(double f) => (pokey64k / (2 * f) - 1).round().clamp(0, 255);
  switch (patch) {
    case PokeyPatch.pure:
      p.audf[ch] = n8(hz);
      p.audc[ch] = 0xA0 | vol;
      return 0;
    case PokeyPatch.shift:
      p.audf[ch] = n8(hz);
      p.audc[ch] =
          pokeyDistortions[(timbre * (pokeyDistortions.length - 0.001))
              .floor()] |
          vol;
      return 0;
    case PokeyPatch.noise:
      p.audf[ch] = (pokey64k / (hz * 8) - 1).round().clamp(0, 255);
      p.audc[ch] = 0x80 | vol;
      return timbre > 0.5 ? 0x80 : 0;
    case PokeyPatch.bass16:
    case PokeyPatch.buzz:
      final buzz = patch == PokeyPatch.buzz;
      final n = buzz
          ? (pokeyClock / (15 * hz)).round() - 7
          : (pokeyClock / (2 * hz)).round() - 7;
      final reg = n.clamp(0, 65535);
      p.audf[ch - 1] = reg & 0xff;
      p.audf[ch] = reg >> 8;
      p.audc[ch - 1] = 0;
      p.audc[ch] = (buzz ? 0xC0 : 0xA0) | vol;
      return ch == 1 ? 0x50 : 0x28;
    case PokeyPatch.filter:
      final n = n8(hz);
      p.audf[ch] = n;
      p.audf[ch + 2] = math.min(255, n + 1 + (timbre * 5).round());
      p.audc[ch] = 0xA0 | vol;
      p.audc[ch + 2] = 0xA0;
      return ch == 0 ? 0x04 : 0x02;
  }
}

PokeyPatch pokeyPatchById(String id) => switch (id) {
  'shift' => PokeyPatch.shift,
  'bass' => PokeyPatch.bass16,
  'buzz' => PokeyPatch.buzz,
  'noise' => PokeyPatch.noise,
  'filter' => PokeyPatch.filter,
  _ => PokeyPatch.pure,
};

/// One POKEY sound (a private chip using one channel, or a pair).
class PokeyVoice extends ChipVoice {
  PokeyVoice(super.sampleRate, this.patch) {
    chip = Pokey(subRate);
  }

  final PokeyPatch patch;
  late final Pokey chip;

  int get _channel =>
      patch == PokeyPatch.bass16 || patch == PokeyPatch.buzz ? 1 : 0;

  @override
  void latch(double hz, double level, double timbre) {
    chip.audctl = pokeyApplyPatch(chip, _channel, patch, hz, level, timbre);
  }

  @override
  double sub() {
    chip.step();
    return chip.output(_channel) / 15;
  }
}

/// The 4-channel POKEY, sharing AUDCTL and the poly counters.
class PokeyMachine extends SharedChipMachine {
  PokeyMachine(super.chip, super.sampleRate)
    : pokey = Pokey(sampleRate * oversample);

  final Pokey pokey;

  /// Global 15 kHz base clock (AUDCTL bit 0).
  bool clock15k = false;
  final _bits = List<int>.filled(4, 0);

  PokeyPatch _patch(int ch) => pokeyPatchById(patchOf(ch));

  /// Whether another channel's patch is using [ch]'s divider.
  bool consumed(int ch) {
    bool joins(int hi) =>
        _patch(hi) == PokeyPatch.bass16 || _patch(hi) == PokeyPatch.buzz;
    return switch (ch) {
      0 => joins(1),
      2 => _patch(0) == PokeyPatch.filter || joins(3),
      3 => _patch(1) == PokeyPatch.filter,
      _ => false,
    };
  }

  @override
  void patchChanged(int channel) {
    _bits[channel] = 0;
  }

  @override
  void latch(int channel, double hz, double level, double timbre) {
    if (consumed(channel)) return;
    _bits[channel] = pokeyApplyPatch(
      pokey,
      channel,
      _patch(channel),
      hz,
      level,
      timbre,
    );
    pokey.audctl =
        _bits[0] | _bits[1] | _bits[2] | _bits[3] | (clock15k ? 1 : 0);
  }

  @override
  void nextRaw() {
    var sum = 0;
    for (var i = 0; i < oversample; i++) {
      pokey.step();
      sum +=
          pokey.output(0) + pokey.output(1) + pokey.output(2) + pokey.output(3);
    }
    rawLeft = rawRight = sum / (60 * oversample);
  }
}
