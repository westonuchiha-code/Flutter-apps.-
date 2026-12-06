import 'dart:convert';

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a weapon design reads back as it was saved', () {
    for (final t in weaponTypes) {
      for (final c in t.colourways) {
        final d = WeaponDesign(t.id, c.id, 'My ${c.label}');
        final back = WeaponDesign.fromJson(jsonDecode(jsonEncode(d.toJson())));
        expect(back, d);
        expect(back!.label, 'My ${c.label}');
        expect(d.toJson()['kind'], WeaponDesign.kind);
      }
    }
    // Built-ins are named by their colourway and type.
    expect(const WeaponDesign('kiteShield', 'moss').label, 'Moss kite shield');
    // An old file without kind or name still reads; others do not.
    expect(
      WeaponDesign.fromJson({'type': 'shortSword', 'colourway': 'ember'}),
      const WeaponDesign('shortSword', 'ember'),
    );
    expect(WeaponDesign.fromJson({'type': 'axe'}), isNull);
    expect(
      WeaponDesign.fromJson({'kind': 'ride', 'type': 'shortSword'}),
      isNull,
    );
    for (final t in weaponTypes) {
      expect(buildWeaponModel(WeaponDesign(t.id)), isNotNull);
    }
  });

  test('a character saves with and without weapons', () {
    final plain = facetBaseDesigns.first;
    final j = plain.toJson();
    expect(j.containsKey('weapons'), isFalse, reason: 'old files unchanged');
    final back = CharacterDesign.fromJson(jsonDecode(jsonEncode(j)));
    expect(back.rightHand, isNull);
    expect(back.leftArm, isNull);

    const sword = WeaponDesign('longSword', 'dusk', 'Night edge');
    const shield = WeaponDesign('roundShield', 'plum');
    final armed = plain
        .withWeapon(WeaponCarry.rightHand, sword)
        .withWeapon(WeaponCarry.leftForearm, shield);
    expect(armed.validate(), isEmpty);
    final read = CharacterDesign.fromJson(
      jsonDecode(jsonEncode(armed.toJson())),
    );
    expect(read.rightHand, sword);
    expect(read.leftArm, shield);
    expect(jsonEncode(read.toJson()), jsonEncode(armed.toJson()));

    // Changing something else keeps them; taking one off leaves the other.
    expect(armed.copyWith(hair: plain.hair).rightHand, sword);
    expect(armed.withoutOuter.leftArm, shield);
    final one = armed.withWeapon(WeaponCarry.rightHand, null);
    expect(one.rightHand, isNull);
    expect(one.leftArm, shield);

    // A shield in the hand is wrong (and is dropped when read).
    final wrong = plain.withWeapon(WeaponCarry.rightHand, shield);
    expect(wrong.validate(), isNotEmpty);
    expect(
      CharacterDesign.fromJson(jsonDecode(jsonEncode(wrong.toJson())))
          .rightHand,
      isNull,
    );
  });
}
