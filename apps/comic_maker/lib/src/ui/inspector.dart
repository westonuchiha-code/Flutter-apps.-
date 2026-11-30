import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' hide Rect;
import 'package:video_kit/video_kit.dart';

import '../editor.dart';
import '../fonts.dart';
import '../layout.dart';
import '../model.dart';
import '../render.dart';
import 'actions.dart';
import 'art_controls.dart';
import 'widgets.dart';

final _compact = ButtonStyle(
  visualDensity: VisualDensity.compact,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
);

enum InspectorTab {
  page('Page', Icons.dashboard_outlined),
  panel('Panel', Icons.crop_square),
  item('Item', Icons.touch_app_outlined),
  paint('Paint', Icons.brush),
  comic('Comic', Icons.tune);

  const InspectorTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// The controls beside (or under) the page.
class Inspector extends StatelessWidget {
  const Inspector({
    super.key,
    required this.editor,
    required this.fonts,
    required this.tab,
    required this.onTab,
  });

  final Editor editor;
  final FontBank fonts;
  final InspectorTab tab;
  final ValueChanged<InspectorTab> onTab;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 330;
        final iconTabs = narrow;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
              child: SegmentedButton<InspectorTab>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  // Five words fit a 340 dp panel.
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
                segments: [
                  for (final t in InspectorTab.values)
                    ButtonSegment(
                      value: t,
                      tooltip: t.label,
                      icon: iconTabs ? Icon(t.icon, size: 20) : null,
                      label: iconTabs
                          ? null
                          : Text(t.label, maxLines: 1, softWrap: false),
                    ),
                ],
                selected: {tab},
                onSelectionChanged: (s) => onTab(s.first),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: editor,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  children: switch (tab) {
                    InspectorTab.page => _page(context),
                    InspectorTab.panel => _panel(context, narrow),
                    InspectorTab.item => _item(context),
                    InspectorTab.paint => _paint(context),
                    InspectorTab.comic => _comic(context),
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Editor get e => editor;

  // ---- Page ----

  List<Widget> _page(BuildContext context) {
    final c = e.comic;
    return [
      Section(
        'Page ${e.pageIndex + 1} of ${c.pages.length}',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Move page earlier',
              visualDensity: VisualDensity.compact,
              onPressed: e.pageIndex > 0 ? () => e.movePage(-1) : null,
              icon: const Icon(Icons.arrow_back),
            ),
            IconButton(
              tooltip: 'Move page later',
              visualDensity: VisualDensity.compact,
              onPressed: e.pageIndex < c.pages.length - 1
                  ? () => e.movePage(1)
                  : null,
              icon: const Icon(Icons.arrow_forward),
            ),
          ],
        ),
      ),
      SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < c.pages.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text('${i + 1}'),
                  selected: i == e.pageIndex,
                  onSelected: (_) => e.goToPage(i),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          OutlinedButton.icon(
            style: _compact,
            onPressed: () => e.addPage(),
            icon: const Icon(Icons.add),
            label: const Text('New page'),
          ),
          OutlinedButton.icon(
            style: _compact,
            onPressed: () => e.addPage(duplicate: true),
            icon: const Icon(Icons.copy_all_outlined),
            label: const Text('Duplicate'),
          ),
          OutlinedButton.icon(
            style: _compact,
            onPressed: c.pages.length > 1 ? e.deletePage : null,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
          ),
        ],
      ),
      if (panelsLikeGutter(c, e.pageIndex) case final near when near.isNotEmpty)
        Card(
          margin: const EdgeInsets.only(top: 10),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              'Panel${near.length > 1 ? 's' : ''} ${near.map((i) => i + 1).join(', ')}: '
              'the background is close to the gutter colour. Readers that find '
              'panels by their gutters (like the XMB\'s) may miss '
              '${near.length > 1 ? 'them' : 'it'} — add a picture or pick '
              'another colour.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      Section('Painted borders (this page)'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: const Text('Hand-painted panel borders'),
        subtitle: const Text('Wobbly brush lines instead of straight ones'),
        value: e.page.borderArt != null,
        onChanged: (v) => e.setPageBorder(v ? BorderArt() : null),
      ),
      if (e.page.borderArt case final b?)
        BorderControls(
          editor: e,
          border: b,
          colors: _inkFor(c),
          key: ValueKey('page-border-${e.pageIndex}'),
        ),
      Section(
        'Layout',
        trailing: TextButton(
          onPressed: e.evenPanels,
          child: const Text('Even out'),
        ),
      ),
      Text(
        'Drag the handles on the gutters to resize panels.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      GridView.count(
        crossAxisCount: c.size.landscape ? 3 : 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: c.width / c.height * (c.size.landscape ? 1 : 0.9),
        children: [
          for (final name in templateNames)
            Tooltip(
              message: '$name (${templatePanels(name)})',
              child: InkWell(
                onTap: () => e.setTemplate(name),
                child: LayoutIcon(
                  layout: templateFor(name, landscape: c.size.landscape),
                  width: c.width,
                  height: c.height,
                ),
              ),
            ),
        ],
      ),
    ];
  }

  // ---- Panel ----

  List<Widget> _panel(BuildContext context, bool narrow) {
    final p = e.panel;
    if (p == null) {
      return [_hint(context, 'Tap a panel on the page to fill it.')];
    }
    final bg = p.background;
    final i = e.selection.panel;
    final art = bg.asset == null ? null : e.comic.library[bg.asset];
    return [
      Section('Panel ${i + 1}'),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          FilledButton.tonalIcon(
            style: _compact,
            onPressed: () => addSpriteFlow(context, e),
            icon: const Icon(Icons.pets_outlined, size: 18),
            label: const Text('Sprite'),
          ),
          for (final k in LetterKind.values)
            OutlinedButton(
              style: _compact,
              onPressed: () => e.addLetter(k),
              child: Text(k == LetterKind.sfx ? 'SFX' : k.label),
            ),
        ],
      ),
      Section('Border'),
      SegmentedButton<int>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: const [
          ButtonSegment(value: 0, label: Text('Page')),
          ButtonSegment(value: 1, label: Text('Straight')),
          ButtonSegment(value: 2, label: Text('Painted')),
        ],
        selected: {p.borderArt == null ? 0 : (p.borderArt!.painted ? 2 : 1)},
        onSelectionChanged: (v) => e.setPanelBorder(switch (v.first) {
          0 => null,
          1 => BorderArt(painted: false),
          _ => (e.page.borderArt?.copy() ?? BorderArt())..painted = true,
        }),
      ),
      if (p.borderArt case final b? when b.painted)
        BorderControls(
          editor: e,
          border: b,
          colors: _inkFor(e.comic),
          key: ValueKey('panel-border-$i-${e.pageIndex}'),
        ),
      Section('Background'),
      SegmentedButton<BackgroundKind>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          for (final (k, label, icon) in [
            (BackgroundKind.color, 'Colour', Icons.format_color_fill),
            (BackgroundKind.picture, 'Picture', Icons.image_outlined),
            (BackgroundKind.tileMap, 'Tile map', Icons.grid_on),
          ])
            ButtonSegment(
              value: k,
              tooltip: label,
              icon: narrow ? Icon(icon, size: 20) : null,
              label: narrow ? null : Text(label),
            ),
        ],
        selected: {bg.kind},
        onSelectionChanged: (s) {
          final k = s.first;
          if (k == BackgroundKind.color) {
            e.setBackground((b) => b.kind = k);
          } else if (k == BackgroundKind.picture) {
            pictureBackgroundFlow(context, e);
          } else {
            tileMapBackgroundFlow(context, e);
          }
        },
      ),
      const SizedBox(height: 8),
      Swatches(
        colors: panelColors,
        value: bg.color,
        onChanged: (c) => e.setBackground((b) => b.color = c),
      ),
      if (bg.kind != BackgroundKind.color && art != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            ArtThumb(art, size: 36),
            const SizedBox(width: 8),
            Expanded(child: Text(art.name, overflow: TextOverflow.ellipsis)),
            TextButton(
              onPressed: () => bg.kind == BackgroundKind.picture
                  ? pictureBackgroundFlow(context, e)
                  : tileMapBackgroundFlow(context, e),
              child: const Text('Change'),
            ),
          ],
        ),
        NumberStepper(
          label: 'Zoom',
          value: bg.scale,
          min: 1,
          max: 8,
          format: (v) => '×$v',
          onChanged: (v) => e.setBackground((b) => b.scale = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Repeat (tile)'),
          value: bg.tile,
          onChanged: (v) => e.setBackground((b) => b.tile = v),
        ),
        FilterChip(
          label: const Text('Move background (drag on the panel)'),
          selected: e.selection.kind == SelKind.background,
          onSelected: (on) => e.select(
            Selection(on ? SelKind.background : SelKind.panel, panel: i),
          ),
        ),
      ],
      if (p.sprites.isNotEmpty || p.letters.isNotEmpty)
        Section('In this panel (top first)'),
      for (var k = p.letters.length - 1; k >= 0; k--)
        _layerTile(
          context,
          Icons.chat_bubble_outline,
          '${p.letters[k].kind.label}: ${p.letters[k].text.replaceAll('\n', ' ')}',
          Selection(SelKind.letter, panel: i, index: k),
        ),
      for (var k = p.sprites.length - 1; k >= 0; k--)
        _layerTile(
          context,
          Icons.pets_outlined,
          e.comic.library[p.sprites[k].asset]?.name ?? 'Missing sprite',
          Selection(SelKind.sprite, panel: i, index: k),
        ),
    ];
  }

  Widget _layerTile(
    BuildContext context,
    IconData icon,
    String title,
    Selection s,
  ) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    leading: Icon(icon, size: 20),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    selected: e.selection == s,
    onTap: () {
      e.select(s);
      onTab(InspectorTab.item);
    },
  );

  Widget _hint(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium,
    ),
  );

  // ---- Item ----

  List<Widget> _item(BuildContext context) {
    final s = e.sprite, l = e.letter;
    if (s != null) return _spriteControls(context, s);
    if (l != null) {
      return [
        _LetterControls(editor: e, letter: l, key: ValueKey(e.selection)),
      ];
    }
    return [_hint(context, 'Tap a sprite or some lettering on the page.')];
  }

  List<Widget> _spriteControls(BuildContext context, SpriteItem s) {
    final art = e.comic.library[s.asset];
    final frames = art?.frames.length ?? 1;
    return [
      Section(art?.name ?? 'Sprite'),
      Row(
        children: [
          if (art != null) ArtThumb(art, size: 44),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${art?.width ?? 0}×${art?.height ?? 0} px · drag it on the page',
            ),
          ),
        ],
      ),
      _stackButtons(e),
      NumberStepper(
        label: 'Size',
        value: s.scale,
        min: 1,
        max: 8,
        format: (v) => '×$v',
        onChanged: (v) => e.updateSprite((x) {
          // Keep the feet where they were.
          if (art != null) {
            x
              ..x += (art.width * (x.scale - v)) ~/ 2
              ..y += art.height * (x.scale - v);
          }
          x.scale = v;
        }),
      ),
      if (frames > 1)
        NumberStepper(
          label: 'Frame',
          value: s.frame % frames + 1,
          min: 1,
          max: frames,
          format: (v) => '$v/$frames',
          onChanged: (v) => e.updateSprite((x) => x.frame = v - 1),
        ),
      Wrap(
        spacing: 6,
        children: [
          FilterChip(
            label: const Text('Flip ↔'),
            selected: s.flipX,
            onSelected: (v) => e.updateSprite((x) => x.flipX = v),
          ),
          FilterChip(
            label: const Text('Flip ↕'),
            selected: s.flipY,
            onSelected: (v) => e.updateSprite((x) => x.flipY = v),
          ),
        ],
      ),
    ];
  }

  // ---- Paint ----

  /// Colours to paint with: the palette when it is locked.
  List<int> _inkFor(Comic c) =>
      c.palette != null && c.palette!.colors.isNotEmpty
      ? [for (final v in c.palette!.colors) v | 0xFF000000]
      : paintColors;

  List<Widget> _paint(BuildContext context) {
    final c = e.comic;
    final t = e.paintTool;
    final text = Theme.of(context).textTheme;
    final colors = _inkFor(c);
    final usesEcho =
        t == PaintTool.echo ||
        ((t == PaintTool.brush || t == PaintTool.stamp) && e.art.echo);
    return [
      Section(
        e.panel == null
            ? 'Paint'
            : 'Painting on panel ${e.selection.panel + 1}',
        trailing: TextButton(
          onPressed: e.panel?.paint == null ? null : e.clearPaint,
          child: const Text('Clear'),
        ),
      ),
      Text(
        e.panel == null
            ? 'Drag on a panel to paint on it. Undo works as usual.'
            : 'Drag on the panel. Painting sits over the art, under the '
                  'lettering.',
        style: text.bodySmall,
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        children: [
          for (final k in PaintTool.values)
            ChoiceChip(
              label: Text(k.label),
              visualDensity: VisualDensity.compact,
              selected: t == k,
              onSelected: (_) => e.setPaintTool(k),
            ),
        ],
      ),
      Section(c.palette == null ? 'Colour' : 'Colour (${c.palette!.name})'),
      if (t != PaintTool.eraser)
        Swatches(
          colors: colors,
          value: e.paintInk(e.paintColor),
          onChanged: (v) => e.setPaint(() => e.paintColor = v),
        ),
      if (usesEcho) ...[
        Section('Echo colour'),
        Swatches(
          colors: colors,
          value: e.paintInk(e.paintColor2),
          onChanged: (v) => e.setPaint(() => e.paintColor2 = v),
        ),
      ],
      if (t == PaintTool.pencil || t == PaintTool.eraser)
        NumberStepper(
          label: 'Size',
          value: e.pencilSize,
          min: 1,
          max: 8,
          format: (v) => '$v px',
          onChanged: (v) => e.setPaint(() => e.pencilSize = v),
        )
      else ...[
        Section(t.label),
        ArtControls(
          controls: e.art.controls(t.art, palette: e.paletteColors),
          onChange: (set) => e.setPaint(set),
        ),
      ],
    ];
  }

  // ---- Comic ----

  List<Widget> _comic(BuildContext context) {
    final c = e.comic;
    final effects = finishEffects();
    VideoEffect? effect;
    for (final fx in effects) {
      if (fx.id == c.finish?.effect) effect = fx;
    }
    return [
      Section('Page size (every page)'),
      DropdownButton<PageSize>(
        isExpanded: true,
        value: c.size,
        items: [
          for (final s in PageSize.values)
            DropdownMenuItem(
              value: s,
              child: Text('${s.label} · ${s.width}×${s.height}'),
            ),
        ],
        onChanged: (s) {
          if (s != null && s != c.size) e.setComic((c) => c.size = s);
        },
      ),
      Section('Gutters'),
      NumberStepper(
        label: 'Width',
        value: c.gutter,
        min: 2,
        max: 16,
        format: (v) => '$v px',
        onChanged: (v) => e.setComic((c) => c.gutter = v),
      ),
      Swatches(
        colors: paperColors,
        value: c.gutterColor,
        onChanged: (v) => e.setComic((c) => c.gutterColor = v),
      ),
      Section('Panel borders'),
      NumberStepper(
        label: 'Width',
        value: c.border,
        min: 0,
        max: 4,
        format: (v) => '$v px',
        onChanged: (v) => e.setComic((c) => c.border = v),
      ),
      Swatches(
        colors: inkColors,
        value: c.borderColor,
        onChanged: (v) => e.setComic((c) => c.borderColor = v),
      ),
      Section('Palette lock'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(c.palette?.name ?? 'Off'),
        subtitle: c.palette == null
            ? const Text('Any colour')
            : PaletteStrip(c.palette!),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => paletteFlow(context, e),
      ),
      if (c.palette != null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Dither (inside panels)'),
          value: c.dither,
          onChanged: (v) => e.setComic((c) => c.dither = v),
        ),
      Section('Finish'),
      Text(
        'Old hardware over the panel art (lettering and gutters stay crisp).',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      DropdownButton<String>(
        isExpanded: true,
        value: effect?.id ?? '',
        items: [
          const DropdownMenuItem(value: '', child: Text('None')),
          for (final fx in effects)
            DropdownMenuItem(value: fx.id, child: Text(fx.name)),
        ],
        onChanged: (id) => e.setComic(
          (c) => c.finish = id == null || id.isEmpty ? null : Finish(id),
        ),
      ),
      if (effect != null) ...[
        Text(effect.about, style: Theme.of(context).textTheme.bodySmall),
        for (final k in effect.knobs) _knob(c, k),
      ],
      Section('Export'),
      NumberStepper(
        label: 'Scale',
        value: c.exportScale,
        min: 1,
        max: 8,
        format: (v) => '×$v',
        onChanged: (v) => e.setComic((c) => c.exportScale = v),
      ),
      Text(
        '${c.width * c.exportScale}×${c.height * c.exportScale} pixels per page',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      NumberStepper(
        label: 'GIF frame time',
        value: c.gifDelayMs ~/ 100,
        min: 1,
        max: 100,
        format: (v) => '${(v / 10).toStringAsFixed(1)} s',
        onChanged: (v) => e.setComic((c) => c.gifDelayMs = v * 100),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: const Text('Reads right to left (manga)'),
        value: c.rtl,
        onChanged: (v) => e.setComic((c) => c.rtl = v),
      ),
    ];
  }

  Widget _knob(Comic c, Knob k) {
    final f = c.finish!;
    final v = f.values[k.id] ?? k.value;
    void set(double x) =>
        e.setComic((c) => c.finish = Finish(f.effect, {...f.values, k.id: x}));
    final choices = k.choices;
    if (choices != null) {
      return Row(
        children: [
          Expanded(child: Text(k.label)),
          DropdownButton<int>(
            value: v.round().clamp(0, choices.length - 1),
            items: [
              for (var i = 0; i < choices.length; i++)
                DropdownMenuItem(value: i, child: Text(choices[i])),
            ],
            onChanged: (i) => set((i ?? 0).toDouble()),
          ),
        ],
      );
    }
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(k.label, overflow: TextOverflow.ellipsis),
        ),
        Expanded(
          child: _KnobSlider(
            value: v.clamp(k.min, k.max),
            min: k.min,
            max: k.max,
            onDone: set,
          ),
        ),
      ],
    );
  }
}

