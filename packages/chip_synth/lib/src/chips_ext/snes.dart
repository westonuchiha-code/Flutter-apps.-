// Super Nintendo S-DSP (the SPC700 sound module's DSP). Sources: nocash's
// fullsnes, Anomie's S-DSP notes and the cycle-level behaviour documented
// by blargg's snes_spc (BRR filters, Gaussian table, envelope counters,
// echo order).
//  * 8 voices playing BRR samples: 9-byte blocks (header SSSS FF LE + 16
//    4-bit samples), 4 prediction filters, wrapping 15-bit history.
//  * Pitch: 14-bit P, 0x1000 = 32 kHz (the sample's own rate); the voice
//    steps P / 4096 samples per output sample.
//  * 4-point Gaussian interpolation with the DSP's own 512-entry table:
//    the reason the SNES sounds soft and muffled.
//  * ADSR (attack +32 or +1024, exponential decay/sustain to SL/8) or GAIN
//    (direct, linear/exponential down, linear/bent up), all paced by the
//    DSP's rate counters; key-off releases at -8 per sample.
//  * Noise (one shared 15-bit LFSR), pitch modulation from the previous
//    voice, echo: up to 240 ms delay (EDL * 16 ms), feedback EFB, and an
//    8-tap FIR filter, all in 16-bit arithmetic with the DSP's clamps.
//  * Output: 32000 Hz, 16-bit, the main and echo volumes summed.
// Not emulated: the 5-sample key-on pipeline details (a plain 5-sample
// delay is used), KON/KOFF being polled only every other sample, and the
// echo buffer living in shared RAM (it can't overwrite samples here).
import 'dart:math' as math;
import 'dart:typed_data';

import '../chips.dart';
import '../machine.dart';

const snesRate = 32000.0;

/// The S-DSP's Gaussian interpolation table (hardware ROM values).
const snesGauss = <int>[
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, //
  1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2,
  2, 2, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5, 5, 5, 5,
  6, 6, 6, 6, 7, 7, 7, 8, 8, 8, 9, 9, 9, 10, 10, 10,
  11, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15, 15, 16, 16, 17, 17,
  18, 19, 19, 20, 20, 21, 21, 22, 23, 23, 24, 24, 25, 26, 27, 27,
  28, 29, 29, 30, 31, 32, 32, 33, 34, 35, 36, 36, 37, 38, 39, 40,
  41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56,
  58, 59, 60, 61, 62, 64, 65, 66, 67, 69, 70, 71, 73, 74, 76, 77,
  78, 80, 81, 83, 84, 86, 87, 89, 90, 92, 94, 95, 97, 99, 100, 102,
  104,
  106,
  107,
  109,
  111,
  113,
  115,
  117,
  118,
  120,
  122,
  124,
  126,
  128,
  130,
  132,
  134,
  137,
  139,
  141,
  143,
  145,
  147,
  150,
  152,
  154,
  156,
  159,
  161,
  163,
  166,
  168,
  171,
  173,
  175,
  178,
  180,
  183,
  186,
  188,
  191,
  193,
  196,
  199,
  201,
  204,
  207,
  210,
  212,
  215,
  218,
  221,
  224,
  227,
  230,
  233,
  236,
  239,
  242,
  245,
  248,
  251,
  254,
  257,
  260,
  263,
  267,
  270,
  273,
  276,
  280,
  283,
  286,
  290,
  293,
  297,
  300,
  304,
  307,
  311,
  314,
  318,
  321,
  325,
  328,
  332,
  336,
  339,
  343,
  347,
  351,
  354,
  358,
  362,
  366,
  370,
  374,
  378,
  381,
  385,
  389,
  393,
  397,
  401,
  405,
  410,
  414,
  418,
  422,
  426,
  430,
  434,
  439,
  443,
  447,
  451,
  456,
  460,
  464,
  469,
  473,
  477,
  482,
  486,
  491,
  495,
  499,
  504,
  508,
  513,
  517,
  522,
  527,
  531,
  536,
  540,
  545,
  550,
  554,
  559,
  563,
  568,
  573,
  577,
  582,
  587,
  592,
  596,
  601,
  606,
  611,
  615,
  620,
  625,
  630,
  635,
  640,
  644,
  649,
  654,
  659,
  664,
  669,
  674,
  678,
  683,
  688,
  693,
  698,
  703,
  708,
  713,
  718,
  723,
  728,
  732,
  737,
  742,
  747,
  752,
  757,
  762,
  767,
  772,
  777,
  782,
  787,
  792,
  797,
  802,
  806,
  811,
  816,
  821,
  826,
  831,
  836,
  841,
  846,
  851,
  855,
  860,
  865,
  870,
  875,
  880,
  884,
  889,
  894,
  899,
  904,
  908,
  913,
  918,
  923,
  927,
  932,
  937,
  941,
  946,
  951,
  955,
  960,
  965,
  969,
  974,
  978,
  983,
  988,
  992,
  997,
  1001,
  1005,
  1010,
  1014,
  1019,
  1023,
  1027,
  1032,
  1036,
  1040,
  1045,
  1049,
  1053,
  1057,
  1061,
  1066,
  1070,
  1074,
  1078,
  1082,
  1086,
  1090,
  1094,
  1098,
  1102,
  1106,
  1109,
  1113,
  1117,
  1121,
  1125,
  1128,
  1132,
  1136,
  1139,
  1143,
  1146,
  1150,
  1153,
  1157,
  1160,
  1164,
  1167,
  1170,
  1174,
  1177,
  1180,
  1183,
  1186,
  1190,
  1193,
  1196,
  1199,
  1202,
  1205,
  1207,
  1210,
  1213,
  1216,
  1219,
  1221,
  1224,
  1227,
  1229,
  1232,
  1234,
  1237,
  1239,
  1241,
  1244,
  1246,
  1248,
  1251,
  1253,
  1255,
  1257,
  1259,
  1261,
  1263,
  1265,
  1267,
  1269,
  1270,
  1272,
  1274,
  1275,
  1277,
  1279,
  1280,
  1282,
  1283,
  1284,
  1286,
  1287,
  1288,
  1290,
  1291,
  1292,
  1293,
  1294,
  1295,
  1296,
  1297,
  1297,
  1298,
  1299,
  1300,
  1300,
  1301,
  1302,
  1302,
  1303,
  1303,
  1303,
  1304,
  1304,
  1304,
  1304,
  1304,
  1305,
  1305,
];

