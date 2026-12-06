import 'package:character_kit/facet.dart' show Colorway;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart' show PadKind;

import 'catalog.dart';
import 'theme.dart';

/// A focus node that a controller's left and right adjust (a slider).
class AdjustNode extends FocusNode {
  AdjustNode({super.debugLabel});
  void Function(int direction)? onAdjust;
}

/// A choosable cell: a picture (or anything) over a label; orange when
/// chosen, cyan when the cursor is on it.
class OptionTile extends StatefulWidget {
  const OptionTile({
    super.key,
    required this.selected,
    required this.onTap,
    required this.label,
    required this.child,
    this.width = 92,
    this.height,
    this.tooltip,
    this.onPreview,
  });
  final bool selected;
  final VoidCallback onTap;

  /// Told when the cursor or the mouse comes onto it (true) and leaves.
  final ValueChanged<bool>? onPreview;
  final String label;
  final Widget child;
  final double width;
  final double? height;
  final String? tooltip;

  @override
  State<OptionTile> createState() => _OptionTileState();
}

class _OptionTileState extends State<OptionTile> {
  bool _focused = false, _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final edge = _focused
        ? Cc.cyan
        : sel
        ? Cc.orange
        : _hover
        ? Cc.dim
        : Cc.line;
    final tile = SizedBox(
      width: widget.width,
      height: widget.height,
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (f) {
          setState(() => _focused = f);
          widget.onPreview?.call(f);
        },
        onHover: (h) {
          setState(() => _hover = h);
          widget.onPreview?.call(h);
        },
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sel
                  ? const [Color(0xFF3A3990), Cc.panelHi]
                  : const [Color(0xFF232262), Cc.night],
            ),
            border: Border.all(color: edge, width: _focused || sel ? 3 : 1.5),
            boxShadow: [
              if (sel || _focused)
                BoxShadow(color: edge.withValues(alpha: 0.5), blurRadius: 10),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(aspectRatio: 1, child: ClipRect(child: widget.child)),
              Container(
                width: double.infinity,
                color: sel ? Cc.orange : Colors.transparent,
                padding: const EdgeInsets.fromLTRB(3, 2, 3, 3),
                // Small tiles get two lines, so names aren't cut short.
                height: widget.width < 80 ? 31 : null,
                alignment: Alignment.center,
                child: Text(
                  widget.label,
                  maxLines: widget.width < 80 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Cc.label(
                    11,
                    color: sel ? Cc.ink : Cc.text,
                  ).copyWith(height: 1.05),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final tip = widget.tooltip;
    return tip == null ? tile : Tooltip(message: tip, child: tile);
  }
}

/// "‹ Label: value ›": steps through a list with the arrows, the
/// keyboard's left and right, or a controller's.
class StepperRow extends StatefulWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.onStep,
    this.position,
  });
  final String label, value;
  final String? position;
  final ValueChanged<int> onStep;

  @override
  State<StepperRow> createState() => _StepperRowState();
}

class _StepperRowState extends State<StepperRow> {
  final _node = AdjustNode(debugLabel: 'stepper');
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node.onAdjust = (d) => widget.onStep(d);
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  Widget _arrow(IconData icon, int dir) => InkWell(
    canRequestFocus: false,
    onTap: () => widget.onStep(dir),
    child: Container(
      width: fingerSize,
      height: fingerSize,
      color: Cc.orange,
      child: Icon(icon, color: Cc.ink, size: 30),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final compact = compactUi(context);
    return Focus(
      focusNode: _node,
      onFocusChange: (f) => setState(() => _focused = f),
      onKeyEvent: (node, e) {
        if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
          widget.onStep(-1);
          return KeyEventResult.handled;
        }
        if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
          widget.onStep(1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        decoration: BoxDecoration(
          color: _focused ? const Color(0xFF232262) : Cc.ink,
          border: Border.all(
            color: _focused ? Cc.cyan : Cc.line,
            width: _focused ? 3 : 1.5,
          ),
        ),
        child: Row(
          children: [
            _arrow(Icons.arrow_left, -1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                // (Small screens: the name over the value, a size down.)
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: compact
                            ? '${widget.label}\n'
                            : '${widget.label}   ',
                        style: Cc.label(compact ? 12 : 17, color: Cc.dim),
                      ),
                      TextSpan(
                        text: widget.value,
                        style: compact
                            ? Cc.head(15).copyWith(height: 1.05)
                            : Cc.head(21),
                      ),
                    ],
                  ),
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            if (widget.position != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  widget.position!,
                  style: Cc.small(compact ? 12 : 15, color: Cc.dim),
                ),
              ),
            _arrow(Icons.arrow_right, 1),
          ],
        ),
      ),
    );
  }
}

