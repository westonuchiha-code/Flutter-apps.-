import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' show imageFromArgb;
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'controller.dart';
import 'library.dart';
import 'render.dart';
import 'theme.dart';
import 'widgets.dart';

/// What a tab's page needs: the character, how to change it, the look
/// its pictures are drawn in.
class TabCtx {
  TabCtx(this.controller, this.look, {this.onBackView, this.library});
  final CreatorController controller;
  final FacetLook look;

  /// The characters saved on this device.
  final CharacterLibrary? library;

  /// Asks the preview to look at the back (back prints).
  final ValueChanged<bool>? onBackView;

  CharacterDesign get d => controller.design;
  void set(CharacterDesign next, {String? group}) =>
      controller.set(next, group: group);
}

/// One page of a category: what it is called, where the camera goes for
/// it, and what is on it.
class SubTab {
  const SubTab(
    this.label,
    this.framing,
    this.build, {
    this.orbit = false,
    this.shuffle,
  });
  final String label;
  final Framing framing;
  final bool orbit;
  final Widget Function(TabCtx ctx) build;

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
    SubTab('Eyes', Framing.eyes, _eyes),
    SubTab('Brows', Framing.eyes, _brows),
    SubTab('Nose', Framing.face, _nose),
    SubTab('Mouth', Framing.face, _mouth),
    SubTab('Cheeks', Framing.face, _cheeks),
    SubTab('Head', Framing.face, _head),
    SubTab('Mood', Framing.face, _mood),
  ], Shuffle.face),
  Category('hair', 'Hair', Icons.content_cut, [
    SubTab('Style', Framing.head, _hairStyle, orbit: true),
    SubTab('Colour', Framing.head, _hairColour, orbit: true),
  ], Shuffle.hair),
  Category('clothes', 'Clothes', Icons.checkroom, [
    SubTab('Top', Framing.torso, _top),
    SubTab('Prints', Framing.torso, _prints),
    SubTab('Jacket', Framing.torso, _jacket),
    SubTab('Bottoms', Framing.legs, _bottoms),
    SubTab('Shoes', Framing.feet, _shoes),
    SubTab('Socks', Framing.feet, _socks),
  ], Shuffle.clothes),
  Category('outfits', 'Outfits', Icons.style_outlined, [
    SubTab('Looks', Framing.full, _outfits),
    SubTab('Parody', Framing.full, _parody),
    SubTab('Owner Art', Framing.full, _ownerArt),
  ], Shuffle.clothes),
];

// ------------------------------------------------------------ helpers

/// An option of a grid: what choosing it makes, and whether it is on.
class Opt {
  const Opt(this.label, this.result, this.selected, {this.art, this.tip});
  final String label;
  final CharacterDesign result;
  final bool selected;

  /// A picture of its own (a print), in place of the character.
  final Widget? art;
  final String? tip;
}

/// Options as a grid of pictures of the character wearing each one.
class OptionGrid extends StatelessWidget {
  const OptionGrid({
    super.key,
    required this.ctx,
    required this.options,
    required this.framing,
    this.tile = 96,
    this.group,
  });
  final TabCtx ctx;
  final List<Opt> options;
  final Framing framing;
  final double tile;
  final String? group;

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
              onTap: () => ctx.set(o.result, group: group),
              onPreview: (on) => on
                  ? ctx.controller.startPreview(o.result)
                  : ctx.controller.endPreview(o.result),
              child:
                  o.art ??
                  CharThumb(design: o.result, framing: framing, look: ctx.look),
            ),
        ],
      );
    },
  );
}

/// "‹ Label: value ›" for quick stepping through a list of options.
Widget _stepper(TabCtx ctx, String label, List<Opt> options) {
  final i = options.indexWhere((o) => o.selected);
  void go(int dir) {
    if (options.isEmpty) return;
    final n = (i < 0 ? 0 : i + dir) % options.length;
    ctx.set(options[n < 0 ? n + options.length : n].result);
  }

  return StepperRow(
    label: label,
    value: i < 0 ? '—' : options[i].label,
    position: i < 0 ? null : '${i + 1}/${options.length}',
    onStep: go,
  );
}

