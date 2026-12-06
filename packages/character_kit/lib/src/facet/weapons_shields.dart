part of 'weapons.dart';

// Shields: each faces +x, its back at x = 0 on the fore arm, which runs
// down y through (-[_armR], 0, 0). Outlines are given as seen from the
// front: (across, up), "across" to the right as seen (-z).

/// The bracer a shield is strapped on by: a band round the fore arm.
const _armR = 0.046;
void _strap(_Builder b, double y) {
  b.prism(
    [
      (-_armR * 2.05, -_armR * 1.08),
      (0.004, -_armR * 1.08),
      (0.004, _armR * 1.08),
      (-_armR * 2.05, _armR * 1.08),
    ],
    y - 0.03,
    y + 0.03,
    (x, z, d) => Vector3(x, d, z),
    _wrap,
    capLo: false,
    capHi: false,
  );
}

Vector3 _front(double across, double up, double x) => Vector3(x, up, -across);

/// A circle's outline of radius [r] round (0, [cy]).
List<(double, double)> _circle(double r, double cy, [int n = 20]) => [
  for (var k = 0; k < n; k++)
    (
      r * math.sin((k + 0.5) * 2 * math.pi / n),
      cy + r * math.cos((k + 0.5) * 2 * math.pi / n),
    ),
];

/// [pts] (a closed outline) resampled to [n] points evenly round it.
List<(double, double)> _resample(List<(double, double)> pts, int n) {
  final lens = <double>[0];
  for (var k = 0; k < pts.length; k++) {
    final (ax, ay) = pts[k];
    final (bx, by) = pts[(k + 1) % pts.length];
    lens.add(
      lens.last + math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)),
    );
  }
  final total = lens.last;
  final out = <(double, double)>[];
  var seg = 0;
  for (var i = 0; i < n; i++) {
    final d = total * i / n;
    while (lens[seg + 1] < d) {
      seg++;
    }
    final t = (d - lens[seg]) / (lens[seg + 1] - lens[seg]);
    final (ax, ay) = pts[seg];
    final (bx, by) = pts[(seg + 1) % pts.length];
    out.add((ax + (bx - ax) * t, ay + (by - ay) * t));
  }
  return out;
}

/// A shield's plate: a raised rim of [rimSlot] round [outline] (star-
/// shaped round [centre]), the painted field inside it, a dark back.
/// [bulge]: how far the face stands out at a point (a dome, a curve
/// round the body). [studs]: rivets round the rim. Returns where a point
/// of the face is, for the bosses and bars laid on it.
Vector3 Function(double across, double up) _plate(
  _Builder b, {
  required List<(double, double)> outline,
  (double, double) centre = (0, 0),
  int n = 24,
  double rim = 0.9,
  double thick = 0.02,
  double Function(double across, double up)? bulge,
  List<double> rings = const [0.62, 0.3],
  int studs = 0,
  int rimSlot = _metal,
  bool resample = true,
}) {
  final o = resample ? _resample(outline, n) : outline;
  final m = o.length;
  final (ca, cu) = centre;
  var a0 = double.infinity, a1 = -double.infinity;
  var u0 = double.infinity, u1 = -double.infinity;
  for (final (a, u) in outline) {
    a0 = math.min(a0, a);
    a1 = math.max(a1, a);
    u0 = math.min(u0, u);
    u1 = math.max(u1, u);
  }
  final ma = (a0 + a1) / 2, mu = (u0 + u1) / 2;
  final ha = (a1 - a0) / 2, hu = (u1 - u0) / 2;
  double h(double a, double u) => bulge == null ? 0 : bulge(a, u);
  Vector3 at(int k, double s, double x) {
    final (oa, ou) = o[k % m];
    final a = ca + (oa - ca) * s, u = cu + (ou - cu) * s;
    return _front(a, u, x + h(a, u));
  }

  (double, double) project(Vector3 p) => ((-p.z - ma) / ha, (p.y - mu) / hu);
  final field = thick - 0.003;
  final steps = <(double, double)>[
    (1, 0.004),
    (1, thick),
    (rim, thick + 0.004),
    (rim, field),
    for (final s in rings) (s, field),
    (0, field),
  ];
  final mid = _front(ca, cu, thick / 2 + h(ca, cu));
  for (var k = 0; k < m; k++) {
    for (var j = 0; j + 1 < steps.length; j++) {
      final (s0, x0) = steps[j];
      final (s1, x1) = steps[j + 1];
      final quad = [
        at(k, s0, x0),
        at(k + 1, s0, x0),
        at(k + 1, s1, x1),
        at(k, s1, x1),
      ];
      final c = (quad[0] + quad[1] + quad[2] + quad[3])..scale(0.25);
      final side = j == 0;
      b.face(
        quad,
        j < 3 ? rimSlot : _main,
        inside: side ? mid : c - Vector3(0.1, 0, 0),
        tone: switch (j) {
          0 => 0.75,
          1 => 0.3,
          2 => 0.6,
          _ => 0.5,
        },
        paint: j < 3 ? null : project,
      );
    }
    // The back.
    final back = [at(k, 1, 0.004), at(k + 1, 1, 0.004), at(k, 0, 0.004)];
    final c = (back[0] + back[1] + back[2])..scale(1 / 3);
    b.face(back, _dark, inside: c + Vector3(0.1, 0, 0));
  }
  if (studs > 0) {
    for (var i = 0; i < studs; i++) {
      final k = (i * m / studs).round();
      final p = at(k, (1 + rim) / 2, thick + 0.002);
      b.stud(p, Vector3(1, 0, 0), 0.0085, rimSlot == _metal ? _gem : _metal);
    }
  }
  _strap(b, 0);
  return (a, u) => _front(a, u, field + h(a, u));
}

