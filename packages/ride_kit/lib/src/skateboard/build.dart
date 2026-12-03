/// The skateboard's model: a deck built from its shape's stations, two
/// trucks and four eight-sided wheels (about 300 triangles; under 400
/// with every add-on).
library;

import 'dart:math' as math;

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';

import '../design.dart';
import '../facets.dart';
import '../model.dart';
import '../stickers.dart';
import 'paint.dart';
import 'shapes.dart';
import 'spec.dart';

/// What is under the deck counts as this much further away than the
/// deck's top (which always covers it), and its underside as further
/// still (which never does).
const _under = -0.08, _underside = -0.25;

RideModel buildSkateboard(
  ItemDesign d,
  FacetLook look, [
  Map<String, RidePicture> pictures = const {},
]) {
  final b = BoardSpec(d);
  final page = paintBoard(b, look.textureScale, pictures);
  premultiply(page);
  final shape = b.shape;
  final l = shape.length, r = b.wheelRadius;
  final tailS = shape.tailKick.$2 > 0 ? shape.tailKick.$1 * 0.5 : 0.08;
  Vector3 onDeck(double s) => Vector3(b.xAt(s), b.deckTopY + shape.lift(s), 0);
  final wheelZ = b.axleWidth / 2 - b.wheelWidth / 2;
  return RideModel(
    design: d,
    look: look,
    pieces: [..._deck(b), ..._trucks(b), ..._wheels(b)],
    page: page,
    pageSize: BoardTex.page * look.textureScale,
    wheelRadius: r,
    attach: RideAttach(
      frontFoot: onDeck(shape.trucks.$2),
      backFoot: onDeck(shape.trucks.$1),
      tailFoot: onDeck(tailS),
    ),
    shots: {
      'full': RideShot(Vector3(0, b.deckTopY * 0.6, 0), l * 0.95, -0.5, 0.7),
      'deck top': RideShot(
        Vector3(0, b.deckTopY, 0),
        l * 1.1,
        -1.5,
        -math.pi / 2,
      ),
      'underside': RideShot(
        Vector3(0, b.deckBottomY, 0),
        l * 1.1,
        1.5,
        math.pi / 2,
      ),
      'side': RideShot(Vector3(0, b.deckTopY * 0.6, 0), l * 1.1, -0.04, 0),
      'trucks': RideShot(
        Vector3(b.frontX, r + 0.012, 0),
        shape.width * 1.7,
        0.5,
        math.pi / 2 + 0.6,
      ),
      'wheels': RideShot(
        Vector3(b.frontX, r + 0.01, wheelZ),
        r * 7,
        -0.14,
        0.55,
      ),
    },
  );
}

/// Left rail, centre line and right rail of the deck's top at each
/// station: position and (across 0..1, s).
List<List<(Vector3, double, double)>> _rails(BoardSpec b) {
  final shape = b.shape;
  final st = shape.stations;
  return [
    for (final (i, (s, hw)) in st.indexed)
      () {
        // The centre of the tail's end is pulled in to make its V.
        final cs = i == 0 ? shape.tailNotch : s;
        final y = b.deckTopY + shape.lift(s);
        final z = hw * shape.width / 2;
        return [
          (Vector3(b.xAt(s), y, -z), 0.5 - hw / 2, s),
          (Vector3(b.xAt(cs), b.deckTopY + shape.lift(cs), 0), 0.5, cs),
          (Vector3(b.xAt(s), y, z), 0.5 + hw / 2, s),
        ];
      }(),
  ];
}

