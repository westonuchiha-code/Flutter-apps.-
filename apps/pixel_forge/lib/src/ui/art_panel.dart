import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

import '../editor.dart';

/// Sliders and switches for the current brush-art tool. Works as a side
/// panel (one column) and in a bottom sheet (two columns when wide enough).
class ArtPanel extends StatelessWidget {
  const ArtPanel({super.key, required this.e});

  final Editor e;

  @override
  Widget build(BuildContext context) {
    final t = e.tool;
    final text = Theme.of(context).textTheme;

    Widget tile(px.ArtControl c) => switch (c) {
      px.ArtSlider() => _SliderRow(
        label: c.label,
        value: c.get().clamp(c.min, c.max),
        min: c.min,
        max: c.max,
        divisions: c.divisions,
        display: c.unit.show,
        onChanged: (v) => e.setArt((_) => c.set(v)),
      ),
      px.ArtSwitch() => SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(c.label),
        subtitle: c.subtitle == null ? null : Text(c.subtitle!),
        value: c.get(),
        onChanged: (v) => e.setArt((_) => c.set(v)),
      ),
      px.ArtChoice() => _Full(
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (c.label != null) Text(c.label!, style: text.labelLarge),
            for (var i = 0; i < c.options.length; i++)
              ChoiceChip(
                label: Text(c.options[i]),
                visualDensity: VisualDensity.compact,
                selected: c.get() == i,
                onSelected: (_) => e.setArt((_) => c.set(i)),
              ),
          ],
        ),
      ),
      px.ArtNote() => _Full(Text(c.text, style: text.bodySmall)),
      px.ArtSwatches() => _Full(
        _Swatches(c: c, onPick: (v) => e.setArt((_) => c.pick(v))),
      ),
    };

    final tiles = <Widget>[
      for (final c in e.art.controls(
        t.artTool ?? px.ArtTool.echo,
        palette: e.palette.colors,
      ))
        tile(c),
      if (t.artTool?.fillsArea ?? false)
        _fillButton(Icons.select_all, 'Fill the selection'),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 560 ? 2 : 1;
        final w = (box.maxWidth - (cols - 1) * 16) / cols;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.label, style: text.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              children: [
                for (final c in tiles)
                  SizedBox(width: c is _Full ? box.maxWidth : w, child: c),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _fillButton(IconData icon, String label) => Align(
    alignment: Alignment.centerLeft,
    child: OutlinedButton.icon(
      icon: Icon(icon),
      label: Text(label),
      onPressed: () => e.fillSelectionWith(e.tool),
    ),
  );
}

/// Marks a settings tile that takes the whole row.
class _Full extends StatelessWidget {
  const _Full(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final double value, min, max;
  final int? divisions;
  final String Function(double) display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          SizedBox(width: 84, child: Text(label, style: text.bodyMedium)),
          Expanded(
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              display(value),
              textAlign: TextAlign.end,
              style: text.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of palette swatches (the picked ones are ringed).
class _Swatches extends StatelessWidget {
  const _Swatches({required this.c, required this.onPick});

  final px.ArtSwatches c;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final picked = c.selected();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.label, style: text.labelLarge),
          if (c.note != null) Text(c.note!, style: text.bodySmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final col in c.colors)
                Semantics(
                  button: true,
                  selected: picked.contains(col),
                  label: px.hexOf(col),
                  child: GestureDetector(
                    onTap: () => onPick(col),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(col),
                        border: Border.all(
                          color: picked.contains(col)
                              ? scheme.primary
                              : scheme.outlineVariant,
                          width: picked.contains(col) ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
