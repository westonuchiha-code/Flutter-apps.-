// Yamaha YM3812 (OPL2: AdLib, Sound Blaster) with the YM3014B DAC.
// Distinct from FmVoice (the Genesis' 4-operator OPN2).
// Sources: Yamaha YM3812 application manual; Matthew Gambrell and Olli
// Niemitalo's "OPLx decapsulated" (log-sin and exp ROMs, derived from the
// die); the envelope/phase timing as reverse-engineered for Nuked-OPL3.
//  * Runs at clock / 72 = 49716 Hz. 18 operators make 9 two-operator
//    channels; rhythm mode turns channels 7-9 into bass drum, snare, tom,
//    top cymbal and hi-hat (snare/hi-hat and tom/cymbal share pitches).
//  * Pitch: 10-bit F-number + 3-bit block,
//    f = fnum * 49716 / 2^(20 - block); operator multipliers
//    1/2, 1, 2 .. 10, 10, 12, 12, 15, 15.
//  * Waves (need register 1 bit 5): sine, half-sine, abs-sine, quarter.
//    Operators are computed in the log domain: logsin ROM + attenuation,
//    then the exp ROM (2^-x), giving 13-bit outputs.
//  * Envelope: 9-bit attenuation (0.1875 dB steps), rates 0-15 plus key
//    scaling, sustain level in 3 dB steps, total level in 0.75 dB steps,
//    key scale level 0 / 1.5 / 3 / 6 dB per octave, tremolo and vibrato.
//  * Channels are summed and clamped to 16 bits (as the chip does), then
//    the YM3014B floating-point DAC keeps a 10-bit mantissa.
import 'dart:math' as math;
import 'dart:typed_data';

import '../chips.dart';
import '../machine.dart';

const opl2Clock = 3579545.0;
const opl2Rate = opl2Clock / 72;

/// Log-sin ROM (quarter wave): -log2(sin) in 4.8 fixed point.
final Uint16List opl2LogSin = Uint16List.fromList([
  for (var i = 0; i < 256; i++)
    (-math.log(math.sin((i + 0.5) * math.pi / 512)) / math.ln2 * 256).round(),
]);

/// Exp ROM: 2^-x mantissas (1024..2042).
final Uint16List opl2Exp = Uint16List.fromList([
  for (var i = 0; i < 256; i++) (2048 * math.pow(2, -(i + 1) / 256)).round(),
]);

const _mt = [1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30];
const _kslRom = [0, 32, 40, 45, 48, 51, 53, 55, 56, 58, 59, 60, 61, 62, 63, 64];
const _kslShift = [8, 1, 2, 0];
const _egIncStep = [
  [0, 0, 0, 0],
  [1, 0, 0, 0],
  [1, 0, 1, 0],
  [1, 1, 1, 0],
];

/// Register offset (0x00-0x15) of each of the 18 operator slots.
const opl2SlotOffset = [
  0, 1, 2, 3, 4, 5, 8, 9, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, //
];

/// Modulator slot of each channel (the carrier is 3 slots later).
const opl2ChannelSlot = [0, 1, 2, 6, 7, 8, 12, 13, 14];

const _attack = 0, _decay = 1, _sustain = 2, _release = 3;

class _Slot {
  _Slot(this.num);
  final int num;
  late _Channel ch;
  int mult = 0, ksr = 0, egt = 0, vib = 0, am = 0;
  int ksl = 0, tl = 0, ar = 0, dr = 0, sl = 0, rr = 0, wf = 0;
  int key = 0;
  int egRout = 0x1ff, egOut = 0x1ff, egGen = _release, egKsl = 0;
  int phase = 0, phaseOut = 0;
  bool pgReset = false;
  int out = 0, prout = 0, fbmod = 0;
  int modIn = 0;
}

class _Channel {
  _Channel(this.num);
  final int num;
  late _Slot mod, car;
  int fnum = 0, block = 0, fb = 0, con = 0, ksv = 0;
}