int _clamp16(int v) => v < -32768 ? -32768 : (v > 32767 ? 32767 : v);

/// Decodes one BRR sample: nibble [nib] (-8..7) with the block's [shift]
/// and [filter], from history [p1] (newest) and [p2] (both as stored:
/// 16-bit, twice the 15-bit value). Returns the stored value.
int brrDecodeSample(int nib, int shift, int filter, int p1, int p2) {
  var s = shift <= 12 ? (nib << shift) >> 1 : (nib < 0 ? -2048 : 0);
  final q2 = p2 >> 1;
  switch (filter) {
    case 1: // 15/16
      s += p1 >> 1;
      s += (-p1) >> 5;
    case 2: // 61/32, -15/16
      s += p1 - q2;
      s += q2 >> 4;
      s += (p1 * -3) >> 6;
    case 3: // 115/64, -13/16
      s += p1 - q2;
      s += (p1 * -13) >> 7;
      s += (q2 * 3) >> 4;
  }
  return (_clamp16(s) * 2).toSigned(16);
}

/// A sample in the SNES's BRR format.
class BrrSample {
  BrrSample(this.data, {this.loopBlock = -1, this.samplesPerCycle = 32});

  /// 9-byte blocks; the last one has the END flag (and LOOP if it loops).
  final Uint8List data;

  /// Block the voice jumps back to after the END block (-1: no loop).
  final int loopBlock;

  /// Samples per cycle of the root pitch (pitch -> P register).
  final double samplesPerCycle;

  int get blocks => data.length ~/ 9;
  bool get loops => loopBlock >= 0;

