import 'dart:convert';
import 'dart:math' as math;

import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

/// [d] builds a mesh small enough for the PS1 look, every corner a
/// number and every picture coordinate on the page.
void _valid(WeaponDesign d, String why) {
  final m = buildWeaponModel(d);
  expect(m, isNotNull, reason: why);
  expect(m!.triangleCount, inInclusiveRange(30, 1400), reason: why);
  expect(m.mesh.positions.every((v) => v.isFinite), isTrue, reason: why);
  expect(m.mesh.normals.every((v) => v.isFinite), isTrue, reason: why);
  expect(m.mesh.uvs.every((v) => v >= 0 && v <= 1), isTrue, reason: why);
  final n = m.mesh.positions.length ~/ 3;
  expect(m.mesh.indices.every((i) => i < n), isTrue, reason: why);
  expect(m.page.length, WeaponModel.pageW * WeaponModel.pageH);
  // (Nothing flies off: a weapon stays within arm's reach.)
  final b = m.mesh.bounds;
  for (var k = 0; k < 3; k++) {
    expect(b[k + 3] - b[k], lessThan(2.2), reason: why);
  }
}

/// [d] with every option of every part set to [t] of its range (0 to 1).
WeaponDesign _allAt(WeaponDesign d, double t) {
  var out = d;
  final kind = d.weaponTypeOf!.kind;
  for (final slot in weaponSlotsOf(kind)) {
    final parts = slot == WeaponSlot.extras ? out.extras : [out.partAt(slot)!];
    for (final p in parts) {
      for (final o in p.options) {
        final v = o.isChoice
            ? (t * (o.labels.length - 1)).roundToDouble()
            : o.min + (o.max - o.min) * t;
        out = out.withOption(slot, o, v);
      }
    }
  }
  return out;
}

