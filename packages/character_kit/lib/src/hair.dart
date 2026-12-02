import 'dart:math' as math;

import 'package:engine3d/engine3d.dart';

import 'atlas.dart';
import 'era.dart';
import 'geometry.dart';
import 'head.dart';
import 'rig.dart';
import 'spec.dart';

/// A stable hash of [s] (FNV-1a), for repeatable jitter.
int stableHash(String s) {
  var h = 0x811C9DC5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// The hair, built over the head (it all follows the head joint).
void buildHair(
  SkinBuilder b,
  Proportions p,
  HeadShape s,
  EraStyle era,
  bool hat,
) {
  final style = p.spec.hair;
  if (style == HairStyle.none || p.plan == BodyPlan.robot) return;
  final hh = s.hh;
  final at = Vector3(0, p.headY, 0);
  final w = {J.head: 1.0};
  final rnd = math.Random(stableHash(p.spec.name));
  final rect = Atlas.hair.inset(0.6, era.atlasSize);
  final sides = era.hairSides;
  double j(double a) => (rnd.nextDouble() - 0.5) * 2 * a;

  /// A shell over the scalp from the hairline up, [thick] off the head
  /// (thinner at the hairline so it hugs the face edge).
  void shell(double thick, {double lift = 0, double top = 1}) {
    final n = era.headSides;
    final rings = era.detail >= 2 ? 5 : (era.detail == 1 ? 3 : 2);
    final grid = <List<int>>[];
    for (var r = 0; r <= rings; r++) {
      final t = r / rings;
      final row = <int>[];
      for (var k = 0; k < n; k++) {
        final phi = -math.pi + 2 * math.pi * k / n;
        final f0 = HeadShape.hairline(style, phi) - 0.03;
        final f = lerp(f0, 0.995, math.pow(t, 0.8).toDouble());
        final out = r == 0 ? 0.004 * hh : thick * (0.55 + 0.45 * t) * top;
        final pos = s.surface(phi, math.min(f, 0.995), out: out);
        row.add(b.vertex(at + pos + Vector3(0, lift * t, 0), w));
      }
      grid.add(row);
    }
    final pole = b.vertex(
      at +
          s.surface(0, 1.0, out: 0) +
          Vector3(0, thick * 0.9 * top + lift, -0.03 * hh),
      w,
    );
    final inside = at + Vector3(0, s.y(0.6), 0);
    for (var r = 0; r < rings; r++) {
      for (var k = 0; k < n; k++) {
        final a = grid[r][k], c = grid[r][(k + 1) % n];
        final d = grid[r + 1][k], e = grid[r + 1][(k + 1) % n];
        final ua = rect.at(k / n, 1 - r / rings),
            uc = rect.at((k + 1) / n, 1 - r / rings);
        final ud = rect.at(k / n, 1 - (r + 1) / rings),
            ue = rect.at((k + 1) / n, 1 - (r + 1) / rings);
        b.triangle(a, c, e, ua, uc, ue, inside: inside);
        b.triangle(a, e, d, ua, ue, ud, inside: inside);
      }
    }
    for (var k = 0; k < n; k++) {
      b.triangle(
        pole,
        grid[rings][k],
        grid[rings][(k + 1) % n],
        rect.at(0.5, 0),
        rect.at(k / n, 0),
        rect.at((k + 1) / n, 0),
        inside: inside,
      );
    }
  }

  /// A spike from the scalp at (phi, f), pointing along [dir].
  void spike(
    double phi,
    double f,
    Vector3 dir,
    double len,
    double r, {
    double flatten = 0.7,
  }) {
    final root = at + s.surface(phi, f, out: -0.01 * hh);
    final d = dir.normalized();
    final mid = root + d * len * 0.5 + Vector3(0, 0.08 * len, 0);
    strand(
      b,
      [(root, r), (mid, r * 0.62), (root + d * len, r * 0.05)],
      w,
      sides: sides,
      uv: rect.at(0.5, 0.5),
      rect: rect,
      flatten: flatten,
      up: Vector3(-math.sin(phi), 0, -math.cos(phi)).cross(Vector3(0, 1, 0)),
    );
  }

  Vector3 outward(double phi, double up) =>
      Vector3(math.sin(phi), up, math.cos(phi));

  switch (style) {
    case HairStyle.fade:
      shell(0.035 * hh, top: hat ? 0.3 : 1);
    case HairStyle.swept:
      shell(0.06 * hh);
      if (!hat) {
        // A swept-back quiff: big flat locks rising off the forehead.
        final n = era.detail >= 1 ? 5 : 3;
        for (var i = 0; i < n; i++) {
          final x = (i - (n - 1) / 2) / n;
          spike(
            x * 1.2,
            0.84,
            Vector3(x * 0.3, 0.55, -1),
            0.55 * hh,
            0.15 * hh,
            flatten: 0.45,
          );
        }
      }
    case HairStyle.spiky:
      shell(0.07 * hh, top: hat ? 0.4 : 1);
      final n = switch (era.detail) {
        0 => 7,
        1 => 12,
        _ => 20,
      };
      // Fixed layout: crown spikes swept back and up, side spikes out,
      // fringe spikes hanging over the forehead (a game hero's hair).
      final layout = <(double, double, double, double, double)>[
        // phi, f, up, length, radius
        (math.pi, 0.86, 0.25, 0.62, 0.17),
        (2.4, 0.8, 0.15, 0.6, 0.16),
        (-2.4, 0.8, 0.15, 0.6, 0.16),
        (1.6, 0.78, 0.2, 0.5, 0.14),
        (-1.6, 0.78, 0.2, 0.5, 0.14),
        (0.35, 0.9, -1.3, 0.42, 0.12),
        (-0.35, 0.9, -1.3, 0.38, 0.12),
        (2.9, 0.98, 0.9, 0.55, 0.17),
        (-2.9, 0.98, 0.9, 0.5, 0.16),
        (0.0, 0.96, 1.6, 0.45, 0.15),
        (1.2, 0.93, 0.8, 0.48, 0.15),
        (-1.2, 0.93, 0.8, 0.48, 0.15),
        (2.0, 0.66, -0.4, 0.42, 0.12),
        (-2.0, 0.66, -0.4, 0.42, 0.12),
        (0.9, 0.86, -0.7, 0.36, 0.11),
        (-0.9, 0.86, -0.7, 0.36, 0.11),
        (2.6, 0.62, -0.6, 0.4, 0.12),
        (-2.6, 0.62, -0.6, 0.4, 0.12),
        (0.6, 1.0, 1.3, 0.42, 0.13),
        (-0.6, 1.0, 1.3, 0.42, 0.13),
      ];
      for (var i = 0; i < math.min(n, layout.length); i++) {
        final (phi, f, up, len, r) = layout[i];
        if (hat && f > 0.75 && up > -0.5) continue;
        final fringe = up < -1;
        final dir = fringe
            ? Vector3(math.sin(phi) * 0.3, up, 1.1)
            : outward(phi, up) + Vector3(0, 0.25, -0.55);
        spike(phi + j(0.06), f + j(0.02), dir, (len + j(0.05)) * hh, r * hh);
      }
    case HairStyle.afro:
      shell(0.03 * hh);
      {
        // A big ball centred on the crown and set back, so at brow height
        // it is behind the forehead and the face stays clear.
        final n = math.max(8, era.headSides);
        final rings = era.detail >= 2 ? 7 : (era.detail == 1 ? 5 : 4);
        final c = at + Vector3(0, s.y(hat ? 0.86 : 0.98), -0.1 * hh);
        final r = Vector3(0.76, hat ? 0.36 : 0.6, 0.72) * hh;
        final st = <Station>[];
        for (var i = 1; i < rings; i++) {
          final t = -math.pi / 2 + math.pi * i / rings;
          final lump = 1 + j(0.04);
          st.add(
            Station(
              c + Vector3(0, math.sin(t) * r.y, 0),
              math.cos(t) * r.x * lump,
              math.cos(t) * r.z * lump,
              p: 2.2,
              w: w,
              v: i / rings,
            ),
          );
        }
        loft(
          b,
          st,
          sides: n,
          rect: rect,
          capStartBulge: r.y * 0.1,
          capEndBulge: r.y * 0.22,
        );
      }
    case HairStyle.locs:
      shell(0.03 * hh);
      final n = switch (era.detail) {
        0 => 7,
        1 => 11,
        _ => 17,
      };
      for (var i = 0; i < n; i++) {
        // Around the sides and back, the front left open for the face.
        final phi = lerp(1.15, 2 * math.pi - 1.15, i / (n - 1)) + j(0.05);
        final a = phi > math.pi ? phi - 2 * math.pi : phi;
        final f = HeadShape.hairline(style, a) + 0.08;
        final root = at + s.surface(a, f, out: 0.0);
        final out = Vector3(math.sin(a), 0, math.cos(a));
        final len = (0.95 + j(0.12)) * hh;
        strand(
          b,
          [
            (root, 0.045 * hh),
            (root + out * 0.1 * hh + Vector3(0, -len * 0.35, 0), 0.042 * hh),
            (
              root + out * 0.16 * hh + Vector3(0, -len * 0.7, -0.02 * hh),
              0.04 * hh,
            ),
            (root + out * 0.2 * hh + Vector3(0, -len, -0.04 * hh), 0.03 * hh),
          ],
          w,
          sides: math.max(3, sides - 1),
          uv: rect.at(0.5, 0.5),
          rect: rect,
          pointed: false,
        );
      }
    case HairStyle.ponytail:
      shell(0.035 * hh);
      final tie = at + s.surface(math.pi, 0.72, out: 0.03 * hh);
      ball(
        b,
        tie,
        Vector3.all(0.07 * hh),
        w,
        sides: 6,
        rings: 3,
        uv: rect.at(0.5, 0.1),
      );
      strand(
        b,
        [
          (tie + Vector3(0, 0.02 * hh, -0.03 * hh), 0.1 * hh),
          (tie + Vector3(0, -0.12 * hh, -0.2 * hh), 0.13 * hh),
          (tie + Vector3(0, -0.45 * hh, -0.25 * hh), 0.1 * hh),
          (tie + Vector3(0, -0.8 * hh, -0.2 * hh), 0.02 * hh),
        ],
        w,
        sides: sides + 1,
        uv: rect.at(0.5, 0.5),
        rect: rect,
      );
    case HairStyle.long:
      shell(0.04 * hh);
      // A curtain falling from the sides and back to the shoulders (drawn
      // from both sides; open at the face).
      final n = era.headSides + 2;
      final levels = <(double f, double out, double drop)>[
        (0.62, 0.03, 0),
        (0.35, 0.06, 0),
        (0.05, 0.1, 0),
        if (era.detail >= 1) (-0.3, 0.16, 0.0),
        (-0.62, 0.2, 0),
      ];
      final grid = <List<int>>[];
      for (final (f, out, _) in levels) {
        final row = <int>[];
        for (var k = 0; k <= n; k++) {
          final a = lerp(1.3, 2 * math.pi - 1.3, k / n);
          final phi = a > math.pi ? a - 2 * math.pi : a;
          final fs = math.max(f, 0.2);
          final sp = s.surface(phi, fs, out: out * hh);
          row.add(b.vertex(at + Vector3(sp.x, s.y(f), sp.z), w));
        }
        grid.add(row);
      }
      for (var r = 0; r + 1 < grid.length; r++) {
        for (var k = 0; k < n; k++) {
          final ua = rect.at(k / n, r / (grid.length - 1));
          final uc = rect.at((k + 1) / n, r / (grid.length - 1));
          final ud = rect.at(k / n, (r + 1) / (grid.length - 1));
          final ue = rect.at((k + 1) / n, (r + 1) / (grid.length - 1));
          b.triangle(
            grid[r][k],
            grid[r][k + 1],
            grid[r + 1][k + 1],
            ua,
            uc,
            ue,
            slot: Slot.atlasTwoSided,
            inside: at,
          );
          b.triangle(
            grid[r][k],
            grid[r + 1][k + 1],
            grid[r + 1][k],
            ua,
            ue,
            ud,
            slot: Slot.atlasTwoSided,
            inside: at,
          );
        }
      }
    case HairStyle.buns:
      shell(0.035 * hh);
      for (final side in [1.0, -1.0]) {
        final c = at + s.surface(side * 0.95, 0.93, out: 0.08 * hh);
        ball(
          b,
          c,
          Vector3.all(0.17 * hh),
          w,
          sides: math.max(6, era.limbSides),
          rings: era.detail >= 1 ? 4 : 3,
          uv: rect.at(0.5, 0.5),
        );
      }
    case HairStyle.mohawk:
      final n = switch (era.detail) {
        0 => 5,
        1 => 7,
        _ => 10,
      };
      for (var i = 0; i < n; i++) {
        final t = i / (n - 1);
        // Over the top from the forehead to the back of the head.
        final phi = t < 0.5 ? 0.0 : math.pi;
        final f = t < 0.5
            ? lerp(0.86, 1.0, t * 2)
            : lerp(1.0, 0.6, (t - 0.5) * 2);
        final dir = Vector3(0, 1, lerp(0.5, -1.2, t));
        final root = at + s.surface(phi, math.min(f, 0.99), out: -0.01 * hh);
        strand(
          b,
          [(root, 0.13 * hh), (root + dir.normalized() * 0.42 * hh, 0.01 * hh)],
          w,
          sides: 4,
          uv: rect.at(0.5, 0.5),
          rect: rect,
          flatten: 0.3,
          up: Vector3(1, 0, 0),
        );
      }
    case HairStyle.none:
  }
}
