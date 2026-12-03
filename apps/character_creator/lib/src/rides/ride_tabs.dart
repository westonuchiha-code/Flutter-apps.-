import 'dart:math' as math;

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart';

import '../paint/paint_deck.dart';
import '../rows.dart';
import '../text_entry.dart';
import '../widgets.dart' show padUi;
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
/// goes to for it, and its rows.
class RidePage {
  const RidePage(this.label, this.shot, this.rows);
  final String label, shot;
  final List<PageRow> Function(RideCtx ctx) rows;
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
      (c) => [?_slot(c, _part, 'shape', shot: 'deck top', label: 'Deck shape')],
    ),
    RidePage(
      'Material',
      'underside',
      (c) => [
        ?_slot(c, _material, 'deck', shot: 'underside', label: 'Material'),
        ..._colours(c, const ['deck', 'deck2']),
        ..._optional(c, _style, 'edge', 'Plies', shot: 'wheels'),
        ..._colours(c, const ['ply']),
      ],
    ),
    RidePage(
      'Wear',
      'underside',
      (c) => [?_slot(c, _style, 'wear', shot: 'underside', label: 'Wear')],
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
      (c) => [
        ?_slot(c, _part, 'grip', shot: 'deck top', label: 'Grip tape'),
        ..._colours(c, const ['griptape', 'griptape2']),
      ],
    ),
    RidePage(
      'Bolts',
      'deck top',
      (c) => [
        ?_slot(c, _style, 'bolts', shot: 'deck top', label: 'Bolts'),
        ..._colours(c, const ['bolt', 'boltMark']),
      ],
    ),
  ], area: 'grip'),
  RideCategory('trucks', 'Trucks', Icons.build_outlined, [
    RidePage(
      'Kind',
      'trucks',
      (c) => [
        ?_slot(c, _part, 'trucks', shot: 'trucks', label: 'Trucks'),
        ?_slot(c, _style, 'trucks', shot: 'underside', label: 'Width'),
      ],
    ),
    RidePage(
      'Finish',
      'trucks',
      (c) => [
        ?_slot(c, _material, 'trucks', shot: 'trucks', label: 'Finish'),
        ..._colours(c, const ['truck', 'bushing']),
      ],
    ),
    RidePage(
      'Risers',
      'side',
      (c) => [
        ?_slot(c, _part, 'risers', shot: 'wheels', label: 'Riser pads'),
        ..._colours(c, const ['riser']),
      ],
    ),
  ], area: 'trucks'),
  RideCategory('wheels', 'Wheels', Icons.trip_origin, [
    RidePage(
      'Kind',
      'wheels',
      (c) => [
        ?_slot(c, _part, 'wheels', shot: 'wheels', label: 'Wheels'),
        ?_slot(c, _style, 'wheels', shot: 'wheels', label: 'Size'),
      ],
    ),
    RidePage(
      'Compound',
      'wheels',
      (c) => [
        ?_slot(c, _material, 'wheels', shot: 'wheels', label: 'Compound'),
      ],
    ),
    RidePage(
      'Colours',
      'wheels',
      (c) => [
        ..._colours(c, const ['wheel', 'core', 'bearing']),
      ],
    ),
  ], area: 'wheels'),
  RideCategory('extras', 'Extras', Icons.extension_outlined, [
    RidePage(
      'Add-ons',
      'underside',
      (c) => [
        ?_slot(c, _addOn, 'deck', shot: 'underside', label: 'On the deck'),
        ..._colours(c, const ['rail', 'guard']),
        ?_slot(c, _addOn, 'trucks', shot: 'trucks', label: 'On the trucks'),
        ..._colours(c, const ['coper']),
      ],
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
            (c) => [?_slot(c, s.kind, s.id, shot: a.shot, label: s.label)],
          ),
      RidePage(
        'Colours',
        a.shot,
        (c) => _colours(c, [
          for (final ch in t.channels)
            if (ch.area == a.id) ch.id,
        ]),
      ),
    ], area: a.id),
  const RideCategory('colours', 'Colours', Icons.palette_outlined, [
    RidePage('All', 'full', _allColours),
  ]),
];

