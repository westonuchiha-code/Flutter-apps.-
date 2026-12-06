import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' show imageFromArgb;
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'controller.dart';
import 'library.dart';
import 'mood_preview.dart';
import 'mood_thumbs.dart';
import 'moves_picker.dart';
import 'render.dart';
import 'weapons/weapon_controller.dart';
import 'weapons/weapon_render.dart';
import 'rows.dart';
import 'tabs_gear.dart';
import 'tabs_prints.dart';
import 'tabs_wear.dart';

part 'tabs_face.dart';
part 'tabs_mood.dart';

/// What a tab's page needs: the character, how to change it, the look
/// its pictures are drawn in.
class TabCtx {
  TabCtx(
    this.controller,
    this.look, {
    this.onBackView,
    this.library,
    this.onLoaded,
    this.onRename,
    this.onRandomAll,
    this.weapons,
    this.weaponThumbs,
    this.onLockerWeapon,
  });
  final CreatorController controller;
  final FacetLook look;

  /// The characters saved on this device.
  final CharacterLibrary? library;

  /// Asks the preview to look at the back (back prints).
  final ValueChanged<bool>? onBackView;

  /// Told when a saved character is loaded from the Start page (by its
  /// name), so saving it again replaces it without asking.
  final ValueChanged<String>? onLoaded;

  /// Asks for a new name (the on-screen keyboard with a controller).
  final VoidCallback? onRename;

  /// Shuffles the whole character.
  final VoidCallback? onRandomAll;

  /// The weapons saved on this device (the Gear page), what pictures
  /// them, and how to pick one from the Asset Locker.
  final WeaponLibrary? weapons;
  final WeaponThumbs? weaponThumbs;
  final VoidCallback? onLockerWeapon;

  CharacterDesign get d => controller.design;
  void set(CharacterDesign next, {String? group}) =>
      controller.set(next, group: group);
}

/// One page of a category: what it is called, where the camera goes for
/// it, and its rows.
class SubTab {
  const SubTab(
    this.label,
    this.framing,
    this.rows, {
    this.orbit = false,
    this.shuffle,
  });
  final String label;
  final Framing framing;
  final bool orbit;
  final List<PageRow> Function(TabCtx ctx) rows;

  /// What "randomise this" changes here.
  final Shuffle? shuffle;
}

/// A category of the top bar, with its pages.
class Category {
  const Category(this.id, this.label, this.icon, this.subs, this.shuffle);
  final String id, label;
  final IconData icon;
  final List<SubTab> subs;
  final Shuffle shuffle;
}

final List<Category> categories = [
  Category('presets', 'Start', Icons.groups_2_outlined, [
    SubTab('Origins', Framing.full, _origins),
  ], Shuffle.all),
  Category('body', 'Body', Icons.accessibility_new, [
    SubTab('Type', Framing.full, _bodyType),
    SubTab('Shape', Framing.full, _bodyShape),
    SubTab('Skin', Framing.face, _skin),
  ], Shuffle.body),
  Category('face', 'Face', Icons.face_retouching_natural, [
    ...faceSubTabs,
    SubTab('Mood', Framing.face, _moodPage),
  ], Shuffle.face),
  Category('hair', 'Hair', Icons.content_cut, [
    SubTab('Style', Framing.head, _hairStyle, orbit: true),
    SubTab('Colour', Framing.head, _hairColour, orbit: true),
  ], Shuffle.hair),
  Category('clothes', 'Clothes', Icons.checkroom, [
    SubTab('Top', Framing.torso, _top),
    SubTab('Jacket', Framing.torso, jacketPage),
    SubTab('Bottoms', Framing.legs, _bottoms),
    SubTab('Shoes', Framing.feet, _shoes),
    SubTab('Socks', Framing.feet, _socks),
  ], Shuffle.clothes),
  Category('outfits', 'Outfits', Icons.style_outlined, [
    SubTab('Looks', Framing.full, _outfits),
    SubTab('Parody', Framing.full, _parody),
    SubTab('Owner Art', Framing.full, _ownerArt),
    SubTab('Street JP', Framing.full, _streetJp),
  ], Shuffle.clothes),
  // (New categories go after these: tests and shots count from the left.)
  ...wearCategories,
  ...printCategories,
  ...gearCategories,
  // (How the character is shown, not part of it: see moves_picker.dart.)
  Category('moves', 'Moves', Icons.directions_run, [
    SubTab('Moves', Framing.full, (ctx) => movesRows()),
    SubTab('Pose', Framing.full, (ctx) => poseRows(ctx.d, ctx.look)),
  ], Shuffle.all),
];

