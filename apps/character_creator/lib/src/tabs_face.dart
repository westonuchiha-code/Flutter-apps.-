part of 'tabs.dart';

// The Face category: every part of the face picked (Type), placed
// (Position: up-down, spacing, rotate, size, with a reset) and coloured
// (Colour). Everything here is reachable with a controller alone (the
// d-pad moves between rows, left and right nudge a slider) and by touch
// alone (arrows and tiles of at least 48 dp).

/// The Face category's pages.
final faceSubTabs = <SubTab>[
  SubTab('Faces', Framing.face, _facesPage),
  SubTab('Eyes', Framing.eyes, _eyesPage),
  SubTab('Brows', Framing.eyes, _browsPage),
  SubTab('Nose', Framing.face, _nosePage),
  SubTab('Mouth', Framing.face, _mouthPage),
  SubTab('Beard', Framing.face, _beardPage),
  SubTab('Marks', Framing.face, _marksPage),
  SubTab('Shape', Framing.face, _shapePage),
];

/// The second row of a part's page.
enum FaceSection { type, position, colour }

/// The section each part's page was last on (kept while the app runs).
final _sectionOf = <String, FaceSection>{};

const _minTap = 48.0;

/// A part's page: Type / Position / Colour buttons, then that section.
class PartPage extends StatefulWidget {
  const PartPage({super.key, required this.id, required this.sections});
  final String id;
  final Map<FaceSection, List<Widget> Function()> sections;

  @override
  State<PartPage> createState() => _PartPageState();
}

class _PartPageState extends State<PartPage> {
  FaceSection get _on {
    final s = _sectionOf[widget.id];
    return s != null && widget.sections.containsKey(s)
        ? s
        : widget.sections.keys.first;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          for (final s in widget.sections.keys)
            Expanded(
              child: _BigButton(
                key: ValueKey('face-${widget.id}-${s.name}'),
                label: switch (s) {
                  FaceSection.type => 'Type',
                  FaceSection.position => 'Position',
                  FaceSection.colour => 'Colour',
                },
                // (No room for pictures on a small screen.)
                icon: compactUi(context)
                    ? null
                    : switch (s) {
                        FaceSection.type => Icons.grid_view,
                        FaceSection.position => Icons.open_with,
                        FaceSection.colour => Icons.palette_outlined,
                      },
                selected: s == _on,
                onTap: () => setState(() => _sectionOf[widget.id] = s),
              ),
            ),
        ],
      ),
      const SizedBox(height: 6),
      ...widget.sections[_on]!(),
    ],
  );
}

/// A button at least 48 dp tall: orange when on, a cyan frame under the
/// cursor.
class _BigButton extends StatefulWidget {
  const _BigButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.selected = false,
    this.swatch,
  });
  final String label;
  final IconData? icon;
  final bool selected;
  final int? swatch;
  final VoidCallback onTap;

  @override
  State<_BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<_BigButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final ink = sel ? Cc.ink : Cc.text;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (f) => setState(() => _focused = f),
        focusColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: _minTap,
            minWidth: _minTap,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: sel ? Cc.orange : Cc.night,
            border: Border.all(
              color: _focused ? Cc.cyan : (sel ? Cc.amber : Cc.line),
              width: _focused ? 3 : 1.5,
            ),
            boxShadow: [
              if (_focused)
                BoxShadow(
                  color: Cc.cyan.withValues(alpha: 0.5),
                  blurRadius: 10,
                ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.swatch != null)
                Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: Color(widget.swatch!),
                    border: Border.all(color: Cc.bevelLo),
                  ),
                ),
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: ink),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: Cc.label(14, color: ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Text choices as big buttons (a wrap of them).
Widget _bigChoices<T>(
  List<(T, String)> options,
  T selected,
  ValueChanged<T> onSelect, {
  int? Function(T v)? swatch,
}) => Wrap(
  children: [
    for (final (v, label) in options)
      _BigButton(
        label: label,
        selected: v == selected,
        swatch: swatch?.call(v),
        onTap: () => onSelect(v),
      ),
  ],
);

/// One placement number: "label  ◀ ━━●━━ ▶  value". Touch drags the
/// slider or taps an arrow (a small step); a controller's left and
/// right nudge it while the cursor is on the row.
class PlaceRow extends StatefulWidget {
  const PlaceRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.rest,
    this.format,
  });
  final String label;
  final double value, min, max;

  /// Where it is at rest (shown as 0 by the default [format]).
  final double? rest;
  final ValueChanged<double> onChanged;
  final String Function(double v)? format;

  /// How many nudges take it from one end to the other.
  static const steps = 40;

  @override
  State<PlaceRow> createState() => _PlaceRowState();
}