// ------------------------------------------------------------ helpers

String _tip(RideOption o) => [
  o.label,
  if (o.era.isNotEmpty) '(${o.era})',
  if (o.note.isNotEmpty) '– ${o.note}',
].join(' ');

/// A row choosing from [results]: left and right step through them, A
/// opens a grid of pictures of the ride with each one ([shot]).
ChoiceRow _rideRow(
  RideCtx ctx,
  String label,
  List<(String, ItemDesign, bool)> results, {
  required String shot,
  String? id,
  String? help,
  String none = '—',
  bool pictures = true,
  ChoiceKind kind = ChoiceKind.one,
  ValueChanged<ItemDesign>? onPicked,
  List<String?>? tips,
}) => ChoiceRow(
  label,
  [
    for (final (i, (name, result, on)) in results.indexed)
      Choice(
        name,
        selected: on,
        tip: tips?[i],
        pick: () {
          ctx.set(result);
          onPicked?.call(result);
        },
        preview: () => ctx.controller.startPreview(result),
        picture: !pictures
            ? null
            : () => RideThumb(
                thumbs: ctx.thumbs,
                design: result,
                shot: shot,
                look: ctx.look,
              ),
      ),
  ],
  id: id,
  help: help,
  none: none,
  kind: kind,
  endPreview: ctx.controller.endPreview,
);

/// The choices of one slot, each pictured on the ride (null: the type
/// has no such slot). Picking one that has colourways of its own (a
/// deck graphic) puts it in its first. Add-ons: any number at once.
ChoiceRow? _slot(
  RideCtx ctx,
  RideSlotKind kind,
  String id, {
  required String shot,
  required String label,
}) {
  final slot = ctx.type.slot(kind, id);
  if (slot == null) return null;
  final d = ctx.d;
  final many = kind == RideSlotKind.addOn;
  final on = many ? slot.addOnsIn(d).toSet() : {slot.valueIn(d)};
  ItemDesign pick(RideOption o) {
    final next = slot.setIn(d, o.id);
    return o.colorways.isEmpty || on.contains(o.id)
        ? next
        : o.colorways.first.applyTo(next);
  }

  return _rideRow(
    ctx,
    label,
    [for (final o in slot.options) (o.label, pick(o), on.contains(o.id))],
    tips: [for (final o in slot.options) _tip(o)],
    shot: shot,
    id: '${kind.name}:$id',
    kind: many ? ChoiceKind.many : ChoiceKind.one,
    none: many ? 'None' : '—',
    help: many ? 'Any number at once: A puts one on or takes it off.' : null,
  );
}

/// A slot that only matters for some designs (the plies of a wooden
/// deck): its row, or nothing.
List<PageRow> _optional(
  RideCtx ctx,
  RideSlotKind kind,
  String id,
  String title, {
  required String shot,
}) {
  final slot = ctx.type.slot(kind, id);
  if (slot == null || !(slot.when?.call(ctx.d) ?? true)) return const [];
  return [?_slot(ctx, kind, id, shot: shot, label: title)];
}

/// One colour of the ride.
ColourRow _channel(RideCtx ctx, RideChannel ch) {
  ItemDesign with_(int? c) => c == null
      ? ctx.d
      : ctx.d.copyWith(colors: {...ctx.d.colors, ch.id: 0xFF000000 | c});
  return ColourRow(
    ch.label,
    id: 'colour:${ch.id}',
    value: ch.valueIn(ctx.d),
    palette: [for (final c in ch.swatches) ('', c)],
    onPick: (c) {
      if (c != null) ctx.set(with_(c), group: 'colour ${ch.id}');
    },
    onPreview: (c) => ctx.controller.startPreview(with_(c)),
    endPreview: ctx.controller.endPreview,
  );
}

/// The colours called [ids] that matter for the design as it is.
List<PageRow> _colours(RideCtx ctx, List<String> ids) => [
  for (final id in ids)
    if (ctx.type.channel(id) case final ch?)
      if (ch.when?.call(ctx.d) ?? true) _channel(ctx, ch),
];