List<RidePiece> _deck(BoardSpec b) {
  final shape = b.shape;
  final th = b.thickness;
  final page = BoardTex.page.toDouble();
  final top = Facets(page), bottom = Facets(page), edge = Facets(page);
  final pts = _rails(b);
  final down = Vector3(0, -th, 0);
  (double, double) uvTop((Vector3, double, double) p) =>
      BoardTex.top.at(p.$2, 1 - p.$3);
  // (Seen from below, so across runs the other way.)
  (double, double) uvBottom((Vector3, double, double) p) =>
      BoardTex.bottom.at(1 - p.$2, 1 - p.$3);
  final below = Vector3(0, -9, 0), above = Vector3(0, 9, 0);
  for (var i = 0; i + 1 < pts.length; i++) {
    // Rail to rail in one piece (the pictures are mapped flat, so they
    // do not bend); the notched tail goes round its centre point.
    final quads = i == 0 && shape.tailNotch > 0
        ? [
            for (var k = 0; k < 2; k++)
              [pts[i][k], pts[i][k + 1], pts[i + 1][k + 1], pts[i + 1][k]],
          ]
        : [
            [pts[i][0], pts[i][2], pts[i + 1][2], pts[i + 1][0]],
          ];
    for (final q in quads) {
      top.face(
        [for (final p in q) p.$1],
        [for (final p in q) uvTop(p)],
        inside: below,
      );
      bottom.face(
        [for (final p in q) p.$1 + down],
        [for (final p in q) uvBottom(p)],
        inside: above,
      );
    }
    // The rails.
    for (final k in [0, 2]) {
      final a = pts[i][k].$1, c = pts[i + 1][k].$1;
      edge.quad(
        [a, c, c + down, a + down],
        BoardTex.edge,
        inside: Vector3((a.x + c.x) / 2, a.y, 0),
      );
    }
  }
  // The ends: rail to centre to rail.
  for (final (i, j) in [(0, 1), (pts.length - 1, pts.length - 2)]) {
    for (var k = 0; k < 2; k++) {
      final a = pts[i][k].$1, c = pts[i][k + 1].$1;
      edge.quad(
        [a, c, c + down, a + down],
        BoardTex.edge,
        inside: (pts[j][k].$1 + pts[j][k + 1].$1) / 2,
      );
    }
  }
  final under = Facets(page), guard = Facets(page);
  if (b.extras.contains('rails')) _addRails(b, under);
  if (b.extras.contains('skid')) _addSkid(b, under);
  if (b.extras.contains('noseGuard')) _addNoseGuard(b, pts, guard);
  return [
    RidePiece('deckBottom', bottom.build(), depthBias: _underside),
    RidePiece('deckEdge', edge.build()),
    RidePiece('deckTop', top.build()),
    if (under.triangleCount > 0)
      RidePiece('deckExtras', under.build(), depthBias: _under),
    if (guard.triangleCount > 0)
      RidePiece('noseGuard', guard.build(), depthBias: 0.012),
  ];
}

/// Two plastic rails under the deck between the trucks: three-sided
/// strips.
void _addRails(BoardSpec b, Facets f) {
  final (rear, front) = b.shape.trucks;
  final s0 = rear + 0.07 / b.shape.length * 1.2 + 0.03,
      s1 = front - 0.07 / b.shape.length * 1.2 - 0.03;
  var hw = 1.0;
  for (var s = s0; s <= s1; s += 0.02) {
    hw = math.min(hw, b.shape.halfWidthAt(s));
  }
  final y = b.deckBottomY;
  for (final side in [-1.0, 1.0]) {
    final z = side * (hw * b.shape.width / 2 - 0.022);
    Vector3 p(double s, double dz, double dy) =>
        Vector3(b.xAt(s), y - dy, z + dz);
    final inside = Vector3(0, y - 0.002, z);
    for (final dz in [-0.007, 0.007]) {
      f.shiny(
        [p(s0, dz, 0), p(s1, dz, 0), p(s1, 0, 0.011), p(s0, 0, 0.011)],
        BoardTex.rail,
        inside: inside,
      );
    }
    for (final s in [s0, s1]) {
      f.shiny(
        [p(s, -0.007, 0), p(s, 0.007, 0), p(s, 0, 0.011)],
        BoardTex.rail,
        inside: inside,
      );
    }
  }
}

/// A plastic plate under the tail: thick at the tip, running out into
/// the deck.
void _addSkid(BoardSpec b, Facets f) {
  final shape = b.shape;
  final kick = shape.tailKick.$2 > 0;
  final s0 = math.max(0.025, shape.tailNotch + 0.01),
      s1 = kick ? shape.tailKick.$1 * (1 - DeckShape.kickBend) : s0 + 0.1;
  final z =
      math.min(shape.halfWidthAt(s0), shape.halfWidthAt(s1)) *
      shape.width /
      2 *
      0.72;
  Vector3 on(double s, double side) =>
      Vector3(b.xAt(s), b.deckBottomY + shape.lift(s), side * z);
  final drop = Vector3(0, -0.009, 0);
  final a = on(s0, -1), c = on(s0, 1), d = on(s1, 1), e = on(s1, -1);
  final inside = (a + c + d + e) / 4;
  f.shiny([a + drop, c + drop, d, e], BoardTex.guard, inside: inside);
  f.shiny([a, c, c + drop, a + drop], BoardTex.guard, inside: inside);
  f.shiny([a, a + drop, e], BoardTex.guard, inside: inside);
  f.shiny([c, c + drop, d], BoardTex.guard, inside: inside);
}

