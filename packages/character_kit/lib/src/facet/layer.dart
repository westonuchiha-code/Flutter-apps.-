import 'package:engine3d/engine3d.dart';

import 'body.dart';
import 'mesh.dart';
import 'parts.dart';
import 'spec.dart';

/// The layer system: a jacket worn open over a top.
///
/// There is no depth buffer, so layers are solved in the geometry. The
/// top underneath keeps only what shows (its front, and what hangs out
/// below the jacket: see [buildTorso]); the arms are the jacket's sleeves
/// alone; and the jacket's body is this shell, a piece of its own with no
/// front panel. It is two-sided: through the opening its inside shows
/// behind the neck.
///
/// Three things keep the top from showing through the shell:
///  * the shell stands clear of the top all round ([clearShell]);
///  * under the shell the top has its rings at the shell's own heights
///    ([underShell]), so both bend the same way at every level (a ring of
///    one between two of the other would cut across it in a deep bend);
///  * what is left of the top under the shell is a piece of its own
///    ('under') that is drawn before the body and the shell (`depthBias`),
///    so sorting never puts it on top of the jacket or its sleeves.
///
/// The shell's picture ([Tex.outer]) is one half of the jacket, mirrored
/// onto the other.

/// Columns of [Tex.outer] (0..1): the front edge of the shell, and from
/// there to 1 the facing that turns in toward the body.
const shellEdgeU = 3.5 / 4;

/// Adds what the top or jacket of [s] builds besides its rings (a hood):
/// into [outer] when it is worn open, into [body] when it is the top.
void buildTopExtras(FacetBuilder body, FacetBuilder outer, FacetSpec s) {
  final part = FacetParts.outerOf(s) ?? FacetParts.topOf(s);
  part?.buildExtra?.call(s.outer.isEmpty ? body : outer, s);
}

/// Adds the shell of the jacket [s] wears open (nothing if it wears none).
void buildOuterShell(FacetBuilder b, FacetSpec s) {
  if (s.outer.length < 2) return;
  final top = s.outer.last.y, bottom = s.outer.first.y;
  // Per ring and side: the middle of the back, the four corners round to
  // the front edge, and the facing's inner edge.
  final rings = <List<List<int>>>[];
  final vs = <double>[];
  for (final r in s.outer) {
    final w = torsoWeight(s, r.y);
    final pts = ringPoints(
      Vector3(0, r.y, r.z),
      Tex.torsoSides,
      r.w,
      r.front,
      r.back,
      square: r.square,
    );
    final backMid = (pts[0] + pts[7]) / 2.0;
    final sides = <List<int>>[];
    for (final side in [1.0, -1.0]) {
      final edge = pts[3];
      // The facing turns in and lies down on the top underneath (almost:
      // it stays just clear of it), closing the gap at the front edge.
      final under = _outlineAt(s.torso, r.y);
      final Vector3 inner;
      if (under == null) {
        inner = Vector3(edge.x * 0.82, edge.y, edge.z - r.front * 0.2);
      } else {
        final on = ringPoints(
          Vector3(0, r.y, under.z),
          Tex.torsoSides,
          under.w,
          under.front,
          under.back,
          square: under.square,
        )[3];
        inner = Vector3(
          (edge.x + (on.x - edge.x) * 0.7) * 0.9,
          edge.y,
          edge.z + (on.z - edge.z) * 0.7 + (edge.x - on.x).abs() * 0.3,
        );
      }
      sides.add([
        for (final p in [backMid, pts[0], pts[1], pts[2], edge, inner])
          b.vert(Vector3(p.x * side, p.y, p.z), w),
      ]);
    }
    rings.add(sides);
    vs.add((top - r.y) / (top - bottom));
  }
  const us = [0.0, 0.5 / 4, 1.5 / 4, 2.5 / 4, shellEdgeU, 1.0];
  for (var j = 0; j + 1 < rings.length; j++) {
    final y = (s.outer[j].y + s.outer[j + 1].y) / 2;
    final inside = Vector3(0, y, 0);
    for (var side = 0; side < 2; side++) {
      final lo = rings[j][side], up = rings[j + 1][side];
      for (var k = 0; k < 5; k++) {
        final q = [lo[k], lo[k + 1], up[k + 1], up[k]];
        final tx = [
          Tex.outer.at(us[k], vs[j]),
          Tex.outer.at(us[k + 1], vs[j]),
          Tex.outer.at(us[k + 1], vs[j + 1]),
          Tex.outer.at(us[k], vs[j + 1]),
        ];
        // (The facing looks forward and inward; the rest outward.)
        b.polyFacing(q, tx, k == 4 ? inside + Vector3(0, 0, -1) : inside);
      }
    }
  }
}

