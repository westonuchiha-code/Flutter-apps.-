import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

/// The hair of a model, welded (its polygons' corners joined where they
/// meet) and split into its pieces, measured against the head's own
/// facets.
class _Hair {
  _Hair(this.spec, List<double> pos, List<int> idx) {
    final key = <String, int>{};
    final at = <int>[];
    for (var i = 0; i < pos.length; i += 3) {
      final k = [for (var j = 0; j < 3; j++) (pos[i + j] * 1e5).round()]
          .join(',');
      at.add(
        key.putIfAbsent(k, () {
          points.add((pos[i], pos[i + 1], pos[i + 2]));
          return points.length - 1;
        }),
      );
    }
    for (var t = 0; t < idx.length; t += 3) {
      tris.add((at[idx[t]], at[idx[t + 1]], at[idx[t + 2]]));
    }
    // Pieces: triangles that share corners.
    final up = List<int>.generate(points.length, (i) => i);
    int find(int i) {
      while (up[i] != i) {
        up[i] = up[up[i]];
        i = up[i];
      }
      return i;
    }

    for (final (a, b, c) in tris) {
      up[find(b)] = find(a);
      up[find(c)] = find(a);
    }
    final ids = <int, int>{};
    for (final (a, _, _) in tris) {
      ids.putIfAbsent(find(a), () => ids.length);
    }
    piece = [for (final (a, _, _) in tris) ids[find(a)]!];
    pieces = ids.length;
  }

  final FacetSpec spec;
  final points = <(double, double, double)>[];
  final tris = <(int, int, int)>[];
  late final List<int> piece;
  late final int pieces;

  double get hh => spec.head.height;

  /// Head heights above the chin.
  double y(int p) => (points[p].$2 - spec.chinY) / hh;

  /// Twelfths of a turn round the head from the back (as the hair code
  /// counts them).
  double angle(int p) {
    final (x, _, z) = points[p];
    return math.atan2(x, -(z - spec.headZ)) * 6 / math.pi;
  }

  /// How far the point ([x], [py], [z]) stands out from the head's own
  /// surface, in head heights (below 0: inside it).
  double offAt(double x, double py, double z) {
    final ((cx, cz), (sx, sz)) = headSurfaceToward(
      spec,
      (py - spec.chinY) / hh,
      x,
      z,
    );
    double d(double ax, double az) =>
        math.sqrt((ax - cx) * (ax - cx) + (az - cz) * (az - cz));
    return (d(x, z) - d(sx, sz)) / hh;
  }

  double off(int p) => offAt(points[p].$1, points[p].$2, points[p].$3);

  /// The corners of piece [i].
  Set<int> cornersOf(int i) => {
    for (final (t, (a, b, c)) in tris.indexed)
      if (piece[t] == i) ...[a, b, c],
  };

  /// Whether piece [i] is a cap over the skull: round the head all the
  /// way below the crown, and up over it.
  bool isCap(int i) {
    final c = cornersOf(i);
    final bins = {
      for (final p in c)
        if (y(p) < 0.9) (angle(p) + 6.5).floor() % 12,
    };
    return bins.length == 12 && c.any((p) => y(p) > 0.95);
  }

  /// The caps' pieces.
  late final List<int> caps = [
    for (var i = 0; i < pieces; i++)
      if (isCap(i)) i,
  ];

  /// The open edges of piece [i] (an edge only one of its triangles
  /// has), but not those of a clump hanging from it (to a point that is
  /// the corner of one triangle only): the cap's own lower edge.
  List<(int, int)> rimOf(int i) {
    final count = <(int, int), int>{};
    final uses = <int, int>{};
    for (final (t, (a, b, c)) in tris.indexed) {
      if (piece[t] != i) continue;
      for (final (p, q) in [(a, b), (b, c), (c, a)]) {
        final e = p < q ? (p, q) : (q, p);
        count[e] = (count[e] ?? 0) + 1;
      }
      for (final p in [a, b, c]) {
        uses[p] = (uses[p] ?? 0) + 1;
      }
    }
    return [
      for (final e in count.entries)
        if (e.value == 1 && uses[e.key.$1]! > 1 && uses[e.key.$2]! > 1) e.key,
    ];
  }

  /// The widest a gap between the caps' edges and the head is (their
  /// corners and the middles of their edges, up to the crown), and the
  /// deepest the head pokes through them, in head heights.
  (double gap, double poke) capEdge() {
    var gap = 0.0, poke = 0.0;
    for (final i in caps) {
      for (final (p, q) in rimOf(i)) {
        if (math.min(y(p), y(q)) > 1.0) continue;
        final (ax, ay, az) = points[p];
        final (bx, by, bz) = points[q];
        for (final d in [
          off(p),
          off(q),
          offAt((ax + bx) / 2, (ay + by) / 2, (az + bz) / 2),
        ]) {
          gap = math.max(gap, d);
          poke = math.min(poke, d);
        }
      }
    }
    return (gap, -poke);
  }