/// Ready-made colourings as chips with their colours in them.
class ColorwayChips extends StatelessWidget {
  const ColorwayChips({
    super.key,
    required this.colorways,
    required this.isOn,
    required this.onPick,
  });
  final List<Colorway> colorways;
  final bool Function(Colorway c) isOn;
  final ValueChanged<Colorway> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final c in colorways)
        _Chip(
          label: c.name,
          selected: isOn(c),
          onTap: () => onPick(c),
          colors: c.colors.values.take(4).toList(),
        ),
    ],
  );
}

/// A row of small text choices (styles without pictures, finishes).
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
  });
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (v, label) in options)
        _Chip(label: label, selected: v == selected, onTap: () => onSelect(v)),
    ],
  );
}

class _Chip extends StatefulWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colors = const [],
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final List<int> colors;

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final finger = fingerUi(context);
    return InkWell(
      onTap: widget.onTap,
      onFocusChange: (f) => setState(() => _focused = f),
      focusColor: Colors.transparent,
      child: Container(
        constraints: finger
            ? const BoxConstraints(minHeight: fingerSize, minWidth: fingerSize)
            : null,
        padding: EdgeInsets.symmetric(
          horizontal: finger ? 12 : 10,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: sel ? Cc.orange : Cc.night,
          border: Border.all(
            color: _focused ? Cc.cyan : (sel ? Cc.orange : Cc.line),
            width: _focused ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final c in widget.colors)
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: Color(c),
                  border: Border.all(color: Cc.bevelLo),
                ),
              ),
            if (widget.colors.isNotEmpty) const SizedBox(width: 3),
            Flexible(
              child: Text(
                widget.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Cc.label(12, color: sel ? Cc.ink : Cc.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A colour channel's swatches: the [palette], an "auto" swatch if
/// [allowNone], and a custom colour picker.
class SwatchRow extends StatelessWidget {
  const SwatchRow({
    super.key,
    required this.value,
    required this.palette,
    required this.onPick,
    this.allowNone = false,
    this.noneLabel = 'Auto',
    this.names = const {},
    this.alsoKnown = const [],
  });
  final int? value;
  final List<int> palette;

  /// Colours offered elsewhere on the page (another row): not "custom".
  final List<int> alsoKnown;
  final ValueChanged<int?> onPick;
  final bool allowNone;
  final String noneLabel;

  /// Names of colours in [palette], for their tooltips.
  final Map<int, String> names;

  @override
  Widget build(BuildContext context) {
    final custom =
        value != null && !palette.contains(value) && !alsoKnown.contains(value);
    final finger = fingerUi(context);
    final size = finger ? fingerSize : 30.0;
    return SizedBox(
      height: size + 8,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _Spaced(
          gap: finger ? 0 : 5,
          children: [
            _Swatch(
              color: custom ? value : null,
              selected: custom,
              custom: true,
              tooltip: 'Custom colour…',
              size: size,
              onTap: () async {
                final c = await pickColor(context, value ?? 0xFFFF7A1A);
                if (c != null) onPick(c);
              },
            ),
            if (allowNone)
              _Swatch(
                color: null,
                selected: value == null,
                tooltip: noneLabel,
                size: size,
                onTap: () => onPick(null),
              ),
            for (final c in palette)
              _Swatch(
                color: c,
                selected: c == value,
                tooltip: names[c],
                size: size,
                onTap: () => onPick(c),
              ),
          ],
        ),
      ),
    );
  }
}

/// A row with [gap] between its children.
class _Spaced extends StatelessWidget {
  const _Spaced({required this.gap, required this.children});
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, c) in children.indexed) ...[
        if (i > 0) SizedBox(width: gap),
        c,
      ],
    ],
  );
}

/// Whether the screen is small (the Retroid, a phone).
bool compactUi(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width < 760 || s.height < 520;
}