  /// Encodes 16-bit PCM (at 32 kHz for P = 0x1000). The loop start is
  /// rounded down to a 16-sample block, as the hardware requires; a loop
  /// whose length isn't a multiple of 16 is padded from its own start.
  /// The first block and the loop block use filter 0 (no history), so the
  /// sample starts and loops cleanly. Each block picks the filter and shift
  /// with the least error, simulating the decoder exactly (clamps and
  /// wrap-around included).
  factory BrrSample.encode(
    List<int> pcm, {
    int? loopStart,
    double samplesPerCycle = 32,
  }) {
    final src = <int>[for (final v in pcm) _clamp16(v)];
    int? loop;
    if (loopStart != null && loopStart < src.length) {
      loop = loopStart ~/ 16;
      final start = loop * 16;
      final loopLen = src.length - start;
      while (src.length % 16 != 0) {
        src.add(src[start + (src.length - start) % loopLen]);
      }
    } else {
      while (src.length % 16 != 0) {
        src.add(0);
      }
    }
    if (src.isEmpty) src.addAll(List.filled(16, 0));
    final nBlocks = src.length ~/ 16 + (loop == null ? 1 : 0);
    final out = Uint8List(nBlocks * 9);
    var p1 = 0, p2 = 0;
    final nibs = Int8List(16), best = Int8List(16);
    for (var b = 0; b < src.length ~/ 16; b++) {
      var bestErr = double.infinity;
      var bestShift = 0, bestFilter = 0, bestP1 = 0, bestP2 = 0;
      final filters = (b == 0 || b == loop) ? 1 : 4;
      for (var filter = 0; filter < filters; filter++) {
        for (var shift = 0; shift <= 12; shift++) {
          var a = p1, c = p2;
          var err = 0.0;
          for (var i = 0; i < 16; i++) {
            final t = src[b * 16 + i];
            final pred = brrDecodeSample(0, shift, filter, a, c);
            final step = shift == 0 ? 1 : 1 << shift;
            var n = ((t - pred) / step).round().clamp(-8, 7);
            var d = brrDecodeSample(n, shift, filter, a, c);
            var e = (d - t).abs();
            for (final m in [n - 1, n + 1]) {
              if (m < -8 || m > 7) continue;
              final dm = brrDecodeSample(m, shift, filter, a, c);
              if ((dm - t).abs() < e) {
                e = (dm - t).abs();
                n = m;
                d = dm;
              }
            }
            nibs[i] = n;
            err += e.toDouble() * e;
            if (err >= bestErr) break;
            c = a;
            a = d;
          }
          if (err < bestErr) {
            bestErr = err;
            bestShift = shift;
            bestFilter = filter;
            best.setAll(0, nibs);
            bestP1 = a;
            bestP2 = c;
          }
        }
      }
      final o = b * 9;
      out[o] = bestShift << 4 | bestFilter << 2;
      for (var i = 0; i < 8; i++) {
        out[o + 1 + i] = (best[i * 2] & 15) << 4 | (best[i * 2 + 1] & 15);
      }
      p1 = bestP1;
      p2 = bestP2;
    }
    // END (and LOOP) flags; a one-shot ends on a silent block, because the
    // DSP silences a voice as soon as it reaches an END block without LOOP.
    out[(nBlocks - 1) * 9] |= loop == null ? 0x01 : 0x03;
    return BrrSample(
      out,
      loopBlock: loop ?? -1,
      samplesPerCycle: samplesPerCycle,
    );
  }

  /// Straight decode of every block in order (stored 16-bit values).
  Int16List decode() {
    final out = Int16List(blocks * 16);
    var p1 = 0, p2 = 0;
    for (var b = 0; b < blocks; b++) {
      final h = data[b * 9];
      for (var i = 0; i < 16; i++) {
        final byte = data[b * 9 + 1 + i ~/ 2];
        var n = i.isEven ? byte >> 4 : byte & 15;
        if (n >= 8) n -= 16;
        final s = brrDecodeSample(n, h >> 4, (h >> 2) & 3, p1, p2);
        out[b * 16 + i] = s;
        p2 = p1;
        p1 = s;
      }
    }
    return out;
  }
}

/// The DSP's rate counter periods (samples between envelope/noise steps).
const snesCounterRates = [
  30721, 2048, 1536, 1280, 1024, 768, 640, 512, 384, 320, 256, 192, 160, //
  128, 96, 80, 64, 48, 40, 32, 24, 20, 16, 12, 10, 8, 6, 5, 4, 3, 2, 1,
];
const _counterOffsets = [
  1, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, //
  536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040, 536, 0, 1040,
  0, 0,
];