// ------------------------------------------------------------ helpers

/// An option of a row: what choosing it makes, and whether it is on.
class Opt {
  const Opt(
    this.label,
    this.result,
    this.selected, {
    this.art,
    this.tip,
    this.swatch,
  });
  final String label;
  final CharacterDesign result;
  final bool selected;

  /// A picture of its own (a print), in place of the character.
  final Widget? art;
  final String? tip;

  /// A colour shown by its name (a colourway, a metal).
  final int? swatch;
}

/// A row choosing one of [opts]: left and right step through them, A
/// opens a grid of pictures of the character wearing each ([framing]),
/// and the cursor on a picture shows it on the big model. [pictures]
/// false: a grid of names.
ChoiceRow optRow(
  TabCtx ctx,
  String label,
  List<Opt> opts, {
  Framing framing = Framing.full,
  bool pictures = true,
  String? group,
  double tile = 1,
  String? id,
  String? help,
  String none = '—',
  ChoiceKind kind = ChoiceKind.one,
  ValueChanged<Opt>? onPicked,
}) => ChoiceRow(
  label,
  [
    for (final o in opts)
      Choice(
        o.label,
        selected: o.selected,
        tip: o.tip,
        swatch: o.swatch,
        blocked: o.selected || kind != ChoiceKind.one
            ? null
            : () => blockedNote(ctx.controller.design, o.result),
        pick: () {
          ctx.set(o.result, group: group);
          onPicked?.call(o);
        },
        preview: () => ctx.controller.startPreview(o.result),
        picture: !pictures
            ? null
            : () =>
                  o.art ??
                  CharThumb(design: o.result, framing: framing, look: ctx.look),
      ),
  ],
  id: id,
  help: help,
  none: none,
  kind: kind,
  tile: tile,
  endPreview: ctx.controller.endPreview,
);

/// A row choosing a colour: [result] is the design with colour c (null:
/// none).
ColourRow colourRow(
  TabCtx ctx,
  String label,
  int? value,
  List<(String, int)> palette,
  CharacterDesign Function(int? c) result, {
  bool allowNone = false,
  String noneLabel = 'Auto',
  String? group,
  String? id,
  String? help,
  List<int> others = const [],
  int? noneShows,
  bool custom = true,
}) => ColourRow(
  label,
  value: value,
  noneShows: noneShows,
  palette: palette,
  allowNone: allowNone,
  noneLabel: noneLabel,
  others: others,
  custom: custom,
  id: id,
  help: help,
  onPick: (c) => ctx.set(result(c), group: group),
  onPreview: (c) => ctx.controller.startPreview(result(c)),
  endPreview: ctx.controller.endPreview,
);

/// A row for one colour channel of the design.
ColourRow channelRow(
  TabCtx ctx,
  String ch, {
  String? label,
  List<(String, int)>? palette,
  bool allowNone = false,
  String noneLabel = 'Auto',
  String? scope,
}) => colourRow(
  ctx,
  label ?? channelLabel(ch),
  scope == null
      ? ctx.d.colors[ch]
      // (Where "its own colour" is a choice, a slot without a colour of
      // its own shows that, not the colour it takes from the outfit:
      // otherwise the first press right "chose" what was on already.)
      : allowNone
      ? switch (ctx.d.colors[ColorScope.key(scope, ch)]) {
          0 || null => null,
          final int c => c,
        }
      : ctx.d.colorsIn(scope)[ch],
  palette ?? clothPalette,
  noneShows: scope == null ? null : ctx.d.colors[ch],
  (c) => scope != null
      ? withScopedColors(ctx.d, scope, {ch: c})
      : c == null
      ? withoutColors(ctx.d, [ch])
      : withColors(ctx.d, {ch: c}),
  allowNone: allowNone,
  noneLabel: noneLabel,
  id: 'colour:$ch',
);

