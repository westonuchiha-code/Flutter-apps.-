/// The Extras category: what is worn on top of the clothes (hats,
/// glasses, masks, necklaces...). Every page reads the kit's registry,
/// so parts added there appear here with their colourways.
library;

import 'package:character_kit/facet.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'catalog_wear.dart';
import 'render.dart';
import 'rows.dart';
import 'tabs.dart';

/// The categories this file adds to the top bar.
final List<Category> wearCategories = [
  Category('extras', 'Extras', Icons.auto_awesome_outlined, [
    SubTab('Hats', Framing.head, _hats, orbit: true),
    SubTab('Glasses', Framing.face, _glasses),
    SubTab('Masks', Framing.face, _masks),
  ], Shuffle.extras),
  Category('jewels', 'Jewels', Icons.diamond_outlined, [
    SubTab('Neck', Framing.neck, _neck),
    SubTab('Own chains', Framing.neck, _ownChains),
    SubTab('Ears', Framing.ears, _ears),
    SubTab('Wrists', Framing.wrist, _wrists),
    SubTab('Rings', Framing.hands, _rings),
    SubTab('Bags', Framing.torso, _bags),
    SubTab('Belts', Framing.legs, _belts),
    SubTab('Hair', Framing.head, _hairJewels, orbit: true),
  ], Shuffle.jewels),
];

// ------------------------------------------------------------ helpers

/// The colours of [part]: its colourways, a row per colour it takes,
/// "reset" and "use these on the whole outfit". [skip]: channels it does
/// not show where it is worn (left out of the rows and the colourways).
List<PageRow> wearColours(
  TabCtx ctx,
  FacetPart? part, {
  Set<String> skip = const {},
}) {
  if (part == null) return const [];
  final d = ctx.d;
  final canCopy = mainColours(d, part).$1 != null;
  return [
    HeadingRow('${part.label}: colours'),
    ?colourwayRow(
      ctx,
      part,
      none: hasOwnColours(d, part) ? 'Your mix' : 'Its own',
      ownIsFirst: ownLooksLikeFirstColourway.contains(part.id),
      skip: skip,
    ),
    for (final ch in partChannels(part))
      if (!skip.contains(ch))
        if (metalsOnly(part, ch))
          // (Shown as the metal it is drawn in.)
          colourRow(
            ctx,
            partChannelLabel(part, ch),
            switch (d.colors[ch]) {
              final int c => NecklaceMetal.nearest(c).color,
              null => null,
            },
            necklaceMetalPalette,
            (c) => c == null
                ? withoutColors(ctx.d, [ch])
                : withColors(ctx.d, {ch: c}),
            allowNone: true,
            noneLabel: ch == ColorChannel.metal
                ? 'Its own colour'
                : 'Same metal',
            custom: false,
            id: 'colour:$ch',
          )
        else
          colourRow(
            ctx,
            partChannelLabel(part, ch),
            d.colors[ch],
            clothPalette,
            (c) => c == null
                ? withoutColors(ctx.d, [ch])
                : withColors(ctx.d, {ch: c}),
            allowNone: !requiredChannels.contains(ch),
            noneLabel: 'Its own colour',
            id: 'colour:$ch',
          ),
    if (hasOwnColours(d, part))
      ActionRow(
        'Reset colours',
        icon: Icons.restart_alt,
        run: (_) => ctx.set(resetColours(ctx.d, part)),
      ),
    if (canCopy)
      ActionRow(
        'Use these on the whole outfit',
        icon: Icons.format_paint_outlined,
        run: (_) => ctx.set(copyColoursAcross(ctx.d, part)),
      ),
  ];
}

/// A page for one accessory slot: step through or pick from pictures of
/// the character wearing each part, then colour the one worn. [where]
/// keeps a share of the slot (glasses, not masks); [none] names wearing
/// nothing.
List<PageRow> slotPage(
  TabCtx ctx,
  PartSlot slot, {
  required String title,
  required Framing framing,
  String none = 'None',
  bool Function(FacetPart p)? where,
  List<FacetPart>? parts,
  String? note,
}) {
  final d = ctx.d;
  final list = [
    for (final p in parts ?? partsFor(d, slot))
      if (where == null || where(p)) p,
  ];
  final id = d.accessories[slot];
  final worn = list.where((p) => p.id == id).firstOrNull;
  final opts = [
    // (Nothing of this kind: what another page put in the slot stays.)
    Opt(none, worn == null ? d : wearing(d, slot, null), worn == null),
    for (final p in list) Opt(p.label, wearing(d, slot, p.id), p.id == id),
  ];
  return [
    optRow(ctx, title, opts, framing: framing, help: note),
    if (note != null) NoteRow(note),
    if (worn is AccessoryPart && _takesClear(ctx, worn))
      clearRow(ctx, slot.name, framing: framing),
    ...wearColours(ctx, worn),
  ];
}