enum SnesEnvMode { attack, decay, sustain, release }

/// One of the eight voices: its registers and playback state.
class SnesDspVoice {
  BrrSample? sample;

  /// Registers: 14-bit pitch, signed 8-bit volumes, ADSR1 (E DDD AAAA),
  /// ADSR2 (SSS RRRRR), GAIN.
  int pitch = 0x1000;
  int volLeft = 0, volRight = 0;
  int adsr1 = 0, adsr2 = 0, gain = 0;

  int env = 0;
  int _hiddenEnv = 0;
  SnesEnvMode mode = SnesEnvMode.release;
  int _konDelay = 0;
  bool _active = false;
  int _block = 0;
  int _header = 0;
  int _blockPos = 16;
  final _blockBuf = Int32List(16);
  int _p1 = 0, _p2 = 0;
  final _w = Int32List(4);
  int _interp = 0;

  /// This sample's output after the envelope (for pitch modulation).
  int output = 0;

  /// Set when the voice reached an END block.
  bool endx = false;

  void keyOn() {
    _konDelay = 5;
    mode = SnesEnvMode.attack;
  }

  void keyOff() => mode = SnesEnvMode.release;

  void _start() {
    _active = sample != null;
    _block = 0;
    _blockPos = 16;
    _header = 0;
    _p1 = _p2 = 0;
    _w.fillRange(0, 4, 0);
    _interp = 0;
    env = 0;
    _hiddenEnv = 0;
    endx = false;
    _decodeBlock(0);
  }

  void _decodeBlock(int block) {
    final smp = sample!;
    _block = block;
    final o = block * 9;
    _header = smp.data[o];
    for (var i = 0; i < 16; i++) {
      final byte = smp.data[o + 1 + i ~/ 2];
      var n = i.isEven ? byte >> 4 : byte & 15;
      if (n >= 8) n -= 16;
      final s = brrDecodeSample(n, _header >> 4, (_header >> 2) & 3, _p1, _p2);
      _blockBuf[i] = s;
      _p2 = _p1;
      _p1 = s;
    }
    _blockPos = 0;
    if (_header & 1 != 0) endx = true;
    if (_header & 3 == 1) {
      // END without LOOP: silenced at once.
      mode = SnesEnvMode.release;
      env = 0;
    }
  }

  int _nextSample() {
    if (!_active) return 0;
    if (_blockPos >= 16) {
      final smp = sample!;
      if (_header & 1 != 0) {
        if (_header & 2 != 0 && smp.loopBlock >= 0) {
          _decodeBlock(smp.loopBlock);
        } else {
          _active = false;
          return 0;
        }
      } else if (_block + 1 < smp.blocks) {
        _decodeBlock(_block + 1);
      } else {
        _active = false;
        return 0;
      }
    }
    return _blockBuf[_blockPos++];
  }

  int _interpolate() {
    final off = (_interp >> 4) & 0xFF;
    var out = (snesGauss[255 - off] * _w[0]) >> 11;
    out += (snesGauss[511 - off] * _w[1]) >> 11;
    out += (snesGauss[256 + off] * _w[2]) >> 11;
    out = out.toSigned(16);
    out += (snesGauss[off] * _w[3]) >> 11;
    return _clamp16(out) & ~1;
  }

  void _advance(int p) {
    _interp += p;
    while (_interp >= 0x1000) {
      _interp -= 0x1000;
      _w[0] = _w[1];
      _w[1] = _w[2];
      _w[2] = _w[3];
      _w[3] = _nextSample();
    }
  }
}

/// The S-DSP: 8 voices, noise, pitch modulation, echo.
class SnesDsp {
  final voices = List.generate(8, (_) => SnesDspVoice());

  /// Global registers (volumes are signed 8-bit).
  int mainLeft = 127, mainRight = 127;
  int echoLeft = 0, echoRight = 0;
  int echoFeedback = 0;

  /// EDL: echo delay in 16 ms steps (0-15).
  int echoDelay = 0;

