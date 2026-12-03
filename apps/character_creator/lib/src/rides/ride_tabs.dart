import 'dart:math' as math;

import 'package:character_kit/facet.dart' show Colorway, FacetLook;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart' show PadKind;
import 'package:ride_kit/ride_kit.dart';

import '../paint/paint_deck.dart';
import '../text_entry.dart';
import '../theme.dart';
import '../widgets.dart';
import 'ride_controller.dart';
import 'ride_render.dart';

/// What a ride page needs: the ride, how to change it, the look its
/// pictures are drawn in and what draws them.
class RideCtx {
  RideCtx(
    this.controller,
    this.look,
    this.thumbs, {
    this.library,
    this.onShot,
    this.onLoaded,
  });
  final RideController controller;
  final FacetLook look;
  final RideThumbs thumbs;

  /// The rides saved on this device.
  final RideLibrary? library;

  /// Asks the preview for another shot (a sticker moved to the top).
  final ValueChanged<String>? onShot;

  /// Told when a saved ride is loaded from the Start page (by its name),
  /// so saving it again replaces it without asking.
  final ValueChanged<String>? onLoaded;

  ItemDesign get d => controller.design;
  RideType get type => controller.type;
  void set(ItemDesign next, {String? group}) =>
      controller.set(next, group: group);
}

/// One page of a ride category: what it is called, the shot the camera
/// goes to for it, and what is on it.
class RidePage {
  const RidePage(this.label, this.shot, this.build);
  final String label, shot;
  final Widget Function(RideCtx ctx) build;
}

/// A category of the top bar in ride mode, with its pages. [area]: what
/// "shuffle" changes here (a `RideArea.id`; null: everything).
class RideCategory {
  const RideCategory(this.id, this.label, this.icon, this.pages, {this.area});
  final String id, label;
  final IconData icon;
  final List<RidePage> pages;
  final String? area;
}

/// The categories of [type] (a skateboard's are laid out by hand; any
/// other kind gets a page per slot from the kit's lists).
List<RideCategory> rideCategories(RideType type) =>
    type.id == skateboardType.id ? _skateboard : _generic(type);

const _part = RideSlotKind.part,
    _style = RideSlotKind.style,
    _material = RideSlotKind.material,
    _addOn = RideSlotKind.addOn;

