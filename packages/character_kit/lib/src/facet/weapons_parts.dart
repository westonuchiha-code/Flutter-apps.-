part of 'weapons.dart';

// The parts weapons are made of, their options, and what each design of
// the registry is made of.

/// Where a part goes: a sword's blade, guard, grip and pommel; a
/// shield's shape, face, rim, boss and extras (any number of those).
enum WeaponSlot {
  blade('Blade', WeaponKind.sword),
  guard('Guard', WeaponKind.sword),
  grip('Grip', WeaponKind.sword),
  pommel('Pommel', WeaponKind.sword),
  shape('Shape', WeaponKind.shield),
  face('Face', WeaponKind.shield),
  rim('Rim', WeaponKind.shield),
  boss('Boss', WeaponKind.shield),
  extras('Extras', WeaponKind.shield);

  const WeaponSlot(this.label, this.kind);
  final String label;
  final WeaponKind kind;
}

/// The slots of a [kind] of weapon, in order.
List<WeaponSlot> weaponSlotsOf(WeaponKind kind) => [
  for (final s in WeaponSlot.values)
    if (s.kind == kind) s,
];

/// What a part can be made of: as it was made (its colourway's colour
/// for that part), another colour of the colourway, or a material of its
/// own.
class WeaponMaterial {
  const WeaponMaterial(this.id, this.label, this.slot);
  final String id, label;

  /// The page slot it is drawn in (null: the part's own).
  final int? slot;
}

const weaponMaterials = <WeaponMaterial>[
  WeaponMaterial('own', 'As made', null),
  WeaponMaterial('main', 'Main colour', _main),
  WeaponMaterial('second', 'Second colour', _second),
  WeaponMaterial('metal', 'Metal colour', _metal),
  WeaponMaterial('wrap', 'Wrap colour', _wrap),
  WeaponMaterial('gem', 'Jewel colour', _gem),
  WeaponMaterial('steel', 'Steel', 8),
  WeaponMaterial('gold', 'Gold', 9),
  WeaponMaterial('bronze', 'Bronze', 10),
  WeaponMaterial('bone', 'Bone', 11),
  WeaponMaterial('obsidian', 'Obsidian', 12),
  WeaponMaterial('wood', 'Wood', 13),
  WeaponMaterial('glass', 'Glass', 14),
  WeaponMaterial('jade', 'Jade', 15),
];

/// The colour of material [index] in colourway [c] (null: as made, or an
/// extra choice past the materials).
int? weaponMaterialColor(WeaponColors c, int index) {
  if (index <= 0 || index >= weaponMaterials.length) return null;
  return _slotColor(c, weaponMaterials[index].slot!);
}

/// How an option's value is shown.
enum WeaponUnit { scale, cm, count, choice }

/// One option of a part: a number between [min] and [max] (a [scale]
/// shown as a percentage, centimetres or a count), or one of [choices]
/// (its index). A material option chooses from [weaponMaterials] and then
/// [extra].
class WeaponOption {
  const WeaponOption(
    this.id,
    this.label, {
    required this.min,
    required this.max,
    required this.value,
    this.unit = WeaponUnit.scale,
    this.steps = 20,
  }) : choices = const [],
       material = false,
       extra = const [];

  const WeaponOption.choice(this.id, this.label, this.choices, {this.value = 0})
    : min = 0,
      max = 0,
      unit = WeaponUnit.choice,
      steps = 0,
      material = false,
      extra = const [];

  const WeaponOption.material(
    this.id,
    this.label, {
    this.value = 0,
    this.extra = const [],
  }) : min = 0,
       max = 0,
       unit = WeaponUnit.choice,
       steps = 0,
       choices = const [],
       material = true;

  final String id, label;
  final double min, max, value;
  final WeaponUnit unit;

  /// Steps from one end to the other (a number).
  final int steps;
  final List<String> choices;
  final bool material;

  /// A material option's choices past the materials.
  final List<String> extra;

  bool get isChoice => unit == WeaponUnit.choice;

  /// The choices' names (a choice or material option). A material
  /// option's are [weaponMaterials], its [extra] choices, then the
  /// see-through ones ([clearTints]), so saved choices keep their place.
  List<String> get labels => material
      ? [
          for (final m in weaponMaterials) m.label,
          ...extra,
          for (final t in clearTints) t.label,
        ]
      : choices;

