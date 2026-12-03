import 'dart:convert';

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;
import 'package:ride_kit/ride_kit.dart';

void main() {
  ItemDesign painted() {
    final a = PaintedArt(DeckTemplate.width, DeckTemplate.height);
    for (var y = 50; y < 80; y++) {
      for (var x = 10; x < 30; x++) {
        a.pixels[y * a.width + x] = 0xFF12F0E4;
      }
    }
    final d = skateboardType.start;
    return RideKit.repair(
      d.copyWith(parts: {...d.parts, 'graphic': ownArt}, art: {deckArt: a}),
    );
  }

  test('a painted deck survives JSON, repair and shuffles of other areas', () {
    final d = painted();
    expect(RideKit.validate(d), isEmpty);
    final back = ItemDesign.fromJson(jsonDecode(jsonEncode(d.toJson())));
    expect(back.parts['graphic'], ownArt);
    expect(back.art[deckArt]!.pixels, d.art[deckArt]!.pixels);
    expect(RideKit.repair(back).art[deckArt]!.at(20, 60), 0xFF12F0E4);
    final s = RideKit.shuffle(d, 'wheels', 3);
    expect(s.parts['graphic'], ownArt);
    expect(s.art[deckArt], isNotNull);
  });

  test('shuffle never picks "paint your own"', () {
    for (var seed = 0; seed < 200; seed++) {
      final s = RideKit.shuffle(skateboardType.start, null, seed);
      expect(s.parts['graphic'], isNot(ownArt));
    }
  });

  test('the painting is on the built deck; no painting is a bare deck', () {
    final d = painted();
    final with_ = buildRideModel(d, FacetLook.ps1);
    final bare = buildRideModel(d.copyWith(art: const {}), FacetLook.ps1);
    final none = buildRideModel(
      d.copyWith(parts: {...d.parts, 'graphic': 'none'}),
      FacetLook.ps1,
    );
    expect(bare.page, none.page);
    expect(with_.page, isNot(none.page));
  });

  test('the template marks the deck, its bolts and its trucks', () {
    final t = DeckTemplate.of(skateboardType.start);
    expect(t.on(20, 64), isTrue);
    expect(t.bolts, hasLength(8));
    expect(t.trucks, hasLength(2));
    expect(t.trucks.first.$2, lessThan(t.trucks.last.$2));
    for (final (x, y) in t.bolts) {
      expect(t.on(x.floor(), y.floor()), isTrue);
    }
  });
}
