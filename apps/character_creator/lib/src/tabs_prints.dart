/// The Prints category (chest, words, back, sleeve, all over, treatment)
/// and the Jacket page: what goes on a top and over it. The lists come
/// from the kit's print registry, so new prints appear by themselves.
library;

import 'package:character_kit/facet.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'catalog_wear.dart';
import 'paint/paint_print.dart';
import 'render.dart';
import 'tabs.dart';
import 'tabs_wear.dart';
import 'theme.dart';
import 'widgets.dart';

/// The categories this file adds to the top bar.
final List<Category> printCategories = [
  Category('prints', 'Prints', Icons.brush_outlined, [
    SubTab('Chest', Framing.torso, _chest),
    SubTab('Words', Framing.torso, _words),
    SubTab('Back', Framing.backTorso, _back),
    SubTab('Sleeve', Framing.torso, _sleeve),
    SubTab('All over', Framing.torso, _allOver),
    SubTab('Treatment', Framing.torso, _treatment),
  ], Shuffle.prints),
];

// ------------------------------------------------------------ helpers

Widget _page(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

Widget _note(String text) => Padding(
  padding: const EdgeInsets.only(top: 8, bottom: 4),
  child: Text(text, style: Cc.label(12, color: Cc.dim)),
);

int _ground(CharacterDesign d) => d.colors[ColorChannel.top] ?? 0xFFF1E6CF;

/// "This top takes none: these do", with the tops that pass [takes].
Widget _otherTops(TabCtx ctx, String what, bool Function(TopPart t) takes) {
  final d = ctx.d;
  return _page([
    _note(
      '${topOf(d)?.label ?? 'This top'} takes no $what. Change into one '
      'of these:',
    ),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      options: [
        for (final t in partsFor(d, PartSlot.top))
          if (t is TopPart && takes(t))
            Opt(t.label, repair(d.copyWith(top: t.id)), false),
      ],
    ),
  ]);
}

/// What a jacket does to the prints under it, with a way out.
List<Widget> _underJacket(TabCtx ctx, {required bool back}) {
  final d = ctx.d;
  final jacket = FacetParts.top(d.outer);
  if (jacket == null) return const [];
  return [
    _note(
      !d.outerOpen
          ? 'The ${jacket.label} is zipped up over the top: its prints are '
                'hidden.'
          : back
          ? 'The ${jacket.label} covers the back print.'
          : 'Under the open ${jacket.label} a chest print shows small.',
    ),
    ChoiceChips<int>(
      options: [
        const (0, 'Take the jacket off'),
        if (!d.outerOpen && topGoesUnderOpen(d)) const (1, 'Open it'),
      ],
      selected: -1,
      onSelect: (i) =>
          ctx.set(i == 0 ? d.withoutOuter : d.copyWith(outerOpen: true)),
    ),
  ];
}

/// One print field as a counted ◀ ▶ row over None and [ids].
Widget _printStepper(
  TabCtx ctx,
  String label,
  String field,
  String? current,
  List<String> ids,
) {
  final i = current == null ? 0 : ids.indexOf(current) + 1;
  final n = ids.length + 1;
  return StepperRow(
    label: label,
    value: current == null ? 'None' : _valueLabel(current),
    position: '${current != null && i == 0 ? '–' : i + 1}/$n',
    onStep: (dir) {
      final k = (i + dir) % n;
      ctx.set(withField(ctx.d, field, k == 0 ? null : ids[k - 1]));
    },
  );
}

Opt _printOpt(
  TabCtx ctx,
  String field,
  String? current,
  String id, {
  int tiles = 1,
}) => Opt(
  printLabel(id),
  withField(ctx.d, field, id),
  current == id,
  art: printArt(id) == null
      ? null
      : PrintPicture(id: id, ground: _ground(ctx.d), tiles: tiles),
);

Opt _noneOpt(TabCtx ctx, String field, String? current) =>
    Opt('None', withField(ctx.d, field, null), current == null);

