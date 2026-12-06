// A cropped top keeps its length under an open jacket (owner, 2026-12-05:
// a mid-cut shirt got longer when a jacket went on).
import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/layer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a cropped top keeps its hem under an open jacket', () {
    for (final base in facetBaseDesigns) {
      final alone = base.copyWith(top: 'top_crop_tee');
      final hem = foldedHemY(alone.toSpec().torso);
      expect(hem, isNotNull, reason: '${base.body}: the tee has a hem');
      for (final j in [
        'jacket_crop_bomber',
        'jacket_track_stripe',
        'jacket_windbreaker_colourblock',
      ]) {
        final s = alone.copyWith(outer: j, outerOpen: true).toSpec();
        expect(s.outer, isNotEmpty, reason: '${base.body} $j: worn open');
        expect(
          topHemOf(s, s.spineY),
          closeTo(hem!, 1e-9),
          reason: '${base.body} $j: the tee ends where it did',
        );
      }
    }
  });
}
