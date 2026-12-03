import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../accessories.dart';
import '../body.dart';
import '../jewel.dart';
import '../layer.dart' show torsoOutlineAt;
import '../mesh.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'materials.dart';

/// Bags (the back slot) and belts, wallet chains and leg straps (the
/// waist slot), on the gear page ([Tex.bags], [Tex.waist]).
///
/// Everything is fitted to the figure as it is dressed: a belt is a hoop
/// round the widest the clothes are at the waist (over a tee that hangs
/// out, as a bum bag is worn), a strap lies on the chest and the back,
/// a leg strap goes round the trouser leg. Charms hang on springs.
///
/// Our own designs after generic styles: no maker's marks, no text.

const _white = 0xFFFFFFFF, _black = 0xFF101014;

/// The pictures in [Tex.bags]: the bag's face, its side (round it once),
/// its strap (across it; along it the picture repeats), a spare.
const _bagFace = TexRect(32, 40, 16, 12), _bagSide = TexRect(48, 40, 8, 12);
const _bagStrap = TexRect(56, 40, 8, 6), _bagExtra = TexRect(56, 46, 8, 6);

/// The pictures in [Tex.waist]: a band once round, a buckle, two chains
/// (or a strap), a charm, a pouch.
const _wBand = TexRect(32, 52, 32, 4), _wBuckle = TexRect(32, 56, 8, 8);
const _wEdge = TexRect(32, 56, 8, 1);
const _wChain = TexRect(40, 56, 8, 4), _wChain2 = TexRect(40, 60, 8, 4);
const _wCharm = TexRect(48, 56, 8, 8), _wPouch = TexRect(56, 56, 8, 8);

class _Colours {
  const _Colours(this.main, this.second, this.metal);
  final int main, second, metal;
}

const _gold = 0xFFD8A83A, _silver = 0xFFC0C4CC, _gun = 0xFF5A5658;
const _brass = 0xFFB08D57;

/// The metal of [color] at [t] (0 shadow .. 1 glint).
int _metal(int color, double t) {
  if (const [_gold, _silver, _gun, _brass].contains(color)) {
    return metalLike(color).shine(t);
  }
  return materialShine(JewelMaterial.anodized, color, t);
}

/// [c] darker ([t] below 0) or lighter (above).
int _sh(int c, double t) =>
    t < 0 ? mixColor(c, _black, -t) : mixColor(c, _white, t);

double _hash(int x, int y) {
  var h = x * 374761393 + y * 668265263;
  h = (h ^ (h >> 13)) * 1274126177;
  return ((h ^ (h >> 16)) & 0xFFFF) / 0xFFFF;
}

// ---------------------------------------------------------------------------
// Fitting

/// The size of things on [s] (1 on a figure of Juno's build).
double _unit(FacetSpec s) => (s.spineY - s.hipsY) / 0.105;

/// Where a belt sits.
double _waistY(FacetSpec s) => s.hipsY + (s.spineY - s.hipsY) * 0.22;

final _up = Vector3(0, 1, 0);

/// A hoop round the torso of [s] at [y]: as wide as the clothes are
/// anywhere from [y0] to [y1], [pad] off them.
class _Hoop {
  _Hoop(this.s, this.y, double y0, double y1, double pad) {
    var w = 0.0, f = 0.0, bk = 0.0, sq = 0.35, z = 0.0;
    for (var i = 0; i <= 4; i++) {
      final r = torsoOutlineAt(s.torso, y0 + (y1 - y0) * i / 4);
      if (r == null) continue;
      if (r.w > w) {
        w = r.w;
        sq = r.square;
        z = r.z;
      }
      f = math.max(f, r.front);
      bk = math.max(bk, r.back);
    }
    if (w == 0) {
      final r = s.torso.first;
      w = r.w;
      f = r.front;
      bk = r.back;
    }
    pts = ringPoints(
      Vector3(0, y, z),
      _n,
      w + pad,
      f + pad,
      bk + pad,
      turn: 0,
      square: sq,
    );
  }
  static const _n = 8;
  final FacetSpec s;
  final double y;
  late final List<Vector3> pts;

  Wt get wt => torsoWeight(s, y);
  Vector3 get centre => Vector3(0, y, 0);

  /// The point [u] of the way round: 0 the middle of the back, 0.25 the
  /// figure's left, 0.5 the middle of the front.
  Vector3 at(double u) {
    final f = (u % 1) * _n, i = f.floor() % _n;
    return pts[i] + (pts[(i + 1) % _n] - pts[i]) * (f - f.floor());
  }

  /// The way round, and the way out, at [u].
  Vector3 along(double u) {
    final i = ((u % 1) * _n).floor() % _n;
    return (pts[(i + 1) % _n] - pts[i]).normalized();
  }

  Vector3 out(double u) => _up.cross(along(u)).normalized();

  /// What is to the right of someone looking at the hoop at [u].
  Vector3 right(double u) => -along(u);

  /// A band [tall] up from the hoop: [tex] once round, its middle at the
  /// front.
  void band(FacetBuilder b, double tall, TexRect tex) {
    final lo = [for (final p in pts) b.vert(p, wt)];
    final hi = [for (final p in pts) b.vert(p + Vector3(0, tall, 0), wt)];
    for (var k = 0; k < _n; k++) {
      final j = (k + 1) % _n;
      final u0 = 1 - k / _n, u1 = 1 - (k + 1) / _n;
      b.polyFacing(
        [hi[k], hi[j], lo[j], lo[k]],
        [tex.at(u0, 0), tex.at(u1, 0), tex.at(u1, 1), tex.at(u0, 1)],
        centre,
      );
    }
  }
}

const _square = [(-1.0, 1.0), (1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)];
const _octagon = [
  (-0.42, 1.0),
  (0.42, 1.0),
  (1.0, 0.42),
  (1.0, -0.42),
  (0.42, -1.0),
  (-0.42, -1.0),
  (-1.0, -0.42),
  (-1.0, 0.42),
];

