/// Expressive "brush art" tools: hand-brushed thick strokes with a wobble,
/// tapered ends and dry-brush edges; an offset "echo" line; rough hatching;
/// crayon grain; and hand-drawn doodle stamps.
///
/// Everything is pixel-perfect (no anti-aliasing, only the colours you pass
/// in), deterministic for a given seed, and draws through [Canvas] so the
/// selection mask and mirror drawing apply. The brush, hatch and doodle
/// shapes are ported from the album cover tool
/// (`apps/chip_tracker/tool/polygon_skies/cover/make_cover.dart`).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'draw.dart';

// ---- Hash noise (deterministic, position based) ----

int _mix(int a, int b, int c) {
  var h = (a * 0x27d4eb2d) ^ (b * 0x165667b1) ^ (c * 0x9e3779b1);
  h &= 0xFFFFFFFF;
  h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0xFFFFFFFF;
  h = ((h ^ (h >> 12)) * 0x297a2d39) & 0xFFFFFFFF;
  return (h ^ (h >> 15)) & 0xFFFFFFFF;
}

/// A repeatable number in [0, 1) for (a, b, c).
double _rand(int a, int b, int c) => _mix(a, b, c) / 4294967296.0;

double _smooth(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Hash noise shared with paint_art.dart (not part of the public API).
double artRand(int a, int b, int c) => _rand(a, b, c);
int artMix(int a, int b, int c) => _mix(a, b, c);
double artSmooth(double t) => _smooth(t);
List<(double, double)> artSmoothPath(List<(double, double)> pts) =>
    _smoothPath(pts);

/// A point on a path of pixel coordinates.
typedef BrushPoint = (int, int);

/// The pixels a brush touched (one flag per pixel of a [w]×[h] canvas).
class BrushCoverage {
  BrushCoverage(this.w, this.h) : bits = Uint8List(w * h);

  final int w, h;
  final Uint8List bits;

  bool has(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && bits[y * w + x] != 0;

  void add(int x, int y) {
    if (x >= 0 && y >= 0 && x < w && y < h) bits[y * w + x] = 1;
  }

  int get count {
    var n = 0;
    for (final b in bits) {
      if (b != 0) n++;
    }
    return n;
  }

  bool get isEmpty => count == 0;

  /// Pixel bounds (right/bottom exclusive), or null when empty.
  Rect? get bounds {
    var l = w, t = h, r = -1, b = -1;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (bits[y * w + x] == 0) continue;
        if (x < l) l = x;
        if (x > r) r = x;
        if (y < t) t = y;
        if (y > b) b = y;
      }
    }
    return r < 0 ? null : Rect(l, t, r + 1, b + 1);
  }

  /// The same pixels moved by (dx, dy); whatever leaves the canvas is lost.
  BrushCoverage shifted(int dx, int dy) {
    final o = BrushCoverage(w, h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (bits[y * w + x] != 0) o.add(x + dx, y + dy);
      }
    }
    return o;
  }

  void addAll(BrushCoverage other) {
    for (var i = 0; i < bits.length; i++) {
      if (other.bits[i] != 0) bits[i] = 1;
    }
  }

  /// Plots every pixel in [color] (selection mask and mirrors apply).
  void paint(Canvas c, int color) {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (bits[y * w + x] != 0) c.plot(x, y, color);
      }
    }
  }
}

// ---- Brush stroke ----

/// How a brush stroke looks.
class BrushStyle {
  const BrushStyle({
    this.width = 4,
    this.wobble = 0.5,
    this.dry = 0.35,
    this.taper = 0.6,
    this.echo = false,
    this.echoDx = 2,
    this.echoDy = 2,
    this.echoColor = 0xFF000000,
    this.echoWidth = 0.6,
    this.echo2 = false,
    this.echo2Dx = 4,
    this.echo2Dy = 4,
    this.echo2Color = 0xFF000000,
    this.drips = 0,
    this.dripLength = 14,
    this.dripThick = 2,
    this.seed = 1,
  });

  /// Brush width in pixels (1 and up).
  final double width;

  /// Hand wobble, 0 (ruler straight) to 1 (shaky).
  final double wobble;

  /// Dry-brush breakup of the edges, 0 (clean) to 1 (very broken).
  final double dry;

  /// How much the ends taper to a point, 0 to 1.
  final double taper;

