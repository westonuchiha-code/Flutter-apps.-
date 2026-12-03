/// The Extras category: what is worn on top of the clothes (hats,
/// glasses, masks, necklaces...). Every page reads the kit's registry,
/// so parts added there appear here with their colourways.
library;

import 'package:character_kit/facet.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'catalog_wear.dart';
import 'render.dart';
import 'tabs.dart';
import 'theme.dart';
import 'widgets.dart';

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

Widget _page(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

Widget _note(String text) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: Text(text, style: Cc.label(12, color: Cc.dim)),
);

/// Swatches for one colour channel of [part].
Widget wearChannel(TabCtx ctx, FacetPart part, String ch) => Row(
  children: [
    SizedBox(
      width: 70,
      child: Text(
        partChannelLabel(part, ch),
        style: Cc.label(12, color: Cc.dim),
        overflow: TextOverflow.ellipsis,
      ),
    ),
    Expanded(
      child: SwatchRow(
        value: ctx.d.colors[ch],
        palette: clothSwatches,
        allowNone: true,
        noneLabel: 'Its own colour',
        onPick: (c) => ctx.set(
          c == null ? withoutColors(ctx.d, [ch]) : withColors(ctx.d, {ch: c}),
        ),
      ),
    ),
  ],
);

/// "‹ Colours: Steel 1/3 ›": steps through the colourways of [part].
Widget? colourwayStepper(TabCtx ctx, FacetPart? part) {
  if (part == null || part.colorways.isEmpty) return null;
  final ways = part.colorways;
  final i = ways.indexOf(colourwayOf(ctx.d, part) ?? const Colorway('', {}));
  return StepperRow(
    label: 'Colours',
    value: i >= 0
        ? ways[i].name
        : hasOwnColours(ctx.d, part)
        ? 'Your mix'
        : 'Its own',
    position: i < 0 ? '–/${ways.length}' : '${i + 1}/${ways.length}',
    onStep: (dir) => ctx.set(
      withColorway(
        ctx.d,
        ways[i < 0 ? (dir > 0 ? 0 : ways.length - 1) : (i + dir) % ways.length],
      ),
    ),
  );
}

/// The colours of [part]: its colourways, a row per colour it takes,
/// "reset" and "use these on the whole outfit".
List<Widget> wearColours(TabCtx ctx, FacetPart? part) {
  if (part == null) return const [];
  final d = ctx.d;
  final canCopy = mainColours(d, part).$1 != null;
  return [
    SectionTitle('${part.label}: colours'),
    if (part.colorways.isNotEmpty) ...[
      ColorwayChips(
        colorways: part.colorways,
        isOn: (c) => c.colors.entries.every((e) => d.colors[e.key] == e.value),
        onPick: (c) => ctx.set(withColorway(d, c)),
      ),
      const SizedBox(height: 6),
    ],
    for (final ch in partChannels(part)) wearChannel(ctx, part, ch),
    const SizedBox(height: 6),
    ChoiceChips<int>(
      options: [
        if (hasOwnColours(d, part)) (0, 'Reset colours'),
        if (canCopy) (1, 'Use these on the whole outfit'),
      ],
      selected: -1,
      onSelect: (i) =>
          ctx.set(i == 0 ? resetColours(d, part) : copyColoursAcross(d, part)),
    ),
  ];
}