/// The whole OPL2, written through its registers like on a sound card.
class Opl2 {
  Opl2() {
    for (var c = 0; c < 9; c++) {
      final ch = channels[c];
      ch.mod = slots[opl2ChannelSlot[c]]..ch = ch;
      ch.car = slots[opl2ChannelSlot[c] + 3]..ch = ch;
    }
  }

  final slots = List.generate(18, _Slot.new);
  final channels = List.generate(9, _Channel.new);
  final Uint8List regs = Uint8List(256);

  bool _wse = false;
  int _nts = 0;
  int _rhy = 0;
  int _tremShift = 4, _vibShift = 1;
  int _noise = 1;
  int _timer = 0, _tremPos = 0, _trem = 0, _vibPos = 0;
  int _egTimer = 0, _egState = 0, _egAdd = 0, _egTimerLo = 0;
  bool _egTimerRem = false;
  int _hhB2 = 0, _hhB3 = 0, _hhB7 = 0, _hhB8 = 0, _tcB3 = 0, _tcB5 = 0;

  bool get rhythmMode => _rhy & 0x20 != 0;

  /// Frequency of F-number [fnum] in [block] (multiplier 1).
  static double hzFor(int fnum, int block) =>
      fnum * opl2Rate / (1 << (20 - block));

  /// The F-number and block that play [hz] (the lowest block that fits,
  /// for the finest steps).
  static (int fnum, int block) fnumFor(double hz) {
    for (var block = 0; block < 8; block++) {
      final fnum = (hz * (1 << (20 - block)) / opl2Rate).round();
      if (fnum < 1024) return (fnum, block);
    }
    return (1023, 7);
  }

  /// Total level register value for a 0-1 loudness (0.75 dB steps).
  static int tlFor(double level) {
    if (level <= 0) return 63;
    return (-20 * math.log(level) / math.ln10 / 0.75).round().clamp(0, 63);
  }

  void _updateKsl(_Slot s) {
    final ksl = (_kslRom[s.ch.fnum >> 6] << 2) - ((8 - s.ch.block) << 5);
    s.egKsl = ksl < 0 ? 0 : ksl;
  }

  void _updateFreq(_Channel ch) {
    ch.ksv = (ch.block << 1) | ((ch.fnum >> (9 - _nts)) & 1);
    _updateKsl(ch.mod);
    _updateKsl(ch.car);
  }

  void _keyOn(_Slot s, int type) => s.key |= type;
  void _keyOff(_Slot s, int type) => s.key &= ~type;

  /// Writes register [reg] (0x00-0xF5) with [v].
  void write(int reg, int v) {
    reg &= 0xff;
    v &= 0xff;
    regs[reg] = v;
    final group = reg & 0xE0;
    final off = reg & 0x1F;
    _Slot? slot() {
      if (off > 0x15) return null;
      final i = opl2SlotOffset.indexOf(off);
      return i < 0 ? null : slots[i];
    }

    switch (group) {
      case 0x00:
        if (reg == 0x01) _wse = v & 0x20 != 0;
        if (reg == 0x08) {
          _nts = (v >> 6) & 1;
          for (final c in channels) {
            _updateFreq(c);
          }
        }
      case 0x20:
        final s = slot();
        if (s == null) return;
        s
          ..am = (v >> 7) & 1
          ..vib = (v >> 6) & 1
          ..egt = (v >> 5) & 1
          ..ksr = (v >> 4) & 1
          ..mult = v & 15;
      case 0x40:
        final s = slot();
        if (s == null) return;
        s
          ..ksl = (v >> 6) & 3
          ..tl = v & 63;
        _updateKsl(s);
      case 0x60:
        final s = slot();
        if (s == null) return;
        s
          ..ar = v >> 4
          ..dr = v & 15;
      case 0x80:
        final s = slot();
        if (s == null) return;
        s
          ..sl = (v >> 4) == 15 ? 0x1f : v >> 4
          ..rr = v & 15;
      case 0xE0:
        slot()?.wf = v & 3;
      case 0xA0:
        if (reg == 0xBD) {
          _writeRhythm(v);
        } else if (off <= 8) {
          final ch = channels[off];
          ch.fnum = (ch.fnum & 0x300) | v;
          _updateFreq(ch);
        } else if (off >= 0x10 && off <= 0x18) {
          final ch = channels[off - 0x10];
          ch
            ..fnum = (ch.fnum & 0xff) | ((v & 3) << 8)
            ..block = (v >> 2) & 7;
          _updateFreq(ch);
          if (v & 0x20 != 0) {
            _keyOn(ch.mod, 1);
            _keyOn(ch.car, 1);
          } else {
            _keyOff(ch.mod, 1);
            _keyOff(ch.car, 1);
          }
        }
      case 0xC0:
        if (off <= 8) {
          channels[off]
            ..fb = (v >> 1) & 7
            ..con = v & 1;
        }
    }
  }