/// [shell] (a jacket's rings, hem to collar) let out wherever it would
/// come within [gap] of [inner] (the torso under it, bottom to top).
List<TorsoRing> clearShell(
  List<TorsoRing> shell,
  List<TorsoRing> inner,
  double gap,
) {
  ({double w, double front, double back})? at(double y) {
    // The widest the torso is at this height (hems double back).
    ({double w, double front, double back})? best;
    for (var i = 0; i + 1 < inner.length; i++) {
      final a = inner[i], c = inner[i + 1];
      final lo = a.y < c.y ? a : c, hi = a.y < c.y ? c : a;
      if (y < lo.y - 1e-9 || y > hi.y + 1e-9) continue;
      final t = hi.y - lo.y < 1e-9 ? 0.0 : (y - lo.y) / (hi.y - lo.y);
      final o = (
        w: lo.w + (hi.w - lo.w) * t,
        front: lo.front + (hi.front - lo.front) * t,
        back: lo.back + (hi.back - lo.back) * t,
      );
      if (best == null || o.w > best.w) best = o;
    }
    return best;
  }

  // A crop top's hem (see [underShell]) keeps its own height, so it can
  // fall between two of the shell's rings, or just under the shell's hem.
  // The shell keeps its rings (its painters place things by them): the
  // two round such a hem are let out until the shell clears it between
  // them, and a shell hem close to the top's (just over or just under
  // it) is put just under it, so it covers it and leaves no strip of
  // waist inside the jacket.
  const apart = 0.016;
  final fold = foldedHemY(inner);
  if (shell.length >= 2 && inner.isNotEmpty) {
    shell = [...shell];
    if (fold != null &&
        (fold - shell.first.y).abs() < apart &&
        fold - 0.004 < shell[1].y - 0.008) {
      final h = shell.first;
      shell[0] = TorsoRing(
        fold - 0.004,
        h.w,
        h.front,
        h.back,
        square: h.square,
        z: h.z,
        v: h.v,
      );
    }
    for (final r in inner) {
      if (r.y <= shell.first.y || r.y >= inner.last.y - 1e-6) continue;
      final k = shell.indexWhere((s) => s.y > r.y);
      if (k < 1) continue;
      final lo = shell[k - 1], hi = shell[k];
      final o = _outlineAt([lo, hi], r.y)!;
      double short(double own, double at) {
        final d = own + gap - at;
        return d > 0 ? d : 0;
      }

      final dw = short(r.w, o.w),
          df = short(r.front, o.front),
          db = short(r.back, o.back);
      if (dw == 0 && df == 0 && db == 0) continue;
      TorsoRing out(TorsoRing s) => TorsoRing(
        s.y,
        s.w + dw,
        s.front + df,
        s.back + db,
        square: s.square,
        z: s.z,
        v: s.v,
      );
      shell[k - 1] = out(lo);
      shell[k] = out(hi);
    }
  }

  double most(double a, double b) => a > b ? a : b;
  // Above the torso's top (a jacket's collar standing higher than the
  // top's) the collar stands clear of the top's opening.
  final last = inner.isEmpty ? null : inner.last;
  return [
    for (final r in shell)
      () {
        final o =
            at(r.y) ??
            (last != null && r.y > last.y
                ? (w: last.w, front: last.front, back: last.back)
                : null);
        if (o == null) return r;
        return TorsoRing(
          r.y,
          most(r.w, o.w + gap),
          most(r.front, o.front + gap),
          most(r.back, o.back + gap),
          square: r.square,
          z: r.z,
          v: r.v,
        );
      }(),
  ];
}