/// Tells the widgets below whether fingers are in use.
class TouchUi extends InheritedWidget {
  const TouchUi({
    super.key,
    required this.touch,
    this.pad,
    required super.child,
  });
  final bool touch;

  /// The controller in use, if one is.
  final PadKind? pad;

  @override
  bool updateShouldNotify(TouchUi oldWidget) =>
      touch != oldWidget.touch || pad != oldWidget.pad;
}

/// The controller the creator is being driven with (null: keys, fingers).
PadKind? padUi(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<TouchUi>()?.pad;

/// The least a thing to tap may measure, each way, for a finger.
const double fingerSize = 48;

/// Whether things to tap must be finger sized: on small screens (a
/// phone, the Retroid: both are touched) and wherever fingers are in use.
bool fingerUi(BuildContext context) =>
    compactUi(context) ||
    (context.dependOnInheritedWidgetOfExactType<TouchUi>()?.touch ?? false);

class _Swatch extends StatefulWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.custom = false,
    this.tooltip,
    this.size = 30,
  });
  final double size;
  final int? color;
  final bool selected, custom;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  State<_Swatch> createState() => _SwatchState();
}

class _SwatchState extends State<_Swatch> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final edge = _focused
        ? Cc.cyan
        : widget.selected
        ? Cc.amber
        : Cc.line;
    final box = InkWell(
      onTap: widget.onTap,
      onFocusChange: (f) => setState(() => _focused = f),
      focusColor: Colors.transparent,
      child: Container(
        width: widget.size,
        height: widget.size,
        // A finger-sized swatch keeps a gap inside its own square.
        margin: EdgeInsets.all(widget.size >= fingerSize ? 3 : 0),
        decoration: BoxDecoration(
          color: c == null ? Cc.night : Color(c),
          border: Border.all(
            color: edge,
            width: _focused || widget.selected ? 3 : 1,
          ),
        ),
        child: c != null && !widget.custom
            ? null
            : Icon(
                widget.custom ? Icons.colorize : Icons.auto_awesome,
                size: widget.size >= fingerSize ? 20 : 15,
                color: c == null ? Cc.dim : _ink(c),
              ),
      ),
    );
    final tip = widget.tooltip;
    return tip == null ? box : Tooltip(message: tip, child: box);
  }
}

Color _ink(int c) {
  final (_, _, v) = toHsv(c);
  return v > 0.6 ? Cc.ink : Cc.text;
}

/// A labelled slider (the value shown as a percentage of [mid]).
class SliderRow extends StatefulWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.format,
  });
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final String Function(double v)? format;

  @override
  State<SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<SliderRow> {
  final _node = AdjustNode(debugLabel: 'slider');

  @override
  void initState() {
    super.initState();
    _node.onAdjust = (dir) {
      final step = (widget.max - widget.min) / 20;
      widget.onChanged(
        (widget.value + dir * step).clamp(widget.min, widget.max),
      );
    };
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value.clamp(widget.min, widget.max);
    return Row(
      children: [
        SizedBox(
          width: compactUi(context) ? 66 : 82,
          child: Text(
            widget.label,
            style: Cc.label(12, color: Cc.dim),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          child: Slider(
            focusNode: _node,
            value: v,
            min: widget.min,
            max: widget.max,
            onChanged: widget.onChanged,
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            widget.format?.call(v) ?? v.toStringAsFixed(2),
            textAlign: TextAlign.right,
            style: Cc.small(12),
          ),
        ),
      ],
    );
  }
}

/// A labelled on/off switch.
class ToggleRow extends StatefulWidget {
  const ToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
  });
  final String label;

  /// A line under the label saying what it does.
  final String? note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<ToggleRow> createState() => _ToggleRowState();
}

class _ToggleRowState extends State<ToggleRow> {
  bool _focused = false;

