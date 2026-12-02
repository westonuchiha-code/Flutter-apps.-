import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'body.dart';
import 'era.dart';
import 'geometry.dart';
import 'head.dart';
import 'rig.dart';
import 'spec.dart';

/// The cloth page's columns: the top's colour, the bottoms', trim, accent.
(double, double) _cloth(int column, double y) =>
    Atlas.cloth.at((column + 0.5) / 4, y.clamp(0.05, 0.95));

UvRect _clothCol(int column) => UvRect(
  Atlas.cloth.u0 + Atlas.cloth.w * (column + 0.1) / 4,
  Atlas.cloth.v0 + Atlas.cloth.h * 0.05,
  Atlas.cloth.u0 + Atlas.cloth.w * (column + 0.9) / 4,
  Atlas.cloth.v1 - Atlas.cloth.h * 0.05,
);

UvRect _plate(int column) => UvRect(
  Atlas.plate.u0 + Atlas.plate.w * (column * 0.5 + 0.05),
  Atlas.plate.v0 + Atlas.plate.h * 0.05,
  Atlas.plate.u0 + Atlas.plate.w * (column * 0.5 + 0.45),
  Atlas.plate.v1 - Atlas.plate.h * 0.05,
);

/// A loop around a ring (closed strand), e.g. a collar or a headband.
void _loop(
  SkinBuilder b,
  List<Vector3> pts,
  double r,
  Weights w, {
  required int sides,
  required UvRect rect,
  double flatten = 1,
  Slot slot = Slot.atlas,
  Vector3? up,
}) {
  final n = pts.length;
  final rings = <List<int>>[];
  final centre = pts.fold(Vector3.zero(), (a, p) => a + p) / n.toDouble();
  for (var i = 0; i < n; i++) {
    final dir = (pts[(i + 1) % n] - pts[(i - 1 + n) % n])..normalize();
    final out = (pts[i] - centre)..normalize();
    final upv = up ?? dir.cross(out).normalized();
    final o2 = upv.cross(dir).normalized();
    final ring = <int>[];
    for (var k = 0; k < sides; k++) {
      final a = 2 * math.pi * k / sides;
      ring.add(
        b.vertex(
          pts[i] + o2 * (math.cos(a) * r * flatten) + upv * (math.sin(a) * r),
          w,
        ),
      );
    }
    rings.add(ring);
  }
  for (var i = 0; i < n; i++) {
    final a = rings[i], c = rings[(i + 1) % n];
    final mid = (pts[i] + pts[(i + 1) % n]) / 2;
    for (var k = 0; k < sides; k++) {
      final uv0 = rect.at(k / sides, i / n),
          uv1 = rect.at((k + 1) / sides, i / n);
      final uv2 = rect.at((k + 1) / sides, (i + 1) / n),
          uv3 = rect.at(k / sides, (i + 1) / n);
      b.triangle(
        a[k],
        a[(k + 1) % sides],
        c[(k + 1) % sides],
        uv0,
        uv1,
        uv2,
        slot: slot,
        inside: mid,
      );
      b.triangle(
        a[k],
        c[(k + 1) % sides],
        c[k],
        uv0,
        uv2,
        uv3,
        slot: slot,
        inside: mid,
      );
    }
  }
}

