// Each clothes page's colour rows paint that slot alone (the owner: the
// sock colour also changed Juno's shoe rubber, and the shorts' page
// offered the shoes' sole): for every part in every slot, on Juno, Kei
// and Bo, every colour row and colourway of its page changes only the
// texture of that slot's clothes, and changes something there (a row is
// only offered for a colour the part paints). Until a row is used the
// look is exactly what it was.
import 'dart:typed_data';

import 'package:character_creator/src/catalog.dart' show withScopedColors;
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/paint.dart' show paintBody;
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpCreator;

const _scale = 2;

/// The texture page's pieces, and the slot each belongs to.
Map<String, (TexRect, PartSlot?)> _regions(FacetSpec s) => {
  'torso': (Tex.torso, PartSlot.top),
  'arm': (Tex.arm, PartSlot.top),
  'outer': (Tex.outer, PartSlot.top),
  'neck': (Tex.neck, PartSlot.top),
  // (A back print's pieces take the hand's spare corner, and the socks'
  // room when there are no socks of their own: see printPieces.)
  'hand': (Tex.hand, PartSlot.top),
  'sock': (Tex.sock, s.sockPart == null ? PartSlot.top : PartSlot.socks),
  'leg': (Tex.leg, PartSlot.bottom),
  'shoe': (Tex.shoe, PartSlot.shoes),
  'hair': (Tex.hair, null),
  'extra': (Tex.extra, null),
  'neckwear': (Tex.neckwear, null),
  'side': (Tex.side, null),
};

/// The pieces whose pixels differ between [a] and [b].
Set<String> _changed(CharacterDesign a, CharacterDesign b) {
  final sa = a.toSpec(), sb = b.toSpec();
  final pa = paintBody(sa, _scale), pb = paintBody(sb, _scale);
  return {
    for (final e in _regions(sa).entries)
      if (_differs(pa, pb, e.value.$1)) e.key,
  };
}

bool _differs(Uint32List a, Uint32List b, TexRect r) {
  const w = Tex.page * _scale;
  for (var y = (r.y * _scale).toInt(); y < ((r.y + r.h) * _scale); y++) {
    for (var x = (r.x * _scale).toInt(); x < ((r.x + r.w) * _scale); x++) {
      if (a[y * w + x] != b[y * w + x]) return true;
    }
  }
  return false;
}

const _pages = [
  ('Top', PartSlot.top),
  ('Bottoms', PartSlot.bottom),
  ('Shoes', PartSlot.shoes),
  ('Socks', PartSlot.socks),
];

CharacterDesign _wearing(CharacterDesign d, PartSlot slot, String id) =>
    switch (slot) {
      PartSlot.top => d.copyWith(top: id),
      PartSlot.bottom => d.copyWith(bottom: id),
      PartSlot.shoes => d.copyWith(shoes: id),
      _ => d.copyWith(socks: id),
    };

void main() {
  testWidgets('each clothes page\'s colours change that slot alone', (
    tester,
  ) async {
    await pumpCreator(tester);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final clothes = categories.indexWhere((c) => c.id == 'clothes');
    final leaks = <String>[];
    final idle = <String>[];
    var checked = 0;
    for (final base in facetBaseDesigns) {
      for (final (page, slot) in _pages) {
        for (final part in FacetParts.fitting(slot, base.body)) {
          if (part is TopPart && part.isOuter) continue;
          final d = _wearing(base, slot, part.id);
          if (d.validate().isNotEmpty) continue;
          home.ctl.load(d);
          home.goCategory(
            clothes,
            subIndex: categories[clothes].subs.indexWhere(
              (s) => s.label == page,
            ),
          );
          await tester.pump();
          final regions = _regions(d.toSpec());
          final rows = home.nav.rows();
          for (var i = 0; i < rows.length; i++) {
            final row = home.nav.rows()[i];
            final tries = <(String, void Function())>[];
            if (row is ColourRow) {
              final now = row.value;
              final c = now == 0xFF13A86B ? 0xFFB0136B : 0xFF13A86B;
              tries.add(('${row.label} row', () => row.onPick(c)));
            } else if (row is ChoiceRow && row.id.startsWith('colourway:')) {
              for (var k = 0; k < row.choices.length; k++) {
                if (row.choices[k].selected) continue;
                tries.add((
                  'colourway ${row.choices[k].label}',
                  () {
                    (home.nav.rows()[i] as ChoiceRow).choices[k].pick();
                  },
                ));
              }
            } else {
              continue;
            }
            for (final (what, run) in tries) {
              home.ctl.load(d);
              await tester.pump();
              run();
              await tester.pump();
              final after = home.ctl.design;
              final hit = _changed(d, after);
              final where = '${base.name} $page ${part.id}: $what';
              // (Socks "as the bottom wears them" are the bottom's
              // painting: the socks page colours those.)
              final own =
                  slot == PartSlot.socks && (part as SockPart).paint == null
                  ? PartSlot.bottom
                  : slot;
              // (A bottom's seat, below the top's hem, and overalls' bib are
              // painted on the torso: still the bottom.)
              final bib = slot == PartSlot.bottom;
              final outside = hit.where(
                (r) => regions[r]!.$2 != own && !(bib && r == 'torso'),
              );
              if (outside.isNotEmpty) leaks.add('$where -> $outside');
              var used = hit.any((r) => regions[r]!.$2 == own);
              if (!used && slot == PartSlot.top && row is ColourRow) {
                // (A top's second colours may be its print's.)
                final ch = row.id.substring('colour:'.length);
                final printed = d.copyWith(print: printArtIds.first);
                used = _changed(
                  printed,
                  withScopedColors(printed, ColorScope.top, {ch: 0xFF13A86B}),
                ).contains('torso');
              }
              // (A bottom's metal is its waist button and rivets: under a
              // full-length top they're hidden, shown with crop tops.)
              final hiddenMetal = what.contains('metal');
              if (!used && !hiddenMetal) idle.add(where);
              checked++;
            }
          }
        }
      }
    }
    expect(checked, greaterThan(200));
    expect(leaks, isEmpty, reason: 'colours that reach another slot');
    expect(idle, isEmpty, reason: 'rows for colours the part never paints');
    expect(tester.takeException(), isNull);
  });

  test('the presets look exactly as before until a page changes them', () {
    for (final d in facetBaseDesigns) {
      expect(d.colors.keys.where((k) => k.contains(':')), isEmpty);
      final spec = d.toSpec();
      expect(spec.scopes, isEmpty, reason: d.name);
      // A slot's own copy, set to the colour it already had, paints the
      // same picture.
      final same = d.copyWith(
        colors: {
          ...d.colors,
          for (final scope in ColorScope.all)
            for (final ch in [ColorChannel.accent, ColorChannel.sock])
              if (d.colors[ch] != null)
                ColorScope.key(scope, ch): d.colors[ch]!,
        },
      );
      expect(same.validate(), isEmpty);
      expect(paintBody(same.toSpec(), 1), paintBody(spec, 1), reason: d.name);
    }
  });
}