  void _writeRhythm(int v) {
    _tremShift = (((v >> 7) ^ 1) << 1) + 2;
    _vibShift = ((v >> 6) & 1) ^ 1;
    _rhy = v & 0x3f;
    final ch6 = channels[6], ch7 = channels[7], ch8 = channels[8];
    void drum(_Slot s, int bit) =>
        rhythmMode && _rhy & bit != 0 ? _keyOn(s, 2) : _keyOff(s, 2);
    drum(ch7.mod, 0x01); // hi-hat
    drum(ch8.car, 0x02); // top cymbal
    drum(ch8.mod, 0x04); // tom
    drum(ch7.car, 0x08); // snare
    drum(ch6.mod, 0x10); // bass drum (both operators)
    drum(ch6.car, 0x10);
  }

  static int _calcExp(int level) {
    if (level > 0x1fff) level = 0x1fff;
    return (opl2Exp[level & 0xff] << 1) >> (level >> 8);
  }

  int _sin(int wf, int phase, int env) {
    phase &= 0x3ff;
    int out;
    var neg = false;
    final mirrored = phase & 0x100 != 0
        ? opl2LogSin[(phase & 0xff) ^ 0xff]
        : opl2LogSin[phase & 0xff];
    switch (wf) {
      case 1:
        out = phase & 0x200 != 0 ? 0x1000 : mirrored;
      case 2:
        out = mirrored;
      case 3:
        out = phase & 0x100 != 0 ? 0x1000 : opl2LogSin[phase & 0xff];
      default:
        neg = phase & 0x200 != 0;
        out = mirrored;
    }
    final v = _calcExp(out + (env << 3));
    return neg ? ~v : v;
  }