/// A page for one accessory slot: step through or pick from pictures of
/// the character wearing each part, then colour the one worn. [where]
/// keeps a share of the slot (glasses, not masks); [none] names wearing
/// nothing.
Widget slotPage(
  TabCtx ctx,
  PartSlot slot, {
  required String title,
  required Framing framing,
  String none = 'None',
  bool Function(FacetPart p)? where,
  List<FacetPart>? parts,
  String? note,
  double tile = 96,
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
  final i = opts.indexWhere((o) => o.selected);
  return _page([
    StepperRow(
      label: title,
      value: opts[i].label,
      position: '${i + 1}/${opts.length}',
      onStep: (dir) => ctx.set(opts[(i + dir) % opts.length].result),
    ),
    ?colourwayStepper(ctx, worn),
    ?(note == null ? null : _note(note)),
    const SizedBox(height: 8),
    OptionGrid(ctx: ctx, options: opts, framing: framing, tile: tile),
    ...wearColours(ctx, worn),
  ]);
}

// ------------------------------------------------------------ pages

Widget _hats(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.head,
  title: 'Hat',
  none: 'No hat',
  framing: Framing.head,
);

Widget _glasses(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.face,
  title: 'Glasses',
  none: 'No glasses',
  framing: Framing.face,
  where: (p) => !isMask(p),
  note: 'Glasses and masks share the face: one at a time.',
);

Widget _masks(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.face,
  title: 'Mask',
  none: 'No mask',
  framing: Framing.face,
  where: isMask,
  note: 'Glasses and masks share the face: one at a time.',
);

Widget _neck(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.neck,
  title: 'Necklace',
  none: ctx.d.necklaces.isEmpty ? 'None' : 'Your own chains',
  framing: Framing.neck,
  parts: neckSets(ctx.d),
  note: 'Ready-made sets. "Own chains" builds a stack link by link.',
);

Widget _ownChains(TabCtx ctx) => NecklaceStack(ctx);

Widget _ears(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.ears,
  title: 'Earrings',
  framing: Framing.ears,
  note: 'Long hair can cover the ears.',
);

Widget _wrists(TabCtx ctx) =>
    slotPage(ctx, PartSlot.wrists, title: 'Wrists', framing: Framing.wrist);

Widget _rings(TabCtx ctx) =>
    slotPage(ctx, PartSlot.hands, title: 'Rings', framing: Framing.hands);

Widget _bags(TabCtx ctx) =>
    slotPage(ctx, PartSlot.back, title: 'Bags', framing: Framing.torso);

Widget _belts(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.waist,
  title: 'Belts and straps',
  framing: Framing.legs,
);

Widget _hairJewels(TabCtx ctx) => slotPage(
  ctx,
  PartSlot.locks,
  title: 'Hair jewels',
  framing: Framing.head,
  note: takesHairJewels(ctx.d)
      ? 'Worn on the locs and braids of this hair.'
      : 'These show on locs and braids: pick one of those under Hair.',
);

// ------------------------------------------------------------ necklaces

/// A choice from a short list: chips where there is room, a counted
/// ◀ ▶ row on a small screen (quicker on a controller).
List<Widget> _pick<T>(
  BuildContext context,
  String label,
  List<(T, String)> options,
  T selected,
  ValueChanged<T> onSelect,
) {
  if (!compactUi(context)) {
    return [
      SubLabel(label),
      ChoiceChips<T>(options: options, selected: selected, onSelect: onSelect),
    ];
  }
  final i = options.indexWhere((o) => o.$1 == selected);
  return [
    StepperRow(
      label: label,
      value: i < 0 ? '—' : options[i].$2,
      position: '${i < 0 ? '–' : i + 1}/${options.length}',
      onStep: (dir) =>
          onSelect(options[((i < 0 ? 0 : i + dir)) % options.length].$1),
    ),
  ];
}

/// The character's own necklaces: up to [Necklace.most], each with its
/// chain, length, thickness, metal and pendant.
class NecklaceStack extends StatefulWidget {
  const NecklaceStack(this.ctx, {super.key});
  final TabCtx ctx;

  @override
  State<NecklaceStack> createState() => _NecklaceStackState();
}

class _NecklaceStackState extends State<NecklaceStack> {
  int _at = 0;

  /// Why the last change was not made (too many kinds at once).
  String? _why;

  TabCtx get ctx => widget.ctx;

  void _set(List<Necklace> list, {int? at, String? group}) {
    final problems = validateNecklaces(list);
    setState(() {
      _why = problems.isEmpty ? null : problems.first;
      if (problems.isEmpty && at != null) _at = at;
    });
    if (problems.isEmpty) ctx.set(withNecklaces(ctx.d, list), group: group);
  }

  void _change(Necklace n, {String? group}) {
    final list = [...ctx.d.necklaces];
    list[_at] = n;
    _set(list, group: group);
  }

  @override
  Widget build(BuildContext context) {
    final list = ctx.d.necklaces;
    final at = _at.clamp(0, list.isEmpty ? 0 : list.length - 1);
    final n = list.isEmpty ? null : list[at];
    final pendant = n == null ? null : necklacePendants[n.pendant];
    return _page([
      _note(
        list.isEmpty
            ? 'Layer up to ${Necklace.most} necklaces of your own in place '
                  'of a ready-made set.'
            : 'Up to ${Necklace.most} layered, with ${Necklace.mostLooks} '
                  'kinds of chain and ${Necklace.mostLooks} pendants among '
                  'them.',
      ),
      const SizedBox(height: 8),
      ChoiceChips<int>(
        options: [
          for (var i = 0; i < list.length; i++)
            (i, '${i + 1}  ${necklaceName(list[i])}'),
          if (list.length < Necklace.most) (-1, '+ Add a necklace'),
          if (list.isNotEmpty) (-2, 'Take this one off'),
        ],
        selected: at,
        onSelect: (i) {
          if (i == -1) {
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
            _set([...list, next], at: list.length);
          } else if (i == -2) {
            _set([
              for (var k = 0; k < list.length; k++)
                if (k != at) list[k],
            ], at: (at - 1).clamp(0, Necklace.most));
          } else {
            setState(() => _at = i);
          }
        },
      ),
      if (_why != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Not changed: $_why.',
            style: Cc.label(12, color: Cc.amber),
          ),
        ),
      if (n != null) ...[
        ..._pick<NecklaceChain>(
          context,
          'Chain',
          [for (final c in NecklaceChain.values) (c, c.label)],
          n.chain,
          (c) => _change(n.copyWith(chain: c)),
        ),
        ..._pick<NecklaceLength>(
          context,
          'Length',
          [for (final l in NecklaceLength.values) (l, l.label)],
          n.length,
          (l) => _change(n.copyWith(length: l)),
        ),
        SliderRow(
          label: 'Thickness',
          value: n.thickness,
          min: 0,
          max: 1,
          format: (v) => '${(v * 100).round()}%',
          onChanged: (v) =>
              _change(n.copyWith(thickness: v), group: 'necklace.thick'),
        ),
        ..._pick<NecklaceMetal>(
          context,
          'Metal',
          [for (final m in NecklaceMetal.values) (m, m.label)],
          n.metal,
          (m) => _change(n.copyWith(metal: m)),
        ),
        ..._pick<String?>(
          context,
          'Pendant',
          [
            (null, 'None'),
            for (final p in necklacePendants.values) (p.id, p.label),
          ],
          n.pendant,
          (p) => _change(
            Necklace(
              chain: n.chain,
              thickness: n.thickness,
              length: n.length,
              metal: n.metal,
              pendant: p,
              color: n.color,
              pendantMetal: n.pendantMetal,
            ),
          ),
        ),
        if (n.chain.isStrap || (pendant?.colored ?? false)) ...[
          SubLabel(n.chain.isStrap ? 'Strap colour' : 'Pendant colour'),
          SwatchRow(
            value: n.color,
            palette: clothSwatches,
            onPick: (c) => _change(
              Necklace(
                chain: n.chain,
                thickness: n.thickness,
                length: n.length,
                metal: n.metal,
                pendant: n.pendant,
                color: c,
                pendantMetal: n.pendantMetal,
              ),
            ),
          ),
        ],
      ],
    ]);
  }
}
