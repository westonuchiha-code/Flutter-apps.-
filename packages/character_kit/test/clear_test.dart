import 'dart:convert';

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

CharacterDesign _wearing(
  Map<PartSlot, String> worn,
  Map<String, String> clear,
) => junoDesign.copyWith(
  accessories: {...junoDesign.accessories, ...worn},
  clear: clear,
);

Iterable<Surface> _surfaces(Node n) sync* {
  if (n.material != null) yield n.material!;
  for (final p in n.parts ?? const <(int, int, Surface)>[]) {
    yield p.$3;
  }
  for (final c in n.children) {
    yield* _surfaces(c);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every tint has its own id and a kind', () {
    expect({for (final t in clearTints) t.id}.length, clearTints.length);
    expect(clearTint('glass.ruby')!.kind, ClearKind.glass);
    expect(clearTint('nope'), isNull);
  });

  test('a design keeps its see-through choices and drops unknown ones', () {
    final d = _wearing(
      {PartSlot.face: 'face_round_wood', PartSlot.ears: 'ear_big_hoop'},
      {'face': 'glass.smoke', 'ears': 'plastic.purple'},
    );
    expect(d.validate(), isEmpty);
    final back = CharacterDesign.fromJson(
      jsonDecode(jsonEncode(d.toJson())) as Map<String, Object?>,
    );
    expect(back.clear, d.clear);
    expect(back.clearAt('ears')!.label, 'Atomic purple');
    expect(d.withClear('ears', null).clear, {'face': 'glass.smoke'});
    final j = d.toJson()..['clear'] = {'face': 'gold', 'top': 'glass.ruby'};
    expect(CharacterDesign.fromJson(j).clear, isEmpty);
    // (Old files have none.)
    final old = d.toJson()..remove('clear');
    expect(CharacterDesign.fromJson(old).clear, isEmpty);
  });

  test('glasses get see-through lenses; jewellery goes see-through whole', () {
    for (final id in [
      'face_round_wood',
      'face_spiral_nerd',
      'face_tiny_oval',
    ]) {
      final plain = FacetModel.build(
        _wearing({PartSlot.face: id}, const {}).toSpec(),
      );
      final clear = FacetModel.build(
        _wearing({PartSlot.face: id}, {'face': 'glass.cobalt'}).toSpec(),
      );
      expect(plain.parts.containsKey('clear:face'), isFalse, reason: id);
      expect(
        clear.parts['clear:face']!.mesh.triangleCount,
        greaterThan(0),
        reason: id,
      );
      // (The frames stay on the gear page.)
      expect(
        clear.parts['gear']!.mesh.triangleCount,
        greaterThan(0),
        reason: id,
      );
      expect(
        takesClear(
          FacetParts.find(PartSlot.face, id)! as AccessoryPart,
          plain.spec,
        ),
        isTrue,
        reason: id,
      );
    }
    final wrist = FacetModel.build(
      _wearing(
        {PartSlot.wrists: 'wrist_beads'},
        {'wrists': 'plastic.pink'},
      ).toSpec(),
    );
    expect(wrist.parts['clear:wrists']!.mesh.triangleCount, greaterThan(0));
    // Earrings that hang are moving parts: they are drawn see-through.
    final ears = FacetModel.build(
      _wearing(
        {PartSlot.ears: 'ear_big_hoop'},
        {'ears': 'glass.amber'},
      ).toSpec(),
    );
    expect(ears.moverSlots.where((s) => s == 'ears'), isNotEmpty);
  });

  test(
    'see-through parts are drawn with clear surfaces in their tint',
    () async {
      final d = _wearing(
        {
          PartSlot.face: 'face_round_wood',
          PartSlot.ears: 'ear_big_hoop',
          PartSlot.wrists: 'wrist_beads',
        },
        {
          'face': 'glass.ruby',
          'ears': 'plastic.green',
          'wrists': 'glass.clear',
        },
      );
      final c = await buildFacet(d.toSpec());
      final clear = [
        for (final s in _surfaces(c.root))
          if (s.clear != null) s,
      ];
      expect(
        {for (final s in clear) s.color},
        {
          clearTint('glass.ruby')!.color,
          clearTint('plastic.green')!.color,
          clearTint('glass.clear')!.color,
        },
      );
      expect(clear.every((s) => s.texture == null), isTrue);
      c.dispose();
    },
  );

  test('weapon parts in clear plastic and glass', () async {
    final d = WeaponDesign('longSword');
    final blade = d.partAt(WeaponSlot.blade)!;
    final mat = blade.option('material')!;
    final ruby = clearTint('glass.ruby')!;
    final i = mat.clearIndex(ruby);
    expect(mat.labels[i], ruby.label);
    expect(mat.swatch(d.weaponTypeOf!.colourways.first, i), ruby.color);
    final glass = d.withOption(WeaponSlot.blade, mat, i.toDouble());
    // (Saved and read back as it was.)
    expect(
      WeaponDesign.fromJson(jsonDecode(jsonEncode(glass.toJson()))),
      glass,
    );
    final plain = buildWeaponModel(d)!;
    final m = buildWeaponModel(glass)!;
    expect(plain.clear, isEmpty);
    expect(m.clear.single.$3, ClearKind.glass);
    expect(m.triangleCount, plain.triangleCount);
    final w = await instantiateWeapon(m);
    final parts = w.node.parts!;
    expect(parts.first.$3.clear, isNull);
    expect(parts.last.$3.clear, same(Clear.glass));
    final (start, count, _) = m.clear.single;
    expect(start + count, m.triangleCount);
    w.dispose();
  });
}