/// A plastic bumper round the nose: from the top's rim it slopes out,
/// then drops past the deck's underside.
void _addNoseGuard(
  BoardSpec b,
  List<List<(Vector3, double, double)>> pts,
  Facets f,
) {
  final n = pts.length;
  final th = b.thickness;
  final from = pts[n - 3][1].$1;
  // The rim, round the nose from one rail to the other.
  final rim = [
    pts[n - 3][0].$1,
    pts[n - 2][0].$1,
    pts[n - 1][0].$1,
    pts[n - 1][2].$1,
    pts[n - 2][2].$1,
    pts[n - 3][2].$1,
  ];
  Vector3 out(Vector3 p, double by, double dy) {
    final d = Vector3(p.x - from.x, 0, p.z * 0.8);
    if (d.length > 1e-9) d.normalize();
    return p + d * by + Vector3(0, -dy, 0);
  }

  for (var i = 0; i + 1 < rim.length; i++) {
    final a = rim[i], c = rim[i + 1];
    final inside = (a + c) / 2 + Vector3(0, -th / 2, 0);
    f.shiny(
      [a, c, out(c, 0.008, th * 0.45), out(a, 0.008, th * 0.45)],
      BoardTex.guard,
      inside: inside,
    );
    f.shiny(
      [
        out(a, 0.008, th * 0.45),
        out(c, 0.008, th * 0.45),
        out(c, 0.003, th + 0.004),
        out(a, 0.003, th + 0.004),
      ],
      BoardTex.guard,
      inside: inside,
    );
  }
}

/// How each kind of truck is put together (x offsets are towards the
/// end of the board the truck is at; y is below the plate's top).
class _TruckKind {
  const _TruckKind({
    required this.plateX,
    required this.plateZ,
    required this.plateIn,
    required this.plateOut,
    required this.pivot,
    required this.seat,
    required this.axleX,
    required this.under,
    required this.end,
    required this.postTop,
    required this.postBottom,
    required this.postRadius,
  });

  /// The plate's half length and half width, and how thick it is at its
  /// inner and outer ends (a reverse-kingpin plate is a wedge).
  final double plateX, plateZ, plateIn, plateOut;

  /// The hanger's middle: its pivot and its cushion seat (x, y), where
  /// the axle is, and how far it hangs under the axle.
  final (double, double) pivot, seat;
  final double axleX, under;

  /// How thick the hanger stays at its ends.
  final double end;

  /// The kingpin with its cushions: where it starts and ends (x, y)
  /// and how fat it is.
  final (double, double) postTop, postBottom;
  final double postRadius;
}

const _truckKinds = <String, _TruckKind>{
  // The standard truck: pivot outside, kingpin inside, a tapering
  // wedge of a hanger.
  'modern': _TruckKind(
    plateX: 0.042,
    plateZ: 0.027,
    plateIn: 0.007,
    plateOut: 0.007,
    pivot: (0.034, 0.011),
    seat: (-0.016, 0.027),
    axleX: 0.004,
    under: 0.011,
    end: 0.011,
    postTop: (-0.018, 0.007),
    postBottom: (-0.018, 0.037),
    postRadius: 0.011,
  ),
  // A roller skate's: a long thick plate, one fat cushion in the
  // middle, a square bar of a hanger that does not taper.
  'vintage': _TruckKind(
    plateX: 0.058,
    plateZ: 0.032,
    plateIn: 0.011,
    plateOut: 0.011,
    pivot: (0.022, 0.024),
    seat: (-0.022, 0.024),
    axleX: 0,
    under: 0.013,
    end: 0.017,
    postTop: (0, 0.011),
    postBottom: (0, 0.03),
    postRadius: 0.02,
  ),
  // Reverse kingpin: a wedge of a plate, the axle well out towards the
  // board's end, the cushions leaning out where they can be seen.
  'longboard': _TruckKind(
    plateX: 0.04,
    plateZ: 0.03,
    plateIn: 0.024,
    plateOut: 0.005,
    pivot: (-0.03, 0.03),
    seat: (0.03, 0.034),
    axleX: 0.024,
    under: 0.009,
    end: 0.009,
    postTop: (0.012, 0.008),
    postBottom: (0.04, 0.034),
    postRadius: 0.015,
  ),
};