/// A slab standing [proud] of [base]: its face is [outline] (-1..1
/// across and up, [hw] by [hh] metres), pictured from [face]; its sides
/// (if [side] is given) go back to the surface, wider by 1 / [taper].
void _slab(
  FacetBuilder b,
  Wt wt,
  Vector3 base,
  Vector3 right,
  Vector3 out,
  double hw,
  double hh,
  double proud,
  TexRect face, {
  TexRect? side,
  double taper = 0.86,
  List<(double, double)> outline = _square,
  Vector3? up,
}) {
  final u = up ?? _up;
  Vector3 at(double x, double y, double z, double k) =>
      base + right * (x * hw * k) + u * (y * hh * k) + out * z;
  final top = [for (final (x, y) in outline) b.vert(at(x, y, proud, 1), wt)];
  b.polyFacing(top, [
    for (final (x, y) in outline) face.at((x + 1) / 2, (1 - y) / 2),
  ], base - out * 0.05);
  if (side == null) return;
  final low = [
    for (final (x, y) in outline) b.vert(at(x, y, -0.004, 1 / taper), wt),
  ];
  final n = outline.length;
  final inside = base + out * (proud / 2);
  for (var k = 0; k < n; k++) {
    final j = (k + 1) % n;
    b.polyFacing(
      [top[k], top[j], low[j], low[k]],
      [
        side.at(k / n, 0),
        side.at((k + 1) / n, 0),
        side.at((k + 1) / n, 1),
        side.at(k / n, 1),
      ],
      inside,
    );
  }
}

/// Where the clothes of [s] are at ([x], [y]): on the chest ([front]) or
/// on the back.
double _surf(FacetSpec s, double x, double y, bool front) {
  if (front) return chestSurface(s, x, y);
  final r = torsoOutlineAt(s.torso, y) ?? s.torso.last;
  final pts = ringPoints(
    Vector3(0, y, r.z),
    Tex.torsoSides,
    r.w,
    r.front,
    r.back,
    square: r.square,
  );
  final corner = pts[0], side = pts[1];
  final ax = x.abs();
  if (ax <= corner.x || side.x - corner.x < 1e-9) return corner.z;
  final t = ((ax - corner.x) / (side.x - corner.x)).clamp(0.0, 1.0);
  return corner.z + (side.z - corner.z) * t;
}

/// A strap [width] wide lying on the chest (or the back) of [s] through
/// [path] (x, y). Gives its corners: the two at its start, the two at
/// its end.
List<int> _strap(
  FacetBuilder b,
  FacetSpec s,
  List<(double, double)> path,
  bool front,
  double width,
  TexRect tex, {
  double pad = 0.006,
}) {
  final l = <int>[], r = <int>[];
  final n = path.length;
  for (var i = 0; i < n; i++) {
    final (x, y) = path[i];
    final (ax, ay) = path[math.max(i - 1, 0)];
    final (bx, by) = path[math.min(i + 1, n - 1)];
    final len = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
    final px = -(by - ay) / len * width / 2, py = (bx - ax) / len * width / 2;
    for (final (list, k) in [(l, 1.0), (r, -1.0)]) {
      final vx = x + px * k, vy = y + py * k;
      list.add(
        b.vert(
          Vector3(vx, vy, _surf(s, vx, vy, front) + (front ? pad : -pad)),
          torsoWeight(s, vy),
        ),
      );
    }
  }
  for (var i = 0; i + 1 < n; i++) {
    final v0 = i.isEven ? 0.0 : 1.0, v1 = 1 - v0;
    b.polyFacing(
      [l[i], l[i + 1], r[i + 1], r[i]],
      [tex.at(0, v0), tex.at(0, v1), tex.at(1, v1), tex.at(1, v0)],
      Vector3(0, path[i].$2, 0),
    );
  }
  return [l.first, r.first, l.last, r.last];
}

/// Joins two straps' ends ([a], [c]: a left and a right corner each).
void _join(FacetBuilder b, List<int> a, List<int> c, TexRect tex) {
  final mid = (b.pos(a[0]) + b.pos(c[1])) * 0.5;
  b.polyFacing(
    [a[0], a[1], c[1], c[0]],
    [tex.at(0, 0), tex.at(1, 0), tex.at(1, 1), tex.at(0, 1)],
    Vector3(mid.x * 0.5, mid.y - 0.06, 0),
  );
}

/// The shoulder line of [s]: its height and half width a little way in
/// towards the neck.
(double, double) _shoulder(FacetSpec s) {
  final n = s.torso.length;
  final sh = s.torso[n - 2], nk = s.torso[n - 1];
  final y = sh.y + (nk.y - sh.y) * 0.3;
  return (y, (torsoOutlineAt(s.torso, y) ?? sh).w);
}

/// A strap from the figure's left shoulder across to its right hip,
/// front and back; gives the hoop at the hip, where the bag hangs.
_Hoop _crossBody(FacetBuilder b, FacetSpec s, double width) {
  final k = _unit(s);
  final (yTop, wTop) = _shoulder(s);
  final yHip = _waistY(s) + 0.012 * k;
  final hoop = _Hoop(s, yHip, yHip - 0.1 * k, yHip + 0.02 * k, 0.008);
  final xs = wTop * 0.66, xh = -(torsoOutlineAt(s.torso, yHip)?.w ?? wTop);
  final path = [
    for (var i = 0; i <= 4; i++)
      (xs + (xh - xs) * i / 4, yTop + (yHip - yTop) * i / 4),
  ];
  final f = _strap(b, s, path, true, width * k, _bagStrap);
  final bk = _strap(b, s, path, false, width * k, _bagStrap);
  _join(b, f.sublist(0, 2), bk.sublist(0, 2), _bagStrap);
  _join(b, f.sublist(2), bk.sublist(2), _bagStrap);
  return hoop;
}

/// One leg of [s], as it is dressed.
class _Leg {
  _Leg(this.s, this.side);
  final FacetSpec s;
  final double side;
  static const _n = 6;

  Wt get wt =>
      side < 0 ? const Wt(FJ.upperLegL).mirrored : const Wt(FJ.upperLegL);

  double y(double t) => t <= 1
      ? s.legTopY - t * (s.legTopY - s.kneeY)
      : s.kneeY - (t - 1) * (s.kneeY - s.ankleY);

  /// The leg's middle and radii at [t] (0 the hip, 1 the knee): the
  /// widest of what is there (a hem has two rings).
  (Vector3, double, double) at(double t) {
    final rows = s.leg;
    var rx = 0.0, rz = 0.0, x = 0.0, z = 0.0;
    for (var i = 0; i + 1 < rows.length; i++) {
      final a = rows[i], c = rows[i + 1];
      if (c.t - a.t < 1e-9 || t < a.t || t > c.t) continue;
      final k = (t - a.t) / (c.t - a.t);
      final r = a.rx + (c.rx - a.rx) * k;
      if (r <= rx) continue;
      rx = r;
      rz = a.rz + (c.rz - a.rz) * k;
      x = a.x + (c.x - a.x) * k;
      z = a.z + (c.z - a.z) * k;
    }
    if (rx == 0) {
      rx = rows.first.rx;
      rz = rows.first.rz;
    }
    return (
      Vector3(
        side * (s.legX + s.stance * (t / 2).clamp(0.0, 1.0) + x),
        y(t),
        z,
      ),
      rx,
      rz,
    );
  }