/// Swatches for one colour channel of the design.
Widget _channel(
  TabCtx ctx,
  String ch, {
  List<int> palette = clothSwatches,
  Map<int, String> names = const {},
  bool allowNone = false,
  String noneLabel = 'Auto',
}) => Row(
  children: [
    SizedBox(
      width: 70,
      child: Text(
        channelLabel(ch),
        style: Cc.label(12, color: Cc.dim),
        overflow: TextOverflow.ellipsis,
      ),
    ),
    Expanded(
      child: SwatchRow(
        value: ctx.d.colors[ch],
        palette: palette,
        names: names,
        allowNone: allowNone,
        noneLabel: noneLabel,
        onPick: (c) => ctx.set(
          c == null ? withoutColors(ctx.d, [ch]) : withColors(ctx.d, {ch: c}),
        ),
      ),
    ),
  ],
);

/// The colour rows of [part], and its ready-made colourways.
List<Widget> _partColours(TabCtx ctx, FacetPart? part) {
  if (part == null) return const [];
  return [
    if (part.colorways.isNotEmpty) ...[
      const SubLabel('Colourways'),
      ColorwayChips(
        colorways: part.colorways,
        isOn: (c) =>
            c.colors.entries.every((e) => ctx.d.colors[e.key] == e.value),
        onPick: (c) => ctx.set(withColorway(ctx.d, c)),
      ),
    ],
    for (final ch in part.channels)
      if (ch != ColorChannel.skin) _channel(ctx, ch),
  ];
}

/// Whether [p] has the photo finishes (the wardrobe's clothes do).
bool _hasFinish(FacetPart? p) =>
    p != null &&
    (wardrobeParts.contains(p) || p.defaultFinish != FabricFinish.painted);

Widget _finish(TabCtx ctx, String slot) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    const SubLabel('Finish'),
    ChoiceChips<FabricFinish>(
      options: const [
        (FabricFinish.painted, 'Painted'),
        (FabricFinish.photo, 'Photo'),
        (FabricFinish.redraw, 'Redraw'),
      ],
      selected: ctx.d.finishIn(slot),
      onSelect: (f) =>
          ctx.set(ctx.d.copyWith(finishes: {...ctx.d.finishes, slot: f})),
    ),
  ],
);

Widget _page(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

FaceDesign _face(FaceDesign f, Map<String, Object?> changes) {
  final j = f.toJson();
  changes.forEach((k, v) => v == null ? j.remove(k) : j[k] = v);
  return FaceDesign.fromJson(j);
}

CharacterDesign _withFace(CharacterDesign d, Map<String, Object?> changes) =>
    d.copyWith(face: _face(d.face, changes));

Widget _faceSlider(
  TabCtx ctx,
  String label,
  String key,
  double value,
  double lo,
  double hi,
) => SliderRow(
  label: label,
  value: value,
  min: lo,
  max: hi,
  onChanged: (v) => ctx.set(_withFace(ctx.d, {key: v}), group: 'face.$key'),
);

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

Widget _origins(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final (name, base) in [
      ('Juno', junoDesign),
      ('Kei', keiDesign),
      ('Bo', boDesign),
    ])
      Opt(
        name,
        base.copyWith(name: name),
        d.toJson().toString() == base.copyWith(name: name).toJson().toString(),
      ),
    for (var seed = 1; seed <= 9; seed++)
      Opt(
        'Random $seed',
        CharacterDesign.random(seed * 7 + 3).copyWith(name: 'Rookie $seed'),
        false,
      ),
  ];
  final mine = ctx.library?.items ?? const <CharacterDesign>[];
  return _page([
    if (mine.isNotEmpty) ...[
      const SectionTitle('My characters'),
      OptionGrid(
        ctx: ctx,
        framing: Framing.full,
        tile: 104,
        options: [
          for (final c in mine)
            Opt(c.name, c, d.toJson().toString() == c.toJson().toString()),
        ],
      ),
    ],
    const SectionTitle('Origin characters'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.full, tile: 104),
  ]);
}