class _PlaceRowState extends State<PlaceRow> {
  final _node = AdjustNode(debugLabel: 'place');
  bool _focused = false;

  void _nudge(int dir) {
    final step = (widget.max - widget.min) / PlaceRow.steps;
    widget.onChanged(
      (widget.value + dir * step).clamp(widget.min, widget.max).toDouble(),
    );
  }

  @override
  void initState() {
    super.initState();
    _node
      ..onAdjust = _nudge
      ..addListener(() {
        if (mounted && _node.hasFocus != _focused) {
          setState(() => _focused = _node.hasFocus);
        }
      });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  Widget _arrow(IconData icon, int dir) => InkWell(
    onTap: () => _nudge(dir),
    canRequestFocus: false,
    child: Container(
      width: _minTap,
      height: _minTap,
      decoration: BoxDecoration(
        color: Cc.night,
        border: Border.all(color: Cc.line, width: 1.5),
      ),
      child: Icon(icon, color: Cc.amber, size: 26),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final v = widget.value.clamp(widget.min, widget.max).toDouble();
    final rest = widget.rest ?? (widget.min + widget.max) / 2;
    final span = widget.max - widget.min;
    final shown =
        widget.format?.call(v) ??
        () {
          final n = ((v - rest) / span * PlaceRow.steps).round();
          return n > 0 ? '+$n' : '$n';
        }();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(
          color: _focused ? Cc.cyan : Colors.transparent,
          width: 3,
        ),
        color: _focused ? Cc.panelHi : null,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final label = Text(
            widget.label,
            style: Cc.label(13, color: _focused ? Cc.text : Cc.dim),
            overflow: TextOverflow.ellipsis,
          );
          final value = Text(
            shown,
            textAlign: TextAlign.right,
            style: Cc.small(13),
          );
          final slider = Slider(
            focusNode: _node,
            value: v,
            min: widget.min,
            max: widget.max,
            onChanged: widget.onChanged,
          );
          // A narrow panel (the Retroid): the name and number go on a
          // line of their own, so the slider keeps a usable length.
          if (box.maxWidth < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                  child: Row(
                    children: [
                      Expanded(child: label),
                      value,
                    ],
                  ),
                ),
                Row(
                  children: [
                    _arrow(Icons.chevron_left, -1),
                    Expanded(child: slider),
                    _arrow(Icons.chevron_right, 1),
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              SizedBox(
                width: 84,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: label,
                ),
              ),
              _arrow(Icons.chevron_left, -1),
              Expanded(child: slider),
              _arrow(Icons.chevron_right, 1),
              SizedBox(width: 40, child: value),
              const SizedBox(width: 4),
            ],
          );
        },
      ),
    );
  }
}

/// A [PlaceRow] for a number of the face (its JSON [key]).
Widget _place(
  TabCtx ctx,
  String label,
  String key,
  double value,
  double lo,
  double hi, {
  double? rest,
  Map<String, Object?> Function(double v)? also,
}) => PlaceRow(
  key: ValueKey('place-$key'),
  label: label,
  value: value,
  min: lo,
  max: hi,
  rest: rest ?? (const FaceDesign().toJson()[key] as num?)?.toDouble(),
  onChanged: (v) => ctx.set(
    _withFace(ctx.d, {key: v, ...?also?.call(v)}),
    group: 'face.$key',
  ),
);

/// A placement number by its range in [FaceDesign.placementRanges].
Widget _placed(TabCtx ctx, String label, String key, double value) {
  final (lo, hi) = FaceDesign.placementRanges[key]!;
  // (At rest these are left out of the JSON: turns and shifts rest at
  // 0, sizes at 1.)
  return _place(ctx, label, key, value, lo, hi, rest: lo < 0 ? 0 : 1);
}