  /// FLG: soft reset (bit 7), mute (6), echo write off (5), noise rate.
  int flg = 0x20;
  final Int8List fir = Int8List.fromList([127, 0, 0, 0, 0, 0, 0, 0]);

  /// Bit masks: echo on, noise on, pitch modulation on (voices 1-7).
  int eon = 0, non = 0, pmon = 0;

  /// Last output sample (16-bit).
  int outLeft = 0, outRight = 0;

  int _counter = 0;
  int _noise = 0x4000;
  final _echoL = Int32List(15 * 512), _echoR = Int32List(15 * 512);
  int _echoPos = 0, _echoLen = 1;
  final _histL = Int32List(8), _histR = Int32List(8);
  int _histPos = 0;

  bool _fires(int rate) =>
      (_counter + _counterOffsets[rate]) % snesCounterRates[rate] == 0;

  void _envelope(SnesDspVoice v) {
    var env = v.env;
    if (v.mode == SnesEnvMode.release) {
      env -= 8;
      v.env = env < 0 ? 0 : env;
      return;
    }
    int rate;
    var envData = v.adsr2;
    if (v.adsr1 & 0x80 != 0) {
      if (v.mode.index >= SnesEnvMode.decay.index) {
        env--;
        env -= env >> 8;
        rate = envData & 0x1F;
        if (v.mode == SnesEnvMode.decay) rate = (v.adsr1 >> 3 & 0x0E) + 0x10;
      } else {
        rate = (v.adsr1 & 0x0F) * 2 + 1;
        env += rate < 31 ? 0x20 : 0x400;
      }
    } else {
      envData = v.gain;
      final mode = envData >> 5;
      if (mode < 4) {
        env = envData * 0x10;
        rate = 31;
      } else {
        rate = envData & 0x1F;
        if (mode == 4) {
          env -= 0x20;
        } else if (mode < 6) {
          env--;
          env -= env >> 8;
        } else {
          env += 0x20;
          if (mode > 6 && v._hiddenEnv >= 0x600) env += 0x8 - 0x20;
        }
      }
    }
    if ((env >> 8) == (envData >> 5) && v.mode == SnesEnvMode.decay) {
      v.mode = SnesEnvMode.sustain;
    }
    v._hiddenEnv = env;
    if (env < 0 || env > 0x7FF) {
      env = env < 0 ? 0 : 0x7FF;
      if (v.mode == SnesEnvMode.attack) v.mode = SnesEnvMode.decay;
    }
    if (_fires(rate)) v.env = env;
  }

  /// Computes one 32 kHz output sample into [outLeft] / [outRight].
  void step() {
    if (--_counter < 0) _counter = 30720 - 1;
    if (_fires(flg & 0x1F)) {
      final fb = (_noise << 13) ^ (_noise << 14);
      _noise = (fb & 0x4000) ^ (_noise >> 1);
    }
    var mainL = 0, mainR = 0, echoL = 0, echoR = 0;
    var prev = 0;
    for (var i = 0; i < 8; i++) {
      final v = voices[i];
      final bit = 1 << i;
      if (v._konDelay > 0) {
        if (v._konDelay == 5) v._start();
        v._konDelay--;
        v.env = 0;
        v.output = 0;
        prev = 0;
        continue;
      }
      var p = v.pitch & 0x3FFF;
      if (pmon & bit != 0 && i > 0) p += ((prev >> 5) * p) >> 10;
      var out = v._interpolate();
      v._advance(p.clamp(0, 0x7FFF));
      if (non & bit != 0) out = (_noise * 2).toSigned(16);
      v.output = ((out * v.env) >> 11) & ~1;
      prev = v.output;
      if (flg & 0x80 != 0) {
        v.mode = SnesEnvMode.release;
        v.env = 0;
      }
      _envelope(v);
      final l = (v.output * v.volLeft) >> 7;
      final r = (v.output * v.volRight) >> 7;
      mainL = _clamp16(mainL + l);
      mainR = _clamp16(mainR + r);
      if (eon & bit != 0) {
        echoL = _clamp16(echoL + l);
        echoR = _clamp16(echoR + r);
      }
    }
    // Echo: read the delayed sample, run the FIR over the last 8.
    _histPos = (_histPos + 1) & 7;
    _histL[_histPos] = _echoL[_echoPos] >> 1;
    _histR[_histPos] = _echoR[_echoPos] >> 1;
    int firOut(Int32List h) {
      var s = 0;
      for (var k = 0; k < 7; k++) {
        s += (h[(_histPos + 1 + k) & 7] * fir[k]) >> 6; // oldest first
      }
      s = s.toSigned(16);
      s += ((h[_histPos] * fir[7]) >> 6).toSigned(16);
      return _clamp16(s) & ~1;
    }

    final inL = firOut(_histL), inR = firOut(_histR);
    int mix(int main, int mvol, int echo, int evol) => _clamp16(
      ((main * mvol) >> 7).toSigned(16) + ((echo * evol) >> 7).toSigned(16),
    );
    outLeft = mix(mainL, mainLeft, inL, echoLeft);
    outRight = mix(mainR, mainRight, inR, echoRight);
    if (flg & 0x40 != 0) outLeft = outRight = 0;
    if (flg & 0x20 == 0) {
      _echoL[_echoPos] =
          _clamp16(echoL + ((inL * echoFeedback) >> 7).toSigned(16)) & ~1;
      _echoR[_echoPos] =
          _clamp16(echoR + ((inR * echoFeedback) >> 7).toSigned(16)) & ~1;
    }
    if (_echoPos == 0) _echoLen = math.max(1, (echoDelay & 15) * 512);
    if (++_echoPos >= _echoLen) _echoPos = 0;
  }