/// A row of ready-made colourings of [part] (null if it has none).
ChoiceRow? colourwayRow(
  TabCtx ctx,
  FacetPart? part, {
  String label = 'Colourway',
  String? none,
  String? scope,
  bool ownIsFirst = false,
  Set<String> skip = const {},
}) {
  if (part == null || part.colorways.isEmpty) return null;
  final set = scope == null ? ctx.d.colors : ctx.d.colorsIn(scope);
  // (A part that looks like its first colourway while nothing is set.)
  final own = ownIsFirst && !part.channels.any(set.containsKey);
  final now = own ? {...set, ...part.colorways.first.colors} : set;
  final ways = [
    for (final c in part.colorways)
      skip.isEmpty
          ? c
          : Colorway(c.name, {
              for (final e in c.colors.entries)
                if (!skip.contains(e.key)) e.key: e.value,
            }),
  ];
  return optRow(
    ctx,
    label,
    [
      for (final c in ways)
        Opt(
          c.name,
          scope == null
              ? withColorway(ctx.d, c)
              : withScopedColors(ctx.d, scope, c.colors),
          c.colors.entries.every((e) => now[e.key] == e.value),
          swatch: c.colors.values.firstOrNull,
        ),
    ],
    pictures: false,
    none: none ?? 'Your mix',
    id: 'colourway:${part.id}',
  );
}

/// The colour rows of [part], and its ready-made colourways.
/// They change [scope]'s clothes alone (see `ColorScope`).
List<PageRow> _partColours(TabCtx ctx, FacetPart? part, String scope) {
  if (part == null) return const [];
  return [
    ?colourwayRow(ctx, part, scope: scope),
    for (final ch in part.channels)
      if (ch != ColorChannel.skin) channelRow(ctx, ch, scope: scope),
  ];
}

/// Whether [p] has the photo finishes (the wardrobe's clothes do, but
/// for [paintedOnly]).
bool _hasFinish(FacetPart? p) =>
    p != null &&
    !paintedOnly.contains(p.id) &&
    (wardrobeParts.contains(p) || p.defaultFinish != FabricFinish.painted);

/// The wardrobe's clothes that look the same in every finish (their
/// painters draw no cloth texture), so they have no Finish row.
/// (test/wear_test.dart checks the list against the painted pages.)
const paintedOnly = {
  'jacket_track_stripe',
  'jacket_windbreaker_colourblock',
  'knit_crewneck_chunky',
  'shirt_chambray_button',
  'top_tube',
  'top_crop_tank',
  'top_tied_shirt',
  'jacket_crop_denim',
  'jacket_crop_bomber',
  'jacket_bolero',
  'jacket_crop_moto',
  'jacket_crop_track',
  'jacket_crop_puffer',
  'skirt_plaid_mini',
  'shoe_skate_puffy',
  'shoe_grind_plate',
  'shoe_heel_wheel',
  'shoe_skate_suede_low',
  'shoe_skate_mid',
  'shoe_runner_chunky_2k',
  'shoe_platform_hi_quilted',
};

PageRow _finish(TabCtx ctx, String slot) {
  // (The part's own finish is left unset, so it still follows the part
  // when another is put on.)
  final rest = {...ctx.d.finishes}..remove(slot);
  final own = ctx.d.copyWith(finishes: rest).finishIn(slot);
  return optRow(
    ctx,
    'Finish',
    [
      for (final (f, label) in const [
        (FabricFinish.painted, 'Painted'),
        (FabricFinish.photo, 'Photo'),
        (FabricFinish.redraw, 'Redraw'),
      ])
        Opt(
          label,
          ctx.d.copyWith(finishes: f == own ? rest : {...rest, slot: f}),
          ctx.d.finishIn(slot) == f,
        ),
    ],
    pictures: false,
    id: 'finish:$slot',
    help: 'How the cloth is drawn: flat paint, a photo texture, or redrawn.',
  );
}

