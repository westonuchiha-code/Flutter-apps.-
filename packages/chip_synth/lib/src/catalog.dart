// The list of chips and sounds shown in the app.
import 'chips.dart';
import 'chips_ext/huc6280.dart';
import 'chips_ext/opl2.dart';
import 'chips_ext/paula.dart';
import 'chips_ext/pokey.dart';
import 'chips_ext/scc.dart';
import 'chips_ext/snes.dart';
import 'chips_ext/vrc6.dart';
import 'machine.dart';

/// One playable sound on a chip.
class PatchInfo {
  const PatchInfo({
    required this.id,
    required this.name,
    this.shape,
    this.transpose = 0,
    this.note,
  });

  /// Stored in settings and recordings; never rename.
  final String id;
  final String name;

  /// What the shape control does, or null if this sound has none.
  final String? shape;

  /// Semitones added to the played pitch (bass sounds play lower).
  final int transpose;

  /// Hardware quirk worth knowing, shown under the sound list.
  final String? note;
}

/// One emulated chip.
class ChipInfo {
  const ChipInfo({
    required this.id,
    required this.name,
    required this.chip,
    required this.fps,
    required this.highPassHz,
    required this.lowPassHz,
    required this.patches,
    required this.create,
    this.channels = const [],
    this.clockHz,
    this.pitchFormula,
    this.volumeSteps,
    this.outputFilter,
    this.sources,
    this.createMachine,
  });

  final String id;

  /// Machine name, e.g. "Game Boy".
  final String name;

  /// Chip description, e.g. "DMG APU · 4-bit".
  final String chip;

  /// Video frame rate: the sound driver updates the chip once per frame.
  final double fps;

  /// Output stage of the machine.
  final double highPassHz;
  final double lowPassHz;

  final List<PatchInfo> patches;
  final ChipVoice Function(String patchId, double sampleRate) create;

  /// The hardware's channels, in register order.
  final List<ChannelInfo> channels;

  /// Master clock the pitch registers divide (Hz), if any.
  final double? clockHz;

  /// How a pitch register becomes a frequency, e.g. "f = CPU / (16 (P + 1))".
  final String? pitchFormula;

  /// The chip's volume steps, e.g. "4-bit linear (16 steps)".
  final String? volumeSteps;

  /// The machine's output stage in words.
  final String? outputFilter;

  /// Where the emulation's behaviour comes from.
  final String? sources;

  /// Builds the whole chip for multi-channel playback; null uses the
  /// generic [ChipMixer] (independent voices, the hardware's levels).
  final ChipMachine Function(ChipInfo chip, double sampleRate)? createMachine;

  PatchInfo patch(String id) =>
      patches.firstWhere((p) => p.id == id, orElse: () => patches.first);

  /// The whole chip, every channel, through its own mixer and filter.
  ChipMachine machine(double sampleRate) =>
      createMachine?.call(this, sampleRate) ?? ChipMixer(this, sampleRate);
}

ChannelInfo _ch(
  String name,
  ChannelKind kind,
  String patch, {
  List<String>? patches,
  double pan = 0,
  double level = 1,
  double peak = 1,
  String? note,
}) => ChannelInfo(
  name: name,
  kind: kind,
  patch: patch,
  patches: patches,
  pan: pan,
  level: level,
  peak: peak,
  note: note,
);

// 2A03 voices here output 0..2 at full volume (see NesPulse); their share
// of the APU mixer at full volume (alone) is nes*Full.
const _apuPulse = nesPulseFull / 2;
const _apuTri = nesTriangleFull / 2;
const _apuNoise = nesNoiseFull / 2;