  /// A point [pad] off the leg, [theta] round it from straight out to
  /// the side (towards the front).
  Vector3 point(double theta, double t, double pad) {
    final (c, rx, rz) = at(t);
    return c +
        Vector3(
          side * math.cos(theta) * (rx + pad),
          0,
          math.sin(theta) * (rz + pad),
        );
  }

  /// A band round the leg at [t], [tall] high: [tex] once round.
  void band(FacetBuilder b, double t, double tall, double pad, TexRect tex) {
    final (c, rx0, rz0) = at(t);
    final dt = tall / (s.legTopY - s.kneeY);
    final (_, rx1, rz1) = at(t - dt);
    final rx = math.max(rx0, rx1) + pad, rz = math.max(rz0, rz1) + pad;
    final lo = <int>[], hi = <int>[];
    for (var k = 0; k < _n; k++) {
      final th = 2 * math.pi * k / _n;
      final p = c + Vector3(side * math.cos(th) * rx, 0, math.sin(th) * rz);
      lo.add(b.vert(p, wt));
      hi.add(b.vert(p + Vector3(0, tall, 0), wt));
    }
    for (var k = 0; k < _n; k++) {
      final j = (k + 1) % _n;
      b.polyFacing(
        [hi[k], hi[j], lo[j], lo[k]],
        [
          tex.at(k / _n, 0),
          tex.at((k + 1) / _n, 0),
          tex.at((k + 1) / _n, 1),
          tex.at(k / _n, 1),
        ],
        c,
      );
    }
  }
}

/// A chain hanging in a curve from [u0] to [u1] of [h], [droop] low in
/// its middle. Gives its lowest point.
Vector3 _chain(
  FacetBuilder b,
  _Hoop h,
  double u0,
  double u1,
  double droop,
  double wide,
  TexRect tex,
) {
  const n = 6;
  final c = <Vector3>[], outs = <Vector3>[];
  for (var i = 0; i <= n; i++) {
    final t = i / n, u = u0 + (u1 - u0) * t, sag = 4 * t * (1 - t);
    outs.add(h.out(u));
    c.add(h.at(u) + outs.last * (0.003 + 0.012 * sag) - _up * (droop * sag));
  }
  final top = <int>[], foot = <int>[];
  for (var i = 0; i <= n; i++) {
    final dir = (c[math.min(i + 1, n)] - c[math.max(i - 1, 0)]).normalized();
    var perp = outs[i].cross(dir).normalized();
    if (perp.y < 0) perp = -perp;
    top.add(b.vert(c[i] + perp * (wide / 2), h.wt));
    foot.add(b.vert(c[i] - perp * (wide / 2), h.wt));
  }
  for (var i = 0; i < n; i++) {
    b.polyFacing(
      [top[i], top[i + 1], foot[i + 1], foot[i]],
      [tex.at(0, 0), tex.at(1, 0), tex.at(1, 1), tex.at(0, 1)],
      Vector3(0, c[i].y, 0),
    );
  }
  return c[n ~/ 2];
}

// ---------------------------------------------------------------------------
// Paint: bags

/// Paints a picture pixel by pixel in [r] ([f] is given texels from
/// the picture's own corner).
void _pic(
  Painter p,
  TexRect r,
  TexRect of,
  int? Function(double x, double y) f,
) {
  final ox = r.x - of.x, oy = r.y - of.y;
  p.plotEach(ox, oy, ox + r.w, oy + r.h, (x, y) => f(x - ox, y - oy));
}

/// Leather (or cloth) of [c] at ([x], [y]) of a panel [w] by [h]: lit
/// from above, a dark edge, a line of stitches inside it.
int _hide(int c, double x, double y, double w, double h, {bool stitch = true}) {
  if (x < 0.7 || y < 0.7 || x > w - 0.7 || y > h - 0.7) return _sh(c, -0.5);
  if (stitch &&
      (x < 1.9 || y < 1.9 || x > w - 1.9 || y > h - 1.9) &&
      (x + y).floor().isEven) {
    return _sh(c, 0.35);
  }
  return _sh(c, 0.14 - 0.34 * y / h);
}

/// Webbing of [c] with a stripe of [c2] along it ([y] across it, 0..1).
int _web(int c, int c2, double x, double y) {
  if (y < 0.14 || y > 0.86) return _sh(c, -0.4);
  if ((y - 0.5).abs() < 0.16) return c2;
  return x.floor().isEven ? c : _sh(c, -0.12);
}

/// A stud of [metal] in a cell ([x], [y] from -1 to 1), or null.
int? _stud(int metal, double x, double y) {
  final d = math.max(x.abs(), y.abs());
  if (d > 1) return null;
  if (d < 0.3) return _metal(metal, 1);
  return _metal(metal, y < -x.abs() || x < -y.abs() ? 0.75 : 0.25);
}

void _clearBag(Painter p) {
  p.region(Tex.bags);
  p.fill(_black);
}

void _bagSides(Painter p, _Colours c, {int? zip}) {
  _pic(p, _bagSide, Tex.bags, (x, y) {
    if (zip != null && (y - 2.5).abs() < 0.5) {
      return x.floor().isEven ? _metal(zip, 0.8) : _metal(zip, 0.3);
    }
    return _sh(c.main, 0.05 - 0.4 * y / 12);
  });
}

