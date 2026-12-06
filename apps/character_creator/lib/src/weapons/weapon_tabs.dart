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

/// What a category's shuffle changes.
enum WeaponShuffle {
  /// The design and its colourway.
  all,

  /// The parts (the design stays).
  parts,

  /// The colourway.
  colours,
}

/// A category of the top bar in the Weapon Creator, with its pages.
class WeaponCategory {
  const WeaponCategory(
    this.id,
    this.label,
    this.icon,
    this.pages, {
    this.shuffle = WeaponShuffle.colours,
  });
  final String id, label;
  final IconData icon;
  final List<WeaponPage> pages;
  final WeaponShuffle shuffle;
}

/// The categories for a sword or a shield: Start, its parts (a page a
/// part: Blade, Guard, Grip, Pommel; or Shape, Face, Rim, Boss, Extras)
/// and Colours.
List<WeaponCategory> weaponCategoriesFor(WeaponKind kind) =>
    kind == WeaponKind.sword ? _swordCategories : _shieldCategories;

const _startCategory = WeaponCategory('start', 'Start', Icons.star_outline, [
  WeaponPage('Weapons', 'full', _start),
], shuffle: WeaponShuffle.all);
const _coloursCategory = WeaponCategory(
  'colours',
  'Colours',
  Icons.palette_outlined,
  [WeaponPage('Colourway', 'face', _colourway)],
);

final _swordCategories = <WeaponCategory>[
  _startCategory,
  _partsCategory(WeaponKind.sword),
  _coloursCategory,
];
final _shieldCategories = <WeaponCategory>[
  _startCategory,
  _partsCategory(WeaponKind.shield),
  _coloursCategory,
];

WeaponCategory _partsCategory(WeaponKind kind) => WeaponCategory(
  'parts',
  'Parts',
  kind == WeaponKind.sword ? Icons.colorize : Icons.shield_outlined,
  [
    for (final slot in weaponSlotsOf(kind))
      WeaponPage(
        slot.label,
        kind == WeaponKind.shield && slot != WeaponSlot.shape ? 'face' : 'full',
        (ctx) => _partRows(ctx, slot),
      ),
  ],
  shuffle: WeaponShuffle.parts,
);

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
        d.copyWith(
          type: t.id,
          colourway: t.colourway(d.colourway).id,
          parts: const {},
          options: const {},
        ),
        d.type == t.id && !d.custom,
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

/// A part's page: every part for [slot] (a picture of the weapon with
/// each), then the chosen part's options.
List<PageRow> _partRows(WeaponCtx ctx, WeaponSlot slot) {
  final d = ctx.d;
  final parts = weaponPartsOf(slot);
  final extras = slot == WeaponSlot.extras;
  final colours = ctx.controller.type.colourway(d.colourway);
  final rows = <PageRow>[
    if (extras)
      ChoiceRow(
        'Extras',
        [
          for (final p in parts)
            () {
              final on = d.extras.contains(p);
              final shown = on ? d : d.withPart(p);
              return Choice(
                p.label,
                selected: on,
                pick: () => ctx.set(ctx.d.withPart(p)),
                preview: () => ctx.controller.startPreview(shown),
                picture: () => WeaponThumb(
                  thumbs: ctx.thumbs,
                  design: shown,
                  look: ctx.look,
                ),
              );
            }(),
        ],
        kind: ChoiceKind.many,
        id: 'extras',
        none: 'None',
        help: 'Switch extras on and off; any number go together.',
        endPreview: ctx.controller.endPreview,
      )
    else
      _row(
        ctx,
        slot.label,
        [for (final p in parts) (p.label, d.withPart(p), d.partAt(slot) == p)],
        id: slot.name,
        help: _help[slot],
      ),
  ];
  for (final part in extras ? d.extras : [?d.partAt(slot)]) {
    for (final o in part.options) {
      final key = '${slot.name}.${o.id}';
      final v = d.option(slot, o);
      if (o.isChoice) {
        final labels = o.labels;
        rows.add(
          ChoiceRow(
            o.label,
            [
              for (var i = 0; i < labels.length; i++)
                () {
                  final next = d.withOption(slot, o, i.toDouble());
                  return Choice(
                    labels[i],
                    selected: v.round() == i,
                    swatch: o.material ? weaponMaterialColor(colours, i) : null,
                    pick: () => ctx.set(next),
                    preview: () => ctx.controller.startPreview(next),
                    picture: o.material
                        ? null
                        : () => WeaponThumb(
                            thumbs: ctx.thumbs,
                            design: next,
                            look: ctx.look,
                          ),
                  );
                }(),
            ],
            id: key,
            endPreview: ctx.controller.endPreview,
          ),
        );
      } else {
        rows.add(
          NumberRow(
            o.label,
            value: v,
            min: o.min,
            max: o.max,
            steps: o.steps,
            rest: o.value,
            format: o.format,
            onChanged: (x) => ctx.set(ctx.d.withOption(slot, o, x)),
            id: key,
          ),
        );
      }
    }
  }
  final changed = d.options.keys.any((k) => k.startsWith('${slot.name}.'));
  if (changed) {
    rows.add(
      ActionRow(
        'Back to how it was made',
        icon: Icons.restart_alt,
        id: 'reset:${slot.name}',
        run: (_) => ctx.set(
          d.copyWith(
            options: {
              for (final e in d.options.entries)
                if (!e.key.startsWith('${slot.name}.')) e.key: e.value,
            },
          ),
        ),
      ),
    );
  }
  return rows;
}

const _help = <WeaponSlot, String>{
  WeaponSlot.blade:
      'Any blade fits any guard, grip and pommel. Its length, width and '
      'curve are below.',
  WeaponSlot.guard: 'The guard sits where the blade meets the grip.',
  WeaponSlot.grip: 'Longer grips take two hands.',
  WeaponSlot.pommel: 'The pommel caps the end of the grip.',
  WeaponSlot.shape: 'Tall shapes hang point down on the arm.',
  WeaponSlot.face: 'What is painted on the face, in the colourway.',
  WeaponSlot.rim: 'The rim round the edge, and its studs.',
  WeaponSlot.boss: 'The boss in the middle of the face.',
};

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