bool _takesClear(TabCtx ctx, AccessoryPart part) {
  if (!CharacterDesign.clearSlots.contains(part.slot.name)) return false;
  // (Glasses only if they have lenses to make see-through.)
  return part.slot != PartSlot.face || takesClear(part, ctx.d.toSpec());
}

/// Clear plastic or glass for what is worn at [slot]: glasses' lenses,
/// or the whole of a piece of jewellery.
PageRow clearRow(TabCtx ctx, String slot, {Framing framing = Framing.full}) {
  final now = ctx.d.clearAt(slot);
  return optRow(
    ctx,
    slot == PartSlot.face.name ? 'Lenses' : 'Made of',
    [
      Opt(
        slot == PartSlot.face.name ? 'As made' : 'Its own',
        ctx.d.withClear(slot, null),
        now == null,
      ),
      for (final t in clearTints)
        Opt(t.label, ctx.d.withClear(slot, t), now == t, swatch: t.color),
    ],
    framing: framing,
    pictures: false,
    id: 'clear:$slot',
    help: slot == PartSlot.face.name
        ? 'See-through lenses: clear plastic or glass, in a tint.'
        : 'Clear plastic or glass, in a tint: what is behind shows through.',
  );
}

// ------------------------------------------------------------ pages

List<PageRow> _hats(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.head,
  title: 'Hat',
  none: 'No hat',
  framing: Framing.head,
);

List<PageRow> _glasses(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.face,
  title: 'Glasses',
  none: 'No glasses',
  framing: Framing.face,
  where: (p) => !isMask(p),
  note: 'Glasses and masks share the face: one at a time.',
);

List<PageRow> _masks(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.face,
  title: 'Mask',
  none: 'No mask',
  framing: Framing.face,
  where: isMask,
  note: 'Glasses and masks share the face: one at a time.',
);

List<PageRow> _neck(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.neck,
  title: 'Necklace',
  none: ctx.d.necklaces.isEmpty ? 'None' : 'Your own chains',
  framing: Framing.neck,
  parts: neckSets(ctx.d),
  note: 'Ready-made sets. "Own chains" builds a stack link by link.',
);

List<PageRow> _ears(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.ears,
  title: 'Earrings',
  framing: Framing.ears,
  note: 'Long hair can cover the ears.',
);

List<PageRow> _wrists(TabCtx ctx) =>
    slotPage(ctx, PartSlot.wrists, title: 'Wrists', framing: Framing.wrist);

List<PageRow> _rings(TabCtx ctx) =>
    slotPage(ctx, PartSlot.hands, title: 'Rings', framing: Framing.hands);

List<PageRow> _bags(TabCtx ctx) =>
    slotPage(ctx, PartSlot.back, title: 'Bags', framing: Framing.torso);

List<PageRow> _belts(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.waist,
  title: 'Belts and straps',
  framing: Framing.legs,
);

List<PageRow> _hairJewels(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.locks,
  title: 'Hair jewels',
  framing: Framing.head,
  // (On other hair they would not show: none are offered.)
  parts: takesHairJewels(ctx.d) ? null : const [],
  note: takesHairJewels(ctx.d)
      ? 'Worn on the locs and braids of this hair.'
      : 'These show on locs and braids: pick one of those under Hair.',
);

// ------------------------------------------------------------ necklaces

/// Which of the character's own necklaces the page works on (kept while
/// the app runs).
int necklaceAt = 0;

/// Why the last change to the necklaces was not made.
String? _necklaceWhy;

