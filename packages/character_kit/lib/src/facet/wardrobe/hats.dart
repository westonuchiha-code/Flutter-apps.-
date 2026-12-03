import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import '../body.dart';
import '../mesh.dart';
import '../paint.dart';
import '../painter.dart';
import '../parts.dart';
import '../spec.dart';
import 'fabric.dart';
import 'patterns.dart';

const _white = 0xFFFFFFFF;
const hatWt = Wt(FJ.head);

/// Hats (the head slot). Each is a few rings round the head's own
/// outline, on the head joint, painted in [Tex.extra]: the crown wraps
/// the picture's top (the middle of the front at [hatFront] across it),
/// then a brim's top, then its under side.
const hatFront = 0.5 - 0.5 / 8;

/// Rows of the hat picture (0..1 down it).
const hatVBand = 0.62, hatVBrim0 = 0.64, hatVBrim1 = 0.86, hatVUnder = 0.94;

class HatBuilder {
  HatBuilder(this.b, this.s, {this.turned = false});
  final FacetBuilder b;
  final FacetSpec s;

  /// Worn back to front.
  final bool turned;
  double get hh => s.head.height;

  Vector3 _place(Vector3 p, double tilt) {
    final q = turned ? Vector3(-p.x, p.y, -p.z) : p;
    return Vector3(q.x, q.y + tilt * q.z, q.z);
  }

  /// A ring [y] head heights above the chin: the head's outline (with
  /// [extra] head heights of padding) times [k]. [tilt] lifts the front.
  List<int> ring(
    double y,
    double k,
    double extra, {
    double tilt = 0,
    double square = 0.15,
  }) {
    final (w, f, bk) = headOutline(s, 0.6);
    final e = extra * hh;
    return [
      for (final p in ringPoints(
        Vector3(0, s.chinY + y * hh, 0),
        8,
        (w + e) * k,
        ((turned ? bk : f) + e) * k,
        ((turned ? f : bk) + e) * k,
        square: square,
      ))
        b.vert(_place(p, tilt), hatWt),
    ];
  }

  Vector3 get centre => Vector3(0, s.chinY + 0.8 * hh, 0);

  /// A brim all round, from [band] out to [edge]: its top and its under
  /// side.
  void brim(List<int> band, List<int> edge) {
    const rect = Tex.extra;
    for (var k = 0; k < 8; k++) {
      final k1 = (k + 1) % 8;
      final u0 = k / 8, u1 = (k + 1) / 8;
      final q = [band[k], band[k1], edge[k1], edge[k]];
      b.polyFacing(q, [
        rect.at(u0, hatVBrim0),
        rect.at(u1, hatVBrim0),
        rect.at(u1, hatVBrim1),
        rect.at(u0, hatVBrim1),
      ], centre - Vector3(0, 0.6 * hh, 0));
      b.polyFacing(q, [
        for (final _ in q) rect.at((u0 + u1) / 2, hatVUnder),
      ], centre + Vector3(0, 0.6 * hh, 0));
    }
  }
}

// ---------------------------------------------------------------------------
// hat_bucket_soft

const _bucketLine = HatLine(0.8, tilt: 0.04, pad: 0.04);

/// A soft bucket hat: a low crown, and a brim that droops all round, worn
/// level and low over the brow.
void _buildBucket(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final t = _bucketLine.tilt;
  final band = h.ring(0.8, 1, 0.045, tilt: t);
  final crown = h.ring(1.0, 0.9, 0.045, tilt: t);
  final top = h.ring(1.09, 0.62, 0.045, tilt: t);
  // (Unstructured: the brim hangs, a little lower at the sides.)
  final edge = h.ring(0.69, 1.46, 0.045, tilt: t + 0.04, square: 0.05);
  b.tube([band, crown, top], Tex.extra, [hatVBand, 0.24, 0.04], capEnd: true);
  h.brim(band, edge);
}

