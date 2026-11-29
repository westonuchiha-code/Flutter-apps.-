// The tracker's sound driver: once per video frame it reads rows, runs the
// effects and instrument envelopes, and writes each channel's chip
// registers through chip_synth's ChipMachine (chip.machine()), which
// quantizes pitch and volume the way the real hardware does and mixes the
// channels with the machine's own levels, panning and output filter (and
// shared chip state: SCC wave RAM, POKEY, OPL2 rhythm, S-DSP echo). Pure
// Dart: it runs in the audio isolate and in the offline renderer.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chip_synth/chip_synth.dart';
import 'package:fx_kit/fx_kit.dart';

import '../model/machines.dart';
import '../model/song.dart';
import 'voices.dart';

/// Frames of volume history kept per channel for the activity scopes.
const scopeSize = 64;

class _Chan {
  _Chan(this.index);
  final int index;

  bool active = false;

  /// A new note was triggered: key the chip off and on again this frame.
  bool retrigger = false;
  int note = 60;
  int inst = 0;

  /// Pitch in 1/16 semitones (note * 16 plus slides).
  double pitch16 = 60 * 16;
  double? portaTarget;

  /// Channel volume in eighths (0–120 = 0–15).
  int vol8 = 120;

  int arpX = 0, arpY = 0, arpStep = 0;
  int slide = 0, porta = 0;
  int vibSpeed = 0, vibDepth = 0, vibPhase = 0;
  int volSlide = 0;
  int shape = -1;
  int cutIn = -1;
  int delay = 0;
  Cell? delayed;

  final vEnv = EnvelopeState(), aEnv = EnvelopeState();
  final pEnv = EnvelopeState(), dEnv = EnvelopeState();
  bool hasRelease = false;

  String patch = '';

  /// Drawn wave / sample now on the channel (null: the chip's own).
  Object? applied;

  /// Wave RAM to keep written after each latch (SCC, PC Engine).
  Int8List? sccWave;
  Uint8List? hucWave;

  // What the driver wrote this frame (for tests and the UI).
  int level = 0;
  double semis = 0;
  int shapeOut = 0;
  double hz = 0;

  final scope = Float32List(scopeSize);
}

/// What a channel is doing (for tests and display).
class ChannelView {
  const ChannelView(this.level, this.semis, this.shape, this.hz, this.active);
  final int level;
  final double semis;
  final int shape;
  final double hz;
  final bool active;
}

class TrackerEngine {
  TrackerEngine(this.sampleRate) : _fx = FxChain(sampleRate);

  final double sampleRate;

  Song? _song;
  late Machine _machine;
  var _ch = <_Chan>[];
  late ChipMachine _hw;
  final FxChain _fx;

  /// Output samples until the next video frame.
  double _toFrame = 0;
  double _fps = 60;

  bool playing = false;
  bool loopPattern = false;
  int order = 0, row = 0;
  int speed = 6, tempo = Song.baseTempo;
  int _frameInRow = 0;
  double _rowClock = 0;
  int? _jump, _break;
  final _visited = <int>{};

  /// How many times the song went back to an order already played.
  int loops = 0;

  /// Frames run since [play].
  int frames = 0;

  /// Samples that had to be clamped to -1..1 (should stay 0).
  int clipped = 0;

  final muted = <int>{};
  int _scopePos = 0;

  Song? get song => _song;
  Machine get machine => _machine;
  double get fps => _fps;
  int get channelCount => _ch.length;

  /// Rows that start a new frame pass (true right after a row is read).
  bool get atRowStart => _frameInRow == 0;

  void setSong(Song s) {
    final newMachine = _song == null || _song!.machine != s.machine;
    _song = s;
    _machine = machineById(s.machine);
    _fps = _machine.fps(s.region, s.timerHz);
    if (newMachine || _ch.length != _machine.channels.length) {
      _hw = _machine.info.machine(sampleRate);
      _ch = [
        for (var i = 0; i < _machine.channels.length; i++)
          _Chan(i)..patch = _hw.patchOf(i),
      ];
    }
    for (final c in _ch) {
      // Instruments may have changed (drawn wave, sample, sound).
      if (c.applied != null || c.active) _applyInstrument(c);
    }
    _fx.configure(s.fx);
    if (order >= s.order.length) order = 0;
  }

