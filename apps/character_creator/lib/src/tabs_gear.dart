/// The Gear category: the weapons the character carries in the preview
/// (a sword in the right hand, a shield on the left arm), from the
/// built-ins, the Weapon Creator's saves or the Asset Locker. Saved with
/// the character; moves play with them on.
library;

import 'package:character_kit/facet.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'render.dart';
import 'rows.dart';
import 'tabs.dart';
import 'weapons/weapon_render.dart';

/// The categories this file adds to the top bar.
final List<Category> gearCategories = [
  Category('gear', 'Gear', Icons.shield_outlined, [
    SubTab('Weapons', Framing.full, _weapons),
  ], Shuffle.all),
];

/// Every built-in weapon carried at [carry], in each colourway.
List<WeaponDesign> builtInWeapons(WeaponCarry carry) => [
  for (final t in weaponTypes)
    if (t.carry == carry)
      for (final c in t.colourways) WeaponDesign(t.id, c.id),
];

ChoiceRow _carried(
  TabCtx ctx,
  String label,
  WeaponCarry carry, {
  required String id,
}) {
  final d = ctx.d;
  final on = d.weaponAt(carry);
  final mine = [
    for (final w in ctx.weapons?.items ?? const <WeaponDesign>[])
      if (w.carry == carry) w,
  ];
  final options = <(String, WeaponDesign?)>[
    ('Nothing', null),
    for (final w in mine) (w.name, w),
    for (final w in builtInWeapons(carry)) (w.label, w),
  ];
  final thumbs = ctx.weaponThumbs;
  return ChoiceRow(
    label,
    [
      for (final (name, w) in options)
        Choice(
          name,
          selected: on == w,
          pick: () => ctx.set(d.withWeapon(carry, w)),
          preview: () =>
              ctx.controller.startPreview(ctx.d.withWeapon(carry, w)),
          picture: thumbs == null
              ? null
              : () => w == null
                    ? Center(
                        child: Icon(
                          Icons.block,
                          size: 26,
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      )
                    : WeaponThumb(thumbs: thumbs, design: w, look: ctx.look),
        ),
    ],
    id: id,
    none: on?.label ?? 'Nothing',
    endPreview: ctx.controller.endPreview,
  );
}

List<PageRow> _weapons(TabCtx ctx) => [
  _carried(ctx, 'Right hand', WeaponCarry.rightHand, id: 'rightHand'),
  _carried(ctx, 'Left arm', WeaponCarry.leftForearm, id: 'leftArm'),
  if (ctx.onLockerWeapon != null)
    ActionRow(
      'From the Asset Locker…',
      icon: Icons.folder_open_outlined,
      id: 'lockerWeapon',
      run: (_) => ctx.onLockerWeapon!(),
    ),
  NoteRow(
    'Make your own in the Weapon Creator (Start menu); its saves show '
    'here. Moves play with the weapons on.',
  ),
];