void paintCrownBase(Painter p, FacetPalette c, {int panels = 6}) {
  final w = p.w, h = p.h;
  final band = hatVBand * h;
  p.fill(c.hat);
  paintSideShade(p, hatFront, 0, h * hatVBrim1, c.hatShade);
  // Panels meeting at the top, a seam between each two.
  for (var i = 0; i < panels; i++) {
    final x = (hatFront * w + (i + 0.5) * w / panels) % w;
    p.rect(x - 0.5, 0, x + 0.5, band, c.hatShade);
    p.rect(
      x + 0.5,
      1,
      x + 1.3,
      band,
      mixColor(c.hat, _white, 0.3),
      opacity: 0.5,
    );
  }
  // Light on the crown's shoulder; eyelets at the sides.
  p.rect(0, h * 0.2, w, h * 0.27, mixColor(c.hat, _white, 0.35), opacity: 0.5);
  for (final side in [-1.0, 1.0]) {
    for (final dx in [-1.6, 1.6]) {
      final x = (hatFront + side * 0.25) * w + dx;
      paintWrapped(p, (o) {
        p.rect(o + x - 0.6, h * 0.36, o + x + 0.6, h * 0.36 + 1.2, c.line);
      });
    }
  }
}

void _paintBucket(Painter p, FacetSpec s) => _paintBucketWith(p, s, null);

/// 山川 ("mountains and rivers"), five dots square each: the embroidered
/// bucket hat's own words.
const _yamaKawa = [
  ['..#..', '..#..', '#.#.#', '#.#.#', '#####'],
  ['#.#.#', '#.#.#', '#.#.#', '#.#.#', '#...#'],
];

void _paintBucketScript(Painter p, FacetSpec s) =>
    _paintBucketWith(p, s, _yamaKawa);

/// Two struck-out eyes and a w of a nose (Owner Art: the sprayed face).
const _xEyes = [
  ['#...#', '.#.#.', '..#..', '.#.#.', '#...#'],
  ['.....', '#.#.#', '#.#.#', '.#.#.', '.....'],
  ['#...#', '.#.#.', '..#..', '.#.#.', '#...#'],
];

void _paintBucketXEyes(Painter p, FacetSpec s) =>
    _paintBucketWith(p, s, _xEyes);

/// The bucket hat's picture: a woven label on its front, or [script]
/// embroidered there, big, one sign beside the next, a stitched rule
/// under them.
void _paintBucketWith(Painter p, FacetSpec s, List<List<String>>? script) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final fx = hatFront * w, band = hatVBand * h;
  paintCrownBase(p, c);
  denimSpeckle(p, 0, 0, w, h * 0.9, mixColor(c.hat, _white, 0.4));
  if (script != null) {
    final wide = script.length * 6 - 1.0;
    // (The crown's texels are wider than they are tall: a sign's dots
    // are a texel wide and one and a half tall.)
    final x0 = (fx - wide / 2).roundToDouble(), y0 = band - 10.5;
    for (final (n, sign) in script.indexed) {
      for (final (y, row) in sign.indexed) {
        for (var x = 0; x < row.length; x++) {
          if (row[x] != '#') continue;
          final px = x0 + n * 6 + x, py = y0 + y * 1.5;
          p.rect(px, py, px + 1, py + 1.5, c.hatAccent);
        }
      }
    }
    paintStitch(p, x0 - 1, y0 + 8.4, x0 + wide + 1, y0 + 8.4, c.hatAccent);
    _bucketBrim(p, c, band);
    return;
  }
  // A woven label on the front.
  p.rect(
    fx - 3.4,
    band - 9.5,
    fx + 3.4,
    band - 4.5,
    mixColor(c.hatAccent, _white, 0.85),
  );
  p.rect(fx - 2.6, band - 8.7, fx + 2.6, band - 5.3, c.hatAccent);
  p.rect(
    fx - 1.6,
    band - 7.5,
    fx + 1.6,
    band - 6.5,
    mixColor(c.hatAccent, _white, 0.85),
  );
  _bucketBrim(p, c, band);
}