List<RidePiece> _trucks(BoardSpec b) {
  final page = BoardTex.page.toDouble();
  final f = Facets(page), copers = Facets(page);
  final t = _truckKinds[b.truck] ?? _truckKinds['modern']!;
  for (final (x0, dir) in [(b.rearX, -1.0), (b.frontX, 1.0)]) {
    var y = b.deckBottomY;
    if (b.riserHeight > 0) {
      // (Its top and bottom are hidden by the deck and the plate.)
      final lo = Vector3(
            x0 - t.plateX - 0.003,
            y - b.riserHeight,
            -t.plateZ - 0.003,
          ),
          hi = Vector3(x0 + t.plateX + 0.003, y, t.plateZ + 0.003);
      final c = (lo + hi) / 2;
      for (final (ax, az, bx, bz) in [
        (lo.x, hi.z, hi.x, hi.z),
        (hi.x, lo.z, lo.x, lo.z),
        (hi.x, hi.z, hi.x, lo.z),
        (lo.x, lo.z, lo.x, hi.z),
      ]) {
        f.shiny(
          [
            Vector3(ax, hi.y, az),
            Vector3(bx, hi.y, bz),
            Vector3(bx, lo.y, bz),
            Vector3(ax, lo.y, az),
          ],
          BoardTex.riser,
          inside: c,
        );
      }
      y -= b.riserHeight;
    }
    Vector3 at((double, double) p, [double z = 0]) =>
        Vector3(x0 + dir * p.$1, y - p.$2, z);
    // The plate: a box, or a wedge, without its top.
    {
      Vector3 v(int out, int low, int right) => Vector3(
        x0 + dir * (out == 0 ? -t.plateX : t.plateX),
        y - (low == 0 ? 0 : (out == 0 ? t.plateIn : t.plateOut)),
        right == 0 ? -t.plateZ : t.plateZ,
      );
      final c = Vector3(x0, y - 0.002, 0);
      for (final q in [
        [v(0, 0, 1), v(1, 0, 1), v(1, 1, 1), v(0, 1, 1)],
        [v(1, 0, 0), v(0, 0, 0), v(0, 1, 0), v(1, 1, 0)],
        [v(1, 0, 1), v(1, 0, 0), v(1, 1, 0), v(1, 1, 1)],
        [v(0, 0, 0), v(0, 0, 1), v(0, 1, 1), v(0, 1, 0)],
        [v(0, 1, 1), v(1, 1, 1), v(1, 1, 0), v(0, 1, 0)],
      ]) {
        f.shiny(q, BoardTex.base, inside: c);
      }
    }
    // The hanger: three-sided, fat in the middle (pivot, cushion seat,
    // under the axle), thinner round the axle at its ends.
    final axle = Vector3(x0 + dir * t.axleX, b.wheelRadius, 0);
    final mid = [at(t.pivot), at(t.seat), axle + Vector3(0, -t.under, 0)];
    final hz = b.axleWidth / 2 - b.wheelWidth - 0.002;
    for (final side in [-1.0, 1.0]) {
      final end = [
        axle + Vector3(dir * t.end, t.end * 0.65, side * hz),
        axle + Vector3(-dir * t.end, t.end * 0.65, side * hz),
        axle + Vector3(0, -t.end, side * hz),
      ];
      final inside = (mid[0] + mid[1] + mid[2] + end[0] + end[1] + end[2]) / 6;
      for (var k = 0; k < 3; k++) {
        final n = (k + 1) % 3;
        f.shiny(
          [mid[k], mid[n], end[n], end[k]],
          BoardTex.hanger,
          inside: inside,
        );
      }
      f.shiny(end, BoardTex.steel, inside: inside);
      if (b.extras.contains('copers')) {
        // Sleeves over the hanger's two lower faces, a little proud.
        Vector3 on(int k, double along) {
          final p = mid[k] + (end[k] - mid[k]) * along;
          final c =
              (mid[0] + mid[1] + mid[2]) / 3 * (1 - along) +
              (end[0] + end[1] + end[2]) / 3 * along;
          return c + (p - c) * 1.32;
        }

        for (final (k, n) in [(1, 2), (2, 0)]) {
          copers.shiny(
            [on(k, 0.32), on(n, 0.32), on(n, 0.94), on(k, 0.94)],
            BoardTex.coper,
            inside: inside,
          );
        }
      }
      // The axle's end with its nut, out past the wheel.
      final z0 = side * (b.axleWidth / 2 - 0.001),
          z1 = side * (b.axleWidth / 2 + 0.008);
      List<Vector3> nut(double z) => [
        for (var k = 0; k < 3; k++)
          axle +
              Vector3(
                math.sin(k * math.pi * 2 / 3) * 0.0075,
                math.cos(k * math.pi * 2 / 3) * 0.0075,
                z,
              ),
      ];
      final n0 = nut(z0), n1 = nut(z1);
      final core = axle + Vector3(0, 0, (z0 + z1) / 2);
      for (var k = 0; k < 3; k++) {
        final n = (k + 1) % 3;
        f.shiny([n0[k], n0[n], n1[n], n1[k]], BoardTex.steel, inside: core);
      }
      f.shiny(n1, BoardTex.steel, inside: core);
    }
    // The kingpin with its cushions: a three-sided post from the plate
    // into the hanger.
    List<Vector3> ring((double, double) p) => [
      for (var k = 0; k < 3; k++)
        at(p) +
            Vector3(
              math.cos(k * math.pi * 2 / 3) * t.postRadius * dir,
              0,
              math.sin(k * math.pi * 2 / 3) * t.postRadius,
            ),
    ];
    final a = ring(t.postTop), c = ring(t.postBottom);
    final core = (at(t.postTop) + at(t.postBottom)) / 2;
    for (var k = 0; k < 3; k++) {
      final n = (k + 1) % 3;
      f.shiny([a[k], a[n], c[n], c[k]], BoardTex.bushing, inside: core);
    }
    f.shiny(c, BoardTex.steel, inside: core);
  }
  return [
    RidePiece('trucks', f.build(), depthBias: _under),
    if (copers.triangleCount > 0)
      RidePiece('copers', copers.build(), depthBias: _under + 0.012),
  ];
}

