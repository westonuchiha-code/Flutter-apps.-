import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fun_hats.dart';
import 'hats.dart';

const _white = 0xFFFFFFFF;

/// More fun hats: things that are not hats at all (a pot, a bow, horns),
/// and creatures (a slime, a squid, a brain) whose soft parts wobble.

/// A ring of [n] points round [c], across the direction [along] (for
/// tubes that do not stand upright: handles, straws, horns, tentacles).
List<int> _loop(
  FacetBuilder b,
  Vector3 c,
  Vector3 along,
  double r, {
  int n = 4,
  double flat = 1,
}) {
  final a = along.normalized();
  var u = a.cross(Vector3(0, 0, 1));
  if (u.length < 0.2) u = a.cross(Vector3(1, 0, 0));
  u.normalize();
  final v = a.cross(u)..normalize();
  return [
    for (var k = 0; k < n; k++)
      b.vert(
        c +
            u * (math.cos(2 * math.pi * (k + 0.5) / n) * r) +
            v * (math.sin(2 * math.pi * (k + 0.5) / n) * r * flat),
        hatWt,
      ),
  ];
}

/// A tube along [path] ([r] at each point; 0 ends in a point), textured
/// from the rows [v0]..[v1] of the hat picture, [u0]..[u1] across.
void _tube(
  FacetBuilder b,
  List<Vector3> path,
  List<double> r, {
  int n = 4,
  double v0 = hatVUnder,
  double v1 = hatVUnder,
  double u0 = 0,
  double u1 = 1,
  double flat = 1,
}) {
  final rings = <List<int>>[];
  for (var i = 0; i < path.length; i++) {
    final along = i + 1 < path.length
        ? path[i + 1] - path[i]
        : path[i] - path[i - 1];
    rings.add(
      r[i] <= 0
          ? List.filled(n, b.vert(path[i], hatWt))
          : _loop(b, path[i], along, r[i], n: n, flat: flat),
    );
  }
  for (var j = 0; j + 1 < rings.length; j++) {
    final t0 = j / (rings.length - 1), t1 = (j + 1) / (rings.length - 1);
    final inside = (path[j] + path[j + 1]) / 2.0;
    for (var k = 0; k < n; k++) {
      final k1 = (k + 1) % n;
      final q = <int>{
        rings[j][k],
        rings[j][k1],
        rings[j + 1][k1],
        rings[j + 1][k],
      }.toList();
      if (q.length < 3) continue;
      final ua = u0 + (u1 - u0) * k / n, ub = u0 + (u1 - u0) * (k + 1) / n;
      final all = [
        Tex.extra.at(ua, v0 + (v1 - v0) * t0),
        Tex.extra.at(ub, v0 + (v1 - v0) * t0),
        Tex.extra.at(ub, v0 + (v1 - v0) * t1),
        Tex.extra.at(ua, v0 + (v1 - v0) * t1),
      ];
      b.polyFacing(q, all.sublist(0, q.length), inside);
    }
  }
}

// ---------------------------------------------------------------------------
// hat_cooking_pot

const _potLine = HatLine(0.78, tilt: 0.08, pad: 0.05);

/// A cooking pot worn upside down, its long handle sticking out.
void _buildPot(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _potLine.tilt;
  final lip = h.ring(0.77, 1.17, 0.06, tilt: t, square: 0);
  final rim = h.ring(0.8, 1.08, 0.06, tilt: t, square: 0);
  final wall = h.ring(1.24, 1.06, 0.06, tilt: t, square: 0);
  final base = h.ring(1.3, 0.9, 0.06, tilt: t, square: 0);
  b.tube(
    [lip, rim, wall, base],
    Tex.extra,
    [hatVBand, hatVBand - 0.05, 0.12, 0.04],
    capEnd: true,
  );
  // Inside the rim, in shadow.
  for (var k = 0; k < 8; k++) {
    final q = [lip[k], lip[(k + 1) % 8], rim[(k + 1) % 8], rim[k]];
    b.polyFacing(q, [
      for (final _ in q) Tex.extra.at(0.5, hatVUnder),
    ], h.centre + Vector3(0, hh, 0));
  }
  // The handle: out to the figure's left and a little back.
  final from = (b.pos(wall[1]) + b.pos(rim[1])) / 2.0;
  final dir = Vector3(1, 0.08, -0.35).normalized();
  _tube(
    b,
    [
      from - dir * (0.03 * hh),
      from + dir * (0.2 * hh),
      from + dir * (0.72 * hh),
    ],
    [0.045 * hh, 0.04 * hh, 0.05 * hh],
    v0: hatVBrim0 + 0.02,
    v1: hatVBrim1,
    flat: 0.55,
  );
}

void _paintPot(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final glint = mixColor(c.hat, _white, 0.6);
  p.fill(c.hat);
  // Brushed steel: fine rings round it, a long glint, a dent.
  for (var y = 3.0; y < band - 3; y += 3) {
    p.rect(0, y, w, y + 0.7, c.hatShade, opacity: 0.5);
  }
  paintSideShade(p, hatFront, 0, band, c.hatShade);
  paintWrapped(p, (o) {
    final x = o + hatFront * w;
    p.rect(x - 7, 4, x - 5, band - 4, glint);
    p.rect(x - 4.4, 5, x - 3.6, band - 6, glint, opacity: 0.5);
    p.ellipse(x + 9, 12, 3, 2.2, c.hatShade, opacity: 0.5);
    p.rect(x + 7, 10.4, x + 10, 11.2, glint);
  });
  p.rect(0, 0, w, 2.5, mixColor(c.hat, c.hatShade, 0.5));
  // The rolled lip.
  p.rect(0, band - 2.4, w, band + 1, glint);
  p.rect(0, band - 0.6, w, band + 1, c.hatShade);
  // The handle: dark, with a hole to hang it by; inside the pot.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h;
  p.rect(0, y0, w, y1 + 1, c.hatAccent);
  p.rect(0, y0, w, y0 + 2.2, c.hat);
  p.rect(0, y0 + 2.2, w, y0 + 3, c.hatShade);
  for (var x = 0.0; x < w; x += 16) {
    p.rect(x + 2, y0 + 3.4, x + 4, y1 - 1, mixColor(c.hatAccent, _white, 0.3));
    p.rect(x + 9, y1 - 3.2, x + 12, y1 - 1.6, c.line);
  }
  p.rect(0, h * 0.89, w, h, mixColor(c.hatShade, c.line, 0.55));
}