/// The bucket hat's brim: where it is sewn on, the rows of stitching
/// round it, its under side.
void _bucketBrim(Painter p, FacetPalette c, double band) {
  final w = p.w, h = p.h;
  // Where the brim is sewn on; rows of stitching round the brim.
  p.rect(0, band - 1, w, band + 0.4, c.hatShade);
  paintCast(p, band + 0.4, 3, c.hatShade, max: 0.6);
  for (final v in [0.71, 0.77, 0.83]) {
    paintStitch(p, 0, v * h, w, v * h, c.hatShade, on: 1.5);
  }
  p.rect(
    0,
    h * hatVBrim1 - 0.8,
    w,
    h * hatVBrim1,
    mixColor(c.hat, _white, 0.3),
  );
  // The under side, in shadow.
  // The under side: the cloth again, a shade down (not a dark hole).
  p.rect(0, h * hatVBrim1, w, h, mixColor(c.hat, c.hatShade, 0.6));
}

/// `hat_bucket_script`: the bucket hat with two signs embroidered big on
/// its front in the accent colour (山川, our own words).
const hatBucketScript = AccessoryPart(
  id: 'hat_bucket_script',
  slot: PartSlot.head,
  label: 'Bucket hat, embroidered',
  build: _buildBucket,
  paint: _paintBucketScript,
  hatLine: _bucketLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Black, white thread', {
      ColorChannel.hat: 0xFF22222A,
      ColorChannel.hatAccent: 0xFFF4F2EA,
    }),
    Colorway('Cobalt, lemon thread', {
      ColorChannel.hat: 0xFF2440D0,
      ColorChannel.hatAccent: 0xFFF2E03A,
    }),
    Colorway('Tangerine, violet thread', {
      ColorChannel.hat: 0xFFFF8A2A,
      ColorChannel.hatAccent: 0xFF5A2AC8,
    }),
    Colorway('Mint, hot pink thread', {
      ColorChannel.hat: 0xFF8FE8C4,
      ColorChannel.hatAccent: 0xFFFF3E9A,
    }),
  ],
);

/// `hat_bucket_x_eyes`: the bucket hat with the sprayed face's two
/// struck-out eyes and its w of a nose embroidered on the front (Owner
/// Art).
const hatBucketXEyes = AccessoryPart(
  id: 'hat_bucket_x_eyes',
  slot: PartSlot.head,
  label: 'Bucket hat, X eyes (Owner Art)',
  build: _buildBucket,
  paint: _paintBucketXEyes,
  hatLine: _bucketLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Spray yellow, black thread', {
      ColorChannel.hat: 0xFFF2DC3A,
      ColorChannel.hatAccent: 0xFF16141A,
    }),
    Colorway('Bubblegum, cobalt thread', {
      ColorChannel.hat: 0xFFFF7AC0,
      ColorChannel.hatAccent: 0xFF1C2FB0,
    }),
    Colorway('Black, lime thread', {
      ColorChannel.hat: 0xFF22222A,
      ColorChannel.hatAccent: 0xFFC8F03A,
    }),
    Colorway('Tangerine, cream thread', {
      ColorChannel.hat: 0xFFFF7A1E,
      ColorChannel.hatAccent: 0xFFF8F6EE,
    }),
  ],
);

const hatBucketSoft = AccessoryPart(
  id: 'hat_bucket_soft',
  slot: PartSlot.head,
  label: 'Bucket hat',
  build: _buildBucket,
  paint: _paintBucket,
  hatLine: _bucketLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('Denim', {ColorChannel.hat: 0xFF6C8EBF}),
    Colorway('Black', {ColorChannel.hat: 0xFF22222A}),
    Colorway('Red', {ColorChannel.hat: 0xFFC73A32}),
  ],
);

// ---------------------------------------------------------------------------
// hat_snapback_flat

const _capLine = HatLine(0.79, tilt: 0.1, pad: 0.04);
const _capLineTurned = HatLine(0.79, tilt: -0.04, pad: 0.04);

