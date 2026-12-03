import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'hats.dart';

const _white = 0xFFFFFFFF;

/// Fun hats (the head slot; all original designs). Like the others they
/// are rings round the head's own outline, painted in [Tex.extra]; their
/// moving parts are [FacetMover]s.

Vector3 ringMid(FacetBuilder b, List<int> ring) {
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
  final foot = ringMid(b, top), tip = _propPivot(s);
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
  final colours = [c.hat, c.hatAccent, c.hatTrim];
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
  p.rect(0, y0, w * 0.18, y1, c.hatAccent);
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
    ColorChannel.hatAccent,
    ColorChannel.hatTrim,
    ColorChannel.metal,
  ],
  colorways: const [
    Colorway('Red, yellow, blue', {
      ColorChannel.hat: 0xFFD02A2A,
      ColorChannel.hatAccent: 0xFFF2C230,
      ColorChannel.hatTrim: 0xFF2F5FC4,
    }),
    Colorway('Lime, pink, white', {
      ColorChannel.hat: 0xFF8EDB4A,
      ColorChannel.hatAccent: 0xFFF0527F,
      ColorChannel.hatTrim: 0xFFF4F2EA,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_antennae

/// The band's half width and height (it rides a little above the hair),
/// and how far back on the head it sits (head heights).
(double, double) _bandRadii(FacetSpec s) {
  final hh = s.head.height;
  final (w, _, _) = headOutline(s, 0.6);
  return (w + 0.12 * hh, 0.74 * hh);
}

const _bandZ = 0.04;

/// Hair that would come through the band is tucked under it: points
/// within the band's width, further out than the band, come in to it.
Vector3 _pressUnderBand(FacetSpec s, Vector3 p) {
  final hh = s.head.height;
  if ((p.z - _bandZ * hh).abs() > 0.11 * hh) return p;
  final (rx, ry) = _bandRadii(s);
  final cy = s.chinY + 0.5 * hh;
  // (Only over the top of the head: the band ends at the ears.)
  if (p.y < cy + 0.1 * hh) return p;
  final ix = rx - 0.02 * hh, iy = ry - 0.02 * hh;
  final dx = p.x / ix, dy = (p.y - cy) / iy;
  final d = math.sqrt(dx * dx + dy * dy);
  if (d <= 1) return p;
  return Vector3(p.x / d, cy + (p.y - cy) / d, p.z);
}

/// Where the band is, [deg] round from the top of the head (to the
/// figure's left), and which way is out from it there.
(Vector3, Vector3) _onBand(FacetSpec s, double deg) {
  final hh = s.head.height;
  final a = deg * math.pi / 180;
  final (rx, ry) = _bandRadii(s);
  final p = Vector3(
    math.sin(a) * rx,
    s.chinY + 0.5 * hh + math.cos(a) * ry,
    _bandZ * hh,
  );
  return (p, Vector3(math.sin(a) * ry, math.cos(a) * rx, 0).normalized());
}

/// An alien's antennae: a band over the head, and two bobbles on
/// springs.
void _buildAntennae(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  final half = Vector3(0, 0, 0.05 * hh);
  const steps = [-82.0, -55.0, -28.0, 0.0, 28.0, 55.0, 82.0];
  final rows = [
    for (final d in steps)
      () {
        final (p, _) = _onBand(s, d);
        return [b.vert(p - half, hatWt), b.vert(p + half, hatWt)];
      }(),
  ];
  final inside = Vector3(0, s.chinY + 0.5 * hh, 0);
  // (The band has some thickness: a rim along its front edge, so it shows
  // from in front, not only from above.)
  final rim = [
    for (final d in steps)
      () {
        final (p, out) = _onBand(s, d);
        return b.vert(p + half - out * (0.06 * hh), hatWt);
      }(),
  ];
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
    b.polyFacing(
      [rows[i][1], rows[i + 1][1], rim[i + 1], rim[i]],
      [
        Tex.extra.at(u0, 0.12),
        Tex.extra.at(u1, 0.12),
        Tex.extra.at(u1, 0.3),
        Tex.extra.at(u0, 0.3),
      ],
      inside - Vector3(0, 0, hh),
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
  p.rect(0, y0, w, y1, c.hatAccent);
  p.rect(0, y0, w, y0 + 2.2, mixColor(c.hatAccent, _white, 0.6));
  p.rect(0, y1 - 3, w, y1, c.hatAccentShade);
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
  pressHair: _pressUnderBand,
  channels: const [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: const [
    Colorway('Lime and pink', {
      ColorChannel.hat: 0xFF8EDB4A,
      ColorChannel.hatAccent: 0xFFF0527F,
    }),
    Colorway('Silver and teal', {
      ColorChannel.hat: 0xFFC0C4CC,
      ColorChannel.hatAccent: 0xFF1F8F8F,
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
  p.rect(0, band - 6, w, band, c.hatAccent);
  p.rect(0, band - 6, w, band - 5.2, mixColor(c.hatAccent, _white, 0.4));
  p.rect(0, band - 1, w, band, c.hatAccentShade);
  paintSideShade(p, hatFront, band - 6, band, c.hatAccentShade, max: 0.8);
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
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Black, red ribbon', {
      ColorChannel.hat: 0xFF25252C,
      ColorChannel.hatAccent: 0xFFB0222E,
    }),
    Colorway('Grey, black ribbon', {
      ColorChannel.hat: 0xFF9A9A96,
      ColorChannel.hatAccent: 0xFF25252C,
    }),
    Colorway('Plum, gold ribbon', {
      ColorChannel.hat: 0xFF5A3B82,
      ColorChannel.hatAccent: 0xFFD8A83A,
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
  final c = ringMid(b, mid);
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
  p.rect(0, band - 3, w, band, c.hatAccent);
  p.rect(0, band - 3, w, band - 2.2, mixColor(c.hatAccent, _white, 0.4));
  // The letter: a big D (drawn mirrored: the picture runs right to left
  // across the front).
  void seg(double x0, double y0, double x1, double y1) =>
      p.rect(2 * fx - x1, y0, 2 * fx - x0, y1, c.hatAccent);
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
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Paper', {
      ColorChannel.hat: 0xFFF1E6CF,
      ColorChannel.hatAccent: 0xFFB0222E,
    }),
    Colorway('Party yellow', {
      ColorChannel.hat: 0xFFF2C230,
      ColorChannel.hatAccent: 0xFF2F5FC4,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_hatter

const _hatterLine = HatLine(0.84, tilt: 0.05, pad: 0.03);

/// Leans a hat's points over to the figure's left, about the head's top.
void _lean(FacetBuilder b, FacetSpec s, List<int> ring, double by) {
  final hh = s.head.height, y0 = s.chinY + 0.84 * hh;
  for (final i in ring) {
    final p = b.pos(i);
    final up = p.y - y0;
    p
      ..x += up * by
      ..y -= p.x * by * 0.5;
  }
}

/// A hatter's hat (our own): far too big, flaring to a wide flat top,
/// worn at a tilt; a broad ribbon with a card tucked into it.
void _buildHatter(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _hatterLine.tilt;
  final band = h.ring(0.86, 0.86, 0.03, tilt: t, square: 0.05);
  final mid = h.ring(1.22, 0.96, 0.03, tilt: t, square: 0.05);
  final top = h.ring(1.62, 1.22, 0.03, tilt: t, square: 0.05);
  final edge = h.ring(0.84, 1.5, 0.03, tilt: t, square: 0.05);
  // (A wavy brim.)
  for (final (k, lift) in [(0, 0.05), (2, -0.03), (4, 0.04), (6, -0.04)]) {
    b.pos(edge[k]).y += lift * hh;
  }
  for (final r in [band, mid, top, edge]) {
    _lean(b, s, r, 0.2);
  }
  b.tube([band, mid, top], Tex.extra, [hatVBand, 0.34, 0.04], capEnd: true);
  h.brim(band, edge);
  // The card: tucked in the ribbon at the figure's left front.
  final a = b.pos(band[2]), c = b.pos(mid[2]);
  final out = Vector3(a.x, 0, a.z).normalized();
  final along = Vector3(-out.z, 0, out.x);
  final foot = a + (c - a) * 0.12 + out * (0.02 * hh);
  final tall = (c - a) * 0.62 + out * (0.07 * hh);
  final q = [
    b.vert(foot - along * (0.08 * hh), hatWt),
    b.vert(foot + along * (0.08 * hh), hatWt),
    b.vert(foot + along * (0.1 * hh) + tall, hatWt),
    b.vert(foot - along * (0.06 * hh) + tall, hatWt),
  ];
  final tx = [
    Tex.extra.at(0.8, hatVBrim1 + 0.04),
    Tex.extra.at(1, hatVBrim1 + 0.04),
    Tex.extra.at(1, 1),
    Tex.extra.at(0.8, 1),
  ];
  b.poly(q, tx);
  b.poly(q.reversed.toList(), tx.reversed.toList());
}

void _paintHatter(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, h * hatVBrim1, c.hatShade);
  // Worn velvet: a faint check, a soft shine, a patch.
  final light = mixColor(c.hat, _white, 0.35);
  for (var x = 2.0; x < w; x += 8) {
    p.rect(x, 0, x + 0.8, band - 9, c.hatShade, opacity: 0.5);
  }
  for (var y = 4.0; y < band - 9; y += 6) {
    p.rect(0, y, w, y + 0.8, c.hatShade, opacity: 0.5);
  }
  paintWrapped(p, (o) {
    p.rect(o + hatFront * w - 7, 3, o + hatFront * w - 5.4, band - 11, light);
    final px = o + (hatFront + 0.3) * w;
    p.rect(px, 6, px + 5, 11, mixColor(c.hat, c.hatTrim, 0.5));
    paintStitch(p, px, 6, px + 5, 6, c.hatTrim);
    paintStitch(p, px, 11, px + 5, 11, c.hatTrim);
  });
  // The broad ribbon.
  p.rect(0, band - 9, w, band, c.hatAccent);
  p.rect(0, band - 9, w, band - 8, mixColor(c.hatAccent, _white, 0.4));
  p.rect(0, band - 1.2, w, band, c.hatAccentShade);
  paintSideShade(p, hatFront, band - 9, band, c.hatAccentShade, max: 0.8);
  paintCast(p, band, 3, c.hatShade, max: 0.7);
  p.rect(0, h * hatVBrim1 - 1, w, h * hatVBrim1, light);
  p.rect(0, h * hatVBrim1, w, h, mixColor(c.hat, c.hatShade, 0.7));
  // The card: cream, a diamond and a rule (our own mark).
  final x0 = w * 0.8, y0 = h * (hatVBrim1 + 0.04);
  p.rect(x0, y0, w, h, c.hatTrim);
  p.rect(x0, y0, w, y0 + 0.6, c.line, opacity: 0.5);
  final cx = (x0 + w) / 2, cy = (y0 + h) / 2 - 0.4;
  p.poly([
    (cx, cy - 1.8),
    (cx + 1.8, cy),
    (cx, cy + 1.8),
    (cx - 1.8, cy),
  ], c.hatAccent);
  p.rect(x0 + 1.5, h - 1.6, w - 1.5, h - 1, c.line, opacity: 0.5);
}

const hatHatter = AccessoryPart(
  id: 'hat_hatter',
  slot: PartSlot.head,
  label: "Hatter's hat",
  build: _buildHatter,
  paint: _paintHatter,
  hatLine: _hatterLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent, ColorChannel.hatTrim],
  colorways: [
    Colorway('Bottle green, plum ribbon', {
      ColorChannel.hat: 0xFF1F5A46,
      ColorChannel.hatAccent: 0xFF7A3FB8,
      ColorChannel.hatTrim: 0xFFF1E6CF,
    }),
    Colorway('Plum, mustard ribbon', {
      ColorChannel.hat: 0xFF5A3B82,
      ColorChannel.hatAccent: 0xFFC9962E,
      ColorChannel.hatTrim: 0xFFF1E6CF,
    }),
    Colorway('Rust, teal ribbon', {
      ColorChannel.hat: 0xFFB8602E,
      ColorChannel.hatAccent: 0xFF1F7E86,
      ColorChannel.hatTrim: 0xFFF1E6CF,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_fedora_band

const _fedoraLine = HatLine(0.82, tilt: 0.02, pad: 0.03);

/// A fedora: a crown pinched in front and dented on top, a ribbon, a
/// brim snapped down in front and up behind.
void _buildFedora(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _fedoraLine.tilt;
  final band = h.ring(0.83, 0.93, 0.03, tilt: t);
  final crown = h.ring(1.14, 0.84, 0.03, tilt: t);
  final top = h.ring(1.29, 0.62, 0.03, tilt: t);
  // The pinch: the front of the crown drawn in and down.
  for (final ring in [crown, top]) {
    for (final k in [3, 4]) {
      final p = b.pos(ring[k]);
      p
        ..x *= 0.6
        ..z *= 0.86
        ..y -= 0.03 * hh;
    }
  }
  final edge = h.ring(0.82, 1.42, 0.03, tilt: t, square: 0.05);
  for (final (k, lift) in [(3, -0.07), (4, -0.07), (7, 0.05), (0, 0.05)]) {
    b.pos(edge[k]).y += lift * hh;
  }
  b.tube([band, crown, top], Tex.extra, [hatVBand, 0.26, 0.08]);
  // The dent: the top sinks to a crease along its middle.
  final c = b.vert(ringMid(b, top) - Vector3(0, 0.07 * hh, 0), hatWt);
  for (var k = 0; k < 8; k++) {
    b.polyFacing(
      [top[k], top[(k + 1) % 8], c],
      [
        Tex.extra.at(k / 8, 0.08),
        Tex.extra.at((k + 1) / 8, 0.08),
        Tex.extra.at((k + 0.5) / 8, 0.01),
      ],
      h.centre,
    );
  }
  h.brim(band, edge);
}

void _paintFedora(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h, fx = hatFront * w;
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, h * hatVBrim1, c.hatShade);
  // Felt: soft light on the crown's shoulder, deep in the dent and the
  // pinches.
  p.rect(0, 0, w, 3, c.hatShade);
  p.rect(0, h * 0.2, w, h * 0.27, mixColor(c.hat, _white, 0.3), opacity: 0.5);
  paintWrapped(p, (o) {
    for (final d in [-1.0, 1.0]) {
      p.poly([
        (o + fx + d * 2, 3),
        (o + fx + d * 6, 5),
        (o + fx + d * 3, band - 8),
      ], c.hatShade);
    }
  });
  // The ribbon, and its flat bow at the side.
  p.rect(0, band - 5, w, band, c.hatAccent);
  p.rect(0, band - 5, w, band - 4.2, mixColor(c.hatAccent, _white, 0.4));
  p.rect(0, band - 1, w, band, c.hatAccentShade);
  paintWrapped(p, (o) {
    final bx = o + (hatFront + 0.25) * w;
    p.rect(bx - 3, band - 6, bx + 3, band + 0.6, c.hatAccentShade);
    p.rect(bx - 0.8, band - 6, bx + 0.8, band + 0.6, c.hatAccent);
  });
  paintCast(p, band, 3, c.hatShade, max: 0.7);
  p.rect(0, h * hatVBrim1 - 1.4, w, h * hatVBrim1, c.hatAccent);
  p.rect(0, h * hatVBrim1, w, h, mixColor(c.hat, c.hatShade, 0.7));
}

const hatFedora = AccessoryPart(
  id: 'hat_fedora_band',
  slot: PartSlot.head,
  label: 'Fedora',
  build: _buildFedora,
  paint: _paintFedora,
  hatLine: _fedoraLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Black', {
      ColorChannel.hat: 0xFF25252C,
      ColorChannel.hatAccent: 0xFF4A4A52,
    }),
    Colorway('Cream', {
      ColorChannel.hat: 0xFFEAE2C8,
      ColorChannel.hatAccent: 0xFF5B3A29,
    }),
    Colorway('Mustard', {
      ColorChannel.hat: 0xFFC9962E,
      ColorChannel.hatAccent: 0xFF25252C,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_wizard

const _wizardLine = HatLine(0.84, tilt: 0.04, pad: 0.03);

/// Where the wizard hat's floppy end begins and ends (in the bind pose).
(Vector3, Vector3) _wizardFlop(FacetSpec s) {
  final hh = s.head.height;
  return (
    Vector3(0.06 * hh, s.chinY + 1.56 * hh, -0.1 * hh),
    Vector3(0.3 * hh, s.chinY + 1.78 * hh, -0.3 * hh),
  );
}

List<int> _wizardNeck(FacetBuilder b, FacetSpec s) {
  final hh = s.head.height;
  final (at, _) = _wizardFlop(s);
  return [
    for (var k = 0; k < 8; k++)
      b.vert(
        at +
            Vector3(
              math.sin(2 * math.pi * (k + 0.5) / 8) * 0.13 * hh,
              0,
              -math.cos(2 * math.pi * (k + 0.5) / 8) * 0.13 * hh,
            ),
        hatWt,
      ),
  ];
}

/// A wizard's hat: a tall cone that flops over at the end, a wide wavy
/// brim, stars and moons.
void _buildWizard(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _wizardLine.tilt;
  final band = h.ring(0.86, 0.94, 0.03, tilt: t, square: 0);
  final mid = h.ring(1.24, 0.56, 0.03, tilt: t, square: 0);
  for (final i in mid) {
    b.pos(i).z -= 0.04 * hh;
  }
  final neck = _wizardNeck(b, s);
  final edge = h.ring(0.84, 1.72, 0.03, tilt: t, square: 0);
  for (final (k, lift) in [
    (0, 0.06),
    (2, -0.05),
    (3, 0.03),
    (5, -0.04),
    (6, 0.05),
  ]) {
    b.pos(edge[k]).y += lift * hh;
  }
  b.tube([band, mid, neck], Tex.extra, [hatVBand, 0.34, 0.14]);
  h.brim(band, edge);
}

List<FacetMover> _wizardMovers(FacetSpec s) {
  final (at, tip) = _wizardFlop(s);
  return [
    FacetMover(
      name: 'wizardTip',
      pivot: at,
      axis: tip - at,
      kind: MoverKind.spring,
      rate: 1.7,
      length: (tip - at).length,
      build: (b) {
        // The hat's last length: from the neck to its point.
        final neck = _wizardNeck(b, s);
        final end = b.vert(tip, hatWt);
        for (var k = 0; k < 8; k++) {
          b.polyFacing(
            [neck[k], neck[(k + 1) % 8], end],
            [
              Tex.extra.at(k / 8, 0.14),
              Tex.extra.at((k + 1) / 8, 0.14),
              Tex.extra.at((k + 0.5) / 8, 0.01),
            ],
            at,
          );
        }
      },
    ),
  ];
}

void _paintWizard(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final a = c.hatAccent;
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, h * hatVBrim1, c.hatShade);
  p.tint(0, 0, w, 6, c.hatShade, (x, y) => 1 - y / 6, max: 0.6);
  // Stars and crescent moons, scattered.
  void star(double x, double y, double r) {
    p.poly([(x, y - r), (x + r * 0.35, y), (x, y + r), (x - r * 0.35, y)], a);
    p.poly([(x - r, y), (x, y - r * 0.35), (x + r, y), (x, y + r * 0.35)], a);
  }

  void moon(double x, double y, double r) {
    p.ellipse(x, y, r, r, a);
    p.ellipse(x + r * 0.5, y - r * 0.2, r * 0.85, r * 0.85, c.hat);
  }

  paintWrapped(p, (o) {
    star(o + 6, 9, 2.6);
    moon(o + 17, 15, 3);
    star(o + 27, 7, 1.8);
    star(o + 33, 17, 2.8);
    moon(o + 44, 8, 2.4);
    star(o + 52, 15, 2.2);
    star(o + 60, 6, 1.6);
    for (final (x, y) in [(11, 19), (22, 4), (39, 12), (48, 20), (57, 11)]) {
      p.rect(o + x - 0.5, y - 0.5, o + x + 0.5, y + 0.5, a);
    }
  });
  // A band with a buckle; stars round the brim.
  p.rect(0, band - 4, w, band, c.hatShade);
  p.rect(0, band - 4, w, band - 3.3, mixColor(c.hat, _white, 0.3));
  final fx = hatFront * w;
  p.rect(fx - 2.4, band - 4.6, fx + 2.4, band + 0.4, a);
  p.rect(fx - 1.1, band - 3.3, fx + 1.1, band - 0.9, c.hatShade);
  paintCast(p, band, 3, c.hatShade, max: 0.7);
  for (var x = 4.0; x < w; x += 9) {
    star(x, h * 0.76, 1.6);
  }
  p.rect(0, h * hatVBrim1 - 1, w, h * hatVBrim1, mixColor(c.hat, _white, 0.3));
  p.rect(0, h * hatVBrim1, w, h, mixColor(c.hat, c.hatShade, 0.7));
}

final hatWizard = AccessoryPart(
  id: 'hat_wizard',
  slot: PartSlot.head,
  label: "Wizard's hat",
  build: _buildWizard,
  paint: _paintWizard,
  movers: _wizardMovers,
  hatLine: _wizardLine,
  channels: const [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: const [
    Colorway('Midnight, gold stars', {
      ColorChannel.hat: 0xFF2A2F7A,
      ColorChannel.hatAccent: 0xFFF2C230,
    }),
    Colorway('Plum, silver stars', {
      ColorChannel.hat: 0xFF5A2B7A,
      ColorChannel.hatAccent: 0xFFD8DCE4,
    }),
    Colorway('Moss, cream stars', {
      ColorChannel.hat: 0xFF3F5A3A,
      ColorChannel.hatAccent: 0xFFF1E6CF,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_ufo

const _ufoLine = HatLine(0.92, pad: 0.0);

/// A flying saucer hovering on the head: a wide disc with a ring of
/// lights, a glass dome on top. All of it bobs.
List<FacetMover> _ufoMovers(FacetSpec s) {
  final hh = s.head.height;
  final pivot = Vector3(0, s.chinY + 1.04 * hh, -0.03 * hh);
  return [
    FacetMover(
      name: 'ufo',
      pivot: pivot,
      kind: MoverKind.bob,
      rate: 0.8,
      length: 0.03 * hh,
      build: (b) {
        final h = HatBuilder(b, s);
        // (Tipped forward a little, so its lights show from in front.)
        const t = -0.14;
        final belly = h.ring(0.95, 0.5, 0, square: 0, tilt: t);
        final keel = h.ring(1.01, 1.5, 0, square: 0, tilt: t);
        final rim = h.ring(1.07, 1.55, 0, square: 0, tilt: t);
        final deck = h.ring(1.14, 0.62, 0, square: 0, tilt: t);
        final glass = h.ring(1.27, 0.5, 0, square: 0, tilt: t);
        final cap = h.ring(1.4, 0.2, 0, square: 0, tilt: t);
        // The hull: under side, rim, upper side; then the dome.
        // (The rim has an edge: its lights go round it, where they show
        // from eye level.)
        b.tube([belly, keel], Tex.extra, [0.99, 0.94], capStart: true);
        b.tube([keel, rim], Tex.extra, [0.92, 0.87]);
        b.tube([rim, deck], Tex.extra, [hatVBrim0, hatVBrim1 - 0.03]);
        b.tube([deck, glass, cap], Tex.extra, [0.5, 0.26, 0.04], capEnd: true);
      },
    ),
  ];
}

void _paintUfo(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  // The dome: glass, with a glint and a little pilot's shadow.
  final glass = c.hatAccent;
  p.rect(0, 0, w, hatVBand * h + 1, glass);
  p.rect(0, 0, w, h * 0.1, mixColor(glass, _white, 0.6));
  paintSideShade(p, hatFront, 0, hatVBand * h, c.hatAccentShade, max: 0.8);
  final fx = hatFront * w;
  paintWrapped(p, (o) {
    p.rect(o + fx - 6, h * 0.12, o + fx - 4.4, h * 0.34, _white);
    p.ellipse(o + fx + 1, h * 0.4, 3, 3.4, c.hatAccentShade);
  });
  p.rect(0, h * 0.5, w, hatVBand * h + 1, c.hatShade);
  // The hull's top: plain metal, lit along the rim.
  final y0 = hatVBrim0 * h, y1 = (hatVBrim1 - 0.03) * h;
  p.rect(0, y0, w, y1 + 1, c.hat);
  p.rect(0, y0, w, y0 + 1.6, mixColor(c.hat, _white, 0.5));
  p.rect(0, y1 - 1.5, w, y1 + 1, c.hatShade);
  paintSideShade(p, hatFront, y0, y1, c.hatShade, max: 0.7);
  // The rim's edge: a dark band with a light on each side.
  final e0 = h * 0.855, e1 = h * 0.935;
  p.rect(0, e0, w, e1, mixColor(c.hatShade, c.line, 0.55));
  for (var i = 0; i < 8; i++) {
    final x = (i + 0.5) * w / 8;
    p.rect(x - 2.2, e0 + 0.4, x + 2.2, e1 - 0.3, c.hatTrim);
    p.rect(x - 2.2, e0 + 0.4, x - 0.4, e0 + 1.3, _white);
  }
  // The under side, in shadow, with a glow in the middle.
  p.rect(0, e1, w, h, mixColor(c.hatShade, c.line, 0.3));
  p.rect(0, h * 0.975, w, h, c.hatTrim);
}

final hatUfo = AccessoryPart(
  id: 'hat_ufo',
  slot: PartSlot.head,
  label: 'UFO',
  paint: _paintUfo,
  movers: _ufoMovers,
  hatLine: _ufoLine,
  channels: const [
    ColorChannel.hat,
    ColorChannel.hatAccent,
    ColorChannel.hatTrim,
  ],
  colorways: const [
    Colorway('Silver, green glass', {
      ColorChannel.hat: 0xFFB8BCC6,
      ColorChannel.hatAccent: 0xFF7FE0A0,
      ColorChannel.hatTrim: 0xFFF2C230,
    }),
    Colorway('Pink, blue glass', {
      ColorChannel.hat: 0xFFF27AA8,
      ColorChannel.hatAccent: 0xFF9CC7E8,
      ColorChannel.hatTrim: 0xFFF4F2EA,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_halo

/// A halo: a golden ring floating over the head, bobbing gently.
List<FacetMover> _haloMovers(FacetSpec s) {
  final hh = s.head.height;
  final pivot = Vector3(0, s.chinY + 1.34 * hh, -0.04 * hh);
  return [
    FacetMover(
      name: 'halo',
      pivot: pivot,
      kind: MoverKind.bob,
      rate: 0.55,
      length: 0.03 * hh,
      build: (b) {
        // A flat ring with an edge, tipped a little toward the front.
        List<int> ring(double r, double dy) => [
          for (var k = 0; k < 8; k++)
            () {
              final a = 2 * math.pi * (k + 0.5) / 8;
              final z = -math.cos(a) * r;
              return b.vert(
                pivot + Vector3(math.sin(a) * r, dy - z * 0.18, z * 0.9),
                hatWt,
              );
            }(),
        ];
        final inner = ring(0.3 * hh, 0), outer = ring(0.43 * hh, 0);
        final under = ring(0.43 * hh, -0.035 * hh);
        b.tube([inner, outer], Tex.extra, [0.1, 0.5]);
        b.tube([outer, under], Tex.extra, [0.5, 0.6]);
      },
    ),
  ];
}

void _paintHalo(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final glow = mixColor(c.metal, _white, 0.55);
  p.fill(c.metal);
  p.rect(0, 0, w, h * 0.5, glow);
  p.rect(0, h * 0.18, w, h * 0.3, mixColor(c.metal, _white, 0.85));
  p.rect(0, h * 0.5, w, h, c.metal);
  p.rect(0, h * 0.56, w, h, c.metalShade);
  for (var x = 3.0; x < w; x += 8) {
    p.rect(x, h * 0.2, x + 1.4, h * 0.28, _white);
  }
}

final hatHalo = AccessoryPart(
  id: 'hat_halo',
  slot: PartSlot.head,
  label: 'Halo',
  paint: _paintHalo,
  movers: _haloMovers,
  channels: const [ColorChannel.metal],
  colorways: const [
    Colorway('Gold', {ColorChannel.metal: 0xFFF2C830}),
    Colorway('Silver', {ColorChannel.metal: 0xFFD0D4DC}),
  ],
);

// ---------------------------------------------------------------------------
// Small shared things.

/// A polygon that shows from both sides (the hat piece is one-sided).
void bothSides(FacetBuilder b, List<int> q, List<(double, double)> tx) {
  b.poly(q, tx);
  b.poly(q.reversed.toList(), tx.reversed.toList());
}

// ---------------------------------------------------------------------------
// hat_skull_cap

const _skullLine = HatLine(0.75, tilt: 0.14, pad: 0.03);

/// A skull cap: a close knit cap with no cuff, pulled down to the brows.
void _buildSkullCap(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final t = _skullLine.tilt;
  final edge = h.ring(0.75, 1, 0.035, tilt: t);
  final mid = h.ring(0.98, 0.9, 0.035, tilt: t * 0.9);
  final top = h.ring(1.09, 0.5, 0.035, tilt: t * 0.6);
  b.tube([edge, mid, top], Tex.extra, [0.98, 0.42, 0.04], capEnd: true);
}

void _paintSkullCap(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final light = mixColor(c.hat, _white, 0.3);
  p.fill(c.hat);
  if (!clothOver(
    p,
    s,
    'head',
    'rib_upright',
    0,
    0,
    w,
    h,
    c.hat,
    c.hatShade,
    light,
  )) {
    for (var x = 0.5; x < w; x += 2) {
      p.rect(x, 0, x + 1, h, c.hatShade, opacity: 0.5);
    }
  }
  p.tint(0, 0, w, h * 0.2, c.hatShade, (x, y) => 1 - y / (h * 0.2), max: 0.6);
  p.rect(0, h * 0.34, w, h * 0.42, light, opacity: 0.5);
  paintSideShade(p, hatFront, 0, h, c.hatShade, max: 0.8);
  // A rolled edge, and a small woven tab at the side.
  p.rect(0, h - 3, w, h, c.hatShade);
  p.rect(0, h - 3, w, h - 2.2, light);
  final x = (hatFront + 0.2) * w;
  p.rect(x, h - 8, x + 3, h - 4, c.hatAccent);
}

const hatSkullCap = AccessoryPart(
  id: 'hat_skull_cap',
  slot: PartSlot.head,
  label: 'Skull cap',
  build: _buildSkullCap,
  paint: _paintSkullCap,
  hatLine: _skullLine,
  defaultFinish: FabricFinish.redraw,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Black', {
      ColorChannel.hat: 0xFF25252C,
      ColorChannel.hatAccent: 0xFFD02A2A,
    }),
    Colorway('Navy', {
      ColorChannel.hat: 0xFF1D2A4F,
      ColorChannel.hatAccent: 0xFFF1E6CF,
    }),
    Colorway('Olive', {
      ColorChannel.hat: 0xFF5E6B3A,
      ColorChannel.hatAccent: 0xFFF07A25,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_durag

const _duragLine = HatLine(0.72, tilt: 0.14, pad: 0.025);

/// Where the durag is tied: low on the back of the head.
Vector3 _duragKnot(FacetSpec s) {
  final hh = s.head.height;
  final (_, _, bk) = headOutline(s, 0.6);
  final z = -(bk + 0.05 * hh);
  return Vector3(0, s.chinY + 0.74 * hh + _duragLine.tilt * z, z);
}

/// A durag: satin pulled close over the whole head, low on the brow and
/// down to the nape, a seam over the top, tied behind; a flap hangs
/// over the neck, and the two ties down the back ([_duragMovers]).
void _buildDurag(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _duragLine.tilt;
  final edge = h.ring(0.72, 1, 0.03, tilt: t);
  final mid = h.ring(0.98, 0.9, 0.028, tilt: t * 0.8);
  final top = h.ring(1.085, 0.5, 0.028, tilt: t * 0.5);
  b.tube([edge, mid, top], Tex.extra, [hatVBand, 0.3, 0.04], capEnd: true);
  // The knot.
  final k = _duragKnot(s), r = 0.055 * hh;
  final eq = [
    for (final (dx, dy) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)])
      b.vert(k + Vector3(dx * r * 1.3, dy * r * 0.7, 0), hatWt),
  ];
  final out = b.vert(k + Vector3(0, 0, -r * 0.8), hatWt);
  for (var i = 0; i < 4; i++) {
    b.polyFacing(
      [eq[i], eq[(i + 1) % 4], out],
      [
        Tex.extra.at(0.9, hatVBrim0 + 0.02),
        Tex.extra.at(0.98, hatVBrim0 + 0.02),
        Tex.extra.at(0.94, hatVBrim1),
      ],
      k + Vector3(0, 0, r),
    );
  }
  // The flap: a cape of satin from under the knot down the neck.
  final (w, _, bk) = headOutline(s, 0.3);
  final y0 = k.y - 0.02 * hh, y1 = s.chinY + 0.1 * hh;
  bothSides(
    b,
    [
      b.vert(Vector3(-w * 0.62, y0, k.z + 0.03 * hh), hatWt),
      b.vert(Vector3(w * 0.62, y0, k.z + 0.03 * hh), hatWt),
      b.vert(Vector3(w * 0.5, y1, -(bk + 0.06 * hh)), hatWt),
      b.vert(Vector3(0, y1 - 0.08 * hh, -(bk + 0.09 * hh)), hatWt),
      b.vert(Vector3(-w * 0.5, y1, -(bk + 0.06 * hh)), hatWt),
    ],
    [
      Tex.extra.at(0.36, hatVBrim0 + 0.02),
      Tex.extra.at(0.64, hatVBrim0 + 0.02),
      Tex.extra.at(0.62, hatVBrim1),
      Tex.extra.at(0.5, hatVBrim1),
      Tex.extra.at(0.38, hatVBrim1),
    ],
  );
}

List<FacetMover> _duragMovers(FacetSpec s) {
  final hh = s.head.height;
  final k = _duragKnot(s);
  return [
    for (final (i, side) in [1.0, -1.0].indexed)
      () {
        final dir = Vector3(side * 0.16, -1, -0.12).normalized();
        final len = (0.62 - i * 0.07) * hh;
        return FacetMover(
          name: 'duragTie${i == 0 ? 'L' : 'R'}',
          pivot: k,
          axis: dir,
          kind: MoverKind.hang,
          rate: 1.5,
          length: len,
          phase: i * 0.4,
          build: (b) {
            // A long ribbon, a fold half way down.
            final across = Vector3(1, 0, 0);
            final mid = k + dir * (len * 0.5) + Vector3(0, 0, -0.03 * hh);
            final end = k + dir * len;
            final rows = [
              for (final (p, half) in [(k, 0.028), (mid, 0.045), (end, 0.05)])
                [
                  b.vert(p - across * (half * hh), hatWt),
                  b.vert(p + across * (half * hh), hatWt),
                ],
            ];
            for (var j = 0; j < 2; j++) {
              final v0 =
                      hatVBrim0 + 0.02 + (hatVBrim1 - hatVBrim0 - 0.02) * j / 2,
                  v1 =
                      hatVBrim0 +
                      0.02 +
                      (hatVBrim1 - hatVBrim0 - 0.02) * (j + 1) / 2;
              bothSides(
                b,
                [rows[j][0], rows[j][1], rows[j + 1][1], rows[j + 1][0]],
                [
                  Tex.extra.at(0.04, v0),
                  Tex.extra.at(0.28, v0),
                  Tex.extra.at(0.28, v1),
                  Tex.extra.at(0.04, v1),
                ],
              );
            }
          },
        );
      }(),
  ];
}

/// Satin: flat colour, one hard sheen across the crown and a second
/// lower down, the seam from the brow over the top, a stitched edge.
void _paintDurag(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final sheen = mixColor(c.hat, _white, 0.55),
      soft = mixColor(c.hat, _white, 0.22);
  p.fill(c.hat);
  p.tint(0, 0, w, band, c.hatShade, (x, y) => y / band - 0.45, max: 0.7);
  // The sheen: broken, slanting bars of light (satin, not knit).
  for (var x = 0.0; x < w; x += 1) {
    final wave = math.sin(x / w * 2 * math.pi * 3) * 1.4;
    p.rect(x, band * 0.2 + wave, x + 1, band * 0.3 + wave, soft);
    if ((x ~/ 5).isEven) {
      p.rect(x, band * 0.22 + wave, x + 1, band * 0.27 + wave, sheen);
    }
    p.rect(x, band * 0.62 - wave, x + 1, band * 0.66 - wave, soft);
  }
  paintSideShade(p, hatFront, 0, band, c.hatShade, max: 0.7);
  // The seam, front and back; the stitched edge.
  for (final u in [hatFront, (hatFront + 0.5) % 1]) {
    p.rect(u * w - 0.5, 0, u * w + 0.5, band, c.hatShade);
    p.rect(u * w + 0.5, 0, u * w + 1.3, band * 0.5, soft);
  }
  p.rect(0, band - 2.4, w, band, c.hatShade);
  p.rect(0, band - 2.4, w, band - 1.6, c.hatAccent);
  // The flap, the knot and the ties: plain satin, a line of light.
  p.rect(0, band, w, h, c.hat);
  p.rect(0, band, w, band + 1, c.hatShade);
  p.rect(0, (hatVBrim0 + 0.06) * h, w, (hatVBrim0 + 0.1) * h, soft);
  p.rect(0, hatVBrim1 * h - 1.5, w, hatVBrim1 * h, c.hatShade);
}

const hatDurag = AccessoryPart(
  id: 'hat_durag',
  slot: PartSlot.head,
  label: 'Durag',
  build: _buildDurag,
  paint: _paintDurag,
  hatLine: _duragLine,
  movers: _duragMovers,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Black satin', {
      ColorChannel.hat: 0xFF1E1E26,
      ColorChannel.hatAccent: 0xFF4A4A5A,
    }),
    Colorway('Royal purple', {
      ColorChannel.hat: 0xFF6A2CC0,
      ColorChannel.hatAccent: 0xFFE8B83C,
    }),
    Colorway('Wave blue', {
      ColorChannel.hat: 0xFF1E5CE0,
      ColorChannel.hatAccent: 0xFF9CE8FF,
    }),
    Colorway('Gold lamé', {
      ColorChannel.hat: 0xFFE0A82C,
      ColorChannel.hatAccent: 0xFF7A3CD8,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_bandana_tied

const _bandanaLine = HatLine(0.74, tilt: 0.2, pad: 0.03);

/// Where the bandana's knot is: at the back of its edge.
Vector3 _knot(FacetSpec s) {
  final hh = s.head.height;
  final (_, _, bk) = headOutline(s, 0.6);
  final z = -(bk + 0.07 * hh);
  return Vector3(0, s.chinY + 0.74 * hh + _bandanaLine.tilt * z, z);
}

/// A bandana tied over the head: folded across the brow, knotted behind,
/// its two tails hanging.
void _buildBandana(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _bandanaLine.tilt;
  final fold0 = h.ring(0.74, 1, 0.045, tilt: t);
  final fold1 = h.ring(0.84, 1, 0.045, tilt: t);
  final mid = h.ring(1.0, 0.86, 0.03, tilt: t * 0.8);
  final top = h.ring(1.08, 0.45, 0.03, tilt: t * 0.6);
  b.tube(
    [fold0, fold1, mid, top],
    Tex.extra,
    [hatVBand, 0.5, 0.2, 0.04],
    capEnd: true,
  );
  // The knot: a little lump.
  final k = _knot(s), r = 0.065 * hh;
  final eq = [
    for (final (dx, dy) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)])
      b.vert(k + Vector3(dx * r, dy * r * 0.8, 0), hatWt),
  ];
  final out = b.vert(k + Vector3(0, 0, -r * 0.9), hatWt);
  for (var i = 0; i < 4; i++) {
    b.polyFacing(
      [eq[i], eq[(i + 1) % 4], out],
      [
        Tex.extra.at(0.9, hatVBrim0 + 0.02),
        Tex.extra.at(0.98, hatVBrim0 + 0.02),
        Tex.extra.at(0.94, hatVBrim1),
      ],
      k + Vector3(0, 0, r),
    );
  }
}

List<FacetMover> _bandanaMovers(FacetSpec s) {
  final hh = s.head.height;
  final k = _knot(s);
  return [
    for (final (i, side) in [1.0, -1.0].indexed)
      () {
        final dir = Vector3(side * 0.35, -1, -0.3).normalized();
        final len = (0.34 - i * 0.05) * hh;
        return FacetMover(
          name: 'bandanaTail${i == 0 ? 'L' : 'R'}',
          pivot: k,
          axis: dir,
          kind: MoverKind.spring,
          rate: 1.9,
          length: len,
          phase: i * 0.4,
          build: (b) {
            // A tapering tail of cloth.
            final across = Vector3(1, 0.3 * side, 0).normalized();
            final end = k + dir * len;
            final q = [
              b.vert(k - across * (0.03 * hh), hatWt),
              b.vert(k + across * (0.03 * hh), hatWt),
              b.vert(end + across * (0.075 * hh), hatWt),
              b.vert(end - across * (0.06 * hh) + dir * (0.05 * hh), hatWt),
            ];
            b.poly(q, [
              Tex.extra.at(0.05, hatVBrim0 + 0.02),
              Tex.extra.at(0.25, hatVBrim0 + 0.02),
              Tex.extra.at(0.3, hatVBrim1),
              Tex.extra.at(0.0, hatVBrim1),
            ]);
          },
        );
      }(),
  ];
}

void _paintBandana(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  final a = c.hatAccent;
  p.fill(c.hat);
  // The print (our own): rows of dots and little diamonds, a border.
  void motif(double x0, double y0, double x1, double y1) {
    for (var y = y0 + 2; y < y1 - 1; y += 5) {
      final shift = ((y - y0) / 5).floor().isEven ? 0.0 : 3.0;
      for (var x = x0 + shift; x < x1; x += 6) {
        p.poly([(x, y - 1.4), (x + 1.4, y), (x, y + 1.4), (x - 1.4, y)], a);
        p.rect(x + 2.6, y - 0.5, x + 3.6, y + 0.5, a);
      }
    }
  }

  motif(0, 0, w, h * 0.5);
  paintSideShade(p, hatFront, 0, h * hatVBrim1, c.hatShade);
  p.tint(0, 0, w, 5, c.hatShade, (x, y) => 1 - y / 5, max: 0.6);
  // The fold across the brow: a border of two lines, a shadow above it.
  final fold = h * 0.5;
  p.rect(0, fold - 0.8, w, fold, c.hatShade);
  p.rect(0, fold, w, band + 1, mixColor(c.hat, _white, 0.1));
  p.rect(0, fold + 1.2, w, fold + 2, a);
  p.rect(0, band - 2, w, band - 1.2, a);
  for (var x = 1.5; x < w; x += 4) {
    p.rect(x, fold + 2.8, x + 1.2, fold + 4, a);
  }
  paintSideShade(p, hatFront, fold, band + 1, c.hatShade, max: 0.8);
  // The tails and the knot.
  final y0 = hatVBrim0 * h;
  p.rect(0, y0, w, h, c.hat);
  motif(0, y0, w * 0.4, h * hatVBrim1);
  p.rect(0, h * hatVBrim1 - 1.4, w * 0.4, h * hatVBrim1 - 0.6, a);
  p.rect(w * 0.86, y0, w, h * hatVBrim1 + 1, c.hatShade);
  p.rect(w * 0.9, y0 + 1, w * 0.96, y0 + 2, mixColor(c.hat, _white, 0.3));
}

final hatBandanaTied = AccessoryPart(
  id: 'hat_bandana_tied',
  slot: PartSlot.head,
  label: 'Tied bandana',
  build: _buildBandana,
  paint: _paintBandana,
  movers: _bandanaMovers,
  hatLine: _bandanaLine,
  channels: const [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: const [
    Colorway('Red', {
      ColorChannel.hat: 0xFFC42B2B,
      ColorChannel.hatAccent: 0xFFF4F2EA,
    }),
    Colorway('Navy', {
      ColorChannel.hat: 0xFF1F2F5E,
      ColorChannel.hatAccent: 0xFFF0F0F0,
    }),
    Colorway('Black', {
      ColorChannel.hat: 0xFF22222A,
      ColorChannel.hatAccent: 0xFFC0C4CC,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_beanie_cat_ears

/// A cuffed beanie with two cat ears knitted on top.
void _buildCatBeanie(FacetBuilder b, FacetSpec s) {
  buildBeanie(b, s);
  final hh = s.head.height;
  final (w, _, _) = headOutline(s, 0.6);
  for (final side in [1.0, -1.0]) {
    // Each ear: a pointed tent, its inside facing front.
    final foot = Vector3(side * w * 0.62, s.chinY + 1.0 * hh, 0.02 * hh);
    final out = Vector3(side * 0.34, 1, 0).normalized();
    final across = Vector3(side * 0.94, -0.34 * side * side, 0)..normalize();
    final a = b.vert(
      foot - across * (0.2 * hh) + Vector3(0, 0.02 * hh, 0),
      hatWt,
    );
    final c = b.vert(
      foot + across * (0.18 * hh) - Vector3(0, 0.07 * hh, 0),
      hatWt,
    );
    final tip = b.vert(foot + out * (0.38 * hh), hatWt);
    final back = b.vert(foot - Vector3(0, 0.04 * hh, 0.16 * hh), hatWt);
    final inside = foot + Vector3(0, 0, -0.05 * hh);
    // The front: the pink inside of the ear, in a knit border.
    b.polyFacing(
      [a, c, tip],
      [
        Tex.extra.at(0.86, 0.035),
        Tex.extra.at(0.99, 0.035),
        Tex.extra.at(0.925, 0.0),
      ],
      inside,
    );
    for (final (p, q) in [(a, back), (back, c)]) {
      b.polyFacing(
        [p, q, tip],
        [
          Tex.extra.at(0.3, 0.6),
          Tex.extra.at(0.4, 0.6),
          Tex.extra.at(0.35, 0.42),
        ],
        inside,
      );
    }
  }
}

void _paintCatBeanie(Painter p, FacetSpec s) {
  paintBeanie(p, s);
  final c = s.palette;
  // The inside of the ears (a corner the crown never reaches).
  p.rect(p.w * 0.84, 0, p.w, 1.5, c.hat);
  p.rect(p.w * 0.87, 0, p.w * 0.98, 1.5, c.hatTrim);
}

const hatBeanieCatEars = AccessoryPart(
  id: 'hat_beanie_cat_ears',
  slot: PartSlot.head,
  label: 'Cat-ear beanie',
  build: _buildCatBeanie,
  paint: _paintCatBeanie,
  hatLine: beanieLine,
  defaultFinish: FabricFinish.redraw,
  channels: [ColorChannel.hat, ColorChannel.hatAccent, ColorChannel.hatTrim],
  colorways: [
    Colorway('Black, pink ears', {
      ColorChannel.hat: 0xFF25252C,
      ColorChannel.hatAccent: 0xFFF27AA8,
      ColorChannel.hatTrim: 0xFFF27AA8,
    }),
    Colorway('Lilac, cream ears', {
      ColorChannel.hat: 0xFFB9A2DD,
      ColorChannel.hatAccent: 0xFF5A3B82,
      ColorChannel.hatTrim: 0xFFF1E6CF,
    }),
    Colorway('Orange tabby', {
      ColorChannel.hat: 0xFFF07A25,
      ColorChannel.hatAccent: 0xFFF1E6CF,
      ColorChannel.hatTrim: 0xFFF2A6C0,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_rat_ears

/// Rat ears (a nod to Rat Quest; our own design): a band over the head
/// with two big round ears, pink inside.
void _buildRatEars(FacetBuilder b, FacetSpec s) {
  _buildAntennae(b, s);
  final hh = s.head.height;
  for (final deg in [38.0, -38.0]) {
    final (foot, out) = _onBand(s, deg);
    final r = 0.21 * hh;
    final c = foot + out * (r * 0.8);
    // A disc facing front, cupped a little toward the middle.
    final side = Vector3(out.y, -out.x, 0);
    final rim = [
      for (var k = 0; k < 8; k++)
        () {
          final a = 2 * math.pi * (k + 0.5) / 8;
          return b.vert(
            c +
                out * (math.cos(a) * r) +
                side * (math.sin(a) * r * 0.92) +
                Vector3(0, 0, 0.03 * hh * math.cos(a)),
            hatWt,
          );
        }(),
    ];
    (double, double) tx(int k, double v0, double v1) {
      final a = 2 * math.pi * (k + 0.5) / 8;
      return Tex.extra.at(
        0.14 + math.sin(a) * 0.115,
        (v0 + v1) / 2 - math.cos(a) * (v1 - v0) / 2,
      );
    }

    // Front: the inside of the ear. Back: plain fur.
    b.polyFacing(rim, [
      for (var k = 0; k < 8; k++) tx(k, hatVBrim0, hatVBrim1 + 0.02),
    ], c - Vector3(0, 0, 1));
    b.polyFacing(rim, [
      for (var k = 0; k < 8; k++) Tex.extra.at(0.6 + 0.02 * k, 0.3),
    ], c + Vector3(0, 0, 1));
  }
}

void _paintRatEars(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  // The band, in fur.
  p.rect(0, 0, w, hatVBand * h + 1, c.hat);
  p.shape(
    0,
    0,
    w,
    hatVBand * h + 1,
    (x, y) => (x.floor() * 3 + y.floor() * 5) % 7 == 0,
    c.hatShade,
    opacity: 0.6,
  );
  p.rect(0, h * 0.14, w, h * 0.2, mixColor(c.hat, _white, 0.3), opacity: 0.5);
  // An ear: a fur rim round a pink inside, shaded low.
  final y0 = hatVBrim0 * h, y1 = (hatVBrim1 + 0.02) * h;
  p.rect(0, y0, w * 0.3, y1 + 0.5, c.hat);
  final cx = w * 0.14, cy = (y0 + y1) / 2, r = (y1 - y0) / 2;
  p.ellipse(cx, cy, r * 1.6, r, c.hat);
  p.ellipse(cx, cy + 0.3, r * 1.6 - 1.6, r - 1.1, c.hatAccent);
  p.ellipse(cx, cy + 1.6, r * 1.1, r * 0.45, c.hatAccentShade, opacity: 0.5);
  p.rect(
    cx - 3,
    cy - r + 1.6,
    cx - 1,
    cy - r + 2.4,
    mixColor(c.hatAccent, _white, 0.6),
  );
  p.rect(0, h * 0.89, w, h, c.hatShade);
}

final hatRatEars = AccessoryPart(
  id: 'hat_rat_ears',
  slot: PartSlot.head,
  label: 'Rat ears',
  build: _buildRatEars,
  paint: _paintRatEars,
  pressHair: _pressUnderBand,
  channels: const [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: const [
    // (The hero rat's own fur and ears, from Rat Quest.)
    Colorway('Quest brown', {
      ColorChannel.hat: 0xFF9A8166,
      ColorChannel.hatAccent: 0xFFD8908A,
    }),
    Colorway('Grey', {
      ColorChannel.hat: 0xFF8D93A0,
      ColorChannel.hatAccent: 0xFFF2A6C0,
    }),
    Colorway('White', {
      ColorChannel.hat: 0xFFF2F0E8,
      ColorChannel.hatAccent: 0xFFF27AA8,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_crown_king

const _crownLine = HatLine(0.92, tilt: 0.03, pad: 0.0);

/// A king's crown: a tall gold band rising to eight points, jewels round
/// it, a velvet cap inside.
void _buildCrown(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final hh = s.head.height;
  final t = _crownLine.tilt;
  final foot = h.ring(0.92, 0.8, 0, tilt: t, square: 0);
  final brow = h.ring(1.16, 0.86, 0, tilt: t, square: 0);
  final tips = h.ring(1.42, 0.98, 0, tilt: t, square: 0);
  final c = h.centre + Vector3(0, 0.3 * hh, 0);
  for (var k = 0; k < 8; k++) {
    final k1 = (k + 1) % 8;
    final u0 = k / 8, u1 = (k + 1) / 8;
    // The band, then a point over each of its sides; all seen from
    // inside too.
    bothSides(
      b,
      [foot[k], foot[k1], brow[k1], brow[k]],
      [
        Tex.extra.at(u0, hatVBand),
        Tex.extra.at(u1, hatVBand),
        Tex.extra.at(u1, 0.28),
        Tex.extra.at(u0, 0.28),
      ],
    );
    final tip = b.vert((b.pos(tips[k]) + b.pos(tips[k1])) / 2.0, hatWt);
    bothSides(
      b,
      [brow[k], brow[k1], tip],
      [
        Tex.extra.at(u0, 0.28),
        Tex.extra.at(u1, 0.28),
        Tex.extra.at((u0 + u1) / 2, 0.02),
      ],
    );
  }
  // The velvet cap.
  final top = b.vert(c, hatWt);
  for (var k = 0; k < 8; k++) {
    b.polyFacing(
      [brow[k], brow[(k + 1) % 8], top],
      [
        Tex.extra.at(k / 8, hatVBrim1),
        Tex.extra.at((k + 1) / 8, hatVBrim1),
        Tex.extra.at((k + 0.5) / 8, hatVBrim0),
      ],
      h.centre,
    );
  }
}

void _paintCrown(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h, brow = 0.28 * h;
  final gold = c.hat, glint = mixColor(c.hat, _white, 0.6);
  p.fill(gold);
  paintSideShade(p, hatFront, 0, band + 1, c.hatShade);
  // Each point: lit down one edge, a pearl at its tip.
  for (var i = 0; i < 8; i++) {
    final x = i * w / 8;
    p.line(x + 1, brow, x + 4, 1.5, glint);
    p.rect(x + 3.2, 0, x + 4.8, 1.6, _white);
  }
  // The band: two rims, and a jewel on each side, by turns.
  p.rect(0, brow, w, brow + 1, c.hatShade);
  p.rect(0, brow + 1, w, brow + 2, glint);
  p.rect(0, band - 2.2, w, band - 1.2, glint);
  p.rect(0, band - 1.2, w, band + 1, c.hatShade);
  for (var i = 0; i < 8; i++) {
    final x = (i + 0.5) * w / 8, y = (brow + band) / 2 + 0.4;
    final gem = i.isEven ? c.hatAccent : c.hatTrim;
    p.poly([(x, y - 3), (x + 2.4, y), (x, y + 3), (x - 2.4, y)], c.hatShade);
    p.poly([(x, y - 2.2), (x + 1.7, y), (x, y + 2.2), (x - 1.7, y)], gem);
    p.rect(x - 0.9, y - 1.2, x, y - 0.3, _white);
  }
  // The velvet inside.
  final y0 = hatVBrim0 * h;
  p.rect(0, y0, w, h, c.hatAccent);
  p.tint(
    0,
    y0,
    w,
    h * hatVBrim1 + 1,
    c.hatAccentShade,
    (x, y) => (y - y0) / 8,
    max: 0.7,
  );
}

const hatCrownKing = AccessoryPart(
  id: 'hat_crown_king',
  slot: PartSlot.head,
  label: "King's crown",
  build: _buildCrown,
  paint: _paintCrown,
  hatLine: _crownLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent, ColorChannel.hatTrim],
  colorways: [
    Colorway('Gold, ruby and sapphire', {
      ColorChannel.hat: 0xFFE8B830,
      ColorChannel.hatAccent: 0xFFB0222E,
      ColorChannel.hatTrim: 0xFF2F5FC4,
    }),
    Colorway('Silver, emerald and amethyst', {
      ColorChannel.hat: 0xFFC8CCD6,
      ColorChannel.hatAccent: 0xFF1F6B52,
      ColorChannel.hatTrim: 0xFF7A3FB8,
    }),
  ],
);

// ---------------------------------------------------------------------------
// hat_tiara_queen

/// Where the tiara lies: across the hairline, from behind one ear over
/// the brow to behind the other (head heights above the chin at the
/// middle of the head, the slope that lifts its front, and how far off
/// the skull).
const _tiaraY = 0.9, _tiaraTilt = -0.28, _tiaraPad = 0.085;

/// Hair in the tiara's way is tucked under it.
Vector3 _pressUnderTiara(FacetSpec s, Vector3 p) {
  final hh = s.head.height;
  if (p.z < -0.05 * hh) return p;
  final line = s.chinY + _tiaraY * hh + _tiaraTilt * p.z;
  if ((p.y - line).abs() > 0.09 * hh) return p;
  final (w, f, _) = headOutline(s, 0.6);
  final rx = w + (_tiaraPad - 0.02) * hh, rz = f + (_tiaraPad - 0.02) * hh;
  final d = math.sqrt(p.x * p.x / (rx * rx) + p.z * p.z / (rz * rz));
  return d <= 1 ? p : Vector3(p.x / d, p.y, p.z / d);
}

/// A queen's tiara: a fine band across the hairline, rising over the
/// brow to three slender arches with a drop jewel in each.
void _buildTiara(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final foot = h.ring(_tiaraY, 1, _tiaraPad, tilt: _tiaraTilt, square: 0);
  final rim = h.ring(_tiaraY + 0.03, 1, _tiaraPad, tilt: _tiaraTilt, square: 0);
  final arch = h.ring(
    _tiaraY + 0.085,
    1.0,
    _tiaraPad,
    tilt: _tiaraTilt,
    square: 0,
  );
  final peak = h.ring(
    _tiaraY + 0.14,
    1.0,
    _tiaraPad,
    tilt: _tiaraTilt,
    square: 0,
  );
  // (Only its front: from the side of the head round the brow.)
  for (var k = 1; k < 6; k++) {
    final k1 = k + 1;
    final u0 = k / 8, u1 = (k + 1) / 8;
    bothSides(
      b,
      [foot[k], foot[k1], rim[k1], rim[k]],
      [
        Tex.extra.at(u0, hatVBand),
        Tex.extra.at(u1, hatVBand),
        Tex.extra.at(u1, 0.5),
        Tex.extra.at(u0, 0.5),
      ],
    );
    if (k < 2 || k > 4) continue;
    // (Slender points: each stands on the middle of its span only.)
    final from = k == 3 ? peak : arch;
    final a = b.pos(rim[k]), c = b.pos(rim[k1]);
    final tip = b.vert((b.pos(from[k]) + b.pos(from[k1])) / 2.0, hatWt);
    bothSides(
      b,
      [b.vert(a + (c - a) * 0.3, hatWt), b.vert(a + (c - a) * 0.7, hatWt), tip],
      [
        Tex.extra.at(u0 + (u1 - u0) * 0.3, 0.5),
        Tex.extra.at(u0 + (u1 - u0) * 0.7, 0.5),
        Tex.extra.at((u0 + u1) / 2, 0.02),
      ],
    );
  }
}

void _paintTiara(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final band = hatVBand * h, rim = 0.5 * h;
  final glint = mixColor(c.hat, _white, 0.7);
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, band + 1, c.hatShade);
  // The circlet: a bright wire, set with tiny stones all round.
  p.rect(0, rim, w, rim + 1, glint);
  p.rect(0, band - 1, w, band + 1, c.hatShade);
  for (var x = 2.0; x < w; x += 4) {
    p.rect(x, rim + 1.6, x + 1, rim + 2.6, c.hatTrim);
  }
  // Each arch: a fine outline, a drop jewel hanging in it.
  for (final k in [2, 3, 4]) {
    final x0 = k * w / 8, x1 = (k + 1) * w / 8, cx = (x0 + x1) / 2;
    p.line(x0 + 0.5, rim, cx, 1, glint);
    p.line(x1 - 0.5, rim, cx, 1, c.hatShade);
    final y = rim - (k == 3 ? 8 : 6);
    p.ellipse(cx, y, 1.7, 2.3, c.hatShade);
    p.ellipse(cx, y, 1.2, 1.8, k == 3 ? c.hatAccent : c.hatTrim);
    p.rect(cx - 0.8, y - 1.2, cx, y - 0.4, _white);
    p.rect(cx - 0.6, 0, cx + 0.6, 1.4, _white);
  }
}

const hatTiaraQueen = AccessoryPart(
  id: 'hat_tiara_queen',
  slot: PartSlot.head,
  label: "Queen's tiara",
  build: _buildTiara,
  paint: _paintTiara,
  pressHair: _pressUnderTiara,
  channels: [ColorChannel.hat, ColorChannel.hatAccent, ColorChannel.hatTrim],
  colorways: [
    Colorway('Silver, sapphire', {
      ColorChannel.hat: 0xFFD0D4DC,
      ColorChannel.hatAccent: 0xFF2F5FC4,
      ColorChannel.hatTrim: 0xFF9CC7E8,
    }),
    Colorway('Gold, ruby', {
      ColorChannel.hat: 0xFFE8B830,
      ColorChannel.hatAccent: 0xFFB0222E,
      ColorChannel.hatTrim: 0xFFF2A6C0,
    }),
    Colorway('Rose gold, pearl', {
      ColorChannel.hat: 0xFFE0A088,
      ColorChannel.hatAccent: 0xFFF4F2EA,
      ColorChannel.hatTrim: 0xFFF4F2EA,
    }),
  ],
);

/// The fun hats.
final List<FacetPart> funHats = [
  hatPropellerBeanie,
  hatAntennae,
  hatTop,
  hatDunceCone,
  hatHatter,
  hatFedora,
  hatWizard,
  hatUfo,
  hatHalo,
  hatSkullCap,
  hatDurag,
  hatBandanaTied,
  hatBeanieCatEars,
  hatRatEars,
  hatCrownKing,
  hatTiaraQueen,
];
