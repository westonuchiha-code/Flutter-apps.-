part of 'weapons.dart';

// Swords, in parts: the grip along z through the origin (the middle of
// the fist), its back end (where the pommel goes) at -back; the guard at
// [_guardZ]; the blade to +z from its base, where its guard puts it, its
// edges up (+y) and down (-y). A single edge cuts downwards, on the
// knuckles' side; a knuckle bow runs down there too.

const _guardZ = 0.066;

Vector3 _yz(double y, double z, [double x = 0]) => Vector3(x, y, z);

/// The grip: six sides, from [back] behind the fist to the guard; [r]
/// its radius. [bands]: rings of [bandSlot] along it (a wrapped grip).
void _grip(
  _Builder b,
  double back, {
  double r = 0.0165,
  int bands = 0,
  int bandSlot = _metal,
  double front = _guardZ,
}) {
  const sides = 6;
  List<(double, double)> ring(double rr) => [
    for (var k = 0; k < sides; k++)
      (
        rr * math.cos(k * 2 * math.pi / sides),
        rr * 1.15 * math.sin(k * 2 * math.pi / sides),
      ),
  ];
  Vector3 xy(double x, double y, double z) => Vector3(x, y, z);
  b.prism(ring(r), -back, front, xy, _wrap, capLo: false, capHi: false);
  final step = (front + back) / (bands + 1);
  for (var k = 1; k <= bands; k++) {
    final z = -back + step * k;
    b.prism(ring(r * 1.14), z - step * 0.22, z + step * 0.22, xy, bandSlot);
  }
}

/// A blade between its [tops] and [bottoms] (y, z) edge points, station
/// by station; the last may meet in a point. [spine]: a single edge, the
/// top a flat back. [th]: half its thickness.
void _bladeEdges(
  _Builder b,
  List<(double, double)> tops,
  List<(double, double)> bottoms, {
  double th = 0.0095,
  bool spine = false,
  double core = 0.29,
  int edge = _main,
  int middle = _second,
}) {
  List<Vector3> section(int j) {
    final (ty, tz) = tops[j];
    final (by, bz) = bottoms[j];
    final w = math.sqrt((ty - by) * (ty - by) + (tz - bz) * (tz - bz));
    final t = math.min(th, w * 0.4);
    (double, double) at(double f) => (ty + (by - ty) * f, tz + (bz - tz) * f);
    final (ay, az) = at(spine ? 0 : core);
    final (cy, cz) = at(1 - core);
    return [
      _yz(ty, tz),
      _yz(ay, az, t),
      _yz(cy, cz, t),
      _yz(by, bz),
      _yz(cy, cz, -t),
      _yz(ay, az, -t),
    ];
  }

  final n = tops.length;
  for (var j = 0; j + 1 < n; j++) {
    final a = section(j), c = section(j + 1);
    final inside = Vector3.zero();
    for (final p in [...a, ...c]) {
      inside.add(p);
    }
    inside
      ..scale(1 / 12)
      ..x = 0;
    for (var k = 0; k < 6; k++) {
      final m = (k + 1) % 6;
      final isCore = k == 1 || k == 4;
      final top = k == 0 || k == 5;
      b.face(
        [a[k], a[m], c[m], c[k]],
        isCore ? middle : (spine && top ? _metal : edge),
        inside: inside,
        tone: isCore ? 0.25 + 0.5 * j / n : (top ? 0.2 : 0.62),
      );
    }
  }
  // The ends, where they are cut square.
  for (final j in [0, n - 1]) {
    final s = section(j);
    if ((s[0] - s[3]).length2 < 1e-8) continue;
    final inside = Vector3(
      0,
      (s[0].y + s[3].y) / 2,
      s[0].z + (j == 0 ? 1 : -1),
    );
    b.face(s, edge, inside: inside, tone: 0.5);
  }
}

/// A blade along a centre line of stations (y, z, half width above,
/// half width below): the edges stand off the line square to it.
void _bladeLine(
  _Builder b,
  List<(double, double, double, double)> line, {
  double th = 0.0095,
  bool spine = false,
  double core = 0.29,
  int edge = _main,
  int middle = _second,
}) {
  final tops = <(double, double)>[], bottoms = <(double, double)>[];
  for (var j = 0; j < line.length; j++) {
    final (y0, z0, _, _) = line[math.max(0, j - 1)];
    final (y1, z1, _, _) = line[math.min(line.length - 1, j + 1)];
    var ty = y1 - y0, tz = z1 - z0;
    final l = math.sqrt(ty * ty + tz * tz);
    ty /= l;
    tz /= l;
    // (Up is the line's left: +y for a blade along +z.)
    final ny = tz, nz = -ty;
    final (y, z, up, down) = line[j];
    tops.add((y + ny * up, z + nz * up));
    bottoms.add((y - ny * down, z - nz * down));
  }
  _bladeEdges(
    b,
    tops,
    bottoms,
    th: th,
    spine: spine,
    core: core,
    edge: edge,
    middle: middle,
  );
}

/// A straight cross guard along y from [lo] to [hi], [w] deep in z,
/// with balls of radius [knob] on its ends (none: 0).
void _crossGuard(
  _Builder b, {
  required double lo,
  required double hi,
  double w = 0.022,
  double t = 0.017,
  double knob = 0.0,
  double z = _guardZ + 0.004,
}) {
  b.prism(
    [(lo, z - w / 2), (hi, z - w / 2), (hi, z + w / 2), (lo, z + w / 2)],
    -t,
    t,
    (y, zz, x) => Vector3(x, y, zz),
    _metal,
    tone: 0.35,
  );
  if (knob > 0) {
    b.ball(_yz(hi + knob * 0.6, z), knob, _metal);
    b.ball(_yz(lo - knob * 0.6, z), knob, _metal);
  }
}

/// A pommel that hooks down (to the knuckles' side) like a bird's head.
void _hookPommel(_Builder b, double back, {double drop = 0.035}) {
  b.bar(
    [
      _yz(0, -back + 0.01),
      _yz(-drop * 0.25, -back - 0.025),
      _yz(-drop * 0.8, -back - 0.035),
      _yz(-drop * 1.2, -back - 0.02),
    ],
    0.016,
    _metal,
    sides: 6,
  );
  b.ball(_yz(-drop * 1.25, -back - 0.016), 0.015, _gem);
}

