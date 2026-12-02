import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'hats.dart';

const _white = 0xFFFFFFFF;

/// Fun hats (the head slot; all original designs). Like the others they
/// are rings round the head's own outline, painted in [Tex.extra]; their
/// moving parts are [FacetMover]s.

Vector3 _mid(FacetBuilder b, List<int> ring) {
  final c = Vector3.zero();
  for (final i in ring) {
    c.add(b.pos(i));
  }
  return c / ring.length.toDouble();
}

// ---------------------------------------------------------------------------
// hat_propeller_beanie

const _propLine = HatLine(0.76, tilt: 0.1, pad: 0.035);

/// Where the propeller turns: on a little post on top of the beanie.
Vector3 _propPivot(FacetSpec s) {
  final hh = s.head.height;
  return Vector3(0, s.chinY + 1.2 * hh, -0.04 * hh * _propLine.tilt * 2);
}

/// A panelled beanie with a propeller on top.
void _buildPropeller(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _propLine.tilt;
  final edge = h.ring(0.76, 1, 0.04, tilt: t);
  final mid = h.ring(0.97, 0.9, 0.04, tilt: t);
  final top = h.ring(1.09, 0.5, 0.04, tilt: t * 0.6);
  b.tube([edge, mid, top], Tex.extra, [hatVBand, 0.28, 0.04], capEnd: true);
  // The post.
  final foot = _mid(b, top), tip = _propPivot(s);
  final r = 0.022 * hh;
  final lo = <int>[], hi = <int>[];
  for (var k = 0; k < 3; k++) {
    final a = 2 * math.pi * k / 3;
    final d = Vector3(math.sin(a) * r, 0, math.cos(a) * r);
    lo.add(b.vert(foot + d, hatWt));
    hi.add(b.vert(tip + d, hatWt));
  }
  b.tube([lo, hi], Tex.extra, [hatVUnder, hatVUnder]);
}

List<FacetMover> _propellerMovers(FacetSpec s) {
  final hh = s.head.height;
  final pivot = _propPivot(s);
  return [
    FacetMover(
      name: 'propeller',
      pivot: pivot,
      rate: 1.6,
      build: (b) {
        // Two pitched blades and a hub.
        final len = 0.46 * hh, wide = 0.1 * hh, pitch = 0.065 * hh;
        (double, double) tx(double u, double v) => Tex.extra.at(
          0.1 + 0.8 * u,
          hatVBrim0 + (hatVBrim1 - hatVBrim0) * v,
        );
        for (final dir in [1.0, -1.0]) {
          final q = [
            b.vert(
              pivot + Vector3(dir * 0.03 * hh, pitch * 0.4, -wide * 0.5),
              hatWt,
            ),
            b.vert(
              pivot + Vector3(dir * 0.03 * hh, -pitch * 0.4, wide * 0.5),
              hatWt,
            ),
            b.vert(pivot + Vector3(dir * len, -pitch * dir, wide), hatWt),
            b.vert(pivot + Vector3(dir * len, pitch * dir, -wide), hatWt),
          ];
          final u0 = dir > 0 ? 0.5 : 0.5, u1 = dir > 0 ? 1.0 : 0.0;
          b.poly(q, [tx(u0, 0.1), tx(u0, 0.9), tx(u1, 0.9), tx(u1, 0.1)]);
        }
        final top = b.vert(pivot + Vector3(0, 0.07 * hh, 0), hatWt);
        final rim = [
          for (var k = 0; k < 4; k++)
            b.vert(
              pivot +
                  Vector3(
                    math.sin(k * math.pi / 2) * 0.055 * hh,
                    0,
                    math.cos(k * math.pi / 2) * 0.055 * hh,
                  ),
              hatWt,
            ),
        ];
        for (var k = 0; k < 4; k++) {
          b.polyFacing(
            [rim[k], rim[(k + 1) % 4], top],
            [tx(0.5, 0.5), tx(0.52, 0.5), tx(0.5, 0.52)],
            pivot - Vector3(0, 0.1 * hh, 0),
          );
        }
      },
    ),
  ];
}