/// "Reset": puts [keys] of the face back as a new face has them.
Widget _reset(TabCtx ctx, String what, List<String> keys) {
  final rest = const FaceDesign().toJson();
  return Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 200,
      child: _BigButton(
        key: ValueKey('reset-$what'),
        label: 'Reset $what',
        icon: Icons.restart_alt,
        onTap: () =>
            ctx.set(_withFace(ctx.d, {for (final k in keys) k: rest[k]})),
      ),
    ),
  );
}

/// Colours as tiles of 48 dp: a custom colour, "none" if [allowNone],
/// then the [palette].
class BigSwatches extends StatelessWidget {
  const BigSwatches({
    super.key,
    required this.value,
    required this.palette,
    required this.onPick,
    this.allowNone = false,
    this.noneLabel = 'Auto',
  });
  final int? value;
  final List<(String, int)> palette;
  final ValueChanged<int?> onPick;
  final bool allowNone;
  final String noneLabel;

  @override
  Widget build(BuildContext context) {
    final custom = value != null && !palette.any((p) => p.$2 == value);
    return Wrap(
      children: [
        _SwatchTile(
          color: custom ? value : null,
          selected: custom,
          icon: Icons.colorize,
          tooltip: 'Custom colour…',
          onTap: () async {
            final c = await pickColor(context, value ?? 0xFFFF7A1A);
            if (c != null) onPick(c);
          },
        ),
        if (allowNone)
          _SwatchTile(
            color: null,
            selected: value == null,
            icon: Icons.auto_awesome,
            tooltip: noneLabel,
            onTap: () => onPick(null),
          ),
        for (final (name, c) in palette)
          _SwatchTile(
            color: c,
            selected: c == value,
            tooltip: name,
            onTap: () => onPick(c),
          ),
      ],
    );
  }
}

class _SwatchTile extends StatefulWidget {
  const _SwatchTile({
    required this.color,
    required this.selected,
    required this.onTap,
    this.icon,
    this.tooltip,
  });
  final int? color;
  final bool selected;
  final IconData? icon;
  final String? tooltip;
  final VoidCallback onTap;

  @override
  State<_SwatchTile> createState() => _SwatchTileState();
}

class _SwatchTileState extends State<_SwatchTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final dark = c == null || Color(c).computeLuminance() < 0.5;
    final tile = Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (f) => setState(() => _focused = f),
        focusColor: Colors.transparent,
        child: Container(
          width: _minTap,
          height: _minTap,
          decoration: BoxDecoration(
            color: c == null ? Cc.night : Color(c),
            border: Border.all(
              color: _focused
                  ? Cc.cyan
                  : (widget.selected ? Cc.amber : Cc.bevelLo),
              width: _focused || widget.selected ? 3 : 1.5,
            ),
            boxShadow: [
              if (_focused)
                BoxShadow(
                  color: Cc.cyan.withValues(alpha: 0.6),
                  blurRadius: 10,
                ),
            ],
          ),
          child: widget.selected && widget.icon == null
              ? Icon(Icons.check, color: dark ? Cc.text : Cc.ink, size: 26)
              : (widget.icon == null
                    ? null
                    : Icon(
                        widget.icon,
                        color: dark ? Cc.dim : Cc.ink,
                        size: 22,
                      )),
        ),
      ),
    );
    final tip = widget.tooltip;
    return tip == null ? tile : Tooltip(message: tip, child: tile);
  }
}

List<(String, int)> get _hairPalette => [
  for (final c in hairColorways) (c.name, c.colors[ColorChannel.hair]!),
];

/// What a piercing is made of, and its colour where the material takes
/// one.
List<Widget> _jewel(TabCtx ctx, String key, Jewel? jewel) {
  final j = jewel ?? const Jewel();
  return [
    const SectionTitle('Jewel'),
    _bigChoices<JewelMaterial>(
      [for (final m in JewelMaterial.values) (m, m.label)],
      j.material,
      (m) => ctx.set(
        _withFace(ctx.d, {key: Jewel(m, m.tintable ? j.color : null).toJson()}),
      ),
      swatch: (m) => m == j.material ? j.color : m.color,
    ),
    if (j.material.tintable) ...[
      const SubLabel('Jewel colour'),
      BigSwatches(
        value: j.color,
        palette: [for (final c in clothSwatches) ('', c)],
        onPick: (c) =>
            ctx.set(_withFace(ctx.d, {key: Jewel(j.material, c).toJson()})),
      ),
    ],
  ];
}

