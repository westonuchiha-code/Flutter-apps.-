import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_synth/chip_synth.dart';
import 'package:test/test.dart';

const sr = 48000.0;

/// Mono render of one catalog sound through the engine.
Float32List render(String chip, String patch, double hz, {double s = 0.4}) {
  final e = SynthEngine(sr)
    ..configure(SoundSpec(chipId: chip, patchId: patch))
    ..setControls(hz, 1, 0.5);
  final out = Float32List((sr * s).toInt() * 2);
  e.render(out, out.length ~/ 2);
  return out;
}

/// Dominant period (samples) of the left channel, by autocorrelation.
double periodOf(Float32List stereo, {int minLag = 20, int maxLag = 1200}) {
  final n = stereo.length ~/ 2;
  final x = [for (var i = 0; i < n; i++) stereo[i * 2]];
  final start = n ~/ 4;
  final corr = Float64List(maxLag);
  var best = 0.0;
  for (var lag = minLag; lag < maxLag; lag++) {
    var c = 0.0;
    for (var i = start; i < n - maxLag; i++) {
      c += x[i] * x[i + lag];
    }
    corr[lag] = c;
    best = math.max(best, c);
  }
  for (var lag = minLag + 1; lag < maxLag - 1; lag++) {
    if (corr[lag] >= 0.9 * best &&
        corr[lag] >= corr[lag - 1] &&
        corr[lag] >= corr[lag + 1]) {
      // Refine with a parabola through the peak.
      final a = corr[lag - 1], b = corr[lag], c = corr[lag + 1];
      final d = a - 2 * b + c;
      return lag + (d == 0 ? 0 : 0.5 * (a - c) / d);
    }
  }
  return minLag.toDouble();
}

/// Raw sub-sample values of a voice after latching it.
List<double> subs(ChipVoice v, int n) => [for (var i = 0; i < n; i++) v.sub()];

double db(double ratio) => 20 * math.log(ratio) / math.ln10;