  /// Draw a second, thinner line beside the stroke, underneath it.
  final bool echo;
  final int echoDx, echoDy;
  final int echoColor;

  /// Echo thickness as a fraction of [width].
  final double echoWidth;

  /// A second echo line, further out, drawn underneath the first.
  final bool echo2;
  final int echo2Dx, echo2Dy;
  final int echo2Color;

  /// Paint drips running down from the stroke: how many (0 = none), how
  /// long (pixels) and how thick the drip is.
  final int drips;
  final int dripLength, dripThick;

  final int seed;
}

/// The pixels of a brush stroke along [pts] (before any colour is applied).
///
/// [wobbleSeed] drives the hand wobble and width changes; [dryHash] decides
/// which edge pixels break up. They are separate so an echo line can follow
/// exactly the same hand movement with its own broken edges.
BrushCoverage brushArea(
  int w,
  int h,
  List<BrushPoint> pts, {
  double width = 4,
  double wobble = 0.5,
  double dry = 0.35,
  double taper = 0.6,
  int seed = 1,
  int? dryHash,
}) {
  final cov = BrushCoverage(w, h);
  if (pts.isEmpty) return cov;
  final path = _smoothPath([for (final p in pts) (p.$1 + 0.5, p.$2 + 0.5)]);

  // Cumulative arc length.
  final len = <double>[0];
  for (var i = 1; i < path.length; i++) {
    final dx = path[i].$1 - path[i - 1].$1, dy = path[i].$2 - path[i - 1].$2;
    len.add(len.last + math.sqrt(dx * dx + dy * dy));
  }
  final total = len.last;

  final rng = math.Random(seed * 7919 + 13);
  final p1 = rng.nextDouble() * 6.28,
      p2 = rng.nextDouble() * 6.28,
      p3 = rng.nextDouble() * 6.28;
  final amp = wobble * (0.5 + width * 0.12);
  final taperLen = math.min(total / 2, math.max(width * 2.0, 3.0));
  final minFactor = 1 - 0.9 * taper.clamp(0.0, 1.0);

  // Distance from the edge (pixels), -1 = untouched.
  final depth = Float32List(w * h)..fillRange(0, w * h, -1);

  void stamp(double cx, double cy, double r) {
    final x0 = math.max(0, (cx - r - 1).floor());
    final x1 = math.min(w - 1, (cx + r + 1).ceil());
    final y0 = math.max(0, (cy - r - 1).floor());
    final y1 = math.min(h - 1, (cy + r + 1).ceil());
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
        // A little tolerance keeps 1-2 px lines joined.
        final d = r + 0.35 - math.sqrt(dx * dx + dy * dy);
        if (d >= 0 && d > depth[y * w + x]) depth[y * w + x] = d;
      }
    }
  }

  var seg = 0;
  const step = 0.5;
  final n = total <= 0 ? 1 : (total / step).ceil() + 1;
  for (var k = 0; k < n; k++) {
    final s = total <= 0 ? 0.0 : math.min(total, k * step);
    while (seg < path.length - 2 && len[seg + 1] < s) {
      seg++;
    }
    final a = path[seg];
    final b = path.length > 1 ? path[seg + 1] : path[seg];
    final segLen = path.length > 1 ? len[seg + 1] - len[seg] : 0.0;
    final t = segLen <= 0 ? 0.0 : ((s - len[seg]) / segLen).clamp(0.0, 1.0);
    var x = a.$1 + (b.$1 - a.$1) * t, y = a.$2 + (b.$2 - a.$2) * t;
    if (amp > 0 && segLen > 0) {
      final nx = -(b.$2 - a.$2) / segLen, ny = (b.$1 - a.$1) / segLen;
      final o =
          amp *
          (0.65 * math.sin(s * 0.21 + p1) + 0.35 * math.sin(s * 0.53 + p2));
      x += nx * o;
      y += ny * o;
    }
    // Pressure drifts a little; the ends taper.
    var f = 1 + 0.14 * (0.4 + wobble) * math.sin(s * 0.11 + p3);
    if (total > 0 && taper > 0) {
      final edge = math.min(s, total - s);
      f *= minFactor + (1 - minFactor) * _smooth(edge / taperLen);
    }
    stamp(x, y, math.max(0.55, width / 2 * f));
  }

  // Dry brush: the outer band loses pixels; thin lines stay joined.
  final band = (width * 0.3).clamp(0.8, 3.5);
  final dryEff = dry * ((width - 1) / 3).clamp(0.0, 1.0);
  final dh = dryHash ?? seed;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final d = depth[y * w + x];
      if (d < 0) continue;
      if (d < band && dryEff > 0) {
        if (_rand(x, y, dh) < dryEff * (1 - d / band)) continue;
      }
      cov.bits[y * w + x] = 1;
    }
  }
  return cov;
}