/// A domed boss of radius [r] standing [height] out from [base].
void _boss(
  _Builder b,
  Vector3 base,
  double r,
  double height, {
  int slot = _metal,
  int tip = _metal,
  int n = 10,
  bool flange = true,
}) {
  Vector3 at(int k, double rr, double x) {
    final a = (k + 0.5) * 2 * math.pi / n;
    return base + Vector3(x, rr * math.cos(a), rr * math.sin(a));
  }

  final prof = <(double, double)>[
    if (flange) (r * 1.3, 0.0),
    if (flange) (r * 1.3, 0.006),
    (r, 0.006),
    (r * 0.94, height * 0.5),
    (r * 0.66, height * 0.86),
    (0, height),
  ];
  final inside = base - Vector3(0.05, 0, 0);
  for (var k = 0; k < n; k++) {
    for (var j = 0; j + 1 < prof.length; j++) {
      final (r0, x0) = prof[j];
      final (r1, x1) = prof[j + 1];
      final last = j + 2 == prof.length;
      b.face(
        [at(k, r0, x0), at(k + 1, r0, x0), at(k + 1, r1, x1), at(k, r1, x1)],
        last ? tip : slot,
        inside: inside,
        tone: (0.15 + 0.6 * ((k + 2) % n) / n).clamp(0.1, 0.8),
      );
    }
  }
}

/// A flat bar laid across the face from [a] to [b2] (both on it), [w]
/// wide, with a stud at each end and [studs] between.
void _faceBar(
  _Builder b,
  Vector3 Function(double, double) on,
  (double, double) a,
  (double, double) b2, {
  double w = 0.028,
  int studs = 2,
  int slot = _metal,
}) {
  final (aa, au) = a;
  final (ba, bu) = b2;
  final da = ba - aa, du = bu - au;
  final l = math.sqrt(da * da + du * du);
  final na = -du / l * w / 2, nu = da / l * w / 2;
  const segs = 4;
  for (var k = 0; k < segs; k++) {
    final t0 = k / segs, t1 = (k + 1) / segs;
    Vector3 p(double t, double s, double lift) {
      final q = on(aa + da * t + na * s, au + du * t + nu * s);
      return q + Vector3(lift, 0, 0);
    }

    b.prism(
      [(-1, t0), (1, t0), (1, t1), (-1, t1)],
      0.0,
      0.006,
      (s, t, d) => p(t, s, d),
      slot,
      tone: 0.3,
      capLo: false,
    );
  }
  for (var i = 0; i <= studs + 1; i++) {
    final t = 0.08 + 0.84 * i / (studs + 1);
    b.stud(
      on(aa + da * t, au + du * t) + Vector3(0.006, 0, 0),
      Vector3(1, 0, 0),
      0.007,
      _gem,
    );
  }
}

// ---- the first two