const hatCookingPot = AccessoryPart(
  id: 'hat_cooking_pot',
  slot: PartSlot.head,
  label: 'Cooking pot',
  build: _buildPot,
  paint: _paintPot,
  hatLine: _potLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Steel', {
      ColorChannel.hat: 0xFFB4B8C2,
      ColorChannel.hatAccent: 0xFF25252C,
    }),
    Colorway('Copper', {
      ColorChannel.hat: 0xFFC8794A,
      ColorChannel.hatAccent: 0xFF5B3A29,
    }),
    Colorway('Red enamel', {
      ColorChannel.hat: 0xFFC42B2B,
      ColorChannel.hatAccent: 0xFF25252C,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_rice_cone

const _coneHatLine = HatLine(0.88, tilt: 0.05, pad: 0.0);

/// A conical straw hat: a wide, shallow woven cone held on by a strap
/// under the chin.
void _buildStrawCone(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _coneHatLine.tilt;
  final rim = h.ring(0.86, 2.0, 0, tilt: t, square: 0);
  final mid = h.ring(1.06, 1.0, 0, tilt: t, square: 0);
  final tip = b.vert(Vector3(0, s.chinY + 1.26 * hh, 0), hatWt);
  b.tube([rim, mid], Tex.extra, [hatVBand, 0.3]);
  final up = h.centre + Vector3(0, 0.3 * hh, 0);
  for (var k = 0; k < 8; k++) {
    final k1 = (k + 1) % 8;
    b.polyFacing(
      [mid[k], mid[k1], tip],
      [
        Tex.extra.at(k / 8, 0.3),
        Tex.extra.at((k + 1) / 8, 0.3),
        Tex.extra.at((k + 0.5) / 8, 0.02),
      ],
      h.centre,
    );
    // The under side, seen from below the rim.
    final in0 = b.pos(mid[k]), in1 = b.pos(mid[k1]);
    final q = [
      rim[k],
      rim[k1],
      b.vert(Vector3(in1.x * 0.9, in1.y - 0.1 * hh, in1.z * 0.9), hatWt),
      b.vert(Vector3(in0.x * 0.9, in0.y - 0.1 * hh, in0.z * 0.9), hatWt),
    ];
    b.polyFacing(q, [
      Tex.extra.at(k / 8, hatVBrim0),
      Tex.extra.at((k + 1) / 8, hatVBrim0),
      Tex.extra.at((k + 1) / 8, hatVBrim1),
      Tex.extra.at(k / 8, hatVBrim1),
    ], up);
  }
  // The strap: from inside the hat by each ear, down under the chin.
  final (w, f, _) = headOutline(s, 0.3);
  final chin = Vector3(0, s.chinY - 0.01 * hh, f * 0.55);
  for (final side in [1.0, -1.0]) {
    final top = Vector3(side * (w + 0.03 * hh), s.chinY + 0.92 * hh, 0.02 * hh);
    final jaw = Vector3(side * (w + 0.02 * hh), s.chinY + 0.3 * hh, 0.06 * hh);
    final wide = Vector3(0, 0, 0.035 * hh);
    final pts = [top, jaw, chin + Vector3(side * 0.03 * hh, 0, 0)];
    for (var i = 0; i + 1 < pts.length; i++) {
      bothSides(
        b,
        [
          b.vert(pts[i] - wide, hatWt),
          b.vert(pts[i] + wide, hatWt),
          b.vert(pts[i + 1] + wide, hatWt),
          b.vert(pts[i + 1] - wide, hatWt),
        ],
        [for (var q = 0; q < 4; q++) Tex.extra.at(0.5, hatVUnder)],
      );
    }
  }
}

void _paintStrawCone(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final light = mixColor(c.hat, _white, 0.4);
  p.fill(c.hat);
  // Woven straw: rings round the cone, ribs running down it.
  for (var y = 1.5; y < band; y += 2.5) {
    p.rect(0, y, w, y + 0.8, c.hatShade, opacity: 0.6);
  }
  for (var x = 0.5; x < w; x += 4) {
    p.rect(x, 0, x + 0.8, band, c.hatShade, opacity: 0.5);
    p.rect(x + 1.2, 2, x + 2, band, light, opacity: 0.5);
  }
  paintSideShade(p, hatFront, 0, band, c.hatShade);
  p.rect(0, 0, w, 2, c.hatShade);
  // The bound rim.
  p.rect(0, band - 1.6, w, band + 1, mixColor(c.hatShade, c.line, 0.3));
  // The under side: darker weave.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h;
  p.rect(0, y0, w, y1 + 1, mixColor(c.hat, c.hatShade, 0.7));
  for (var x = 0.5; x < w; x += 4) {
    p.rect(x, y0, x + 0.8, y1 + 1, c.hatShade);
  }
  // The strap.
  p.rect(0, h * 0.89, w, h, c.hatAccent);
}

const hatRiceCone = AccessoryPart(
  id: 'hat_rice_cone',
  slot: PartSlot.head,
  label: 'Conical straw hat',
  build: _buildStrawCone,
  paint: _paintStrawCone,
  hatLine: _coneHatLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Straw, red strap', {
      ColorChannel.hat: 0xFFD8B870,
      ColorChannel.hatAccent: 0xFFB0222E,
    }),
    Colorway('Pale straw, indigo strap', {
      ColorChannel.hat: 0xFFE8DCA8,
      ColorChannel.hatAccent: 0xFF2B3A67,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_bow_big

/// A big bow on top of the head: two fat loops, a knot, two tails.
void _buildBow(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  final c = Vector3(0, s.chinY + 1.2 * hh, -0.06 * hh);
  // Each loop: a puffed pillow, pinched at the knot.
  for (final side in [1.0, -1.0]) {
    Vector3 at(double x, double y, double z) =>
        c + Vector3(side * x * hh, y * hh + x * 0.12 * hh, z * hh);
    final inT = at(0.05, 0.07, 0), inB = at(0.05, -0.07, 0);
    final outT = at(0.5, 0.26, -0.02), outB = at(0.52, -0.2, -0.02);
    final front = at(0.3, 0.02, 0.11), back = at(0.3, 0.02, -0.11);
    final v = [
      for (final p in [inT, inB, outT, outB, front, back]) b.vert(p, hatWt),
    ];
    final mid = at(0.3, 0.02, 0);
    (double, double) tx(double x, double y) =>
        Tex.extra.at(0.05 + 0.4 * x, 0.06 + 0.5 * y);
    for (final (q, t) in [
      ([v[0], v[2], v[4]], [tx(0, 0.4), tx(1, 0), tx(0.55, 0.5)]),
      ([v[2], v[3], v[4]], [tx(1, 0), tx(1, 1), tx(0.55, 0.5)]),
      ([v[3], v[1], v[4]], [tx(1, 1), tx(0, 0.6), tx(0.55, 0.5)]),
      ([v[1], v[0], v[4]], [tx(0, 0.6), tx(0, 0.4), tx(0.55, 0.5)]),
      ([v[0], v[2], v[5]], [tx(0, 0.4), tx(1, 0), tx(0.55, 0.5)]),
      ([v[2], v[3], v[5]], [tx(1, 0), tx(1, 1), tx(0.55, 0.5)]),
      ([v[3], v[1], v[5]], [tx(1, 1), tx(0, 0.6), tx(0.55, 0.5)]),
      ([v[1], v[0], v[5]], [tx(0, 0.6), tx(0, 0.4), tx(0.55, 0.5)]),
    ]) {
      b.polyFacing(q, t, mid);
    }
    // A tail, hanging behind the loop.
    final t0 = at(0.04, -0.04, -0.03), t1 = at(0.3, -0.5, -0.1);
    final wide = Vector3(side * 0.1 * hh, 0.03 * hh, 0);
    bothSides(
      b,
      [
        b.vert(t0, hatWt),
        b.vert(t0 + wide * 0.5, hatWt),
        b.vert(t1 + wide, hatWt),
        b.vert(t1 - wide * 0.4 + Vector3(0, 0.08 * hh, 0), hatWt),
      ],
      [
        Tex.extra.at(0.6, hatVBrim0 + 0.02),
        Tex.extra.at(0.7, hatVBrim0 + 0.02),
        Tex.extra.at(0.8, hatVBrim1),
        Tex.extra.at(0.55, hatVBrim1),
      ],
    );
  }
  // The knot.
  final r = 0.085 * hh;
  final eq = [
    for (final (x, y) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)])
      b.vert(c + Vector3(x * r, y * r * 1.1, 0), hatWt),
  ];
  for (final z in [1.0, -1.0]) {
    final tip = b.vert(c + Vector3(0, 0, z * r), hatWt);
    for (var k = 0; k < 4; k++) {
      b.polyFacing(
        [eq[k], eq[(k + 1) % 4], tip],
        [
          Tex.extra.at(0.86, 0.1),
          Tex.extra.at(0.96, 0.1),
          Tex.extra.at(0.91, 0.4),
        ],
        c,
      );
    }
  }
}

void _paintBow(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final light = mixColor(c.hat, _white, 0.45);
  p.fill(c.hat);
  // A loop: satin, lit across its top, folds gathering into the knot;
  // dots (the second colour).
  p.rect(0, 0, w * 0.5, 4, light);
  p.tint(
    0,
    h * 0.35,
    w * 0.5,
    h * 0.62,
    c.hatShade,
    (x, y) => (y - h * 0.35) / (h * 0.27),
    max: 0.8,
  );
  for (final y in [8.0, 13.0, 18.0]) {
    p.line(1, y + 2, w * 0.3, y, c.hatShade);
  }
  for (var y = 5.0; y < h * 0.56; y += 6) {
    for (var x = 9.0 + (y % 12 == 5 ? 0 : 3); x < w * 0.46; x += 6) {
      p.ellipse(x, y, 1.2, 1.2, c.hatAccent);
    }
  }
  // The knot: a tight wrap, darker.
  p.rect(w * 0.82, 0, w, h * 0.6, mixColor(c.hat, c.hatShade, 0.6));
  p.rect(w * 0.84, 4, w * 0.98, 5, light);
  // The tails: a notched end, the same dots.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h;
  p.rect(0, y0, w, h, c.hat);
  p.rect(w * 0.5, y1 - 1.4, w * 0.86, y1 + 1, c.hatShade);
  for (var x = w * 0.56; x < w * 0.82; x += 5) {
    p.ellipse(x, y0 + 4, 1.1, 1.1, c.hatAccent);
  }
}

const hatBowBig = AccessoryPart(
  id: 'hat_bow_big',
  slot: PartSlot.head,
  label: 'Big bow',
  build: _buildBow,
  paint: _paintBow,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Red, white dots', {
      ColorChannel.hat: 0xFFD02A2A,
      ColorChannel.hatAccent: 0xFFF4F2EA,
    }),
    Colorway('Teal, cream dots', {
      ColorChannel.hat: 0xFF4FB8A8,
      ColorChannel.hatAccent: 0xFFF1E6CF,
    }),
    Colorway('Black, pink dots', {
      ColorChannel.hat: 0xFF25252C,
      ColorChannel.hatAccent: 0xFFF27AA8,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_horns, hat_horns_ram

/// A point on or off the head: [x], [y], [z] in head heights from the
/// chin's centre.
Vector3 _at(FacetSpec s, double x, double y, double z) =>
    Vector3(x * s.head.height, s.chinY + y * s.head.height, z * s.head.height);

void _paintHorns(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  // A horn runs down the picture: root at the top, tip at the bottom,
  // ridged all the way, paler toward the point.
  p.fill(c.hat);
  p.tint(0, 0, w, h, c.hatAccent, (x, y) => (y / h - 0.45) / 0.5, max: 0.9);
  for (var y = 2.0; y < h; y += 3.2) {
    p.rect(0, y, w, y + 0.9, c.hatShade, opacity: 0.6);
    p.rect(0, y + 0.9, w, y + 1.6, mixColor(c.hat, _white, 0.3), opacity: 0.5);
  }
  p.tint(0, 0, w, h, c.hatShade, (x, y) {
    final d = ((x / w) * 4) % 1;
    return (d - 0.5).abs() * 2 - 0.3;
  }, max: 0.5);
  p.rect(0, 0, w, 2.4, c.hatShade);
}

/// Devil's horns: a short pair curving up and in.
void _buildDevilHorns(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  for (final side in [1.0, -1.0]) {
    _tube(
      b,
      [
        _at(s, side * 0.26, 0.9, 0.12),
        _at(s, side * 0.34, 1.08, 0.13),
        _at(s, side * 0.33, 1.24, 0.1),
        _at(s, side * 0.24, 1.36, 0.06),
      ],
      [0.085 * hh, 0.07 * hh, 0.04 * hh, 0],
      v0: 0.02,
      v1: 0.98,
    );
  }
}

/// A ram's horns: thick, ridged, curling back, down and round by the
/// ears.
void _buildRamHorns(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  for (final side in [1.0, -1.0]) {
    _tube(
      b,
      [
        _at(s, side * 0.24, 0.9, 0.06),
        _at(s, side * 0.4, 1.06, -0.08),
        _at(s, side * 0.56, 0.98, -0.3),
        _at(s, side * 0.64, 0.72, -0.34),
        _at(s, side * 0.66, 0.5, -0.16),
        _at(s, side * 0.7, 0.46, 0.08),
        _at(s, side * 0.78, 0.58, 0.2),
      ],
      [0.11 * hh, 0.11 * hh, 0.1 * hh, 0.085 * hh, 0.065 * hh, 0.04 * hh, 0],
      v0: 0.02,
      v1: 0.98,
    );
  }
}

const hatHorns = AccessoryPart(
  id: 'hat_horns',
  slot: PartSlot.head,
  label: "Devil's horns",
  build: _buildDevilHorns,
  paint: _paintHorns,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Red', {
      ColorChannel.hat: 0xFFC42B2B,
      ColorChannel.hatAccent: 0xFF5A1020,
    }),
    Colorway('Black', {
      ColorChannel.hat: 0xFF2A2A32,
      ColorChannel.hatAccent: 0xFF8D93A0,
    }),
  ],
);

