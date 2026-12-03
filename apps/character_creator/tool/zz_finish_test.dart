import 'package:character_creator/src/catalog.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finish', () {
    final out = <String>[];
    for (final (slot, key) in [
      (PartSlot.top, 'top'),
      (PartSlot.bottom, 'bottom'),
      (PartSlot.shoes, 'shoes'),
    ]) {
      for (final part in FacetParts.inSlot(slot)) {
        if (!(wardrobeParts.contains(part) ||
            part.defaultFinish != FabricFinish.painted))
          continue;
        final seen = <String>{};
        var bodies = 0;
        for (final base in [junoDesign, keiDesign, boDesign]) {
          if (!partsFor(base, slot).contains(part)) continue;
          bodies++;
          final d = switch (slot) {
            PartSlot.top => base.copyWith(top: part.id),
            PartSlot.bottom => base.copyWith(bottom: part.id),
            _ => base.copyWith(shoes: part.id),
          };
          for (final f in FabricFinish.values) {
            final m = FacetModel.build(d.copyWith(finishes: {key: f}).toSpec());
            seen.add('${base.name}${m.bodyPage.join(',').hashCode}');
          }
        }
        final perBody = seen.length;
        out.add(
          '$key ${part.id} variants=$perBody bodies=$bodies ${perBody == bodies ? 'NONE' : ''}',
        );
      }
    }
    // ignore: avoid_print
    print(out.join('\n'));
  });
}