/// A grid of the styles in [list] that have a piercing ("None" goes
/// back to the plain style under the one worn).
List<Widget> _piercings(
  TabCtx ctx,
  List<FaceFeature> list,
  String key,
  String? current,
  String jewelKey,
  Jewel? jewel,
  Framing framing,
) {
  final worn = list.where((f) => f.id == current && f.piercing != null);
  return [
    const SectionTitle('Piercing'),
    OptionGrid(
      ctx: ctx,
      framing: framing,
      options: [
        Opt(
          'None',
          _withFace(ctx.d, {key: worn.isEmpty ? current : worn.first.base}),
          worn.isEmpty,
        ),
        for (final f in list)
          if (f.piercing != null)
            Opt(f.label, _withFace(ctx.d, {key: f.id}), current == f.id),
      ],
    ),
    if (worn.isNotEmpty) ..._jewel(ctx, jewelKey, jewel),
  ];
}

// ------------------------------------------------------------ faces

/// Whole faces to start from: an eye shape (by its place in the list,
/// so it holds whatever eyes the kit has) and the numbers and styles
/// that differ from a new face. Colours, piercings, marks and the beard
/// are left as they are.
const _facePresets = <(String, int, Map<String, Object?>)>[
  ('Plain', 0, {}),
  (
    'Bright',
    1,
    {
      'eyeW': 0.22,
      'eyeH': 0.24,
      'eyeY': 0.38,
      'browStyle': 'thinArch',
      'mouthStyle': 'small',
    },
  ),
  (
    'Doll',
    2,
    {
      'eyeW': 0.26,
      'eyeH': 0.28,
      'eyeY': 0.37,
      'nose': 0.5,
      'mouthSize': 0.7,
      'lashes': true,
      'browStyle': 'thinArch',
    },
  ),
  (
    'Sharp',
    3,
    {
      'eyeTilt': 0.6,
      'eyeH': 0.16,
      'browTilt': 0.5,
      'browStyle': 'tapered',
      'jaw': 0.9,
      'chin': 1.6,
    },
  ),
  (
    'Soft',
    4,
    {
      'eyeTilt': -0.5,
      'browTilt': -0.4,
      'width': 1.08,
      'jaw': 1.15,
      'chin': 0.8,
    },
  ),
  (
    'Stern',
    5,
    {
      'eyeH': 0.15,
      'browStyle': 'thick',
      'browY': -0.03,
      'browTilt': 0.7,
      'browSize': 1.25,
      'mouthStyle': 'flat',
    },
  ),
  (
    'Sleepy',
    6,
    {
      'eyeH': 0.13,
      'eyeW': 0.2,
      'browY': 0.03,
      'browStyle': 'straight',
      'mouthSize': 0.8,
    },
  ),
  ('Wide-set', 7, {'eyeGap': 0.25, 'eyeW': 0.16, 'eyeH': 0.18, 'noseW': 1.5}),
  (
    'Small',
    8,
    {
      'eyeGap': 0.165,
      'eyeW': 0.14,
      'eyeH': 0.15,
      'mouthSize': 0.7,
      'nose': 0.6,
      'browSize': 0.8,
    },
  ),
  ('Big grin', 9, {'mouthStyle': 'cat', 'mouthSize': 1.45, 'eyeH': 0.2}),
  (
    'Long',
    10,
    {'width': 0.9, 'jaw': 0.85, 'chin': 2.0, 'eyeY': 0.43, 'mouthY': 0.2},
  ),
  (
    'Round',
    11,
    {
      'width': 1.14,
      'jaw': 1.25,
      'chin': 0.7,
      'eyeY': 0.37,
      'eyeGap': 0.23,
      'mouthStyle': 'small',
    },
  ),
  (
    'Fang kid',
    12,
    {
      'eyeW': 0.21,
      'eyeH': 0.22,
      'nose': 0.6,
      'mouthStyle': 'fang',
      'browStyle': 'dashes',
      'freckles': true,
    },
  ),
  (
    'Bushy',
    13,
    {
      'browStyle': 'bushy',
      'browSize': 1.3,
      'browThick': 1.6,
      'nose': 1.4,
      'noseW': 1.4,
      'jaw': 1.1,
    },
  ),
];