// ------------------------------------------------------------ body

Widget _bodyType(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final b in FacetParts.inSlot(PartSlot.body))
      Opt(b.label, repair(d.copyWith(body: b.id)), d.body == b.id),
  ];
  return _page([
    _stepper(ctx, 'Body', opts),
    const SectionTitle('Body type'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.full, tile: 120),
    const SectionTitle('Skin'),
    _skinRows(ctx),
  ]);
}

Widget _bodyShape(TabCtx ctx) {
  final p = ctx.d.proportions;
  Proportions with_(String k, double v) =>
      Proportions.fromJson({...p.toJson(), k: v});
  return _page([
    const SectionTitle('Proportions'),
    for (final (label, key, value) in [
      ('Height', 'height', p.height),
      ('Head', 'head', p.head),
      ('Legs', 'legs', p.legs),
      ('Shoulders', 'shoulders', p.shoulders),
      ('Build', 'build', p.build),
    ])
      SliderRow(
        label: label,
        value: value,
        min: Proportions.min,
        max: Proportions.max,
        format: (v) => '${(v * 100).round()}%',
        onChanged: (v) => ctx.set(
          ctx.d.copyWith(proportions: with_(key, v)),
          group: 'prop.$key',
        ),
      ),
    const SizedBox(height: 6),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () =>
            ctx.set(ctx.d.copyWith(proportions: const Proportions())),
        icon: const Icon(Icons.restart_alt, size: 18),
        label: const Text('As measured'),
      ),
    ),
  ]);
}

Widget _skinRows(TabCtx ctx) {
  final natural = [
    for (final t in skinTones)
      if (t.human) t,
  ];
  final odd = [
    for (final t in skinTones)
      if (!t.human) t,
  ];
  final cur = ctx.d.colors[ColorChannel.skin];
  final i = natural.indexWhere((t) => t.color == cur);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SliderRow(
        label: 'Tone',
        value: (i < 0 ? 0 : i).toDouble(),
        min: 0,
        max: natural.length - 1.0,
        format: (v) => natural[v.round()].label.split(' ').first,
        onChanged: (v) => ctx.set(
          withColors(ctx.d, {ColorChannel.skin: natural[v.round()].color}),
          group: 'skin',
        ),
      ),
      SwatchRow(
        value: cur,
        palette: [for (final t in natural) t.color],
        alsoKnown: [for (final t in odd) t.color],
        names: {for (final t in natural) t.color: t.label},
        onPick: (c) => ctx.set(withColors(ctx.d, {ColorChannel.skin: c!})),
      ),
      const SubLabel('Fantasy'),
      SwatchRow(
        value: cur,
        palette: [for (final t in odd) t.color],
        alsoKnown: [for (final t in natural) t.color],
        names: {for (final t in odd) t.color: t.label},
        onPick: (c) => ctx.set(withColors(ctx.d, {ColorChannel.skin: c!})),
      ),
    ],
  );
}

Widget _skin(TabCtx ctx) => _page([
  const SectionTitle('Skin tone'),
  _skinRows(ctx),
  const SectionTitle('Blush'),
  _channel(
    ctx,
    ColorChannel.blush,
    palette: const [
      0xFFFF8C9C,
      0xFFFF6E8A,
      0xFFE8705A,
      0xFFD8607A,
      0xFFFFA0B4,
      0xFFC86A8C,
    ],
    allowNone: true,
  ),
]);

// ------------------------------------------------------------ face