/// The colour-block bum bag: three blocks cut on the slant, a zip along
/// the top with a ring pull, a blank woven label.
void _paintBum(Painter p, _Colours c) {
  _clearBag(p);
  _pic(p, _bagFace, Tex.bags, (x, y) {
    if (x < 0.7 || y < 0.7 || x > 15.3 || y > 11.3) return _sh(c.main, -0.55);
    if ((y - 2.6).abs() < 0.55) {
      if (x > 11 && x < 13) return _metal(c.metal, 1);
      return x.floor().isEven ? _metal(c.metal, 0.7) : _metal(c.metal, 0.25);
    }
    if (x > 6.2 && x < 9.8 && y > 6 && y < 8.6) {
      return (x - 8).abs() < 0.5 || y > 7.9 ? _sh(c.metal, -0.1) : 0xFFF4F0E4;
    }
    final d = x + (y - 3) * 0.9;
    final block = d < 6.5 ? c.main : (d < 13 ? c.second : _sh(c.main, 0.45));
    final seam = (d - 6.5).abs() < 0.4 || (d - 13).abs() < 0.4;
    return seam ? _sh(block, -0.35) : _sh(block, 0.1 - 0.3 * y / 12);
  });
  _bagSides(p, c, zip: c.metal);
  _pic(p, _bagStrap, Tex.bags, (x, y) => _web(c.main, c.second, y, x / 8));
  _pic(p, _bagExtra, Tex.bags, (x, y) => _web(c.main, c.second, x, y / 6));
}

/// A mini backpack. Suede: a napped flap with a clasp and a fringe of
/// tassel. Patent: a hard shine, a front pocket with a zip and a heart
/// pull.
void _paintPack(Painter p, _Colours c, {required bool patent}) {
  _clearBag(p);
  _pic(p, _bagFace, Tex.bags, (x, y) {
    if (x < 0.7 || y < 0.7 || x > 15.3 || y > 11.3) return _sh(c.main, -0.55);
    if (patent) {
      // The pocket, its zip and pull.
      final inPocket = x > 2.6 && x < 13.4 && y > 5.4 && y < 10.4;
      if (inPocket && (y - 6.2).abs() < 0.5) {
        return x.floor().isEven ? _metal(c.metal, 0.85) : _metal(c.metal, 0.3);
      }
      final hx = (x - 11.2).abs(), hy = y - 7.6;
      if (hy > -0.9 && hy < 1.6 && hx < 1.5 - math.max(0, hy) * 0.9) {
        return c.second;
      }
      if (x > 2.6 &&
          x < 13.4 &&
          y > 5.4 &&
          y < 10.4 &&
          (x < 3.4 || x > 12.6 || y > 9.6)) {
        return _sh(c.main, -0.4);
      }
      // The shine: two hard bars across the top, one low.
      final g = x * 0.6 + y;
      if (y < 5 && ((g - 4.6).abs() < 0.7 || (g - 6.6).abs() < 0.35)) {
        return _sh(c.main, 0.85);
      }
      if (inPocket && (g - 14.2).abs() < 0.4) return _sh(c.main, 0.6);
      return _sh(c.main, 0.12 - 0.5 * y / 12);
    }
    // Suede: nap, a flap, its clasp, a tassel.
    final flap = y < 5.6 - (x - 8).abs() * 0.22;
    if (flap && y > 4.6 - (x - 8).abs() * 0.22) return _sh(c.main, -0.4);
    if ((x - 8).abs() < 1.1 && y > 3.4 && y < 5.6) return _metal(c.metal, 0.9);
    if ((x - 8).abs() < 0.6 && y >= 5.6 && y < 9.4) return c.second;
    if ((x - 8).abs() < 1.6 && y >= 7.4 && y < 9.4 && x.floor().isEven) {
      return c.second;
    }
    final nap = (_hash(x.floor(), y.floor()) - 0.5) * 0.24;
    return _sh(flap ? _sh(c.main, 0.1) : c.main, nap + 0.06 - 0.3 * y / 12);
  });
  _bagSides(p, c, zip: patent ? c.metal : null);
  _pic(p, _bagStrap, Tex.bags, (x, y) {
    if (x < 1 || x > 7) return _sh(c.main, -0.45);
    if (patent && (x - 3).abs() < 0.5) return _sh(c.main, 0.7);
    return _sh(c.main, 0.05);
  });
  _pic(p, _bagExtra, Tex.bags, (x, y) => _sh(c.main, -0.1));
}

/// The round studded bag: a disc of leather, a ring of pyramid studs,
/// one in the middle.
void _paintRound(Painter p, _Colours c) {
  _clearBag(p);
  _pic(p, _bagFace, Tex.bags, (x, y) {
    final dx = (x - 8) / 8, dy = (y - 6) / 6;
    final d = math.sqrt(dx * dx + dy * dy);
    final a = math.atan2(dy, dx);
    for (var i = 0; i < 8; i++) {
      final b = i * math.pi / 4 + math.pi / 8;
      final s = _stud(
        c.metal,
        (x - 8 - math.cos(b) * 4.9) / 1.15,
        (y - 6 - math.sin(b) * 3.7) / 0.9,
      );
      if (s != null) return s;
    }
    final mid = _stud(c.metal, (x - 8) / 1.5, (y - 6) / 1.15);
    if (mid != null) return mid;
    if (d > 0.9) return _sh(c.main, -0.5);
    if (d > 0.78 && (a * 6).floor().isEven) return _sh(c.main, 0.35);
    if (d < 0.36) return _sh(c.second, 0.1 - 0.3 * dy);
    return _sh(c.main, 0.1 - 0.28 * dy);
  });
  _pic(p, _bagSide, Tex.bags, (x, y) => _sh(c.main, -0.15 - 0.2 * y / 12));
  _pic(p, _bagStrap, Tex.bags, (x, y) {
    if (x < 1.6 || x > 6.4) return _sh(c.main, -0.5);
    return y.floor() % 3 == 1 && (x - 4).abs() < 1
        ? _metal(c.metal, 0.9)
        : c.main;
  });
  _pic(p, _bagExtra, Tex.bags, (x, y) => c.main);
}

/// The belt pouch: a flap with a rounded edge and a snap over a pocket,
/// on a wide belt worn across the body.
void _paintPouch(Painter p, _Colours c) {
  _clearBag(p);
  _pic(p, _bagFace, Tex.bags, (x, y) {
    final edge = 7.2 - (x - 8) * (x - 8) * 0.045;
    if (y < edge) {
      if (y > edge - 0.9) return _sh(c.second, -0.45);
      if ((x - 8).abs() < 1.2 && (y - 5).abs() < 1) return _metal(c.metal, 0.9);
      return _hide(c.second, x, y, 16, 12);
    }
    return _hide(c.main, x, y, 16, 12);
  });
  _bagSides(p, c);
  _pic(p, _bagStrap, Tex.bags, (x, y) {
    if (x < 1 || x > 7) return _sh(c.main, -0.5);
    if ((x - 4).abs() < 0.6 && y.floor() % 3 == 1) return _sh(c.main, -0.6);
    return _sh(c.main, 0.08);
  });
  _pic(p, _bagExtra, Tex.bags, (x, y) => c.main);
}