List<PageRow> _allColours(RideCtx ctx) => [
  for (final a in ctx.type.areas)
    if (ctx.type.channels.any(
      (ch) => ch.area == a.id && (ch.when?.call(ctx.d) ?? true),
    )) ...[
      HeadingRow(a.label),
      ..._colours(ctx, [
        for (final ch in ctx.type.channels)
          if (ch.area == a.id) ch.id,
      ]),
    ],
];

// ------------------------------------------------------------ pages

List<PageRow> _presets(RideCtx ctx) {
  final d = ctx.d;
  final mine = [
    for (final r in ctx.library?.items ?? const <ItemDesign>[])
      if (r.type == d.type) r,
  ];
  return [
    if (mine.isNotEmpty)
      _rideRow(
        ctx,
        'My rides',
        [for (final r in mine) (r.name, r, sameRide(d, r))],
        shot: 'full',
        id: 'mine',
        none: 'Pick one…',
        onPicked: (r) => ctx.onLoaded?.call(r.name),
      ),
    _rideRow(
      ctx,
      'Ready-made',
      [
        for (final r in ctx.type.presets)
          (r.name, RideKit.repair(r), sameRide(d, RideKit.repair(r))),
      ],
      shot: 'full',
      id: 'presets',
      none: 'Your own',
      help: 'Start from a ready-made ${ctx.type.label.toLowerCase()}.',
    ),
  ];
}

List<PageRow> _graphic(RideCtx ctx) {
  final d = ctx.d;
  final slot = ctx.type.slot(_part, 'graphic')!;
  final ways = slot.option(slot.valueIn(d))?.colorways ?? const [];
  return [
    ?_slot(ctx, _part, 'graphic', shot: 'underside', label: 'Deck graphic'),
    if (slot.valueIn(d) == ownArt)
      ActionRow(
        d.art[ownArt] == null ? 'Paint your deck' : 'Edit your painting',
        icon: Icons.brush,
        id: 'paint',
        key: const Key('paintDeck'),
        run: (context) => paintDeck(context, ctx),
      ),
    if (ways.isNotEmpty)
      ChoiceRow(
        'Colourway',
        [
          for (final w in ways)
            Choice(
              w.label,
              selected: w.colors.entries.every(
                (e) => d.colors[e.key] == e.value,
              ),
              swatch: w.colors.values.firstOrNull,
              pick: () => ctx.set(
                ctx.d.copyWith(colors: {...ctx.d.colors, ...w.colors}),
              ),
              preview: () => ctx.controller.startPreview(
                ctx.d.copyWith(colors: {...ctx.d.colors, ...w.colors}),
              ),
            ),
        ],
        id: 'colourway',
        none: 'Your mix',
        endPreview: ctx.controller.endPreview,
      ),
    ..._colours(ctx, const ['deck', 'art1', 'art2', 'art3']),
    ..._optional(ctx, _style, 'graphicTop', 'On the top too', shot: 'deck top'),
    NoteRow('On the top, the graphic shows only where there is no grip.'),
  ];
}

