// The machines the tracker offers, straight from chip_synth's catalog: each
// ChipInfo lists its hardware channels (name, kind, the sounds each can
// make), and chip.machine() plays them through the machine's own mixer, so
// new chips show up by themselves. Kept here, keyed by catalog id: names of
// discrete shapes (duty cycles, waves), nicer default sounds for channels
// that can play anything, and how a drawn wave is stored on chips whose wave
// RAM chip_synth keeps private.
import 'package:chip_synth/chip_synth.dart';

import 'song.dart';

class ChannelDef {
  const ChannelDef(this.name, this.patches, this.kind);
  final String name;

  /// Patch ids this channel can play; the first is its default.
  final List<String> patches;
  final ChannelKind kind;

  String get defaultPatch => patches.first;
}

/// How a drawn wave is stored on chips without a public wave RAM.
class WaveHw {
  const WaveHw({
    this.length = 32,
    this.bits = 4,
    this.volumeSteps = 16,
    this.quantize,
  });

  /// Samples per cycle and bits per sample.
  final int length, bits;

  /// Number of volume settings (Game Boy: 4).
  final int volumeSteps;

  /// The pitch the frequency register can really make, or null.
  final double Function(double hz)? quantize;
}

class Machine {
  Machine(this.info, this.channels);

  final ChipInfo info;
  final List<ChannelDef> channels;

  String get id => info.id;
  String get name => info.name;

  /// Frames per second for [region] ([timerHz] for [Region.timer]).
  double fps(Region region, [double timerHz = 60]) {
    final f = info.fps;
    return switch (region) {
      Region.native => f,
      Region.ntsc => f > 55 ? f : 59.94,
      Region.pal => f < 55 ? f : 50.0,
      Region.timer => timerHz.clamp(Song.minTimerHz, Song.maxTimerHz),
    };
  }

  PatchInfo patch(String id) => info.patch(id);

  bool hasPatch(String id) => info.patches.any((p) => p.id == id);

  /// The patch a channel uses for an instrument made for [want].
  String patchFor(int channel, String want) {
    final ch = channels[channel.clamp(0, channels.length - 1)];
    return ch.patches.contains(want) ? want : ch.defaultPatch;
  }

  /// Whether [patchId] plays a wavetable (and so can take a drawn wave).
  bool isWavePatch(String patchId) {
    final p = info.patches.where((x) => x.id == patchId).firstOrNull;
    if (p == null) return false;
    return (p.shape ?? '').toLowerCase() == 'wavetable' ||
        p.id == 'wave' ||
        p.id == 'wavebass';
  }

  /// Can this machine take drawn waves / Locker samples?
  bool get takesWaves =>
      channels.any((c) => c.kind == ChannelKind.wavetable) &&
      info.patches.any((p) => isWavePatch(p.id));
  bool get takesSamples => id == 'paula' || id == 'snes';

  /// Storage for drawn waves where we write our own voice (others write
  /// into the chip's wave RAM).
  WaveHw? get waveHw => switch (id) {
    'gb' => const WaveHw(volumeSteps: 4, quantize: _gbWaveHz),
    'wsg' => const WaveHw(quantize: _wsgHz),
    _ => null,
  };

  /// Names of the discrete shapes of a patch (duty cycles, waves...), or
  /// null when its shape control is continuous (0–15) or missing.
  List<String>? shapeNames(String patchId) =>
      _shapes['$id/$patchId'] ??
      (isWavePatch(patchId) ? _shapes['$id/wave'] : null);

  /// How many shape values the patch has (1 = none).
  int shapeCount(String patchId) {
    final names = shapeNames(patchId);
    if (names != null) return names.length;
    return patch(patchId).shape == null ? 1 : 16;
  }

  /// The chip's shape control (0–1) for shape value [s].
  double timbre(String patchId, int s) {
    final names = shapeNames(patchId);
    if (names != null) {
      return (s.clamp(0, names.length - 1) + 0.5) / names.length;
    }
    return s.clamp(0, 15) / 15;
  }