  /// The page slot choice [index] of a material option is drawn in (null:
  /// as made, or one of its [extra] choices).
  int? slotOf(int index) {
    if (!material) return null;
    if (index > 0 && index < weaponMaterials.length) {
      return weaponMaterials[index].slot;
    }
    final k = index - weaponMaterials.length - extra.length;
    return k >= 0 && k < clearTints.length ? _clearBase + k : null;
  }

  /// The choice of a material option that is see-through [tint].
  int clearIndex(ClearTint tint) =>
      weaponMaterials.length + extra.length + clearTints.indexOf(tint);

  /// The colour to show for choice [index] of a material option in
  /// colourway [c] (null: as made, or an extra choice).
  int? swatch(WeaponColors c, int index) {
    final slot = slotOf(index);
    return slot == null ? null : _slotColor(c, slot);
  }

  /// [v] within range (a choice: a whole index).
  double clamp(double v) {
    if (!v.isFinite) return value;
    if (isChoice) return v.round().clamp(0, labels.length - 1).toDouble();
    if (unit == WeaponUnit.count) return v.round().clamp(min, max).toDouble();
    return v.clamp(min, max).toDouble();
  }

  /// [v] in words: "110%", "8.5 cm", "5", "Glass".
  String format(double v) {
    final c = clamp(v);
    return switch (unit) {
      WeaponUnit.scale => '${(c * 100).round()}%',
      WeaponUnit.cm => '${(c * 100).toStringAsFixed(1)} cm',
      WeaponUnit.count => '${c.round()}',
      WeaponUnit.choice => labels[c.round()],
    };
  }
}

/// One part: its id (saved in files: never change one), name, slot and
/// options.
class WeaponPart {
  const WeaponPart(
    this.id,
    this.label,
    this.slot,
    this._make, {
    this.options = const [],
  });
  final String id, label;
  final WeaponSlot slot;
  final List<WeaponOption> options;
  final Object _make;

  WeaponOption? option(String id) {
    for (final o in options) {
      if (o.id == id) return o;
    }
    return null;
  }
}

final Map<WeaponSlot, List<WeaponPart>> _partLists = {
  WeaponSlot.blade: _blades,
  WeaponSlot.guard: _guards,
  WeaponSlot.grip: _grips,
  WeaponSlot.pommel: _pommels,
  WeaponSlot.shape: _shapes,
  WeaponSlot.face: _faces,
  WeaponSlot.rim: _rims,
  WeaponSlot.boss: _bosses,
  WeaponSlot.extras: _extras,
};

/// Every part for [slot], in order.
List<WeaponPart> weaponPartsOf(WeaponSlot slot) => _partLists[slot]!;

/// The part [id] for [slot] (null: none such).
WeaponPart? weaponPart(WeaponSlot slot, String? id) {
  if (id == null) return null;
  for (final p in weaponPartsOf(slot)) {
    if (p.id == id) return p;
  }
  return null;
}

// ---- what each design is made of

class _Preset {
  const _Preset(this.parts, [this.options = const {}]);
  final Map<String, String> parts;
  final Map<String, double> options;
}

_Preset? _preset(String type) => _presets[type];