void _paintPropeller(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  // Six panels in three colours, a seam between each two.
  final colours = [c.hat, c.accent, c.trim];
  for (var i = 0; i < 6; i++) {
    final x0 = (hatFront * w - w / 12 + i * w / 6) % w;
    paintWrapped(p, (o) {
      p.rect(o + x0, 0, o + x0 + w / 6, band, colours[i % 3]);
      p.rect(o + x0, 0, o + x0 + 0.8, band, c.line, opacity: 0.5);
      p.rect(
        o + x0 + 1.4,
        h * 0.2,
        o + x0 + w / 6 - 1.4,
        h * 0.27,
        _white,
        opacity: 0.25,
      );
    });
  }
  p.tint(0, 0, w, band, c.line, (x, y) {
    final d = ((x - hatFront * w) / w) % 1;
    final a = d > 0.5 ? 1 - d : d;
    return 1 - ((a - 0.25).abs() - 0.03) / 0.09;
  }, max: 0.3);
  p.rect(0, band - 2.2, w, band + 0.5, c.line, opacity: 0.5);
  // The propeller: two blades with painted tips, a bright hub; the post.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h + 1;
  p.rect(0, y0, w, y1, c.metal);
  p.rect(0, y0, w, y0 + 1.2, mixColor(c.metal, _white, 0.6));
  p.rect(0, y1 - 1.6, w, y1, c.metalShade);
  p.rect(0, y0, w * 0.18, y1, c.accent);
  p.rect(w * 0.82, y0, w, y1, c.hat);
  p.rect(w * 0.47, y0, w * 0.53, y1, mixColor(c.metal, _white, 0.7));
  p.rect(0, h * 0.89, w, h, c.metalShade);
}