void main() {
  group('VRC6', () {
    test('12-bit periods quantize like the hardware', () {
      expect(Vrc6Pulse.periodFor(440), 253);
      expect(Vrc6Pulse.hzFor(253), closeTo(1789773 / (16 * 254), 1e-9));
      expect(Vrc6Saw.periodFor(110), (1789773 / (14 * 110) - 1).round());
      final out = render('vrc6', 'pulse', 220);
      expect(
        periodOf(out),
        closeTo(sr / Vrc6Pulse.hzFor(Vrc6Pulse.periodFor(220)), 0.5),
      );
      final saw = render('vrc6', 'saw', 220);
      expect(
        periodOf(saw),
        closeTo(sr / Vrc6Saw.hzFor(Vrc6Saw.periodFor(220)), 0.5),
      );
    });

    test('8 duty steps and 16 linear volume steps', () {
      for (var d = 0; d < 8; d++) {
        final v = Vrc6Pulse(sr)
          ..period = 99
          ..duty = d
          ..volume = 15;
        final x = subs(v, 384000 ~/ 10);
        final high = x.where((s) => s > 0).length / x.length;
        expect(high, closeTo((d + 1) / 16, 0.01), reason: 'duty $d');
      }
      for (var vol = 0; vol < 16; vol++) {
        final v = Vrc6Pulse(sr)
          ..period = 99
          ..volume = vol;
        expect(subs(v, 4000).reduce(math.max), vol / 15);
      }
    });

    test('the saw has 7 steps and overflows above rate 42', () {
      final saw = Vrc6Saw(sr)
        ..period = 50
        ..rate = 42;
      final levels = subs(saw, 20000).map((v) => (v * 31).round()).toSet();
      expect(levels, {0, 5, 10, 15, 21, 26, 31});
      final dirt = Vrc6Saw(sr)
        ..period = 50
        ..rate = 50;
      final d = subs(dirt, 20000).map((v) => (v * 31).round()).toSet();
      // 0, 50 .. 250, then 300 wraps to 44: the last step drops to 5.
      expect(d, {0, 6, 12, 18, 25, 31, 5});
    });
  });

  group('SCC', () {
    test('period and volume follow the hardware', () {
      expect(SccVoice.hzFor(253), closeTo(3579545 / (32 * 254), 1e-9));
      final out = render('scc', 'wave', 440);
      expect(
        periodOf(out, maxLag: 300),
        closeTo(sr / SccVoice.hzFor(SccVoice.periodFor(440)), 0.5),
      );
      final v = SccVoice(sr)
        ..period = 100
        ..volume = 15;
      // (127 * 15) >> 4 = 119.
      expect(subs(v, 20000).reduce(math.max), closeTo(119 / 128, 1e-9));
      v.volume = 8;
      expect(subs(v, 20000).reduce(math.max), closeTo(63 / 128, 1e-9));
    });

    test('channels 4 and 5 share their wave on the SCC', () {
      final m = chipById('scc').machine(sr) as SccMachine;
      m.latch(4, 220, 1, 0.99); // writes the bell wave
      expect(m.voice(3).wave, m.voice(4).wave);
      expect(identical(m.voice(3).wave, m.voice(4).wave), isTrue);
      expect(identical(m.voice(2).wave, m.voice(3).wave), isFalse);
    });
  });

  group('PC Engine', () {
    test('1.5 dB volume steps, balance and frequency', () {
      for (var s = 0; s < 30; s++) {
        expect(
          db(hucAttenuation(s) / hucAttenuation(s + 1)),
          closeTo(1.505, 0.01),
        );
      }
      expect(hucAttenuation(31), 0);
      expect(HucVoice.hzFor(508), closeTo(3579545 / (32 * 508), 1e-9));
      final v = HucVoice(sr)
        ..volume = 31
        ..balanceLeft = 15
        ..balanceRight = 14;
      expect(v.gainLeft, 1);
      // Balance 14 -> scale 0x1D: 2 steps of 1.5 dB.
      expect(db(v.gainRight), closeTo(-3.01, 0.02));
      v.volume = 0;
      expect(subs(v, 1000).every((x) => x == 0), isTrue);
      final out = render('pce', 'wave', 440);
      expect(
        periodOf(out, maxLag: 300),
        closeTo(sr / HucVoice.hzFor(HucVoice.frequencyFor(440)), 0.5),
      );
    });

    test('noise only on channels 5 and 6; channel 2 modulates channel 1', () {
      final chip = chipById('pce');
      for (var i = 0; i < 6; i++) {
        expect(chip.channels[i].allows('noise'), i >= 4);
      }
      Float32List play(int lfo) {
        final m = chip.machine(sr) as HucMachine
          ..lfoMode = lfo
          ..lfoFrequency = 4;
        m.latch(0, 440, 1, 0);
        m.latch(1, 3, 0, 0.75); // channel 2 silent, used as the LFO
        final out = Float32List(9600 * 2);
        m.render(out, 9600);
        return out;
      }

      final plain = play(0), wobble = play(3);
      var diff = 0.0;
      for (var i = 0; i < plain.length; i++) {
        diff += (plain[i] - wobble[i]).abs();
      }
      expect(diff / plain.length, greaterThan(0.01));
    });
  });

  group('POKEY', () {
    test('poly counters are maximal length', () {
      for (final (bits, tap) in [(4, 1), (5, 2), (9, 5), (17, 5)]) {
        final p = pokeyPoly(bits, tap);
        expect(p.length, (1 << bits) - 1);
        // A maximal sequence has 2^(n-1) ones.
        expect(p.where((b) => b == 1).length, 1 << (bits - 1));
      }
    });

    test('divider formulas', () {
      expect(Pokey.hzFor(127), closeTo(1789790 / 28 / 256, 1e-9));
      expect(
        Pokey.hzFor(1000, fast: true, joined: true),
        closeTo(1789790 / (2 * 1007), 1e-9),
      );
      expect(Pokey.hzFor(10, fast: true), closeTo(1789790 / 28, 1e-9));
      final p = Pokey(sr * oversample)
        ..audf[0] = 71
        ..audc[0] = 0xAF;
      expect(p.periodOf(0), 28 * 72);
      p.audctl = 0x50;
      p.audf[1] = 2;
      expect(p.periodOf(1), (2 << 8 | 71) + 7);
      // Pure tone at 64 kHz: f = 63921 / (2 (N + 1)).
      final n = (pokey64k / (2 * 440) - 1).round();
      final out = render('pokey', 'pure', 440);
      expect(periodOf(out, maxLag: 300), closeTo(sr / Pokey.hzFor(n), 0.5));
    });

    test('volume-only mode and the high-pass flip-flop', () {
      final p = Pokey(sr * oversample)..audc[0] = 0x17;
      p.step();
      expect(p.output(0), 7);
      // Channel 1 high-passed by an identical channel 3: almost silent.
      final hp = Pokey(sr * oversample)
        ..audctl = 0x04
        ..audf[0] = 50
        ..audf[2] = 50
        ..audc[0] = 0xAF
        ..audc[2] = 0xA0;
      var on = 0;
      for (var i = 0; i < 20000; i++) {
        hp.step();
        if (hp.output(0) > 0) on++;
      }
      expect(on / 20000, lessThan(0.05));
    });
  });

  group('OPL2', () {
    test('log-sin and exp ROMs', () {
      expect(opl2LogSin[0], 2137);
      expect(opl2LogSin[255], 0);
      expect(opl2Exp[0], 2042);
      expect(opl2Exp[255], 1024);
    });

    test('F-number / block pitch', () {
      final (fnum, block) = Opl2.fnumFor(440);
      expect(fnum, lessThan(1024));
      expect(fnum, greaterThanOrEqualTo(512));
      expect(Opl2.hzFor(fnum, block), closeTo(440, 0.6));
      expect(Opl2.hzFor(fnum, block), fnum * opl2Rate / (1 << (20 - block)));
      final out = render('opl2', 'organ', 220);
      final (f2, b2) = Opl2.fnumFor(220);
      expect(periodOf(out), closeTo(sr / Opl2.hzFor(f2, b2), 0.5));
    });

    int peakOf(Opl2 chip) {
      var peak = 0;
      for (var i = 0; i < 20000; i++) {
        final v = chip.generate();
        if (i > 10000) peak = math.max(peak, v.abs());
      }
      return peak;
    }

    Opl2 sine(int tl, {int wave = 0}) => Opl2()
      ..write(0x01, 0x20)
      ..write(0x20, 0x21)
      ..write(0x40, 63) // modulator silent
      ..write(0x23, 0x21)
      ..write(0x43, tl)
      ..write(0x63, 0xF0)
      ..write(0x83, 0x00)
      ..write(0xE3, wave)
      ..write(0xA0, 0x44)
      ..write(0xB0, 0x20 | (4 << 2) | 1);

    test('total level steps are 0.75 dB; waveforms; 13-bit output', () {
      final full = peakOf(sine(0));
      expect(full, closeTo(4084, 8));
      expect(db(peakOf(sine(8)) / full), closeTo(-6, 0.2));
      expect(db(peakOf(sine(16)) / full), closeTo(-12, 0.3));
      // Half-sine never goes negative; abs-sine neither.
      for (final w in [1, 2, 3]) {
        final c = sine(0, wave: w);
        var min = 0;
        for (var i = 0; i < 5000; i++) {
          min = math.min(min, c.generate());
        }
        expect(min, greaterThanOrEqualTo(0), reason: 'wave $w');
      }
      expect(Opl2.ym3014(1001), 1000);
      expect(Opl2.ym3014(300), 300);
      expect(Opl2.ym3014(-32768), -32768);
    });

    test('rhythm mode: drums play and share pitch registers', () {
      final m = chipById('opl2drums').machine(sr) as Opl2Machine;
      m.latch(7, 400, 1, 0.5); // snare
      m.latch(10, 800, 1, 0.5); // hi-hat: same pitch register (channel 8)
      expect(m.opl2.regs[0xBD] & 0x29, 0x29);
      final out = Float32List(4800 * 2);
      m.render(out, 4800, filtered: false);
      expect(out.any((v) => v.abs() > 0.01), isTrue);
    });
  });

  group('Paula', () {
    test('period to rate, ProTracker table', () {
      expect(PaulaVoice.rateFor(428), closeTo(8287.14, 0.01));
      expect(protrackerPeriods.length, 36);
      expect(protrackerPeriods[12], 428);
      expect(PaulaVoice.periodFor(220, 32), (3546895 / (220 * 32)).round());
      final out = render('paula', 'square', 220);
      expect(
        periodOf(out),
        closeTo(sr * PaulaVoice.periodFor(220, 32) * 32 / paulaPalClock, 0.5),
      );
    });

    test('0-64 linear volume, hard-panned L R R L', () {
      final s = PaulaSample(
        Int8List.fromList(List.filled(64, 100)),
        loopLength: 64,
      );
      final v = PaulaVoice(sr, sample: s)
        ..period = 200
        ..trigger()
        ..volume = 64;
      expect(subs(v, 200).last, closeTo(100 / 128, 1e-9));
      v.volume = 16;
      expect(subs(v, 10).last, closeTo(100 / 128 / 4, 1e-9));
      final m = chipById('paula').machine(sr);
      for (final c in [0, 1, 2, 3]) {
        m.latch(c, 220, c == 0 ? 1 : 0, 0.5);
      }
      final out = Float32List(4800 * 2);
      m.render(out, 4800, filtered: false);
      var l = 0.0, r = 0.0;
      for (var i = 0; i < 4800; i++) {
        l += out[i * 2].abs();
        r += out[i * 2 + 1].abs();
      }
      expect(l, greaterThan(10));
      expect(r, 0);
    });
  });

  group('SNES', () {
    test('Gaussian table', () {
      expect(snesGauss.length, 512);
      expect(snesGauss[0], 0);
      expect(snesGauss[255], 370);
      expect(snesGauss[256], 374);
      expect(snesGauss[511], 1305);
      for (var o = 0; o < 256; o++) {
        final sum =
            snesGauss[255 - o] +
            snesGauss[511 - o] +
            snesGauss[256 + o] +
            snesGauss[o];
        expect(sum, inInclusiveRange(2047, 2049));
      }
    });

    test('BRR round trip', () {
      final rnd = math.Random(7);
      final pcm = [
        for (var i = 0; i < 4096; i++)
          (12000 * math.sin(i * 0.05) +
                  6000 * math.sin(i * 0.31) +
                  1500 * (rnd.nextDouble() * 2 - 1))
              .round(),
      ];
      final brr = BrrSample.encode(pcm);
      expect(brr.blocks, 4096 ~/ 16 + 1); // + silent END block
      expect(brr.data[(brr.blocks - 1) * 9] & 3, 1);
      expect((brr.data[0] >> 2) & 3, 0, reason: 'first block: filter 0');
      final dec = brr.decode();
      var sig = 0.0, err = 0.0;
      for (var i = 0; i < pcm.length; i++) {
        sig += pcm[i] * pcm[i].toDouble();
        err += math.pow(dec[i] - pcm[i], 2);
      }
      final snr = 10 * math.log(sig / err) / math.ln10;
      expect(snr, greaterThan(30), reason: 'SNR $snr dB');
      final filters = {
        for (var b = 0; b < brr.blocks; b++) (brr.data[b * 9] >> 2) & 3,
      };
      expect(filters.length, greaterThan(1));
      final looped = BrrSample.encode(pcm, loopStart: 1000);
      expect(looped.loopBlock, 1000 ~/ 16);
      expect(looped.data[(looped.blocks - 1) * 9] & 3, 3);
      expect((looped.data[looped.loopBlock * 9] >> 2) & 3, 0);
    });

    test('pitch register: 0x1000 plays the sample at 32 kHz', () {
      expect(SnesDsp.pitchFor(1000, 32), 0x1000);
      expect(SnesDsp.rateFor(0x1000), 32000);
      expect(SnesDsp.pitchFor(440, 32), (440 * 32 * 4096 / 32000).round());
      final out = render('snes', 'lead', 440);
      final p = SnesDsp.pitchFor(440, 32);
      expect(
        periodOf(out, maxLag: 300),
        closeTo(sr * 32 * 4096 / (32000 * p), 0.5),
      );
    });

    test('envelope: attack, sustain level, release at -8 per sample', () {
      final dsp = SnesDsp();
      final v = dsp.voices[0]
        ..sample = snesInstruments['lead']!.sample
        ..adsr1 =
            0x8F // attack 15, decay 0
        ..adsr2 =
            0x60 // sustain level 3 (env >> 8 == 3)
        ..volLeft = 127
        ..keyOn();
      for (var i = 0; i < 10; i++) {
        dsp.step();
      }
      expect(v.env, greaterThan(0x700));
      for (var i = 0; i < 20000; i++) {
        dsp.step();
      }
      expect(v.mode, SnesEnvMode.sustain);
      // The mode switches when the next (uncommitted) step would reach SL,
      // so the envelope rests at the top of level 3 or just above it.
      expect(v.env >> 8, inInclusiveRange(3, 4));
      v.keyOff();
      dsp.step();
      final e0 = v.env;
      dsp.step();
      expect(e0 - v.env, 8);
    });

    test('echo leaves a tail after key-off', () {
      final e = SynthEngine(sr)
        ..configure(const SoundSpec(chipId: 'snes', patchId: 'echo'));
      final out = Float32List(48000 * 2);
      e.setControls(440, 1, 0.5);
      e.render(out, 12000);
      e.setControls(440, 0, 0.5);
      e.render(out, 36000, offset: 12000);
      var tail = 0.0;
      for (var i = 2 * 15000; i < 2 * 17000; i++) {
        tail += out[i].abs();
      }
      expect(tail / 4000, greaterThan(0.005));
    });
  });

  group('every machine', () {
    test('all channels at full volume stay within -1..1 (no clipping)', () {
      for (final chip in chipCatalog) {
        final m = chip.machine(sr);
        for (final timbre in [0.0, 0.5, 1.0]) {
          for (final hz in [55.0, 220.0, 880.0]) {
            final raw = chip.machine(sr);
            for (final mm in [m, raw]) {
              for (var c = 0; c < mm.channelCount; c++) {
                mm.latch(c, hz, 1, timbre);
              }
            }
            final a = Float32List(4800 * 2), b = Float32List(4800 * 2);
            m.render(a, 4800);
            raw.render(b, 4800, filtered: false);
            for (final v in [...a, ...b]) {
              expect(v.isFinite, isTrue, reason: chip.id);
              expect(
                v.abs(),
                lessThanOrEqualTo(1),
                reason: '${chip.id} $hz Hz timbre $timbre',
              );
            }
          }
        }
      }
    });

    test('envelope chips: no clicks at note start or stop', () {
      // The S-DSP's release (-8/sample) and attack, and the OPL2's
      // envelopes ramp; the step at key-on/off must not exceed what the
      // running note itself does.
      for (final (chip, patch) in [
        ('snes', 'lead'),
        ('snes', 'strings'),
        ('opl2', 'organ'),
        ('opl2', 'brass'),
      ]) {
        final v = chipById(chip).create(patch, sr);
        final frame = (sr / 60).round();
        final out = <double>[];
        for (var f = 0; f < 60; f++) {
          v.latch(330, f < 30 ? 1 : 0, 0.5);
          for (var i = 0; i < frame; i++) {
            out.add(v.next());
          }
        }
        var steady = 0.0;
        for (var i = 20 * frame; i < 29 * frame; i++) {
          steady = math.max(steady, (out[i + 1] - out[i]).abs());
        }
        // Key-on starts from silence: no jump bigger than the note's own.
        var prev = 0.0;
        for (var i = 0; i < 64; i++) {
          expect(
            (out[i] - prev).abs(),
            lessThanOrEqualTo(steady * 1.05),
            reason: '$chip/$patch start at $i',
          );
          prev = out[i];
        }
        for (var i = 30 * frame - 2; i < 33 * frame; i++) {
          expect(
            (out[i + 1] - out[i]).abs(),
            lessThanOrEqualTo(steady * 1.05),
            reason: '$chip/$patch stop at $i',
          );
        }
      }
    });
  });
}