  String shapeLabel(String patchId, int s) {
    final names = shapeNames(patchId);
    if (names != null) return names[s.clamp(0, names.length - 1)];
    final what = patch(patchId).shape;
    return what == null ? '—' : '$what ${s.clamp(0, 15)}';
  }

  /// A new song's instruments: one per default channel sound.
  List<Instrument> defaultInstruments() {
    final seen = <String>{};
    return [
      for (final c in channels)
        if (seen.add(c.defaultPatch))
          Instrument(name: patch(c.defaultPatch).name, patch: c.defaultPatch),
    ];
  }

  Song newSong() => Song(
    name: 'New ${info.name} song',
    machine: id,
    patterns: [Pattern(channels.length, 64)],
    order: [0],
    instruments: defaultInstruments(),
  );
}

const _waves8 = [
  'Sine',
  'Triangle',
  'Saw',
  'Organ',
  'Hollow',
  'Reedy',
  'Growl',
  'Jagged',
];

const _sccWaves = [
  'Sine',
  'Saw',
  'Square',
  'Organ',
  'Thin pulse',
  'Brass',
  'Triangle',
  'Bell',
];

const _duty4 = ['12.5%', '25%', '50%', '75%'];

const _shapes = <String, List<String>>{
  'gb/pulse': _duty4,
  'gb/wave': _waves8,
  'gb/noise': ['Long', 'Short'],
  'nes/pulse': _duty4,
  'nes/noise': ['Long', 'Short'],
  'vrc6/apu_pulse': _duty4,
  'vrc6/apu_noise': ['Long', 'Short'],
  'wsg/wave': _waves8,
  'scc/wave': _sccWaves,
  'ay/buzz': ['Saw', 'Triangle'],
  'tia/shift': ['Square', 'Lead', 'Bass', 'Buzz', 'Poly 5', 'Noise'],
};

/// Default sounds for channels that can play any of the chip's sounds.
const _defaults = <String, List<String>>{
  'sid': ['pwm', 'saw', 'bass'],
  'ay': ['square', 'square', 'buzz'],
  'tia': ['lead', 'bass'],
  'wsg': ['wave', 'wave', 'bass'],
  'fm': ['brass', 'epiano', 'bass', 'bell', 'growl', 'brass'],
};

double _gbWaveHz(double hz) {
  final x = (2048 - 65536 / hz).round().clamp(0, 2047);
  return 65536 / (2048 - x);
}

double _wsgHz(double hz) {
  final reg = (hz * 1048576 / 96000).round().clamp(1, 1048575);
  return reg * 96000 / 1048576;
}

Machine machineFor(ChipInfo info) {
  final prefer = _defaults[info.id];
  final channels = <ChannelDef>[];
  for (var i = 0; i < info.channels.length; i++) {
    final c = info.channels[i];
    final allowed = [
      for (final p in info.patches)
        if (c.allows(p.id)) p.id,
    ];
    final mine = prefer != null && i < prefer.length ? prefer[i] : null;
    final first = mine != null && allowed.contains(mine)
        ? mine
        : (allowed.contains(c.patch) ? c.patch : allowed.firstOrNull);
    channels.add(
      ChannelDef(
        c.name,
        first == null
            ? [info.patches.first.id]
            : [first, ...allowed.where((p) => p != first)],
        c.kind,
      ),
    );
  }
  return Machine(info, channels);
}

/// Speech chips are not tracker machines (and vocals must earn their place).
bool _isTracker(ChipInfo c) =>
    c.patches.isNotEmpty &&
    c.channels.isNotEmpty &&
    !c.channels.every((x) => x.kind == ChannelKind.speech);

/// Every tracker machine in the catalog, in catalog order.
List<Machine> get machines => [
  for (final c in chipCatalog)
    if (_isTracker(c)) _cache[c.id] ??= machineFor(c),
];

final _cache = <String, Machine>{};

/// The machine for a catalog id (the first machine if it's gone).
Machine machineById(String id) {
  final all = machines;
  return all.firstWhere((m) => m.id == id, orElse: () => all.first);
}

int channelsFor(String id) => machineById(id).channels.length;