/// A domed round shield: a metal rim, a pinwheel of the two fields, a
/// boss with a jewel cap.
_Paint? _roundShield(_Builder b) {
  const n = 10, cy = -0.03;
  Vector3 at(int k, double r, double x) {
    final a = (k + 0.5) * 2 * math.pi / n;
    return Vector3(x, cy + r * math.cos(a), r * math.sin(a));
  }

  final inside = Vector3(0.02, cy, 0);
  const rings = [
    (0.215, 0.004),
    (0.215, 0.022),
    (0.183, 0.034),
    (0.078, 0.056),
    (0.052, 0.088),
    (0.0, 0.104),
  ];
  for (var k = 0; k < n; k++) {
    for (var j = 0; j + 1 < rings.length; j++) {
      final (r0, x0) = rings[j];
      final (r1, x1) = rings[j + 1];
      final (slot, tone) = switch (j) {
        0 => (_metal, 0.75),
        1 => (_metal, 0.3),
        2 => (k.isEven ? _main : _second, 0.5),
        3 => (_metal, 0.55),
        _ => (_gem, 0.3),
      };
      b.face(
        [at(k, r0, x0), at(k + 1, r0, x0), at(k + 1, r1, x1), at(k, r1, x1)],
        slot,
        inside: inside,
        tone: tone,
      );
    }
  }
  b.face(
    [for (var k = 0; k < n; k++) at(k, 0.215, 0.004)],
    _dark,
    inside: inside,
  );
  _strap(b, 0);
  return null;
}

/// A tall kite shield: a metal rim, the two fields in quarters rising to
/// a middle ridge, a cut jewel on it.
_Paint? _kiteShield(_Builder b) {
  const cy = -0.1;
  const outline = [
    (-0.17, 0.3),
    (0.0, 0.335),
    (0.17, 0.3),
    (0.195, 0.05),
    (0.125, -0.23),
    (0.0, -0.43),
    (-0.125, -0.23),
    (-0.195, 0.05),
  ];
  Vector3 at(int k, double scale, double x) {
    final (z, y) = outline[k % outline.length];
    return Vector3(x, cy + y * scale - 0.02 * (1 - scale), z * scale);
  }

  final inside = Vector3(0.02, cy, 0);
  final top = Vector3(0.074, cy - 0.01, 0);
  for (var k = 0; k < outline.length; k++) {
    b.face(
      [
        at(k, 1, 0.004),
        at(k + 1, 1, 0.004),
        at(k + 1, 1, 0.02),
        at(k, 1, 0.02),
      ],
      _metal,
      inside: inside,
      tone: 0.75,
    );
    b.face(
      [
        at(k, 1, 0.02),
        at(k + 1, 1, 0.02),
        at(k + 1, 0.84, 0.032),
        at(k, 0.84, 0.032),
      ],
      _metal,
      inside: inside,
      tone: 0.3,
    );
    final (z0, y0) = outline[k];
    final (z1, y1) = outline[(k + 1) % outline.length];
    final quarter = (z0 + z1) * (y0 + y1 + 0.1) > 0;
    b.face(
      [at(k, 0.84, 0.032), at(k + 1, 0.84, 0.032), top],
      quarter ? _second : _main,
      inside: inside,
      tone: y0 + y1 > 0 ? 0.35 : 0.6,
    );
  }
  b.face(
    [for (var k = 0; k < outline.length; k++) at(k, 1, 0.004)],
    _dark,
    inside: inside,
  );
  b.jewel(
    top + Vector3(-0.012, 0, 0),
    Vector3(0.034, 0, 0),
    Vector3(0, 0.07, 0),
    Vector3(0, 0, 0.045),
    _gem,
  );
  _strap(b, 0);
  return null;
}

// ---- the new designs

double _dome(double a, double u, double cu, double r, double h) {
  final d = (a * a + (u - cu) * (u - cu)) / (r * r);
  return h * math.max(0.0, 1 - d);
}

/// A flat round shield of big tiles: a wooden rim set with studs, a
/// stone in the middle, a ring round it and arms out to the rim.
_Paint? _mosaicRound(_Builder b) {
  const cy = -0.03, r = 0.22;
  _plate(
    b,
    outline: _circle(r, cy),
    centre: (0, cy),
    rim: 0.86,
    thick: 0.024,
    studs: 14,
    rimSlot: _wrap,
    bulge: (a, u) => _dome(a, u, cy, r, 0.012),
  );
  return _mosaic;
}

int _mosaic(double x, double y, WeaponColors c) {
  // Nine big tiles across: a stone in the middle, a ring of eight round
  // it, arms out to the rim and the diagonals picked out.
  const cells = 9;
  final i = ((x + 1) * cells / 2).floor(), j = ((y + 1) * cells / 2).floor();
  final fx = (x + 1) * cells / 2 - i, fy = (y + 1) * cells / 2 - j;
  final grout = fx < 0.15 || fy < 0.15;
  final di = (i - 4).abs(), dj = (j - 4).abs();
  final int base;
  if (di == 0 && dj == 0) {
    base = c.gem;
  } else if (di <= 1 && dj <= 1) {
    base = c.second;
  } else if (di == 0 || dj == 0) {
    base = c.gem;
  } else if (di == dj) {
    base = c.metal;
  } else {
    base = c.main;
  }
  final k = _hash(i, j);
  final tile = _mix(
    base,
    k < 0.5 ? 0xFFFFFFFF : 0xFF14101E,
    (k - 0.5).abs() * 0.4,
  );
  return grout ? _darker(base, 0.45) : tile;
}