/// Chaikin corner cutting (twice): rounds the corners of a drag path.
List<(double, double)> _smoothPath(List<(double, double)> pts) {
  var p = pts;
  if (p.length < 3) return p;
  for (var pass = 0; pass < 2; pass++) {
    final q = <(double, double)>[p.first];
    for (var i = 0; i + 1 < p.length; i++) {
      final a = p[i], b = p[i + 1];
      q.add((a.$1 * 0.75 + b.$1 * 0.25, a.$2 * 0.75 + b.$2 * 0.25));
      q.add((a.$1 * 0.25 + b.$1 * 0.75, a.$2 * 0.25 + b.$2 * 0.75));
    }
    q.add(p.last);
    p = q;
  }
  return p;
}

/// Paints a brush stroke along [pts] in [color] (and its echo lines, drawn
/// first so they sit underneath: the second echo furthest back). Returns
/// the pixel bounds painted, or null.
Rect? brushStroke(Canvas c, List<BrushPoint> pts, int color, BrushStyle s) {
  if (pts.isEmpty) return null;
  final main = brushArea(
    c.w,
    c.h,
    pts,
    width: s.width,
    wobble: s.wobble,
    dry: s.dry,
    taper: s.taper,
    seed: s.seed,
  );
  BrushCoverage echoLine(int dx, int dy, double width, int hash) => brushArea(
    c.w,
    c.h,
    [for (final p in pts) (p.$1 + dx, p.$2 + dy)],
    // Same hand movement, shifted; thinner; its own edge breakup.
    width: math.max(1, width),
    wobble: s.wobble,
    dry: s.dry,
    taper: s.taper,
    seed: s.seed,
    dryHash: hash,
  );
  final all = BrushCoverage(c.w, c.h)..addAll(main);
  if (s.echo2 && (s.echo2Dx != 0 || s.echo2Dy != 0)) {
    final e2 = echoLine(
      s.echo2Dx,
      s.echo2Dy,
      s.width * s.echoWidth * 0.85,
      s.seed + 8888,
    );
    e2.paint(c, s.echo2Color);
    all.addAll(e2);
  }
  if (s.echo && (s.echoDx != 0 || s.echoDy != 0)) {
    final e = echoLine(
      s.echoDx,
      s.echoDy,
      s.width * s.echoWidth,
      s.seed + 7777,
    );
    e.paint(c, s.echoColor);
    all.addAll(e);
  }
  main.paint(c, color);
  if (s.drips > 0) {
    final d = dripCoverage(
      c.w,
      c.h,
      main,
      count: s.drips,
      length: s.dripLength,
      thick: s.dripThick,
      seed: s.seed,
    );
    d.paint(c, color);
    all.addAll(d);
  }
  return all.bounds;
}

// ---- Drips ----

