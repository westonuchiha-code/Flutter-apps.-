// No empty space between a short top's or jacket's hem and the
// waistband: every top (worn alone, and with each jacket worn open over
// it) on every bottom and body is drawn round, and the torso's outline
// checked row by row between the hem and the seat.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/body.dart' show buildTorso;
import 'package:character_kit/src/facet/layer.dart' show buildOuterShell;
import 'package:flutter_test/flutter_test.dart';

/// Texels per metre of the check's grid.
const _res = 400.0;

/// The torso's (and a jacket shell's) coverage seen from [yaw] degrees
/// round and [pitch] degrees up, drawn flat (no perspective).
class _View {
  _View(List<Float32List> pos, List<Uint32List> idx, double yaw, double pitch)
    : _yaw = yaw * math.pi / 180,
      _pitch = pitch * math.pi / 180 {
    var x0 = double.infinity, x1 = -double.infinity;
    var y0 = double.infinity, y1 = -double.infinity;
    final pts = <List<(double, double)>>[];
    for (final p in pos) {
      final l = <(double, double)>[];
      for (var i = 0; i < p.length; i += 3) {
        final q = project(p[i], p[i + 1], p[i + 2]);
        l.add(q);
        x0 = math.min(x0, q.$1);
        x1 = math.max(x1, q.$1);
        y0 = math.min(y0, q.$2);
        y1 = math.max(y1, q.$2);
      }
      pts.add(l);
    }
    left = x0 - 0.01;
    bottom = y0 - 0.01;
    w = ((x1 - left + 0.01) * _res).ceil();
    h = ((y1 - bottom + 0.01) * _res).ceil();
    cover = Uint8List(w * h);
    for (final (k, ix) in idx.indexed) {
      final l = pts[k];
      for (var i = 0; i + 2 < ix.length; i += 3) {
        _tri(l[ix[i]], l[ix[i + 1]], l[ix[i + 2]]);
      }
    }
  }

  final double _yaw, _pitch;
  late final double left, bottom;
  late final int w, h;
  late final Uint8List cover;

  /// Where a point lands (metres across, metres up the picture).
  (double, double) project(double x, double y, double z) {
    final cx = x * math.cos(_yaw) - z * math.sin(_yaw);
    final cz = x * math.sin(_yaw) + z * math.cos(_yaw);
    return (cx, y * math.cos(_pitch) - cz * math.sin(_pitch));
  }

  int row(double y) => ((y - bottom) * _res).floor();

  void _tri((double, double) a, (double, double) b, (double, double) c) {
    double px(double x) => (x - left) * _res;
    double py(double y) => (y - bottom) * _res;
    final ax = px(a.$1), ay = py(a.$2), bx = px(b.$1), by = py(b.$2);
    final cx = px(c.$1), cy = py(c.$2);
    final area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
    if (area.abs() < 1e-9) return;
    final minX = math.max(0, math.min(ax, math.min(bx, cx)).floor());
    final maxX = math.min(w - 1, math.max(ax, math.max(bx, cx)).ceil());
    final minY = math.max(0, math.min(ay, math.min(by, cy)).floor());
    final maxY = math.min(h - 1, math.max(ay, math.max(by, cy)).ceil());
    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        final qx = x + 0.5, qy = y + 0.5;
        final w0 = ((bx - qx) * (cy - qy) - (cx - qx) * (by - qy)) / area;
        final w1 = ((cx - qx) * (ay - qy) - (ax - qx) * (cy - qy)) / area;
        final w2 = 1 - w0 - w1;
        // (A hair over the edges: neighbouring triangles leave no cracks.)
        if (w0 >= -0.02 && w1 >= -0.02 && w2 >= -0.02) cover[y * w + x] = 1;
      }
    }
  }

  /// The covered span of row [r] and whether it has a gap inside it.
  ({int from, int to, bool hole}) span(int r) {
    var from = -1, to = -1;
    for (var x = 0; x < w; x++) {
      if (cover[r * w + x] == 0) continue;
      if (from < 0) from = x;
      to = x;
    }
    // (A texel or two in from the ends is the outline's own jaggedness.)
    var hole = false;
    for (var x = from + 3; x < to - 2 && from >= 0; x++) {
      if (cover[r * w + x] == 0) hole = true;
    }
    return (from: from, to: to, hole: hole);
  }
}

/// The lowest hem of [s] (a fold in its torso, or its jacket's), and the
/// widest ring under it (the seat), or null if it has no hem.
(TorsoRing, TorsoRing)? _hemAndSeat(FacetSpec s) {
  final t = s.torso;
  TorsoRing? hem;
  for (var i = 0; i + 1 < t.length; i++) {
    if (t[i + 1].y < t[i].y - 1e-6 && t[i + 1].w > t[i].w) {
      if (hem == null || t[i + 1].y < hem.y) hem = t[i + 1];
    }
  }
  if (s.outer.isNotEmpty && (hem == null || s.outer.first.y < hem.y)) {
    hem = s.outer.first;
  }
  if (hem == null) return null;
  // (Not the crotch: a hem that low covers the hips, with no waist.)
  TorsoRing? seat;
  for (final r in t.skip(1)) {
    if (r.y < hem.y - 1e-6 && (seat == null || r.w > seat.w)) seat = r;
  }
  return seat == null ? null : (hem, seat);
}