/// The face keys a preset sets (back to a new face's, then its own).
const _presetKeys = [
  'eyeY', 'eyeGap', 'eyeW', 'eyeH', 'eyeTilt', //
  'browY', 'browGap', 'browTilt', 'browSize', 'browThick', 'browStyle',
  'nose', 'noseW', 'noseY', 'mouthY', 'mouthSize', 'mouthStyle',
  'width', 'jaw', 'chin', 'lashes', 'freckles',
];

Widget _facesPage(TabCtx ctx) {
  final f = ctx.d.face;
  final eyes = partsFor(ctx.d, PartSlot.eyes);
  final rest = const FaceDesign().toJson();
  final now = jsonEncode(ctx.d.toJson());
  final presets = <Opt>[
    for (final (label, eye, own) in _facePresets)
      () {
        // (A style that is pierced keeps its piercing only if the
        // preset leaves that style alone.)
        final r = _withFace(ctx.d, {
          for (final k in _presetKeys) k: rest[k],
          if (eyes.isNotEmpty) 'eyes': eyes[eye % eyes.length].id,
          ...own,
        });
        return Opt(label, r, jsonEncode(r.toJson()) == now);
      }(),
  ];
  return _page([
    _stepper(ctx, 'Face', presets),
    const SectionTitle('Whole faces'),
    OptionGrid(ctx: ctx, options: presets, framing: Framing.face),
    const SectionTitle('Part by part'),
    _stepper(ctx, 'Eyes', [
      for (final e in eyes)
        Opt(e.label, _withFace(ctx.d, {'eyes': e.id}), f.eyes == e.id),
    ]),
    _stepper(
      ctx,
      'Brows',
      _featureOpts(
        ctx,
        browStyles,
        'browStyle',
        f.browStyle,
        defaultLabel: 'Eyes\' own',
      ),
    ),
    _stepper(
      ctx,
      'Nose',
      _featureOpts(
        ctx,
        noseStyles,
        'noseStyle',
        f.noseStyle,
        defaultLabel: 'Eyes\' own',
      ),
    ),
    _stepper(
      ctx,
      'Mouth',
      _featureOpts(
        ctx,
        mouthStyles,
        'mouthStyle',
        f.mouthStyle,
        defaultLabel: 'Plain',
      ),
    ),
    _stepper(
      ctx,
      'Lips',
      _featureOpts(ctx, lipStyles, 'lips', f.lips, defaultLabel: 'None'),
    ),
    _stepper(
      ctx,
      'Beard',
      _featureOpts(ctx, beardStyles, 'beard', f.beard, defaultLabel: 'None'),
    ),
  ]);
}

// ------------------------------------------------------------ eyes

Widget _eyesPage(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = [
    for (final e in partsFor(ctx.d, PartSlot.eyes))
      Opt(e.label, _withFace(ctx.d, {'eyes': e.id}), f.eyes == e.id),
  ];
  return PartPage(
    id: 'eyes',
    sections: {
      FaceSection.type: () => [
        _stepper(ctx, 'Eyes', opts),
        const SectionTitle('Eye shape'),
        OptionGrid(ctx: ctx, options: opts, framing: Framing.eyes),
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
        ToggleRow(
          label: 'Lashes',
          value: f.lashes,
          onChanged: (v) => ctx.set(_withFace(ctx.d, {'lashes': v})),
        ),
      ],
      FaceSection.position: () => [
        _place(ctx, 'Up/down', 'eyeY', f.eyeY, 0.3, 0.5),
        _place(ctx, 'Spacing', 'eyeGap', f.eyeGap, 0.15, 0.26),
        _placed(ctx, 'Rotate', 'eyeTilt', f.eyeTilt),
        // (Size keeps the eye's shape: the height goes with the width.)
        _place(
          ctx,
          'Size',
          'eyeW',
          f.eyeW,
          0.12,
          0.26,
          also: (v) => {'eyeH': (f.eyeH * v / f.eyeW).clamp(0.12, 0.28)},
        ),
        _place(ctx, 'Height', 'eyeH', f.eyeH, 0.12, 0.28),
        _reset(ctx, 'eyes', const [
          'eyeY',
          'eyeGap',
          'eyeTilt',
          'eyeW',
          'eyeH',
        ]),
      ],
      FaceSection.colour: () => [
        const SectionTitle('Iris colour'),
        BigSwatches(
          value: ctx.d.colors[ColorChannel.eye],
          palette: irisColors,
          onPick: (c) => ctx.set(withColors(ctx.d, {ColorChannel.eye: c!})),
        ),
      ],
    },
  );
}