Widget _stackButtons(Editor e) => Wrap(
  spacing: 4,
  children: [
    IconButton(
      tooltip: 'Bring forward',
      onPressed: () => e.restack(1),
      icon: const Icon(Icons.flip_to_front),
    ),
    IconButton(
      tooltip: 'Send back',
      onPressed: () => e.restack(-1),
      icon: const Icon(Icons.flip_to_back),
    ),
    IconButton(
      tooltip: 'Duplicate',
      onPressed: e.duplicateSelected,
      icon: const Icon(Icons.copy_outlined),
    ),
    IconButton(
      tooltip: 'Delete',
      onPressed: e.deleteSelected,
      icon: const Icon(Icons.delete_outline),
    ),
  ],
);

/// A slider that only makes an undo step when let go.
class _KnobSlider extends StatefulWidget {
  const _KnobSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.onDone,
  });
  final double value, min, max;
  final ValueChanged<double> onDone;

  @override
  State<_KnobSlider> createState() => _KnobSliderState();
}

class _KnobSliderState extends State<_KnobSlider> {
  double? _live;

  @override
  Widget build(BuildContext context) => Slider(
    value: _live ?? widget.value,
    min: widget.min,
    max: widget.max,
    onChanged: (v) => setState(() => _live = v),
    onChangeEnd: (v) {
      setState(() => _live = null);
      widget.onDone(v);
    },
  );
}