void main() {
  test('the part lists: ids unique, every slot filled', () {
    for (final slot in WeaponSlot.values) {
      final parts = weaponPartsOf(slot);
      expect(parts, isNotEmpty, reason: slot.name);
      final ids = parts.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length, reason: slot.name);
      for (final p in parts) {
        expect(p.slot, slot);
        expect(weaponPart(slot, p.id), p);
        final oids = p.options.map((o) => o.id).toList();
        expect(oids.toSet().length, oids.length, reason: p.id);
        for (final o in p.options) {
          expect(o.clamp(o.value), o.value, reason: '${p.id}.${o.id}');
          expect(o.format(o.value), isNotEmpty);
        }
      }
    }
    expect(weaponPartsOf(WeaponSlot.blade).length, greaterThanOrEqualTo(15));
    expect(weaponPartsOf(WeaponSlot.shape).length, greaterThanOrEqualTo(13));
    // Extras' options are told apart by their ids alone.
    final extraIds = [
      for (final p in weaponPartsOf(WeaponSlot.extras))
        for (final o in p.options) o.id,
    ];
    expect(extraIds.toSet().length, extraIds.length);
    // The old and new looks Fable redrew are both offered.
    for (final (slot, ids) in [
      (WeaponSlot.blade, ['paddle', 'paddleFirst']),
      (WeaponSlot.blade, ['crescent', 'crescentFirst']),
      (WeaponSlot.blade, ['kampilan', 'kampilanFirst']),
      (WeaponSlot.guard, ['basket', 'basketFirst']),
      (WeaponSlot.shape, ['pavise', 'paviseFirst']),
      (WeaponSlot.face, ['mosaic', 'mosaicFine']),
    ]) {
      for (final id in ids) {
        expect(weaponPart(slot, id), isNotNull, reason: id);
      }
    }
    final tooth = weaponPart(
      WeaponSlot.blade,
      'paddleFirst',
    )!.option('toothMaterial')!;
    expect(tooth.labels[tooth.value.round()], 'Jewel and black');
  });

  test('every design is its parts: old saves stay as they were', () {
    for (final t in weaponTypes) {
      final d = WeaponDesign(t.id, t.colourways.last.id, 'Old');
      expect(d.normalized, d, reason: t.id);
      expect(d.custom, isFalse);
      for (final slot in weaponSlotsOf(t.kind)) {
        if (slot == WeaponSlot.extras) continue;
        expect(d.partAt(slot), isNotNull, reason: '${t.id} ${slot.name}');
        // Choosing the part it has changes nothing.
        expect(d.withPart(d.partAt(slot)!), d, reason: '${t.id} ${slot.name}');
      }
      // A file with the parts spelled out is the same design.
      final spelled = WeaponDesign.fromJson({
        'kind': 'weapon',
        'type': t.id,
        'colourway': t.colourways.last.id,
        'name': 'Old',
        'parts': {
          for (final slot in weaponSlotsOf(t.kind))
            if (slot != WeaponSlot.extras) slot.name: d.partAt(slot)!.id,
        },
      });
      expect(spelled, d, reason: t.id);
      expect(
        buildWeaponModel(spelled!)!.mesh.positions,
        buildWeaponModel(d)!.mesh.positions,
        reason: t.id,
      );
      expect(buildWeaponModel(d)!.settles, t.settles, reason: t.id);
    }
  });

  test('every part fits every weapon of its kind', () {
    for (final t in weaponTypes) {
      final d = WeaponDesign(t.id);
      for (final slot in weaponSlotsOf(t.kind)) {
        for (final p in weaponPartsOf(slot)) {
          final m = d.withPart(p);
          _valid(m, '${t.id} + ${slot.name} ${p.id}');
        }
      }
    }
  });

  test('every option at its ends builds', () {
    for (final kind in WeaponKind.values) {
      final base = WeaponDesign(weaponTypesOf(kind).first.id);
      for (final slot in weaponSlotsOf(kind)) {
        for (final p in weaponPartsOf(slot)) {
          var d = base.withPart(p);
          if (slot == WeaponSlot.extras && !d.extras.contains(p)) {
            d = d.withPart(p);
          }
          for (final t in [0.0, 0.5, 1.0]) {
            _valid(_allAt(d, t), '${p.id} at $t');
          }
        }
      }
    }
  });

  test('random mixes build', () {
    final r = math.Random(7);
    T pick<T>(List<T> l) => l[r.nextInt(l.length)];
    for (var i = 0; i < 400; i++) {
      final t = pick(weaponTypes);
      var d = WeaponDesign(t.id, pick(t.colourways).id);
      for (final slot in weaponSlotsOf(t.kind)) {
        if (slot == WeaponSlot.extras) {
          for (final e in weaponPartsOf(slot)) {
            if (r.nextDouble() < 0.3) d = d.withPart(e);
          }
        } else {
          d = d.withPart(pick(weaponPartsOf(slot)));
        }
      }
      d = _allAt(d, r.nextDouble());
      _valid(d, jsonEncode(d.toJson()));
      // And it reads back the same.
      expect(WeaponDesign.fromJson(jsonDecode(jsonEncode(d.toJson()))), d);
    }
  });

  test('options clamp, junk is dropped', () {
    const d = WeaponDesign('glassPaddle', 'obsidian', 'Club');
    final blade = d.partAt(WeaponSlot.blade)!;
    final teeth = blade.option('teeth')!;
    expect(d.option(WeaponSlot.blade, teeth), 5);
    final many = d.withOption(WeaponSlot.blade, teeth, 99);
    expect(many.option(WeaponSlot.blade, teeth), teeth.max);
    final none = d.withOption(WeaponSlot.blade, teeth, -3.7);
    expect(none.option(WeaponSlot.blade, teeth), 0);
    final len = blade.option('length')!;
    expect(
      d.withOption(WeaponSlot.blade, len, 9).option(WeaponSlot.blade, len),
      len.max,
    );
    // Setting an option back to its value drops it.
    expect(many.withOption(WeaponSlot.blade, teeth, 5), d);
    // Teeth change the mesh, their count its size.
    final m0 = buildWeaponModel(none)!, m1 = buildWeaponModel(d)!;
    final m2 = buildWeaponModel(many)!;
    expect(m0.triangleCount, lessThan(m1.triangleCount));
    expect(m1.triangleCount, lessThan(m2.triangleCount));
    // A longer blade is longer.
    double length(WeaponModel m) => m.mesh.bounds[5] - m.mesh.bounds[2];
    expect(
      length(buildWeaponModel(d.withOption(WeaponSlot.blade, len, 1.4))!),
      greaterThan(length(m1) + 0.15),
    );

    final read = WeaponDesign.fromJson({
      'kind': 'weapon',
      'type': 'glassPaddle',
      'parts': {'blade': 'nope', 'rim': 'metal', 'guard': 'wings', 'x': 'y'},
      'options': {
        'blade.teeth': 40,
        'blade.what': 3,
        'guard.width': 'wide',
        'shape.size': 1.2,
      },
    })!;
    // (No such blade; a rim is not a sword's; the guard is.)
    expect(read.parts, {'guard': 'wings'});
    expect(read.options, {'blade.teeth': 10.0});
    _valid(read, 'junk');
  });

  test('changing a part resets its options; extras switch on and off', () {
    const d = WeaponDesign('glassPaddle');
    final blade = d.partAt(WeaponSlot.blade)!;
    final wide = d.withOption(WeaponSlot.blade, blade.option('width')!, 1.4);
    final leaf = wide.withPart(weaponPart(WeaponSlot.blade, 'leaf')!);
    expect(leaf.options, isEmpty);
    expect(leaf.parts, {'blade': 'leaf'});
    // Back to the type's own: as made.
    expect(leaf.withPart(blade), d);

    const gun = WeaponDesign('gunShield');
    expect(gun.extras.map((e) => e.id), ['barrel']);
    final spokes = weaponPart(WeaponSlot.extras, 'spokes')!;
    final barrel = weaponPart(WeaponSlot.extras, 'barrel')!;
    final both = gun.withPart(spokes);
    expect(both.extras.map((e) => e.id), ['spokes', 'barrel']);
    final longer = both.withOption(
      WeaponSlot.extras,
      barrel.option('barrel')!,
      2,
    );
    expect(longer.extras.length, 2);
    final noBarrel = longer.withPart(barrel);
    expect(noBarrel.extras.map((e) => e.id), ['spokes']);
    expect(noBarrel.options, isEmpty, reason: "the barrel's length goes");
    expect(noBarrel.withPart(spokes).extras, isEmpty);
    _valid(longer, 'gun + spokes');
    // The buckler's own values stay while its parts do.
    const buckler = WeaponDesign('spokeBuckler');
    final tip = buckler.partAt(WeaponSlot.boss)!.option('tip')!;
    expect(buckler.option(WeaponSlot.boss, tip), 3);
    final plateBoss = buckler.withPart(weaponPart(WeaponSlot.boss, 'plate')!);
    expect(plateBoss.option(WeaponSlot.boss, tip), 0);
  });

  test('shapes settle, materials recolour', () {
    const kite = WeaponDesign('kiteShield');
    expect(buildWeaponModel(kite)!.settles, isTrue);
    final round = kite.withPart(weaponPart(WeaponSlot.shape, 'disc')!);
    expect(buildWeaponModel(round)!.settles, isFalse);
    // A material changes the picture's colours, not the shape.
    const sword = WeaponDesign('shortSword');
    final mat = sword.partAt(WeaponSlot.blade)!.option('material')!;
    final gold = sword.withOption(
      WeaponSlot.blade,
      mat,
      weaponMaterials.indexWhere((m) => m.id == 'gold').toDouble(),
    );
    final a = buildWeaponModel(sword)!, b = buildWeaponModel(gold)!;
    expect(b.mesh.positions, a.mesh.positions);
    expect(b.mesh.uvs, isNot(a.mesh.uvs));
    expect(weaponMaterialColor(a.colors, 0), isNull);
    expect(weaponMaterialColor(a.colors, 7), isNotNull);
  });

  test('a blade sits on its guard on every hilt', () {
    // The blade's base is never in front of the guard's top: no gap.
    for (final g in weaponPartsOf(WeaponSlot.guard)) {
      for (final bl in weaponPartsOf(WeaponSlot.blade)) {
        final d = const WeaponDesign('shortSword').withPart(g).withPart(bl);
        final m = buildWeaponModel(d)!;
        final grip = buildWeaponModel(
          d.withOption(
            WeaponSlot.blade,
            bl.option('length')!,
            bl.option('length')!.min,
          ),
        )!;
        expect(m.triangleCount, greaterThan(grip.triangleCount - 1));
        // (All one piece along the middle: no empty band of z.)
        final p = m.mesh.positions, ix = m.mesh.indices;
        final spans = <(double, double)>[];
        for (var t = 0; t < ix.length; t += 3) {
          var lo = double.infinity, hi = -double.infinity;
          for (var k = 0; k < 3; k++) {
            final z = p[ix[t + k] * 3 + 2];
            lo = math.min(lo, z);
            hi = math.max(hi, z);
          }
          spans.add((lo, hi));
        }
        spans.sort((a, b) => a.$1.compareTo(b.$1));
        var reach = spans.first.$2;
        for (final (lo, hi) in spans) {
          expect(
            lo,
            lessThan(reach + 0.003),
            reason: '${g.id} + ${bl.id}: a gap at z $reach',
          );
          reach = math.max(reach, hi);
        }
      }
    }
  });
}
