import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'patterns.dart';

/// How far up the leg a crew sock comes (1: the knee, 2: the ankle).
const _top = 1.45;

/// The leg of [s] at [t] along it: its ring there (the widest, where a
/// hem doubles back).
LimbRing legAt(FacetSpec s, double t) {
  LimbRing? best;
  for (var i = 0; i + 1 < s.leg.length; i++) {
    final a = s.leg[i], c = s.leg[i + 1];
    if (c.t - a.t < 1e-9 || t < a.t - 1e-9 || t > c.t + 1e-9) continue;
    final k = (t - a.t) / (c.t - a.t);
    double l(double p, double q) => p + (q - p) * k;
    final r = LimbRing(
      t,
      l(a.rx, c.rx),
      rz: l(a.rz, c.rz),
      z: l(a.z, c.z),
      x: l(a.x, c.x),
    );
    if (best == null || r.rx > best.rx) best = r;
  }
  return best ?? s.leg.last;
}

/// Whether socks show on [s]: not under trousers (legs much wider than an
/// ankle where the sock's top would be).
bool socksShow(FacetSpec s) => legAt(s, _top).rx < s.footW * 0.42;

/// `socks_crew_white`: crew socks, ribbed at the top, pulled up to the
/// calf; over whatever the legs show there, out of the shoe's collar.
void _build(FacetBuilder b, FacetSpec s, double side) {
  if (!socksShow(s)) return;
  const pad = 0.006;
  final ts = [
    _top,
    for (final r in s.leg)
      if (r.t > _top + 0.03 && r.t < 1.97) r.t,
    2.0,
  ];
  const w = Wt(FJ.lowerLegL);
  final rings = <List<int>>[];
  for (final t in ts) {
    final r = legAt(s, t);
    final y = s.kneeY - (t - 1) * (s.kneeY - s.ankleY);
    rings.add([
      for (final p in ringPoints(
        Vector3(s.legX + s.stance * (t / 2).clamp(0.0, 1.0) + r.x, y, r.z),
        Tex.legSides,
        r.rx + pad,
        r.rz + pad,
        r.rz + pad,
      ))
        b.vert(Vector3(p.x * side, p.y, p.z), side < 0 ? w.mirrored : w),
    ]);
  }
  b.tube(rings, Tex.sock, [for (final t in ts) (t - _top) / (2 - _top)]);
}

void _paint(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.sock);
  final w = p.w, h = p.h;
  p.fill(c.sock);
  // The ribbed top, its edge, and the leg's shade round the inside.
  ribKnit(p, 0, 4, c.sockShade, max: 0.7);
  p.rect(0, 0, w, 0.8, mixColor(c.sock, 0xFFFFFFFF, 0.5));
  p.rect(0, 4, w, 4.7, c.sockShade);
  paintSideShade(
    p,
    Tex.legFront,
    0,
    h,
    c.sockShade,
    inner: true,
    both: false,
    max: 0.8,
  );
  p.tint(0, h - 3, w, h, c.sockShade, (x, y) => (y - h + 3) / 3, max: 0.7);
}

const socksCrewWhite = SockPart(
  id: 'socks_crew_white',
  label: 'Crew socks',
  build: _build,
  paint: _paint,
  colorways: [
    Colorway('White', {ColorChannel.sock: 0xFFF2F2EE}),
    Colorway('Red', {ColorChannel.sock: 0xFFC62828}),
    Colorway('Black', {ColorChannel.sock: 0xFF26262C}),
  ],
);