/// A round wooden shield: rings of raised bands, a big domed boss and a
/// riveted bar across the middle.
_Paint? _bossedRound(_Builder b) {
  const cy = -0.03, r = 0.225;
  final on = _plate(
    b,
    outline: _circle(r, cy),
    centre: (0, cy),
    rim: 0.92,
    studs: 16,
    bulge: (a, u) => _dome(a, u, cy, r, 0.018),
  );
  _faceBar(b, on, (-0.19, cy), (-0.065, cy), studs: 1);
  _faceBar(b, on, (0.065, cy), (0.19, cy), studs: 1);
  _boss(b, on(0, cy), 0.06, 0.06, tip: _gem);
  return _rings;
}

int _rings(double x, double y, WeaponColors c) {
  final r = math.sqrt(x * x + y * y);
  final plank = ((x + 1) * 4).floor().isEven;
  final wood = plank ? _rgb(c.main) : _darker(c.main, 0.12);
  for (final ring in const [0.42, 0.62, 0.82]) {
    final d = (r - ring).abs();
    if (d < 0.045) {
      final a = math.atan2(y, x);
      final dot =
          ((a / (2 * math.pi) * 16) % 1.0 - 0.5).abs() < 0.12 && d < 0.03;
      return dot ? _rgb(c.metal) : _rgb(c.second);
    }
    if (d < 0.06) return _darker(c.main, 0.4);
  }
  if ((x * 4 + 4) % 1.0 < 0.06) return _darker(c.main, 0.35);
  return wood;
}

/// The gun shield: a round steel shield of fluted panels, a grille to
/// look through, and in the middle a short stub of a barrel (short
/// enough that it never gets in the way of the shield).
_Paint? _gunShield(_Builder b) {
  const cy = -0.03, r = 0.215;
  final on = _plate(
    b,
    outline: _circle(r, cy, 24),
    centre: (0, cy),
    rim: 0.92,
    thick: 0.018,
    studs: 12,
    rings: const [0.75, 0.5, 0.25],
    bulge: (a, u) => _dome(a, u, cy, r, 0.045),
  );
  final base = on(0, cy);
  // A round plate, then the barrel: a stub with a ring at its mouth.
  _boss(b, base, 0.05, 0.022, n: 8);
  final x0 = base.x + 0.016;
  b.rod(
    Vector3(x0, cy, 0),
    Vector3(x0 + 0.05, cy, 0),
    0.016,
    _metal,
    sides: 8,
    tone: 0.35,
  );
  b.rod(
    Vector3(x0 + 0.045, cy, 0),
    Vector3(x0 + 0.062, cy, 0),
    0.021,
    _metal,
    sides: 8,
    tone: 0.2,
    caps: false,
  );
  // The mouth: dark inside a thin lip.
  b.face(
    [
      for (var k = 0; k < 8; k++)
        Vector3(
          x0 + 0.062,
          cy + 0.012 * math.cos((k + 0.5) * math.pi / 4),
          0.012 * math.sin((k + 0.5) * math.pi / 4),
        ),
    ],
    _black,
    inside: Vector3(0, cy, 0),
  );
  b.face(
    [
      for (var k = 0; k < 8; k++)
        Vector3(
          x0 + 0.0618,
          cy + 0.021 * math.cos((k + 0.5) * math.pi / 4),
          0.021 * math.sin((k + 0.5) * math.pi / 4),
        ),
    ],
    _metal,
    inside: Vector3(0, cy, 0),
    tone: 0.1,
  );
  return _flutes;
}

int _flutes(double x, double y, WeaponColors c) {
  // The grille above the middle.
  if (x.abs() < 0.2 && y > 0.3 && y < 0.6) {
    final gx = ((x + 0.2) / 0.4 * 4) % 1.0, gy = ((y - 0.3) / 0.3 * 3) % 1.0;
    return gx > 0.25 && gy > 0.25 ? 0x101014 : _rgb(c.metal);
  }
  if (x.abs() < 0.25 && y > 0.25 && y < 0.65) return _rgb(c.metal);
  final r = math.sqrt(x * x + y * y);
  final a = math.atan2(y, x) / (2 * math.pi) * 14;
  final f = a - a.floor();
  if (r > 0.3 && r < 0.36) return _rgb(c.second);
  if (f < 0.07) return _darker(c.second, 0.3);
  final rivet = r > 0.62 && r < 0.68 && (f - 0.5).abs() < 0.07;
  if (rivet) return _rgb(c.metal);
  // Each flute: light on one side, shadowed on the other.
  return f < 0.5
      ? _mix(c.main, 0xFFFFFFFF, 0.25 * (0.5 - f))
      : _mix(c.main, c.second, (f - 0.5) * 0.9);
}