// ---- the parts' kinds

class _GripDef {
  const _GripDef(this.bandSlot);

  /// The bands' colour (null: a grip without bands).
  final int? bandSlot;
}

class _PommelDef {
  const _PommelDef(this.build);
  final void Function(_Builder b, double back, _Opts o) build;

  /// The slot its material changes.
  int get slot => _metal;
}

class _GuardDef {
  const _GuardDef(this.build, this.bladeAt, {this.slot = _metal});

  /// Builds it (a knuckle bow reaches the grip's end, [back]).
  final void Function(_Builder b, double back, _Opts o) build;

  /// Where the blade's base sits, past [_guardZ].
  final double bladeAt;
  final int slot;
}

class _BladeDef {
  const _BladeDef(this.build, {required this.length, this.mid = _straight});

  /// Builds it from its base at z0; gives its painter (null: none).
  final _Paint? Function(_Builder b, double z0, _Opts o) build;

  /// How long it is from its base, as made.
  final double length;

  /// Its middle line's height at a distance along it (a curved blade's
  /// curve): its width grows and shrinks round that.
  final double Function(double along) mid;
}

double _straight(double along) => 0;

// ---- options

const _material = WeaponOption.material('material', 'Material');
const _size = WeaponOption('size', 'Size', min: 0.6, max: 1.6, value: 1);
const _guardWidth = WeaponOption(
  'width',
  'Width',
  min: 0.75,
  max: 1.8,
  value: 1,
  steps: 21,
);
const _bladeLength = WeaponOption(
  'length',
  'Length',
  min: 0.6,
  max: 1.5,
  value: 1,
  steps: 18,
);
const _bladeWidth = WeaponOption(
  'width',
  'Width',
  min: 0.6,
  max: 1.6,
  value: 1,
);
const _bladeCurve = WeaponOption('curve', 'Curve', min: -1, max: 1, value: 0);
const _bladeOptions = [_bladeLength, _bladeWidth, _bladeCurve, _material];

/// The tooth shapes (a paddle's).
const _toothShapes = ['Shard', 'Block', 'Triangle', 'Round', 'Saw'];
const _carvingNames = ['Sun', 'Panels', 'Plain'];

/// The teeth's last material choice: jewel and black, turn about (the
/// first paddle's). (Its index: after the 14 materials.)
const _toothAlternate = 14;

List<WeaponOption> _paddleOptions({
  required double teeth,
  required double shape,
  required double material,
  required double carving,
}) => [
  ..._bladeOptions,
  WeaponOption(
    'teeth',
    'Teeth',
    min: 0,
    max: 10,
    value: teeth,
    unit: WeaponUnit.count,
    steps: 10,
  ),
  WeaponOption.choice('toothShape', 'Tooth shape', _toothShapes, value: shape),
  WeaponOption.material(
    'toothMaterial',
    'Tooth material',
    value: material,
    extra: const ['Jewel and black'],
  ),
  const WeaponOption(
    'toothSize',
    'Tooth size',
    min: 0.5,
    max: 1.6,
    value: 1,
    steps: 22,
  ),
  WeaponOption.choice('carving', 'Carving', _carvingNames, value: carving),
];

// ---- the lists