/// A flat-brim snapback: a tall, stiff front, a wide flat peak, a button
/// on top and a snap strap across an opening behind. [turned]: worn back
/// to front (the opening on the forehead, the peak over the nape).
void _cap(FacetBuilder b, FacetSpec s, {required bool turned}) {
  final h = HatBuilder(b, s, turned: turned);
  final hh = s.head.height;
  final t = (turned ? _capLineTurned : _capLine).tilt;
  final band = h.ring(0.79, 1, 0.045, tilt: t);
  final crown = h.ring(0.99, 0.95, 0.045, tilt: t, square: 0.25);
  final top = h.ring(1.12, 0.6, 0.045, tilt: t);
  b.tube([band, crown, top], Tex.extra, [hatVBand, 0.24, 0.04], capEnd: true);
  // The button.
  final mid = (b.pos(top[0]) + b.pos(top[4])) / 2.0;
  final tip = b.vert(mid + Vector3(0, 0.035 * hh, 0), hatWt);
  final foot = [
    for (final (dx, dz) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)])
      b.vert(mid + Vector3(dx * 0.05 * hh, 0.004 * hh, dz * 0.05 * hh), hatWt),
  ];
  for (var k = 0; k < 4; k++) {
    b.polyFacing(
      [foot[k], foot[(k + 1) % 4], tip],
      [for (var i = 0; i < 3; i++) Tex.extra.at(0.96, hatVBrim0 + 0.03)],
      mid - Vector3(0, 0.1 * hh, 0),
    );
  }
  // The peak: flat, from the front of the band (hat's own front: points 2
  // to 5), a little wider than the head and square at the corners.
  final at = [
    for (final k in [2, 3, 4, 5]) b.pos(band[k]),
  ];
  final sign = turned ? -1.0 : 1.0;
  final reach = 0.36 * hh, drop = (turned ? 0.12 : 0.09) * hh;
  Vector3 out(Vector3 from, double x, double z) =>
      Vector3(x, from.y - drop * z / reach, from.z + sign * z);
  final frontZ = sign * math.max(at[1].z * sign, at[2].z * sign);
  final half = at[0].x.abs() * 1.02;
  final outer = [
    out(Vector3(0, at[1].y, frontZ), -sign * half * 0.92, reach * 0.86),
    out(Vector3(0, at[1].y, frontZ), -sign * half * 0.55, reach),
    out(Vector3(0, at[2].y, frontZ), sign * half * 0.55, reach),
    out(Vector3(0, at[2].y, frontZ), sign * half * 0.92, reach * 0.86),
  ];
  final poly = [
    for (final k in [2, 3, 4, 5]) band[k],
    for (final p in outer.reversed) b.vert(p, hatWt),
  ];
  // Seen from above: across the picture by x, down the brim's rows by
  // how far out.
  (double, double) tx(int i, double v0, double v1) {
    final p = b.pos(i);
    final far = ((p.z - frontZ) * sign / reach).clamp(0.0, 1.0);
    return Tex.extra.at(
      (hatFront + p.x * sign / (half * 2) * 0.36).clamp(0.0, 1.0),
      v0 + (v1 - v0) * far,
    );
  }

  final c = h.centre;
  b.polyFacing(poly, [
    for (final i in poly) tx(i, hatVBrim0, hatVBrim1),
  ], c - Vector3(0, 0.7 * hh, 0));
  // The peak is a stiff board: an under side a little lower, and an edge
  // between the two round the outside.
  final thick = Vector3(0, -0.028 * hh, 0);
  final below = [for (final i in poly) b.vert(b.pos(i) + thick, hatWt)];
  b.polyFacing(below, [
    for (final i in poly) tx(i, 0.9, 0.99),
  ], c + Vector3(0, 0.7 * hh, 0));
  for (var k = 3; k < poly.length; k++) {
    final k1 = (k + 1) % poly.length;
    b.polyFacing(
      [poly[k], poly[k1], below[k1], below[k]],
      [
        tx(poly[k], hatVBrim1 - 0.03, hatVBrim1 - 0.03),
        tx(poly[k1], hatVBrim1 - 0.03, hatVBrim1 - 0.03),
        tx(poly[k1], hatVBrim1, hatVBrim1),
        tx(poly[k], hatVBrim1, hatVBrim1),
      ],
      (b.pos(poly[1]) + b.pos(poly[2])) / 2.0 + thick / 2.0,
    );
  }
}

void _buildCap(FacetBuilder b, FacetSpec s) => _cap(b, s, turned: false);
void _buildCapTurned(FacetBuilder b, FacetSpec s) => _cap(b, s, turned: true);

