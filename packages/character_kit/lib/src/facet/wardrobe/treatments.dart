import 'dart:math' as math;

import '../painter.dart';
import '../spec.dart';
import 'print_panel.dart';

/// What has been done to a top's cloth after it was made (a tee
/// finish): `CharacterDesign.treatment`, on tops that take one (the tees
/// so far). It is painted into the top's own pictures by the cloth's
/// measure ([clothMeasure]), so it runs unbroken round the body, under
/// the folds and under any print.
abstract final class Treatment {
  /// Bleach blotches and spatter, frayed holes, ripped hems.
  static const distressed = 'distressed';

  /// Crumple dye: veins and blots of a second dye (the accent colour)
  /// over the cloth.
  static const tieDye = 'tie_dye';

  static const all = [distressed, tieDye];
}

const _white = 0xFFFFFFFF;

double _hash(int x, int y, int z) {
  var h = x * 374761393 + y * 668265263 + z * 2147483647;
  h = (h ^ (h >> 13)) * 1274126177;
  h ^= h >> 16;
  return (h & 0xFFFF) / 0xFFFF;
}

/// Smooth noise in space, 0..1.
double _noise(double x, double y, double z) {
  final ix = x.floor(), iy = y.floor(), iz = z.floor();
  double s(double t) => t * t * (3 - 2 * t);
  final fx = s(x - ix), fy = s(y - iy), fz = s(z - iz);
  double l(double a, double b, double t) => a + (b - a) * t;
  double at(int dy, int dz) =>
      l(_hash(ix, iy + dy, iz + dz), _hash(ix + 1, iy + dy, iz + dz), fx);
  return l(l(at(0, 0), at(1, 0), fy), l(at(0, 1), at(1, 1), fy), fz);
}

double _fbm(double x, double y, double z) =>
    (_noise(x, y, z) +
        _noise(x * 2.1 + 7, y * 2.1 + 3, z * 2.1 + 5) * 0.5 +
        _noise(x * 4.3 + 1, y * 4.3 + 9, z * 4.3 + 2) * 0.25) /
    1.75;

double _lum(int c) =>
    ((c >> 16) & 255) * 0.3 + ((c >> 8) & 255) * 0.59 + (c & 255) * 0.11;

/// Paints the treatment of [s] (if it has one) over the rows [y0] to
/// [y1] of the current region: the torso's picture if [torso], else a
/// sleeve's. [hem] is the row the cloth ends at (wear gathers there and
/// at the collar). Returns whether it did.
bool paintTreatment(
  Painter p,
  FacetSpec s,
  double y0,
  double y1, {
  required bool torso,
  required double hem,
}) {
  final kind = s.treatment;
  if (kind == null || !Treatment.all.contains(kind)) return false;
  final c = s.palette;
  final m = clothMeasure(p, s, torso: torso);
  // A point of the cloth in space: round a tube, so nothing has a seam.
  final r = m.round / (2 * math.pi), off = torso ? 0.0 : 40.0;
  (double, double, double) where(double x, double y) {
    final (u, v) = m.at(x, y);
    final a = u / r;
    return (math.cos(a) * r + off, math.sin(a) * r, v);
  }

  if (kind == Treatment.tieDye) {
    // (The second dye is the accent colour.)
    final dye = c.accent;
    final mid = mixColor(c.top, dye, 0.45), dark = mixColor(c.top, dye, 0.9);
    p.plotEach(0, y0, p.w, y1, (x, y) {
      final (a, b, d) = where(x, y);
      // Veins where the crumpled cloth took the dye, and blots.
      final n = _fbm(a * 1.5, b * 1.5, d * 1.5);
      final wob = _fbm(a * 3.4 + 11, b * 3.4, d * 3.4 + 4);
      final t = n * 6 + wob * 0.9;
      final vein = ((t - t.floorToDouble()) - 0.5).abs() * 2;
      final blot = _fbm(a * 0.9 + 21, b * 0.9 + 5, d * 0.9);
      if (vein < 0.17 || blot > 0.64) return dark;
      if (vein < 0.4 || blot > 0.55) return mid;
      return null;
    });
    return true;
  }
  // Distressed.
  final dim = _lum(c.top) < 110;
  final bleach = dim
      ? mixColor(c.top, 0xFFB0603A, 0.55)
      : mixColor(c.top, _white, 0.6);
  final core = dim
      ? mixColor(c.top, 0xFFC8804A, 0.75)
      : mixColor(c.top, _white, 0.85);
  final rim = mixColor(c.topShade, c.line, 0.5);
  p.plotEach(0, y0, p.w, y1, (x, y) {
    final (a, b, d) = where(x, y);
    // Wear gathers at the collar and shoulders and along the hem.
    final zone = math.max(
      (1 - y / 9).clamp(0.0, 1.0),
      (1 - (hem - y) / 8).clamp(0.0, 1.0),
    );
    final hole = _fbm(a * 4.6 + 3, b * 4.6 + 17, d * 4.6);
    if (zone > 0.2 && y > 4.5) {
      if (hole > 0.72 - 0.08 * zone) {
        return y - y.floorToDouble() < 0.3 ? c.skinShade : c.skin;
      }
      if (hole > 0.69 - 0.08 * zone) return rim;
    }
    final blotch = _fbm(a * 3.1 + 31, b * 3.1, d * 3.1 + 8);
    if (blotch > 0.7 - 0.1 * zone) return core;
    if (blotch > 0.63 - 0.1 * zone) return bleach;
    // Spatter: single drops.
    final sx = (a * 23).floor(), sy = (b * 23).floor(), sz = (d * 23).floor();
    if (_hash(sx, sy, sz) > 0.955) return bleach;
    return null;
  });
  return true;
}

/// A ripped hem for the distressed treatment: ragged bites out of the
/// cloth's last rows above [hem], showing [below] (what is under it).
/// Painted last, over the hem's own stitching.
void paintTornHem(
  Painter p,
  FacetSpec s,
  double hem,
  int below, {
  required bool torso,
  double depth = 3.2,
}) {
  if (s.treatment != Treatment.distressed) return;
  final m = clothMeasure(p, s, torso: torso);
  final r = m.round / (2 * math.pi);
  final rim = mixColor(s.palette.topShade, s.palette.line, 0.5);
  p.plotEach(0, hem - depth, p.w, hem, (x, y) {
    final (u, _) = m.at(x, hem - 1);
    final a = u / r;
    final n = _fbm(
      math.cos(a) * r * 7 + (torso ? 0 : 40),
      math.sin(a) * r * 7,
      3.5,
    );
    // How far up the tear reaches here.
    final reach = ((n - 0.36) * 3.6).clamp(0.0, 1.0) * depth;
    final up = hem - y;
    if (up < reach) return below;
    if (up < reach + 0.45 && reach > 0.2) return rim;
    return null;
  });
}
