/// The skateboard's model: a deck built from its shape's stations, two
/// trucks and four eight-sided wheels (about 350 triangles).
library;

import 'dart:math' as math;

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';

import '../design.dart';
import '../facets.dart';
import '../model.dart';
import 'paint.dart';
import 'spec.dart';

/// What is under the deck counts as this much further away than the
/// deck's top (which always covers it), and its underside as further
/// still (which never does).
const _under = -0.08, _underside = -0.25;

RideModel buildSkateboard(ItemDesign d, FacetLook look) {
  final b = BoardSpec(d);
  final page = paintBoard(b, look.textureScale);
  premultiply(page);
  final shape = b.shape;
  final l = shape.length, r = b.wheelRadius;
  final tailS = shape.tailKick.$2 > 0 ? shape.tailKick.$1 * 0.5 : 0.08;
  Vector3 onDeck(double s) => Vector3(b.xAt(s), b.deckTopY + shape.lift(s), 0);
  final wheelZ = b.axleWidth / 2 - b.wheelWidth / 2;
  return RideModel(
    design: d,
    look: look,
    pieces: [..._deck(b), _trucks(b), ..._wheels(b)],
    page: page,
    pageSize: BoardTex.page * look.textureScale,
    wheelRadius: r,
    attach: RideAttach(
      frontFoot: onDeck(shape.trucks.$2),
      backFoot: onDeck(shape.trucks.$1),
      tailFoot: onDeck(tailS),
    ),
    shots: {
      'full': RideShot(Vector3(0, b.deckTopY * 0.6, 0), l * 0.8, -0.5, 0.7),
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

List<RidePiece> _deck(BoardSpec b) {
  final shape = b.shape;
  final st = shape.stations;
  final w = shape.width, th = b.thickness;
  final top = Facets(BoardTex.page.toDouble()),
      bottom = Facets(BoardTex.page.toDouble()),
      edge = Facets(BoardTex.page.toDouble());
  // Left rail, centre line and right rail at each station: position and
  // (across 0..1, s).
  final pts = <List<(Vector3, double, double)>>[];
  for (var i = 0; i < st.length; i++) {
    final (s, hw) = st[i];
    // The centre of the tail's end is pulled in to make its V.
    final cs = i == 0 ? shape.tailNotch : s;
    final y = b.deckTopY + shape.lift(s), cy = b.deckTopY + shape.lift(cs);
    final rail = y + shape.concave * hw;
    final z = hw * w / 2;
    pts.add([
      (Vector3(b.xAt(s), rail, -z), 0.5 - hw / 2, s),
      (Vector3(b.xAt(cs), cy, 0), 0.5, cs),
      (Vector3(b.xAt(s), rail, z), 0.5 + hw / 2, s),
    ]);
  }
  final down = Vector3(0, -th, 0);
  (double, double) uvTop((Vector3, double, double) p) =>
      BoardTex.top.at(p.$2, 1 - p.$3);
  // (Seen from below, so across runs the other way.)
  (double, double) uvBottom((Vector3, double, double) p) =>
      BoardTex.bottom.at(1 - p.$2, 1 - p.$3);
  final below = Vector3(0, -9, 0), above = Vector3(0, 9, 0);
  for (var i = 0; i + 1 < pts.length; i++) {
    for (var k = 0; k < 2; k++) {
      final q = [pts[i][k], pts[i][k + 1], pts[i + 1][k + 1], pts[i + 1][k]];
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
  return [
    RidePiece('deckBottom', bottom.build(), depthBias: _underside),
    RidePiece('deckEdge', edge.build()),
    RidePiece('deckTop', top.build()),
  ];
}

RidePiece _trucks(BoardSpec b) {
  final f = Facets(BoardTex.page.toDouble());
  final vintage = b.truck == 'vintage', reverse = b.truck == 'longboard';
  for (final (x0, dir) in [(b.rearX, -1.0), (b.frontX, 1.0)]) {
    var y = b.deckBottomY;
    final plateX = vintage ? 0.05 : 0.042, plateZ = vintage ? 0.03 : 0.027;
    if (b.riserHeight > 0) {
      f.box(
        Vector3(x0 - plateX - 0.003, y - b.riserHeight, -plateZ - 0.003),
        Vector3(x0 + plateX + 0.003, y, plateZ + 0.003),
        BoardTex.riser,
        open: true,
      );
      y -= b.riserHeight;
    }
    final plate = vintage ? 0.009 : 0.007;
    f.box(
      Vector3(x0 - plateX, y - plate, -plateZ),
      Vector3(x0 + plateX, y, plateZ),
      BoardTex.base,
      open: true,
    );
    y -= plate;
    // The hanger: a three-sided wedge, fat in the middle (pivot,
    // cushion seat, under the axle), thin round the axle at its ends.
    // The pivot points away from the board's middle (a reverse-kingpin
    // truck: towards it).
    final out = reverse ? -dir : dir;
    final axle = Vector3(
      x0 + out * (reverse ? -0.02 : 0.004),
      b.wheelRadius,
      0,
    );
    final fat = vintage ? 1.25 : 1.0;
    final mid = [
      Vector3(x0 + out * 0.034, y - 0.004, 0),
      Vector3(x0 - out * 0.016 * fat, y - 0.02, 0),
      axle + Vector3(out * 0.002, -0.011 * fat, 0),
    ];
    final hz = b.axleWidth / 2 - b.wheelWidth - 0.002;
    for (final side in [-1.0, 1.0]) {
      final end = [
        axle + Vector3(out * 0.011, 0.007, side * hz),
        axle + Vector3(-out * 0.011, 0.007, side * hz),
        axle + Vector3(0, -0.011, side * hz),
      ];
      final inside = axle + Vector3(0, 0.006, side * hz / 2);
      for (var k = 0; k < 3; k++) {
        final n = (k + 1) % 3;
        f.shiny(
          [mid[k], mid[n], end[n], end[k]],
          BoardTex.hanger,
          inside: inside,
        );
      }
      f.shiny(end, BoardTex.steel, inside: inside);
    }
    // The kingpin with its cushions: a four-sided post from the plate
    // into the hanger.
    final rad = vintage ? 0.014 : 0.011;
    final kx = x0 - out * 0.018 * fat;
    final y1 = y - 0.03 * fat;
    List<Vector3> ring(double yy) => [
      Vector3(kx + rad, yy, 0),
      Vector3(kx, yy, rad),
      Vector3(kx - rad, yy, 0),
      Vector3(kx, yy, -rad),
    ];
    final a = ring(y), c = ring(y1);
    final core = Vector3(kx, (y + y1) / 2, 0);
    for (var k = 0; k < 4; k++) {
      final n = (k + 1) % 4;
      f.shiny([a[k], a[n], c[n], c[k]], BoardTex.bushing, inside: core);
    }
    f.shiny(c, BoardTex.steel, inside: core);
  }
  return RidePiece('trucks', f.build(), depthBias: _under);
}

List<RidePiece> _wheels(BoardSpec b) {
  final r = b.wheelRadius / math.cos(math.pi / 8), hw = b.wheelWidth / 2;
  final reverse = b.truck == 'longboard';
  final out = <RidePiece>[];
  for (final (name, x0, dir) in [
    ('rear', b.rearX, -1.0),
    ('front', b.frontX, 1.0),
  ]) {
    final ax = x0 + (reverse ? 0.02 : 0.004) * dir;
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
