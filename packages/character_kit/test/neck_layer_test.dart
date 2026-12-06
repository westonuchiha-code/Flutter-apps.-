// Tops under open jackets, at the neck (owner, 2026-12-06: "when you're
// wearing a shirt and jacket ... some weird clipping on the neck with
// certain combinations"). Every top that can be worn under a jacket, under
// every jacket worn open, on every base body: it builds, and the top's
// collar stays inside the jacket's (the measure of
// apps/character_creator/tool/neck_sheet_test.dart, which draws them).
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/layer.dart';
import 'package:flutter_test/flutter_test.dart';

/// How far, in cm, the collars and neck of [s] stand out of each other:
/// the top's rings outside the jacket's (from the chest up to the higher
/// collar), the top's collar above the jacket's, and the neck outside
/// either collar.
double neckClip(FacetSpec s) {
  final top = s.torso.last, shell = s.outer.last;
  var out = 0.0;
  const steps = 24;
  final from = s.chestY, to = math.max(top.y, shell.y);
  for (var i = 0; i <= steps; i++) {
    final y = from + (to - from) * i / steps;
    final t = torsoOutlineAt(s.torso, y) ?? top;
    final j = y > shell.y ? shell : (torsoOutlineAt(s.outer, y) ?? shell);
    out = math.max(
      out,
      math.max(t.w - j.w, math.max(t.front - j.front, t.back - j.back)),
    );
  }
  double pos(double v) => v > 0 ? v : 0;
  double least(TorsoRing r) => math.min(r.w, math.min(r.front, r.back));
  final neck = s.neckR * 1.08;
  return (pos(out) +
          pos(top.y - shell.y) +
          pos(neck - least(shell)) +
          pos(neck - least(top))) *
      100;
}

void main() {
  final tops = [
    for (final p in FacetParts.inSlot(PartSlot.top))
      if (p is TopPart && p.fit != null) p.id,
  ];
  final jackets = [
    for (final p in FacetParts.inSlot(PartSlot.top))
      if (p is TopPart && p.isOuter) p.id,
  ];

  List<(String, FacetSpec)> pairs() => [
    for (final base in facetBaseDesigns)
      for (final t in tops)
        for (final j in jackets)
          if (t != j)
            if (base.copyWith(top: t, outer: j, outerOpen: true) case final d
                when d.validate().isEmpty)
              if (d.toSpec() case final s when s.outer.isNotEmpty)
                ('${base.name}: $t under $j', s),
  ];

  test('every top builds under every open jacket', () {
    final failed = <String>[];
    var n = 0;
    for (final (what, s) in pairs()) {
      n++;
      try {
        FacetModel.build(s);
      } catch (e) {
        failed.add('$what: ${'$e'.split('\n').first}');
      }
    }
    expect(n, greaterThan(100));
    expect(failed, isEmpty);
  });

  test('a top under an open jacket keeps its collar inside the jacket', () {
    final clipping = <String>[];
    for (final (what, s) in pairs()) {
      final cm = neckClip(s);
      if (cm > 0.3) clipping.add('$what: ${cm.toStringAsFixed(2)} cm');
    }
    expect(clipping, isEmpty);
  });

  test('a jacket worn as the top paints by its own rings', () {
    // (Under an open jacket the top's rings are moved to the shell's
    // heights; its painter still finds its own collar and hem.)
    final base = facetBaseDesigns.first;
    for (final j in jackets) {
      final alone = base.copyWith(top: j).toSpec();
      for (final o in jackets) {
        if (o == j) continue;
        final d = base.copyWith(top: j, outer: o, outerOpen: true);
        if (d.validate().isNotEmpty) continue;
        final s = d.toSpec();
        expect(s.topRings.length, alone.torso.length, reason: '$j under $o');
        expect(s.topRings.last.y, closeTo(alone.torso.last.y, 1e-9));
      }
    }
  });
}