Widget _eyes(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = [
    for (final e in partsFor(ctx.d, PartSlot.eyes))
      Opt(e.label, _withFace(ctx.d, {'eyes': e.id}), f.eyes == e.id),
  ];
  return _page([
    _stepper(ctx, 'Eyes', opts),
    const SectionTitle('Eye shape'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.eyes),
    const SectionTitle('Iris colour'),
    SwatchRow(
      value: ctx.d.colors[ColorChannel.eye],
      palette: [for (final (_, c) in irisColors) c],
      names: {for (final (n, c) in irisColors) c: n},
      onPick: (c) => ctx.set(withColors(ctx.d, {ColorChannel.eye: c!})),
    ),
    const SectionTitle('Highlights'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.eyes,
      tile: 84,
      options: _featureOpts(
        ctx,
        highlightStyles,
        'highlight',
        f.highlight,
        defaultLabel: 'Shape\'s own',
      ),
    ),
    const SectionTitle('Under the eyes'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.eyes,
      tile: 84,
      options: [
        for (final s in underEyeStyles)
          Opt(s.label, _withFace(ctx.d, {'under': s.id}), f.under == s.id),
      ],
    ),
    const SectionTitle('Size and place'),
    _faceSlider(ctx, 'Width', 'eyeW', f.eyeW, 0.12, 0.26),
    _faceSlider(ctx, 'Height', 'eyeH', f.eyeH, 0.12, 0.28),
    _faceSlider(ctx, 'Gap', 'eyeGap', f.eyeGap, 0.15, 0.26),
    _faceSlider(ctx, 'Up/down', 'eyeY', f.eyeY, 0.3, 0.5),
    ToggleRow(
      label: 'Lashes',
      value: f.lashes,
      onChanged: (v) => ctx.set(_withFace(ctx.d, {'lashes': v})),
    ),
  ]);
}

Widget _brows(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    browStyles,
    'browStyle',
    f.browStyle,
    defaultLabel: 'Eyes\' own',
  );
  return _page([
    _stepper(ctx, 'Brows', opts),
    const SectionTitle('Brow style'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.eyes),
    const SectionTitle('Brow colour'),
    SwatchRow(
      value: f.browColor,
      allowNone: true,
      noneLabel: 'Hair colour',
      palette: [for (final c in hairColorways) c.colors[ColorChannel.hair]!],
      names: {
        for (final c in hairColorways) c.colors[ColorChannel.hair]!: c.name,
      },
      onPick: (c) => ctx.set(_withFace(ctx.d, {'browColor': c})),
    ),
    const SectionTitle('Shape'),
    _faceSlider(ctx, 'Thickness', 'browThick', f.browThick, 0.5, 2.0),
    _faceSlider(ctx, 'Tilt', 'browTilt', f.browTilt, -1, 1),
  ]);
}

Widget _nose(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    noseStyles,
    'noseStyle',
    f.noseStyle,
    defaultLabel: 'Eyes\' own',
  );
  return _page([
    _stepper(ctx, 'Nose', opts),
    const SectionTitle('Nose'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.face),
    const SectionTitle('Size'),
    _faceSlider(ctx, 'Size', 'nose', f.nose, 0.4, 1.6),
    _faceSlider(ctx, 'Width', 'noseW', f.noseW, 0.5, 2.0),
  ]);
}

Widget _mouth(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    mouthStyles,
    'mouthStyle',
    f.mouthStyle,
    defaultLabel: 'Plain',
  );
  return _page([
    _stepper(ctx, 'Mouth', opts),
    const SectionTitle('Mouth'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.face),
    const SectionTitle('Lips'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.face,
      options: _featureOpts(
        ctx,
        lipStyles,
        'lips',
        f.lips,
        defaultLabel: 'None',
      ),
    ),
    const SectionTitle('Lip colour'),
    SwatchRow(
      value: f.lipColor,
      allowNone: true,
      noneLabel: 'Rose (default)',
      palette: [for (final (_, c) in lipColors) c],
      names: {for (final (n, c) in lipColors) c: n},
      onPick: (c) => ctx.set(_withFace(ctx.d, {'lipColor': c})),
    ),
    const SectionTitle('Place'),
    _faceSlider(ctx, 'Up/down', 'mouthY', f.mouthY, 0.1, 0.24),
  ]);
}