// ---------------------------------------------------------------------------
// Paint: waist

void _clearWaist(Painter p) {
  p.region(Tex.waist);
  p.fill(_black);
}

/// A frame buckle with its prong.
void _paintFrameBuckle(Painter p, int metal, int under) {
  _pic(p, _wBuckle, Tex.waist, (x, y) {
    final edge = x < 1.4 || y < 1.4 || x > 6.6 || y > 6.6;
    if (edge) return _metal(metal, y < 1.4 || x < 1.4 ? 0.85 : 0.35);
    if ((y - 4).abs() < 0.6 && x > 2.4) return _metal(metal, 0.7);
    return _sh(under, -0.25);
  });
}

/// The studded belt: black leather, two rows of pyramid studs.
void _paintStudded(Painter p, _Colours c) {
  _clearWaist(p);
  _pic(p, _wBand, Tex.waist, (x, y) {
    final s = _stud(
      (x / 2).floor() % 4 == 3 ? c.second : c.metal,
      (x % 2) - 1,
      (y % 2) - 1,
    );
    return (x % 2 - 1).abs() < 0.86 ? s : _sh(c.main, -0.3);
  });
  _paintFrameBuckle(p, c.metal, c.main);
}

/// The star belt: stars along it, a big plate of a buckle with a star
/// cut in it.
void _paintStar(Painter p, _Colours c) {
  _clearWaist(p);
  _pic(p, _wBand, Tex.waist, (x, y) {
    if (y < 0.6 || y > 3.4) return _sh(c.main, -0.45);
    final sx = (x % 4) - 2, sy = y - 2;
    if (sx.abs() + sy.abs() < 1.25 || (sx.abs() < 0.5 && sy.abs() < 1.5)) {
      return c.second;
    }
    return _sh(c.main, 0.1 - 0.2 * y / 4);
  });
  _pic(p, _wBuckle, Tex.waist, (x, y) {
    final dx = x - 4, dy = y - 4.2;
    if (x < 0.8 || y < 0.8 || x > 7.2 || y > 7.2) return _metal(c.metal, 0.3);
    final a = math.atan2(dx, -dy), d = math.sqrt(dx * dx + dy * dy);
    final k = (a / (2 * math.pi / 5) + 10.5) % 1 - 0.5;
    if (d < 1.25 + 1.9 * (1 - 2 * k.abs())) return c.second;
    return _metal(c.metal, 0.9 - 0.5 * y / 8);
  });
}

/// Chain links: ovals end to end, every other one seen edge on.
int? _links(int metal, double x, double y, double h) {
  final k = x % 4, cy = (y - h / 2).abs();
  if (k < 2.6) {
    if (cy > h / 2 - 0.4) return null;
    if (k > 0.8 && k < 1.8 && cy < h / 2 - 1.3) return null;
    return _metal(metal, y < h / 2 ? 0.9 : 0.45);
  }
  return cy < 0.7 ? _metal(metal, 0.65) : null;
}

/// A thin belt, two wallet chains, the wallet they end at, and a dagger
/// to hang from them.
void _paintChains(Painter p, _Colours c) {
  _clearWaist(p);
  _pic(p, _wBand, Tex.waist, (x, y) {
    if (y < 0.6 || y > 3.4) return _sh(c.main, -0.5);
    if ((y < 1.3 || y > 2.7) && x.floor().isEven) return _sh(c.main, 0.3);
    return _sh(c.main, 0.06);
  });
  _paintFrameBuckle(p, c.metal, c.main);
  _pic(p, _wChain, Tex.waist, (x, y) => _links(c.metal, x, y, 4));
  _pic(p, _wChain2, Tex.waist, (x, y) => _links(c.second, x + 2, y, 4));
  // The dagger: grip up, blade down.
  _pic(p, _wCharm, Tex.waist, (x, y) {
    if (y < 2.2) {
      return (x - 4).abs() < 1 ? _sh(c.main, 0.1) : _metal(c.second, 0.5);
    }
    if (y < 3.2) return _metal(c.second, 0.8);
    return _metal(c.metal, x < 4 ? 0.95 : 0.4);
  });
  // The wallet in the back pocket.
  _pic(p, _wPouch, Tex.waist, (x, y) {
    if ((x - 6).abs() < 0.8 && (y - 4).abs() < 0.8) return _metal(c.metal, 0.9);
    return _hide(c.main, x, y, 8, 8);
  });
}

/// A leg strap: a band with eyelets, its buckle, a glossy heart.
void _paintLegHeart(Painter p, _Colours c) {
  _clearWaist(p);
  _pic(p, _wBand, Tex.waist, (x, y) {
    if (y < 0.6 || y > 3.4) return _sh(c.main, -0.5);
    if ((x % 4 - 2).abs() < 0.6 && (y - 2).abs() < 0.6) {
      return _metal(c.metal, 0.9);
    }
    return _sh(c.main, 0.08);
  });
  _paintFrameBuckle(p, c.metal, c.main);
  _pic(p, _wCharm, Tex.waist, (x, y) {
    if ((x - 2.6).abs() < 0.9 && (y - 2.2).abs() < 0.7) {
      return _sh(c.second, 0.8);
    }
    return _sh(c.second, 0.12 - 0.4 * y / 8);
  });
  _pic(p, _wChain, Tex.waist, (x, y) => _links(c.metal, x, y, 4));
}

/// The holster straps: webbing with a stripe, a clip, a pouch with a
/// flap and a snap.
void _paintHolster(Painter p, _Colours c) {
  _clearWaist(p);
  _pic(p, _wBand, Tex.waist, (x, y) => _web(c.main, c.second, x, y / 4));
  _pic(p, _wBuckle, Tex.waist, (x, y) {
    if (x < 0.8 || y < 0.8 || x > 7.2 || y > 7.2) return _sh(c.main, -0.6);
    if ((x - 4).abs() < 0.5 || (y > 2.4 && y < 3.2) || (y > 4.8 && y < 5.6)) {
      return _sh(c.main, -0.55);
    }
    return _sh(c.main, -0.25);
  });
  _pic(p, _wChain2, Tex.waist, (x, y) => _web(c.main, c.second, y, x / 8));
  _pic(p, _wPouch, Tex.waist, (x, y) {
    if (y < 3.4) {
      if (y > 2.6) return _sh(c.second, -0.45);
      return _hide(c.second, x, y, 8, 8, stitch: false);
    }
    if ((x - 4).abs() < 0.9 && (y - 4.3).abs() < 0.8) {
      return _metal(c.metal, 0.9);
    }
    return _hide(c.main, x, y, 8, 8);
  });
}