/// The designs as they were made (before parts): each looks as it did.
const _presets = <String, _Preset>{
  'shortSword': _Preset(
    {'blade': 'leaf', 'guard': 'wings', 'grip': 'plain', 'pommel': 'stone'},
    {'grip.length': 0.07},
  ),
  'longSword': _Preset(
    {'blade': 'long', 'guard': 'wings', 'grip': 'plain', 'pommel': 'stone'},
    {'guard.width': 1.6, 'grip.length': 0.18},
  ),
  'twinFang': _Preset({
    'blade': 'twinFang',
    'guard': 'cross',
    'grip': 'banded',
    'pommel': 'hook',
  }),
  'knuckleCleaver': _Preset(
    {
      'blade': 'cleaver',
      'guard': 'knuckleBow',
      'grip': 'plain',
      'pommel': 'ball',
    },
    {'grip.thick': 0.018},
  ),
  'katana': _Preset(
    {'blade': 'katana', 'guard': 'tsuba', 'grip': 'wrapped', 'pommel': 'cap'},
    {'grip.length': 0.2, 'grip.thick': 0.017, 'grip.bands': 6},
  ),
  'kopis': _Preset(
    {'blade': 'kopis', 'guard': 'stub', 'grip': 'plain', 'pommel': 'hook'},
    {'grip.length': 0.075, 'grip.thick': 0.017, 'pommel.drop': 0.05},
  ),
  'kampilan': _Preset(
    {'blade': 'kampilan', 'guard': 'flared', 'grip': 'banded', 'pommel': 'jaw'},
    {'grip.length': 0.08},
  ),
  'basketBlade': _Preset(
    {
      'blade': 'backsword',
      'guard': 'basket',
      'grip': 'wrapped',
      'pommel': 'spike',
    },
    {'grip.thick': 0.018, 'grip.bands': 2},
  ),
  'hookBlade': _Preset(
    {'blade': 'hook', 'guard': 'collar', 'grip': 'banded', 'pommel': 'beads'},
    {'grip.length': 0.07, 'grip.thick': 0.017, 'grip.bands': 1},
  ),
  'crescentSabre': _Preset(
    {
      'blade': 'crescent',
      'guard': 'flaredGem',
      'grip': 'plain',
      'pommel': 'hook',
    },
    {'grip.length': 0.08, 'grip.thick': 0.017, 'pommel.drop': 0.045},
  ),
  'glassPaddle': _Preset(
    {
      'blade': 'paddle',
      'guard': 'paddleCollar',
      'grip': 'dark',
      'pommel': 'disc',
    },
    {'grip.length': 0.075, 'grip.thick': 0.019},
  ),
  'sevenBranch': _Preset(
    {
      'blade': 'sevenBranch',
      'guard': 'ringCollar',
      'grip': 'dark',
      'pommel': 'ring',
    },
    {'grip.thick': 0.016},
  ),
  'roundShield': _Preset(
    {'shape': 'round', 'face': 'pinwheel', 'rim': 'metal', 'boss': 'stepped'},
    {'rim.width': 0.851163},
  ),
  'kiteShield': _Preset(
    {'shape': 'kite', 'face': 'quarters', 'rim': 'metal', 'boss': 'jewel'},
    {'rim.width': 0.84},
  ),
  'mosaicRound': _Preset(
    {'shape': 'disc', 'face': 'mosaic', 'rim': 'wood', 'boss': 'none'},
    {'shape.curve': 0.6667, 'shape.thick': 0.024},
  ),
  'bossedRound': _Preset(
    {
      'shape': 'disc',
      'face': 'rings',
      'rim': 'studded',
      'boss': 'dome',
      'extras': 'bars',
    },
    {'shape.size': 1.0227},
  ),
  'gunShield': _Preset(
    {
      'shape': 'disc',
      'face': 'flutes',
      'rim': 'studded',
      'boss': 'plate',
      'extras': 'barrel',
    },
    {
      'shape.size': 0.9773,
      'shape.curve': 2.5,
      'shape.thick': 0.018,
      'rim.studs': 12,
    },
  ),
  'crossHeater': _Preset({
    'shape': 'heater',
    'face': 'cross',
    'rim': 'metal',
    'boss': 'none',
  }),
  'spokeBuckler': _Preset(
    {
      'shape': 'disc',
      'face': 'sunburst',
      'rim': 'metal',
      'boss': 'dome',
      'extras': 'spokes',
    },
    {
      'shape.size': 0.6818,
      'shape.curve': 2.2222,
      'shape.thick': 0.016,
      'boss.size': 0.8333,
      'boss.height': 0.8333,
      'boss.tip': 3,
    },
  ),
  'towerShield': _Preset(
    {'shape': 'tower', 'face': 'framed', 'rim': 'studded', 'boss': 'dome'},
    {'rim.studs': 18, 'boss.size': 0.9167, 'boss.height': 0.75},
  ),
  'chevronDome': _Preset({
    'shape': 'deepDome',
    'face': 'chevron',
    'rim': 'broad',
    'boss': 'none',
  }),
  'hideOval': _Preset({
    'shape': 'hideOval',
    'face': 'hide',
    'rim': 'hide',
    'boss': 'none',
    'extras': 'stick',
  }),
  'coilDome': _Preset({
    'shape': 'cone',
    'face': 'coil',
    'rim': 'cane',
    'boss': 'cap',
  }),
  'wingTarge': _Preset(
    {'shape': 'wing', 'face': 'comet', 'rim': 'metal', 'boss': 'none'},
    {'rim.width': 0.92},
  ),
  'tourneyShield': _Preset(
    {'shape': 'tourney', 'face': 'lozenge', 'rim': 'metal', 'boss': 'none'},
    {'rim.width': 0.92},
  ),
  'pavise': _Preset(
    {'shape': 'pavise', 'face': 'badge', 'rim': 'studded', 'boss': 'none'},
    {'rim.width': 0.93, 'rim.studs': 12},
  ),
  'beastFace': _Preset(
    {
      'shape': 'arch',
      'face': 'beast',
      'rim': 'metal',
      'boss': 'none',
      'extras': 'eyes',
    },
    {'rim.width': 0.93},
  ),
};