  void play({int order = 0, int row = 0, bool pattern = false}) {
    final s = _song;
    if (s == null) return;
    this.order = order.clamp(0, s.order.length - 1);
    this.row = row.clamp(0, s.patternAt(this.order).length - 1);
    loopPattern = pattern;
    speed = s.speed;
    tempo = s.tempo;
    _frameInRow = 0;
    _rowClock = 0;
    _jump = _break = null;
    _visited
      ..clear()
      ..add(this.order);
    loops = 0;
    frames = 0;
    for (final c in _ch) {
      _reset(c);
    }
    // When starting mid-song, pick up speed/tempo set earlier in it.
    if (!pattern) _scanSpeed(this.order, this.row);
    playing = true;
  }

  void stop() {
    playing = false;
    for (final c in _ch) {
      c.active = false;
    }
  }

  void _reset(_Chan c) {
    c
      ..active = false
      ..arpX = 0
      ..arpY = 0
      ..slide = 0
      ..porta = 0
      ..portaTarget = null
      ..vibSpeed = 0
      ..vibDepth = 0
      ..volSlide = 0
      ..shape = -1
      ..cutIn = -1
      ..delay = 0
      ..vol8 = 120;
  }

  void _scanSpeed(int toOrder, int toRow) {
    final s = _song!;
    for (var o = 0; o <= toOrder; o++) {
      final p = s.patternAt(o);
      final end = o == toOrder ? toRow : p.length;
      for (var r = 0; r < end; r++) {
        for (var ch = 0; ch < p.channels; ch++) {
          final cell = p.at(ch, r);
          if (cell.fx == 'F' && cell.param > 0) {
            cell.param < 0x20 ? speed = cell.param : tempo = cell.param;
          }
        }
      }
    }
  }

  /// Plays a note on a channel by hand (keyboard / piano).
  void jamOn(int channel, int note, int inst) {
    if (channel < 0 || channel >= _ch.length) return;
    final c = _ch[channel];
    c.inst = inst;
    _trigger(c, note);
  }

  void jamOff(int channel) {
    if (channel < 0 || channel >= _ch.length) return;
    _release(_ch[channel]);
  }

  Instrument? _instrument(int i) {
    final list = _song?.instruments ?? const [];
    return i >= 0 && i < list.length ? list[i] : null;
  }

  static final _snesCache = <Object, SnesInstrument>{};

  /// Puts the instrument's sound on the channel: the chip patch, and a drawn
  /// wave or Locker sample where the machine takes them.
  void _applyInstrument(_Chan c) {
    final inst = _instrument(c.inst);
    final i = c.index;
    final patch = _machine.patchFor(i, inst?.patch ?? '');
    if (_hw.patchOf(i) != patch) {
      _hw.setPatch(i, patch);
      c.applied = null;
      c.sccWave = null;
      c.hucWave = null;
    }
    c.patch = patch;
    final wave = _machine.takesWaves && _machine.isWavePatch(patch)
        ? inst?.wave
        : null;
    final sample = _machine.takesSamples ? inst?.sample : null;
    final Object? key = wave != null
        ? ('w', Object.hashAll(wave.points))
        : sample != null
        ? (
            's',
            sample.name,
            sample.pcm.length,
            sample.rate,
            sample.root,
            sample.loop,
            sample.adsr1,
            sample.adsr2,
            sample.echo,
          )
        : null;
    if (key == c.applied) return;
    final hw = _hw;
    // Back to the chip's own sound first.
    if (c.applied != null) {
      if (hw is ChipMixer) {
        final v = _machine.info.create(patch, sampleRate);
        hw.voices[i] = v;
        hw.onVoiceCreated(i, v);
      } else {
        hw.setPatch(i, patch);
      }
    }
    c
      ..applied = key
      ..sccWave = null
      ..hucWave = null;
    if (wave != null && hw is ChipMixer) {
      final v = hw.voices[i];
      final own = _machine.waveHw;
      if (v is SccVoice) {
        c.sccWave = sccWave(wave.points);
      } else if (v is HucVoice) {
        c.hucWave = hucWave(wave.points);
      } else if (own != null) {
        hw.voices[i] = CustomWaveVoice(sampleRate, wave.points, own);
      }
    }
    if (sample != null) {
      if (hw is PaulaMachine) hw.setSample(i, paulaSample(sample));
      if (hw is SnesMachine) {
        hw.setInstrument(
          i,
          _snesCache.putIfAbsent(key!, () => snesInstrument(sample)),
        );
      }
    }
  }

  void _trigger(_Chan c, int note) {
    final inst = _instrument(c.inst);
    c
      ..note = note
      ..pitch16 = note * 16.0
      ..portaTarget = null
      ..active = true
      ..retrigger = true
      ..arpStep = 0
      ..vibPhase = 0
      ..cutIn = -1;
    c.vEnv.start(inst?.volume ?? Envelope());
    c.aEnv.start(inst?.arp ?? Envelope());
    c.pEnv.start(inst?.pitch ?? Envelope());
    c.dEnv.start(inst?.duty ?? Envelope());
    c.hasRelease = (inst?.volume.release ?? -1) >= 0;
    _applyInstrument(c);
  }