// ------------------------------------------------------------ brows

Widget _browsPage(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    plainBrowStyles,
    'browStyle',
    f.browStyle,
    defaultLabel: 'Eyes\' own',
  );
  return PartPage(
    id: 'brows',
    sections: {
      FaceSection.type: () => [
        _stepper(
          ctx,
          'Brows',
          _featureOpts(
            ctx,
            browStyles,
            'browStyle',
            f.browStyle,
            defaultLabel: 'Eyes\' own',
          ),
        ),
        const SectionTitle('Brow style'),
        OptionGrid(ctx: ctx, options: opts, framing: Framing.eyes),
        ..._piercings(
          ctx,
          browStyles,
          'browStyle',
          f.browStyle,
          'browJewel',
          f.browJewel,
          Framing.eyes,
        ),
      ],
      FaceSection.position: () => [
        _placed(ctx, 'Up/down', 'browY', f.browY),
        _placed(ctx, 'Spacing', 'browGap', f.browGap),
        _place(ctx, 'Rotate', 'browTilt', f.browTilt, -1, 1),
        _placed(ctx, 'Size', 'browSize', f.browSize),
        _place(ctx, 'Thickness', 'browThick', f.browThick, 0.5, 2.0),
        _reset(ctx, 'brows', const [
          'browY',
          'browGap',
          'browTilt',
          'browSize',
          'browThick',
        ]),
      ],
      FaceSection.colour: () => [
        const SectionTitle('Brow colour'),
        BigSwatches(
          value: f.browColor,
          allowNone: true,
          noneLabel: 'Hair colour',
          palette: _hairPalette,
          onPick: (c) => ctx.set(_withFace(ctx.d, {'browColor': c})),
        ),
      ],
    },
  );
}

// ------------------------------------------------------------ nose

Widget _nosePage(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    plainNoseStyles,
    'noseStyle',
    f.noseStyle,
    defaultLabel: 'Eyes\' own',
  );
  // (Left alone, the nose sits a set way under the eyes.)
  final rest = f.eyeY - f.eyeH * 0.72;
  return PartPage(
    id: 'nose',
    sections: {
      FaceSection.type: () => [
        _stepper(
          ctx,
          'Nose',
          _featureOpts(
            ctx,
            noseStyles,
            'noseStyle',
            f.noseStyle,
            defaultLabel: 'Eyes\' own',
          ),
        ),
        const SectionTitle('Nose'),
        OptionGrid(ctx: ctx, options: opts, framing: Framing.face),
        ..._piercings(
          ctx,
          noseStyles,
          'noseStyle',
          f.noseStyle,
          'noseJewel',
          f.noseJewel,
          Framing.face,
        ),
      ],
      FaceSection.position: () => [
        _place(
          ctx,
          'Up/down',
          'noseY',
          f.noseY ?? rest,
          rest - 0.06,
          rest + 0.06,
          rest: rest,
        ),
        _place(ctx, 'Size', 'nose', f.nose, 0.4, 1.6),
        _place(ctx, 'Width', 'noseW', f.noseW, 0.5, 2.0),
        _reset(ctx, 'nose', const ['noseY', 'nose', 'noseW']),
      ],
    },
  );
}

// ------------------------------------------------------------ mouth