/// Paint drips hanging from the underside of [source]: [count] of them (as
/// many as fit side by side), up to [length] pixels long, [thick] pixels
/// wide, each ending in a rounded bead. Starts at the lowest source pixel of
/// each chosen column. Deterministic for [seed].
BrushCoverage dripCoverage(
  int w,
  int h,
  BrushCoverage source, {
  int count = 3,
  int length = 14,
  int thick = 2,
  int seed = 1,
}) {
  final out = BrushCoverage(w, h);
  thick = thick.clamp(1, 6);
  length = math.max(2, length);
  // Lowest covered pixel of every column.
  final bottoms = <(int, int)>[];
  for (var x = 0; x < w; x++) {
    for (var y = h - 1; y >= 0; y--) {
      if (source.bits[y * w + x] != 0) {
        bottoms.add((x, y));
        break;
      }
    }
  }
  if (bottoms.isEmpty || count <= 0) return out;
  // Try the columns in a repeatable shuffled order; keep those with room.
  final order = List<int>.generate(bottoms.length, (i) => i)
    ..sort((a, b) {
      final ra = _mix(bottoms[a].$1, seed, 41),
          rb = _mix(bottoms[b].$1, seed, 41);
      return ra.compareTo(rb);
    });
  final gap = thick + 2;
  final chosen = <(int, int)>[];
  for (final i in order) {
    if (chosen.length >= count) break;
    final (x, y) = bottoms[i];
    if (chosen.any((p) => (p.$1 - x).abs() < gap)) continue;
    chosen.add((x, y));
  }
  var k = 0;
  for (final (x, y0) in chosen) {
    final len = (length * (0.45 + 0.55 * _rand(x, y0, seed + 5 + k))).round();
    k++;
    final shaft = math.max(1, thick - 1);
    final bead = thick + 1;
    final left = x - (shaft - 1) ~/ 2;
    // Shaft: a straight run, one pixel jog now and then like a runny line.
    var jog = 0;
    var yEnd = y0;
    for (var d = 0; d <= len && y0 + d < h; d++) {
      if (d > 3 && d % 5 == 0 && _rand(x, d, seed + 3) < 0.3) {
        jog += _rand(x, d, seed + 4) < 0.5 ? -1 : 1;
      }
      for (var i = 0; i < shaft; i++) {
        out.add(left + i + jog, y0 + d);
      }
      yEnd = y0 + d;
    }
    // Bead: a small disc where the drip hangs.
    final r = bead / 2;
    final cx = left + (shaft - 1) / 2 + 0.5 + jog, cy = yEnd - r * 0.4 + 0.5;
    for (var py = (cy - r - 1).floor(); py <= (cy + r + 1).ceil(); py++) {
      for (var px = (cx - r - 1).floor(); px <= (cx + r + 1).ceil(); px++) {
        final dx = px + 0.5 - cx, dy = py + 0.5 - cy;
        if (dx * dx + dy * dy <= (r + 0.15) * (r + 0.15)) out.add(px, py);
      }
    }
  }
  return out;
}

// ---- Echo for existing lines ----

/// Copies the existing pixels (all of them, or only those equal to [only])
/// by (dx, dy) in [color], underneath: only onto transparent pixels.
/// Honours the selection mask. Returns how many pixels were drawn.
int echoExisting(Canvas c, int dx, int dy, int color, {int? only}) {
  if (dx == 0 && dy == 0) return 0;
  final src = Uint32List.fromList(c.pixels);
  var n = 0;
  for (var y = 0; y < c.h; y++) {
    for (var x = 0; x < c.w; x++) {
      final v = src[y * c.w + x];
      if (only == null ? (v >>> 24) == 0 : v != only) continue;
      if (c.mask != null && !c.mask!.contains(x, y)) continue;
      final tx = x + dx, ty = y + dy;
      if (tx < 0 || ty < 0 || tx >= c.w || ty >= c.h) continue;
      if (src[ty * c.w + tx] != 0) continue;
      c.plot(tx, ty, color);
      n++;
    }
  }
  return n;
}

// ---- Dry-brush hatching ----

class HatchStyle {
  const HatchStyle({
    this.angle = 45,
    this.density = 0.5,
    this.thick = 1,
    this.roughness = 0.5,
    this.seed = 1,
  });

  /// Direction of the lines, degrees (0 = horizontal).
  final double angle;

  /// 0 (sparse) to 1 (tight).
  final double density;

  /// Line thickness in pixels.
  final double thick;

  /// 0 (ruled) to 1 (scratchy: wandering, broken lines).
  final double roughness;

  final int seed;

  /// Distance between lines, pixels.
  double get gap => math.max(thick + 1.5, 12 - 9 * density.clamp(0.0, 1.0));
}

/// Whether the hatching in [s] marks pixel (x, y).
bool hatchHit(int x, int y, HatchStyle s) {
  final a = s.angle * math.pi / 180;
  final ca = math.cos(a), sa = math.sin(a);
  final v = x * ca + y * sa; // along the line
  final u =
      -x * sa + y * ca + math.sin(v * 0.31 + s.seed * 1.7) * s.roughness * 1.4;
  final gap = s.gap;
  final li = (u / gap).floor();
  final ph = u - li * gap;
  if (ph >= s.thick) return false;
  if (s.roughness <= 0) return true;
  final segLen = 5 + _rand(li, 11, s.seed) * 9;
  final seg = ((v + _rand(li, 23, s.seed) * segLen * 3) / segLen).floor();
  return _rand(li, seg, s.seed + 1) >= s.roughness * 0.6;
}