/// Lettering controls (keeps the text box's cursor while typing).
class _LetterControls extends StatefulWidget {
  const _LetterControls({
    super.key,
    required this.editor,
    required this.letter,
  });
  final Editor editor;
  final Lettering letter;

  @override
  State<_LetterControls> createState() => _LetterControlsState();
}

class _LetterControlsState extends State<_LetterControls> {
  late final _text = TextEditingController(text: widget.letter.text);
  bool _typing = false;

  Editor get e => widget.editor;

  @override
  void didUpdateWidget(_LetterControls old) {
    super.didUpdateWidget(old);
    // Undo/redo changed the words: show them.
    if (widget.letter.text != _text.text) _text.text = widget.letter.text;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String v) {
    // One undo step per typing burst.
    if (!_typing) {
      _typing = true;
      e.beginDrag();
    }
    e.dragged(() => widget.letter.text = v);
  }

  void _stopTyping() {
    if (_typing) {
      _typing = false;
      e.endDrag();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.letter;
    final r = e.geometry.panels[e.selection.panel];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(l.kind.label),
        Focus(
          onFocusChange: (f) {
            if (!f) _stopTyping();
          },
          child: TextField(
            controller: _text,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Words',
              hintText: 'Type the lettering',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: _typed,
            onEditingComplete: _stopTyping,
          ),
        ),
        _stackButtons(e),
        DropdownButton<LetterKind>(
          isExpanded: true,
          value: l.kind,
          items: [
            for (final k in LetterKind.values)
              DropdownMenuItem(value: k, child: Text(k.label)),
          ],
          onChanged: (k) {
            if (k == null || k == l.kind) return;
            e.updateLetter((x) {
              final fresh = Lettering(kind: k);
              x
                ..kind = k
                ..textColor = fresh.textColor
                ..fill = fresh.fill
                ..outline = fresh.outline;
            });
          },
        ),
        DropdownButton<String>(
          isExpanded: true,
          value: fontSpec(l.font).id,
          items: [
            for (final f in pixelFonts)
              DropdownMenuItem(value: f.id, child: Text(f.label)),
          ],
          onChanged: (id) => e.updateLetter((x) => x.font = id ?? x.font),
        ),
        NumberStepper(
          label: 'Size',
          value: l.size,
          min: 1,
          max: 6,
          format: (v) => '×$v',
          onChanged: (v) => e.updateLetter((x) => x.size = v),
        ),
        NumberStepper(
          label: 'Line width',
          value: (l.wrap / 8).round().clamp(2, (r.w / 8).ceil() + 2),
          min: 2,
          max: (r.w / 8).ceil() + 2,
          format: (v) => '${v * 8}',
          onChanged: (v) => e.updateLetter((x) => x.wrap = v * 8),
        ),
        if (l.kind.hasTail)
          Text(
            'Drag the dot on the page to point the tail.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        Section(l.kind == LetterKind.sfx ? 'Letters' : 'Words'),
        Swatches(
          colors: inkColors,
          value: l.textColor,
          onChanged: (v) => e.updateLetter((x) => x.textColor = v),
        ),
        if (l.kind != LetterKind.sfx) ...[
          Section('Balloon'),
          Swatches(
            colors: paperColors,
            value: l.fill,
            onChanged: (v) => e.updateLetter((x) => x.fill = v),
          ),
        ],
        Section('Outline'),
        Swatches(
          colors: inkColors,
          value: l.outline,
          onChanged: (v) => e.updateLetter((x) => x.outline = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Painted outline'),
          subtitle: const Text('A wobbly brush line'),
          value: l.painted,
          onChanged: (v) => e.updateLetter((x) => x.painted = v),
        ),
        if (l.painted)
          NumberStepper(
            label: 'Brush width',
            value: l.paintWidth,
            min: 1,
            max: 6,
            format: (v) => '$v px',
            onChanged: (v) => e.updateLetter((x) => x.paintWidth = v),
          ),
        if (l.painted || l.doodle != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Echo line'),
            subtitle: const Text('A second, thinner line in another colour'),
            value: l.echo,
            onChanged: (v) => e.updateLetter((x) => x.echo = v),
          ),
        if (l.echo && (l.painted || l.doodle != null))
          Swatches(
            colors: inkColors,
            value: l.echoColor,
            onChanged: (v) => e.updateLetter((x) => x.echoColor = v),
          ),
        if (l.kind == LetterKind.sfx) ...[
          Section('Doodles'),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: const Text('None'),
                visualDensity: VisualDensity.compact,
                selected: l.doodle == null,
                onSelected: (_) => e.updateLetter((x) => x.doodle = null),
              ),
              for (final k in DoodleKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  visualDensity: VisualDensity.compact,
                  selected: l.doodle == k,
                  onSelected: (_) => e.updateLetter((x) => x.doodle = k),
                ),
            ],
          ),
          if (l.doodle != null) ...[
            NumberStepper(
              label: 'Doodle size',
              value: l.doodleScale,
              min: 1,
              max: 6,
              format: (v) => '×$v',
              onChanged: (v) => e.updateLetter((x) => x.doodleScale = v),
            ),
            Swatches(
              colors: inkColors,
              value: l.doodleColor,
              onChanged: (v) => e.updateLetter((x) => x.doodleColor = v),
            ),
          ],
        ],
      ],
    );
  }
}