  void _envelope(_Slot s) {
    s.egOut =
        s.egRout +
        (s.tl << 2) +
        (s.egKsl >> _kslShift[s.ksl]) +
        (s.am != 0 ? _trem : 0);
    var reset = false;
    var regRate = 0;
    if (s.key != 0 && s.egGen == _release) {
      reset = true;
      regRate = s.ar;
    } else {
      switch (s.egGen) {
        case _attack:
          regRate = s.ar;
        case _decay:
          regRate = s.dr;
        case _sustain:
          if (s.egt == 0) regRate = s.rr;
        default:
          regRate = s.rr;
      }
    }
    s.pgReset = reset;
    final ks = s.ch.ksv >> ((s.ksr ^ 1) << 1);
    final nonzero = regRate != 0;
    final rate = ks + (regRate << 2);
    var rateHi = rate >> 2;
    final rateLo = rate & 3;
    if (rateHi & 0x10 != 0) rateHi = 0x0f;
    final egShift = rateHi + _egAdd;
    var shift = 0;
    if (nonzero) {
      if (rateHi < 12) {
        if (_egState != 0) {
          switch (egShift) {
            case 12:
              shift = 1;
            case 13:
              shift = (rateLo >> 1) & 1;
            case 14:
              shift = rateLo & 1;
          }
        }
      } else {
        shift = (rateHi & 3) + _egIncStep[rateLo][_egTimerLo];
        if (shift & 4 != 0) shift = 3;
        if (shift == 0) shift = _egState;
      }
    }
    var rout = s.egRout;
    var inc = 0;
    if (reset && rateHi == 0x0f) rout = 0; // instant attack
    final off = (s.egRout & 0x1f8) == 0x1f8;
    if (s.egGen != _attack && !reset && off) rout = 0x1ff;
    switch (s.egGen) {
      case _attack:
        if (s.egRout == 0) {
          s.egGen = _decay;
        } else if (s.key != 0 && shift > 0 && rateHi != 0x0f) {
          inc = ~s.egRout >> (4 - shift);
        }
      case _decay:
        if ((s.egRout >> 4) == s.sl) {
          s.egGen = _sustain;
        } else if (!off && !reset && shift > 0) {
          inc = 1 << (shift - 1);
        }
      default:
        if (!off && !reset && shift > 0) inc = 1 << (shift - 1);
    }
    s.egRout = (rout + inc) & 0x1ff;
    if (reset) s.egGen = _attack;
    if (s.key == 0) s.egGen = _release;
  }

  void _phase(_Slot s) {
    var fnum = s.ch.fnum;
    if (s.vib != 0) {
      var range = (fnum >> 7) & 7;
      if (_vibPos & 3 == 0) {
        range = 0;
      } else if (_vibPos & 1 != 0) {
        range >>= 1;
      }
      range >>= _vibShift;
      if (_vibPos & 4 != 0) range = -range;
      fnum += range;
    }
    final base = (fnum << s.ch.block) >> 1;
    final phase = (s.phase >> 9) & 0x3ff;
    if (s.pgReset) s.phase = 0;
    s.phase = (s.phase + ((base * _mt[s.mult]) >> 1)) & 0x7ffff;
    s.phaseOut = phase;
    final noise = _noise;
    if (s.num == 13) {
      _hhB2 = (phase >> 2) & 1;
      _hhB3 = (phase >> 3) & 1;
      _hhB7 = (phase >> 7) & 1;
      _hhB8 = (phase >> 8) & 1;
    }
    if (s.num == 17 && rhythmMode) {
      _tcB3 = (phase >> 3) & 1;
      _tcB5 = (phase >> 5) & 1;
    }
    if (rhythmMode) {
      final rmXor = (_hhB2 ^ _hhB7) | (_hhB3 ^ _tcB5) | (_tcB3 ^ _tcB5);
      switch (s.num) {
        case 13: // hi-hat
          s.phaseOut =
              (rmXor << 9) | ((rmXor ^ (noise & 1)) != 0 ? 0xd0 : 0x34);
        case 16: // snare
          s.phaseOut = (_hhB8 << 9) | ((_hhB8 ^ (noise & 1)) << 8);
        case 17: // top cymbal
          s.phaseOut = (rmXor << 9) | 0x80;
      }
    }
    final bit = ((noise >> 14) ^ noise) & 1;
    _noise = (noise >> 1) | (bit << 22);
  }

  /// Computes one sample at [opl2Rate]: the DAC's 16-bit value.
  int generate() {
    final rhythm = rhythmMode;
    for (final s in slots) {
      final ch = s.ch;
      // Feedback (from this operator's previous two outputs).
      s.fbmod = ch.fb != 0 ? (s.prout + s.out) >> (9 - ch.fb) : 0;
      s.prout = s.out;
      // Modulation input: feedback for the modulator, the modulator's new
      // output for the carrier (FM connection), nothing for rhythm 8 and 9.
      if (rhythm && ch.num >= 7) {
        s.modIn = 0;
      } else if (identical(ch.mod, s)) {
        s.modIn = s.fbmod;
      } else {
        s.modIn = ch.con == 0 ? ch.mod.out : 0;
      }
      _envelope(s);
      _phase(s);
      if (s.key == 0 && s.egGen == _release && s.egRout == 0x1ff) {
        s.out = 0;
      } else {
        s.out = _sin(_wse ? s.wf : 0, s.phaseOut + s.modIn, s.egOut);
      }
    }
    var mix = 0;
    for (final ch in channels) {
      if (rhythm && ch.num == 6) {
        mix += ch.car.out * 2;
      } else if (rhythm && ch.num >= 7) {
        mix += (ch.mod.out + ch.car.out) * 2;
      } else if (ch.con == 0) {
        mix += ch.car.out;
      } else {
        mix += ch.mod.out + ch.car.out;
      }
    }
    _tick();
    return ym3014(mix.clamp(-32768, 32767));
  }