  void _release(_Chan c) {
    if (!c.active) return;
    if (!c.hasRelease) {
      c.active = false;
      return;
    }
    c.vEnv.release();
    c.aEnv.release();
    c.pEnv.release();
    c.dEnv.release();
  }

  void _applyCell(_Chan c, Cell cell) {
    final s = _song!;
    if (cell.inst >= 0 && cell.inst < s.instruments.length) c.inst = cell.inst;
    if (cell.vol >= 0) c.vol8 = cell.vol * 8;
    final p = cell.param;
    if (cell.fx == '3') c.porta = p;
    final n = cell.note;
    if (n >= minNote) {
      if (c.porta > 0 && c.active) {
        c.portaTarget = n * 16.0;
        c.note = n;
      } else {
        _trigger(c, n);
      }
    } else if (n == noteOff) {
      _release(c);
    } else if (n == noteCut) {
      c.active = false;
    }
    switch (cell.fx) {
      case '0':
        c.arpX = p >> 4;
        c.arpY = p & 15;
      case '1':
        c.slide = p;
      case '2':
        c.slide = -p;
      case '4':
        c.vibSpeed = p >> 4;
        c.vibDepth = p & 15;
      case 'A':
        c.volSlide = (p >> 4) - (p & 15);
      case 'V':
        c.shape = p;
      case 'S':
        c.cutIn = p;
      case 'F':
        if (p > 0) p < 0x20 ? speed = p : tempo = p;
      case 'B':
        _jump = p;
      case 'D':
        _break = p;
    }
  }

  void _readRow() {
    final pat = _song!.patternAt(order);
    for (final c in _ch) {
      final cell = pat.at(c.index, row);
      if (cell.fx == 'G' && cell.param > 0) {
        c
          ..delay = cell.param + 1
          ..delayed = cell;
        continue;
      }
      _applyCell(c, cell);
    }
  }

  void _goTo(int newOrder, int newRow) {
    final s = _song!;
    if (newOrder >= s.order.length) newOrder = s.loopTo;
    newOrder = newOrder.clamp(0, s.order.length - 1);
    if (newOrder != order || newRow <= row) {
      if (!_visited.add(newOrder)) {
        loops++;
        _visited
          ..clear()
          ..add(newOrder);
      }
    }
    order = newOrder;
    row = newRow.clamp(0, s.patternAt(order).length - 1);
  }

  void _nextRow() {
    final s = _song!;
    final jump = _jump, brk = _break;
    _jump = _break = null;
    if (loopPattern) {
      final len = s.patternAt(order).length;
      row = jump != null ? 0 : (brk ?? row + 1);
      if (row >= len) row = 0;
      return;
    }
    if (jump != null || brk != null) {
      _goTo(jump ?? order + 1, brk ?? 0);
      return;
    }
    if (row + 1 < s.patternAt(order).length) {
      row++;
    } else {
      _goTo(order + 1, 0);
    }
  }

  static final _sine = [
    for (var i = 0; i < 64; i++) math.sin(2 * math.pi * i / 64),
  ];

