import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mean brightness of [r] on [m]'s body page.
double _brightness(FacetModel m, TexRect r) {
  final k = m.look.textureScale, size = m.pageSize;
  var sum = 0.0, n = 0;
  for (var y = (r.y * k).round(); y < ((r.y + r.h) * k).round(); y++) {
    for (var x = (r.x * k).round(); x < ((r.x + r.w) * k).round(); x++) {
      final c = m.bodyPage[y * size + x];
      sum +=
          0.3 * ((c >> 16) & 0xFF) +
          0.59 * ((c >> 8) & 0xFF) +
          0.11 * (c & 0xFF);
      n++;
    }
  }
  return sum / n;
}

/// How many corners of [m]'s body mesh fall in [r] of the page.
int _cornersIn(FacetModel m, TexRect r) {
  final uv = m.parts['body']!.mesh.uvs;
  var n = 0;
  for (var i = 0; i + 1 < uv.length; i += 2) {
    final u = uv[i] * Tex.page, v = uv[i + 1] * Tex.page;
    if (u > r.x && u < r.x + r.w && v > r.y && v < r.y + r.h) n++;
  }
  return n;
}

void main() {
  final juno = facetBaseDesigns.first;

  test('the inside of the hand has a palm of its own, open or a fist', () {
    for (final fist in [false, true]) {
      final m = FacetModel.holding(
        juno.toSpec(),
        FacetLook.ps1,
        left: fist,
        right: fist,
      );
      expect(_cornersIn(m, Tex.palm), greaterThan(0), reason: 'fist: $fist');
      expect(_cornersIn(m, Tex.hand), greaterThan(0), reason: 'fist: $fist');
    }
  });

  test('palms are lighter than the backs of the hands on every skin', () {
    for (final t in skinTones) {
      final d = juno.copyWith(
        colors: {
          for (final e in juno.colors.entries)
            if (e.key != ColorChannel.skinShade) e.key: e.value,
          ColorChannel.skin: t.color,
        },
      );
      final m = FacetModel.build(d.toSpec());
      expect(
        _brightness(m, Tex.palm),
        greaterThan(_brightness(m, Tex.hand)),
        reason: t.id,
      );
    }
  });
}