void _paintCap(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final fx = hatFront * w, bx = (hatFront + 0.5) * w, band = hatVBand * h;
  paintCrownBase(p, c);
  // The stiff front: two panels, a shade lighter.
  p.rect(fx - 10.5, 2, fx + 10.5, band, mixColor(c.hat, _white, 0.12));
  p.rect(fx - 0.4, 0, fx + 0.4, band, c.hatShade);
  paintSideShade(p, hatFront, 0, band, c.hatShade, width: 0.05, max: 0.7);
  // The badge (original): a crown under a star.
  final a = c.hatAccent, hi = mixColor(a, _white, 0.6);
  final by = band - 5;
  p.poly([
    (fx - 5, by - 6),
    (fx - 2.5, by - 3),
    (fx, by - 7),
    (fx + 2.5, by - 3),
    (fx + 5, by - 6),
    (fx + 4, by),
    (fx - 4, by),
  ], a);
  p.rect(fx - 4, by - 1.2, fx + 4, by, c.hatAccentShade);
  p.rect(fx - 3, by - 2.4, fx - 2, by - 1.4, hi);
  p.rect(fx + 2, by - 2.4, fx + 3, by - 1.4, hi);
  p.poly([
    (fx, by - 13),
    (fx + 1, by - 10.8),
    (fx + 3, by - 10.4),
    (fx + 1, by - 9.6),
    (fx, by - 7.8),
    (fx - 1, by - 9.6),
    (fx - 3, by - 10.4),
    (fx - 1, by - 10.8),
  ], hi);
  // Behind: the opening and the snap strap across it.
  paintWrapped(p, (o) {
    p.ellipse(o + bx, band, 5.5, 8, mixColor(c.hairShade, c.line, 0.5));
    p.rect(o + bx - 6.5, band - 4.4, o + bx + 6.5, band - 1.6, a);
    p.rect(
      o + bx - 6.5,
      band - 2.2,
      o + bx + 6.5,
      band - 1.6,
      c.hatAccentShade,
    );
    for (var x = -5.0; x <= 5; x += 2.5) {
      p.rect(o + bx + x - 0.5, band - 3.6, o + bx + x + 0.5, band - 2.6, hi);
    }
  });
  // The sweatband's edge.
  p.rect(0, band - 0.8, w, band + 0.4, c.hatShade);
  // The peak: its top in the accent colour, stitched; a green under side,
  // as caps had.
  p.rect(0, band + 0.4, w, h * hatVBrim1 + 1, a);
  p.rect(0, h * (hatVBrim1 - 0.03), w, h * hatVBrim1 + 1, c.hatAccentShade);
  for (final v in [0.7, 0.76, 0.82]) {
    paintStitch(p, 0, v * h, w, v * h, c.hatAccentShade, on: 1.5);
  }
  paintCast(p, band + 0.4, 2.5, c.hatAccentShade, max: 0.7);
  p.rect(0, h * 0.88, w, h, 0xFF2F7A52);
  p.rect(0, h * 0.88, w, h * 0.92, 0xFF1F5A3C);
  // The button.
  p.rect(w * 0.93, band + 0.4, w, band + 3, a);
}

const _capChannels = [ColorChannel.hat, ColorChannel.hatAccent];
const _capWays = [
  Colorway('Red', {
    ColorChannel.hat: 0xFFCF3030,
    ColorChannel.hatAccent: 0xFFF1E6CF,
  }),
  Colorway('Navy and gold', {
    ColorChannel.hat: 0xFF1D2A4F,
    ColorChannel.hatAccent: 0xFFD8A83A,
  }),
  Colorway('Royal and tangerine', {
    ColorChannel.hat: 0xFF2F5FC4,
    ColorChannel.hatAccent: 0xFFF07A25,
  }),
];

const hatSnapbackFlat = AccessoryPart(
  id: 'hat_snapback_flat',
  slot: PartSlot.head,
  label: 'Snapback',
  build: _buildCap,
  paint: _paintCap,
  hatLine: _capLine,
  channels: _capChannels,
  colorways: _capWays,
);

const hatSnapbackTurned = AccessoryPart(
  id: 'hat_snapback_flat_back',
  slot: PartSlot.head,
  label: 'Snapback, backwards',
  build: _buildCapTurned,
  paint: _paintCap,
  hatLine: _capLineTurned,
  channels: _capChannels,
  colorways: _capWays,
);

