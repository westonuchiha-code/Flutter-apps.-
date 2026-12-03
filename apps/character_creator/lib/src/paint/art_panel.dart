import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

import '../theme.dart';
import '../widgets.dart';
import 'paint_editor.dart';

/// The settings of the brush-art tool in use: pixel_kit's own list
/// ([px.ArtSettings.controls]), so the panel has what Pixel Forge's and
/// Comic Maker's have. (A copy of Pixel Forge's panel, in the creator's
/// clothes: apps don't import each other.)
class PaintArtPanel extends StatelessWidget {
  const PaintArtPanel({super.key, required this.e, this.steppers = false});
  final PaintEditor e;

  /// Sliders as ◀ ▶ rows (a controller's d-pad can step those).
  final bool steppers;

  @override
  Widget build(BuildContext context) {
    final at = e.tool.art;
    if (at == null) return const SizedBox.shrink();

    Widget tile(px.ArtControl c) => switch (c) {
      px.ArtSlider() when steppers => _Full(
        StepperRow(
          label: c.label,
          value: c.unit.show(c.get().clamp(c.min, c.max)),
          onStep: (d) => e.setArt(
            () => c.set(
              (c.get() + d * (c.max - c.min) / (c.divisions ?? 20)).clamp(
                c.min,
                c.max,
              ),
            ),
          ),
        ),
      ),
      px.ArtSlider() => _SliderRow(
        label: c.label,
        value: c.get().clamp(c.min, c.max),
        min: c.min,
        max: c.max,
        divisions: c.divisions,
        display: c.unit.show,
        onChanged: (v) => e.setArt(() => c.set(v)),
      ),
      px.ArtSwitch() => _Full(
        MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.label, style: Cc.label(13)),
                    if (c.subtitle != null)
                      Text(c.subtitle!, style: Cc.label(11, color: Cc.dim)),
                  ],
                ),
              ),
              Switch(
                value: c.get(),
                onChanged: (v) => e.setArt(() => c.set(v)),
              ),
            ],
          ),
        ),
      ),
      px.ArtChoice() => _Full(
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (c.label != null)
              Text(c.label!, style: Cc.label(13, color: Cc.dim)),
            for (var i = 0; i < c.options.length; i++)
              ChoiceChip(
                label: Text(c.options[i]),
                visualDensity: VisualDensity.compact,
                selected: c.get() == i,
                onSelected: (_) => e.setArt(() => c.set(i)),
              ),
          ],
        ),
      ),
      px.ArtNote() => _Full(Text(c.text, style: Cc.label(12, color: Cc.dim))),
      px.ArtSwatches() => _Full(
        _Swatches(c: c, onPick: (v) => e.setArt(() => c.pick(v))),
      ),
    };

    final tiles = <Widget>[
      for (final c in e.art.controls(at, palette: e.palette.colors)) tile(c),
      if (at.fillsArea)
        _Full(
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.select_all, size: 18),
              label: const Text('Fill the whole page'),
              onPressed: e.fillAll,
            ),
          ),
        ),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 560 ? 2 : 1;
        final w = (box.maxWidth - (cols - 1) * 16) / cols;
        return Wrap(
          spacing: 16,
          children: [
            for (final c in tiles)
              SizedBox(width: c is _Full ? box.maxWidth : w, child: c),
          ],
        );
      },
    );
  }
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
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: Row(
      children: [
        SizedBox(width: 84, child: Text(label, style: Cc.label(13))),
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
            style: Cc.label(12, color: Cc.dim),
          ),
        ),
      ],
    ),
  );
}

/// A row of palette swatches (the picked ones are ringed).
class _Swatches extends StatelessWidget {
  const _Swatches({required this.c, required this.onPick});
  final px.ArtSwatches c;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final picked = c.selected();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.label, style: Cc.label(13)),
          if (c.note != null) Text(c.note!, style: Cc.label(11, color: Cc.dim)),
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
                  child: InkWell(
                    onTap: () => onPick(col),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(col),
                        border: Border.all(
                          color: picked.contains(col) ? Cc.amber : Cc.line,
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