/// Hatches [area] (a stroke's pixels), or the selection / whole canvas when
/// [area] is null. [onFilled] keeps to pixels that already have colour.
/// Returns the number of pixels marked.
int hatchArea(
  Canvas c,
  int color,
  HatchStyle s, {
  BrushCoverage? area,
  bool onFilled = false,
}) {
  var n = 0;
  final m = c.mask;
  final x0 = math.max(0, m?.left ?? 0), x1 = math.min(c.w, m?.right ?? c.w);
  final y0 = math.max(0, m?.top ?? 0), y1 = math.min(c.h, m?.bottom ?? c.h);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      if (area != null && !area.has(x, y)) continue;
      if (onFilled && (c.get(x, y) >>> 24) == 0) continue;
      if (!hatchHit(x, y, s)) continue;
      c.plot(x, y, color);
      n++;
    }
  }
  return n;
}

// ---- Crayon grain ----

class CrayonStyle {
  const CrayonStyle({this.density = 0.6, this.grain = 0.5, this.seed = 1});

  /// How much of the paper the crayon covers, 0 to 1.
  final double density;

  /// 0 (even speckle) to 1 (clumpy, streaky like a rubbing).
  final double grain;

  final int seed;
}

/// Whether the crayon marks pixel (x, y).
bool crayonHit(int x, int y, CrayonStyle s) {
  final fine = _rand(x, y, s.seed);
  // Paper tooth: clumps of 2x2 and diagonal streaks lift/lower the odds.
  final clump =
      0.5 * _rand(x >> 1, y >> 1, s.seed + 5) +
      0.5 * _rand((x + y) ~/ 3, (x - y) ~/ 4, s.seed + 9);
  // The clumps shift the odds only mid-range, so 0 stays bare, 1 solid.
  final room = 2 * math.min(s.density, 1 - s.density).clamp(0.0, 1.0);
  final d = s.density + s.grain * room * (clump - 0.5);
  return fine < d.clamp(0.0, 1.0);
}

/// Crayon-grain fill of [area], or the selection / whole canvas when null.
int crayonArea(
  Canvas c,
  int color,
  CrayonStyle s, {
  BrushCoverage? area,
  bool onFilled = false,
}) {
  var n = 0;
  final m = c.mask;
  final x0 = math.max(0, m?.left ?? 0), x1 = math.min(c.w, m?.right ?? c.w);
  final y0 = math.max(0, m?.top ?? 0), y1 = math.min(c.h, m?.bottom ?? c.h);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      if (area != null && !area.has(x, y)) continue;
      if (onFilled && (c.get(x, y) >>> 24) == 0) continue;
      if (!crayonHit(x, y, s)) continue;
      c.plot(x, y, color);
      n++;
    }
  }
  return n;
}

/// The area a crayon / hatch drag covers: a soft, slightly ragged brush.
BrushCoverage dragArea(
  int w,
  int h,
  List<BrushPoint> pts,
  double size,
  int seed,
) => brushArea(
  w,
  h,
  pts,
  width: size,
  wobble: 0,
  dry: 0.5,
  taper: 0,
  seed: seed,
);

// ---- Doodle stamps ----

enum DoodleKind {
  star('Star'),
  circledX('Circled X'),
  triangle('Triangle'),
  squiggle('Squiggle'),
  loopChain('Loops'),
  dots('Dots'),
  dashes('Dashes'),
  zigzag('Zigzag'),
  crown('Crown'),
  cSpiral('C spiral'),
  xMark('X'),
  dottedLine('Dotted line'),
  freckles('Freckles');

  const DoodleKind(this.label);
  final String label;
}

typedef _Pt = (double, double);

/// A stamp's drawing: polylines and dots in unit coordinates around (0, 0).
class _Doodle {
  _Doodle(this.lines, this.dots, this.smooth);
  final List<List<_Pt>> lines;
  final List<_Pt> dots;

  /// Curvy lines get a smooth wander; angular ones get vertex jitter.
  final bool smooth;
}

List<_Pt> _poly(List<num> v) => [
  for (var i = 0; i + 1 < v.length; i += 2)
    (v[i].toDouble(), v[i + 1].toDouble()),
];