Widget _cheeks(TabCtx ctx) {
  final f = ctx.d.face;
  return _page([
    const SectionTitle('Blush'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.face,
      options: _featureOpts(
        ctx,
        blushStyles,
        'blushStyle',
        f.blushStyle,
        defaultLabel: 'Soft ovals',
      ),
    ),
    _channel(
      ctx,
      ColorChannel.blush,
      palette: const [
        0xFFFF8C9C,
        0xFFFF6E8A,
        0xFFE8705A,
        0xFFD8607A,
        0xFFFFA0B4,
        0xFFC86A8C,
      ],
      allowNone: true,
    ),
    SectionTitle('Extras (up to $maxFaceMarks)'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.face,
      options: [
        for (final m in faceMarks)
          Opt(
            m.label,
            _withFace(ctx.d, {
              'marks': f.marks.contains(m.id)
                  ? [
                      for (final x in f.marks)
                        if (x != m.id) x,
                    ]
                  : [...f.marks, m.id].take(maxFaceMarks).toList(),
            }),
            f.marks.contains(m.id),
          ),
      ],
    ),
    const SubLabel('Paint colour'),
    SwatchRow(
      value: f.markColor,
      allowNone: true,
      noneLabel: 'Accent colour',
      palette: clothSwatches,
      onPick: (c) => ctx.set(_withFace(ctx.d, {'markColor': c})),
    ),
    ToggleRow(
      label: 'Freckles',
      value: f.freckles,
      onChanged: (v) => ctx.set(_withFace(ctx.d, {'freckles': v})),
    ),
  ]);
}

Widget _head(TabCtx ctx) {
  final f = ctx.d.face;
  return _page([
    const SectionTitle('Head shape'),
    _faceSlider(ctx, 'Width', 'width', f.width, 0.85, 1.15),
    _faceSlider(ctx, 'Jaw', 'jaw', f.jaw, 0.8, 1.3),
    _faceSlider(ctx, 'Chin', 'chin', f.chin, 0.6, 2.2),
    ToggleRow(
      label: 'Ears showing',
      value: f.ears,
      onChanged: (v) => ctx.set(_withFace(ctx.d, {'ears': v})),
    ),
    _faceSlider(ctx, 'Ear size', 'earSize', f.earSize, 0.6, 1.5),
  ]);
}

String _words(String name) => name
    .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
    .replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase());

Widget _mood(TabCtx ctx) {
  final c = ctx.controller;
  final m = c.mood;
  return _page([
    const SectionTitle('Mood preview'),
    Text(
      m == null ? 'Neutral' : _words(m.name),
      style: Cc.head(20, color: Cc.cyan),
    ),
    SliderRow(
      label: 'Mood',
      value: (m?.index ?? 0).toDouble(),
      min: 0,
      max: Mood.values.length - 1.0,
      format: (v) => '${v.round() + 1}/${Mood.values.length}',
      onChanged: (v) => c.showMood(Mood.values[v.round()], c.moodStrength),
    ),
    SliderRow(
      label: 'Strength',
      value: c.moodStrength,
      min: 0,
      max: 1,
      format: (v) => '${(v * 100).round()}%',
      onChanged: (v) => c.showMood(m ?? Mood.values.first, v),
    ),
    const SectionTitle('Expressions'),
    ChoiceChips<FacetFace?>(
      options: [
        for (final f in FacetFace.expressions) (f, _words(f.name)),
        for (final f in FacetFace.visemes)
          (f, 'Mouth ${f.name.replaceFirst('mouth', '')}'),
      ],
      selected: c.expression,
      onSelect: c.showExpression,
    ),
    const SizedBox(height: 10),
    Text(
      'Moods only show in the preview; they are not saved.',
      style: Cc.small(12, color: Cc.dim),
    ),
  ]);
}