  /// Picks the noise rate (FLG bits 0-4) nearest to [hz] (noise clock).
  static int noiseRateFor(double hz) {
    var best = 1;
    for (var r = 1; r < 32; r++) {
      if ((math.log(snesRate / snesCounterRates[r] / hz)).abs() <
          (math.log(snesRate / snesCounterRates[best] / hz)).abs()) {
        best = r;
      }
    }
    return best;
  }

  /// P register for [hz] with a sample of [samplesPerCycle].
  static int pitchFor(double hz, double samplesPerCycle) =>
      (hz * samplesPerCycle * 4096 / snesRate).round().clamp(0, 0x3FFF);

  /// Playback rate (samples per second) for P register [p].
  static double rateFor(int p) => snesRate * p / 4096;
}

/// An instrument: sample, envelope registers, echo and noise use.
class SnesInstrument {
  const SnesInstrument({
    required this.sample,
    this.adsr1 = 0xAE,
    this.adsr2 = 0xC0,
    this.gain = 0,
    this.echo = false,
    this.noise = false,
  });

  final BrrSample sample;
  final int adsr1, adsr2, gain;
  final bool echo, noise;
}

List<int> _cycle16(double Function(double p) f) => [
  for (var i = 0; i < 32; i++) (f(i / 32).clamp(-1.0, 1.0) * 20000).round(),
];

double _harmonics(double p, int n, double Function(int k) amp) {
  var s = 0.0;
  for (var k = 1; k <= n; k++) {
    s += amp(k) * math.sin(2 * math.pi * k * p);
  }
  return s;
}

BrrSample _loop(double Function(double p) f) =>
    BrrSample.encode(_cycle16(f), loopStart: 0);

/// Designed instruments (single-cycle loops BRR-encoded at start-up).
final Map<String, SnesInstrument> snesInstruments = () {
  final lead = _loop((p) => 0.62 * _harmonics(p, 8, (k) => 1 / k));
  final strings = _loop(
    (p) => 0.7 * _harmonics(p, 6, (k) => (k.isOdd ? 1 : 0.6) / k),
  );
  final square = _loop(
    (p) => 0.8 * _harmonics(p, 9, (k) => k.isOdd ? 1 / k : 0),
  );
  final bass = _loop(
    (p) => 0.75 * math.sin(2 * math.pi * p) + 0.25 * math.sin(4 * math.pi * p),
  );
  return {
    'lead': SnesInstrument(sample: lead),
    'strings': SnesInstrument(sample: strings, adsr1: 0x88, adsr2: 0xE0),
    'pluck': SnesInstrument(sample: square, adsr1: 0xCF, adsr2: 0x4A),
    'bass': SnesInstrument(sample: bass),
    'echo': SnesInstrument(sample: lead, echo: true),
    'noise': SnesInstrument(sample: lead, noise: true),
  };
}();