FaceDesign _face(FaceDesign f, Map<String, Object?> changes) {
  final j = f.toJson();
  changes.forEach((k, v) => v == null ? j.remove(k) : j[k] = v);
  return FaceDesign.fromJson(j);
}

CharacterDesign _withFace(CharacterDesign d, Map<String, Object?> changes) =>
    d.copyWith(face: _face(d.face, changes));

/// Options from a list of face features (null: the style's own).
List<Opt> _featureOpts(
  TabCtx ctx,
  List<FaceFeature> list,
  String key,
  String? current, {
  String? defaultLabel,
}) => [
  if (defaultLabel != null)
    Opt(defaultLabel, _withFace(ctx.d, {key: null}), current == null),
  for (final f in list)
    Opt(f.label, _withFace(ctx.d, {key: f.id}), current == f.id),
];

// ------------------------------------------------------------ start

List<PageRow> _origins(TabCtx ctx) {
  final d = ctx.d;
  String key(CharacterDesign x) => jsonEncode(x.toJson());
  final now = key(d);
  final opts = [
    for (final (name, base) in [
      ('Juno', junoDesign),
      ('Kei', keiDesign),
      ('Bo', boDesign),
    ])
      Opt(
        name,
        base.copyWith(name: name),
        now == key(base.copyWith(name: name)),
      ),
    for (var seed = 1; seed <= 9; seed++)
      if (CharacterDesign.random(seed * 7 + 3).copyWith(name: 'Rookie $seed')
          case final r)
        // (Shown as chosen while it is worn as it came, so left and
        // right step on from it.)
        Opt('Random $seed', r, now == key(r)),
  ];
  final mine = ctx.library?.items ?? const <CharacterDesign>[];
  return [
    if (ctx.onRename != null)
      ActionRow(
        'Name',
        icon: Icons.edit_outlined,
        value: d.name,
        key: const Key('nameRow'),
        run: (_) => ctx.onRename!(),
      ),
    if (mine.isNotEmpty)
      optRow(
        ctx,
        'My characters',
        [for (final c in mine) Opt(c.name, c, now == key(c))],
        tile: 1.1,
        none: 'Pick one…',
        onPicked: (o) => ctx.onLoaded?.call(o.result.name),
      ),
    optRow(
      ctx,
      'Origin',
      opts,
      tile: 1.1,
      none: 'Your own',
      help: 'Start from a ready-made character, then change anything.',
    ),
    if (ctx.onRandomAll != null)
      ActionRow(
        'Randomise everything',
        icon: Icons.casino_outlined,
        run: (_) => ctx.onRandomAll!(),
      ),
  ];
}

// ------------------------------------------------------------ body

List<PageRow> _bodyType(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final b in FacetParts.inSlot(PartSlot.body))
      Opt(b.label, repair(d.copyWith(body: b.id)), d.body == b.id),
  ];
  return [optRow(ctx, 'Body', opts, tile: 1.2), ..._skinRows(ctx)];
}

