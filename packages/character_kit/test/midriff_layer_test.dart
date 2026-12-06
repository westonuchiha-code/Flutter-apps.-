// Crop tops under open jackets (owner, 2026-12-06: "the midriff on the
// ones you fixed with the jacket is fatter than it used to be ... it makes
// them all look fat"). A top shorter than the jacket over it keeps its own
// hem, and the bare midriff below it is the body's own waist: as wide as
// with no jacket, never the top's cloth tapering down painted as skin.
import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/layer.dart';
import 'package:character_kit/src/facet/wardrobe/jacket_paint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tops = [
    for (final p in FacetParts.inSlot(PartSlot.top))
      if (p is TopPart && p.fit != null) p.id,
  ];
  final jackets = [
    for (final p in FacetParts.inSlot(PartSlot.top))
      if (p is TopPart && p.isOuter) p.id,
  ];

  test('a crop top under an open jacket bares the body\'s own waist', () {
    const tolerance = 0.002; // (0.2 cm)
    final wrong = <String>[];
    var crops = 0;
    for (final base in facetBaseDesigns) {
      for (final t in tops) {
        if (base.outer != null) continue;
        final aloneD = base.copyWith(top: t);
        if (aloneD.validate().isNotEmpty) continue;
        final alone = aloneD.toSpec();
        final hem = foldedHemY(alone.torso);
        // The midriff: from the waistband (where the bottoms paint theirs)
        // up to the hem.
        final band = alone.spineY - 0.1 * (alone.neckY - alone.hipsY);
        if (hem == null || hem < band + 0.02) continue;
        for (final j in jackets) {
          if (j == t) continue;
          final d = base.copyWith(top: t, outer: j, outerOpen: true);
          // (Every pair keeps within its triangle budget.)
          final invalid = d.validate();
          if (invalid.isNotEmpty) {
            wrong.add('${base.name}: $t under $j: $invalid');
            continue;
          }
          final s = d.toSpec();
          if (s.outer.isEmpty) continue;
          crops++;
          final what = '${base.name}: $t under $j';
          // The hem is where the top alone has it, and its painter finds it
          // there.
          if ((topHemOf(s, -1) - hem).abs() > 1e-6) {
            wrong.add('$what: hem at ${topHemOf(s, -1)}, not $hem');
          }
          final paints = jacketTopRings(s).first.y;
          if (FacetParts.top(t)!.isOuter && (paints - hem).abs() > 0.006) {
            wrong.add('$what: painted hem at $paints, not $hem');
          }
          // The jacket stands clear of the hem (or hangs over it).
          final shell = torsoOutlineAt(s.outer, hem);
          final cloth = torsoOutlineAt(s.torso, hem)!;
          if (shell != null &&
              (cloth.w > shell.w ||
                  cloth.front > shell.front ||
                  cloth.back > shell.back)) {
            wrong.add('$what: the hem pokes out of the jacket');
          }
          // Under the hem (clear of its fold) down to the waistband: the
          // body's own width, all round.
          for (var i = 0; i <= 8; i++) {
            final y = band + (hem - 0.012 - band) * i / 8;
            final own = torsoOutlineAt(alone.torso, y)!;
            final now = torsoOutlineAt(s.torso, y)!;
            for (final (k, a, b) in [
              ('width', own.w, now.w),
              ('front', own.front, now.front),
              ('back', own.back, now.back),
            ]) {
              if ((b - a).abs() > tolerance) {
                wrong.add(
                  '$what: midriff $k ${(b * 100).toStringAsFixed(2)} cm at '
                  'y ${y.toStringAsFixed(3)}, the body\'s '
                  '${(a * 100).toStringAsFixed(2)} cm',
                );
                break;
              }
            }
          }
        }
      }
    }
    expect(crops, greaterThan(20));
    expect(wrong, isEmpty);
  });
}