// ---------------------------------------------------------------------------
// Build

const _packShape = [
  (-1.0, -1.0),
  (1.0, -1.0),
  (1.0, 0.45),
  (0.6, 1.0),
  (-0.6, 1.0),
  (-1.0, 0.45),
];
const _bumShape = [
  (-1.0, 0.35),
  (-0.78, 1.0),
  (0.78, 1.0),
  (1.0, 0.35),
  (0.7, -1.0),
  (-0.7, -1.0),
];
const _pouchShape = [
  (-1.0, 1.0),
  (1.0, 1.0),
  (1.0, -0.5),
  (0.55, -1.0),
  (-0.55, -1.0),
  (-1.0, -0.5),
];

void _buildBum(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final y = _waistY(s) + 0.03 * k;
  final h = _Hoop(s, y, y - 0.07 * k, y + 0.02 * k, 0.004);
  h.band(b, 0.02 * k, _bagStrap);
  const u = 0.55;
  _slab(
    b,
    h.wt,
    h.at(u) + Vector3(0, -0.016 * k, 0),
    h.right(u),
    h.out(u),
    0.078 * k,
    0.042 * k,
    0.046 * k,
    _bagFace,
    side: _bagSide,
    taper: 0.8,
    outline: _bumShape,
  );
}

void _buildPack(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final (yTop, wTop) = _shoulder(s);
  final top = s.torso[s.torso.length - 2].y - 0.012 * k;
  final hh = 0.082 * k, hw = math.min(0.074 * k, wTop * 0.8);
  final yc = top - hh;
  var z = 0.0;
  for (final y in [top, yc, yc - hh]) {
    z = math.min(z, _surf(s, 0, y, false));
  }
  _slab(
    b,
    torsoWeight(s, yc),
    Vector3(0, yc, z),
    Vector3(-1, 0, 0),
    Vector3(0, 0, -1),
    hw,
    hh,
    0.062 * k,
    _bagFace,
    side: _bagSide,
    taper: 0.84,
    outline: _packShape,
  );
  for (final sign in [1.0, -1.0]) {
    final xs = sign * math.min(hw * 0.8, wTop * 0.62);
    final front = _strap(
      b,
      s,
      [(xs, yTop), (xs * 1.18, yTop - 0.07 * k), (xs * 1.5, yc - hh * 0.5)],
      true,
      0.022 * k,
      _bagStrap,
    );
    final back = _strap(
      b,
      s,
      [(xs, yTop), (xs, top - 0.03 * k)],
      false,
      0.022 * k,
      _bagStrap,
    );
    _join(b, front.sublist(0, 2), back.sublist(0, 2), _bagStrap);
  }
}

void _buildRound(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final h = _crossBody(b, s, 0.014);
  const u = 0.71;
  _slab(
    b,
    h.wt,
    h.at(u) + Vector3(0, -0.058 * k, 0),
    h.right(u),
    h.out(u),
    0.062 * k,
    0.062 * k,
    0.03 * k,
    _bagFace,
    side: _bagSide,
    taper: 0.9,
    outline: _octagon,
  );
}

void _buildPouch(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final h = _crossBody(b, s, 0.026);
  const u = 0.69;
  _slab(
    b,
    h.wt,
    h.at(u) + Vector3(0, -0.04 * k, 0),
    h.right(u),
    h.out(u),
    0.05 * k,
    0.048 * k,
    0.036 * k,
    _bagFace,
    side: _bagSide,
    taper: 0.84,
    outline: _pouchShape,
  );
}

/// A belt: its hoop.
_Hoop _belt(
  FacetBuilder b,
  FacetSpec s, {
  double tall = 0.024,
  double hw = 0.022,
  double hh = 0.02,
  double droop = 0,
}) {
  final k = _unit(s);
  final y = _waistY(s);
  final h = _Hoop(s, y, y - droop * k, y + tall * k, 0.004);
  h.band(b, tall * k, _wBand);
  _slab(
    b,
    h.wt,
    h.at(0.5) + Vector3(0, tall * k / 2, 0),
    h.right(0.5),
    h.out(0.5),
    hw * k,
    hh * k,
    0.008 * k,
    _wBuckle,
    side: _wEdge,
    taper: 0.92,
  );
  return h;
}

const _daggerBlade = [(0.0, -1.0), (0.42, 0.1), (0.0, 0.3), (-0.42, 0.1)];
const _daggerGuard = [(-0.8, 0.5), (0.8, 0.5), (0.8, 0.3), (-0.8, 0.3)];
const _daggerGrip = [(-0.24, 1.0), (0.24, 1.0), (0.24, 0.5), (-0.24, 0.5)];
const _heartL = [
  (0.0, 0.5),
  (-0.45, 1.0),
  (-1.0, 0.55),
  (-0.9, -0.05),
  (0.0, -1.0),
];
const _heartR = [
  (0.0, 0.5),
  (0.0, -1.0),
  (0.9, -0.05),
  (1.0, 0.55),
  (0.45, 1.0),
];

/// Where the wallet chains of [s] hang lowest (what a charm hangs from).
(_Hoop, Vector3) _chainsOf(FacetSpec s, [FacetBuilder? b]) {
  final k = _unit(s);
  final y = _waistY(s);
  final h = _Hoop(s, y, y - 0.09 * k, y + 0.02 * k, 0.004);
  final bld = b ?? FacetBuilder(Tex.gearPage.toDouble());
  final low = _chain(bld, h, 0.4, 0.13, 0.085 * k, 0.014 * k, _wChain);
  _chain(bld, h, 0.39, 0.15, 0.05 * k, 0.011 * k, _wChain2);
  return (h, low);
}

void _buildChains(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  _belt(b, s, tall: 0.018, hw: 0.018, hh: 0.016, droop: 0.09);
  final (h, _) = _chainsOf(s, b);
  // The wallet's corner showing at the back pocket.
  _slab(
    b,
    h.wt,
    h.at(0.115) + Vector3(0, -0.02 * k, 0),
    h.right(0.115),
    h.out(0.115),
    0.026 * k,
    0.024 * k,
    0.008 * k,
    _wPouch,
    side: _wEdge,
  );
}