List<PageRow> _bodyShape(TabCtx ctx) {
  final p = ctx.d.proportions;
  final t = ctx.d.tweaks;
  Proportions with_(String k, double v) =>
      Proportions.fromJson({...p.toJson(), k: v});
  return [
    for (final (label, key, value) in [
      ('Height', 'height', p.height),
      ('Head', 'head', p.head),
      ('Legs', 'legs', p.legs),
      ('Shoulders', 'shoulders', p.shoulders),
      ('Build', 'build', p.build),
    ])
      NumberRow(
        label,
        value: value,
        min: Proportions.min,
        max: Proportions.max,
        format: (v) => '${(v * 100).round()}%',
        onChanged: (v) => ctx.set(
          ctx.d.copyWith(proportions: with_(key, v)),
          group: 'prop.$key',
        ),
      ),
    HeadingRow('Part by part'),
    for (final id in BodyTweaks.ids)
      NumberRow(
        BodyTweaks.labels[id]!,
        id: 'tweak.$id',
        value: t[id],
        min: BodyTweaks.min,
        max: BodyTweaks.max,
        rest: 0,
        onChanged: (v) => ctx.set(
          ctx.d.copyWith(tweaks: t.withValue(id, _snapTweak(v))),
          group: 'tweak.$id',
        ),
      ),
    ActionRow(
      'Parts as measured',
      icon: Icons.restart_alt,
      run: (_) => ctx.set(ctx.d.copyWith(tweaks: const BodyTweaks())),
      help: 'Every part back to the body type\'s own shape.',
    ),
    ActionRow(
      'As measured',
      icon: Icons.restart_alt,
      run: (_) => ctx.set(
        ctx.d.copyWith(
          proportions: const Proportions(),
          tweaks: const BodyTweaks(),
        ),
      ),
      help: 'Every proportion and part back to the body type\'s own.',
    ),
  ];
}

/// A part slider's value on its step (so stepping back lands on 0).
double _snapTweak(double v) => (v * 10).round() / 10;

List<PageRow> _skinRows(TabCtx ctx) {
  final natural = [
    for (final t in skinTones)
      if (t.human) (t.label, t.color),
  ];
  final odd = [
    for (final t in skinTones)
      if (!t.human) (t.label, t.color),
  ];
  CharacterDesign skin(int? c) =>
      withColors(ctx.d, {ColorChannel.skin: c ?? natural.first.$2});
  final cur = ctx.d.colors[ColorChannel.skin];
  return [
    colourRow(
      ctx,
      'Skin tone',
      cur,
      natural,
      skin,
      group: 'skin',
      others: [for (final o in odd) o.$2],
      id: 'skin',
    ),
    colourRow(
      ctx,
      'Fantasy skin',
      cur,
      odd,
      skin,
      others: [for (final n in natural) n.$2],
      id: 'fantasy',
    ),
  ];
}

const _blushSwatches = <(String, int)>[
  ('Pink', 0xFFFF8C9C),
  ('Rose', 0xFFFF6E8A),
  ('Coral', 0xFFE8705A),
  ('Berry', 0xFFD8607A),
  ('Peach pink', 0xFFFFA0B4),
  ('Mauve', 0xFFC86A8C),
];

List<PageRow> _skin(TabCtx ctx) => [
  ..._skinRows(ctx),
  channelRow(
    ctx,
    ColorChannel.blush,
    palette: _blushSwatches,
    allowNone: true,
    noneLabel: 'From the skin',
  ),
];

// ------------------------------------------------------------ face
// (The face's pages are in tabs_face.dart.)

String _words(String name) => name
    .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
    .replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase());

// ------------------------------------------------------------ hair

List<(String, int)> get _hairPalette => [
  for (final c in hairColorways) (c.name, c.colors[ColorChannel.hair]!),
];

/// The hair colour: picking one of the colourways' colours puts on that
/// colourway (its light and roots too).
ColourRow _hairColourRow(TabCtx ctx) => colourRow(
  ctx,
  'Hair colour',
  ctx.d.colors[ColorChannel.hair],
  _hairPalette,
  (c) {
    final way = hairColorways.where((w) => w.colors[ColorChannel.hair] == c);
    return way.isEmpty
        ? withColors(ctx.d, {ColorChannel.hair: c ?? 0xFF2A2226})
        : withColorway(ctx.d, way.first);
  },
  id: 'hairColour',
);

List<PageRow> _hairStyle(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final h in partsFor(d, PartSlot.hair))
      Opt(
        h.label,
        d.copyWith(
          hair: h.id,
          face: _face(d.face, {'ears': (h as HairPart).sidePaint}),
        ),
        d.hair == h.id,
      ),
  ];
  return [
    optRow(ctx, 'Hair', opts, framing: Framing.head),
    _hairColourRow(ctx),
  ];
}

