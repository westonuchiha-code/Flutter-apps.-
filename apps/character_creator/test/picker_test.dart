// The clothes and extras pickers (the owner: "on the Shoes page I can
// only get ONE option and can't change it", "the original top couldn't
// be picked again"): every part that fits the body is offered, those that
// would go over the triangle budget with the rest are greyed out with a
// note and stepped over (never stopping the row), the character's own
// pieces can always be picked again, and randomise never makes a design
// that cannot be built.
import 'package:character_creator/src/catalog.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show pumpCreator;

/// The pages and the part slot each one's first row chooses.
const _pages = [
  ('clothes', 'Top', PartSlot.top),
  ('clothes', 'Jacket', null),
  ('clothes', 'Bottoms', PartSlot.bottom),
  ('clothes', 'Shoes', PartSlot.shoes),
  ('clothes', 'Socks', PartSlot.socks),
  ('extras', 'Hats', PartSlot.head),
  ('extras', 'Glasses', null),
  ('extras', 'Masks', null),
];

Future<ChoiceRow> _open(
  WidgetTester tester,
  CreatorHomeState home,
  String cat,
  String page,
) async {
  final c = categories.indexWhere((x) => x.id == cat);
  final s = categories[c].subs.indexWhere((x) => x.label == page);
  expect(s, greaterThanOrEqualTo(0), reason: '$cat/$page');
  home.goCategory(c, subIndex: s);
  await tester.pump();
  final rows = home.nav.rows();
  final i = rows.indexWhere((r) => r is ChoiceRow);
  home.nav.setCursor(rows, i);
  await tester.pump();
  return rows[i] as ChoiceRow;
}

ChoiceRow _row(CreatorHomeState home, String label) =>
    home.nav.rows().whereType<ChoiceRow>().firstWhere((r) => r.label == label);

/// A design (and a hat) that goes over the triangle budget together.
(CharacterDesign, String) _heavy() {
  for (var s = 0; s < 400; s++) {
    final d = CharacterDesign.random(s);
    if (d.validate().isNotEmpty) continue;
    for (final h in FacetParts.fitting(PartSlot.head, d.body)) {
      if (blockedNote(d, withAccessory(d, PartSlot.head, h.id)) != null) {
        return (d, h.id);
      }
    }
  }
  throw StateError('no heavy design');
}

void main() {
  testWidgets('every page offers every part that fits, and its own one '
      'can be picked again with the d-pad and A', (tester) async {
    await pumpCreator(tester);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    final start = home.ctl.design;
    expect(start.validate(), isEmpty);
    var faceChoices = 0;
    for (final (cat, page, slot) in _pages) {
      home.ctl.load(start);
      await tester.pump();
      final row = await _open(tester, home, cat, page);
      final label = row.label;
      if (page == 'Glasses' || page == 'Masks') {
        faceChoices += row.choices.length - 1;
      }
      if (slot != null) {
        final fits = FacetParts.fitting(slot, start.body).length;
        final none = slot == PartSlot.head ? 1 : 0;
        expect(row.choices.length, fits + none, reason: '$page offers');
      }
      // Nothing is greyed out on Juno as she starts.
      expect(
        [
          for (final c in row.choices)
            if (c.note != null) '${c.label}: ${c.note}',
        ],
        isEmpty,
        reason: page,
      );
      // Right picks another; then back to the original with the grid.
      final original = _row(home, label).at;
      home.handlePad(PadButton.right);
      await tester.pump();
      expect(_row(home, label).at, isNot(original), reason: page);
      expect(home.ctl.design, isNot(start), reason: page);
      home.handlePad(PadButton.south);
      await tester.pump();
      for (var k = 0; k < 200; k++) {
        final at = (home.nav.layer as dynamic).at as int;
        if (at == original) break;
        home.handlePad(at < original ? PadButton.right : PadButton.left);
        await tester.pump();
      }
      home.handlePad(PadButton.south);
      await tester.pump();
      expect(home.nav.layer, isNull, reason: '$page: the grid closed');
      expect(_row(home, label).at, original, reason: page);
      expect(
        home.ctl.design.toJson(),
        start.toJson(),
        reason: '$page: back to the original',
      );
      // And left after right, on the row itself.
      home.handlePad(PadButton.right);
      await tester.pump();
      home.handlePad(PadButton.left);
      await tester.pump();
      expect(home.ctl.design.toJson(), start.toJson(), reason: page);
    }
    // (Glasses and masks share the face slot, each with "none".)
    expect(faceChoices, FacetParts.fitting(PartSlot.face, start.body).length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('parts that would go over the budget are greyed out with a '
      'note and stepped over', (tester) async {
    final (heavy, hat) = _heavy();
    await pumpCreator(tester);
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    home.ctl.load(heavy);
    await tester.pump();
    final row = await _open(tester, home, 'extras', 'Hats');
    final blocked = [
      for (final c in row.choices)
        if (c.note != null) c.label,
    ];
    expect(blocked, isNotEmpty);
    expect(
      row.choices.map((c) => c.note).whereType<String>().toSet(),
      everyElement(isNot(contains('triangles'))),
      reason: 'plain words',
    );
    expect(FacetParts.find(PartSlot.head, hat), isNotNull);
    // Stepping right goes round every hat that can be worn: never stuck.
    final seen = <int>{};
    for (var k = 0; k < row.choices.length * 2; k++) {
      home.handlePad(PadButton.right);
      await tester.pump();
      seen.add(_row(home, row.label).at);
      expect(home.ctl.design.validate(), isEmpty);
    }
    final wearable = [
      for (var i = 0; i < row.choices.length; i++)
        if (_row(home, row.label).choices[i].note == null ||
            _row(home, row.label).choices[i].selected)
          i,
    ];
    expect(seen.length, greaterThan(1));
    expect(seen, everyElement(isIn(wearable)));
    // A on a greyed-out one in the grid keeps the grid and the design.
    final before = home.ctl.design;
    home.handlePad(PadButton.south);
    await tester.pump();
    final bad = _row(
      home,
      row.label,
    ).choices.indexWhere((c) => c.note != null && !c.selected);
    home.nav.pickCell(bad);
    await tester.pump();
    expect(home.nav.layer, isNotNull);
    expect(home.ctl.design, before);
    expect(tester.takeException(), isNull);
  });

  test('randomise always makes a design that can be built (500 tries '
      'each)', () {
    final starts = [junoDesign, _heavy().$1];
    for (final d in starts) {
      for (final what in Shuffle.values) {
        for (var s = 0; s < 500; s++) {
          final out = shuffle(d, what, s);
          expect(out.validate(), isEmpty, reason: '$what seed $s');
        }
      }
    }
  });
}
