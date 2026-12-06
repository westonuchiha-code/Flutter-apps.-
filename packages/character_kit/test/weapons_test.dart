import 'dart:convert';

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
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

  test('the registry: kinds, ids, colourways and old saves', () {
    // The first saves' ids stay valid, in every colourway they had.
    for (final (id, cws) in const [
      ('shortSword', ['steel', 'ember', 'jade', 'candy']),
      ('longSword', ['knight', 'dusk', 'sunforge', 'glacier']),
      ('roundShield', ['crest', 'lagoon', 'plum', 'hornet']),
      ('kiteShield', ['royal', 'wildfire', 'orchid', 'moss']),
    ]) {
      for (final c in cws) {
        final d = WeaponDesign.fromJson({
          'kind': 'weapon',
          'type': id,
          'colourway': c,
          'name': 'Old',
        });
        expect(d, WeaponDesign(id, c, 'Old'));
        expect(d!.weaponTypeOf!.colourway(c).id, c);
      }
    }
    final ids = weaponTypes.map((t) => t.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'ids are unique');
    final swords = weaponTypesOf(WeaponKind.sword);
    final shields = weaponTypesOf(WeaponKind.shield);
    expect(swords.length, greaterThanOrEqualTo(12));
    expect(shields.length, greaterThanOrEqualTo(15));
    expect(swords.length + shields.length, weaponTypes.length);
    for (final t in swords) {
      expect(t.carry, WeaponCarry.rightHand, reason: t.id);
      expect(t.settles, isFalse, reason: t.id);
    }
    for (final t in shields) {
      expect(t.carry, WeaponCarry.leftForearm, reason: t.id);
    }
    expect(weaponType('kiteShield')!.settles, isTrue);
    expect(weaponType('pavise')!.settles, isTrue);
    for (final t in weaponTypes) {
      final cids = t.colourways.map((c) => c.id).toList();
      expect(cids.toSet().length, cids.length, reason: t.id);
      expect(t.colourways.length, greaterThanOrEqualTo(3), reason: t.id);
      for (final c in t.colourways) {
        final m = buildWeaponModel(WeaponDesign(t.id, c.id))!;
        // Small enough for the PS1 look, and every corner a number.
        expect(m.triangleCount, inInclusiveRange(40, 700), reason: t.id);
        expect(m.mesh.positions.every((v) => v.isFinite), isTrue);
        expect(m.mesh.uvs.every((v) => v >= 0 && v <= 1), isTrue, reason: t.id);
        expect(m.page.length, WeaponModel.pageW * WeaponModel.pageH);
      }
      // Colourways change the page, not the mesh.
      final a = buildWeaponModel(WeaponDesign(t.id, t.colourways[0].id))!;
      final b = buildWeaponModel(WeaponDesign(t.id, t.colourways[1].id))!;
      expect(a.mesh.positions, b.mesh.positions, reason: t.id);
      expect(a.page, isNot(b.page), reason: t.id);
    }
  });

  test('a shield faces out to the front and side on the arm', () async {
    final s = facetBaseDesigns.first.toSpec();
    final c = await instantiateFacet(FacetModel.holding(s, FacetLook.ps1));
    for (final id in ['roundShield', 'pavise']) {
      final w = await instantiateWeapon(buildWeaponModel(WeaponDesign(id))!);
      attachWeapon(c, w);
      c.animate(0);
      final worlds = <Node, Matrix4>{};
      c.root.visit(Matrix4.identity(), (n, m) => worlds[n] = m.clone());
      final normal = worlds[w.node]!.getRotation().transform(Vector3(1, 0, 0))
        ..normalize();
      // (The figure faces +z, its left is +x.)
      expect(normal.z, greaterThan(0.45), reason: '$id faces the front');
      expect(normal.x, greaterThan(-0.1), reason: '$id not into the body');
      if (id == 'pavise') {
        final down = worlds[w.node]!.getRotation().transform(Vector3(0, -1, 0))
          ..normalize();
        expect(down.y, lessThan(-0.8), reason: 'its point hangs down');
      }
      w.dispose();
    }
    c.dispose();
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