/// A heater shield (flat top, sides curving to a point) crossed by a
/// broad band.
_Paint? _crossHeater(_Builder b) {
  _plate(
    b,
    outline: const [
      (-0.18, 0.22),
      (0.18, 0.22),
      (0.18, 0.04),
      (0.16, -0.1),
      (0.11, -0.22),
      (0.0, -0.36),
      (-0.11, -0.22),
      (-0.16, -0.1),
      (-0.18, 0.04),
    ],
    centre: (0, -0.03),
    n: 26,
    rim: 0.9,
    bulge: (a, u) => 0.035 * (1 - (a / 0.18) * (a / 0.18)),
  );
  return _cross;
}

int _cross(double x, double y, WeaponColors c) {
  // The bar sits high; the arms flare a little to their ends.
  const by = 0.28;
  final vw = 0.17 + 0.07 * y.abs(), hw = 0.16 + 0.07 * x.abs();
  final inCross = x.abs() < vw || (y - by).abs() < hw;
  final edge = x.abs() < vw + 0.05 || (y - by).abs() < hw + 0.05;
  if (inCross) {
    return (x.abs() < 0.03 && (y - by).abs() > hw) ||
            ((y - by).abs() < 0.03 && x.abs() > vw)
        ? _lighter(c.second, 0.3)
        : _rgb(c.second);
  }
  if (edge) return _darker(c.main, 0.55);
  return ((x + 3) * 5 % 1.0) < 0.08 ? _darker(c.main, 0.15) : _rgb(c.main);
}

/// A small, deep buckler: a big boss with four riveted spokes.
_Paint? _spokeBuckler(_Builder b) {
  const cy = -0.02, r = 0.15;
  final on = _plate(
    b,
    outline: _circle(r, cy, 20),
    centre: (0, cy),
    rim: 0.9,
    thick: 0.016,
    rings: const [0.7, 0.4],
    bulge: (a, u) => _dome(a, u, cy, r, 0.04),
  );
  for (final ang in const [0.6, 2.2, 3.7, 5.3]) {
    final ca = math.cos(ang), sa = math.sin(ang);
    _faceBar(
      b,
      on,
      (ca * 0.045, cy + sa * 0.045),
      (ca * 0.128, cy + sa * 0.128),
      w: 0.022,
      studs: 0,
    );
  }
  _boss(b, on(0, cy), 0.05, 0.05, n: 10);
  return _sunburst;
}

int _sunburst(double x, double y, WeaponColors c) {
  final r = math.sqrt(x * x + y * y);
  final a = math.atan2(y, x) / (2 * math.pi) * 8;
  final on = (a.floor()).isEven;
  if (r > 0.8 && r < 0.88) return _rgb(c.metal);
  return on ? _rgb(c.main) : _mix(c.main, c.second, 0.6);
}

/// A tall curved shield that wraps round the body: a studded border,
/// framed panels, a boss with a winged spindle up and down.
_Paint? _towerShield(_Builder b) {
  const hw = 0.19, top = 0.32, bot = -0.46;
  final on = _plate(
    b,
    outline: const [
      (-hw, top - 0.02),
      (-hw + 0.02, top),
      (hw - 0.02, top),
      (hw, top - 0.02),
      (hw, bot + 0.02),
      (hw - 0.02, bot),
      (-hw + 0.02, bot),
      (-hw, bot + 0.02),
    ],
    centre: (0, (top + bot) / 2),
    n: 32,
    rim: 0.92,
    studs: 18,
    rings: const [0.75, 0.5, 0.25],
    bulge: (a, u) => 0.07 * (1 - (a / hw) * (a / hw)),
  );
  _boss(b, on(0, (top + bot) / 2), 0.055, 0.045, tip: _gem);
  return _framed;
}