  // The whole row is one target (A toggles it): a switch alone at the
  // right edge was out of the d-pad's reach from the sliders above.
  @override
  Widget build(BuildContext context) {
    final compact = compactUi(context);
    return InkWell(
      onTap: () => widget.onChanged(!widget.value),
      onFocusChange: (f) => setState(() => _focused = f),
      focusColor: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? fingerSize : 56),
        decoration: BoxDecoration(
          color: _focused ? const Color(0xFF232262) : Colors.transparent,
          border: Border.all(
            color: _focused ? Cc.cyan : Colors.transparent,
            width: 3,
          ),
        ),
        padding: const EdgeInsets.only(left: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.label, style: Cc.label(compact ? 14 : 19)),
                  if (widget.note != null)
                    Text(
                      widget.note!,
                      style: Cc.label(compact ? 12 : 16, color: Cc.dim),
                    ),
                ],
              ),
            ),
            ExcludeFocus(
              child: Switch(
                value: widget.value,
                onChanged: widget.onChanged,
                activeThumbColor: Cc.amber,
                activeTrackColor: Cc.orange,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small heading over a group of choices.
class SubLabel extends StatelessWidget {
  const SubLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 10, 0, 6),
    child: Text(text, style: Cc.label(12, color: Cc.dim)),
  );
}

/// Asks for a colour (hue, saturation and brightness sliders, or a hex
/// code), starting from [start].
Future<int?> pickColor(BuildContext context, int start) => showDialog<int>(
  context: context,
  builder: (_) => Theme(data: Cc.theme(), child: _ColorDialog(start)),
);

class _ColorDialog extends StatefulWidget {
  const _ColorDialog(this.start);
  final int start;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late double h, s, v;
  late final TextEditingController _hex;

  @override
  void initState() {
    super.initState();
    final (h0, s0, v0) = toHsv(widget.start);
    h = h0;
    s = s0;
    v = v0;
    _hex = TextEditingController(text: _hexOf(widget.start));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  int get color => fromHsv(h, s, v);
  static String _hexOf(int c) =>
      (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  void _set(void Function() f) {
    setState(f);
    _hex.text = _hexOf(color);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('CUSTOM COLOUR', style: Cc.head(22)),
    content: SizedBox(
      width: 320,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: Color(color),
                border: Border.all(color: Cc.line),
              ),
            ),
            const SizedBox(height: 8),
            SliderRow(
              label: 'Hue',
              value: h,
              min: 0,
              max: 359.9,
              format: (x) => '${x.round()}°',
              onChanged: (x) => _set(() => h = x),
            ),
            SliderRow(
              label: 'Colour',
              value: s,
              min: 0,
              max: 1,
              format: (x) => '${(x * 100).round()}%',
              onChanged: (x) => _set(() => s = x),
            ),
            SliderRow(
              label: 'Brightness',
              value: v,
              min: 0,
              max: 1,
              format: (x) => '${(x * 100).round()}%',
              onChanged: (x) => _set(() => v = x),
            ),
            TextField(
              controller: _hex,
              decoration: const InputDecoration(
                labelText: 'Hex',
                prefixText: '#',
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (t) {
                if (t.length == 6) {
                  final c = 0xFF000000 | int.parse(t, radix: 16);
                  final (h1, s1, v1) = toHsv(c);
                  setState(() {
                    h = h1;
                    s = s1;
                    v = v1;
                  });
                }
              },
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, color),
        child: const Text('Use colour'),
      ),
    ],
  );
}

/// A horizontal scroller whose cut-off ends fade out, so half a tab or
/// half a word at the edge ("ROWS" of "BROWS") isn't read as a whole one
/// and it's plain there is more. [child] is the scroll view; the ends
/// are read from its scroll notifications.
class EdgeFade extends StatefulWidget {
  const EdgeFade({super.key, required this.child, this.width = 28});
  final Widget child;
  final double width;

  @override
  State<EdgeFade> createState() => _EdgeFadeState();
}

class _EdgeFadeState extends State<EdgeFade> {
  bool _left = false, _right = false;

  bool _metrics(ScrollMetrics m) {
    if (m.axis != Axis.horizontal || !m.hasContentDimensions) return false;
    final l = m.pixels > m.minScrollExtent + 0.5;
    final r = m.pixels < m.maxScrollExtent - 0.5;
    if (l != _left || r != _right) {
      setState(() {
        _left = l;
        _right = r;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    const on = Color(0xFF000000), off = Color(0x00000000);
    // (Always a mask, opaque without fades: the scroller keeps its place
    // in the tree, and so its scroll.)
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _metrics(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => n.depth == 0 && _metrics(n.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) {
            final f = r.width > widget.width * 3 ? widget.width / r.width : 0.0;
            return LinearGradient(
              colors: [_left ? off : on, on, on, _right ? off : on],
              stops: [0, f, 1 - f, 1],
            ).createShader(r);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
