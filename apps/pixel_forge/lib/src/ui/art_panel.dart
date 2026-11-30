import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

import '../editor.dart';

/// Sliders and switches for the current brush-art tool. Works as a side
/// panel (one column) and in a bottom sheet (two columns when wide enough).
class ArtPanel extends StatelessWidget {
  const ArtPanel({super.key, required this.e});

  final Editor e;

  static const _turns = ['0°', '90°', '180°', '270°', 'Random'];

  @override
  Widget build(BuildContext context) {
    final a = e.art;
    final t = e.tool;
    final text = Theme.of(context).textTheme;

    Widget slider(
      String label,
      double value,
      double min,
      double max,
      void Function(double) set, {
      int? divisions,
      String Function(double)? show,
    }) => _SliderRow(
      label: label,
      value: value.clamp(min, max),
      min: min,
      max: max,
      divisions: divisions,
      display: show ?? (v) => '${(v * 100).round()}%',
      onChanged: (v) => e.setArt((_) => set(v)),
    );

    Widget intSlider(
      String label,
      int value,
      int min,
      int max,
      void Function(int) set, {
      String unit = ' px',
    }) => slider(
      label,
      value.toDouble(),
      min.toDouble(),
      max.toDouble(),
      (v) => set(v.round()),
      divisions: max - min,
      show: (v) => '${v.round()}$unit',
    );

    final echoTiles = <Widget>[
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Echo line'),
        subtitle: const Text('A second line beside it, in the second colour'),
        value: a.echo,
        onChanged: (v) => e.setArt((s) => s.echo = v),
      ),
      if (a.echo || t == Tool.echo) ...[
        intSlider('Echo across', a.echoDx, -8, 8, (v) => a.echoDx = v),
        intSlider('Echo down', a.echoDy, -8, 8, (v) => a.echoDy = v),
      ],
    ];

    final tiles = switch (t) {
      Tool.brush => <Widget>[
        intSlider('Width', a.width, 1, 24, (v) => a.width = v),
        slider('Wobble', a.wobble, 0, 1, (v) => a.wobble = v),
        slider('Dry edge', a.dry, 0, 1, (v) => a.dry = v),
        slider('Taper', a.taper, 0, 1, (v) => a.taper = v),
        ...echoTiles,
      ],
      Tool.echo => <Widget>[
        Text(
          'Tap a line to copy it beside itself in the second colour '
          '(under the art). Tap empty paper to echo everything on the layer '
          '(or in the selection).',
          style: text.bodySmall,
        ),
        intSlider('Echo across', a.echoDx, -8, 8, (v) => a.echoDx = v),
        intSlider('Echo down', a.echoDy, -8, 8, (v) => a.echoDy = v),
      ],
      Tool.hatch => <Widget>[
        slider(
          'Angle',
          a.hatchAngle,
          0,
          180,
          (v) => a.hatchAngle = v.roundToDouble(),
          divisions: 36,
          show: (v) => '${v.round()}°',
        ),
        slider('Density', a.hatchDensity, 0, 1, (v) => a.hatchDensity = v),
        slider('Roughness', a.hatchRough, 0, 1, (v) => a.hatchRough = v),
        intSlider('Line width', a.hatchThick, 1, 4, (v) => a.hatchThick = v),
        intSlider('Brush size', a.areaSize, 2, 32, (v) => a.areaSize = v),
        _onFilled(a),
        _fillButton(Icons.select_all, 'Hatch the selection'),
      ],
      Tool.crayon => <Widget>[
        slider('Density', a.crayonDensity, 0, 1, (v) => a.crayonDensity = v),
        slider('Grain', a.crayonGrain, 0, 1, (v) => a.crayonGrain = v),
        intSlider('Brush size', a.areaSize, 2, 32, (v) => a.areaSize = v),
        _onFilled(a),
        _fillButton(Icons.select_all, 'Crayon the selection'),
      ],
      Tool.stamp => <Widget>[
        _Full(
          Wrap(
            spacing: 6,
            runSpacing: 0,
            children: [
              for (final k in px.DoodleKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  visualDensity: VisualDensity.compact,
                  selected: a.stamp == k,
                  onSelected: (_) => e.setArt((s) => s.stamp = k),
                ),
            ],
          ),
        ),
        intSlider(
          'Size',
          a.stampScale,
          1,
          8,
          (v) => a.stampScale = v,
          unit: '×',
        ),
        slider('Loose hand', a.stampLoose, 0, 1, (v) => a.stampLoose = v),
        _Full(
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Turn', style: text.labelLarge),
              for (var i = 0; i < _turns.length; i++)
                ChoiceChip(
                  label: Text(_turns[i]),
                  visualDensity: VisualDensity.compact,
                  selected: a.stampTurn == i,
                  onSelected: (_) => e.setArt((s) => s.stampTurn = i),
                ),
            ],
          ),
        ),
        ...echoTiles,
      ],
      _ => const <Widget>[],
    };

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

  Widget _onFilled(ArtSettings a) => SwitchListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: const Text('Only on coloured pixels'),
    value: a.onFilled,
    onChanged: (v) => e.setArt((s) => s.onFilled = v),
  );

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