final List<ChipInfo> chipCatalog = [
  ChipInfo(
    id: 'gb',
    clockHz: 4194304,
    pitchFormula:
        'Pulse f = 131072 / (2048 - x), wave f = 65536 / (2048 - x), 11-bit x',
    volumeSteps: '4-bit linear; wave channel 0 / 25 / 50 / 100 %',
    outputFilter: 'High-pass 20 Hz, low-pass 12 kHz',
    channels: [
      _ch('Pulse 1', ChannelKind.pulse, 'pulse', patches: ['pulse']),
      _ch('Pulse 2', ChannelKind.pulse, 'pulse', patches: ['pulse']),
      _ch('Wave', ChannelKind.wavetable, 'wave', patches: ['wave', 'wavebass']),
      _ch('Noise', ChannelKind.noise, 'noise', patches: ['noise']),
    ],
    name: 'Game Boy',
    chip: 'DMG APU · pulse / 4-bit wave / noise',
    fps: 59.73,
    highPassHz: 20,
    lowPassHz: 12000,
    patches: const [
      PatchInfo(id: 'pulse', name: 'Pulse', shape: 'Duty cycle'),
      PatchInfo(
        id: 'wave',
        name: 'Wave',
        shape: 'Wavetable',
        note: 'The wave channel only has 4 volume levels.',
      ),
      PatchInfo(
        id: 'wavebass',
        name: 'Wave Bass',
        shape: 'Wavetable',
        transpose: -12,
      ),
      PatchInfo(id: 'noise', name: 'Noise', shape: 'Metallic mode'),
    ],
    create: (id, sr) => switch (id) {
      'wave' || 'wavebass' => GbWave(sr),
      'noise' => GbNoise(sr),
      _ => GbPulse(sr),
    },
  ),
  ChipInfo(
    id: 'nes',
    clockHz: 1789773,
    pitchFormula: 'Pulse f = CPU / (16 (t + 1)), triangle CPU / (32 (t + 1))',
    volumeSteps: '4-bit, non-linear APU mixer; triangle on/off',
    outputFilter: 'High-pass 90 Hz, low-pass 14 kHz',
    channels: [
      _ch(
        'Pulse 1',
        ChannelKind.pulse,
        'pulse',
        patches: ['pulse'],
        level: _apuPulse,
        peak: 2,
      ),
      _ch(
        'Pulse 2',
        ChannelKind.pulse,
        'pulse',
        patches: ['pulse'],
        level: _apuPulse,
        peak: 2,
      ),
      _ch(
        'Triangle',
        ChannelKind.triangle,
        'triangle',
        patches: ['triangle', 'tribass'],
        level: _apuTri,
        peak: 2,
      ),
      _ch(
        'Noise',
        ChannelKind.noise,
        'noise',
        patches: ['noise'],
        level: _apuNoise,
        peak: 2,
      ),
    ],
    name: 'NES',
    chip: 'Ricoh 2A03 · pulse / triangle / noise',
    fps: 60.10,
    highPassHz: 90,
    lowPassHz: 14000,
    patches: const [
      PatchInfo(id: 'pulse', name: 'Pulse', shape: 'Duty cycle'),
      PatchInfo(
        id: 'triangle',
        name: 'Triangle',
        note: 'The triangle has no volume control: it is only on or off.',
      ),
      PatchInfo(
        id: 'tribass',
        name: 'Triangle Bass',
        transpose: -12,
        note: 'The triangle has no volume control: it is only on or off.',
      ),
      PatchInfo(id: 'noise', name: 'Noise', shape: 'Metallic mode'),
    ],
    create: (id, sr) => switch (id) {
      'triangle' || 'tribass' => NesTriangle(sr),
      'noise' => NesNoise(sr),
      _ => NesPulse(sr),
    },
  ),
  ChipInfo(
    id: 'sid',
    clockHz: 985248,
    pitchFormula: 'f = reg * clock / 2^24, 16-bit reg',
    volumeSteps: '4-bit master volume',
    outputFilter: 'High-pass 15 Hz, low-pass 15 kHz',
    channels: [
      for (var i = 1; i <= 3; i++)
        _ch('Voice $i', ChannelKind.sawtooth, 'saw', peak: 2.5),
    ],
    name: 'Commodore 64',
    chip: 'MOS 6581 SID · filter, sync, ring mod',
    fps: 50.125,
    highPassHz: 15,
    lowPassHz: 15000,
    patches: const [
      PatchInfo(id: 'saw', name: 'Filter Saw', shape: 'Filter cutoff'),
      PatchInfo(id: 'pwm', name: 'PWM Lead', shape: 'Pulse width'),
      PatchInfo(id: 'sync', name: 'Sync Lead', shape: 'Sync ratio'),
      PatchInfo(id: 'ring', name: 'Ring Bell', shape: 'Ring ratio'),
      PatchInfo(
        id: 'bass',
        name: 'Filter Bass',
        shape: 'Filter cutoff',
        transpose: -12,
      ),
      PatchInfo(id: 'noise', name: 'Noise Sweep', shape: 'Filter cutoff'),
    ],
    create: (id, sr) => SidVoice(sr, switch (id) {
      'pwm' => SidPatch.pwm,
      'sync' => SidPatch.sync,
      'ring' => SidPatch.ring,
      'bass' => SidPatch.filterBass,
      'noise' => SidPatch.noise,
      _ => SidPatch.saw,
    }),
  ),
  ChipInfo(
    id: 'ay',
    clockHz: 1773400,
    pitchFormula: 'f = clock / (16 TP), 12-bit TP',
    volumeSteps: '4-bit logarithmic (about 3 dB)',
    outputFilter: 'High-pass 20 Hz, low-pass 12 kHz',
    channels: [
      for (final n in ['A', 'B', 'C'])
        _ch('Tone $n', ChannelKind.pulse, 'square'),
    ],
    name: 'ZX Spectrum',
    chip: 'AY-3-8910 · squares, noise, envelope buzz',
    fps: 50.08,
    highPassHz: 20,
    lowPassHz: 12000,
    patches: const [
      PatchInfo(id: 'square', name: 'Square', shape: 'Noise mix'),
      PatchInfo(
        id: 'buzz',
        name: 'Buzzer',
        shape: 'Saw / triangle',
        note: 'Envelope sounds ignore the volume register: on or off only.',
      ),
      PatchInfo(
        id: 'syncbuzz',
        name: 'Sync Buzz',
        shape: 'Tone ratio',
        note: 'Envelope sounds ignore the volume register: on or off only.',
      ),
      PatchInfo(id: 'noise', name: 'Noise'),
    ],
    create: (id, sr) => AyVoice(sr, switch (id) {
      'buzz' => AyPatch.buzz,
      'syncbuzz' => AyPatch.syncBuzz,
      'noise' => AyPatch.noise,
      _ => AyPatch.square,
    }),
  ),
  ChipInfo(
    id: 'sms',
    clockHz: 3579545,
    pitchFormula: 'f = clock / (32 N), 10-bit N',
    volumeSteps: '4-bit, 2 dB per step',
    outputFilter: 'High-pass 20 Hz, low-pass 12 kHz',
    channels: [
      for (var i = 1; i <= 3; i++)
        _ch(
          'Tone $i',
          ChannelKind.pulse,
          'square',
          patches: ['square', 'buzz'],
        ),
      _ch('Noise', ChannelKind.noise, 'noise', patches: ['noise', 'buzz']),
    ],
    name: 'Master System',
    chip: 'SN76489 · squares, periodic noise',
    fps: 59.92,
    highPassHz: 20,
    lowPassHz: 12000,
    patches: const [
      PatchInfo(
        id: 'square',
        name: 'Square',
        note: 'Cannot play below about 109 Hz: low notes fold up an octave.',
      ),
      PatchInfo(id: 'buzz', name: 'Buzz Bass', transpose: -12),
      PatchInfo(id: 'noise', name: 'Noise'),
    ],
    create: (id, sr) => SnVoice(sr, switch (id) {
      'buzz' => SnPatch.buzzBass,
      'noise' => SnPatch.noise,
      _ => SnPatch.square,
    }),
  ),
  ChipInfo(
    id: 'tia',
    clockHz: 31399.5,
    pitchFormula: 'f = 31400 / (N + 1) / pattern length, 5-bit N',
    volumeSteps: '4-bit linear',
    outputFilter: 'High-pass 20 Hz, low-pass 10 kHz',
    channels: [
      _ch('Channel 0', ChannelKind.pulse, 'square'),
      _ch('Channel 1', ChannelKind.pulse, 'square'),
    ],
    name: 'Atari 2600',
    chip: 'TIA · 32 pitches per waveform',
    fps: 59.92,
    highPassHz: 20,
    lowPassHz: 10000,
    patches: const [
      PatchInfo(
        id: 'shift',
        name: 'Shape Shifter',
        shape: 'Waveform',
        note: 'Only 32 pitches per waveform, so notes are often way off.',
      ),
      PatchInfo(id: 'square', name: 'Square'),
      PatchInfo(id: 'lead', name: 'Lead'),
      PatchInfo(id: 'bass', name: 'Bass', transpose: -12),
      PatchInfo(id: 'buzz', name: 'Buzz'),
      PatchInfo(id: 'noise', name: 'Rumble'),
    ],
    create: (id, sr) => TiaVoice(sr, fixedPattern: id == 'shift' ? null : id),
  ),
  ChipInfo(
    id: 'wsg',
    clockHz: 96000,
    pitchFormula: 'f = reg * 96000 / 2^20, 20-bit reg',
    volumeSteps: '4-bit linear',
    outputFilter: 'High-pass 20 Hz, low-pass 9 kHz',
    channels: [
      for (var i = 1; i <= 3; i++)
        _ch('Voice $i', ChannelKind.wavetable, 'wave'),
    ],
    name: 'Arcade',
    chip: 'Namco WSG · 4-bit wavetables',
    fps: 60.61,
    highPassHz: 20,
    lowPassHz: 9000,
    patches: const [
      PatchInfo(id: 'wave', name: 'Wavetable', shape: 'Wavetable'),
      PatchInfo(id: 'siren', name: 'Siren', shape: 'Siren depth'),
      PatchInfo(id: 'bass', name: 'Organ Bass', transpose: -12),
    ],
    create: (id, sr) => switch (id) {
      'siren' => WsgVoice(sr, fixedWave: 0, siren: true),
      'bass' => WsgVoice(sr, fixedWave: 3),
      _ => WsgVoice(sr),
    },
  ),
  ChipInfo(
    id: 'fm',
    clockHz: 7670453,
    pitchFormula: 'f = fnum * 53267 / 2^(21 - block), 11-bit fnum, 3-bit block',
    volumeSteps: 'Total level, 0.75 dB steps',
    outputFilter: 'High-pass 20 Hz, low-pass 3.4 kHz (Model 1)',
    channels: [
      for (var i = 1; i <= 6; i++) _ch('FM $i', ChannelKind.fm, 'brass'),
    ],
    name: 'Genesis',
    chip: 'Yamaha YM2612 · 4-operator FM',
    fps: 59.92,
    highPassHz: 20,
    lowPassHz: 3400,
    patches: const [
      PatchInfo(id: 'brass', name: 'FM Brass', shape: 'Brightness'),
      PatchInfo(id: 'epiano', name: 'E-Piano', shape: 'Brightness'),
      PatchInfo(
        id: 'bass',
        name: 'Slap Bass',
        shape: 'Brightness',
        transpose: -12,
      ),
      PatchInfo(id: 'bell', name: 'Bell', shape: 'Brightness'),
      PatchInfo(id: 'growl', name: 'Growl', shape: 'Brightness'),
    ],
    create: (id, sr) => FmVoice(sr, fmPatches[id] ?? fmPatches['brass']!),
  ),
  ChipInfo(
    id: 'speech',
    clockHz: 8000,
    pitchFormula: 'Pitch periods from the TMS5220 pitch table (8 kHz samples)',
    volumeSteps: 'Energy table',
    outputFilter: 'High-pass 60 Hz, low-pass 3.8 kHz',
    channels: [_ch('Speech', ChannelKind.speech, 'vowels')],
    name: 'Speech',
    chip: 'TI TMS5220 · LPC speech, 8 kHz',
    fps: 40,
    highPassHz: 60,
    lowPassHz: 3800,
    patches: const [
      PatchInfo(
        id: 'vowels',
        name: 'Singing Vowels',
        shape: 'Vowel (oo → ee)',
        note: 'Only the pitches in the chip\'s pitch table can be sung.',
      ),
      PatchInfo(id: 'whisper', name: 'Whisper', shape: 'Vowel (oo → ee)'),
    ],
    create: (id, sr) => SpeechVoice(sr, whisper: id == 'whisper'),
  ),
  ChipInfo(
    id: 'vrc6',
    name: 'Famicom + VRC6',
    chip: 'Konami VRC6 · 2 pulse + saw, with the 2A03',
    fps: 60.10,
    highPassHz: 37,
    lowPassHz: 14000,
    clockHz: vrc6Clock,
    pitchFormula:
        'Pulse f = CPU / (16 (P + 1)), saw f = CPU / (14 (P + 1)), 12-bit P',
    volumeSteps:
        'Pulse 4-bit linear; saw = accumulator rate 0-63 (42 = clean peak)',
    outputFilter: 'Famicom: high-pass 37 Hz, low-pass 14 kHz',
    sources: 'NESdev wiki: VRC6 audio, APU mixer',
    patches: const [
      PatchInfo(
        id: 'pulse',
        name: 'VRC6 Pulse',
        shape: 'Duty (8 steps)',
        note: 'Eight duty cycles, from 1/16 to 1/2.',
      ),
      PatchInfo(
        id: 'saw',
        name: 'VRC6 Saw',
        note: 'Loudness is the accumulator rate: the saw has 7 steps.',
      ),
      PatchInfo(id: 'sawbass', name: 'Saw Bass', transpose: -12),
      PatchInfo(
        id: 'sawdirt',
        name: 'Overflow Saw',
        note: 'Rates above 42 wrap the accumulator: a harsh buzz.',
      ),
      PatchInfo(id: 'apu_pulse', name: '2A03 Pulse', shape: 'Duty cycle'),
      PatchInfo(id: 'apu_tri', name: '2A03 Triangle'),
      PatchInfo(id: 'apu_noise', name: '2A03 Noise', shape: 'Metallic mode'),
    ],
    channels: [
      _ch(
        'Pulse 1',
        ChannelKind.pulse,
        'apu_pulse',
        patches: ['apu_pulse'],
        level: _apuPulse,
        peak: 2,
      ),
      _ch(
        'Pulse 2',
        ChannelKind.pulse,
        'apu_pulse',
        patches: ['apu_pulse'],
        level: _apuPulse,
        peak: 2,
      ),
      _ch(
        'Triangle',
        ChannelKind.triangle,
        'apu_tri',
        patches: ['apu_tri'],
        level: _apuTri,
        peak: 2,
      ),
      _ch(
        'Noise',
        ChannelKind.noise,
        'apu_noise',
        patches: ['apu_noise'],
        level: _apuNoise,
        peak: 2,
      ),
      _ch(
        'VRC6 Pulse 1',
        ChannelKind.pulse,
        'pulse',
        patches: ['pulse'],
        level: nesPulseFull,
      ),
      _ch(
        'VRC6 Pulse 2',
        ChannelKind.pulse,
        'pulse',
        patches: ['pulse'],
        level: nesPulseFull,
      ),
      _ch(
        'VRC6 Saw',
        ChannelKind.sawtooth,
        'saw',
        patches: ['saw', 'sawbass', 'sawdirt'],
        level: nesPulseFull * 31 / 15,
      ),
    ],
    create: (id, sr) => switch (id) {
      'saw' || 'sawbass' => Vrc6Saw(sr),
      'sawdirt' => Vrc6Saw(sr, overflow: true),
      'apu_pulse' => NesPulse(sr),
      'apu_tri' => NesTriangle(sr),
      'apu_noise' => NesNoise(sr),
      _ => Vrc6Pulse(sr),
    },
  ),
  ChipInfo(
    id: 'scc',
    name: 'MSX + SCC',
    chip: 'Konami SCC · 5 × 32-byte wavetables',
    fps: 59.92,
    highPassHz: 20,
    lowPassHz: 15000,
    clockHz: sccClock,
    pitchFormula: 'f = clock / (32 (P + 1)), 12-bit P',
    volumeSteps: '4-bit linear: (sample × volume) >> 4',
    outputFilter: 'High-pass 20 Hz, low-pass 15 kHz (approximate)',
    sources: 'BiFi / Sean Young SCC notes, openMSX documentation',
    patches: const [
      PatchInfo(id: 'wave', name: 'Wavetable', shape: 'Wavetable'),
      PatchInfo(
        id: 'bass',
        name: 'Wave Bass',
        shape: 'Wavetable',
        transpose: -12,
      ),
      PatchInfo(id: 'brass', name: 'Brass'),
      PatchInfo(id: 'bell', name: 'Bell'),
    ],
    channels: [
      for (var i = 1; i <= 5; i++)
        _ch(
          'Channel $i',
          ChannelKind.wavetable,
          'wave',
          note: i >= 4 ? 'Channels 4 and 5 share one wave.' : null,
        ),
    ],
    create: (id, sr) => switch (id) {
      'brass' => SccVoice(sr, fixedWave: 5),
      'bell' => SccVoice(sr, fixedWave: 7),
      _ => SccVoice(sr),
    },
    createMachine: SccMachine.new,
  ),
  ChipInfo(
    id: 'pce',
    name: 'PC Engine',
    chip: 'Hudson HuC6280 · 6 × 5-bit wavetables, noise, LFO',
    fps: 59.83,
    highPassHz: 20,
    lowPassHz: 16000,
    clockHz: hucClock,
    pitchFormula: 'f = clock / (32 F), 12-bit F',
    volumeSteps:
        '1.5 dB steps: 5-bit volume + 4-bit L/R balance + 4-bit main balance',
    outputFilter: 'High-pass 20 Hz, low-pass 16 kHz (approximate)',
    sources: 'pcetech.txt (C. MacDonald), Mednafen PCE PSG behaviour',
    patches: const [
      PatchInfo(id: 'wave', name: 'Wavetable', shape: 'Wavetable'),
      PatchInfo(
        id: 'bass',
        name: 'Wave Bass',
        shape: 'Wavetable',
        transpose: -12,
      ),
      PatchInfo(
        id: 'lfo',
        name: 'LFO Lead',
        shape: 'LFO speed',
        note: 'Channel 2 modulates channel 1\'s frequency register.',
      ),
      PatchInfo(
        id: 'noise',
        name: 'Noise',
        note: 'Only channels 5 and 6 can play noise.',
      ),
    ],
    channels: [
      _ch(
        'Channel 1',
        ChannelKind.wavetable,
        'wave',
        patches: ['wave', 'bass', 'lfo'],
      ),
      for (var i = 2; i <= 4; i++)
        _ch(
          'Channel $i',
          ChannelKind.wavetable,
          'wave',
          patches: ['wave', 'bass'],
        ),
      for (var i = 5; i <= 6; i++)
        _ch(
          'Channel $i',
          ChannelKind.wavetable,
          'wave',
          patches: ['wave', 'bass', 'noise'],
        ),
    ],
    create: (id, sr) => switch (id) {
      'lfo' => HucVoice(sr, fixedWave: 2, lfo: true),
      'noise' => HucVoice(sr, noise: true),
      _ => HucVoice(sr),
    },
    createMachine: HucMachine.new,
  ),
  ChipInfo(
    id: 'pokey',
    name: 'Atari 800',
    chip: 'Atari POKEY · 4 channels, poly counters',
    fps: 59.92,
    highPassHz: 20,
    lowPassHz: 15000,
    clockHz: pokeyClock,
    pitchFormula:
        'f = 64 kHz / (2 (N + 1)); 1.79 MHz: CPU / (2 (N + 4)), '
        '16-bit CPU / (2 (N + 7))',
    volumeSteps: '4-bit linear; volume-only mode for samples',
    outputFilter: 'High-pass 20 Hz, low-pass 15 kHz (approximate)',
    sources: 'POKEY data sheet, De Re Atari, Altirra Hardware Reference',
    patches: const [
      PatchInfo(
        id: 'pure',
        name: 'Pure Tone',
        note:
            '8-bit dividers at 64 kHz: high notes are out of tune and '
            'nothing below 125 Hz.',
      ),
      PatchInfo(id: 'shift', name: 'Distortion', shape: 'Distortion'),
      PatchInfo(
        id: 'bass',
        name: '16-bit Bass',
        transpose: -12,
        note: 'Joins two channels into one 16-bit divider.',
      ),
      PatchInfo(
        id: 'buzz',
        name: 'Buzz Bass',
        transpose: -12,
        note: 'The 4-bit poly: some notes jump to other pitches.',
      ),
      PatchInfo(id: 'noise', name: 'Noise', shape: '17 / 9-bit poly'),
      PatchInfo(
        id: 'filter',
        name: 'High-pass Lead',
        shape: 'Filter detune',
        note: 'Channel 1 high-passed by channel 3.',
      ),
    ],
    channels: [
      _ch(
        'Channel 1',
        ChannelKind.pulse,
        'pure',
        patches: ['pure', 'shift', 'noise', 'filter'],
        note: 'Used by a 16-bit sound on channel 2.',
      ),
      _ch(
        'Channel 2',
        ChannelKind.pulse,
        'pure',
        patches: ['pure', 'shift', 'noise', 'bass', 'buzz', 'filter'],
      ),
      _ch(
        'Channel 3',
        ChannelKind.pulse,
        'pure',
        patches: ['pure', 'shift', 'noise'],
        note: 'Used by channel 1\'s high-pass or a 16-bit channel 4.',
      ),
      _ch(
        'Channel 4',
        ChannelKind.pulse,
        'pure',
        patches: ['pure', 'shift', 'noise', 'bass', 'buzz'],
        note: 'Used by channel 2\'s high-pass.',
      ),
    ],
    create: (id, sr) => PokeyVoice(sr, pokeyPatchById(id)),
    createMachine: PokeyMachine.new,
  ),
  ChipInfo(
    id: 'opl2',
    name: 'AdLib',
    chip: 'Yamaha YM3812 (OPL2) · 9 × 2-operator FM',
    fps: 70.09,
    highPassHz: 20,
    lowPassHz: 16000,
    clockHz: opl2Clock,
    pitchFormula: 'f = fnum * 49716 / 2^(20 - block), 10-bit fnum, 3-bit block',
    volumeSteps: 'Total level 0.75 dB steps (6-bit); envelope 0.1875 dB',
    outputFilter:
        'YM3014B floating-point DAC (10-bit mantissa); high-pass 20 Hz, '
        'low-pass 16 kHz (approximate)',
    sources: 'YM3812 manual, "OPLx decapsulated" ROMs, Nuked-OPL3 timing',
    patches: _opl2Melodic,
    channels: [
      for (var i = 1; i <= 9; i++)
        _ch('FM $i', ChannelKind.fm, 'piano', patches: _opl2MelodicIds),
    ],
    create: (id, sr) => Opl2Voice(sr, id),
    createMachine: Opl2Machine.new,
  ),
  ChipInfo(
    id: 'opl2drums',
    name: 'AdLib Rhythm',
    chip: 'YM3812 rhythm mode · 6 FM + 5 drums',
    fps: 70.09,
    highPassHz: 20,
    lowPassHz: 16000,
    clockHz: opl2Clock,
    pitchFormula:
        'f = fnum * 49716 / 2^(20 - block); snare+hi-hat and tom+cymbal '
        'share a pitch',
    volumeSteps: 'Total level 0.75 dB steps (6-bit); envelope 0.1875 dB',
    outputFilter:
        'YM3014B floating-point DAC (10-bit mantissa); high-pass 20 Hz, '
        'low-pass 16 kHz (approximate)',
    sources: 'YM3812 manual, "OPLx decapsulated" ROMs, Nuked-OPL3 timing',
    patches: const [
      ..._opl2Melodic,
      PatchInfo(id: 'bd', name: 'Bass Drum', transpose: -24),
      PatchInfo(
        id: 'sd',
        name: 'Snare',
        note: 'Snare and hi-hat share one pitch register.',
      ),
      PatchInfo(
        id: 'tom',
        name: 'Tom',
        transpose: -12,
        note: 'Tom and cymbal share one pitch register.',
      ),
      PatchInfo(id: 'cym', name: 'Cymbal'),
      PatchInfo(id: 'hh', name: 'Hi-hat'),
    ],
    channels: [
      for (var i = 1; i <= 6; i++)
        _ch('FM $i', ChannelKind.fm, 'piano', patches: _opl2MelodicIds),
      _ch('Bass Drum', ChannelKind.rhythm, 'bd', patches: ['bd']),
      _ch('Snare', ChannelKind.rhythm, 'sd', patches: ['sd']),
      _ch('Tom', ChannelKind.rhythm, 'tom', patches: ['tom']),
      _ch('Cymbal', ChannelKind.rhythm, 'cym', patches: ['cym']),
      _ch('Hi-hat', ChannelKind.rhythm, 'hh', patches: ['hh']),
    ],
    create: (id, sr) => Opl2Voice(sr, id),
    createMachine: (c, sr) => Opl2Machine(c, sr, rhythm: true),
  ),
  ChipInfo(
    id: 'paula',
    name: 'Amiga',
    chip: 'Paula · 4 × 8-bit samples, L R R L',
    fps: 50,
    highPassHz: 5,
    lowPassHz: 20000,
    clockHz: paulaPalClock,
    pitchFormula: 'rate = 3546895 / period (PAL), period 113-65535',
    volumeSteps: '0-64 linear',
    outputFilter:
        'A500: one-pole 4.4 kHz RC (in each voice), optional LED 2-pole '
        '3.1 kHz, high-pass 5 Hz',
    sources:
        'Amiga Hardware Reference Manual; A500 schematic values '
        '(as used by pt2-clone)',
    patches: const [
      PatchInfo(
        id: 'square',
        name: 'Chip Square',
        note: 'No interpolation: the aliasing is the Amiga sound.',
      ),
      PatchInfo(id: 'pulse', name: 'Chip Pulse'),
      PatchInfo(id: 'saw', name: 'Chip Saw'),
      PatchInfo(id: 'bass', name: 'Chip Bass', transpose: -12),
      PatchInfo(id: 'organ', name: 'Organ'),
      PatchInfo(id: 'noise', name: 'Noise'),
    ],
    channels: [
      _ch('Channel 1', ChannelKind.sample, 'square', pan: -1),
      _ch('Channel 2', ChannelKind.sample, 'square', pan: 1),
      _ch('Channel 3', ChannelKind.sample, 'square', pan: 1),
      _ch('Channel 4', ChannelKind.sample, 'square', pan: -1),
    ],
    create: (id, sr) =>
        PaulaVoice(sr, sample: paulaSamples[id] ?? paulaSamples['square']),
    createMachine: PaulaMachine.new,
  ),
  ChipInfo(
    id: 'snes',
    name: 'Super Nintendo',
    chip: 'Sony S-DSP · 8 BRR voices, Gaussian, echo',
    fps: 60.10,
    highPassHz: 20,
    lowPassHz: 16000,
    clockHz: snesRate,
    pitchFormula: 'rate = 32000 × P / 4096, 14-bit P (0x1000 = 32 kHz)',
    volumeSteps: 'Signed 8-bit L/R volume × 11-bit envelope (ADSR / GAIN)',
    outputFilter:
        '4-point Gaussian interpolation, 32 kHz DAC; high-pass 20 Hz, '
        'low-pass 16 kHz (approximate)',
    sources: 'fullsnes (nocash), Anomie S-DSP notes, blargg snes_spc',
    patches: const [
      PatchInfo(
        id: 'lead',
        name: 'Lead',
        note: 'Gaussian interpolation softens every sample.',
      ),
      PatchInfo(id: 'strings', name: 'Strings'),
      PatchInfo(id: 'pluck', name: 'Pluck'),
      PatchInfo(id: 'bass', name: 'Bass', transpose: -12),
      PatchInfo(
        id: 'echo',
        name: 'Echo Lead',
        note: 'The S-DSP echo: 64 ms, FIR filtered feedback.',
      ),
      PatchInfo(
        id: 'noise',
        name: 'Noise',
        note: 'One noise clock is shared by all eight voices.',
      ),
    ],
    channels: [
      for (var i = 1; i <= 8; i++) _ch('Voice $i', ChannelKind.sample, 'lead'),
    ],
    create: (id, sr) =>
        SnesVoice(sr, snesInstruments[id] ?? snesInstruments['lead']!),
    createMachine: SnesMachine.new,
  ),
];

const _opl2Melodic = [
  PatchInfo(id: 'piano', name: 'FM Piano', shape: 'Brightness'),
  PatchInfo(id: 'organ', name: 'Organ', shape: 'Brightness'),
  PatchInfo(id: 'brass', name: 'Brass', shape: 'Brightness'),
  PatchInfo(id: 'bass', name: 'Bass', shape: 'Brightness', transpose: -12),
  PatchInfo(id: 'lead', name: 'Buzz Lead', shape: 'Brightness'),
  PatchInfo(id: 'bell', name: 'Bell', shape: 'Brightness'),
];
const _opl2MelodicIds = ['piano', 'organ', 'brass', 'bass', 'lead', 'bell'];

ChipInfo chipById(String id) =>
    chipCatalog.firstWhere((c) => c.id == id, orElse: () => chipCatalog.first);