/// "Paint your own": the character wearing its painting, or a brush
/// before there is one.
Opt _ownOpt(TabCtx ctx, {required bool back}) {
  final d = ctx.d;
  return Opt(
    'Paint your own',
    withPrintArt(d, back: back),
    (back ? d.backPrint : d.print) == ownPrint,
    art: d.art[printArtKey(back: back)] == null
        ? PaintOwnTile(ground: _ground(d))
        : null,
  );
}

/// The label of a print field's value ("Your own" for a painting).
String _valueLabel(String id) =>
    id == ownPrint ? 'Your own' : wordOf(id) ?? printLabel(id);

// ------------------------------------------------------------ pages

Widget _chest(TabCtx ctx) {
  final d = ctx.d;
  final ids = frontPrintsFor(d);
  if (!takesPrints(d)) {
    return _otherTops(ctx, 'chest print', (t) => t.prints != null);
  }
  return _page([
    _printStepper(ctx, 'Chest', 'print', d.print, ids),
    ..._underJacket(ctx, back: false),
    if (wordOf(d.print) != null)
      _note('The chest has the word "${wordOf(d.print)}" (see Words).'),
    const SizedBox(height: 8),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      tile: 84,
      options: [_noneOpt(ctx, 'print', d.print), _ownOpt(ctx, back: false)],
    ),
    if (d.print == ownPrint) PaintPrintButton(ctx, back: false),
    for (final (group, title) in printGroups)
      if (ids.any((id) => printGroup(id) == group)) ...[
        SectionTitle(title),
        OptionGrid(
          ctx: ctx,
          framing: Framing.torso,
          tile: 84,
          options: [
            for (final id in ids)
              if (printGroup(id) == group) _printOpt(ctx, 'print', d.print, id),
          ],
        ),
      ],
  ]);
}

Widget _words(TabCtx ctx) {
  final d = ctx.d;
  if (!takesPrints(d)) {
    return _otherTops(ctx, 'lettering', (t) => t.prints != null);
  }
  final word = wordOf(d.print);
  final ready = <String>{
    pixelText(d.name),
    'COMETS',
    'RIVER RATS',
    'ROOKIES',
    'NIGHT SHIFT',
    'ALL CITY',
    'SIDE B',
    'HIGH SCORE',
    'NO SLEEP',
  }..remove('');
  final opts = <(String?, String)>[
    (null, 'None'),
    for (final w in ready) (w, w),
    if (word != null && !ready.contains(word)) (word, word),
  ];
  final i = opts.indexWhere((o) => o.$1 == word);
  CharacterDesign of(String? w) =>
      w == null ? withField(d, 'print', null) : withWord(d, w);
  return _page([
    StepperRow(
      label: 'Word',
      value: word ?? (d.print == null ? 'None' : 'A picture'),
      position: '${i < 0 ? '–' : i + 1}/${opts.length}',
      onStep: (dir) =>
          ctx.set(of(opts[(i < 0 ? 0 : i + dir) % opts.length].$1)),
    ),
    _note(
      'A team word across the chest, in place of a picture: one or two '
      'lines, lettered in the top\'s Accent colour (white edged with it '
      'on dark cloth).',
    ),
    ..._underJacket(ctx, back: false),
    const SizedBox(height: 4),
    ChoiceChips<String?>(
      options: opts,
      selected: word,
      onSelect: (w) => ctx.set(of(w)),
    ),
    const SubLabel('Your own word'),
    _WordField(
      key: ValueKey(word),
      start: word ?? '',
      label: 'Letters and numbers',
      length: 14,
      onApply: (t) => ctx.set(withWord(ctx.d, t), group: 'word'),
    ),
    ...wearColours(ctx, topOf(d)),
  ]);
}