/// Clothes that stand off the body: hoods, collars, skirts, pockets.
void buildGarmentPieces(
  SkinBuilder b,
  SkinBuilder hard,
  SkinBuilder under,
  Proportions p,
  Wardrobe wd,
  EraStyle era,
  Swatches sw,
) {
  final spec = p.spec;
  final bb = p.shoulderLine;
  final sides = math.max(5, era.limbSides - 2);
  // Hood bunched behind the neck.
  if (spec.top == Top.hoodie) {
    final pts = <(Vector3, double)>[];
    const n = 7;
    for (var i = 0; i <= n; i++) {
      final a = lerp(-2.0, 2.0, i / n); // angle from the back
      final back = math.cos(a * 0.75);
      final r = p.neckR * (1.6 + 0.5 * back);
      pts.add((
        Vector3(
          math.sin(a) * r,
          p.neckY + 0.02 * bb + back * 0.035 * bb,
          -math.cos(a) * r - 0.01 * bb,
        ),
        0.022 * bb + 0.03 * bb * back,
      ));
    }
    strand(
      b,
      pts,
      {J.chest: 0.75, J.neck: 0.25},
      sides: sides,
      uv: _cloth(0, 0.5),
      rect: _clothCol(0),
      flatten: 0.7,
      pointed: false,
    );
  }
  // Collars.
  if (spec.top == Top.bomber ||
      spec.top == Top.leather ||
      spec.top == Top.tracksuit) {
    final col = spec.top == Top.tracksuit
        ? 2
        : (spec.top == Top.bomber ? 3 : 0);
    final st = [
      Station(
        Vector3(0, p.neckY - 0.005 * bb, -0.006),
        p.neckR * 1.55,
        p.neckR * 1.35,
        zb: p.neckR * 1.5,
        w: {J.chest: 0.8, J.neck: 0.2},
        v: 0,
      ),
      Station(
        Vector3(0, p.neckY + 0.045 * bb, -0.01),
        p.neckR * (spec.top == Top.tracksuit ? 1.3 : 1.62),
        p.neckR * 1.3,
        zb: p.neckR * 1.45,
        w: {J.chest: 0.4, J.neck: 0.6},
        v: 1,
      ),
    ];
    final from = b.triangleCount;
    loft(
      b,
      st,
      sides: era.torsoSides,
      rect: _clothCol(col),
      capStart: false,
      capEnd: false,
      slot: Slot.atlasTwoSided,
    );
    // Jackets stay open at the front: drop the front faces.
    if (spec.top.open) {
      b.retexture(
        from,
        b.triangleCount,
        (cs, n) => ([for (final _ in cs) _cloth(col, 0.5)], Slot.atlasTwoSided),
      );
    }
  }
  // Skirt.
  if (spec.bottom == Bottom.skirt) {
    final thigh = p.legTopY - p.kneeY;
    final o = 0.012 * bb;
    Weights Function(double, double) flare(double k) =>
        (side, front) => {
          J.hips: 1 - k,
          if (side > 0) J.upperLegL: k * side,
          if (side < 0) J.upperLegR: k * -side,
          if (side.abs() < 1) J.hips: 1 - k * side.abs(),
        };
    // Under a long top the skirt starts tucked inside it and only flares
    // out below its hem (so the two never lie on the same surface).
    final hemY = p.crotchY + wd.topHem * (p.torsoTopY - p.crotchY);
    final covered = spec.top != Top.none && hemY < p.legTopY + 0.03 * bb;
    final midY = covered ? hemY - 0.035 * bb : p.legTopY + 0.02 * bb;
    final midO = covered ? o * 1.2 : o * 1.5;
    final st = [
      Station(
        Vector3(0, covered ? hemY - 0.004 * bb : p.hipsY + 0.05 * bb, 0),
        covered ? p.hipW + 0.004 : lerp(p.hipW, p.waistW, 0.6) + o,
        p.hipFront + (covered ? 0.004 : o),
        zb: p.hipBack * (covered ? 1 : 0.95) + (covered ? 0.004 : o),
        p: 2.4,
        w: {J.hips: 1},
        v: 0,
      ),
      Station(
        Vector3(0, midY, 0),
        p.hipW + midO,
        p.hipFront + midO,
        zb: p.hipBack + midO,
        p: 2.6,
        w: {J.hips: 1},
        v: 0.35,
      ),
      Station(
        Vector3(0, p.legTopY - thigh * 0.42, 0.005),
        p.hipW * 1.32 + o,
        p.hipFront * 1.55 + o,
        zb: p.hipBack * 1.4 + o,
        p: 2.2,
        w: {J.hips: 1},
        v: 1,
        weightAt: flare(0.55),
      ),
    ];
    loft(
      under,
      st,
      sides: era.torsoSides + 2,
      rect: _clothCol(1),
      capStart: false,
      capEnd: false,
      slot: Slot.atlasTwoSided,
    );
  }
  // Cargo pockets.
  if (spec.bottom == Bottom.cargo) {
    final c = sw.uv(_shadeColor(spec.outfit.second, 0.92));
    for (final side in [1.0, -1.0]) {
      final thigh = p.legTopY - p.kneeY;
      bevelBox(
        hard,
        Vector3(
          side * (p.legX + p.thighR * 0.95 + wd.pantsThick),
          p.legTopY - thigh * 0.45,
          0.005,
        ),
        0.03 * bb,
        0.085 * bb,
        0.07 * bb,
        {J.upperLeg(side): 1},
        uv: c,
        bevel: 0.25,
      );
    }
  }
  // Armour: chest plate, tassets, knee and shin guards.
  if (spec.top == Top.armour) {
    final t = 0.014 * bb;
    final st = [
      Station(
        Vector3(0, p.spineY + 0.03 * bb, 0.004),
        p.waistW + t * 1.4,
        p.waistFront + p.belly + t * 1.6,
        zb: p.waistBack + t,
        p: 3.0,
        w: {J.spine: 0.6, J.chest: 0.4},
        v: 1,
      ),
      Station(
        Vector3(0, p.chestY + 0.04 * bb, 0.008),
        p.chestW + t,
        p.chestFront + t * 1.5,
        zb: p.chestBack + t,
        p: 3.4,
        w: {J.chest: 1},
        v: 0.45,
      ),
      Station(
        Vector3(0, p.shoulderY + 0.01 * bb, 0.0),
        p.chestW * 0.98 + t,
        p.chestFront * 0.85 + t,
        zb: p.chestBack * 0.95 + t,
        p: 3.6,
        w: {J.chest: 1},
        v: 0.15,
      ),
      Station(
        Vector3(0, p.shoulderY + 0.045 * bb, -0.006),
        p.neckR * 1.7,
        p.neckR * 1.4,
        zb: p.neckR * 1.6,
        p: 2.6,
        w: {J.chest: 1},
        v: 0,
      ),
    ];
    loft(
      hard,
      st,
      sides: era.torsoSides,
      rect: _plate(0),
      capStart: false,
      capEnd: false,
      detail: era.detail,
    );
    // Belt with tassets over the hips.
    for (final side in [1.0, -1.0]) {
      bevelBox(
        hard,
        Vector3(side * p.hipW * 0.82, p.legTopY - 0.01 * bb, p.hipFront * 0.45),
        0.11 * bb,
        0.12 * bb,
        0.02 * bb,
        {J.hips: 0.55, J.upperLeg(side): 0.45},
        uv: _plate(0).at(0.5, 0.5),
        bevel: 0.2,
      );
    }
  }
  if (spec.bottom == Bottom.armour || spec.top == Top.armour) {
    for (final side in [1.0, -1.0]) {
      final knee = Vector3(side * p.legX, p.kneeY, p.kneeR * 1.1 + wd.leg(1));
      ball(
        hard,
        knee,
        Vector3(p.kneeR * 1.05, p.kneeR * 1.15, p.kneeR * 0.7),
        {J.upperLeg(side): 0.4, J.lowerLeg(side): 0.6},
        sides: 6,
        rings: 3,
        uv: _plate(0).at(0.5, 0.3),
      );
      final shin = p.kneeY - p.ankleY;
      bevelBox(
        hard,
        Vector3(
          side * p.legX,
          p.kneeY - shin * 0.45,
          p.calfR * 0.72 + wd.leg(1.4),
        ),
        p.calfR * 1.5,
        shin * 0.55,
        0.022 * bb,
        {J.lowerLeg(side): 1},
        uv: _plate(0).at(0.5, 0.6),
        bevel: 0.3,
      );
    }
  }
  // Glove cuffs and wristbands.
  for (final side in [1.0, -1.0]) {
    final wrist = Vector3(
      side * p.shoulderX,
      p.shoulderY - p.upperArmLen - p.foreArmLen,
      -0.005,
    );
    final band = spec.has(Accessory.wristbands);
    final cuff = wd.gloves;
    if (!band && !cuff) continue;
    final mascot = spec.plan == BodyPlan.mascot;
    final r = p.wristR * (mascot ? 1.9 : 1.35) + wd.arm(1.95);
    final y0 = band && !cuff ? 0.09 : 0.0, y1 = band && !cuff ? 0.03 : -0.045;
    final color = cuff
        ? (mascot
              ? 0xFFF4F4F0
              : (spec.top == Top.armour ? 0xFF3A3530 : 0xFF2A2626))
        : spec.outfit.accent;
    final uv = sw.uv(color);
    final st = [
      Station(
        wrist + Vector3(0, y0 * bb, 0),
        r * 0.9,
        r * 1.25,
        w: {J.lowerArm(side): 0.6, J.hand(side): 0.4},
        v: 0,
      ),
      Station(
        wrist + Vector3(0, (y0 + y1) / 2 * bb, 0),
        r * 1.05,
        r * 1.4,
        w: {J.lowerArm(side): 0.5, J.hand(side): 0.5},
        v: 0.5,
      ),
      Station(
        wrist + Vector3(0, y1 * bb, 0),
        r * 0.92,
        r * 1.25,
        w: {J.hand(side): 1},
        v: 1,
      ),
    ];
    loft(
      b,
      st,
      sides: era.limbSides,
      rect: UvRect(uv.$1, uv.$2, uv.$1, uv.$2),
      capStart: false,
      capEnd: false,
      slot: Slot.atlasTwoSided,
    );
  }
}