  void _tick() {
    if (_timer & 0x3f == 0x3f) _tremPos = (_tremPos + 1) % 210;
    _trem = (_tremPos < 105 ? _tremPos : 210 - _tremPos) >> _tremShift;
    if (_timer & 0x3ff == 0x3ff) _vibPos = (_vibPos + 1) & 7;
    _timer++;
    if (_egState != 0) {
      var shift = 0;
      while (shift < 13 && ((_egTimer >> shift) & 1) == 0) {
        shift++;
      }
      _egAdd = shift > 12 ? 0 : shift + 1;
      _egTimerLo = _egTimer & 3;
    }
    if (_egTimerRem || _egState != 0) {
      if (_egTimer == 0xfffffffff) {
        _egTimer = 0;
        _egTimerRem = true;
      } else {
        _egTimer++;
        _egTimerRem = false;
      }
    }
    _egState ^= 1;
  }

  /// The YM3014B DAC: a 10-bit mantissa with a 3-bit exponent, so loud
  /// samples lose their low bits.
  static int ym3014(int v) {
    var m = v;
    var shift = 0;
    while ((m > 511 || m < -512) && shift < 6) {
      m >>= 1;
      shift++;
    }
    return m << shift;
  }

  // -- Helpers for drivers ---------------------------------------------------

  void writeOperator(int slot, Opl2Operator op, {int? tl}) {
    final o = opl2SlotOffset[slot];
    write(0x20 + o, op.character);
    write(0x40 + o, tl == null ? op.level : (op.level & 0xC0) | tl);
    write(0x60 + o, op.attackDecay);
    write(0x80 + o, op.sustainRelease);
    write(0xE0 + o, op.wave);
  }

  /// Sets [channel]'s instrument; [level] and [timbre] (0-1) adjust the
  /// carrier and modulator total levels like a driver's volume/brightness.
  void writeInstrument(
    int channel,
    Opl2Instrument inst, {
    double level = 1,
    double timbre = 0.5,
  }) {
    final additive = inst.feedbackConnection & 1 != 0;
    final vol = tlFor(level);
    final bright = ((0.5 - timbre) * 24).round();
    final modTl = (inst.modulator.level & 63) + (additive ? vol : bright);
    final carTl = (inst.carrier.level & 63) + vol;
    writeOperator(
      opl2ChannelSlot[channel],
      inst.modulator,
      tl: modTl.clamp(0, 63),
    );
    writeOperator(
      opl2ChannelSlot[channel] + 3,
      inst.carrier,
      tl: carTl.clamp(0, 63),
    );
    write(0xC0 + channel, inst.feedbackConnection);
  }

  /// Sets [channel]'s pitch and key.
  void writeFrequency(int channel, double hz, {required bool key}) {
    final (fnum, block) = fnumFor(hz);
    write(0xA0 + channel, fnum & 0xff);
    write(0xB0 + channel, (key ? 0x20 : 0) | (block << 2) | (fnum >> 8));
  }
}

/// One operator's five register bytes (0x20, 0x40, 0x60, 0x80, 0xE0).
class Opl2Operator {
  const Opl2Operator(
    this.character,
    this.level,
    this.attackDecay,
    this.sustainRelease, [
    this.wave = 0,
  ]);