List<RidePiece> _wheels(BoardSpec b) {
  final r = b.wheelRadius / math.cos(math.pi / 8), hw = b.wheelWidth / 2;
  final axleX = (_truckKinds[b.truck] ?? _truckKinds['modern']!).axleX;
  final out = <RidePiece>[];
  for (final (name, x0, dir) in [
    ('rear', b.rearX, -1.0),
    ('front', b.frontX, 1.0),
  ]) {
    final ax = x0 + axleX * dir;
    for (final side in [-1.0, 1.0]) {
      final f = Facets(BoardTex.page.toDouble());
      Vector3 at(int k, double z) {
        final a = (k + 0.5) * math.pi / 4;
        return Vector3(math.cos(a) * r, math.sin(a) * r, z);
      }

      // The sides (the picture's radius reaches the flats; the corners
      // are a little outside it).
      (double, double) uv(int k) {
        final a = (k + 0.5) * math.pi / 4;
        return (
          BoardTex.wheelFace.x + 12 + math.cos(a) * 11.7,
          BoardTex.wheelFace.y + 12 - math.sin(a) * 11.7,
        );
      }

      for (final z in [-hw, hw]) {
        f.face(
          [for (var k = 0; k < 8; k++) at(k, z)],
          [for (var k = 0; k < 8; k++) uv(k)],
          inside: Vector3.zero(),
        );
      }
      // The tread, its lit edge towards the outside.
      const t = BoardTex.tread;
      (double, double) tread(double u, double v) =>
          t.at(u, side > 0 ? v : 1 - v);
      for (var k = 0; k < 8; k++) {
        f.face(
          [at(k, hw), at(k + 1, hw), at(k + 1, -hw), at(k, -hw)],
          [tread(0, 0), tread(1, 0), tread(1, 1), tread(0, 1)],
          inside: Vector3.zero(),
        );
      }
      out.add(
        RidePiece(
          '${name}Wheel${side < 0 ? 'L' : 'R'}',
          f.build(),
          position: Vector3(ax, b.wheelRadius, side * (b.axleWidth / 2 - hw)),
          depthBias: _under,
          wheel: true,
        ),
      );
    }
  }
  return out;
}