void _dagger(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final (h, low) = _chainsOf(s);
  const u = 0.265;
  for (final shape in [_daggerBlade, _daggerGuard, _daggerGrip]) {
    _slab(
      b,
      h.wt,
      low + Vector3(0, -0.034 * k, 0),
      h.right(u),
      h.out(u),
      0.016 * k,
      0.03 * k,
      0.002,
      _wCharm,
      outline: shape,
    );
  }
}

const _strapT = 0.46;

void _buildLegHeart(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final leg = _Leg(s, 1);
  leg.band(b, _strapT, 0.022 * k, 0.004, _wBand);
  _slab(
    b,
    leg.wt,
    leg.point(0, _strapT, 0.004) + Vector3(0, 0.011 * k, 0),
    Vector3(0, 0, -1),
    Vector3(1, 0, 0),
    0.018 * k,
    0.017 * k,
    0.006 * k,
    _wBuckle,
    side: _wEdge,
    taper: 0.92,
  );
}

Vector3 _heartPivot(FacetSpec s) =>
    _Leg(s, 1).point(math.pi * 0.42, _strapT, 0.008);

void _heart(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final at = _heartPivot(s);
  final out = Vector3(math.cos(math.pi * 0.42), 0, math.sin(math.pi * 0.42));
  final right = _up.cross(out).normalized();
  final wt = _Leg(s, 1).wt;
  // A link of chain, then the heart.
  _slab(
    b,
    wt,
    at + Vector3(0, -0.01 * k, 0),
    right,
    out,
    0.005 * k,
    0.012 * k,
    0.001,
    _wChain,
  );
  for (final half in [_heartL, _heartR]) {
    _slab(
      b,
      wt,
      at + Vector3(0, -0.04 * k, 0),
      right,
      out,
      0.022 * k,
      0.022 * k,
      0.002,
      _wCharm,
      outline: half,
    );
  }
}

void _buildHolster(FacetBuilder b, FacetSpec s) {
  final k = _unit(s);
  final y = _waistY(s);
  final h = _Hoop(s, y, y - 0.02 * k, y + 0.02 * k, 0.004);
  h.band(b, 0.018 * k, _wBand);
  final leg = _Leg(s, 1);
  const t0 = 0.34, t1 = 0.66;
  leg.band(b, t0, 0.018 * k, 0.004, _wBand);
  leg.band(b, t1, 0.018 * k, 0.004, _wBand);
  // The strap down from the belt to the leg.
  final half = 0.011 * k;
  final a = h.at(0.25), o = h.out(0.25);
  final low = leg.point(0, t0, 0.006) + Vector3(0, 0.018 * k, 0);
  final top = [
    b.vert(a + Vector3(0, 0, half) + o * 0.002, h.wt),
    b.vert(a + Vector3(0, 0, -half) + o * 0.002, h.wt),
  ];
  final foot = [
    b.vert(low + Vector3(0, 0, half), leg.wt),
    b.vert(low + Vector3(0, 0, -half), leg.wt),
  ];
  b.polyFacing(
    [top[0], top[1], foot[1], foot[0]],
    [
      _wChain2.at(0, 0),
      _wChain2.at(0, 1),
      _wChain2.at(1, 1),
      _wChain2.at(1, 0),
    ],
    Vector3(0, low.y, 0),
  );
  // The clip on the belt, the pouch between the leg's two straps.
  _slab(
    b,
    h.wt,
    h.at(0.5) + Vector3(0, 0.009 * k, 0),
    h.right(0.5),
    h.out(0.5),
    0.018 * k,
    0.014 * k,
    0.007 * k,
    _wBuckle,
    side: _wEdge,
    taper: 0.92,
  );
  final mid = (leg.point(0, t0, 0.004) + leg.point(0, t1, 0.004)) * 0.5;
  _slab(
    b,
    leg.wt,
    mid + Vector3(0, 0.009 * k, 0),
    Vector3(0, 0, -1),
    Vector3(1, 0, 0),
    0.034 * k,
    0.05 * k,
    0.022 * k,
    _wPouch,
    side: _wEdge,
    taper: 0.86,
  );
}

// ---------------------------------------------------------------------------
// The parts

const _hotPink = 0xFFFF4FA0, _acid = 0xFFA6E22E, _sky = 0xFF48B0E8;
const _orange = 0xFFFF8A1E, _uv = 0xFF8A3FF0, _lemon = 0xFFF5E050;
const _ink = 0xFF17171B, _bone = 0xFFF4F0E4, _teal = 0xFF18A8A0;
const _red = 0xFFE02A2A, _mint = 0xFF7FE0B8, _lilac = 0xFFC8A8F0;
const _tan = 0xFFB98A54, _cobalt = 0xFF2440D0, _plum = 0xFF5A1E6E;

AccessoryPart _part(
  PartSlot slot,
  String id,
  String label,
  void Function(Painter p, _Colours c) paint,
  List<(String, _Colours)> ways,
  void Function(FacetBuilder b, FacetSpec s) build, {
  required int triangles,
  List<FacetMover> Function(FacetSpec s)? movers,
}) {
  final bag = slot == PartSlot.back;
  final chans = bag
      ? const [ColorChannel.bag, ColorChannel.bag2, ColorChannel.bagMetal]
      : const [ColorChannel.belt, ColorChannel.belt2, ColorChannel.beltMetal];
  return AccessoryPart(
    id: id,
    slot: slot,
    label: label,
    gear: true,
    build: build,
    movers: movers,
    paint: (p, s) {
      final c = ways.first.$2, pal = s.palette;
      paint(
        p,
        _Colours(
          pal.gearColor(chans[0], c.main),
          pal.gearColor(chans[1], c.second),
          pal.gearColor(chans[2], c.metal),
        ),
      );
    },
    channels: chans,
    triangles: triangles,
    colorways: [
      for (final (name, c) in ways)
        Colorway(name, {
          chans[0]: c.main,
          chans[1]: c.second,
          chans[2]: c.metal,
        }),
    ],
  );
}

