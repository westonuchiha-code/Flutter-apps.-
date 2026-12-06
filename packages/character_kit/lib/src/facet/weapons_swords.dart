part of 'weapons.dart';

// Swords: the grip along z through the origin (the middle of the fist),
// the blade to +z, its edges up (+y) and down (-y). A single edge cuts
// downwards, on the knuckles' side; a knuckle bow runs down there too.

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

/// The first two: a cross guard of swept wings with a jewel, a cut-stone
/// pommel, a blade of (distance from the guard, half width) stations.
void _classicSword(
  _Builder b, {
  required double back,
  required double wing,
  required List<(double, double)> blade,
  double th = 0.0095,
}) {
  _grip(b, back);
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
  const z0 = _guardZ + 0.03;
  _bladeLine(b, [for (final (d, w) in blade) (0.0, z0 + d, w, w)], th: th);
}

_Paint? _shortSword(_Builder b) {
  _classicSword(
    b,
    back: 0.07,
    wing: 0.1,
    blade: const [
      (0.0, 0.038),
      (0.07, 0.033),
      (0.31, 0.056),
      (0.43, 0.042),
      (0.52, 0.0),
    ],
  );
  return null;
}

/// (Broader than at first: a long thin blade vanished on a small
/// screen.)
_Paint? _longSword(_Builder b) {
  _classicSword(
    b,
    back: 0.18,
    wing: 0.16,
    th: 0.011,
    blade: const [
      (0.0, 0.058),
      (0.1, 0.048),
      (0.7, 0.043),
      (0.86, 0.036),
      (0.98, 0.0),
    ],
  );
  return null;
}