final List<RideCategory> _skateboard = [
  const RideCategory('start', 'Start', Icons.skateboarding, [
    RidePage('Boards', 'full', _presets),
  ]),
  RideCategory('deck', 'Deck', Icons.straighten, [
    RidePage(
      'Shape',
      'deck top',
      (c) => _page([
        const SectionTitle('Deck shape'),
        _slot(c, _part, 'shape', shot: 'deck top'),
      ]),
    ),
    RidePage(
      'Material',
      'underside',
      (c) => _page([
        const SectionTitle('Deck material'),
        _slot(c, _material, 'deck', shot: 'underside'),
        ..._colours(c, const ['deck', 'deck2']),
        ..._optional(c, _style, 'edge', 'Plies', shot: 'wheels'),
        ..._colours(c, const ['ply']),
      ]),
    ),
    RidePage(
      'Wear',
      'underside',
      (c) => _page([
        const SectionTitle('Wear'),
        _slot(c, _style, 'wear', shot: 'underside'),
      ]),
    ),
  ], area: 'deck'),
  RideCategory('graphic', 'Graphic', Icons.brush, [
    RidePage('Art', 'underside', _graphic),
    RidePage('Word', 'underside', _word),
  ], area: 'graphic'),
  RideCategory('grip', 'Grip', Icons.texture, [
    RidePage(
      'Tape',
      'deck top',
      (c) => _page([
        const SectionTitle('Grip tape'),
        _slot(c, _part, 'grip', shot: 'deck top'),
        ..._colours(c, const ['griptape', 'griptape2']),
      ]),
    ),
    RidePage(
      'Bolts',
      'deck top',
      (c) => _page([
        const SectionTitle('Bolts'),
        _slot(c, _style, 'bolts', shot: 'deck top'),
        ..._colours(c, const ['bolt', 'boltMark']),
      ]),
    ),
  ], area: 'grip'),
  RideCategory('trucks', 'Trucks', Icons.build_outlined, [
    RidePage(
      'Kind',
      'trucks',
      (c) => _page([
        const SectionTitle('Trucks'),
        _slot(c, _part, 'trucks', shot: 'trucks'),
        const SectionTitle('Width'),
        _slot(c, _style, 'trucks', shot: 'underside'),
      ]),
    ),
    RidePage(
      'Finish',
      'trucks',
      (c) => _page([
        const SectionTitle('Finish'),
        _slot(c, _material, 'trucks', shot: 'trucks'),
        ..._colours(c, const ['truck', 'bushing']),
      ]),
    ),
    RidePage(
      'Risers',
      'side',
      (c) => _page([
        const SectionTitle('Riser pads'),
        _slot(c, _part, 'risers', shot: 'wheels'),
        ..._colours(c, const ['riser']),
      ]),
    ),
  ], area: 'trucks'),
  RideCategory('wheels', 'Wheels', Icons.trip_origin, [
    RidePage(
      'Kind',
      'wheels',
      (c) => _page([
        const SectionTitle('Wheels'),
        _slot(c, _part, 'wheels', shot: 'wheels'),
        const SectionTitle('Size'),
        _slot(c, _style, 'wheels', shot: 'wheels'),
      ]),
    ),
    RidePage(
      'Compound',
      'wheels',
      (c) => _page([
        const SectionTitle('Compound'),
        _slot(c, _material, 'wheels', shot: 'wheels'),
      ]),
    ),
    RidePage(
      'Colours',
      'wheels',
      (c) => _page([
        const SectionTitle('Wheel colours'),
        ..._colours(c, const ['wheel', 'core', 'bearing'], title: false),
      ]),
    ),
  ], area: 'wheels'),
  RideCategory('extras', 'Extras', Icons.extension_outlined, [
    RidePage(
      'Add-ons',
      'underside',
      (c) => _page([
        const SectionTitle('On the deck'),
        _slot(c, _addOn, 'deck', shot: 'underside'),
        ..._colours(c, const ['rail', 'guard']),
        const SectionTitle('On the trucks'),
        _slot(c, _addOn, 'trucks', shot: 'trucks'),
        ..._colours(c, const ['coper']),
      ]),
    ),
    const RidePage('Stickers', 'underside', _stickers),
  ]),
  const RideCategory('colours', 'Colours', Icons.palette_outlined, [
    RidePage('All', 'full', _allColours),
  ]),
];

List<RideCategory> _generic(RideType t) => [
  const RideCategory('start', 'Start', Icons.star_outline, [
    RidePage('Ready-made', 'full', _presets),
  ]),
  for (final a in t.areas)
    RideCategory(a.id, a.label, Icons.tune, [
      for (final s in t.slots)
        if (s.area == a.id)
          RidePage(
            s.label,
            a.shot,
            (c) => _page([
              SectionTitle(s.label),
              _slot(c, s.kind, s.id, shot: a.shot),
            ]),
          ),
      RidePage(
        'Colours',
        a.shot,
        (c) => _page(
          _colours(c, [
            for (final ch in t.channels)
              if (ch.area == a.id) ch.id,
          ]),
        ),
      ),
    ], area: a.id),
  const RideCategory('colours', 'Colours', Icons.palette_outlined, [
    RidePage('All', 'full', _allColours),
  ]),
];

// ------------------------------------------------------------ helpers

Widget _page(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

Widget _hint(String text) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Text(text, style: Cc.label(13, color: Cc.dim)),
);

/// A choice of a grid: what picking it makes, and whether it is on.
class RideOpt {
  const RideOpt(this.label, this.result, this.selected, {this.art, this.tip});
  final String label;
  final ItemDesign result;
  final bool selected;

  /// A picture of its own (a sticker), in place of the ride.
  final Widget? art;
  final String? tip;
}

/// Choices as a grid of pictures of the ride with each one.
class RideGrid extends StatelessWidget {
  const RideGrid({
    super.key,
    required this.ctx,
    required this.options,
    required this.shot,
    this.tile = 96,
    this.onPicked,
  });
  final RideCtx ctx;
  final List<RideOpt> options;
  final String shot;
  final double tile;
  final ValueChanged<RideOpt>? onPicked;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth;
      final t = compactUi(context) ? tile * 0.7 : tile;
      final cols = (w / t).floor().clamp(2, 12);
      final size = (w - (cols - 1) * 6) / cols;
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in options)
            OptionTile(
              width: size,
              selected: o.selected,
              label: o.label,
              tooltip: o.tip ?? o.label,
              onTap: () {
                ctx.set(o.result);
                onPicked?.call(o);
              },
              onPreview: (on) => on
                  ? ctx.controller.startPreview(o.result)
                  : ctx.controller.endPreview(),
              child:
                  o.art ??
                  RideThumb(
                    thumbs: ctx.thumbs,
                    design: o.result,
                    shot: shot,
                    look: ctx.look,
                  ),
            ),
        ],
      );
    },
  );
}

