import 'package:material_ui/material_ui.dart';

import '../layout.dart';

/// A small heading inside the inspector.
class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: t.textTheme.labelLarge?.copyWith(
                color: t.colorScheme.primary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// − value + for whole numbers.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.format,
  });

  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;
  final String Function(int v)? format;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
        IconButton(
          tooltip: 'Less',
          visualDensity: VisualDensity.compact,
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 40,
          child: Text(
            format?.call(value) ?? '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          tooltip: 'More',
          visualDensity: VisualDensity.compact,
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// A row of colour swatches; the chosen one is ringed.
class Swatches extends StatelessWidget {
  const Swatches({
    super.key,
    required this.colors,
    required this.value,
    required this.onChanged,
  });

  final List<int> colors;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ring = cs.primary;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in colors)
          Semantics(
            button: true,
            selected: (c | 0xFF000000) == (value | 0xFF000000),
            label:
                'Colour #${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
            child: InkWell(
              onTap: () => onChanged(c),
              customBorder: const CircleBorder(),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Color(c | 0xFF000000),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: (c | 0xFF000000) == (value | 0xFF000000)
                        ? ring
                        : cs.outline,
                    width: (c | 0xFF000000) == (value | 0xFF000000) ? 3 : 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A tiny drawing of a layout (for the template picker).
class LayoutIcon extends StatelessWidget {
  const LayoutIcon({
    super.key,
    required this.layout,
    required this.width,
    required this.height,
  });
  final LayoutNode layout;
  final int width, height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: width / height,
      child: CustomPaint(
        painter: _LayoutPainter(
          layout,
          width,
          height,
          cs.onSurface,
          cs.surface,
        ),
      ),
    );
  }
}

class _LayoutPainter extends CustomPainter {
  _LayoutPainter(this.layout, this.w, this.h, this.ink, this.paper);
  final LayoutNode layout;
  final int w, h;
  final Color ink, paper;

  @override
  void paint(Canvas canvas, Size size) {
    final g = pageGeometry(layout, w, h, (w < h ? w : h) ~/ 24 + 1);
    final s = size.width / w;
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final fill = Paint()..color = ink.withValues(alpha: 0.18);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final r in g.panels) {
      final rect = Rect.fromLTWH(r.x * s, r.y * s, r.w * s, r.h * s);
      canvas.drawRect(rect, fill);
      canvas.drawRect(rect, line);
    }
  }

  @override
  bool shouldRepaint(_LayoutPainter old) =>
      old.layout != layout || old.ink != ink || old.w != w || old.h != h;
}

/// Colours offered for gutters, borders, fills and text.
const paperColors = [
  0xFFFFFFFF,
  0xFFF4F4F4,
  0xFFFFF4C2,
  0xFFFFE7B0,
  0xFFDDEEFF,
  0xFFE4F6DC,
  0xFFFFD9E2,
  0xFF16161D,
];

const inkColors = [
  0xFF16161D,
  0xFF3A3F66,
  0xFF8A2433,
  0xFF1F5E3A,
  0xFFFFFFFF,
  0xFFFFD23F,
  0xFFE04A4A,
  0xFF40D0E0,
];

const panelColors = [
  0xFFF4F4F4,
  0xFFFFE7B0,
  0xFF9CD0F2,
  0xFF6CC060,
  0xFFE04A4A,
  0xFF3A3F66,
  0xFF1D2340,
  0xFF16161D,
  0xFFFFFFFF,
  0xFFFFD23F,
];

/// Colours offered for painting on panels (when no palette is locked).
const paintColors = [
  0xFF16161D,
  0xFFFFFFFF,
  0xFFE04A4A,
  0xFFFFD23F,
  0xFF6CC060,
  0xFF40D0E0,
  0xFF3A3F66,
  0xFF8A2433,
  0xFFFF77A8,
  0xFFFFA64D,
];