const hatHornsRam = AccessoryPart(
  id: 'hat_horns_ram',
  slot: PartSlot.head,
  label: "Ram's horns",
  build: _buildRamHorns,
  paint: _paintHorns,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Bone', {
      ColorChannel.hat: 0xFFC8B896,
      ColorChannel.hatAccent: 0xFFF1E6CF,
    }),
    Colorway('Dark horn', {
      ColorChannel.hat: 0xFF5B4636,
      ColorChannel.hatAccent: 0xFFBFA27A,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_drinking

const _drinkLine = HatLine(0.8, tilt: 0.1, pad: 0.05);

/// A drinking hat: a hard hat with a can of soda held on each side and
/// a straw from each down to the mouth.
void _buildDrinking(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _drinkLine.tilt;
  final edge = h.ring(0.8, 1.04, 0.05, tilt: t);
  final mid = h.ring(1.0, 0.94, 0.05, tilt: t);
  final top = h.ring(1.11, 0.55, 0.05, tilt: t);
  b.tube([edge, mid, top], Tex.extra, [0.5, 0.2, 0.03], capEnd: true);
  // A short peak in front.
  final a = b.pos(edge[3]), c = b.pos(edge[4]);
  final out = Vector3(0, -0.03 * hh, 0.2 * hh);
  bothSides(
    b,
    [
        edge[3],
        edge[4],
        b.vert(c * 0.9 + out, hatWt),
        b.vert(a * 0.9 + out, hatWt),
      ]
      ..[2] = b.vert(Vector3(c.x * 0.8, c.y, c.z) + out, hatWt)
      ..[3] = b.vert(Vector3(a.x * 0.8, a.y, a.z) + out, hatWt),
    [
      Tex.extra.at(0.3, 0.52),
      Tex.extra.at(0.55, 0.52),
      Tex.extra.at(0.55, hatVBand),
      Tex.extra.at(0.3, hatVBand),
    ],
  );
  final (w, f, _) = headOutline(s, 0.6);
  final mouth = s.chinY + s.head.mouthY * hh;
  for (final side in [1.0, -1.0]) {
    // The can, in its holder on the side of the hat.
    final x = side * (w + 0.19 * hh);
    final foot = Vector3(x, s.chinY + 0.84 * hh, -0.02 * hh);
    final head = foot + Vector3(0, 0.34 * hh, 0);
    final lo = _loop(b, foot, Vector3(0, 1, 0), 0.11 * hh, n: 6);
    final hi = _loop(b, head, Vector3(0, 1, 0), 0.11 * hh, n: 6);
    b.tube(
      [lo, hi],
      Tex.extra,
      [hatVBrim1, hatVBrim0],
      capStart: true,
      capEnd: true,
    );
    // The straw: up out of the can, over, down beside the cheek and in
    // to the corner of the mouth.
    final (jw, jf, _) = headOutline(s, 0.2);
    _tube(
      b,
      [
        head,
        head + Vector3(side * 0.04 * hh, 0.13 * hh, 0.06 * hh),
        Vector3(side * (w + 0.13 * hh), s.chinY + 0.7 * hh, f * 0.55),
        // (Up from beside the chin, not across the cheek.)
        Vector3(side * (jw * 0.72), mouth - 0.07 * hh, jf + 0.03 * hh),
        Vector3(side * 0.07 * hh, mouth, f + 0.03 * hh),
      ],
      [0.02 * hh, 0.02 * hh, 0.02 * hh, 0.02 * hh, 0.018 * hh],
      n: 3,
      v0: 0.9,
      v1: 0.99,
    );
  }
}

void _paintDrinking(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final fx = hatFront * w;
  // The hard hat: glossy plastic, a ridge over the top, a peak.
  p.rect(0, 0, w, hatVBand * h + 1, c.hat);
  paintSideShade(p, hatFront, 0, hatVBand * h, c.hatShade);
  paintWrapped(p, (o) {
    p.rect(
      o + fx - 1.4,
      0,
      o + fx + 1.4,
      h * 0.5,
      mixColor(c.hat, _white, 0.25),
    );
    p.rect(o + fx - 7, 4, o + fx - 5.4, h * 0.36, mixColor(c.hat, _white, 0.6));
  });
  p.rect(0, h * 0.46, w, h * 0.5, c.hatShade);
  p.rect(0, h * 0.5, w, hatVBand * h + 1, mixColor(c.hat, c.hatShade, 0.4));
  // A can (our own soda): bands, a star, a silver top and foot.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h;
  p.rect(0, y0, w, y1 + 1, c.hatAccent);
  p.rect(0, y0, w, y0 + 1.4, 0xFFC8CCD6);
  p.rect(0, y1 - 0.6, w, y1 + 1, 0xFF9AA0AC);
  p.rect(0, y0 + 2.6, w, y0 + 3.6, c.hatTrim);
  p.rect(0, y1 - 2.8, w, y1 - 1.8, c.hatTrim);
  for (var x = 5.0; x < w; x += 21) {
    p.poly([
      (x, y0 + 3.8),
      (x + 1, y0 + 5),
      (x + 2.4, y0 + 5.2),
      (x + 1, y0 + 5.8),
      (x, y0 + 7),
      (x - 1, y0 + 5.8),
      (x - 2.4, y0 + 5.2),
      (x - 1, y0 + 5),
    ], c.hatTrim);
  }
  p.tint(0, y0, w, y1, c.line, (x, y) {
    final d = (x / w * 3) % 1;
    return (d - 0.5).abs() * 2 - 0.55;
  }, max: 0.3);
  // The straws: striped.
  p.rect(0, h * 0.88, w, h, c.hatTrim);
  for (var y = h * 0.88; y < h; y += 1.6) {
    p.rect(0, y, w, y + 0.8, c.hatAccent);
  }
}

const hatDrinking = AccessoryPart(
  id: 'hat_drinking',
  slot: PartSlot.head,
  label: 'Drinking hat',
  build: _buildDrinking,
  paint: _paintDrinking,
  hatLine: _drinkLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent, ColorChannel.hatTrim],
  colorways: [
    Colorway('Yellow hat, red cans', {
      ColorChannel.hat: 0xFFF2C230,
      ColorChannel.hatAccent: 0xFFD02A2A,
      ColorChannel.hatTrim: 0xFFF4F2EA,
    }),
    Colorway('White hat, blue cans', {
      ColorChannel.hat: 0xFFF1EFE6,
      ColorChannel.hatAccent: 0xFF2F5FC4,
      ColorChannel.hatTrim: 0xFFF2C230,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_slime

const _slimeLine = HatLine(0.74, tilt: 0.12, pad: 0.05);

/// Where the slime's drips hang from (head heights; then how long).
const _drips = [
  (0.33, 0.7, 0.3, 0.22),
  (-0.5, 0.62, 0.0, 0.3),
  (0.3, 0.56, -0.42, 0.26),
];

/// A slime monster sitting on the head: a goopy blob with two eyes on
/// top and drips that jiggle.
void _buildSlime(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _slimeLine.tilt;
  final edge = h.ring(0.74, 1.04, 0.06, tilt: t);
  // (It runs down unevenly.)
  for (final (k, drop) in [
    (0, 0.1),
    (2, 0.16),
    (3, -0.04),
    (5, 0.12),
    (6, -0.03),
  ]) {
    b.pos(edge[k]).y -= drop * hh;
  }
  final belly = h.ring(0.92, 1.1, 0.06, tilt: t);
  final crown = h.ring(1.14, 0.8, 0.06, tilt: t);
  b.tube([edge, belly, crown], Tex.extra, [hatVBand, 0.34, 0.1]);
  final top = b.vert(
    ringMid(b, crown) + Vector3(0.03 * hh, 0.12 * hh, 0),
    hatWt,
  );
  for (var k = 0; k < 8; k++) {
    b.polyFacing(
      [crown[k], crown[(k + 1) % 8], top],
      [
        Tex.extra.at(k / 8, 0.1),
        Tex.extra.at((k + 1) / 8, 0.1),
        Tex.extra.at((k + 0.5) / 8, 0.01),
      ],
      h.centre,
    );
  }
  // Two eyes on short stalks, looking forward.
  for (final (x, tall) in [(0.17, 0.3), (-0.2, 0.22)]) {
    final foot = _at(s, x, 1.14, 0.2);
    final eye = foot + Vector3(x.sign * 0.03 * hh, tall * hh, 0.05 * hh);
    _tube(b, [foot, eye], [0.045 * hh, 0.04 * hh], n: 3, v0: 0.3, v1: 0.2);
    final r = 0.11 * hh;
    final rim = [
      for (var k = 0; k < 6; k++)
        b.vert(
          eye +
              Vector3(
                math.sin(2 * math.pi * k / 6) * r,
                math.cos(2 * math.pi * k / 6) * r,
                0,
              ),
          hatWt,
        ),
    ];
    final front = b.vert(eye + Vector3(0, 0, r * 0.7), hatWt);
    final back = b.vert(eye - Vector3(0, 0, r * 0.7), hatWt);
    for (var k = 0; k < 6; k++) {
      final k1 = (k + 1) % 6;
      (double, double) tx(int i) => Tex.extra.at(
        0.13 + math.sin(2 * math.pi * i / 6) * 0.1,
        (hatVBrim0 + hatVBrim1) / 2 -
            math.cos(2 * math.pi * i / 6) * (hatVBrim1 - hatVBrim0) / 2,
      );
      b.polyFacing(
        [rim[k], rim[k1], front],
        [tx(k), tx(k1), Tex.extra.at(0.13, (hatVBrim0 + hatVBrim1) / 2)],
        eye,
      );
      b.polyFacing(
        [rim[k], rim[k1], back],
        [for (var q = 0; q < 3; q++) Tex.extra.at(0.6, 0.3)],
        eye,
      );
    }
  }
}

List<FacetMover> _slimeMovers(FacetSpec s) {
  final hh = s.head.height;
  return [
    for (final (i, (x, y, z, len)) in _drips.indexed)
      () {
        final pivot = _at(s, x, y, z);
        return FacetMover(
          name: 'slimeDrip$i',
          pivot: pivot,
          axis: Vector3(0, -1, 0),
          kind: MoverKind.spring,
          rate: 2.6 - i * 0.3,
          length: len * hh,
          phase: i * 0.3,
          build: (b) {
            // A string of goo with a fat drop on its end.
            final end = pivot + Vector3(0, -len * hh, 0);
            _tube(
              b,
              [
                pivot + Vector3(0, 0.05 * hh, 0),
                pivot + Vector3(0, -len * 0.55 * hh, 0),
                end,
                end + Vector3(0, -0.07 * hh, 0),
              ],
              [0.05 * hh, 0.022 * hh, 0.055 * hh, 0],
              n: 4,
              v0: 0.4,
              v1: 0.6,
            );
          },
        );
      }(),
  ];
}

void _paintSlime(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final wet = mixColor(c.hat, _white, 0.6);
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, band + 1, c.hatShade);
  // Wet shine in blobs; bubbles inside; runs down toward the edge.
  paintWrapped(p, (o) {
    final fx = o + hatFront * w;
    p.ellipse(fx - 6, 8, 3.2, 2, wet);
    p.ellipse(fx - 2, 5.4, 1.2, 0.9, wet);
    p.ellipse(fx + 18, 9, 2.6, 1.6, wet, opacity: 0.5);
    for (final (x, y, r) in [
      (8.0, 14.0, 1.6),
      (-12.0, 12.0, 1.2),
      (22.0, 16.0, 1.4),
      (-22.0, 17.0, 1.0),
    ]) {
      p.ellipse(fx + x, y, r, r, c.hatShade);
      p.rect(fx + x - 0.6, y - 0.8, fx + x, y - 0.2, wet);
    }
    for (final (x, len) in [
      (-9.0, 6.0),
      (3.0, 8.0),
      (14.0, 5.0),
      (27.0, 7.0),
      (-25.0, 6.0),
    ]) {
      p.rect(
        fx + x,
        band - len,
        fx + x + 1.6,
        band,
        mixColor(c.hat, c.hatShade, 0.5),
      );
      p.rect(fx + x, band - len, fx + x + 0.7, band - 1, wet, opacity: 0.5);
    }
  });
  p.rect(0, band - 1.2, w, band + 1, c.hatShade);
  // An eye: white, a big pupil looking a little off, a glint.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h;
  p.rect(0, y0, w, h, c.hat);
  final cx = w * 0.13, cy = (y0 + y1) / 2, r = (y1 - y0) / 2;
  p.ellipse(cx, cy, r * 1.5, r, _white);
  p.ellipse(cx + 1, cy + 0.6, r * 0.75, r * 0.55, c.hatAccent);
  p.rect(cx - 0.4, cy - 1.2, cx + 0.8, cy - 0.3, _white);
}

final hatSlime = AccessoryPart(
  id: 'hat_slime',
  slot: PartSlot.head,
  label: 'Slime monster',
  build: _buildSlime,
  paint: _paintSlime,
  movers: _slimeMovers,
  hatLine: _slimeLine,
  channels: const [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: const [
    Colorway('Green', {
      ColorChannel.hat: 0xFF6FD84A,
      ColorChannel.hatAccent: 0xFF1A1A28,
    }),
    Colorway('Purple', {
      ColorChannel.hat: 0xFF9A5AE0,
      ColorChannel.hatAccent: 0xFF1A1A28,
    }),
    Colorway('Pink', {
      ColorChannel.hat: 0xFFF27AA8,
      ColorChannel.hatAccent: 0xFF2A1E45,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_squid

const _squidLine = HatLine(0.8, tilt: 0.08, pad: 0.05);

/// Where the squid's arms hang from, round the edge of its head (head
/// heights), and how long each is.
const _arms = [
  (0.36, 0.78, 0.3, 0.42),
  (-0.36, 0.78, 0.3, 0.38),
  (0.52, 0.74, -0.02, 0.5),
  (-0.52, 0.74, -0.02, 0.46),
  (0.3, 0.7, -0.44, 0.44),
  (-0.3, 0.7, -0.44, 0.5),
];

/// A squid draped over the head: its mantle standing up behind, two
/// fins, big side eyes, and arms hanging round the face that sway.
void _buildSquid(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _squidLine.tilt;
  final edge = h.ring(0.8, 1.05, 0.05, tilt: t);
  final head = h.ring(1.02, 0.96, 0.05, tilt: t);
  final neck = h.ring(1.2, 0.66, 0.05, tilt: t, square: 0);
  final body = h.ring(1.5, 0.6, 0.05, tilt: t, square: 0);
  final tail = h.ring(1.78, 0.3, 0.05, tilt: t, square: 0);
  // (The mantle leans back.)
  for (final (ring, back) in [(neck, 0.05), (body, 0.16), (tail, 0.3)]) {
    for (final i in ring) {
      b.pos(i).z -= back * hh;
    }
  }
  b.tube(
    [edge, head, neck, body, tail],
    Tex.extra,
    [hatVBand, 0.46, 0.34, 0.16, 0.05],
  );
  final tip = b.vert(
    ringMid(b, tail) + Vector3(0, 0.16 * hh, -0.06 * hh),
    hatWt,
  );
  for (var k = 0; k < 8; k++) {
    b.polyFacing(
      [tail[k], tail[(k + 1) % 8], tip],
      [
        Tex.extra.at(k / 8, 0.05),
        Tex.extra.at((k + 1) / 8, 0.05),
        Tex.extra.at((k + 0.5) / 8, 0.0),
      ],
      ringMid(b, tail),
    );
  }
  // The fins, either side of the mantle's end.
  for (final (k, side) in [(1, 1.0), (6, -1.0)]) {
    final a = b.pos(body[k]), c = b.pos(tail[k]);
    bothSides(
      b,
      [
        body[k],
        tail[k],
        b.vert(
          (a + c) / 2.0 + Vector3(side * 0.34 * hh, 0.06 * hh, -0.04 * hh),
          hatWt,
        ),
      ],
      [
        Tex.extra.at(0.86, hatVBrim0 + 0.02),
        Tex.extra.at(0.86, hatVBrim1),
        Tex.extra.at(0.99, (hatVBrim0 + hatVBrim1) / 2),
      ],
    );
  }
  // The eyes: big discs on the sides of its head.
  for (final side in [1.0, -1.0]) {
    final c =
        (b.pos(edge[side > 0 ? 2 : 5]) + b.pos(head[side > 0 ? 2 : 5])) / 2.0 +
        Vector3(side * 0.035 * hh, 0, 0.05 * hh);
    final out = Vector3(side * 0.9, 0.1, 0.42).normalized();
    final rim = _loop(b, c, out, 0.12 * hh, n: 6);
    b.polyFacing(rim, [
      for (var k = 0; k < 6; k++)
        Tex.extra.at(
          0.13 + math.cos(2 * math.pi * (k + 0.5) / 6) * 0.1,
          (hatVBrim0 + hatVBrim1) / 2 +
              math.sin(2 * math.pi * (k + 0.5) / 6) *
                  (hatVBrim1 - hatVBrim0) /
                  2,
        ),
    ], c - out);
  }
}

List<FacetMover> _squidMovers(FacetSpec s) {
  final hh = s.head.height;
  return [
    for (final (i, (x, y, z, len)) in _arms.indexed)
      () {
        final pivot = _at(s, x, y, z);
        // (Each hangs a little outward.)
        final dir = Vector3(x * 0.25, -1, z * 0.2).normalized();
        return FacetMover(
          name: 'squidArm$i',
          pivot: pivot,
          axis: dir,
          kind: MoverKind.spring,
          rate: 1.5 + (i % 3) * 0.25,
          length: len * hh,
          phase: i * 0.21,
          build: (b) => _tube(
            b,
            [
              pivot - dir * (0.06 * hh),
              pivot + dir * (len * 0.5 * hh),
              pivot +
                  dir * (len * hh) +
                  Vector3(x.sign * 0.05 * hh, 0, 0.03 * hh),
            ],
            [0.065 * hh, 0.045 * hh, 0],
            n: 3,
            v0: 0.89,
            v1: 0.99,
          ),
        );
      }(),
  ];
}

void _paintSquid(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final light = mixColor(c.hat, _white, 0.45);
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, band + 1, c.hatShade);
  // Speckled skin, paler underneath; a shine up the mantle.
  p.shape(
    0,
    0,
    w,
    band,
    (x, y) => (x.floor() * 5 + y.floor() * 3) % 9 == 0,
    c.hatAccent,
  );
  p.shape(
    0,
    0,
    w,
    band,
    (x, y) => (x.floor() * 3 + y.floor() * 7) % 13 == 0,
    light,
  );
  paintWrapped(p, (o) {
    final fx = o + hatFront * w;
    p.rect(fx - 5, 3, fx - 3.6, band * 0.6, light);
  });
  p.rect(0, band - 3, w, band + 1, c.hatTrim);
  p.rect(0, band - 3, w, band - 2.4, c.hatShade);
  // An eye: gold, a wide dark pupil.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h;
  p.rect(0, y0, w, y1 + 1, c.hat);
  final cx = w * 0.13, cy = (y0 + y1) / 2, r = (y1 - y0) / 2;
  p.ellipse(cx, cy, r * 1.5, r, 0xFFF2D878);
  p.ellipse(cx, cy, r * 1.0, r * 0.5, 0xFF1A1A28);
  p.rect(cx - 2, cy - 1.6, cx - 0.8, cy - 0.8, _white);
  // The fins: the skin, thin at the edge.
  p.rect(w * 0.84, y0, w, y1 + 1, mixColor(c.hat, _white, 0.2));
  p.rect(w * 0.96, y0, w, y1 + 1, light);
  // The arms: pale underneath, with suckers.
  p.rect(0, h * 0.88, w, h, c.hat);
  for (var x = 0.0; x < w; x += 64 / 3) {
    p.rect(x, h * 0.88, x + 9, h, c.hatTrim);
    for (var y = h * 0.89; y < h; y += 1.6) {
      p.rect(x + 3.5, y, x + 5.5, y + 0.8, c.hatAccent);
    }
  }
}

final hatSquid = AccessoryPart(
  id: 'hat_squid',
  slot: PartSlot.head,
  label: 'Squid',
  build: _buildSquid,
  paint: _paintSquid,
  movers: _squidMovers,
  hatLine: _squidLine,
  triangles: 190,
  channels: const [
    ColorChannel.hat,
    ColorChannel.hatAccent,
    ColorChannel.hatTrim,
  ],
  colorways: const [
    Colorway('Coral', {
      ColorChannel.hat: 0xFFF07A5A,
      ColorChannel.hatAccent: 0xFFB8402E,
      ColorChannel.hatTrim: 0xFFF6D8C4,
    }),
    Colorway('Deep sea', {
      ColorChannel.hat: 0xFF5A4AB0,
      ColorChannel.hatAccent: 0xFF2A1E6A,
      ColorChannel.hatTrim: 0xFFC8C0F0,
    }),
    Colorway('Lime', {
      ColorChannel.hat: 0xFF8EDB4A,
      ColorChannel.hatAccent: 0xFF3F8F2A,
      ColorChannel.hatTrim: 0xFFE8F4C0,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_brain

const _brainLine = HatLine(0.88, tilt: 0.04, pad: 0.0);

/// A cartoon brain where the top of the head should be (comic, not
/// gory): a rim like the edge of a lifted lid, and a wobbling pink brain
/// sitting in it.
void _buildBrain(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final t = _brainLine.tilt;
  final foot = h.ring(0.86, 0.98, 0.02, tilt: t);
  final rim = h.ring(0.93, 1.0, 0.02, tilt: t);
  final lip = h.ring(0.93, 0.88, 0.0, tilt: t);
  b.tube([foot, rim, lip], Tex.extra, [0.99, 0.9, 0.88]);
}

List<FacetMover> _brainMovers(FacetSpec s) {
  final hh = s.head.height;
  final pivot = _at(s, 0, 0.92, -0.03);
  return [
    FacetMover(
      name: 'brain',
      pivot: pivot,
      kind: MoverKind.spring,
      rate: 3.1,
      length: 0.3 * hh,
      build: (b) {
        final h = HatBuilder(b, s);
        final t = _brainLine.tilt;
        final base = h.ring(0.92, 0.86, 0, tilt: t);
        final swell = h.ring(1.1, 0.98, 0, tilt: t);
        final dome = h.ring(1.27, 0.72, 0, tilt: t);
        // (Two halves: a groove down the middle, front to back.)
        for (final ring in [swell, dome]) {
          for (final k in [3, 4, 7, 0]) {
            b.pos(ring[k]).y -= 0.02 * hh;
          }
        }
        b.tube([base, swell, dome], Tex.extra, [hatVBand, 0.34, 0.12]);
        final mid = ringMid(b, dome);
        final left = b.vert(mid + Vector3(0.12 * hh, 0.09 * hh, 0), hatWt);
        final right = b.vert(mid + Vector3(-0.12 * hh, 0.09 * hh, 0), hatWt);
        for (var k = 0; k < 8; k++) {
          final k1 = (k + 1) % 8;
          // Each side closes to its own top; the groove between them.
          final top = k < 3 || k == 7 ? left : right;
          b.polyFacing(
            [dome[k], dome[k1], k == 3 ? left : (k == 7 ? right : top)],
            [
              Tex.extra.at(k / 8, 0.12),
              Tex.extra.at((k + 1) / 8, 0.12),
              Tex.extra.at((k + 0.5) / 8, 0.01),
            ],
            pivot,
          );
        }
        for (final (a, c) in [(dome[4], dome[0])]) {
          b.polyFacing(
            [a, left, right],
            [for (var q = 0; q < 3; q++) Tex.extra.at(0.5, 0.01)],
            pivot,
          );
          b.polyFacing(
            [c, left, right],
            [for (var q = 0; q < 3; q++) Tex.extra.at(0.5, 0.01)],
            pivot,
          );
        }
      },
    ),
  ];
}

void _paintBrain(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final light = mixColor(c.hat, _white, 0.5);
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, band + 1, c.hatShade);
  p.rect(0, 0, w, 1.6, c.hatShade);
  // Fat squiggly folds, each lit along its top; the groove between the
  // halves, front and back.
  paintWrapped(p, (o) {
    for (var row = 0; row < 4; row++) {
      final y = 4.0 + row * 5.4;
      for (var x = -2.0 + (row.isEven ? 0 : 4); x < w; x += 8) {
        final pts = [
          (o + x, y + 1.5),
          (o + x + 2, y - 0.5),
          (o + x + 4, y + 1.8),
          (o + x + 6, y),
        ];
        p.path(pts, c.hatShade, width: 1.1);
        p.path([for (final (px, py) in pts) (px, py - 1.1)], light, width: 0.8);
      }
    }
    for (final at in [hatFront, hatFront + 0.5]) {
      p.rect(o + at * w - 0.7, 0, o + at * w + 0.7, band, c.hatShade);
    }
  });
  // Where the lid was: a pale rim, dark inside it.
  p.rect(0, h * 0.86, w, h, c.hatTrim);
  p.rect(0, h * 0.86, w, h * 0.9, mixColor(c.hatAccent, c.line, 0.4));
  p.rect(0, h * 0.975, w, h, mixColor(c.hatTrim, c.line, 0.3));
}

final hatBrain = AccessoryPart(
  id: 'hat_brain',
  slot: PartSlot.head,
  label: 'Brain',
  build: _buildBrain,
  paint: _paintBrain,
  movers: _brainMovers,
  hatLine: _brainLine,
  channels: const [
    ColorChannel.hat,
    ColorChannel.hatAccent,
    ColorChannel.hatTrim,
  ],
  colorways: const [
    Colorway('Pink', {
      ColorChannel.hat: 0xFFF2A6B8,
      ColorChannel.hatAccent: 0xFF7A2535,
      ColorChannel.hatTrim: 0xFFF1E6CF,
    }),
    Colorway('Zombie green', {
      ColorChannel.hat: 0xFFA8D878,
      ColorChannel.hatAccent: 0xFF3F5A2A,
      ColorChannel.hatTrim: 0xFFE8E0C0,
    }),
    Colorway('Electric blue', {
      ColorChannel.hat: 0xFF7AB8F2,
      ColorChannel.hatAccent: 0xFF1F2B5A,
      ColorChannel.hatTrim: 0xFFD0D4DC,
    }),
  ],
);

/// More fun hats.
final List<FacetPart> funHats2 = [
  hatCookingPot,
  hatRiceCone,
  hatBowBig,
  hatHorns,
  hatHornsRam,
  hatDrinking,
  hatSlime,
  hatSquid,
  hatBrain,
];