/// Default echo settings for patches that use it: 64 ms, a soft low-pass
/// FIR (taps sum to 64 = unity) and moderate feedback.
void snesDefaultEcho(SnesDsp dsp) {
  dsp
    ..echoDelay = 4
    ..echoFeedback = 0x48
    ..echoLeft = 0x30
    ..echoRight = 0x30
    ..flg = dsp.flg & ~0x20;
  dsp.fir.setAll(0, [0, 4, 8, 12, 16, 12, 8, 4]);
}

/// Driver logic shared by the single voice and the 8-voice machine.
class _SnesChannelDriver {
  SnesInstrument? inst;
  bool gate = false;

  void latch(
    SnesDsp dsp,
    int i,
    SnesInstrument instrument,
    double hz,
    double level,
  ) {
    final v = dsp.voices[i];
    final bit = 1 << i;
    if (!identical(inst, instrument)) {
      inst = instrument;
      v
        ..sample = instrument.sample
        ..adsr1 = instrument.adsr1
        ..adsr2 = instrument.adsr2
        ..gain = instrument.gain;
      dsp.eon = instrument.echo ? dsp.eon | bit : dsp.eon & ~bit;
      dsp.non = instrument.noise ? dsp.non | bit : dsp.non & ~bit;
    }
    if (instrument.noise) {
      dsp.flg = (dsp.flg & ~0x1F) | SnesDsp.noiseRateFor(hz * 8);
    }
    v.pitch = SnesDsp.pitchFor(hz, instrument.sample.samplesPerCycle);
    final g = level > 0.02;
    if (g) {
      final vol = (level * 127).round().clamp(0, 127);
      v
        ..volLeft = vol
        ..volRight = vol;
    }
    if (g && !gate) v.keyOn();
    if (!g && gate) v.keyOff();
    gate = g;
  }
}

/// One SNES sound: a private S-DSP playing voice 0.
class SnesVoice extends ChipVoice {
  SnesVoice(super.sampleRate, this.instrument)
    : _resampler = NativeRateResampler(snesRate, sampleRate) {
    if (instrument.echo) snesDefaultEcho(dsp);
  }

  final SnesInstrument instrument;
  final SnesDsp dsp = SnesDsp();
  final NativeRateResampler _resampler;
  final _driver = _SnesChannelDriver();

  @override
  void latch(double hz, double level, double timbre) =>
      _driver.latch(dsp, 0, instrument, hz, level);

  @override
  double next() => _resampler.next(() {
    dsp.step();
    return (dsp.outLeft + dsp.outRight) / 65536;
  });
}

/// The 8-voice S-DSP with its shared echo and noise.
class SnesMachine extends SharedChipMachine {
  SnesMachine(super.chip, super.sampleRate)
    : _resampler = NativeRateResampler(snesRate, sampleRate) {
    snesDefaultEcho(dsp);
  }

  final SnesDsp dsp = SnesDsp();
  final NativeRateResampler _resampler;
  final _drivers = List.generate(8, (_) => _SnesChannelDriver());
  final _custom = List<SnesInstrument?>.filled(8, null);

  /// Gives [channel] an instrument of its own (e.g. a BRR-encoded WAV).
  void setInstrument(int channel, SnesInstrument instrument) =>
      _custom[channel] = instrument;

  @override
  void patchChanged(int channel) => _custom[channel] = null;

  @override
  void latch(int channel, double hz, double level, double timbre) {
    final inst =
        _custom[channel] ??
        snesInstruments[patchOf(channel)] ??
        snesInstruments['lead']!;
    _drivers[channel].latch(dsp, channel, inst, hz, level);
  }

  @override
  void nextRaw() {
    final (l, r) = _resampler.nextStereo(
      dsp.step,
      () => dsp.outLeft / 32768,
      () => dsp.outRight / 32768,
    );
    rawLeft = l;
    rawRight = r;
  }
}