Widget _back(TabCtx ctx) {
  final d = ctx.d;
  if (!takesPrints(d)) {
    return _otherTops(ctx, 'back print', (t) => t.prints != null);
  }
  final ids = backPrintIds();
  final named = d.backPrint == jerseyBack || isJersey(d);
  return _page([
    _printStepper(ctx, 'Back', 'backPrint', d.backPrint, ids),
    ..._underJacket(ctx, back: true),
    const SizedBox(height: 8),
    OptionGrid(
      ctx: ctx,
      framing: Framing.backTorso,
      tile: 84,
      options: [
        _noneOpt(ctx, 'backPrint', d.backPrint),
        _ownOpt(ctx, back: true),
        for (final id in ids) _printOpt(ctx, 'backPrint', d.backPrint, id),
      ],
    ),
    if (d.backPrint == ownPrint) PaintPrintButton(ctx, back: true),
    if (named) ...[
      const SectionTitle('Name and number'),
      _note('Empty: the character\'s own name, and number 0.'),
      Row(
        children: [
          Expanded(
            flex: 3,
            child: _WordField(
              key: ValueKey('name ${d.backName}'),
              start: d.backName ?? '',
              label: 'Name (${d.name})',
              length: 10,
              onApply: (t) => ctx.set(_jersey(ctx.d, 'backName', t)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _WordField(
              key: ValueKey('number ${d.number}'),
              start: d.number ?? '',
              label: 'No.',
              length: 2,
              digits: true,
              onApply: (t) => ctx.set(_jersey(ctx.d, 'number', t)),
            ),
          ),
        ],
      ),
    ],
  ]);
}

CharacterDesign _jersey(CharacterDesign d, String field, String text) {
  final t = pixelText(text);
  final out = withField(d, field, t.isEmpty ? null : t);
  return out.backPrint == null ? withField(out, 'backPrint', jerseyBack) : out;
}

Widget _sleeve(TabCtx ctx) {
  final d = ctx.d;
  if (!topTakesSleevePrint(d.top)) {
    return _otherTops(ctx, 'sleeve print', (t) => topTakesSleevePrint(t.id));
  }
  return _page([
    _printStepper(ctx, 'Sleeve', 'sleevePrint', d.sleevePrint, sleevePrintIds),
    _note('Runs down both sleeves.'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      options: [
        // (On the character: a sleeve print is a thin strip by itself.)
        Opt('None', withField(d, 'sleevePrint', null), d.sleevePrint == null),
        for (final id in sleevePrintIds)
          Opt(
            printLabel(id),
            withField(d, 'sleevePrint', id),
            d.sleevePrint == id,
          ),
      ],
    ),
  ]);
}

Widget _allOver(TabCtx ctx) {
  final d = ctx.d;
  if (!topTakesAllOver(d.top)) {
    return _otherTops(ctx, 'all-over pattern', (t) => topTakesAllOver(t.id));
  }
  final knitTop = d.top.startsWith('knit_');
  final knits = [
    for (final id in allOverIds)
      if (isKnitPattern(id)) id,
  ];
  final printed = [
    for (final id in allOverIds)
      if (!isKnitPattern(id)) id,
  ];
  final groups = [('Knit patterns', knits), ('Printed all over', printed)];
  final ordered = knitTop ? groups : groups.reversed.toList();
  return _page([
    _printStepper(ctx, 'Pattern', 'allOver', d.allOver, [
      for (final g in ordered) ...g.$2,
    ]),
    _note(
      knitTop
          ? 'Knit patterns use the top\'s Accent and Second colours as '
                'their other yarns.'
          : 'A pattern over the whole top, sleeves too.',
    ),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      tile: 84,
      options: [_noneOpt(ctx, 'allOver', d.allOver)],
    ),
    for (final (title, ids) in ordered)
      if (ids.isNotEmpty) ...[
        SectionTitle(title),
        OptionGrid(
          ctx: ctx,
          framing: Framing.torso,
          tile: 84,
          options: [
            for (final id in ids)
              _printOpt(ctx, 'allOver', d.allOver, id, tiles: 2),
          ],
        ),
      ],
    ...wearColours(ctx, topOf(d)),
  ]);
}

Widget _treatment(TabCtx ctx) {
  final d = ctx.d;
  if (!topTakesTreatment(d.top)) {
    return _otherTops(ctx, 'treatment', (t) => topTakesTreatment(t.id));
  }
  final opts = [
    Opt('None', withField(d, 'treatment', null), d.treatment == null),
    for (final id in Treatment.all)
      Opt(treatmentLabel(id), withField(d, 'treatment', id), d.treatment == id),
  ];
  final i = opts.indexWhere((o) => o.selected);
  return _page([
    StepperRow(
      label: 'Treatment',
      value: i < 0 ? '—' : opts[i].label,
      position: '${i < 0 ? '–' : i + 1}/${opts.length}',
      onStep: (dir) =>
          ctx.set(opts[(i < 0 ? 0 : i + dir) % opts.length].result),
    ),
    _note('What was done to the tee: tie-dye is dyed in its Accent colour.'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.torso),
    ...wearColours(ctx, topOf(d)),
  ]);
}

// ------------------------------------------------------------ jacket

/// The Jacket page of Clothes: a jacket is a layer over the top, worn
/// open (the top shows) or zipped.
Widget jacketPage(TabCtx ctx) {
  final d = ctx.d;
  final top = topOf(d), outer = FacetParts.top(d.outer);
  final jackets = outerwearFor(d);
  final opts = [
    Opt('No jacket', d.withoutOuter, d.outer == null),
    for (final o in jackets) Opt(o.label, withJacket(d, o.id), d.outer == o.id),
  ];
  final i = opts.indexWhere((o) => o.selected);
  final under = topGoesUnderOpen(d);
  return _page([
    StepperRow(
      label: 'Jacket',
      value: i < 0 ? '—' : opts[i].label,
      position: '${i < 0 ? '–' : i + 1}/${opts.length}',
      onStep: (dir) =>
          ctx.set(opts[(i < 0 ? 0 : i + dir) % opts.length].result),
    ),
    ?colourwayStepper(ctx, outer),
    _note(
      outer == null
          ? 'A jacket goes over the ${top?.label ?? 'top'}: the top stays '
                'on underneath.'
          : d.outerOpen
          ? 'Open over the ${top?.label ?? 'top'}, which shows in the gap.'
          : 'Zipped up: the ${top?.label ?? 'top'} is underneath, out of '
                'sight.',
    ),
    if (outer != null) ...[
      ChoiceChips<bool>(
        options: [if (under) const (true, 'Open'), const (false, 'Zipped up')],
        selected: d.outerOpen,
        onSelect: (v) => ctx.set(d.copyWith(outerOpen: v)),
      ),
      if (!under)
        _note(
          'The ${top?.label ?? 'top'} is too bulky to show under an open '
          'jacket, so this one stays zipped.',
        ),
    ],
    const SizedBox(height: 8),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.torso),
    ...wearColours(ctx, outer),
  ]);
}

// ------------------------------------------------------------ text

/// A short text with an "OK": applied on OK or the keyboard's done.
class _WordField extends StatefulWidget {
  const _WordField({
    super.key,
    required this.start,
    required this.label,
    required this.length,
    required this.onApply,
    this.digits = false,
  });
  final String start, label;
  final int length;
  final bool digits;
  final ValueChanged<String> onApply;

  @override
  State<_WordField> createState() => _WordFieldState();
}

class _WordFieldState extends State<_WordField> {
  late final _text = TextEditingController(text: widget.start);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _apply() => widget.onApply(_text.text.trim());

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: _text,
          decoration: InputDecoration(labelText: widget.label),
          keyboardType: widget.digits ? TextInputType.number : null,
          textCapitalization: TextCapitalization.characters,
          maxLength: widget.length,
          onSubmitted: (_) => _apply(),
        ),
      ),
      const SizedBox(width: 6),
      TextButton(onPressed: _apply, child: const Text('OK')),
    ],
  );
}