_Doodle _doodle(DoodleKind k) {
  switch (k) {
    case DoodleKind.star:
      // Outline star (a pentagram turns to a blob at small sizes).
      final p = <_Pt>[
        for (var i = 0; i <= 10; i++)
          (
            math.cos(-math.pi / 2 + i * math.pi / 5) * (i.isEven ? 4.4 : 2.0),
            math.sin(-math.pi / 2 + i * math.pi / 5) * (i.isEven ? 4.4 : 2.0) +
                0.4,
          ),
      ];
      return _Doodle([p], const [], false);
    case DoodleKind.circledX:
      final ring = <_Pt>[
        for (var i = 0; i <= 16; i++)
          (
            math.cos(i / 16 * math.pi * 2) * 4.2,
            math.sin(i / 16 * math.pi * 2) * 4.2,
          ),
      ];
      return _Doodle(
        [
          ring,
          _poly([-2.2, -2.2, 2.2, 2.2]),
          _poly([2.2, -2.2, -2.2, 2.2]),
        ],
        const [],
        true,
      );
    case DoodleKind.triangle:
      return _Doodle(
        [
          _poly([0, -4, 4.4, 3.4, -4.4, 3.4, 0, -4]),
        ],
        const [],
        false,
      );
    case DoodleKind.squiggle:
      return _Doodle(
        [
          [
            for (var x = -5.0; x <= 5.01; x += 0.5)
              (x, math.sin(x * 1.3) * 1.7),
          ],
        ],
        const [],
        true,
      );
    case DoodleKind.loopChain:
      return _Doodle(
        [
          [
            for (var t = 0.0; t <= 6 * math.pi + 0.01; t += 0.3)
              (0.62 * t - 1.5 * math.sin(t) - 5.8, -1.5 * math.cos(t)),
          ],
        ],
        const [],
        true,
      );
    case DoodleKind.dots:
      return _Doodle(const [], _poly([-3.4, 1.4, 0.2, -1.6, 3.4, 1.0]), false);
    case DoodleKind.dashes:
      return _Doodle(
        [
          _poly([-3.2, -2.2, 3.0, -2.7]),
          _poly([-3.6, 0.4, 3.6, 0]),
          _poly([-2.8, 2.9, 2.6, 2.6]),
        ],
        const [],
        false,
      );
    case DoodleKind.zigzag:
      return _Doodle(
        [
          [
            for (var i = 0; i <= 6; i++)
              (-5.0 + i * 1.7, i.isEven ? 1.8 : -1.8),
          ],
        ],
        const [],
        false,
      );
    case DoodleKind.crown:
      return _Doodle(
        [
          _poly([-4, 3, -4, -2.5, -2, 0, 0, -3.5, 2, 0, 4, -2.5, 4, 3, -4, 3]),
          _poly([-4, 1, 4, 1]),
        ],
        const [],
        false,
      );
    case DoodleKind.cSpiral:
      // An open C that winds inward, like the spirals in the paintings.
      const turns = 3.3 * math.pi;
      return _Doodle(
        [
          [
            for (var t = 0.0; t <= turns + 0.01; t += 0.3)
              (
                math.cos(0.7 + t) * 4.6 * (1 - 0.78 * t / turns),
                math.sin(0.7 + t) * 4.6 * (1 - 0.78 * t / turns),
              ),
          ],
        ],
        const [],
        true,
      );
    case DoodleKind.xMark:
      return _Doodle(
        [
          _poly([-3.4, -3.2, 3.2, 3.4]),
          _poly([3.4, -3.2, -3.2, 3.4]),
        ],
        const [],
        false,
      );
    case DoodleKind.dottedLine:
      return _Doodle(const [], [
        for (var i = 0; i < 6; i++) (-5.0 + i * 2.0, (i.isEven ? 0.3 : -0.3)),
      ], false);
    case DoodleKind.freckles:
      return _Doodle(
        const [],
        _poly([
          -4, -1.5, -1.8, -3.4, 1.6, -2.6, 3.8, -0.4, //
          -2.6, 1.0, 0.4, 0.4, 2.4, 2.6, -0.6, 3.6, 4.6, 3.4,
        ]),
        false,
      );
  }
}