/// The character's own necklaces: up to [Necklace.most], each with its
/// chain, length, thickness, metal and pendant.
List<PageRow> _ownChains(TabCtx ctx) {
  final list = ctx.d.necklaces;
  final at = necklaceAt.clamp(0, list.isEmpty ? 0 : list.length - 1);
  final n = list.isEmpty ? null : list[at];
  final pendant = n == null ? null : necklacePendants[n.pendant];

  bool put(List<Necklace> next, {int? to, String? group}) {
    final problems = validateNecklaces(next);
    _necklaceWhy = problems.isEmpty ? null : problems.first;
    if (problems.isNotEmpty) {
      // (Shown on the page: the controller hears nothing changed.)
      ctx.controller.refresh();
      return false;
    }
    if (to != null) necklaceAt = to;
    ctx.set(withNecklaces(ctx.d, next), group: group);
    return true;
  }

  void change(Necklace m, {String? group}) {
    final next = [...ctx.d.necklaces];
    next[at] = m;
    put(next, group: group);
  }

  Necklace withPendant(Necklace n, String? p, int? color) => Necklace(
    chain: n.chain,
    thickness: n.thickness,
    length: n.length,
    metal: n.metal,
    pendant: p,
    color: color,
    pendantMetal: n.pendantMetal,
  );

  ChoiceRow pick<T>(
    String label,
    List<(T, String)> options,
    T selected,
    Necklace Function(T v) to,
  ) => ChoiceRow(label, [
    for (final (v, name) in options)
      Choice(name, selected: v == selected, pick: () => change(to(v))),
  ], id: 'necklace-$label');

  return [
    if (list.isEmpty)
      NoteRow(
        'Layer up to ${Necklace.most} necklaces of your own in place of a '
        'ready-made set.',
      )
    else
      ChoiceRow(
        'Necklace',
        [
          for (var i = 0; i < list.length; i++)
            Choice(
              '${i + 1}  ${necklaceName(list[i])}',
              selected: i == at,
              pick: () {
                necklaceAt = i;
                ctx.controller.refresh();
              },
            ),
        ],
        id: 'necklace-which',
        help:
            'Up to ${Necklace.most} layered, with ${Necklace.mostLooks} kinds '
            'of chain and ${Necklace.mostLooks} pendants among them.',
      ),
    if (list.length < Necklace.most)
      ActionRow(
        '+ Add a necklace',
        icon: Icons.add,
        key: const Key('addNecklace'),
        run: (_) {
          // (A new one hangs a step lower than the last.)
          final lengths = NecklaceLength.values;
          final next = list.isEmpty
              ? const Necklace(length: NecklaceLength.collarbone)
              : list.last.copyWith(
                  length:
                      lengths[(list.last.length.index + 1).clamp(
                        0,
                        lengths.length - 1,
                      )],
                );
          put([...list, next], to: list.length);
        },
      ),
    if (_necklaceWhy != null)
      NoteRow('Not changed: $_necklaceWhy.', warn: true),
    if (n != null) ...[
      pick<NecklaceChain>(
        'Chain',
        [for (final c in NecklaceChain.values) (c, c.label)],
        n.chain,
        (c) => n.copyWith(chain: c),
      ),
      pick<NecklaceLength>(
        'Length',
        [for (final l in NecklaceLength.values) (l, l.label)],
        n.length,
        (l) => n.copyWith(length: l),
      ),
      NumberRow(
        'Thickness',
        id: 'necklace-thickness',
        value: n.thickness,
        min: 0,
        max: 1,
        format: (v) => '${(v * 100).round()}%',
        onChanged: (v) =>
            change(n.copyWith(thickness: v), group: 'necklace.thick'),
      ),
      pick<NecklaceMetal>(
        'Metal',
        [for (final m in NecklaceMetal.values) (m, m.label)],
        n.metal,
        (m) => n.copyWith(metal: m),
      ),
      pick<String?>(
        'Pendant',
        [
          (null, 'None'),
          for (final p in necklacePendants.values) (p.id, p.label),
        ],
        n.pendant,
        (p) => withPendant(n, p, n.color),
      ),
      if (n.chain.isStrap || (pendant?.colored ?? false))
        ColourRow(
          n.chain.isStrap ? 'Strap colour' : 'Pendant colour',
          id: 'necklace-colour',
          value: n.color,
          palette: clothPalette,
          onPick: (c) => change(withPendant(n, n.pendant, c)),
        ),
      ActionRow(
        'Take this one off',
        icon: Icons.remove_circle_outline,
        run: (_) => put([
          for (var k = 0; k < list.length; k++)
            if (k != at) list[k],
        ], to: (at - 1).clamp(0, Necklace.most)),
      ),
    ],
    if (list.isNotEmpty)
      clearRow(ctx, PartSlot.neck.name, framing: Framing.neck),
  ];
}
