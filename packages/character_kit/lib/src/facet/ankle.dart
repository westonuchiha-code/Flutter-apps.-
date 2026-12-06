import 'dart:math' as math;
import 'dart:typed_data';

import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'mesh.dart';
import 'spec.dart';

/// Where trousers meet shoes. The renderer sorts triangles and has no
/// depth buffer, so a hem that passes through a shoe shows as shards of
/// one poking out of the other, worst when the ankle bends. Here the
/// cloth is laid over the shoe instead: a point of a trouser leg that
/// would be inside the shoe moves out round it (a hem wrapping the heel)
/// or up onto it (the break over the instep, the cloth above it stacking
/// up), and what lies on the shoe moves with the foot.

/// The left shoe of a character as it is built (its solid form).
class ShoeForm {
  ShoeForm._(this._p, this._dark, this._samples, this._top);

  static final _made = Expando<ShoeForm>();

  /// The shoe [s] wears.
  factory ShoeForm.of(FacetSpec s) => _made[s] ??= ShoeForm._build(s);

  factory ShoeForm._build(FacetSpec s) {
    final b = FacetBuilder(Tex.page.toDouble());
    buildShoe(b, s, 1);
    final m = b.build().mesh;
    final p = Float32List(m.indices.length * 3);
    final dark = <bool>[];
    final samples = <Vector3>[];
    for (var t = 0; t + 2 < m.indices.length; t += 3) {
      final q = <Vector3>[];
      var flat = true;
      for (var k = 0; k < 3; k++) {
        final i = m.indices[t + k];
        p
          ..[(t + k) * 3] = m.positions[i * 3]
          ..[(t + k) * 3 + 1] = m.positions[i * 3 + 1]
          ..[(t + k) * 3 + 2] = m.positions[i * 3 + 2];
        q.add(
          Vector3(
            m.positions[i * 3],
            m.positions[i * 3 + 1],
            m.positions[i * 3 + 2],
          ),
        );
        // (The inside of a collar is one dark texel.)
        final i0 = m.indices[t];
        flat =
            flat &&
            (m.uvs[i * 2] - m.uvs[i0 * 2]).abs() < 1e-9 &&
            (m.uvs[i * 2 + 1] - m.uvs[i0 * 2 + 1]).abs() < 1e-9;
      }
      dark.add(flat);
      // Points over the triangle, about a centimetre apart.
      final n = math.max(
        1,
        (math.max((q[1] - q[0]).length, (q[2] - q[0]).length) / 0.012).ceil(),
      );
      for (var i = 0; i <= n; i++) {
        for (var j = 0; i + j <= n; j++) {
          samples.add(q[0] + (q[1] - q[0]) * (i / n) + (q[2] - q[0]) * (j / n));
        }
      }
    }
    return ShoeForm._(p, dark, samples, s.shoeH);
  }

  final Float32List _p;
  final List<bool> _dark;
  final List<Vector3> _samples;
  final double _top;

  Vector3 _at(int corner) =>
      Vector3(_p[corner * 3], _p[corner * 3 + 1], _p[corner * 3 + 2]);

  /// Where the ray from [o] along [d] meets each triangle: (how far,
  /// which triangle).
  Iterable<(double, int)> _hits(Vector3 o, Vector3 d) sync* {
    for (var t = 0; t < _dark.length; t++) {
      final a = _at(t * 3), e1 = _at(t * 3 + 1) - a, e2 = _at(t * 3 + 2) - a;
      final h = d.cross(e2);
      final det = e1.dot(h);
      if (det.abs() < 1e-12) continue;
      final s = o - a;
      final u = s.dot(h) / det;
      if (u < -1e-6 || u > 1 + 1e-6) continue;
      final q = s.cross(e1);
      final v = d.dot(q) / det;
      if (v < -1e-6 || u + v > 1 + 1e-6) continue;
      yield (e2.dot(q) / det, t);
    }
  }

  /// Whether [v] is within the shoe's opening seen from above (a leg
  /// going into its collar, at any height).
  bool inOpening(Vector3 v) {
    for (final (_, t) in _hits(Vector3(v.x, -1, v.z), Vector3(0, 1, 0))) {
      if (_dark[t] && _at(t * 3).y >= _top - 0.002) return true;
    }
    return false;
  }

  /// Whether [v] is in the opening or close round it ([axisX]: where the
  /// ankle is): of a ring that fills the collar.
  bool fills(Vector3 v, double axisX) =>
      inOpening(v) ||
      inOpening(Vector3(axisX + (v.x - axisX) * 0.75, v.y, v.z * 0.75));

  /// How far the shoe goes on over [v]: the distance up to its surface,
  /// or null if nothing of it is above.
  double? above(Vector3 v) {
    double? best;
    for (final (d, _) in _hits(v, Vector3(0, 1, 0))) {
      if (d > 1e-6 && (best == null || d < best)) best = d;
    }
    return best;
  }

  /// The height of the shoe's top over the place of [v] (seen from
  /// above), or null beside it.
  double? topAt(Vector3 v) {
    double? best;
    for (final (d, _) in _hits(Vector3(v.x, -1, v.z), Vector3(0, 1, 0))) {
      if (best == null || d - 1 > best) best = d - 1;
    }
    return best;
  }

  /// How far the shoe goes on from [v] along [dir] (level, a unit long),
  /// or null if nothing of it is that way.
  double? beyond(Vector3 v, Vector3 dir) {
    double? best;
    for (final (d, _) in _hits(v, dir)) {
      if (d > 1e-6 && (best == null || d > best)) best = d;
    }
    return best;
  }