int _framed(double x, double y, WeaponColors c) {
  final d = math.min(1 - x.abs(), 1 - y.abs());
  if (d > 0.1 && d < 0.15) return _rgb(c.second);
  if (d > 0.22 && d < 0.25) return _rgb(c.gem);
  // The spindle and wings.
  final ay = y.abs(), ax = x.abs();
  if (ay < 0.72 && ax < 0.16 * (1 - ay / 0.72) + 0.02) return _rgb(c.metal);
  if (_inPoly(ax, ay, const [
    (0.1, 0.05),
    (0.62, 0.38),
    (0.5, 0.42),
    (0.08, 0.2),
  ])) {
    return _rgb(c.second);
  }
  if (d > 0.25) {
    return ((y + 2) * 6 % 1.0) < 0.05 ? _darker(c.main, 0.2) : _rgb(c.main);
  }
  return _darker(c.main, 0.18);
}

/// A deep round dome with a broad lip and a chevron across it.
_Paint? _chevronDome(_Builder b) {
  const cy = -0.03, r = 0.235;
  _plate(
    b,
    outline: _circle(r, cy, 24),
    centre: (0, cy),
    rim: 0.85,
    thick: 0.014,
    rings: const [0.7, 0.45, 0.2],
    bulge: (a, u) => _dome(a, u, cy, r * 0.86, 0.075),
  );
  return _chevron;
}

int _chevron(double x, double y, WeaponColors c) {
  final d = _toLine(x, y, const [(-0.86, -0.42), (0.0, 0.36), (0.86, -0.42)]);
  if (d < 0.11) return _rgb(c.second);
  if (d < 0.15) return _rgb(c.metal);
  final r = math.sqrt(x * x + y * y);
  return _mix(c.main, 0xFFFFFFFF, math.max(0.0, 0.25 - r * 0.3));
}

/// A tall pointed oval of hide: dappled patches, a column of lacing and
/// a stick standing through it, a tuft at the top.
_Paint? _hideOval(_Builder b) {
  const hw = 0.165, top = 0.32, bot = -0.4, cy = (top + bot) / 2;
  final outline = [
    for (var k = 0; k < 24; k++)
      () {
        final t = (k + 0.5) / 24 * 2 * math.pi;
        final s = math.sin(t), c = math.cos(t);
        // (Pointed at both ends.)
        final w = hw * math.pow(s.abs(), 0.8).toDouble() * s.sign;
        return (w, cy + (top - cy) * c);
      }(),
  ];
  final on = _plate(
    b,
    outline: outline,
    centre: (0, cy),
    resample: false,
    rim: 0.95,
    thick: 0.012,
    rimSlot: _second,
    rings: const [0.7, 0.4],
    bulge: (a, u) => 0.04 * (1 - (a / hw) * (a / hw)).clamp(0.0, 1.0),
  );
  // The stick, standing out of both ends.
  final lo = on(0, bot + 0.05), hi = on(0, top - 0.05);
  b.rod(
    Vector3(lo.x + 0.012, bot - 0.06, 0),
    Vector3(hi.x + 0.012, top + 0.07, 0),
    0.009,
    _wrap,
    sides: 5,
  );
  b.jewel(
    Vector3(hi.x + 0.012, top + 0.09, 0),
    Vector3(0, 0.035, 0),
    Vector3(0.014, 0, 0),
    Vector3(0, 0, 0.016),
    _gem,
  );
  return _hide;
}

int _hide(double x, double y, WeaponColors c) {
  // The lacing: two columns of short bars.
  if (x.abs() < 0.2 && y.abs() < 0.86) {
    final row = ((y + 1) * 9) % 1.0;
    if (row < 0.55 && x.abs() > 0.03) return _rgb(c.metal);
    return _darker(c.second, 0.2);
  }
  var patch = false;
  for (final (px, py, r) in const [
    (-0.6, 0.55, 0.42),
    (0.55, 0.1, 0.5),
    (-0.45, -0.35, 0.38),
    (0.5, -0.7, 0.3),
    (0.4, 0.75, 0.25),
  ]) {
    final dx = x - px, dy = (y - py) * 1.6;
    final wob = 0.06 * math.sin(x * 9 + y * 7);
    if (dx * dx + dy * dy < (r + wob) * (r + wob)) patch = true;
  }
  return patch ? _rgb(c.second) : _rgb(c.main);
}

/// A shallow cone of coiled cane: stepped rings, painted rays, a small
/// cap at the top.
_Paint? _coilDome(_Builder b) {
  const cy = -0.03, r = 0.225;
  final on = _plate(
    b,
    outline: _circle(r, cy, 20),
    centre: (0, cy),
    rim: 0.94,
    thick: 0.012,
    rimSlot: _wrap,
    rings: const [0.82, 0.68, 0.54, 0.4, 0.26, 0.12],
    bulge: (a, u) {
      final d = math.sqrt(a * a + (u - cy) * (u - cy)) / r;
      // (A cone in little steps.)
      final step = (d * 7).floor() / 7;
      return 0.1 * (1 - (d * 0.7 + step * 0.3)).clamp(0.0, 1.0);
    },
  );
  _boss(b, on(0, cy), 0.028, 0.018, n: 8, flange: false, tip: _gem);
  return _coil;
}