// ---- reading a part's options while it is built

class _Opts {
  _Opts(this.d, this.slot, this.part);
  final WeaponDesign d;
  final WeaponSlot slot;
  final WeaponPart part;

  double operator [](String id) {
    final o = part.option(id);
    return o == null ? 0 : d.option(slot, o);
  }

  int i(String id) => this[id].round();

  /// The page slot of material option [id] (null: as made, or an extra
  /// choice: [i] tells which).
  int? material([String id = 'material']) => part.option(id)?.slotOf(i(id));
}

/// [own] drawn as [to] (none: as it is).
Map<int, int> _as(int own, int? to) => to == null ? const {} : {own: to};

WeaponColors _recolor(
  WeaponColors c, {
  int? main,
  int? second,
  bool swap = false,
}) {
  final m = main ?? c.main;
  final s = second ?? c.second;
  return WeaponColors(
    c.id,
    c.label,
    main: swap ? s : m,
    second: swap ? m : s,
    metal: c.metal,
    wrap: c.wrap,
    gem: c.gem,
  );
}

// ---- building a weapon from its parts

/// A sword: the grip and pommel, the guard at the grip's front, the
/// blade from the guard's top. Gives the blade's painter, whether it
/// settles (never) and the colours it is painted in.
(_Paint?, bool, WeaponColors) _buildSword(
  _Builder b,
  WeaponDesign d,
  WeaponColors colors,
) {
  final grip = d.partAt(WeaponSlot.grip)!;
  final pommel = d.partAt(WeaponSlot.pommel)!;
  final guard = d.partAt(WeaponSlot.guard)!;
  final blade = d.partAt(WeaponSlot.blade)!;

  final go = _Opts(d, WeaponSlot.grip, grip);
  final gd = grip._make as _GripDef;
  final back = go['length'];
  b.with_(
    () => _grip(
      b,
      back,
      r: go['thick'],
      bands: gd.bandSlot == null ? 0 : go.i('bands'),
      bandSlot: gd.bandSlot ?? _metal,
    ),
    remap: _as(_wrap, go.material()),
  );

  final po = _Opts(d, WeaponSlot.pommel, pommel);
  final pd = pommel._make as _PommelDef;
  final ps = po['size'];
  b.with_(
    () => pd.build(b, back, po),
    remap: _as(pd.slot, po.material()),
    warp: (p) => Vector3(p.x * ps, p.y * ps, -back + (p.z + back) * ps),
  );

  final bo = _Opts(d, WeaponSlot.blade, blade);
  final bd = blade._make as _BladeDef;
  final len = bo['length'], wide = bo['width'], curve = bo['curve'];

  // A guard grows with a widened blade, so the blade never overhangs it.
  final uo = _Opts(d, WeaponSlot.guard, guard);
  final ud = guard._make as _GuardDef;
  final gw = math.max(1.0, wide);
  b.with_(
    () => ud.build(b, back, uo),
    remap: _as(ud.slot, uo.material()),
    warp: gw == 1 ? null : (p) => Vector3(p.x, p.y * gw, p.z),
  );

  final z0 = _guardZ + ud.bladeAt;
  final mat = bo.material();
  _Paint? paint;
  b.with_(
    () => paint = bd.build(b, z0, bo),
    remap: _as(_main, mat),
    warp: (p) {
      final zl = p.z - z0;
      final m = bd.mid(zl);
      final z = zl * len;
      final t = math.max(0.0, z / (bd.length * len));
      final y = m + (p.y - m) * wide + curve * 0.16 * bd.length * len * t * t;
      return Vector3(p.x, y, z0 + z);
    },
  );
  final pc = mat == null
      ? colors
      : _recolor(colors, main: _slotColor(colors, mat));
  return (paint, false, pc);
}