List<PageRow> _hairColour(TabCtx ctx) {
  final d = ctx.d;
  final hair = d.colors[ColorChannel.hair] ?? 0xFF2A2226;
  final (h, s, v) = toHsv(hair);
  CharacterDesign mix(double h, double s, double v) =>
      withColors(ctx.d, {ColorChannel.hair: fromHsv(h, s, v)});
  return [
    optRow(
      ctx,
      'Colourway',
      [
        for (final c in hairColorways)
          Opt(
            c.name,
            withColorway(d, c),
            c.colors.entries.every((e) => d.colors[e.key] == e.value),
            swatch: c.colors[ColorChannel.hair],
          ),
      ],
      pictures: false,
      none: 'Your mix',
    ),
    HeadingRow('Mix your own'),
    NumberRow(
      'Hue',
      value: h,
      min: 0,
      max: 359.9,
      steps: 36,
      format: (x) => '${x.round()}°',
      onChanged: (x) => ctx.set(mix(x, s, v), group: 'hair.h'),
    ),
    NumberRow(
      'Colour',
      value: s,
      min: 0,
      max: 1,
      format: (x) => '${(x * 100).round()}%',
      onChanged: (x) => ctx.set(mix(h, x, v), group: 'hair.s'),
    ),
    NumberRow(
      'Light',
      value: v,
      min: 0.05,
      max: 1,
      format: (x) => '${(x * 100).round()}%',
      onChanged: (x) => ctx.set(mix(h, s, x), group: 'hair.v'),
    ),
    channelRow(
      ctx,
      ColorChannel.hairLight,
      palette: const [
        ('White', 0xFFFFFFFF),
        ('Lime', 0xFFF2FF8A),
        ('Pink', 0xFFFF9CF0),
        ('Mint', 0xFFD8FFF0),
        ('Sky', 0xFF7CD8FF),
        ('Gold', 0xFFFFD84A),
      ],
      allowNone: true,
      noneLabel: 'None',
    ),
    channelRow(
      ctx,
      ColorChannel.hairRoots,
      palette: [
        for (final c in hairColorways.take(8))
          (c.name, c.colors[ColorChannel.hair]!),
      ],
      allowNone: true,
      noneLabel: 'No roots',
    ),
  ];
}

// ------------------------------------------------------------ clothes

List<PageRow> _top(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final t in partsFor(d, PartSlot.top))
      Opt(t.label, repair(d.copyWith(top: t.id)), d.top == t.id),
  ];
  final part = FacetParts.top(d.top);
  return [
    optRow(ctx, 'Top', opts, framing: Framing.torso),
    if (d.outer != null && !d.outerOpen)
      NoteRow(
        'A jacket is zipped over it: wear the jacket open (Jacket page) '
        'to see the top.',
      ),
    ..._partColours(ctx, part, ColorScope.top),
    if (_hasFinish(part)) _finish(ctx, 'top'),
  ];
}

List<PageRow> _bottoms(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final b in partsFor(d, PartSlot.bottom))
      Opt(b.label, repair(d.copyWith(bottom: b.id)), d.bottom == b.id),
  ];
  final part = FacetParts.bottom(d.bottom);
  return [
    optRow(ctx, 'Bottoms', opts, framing: Framing.legs),
    ..._partColours(ctx, part, ColorScope.bottom),
    if (part != null && !part.channels.contains(ColorChannel.bottom))
      channelRow(ctx, ColorChannel.bottom, scope: ColorScope.bottom),
    if (_hasFinish(part)) _finish(ctx, 'bottom'),
  ];
}

List<PageRow> _shoes(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final s in partsFor(d, PartSlot.shoes))
      Opt(s.label, repair(d.copyWith(shoes: s.id)), d.shoes == s.id),
  ];
  final part = FacetParts.shoes(d.shoes);
  return [
    optRow(ctx, 'Shoes', opts, framing: Framing.feet),
    ..._partColours(ctx, part, ColorScope.shoes),
    if (part != null && part.channels.isEmpty) ...[
      channelRow(ctx, ColorChannel.shoe, scope: ColorScope.shoes),
      channelRow(ctx, ColorChannel.sole, scope: ColorScope.shoes),
    ],
    if (_hasFinish(part)) _finish(ctx, 'shoes'),
  ];
}