int _coil(double x, double y, WeaponColors c) {
  final r = math.sqrt(x * x + y * y);
  final a = math.atan2(y, x);
  final band = ((r * 14) % 1.0) < 0.5;
  final ray =
      ((a / (2 * math.pi) * 6 + 0.25) % 1.0 - 0.5).abs() < 0.16 * r + 0.02;
  final base = ray && r > 0.22 && r < 0.94 ? c.second : c.main;
  return band ? _rgb(base) : _darker(base, 0.22);
}

/// A tall shield whose top sweeps up into a wing on one side, painted
/// with a comet's streak and stars.
_Paint? _wingTarge(_Builder b) {
  _plate(
    b,
    outline: const [
      (-0.17, 0.16),
      (-0.08, 0.2),
      (0.06, 0.24),
      (0.13, 0.3),
      (0.17, 0.38),
      (0.17, -0.18),
      (0.12, -0.28),
      (0.0, -0.32),
      (-0.12, -0.28),
      (-0.17, -0.18),
    ],
    centre: (0.0, -0.02),
    n: 28,
    rim: 0.92,
    bulge: (a, u) => 0.04 * (1 - (a / 0.17) * (a / 0.17)).clamp(0.0, 1.0),
  );
  return _comet;
}

int _comet(double x, double y, WeaponColors c) {
  final d = _toSeg(x, y, -0.55, -0.85, 0.75, 0.95);
  final along = ((x + 0.55) / 1.3).clamp(0.0, 1.0);
  if (d < 0.05 + 0.12 * along) return d < 0.035 ? _rgb(c.gem) : _rgb(c.second);
  for (final (sx, sy, r) in const [
    (-0.5, 0.35, 0.22),
    (0.5, -0.4, 0.26),
    (-0.15, -0.65, 0.16),
  ]) {
    if (_star(x, y, sx, sy, r)) return _rgb(c.second);
  }
  return _rgb(c.main);
}

/// A tournament shield: waisted, scalloped top and bottom, a notch for
/// the lance high on one side, fluted and set with a lozenge.
_Paint? _tourneyShield(_Builder b) {
  _plate(
    b,
    outline: const [
      (-0.19, 0.2),
      (-0.13, 0.25),
      (-0.06, 0.22),
      (0.0, 0.27),
      (0.06, 0.22),
      (0.13, 0.25),
      (0.19, 0.2),
      (0.18, 0.15),
      (0.11, 0.135),
      (0.095, 0.08),
      (0.15, 0.04),
      (0.17, -0.2),
      (0.2, -0.27),
      (0.11, -0.3),
      (0.0, -0.27),
      (-0.11, -0.3),
      (-0.2, -0.27),
      (-0.16, -0.08),
      (-0.15, 0.06),
    ],
    centre: (0.0, -0.02),
    n: 34,
    rim: 0.92,
    rings: const [0.66, 0.33],
    bulge: (a, u) =>
        0.03 * (1 - (a / 0.2) * (a / 0.2)).clamp(0.0, 1.0) +
        0.012 * math.cos(a / 0.2 * 3 * math.pi).abs(),
  );
  return _lozenge;
}

int _lozenge(double x, double y, WeaponColors c) {
  final d = x.abs() / 0.5 + (y + 0.05).abs() / 0.68;
  if (d < 0.42) return _rgb(c.gem);
  if (d < 0.52) return _rgb(c.metal);
  if (d < 1) return _rgb(c.second);
  if (d < 1.08) return _rgb(c.metal);
  if ((x.abs() - 0.62).abs() < 0.03) return _darker(c.main, 0.3);
  return _rgb(c.main);
}