Widget _mouthPage(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    plainMouthStyles,
    'mouthStyle',
    f.mouthStyle,
    defaultLabel: 'Plain',
  );
  return PartPage(
    id: 'mouth',
    sections: {
      FaceSection.type: () => [
        _stepper(
          ctx,
          'Mouth',
          _featureOpts(
            ctx,
            mouthStyles,
            'mouthStyle',
            f.mouthStyle,
            defaultLabel: 'Plain',
          ),
        ),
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
        ..._piercings(
          ctx,
          mouthStyles,
          'mouthStyle',
          f.mouthStyle,
          'mouthJewel',
          f.mouthJewel,
          Framing.face,
        ),
      ],
      FaceSection.position: () => [
        _place(ctx, 'Up/down', 'mouthY', f.mouthY, 0.1, 0.24),
        _placed(ctx, 'Size', 'mouthSize', f.mouthSize),
        _reset(ctx, 'mouth', const ['mouthY', 'mouthSize']),
      ],
      FaceSection.colour: () => [
        const SectionTitle('Lip colour'),
        if (f.lips == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Shows once a lip style is on (Type).',
              style: Cc.small(13, color: Cc.dim),
            ),
          ),
        BigSwatches(
          value: f.lipColor,
          allowNone: true,
          noneLabel: 'Rose (default)',
          palette: lipColors,
          onPick: (c) => ctx.set(_withFace(ctx.d, {'lipColor': c})),
        ),
      ],
    },
  );
}

// ------------------------------------------------------------ beard

Widget _beardPage(TabCtx ctx) {
  final f = ctx.d.face;
  final opts = _featureOpts(
    ctx,
    beardStyles,
    'beard',
    f.beard,
    defaultLabel: 'None',
  );
  return PartPage(
    id: 'beard',
    sections: {
      FaceSection.type: () => [
        _stepper(ctx, 'Beard', opts),
        const SectionTitle('Facial hair'),
        OptionGrid(ctx: ctx, options: opts, framing: Framing.face),
      ],
      FaceSection.colour: () => [
        const SectionTitle('Beard colour'),
        BigSwatches(
          value: f.beardColor,
          allowNone: true,
          noneLabel: 'Hair colour',
          palette: beardColors,
          onPick: (c) => ctx.set(_withFace(ctx.d, {'beardColor': c})),
        ),
      ],
    },
  );
}

// ------------------------------------------------------------ marks

const _blushPalette = <(String, int)>[
  ('Pink', 0xFFFF8C9C),
  ('Rose', 0xFFFF6E8A),
  ('Coral', 0xFFE8705A),
  ('Berry', 0xFFD8607A),
  ('Peach pink', 0xFFFFA0B4),
  ('Mauve', 0xFFC86A8C),
  ('Mint', 0xFF7CE0B8),
  ('Sky', 0xFF7CC8FF),
  ('Lilac', 0xFFC8A8F0),
];

Widget _marksPage(TabCtx ctx) {
  final f = ctx.d.face;
  return PartPage(
    id: 'marks',
    sections: {
      FaceSection.type: () => [
        ToggleRow(
          label: 'Freckles',
          value: f.freckles,
          onChanged: (v) => ctx.set(_withFace(ctx.d, {'freckles': v})),
        ),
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
        SectionTitle('Marks and paint (up to $maxFaceMarks)'),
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
      ],
      FaceSection.colour: () => [
        const SectionTitle('Blush colour'),
        BigSwatches(
          value: ctx.d.colors[ColorChannel.blush],
          allowNone: true,
          noneLabel: 'From the skin',
          palette: _blushPalette,
          onPick: (c) => ctx.set(
            c == null
                ? withoutColors(ctx.d, [ColorChannel.blush])
                : withColors(ctx.d, {ColorChannel.blush: c}),
          ),
        ),
        const SectionTitle('Paint colour'),
        BigSwatches(
          value: f.markColor,
          allowNone: true,
          noneLabel: 'Accent colour',
          palette: [for (final c in clothSwatches) ('', c)],
          onPick: (c) => ctx.set(_withFace(ctx.d, {'markColor': c})),
        ),
      ],
    },
  );
}

// ------------------------------------------------------------ shape

Widget _shapePage(TabCtx ctx) {
  final f = ctx.d.face;
  return _page([
    const SectionTitle('Face shape'),
    _place(ctx, 'Width', 'width', f.width, 0.85, 1.15),
    _place(ctx, 'Jaw', 'jaw', f.jaw, 0.8, 1.3),
    _place(ctx, 'Chin', 'chin', f.chin, 0.6, 2.2),
    _reset(ctx, 'shape', const ['width', 'jaw', 'chin']),
    const SectionTitle('Ears'),
    ToggleRow(
      label: 'Ears showing',
      value: f.ears,
      onChanged: (v) => ctx.set(_withFace(ctx.d, {'ears': v})),
    ),
    _place(ctx, 'Ear size', 'earSize', f.earSize, 0.6, 1.5),
  ]);
}