/// What a shield's shape is told about the other parts.
class _ShieldCtx {
  _ShieldCtx({
    required this.face,
    required this.paint,
    required this.swap,
    required this.rimSlot,
    required this.studSlot,
    required this.rim,
    required this.studs,
    required this.boss,
    required this.bossOpts,
  });

  /// The face's id (the first two shapes draw theirs in facets).
  final String face;
  final _Paint? paint;
  final bool swap;
  final int rimSlot, studSlot;

  /// How far in the rim reaches (1: none), and its studs.
  final double rim;
  final int studs;

  /// The boss's id and options (the first round shield's is its own).
  final String boss;
  final _Opts bossOpts;
}

/// Where things go on a shield's face.
class _ShieldOn {
  _ShieldOn(
    this.on, {
    required this.hw,
    required this.top,
    required this.bot,
    required this.cy,
    this.bossBuilt = false,
  });

  /// A point of the face (across, up).
  final Vector3 Function(double across, double up) on;

  /// Half its width, its top and bottom, and its middle's height.
  final double hw, top, bot, cy;

  /// Whether the shape built the boss itself.
  final bool bossBuilt;

  Vector3 get centre => on(0, cy);
}

(_Paint?, bool, WeaponColors) _buildShield(
  _Builder b,
  WeaponDesign d,
  WeaponColors colors,
) {
  final shape = d.partAt(WeaponSlot.shape)!;
  final face = d.partAt(WeaponSlot.face)!;
  final rim = d.partAt(WeaponSlot.rim)!;
  final boss = d.partAt(WeaponSlot.boss)!;

  final fo = _Opts(d, WeaponSlot.face, face);
  final fd = face._make as _FaceDef;
  final swap = fo.i('swap') == 1;
  final ro = _Opts(d, WeaponSlot.rim, rim);
  final rd = rim._make as _RimDef;
  final bo = _Opts(d, WeaponSlot.boss, boss);
  final bd = boss._make as _BossDef;
  final sd = shape._make as _ShapeDef;
  final ctx = _ShieldCtx(
    face: face.id,
    paint: fd.paint,
    swap: swap,
    rimSlot: ro.material() ?? rd.slot,
    studSlot: rd.slot == _metal ? _gem : _metal,
    rim: ro['width'],
    studs: ro.i('studs'),
    boss: boss.id,
    bossOpts: bo,
  );
  final so = _Opts(d, WeaponSlot.shape, shape);
  // (A body of one material: its colours and painted face in that.)
  final body = so.material();
  late final _ShieldOn on;
  b.plain = body;
  try {
    b.with_(
      () => on = sd.build(b, ctx, so),
      remap: body == null ? null : {_main: body, _second: body, _dark: body},
    );
  } finally {
    b.plain = null;
  }
  var bossTop = 0.0;
  if (!on.bossBuilt) {
    // The boss grows and shrinks with the shield (against its size as
    // made, so a first design keeps its own boss).
    final made = _Opts(
      WeaponDesign(d.type, '', '', d.parts),
      WeaponSlot.shape,
      shape,
    );
    final k = made['size'] == 0 ? 1.0 : so['size'] / made['size'];
    final c = on.centre;
    b.with_(
      () => bossTop = bd.build(b, c, bo) * k,
      remap: _as(bd.slot, bo.material()),
      warp: k == 1 ? null : (p) => c + (p - c) * k,
    );
  }
  for (final e in d.extras) {
    final ed = e._make as _ExtraDef;
    final eo = _Opts(d, WeaponSlot.extras, e);
    b.with_(
      () => ed.build(b, on, eo, bossTop),
      remap: _as(ed.slot, eo.material(ed.material)),
    );
  }
  _strap(b, 0);
  return (fd.paint, sd.settles, _recolor(colors, swap: swap));
}