  /// AM, vibrato, sustain (EG type), KSR, multiplier.
  final int character;

  /// KSL (2 bits) and total level (6 bits).
  final int level;
  final int attackDecay;
  final int sustainRelease;
  final int wave;
}

/// A two-operator instrument (the AdLib .SBI layout).
class Opl2Instrument {
  const Opl2Instrument(this.modulator, this.carrier, this.feedbackConnection);

  /// From the 11 instrument bytes of an .SBI file (offset 0x24).
  factory Opl2Instrument.fromSbi(List<int> b) => Opl2Instrument(
    Opl2Operator(b[0], b[2], b[4], b[6], b[8]),
    Opl2Operator(b[1], b[3], b[5], b[7], b[9]),
    b[10],
  );

  final Opl2Operator modulator, carrier;

  /// Register 0xC0: feedback (bits 1-3) and connection (bit 0: additive).
  final int feedbackConnection;
}

/// Designed instruments (original settings, not copied from a bank).
const opl2Instruments = {
  'piano': Opl2Instrument(
    Opl2Operator(0x01, 0x51, 0xF2, 0x53),
    Opl2Operator(0x01, 0x00, 0xF2, 0x63),
    0x06,
  ),
  'organ': Opl2Instrument(
    Opl2Operator(0x22, 0x06, 0xF0, 0x07),
    Opl2Operator(0x21, 0x00, 0xF0, 0x07),
    0x01,
  ),
  'brass': Opl2Instrument(
    Opl2Operator(0x21, 0x16, 0x72, 0x24),
    Opl2Operator(0x21, 0x00, 0x63, 0x26),
    0x0C,
  ),
  'bass': Opl2Instrument(
    Opl2Operator(0x21, 0x1A, 0xF4, 0x46, 1),
    Opl2Operator(0x21, 0x00, 0xF3, 0x37),
    0x0A,
  ),
  'lead': Opl2Instrument(
    Opl2Operator(0x22, 0x18, 0xF1, 0x16, 2),
    Opl2Operator(0x21, 0x00, 0xF1, 0x16),
    0x0E,
  ),
  'bell': Opl2Instrument(
    Opl2Operator(0x07, 0x1C, 0xF3, 0x35),
    Opl2Operator(0x01, 0x00, 0xF1, 0x31),
    0x00,
  ),
};

enum Opl2Drum { bass, snare, tom, cymbal, hihat }

/// Designed rhythm-mode operators. They hold at their sustain level while
/// the key is down, so a held note keeps ringing.
const opl2DrumBass = Opl2Instrument(
  Opl2Operator(0x21, 0x10, 0xF6, 0x47),
  Opl2Operator(0x21, 0x00, 0xF6, 0x47),
  0x08,
);
const opl2DrumOperators = {
  Opl2Drum.snare: Opl2Operator(0x21, 0x00, 0xF7, 0x37),
  Opl2Drum.tom: Opl2Operator(0x21, 0x00, 0xF5, 0x36),
  Opl2Drum.cymbal: Opl2Operator(0x21, 0x00, 0xF6, 0x45),
  Opl2Drum.hihat: Opl2Operator(0x21, 0x00, 0xF8, 0x47),
};

/// Patch id of each drum.
const opl2DrumIds = {
  'bd': Opl2Drum.bass,
  'sd': Opl2Drum.snare,
  'tom': Opl2Drum.tom,
  'cym': Opl2Drum.cymbal,
  'hh': Opl2Drum.hihat,
};

/// BD register bit of each drum.
const _drumBits = {
  Opl2Drum.hihat: 0x01,
  Opl2Drum.cymbal: 0x02,
  Opl2Drum.tom: 0x04,
  Opl2Drum.snare: 0x08,
  Opl2Drum.bass: 0x10,
};