// ------------------------------------------------------------ hair

Widget _hairStyle(TabCtx ctx) {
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
  return _page([
    _stepper(ctx, 'Hair', opts),
    const SectionTitle('Colour'),
    _hairSwatches(ctx),
    const SectionTitle('Style'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.head),
  ]);
}

Widget _hairSwatches(TabCtx ctx) => SwatchRow(
  value: ctx.d.colors[ColorChannel.hair],
  palette: [for (final c in hairColorways) c.colors[ColorChannel.hair]!],
  names: {for (final c in hairColorways) c.colors[ColorChannel.hair]!: c.name},
  onPick: (c) {
    final way = hairColorways.where((w) => w.colors[ColorChannel.hair] == c);
    ctx.set(
      way.isEmpty
          ? withColors(ctx.d, {ColorChannel.hair: c!})
          : withColorway(ctx.d, way.first),
    );
  },
);

Widget _hairColour(TabCtx ctx) {
  final d = ctx.d;
  final hair = d.colors[ColorChannel.hair] ?? 0xFF2A2226;
  final (h, s, v) = toHsv(hair);
  return _page([
    const SectionTitle('Colourways'),
    ColorwayChips(
      colorways: hairColorways,
      isOn: (c) => c.colors.entries.every((e) => d.colors[e.key] == e.value),
      onPick: (c) => ctx.set(withColorway(ctx.d, c)),
    ),
    const SectionTitle('Mix your own'),
    SliderRow(
      label: 'Hue',
      value: h,
      min: 0,
      max: 359.9,
      format: (x) => '${x.round()}°',
      onChanged: (x) => ctx.set(
        withColors(ctx.d, {ColorChannel.hair: fromHsv(x, s, v)}),
        group: 'hair.h',
      ),
    ),
    SliderRow(
      label: 'Colour',
      value: s,
      min: 0,
      max: 1,
      format: (x) => '${(x * 100).round()}%',
      onChanged: (x) => ctx.set(
        withColors(ctx.d, {ColorChannel.hair: fromHsv(h, x, v)}),
        group: 'hair.s',
      ),
    ),
    SliderRow(
      label: 'Light',
      value: v,
      min: 0.05,
      max: 1,
      format: (x) => '${(x * 100).round()}%',
      onChanged: (x) => ctx.set(
        withColors(ctx.d, {ColorChannel.hair: fromHsv(h, s, x)}),
        group: 'hair.v',
      ),
    ),
    _channel(
      ctx,
      ColorChannel.hairLight,
      palette: const [
        0xFFFFFFFF,
        0xFFF2FF8A,
        0xFFFF9CF0,
        0xFFD8FFF0,
        0xFF7CD8FF,
        0xFFFFD84A,
      ],
      allowNone: true,
    ),
    _channel(
      ctx,
      ColorChannel.hairRoots,
      palette: [
        for (final c in hairColorways.take(8)) c.colors[ColorChannel.hair]!,
      ],
      allowNone: true,
      noneLabel: 'No roots',
    ),
  ]);
}

// ------------------------------------------------------------ clothes

Widget _top(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final t in partsFor(d, PartSlot.top))
      Opt(t.label, repair(d.copyWith(top: t.id)), d.top == t.id),
  ];
  final part = FacetParts.top(d.top);
  return _page([
    _stepper(ctx, 'Top', opts),
    const SectionTitle('Colours'),
    ..._partColours(ctx, part),
    const SectionTitle('Top'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.torso),
    if (_hasFinish(part)) _finish(ctx, 'top'),
    if (takesTreatment(d)) ...[
      const SectionTitle('Treatment'),
      OptionGrid(
        ctx: ctx,
        framing: Framing.torso,
        options: [
          for (final (id, label) in [
            (null, 'None'),
            (Treatment.distressed, 'Distressed'),
            (Treatment.tieDye, 'Tie-dye'),
          ])
            Opt(label, withField(d, 'treatment', id), d.treatment == id),
        ],
      ),
    ],
  ]);
}