int _shadeColor(int c, double k) {
  int ch(int v) => (v * k).round().clamp(0, 255);
  return 0xFF000000 |
      (ch((c >> 16) & 255) << 16) |
      (ch((c >> 8) & 255) << 8) |
      ch(c & 255);
}

/// Things worn: chains, hats, headphones, shades, masks, scarves, bags,
/// shoulder armour. [face] takes things worn flat on the face (they sort
/// in front of it).
void buildAccessories(
  SkinBuilder b,
  SkinBuilder face,
  SkinBuilder hard,
  Proportions p,
  HeadShape s,
  EraStyle era,
  Swatches sw,
) {
  final spec = p.spec;
  final bb = p.shoulderLine;
  final hh = s.hh;
  final at = Vector3(0, p.headY, 0);
  final head = {J.head: 1.0};
  final o = spec.outfit;
  final small = math.max(4, era.hairSides);
  final hairOut = switch (spec.hair) {
    HairStyle.afro => 0.1 * hh,
    HairStyle.spiky => 0.05 * hh,
    HairStyle.none => 0.0,
    _ => 0.035 * hh,
  };

  if (spec.has(Accessory.chain)) {
    final gold = sw.uv(0xFFE8C04A);
    final pts = <(Vector3, double)>[];
    const n = 9;
    for (var i = 0; i <= n; i++) {
      final a = lerp(-1, 1, i / n);
      final drop = (1 - a * a);
      final z =
          lerp(p.neckR * 1.05, p.chestFront * 0.86 + p.bust * 0.5, drop) +
          0.012 * bb +
          (spec.top.open ? 0.0 : wdTop(p) * drop);
      pts.add((
        Vector3(a * p.neckR * 1.9, p.neckY + 0.012 * bb - drop * 0.12 * bb, z),
        0.008 * bb,
      ));
    }
    strand(b, pts, {J.chest: 1}, sides: small, uv: gold, pointed: false);
    final tip = pts[n ~/ 2].$1 + Vector3(0, -0.04 * bb, 0.006 * bb);
    bevelBox(
      hard,
      tip,
      0.05 * bb,
      0.06 * bb,
      0.012 * bb,
      {J.chest: 1},
      uv: gold,
      bevel: 0.3,
    );
  }
  if (spec.has(Accessory.shades) || spec.has(Accessory.visor)) {
    final frame = sw.uv(0xFF0C0C0E);
    final lens = sw.uv(spec.has(Accessory.visor) ? 0xFF3A2858 : 0xFF141A22);
    if (spec.has(Accessory.visor)) {
      final pts = <(Vector3, double)>[];
      for (var i = 0; i <= 6; i++) {
        final phi = lerp(-1.3, 1.3, i / 6);
        pts.add((
          at +
              s.surface(
                phi,
                0.56,
                out: 0.035 * hh + 0.025 * hh * (1 - (phi / 1.35).abs()),
              ),
          0.018 * hh,
        ));
      }
      strand(
        face,
        pts,
        head,
        sides: 4,
        uv: lens,
        flatten: 4.2,
        pointed: false,
        up: Vector3(0, 1, 0),
      );
    } else {
      for (final side in [1.0, -1.0]) {
        final c = at + s.surface(side * 0.36, 0.55, out: 0.05 * hh);
        bevelBox(
          face,
          c,
          0.2 * hh,
          0.1 * hh,
          0.02 * hh,
          head,
          uv: lens,
          bevel: 0.35,
        );
        bevelBox(
          face,
          c + Vector3(0, 0.055 * hh, -0.004 * hh),
          0.21 * hh,
          0.02 * hh,
          0.03 * hh,
          head,
          uv: frame,
          bevel: 0.1,
        );
        // Arm back to the ear.
        final ear = at + s.surface(side * 1.5, 0.56, out: 0.01 * hh);
        strand(
          face,
          [
            (c + Vector3(side * 0.1 * hh, 0.03 * hh, -0.01 * hh), 0.014 * hh),
            (ear, 0.012 * hh),
          ],
          head,
          sides: 3,
          uv: frame,
          pointed: false,
        );
      }
      bevelBox(
        face,
        at + s.surface(0, 0.57, out: 0.065 * hh),
        0.07 * hh,
        0.02 * hh,
        0.02 * hh,
        head,
        uv: frame,
      );
    }
  }
  if (spec.has(Accessory.headphones)) {
    final band = sw.uv(0xFF1E1E24);
    final cup = sw.uv(o.accent);
    final pts = <(Vector3, double)>[];
    final n = era.detail >= 2 ? 8 : 4;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final phi = t < 0.5 ? math.pi / 2 : -math.pi / 2;
      final f = t < 0.5
          ? lerp(0.55, 1.0, t * 2)
          : lerp(1.0, 0.55, (t - 0.5) * 2);
      final out = hairOut + 0.04 * hh + (f > 0.9 ? 0.02 * hh : 0);
      pts.add((at + s.surface(phi, math.min(0.99, f), out: out), 0.028 * hh));
    }
    strand(
      b,
      pts,
      head,
      sides: 4,
      uv: band,
      flatten: 0.6,
      pointed: false,
      up: Vector3(0, 0, 1),
    );
    for (final side in [1.0, -1.0]) {
      final c = at + s.surface(side * math.pi / 2, 0.47, out: 0.06 * hh);
      ball(
        b,
        c,
        Vector3(0.07 * hh, 0.17 * hh, 0.15 * hh),
        head,
        sides: era.detail >= 1 ? 8 : 6,
        rings: 3,
        uv: cup,
      );
      ball(
        b,
        c + Vector3(side * 0.05 * hh, 0, 0),
        Vector3(0.03 * hh, 0.1 * hh, 0.09 * hh),
        head,
        sides: 6,
        rings: 2,
        uv: band,
      );
    }
  }
  // Hats.
  final cap = spec.has(Accessory.capBack),
      bucket = spec.has(Accessory.bucketHat);
  if (cap || bucket) {
    final col = sw.uv(bucket ? o.main : o.accent);
    final under = sw.uv(_shadeColor(bucket ? o.main : o.accent, 0.6));
    final lip = hairOut * 0.5 + 0.03 * hh;
    final n = era.headSides;
    final rows = [0.68, 0.8, 0.9, 0.97];
    final grid = <List<int>>[];
    for (var r = 0; r < rows.length; r++) {
      final row = <int>[];
      for (var k = 0; k < n; k++) {
        final phi = -math.pi + 2 * math.pi * k / n;
        final f =
            rows[r] +
            (bucket
                ? 0
                : (math.cos(phi) > 0 ? 0.03 : -0.04) * math.cos(phi).abs());
        row.add(
          b.vertex(
            at +
                s.surface(phi, f, out: lip * (1 + r * 0.25)) +
                Vector3(0, r == rows.length - 1 ? 0.03 * hh : 0, 0),
            head,
          ),
        );
      }
      grid.add(row);
    }
    final top = b.vertex(
      at +
          s.surface(0, 1.0, out: lip * 1.6) +
          Vector3(0, 0.03 * hh, -0.03 * hh),
      head,
    );
    for (var r = 0; r + 1 < rows.length; r++) {
      for (var k = 0; k < n; k++) {
        b.triangle(
          grid[r][k],
          grid[r][(k + 1) % n],
          grid[r + 1][(k + 1) % n],
          col,
          col,
          col,
          inside: at,
        );
        b.triangle(
          grid[r][k],
          grid[r + 1][(k + 1) % n],
          grid[r + 1][k],
          col,
          col,
          col,
          inside: at,
        );
      }
    }
    for (var k = 0; k < n; k++) {
      b.triangle(
        top,
        grid.last[k],
        grid.last[(k + 1) % n],
        col,
        col,
        col,
        inside: at,
      );
    }
    // Brim: the back for a backwards cap, all round for a bucket hat.
    final rim = <int>[], outer = <int>[];
    final m = bucket ? n : math.max(5, n ~/ 2);
    for (var k = 0; k <= m; k++) {
      final phi = bucket
          ? -math.pi + 2 * math.pi * k / m
          : math.pi + lerp(-0.95, 0.95, k / m);
      final f = bucket ? 0.68 : 0.64;
      final base = at + s.surface(phi, f, out: lip);
      final dir = Vector3(math.sin(phi), 0, math.cos(phi));
      rim.add(b.vertex(base, head));
      final reach = bucket
          ? 0.17 * hh
          : 0.38 * hh * (1 - math.pow(((k / m) - 0.5) * 2, 4) * 0.35);
      outer.add(
        b.vertex(
          base + dir * reach + Vector3(0, bucket ? -0.1 * hh : -0.02 * hh, 0),
          head,
        ),
      );
    }
    for (var k = 0; k < m; k++) {
      if (bucket && k == m) break;
      b.triangle(
        rim[k],
        rim[k + 1],
        outer[k + 1],
        col,
        col,
        col,
        slot: Slot.atlasTwoSided,
      );
      b.triangle(
        rim[k],
        outer[k + 1],
        outer[k],
        col,
        col,
        under,
        slot: Slot.atlasTwoSided,
      );
    }
    if (cap) {
      ball(
        b,
        at +
            s.surface(0, 1.0, out: lip * 1.6) +
            Vector3(0, 0.04 * hh, -0.03 * hh),
        Vector3.all(0.03 * hh),
        head,
        sides: 4,
        rings: 2,
        uv: col,
      );
    }
  }
  if (spec.has(Accessory.headband)) {
    final pts = [
      for (var k = 0; k < era.headSides; k++)
        at +
            s.surface(
              -math.pi + 2 * math.pi * k / era.headSides,
              0.76,
              out: hairOut * 0.4 + 0.012 * hh,
            ),
    ];
    final c = sw.uv(o.accent);
    _loop(
      b,
      pts,
      0.035 * hh,
      head,
      sides: 4,
      rect: UvRect(c.$1, c.$2, c.$1, c.$2),
      flatten: 0.4,
      up: Vector3(0, 1, 0),
    );
  }
  if (spec.has(Accessory.mask)) {
    // A cloth mask over the nose and mouth.
    final c = sw.uv(o.accent);
    final d = sw.uv(_shadeColor(o.accent, 0.75));
    final rows = era.detail == 0
        ? [0.06, 0.25, 0.44, 0.5]
        : [0.06, 0.18, 0.31, 0.44, 0.5];
    final n = era.detail == 0 ? 7 : 9;
    final grid = <List<int>>[];
    for (var r = 0; r < rows.length; r++) {
      final row = <int>[];
      for (var k = 0; k <= n; k++) {
        final phi = lerp(-1.75, 1.75, k / n);
        final noseBump = rows[r] > 0.3
            ? 0.085 *
                  hh *
                  math.exp(-math.pow(phi / 0.38, 2)) *
                  (rows[r] > 0.47 ? 0.7 : 1)
            : 0.0;
        row.add(
          face.vertex(
            at + s.surface(phi, rows[r], out: 0.02 * hh + noseBump),
            head,
          ),
        );
      }
      grid.add(row);
    }
    for (var r = 0; r + 1 < rows.length; r++) {
      for (var k = 0; k < n; k++) {
        final uv = (r + k).isEven ? c : d;
        face.triangle(
          grid[r][k],
          grid[r][k + 1],
          grid[r + 1][k + 1],
          uv,
          uv,
          uv,
          inside: at,
        );
        face.triangle(
          grid[r][k],
          grid[r + 1][k + 1],
          grid[r + 1][k],
          uv,
          uv,
          uv,
          inside: at,
        );
      }
    }
  }
  if (spec.has(Accessory.scarf)) {
    final pts = [
      for (var k = 0; k < era.torsoSides; k++)
        () {
          final a = -math.pi + 2 * math.pi * k / era.torsoSides;
          return Vector3(
            math.sin(a) * p.neckR * 1.55,
            p.neckY + 0.03 * bb,
            math.cos(a) * p.neckR * 1.45 - 0.006,
          );
        }(),
    ];
    _loop(
      b,
      pts,
      0.03 * bb,
      {J.chest: 0.5, J.neck: 0.5},
      sides: small,
      rect: _clothCol(3),
      flatten: 0.8,
    );
    strand(
      b,
      [
        (Vector3(p.neckR * 0.8, p.neckY + 0.02 * bb, p.neckR * 1.5), 0.03 * bb),
        (
          Vector3(
            p.neckR * 1.1,
            p.chestY + 0.06 * bb,
            p.chestFront + 0.02 * bb,
          ),
          0.03 * bb,
        ),
        (
          Vector3(
            p.neckR * 1.2,
            p.spineY + 0.04 * bb,
            p.waistFront + 0.035 * bb,
          ),
          0.028 * bb,
        ),
      ],
      {J.chest: 1},
      sides: small,
      uv: _cloth(3, 0.5),
      rect: _clothCol(3),
      flatten: 0.35,
      pointed: false,
      up: Vector3(0, 0, 1),
    );
  }
  if (spec.has(Accessory.backpack)) {
    final c = sw.uv(o.accent), dark = sw.uv(0xFF26242A);
    final back =
        p.chestBack + 0.01 * bb + (spec.top == Top.hoodie ? 0.03 * bb : 0.0);
    bevelBox(
      hard,
      Vector3(0, p.chestY + 0.02 * bb, -back - 0.06 * bb),
      p.chestW * 1.5,
      0.3 * bb,
      0.12 * bb,
      {J.chest: 1},
      uv: c,
      bevel: 0.3,
    );
    bevelBox(
      hard,
      Vector3(0, p.chestY - 0.05 * bb, -back - 0.125 * bb),
      p.chestW * 1.1,
      0.1 * bb,
      0.04 * bb,
      {J.chest: 1},
      uv: dark,
      bevel: 0.3,
    );
    for (final side in [1.0, -1.0]) {
      strand(
        b,
        [
          (
            Vector3(
              side * p.chestW * 0.45,
              p.chestY + 0.12 * bb,
              -back - 0.01 * bb,
            ),
            0.014 * bb,
          ),
          (
            Vector3(
              side * p.chestW * 0.55,
              p.shoulderY + 0.04 * bb,
              -p.chestBack * 0.3,
            ),
            0.014 * bb,
          ),
          (
            Vector3(
              side * p.chestW * 0.6,
              p.shoulderY - 0.02 * bb,
              p.chestFront * 0.85 + 0.02 * bb,
            ),
            0.014 * bb,
          ),
          (
            Vector3(
              side * p.chestW * 0.75,
              p.chestY - 0.02 * bb,
              p.chestFront * 0.8 + 0.018 * bb,
            ),
            0.012 * bb,
          ),
        ],
        {J.chest: 1},
        sides: 4,
        uv: dark,
        flatten: 0.4,
        pointed: false,
        up: Vector3(side, 0, 0),
      );
    }
  }
  if (spec.has(Accessory.pauldrons)) {
    for (final side in [1.0, -1.0]) {
      final sh = Vector3(side * p.shoulderX, p.shoulderY, -0.005);
      for (var layer = 0; layer < (era.detail >= 1 ? 2 : 1); layer++) {
        final dy = -layer * 0.05 * bb;
        final k = 1 - layer * 0.1;
        final st = [
          Station(
            sh + Vector3(-side * 0.01 * bb, 0.065 * bb + dy, 0),
            p.deltoidR * 0.6 * k,
            p.deltoidR * 0.7 * k,
            w: {J.upperArm(side): 0.8, J.chest: 0.2},
            v: 0,
          ),
          Station(
            sh + Vector3(side * 0.012 * bb, 0.02 * bb + dy, 0),
            p.deltoidR * 1.45 * k,
            p.deltoidR * 1.5 * k,
            w: {J.upperArm(side): 0.85, J.chest: 0.15},
            v: 0.5,
          ),
          Station(
            sh + Vector3(side * 0.03 * bb, -0.05 * bb + dy, 0),
            p.deltoidR * 1.65 * k,
            p.deltoidR * 1.6 * k,
            w: {J.upperArm(side): 1},
            v: 1,
          ),
        ];
        loft(
          hard,
          st,
          sides: era.limbSides,
          rect: _plate(layer == 0 ? 0 : 1),
          capStart: true,
          capEnd: false,
          capStartBulge: 0.02 * bb,
        );
      }
    }
  }
}