final hatPropellerBeanie = AccessoryPart(
  id: 'hat_propeller_beanie',
  slot: PartSlot.head,
  label: 'Propeller beanie',
  build: _buildPropeller,
  paint: _paintPropeller,
  movers: _propellerMovers,
  hatLine: _propLine,
  channels: const [
    ColorChannel.hat,
    ColorChannel.accent,
    ColorChannel.trim,
    ColorChannel.metal,
  ],
  colorways: const [
    Colorway('Red, yellow, blue', {
      ColorChannel.hat: 0xFFD02A2A,
      ColorChannel.accent: 0xFFF2C230,
      ColorChannel.trim: 0xFF2F5FC4,
    }),
    Colorway('Lime, pink, white', {
      ColorChannel.hat: 0xFF8EDB4A,
      ColorChannel.accent: 0xFFF0527F,
      ColorChannel.trim: 0xFFF4F2EA,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_antennae

/// Where the band is, [deg] round from the top of the head (to the
/// figure's left), and which way is out from it there.
(Vector3, Vector3) _onBand(FacetSpec s, double deg) {
  final hh = s.head.height;
  final (w, _, _) = headOutline(s, 0.6);
  final a = deg * math.pi / 180;
  final rx = w + 0.07 * hh, ry = 0.64 * hh;
  final p = Vector3(
    math.sin(a) * rx,
    s.chinY + 0.5 * hh + math.cos(a) * ry,
    -0.03 * hh,
  );
  return (p, Vector3(math.sin(a) * ry, math.cos(a) * rx, 0).normalized());
}

/// An alien's antennae: a band over the head, and two bobbles on
/// springs.
void _buildAntennae(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  final half = Vector3(0, 0, 0.045 * hh);
  const steps = [-82.0, -55.0, -28.0, 0.0, 28.0, 55.0, 82.0];
  final rows = [
    for (final d in steps)
      () {
        final (p, _) = _onBand(s, d);
        return [b.vert(p - half, hatWt), b.vert(p + half, hatWt)];
      }(),
  ];
  final inside = Vector3(0, s.chinY + 0.5 * hh, 0);
  for (var i = 0; i + 1 < rows.length; i++) {
    final u0 = i / 6, u1 = (i + 1) / 6;
    b.polyFacing(
      [rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]],
      [
        Tex.extra.at(u0, 0.1),
        Tex.extra.at(u0, 0.5),
        Tex.extra.at(u1, 0.5),
        Tex.extra.at(u1, 0.1),
      ],
      inside,
    );
  }
}

List<FacetMover> _antennaMovers(FacetSpec s) {
  final hh = s.head.height;
  final len = 0.46 * hh;
  return [
    for (final (i, deg) in [26.0, -26.0].indexed)
      () {
        final (pivot, out) = _onBand(s, deg);
        return FacetMover(
          name: 'antenna${i == 0 ? 'L' : 'R'}',
          pivot: pivot,
          axis: out,
          kind: MoverKind.spring,
          rate: 2.3,
          length: len,
          phase: i * 0.37,
          build: (b) {
            // A thin stalk, and a bobble (two pyramids base to base).
            final tip = pivot + out * len;
            final side = Vector3(out.y, -out.x, 0), fwd = Vector3(0, 0, 1);
            List<int> ring(Vector3 c, double r, int n) => [
              for (var k = 0; k < n; k++)
                b.vert(
                  c +
                      side * (math.cos(2 * math.pi * k / n) * r) +
                      fwd * (math.sin(2 * math.pi * k / n) * r),
                  hatWt,
                ),
            ];
            b.tube(
              [ring(pivot, 0.028 * hh, 3), ring(tip, 0.02 * hh, 3)],
              Tex.extra,
              [hatVUnder, hatVUnder],
            );
            final r = 0.115 * hh;
            final eq = ring(tip, r, 4);
            final up = b.vert(tip + out * r, hatWt),
                dn = b.vert(tip - out * r, hatWt);
            for (var k = 0; k < 4; k++) {
              final k1 = (k + 1) % 4;
              final u0 = 0.1 + 0.2 * k, u1 = u0 + 0.2;
              b.polyFacing(
                [eq[k], eq[k1], up],
                [
                  Tex.extra.at(u0, hatVBrim1 - 0.06),
                  Tex.extra.at(u1, hatVBrim1 - 0.06),
                  Tex.extra.at((u0 + u1) / 2, hatVBrim0),
                ],
                tip,
              );
              b.polyFacing(
                [eq[k], eq[k1], dn],
                [
                  Tex.extra.at(u0, hatVBrim1 - 0.06),
                  Tex.extra.at(u1, hatVBrim1 - 0.06),
                  Tex.extra.at((u0 + u1) / 2, hatVBrim1),
                ],
                tip,
              );
            }
          },
        );
      }(),
  ];
}

void _paintAntennae(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  // The band: glossy plastic.
  p.rect(0, 0, w, hatVBand * h + 1, c.hat);
  p.rect(0, h * 0.14, w, h * 0.22, mixColor(c.hat, _white, 0.6));
  p.rect(0, h * 0.4, w, hatVBand * h + 1, c.hatShade);
  // The bobbles: lit on top, deep underneath.
  final y0 = hatVBrim0 * h, y1 = hatVBrim1 * h + 1;
  p.rect(0, y0, w, y1, c.accent);
  p.rect(0, y0, w, y0 + 2.2, mixColor(c.accent, _white, 0.6));
  p.rect(0, y1 - 3, w, y1, c.accentShade);
  for (var x = 4.0; x < w; x += 13) {
    p.rect(x, y0 + 2.6, x + 2, y0 + 4, _white);
  }
  // The stalks.
  p.rect(0, h * 0.89, w, h, c.hatShade);
}

final hatAntennae = AccessoryPart(
  id: 'hat_antennae',
  slot: PartSlot.head,
  label: 'Alien antennae',
  build: _buildAntennae,
  paint: _paintAntennae,
  movers: _antennaMovers,
  channels: const [ColorChannel.hat, ColorChannel.accent],
  colorways: const [
    Colorway('Lime and pink', {
      ColorChannel.hat: 0xFF8EDB4A,
      ColorChannel.accent: 0xFFF0527F,
    }),
    Colorway('Silver and teal', {
      ColorChannel.hat: 0xFFC0C4CC,
      ColorChannel.accent: 0xFF1F8F8F,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_top

const _topLine = HatLine(0.86, tilt: 0.05, pad: 0.02);

/// A top hat: a tall crown, a touch waisted, a flat brim curled at the
/// sides, a ribbon round it.
void _buildTop(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final t = _topLine.tilt;
  final band = h.ring(0.87, 0.8, 0.02, tilt: t, square: 0.05);
  final waist = h.ring(1.14, 0.74, 0.02, tilt: t, square: 0.05);
  final top = h.ring(1.5, 0.84, 0.02, tilt: t, square: 0.05);
  final edge = h.ring(0.86, 1.3, 0.02, tilt: t, square: 0.05);
  // (The brim curls up at the sides.)
  for (final k in [1, 2, 5, 6]) {
    b.pos(edge[k]).y += 0.035 * s.head.height;
  }
  b.tube([band, waist, top], Tex.extra, [hatVBand, 0.36, 0.04], capEnd: true);
  h.brim(band, edge);
}

void _paintTop(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, h * hatVBrim1, c.hatShade);
  // Silk: a long shine down the front, a softer one behind.
  final shine = mixColor(c.hat, _white, 0.5);
  paintWrapped(p, (o) {
    p.rect(o + hatFront * w - 6, 3, o + hatFront * w - 4, band - 7, shine);
    p.rect(
      o + hatFront * w - 4,
      4,
      o + hatFront * w - 3,
      band - 8,
      shine,
      opacity: 0.5,
    );
    p.rect(
      o + (hatFront + 0.5) * w + 4,
      4,
      o + (hatFront + 0.5) * w + 5.5,
      band - 8,
      shine,
      opacity: 0.5,
    );
  });
  p.rect(0, 0, w, 1.6, mixColor(c.hat, _white, 0.25));
  // The ribbon.
  p.rect(0, band - 6, w, band, c.accent);
  p.rect(0, band - 6, w, band - 5.2, mixColor(c.accent, _white, 0.4));
  p.rect(0, band - 1, w, band, c.accentShade);
  paintSideShade(p, hatFront, band - 6, band, c.accentShade, max: 0.8);
  // The brim, and its under side.
  paintCast(p, band, 3, c.hatShade, max: 0.7);
  p.rect(0, h * hatVBrim1 - 1, w, h * hatVBrim1, mixColor(c.hat, _white, 0.3));
  p.rect(0, h * hatVBrim1, w, h, mixColor(c.hat, c.hatShade, 0.7));
}

const hatTop = AccessoryPart(
  id: 'hat_top',
  slot: PartSlot.head,
  label: 'Top hat',
  build: _buildTop,
  paint: _paintTop,
  hatLine: _topLine,
  channels: [ColorChannel.hat, ColorChannel.accent],
  colorways: [
    Colorway('Black, red ribbon', {
      ColorChannel.hat: 0xFF25252C,
      ColorChannel.accent: 0xFFB0222E,
    }),
    Colorway('Grey, black ribbon', {
      ColorChannel.hat: 0xFF9A9A96,
      ColorChannel.accent: 0xFF25252C,
    }),
    Colorway('Plum, gold ribbon', {
      ColorChannel.hat: 0xFF5A3B82,
      ColorChannel.accent: 0xFFD8A83A,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_dunce_cone

const _coneLine = HatLine(0.9, tilt: 0.06, pad: 0.0);

/// A dunce's cone: tall rolled paper with a big letter on the front,
/// leaning back a little.
void _buildCone(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final base = h.ring(0.9, 0.62, 0, tilt: _coneLine.tilt, square: 0);
  final mid = h.ring(1.42, 0.3, 0, tilt: _coneLine.tilt, square: 0);
  for (final i in mid) {
    b.pos(i).z -= 0.05 * hh;
  }
  final tip = b.vert(Vector3(0, s.chinY + 1.95 * hh, -0.13 * hh), hatWt);
  b.tube([base, mid], Tex.extra, [hatVBand, 0.3]);
  final c = _mid(b, mid);
  for (var k = 0; k < 8; k++) {
    final k1 = (k + 1) % 8;
    b.polyFacing(
      [mid[k], mid[k1], tip],
      [
        Tex.extra.at(k / 8, 0.3),
        Tex.extra.at((k + 1) / 8, 0.3),
        Tex.extra.at((k + 0.5) / 8, 0.02),
      ],
      c,
    );
  }
}

void _paintCone(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h, fx = hatFront * w;
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, h, c.hatShade);
  // The paper's overlap down the back; a band round the bottom.
  paintWrapped(p, (o) {
    p.line(
      o + (hatFront + 0.5) * w,
      0,
      o + (hatFront + 0.5) * w + 3,
      band,
      c.hatShade,
    );
  });
  p.rect(0, band - 3, w, band, c.accent);
  p.rect(0, band - 3, w, band - 2.2, mixColor(c.accent, _white, 0.4));
  // The letter: a big D (drawn mirrored: the picture runs right to left
  // across the front).
  void seg(double x0, double y0, double x1, double y1) =>
      p.rect(2 * fx - x1, y0, 2 * fx - x0, y1, c.accent);
  final t = band - 15;
  seg(fx - 3.5, t, fx - 1.5, t + 10);
  seg(fx - 3.5, t, fx + 2, t + 2);
  seg(fx - 3.5, t + 8, fx + 2, t + 10);
  seg(fx + 2, t + 1, fx + 4, t + 9);
  p.rect(0, h * hatVBrim0, w, h, c.hatShade);
}

const hatDunceCone = AccessoryPart(
  id: 'hat_dunce_cone',
  slot: PartSlot.head,
  label: 'Dunce cone',
  build: _buildCone,
  paint: _paintCone,
  hatLine: _coneLine,
  channels: [ColorChannel.hat, ColorChannel.accent],
  colorways: [
    Colorway('Paper', {
      ColorChannel.hat: 0xFFF1E6CF,
      ColorChannel.accent: 0xFFB0222E,
    }),
    Colorway('Party yellow', {
      ColorChannel.hat: 0xFFF2C230,
      ColorChannel.accent: 0xFF2F5FC4,
    }),
  ],
);

/// The fun hats.
final List<FacetPart> funHats = [
  hatPropellerBeanie,
  hatAntennae,
  hatTop,
  hatDunceCone,
];