/// Slot and pitch channel of each single-operator drum.
const _drumSlot = {
  Opl2Drum.hihat: 13,
  Opl2Drum.snare: 16,
  Opl2Drum.tom: 14,
  Opl2Drum.cymbal: 17,
};
const _drumChannel = {
  Opl2Drum.bass: 6,
  Opl2Drum.snare: 7,
  Opl2Drum.hihat: 7,
  Opl2Drum.tom: 8,
  Opl2Drum.cymbal: 8,
};

/// Drives one melodic channel or drum of an [Opl2], like a sound driver:
/// instrument + level/brightness, F-number/block and the key.
void opl2Play(
  Opl2 chip,
  String patchId,
  int channel,
  double hz,
  double level,
  double timbre, {
  required bool key,
  required void Function(int bit, bool on) setDrumKey,
}) {
  final drum = opl2DrumIds[patchId];
  if (drum == null) {
    chip.writeInstrument(
      channel,
      opl2Instruments[patchId] ?? opl2Instruments['piano']!,
      level: level,
      timbre: timbre,
    );
    chip.writeFrequency(channel, hz, key: key);
    return;
  }
  final ch = _drumChannel[drum]!;
  if (drum == Opl2Drum.bass) {
    chip.writeInstrument(6, opl2DrumBass, level: level, timbre: timbre);
  } else {
    final op = opl2DrumOperators[drum]!;
    chip.writeOperator(
      _drumSlot[drum]!,
      op,
      tl: ((op.level & 63) + Opl2.tlFor(level)).clamp(0, 63),
    );
  }
  chip.writeFrequency(ch, hz, key: false);
  setDrumKey(_drumBits[drum]!, key);
}

/// One OPL2 sound: a private chip playing channel 1 (or a drum).
class Opl2Voice extends ChipVoice {
  Opl2Voice(super.sampleRate, this.patchId)
    : _resampler = NativeRateResampler(opl2Rate, sampleRate) {
    chip.write(0x01, 0x20); // enable the waveform select
    if (opl2DrumIds.containsKey(patchId)) chip.write(0xBD, 0x20);
  }

  final String patchId;
  final Opl2 chip = Opl2();
  final NativeRateResampler _resampler;
  int _bd = 0x20;
  double _held = 1;

  @override
  void latch(double hz, double level, double timbre) {
    final key = level > 0.02;
    // While released, keep the last level (the release fades from it).
    if (key) _held = level;
    opl2Play(
      chip,
      patchId,
      0,
      hz,
      _held,
      timbre,
      key: key,
      setDrumKey: (bit, on) {
        _bd = on ? _bd | bit : _bd & ~bit;
        chip.write(0xBD, _bd);
      },
    );
  }

  @override
  double next() => _resampler.next(() => chip.generate() / 8192);
}

/// The 9-channel OPL2 (or 6 channels + 5 drums in rhythm mode).
class Opl2Machine extends SharedChipMachine {
  Opl2Machine(super.chip, super.sampleRate, {this.rhythm = false})
    : _resampler = NativeRateResampler(opl2Rate, sampleRate) {
    opl2.write(0x01, 0x20);
    if (rhythm) opl2.write(0xBD, _bd);
  }

  final bool rhythm;
  final Opl2 opl2 = Opl2();
  final NativeRateResampler _resampler;
  late int _bd = rhythm ? 0x20 : 0;
  late final _held = List<double>.filled(channelCount, 1);

  @override
  void latch(int channel, double hz, double level, double timbre) {
    final key = level > 0.02;
    if (key) _held[channel] = level;
    opl2Play(
      opl2,
      patchOf(channel),
      channel < 9 ? channel : 0,
      hz,
      _held[channel],
      timbre,
      key: key,
      setDrumKey: (bit, on) {
        _bd = on ? _bd | bit : _bd & ~bit;
        opl2.write(0xBD, _bd);
      },
    );
  }

  @override
  void nextRaw() {
    rawLeft = rawRight = _resampler.next(() => opl2.generate() / 32768);
  }
}