String _tip(RideOption o) => [
  o.label,
  if (o.era.isNotEmpty) '(${o.era})',
  if (o.note.isNotEmpty) '– ${o.note}',
].join(' ');

/// The choices of one slot, each pictured on the ride. Picking one that
/// has colourways of its own (a deck graphic) puts it in its first.
Widget _slot(
  RideCtx ctx,
  RideSlotKind kind,
  String id, {
  required String shot,
  double tile = 96,
}) {
  final slot = ctx.type.slot(kind, id);
  if (slot == null) return const SizedBox();
  final d = ctx.d;
  final on = kind == RideSlotKind.addOn
      ? slot.addOnsIn(d).toSet()
      : {slot.valueIn(d)};
  ItemDesign pick(RideOption o) {
    final next = slot.setIn(d, o.id);
    return o.colorways.isEmpty || on.contains(o.id)
        ? next
        : o.colorways.first.applyTo(next);
  }

  return RideGrid(
    ctx: ctx,
    shot: shot,
    tile: tile,
    options: [
      for (final o in slot.options)
        RideOpt(o.label, pick(o), on.contains(o.id), tip: _tip(o)),
    ],
  );
}

/// A slot that only matters for some designs (the plies of a wooden
/// deck): its title and choices, or nothing.
List<Widget> _optional(
  RideCtx ctx,
  RideSlotKind kind,
  String id,
  String title, {
  required String shot,
}) {
  final slot = ctx.type.slot(kind, id);
  if (slot == null || !(slot.when?.call(ctx.d) ?? true)) return const [];
  return [SectionTitle(title), _slot(ctx, kind, id, shot: shot)];
}

/// One colour of the ride: its name over its swatches.
Widget _channel(RideCtx ctx, RideChannel ch) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(ch.label, style: Cc.label(12, color: Cc.dim)),
    ),
    SwatchRow(
      value: ch.valueIn(ctx.d),
      palette: ch.swatches,
      onPick: (c) {
        if (c == null) return;
        ctx.set(
          ctx.d.copyWith(colors: {...ctx.d.colors, ch.id: 0xFF000000 | c}),
          group: 'colour ${ch.id}',
        );
      },
    ),
  ],
);

/// The colours called [ids] that matter for the design as it is.
List<Widget> _colours(RideCtx ctx, List<String> ids, {bool title = true}) {
  final rows = [
    for (final id in ids)
      if (ctx.type.channel(id) case final ch?)
        if (ch.when?.call(ctx.d) ?? true) _channel(ctx, ch),
  ];
  return [if (rows.isNotEmpty && title) const SubLabel('Colours'), ...rows];
}

Widget _allColours(RideCtx ctx) => _page([
  for (final a in ctx.type.areas)
    if (ctx.type.channels.any(
      (ch) => ch.area == a.id && (ch.when?.call(ctx.d) ?? true),
    )) ...[
      SectionTitle(a.label),
      ..._colours(ctx, [
        for (final ch in ctx.type.channels)
          if (ch.area == a.id) ch.id,
      ], title: false),
    ],
]);

// ------------------------------------------------------------ pages

Widget _presets(RideCtx ctx) {
  final d = ctx.d;
  final mine = ctx.library?.items ?? const <ItemDesign>[];
  RideOpt opt(ItemDesign r) => RideOpt(r.name, r, sameRide(d, r));
  return _page([
    if (mine.isNotEmpty) ...[
      const SectionTitle('My rides'),
      RideGrid(
        ctx: ctx,
        shot: 'full',
        tile: 104,
        onPicked: (o) => ctx.onLoaded?.call(o.result.name),
        options: [
          for (final r in mine)
            if (r.type == d.type) opt(r),
        ],
      ),
    ],
    SectionTitle('Ready-made ${ctx.type.label.toLowerCase()}s'),
    RideGrid(
      ctx: ctx,
      shot: 'full',
      tile: 104,
      options: [for (final r in ctx.type.presets) opt(RideKit.repair(r))],
    ),
  ]);
}

