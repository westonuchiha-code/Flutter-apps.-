import 'package:character_kit/facet.dart';
import 'package:material_ui/material_ui.dart';

import '../rows.dart';
import 'weapon_controller.dart';
import 'weapon_render.dart';

/// What a weapon page needs: the weapon, how to change it, the look its
/// pictures are drawn in and what draws them.
class WeaponCtx {
  WeaponCtx(
    this.controller,
    this.look,
    this.thumbs, {
    this.library,
    this.onLoaded,
  });
  final WeaponController controller;
  final FacetLook look;
  final WeaponThumbs thumbs;

  /// The weapons saved on this device.
  final WeaponLibrary? library;

  /// Told when a saved weapon is loaded from the Start page (its name),
  /// so saving it again replaces it without asking.
  final ValueChanged<String>? onLoaded;

  WeaponDesign get d => controller.design;
  void set(WeaponDesign next) => controller.set(next);
}

/// One page of a weapon category: its name, the camera shot it wants
/// ([WeaponCam.shots]) and its rows.
class WeaponPage {
  const WeaponPage(this.label, this.shot, this.rows);
  final String label, shot;
  final List<PageRow> Function(WeaponCtx ctx) rows;
}

/// A category of the top bar in the Weapon Creator, with its pages.
/// [shuffleAll]: its shuffle changes the type too, not only the colours.
class WeaponCategory {
  const WeaponCategory(
    this.id,
    this.label,
    this.icon,
    this.pages, {
    this.shuffleAll = false,
  });
  final String id, label;
  final IconData icon;
  final List<WeaponPage> pages;
  final bool shuffleAll;
}

const weaponCategories = <WeaponCategory>[
  WeaponCategory('start', 'Start', Icons.star_outline, [
    WeaponPage('Weapons', 'full', _start),
  ], shuffleAll: true),
  WeaponCategory('type', 'Type', Icons.shield_outlined, [
    WeaponPage('Kind', 'full', _kind),
  ], shuffleAll: true),
  WeaponCategory('colours', 'Colours', Icons.palette_outlined, [
    WeaponPage('Colourway', 'face', _colourway),
  ]),
];

/// A row choosing one of [options] (each a design), pictured.
ChoiceRow _row(
  WeaponCtx ctx,
  String label,
  List<(String, WeaponDesign, bool)> options, {
  required String id,
  String? help,
  String none = '—',
  ValueChanged<WeaponDesign>? onPicked,
  List<int?>? swatches,
}) => ChoiceRow(
  label,
  [
    for (final (i, (name, d, on)) in options.indexed)
      Choice(
        name,
        selected: on,
        swatch: swatches?[i],
        pick: () {
          ctx.set(d);
          onPicked?.call(d);
        },
        preview: () => ctx.controller.startPreview(d),
        picture: () =>
            WeaponThumb(thumbs: ctx.thumbs, design: d, look: ctx.look),
      ),
  ],
  id: id,
  help: help,
  none: none,
  endPreview: ctx.controller.endPreview,
);

/// Every design of [kind] as a choice: the one being made in its own
/// colourway, the others in theirs (the current one when they have it).
List<(String, WeaponDesign, bool)> _designs(WeaponCtx ctx, WeaponKind kind) {
  final d = ctx.d;
  return [
    for (final t in weaponTypesOf(kind))
      (
        t.label,
        d.copyWith(type: t.id, colourway: t.colourway(d.colourway).id),
        d.type == t.id,
      ),
  ];
}

List<PageRow> _start(WeaponCtx ctx) {
  final d = ctx.d;
  final mine = ctx.library?.items ?? const <WeaponDesign>[];
  return [
    if (mine.isNotEmpty)
      _row(
        ctx,
        'My weapons',
        [for (final w in mine) (w.name, w, w == d)],
        id: 'mine',
        none: 'Pick one…',
        onPicked: (w) => ctx.onLoaded?.call(w.name),
      ),
    _row(
      ctx,
      'Swords',
      _designs(ctx, WeaponKind.sword),
      id: 'presets',
      help:
          'Every sword: its colours are on the Colours page; your name '
          'stays.',
    ),
    _row(
      ctx,
      'Shields',
      _designs(ctx, WeaponKind.shield),
      id: 'presetShields',
      help:
          'Every shield: its colours are on the Colours page; your name '
          'stays.',
    ),
    NoteRow(
      'Swords go in the right hand, shields on the left arm. Save one and '
      'the Character Creator can carry it (Gear).',
    ),
  ];
}

List<PageRow> _kind(WeaponCtx ctx) {
  final sword = ctx.controller.type.kind == WeaponKind.sword;
  return [
    _row(
      ctx,
      'Sword',
      _designs(ctx, WeaponKind.sword),
      id: 'type',
      none: 'A shield',
    ),
    _row(
      ctx,
      'Shield',
      _designs(ctx, WeaponKind.shield),
      id: 'shieldType',
      none: 'A sword',
    ),
    NoteRow(
      sword ? 'Held in the right hand.' : 'Strapped to the left fore arm.',
    ),
  ];
}

List<PageRow> _colourway(WeaponCtx ctx) {
  final d = ctx.d, t = ctx.controller.type;
  return [
    _row(
      ctx,
      'Colourway',
      [
        for (final c in t.colourways)
          (c.label, d.copyWith(colourway: c.id), d.colourway == c.id),
      ],
      swatches: [for (final c in t.colourways) c.main],
      id: 'colourway',
    ),
  ];
}