/// [inner] (a torso, bottom to top) with its rings under [shell] moved to
/// the shell's heights: what is below the shell's hem stays as it is, then
/// a ring at each of the shell's levels (on the torso's own outline), then
/// the torso's top.
///
/// A top with a hem (one that stops above the hips: a crop top, or a top
/// shorter than the jacket) keeps it, even where the shell's hem is at or
/// below it: the bare waist below it keeps its own rings as they are (the
/// body's own width) and only the top's cloth above it is moved to the
/// shell's heights, so the hem fold stays where it was and the midriff is
/// never the cloth's outline tapering down to the waist ([clearShell] then
/// lets the shell out over the hem, or brings its hem down over it).
List<TorsoRing> underShell(List<TorsoRing> inner, List<TorsoRing> shell) {
  if (shell.isEmpty) return inner;
  // (Rings closer together than this would read as a hem.)
  const apart = 0.016;
  // The top's own hem: its last fold (as [foldedHemY] finds it).
  var fold = 0;
  for (var i = 1; i < inner.length; i++) {
    if ((inner[i].y - inner[i - 1].y).abs() < 0.012) fold = i;
  }
  if (fold > 1 && fold < inner.length - 1) {
    // (The waist keeps its own rings: it is the body's own shape.)
    final waist = inner.sublist(0, fold), cloth = inner.sublist(fold);
    return [
      ...waist,
      ..._underShell(cloth, [
        for (final r in shell)
          if (r.y > cloth.first.y + apart) r,
      ]),
    ];
  }
  return _underShell(inner, shell);
}

List<TorsoRing> _underShell(List<TorsoRing> inner, List<TorsoRing> shell) {
  if (shell.isEmpty) return inner;
  final hem = shell.first.y, top = inner.last;
  TorsoRing at(double y) => _outlineAt(inner, y) ?? top;

  // (Rings closer together than this would read as a hem.)
  const apart = 0.016;
  final out = [
    for (final r in inner)
      if (r.y < hem - apart) r,
  ];
  for (final r in shell) {
    if (r.y > top.y - apart) break;
    if (out.isNotEmpty && r.y - out.last.y < apart) continue;
    out.add(at(r.y));
  }
  return out..add(top);
}

/// [inner] (a top under the open jacket [shell], bottom to top: see
/// [underShell]) with its collar tucked in under the jacket's. Where the
/// top's collar would stand above the shell's (a funnel or stand-up
/// collar under a low-necked shrug), or out through it (a wide collar
/// under a narrow one), it ends as a plain neckline instead: no higher
/// than the shell's collar, no wider than a tee's neckline ([neckR] is
/// the neck's radius) and inside the shell by [gap], yet clear of the
/// neck. A collar that sits inside the jacket's is left as it is.
List<TorsoRing> tuckCollar(
  List<TorsoRing> inner,
  List<TorsoRing> shell,
  double neckR,
  double gap,
) {
  if (shell.isEmpty || inner.length < 2) return inner;
  final collar = shell.last, top = inner.last;
  final above = top.y > collar.y + 0.001;
  final y = above ? collar.y : top.y;
  final room = above ? collar : (_outlineAt(shell, y) ?? collar);
  bool through(double own, double at) => own > at - gap;
  if (!above &&
      !through(top.w, room.w) &&
      !through(top.front, room.front) &&
      !through(top.back, room.back)) {
    return inner;
  }
  // (As a tee's neckline; never closer to the neck than a quarter of the
  // gap.)
  final least = neckR * 1.08 + gap / 4;
  double fit(double own, double at, double neckline) {
    var v = own;
    if (v > neckR * neckline) v = neckR * neckline;
    if (v > at - gap) v = at - gap;
    return v > least ? v : least;
  }

  // (Rings closer together than this would read as a hem.)
  const apart = 0.008;
  final out = [
    for (final r in inner.sublist(0, inner.length - 1))
      if (r.y < y - apart) r,
  ];
  final on = _outlineAt(inner, y) ?? top;
  return out..add(
    TorsoRing(
      y,
      fit(top.w, room.w, 1.8),
      fit(top.front, room.front, 1.7),
      fit(top.back, room.back, 1.65),
      square: on.square,
      z: on.z,
      v: top.v,
    ),
  );
}

/// The height of the last hem fold of [torso] (two rings closer together
/// than 0.012), or null if it has none.
double? foldedHemY(List<TorsoRing> torso) {
  double? hem;
  for (var i = 1; i < torso.length; i++) {
    if ((torso[i].y - torso[i - 1].y).abs() < 0.012) hem = torso[i].y;
  }
  return hem;
}

/// The height of the top's own hem on [s]: under an open jacket the one
/// it had before its rings were moved ([FacetSpec.topHemY]), otherwise
/// its last hem fold, or [fallback] if it has none.
double topHemOf(FacetSpec s, double fallback) =>
    s.topHemY ?? foldedHemY(s.torso) ?? fallback;