/// Controls of a painted border: width, wobble, dry edge, echo line.
class BorderControls extends StatelessWidget {
  const BorderControls({
    super.key,
    required this.editor,
    required this.border,
    required this.colors,
  });

  final Editor editor;
  final BorderArt border;
  final List<int> colors;

  @override
  Widget build(BuildContext context) {
    final b = border;
    Widget slider(String label, double v, void Function(double) set) => Row(
      children: [
        SizedBox(width: 84, child: Text(label)),
        Expanded(
          child: _KnobSlider(
            value: v,
            min: 0,
            max: 1,
            onDone: (x) => editor.edit(() => set(x)),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NumberStepper(
          label: 'Thickness',
          value: b.width,
          min: 1,
          max: 8,
          format: (v) => '$v px',
          onChanged: (v) => editor.edit(() => b.width = v),
        ),
        slider('Wobble', b.wobble, (x) => b.wobble = x),
        slider('Dry edge', b.dry, (x) => b.dry = x),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Echo line'),
          subtitle: const Text('A thinner line inside, in a second colour'),
          value: b.echo,
          onChanged: (v) => editor.edit(() => b.echo = v),
        ),
        if (b.echo)
          Swatches(
            colors: colors,
            value: b.echoColor,
            onChanged: (v) => editor.edit(() => b.echoColor = v),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => editor.edit(() => b.seed++),
            icon: const Icon(Icons.casino_outlined, size: 18),
            label: const Text('Redraw'),
          ),
        ),
      ],
    );
  }
}