/// Stamps a doodle centred on (cx, cy).
///
/// [scale] is a whole-pixel multiplier (one drawing unit = [scale] pixels);
/// [rotation] is quarter turns (0, 1, 2, 3 = 0°, 90°, 180°, 270°); [jitter]
/// (0-1) is how loose the hand is: every stamp wanders a little differently
/// by [seed], so repeats never look identical. With [echo] a thinner copy is
/// drawn first, offset by (echoDx, echoDy), in [echoColor]; [echo2] adds a
/// second one further out (underneath that).
/// Returns the pixel bounds painted, or null.
Rect? stampDoodle(
  Canvas c,
  DoodleKind kind,
  int cx,
  int cy,
  int color, {
  int scale = 2,
  int rotation = 0,
  double jitter = 0.5,
  int seed = 1,
  bool echo = false,
  int echoDx = 2,
  int echoDy = 2,
  int echoColor = 0xFF000000,
  double echoWidth = 0.6,
  bool echo2 = false,
  int echo2Dx = 4,
  int echo2Dy = 4,
  int echo2Color = 0xFF000000,
}) {
  scale = scale.clamp(1, 16);
  final d = _doodle(kind);
  final rng = math.Random(seed * 104729 + kind.index);
  final ph = rng.nextDouble() * 6.28;

  // Hand jitter in drawing units, then whole-pixel scale, then exact
  // quarter-turn rotation about the centre pixel.
  final lines = <List<BrushPoint>>[];
  for (final line in d.lines) {
    final pts = <BrushPoint>[];
    for (var i = 0; i < line.length; i++) {
      var (x, y) = line[i];
      if (jitter > 0) {
        if (d.smooth) {
          x += math.sin(i * 0.55 + ph) * 0.35 * jitter;
          y += math.cos(i * 0.47 + ph * 1.3) * 0.35 * jitter;
        } else {
          x += (rng.nextDouble() - 0.5) * 0.9 * jitter;
          y += (rng.nextDouble() - 0.5) * 0.9 * jitter;
        }
      }
      pts.add(_turn((x * scale).round(), (y * scale).round(), rotation));
    }
    lines.add(pts);
  }
  final dots = <BrushPoint>[];
  for (final (x0, y0) in d.dots) {
    final x = x0 + (rng.nextDouble() - 0.5) * 1.2 * jitter;
    final y = y0 + (rng.nextDouble() - 0.5) * 1.2 * jitter;
    dots.add(_turn((x * scale).round(), (y * scale).round(), rotation));
  }

  final thick = math.max(1.0, scale * 0.65);
  final dry = jitter * 0.3;
  final wob = jitter * 0.25;

  BrushCoverage render(double width, int ox, int oy, int dryHash) {
    final cov = BrushCoverage(c.w, c.h);
    BrushPoint at(BrushPoint p) => (cx + p.$1 + ox, cy + p.$2 + oy);
    for (final line in lines) {
      cov.addAll(
        brushArea(
          c.w,
          c.h,
          [for (final p in line) at(p)],
          width: width,
          wobble: wob,
          dry: dry,
          taper: 0.25,
          seed: seed,
          dryHash: dryHash,
        ),
      );
    }
    for (final p in dots) {
      cov.addAll(
        brushArea(
          c.w,
          c.h,
          [at(p)],
          width: width * 1.5 + 0.5,
          wobble: 0,
          dry: dry,
          taper: 0,
          seed: seed,
          dryHash: dryHash,
        ),
      );
    }
    return cov;
  }

  final main = render(thick, 0, 0, seed);
  final all = BrushCoverage(c.w, c.h)..addAll(main);
  if (echo2 && (echo2Dx != 0 || echo2Dy != 0)) {
    final e = render(
      math.max(1, thick * echoWidth * 0.85),
      echo2Dx,
      echo2Dy,
      seed + 8888,
    );
    e.paint(c, echo2Color);
    all.addAll(e);
  }
  if (echo && (echoDx != 0 || echoDy != 0)) {
    final e = render(
      math.max(1, thick * echoWidth),
      echoDx,
      echoDy,
      seed + 7777,
    );
    e.paint(c, echoColor);
    all.addAll(e);
  }
  main.paint(c, color);
  return all.bounds;
}

/// A repeatable quarter turn (0-3) for a seed: the "random rotation" option.
int doodleTurnFor(int seed) => _mix(seed, 31, 17) & 3;

/// (x, y) turned [q] quarter turns clockwise about the origin.
BrushPoint _turn(int x, int y, int q) {
  switch (q & 3) {
    case 1:
      return (-y, x);
    case 2:
      return (-x, -y);
    case 3:
      return (y, -x);
    default:
      return (x, y);
  }
}