List<PageRow> _word(RideCtx ctx) {
  final slot = ctx.type.slot(_style, 'word');
  final on = slot != null && (slot.when?.call(ctx.d) ?? true);
  final big = ctx.type.slot(_part, 'graphic')?.option('type');
  if (on) {
    return [?_slot(ctx, _style, 'word', shot: 'underside', label: 'Word')];
  }
  return [
    NoteRow('Words go with the Big type graphic.'),
    if (big != null)
      ActionRow(
        'Use Big type',
        icon: Icons.text_fields,
        run: (_) => ctx.set(
          big.colorways.first.applyTo(
            ctx.d.copyWith(parts: {...ctx.d.parts, 'graphic': 'type'}),
          ),
        ),
      ),
  ];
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

List<PageRow> _stickers(RideCtx ctx) {
  final d = ctx.d, t = ctx.type;
  final sel = ctx.controller.decal;
  final cur = sel >= 0 && sel < d.decals.length ? d.decals[sel] : null;
  void change(ItemDecal next, String group) => ctx.set(
    ctx.d.copyWith(
      decals: [for (final (i, c) in ctx.d.decals.indexed) i == sel ? next : c],
    ),
    group: 'decal $sel $group',
  );
  void look(String surface) {
    for (final s in t.surfaces) {
      if (s.id == surface) ctx.onShot?.call(s.shot);
    }
  }

  void add(String art) {
    final d = ctx.d;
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
  return [
    if (d.decals.isEmpty)
      NoteRow('No stickers yet: add one below.')
    else
      ChoiceRow(
        'Sticker',
        [
          for (final (i, c) in d.decals.indexed)
            Choice(
              '${i + 1}  ${_decalName(t, c)}',
              selected: i == sel,
              pick: () {
                ctx.controller.selectDecal(i);
                look(c.part);
              },
              picture: () => StickerPicture(c.art),
            ),
        ],
        id: 'sticker',
        none: 'Pick one…',
        grid: true,
        help: 'The sticker the rows below move, size and turn.',
      ),
    if (cur != null) ...[
      ChoiceRow('On', [
        for (final s in t.surfaces)
          Choice(
            s.label,
            selected: s.id == cur.part,
            pick: () {
              change(cur.copyWith(part: s.id), 'part');
              look(s.id);
            },
          ),
      ], id: 'surface'),
      NumberRow(
        'Across',
        id: 'across',
        value: cur.u,
        min: 0,
        max: 1,
        format: _percent,
        onChanged: (v) => change(cur.copyWith(u: v), 'u'),
      ),
      NumberRow(
        'Along',
        id: 'along',
        value: cur.v,
        min: 0,
        max: 1,
        steps: 40,
        format: _percent,
        onChanged: (v) => change(cur.copyWith(v: v), 'v'),
      ),
      NumberRow(
        'Size',
        id: 'size',
        value: cur.size,
        min: 0.15,
        max: 2,
        steps: 37,
        format: _percent,
        onChanged: (v) => change(cur.copyWith(size: v), 'size'),
      ),
      NumberRow(
        'Turn',
        id: 'turn',
        value: cur.turn * 180 / math.pi,
        min: -180,
        max: 180,
        // (15° steps: the quarter turns are among them.)
        steps: 24,
        format: (v) => '${v.round()}°',
        onChanged: (v) => change(cur.copyWith(turn: v * math.pi / 180), 'turn'),
      ),
      SwitchRow(
        'Mirrored',
        id: 'mirror',
        value: cur.mirror,
        onChanged: (m) => change(cur.copyWith(mirror: m), 'mirror'),
      ),
      ActionRow(
        'Take this sticker off',
        icon: Icons.delete_outline,
        id: 'remove',
        run: (_) {
          ctx.set(
            ctx.d.copyWith(
              decals: [
                for (final (i, c) in ctx.d.decals.indexed)
                  if (i != sel) c,
              ],
            ),
          );
          ctx.controller.selectDecal(-1);
        },
      ),
    ],
    HeadingRow(full ? 'The ride is full' : 'Add a sticker'),
    if (!full) ...[
      ChoiceRow(
        'Add a sticker',
        [
          for (final (id, label) in t.stickers)
            Choice(
              label,
              selected: false,
              pick: () => add(id),
              picture: () => StickerPicture(id),
            ),
        ],
        id: 'add',
        kind: ChoiceKind.add,
        none: '${t.stickers.length} to pick from',
      ),
      ActionRow(
        'A word of your own',
        icon: Icons.keyboard_outlined,
        id: 'word',
        key: const Key('stickerWordButton'),
        run: (context) async {
          final w = await askText(
            context,
            title: 'Sticker word',
            maxLength: 10,
            allowed: RegExp('[A-Za-z0-9!? ]'),
            upper: true,
            pad: padUi(context),
          );
          if (w != null && w.trim().isNotEmpty) add('$wordSticker${w.trim()}');
        },
      ),
    ],
  ];
}

String _percent(double v) => '${(v * 100).round()}%';