/// A great standing pavise: a ridge down its middle, three lobes at the
/// top, a badge of bands set high.
_Paint? _pavise(_Builder b) {
  const hw = 0.21, top = 0.34, bot = -0.5;
  // Three round lobes, the middle one taller, deep notches between.
  const base = top - 0.07, r = 0.07;
  _plate(
    b,
    outline: [
      for (final (c, lift) in const [
        (-0.14, 0.0),
        (0.0, 0.035),
        (0.14, 0.0),
      ]) ...[
        if (c > -0.1) (c - 0.07, base - 0.014),
        for (var k = 0; k < 5; k++)
          (
            c + r * math.cos(math.pi * (0.92 - 0.21 * k)),
            base + (r + lift) * math.sin(math.pi * (0.92 - 0.21 * k)),
          ),
      ],
      (hw, base - 0.04),
      (hw, -0.08),
      (hw, bot + 0.03),
      (hw - 0.03, bot),
      (0.0, bot),
      (-hw + 0.03, bot),
      (-hw, bot + 0.03),
      (-hw, -0.08),
      (-hw, base - 0.04),
    ],
    resample: false,
    centre: (0.0, (top + bot) / 2),
    rim: 0.93,
    studs: 12,
    rings: const [0.75, 0.5, 0.25],
    bulge: (a, u) =>
        0.03 * (1 - (a / hw) * (a / hw)).clamp(0.0, 1.0) +
        0.035 * math.max(0.0, 1 - a.abs() / 0.05),
  );
  return _badge;
}

int _badge(double x, double y, WeaponColors c) {
  // The badge: a shield shape high up, banded on the slant.
  final bx = x / 0.62, by = (y - 0.3) / 0.5;
  final inBadge =
      bx.abs() < 1 && by < 0.8 && (by > 0 || bx.abs() < math.sqrt(1 - by * by));
  if (inBadge) {
    final edge =
        bx.abs() > 0.88 ||
        by > 0.68 ||
        (by < 0 && bx.abs() > math.sqrt(1 - by * by) - 0.12);
    if (edge) return _rgb(c.metal);
    final band = ((bx - by) * 2.2 + 10) % 1.0 < 0.5;
    return band ? _rgb(c.second) : _rgb(c.gem);
  }
  if (x.abs() < 0.07) return _lighter(c.main, 0.15);
  return _rgb(c.main);
}

/// An arched shield with a beast's face: big eyes, a brow, a grin of
/// teeth, its mane in rays round the edge.
_Paint? _beastFace(_Builder b) {
  const hw = 0.17, top = 0.25, bot = -0.26, sh = top - hw;
  final outline = <(double, double)>[
    (-hw, bot),
    (hw, bot),
    (hw, sh),
    for (var k = 1; k < 10; k++)
      (hw * math.cos(k * math.pi / 10), sh + hw * math.sin(k * math.pi / 10)),
    (-hw, sh),
  ];
  final on = _plate(
    b,
    outline: outline,
    centre: (0, (top + bot) / 2),
    n: 30,
    rim: 0.93,
    rings: const [0.7, 0.45, 0.2],
    bulge: (a, u) => 0.045 * (1 - (a / hw) * (a / hw)).clamp(0.0, 1.0),
  );
  // Glints in the eyes.
  for (final s in [1.0, -1.0]) {
    final p = on(s * 0.38 * hw, (top + bot) / 2 + 0.13 * (top - bot) / 2);
    b.jewel(
      p + Vector3(0.006, 0, 0),
      Vector3(0.014, 0, 0),
      Vector3(0, 0.016, 0),
      Vector3(0, 0, 0.016),
      _gem,
    );
  }
  return _beast;
}

int _beast(double x, double y, WeaponColors c) {
  final ax = x.abs();
  // Eyes.
  final ex = (ax - 0.38) / 0.24, ey = (y - 0.13) / 0.17;
  final e = ex * ex + ey * ey;
  if (e < 1) return e < 0.3 ? _rgb(c.gem) : _rgb(c.second);
  if (e < 1.5) return _rgb(c.metal);
  // Brows, slanting down to the middle.
  if (_toSeg(ax, y, 0.12, 0.3, 0.7, 0.5) < 0.07) return _rgb(c.metal);
  // Nose.
  if (_inPoly(x, y, const [(-0.12, -0.12), (0.12, -0.12), (0.0, 0.08)])) {
    return _rgb(c.metal);
  }
  // The mouth and its teeth.
  if (ax < 0.66 && y < -0.24 && y > -0.74) {
    final tx = ((x + 0.66) / 1.32 * 7) % 1.0;
    final tooth = (tx - 0.5).abs() * 2;
    if (y > -0.24 - 0.22 * (1 - tooth)) return _rgb(c.second);
    if (y < -0.74 + 0.18 * (1 - tooth)) return _rgb(c.second);
    return 0x14101E;
  }
  if (ax < 0.72 && y < -0.2 && y > -0.8) return _rgb(c.metal);
  // The mane: rays round the edge.
  final r = math.sqrt(x * x + y * y);
  final a = math.atan2(y, x) / (2 * math.pi) * 22;
  if (r > 0.82 && (a % 1.0) < 0.45) return _darker(c.main, 0.3);
  return _rgb(c.main);
}
