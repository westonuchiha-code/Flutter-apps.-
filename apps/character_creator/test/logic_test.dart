import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/controller.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('randomising gives designs that can be built', () {
    for (final start in facetBaseDesigns) {
      for (final what in Shuffle.values) {
        for (var seed = 1; seed <= 12; seed++) {
          final d = shuffle(start, what, seed * 31 + what.index);
          expect(
            d.validate(),
            isEmpty,
            reason: '$what $seed from ${start.name}',
          );
        }
      }
    }
  });

  test('a randomised tab keeps the rest of the character', () {
    final d = shuffle(junoDesign, Shuffle.hair, 5);
    expect(d.top, junoDesign.top);
    expect(d.body, junoDesign.body);
    final f = shuffle(junoDesign, Shuffle.face, 9);
    expect(f.hair, junoDesign.hair);
  });

  test('changing the body keeps the parts wearable', () {
    for (final b in FacetParts.inSlot(PartSlot.body)) {
      for (final start in facetBaseDesigns) {
        final d = repair(start.copyWith(body: b.id));
        expect(d.validate(), isEmpty, reason: '${start.name} as ${b.id}');
      }
    }
  });

  test('a new base colour drops its old shade', () {
    final d = withColors(junoDesign, {ColorChannel.top: 0xFF00FF00});
    expect(junoDesign.colors.containsKey(ColorChannel.topShade), isTrue);
    expect(d.colors.containsKey(ColorChannel.topShade), isFalse);
    expect(d.validate(), isEmpty);
  });

  test('undo and redo, slider drags as one step', () {
    final c = CreatorController();
    final start = c.design;
    for (var i = 0; i < 5; i++) {
      c.set(
        c.design.copyWith(proportions: Proportions(height: 1 + i * 0.02)),
        group: 'h',
      );
    }
    expect(c.design.proportions.height, closeTo(1.08, 1e-9));
    c.undo();
    expect(c.design.toJson().toString(), start.toJson().toString());
    c.redo();
    expect(c.design.proportions.height, closeTo(1.08, 1e-9));
  });

  test('a change that cannot be built is refused', () {
    final c = CreatorController();
    final ok = c.set(c.design.copyWith(hair: 'no_such_hair_at_all'));
    // (Repaired to a hair that fits.)
    expect(ok, isTrue);
    expect(FacetParts.hair(c.design.hair), isNotNull);
    expect(
      c.set(c.design.copyWith(proportions: const Proportions(height: 3))),
      isFalse,
    );
    expect(c.problem, isNotNull);
  });

  test('save and load round trip (device list and Locker bytes)', () async {
    final dir = Directory.systemTemp.createTempSync('creator_lib');
    addTearDown(() => dir.deleteSync(recursive: true));
    final storage = AppStorage(dir);
    final lib = CharacterLibrary(storage);
    final a = shuffle(junoDesign, Shuffle.all, 77).copyWith(name: 'Ace');
    final b = keiDesign.copyWith(name: 'Kei two');
    await lib.save(a);
    await lib.save(b);
    await lib.save(a.copyWith(top: a.top));
    final again = CharacterLibrary(storage);
    await again.load();
    expect(again.items.map((d) => d.name), ['Ace', 'Kei two']);
    expect(again.items.first.toJson(), a.toJson());
    final back = characterFromBytes(characterBytes(b));
    expect(back.toJson(), b.toJson());
    expect(back.validate(), isEmpty);
  });

  test('body sliders: saved and loaded, undone as one step', () async {
    final dir = Directory.systemTemp.createTempSync('creator_tweaks');
    addTearDown(() => dir.deleteSync(recursive: true));
    final lib = CharacterLibrary(AppStorage(dir));
    var t = const BodyTweaks();
    for (final (i, id) in BodyTweaks.ids.indexed) {
      t = t.withValue(id, (i.isEven ? 1 : -1) * (i + 1) / 10);
    }
    final a = junoDesign.copyWith(name: 'Tweaked', tweaks: t);
    expect(a.validate(), isEmpty);
    await lib.save(a);
    final again = CharacterLibrary(AppStorage(dir));
    await again.load();
    final got = again.items.single;
    expect(got.toJson(), a.toJson());
    for (final id in BodyTweaks.ids) {
      expect(got.tweaks[id], t[id], reason: id);
    }
    final back = characterFromBytes(characterBytes(a));
    expect(back.tweaks.values, t.values);

    // A drag on one slider is one undo step.
    final c = CreatorController();
    final start = c.design;
    for (var i = 1; i <= 4; i++) {
      c.set(
        c.design.copyWith(tweaks: c.design.tweaks.withValue('hips', i / 10)),
        group: 'tweak.hips',
      );
    }
    expect(c.design.tweaks.hips, closeTo(0.4, 1e-9));
    c.undo();
    expect(c.design.toJson(), start.toJson());
  });

  test('a save from before the body sliders loads unchanged', () {
    final old = junoDesign.toJson()..remove('tweaks');
    expect(old.containsKey('tweaks'), isFalse);
    final d = CharacterDesign.fromJson(old);
    expect(d.tweaks.isIdentity, isTrue);
    expect(d.toJson(), old);
    expect(d.toJson().containsKey('tweaks'), isFalse);
    expect(d.toSpec().height, junoDesign.toSpec().height);
  });

  test('a shuffled body moves the part sliders only a little', () {
    var moved = 0;
    for (var seed = 1; seed <= 20; seed++) {
      for (final what in [Shuffle.body, Shuffle.all]) {
        final d = shuffle(junoDesign, what, seed);
        for (final v in d.tweaks.values.values) {
          expect(v.abs(), lessThanOrEqualTo(0.3 + 1e-9));
        }
        if (!d.tweaks.isIdentity) moved++;
      }
      // (Other tabs leave them be.)
      final h = shuffle(
        junoDesign.copyWith(tweaks: const BodyTweaks(hips: 0.5)),
        Shuffle.hair,
        seed,
      );
      expect(h.tweaks.hips, 0.5);
    }
    expect(moved, greaterThan(30));
  });

  test('menu blips render as WAV files', () {
    for (final b in Blip.values) {
      final wav = renderBlip(b);
      expect(String.fromCharCodes(wav.take(4)), 'RIFF');
      expect(wav.length, greaterThan(1000));
    }
  });

  test('a ride design survives JSON', () {
    const r = ItemDesign(
      type: 'bike',
      name: 'Night BMX',
      parts: {'frame': 'bmx', 'spokes': 'radial'},
      styles: {'spokes': 'radial'},
      materials: {'seat': 'sparkle'},
      colors: {'frame': 0xFFFF4FA3, 'beads': 0xFF3CE6FF},
      decals: [ItemDecal(part: 'frame', art: 'word:RAD', u: 0.3, mirror: true)],
      addOns: {
        'pegs': ['steel'],
        'tassels': ['rainbow'],
      },
    );
    final back = ItemDesign.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
    expect(
      () => ItemDesign.fromJson({'kind': 'character'}),
      throwsFormatException,
    );
  });

  test('unnamed colours are named in words, never a hex code', () {
    expect(colourWords(0xFFFFFFFF), 'White');
    expect(colourWords(0xFF000000), 'Black');
    expect(colourWords(0xFFFF7AC8), 'Hot pink');
    expect(colourWords(0xFF1E3A8A), 'Deep blue');
    expect(colourWords(0xFF8B5A2B), 'Brown');
    expect(colourWords(0xFFF4EFE2), 'Cream');
    final row = ColourRow(
      'Deck',
      value: 0xFFFF6600,
      palette: const [('', 0xFFFF6600), ('Cobalt', 0xFF0047AB)],
      onPick: (_) {},
    );
    expect(row.valueName, 'Orange');
    for (var c = 0; c < 0x1000000; c += 0x0F0F0F + 7) {
      expect(colourWords(0xFF000000 | c), isNot(contains('#')));
    }
  });
}