  void _frameUpdate(_Chan c) {
    if (c.delay > 0 && --c.delay == 0 && c.delayed != null) {
      _applyCell(c, c.delayed!);
      c.delayed = null;
    }
    if (c.cutIn >= 0) {
      if (c.cutIn == 0) c.active = false;
      c.cutIn--;
    }
    final target = c.portaTarget;
    if (target != null && c.porta > 0) {
      final d = target - c.pitch16;
      if (d.abs() <= c.porta) {
        c.pitch16 = target;
        c.portaTarget = null;
      } else {
        c.pitch16 += d.sign * c.porta;
      }
    } else if (c.slide != 0) {
      c.pitch16 = (c.pitch16 + c.slide).clamp(minNote * 16.0, maxNote * 16.0);
    }
    var vib = 0.0;
    if (c.vibDepth > 0) {
      c.vibPhase = (c.vibPhase + c.vibSpeed) & 63;
      // Depth y = y/8 semitone, stepped once per frame like a driver.
      vib = (_sine[c.vibPhase] * c.vibDepth * 2).roundToDouble();
    }
    var arp = 0;
    if (c.arpX != 0 || c.arpY != 0) {
      arp = [0, c.arpX, c.arpY][c.arpStep % 3];
      c.arpStep++;
    }
    if (c.volSlide != 0) c.vol8 = (c.vol8 + c.volSlide).clamp(0, 120);

    final env = c.vEnv.next(15).clamp(0, 15);
    final arpEnv = c.aEnv.next(0);
    final pitchEnv = c.pEnv.next(0);
    final shape = c.dEnv.next(c.shape < 0 ? 0 : c.shape);
    final vol = (c.vol8 + 4) ~/ 8;
    var level = env * vol ~/ 15;
    if (env > 0 && vol > 0 && level == 0) level = 1;
    if (!c.active) level = 0;

    final semis = (c.pitch16 + pitchEnv + vib) / 16 + arp + arpEnv;
    final hz = (440 * math.pow(2, (semis - 69) / 12)).clamp(16.0, 16000.0);
    c
      ..level = level
      ..semis = semis
      ..shapeOut = shape
      ..hz = hz.toDouble();
    // Muting turns the channel's volume register down, like a driver would.
    final out = muted.contains(c.index) ? 0 : level;
    final timbre = _machine.timbre(c.patch, shape);
    if (c.retrigger && out > 0) {
      // Key off, then on, in the same frame (as a driver restarts a note):
      // chips with their own envelopes or sample playback (FM, S-DSP,
      // Paula...) start the new note even when the last one still sounds.
      _hw.latch(c.index, c.hz, 0, timbre);
    }
    if (out > 0) c.retrigger = false;
    _hw.latch(c.index, c.hz, out / 15, timbre);
    final scc = c.sccWave, huc = c.hucWave;
    if (scc != null || huc != null) {
      final v = (_hw as ChipMixer).voices[c.index];
      if (scc != null && v is SccVoice) v.wave.setAll(0, scc);
      if (huc != null && v is HucVoice) v.wave.setAll(0, huc);
    }
    c.scope[_scopePos] = out / 15;
  }

  /// Runs one video frame of the sound driver.
  void stepFrame() {
    if (_song == null) return;
    if (playing && _frameInRow == 0) _readRow();
    for (final c in _ch) {
      _frameUpdate(c);
    }
    if (++_scopePos >= scopeSize) _scopePos = 0;
    if (!playing) return;
    frames++;
    _frameInRow++;
    _rowClock += tempo / Song.baseTempo;
    final len = rowFrames(row);
    if (_rowClock >= len - 1e-9) {
      _rowClock -= len;
      _frameInRow = 0;
      _nextRow();
    }
  }

  /// Frames row [r] lasts at tempo 150: [speed], or with swing the even
  /// row of each pair longer and the odd one shorter by the same amount.
  double rowFrames(int r) {
    final sw = _song?.swing ?? Song.minSwing;
    if (sw == Song.minSwing) return speed.toDouble();
    return speed * 2 * (r.isEven ? sw : 100 - sw) / 100;
  }

  ChannelView channel(int i) {
    final c = _ch[i];
    return ChannelView(c.level, c.semis, c.shapeOut, c.hz, c.active);
  }

  /// Renders [frames] stereo sample frames into [out] (interleaved L, R).
  void render(Float32List out, int frames, {int offset = 0}) {
    final s = _song;
    if (s == null) {
      out.fillRange(offset * 2, (offset + frames) * 2, 0);
      return;
    }
    var done = 0;
    while (done < frames) {
      if (_toFrame <= 0) {
        stepFrame();
        _toFrame += sampleRate / _fps;
      }
      final n = math.max(1, math.min(frames - done, _toFrame.ceil()));
      _hw.render(out, n, offset: offset + done);
      _toFrame -= n;
      done += n;
    }
    if (s.master != 1) {
      for (var i = offset * 2; i < (offset + frames) * 2; i++) {
        out[i] *= s.master;
      }
    }
    if (s.fx.isNotEmpty) {
      if (offset == 0) {
        _fx.process(out, frames);
      } else {
        final view = Float32List.sublistView(out, offset * 2);
        _fx.process(view, frames);
      }
    }
    for (var i = offset * 2; i < (offset + frames) * 2; i++) {
      final v = out[i];
      if (v > 1 || v < -1) {
        clipped++;
        out[i] = v.clamp(-1.0, 1.0);
      }
    }
  }

  /// Each channel's recent output, oldest first.
  List<Float32List> scopes() => [
    for (final c in _ch)
      Float32List(scopeSize)..setAll(0, [
        for (var i = 0; i < scopeSize; i++)
          c.scope[(_scopePos + i) % scopeSize],
      ]),
  ];
}