  /// The distance from [v] to the shoe's surface.
  double distance(Vector3 v) {
    var best = double.infinity;
    for (final q in _samples) {
      final d = (q - v).length2;
      if (d < best) best = d;
    }
    return math.sqrt(best);
  }
}

/// How far a point may move sideways out of a shoe (more than this and
/// it goes up onto the shoe instead), and how far off it then stays.
const _reach = 0.034, _clear = 0.005;

/// How much a ring's points follow the foot before it counts as lying on
/// the shoe (and is drawn over it).
const hemOnShoe = 0.3;

/// How far in front of where it is a hem on a shoe is sorted (metres, for
/// a head 0.265 high): it wins over the shoe it lies on, and loses to
/// what is well in front of it (the toe, the other foot).
const hemBias = 0.05;

/// How much the top of a shoe's collar goes with the shin instead of the
/// foot.
const collarGive = 0.5;

/// The widest ring that still goes into a collar (a cuff, a sock), as a
/// part of half the foot's width; wider is a hem.
const narrowLeg = 0.93;

/// Where a trouser leg's cloth lies on the foot instead of the shin: no
/// higher up the leg than this (1: the knee, 2: the ankle).
const drapeFrom = 1.4;

/// Lays the rings of a left leg of [s] (their points, at [ts] along the
/// leg) over its shoe, moving the points that would be inside it. Gives
/// how much each point follows the foot (0..1; the rest the shin).
List<List<double>> drapeOverShoe(
  FacetSpec s,
  List<double> ts,
  List<List<Vector3>> rings,
) {
  final shares = [for (final r in rings) List.filled(r.length, 0.0)];
  if (rings.isEmpty) return shares;
  final form = ShoeForm.of(s);
  final n = rings.first.length;
  final axisX = s.footX;
  final was = [
    for (final r in rings) [for (final p in r) p.clone()],
  ];
  final tucked = [for (final r in rings) List.filled(r.length, false)];
  final lifted = [for (final r in rings) List.filled(r.length, false)];
  // The inside of a hem (a narrower ring at the same place) goes with
  // the hem, whatever it does.
  double across(int i) => (rings[i][0] - rings[i][n ~/ 2]).length2;
  for (var i = 0; i < rings.length; i++) {
    for (final j in [i - 1, i + 1]) {
      if (j < 0 || j >= rings.length || (ts[i] - ts[j]).abs() > 0.03) continue;
      if (across(i) < across(j)) tucked[i].fillRange(0, n, true);
    }
  }
  for (var i = 0; i < rings.length; i++) {
    if (ts[i] < drapeFrom) continue;
    // (Into the collar, or filling it: a sock, a cuff, a narrow leg. All
    // of the ring, and no wider than a cuff: a wide hem that would only
    // just go into a big collar lies on the shoe instead.)
    if (math.sqrt(across(i)) / 2 <= narrowLeg * s.footW / 2 &&
        rings[i].every((v) => form.fills(v, axisX))) {
      tucked[i].fillRange(0, n, true);
    }
    for (var k = 0; k < n; k++) {
      final v = rings[i][k];
      if (tucked[i][k]) continue;
      final up = form.above(v);
      if (up == null) continue;
      final out = Vector3(v.x - axisX, 0, v.z);
      if (out.length < 1e-6) continue;
      final dir = out.normalized();
      final side = form.beyond(v, dir);
      // (Nothing of the shoe further out: under an overhang, not in it.)
      if (side == null) continue;
      // Round the heel and the sides a hem goes out; over the instep
      // and the toe, up onto the shoe (its top, not a seam inside it).
      if (side + _clear <= _reach && v.z <= 0.03) {
        rings[i][k] = v + dir * (side + _clear);
      } else {
        rings[i][k] = Vector3(v.x, (form.topAt(v) ?? v.y + up) + _clear, v.z);
        lifted[i][k] = true;
      }
    }
  }
  for (var i = 0; i < rings.length; i++) {
    for (final j in [i - 1, i + 1]) {
      if (j < 0 || j >= rings.length || (ts[i] - ts[j]).abs() > 0.03) continue;
      for (var k = 0; k < n; k++) {
        if (!tucked[i][k] || tucked[j][k]) continue;
        rings[i][k] = was[i][k] + (rings[j][k] - was[j][k]);
      }
    }
  }
  // Cloth pushed up stacks: what is above it keeps part of its distance.
  for (var k = 0; k < n; k++) {
    for (var i = rings.length - 1; i > 0; i--) {
      if (ts[i - 1] < drapeFrom) break;
      final gap = was[i - 1][k].y - was[i][k].y;
      if (gap <= 0) continue;
      final least = rings[i][k].y + gap * 0.4;
      if (rings[i - 1][k].y < least) {
        final p = rings[i - 1][k];
        rings[i - 1][k] = Vector3(p.x, least, p.z);
      }
    }
  }
  for (var i = 0; i < rings.length; i++) {
    if (ts[i] < drapeFrom) continue;
    for (var k = 0; k < n; k++) {
      if (tucked[i][k]) continue;
      final d = form.distance(rings[i][k]);
      final f = ((d - 0.012) / 0.06).clamp(0.0, 1.0);
      shares[i][k] = 0.8 * (1 - f * f * (3 - 2 * f));
    }
  }
  for (var i = 0; i < rings.length; i++) {
    for (final j in [i - 1, i + 1]) {
      if (j < 0 || j >= rings.length || (ts[i] - ts[j]).abs() > 0.03) continue;
      for (var k = 0; k < n; k++) {
        if (tucked[i][k] && !tucked[j][k]) shares[i][k] = shares[j][k];
      }
    }
  }
  return shares;
}
