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
import 'rows.dart';
import 'tabs.dart';
import 'tabs_wear.dart';
import 'text_entry.dart';
import 'widgets.dart' show padUi;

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

int _ground(CharacterDesign d) =>
    d.colorsIn(ColorScope.top)[ColorChannel.top] ?? 0xFFF1E6CF;

/// "This top takes none: change into one of these", with the tops that
/// pass [takes].
List<PageRow> _otherTops(
  TabCtx ctx,
  String what,
  bool Function(TopPart t) takes,
) {
  final d = ctx.d;
  return [
    NoteRow('${topOf(d)?.label ?? 'This top'} takes no $what.'),
    optRow(
      ctx,
      'Change into',
      [
        for (final t in partsFor(d, PartSlot.top))
          if (t is TopPart && takes(t))
            Opt(t.label, repair(d.copyWith(top: t.id)), false),
      ],
      framing: Framing.torso,
      none: 'Pick a top…',
      id: 'otherTop',
    ),
  ];
}

/// What a jacket does to the prints under it, with a way out.
List<PageRow> _underJacket(TabCtx ctx, {required bool back}) {
  final d = ctx.d;
  final jacket = FacetParts.top(d.outer);
  if (jacket == null) return const [];
  return [
    NoteRow(
      !d.outerOpen
          ? 'The ${jacket.label} is zipped up over the top: its prints are '
                'hidden.'
          : back
          ? 'The ${jacket.label} covers the back print.'
          : 'Under the open ${jacket.label} a chest print shows small.',
      warn: true,
    ),
    ActionRow(
      'Take the jacket off',
      icon: Icons.layers_clear_outlined,
      run: (_) => ctx.set(ctx.d.withoutOuter),
    ),
    if (!d.outerOpen && topGoesUnderOpen(d))
      ActionRow(
        'Open the jacket',
        icon: Icons.unfold_more,
        run: (_) => ctx.set(ctx.d.copyWith(outerOpen: true)),
      ),
  ];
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

/// "Paint your chest print" / "Edit your painting".
ActionRow _paintRow(TabCtx ctx, {required bool back}) => ActionRow(
  ctx.d.art[printArtKey(back: back)] == null
      ? 'Paint your ${back ? 'back' : 'chest'} print'
      : 'Edit your painting',
  icon: Icons.brush,
  id: 'paint',
  key: Key(back ? 'paintBack' : 'paintChest'),
  run: (context) => paintPrint(context, ctx, back: back),
);

/// Asks for a short text: the on-screen keyboard with a controller.
Future<String?> _ask(
  BuildContext context,
  String title,
  String start, {
  required int length,
  bool digits = false,
}) => askText(
  context,
  title: title,
  initial: start,
  maxLength: length,
  upper: true,
  allowed: digits ? RegExp('[0-9]') : RegExp('[A-Za-z0-9 !?.&-]'),
  pad: padUi(context),
);

// ------------------------------------------------------------ pages

List<PageRow> _chest(TabCtx ctx) {
  final d = ctx.d;
  final ids = frontPrintsFor(d);
  if (!takesPrints(d)) {
    return _otherTops(ctx, 'chest print', (t) => t.prints != null);
  }
  final ordered = [
    for (final (group, _) in printGroups)
      for (final id in ids)
        if (printGroup(id) == group) id,
  ];
  for (final id in ids) {
    if (!ordered.contains(id)) ordered.add(id);
  }
  return [
    optRow(
      ctx,
      'Chest print',
      [
        _noneOpt(ctx, 'print', d.print),
        for (final id in ordered) _printOpt(ctx, 'print', d.print, id),
        // (Last: blank until painted, so the first press right from None
        // shows a print.)
        _ownOpt(ctx, back: false),
      ],
      framing: Framing.torso,
      none: wordOf(d.print) != null ? 'A word' : '—',
      id: 'print',
    ),
    if (d.print == ownPrint) _paintRow(ctx, back: false),
    if (wordOf(d.print) != null)
      NoteRow('The chest has the word "${wordOf(d.print)}" (see Words).'),
    ..._underJacket(ctx, back: false),
  ];
}

List<PageRow> _words(TabCtx ctx) {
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
  final opts = <String?>[
    null,
    ...ready,
    if (word != null && !ready.contains(word)) word,
  ];
  CharacterDesign of(String? w) =>
      w == null ? withField(ctx.d, 'print', null) : withWord(ctx.d, w);
  return [
    ChoiceRow(
      'Word',
      [
        for (final w in opts)
          Choice(
            w ?? 'None',
            selected: w == word,
            pick: () => ctx.set(of(w)),
            preview: () => ctx.controller.startPreview(of(w)),
          ),
      ],
      id: 'word',
      none: d.print == null ? 'None' : 'A picture',
      grid: true,
      endPreview: ctx.controller.endPreview,
      help:
          'A team word across the chest, lettered in the top\'s Accent '
          'colour.',
    ),
    ActionRow(
      'Your own word',
      icon: Icons.keyboard_outlined,
      value: word,
      id: 'ownWord',
      key: const Key('ownWord'),
      run: (context) async {
        final t = await _ask(context, 'Your own word', word ?? '', length: 14);
        if (t != null && pixelText(t).isNotEmpty) {
          ctx.set(withWord(ctx.d, t), group: 'word');
        }
      },
    ),
    ..._underJacket(ctx, back: false),
    ...wearColours(ctx, topOf(d)),
  ];
}

List<PageRow> _back(TabCtx ctx) {
  final d = ctx.d;
  if (!takesPrints(d)) {
    return _otherTops(ctx, 'back print', (t) => t.prints != null);
  }
  final ids = backPrintIds();
  final named = d.backPrint == jerseyBack || isJersey(d);
  return [
    optRow(
      ctx,
      'Back print',
      [
        _noneOpt(ctx, 'backPrint', d.backPrint),
        for (final id in ids) _printOpt(ctx, 'backPrint', d.backPrint, id),
        // (Last: blank until painted, so the first press right from None
        // shows a print.)
        _ownOpt(ctx, back: true),
      ],
      framing: Framing.backTorso,
      id: 'backPrint',
    ),
    if (d.backPrint == ownPrint) _paintRow(ctx, back: true),
    ..._underJacket(ctx, back: true),
    if (named) ...[
      HeadingRow('Name and number'),
      ActionRow(
        'Name',
        icon: Icons.keyboard_outlined,
        value: d.backName ?? '(${pixelText(d.name)})',
        id: 'backName',
        key: const Key('backName'),
        run: (context) async {
          final t = await _ask(context, 'Name', d.backName ?? '', length: 10);
          if (t != null) ctx.set(_jersey(ctx.d, 'backName', t));
        },
      ),
      ActionRow(
        'Number',
        icon: Icons.tag,
        value: d.number ?? '0',
        id: 'number',
        key: const Key('number'),
        run: (context) async {
          final t = await _ask(
            context,
            'Number',
            d.number ?? '',
            length: 2,
            digits: true,
          );
          if (t != null) ctx.set(_jersey(ctx.d, 'number', t));
        },
      ),
    ],
  ];
}

CharacterDesign _jersey(CharacterDesign d, String field, String text) {
  final t = pixelText(text);
  final out = withField(d, field, t.isEmpty ? null : t);
  return out.backPrint == null ? withField(out, 'backPrint', jerseyBack) : out;
}

List<PageRow> _sleeve(TabCtx ctx) {
  final d = ctx.d;
  if (!topTakesSleevePrint(d.top)) {
    return _otherTops(ctx, 'sleeve print', (t) => topTakesSleevePrint(t.id));
  }
  return [
    optRow(
      ctx,
      'Sleeve print',
      [
        // (On the character: a sleeve print is a thin strip by itself.)
        _noneOpt(ctx, 'sleevePrint', d.sleevePrint),
        for (final id in sleevePrintIds)
          Opt(
            printLabel(id),
            withField(d, 'sleevePrint', id),
            d.sleevePrint == id,
          ),
      ],
      framing: Framing.torso,
      id: 'sleevePrint',
      help: 'Runs down both sleeves.',
    ),
  ];
}

List<PageRow> _allOver(TabCtx ctx) {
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
  final ordered = knitTop ? [...knits, ...printed] : [...printed, ...knits];
  return [
    optRow(
      ctx,
      'Pattern',
      [
        _noneOpt(ctx, 'allOver', d.allOver),
        for (final id in ordered)
          _printOpt(ctx, 'allOver', d.allOver, id, tiles: 2),
      ],
      framing: Framing.torso,
      id: 'allOver',
      help: knitTop
          ? 'Knit patterns use the top\'s Accent and Second colours as '
                'their other yarns.'
          : 'A pattern over the whole top, sleeves too.',
    ),
    ...wearColours(ctx, topOf(d)),
  ];
}

List<PageRow> _treatment(TabCtx ctx) {
  final d = ctx.d;
  if (!topTakesTreatment(d.top)) {
    return _otherTops(ctx, 'treatment', (t) => topTakesTreatment(t.id));
  }
  return [
    optRow(
      ctx,
      'Treatment',
      [
        Opt('None', withField(d, 'treatment', null), d.treatment == null),
        for (final id in Treatment.all)
          Opt(
            treatmentLabel(id),
            withField(d, 'treatment', id),
            d.treatment == id,
          ),
      ],
      framing: Framing.torso,
      id: 'treatment',
      help: 'What was done to the tee: tie-dye is dyed in its Accent colour.',
    ),
    ...wearColours(ctx, topOf(d)),
  ];
}

// ------------------------------------------------------------ jacket

/// The Jacket page of Clothes: a jacket is a layer over the top, worn
/// open (the top shows) or zipped.
List<PageRow> jacketPage(TabCtx ctx) {
  final d = ctx.d;
  final top = topOf(d), outer = FacetParts.top(d.outer);
  final under = topGoesUnderOpen(d);
  final topName = top?.label ?? 'top';
  return [
    optRow(
      ctx,
      'Jacket',
      [
        Opt('No jacket', d.withoutOuter, d.outer == null),
        for (final o in outerwearFor(d))
          Opt(o.label, withJacket(d, o.id), d.outer == o.id),
      ],
      framing: Framing.torso,
      id: 'jacket',
      help: 'A jacket goes over the $topName: the top stays on underneath.',
    ),
    if (outer != null) ...[
      if (under)
        SwitchRow(
          'Worn open',
          id: 'open',
          value: d.outerOpen,
          onChanged: (v) => ctx.set(ctx.d.copyWith(outerOpen: v)),
          help: d.outerOpen
              ? 'Open over the $topName, which shows in the gap.'
              : 'Zipped up: the $topName is underneath, out of sight.',
        )
      else
        NoteRow(
          'The $topName is too bulky to show under an open jacket, so this '
          'one stays zipped.',
        ),
      // (Worn over a top, a jacket's own under colour - the cami a
      // bolero has as a top - is not there: the top is.)
      ...wearColours(ctx, outer, skip: const {ColorChannel.under}),
    ],
  ];
}