Widget _graphic(RideCtx ctx) {
  final d = ctx.d;
  final slot = ctx.type.slot(_part, 'graphic')!;
  final ways = slot.option(slot.valueIn(d))?.colorways ?? const [];
  return _page([
    const SectionTitle('Deck graphic'),
    _slot(ctx, _part, 'graphic', shot: 'underside'),
    if (slot.valueIn(d) == ownArt) PaintDeckButton(ctx),
    if (ways.isNotEmpty) ...[
      const SubLabel('Colourways'),
      ColorwayChips(
        colorways: [for (final w in ways) Colorway(w.label, w.colors)],
        isOn: (c) => c.colors.entries.every((e) => d.colors[e.key] == e.value),
        onPick: (c) => ctx.set(d.copyWith(colors: {...d.colors, ...c.colors})),
      ),
    ],
    ..._colours(ctx, const ['deck', 'art1', 'art2', 'art3']),
    ..._optional(ctx, _style, 'graphicTop', 'On the top too', shot: 'deck top'),
  ]);
}

Widget _word(RideCtx ctx) {
  final slot = ctx.type.slot(_style, 'word');
  final on = slot != null && (slot.when?.call(ctx.d) ?? true);
  final big = ctx.type.slot(_part, 'graphic')?.option('type');
  return _page([
    const SectionTitle('Word'),
    if (on)
      _slot(ctx, _style, 'word', shot: 'underside')
    else ...[
      _hint('Words go with the Big type graphic.'),
      if (big != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => ctx.set(
              big.colorways.first.applyTo(
                ctx.d.copyWith(parts: {...ctx.d.parts, 'graphic': 'type'}),
              ),
            ),
            icon: const Icon(Icons.text_fields, size: 18),
            label: Text('Use Big type', style: Cc.label(13, color: Cc.amber)),
          ),
        ),
    ],
  ]);
}

/// How many stickers a ride can carry.
const maxDecals = 12;

String _decalName(RideType t, ItemDecal c) {
  if (c.art.startsWith(wordSticker)) return c.art.substring(wordSticker.length);
  for (final (id, label) in t.stickers) {
    if (id == c.art) return label;
  }
  return c.art;
}