/// How far the top stands off the chest (for things worn over it).
double wdTop(Proportions p) => Wardrobe(p.spec, p).topThick;

/// A hard-surface robot: segments on each joint, flat-shaded, with a face
/// screen. Hands and feet come from the usual builders.
void buildRobot(
  SkinBuilder hard,
  SkinBuilder glow,
  Proportions p,
  HeadShape s,
  EraStyle era,
  Swatches sw,
) {
  final bb = p.shoulderLine;
  final plating = sw.uv(p.spec.skin);
  final panel = sw.uv(p.spec.outfit.main);
  final joint = sw.uv(0xFF2E3238);
  final light = sw.uv(p.spec.eyeColor);
  final seg = math.max(6, era.limbSides);
  void cyl(
    Vector3 a,
    Vector3 c,
    double r0,
    double r1,
    Weights w,
    (double, double) uv, {
    double p0 = 2,
    int? n,
  }) {
    final st = [
      Station(a, r0, r0, p: p0, w: w, v: 0),
      Station(c, r1, r1, p: p0, w: w, v: 1),
    ];
    final d = c - a;
    final side = d.cross(Vector3(0, 0, 1)).length2 < 1e-6
        ? Vector3(1, 0, 0)
        : Vector3(1, 0, 0);
    loft(
      hard,
      st,
      sides: n ?? seg,
      rect: UvRect(uv.$1, uv.$2, uv.$1, uv.$2),
      side: side,
      front: Vector3(0, 0, 1),
    );
  }

  // Pelvis, belly, chest.
  bevelBox(
    hard,
    Vector3(0, p.legTopY + 0.03 * bb, -0.005),
    p.hipW * 2.05,
    0.13 * bb,
    p.hipFront + p.hipBack,
    {J.hips: 1},
    uv: panel,
    bevel: 0.25,
  );
  cyl(
    Vector3(0, p.hipsY + 0.03 * bb, 0),
    Vector3(0, p.chestY + 0.02 * bb, 0),
    p.waistW * 0.7,
    p.waistW * 0.85,
    {J.spine: 1},
    joint,
  );
  if (era.detail >= 1) {
    for (var i = 0; i < 2; i++) {
      final y = lerp(p.hipsY + 0.06 * bb, p.chestY - 0.02 * bb, (i + 0.5) / 2);
      cyl(
        Vector3(0, y - 0.015 * bb, 0),
        Vector3(0, y + 0.015 * bb, 0),
        p.waistW * 0.95,
        p.waistW * 0.95,
        {J.spine: 1},
        plating,
      );
    }
  }
  bevelBox(
    hard,
    Vector3(0, p.chestY + 0.1 * bb, 0.0),
    p.chestW * 2.1,
    0.25 * bb,
    p.chestFront + p.chestBack + 0.02 * bb,
    {J.chest: 1},
    uv: plating,
    bevel: 0.3,
  );
  bevelBox(
    hard,
    Vector3(0, p.chestY + 0.09 * bb, p.chestFront + 0.012 * bb),
    p.chestW * 1.0,
    0.1 * bb,
    0.02 * bb,
    {J.chest: 1},
    uv: panel,
    bevel: 0.3,
  );
  bevelBox(
    glow,
    Vector3(0, p.chestY + 0.09 * bb, p.chestFront + 0.024 * bb),
    p.chestW * 0.5,
    0.03 * bb,
    0.01 * bb,
    {J.chest: 1},
    uv: light,
    bevel: 0.3,
    slot: Slot.glow,
  );
  cyl(
    Vector3(0, p.neckY - 0.03 * bb, 0),
    Vector3(0, p.headY + 0.02 * bb, 0),
    p.neckR * 0.8,
    p.neckR * 0.7,
    {J.neck: 1},
    joint,
  );
  // Head: a helmet with a face screen, ear discs and an antenna.
  final hh = s.hh;
  final hc = Vector3(0, p.headY + 0.26 * hh, 0.02 * hh);
  bevelBox(
    hard,
    hc,
    0.76 * hh,
    0.86 * hh,
    0.86 * hh,
    {J.head: 1},
    uv: plating,
    bevel: 0.35,
  );
  final scr = <int>[];
  const cols = 4, rows = 3;
  for (var r = 0; r <= rows; r++) {
    for (var c = 0; c <= cols; c++) {
      final x = lerp(-0.29, 0.29, c / cols) * hh;
      final y = lerp(0.03, 0.58, r / rows) * hh;
      final bulge = 0.006 * hh * (1 - math.pow((c / cols - 0.5) * 2, 2));
      scr.add(
        glow.vertex(Vector3(x, p.headY + y, hc.z + 0.43 * hh + 0.004 + bulge), {
          J.head: 1,
        }),
      );
    }
  }
  (double, double) suv(int i) {
    final q = glow.position(scr[i]);
    return (
      ((q.x / hh) / 0.6 + 0.5) * HeadTex.faceU,
      1 - (q.y - p.headY) / hh / 0.62 * 0.9 - 0.05,
    );
  }

  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      final a = r * (cols + 1) + c, b2 = a + 1, d = a + cols + 1, e = d + 1;
      glow.triangle(
        scr[a],
        scr[b2],
        scr[e],
        suv(a),
        suv(b2),
        suv(e),
        slot: Slot.headGlow,
        inside: hc,
      );
      glow.triangle(
        scr[a],
        scr[e],
        scr[d],
        suv(a),
        suv(e),
        suv(d),
        slot: Slot.headGlow,
        inside: hc,
      );
    }
  }
  for (final side in [1.0, -1.0]) {
    cyl(
      hc + Vector3(side * 0.37 * hh, 0, 0),
      hc + Vector3(side * 0.47 * hh, 0, 0),
      0.2 * hh,
      0.16 * hh,
      {J.head: 1},
      panel,
      n: 8,
    );
  }
  strand(
    hard,
    [
      (hc + Vector3(0.2 * hh, 0.4 * hh, -0.1 * hh), 0.025 * hh),
      (hc + Vector3(0.25 * hh, 0.75 * hh, -0.15 * hh), 0.012 * hh),
    ],
    {J.head: 1},
    sides: 4,
    uv: joint,
    pointed: false,
  );
  ball(
    glow,
    hc + Vector3(0.25 * hh, 0.78 * hh, -0.15 * hh),
    Vector3.all(0.04 * hh),
    {J.head: 1},
    sides: 6,
    rings: 3,
    uv: light,
    slot: Slot.glow,
  );
  // Limbs: shoulder balls, cylinders, armoured forearms and shins.
  for (final side in [1.0, -1.0]) {
    final sh = Vector3(side * p.shoulderX, p.shoulderY, -0.005);
    final el = sh + Vector3(0, -p.upperArmLen, 0);
    final wr = el + Vector3(0, -p.foreArmLen, 0);
    ball(
      hard,
      sh + Vector3(side * 0.01 * bb, 0.01 * bb, 0),
      Vector3.all(p.deltoidR * 1.35),
      {J.upperArm(side): 1},
      sides: seg,
      rings: 4,
      uv: panel,
    );
    cyl(sh, el, p.bicepR * 0.75, p.elbowR * 0.9, {J.upperArm(side): 1}, joint);
    ball(
      hard,
      el,
      Vector3.all(p.elbowR * 1.15),
      {J.upperArm(side): 0.5, J.lowerArm(side): 0.5},
      sides: seg,
      rings: 3,
      uv: joint,
    );
    bevelBox(
      hard,
      (el + wr) / 2 + Vector3(0, -0.01 * bb, 0),
      p.forearmR * 2.4,
      p.foreArmLen * 0.85,
      p.forearmR * 2.5,
      {J.lowerArm(side): 1},
      uv: plating,
      bevel: 0.35,
    );
    final hip = Vector3(side * p.legX, p.legTopY, 0);
    final kn = Vector3(side * p.legX, p.kneeY, 0);
    final an = Vector3(side * p.legX, p.ankleY, 0);
    // Single boxy tapers (no parts nested inside others: without a depth
    // buffer they would fight).
    cyl(
      hip + Vector3(0, -0.01 * bb, 0),
      kn + Vector3(0, 0.03 * bb, 0),
      p.thighR * 1.05,
      p.kneeR * 1.15,
      {J.upperLeg(side): 1},
      plating,
      p0: 4,
    );
    ball(
      hard,
      kn + Vector3(0, 0, 0.004 * bb),
      Vector3.all(p.kneeR * 1.15),
      {J.upperLeg(side): 0.5, J.lowerLeg(side): 0.5},
      sides: seg,
      rings: 3,
      uv: joint,
    );
    cyl(
      kn + Vector3(0, -0.035 * bb, 0),
      an + Vector3(0, 0.02 * bb, 0),
      p.calfR * 1.3,
      p.ankleR * 1.7,
      {J.lowerLeg(side): 1},
      panel,
      p0: 4,
    );
  }
}