Widget _prints(TabCtx ctx) {
  final d = ctx.d;
  if (!takesPrints(d)) {
    return _page([
      const SectionTitle('Prints'),
      Text(
        '${FacetParts.top(d.top)?.label ?? 'This top'} takes no prints. '
        'Tees, sweats, jerseys and shirts do:',
        style: Cc.small(13, color: Cc.dim),
      ),
      const SizedBox(height: 8),
      OptionGrid(
        ctx: ctx,
        framing: Framing.torso,
        options: [
          for (final t in partsFor(d, PartSlot.top))
            if ((t as TopPart).prints != null)
              Opt(t.label, repair(d.withoutOuter.copyWith(top: t.id)), false),
        ],
      ),
    ]);
  }
  final ground = d.colors[ColorChannel.top] ?? 0xFFF1E6CF;
  return _page([
    const SectionTitle('Chest print'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      tile: 84,
      options: [
        Opt('None', withField(d, 'print', null), d.print == null),
        for (final id in frontPrintsFor(d))
          Opt(
            printLabel(id),
            withField(d, 'print', id),
            d.print == id,
            art: printArt(id) == null
                ? null
                : PrintPicture(id: id, ground: ground),
          ),
      ],
    ),
    SectionTitle(
      'Back print',
      trailing: ctx.onBackView == null
          ? null
          : TextButton.icon(
              onPressed: () => ctx.onBackView!(true),
              icon: const Icon(Icons.flip_camera_android, size: 16),
              label: const Text('View back'),
            ),
    ),
    OptionGrid(
      ctx: ctx,
      framing: Framing.back,
      tile: 84,
      options: [
        Opt('None', withField(d, 'backPrint', null), d.backPrint == null),
        for (final id in backPrintIds())
          Opt(
            printLabel(id),
            withField(d, 'backPrint', id),
            d.backPrint == id,
            art: printArt(id) == null
                ? null
                : PrintPicture(id: id, ground: ground),
          ),
      ],
    ),
    if (isJersey(d)) ...[
      const SectionTitle('Name and number'),
      _JerseyFields(ctx: ctx),
    ],
    const SectionTitle('All over'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      tile: 84,
      options: [
        Opt('None', withField(d, 'allOver', null), d.allOver == null),
        for (final id in allOverIds)
          Opt(
            printLabel(id),
            withField(d, 'allOver', id),
            d.allOver == id,
            art: PrintPicture(id: id, ground: ground, tiles: 2),
          ),
      ],
    ),
  ]);
}

class _JerseyFields extends StatefulWidget {
  const _JerseyFields({required this.ctx});
  final TabCtx ctx;

  @override
  State<_JerseyFields> createState() => _JerseyFieldsState();
}

class _JerseyFieldsState extends State<_JerseyFields> {
  late final _name = TextEditingController(text: widget.ctx.d.backName ?? '');
  late final _number = TextEditingController(text: widget.ctx.d.number ?? '');

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  void _apply() {
    final c = widget.ctx;
    var d = withField(
      c.d,
      'backName',
      _name.text.trim().isEmpty ? null : _name.text.trim(),
    );
    d = withField(
      d,
      'number',
      _number.text.trim().isEmpty ? null : _number.text.trim(),
    );
    if (d.backPrint == null) d = withField(d, 'backPrint', jerseyBack);
    c.set(d, group: 'jersey');
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 3,
        child: TextField(
          controller: _name,
          decoration: InputDecoration(labelText: 'Name (${widget.ctx.d.name})'),
          maxLength: 10,
          onSubmitted: (_) => _apply(),
          onEditingComplete: _apply,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: TextField(
          controller: _number,
          decoration: const InputDecoration(labelText: 'No.'),
          keyboardType: TextInputType.number,
          maxLength: 2,
          onSubmitted: (_) => _apply(),
          onEditingComplete: _apply,
        ),
      ),
    ],
  );
}