Widget _stickers(RideCtx ctx) {
  final d = ctx.d, t = ctx.type;
  final sel = ctx.controller.decal;
  final cur = sel >= 0 && sel < d.decals.length ? d.decals[sel] : null;
  void change(ItemDecal next, String group) => ctx.set(
    d.copyWith(
      decals: [for (final (i, c) in d.decals.indexed) i == sel ? next : c],
    ),
    group: 'decal $sel $group',
  );
  void look(String surface) {
    for (final s in t.surfaces) {
      if (s.id == surface) ctx.onShot?.call(s.shot);
    }
  }

  void add(String art) {
    if (d.decals.length >= maxDecals) return;
    final surface = cur?.part ?? t.surfaces.last.id;
    final ok = ctx.controller.set(
      d.copyWith(
        decals: [
          ...d.decals,
          ItemDecal(
            part: surface,
            art: art,
            // (Not on top of the last one.)
            u: 0.5,
            v: 0.3 + (d.decals.length % 5) * 0.1,
            size: art.startsWith(wordSticker) ? 1.2 : 0.5,
            turn: art.startsWith(wordSticker) ? -math.pi / 2 : 0,
          ),
        ],
      ),
    );
    if (ok) {
      ctx.controller.selectDecal(ctx.d.decals.length - 1);
      look(surface);
    }
  }

  final full = d.decals.length >= maxDecals;
  return _page([
    SectionTitle('On the ${t.label.toLowerCase()}'),
    if (d.decals.isEmpty)
      _hint('No stickers yet: pick one below.')
    else
      LayoutBuilder(
        builder: (context, box) {
          final tile = compactUi(context) ? 52.0 : 64.0;
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (i, c) in d.decals.indexed)
                OptionTile(
                  width: tile,
                  selected: i == sel,
                  label: _decalName(t, c),
                  onTap: () {
                    ctx.controller.selectDecal(i == sel ? -1 : i);
                    if (i != sel) look(c.part);
                  },
                  child: StickerPicture(c.art),
                ),
            ],
          );
        },
      ),
    if (cur != null) ...[
      SectionTitle(
        _decalName(t, cur),
        trailing: TextButton.icon(
          onPressed: () {
            ctx.set(
              d.copyWith(
                decals: [
                  for (final (i, c) in d.decals.indexed)
                    if (i != sel) c,
                ],
              ),
            );
            ctx.controller.selectDecal(-1);
          },
          icon: const Icon(Icons.delete_outline, size: 18),
          label: Text('Remove', style: Cc.label(13, color: Cc.amber)),
        ),
      ),
      ChoiceChips<String>(
        options: [for (final s in t.surfaces) (s.id, s.label)],
        selected: cur.part,
        onSelect: (s) {
          change(cur.copyWith(part: s), 'part');
          look(s);
        },
      ),
      SliderRow(
        label: 'Across',
        value: cur.u,
        min: 0,
        max: 1,
        format: _percent,
        onChanged: (v) => change(cur.copyWith(u: v), 'u'),
      ),
      SliderRow(
        label: 'Along',
        value: cur.v,
        min: 0,
        max: 1,
        format: _percent,
        onChanged: (v) => change(cur.copyWith(v: v), 'v'),
      ),
      SliderRow(
        label: 'Size',
        value: cur.size,
        min: 0.15,
        max: 2,
        format: _percent,
        onChanged: (v) => change(cur.copyWith(size: v), 'size'),
      ),
      SliderRow(
        label: 'Turn',
        value: cur.turn * 180 / math.pi,
        min: -180,
        max: 180,
        format: (v) => '${v.round()}°',
        onChanged: (v) => change(
          // (Clicks into the quarter turns.)
          cur.copyWith(
            turn: ((v / 90).round() * 90 - v).abs() < 4
                ? (v / 90).round() * math.pi / 2
                : v * math.pi / 180,
          ),
          'turn',
        ),
      ),
      ToggleRow(
        label: 'Mirrored',
        value: cur.mirror,
        onChanged: (m) => change(cur.copyWith(mirror: m), 'mirror'),
      ),
    ],
    SectionTitle(full ? 'Add a sticker (the ride is full)' : 'Add a sticker'),
    IgnorePointer(
      ignoring: full,
      child: Opacity(
        opacity: full ? 0.4 : 1,
        child: _page([
          LayoutBuilder(
            builder: (context, box) {
              final tile = compactUi(context) ? 52.0 : 64.0;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (id, label) in t.stickers)
                    OptionTile(
                      width: tile,
                      selected: false,
                      label: label,
                      tooltip: label,
                      onTap: () => add(id),
                      child: StickerPicture(id),
                    ),
                ],
              );
            },
          ),
          const SubLabel('A word of your own'),
          _WordField(onAdd: (w) => add('$wordSticker$w')),
        ]),
      ),
    ),
  ]);
}

String _percent(double v) => '${(v * 100).round()}%';

/// A box for a short word (letters, digits, ! and ?) and an Add button.
class _WordField extends StatefulWidget {
  const _WordField({required this.onAdd});
  final ValueChanged<String> onAdd;

  @override
  State<_WordField> createState() => _WordFieldState();
}

class _WordFieldState extends State<_WordField> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    final w = _text.text.trim().toUpperCase();
    if (w.isEmpty) return;
    widget.onAdd(w);
    _text.clear();
  }

  Future<void> _ask(PadKind pad) async {
    final w = await askText(
      context,
      title: 'Sticker word',
      maxLength: 10,
      allowed: RegExp('[A-Za-z0-9!? ]'),
      upper: true,
      pad: pad,
    );
    if (w != null && w.isNotEmpty) widget.onAdd(w);
  }

  @override
  Widget build(BuildContext context) {
    // (A controller types the word on the on-screen keyboard.)
    final pad = padUi(context);
    if (pad != null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('stickerWordButton'),
          onPressed: () => _ask(pad),
          icon: const Icon(Icons.keyboard_outlined, size: 18),
          label: Text('Type a word', style: Cc.label(13, color: Cc.amber)),
        ),
      );
    }
    return _box();
  }

  Widget _box() => Row(
    children: [
      Expanded(
        child: TextField(
          key: const Key('stickerWord'),
          controller: _text,
          style: Cc.head(16, color: Cc.text),
          maxLength: 10,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9!? ]')),
          ],
          decoration: const InputDecoration(
            counterText: '',
            hintText: 'UP TO 10 LETTERS',
          ),
          onSubmitted: (_) => _add(),
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        ),
      ),
      const SizedBox(width: 8),
      TextButton.icon(
        onPressed: _add,
        icon: const Icon(Icons.add, size: 18),
        label: Text('Add', style: Cc.label(13, color: Cc.amber)),
      ),
    ],
  );
}