/// What is wrong with the waist of [d], or null if nothing.
String? waistFault(CharacterDesign d) {
  final s = d.toSpec();
  final hs = _hemAndSeat(s);
  if (hs == null) return null;
  final (hem, seat) = hs;
  final body = FacetBuilder(Tex.page.toDouble());
  final under = FacetBuilder(Tex.page.toDouble());
  final outer = FacetBuilder(Tex.page.toDouble());
  buildTorso(body, s, under);
  buildOuterShell(outer, s);
  final torso = [
    for (final b in [body, under])
      if (b.triangleCount > 0) b.build().mesh,
  ];
  final all = [...torso, if (outer.triangleCount > 0) outer.build().mesh];
  // The band between the seat and the hem, a little in from each (clear
  // of the hem's own sloping edge).
  final gap = hem.y - seat.y;
  final y0 = seat.y + gap * 0.12;
  final y1 = hem.y - math.max(gap * 0.08, 0.01);
  if (y1 <= y0) return null;
  // Level all round, with a jacket's shell: the outline must not pinch
  // in under the hem. From below and above, the torso alone (an open
  // jacket shows the background past its front edges, as it should):
  // no hole across it.
  for (final (yaw, pitch) in [
    for (var a = 0.0; a < 360; a += 30) (a, 0.0),
    for (var a = 0.0; a < 360; a += 45) (a, -35.0),
    for (var a = 0.0; a < 360; a += 90) (a, 25.0),
  ]) {
    final meshes = pitch == 0 ? all : torso;
    final v = _View(
      [for (final m in meshes) m.positions],
      [for (final m in meshes) m.indices],
      yaw,
      pitch,
    );
    int rowAt(double y) => v.row(v.project(0, y, 0).$2);
    double across(int r) {
      final sp = v.span(r);
      return sp.from < 0 ? 0 : (sp.to - sp.from + 1) / _res;
    }

    final r0 = rowAt(y0), r1 = rowAt(y1);
    var narrowest = double.infinity;
    for (var r = math.min(r0, r1); r <= math.max(r0, r1); r++) {
      if (r < 0 || r >= v.h) continue;
      final sp = v.span(r);
      if (sp.from < 0) return '${s.name}: nothing at all at $yaw°/$pitch°';
      if (sp.hole) {
        return '${s.name}: a hole across the waist at $yaw°/$pitch°';
      }
      narrowest = math.min(narrowest, across(r));
    }
    if (pitch != 0) continue;
    // The outline keeps to about the narrower of the hem (just above
    // it) and the seat, as drawn.
    final want =
        math.min(across(rowAt(hem.y + 0.006)), across(rowAt(seat.y))) * 0.8;
    if (narrowest < want) {
      return '${s.name}: pinched in under the hem at $yaw° '
          '(${(narrowest * 100).toStringAsFixed(1)} cm across, the hem and '
          'seat want ${(want * 100).toStringAsFixed(1)})';
    }
  }
  return null;
}

void main() {
  test('the narrow waist under a short hem is filled out', () {
    // Juno's own cropped track jacket over her shorts: 8 cm half width at
    // the waistband under a 13 cm hem, before the fill.
    final s = junoDesign.toSpec();
    final waist = s.torso.firstWhere((r) => (r.y - 0.955).abs() < 1e-6);
    expect(waist.w, greaterThan(0.11));
    // Her preset has it already (the base set as designs is the base set).
    final again = fillWaist(juno.torso);
    for (var i = 0; i < juno.torso.length; i++) {
      expect(again[i].w, juno.torso[i].w);
      expect(again[i].front, juno.torso[i].front);
      expect(again[i].back, juno.torso[i].back);
    }
    // Rings are only let out, and nothing changes without a notch.
    const plain = [
      TorsoRing(0.8, 0.05, 0.05, 0.05),
      TorsoRing(0.9, 0.12, 0.09, 0.09),
      TorsoRing(1.0, 0.11, 0.08, 0.08),
      TorsoRing(1.2, 0.13, 0.09, 0.09),
    ];
    for (final (a, b) in [
      for (var i = 0; i < plain.length; i++) (plain[i], fillWaist(plain)[i]),
    ]) {
      expect(b.w, a.w);
    }
    final notched = [
      ...juno.torso.take(2),
      const TorsoRing(0.955, 0.08, 0.06, 0.062),
      const TorsoRing(1.025, 0.084, 0.066, 0.062),
      ...juno.torso.skip(4),
    ];
    final filled = fillWaist(notched);
    expect(filled[2].w, greaterThan(0.11));
    for (var i = 0; i < notched.length; i++) {
      expect(filled[i].w, greaterThanOrEqualTo(notched[i].w));
      expect(filled[i].y, notched[i].y);
    }
  });

  test('every top, jacket and bottom: no empty space at the waist', () {
    final faults = <String>[];
    var checked = 0;
    for (final base in facetBaseDesigns) {
      final tops = FacetParts.fitting(PartSlot.top, base.body);
      final jackets = [
        for (final p in tops)
          if (p is TopPart && p.isOuter) p.id,
      ];
      for (final t in tops) {
        for (final b in FacetParts.fitting(PartSlot.bottom, base.body)) {
          for (final o in <String?>[null, ...jackets]) {
            if (o == t.id) continue;
            var d = base.copyWith(top: t.id, bottom: b.id);
            if (o != null) d = d.copyWith(outer: o, outerOpen: true);
            if (d.validate().isNotEmpty) continue;
            checked++;
            final f = waistFault(d);
            if (f != null) {
              faults.add('${t.id}${o == null ? '' : '+$o'}/${b.id} $f');
            }
          }
        }
      }
    }
    expect(checked, greaterThan(100));
    expect(faults, isEmpty);
  });
}
