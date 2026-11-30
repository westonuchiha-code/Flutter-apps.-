import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart';

/// Draws the brush-art settings pixel_kit describes ([ArtSettings.controls])
/// as sliders, switches and chips. [onChange] runs after a value is set, so
/// the owner can redraw (settings are not undo steps).
class ArtControls extends StatelessWidget {
  const ArtControls({
    super.key,
    required this.controls,
    required this.onChange,
  });

  final List<ArtControl> controls;
  final void Function(void Function() set) onChange;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in controls)
          switch (c) {
            ArtSlider() => SizedBox(
              height: 40,
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      c.label,
                      style: text.bodyMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: c.get().clamp(c.min, c.max),
                      min: c.min,
                      max: c.max,
                      divisions: c.divisions,
                      onChanged: (v) => onChange(() => c.set(v)),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      c.unit.show(c.get()),
                      textAlign: TextAlign.end,
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            ArtSwitch() => SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(c.label),
              subtitle: c.subtitle == null ? null : Text(c.subtitle!),
              value: c.get(),
              onChanged: (v) => onChange(() => c.set(v)),
            ),
            ArtChoice() => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (c.label != null) Text(c.label!, style: text.labelLarge),
                  for (var i = 0; i < c.options.length; i++)
                    ChoiceChip(
                      label: Text(c.options[i]),
                      visualDensity: VisualDensity.compact,
                      selected: c.get() == i,
                      onSelected: (_) => onChange(() => c.set(i)),
                    ),
                ],
              ),
            ),
            ArtNote() => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(c.text, style: text.bodySmall),
            ),
          },
      ],
    );
  }
}