// ---------------------------------------------------------------------------
// hat_beanie_cuff

const beanieLine = HatLine(0.72, tilt: 0.16, pad: 0.035);

/// A knit beanie with a turned-up cuff, pulled down to the brows and the
/// tops of the ears.
void buildBeanie(FacetBuilder b, FacetSpec s) {
  final h = HatBuilder(b, s);
  final t = beanieLine.tilt;
  final cuff0 = h.ring(0.72, 1, 0.06, tilt: t);
  final cuff1 = h.ring(0.88, 0.99, 0.06, tilt: t);
  final dome0 = h.ring(0.885, 0.97, 0.035, tilt: t);
  final dome1 = h.ring(1.04, 0.84, 0.035, tilt: t * 0.8);
  final top = h.ring(1.12, 0.46, 0.035, tilt: t * 0.6);
  b.tube([cuff0, cuff1], Tex.extra, [0.98, 0.7]);
  b.tube([dome0, dome1, top], Tex.extra, [0.64, 0.3, 0.04], capEnd: true);
  // The cuff's top edge, turned in to the hat.
  b.tube([cuff1, dome0], Tex.extra, [0.69, 0.66]);
}

void paintBeanie(Painter p, FacetSpec s) {
  final c = s.palette;
  p.region(Tex.extra);
  final w = p.w, h = p.h;
  final fx = hatFront * w;
  final light = mixColor(c.hat, _white, 0.3);
  p.fill(c.hat);
  final cloth = clothOver(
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
  );
  // Ribs all the way up, gathered at the top.
  if (!cloth) ribKnit(p, 0, h, c.hatShade, max: 0.5);
  p.tint(0, 0, w, h * 0.2, c.hatShade, (x, y) => 1 - y / (h * 0.2), max: 0.6);
  p.rect(0, h * 0.26, w, h * 0.34, light, opacity: 0.5);
  paintSideShade(p, hatFront, 0, h, c.hatShade, max: 0.8);
  // The cuff: a shade lighter, its shadow on the hat above it.
  final cuff = h * 0.68;
  p.tint(0, cuff - 3, w, cuff, c.hatShade, (x, y) => (y - cuff + 3) / 3);
  p.rect(0, cuff, w, h, mixColor(c.hat, _white, 0.14));
  if (!clothOver(
    p,
    s,
    'head',
    'rib_upright',
    0,
    cuff,
    w,
    h,
    mixColor(c.hat, _white, 0.14),
    c.hatShade,
    light,
  )) {
    ribKnit(p, cuff, h, c.hatShade, max: 0.45);
  }
  p.rect(0, cuff, w, cuff + 0.9, light);
  paintSideShade(p, hatFront, cuff, h, c.hatShade, max: 0.7);
  p.rect(0, h - 1.2, w, h, c.hatShade);
  // A woven tag on the cuff.
  p.rect(fx + 5, cuff + 2.5, fx + 10, cuff + 7.5, c.hatAccent);
  p.rect(fx + 5, cuff + 6.6, fx + 10, cuff + 7.5, c.hatAccentShade);
  p.rect(
    fx + 6.4,
    cuff + 4,
    fx + 8.6,
    cuff + 5.4,
    mixColor(c.hatAccent, _white, 0.7),
  );
}

const hatBeanieCuff = AccessoryPart(
  // (Knit ribs drawn upright read better than painted ones.)
  defaultFinish: FabricFinish.redraw,
  id: 'hat_beanie_cuff',
  slot: PartSlot.head,
  label: 'Cuffed beanie',
  build: buildBeanie,
  paint: paintBeanie,
  hatLine: beanieLine,
  channels: [ColorChannel.hat, ColorChannel.hatAccent],
  colorways: [
    Colorway('White', {ColorChannel.hat: 0xFFEDEDEA}),
    Colorway('Maroon', {ColorChannel.hat: 0xFF7E1F2E}),
    Colorway('Yellow', {ColorChannel.hat: 0xFFF1C21B}),
    Colorway('Black', {ColorChannel.hat: 0xFF25252C}),
  ],
);