/// Bags: the back slot.
final List<AccessoryPart> bagParts = [
  _part(
    PartSlot.back,
    'bag_bum_colourblock',
    'Colour-block bum bag',
    _paintBum,
    const [
      ('Jam and teal', _Colours(_plum, _teal, _gold)),
      ('Acid rave', _Colours(_acid, _hotPink, _silver)),
      ('Sky and orange', _Colours(_sky, _orange, _silver)),
      ('Black and lemon', _Colours(_ink, _lemon, _gun)),
    ],
    _buildBum,
    triangles: 34,
  ),
  _part(
    PartSlot.back,
    'bag_mini_backpack_suede',
    'Mini suede backpack',
    (p, c) => _paintPack(p, c, patent: false),
    const [
      ('Tan', _Colours(_tan, 0xFF7A4E2A, _brass)),
      ('Grape', _Colours(_uv, _lemon, _gold)),
      ('Mint', _Colours(_mint, _hotPink, _silver)),
      ('Rust', _Colours(0xFFC8502A, _teal, _brass)),
    ],
    _buildPack,
    triangles: 40,
  ),
  _part(
    PartSlot.back,
    'bag_mini_backpack_patent',
    'Patent mini backpack',
    (p, c) => _paintPack(p, c, patent: true),
    const [
      ('Black', _Colours(_ink, _red, _silver)),
      ('Cherry', _Colours(_red, _bone, _gold)),
      ('Bubblegum', _Colours(_hotPink, _sky, _silver)),
      ('Lilac', _Colours(_lilac, _lemon, _gold)),
    ],
    _buildPack,
    triangles: 40,
  ),
  _part(
    PartSlot.back,
    'bag_round_studded',
    'Round studded bag',
    _paintRound,
    const [
      ('Black and steel', _Colours(_ink, 0xFF2C2C34, _silver)),
      ('Oxblood and gold', _Colours(0xFF7A1E2A, _ink, _gold)),
      ('White and pink', _Colours(_bone, _hotPink, _silver)),
      ('Cobalt and lime', _Colours(_cobalt, _acid, _gun)),
    ],
    _buildRound,
    triangles: 50,
  ),
  _part(
    PartSlot.back,
    'bag_crossbody_pouch',
    'Cross-body belt pouch',
    _paintPouch,
    const [
      ('Saddle', _Colours(_tan, 0xFF7A4E2A, _brass)),
      ('Fire engine', _Colours(_red, _lemon, _gold)),
      ('Teal and orange', _Colours(_teal, _orange, _silver)),
      ('Violet and mint', _Colours(_uv, _mint, _silver)),
    ],
    _buildPouch,
    triangles: 44,
  ),
];

/// Belts, wallet chains and leg straps: the waist slot.
final List<AccessoryPart> waistParts = [
  _part(
    PartSlot.waist,
    'belt_studded',
    'Studded belt',
    _paintStudded,
    const [
      ('Black and steel', _Colours(_ink, _silver, _silver)),
      ('White, pink studs', _Colours(_bone, _hotPink, _silver)),
      ('Red and gold', _Colours(_red, _gold, _gold)),
      ('Violet, lime studs', _Colours(_uv, _acid, _gun)),
    ],
    (b, s) => _belt(b, s),
    triangles: 26,
  ),
  _part(
    PartSlot.waist,
    'belt_star_buckle',
    'Star belt, big buckle',
    _paintStar,
    const [
      ('Black and white', _Colours(_ink, _bone, _silver)),
      ('Cobalt and lemon', _Colours(_cobalt, _lemon, _gold)),
      ('Hot pink and black', _Colours(_hotPink, _ink, _silver)),
      ('Orange and teal', _Colours(_orange, _teal, _gun)),
    ],
    (b, s) => _belt(b, s, tall: 0.03, hw: 0.04, hh: 0.036),
    triangles: 26,
  ),
  _part(
    PartSlot.waist,
    'chain_wallet_double',
    'Double wallet chain',
    _paintChains,
    const [
      ('Steel', _Colours(_ink, _gun, _silver)),
      ('Gold on tan', _Colours(_tan, _brass, _gold)),
      ('Pink and steel', _Colours(_bone, _hotPink, _silver)),
      ('Lime and violet', _Colours(_uv, _acid, _gun)),
    ],
    _buildChains,
    triangles: 60,
  ),
  _part(
    PartSlot.waist,
    'chain_wallet_dagger',
    'Wallet chain with a dagger',
    _paintChains,
    const [
      ('Steel', _Colours(_ink, _gun, _silver)),
      ('Gold and oxblood', _Colours(0xFF7A1E2A, _gold, _gold)),
      ('Ice', _Colours(_bone, _sky, _silver)),
      ('Toxic', _Colours(_ink, _acid, _uv)),
    ],
    _buildChains,
    triangles: 68,
    movers: (s) {
      final (_, low) = _chainsOf(s);
      return [
        FacetMover(
          name: 'dagger',
          joint: FJ.hips,
          pivot: low,
          axis: Vector3(0, -1, 0),
          kind: MoverKind.spring,
          rate: 1.3,
          length: 0.05 * _unit(s),
          gear: true,
          build: (b) => _dagger(b, s),
        ),
      ];
    },
  ),
  _part(
    PartSlot.waist,
    'strap_leg_heart',
    'Leg strap with a heart',
    _paintLegHeart,
    const [
      ('Black, red heart', _Colours(_ink, _red, _silver)),
      ('Pink, lemon heart', _Colours(_hotPink, _lemon, _gold)),
      ('White, sky heart', _Colours(_bone, _sky, _silver)),
      ('Violet, mint heart', _Colours(_uv, _mint, _gun)),
    ],
    _buildLegHeart,
    triangles: 30,
    movers: (s) => [
      FacetMover(
        name: 'legHeart',
        joint: FJ.upperLegL,
        pivot: _heartPivot(s),
        axis: Vector3(0, -1, 0),
        kind: MoverKind.spring,
        rate: 1.5,
        length: 0.05 * _unit(s),
        phase: 0.3,
        gear: true,
        build: (b) => _heart(b, s),
      ),
    ],
  ),
  _part(
    PartSlot.waist,
    'strap_thigh_holster',
    'Thigh holster straps',
    _paintHolster,
    const [
      ('Olive and tan', _Colours(0xFF5A6334, _tan, _brass)),
      ('Black and orange', _Colours(_ink, _orange, _gun)),
      ('Sky and lemon', _Colours(_sky, _lemon, _silver)),
      ('Plum and mint', _Colours(_plum, _mint, _silver)),
    ],
    _buildHolster,
    triangles: 62,
  ),
];