/// The outline of [torso] at height [y] (the widest, where a hem doubles
/// back), or null above and below it.
TorsoRing? torsoOutlineAt(List<TorsoRing> torso, double y) =>
    _outlineAt(torso, y);

TorsoRing? _outlineAt(List<TorsoRing> torso, double y) {
  TorsoRing? best;
  for (var i = 0; i + 1 < torso.length; i++) {
    final lo = torso[i], hi = torso[i + 1];
    if (hi.y - lo.y < 1e-9 || y < lo.y - 1e-9 || y > hi.y + 1e-9) continue;
    final t = (y - lo.y) / (hi.y - lo.y);
    double l(double a, double c) => a + (c - a) * t;
    final r = TorsoRing(
      y,
      l(lo.w, hi.w),
      l(lo.front, hi.front),
      l(lo.back, hi.back),
      square: l(lo.square, hi.square),
      z: l(lo.z, hi.z),
    );
    if (best == null || r.w > best.w) best = r;
  }
  return best;
}

/// How dark the shade under a hem is: the cloth's own colour times this
/// (baked into the facets; a lit character's 'shade' surface takes
/// [hemShadeColor] instead).
const hemShadeLight = 0.3;

/// The 'shade' surface's colour when the character is lit by the scene.
const hemShadeColor = 0xFF3A3A3A;

/// Adds the shade under every hem of [s] that stands off the body: the
/// top's own (where its torso doubles back down and out, over a narrower
/// waist or midriff) and an open jacket's shell. Each is a flat plate
/// across the hem's opening, just above the waistline, facing down and
/// painted as a dark shade of the hem's cloth: seen from below the hem
/// there is a shadow where the background showed. Nothing about the
/// outline changes: the hem still hangs out over the slim waist.
///
/// It is one-sided (from level or above it is not drawn) and a piece of
/// its own ('shade') sorted behind the body and the jacket (`depthBias`),
/// so it only ever fills what would otherwise be background: where it
/// crosses the waist, the waist is drawn over it.
void buildHemShade(FacetBuilder b, FacetSpec s) {
  List<Vector3> ring(TorsoRing r) => ringPoints(
    Vector3(0, r.y, r.z),
    Tex.torsoSides,
    r.w,
    r.front,
    r.back,
    square: r.square,
  );
  // (Facing down: away from a point high above.)
  Vector3 above(double y) => Vector3(0, y + 1, 0);
  void plate(List<Vector3> pts, Wt w, (double, double) texel, double y) =>
      b.polyFacing(
        [for (final p in pts) b.vert(p, w, shade: hemShadeLight)],
        [for (final _ in pts) texel],
        above(y),
      );

  // The top's own hems: across the hem ring, a fan round its middle (8
  // small triangles: they sort well against what is round them).
  final vs = torsoRows(s);
  for (final i in hemFolds(s.torso, s)) {
    final hem = s.torso[i + 1];
    final o = ring(hem), c = Vector3(0, hem.y, hem.z);
    final w = torsoWeight(s, hem.y);
    // (The hem's own row of the picture: its cloth, darkened.)
    final texel = Tex.torso.at(0.25, vs[i + 1]);
    for (var k = 0; k < o.length; k++) {
      plate([c, o[k], o[(k + 1) % o.length]], w, texel, hem.y);
    }
  }
  // An open jacket's hem: round the back to its front edges, and from
  // there in to the front of the top (the front is open): a fan round the
  // middle (10 triangles). (A longer jacket's hangs over the seat.)
  if (s.outer.length < 2) return;
  final hem = s.outer.first;
  if (hem.y <= s.hipsY) return;
  final on = _outlineAt(s.torso, hem.y);
  if (on == null) return;
  final w = torsoWeight(s, hem.y), texel = Tex.outer.at(0.3, 0.97);
  final o = ring(hem), t = ring(on);
  final c = Vector3(0, hem.y, on.z);
  // Shell from one front edge round the back to the other, then the top.
  final round = [o[4], o[5], o[6], o[7], o[0], o[1], o[2], o[3], t[3], t[4]];
  for (var k = 0; k < round.length; k++) {
    plate([c, round[k], round[(k + 1) % round.length]], w, texel, hem.y);
  }
}