final _blades = <WeaponPart>[
  WeaponPart(
    'leaf',
    'Leaf blade',
    WeaponSlot.blade,
    _BladeDef(_leafBlade, length: 0.52),
    options: _bladeOptions,
  ),
  WeaponPart(
    'long',
    'Long blade',
    WeaponSlot.blade,
    _BladeDef(_longBlade, length: 0.98),
    options: _bladeOptions,
  ),
  WeaponPart(
    'twinFang',
    'Twin fang',
    WeaponSlot.blade,
    _BladeDef(_twinFangBlade, length: 0.7, mid: _twinFangMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'cleaver',
    'Cleaver',
    WeaponSlot.blade,
    _BladeDef(_cleaverBlade, length: 0.53, mid: _cleaverMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'katana',
    'Katana',
    WeaponSlot.blade,
    _BladeDef(_katanaBlade, length: 0.68, mid: _katanaMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'kopis',
    'Kopis',
    WeaponSlot.blade,
    _BladeDef(_kopisBlade, length: 0.46, mid: _kopisMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'kampilan',
    'Kampilan',
    WeaponSlot.blade,
    _BladeDef(_kampilanBlade, length: 0.82),
    options: _bladeOptions,
  ),
  WeaponPart(
    'kampilanFirst',
    'Kampilan (first)',
    WeaponSlot.blade,
    _BladeDef(_kampilanFirstBlade, length: 0.82),
    options: _bladeOptions,
  ),
  WeaponPart(
    'backsword',
    'Backsword',
    WeaponSlot.blade,
    _BladeDef(_backswordBlade, length: 0.86, mid: _backswordMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'hook',
    'Hook blade',
    WeaponSlot.blade,
    _BladeDef(_hookBlade, length: 0.4),
    options: [
      ..._bladeOptions,
      WeaponOption(
        'spikes',
        'Back spikes',
        min: 0,
        max: 4,
        value: 2,
        unit: WeaponUnit.count,
        steps: 4,
      ),
      WeaponOption(
        'spikeSize',
        'Spike size',
        min: 0.5,
        max: 1.8,
        value: 1,
        steps: 26,
      ),
    ],
  ),
  WeaponPart(
    'crescent',
    'Crescent',
    WeaponSlot.blade,
    _BladeDef(_crescentBlade, length: 0.6, mid: _crescentMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'crescentFirst',
    'Crescent (first)',
    WeaponSlot.blade,
    _BladeDef(_crescentFirstBlade, length: 0.6, mid: _crescentMid),
    options: _bladeOptions,
  ),
  WeaponPart(
    'paddle',
    'Glass paddle',
    WeaponSlot.blade,
    _BladeDef(_paddleBlade, length: 0.58),
    options: _paddleSun,
  ),
  WeaponPart(
    'paddleFirst',
    'Glass paddle (first)',
    WeaponSlot.blade,
    _BladeDef(_paddleFirstBlade, length: 0.58),
    options: _paddlePanels,
  ),
  WeaponPart(
    'sevenBranch',
    'Seven branch',
    WeaponSlot.blade,
    _BladeDef(_sevenBranchBlade, length: 0.65),
    options: [
      ..._bladeOptions,
      WeaponOption(
        'branches',
        'Branches',
        min: 0,
        max: 8,
        value: 6,
        unit: WeaponUnit.count,
        steps: 8,
      ),
    ],
  ),
];

final _paddleSun = _paddleOptions(teeth: 5, shape: 0, material: 0, carving: 0);
final _paddlePanels = _paddleOptions(
  teeth: 8,
  shape: 1,
  material: _toothAlternate.toDouble(),
  carving: 1,
);

const _guards = <WeaponPart>[
  WeaponPart(
    'wings',
    'Swept wings',
    WeaponSlot.guard,
    _GuardDef(_wingsGuard, 0.03),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'cross',
    'Knobbed cross',
    WeaponSlot.guard,
    _GuardDef(_crossKnobGuard, 0.02),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'knuckleBow',
    'Knuckle bow',
    WeaponSlot.guard,
    _GuardDef(_knuckleBowGuard, 0.012),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'tsuba',
    'Round guard',
    WeaponSlot.guard,
    _GuardDef(_tsubaGuard, 0.03),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'stub',
    'Stub cross',
    WeaponSlot.guard,
    _GuardDef(_stubGuard, 0.016),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'flared',
    'Flared plates',
    WeaponSlot.guard,
    _GuardDef(_flaredGuard, 0.016),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'basket',
    'Basket',
    WeaponSlot.guard,
    _GuardDef(_basketGuard, 0.008),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'basketFirst',
    'Basket (first)',
    WeaponSlot.guard,
    _GuardDef(_basketFirstGuard, 0.008),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'collar',
    'Collar',
    WeaponSlot.guard,
    _GuardDef(_collarGuard, 0.016),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'flaredGem',
    'Jewelled cross',
    WeaponSlot.guard,
    _GuardDef(_flaredGemGuard, 0.018),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'paddleCollar',
    'Flared collar',
    WeaponSlot.guard,
    _GuardDef(_paddleCollarGuard, 0.03, slot: _wrap),
    options: [_guardWidth, _material],
  ),
  WeaponPart(
    'ringCollar',
    'Ring collar',
    WeaponSlot.guard,
    _GuardDef(_ringCollarGuard, 0.02),
    options: [_guardWidth, _material],
  ),
];

const _gripLength = WeaponOption(
  'length',
  'Length',
  min: 0.05,
  max: 0.22,
  value: 0.085,
  unit: WeaponUnit.cm,
  steps: 17,
);
const _gripThick = WeaponOption(
  'thick',
  'Thickness',
  min: 0.013,
  max: 0.022,
  value: 0.0165,
  unit: WeaponUnit.cm,
  steps: 18,
);
WeaponOption _bands(double n) => WeaponOption(
  'bands',
  'Bands',
  min: 0,
  max: 8,
  value: n,
  unit: WeaponUnit.count,
  steps: 8,
);

final _grips = <WeaponPart>[
  const WeaponPart(
    'plain',
    'Plain',
    WeaponSlot.grip,
    _GripDef(null),
    options: [_gripLength, _gripThick, _material],
  ),
  WeaponPart(
    'banded',
    'Metal bands',
    WeaponSlot.grip,
    const _GripDef(_metal),
    options: [_gripLength, _gripThick, _bands(2), _material],
  ),
  WeaponPart(
    'wrapped',
    'Jewel bands',
    WeaponSlot.grip,
    const _GripDef(_gem),
    options: [_gripLength, _gripThick, _bands(6), _material],
  ),
  WeaponPart(
    'dark',
    'Dark bands',
    WeaponSlot.grip,
    const _GripDef(_dark),
    options: [_gripLength, _gripThick, _bands(3), _material],
  ),
];

const _pommels = <WeaponPart>[
  WeaponPart(
    'stone',
    'Cut stone',
    WeaponSlot.pommel,
    _PommelDef(_stonePommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'hook',
    "Bird's head",
    WeaponSlot.pommel,
    _PommelDef(_hookPommelPart),
    options: [
      WeaponOption(
        'drop',
        'Hook',
        min: 0.02,
        max: 0.07,
        value: 0.035,
        unit: WeaponUnit.cm,
        steps: 10,
      ),
      _size,
      _material,
    ],
  ),
  WeaponPart(
    'ball',
    'Ball',
    WeaponSlot.pommel,
    _PommelDef(_ballPommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'cap',
    'End cap',
    WeaponSlot.pommel,
    _PommelDef(_capPommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'jaw',
    'Open jaw',
    WeaponSlot.pommel,
    _PommelDef(_jawPommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'spike',
    'Disc and spike',
    WeaponSlot.pommel,
    _PommelDef(_spikePommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'beads',
    'Beaded knobs',
    WeaponSlot.pommel,
    _PommelDef(_beadsPommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'disc',
    'Disc',
    WeaponSlot.pommel,
    _PommelDef(_discPommel),
    options: [_size, _material],
  ),
  WeaponPart(
    'ring',
    'Ring',
    WeaponSlot.pommel,
    _PommelDef(_ringPommel),
    options: [_size, _material],
  ),
];

/// [z] of a hilt drawn for a grip [ref] long, for one [back] long (a
/// knuckle bow stretches with the grip).
double _zFor(double z, double back, double ref) =>
    _guardZ + (z - _guardZ) * (_guardZ + back) / (_guardZ + ref);

/// Builds [part] with every point's y times [k] (a guard's width).
void _wide(_Builder b, double k, void Function() part) =>
    b.with_(part, warp: (p) => Vector3(p.x, p.y * k, p.z));

// ---- grips are [_grip]; pommels

void _stonePommel(_Builder b, double back, _Opts o) {
  Vector3 xy(double x, double y, double z) => Vector3(x, y, z);
  b.prism(
    [
      for (var k = 0; k < 6; k++)
        (0.021 * math.cos(k * math.pi / 3), 0.024 * math.sin(k * math.pi / 3)),
    ],
    -back - 0.012,
    -back + 0.006,
    xy,
    _metal,
    tone: 0.7,
  );
  b.jewel(
    Vector3(0, 0, -back - 0.036),
    Vector3(0, 0, 0.032),
    Vector3(0.024, 0, 0),
    Vector3(0, 0.032, 0),
    _metal,
  );
}

void _hookPommelPart(_Builder b, double back, _Opts o) =>
    _hookPommel(b, back, drop: o['drop']);

void _ballPommel(_Builder b, double back, _Opts o) =>
    b.ball(_yz(0, -back - 0.012), 0.02, _metal);

void _capPommel(_Builder b, double back, _Opts o) =>
    b.rod(_yz(0, -back - 0.012), _yz(0, -back + 0.004), 0.02, _metal, sides: 6);

/// A forked pommel like an open jaw, a tuft between its jaws.
void _jawPommel(_Builder b, double back, _Opts o) {
  b.bar(
    [_yz(0, -back + 0.01), _yz(0.012, -back - 0.03), _yz(0.055, -back - 0.09)],
    0.012,
    _metal,
    sides: 5,
  );
  b.bar(
    [
      _yz(0, -back + 0.01),
      _yz(-0.012, -back - 0.03),
      _yz(-0.04, -back - 0.085),
    ],
    0.012,
    _metal,
    sides: 5,
  );
  b.jewel(
    _yz(0.004, -back - 0.06),
    Vector3(0, 0.004, -0.03),
    Vector3(0.012, 0, 0),
    Vector3(0, 0.015, 0),
    _gem,
  );
}

void _spikePommel(_Builder b, double back, _Opts o) {
  b.rod(_yz(0, -back - 0.004), _yz(0, -back - 0.022), 0.034, _metal, sides: 8);
  b.rod(
    _yz(0, -back - 0.022),
    _yz(0, -back - 0.085),
    0.008,
    _metal,
    sides: 4,
    r2: 0.0,
  );
  b.ball(_yz(0, -back - 0.03), 0.012, _gem);
}

/// Two beaded knobs and a point (the hook blade's).
void _beadsPommel(_Builder b, double back, _Opts o) {
  for (final (z, r) in const [(-0.002, 0.03), (-0.048, 0.034)]) {
    final zz = -back + z;
    b.rod(_yz(0, zz + 0.018), _yz(0, zz), r * 0.7, _metal, sides: 8, r2: r);
    b.rod(_yz(0, zz), _yz(0, zz - 0.018), r, _metal, sides: 8, r2: r * 0.7);
  }
  b.rod(_yz(0, -back - 0.066), _yz(0, -back - 0.09), 0.008, _metal, r2: 0.0);
}

void _discPommel(_Builder b, double back, _Opts o) =>
    b.rod(_yz(0, -back), _yz(0, -back - 0.03), 0.028, _metal, sides: 8);

/// A ring standing in the blade's plane, a jewel in it.
void _ringPommel(_Builder b, double back, _Opts o) {
  final rc = -back - 0.03;
  const rr = 0.03;
  b.bar(
    [
      for (var k = 0; k <= 8; k++)
        _yz(
          rr * math.sin(k * math.pi / 4),
          rc - rr * math.cos(k * math.pi / 4),
        ),
    ],
    0.008,
    _metal,
    sides: 5,
  );
  b.ball(_yz(0, rc), 0.012, _gem);
}

// ---- guards

/// The first two's: swept wings and a jewel.
void _wingsGuard(_Builder b, double back, _Opts o) {
  final wing = 0.1 * o['width'];
  for (final s in [1.0, -1.0]) {
    b.prism(
      [
        (0, _guardZ - 0.004),
        (s * wing * 0.8, _guardZ + 0.008),
        (s * wing, _guardZ + 0.05),
        (s * wing * 0.55, _guardZ + 0.032),
        (0, _guardZ + 0.036),
      ],
      -0.017,
      0.017,
      (y, z, x) => Vector3(x, y, z),
      _metal,
      tone: s > 0 ? 0.3 : 0.6,
    );
  }
  b.jewel(
    Vector3(0, 0, _guardZ + 0.016),
    Vector3(0.03, 0, 0),
    Vector3(0, 0.018, 0),
    Vector3(0, 0, 0.018),
    _gem,
  );
}

/// A cross guard with knobbed ends, and langets: a short tongue of the
/// guard down the blade.
void _crossKnobGuard(_Builder b, double back, _Opts o) {
  final w = o['width'];
  _crossGuard(b, lo: -0.085 * w, hi: 0.085 * w, knob: 0.017, w: 0.026);
  b.prism(
    [(-0.012, _guardZ), (0.012, _guardZ), (0.0, _guardZ + 0.07)],
    -0.012,
    0.012,
    (y, z, x) => Vector3(x, y, z),
    _metal,
    tone: 0.25,
  );
}

/// The cleaver's: a plate across the blade's root, a little hook of a
/// quillon curling up at the back and a D-shaped knuckle bow round the
/// fingers to the pommel.
void _knuckleBowGuard(_Builder b, double back, _Opts o) =>
    _wide(b, o['width'], () {
      b.prism(
        [
          (-0.08, _guardZ - 0.008),
          (0.03, _guardZ - 0.008),
          (0.03, _guardZ + 0.012),
          (-0.08, _guardZ + 0.012),
        ],
        -0.014,
        0.014,
        (y, z, x) => Vector3(x, y, z),
        _metal,
        tone: 0.35,
      );
      b.bar(
        [
          _yz(0.028, _guardZ + 0.002),
          _yz(0.05, _guardZ + 0.015),
          _yz(0.058, _guardZ + 0.045),
          _yz(0.045, _guardZ + 0.06),
        ],
        0.009,
        _metal,
      );
      double z(double v) => _zFor(v, back, 0.085);
      b.bar(
        [
          _yz(-0.078, _guardZ + 0.002),
          _yz(-0.085, z(0.01)),
          _yz(-0.078, z(-0.05)),
          _yz(-0.05, -back - 0.01),
          _yz(0, -back - 0.012),
        ],
        0.009,
        _metal,
      );
    });

/// A round guard (eight sided) and the collar above it.
void _tsubaGuard(_Builder b, double back, _Opts o) {
  final r = 0.048 * o['width'];
  b.prism(
    [
      for (var k = 0; k < 8; k++)
        (
          r * math.cos((k + 0.5) * math.pi / 4),
          r * math.sin((k + 0.5) * math.pi / 4),
        ),
    ],
    _guardZ - 0.006,
    _guardZ + 0.006,
    (x, y, z) => Vector3(x * 0.8, y, z),
    _metal,
    tone: 0.3,
  );
  b.rod(
    _yz(0, _guardZ + 0.006),
    _yz(0, _guardZ + 0.03),
    0.017,
    _metal,
    sides: 6,
  );
}

/// A stub of a cross guard (the kopis's), deep enough to meet the blade.
void _stubGuard(_Builder b, double back, _Opts o) {
  final w = o['width'];
  _crossGuard(b, lo: -0.038 * w, hi: 0.03 * w, w: 0.024, knob: 0.012);
}

/// Flared guard plates (the kampilan's).
void _flaredGuard(_Builder b, double back, _Opts o) => _wide(b, o['width'], () {
  for (final s in [1.0, -1.0]) {
    b.prism(
      [
        (0, _guardZ - 0.006),
        (s * 0.07, _guardZ - 0.024),
        (s * 0.085, _guardZ + 0.005),
        (s * 0.04, _guardZ + 0.016),
        (0, _guardZ + 0.016),
      ],
      -0.013,
      0.013,
      (y, z, x) => Vector3(x, y, z),
      _metal,
      tone: s > 0 ? 0.3 : 0.55,
    );
  }
});

/// A basket hilt: a broad plate round the blade's root, a knuckle bow
/// ([bowW] wide, [bowT] thick, out to [out]) round the fingers and, with
/// [bars], a bar each side inside it and a hoop round them; langets up
/// both flats of the blade.
void _basket(
  _Builder b,
  double back,
  _Opts o, {
  required double out,
  required double bowW,
  required double bowT,
  required bool bars,
}) => _wide(b, o['width'], () {
  double z(double v) => _zFor(v, back, 0.085);
  b.prism(
    [
      for (var k = 0; k < 8; k++)
        (
          0.06 * math.cos((k + 0.5) * math.pi / 4) - 0.015,
          0.032 * math.sin((k + 0.5) * math.pi / 4),
        ),
    ],
    _guardZ - 0.006,
    _guardZ + 0.008,
    (y, x, z) => Vector3(x, y, z),
    _metal,
    tone: 0.3,
  );
  final bow = [
    _yz(-0.07, _guardZ),
    _yz(-out, z(0.02)),
    _yz(-out + 0.002, z(-0.04)),
    _yz(bars ? -0.062 : -0.055, -back - 0.0),
    _yz(-0.015, -back - 0.01),
  ];
  for (var k = 0; k + 1 < bow.length; k++) {
    final a = bow[k], c = bow[k + 1];
    b.prism(
      [(-bowW, 0), (bowW, 0), (bowW, 1), (-bowW, 1)],
      -bowT,
      bowT,
      (x, t, d) {
        final p = a + (c - a) * t;
        // (The plate's thickness lies across the bow.)
        final dir = (c - a)..normalize();
        final out = Vector3(0, dir.z, -dir.y);
        return p + out * d + Vector3(x, 0, 0);
      },
      _metal,
      tone: 0.25 + 0.1 * k,
    );
  }
  if (bars) {
    for (final s in [1.0, -1.0]) {
      b.bar(
        [
          _yz(-0.03, _guardZ, s * 0.028),
          _yz(-0.066, z(0.016), s * 0.046),
          _yz(-0.066, z(-0.042), s * 0.046),
          _yz(-0.03, -back, s * 0.02),
        ],
        0.01,
        _metal,
        tone: 0.5,
      );
      b.bar(
        [_yz(-0.02, z(-0.012), s * 0.05), _yz(-0.096, z(-0.012), s * 0.03)],
        0.009,
        _metal,
        tone: 0.35,
      );
    }
  }
  const z0 = _guardZ + 0.008;
  for (final x in [1.0, -1.0]) {
    b.prism(
      [(-0.006, z0), (0.012, z0), (0.012, z0 + 0.13), (0.003, z0 + 0.16)],
      x * 0.008,
      x * 0.0125,
      (y, z, xx) => Vector3(xx, y, z),
      _metal,
      tone: 0.2,
    );
  }
});

void _basketGuard(_Builder b, double back, _Opts o) =>
    _basket(b, back, o, out: 0.098, bowW: 0.03, bowT: 0.009, bars: true);

/// The basket as it was first drawn: a narrower bow, no bars.
void _basketFirstGuard(_Builder b, double back, _Opts o) =>
    _basket(b, back, o, out: 0.082, bowW: 0.022, bowT: 0.005, bars: false);

/// A plain collar (the hook blade's).
void _collarGuard(_Builder b, double back, _Opts o) => b.rod(
  _yz(0, _guardZ - 0.004),
  _yz(0, _guardZ + 0.018),
  0.024 * o['width'],
  _metal,
  sides: 6,
);

/// A cross guard with flared ends and a jewel (the crescent sabre's).
void _flaredGemGuard(_Builder b, double back, _Opts o) {
  _wide(b, o['width'], () {
    for (final s in [1.0, -1.0]) {
      b.prism(
        [
          (0, _guardZ - 0.01),
          (s * 0.07, _guardZ - 0.01),
          (s * 0.09, _guardZ + 0.004),
          (s * 0.07, _guardZ + 0.018),
          (0, _guardZ + 0.018),
        ],
        -0.014,
        0.014,
        (y, z, x) => Vector3(x, y, z),
        _metal,
        tone: s > 0 ? 0.3 : 0.55,
      );
    }
  });
  b.ball(_yz(0, _guardZ + 0.004, 0.0), 0.018, _gem);
}

/// A collar flaring to the blade (the paddle's), in the grip's colour.
void _paddleCollarGuard(_Builder b, double back, _Opts o) {
  final w = o['width'];
  b.rod(
    _yz(0, _guardZ - 0.01),
    _yz(0, _guardZ + 0.03),
    0.02 * w,
    _wrap,
    sides: 6,
    r2: 0.03 * w,
  );
}

/// A broad ring of a collar (the seven-branch sword's).
void _ringCollarGuard(_Builder b, double back, _Opts o) => b.rod(
  _yz(0, _guardZ - 0.004),
  _yz(0, _guardZ + 0.02),
  0.026 * o['width'],
  _metal,
  sides: 8,
);

// ---- blades (each from its base at z0)

/// A blade of (distance from the base, half width) stations (the first
/// two swords').
void _stationBlade(
  _Builder b,
  double z0,
  List<(double, double)> blade, {
  double th = 0.0095,
}) => _bladeLine(b, [for (final (d, w) in blade) (0.0, z0 + d, w, w)], th: th);

_Paint? _leafBlade(_Builder b, double z0, _Opts o) {
  _stationBlade(b, z0, const [
    (0.0, 0.038),
    (0.07, 0.033),
    (0.31, 0.056),
    (0.43, 0.042),
    (0.52, 0.0),
  ]);
  return null;
}

/// (Broader than at first: a long thin blade vanished on a small
/// screen.)
_Paint? _longBlade(_Builder b, double z0, _Opts o) {
  _stationBlade(b, z0, th: 0.011, const [
    (0.0, 0.058),
    (0.1, 0.048),
    (0.7, 0.043),
    (0.86, 0.036),
    (0.98, 0.0),
  ]);
  return null;
}

double _twinFangCy(double t) => 0.13 * t * t;
double _twinFangMid(double along) =>
    _twinFangCy((along / 0.66).clamp(0.0, 1.0));

/// A curved sabre whose point splits in two.
_Paint? _twinFangBlade(_Builder b, double z0, _Opts o) {
  const len = 0.66;
  // The blade rises along a curve; spine on top, edge below.
  _bladeLine(b, [
    for (final (t, up, down) in const [
      (0.0, 0.019, 0.025),
      (0.25, 0.02, 0.028),
      (0.5, 0.02, 0.03),
      (0.75, 0.019, 0.03),
      (0.86, 0.018, 0.028),
    ])
      (_twinFangCy(t), z0 + len * t, up, down),
  ], spine: true);
  // The split: two fangs from the end.
  final (ey, ez) = (_twinFangCy(0.86), z0 + len * 0.86);
  _bladeLine(b, [
    (ey + 0.01, ez - 0.01, 0.014, 0.012),
    (ey + 0.04, ez + 0.07, 0.012, 0.01),
    (ey + 0.075, ez + 0.13, 0.0, 0.0),
  ], spine: true);
  _bladeLine(b, [
    (ey - 0.012, ez - 0.01, 0.012, 0.014),
    (ey - 0.012, ez + 0.06, 0.011, 0.012),
    (ey + 0.0, ez + 0.11, 0.0, 0.0),
  ]);
  return null;
}

double _cleaverMid(double along) {
  const pts = [
    (0.0, -0.008),
    (0.18, -0.014),
    (0.36, -0.02),
    (0.47, -0.029),
    (0.53, -0.035),
  ];
  return _interp(pts, along);
}

/// [pts] (x, y) read at [x], straight between them.
double _interp(List<(double, double)> pts, double x) {
  if (x <= pts.first.$1) return pts.first.$2;
  for (var k = 0; k + 1 < pts.length; k++) {
    final (x0, y0) = pts[k];
    final (x1, y1) = pts[k + 1];
    if (x <= x1) return y0 + (y1 - y0) * (x - x0) / (x1 - x0);
  }
  return pts.last.$2;
}

/// A broad cleaver: the spine on top dipping to a clipped point low
/// down.
_Paint? _cleaverBlade(_Builder b, double z0, _Opts o) {
  _bladeEdges(
    b,
    [
      (0.02, z0),
      (0.022, z0 + 0.18),
      (0.022, z0 + 0.36),
      (0.0, z0 + 0.47),
      (-0.035, z0 + 0.53),
    ],
    [
      (-0.036, z0),
      (-0.05, z0 + 0.18),
      (-0.062, z0 + 0.36),
      (-0.058, z0 + 0.46),
      (-0.035, z0 + 0.53),
    ],
    spine: true,
    core: 0.36,
    th: 0.008,
  );
  return null;
}

double _katanaCy(double t) => 0.05 * t * t;
double _katanaMid(double along) => _katanaCy((along / 0.68).clamp(0.0, 1.0));

/// A slightly curved single-edged blade.
_Paint? _katanaBlade(_Builder b, double z0, _Opts o) {
  const len = 0.68;
  _bladeLine(
    b,
    [
      for (final (t, up, down) in const [
        (0.0, 0.016, 0.021),
        (0.4, 0.015, 0.02),
        (0.8, 0.013, 0.019),
        (0.92, 0.012, 0.018),
      ])
        (_katanaCy(t), z0 + len * t, up, down),
      // The point rises to the back's line.
      (_katanaCy(1) + 0.008, z0 + len, 0.0, 0.0),
    ],
    spine: true,
    core: 0.4,
  );
  return null;
}

double _kopisCy(double t) => -0.07 * t * t + 0.025 * math.sin(t * math.pi);
double _kopisMid(double along) => _kopisCy((along / 0.46).clamp(0.0, 1.0));

/// A blade that bends forward to its edge, heavy at the tip.
_Paint? _kopisBlade(_Builder b, double z0, _Opts o) {
  const len = 0.46;
  _bladeLine(
    b,
    [
      for (final (t, up, down) in const [
        (0.0, 0.015, 0.016),
        (0.25, 0.016, 0.022),
        (0.55, 0.017, 0.04),
        (0.78, 0.017, 0.044),
        (0.92, 0.012, 0.03),
      ])
        (_kopisCy(t), z0 + len * t, up, down),
      (_kopisCy(1) - 0.005, z0 + len, 0.0, 0.0),
    ],
    spine: true,
    core: 0.36,
  );
  return null;
}

/// A long blade that widens to an angled end.
void _kampilanBody(_Builder b, double z0) => _bladeEdges(
  b,
  [(0.016, z0), (0.024, z0 + 0.4), (0.032, z0 + 0.72), (0.036, z0 + 0.82)],
  [(-0.016, z0), (-0.024, z0 + 0.4), (-0.034, z0 + 0.72), (-0.034, z0 + 0.78)],
  spine: true,
  core: 0.34,
);

/// The kampilan, with a big spike off its back near the end.
_Paint? _kampilanBlade(_Builder b, double z0, _Opts o) {
  _kampilanBody(b, z0);
  _bladeLine(b, [
    (0.022, z0 + 0.57, 0.024, 0.024),
    (0.07, z0 + 0.64, 0.015, 0.015),
    (0.125, z0 + 0.745, 0.0, 0.0),
  ], th: 0.009);
  return null;
}

/// The kampilan as first drawn: a small spike.
_Paint? _kampilanFirstBlade(_Builder b, double z0, _Opts o) {
  _kampilanBody(b, z0);
  _bladeLine(b, [
    (0.026, z0 + 0.62, 0.011, 0.011),
    (0.06, z0 + 0.67, 0.008, 0.008),
    (0.085, z0 + 0.72, 0.0, 0.0),
  ], th: 0.007);
  return null;
}

double _backswordMid(double along) => -0.0035;

/// A long straight backsword.
_Paint? _backswordBlade(_Builder b, double z0, _Opts o) {
  _bladeEdges(
    b,
    [(0.017, z0), (0.016, z0 + 0.6), (0.015, z0 + 0.8), (0.0, z0 + 0.86)],
    [(-0.024, z0), (-0.023, z0 + 0.6), (-0.021, z0 + 0.8), (-0.006, z0 + 0.86)],
    spine: true,
    core: 0.34,
    th: 0.009,
  );
  return null;
}

/// A broad blade ending in a great hook, spikes off its back.
_Paint? _hookBlade(_Builder b, double z0, _Opts o) {
  _bladeLine(b, [
    (0.0, z0, 0.02, 0.02),
    (0.0, z0 + 0.12, 0.028, 0.03),
    (0.008, z0 + 0.24, 0.034, 0.036),
    (0.03, z0 + 0.34, 0.034, 0.034),
    (0.075, z0 + 0.4, 0.03, 0.03),
    (0.12, z0 + 0.39, 0.022, 0.022),
    (0.145, z0 + 0.35, 0.0, 0.0),
  ], th: 0.009);
  // Spikes off the back (below).
  final n = o.i('spikes'), k = o['spikeSize'];
  for (var i = 0; i < n; i++) {
    final z = 0.1 + i * 0.2 / math.max(2, n);
    _bladeLine(b, [
      (-0.024, z0 + z, 0.01 * k, 0.01 * k),
      (-0.024 - 0.026 * k, z0 + z + 0.025 * k, 0.0, 0.0),
    ], th: 0.006);
  }
  return null;
}

double _crescentCy(double t) => 0.22 * t * t;
double _crescentMid(double along) => _crescentCy((along / 0.6).clamp(0.0, 1.0));

void _crescentLine(
  _Builder b,
  double z0,
  List<(double, double, double)> stations,
) {
  const len = 0.6;
  _bladeLine(
    b,
    [
      for (final (t, up, down) in stations)
        (_crescentCy(t), z0 + len * t, up, down),
      (_crescentCy(1.02), z0 + len * 1.02, 0.0, 0.0),
    ],
    spine: true,
    core: 0.36,
  );
}

/// A deeply curved sabre that broadens near the point (a false edge on
/// its back).
_Paint? _crescentBlade(_Builder b, double z0, _Opts o) {
  _crescentLine(b, z0, const [
    (0.0, 0.015, 0.019),
    (0.35, 0.015, 0.02),
    (0.64, 0.016, 0.022),
    (0.73, 0.056, 0.027),
    (0.89, 0.04, 0.025),
  ]);
  return null;
}

/// The crescent as first drawn: a gentler swell at the tip.
_Paint? _crescentFirstBlade(_Builder b, double z0, _Opts o) {
  _crescentLine(b, z0, const [
    (0.0, 0.017, 0.021),
    (0.35, 0.017, 0.022),
    (0.62, 0.017, 0.023),
    (0.75, 0.03, 0.025),
    (0.9, 0.022, 0.02),
  ]);
  return null;
}

/// A wooden paddle edged with glass teeth along both sides (held like a
/// sword); carvings down its flats. Its teeth run from [toothStart] to
/// [toothEnd] past the base; [mirrored]: the carving reads the other way
/// round on the far flat (the first paddle's).
_Paint? _paddleBody(
  _Builder b,
  double z0,
  _Opts o, {
  required double toothStart,
  required double toothEnd,
  required bool mirrored,
}) {
  const hw = 0.05;
  final z1 = z0 + 0.564;
  // The paddle: a slab, wider to its rounded end.
  final outline = <(double, double)>[
    (-0.032, z0),
    (0.032, z0),
    (hw, z0 + 0.1),
    (hw + 0.008, z1 - 0.06),
    (hw - 0.01, z1 - 0.01),
    (0.02, z1 + 0.012),
    (-0.02, z1 + 0.012),
    (-hw + 0.01, z1 - 0.01),
    (-hw - 0.008, z1 - 0.06),
    (-hw, z0 + 0.1),
  ];
  final zm = (z0 + z1) / 2, zh = (z1 - z0) / 2;
  final carving = o.i('carving');
  b.prism(
    outline,
    -0.013,
    0.013,
    (y, z, x) => Vector3(x, y, z),
    _main,
    tone: 0.45,
    paint: carving == 2
        ? null
        : mirrored
        ? (p) => ((p.z - zm) / zh * (p.x > 0 ? -1 : 1), p.y / 0.062)
        : (p) => ((p.z - zm) / zh, p.y / 0.062),
  );
  // The teeth along both edges.
  final n = o.i('teeth');
  final shape = o.i('toothShape'), size = o['toothSize'];
  final mat = o.i('toothMaterial');
  final alternate = mat == _toothAlternate;
  final slot = mat > 0 && mat < weaponMaterials.length
      ? weaponMaterials[mat].slot!
      : _gem;
  final (poly, th) = switch (shape) {
    1 => (
      const [(0.0, -0.02), (0.028, -0.016), (0.03, 0.016), (0.0, 0.02)],
      0.005,
    ),
    2 => (const [(0.0, -0.035), (0.045, 0.0), (0.0, 0.035)], 0.006),
    3 => (
      [
        (0.0, -0.035),
        for (var k = 1; k < 6; k++)
          (
            0.035 * math.sin(k * math.pi / 6),
            -0.035 * math.cos(k * math.pi / 6),
          ),
        (0.0, 0.035),
      ],
      0.006,
    ),
    4 => (const [(0.0, -0.035), (0.046, 0.028), (0.0, 0.035)], 0.006),
    _ => (
      const [(0.0, -0.04), (0.036, -0.03), (0.05, 0.012), (0.0, 0.04)],
      0.006,
    ),
  };
  var half = 0.0;
  for (final (_, d) in poly) {
    half = math.max(half, d.abs());
  }
  final step = n > 1 ? (toothEnd - toothStart) / (n - 1) : 0.0;
  // (Many teeth shrink along the edge so they do not overlap.)
  final along = size * (n > 1 ? math.min(1.0, step * 0.55 / (half * size)) : 1);
  for (var k = 0; k < n; k++) {
    final z =
        z0 + (n == 1 ? (toothStart + toothEnd) / 2 : toothStart + k * step);
    for (final s in [1.0, -1.0]) {
      final w0 = hw - 0.004 + (z - z0) * 0.016;
      b.prism(
        [for (final (a, d) in poly) (s * (w0 + a * size), z + d * along)],
        -th,
        th,
        (y, zz, x) => Vector3(x, y, zz),
        alternate ? (k.isEven ? _gem : _black) : slot,
        tone: alternate ? 0.3 : (k.isEven ? 0.25 : 0.45),
      );
    }
  }
  return switch (carving) {
    0 => _carvings,
    1 => _panels,
    _ => null,
  };
}

_Paint? _paddleBlade(_Builder b, double z0, _Opts o) =>
    _paddleBody(b, z0, o, toothStart: 0.12, toothEnd: 0.512, mirrored: false);

/// The paddle as first drawn: eight small teeth of glass and obsidian,
/// three carved panels.
_Paint? _paddleFirstBlade(_Builder b, double z0, _Opts o) =>
    _paddleBody(b, z0, o, toothStart: 0.105, toothEnd: 0.511, mirrored: true);

/// The first paddle's carved flats: three panels (a sun, stacked
/// diamonds and a zigzag) along its length (x).
int _panels(double x, double y, WeaponColors c) {
  final wood = _rgb(c.main), cut = _darker(c.main, 0.45);
  final inset = _rgb(c.second), stone = _rgb(c.gem);
  // Panels: -1..-0.4, -0.3..0.3, 0.4..1 along the paddle.
  for (final (cx, kind) in const [(-0.68, 0), (0.0, 1), (0.68, 2)]) {
    final dx = (x - cx).abs(), dy = y.abs();
    if (dx > 0.3 || dy > 0.72) continue;
    if (dx > 0.25 || dy > 0.62) return cut;
    final px = (x - cx) / 0.25, py = y / 0.62;
    switch (kind) {
      case 0:
        final r = math.sqrt(px * px + py * py);
        if (r < 0.34) return stone;
        if (r < 0.46) return cut;
        final a = math.atan2(py, px);
        if (r < 0.9 && (a * 4 / math.pi).floor().isEven) return inset;
        return wood;
      case 1:
        for (final oy in const [-0.5, 0.0, 0.5]) {
          final d = px.abs() + (py - oy).abs() * 2;
          if (d < 0.5) return d < 0.3 ? stone : inset;
        }
        return wood;
      default:
        final zig = (py * 2.5).abs() % 1.0;
        if ((px - (zig - 0.5) * 1.2).abs() < 0.22) return inset;
        return wood;
    }
  }
  return wood;
}

/// A straight blade with branches, turn about on each side, curving up
/// to the point (six: seven points in all).
_Paint? _sevenBranchBlade(_Builder b, double z0, _Opts o) {
  const len = 0.65;
  _bladeLine(b, [
    (0.0, z0, 0.017, 0.017),
    (0.0, z0 + len * 0.5, 0.015, 0.015),
    (0.0, z0 + len * 0.88, 0.013, 0.013),
    (0.0, z0 + len, 0.0, 0.0),
  ], th: 0.008);
  // The branches: out from the edge, then up towards the point.
  final n = o.i('branches');
  for (var i = 0; i < n; i++) {
    final z = n == 1 ? 0.2 : 0.2 + i * 0.45 / (n - 1);
    final s = i.isEven ? 1.0 : -1.0;
    final zz = z0 + len * z * 1.2;
    final w = 0.012 - z * 0.004;
    _bladeLine(b, [
      (s * 0.006, zz, w, w),
      (s * 0.036, zz + 0.016, w * 0.85, w * 0.85),
      (s * 0.052, zz + 0.05, w * 0.7, w * 0.7),
      (s * 0.054, zz + 0.09, 0.0, 0.0),
    ], th: 0.007);
  }
  return null;
}

/// The paddle's carved flats: a sun near its end and one broad zigzag
/// down the rest of its length (x).
int _carvings(double x, double y, WeaponColors c) {
  final wood = _rgb(c.main), cut = _darker(c.main, 0.45);
  final inset = _rgb(c.second), stone = _rgb(c.gem);
  // In metres, so the sun stays round on the long slab.
  final u = x * 0.3, v = y * 0.062;
  final du = u - 0.2;
  final r = math.sqrt(du * du + v * v);
  if (r < 0.021) return stone;
  if (r < 0.03) return cut;
  if (r < 0.05) {
    final a = math.atan2(v, du);
    return (a * 4 / math.pi).floor().isEven ? inset : wood;
  }
  if (u > -0.27 && u < 0.13) {
    final p = ((u + 0.27) / 0.16) % 1.0;
    final wave = (p < 0.5 ? p * 4 - 1 : 3 - p * 4) * 0.026;
    final d = (v - wave).abs();
    if (d < 0.012) return inset;
    if (d < 0.018) return cut;
  }
  return wood;
}