  /// Where the caps' lower edge is round the head at [a] (twelfths of a
  /// turn): the height of the edge's corner nearest that way.
  double capEdgeAt(double a) {
    var best = double.infinity, at = 0.0;
    for (final i in caps) {
      for (final (p, q) in rimOf(i)) {
        for (final c in [p, q]) {
          var d = (angle(c) - a).abs() % 12;
          d = math.min(d, 12 - d);
          if (d < best) {
            best = d;
            at = y(c);
          }
        }
      }
    }
    return at;
  }

  /// The other pieces' highest corners.
  List<int> tops() {
    final top = <int, int>{};
    final capSet = caps.toSet();
    for (final (t, (a, b, c)) in tris.indexed) {
      final i = piece[t];
      if (capSet.contains(i)) continue;
      for (final p in [a, b, c]) {
        if (top[i] == null || y(p) > y(top[i]!)) top[i] = p;
      }
    }
    return [...top.values];
  }

  /// How far [p] is from the head's axis, in metres.
  double reach(int p) {
    final (x, _, z) = points[p];
    return math.sqrt(x * x + (z - spec.headZ) * (z - spec.headZ));
  }
}

_Hair _hairOf(CharacterDesign d) {
  final spec = d.toSpec();
  final m = FacetModel.build(spec).parts['hair']!.mesh;
  return _Hair(spec, m.positions, m.indices);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final styles = [for (final p in FacetParts.inSlot(PartSlot.hair)) p.id];

  // (A head is about 24 cm tall on an adult: 0.015 of it is under 4 mm.)
  const most = 0.015;

  // Blocky stepped hair is a bell of tiers open beneath, widest at the
  // jaw: its lower edge is a hem that hangs, not a cap's edge.
  const hems = {'steppedBlocks'};

  group('hair meets the head', () {
    test('every cap of hair sits on it: nothing shows under its edge', () {
      final gaps = <String>[];
      for (final id in styles) {
        if (hems.contains(id)) continue;
        for (final d in facetBaseDesigns) {
          final h = _hairOf(d.copyWith(hair: id));
          final (gap, poke) = h.capEdge();
          if (gap > most) {
            gaps.add('$id on ${d.name}: ${gap.toStringAsFixed(3)}');
          }
          // (Nor does the head come through it much between its corners:
          // what does stays under the hair's draw-order bias.)
          if (poke > 0.07) {
            gaps.add(
              '$id on ${d.name}: the head through it by '
              '${poke.toStringAsFixed(3)}',
            );
          }
        }
      }
      expect(gaps, isEmpty);
    });

    test('locs and braids: the ones by the face hang from the hairline, '
        'not from the cheeks', () {
      for (final id in ['locsLong', 'locsGoddess', 'boxBraids']) {
        for (final d in facetBaseDesigns) {
          final h = _hairOf(d.copyWith(hair: id));
          final front = [
            for (final top in h.tops())
              if (h.angle(top).abs() > 3.4) top,
          ];
          expect(front, isNotEmpty, reason: '$id on ${d.name}');
          for (final top in front) {
            // Its root up under the cap, on the scalp (the middle of the
            // rope's first ring: its three highest corners).
            final edge = h.capEdgeAt(h.angle(top));
            expect(h.y(top), greaterThan(edge), reason: '$id on ${d.name}');
            final i =
                h.piece[h.tris.indexWhere(
                  (t) => t.$1 == top || t.$2 == top || t.$3 == top,
                )];
            final root =
                (h.cornersOf(i).toList()
                      ..sort((a, b) => h.y(b).compareTo(h.y(a))))
                    .take(3)
                    .toList();
            double mean(double Function((double, double, double)) f) =>
                root.map((p) => f(h.points[p])).reduce((a, b) => a + b) /
                root.length;
            final off = h.offAt(
              mean((p) => p.$1),
              mean((p) => p.$2),
              mean((p) => p.$3),
            );
            expect(off, lessThan(0.04), reason: '$id on ${d.name}');
          }
        }
      }
    });

    test('bald is a round head: the scalp on the skull, round over the '
        'crown, no block on top', () {
      for (final d in facetBaseDesigns) {
        final h = _hairOf(d.copyWith(hair: 'baldShadow'));
        expect(h.caps, hasLength(1), reason: d.name);
        final c = h.cornersOf(h.caps.single);
        var wide = 0.0;
        for (final p in c) {
          if (h.y(p) > 0.84) continue;
          // On the skull.
          expect(h.off(p), inInclusiveRange(0, most), reason: d.name);
          wide = math.max(wide, h.reach(p));
        }
        for (final p in c) {
          // Closing in over the crown, not standing out as a lid.
          if (h.y(p) > 1.0) {
            expect(h.reach(p), lessThan(wide * 0.55), reason: d.name);
          }
          expect(h.y(p), lessThanOrEqualTo(1.05), reason: d.name);
        }
      }
    });
  });
}