/// A curved sabre whose point splits in two, a cross guard with knobbed
/// ends and a hooked pommel.
_Paint? _twinFang(_Builder b) {
  const back = 0.085;
  _grip(b, back, bands: 2);
  _crossGuard(b, lo: -0.085, hi: 0.085, knob: 0.017, w: 0.026);
  // Langets: a short tongue of the guard down the blade.
  b.prism(
    [(-0.012, _guardZ), (0.012, _guardZ), (0.0, _guardZ + 0.07)],
    -0.012,
    0.012,
    (y, z, x) => Vector3(x, y, z),
    _metal,
    tone: 0.25,
  );
  _hookPommel(b, back);
  // The blade rises along a curve; spine on top, edge below.
  double cy(double t) => 0.13 * t * t;
  const z0 = _guardZ + 0.02, len = 0.66;
  _bladeLine(b, [
    for (final (t, up, down) in const [
      (0.0, 0.019, 0.025),
      (0.25, 0.02, 0.028),
      (0.5, 0.02, 0.03),
      (0.75, 0.019, 0.03),
      (0.86, 0.018, 0.028),
    ])
      (cy(t), z0 + len * t, up, down),
  ], spine: true);
  // The split: two fangs from the end.
  final (ey, ez) = (cy(0.86), z0 + len * 0.86);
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

/// A broad cleaver with a clipped point and a D-shaped knuckle bow; a
/// little hook of a quillon curls up at the back.
_Paint? _knuckleCleaver(_Builder b) {
  const back = 0.085;
  _grip(b, back, r: 0.018);
  // The guard plate, across the blade's root.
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
  // The quillon's hook, up and forward.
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
  // The knuckle bow, round the fingers to the pommel.
  b.bar(
    [
      _yz(-0.078, _guardZ + 0.002),
      _yz(-0.085, 0.01),
      _yz(-0.078, -0.05),
      _yz(-0.05, -back - 0.01),
      _yz(0, -back - 0.012),
    ],
    0.009,
    _metal,
  );
  b.ball(_yz(0, -back - 0.012), 0.02, _metal);
  // The blade: spine on top dipping to the clipped point low down.
  const z0 = _guardZ + 0.012;
  _bladeEdges(
    b,
    const [
      (0.02, z0),
      (0.022, z0 + 0.18),
      (0.022, z0 + 0.36),
      (0.0, z0 + 0.47),
      (-0.035, z0 + 0.53),
    ],
    const [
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

/// A slightly curved single-edged blade, a round guard and a long
/// wrapped grip for two hands.
_Paint? _katana(_Builder b) {
  const back = 0.2;
  _grip(b, back, r: 0.017, bands: 6, bandSlot: _gem);
  b.prism(
    [
      for (var k = 0; k < 8; k++)
        (
          0.048 * math.cos((k + 0.5) * math.pi / 4),
          0.048 * math.sin((k + 0.5) * math.pi / 4),
        ),
    ],
    _guardZ - 0.006,
    _guardZ + 0.006,
    (x, y, z) => Vector3(x * 0.8, y, z),
    _metal,
    tone: 0.3,
  );
  // The collar, and the cap at the grip's end.
  b.rod(
    _yz(0, _guardZ + 0.006),
    _yz(0, _guardZ + 0.03),
    0.017,
    _metal,
    sides: 6,
  );
  b.rod(_yz(0, -back - 0.012), _yz(0, -back + 0.004), 0.02, _metal, sides: 6);
  double cy(double t) => 0.05 * t * t;
  const z0 = _guardZ + 0.03, len = 0.68;
  _bladeLine(
    b,
    [
      for (final (t, up, down) in const [
        (0.0, 0.016, 0.021),
        (0.4, 0.015, 0.02),
        (0.8, 0.013, 0.019),
        (0.92, 0.012, 0.018),
      ])
        (cy(t), z0 + len * t, up, down),
      // The point rises to the back's line.
      (cy(1) + 0.008, z0 + len, 0.0, 0.0),
    ],
    spine: true,
    core: 0.4,
  );
  return null;
}

/// A blade that bends forward to its edge, heavy at the tip, with a
/// hooked pommel and a stub of a guard.
_Paint? _kopis(_Builder b) {
  const back = 0.075;
  _grip(b, back, r: 0.017);
  _crossGuard(b, lo: -0.038, hi: 0.03, w: 0.02, knob: 0.012);
  _hookPommel(b, back, drop: 0.05);
  double cy(double t) => -0.07 * t * t + 0.025 * math.sin(t * math.pi);
  const z0 = _guardZ + 0.016, len = 0.46;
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
        (cy(t), z0 + len * t, up, down),
      (cy(1) - 0.005, z0 + len, 0.0, 0.0),
    ],
    spine: true,
    core: 0.36,
  );
  return null;
}

/// A long blade that widens to an angled end with a spike off its back,
/// flared guard and a forked pommel like an open jaw.
_Paint? _kampilan(_Builder b) {
  const back = 0.08;
  _grip(b, back, bands: 2, bandSlot: _metal);
  // Flared guard plates.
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
  // The forked pommel, and a tuft between its jaws.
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
  const z0 = _guardZ + 0.016;
  _bladeEdges(
    b,
    const [
      (0.016, z0),
      (0.024, z0 + 0.4),
      (0.032, z0 + 0.72),
      (0.036, z0 + 0.82),
    ],
    const [
      (-0.016, z0),
      (-0.024, z0 + 0.4),
      (-0.034, z0 + 0.72),
      (-0.034, z0 + 0.78),
    ],
    spine: true,
    core: 0.34,
  );
  // The spike off the back near the end.
  _bladeLine(b, [
    (0.022, z0 + 0.57, 0.024, 0.024),
    (0.07, z0 + 0.64, 0.015, 0.015),
    (0.125, z0 + 0.745, 0.0, 0.0),
  ], th: 0.009);
  return null;
}

/// A long straight backsword with a basket hilt: guard plate, a broad
/// knuckle bow with a bar each side and a hoop round them (the basket),
/// a disc pommel with a spike, langets up the blade.
_Paint? _basketBlade(_Builder b) {
  const back = 0.085;
  _grip(b, back, r: 0.018, bands: 2, bandSlot: _gem);
  // The guard: a broad plate round the blade's root.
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
  // The bow: wide and flat, round the fingers.
  final bow = [
    _yz(-0.07, _guardZ),
    _yz(-0.098, 0.02),
    _yz(-0.096, -0.04),
    _yz(-0.062, -back - 0.0),
    _yz(-0.015, -back - 0.01),
  ];
  for (var k = 0; k + 1 < bow.length; k++) {
    final a = bow[k], c = bow[k + 1];
    b.prism(
      [(-0.03, 0), (0.03, 0), (0.03, 1), (-0.03, 1)],
      -0.009,
      0.009,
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
  // The basket's side bars, inside the bow, and the hoop that ties them.
  for (final s in [1.0, -1.0]) {
    b.bar(
      [
        _yz(-0.03, _guardZ, s * 0.028),
        _yz(-0.066, 0.016, s * 0.046),
        _yz(-0.066, -0.042, s * 0.046),
        _yz(-0.03, -back, s * 0.02),
      ],
      0.01,
      _metal,
      tone: 0.5,
    );
    b.bar(
      [_yz(-0.02, -0.012, s * 0.05), _yz(-0.096, -0.012, s * 0.03)],
      0.009,
      _metal,
      tone: 0.35,
    );
  }
  // Disc pommel and spike.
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
  const z0 = _guardZ + 0.008;
  _bladeEdges(
    b,
    const [(0.017, z0), (0.016, z0 + 0.6), (0.015, z0 + 0.8), (0.0, z0 + 0.86)],
    const [
      (-0.024, z0),
      (-0.023, z0 + 0.6),
      (-0.021, z0 + 0.8),
      (-0.006, z0 + 0.86),
    ],
    spine: true,
    core: 0.34,
    th: 0.009,
  );
  // Langets up both flats.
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
  return null;
}

/// A broad blade ending in a great hook, spikes off its back, a grip
/// knotted with two beaded knobs.
_Paint? _hookBlade(_Builder b) {
  const back = 0.07;
  _grip(b, back, r: 0.017, bands: 1, bandSlot: _metal);
  b.rod(
    _yz(0, _guardZ - 0.004),
    _yz(0, _guardZ + 0.018),
    0.024,
    _metal,
    sides: 6,
  );
  for (final (z, r) in const [(-0.072, 0.03), (-0.118, 0.034)]) {
    b.rod(_yz(0, z + 0.018), _yz(0, z), r * 0.7, _metal, sides: 8, r2: r);
    b.rod(_yz(0, z), _yz(0, z - 0.018), r, _metal, sides: 8, r2: r * 0.7);
  }
  b.rod(_yz(0, -0.136), _yz(0, -0.16), 0.008, _metal, r2: 0.0);
  const z0 = _guardZ + 0.016;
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
  for (final z in const [0.1, 0.2]) {
    _bladeLine(b, [
      (-0.024, z0 + z, 0.01, 0.01),
      (-0.05, z0 + z + 0.025, 0.0, 0.0),
    ], th: 0.006);
  }
  return null;
}

/// A deeply curved sabre that broadens near the point (a false edge on
/// its back), a cross guard with flared ends, a bird's-head pommel.
_Paint? _crescentSabre(_Builder b) {
  const back = 0.08;
  _grip(b, back, r: 0.017);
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
  b.ball(_yz(0, _guardZ + 0.004, 0.0), 0.018, _gem);
  _hookPommel(b, back, drop: 0.045);
  double cy(double t) => 0.22 * t * t;
  const z0 = _guardZ + 0.018, len = 0.6;
  _bladeLine(
    b,
    [
      for (final (t, up, down) in const [
        (0.0, 0.015, 0.019),
        (0.35, 0.015, 0.02),
        (0.64, 0.016, 0.022),
        (0.73, 0.056, 0.027),
        (0.89, 0.04, 0.025),
      ])
        (cy(t), z0 + len * t, up, down),
      (cy(1.02), z0 + len * 1.02, 0.0, 0.0),
    ],
    spine: true,
    core: 0.36,
  );
  return null;
}

/// A wooden paddle edged with glass blades along both sides (held like
/// a sword); carved panels down its flats.
_Paint? _glassPaddle(_Builder b) {
  const back = 0.075;
  _grip(b, back, r: 0.019, bands: 3, bandSlot: _dark);
  b.rod(_yz(0, -back), _yz(0, -back - 0.03), 0.028, _metal, sides: 8);
  b.rod(
    _yz(0, _guardZ - 0.01),
    _yz(0, _guardZ + 0.03),
    0.02,
    _wrap,
    sides: 6,
    r2: 0.03,
  );
  const z0 = _guardZ + 0.03, z1 = 0.66, hw = 0.05;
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
  const zm = (z0 + z1) / 2, zh = (z1 - z0) / 2;
  b.prism(
    outline,
    -0.013,
    0.013,
    (y, z, x) => Vector3(x, y, z),
    _main,
    tone: 0.45,
    paint: (p) => ((p.z - zm) / zh, p.y / 0.062),
  );
  // The glass blades along both edges: five big teeth a side.
  for (var k = 0; k < 5; k++) {
    final z = z0 + 0.12 + k * 0.098;
    for (final s in [1.0, -1.0]) {
      final w0 = hw - 0.004 + (z - z0) * 0.016;
      b.prism(
        [
          (s * w0, z - 0.04),
          (s * (w0 + 0.036), z - 0.03),
          (s * (w0 + 0.05), z + 0.012),
          (s * w0, z + 0.04),
        ],
        -0.006,
        0.006,
        (y, zz, x) => Vector3(x, y, zz),
        _gem,
        tone: k.isEven ? 0.25 : 0.45,
      );
    }
  }
  return _carvings;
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

/// A straight blade with six branches, three on each side turn about,
/// curving up to the point: seven points in all. (The old one's hilt is
/// lost; it gets a wrapped grip, a collar and a ring pommel.)
_Paint? _sevenBranch(_Builder b) {
  const back = 0.085;
  _grip(b, back, r: 0.016, bands: 3, bandSlot: _dark);
  b.rod(
    _yz(0, _guardZ - 0.004),
    _yz(0, _guardZ + 0.02),
    0.026,
    _metal,
    sides: 8,
  );
  // The ring pommel, standing in the blade's plane.
  const rc = -back - 0.03, rr = 0.03;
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
  const z0 = _guardZ + 0.02, len = 0.65;
  _bladeLine(b, [
    (0.0, z0, 0.017, 0.017),
    (0.0, z0 + len * 0.5, 0.015, 0.015),
    (0.0, z0 + len * 0.88, 0.013, 0.013),
    (0.0, z0 + len, 0.0, 0.0),
  ], th: 0.008);
  // The branches: out from the edge, then up towards the point.
  for (final (z, s) in const [
    (0.2, 1.0),
    (0.29, -1.0),
    (0.38, 1.0),
    (0.47, -1.0),
    (0.56, 1.0),
    (0.65, -1.0),
  ]) {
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