Widget _jacket(TabCtx ctx) {
  final d = ctx.d;
  final outer = FacetParts.top(d.outer);
  return _page([
    const SectionTitle('Jacket over the top'),
    OptionGrid(
      ctx: ctx,
      framing: Framing.torso,
      options: [
        Opt('None', d.withoutOuter, d.outer == null),
        for (final o in outerwearFor(d))
          Opt(o.label, withOuter(d, o.id), d.outer == o.id),
      ],
    ),
    if (outer != null) ...[
      const SubLabel('Worn'),
      ChoiceChips<bool>(
        options: const [(true, 'Open'), (false, 'Zipped up')],
        selected: d.outerOpen,
        onSelect: (v) => ctx.set(d.copyWith(outerOpen: v)),
      ),
      const SectionTitle('Jacket colours'),
      ..._partColours(ctx, outer),
      if (!outer.channels.contains(ColorChannel.outer))
        _channel(ctx, ColorChannel.outer),
      if (_hasFinish(outer)) _finish(ctx, 'outer'),
    ],
  ]);
}

Widget _bottoms(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final b in partsFor(d, PartSlot.bottom))
      Opt(b.label, repair(d.copyWith(bottom: b.id)), d.bottom == b.id),
  ];
  final part = FacetParts.bottom(d.bottom);
  return _page([
    _stepper(ctx, 'Bottoms', opts),
    const SectionTitle('Colours'),
    ..._partColours(ctx, part),
    if (part != null && !part.channels.contains(ColorChannel.bottom))
      _channel(ctx, ColorChannel.bottom),
    const SectionTitle('Bottoms'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.legs),
    if (_hasFinish(part)) _finish(ctx, 'bottom'),
  ]);
}

Widget _shoes(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final s in partsFor(d, PartSlot.shoes))
      Opt(s.label, repair(d.copyWith(shoes: s.id)), d.shoes == s.id),
  ];
  final part = FacetParts.shoes(d.shoes);
  return _page([
    _stepper(ctx, 'Shoes', opts),
    const SectionTitle('Colours'),
    ..._partColours(ctx, part),
    if (part != null && part.channels.isEmpty) ...[
      _channel(ctx, ColorChannel.shoe),
      _channel(ctx, ColorChannel.sole),
    ],
    const SectionTitle('Shoes'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.feet),
    if (_hasFinish(part)) _finish(ctx, 'shoes'),
  ]);
}

Widget _socks(TabCtx ctx) {
  final d = ctx.d;
  final opts = [
    for (final s in partsFor(d, PartSlot.socks))
      Opt(s.label, d.copyWith(socks: s.id), d.socks == s.id),
  ];
  return _page([
    const SectionTitle('Socks'),
    OptionGrid(ctx: ctx, options: opts, framing: Framing.feet),
    _channel(ctx, ColorChannel.sock, allowNone: true),
  ]);
}

// ------------------------------------------------------------ outfits

Widget _outfitGrid(TabCtx ctx, List<Outfit> list) {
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
  return OptionGrid(ctx: ctx, options: opts, framing: Framing.full, tile: 104);
}

Widget _outfits(TabCtx ctx) => _page([
  const SectionTitle('One-tap looks'),
  _outfitGrid(ctx, wardrobeOutfits),
]);

Widget _ownerArt(TabCtx ctx) =>
    _page([const SectionTitle('Owner Art'), _outfitGrid(ctx, ownerArtOutfits)]);

Widget _parody(TabCtx ctx) =>
    _page([const SectionTitle('Parody pack'), _outfitGrid(ctx, parodyOutfits)]);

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