List<PageRow> _socks(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final s in partsFor(d, PartSlot.socks))
      Opt(s.label, d.copyWith(socks: s.id), d.socks == s.id),
  ];
  return [
    optRow(ctx, 'Socks', opts, framing: Framing.feet),
    // (Socks "as the bottom wears them" are painted with the bottom, and
    // have no colour to change where it covers them.)
    if ((FacetParts.find(PartSlot.socks, d.socks) as SockPart?)?.paint !=
            null ||
        (FacetParts.bottom(d.bottom)?.channels.contains(ColorChannel.sock) ??
            false))
      channelRow(
        ctx,
        ColorChannel.sock,
        label: 'Colour',
        allowNone: true,
        scope:
            (FacetParts.find(PartSlot.socks, d.socks) as SockPart?)?.paint ==
                null
            ? ColorScope.bottom
            : ColorScope.socks,
      ),
  ];
}

// ------------------------------------------------------------ outfits

PageRow _outfitRow(TabCtx ctx, String label, List<Outfit> list) {
  final d = ctx.d;
  final opts = <Opt>[];
  for (final o in list) {
    final r = o.on(d).copyWith(necklaces: d.necklaces);
    if (r.validate().isNotEmpty) continue;
    opts.add(
      Opt(
        o.label,
        r,
        d.top == o.top &&
            d.bottom == o.bottom &&
            d.shoes == o.shoes &&
            d.print == o.print &&
            o.colors.entries.every((e) => d.colors[e.key] == e.value),
      ),
    );
  }
  return optRow(
    ctx,
    label,
    opts,
    tile: 1.1,
    none: 'Your own',
    help: 'A whole outfit in one go: top, bottoms, shoes and colours.',
  );
}

List<PageRow> _outfits(TabCtx ctx) => [
  _outfitRow(ctx, 'Look', wardrobeOutfits),
];

List<PageRow> _ownerArt(TabCtx ctx) => [
  _outfitRow(ctx, 'Owner Art', ownerArtOutfits),
];

List<PageRow> _streetJp(TabCtx ctx) => [
  _outfitRow(ctx, 'Street JP', streetJpOutfits),
];

List<PageRow> _parody(TabCtx ctx) => [
  _outfitRow(ctx, 'Parody pack', parodyOutfits),
];

// ------------------------------------------------------------ pictures

/// A big print's own picture on cloth of the colour [ground] ([tiles]
/// across for an all-over tile).
class PrintPicture extends StatefulWidget {
  const PrintPicture({
    super.key,
    required this.id,
    required this.ground,
    this.tiles = 1,
  });
  final String id;
  final int ground;
  final int tiles;

  @override
  State<PrintPicture> createState() => _PrintPictureState();
}

final _printImages = <String, Future<ui.Image>>{};

Future<ui.Image> _printImage(String id, int ground, int tiles) {
  final key = '$id $ground $tiles';
  return _printImages[key] ??= () {
    final a = printArt(id)!;
    final w = a.w * tiles, h = a.h * tiles;
    final px = Uint32List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = a.ps1[(y % a.h) * a.w + (x % a.w)];
        px[y * w + x] = i == 255 ? ground : a.colorOn(i, ground);
      }
    }
    return imageFromArgb(px, w, h);
  }();
}

class _PrintPictureState extends State<PrintPicture> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PrintPicture old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.ground != widget.ground) _load();
  }

  void _load() => _printImage(widget.id, widget.ground, widget.tiles).then((i) {
    if (mounted) setState(() => _img = i);
  });

  @override
  Widget build(BuildContext context) => Container(
    color: Color(widget.ground),
    padding: const EdgeInsets.all(4),
    child: _img == null
        ? null
        : RawImage(
            image: _img,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
          ),
  );
}
