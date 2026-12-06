/// The Paint page: paint a picture of your own (a deck graphic, a tee
/// print) on a template the real size of its texture, with the model
/// beside it changing as you paint. Fingers, a mouse or a controller.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:app_shell/app_shell.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

import '../pad_core.dart';
import '../theme.dart';
import '../widgets.dart';
import 'art_panel.dart';
import 'paint_editor.dart';

/// What is painted on: the page's size, which of it shows on the thing
/// ([on]), the colour under the paint, and what to mark on it.
class PaintTemplate {
  const PaintTemplate({
    required this.width,
    required this.height,
    required this.on,
    required this.base,
    this.dots = const [],
    this.boxes = const [],
    this.boxLabel = '',
    this.note = '',
    this.sideways = false,
  });
  final int width, height;
  final bool Function(int x, int y) on;
  final int base;

  /// Small things that go through the picture (truck bolts), in pixels.
  final List<(double, double)> dots;

  /// Areas something covers (the trucks): left, top, right, bottom.
  final List<(double, double, double, double)> boxes;
  final String boxLabel, note;

  /// Whether the page may lie on its side on a wide screen (a deck: its
  /// nose to the right).
  final bool sideways;
}

/// The Paint page. Pops with the painting (a [px.PaintedArt]) when it is
/// used, or null when it is left.
class PaintPage extends StatefulWidget {
  const PaintPage({
    super.key,
    required this.title,
    required this.template,
    required this.preview,
    required this.onChanged,
    this.initial,
    this.saveName = 'Painting',
    this.tags = const [],
    this.padKind,
  });
  final String title;
  final PaintTemplate template;

  /// The model wearing the painting (it follows [onChanged]).
  final Widget preview;

  /// Told as the picture changes (a moment after each change).
  final ValueChanged<px.PaintedArt> onChanged;
  final px.PaintedArt? initial;

  /// What a copy saved to the Asset Locker is called, and its tags.
  final String saveName;
  final List<String> tags;

  /// Whose symbols the hints show (screenshots); null: the pad in use.
  final PadKind? padKind;

  @override
  State<PaintPage> createState() => PaintPageState();
}

class PaintPageState extends State<PaintPage> {
  late final PaintEditor e;
  InputMode mode = InputMode.touch;
  Timer? _debounce;
  int _sent = 0;
  int? _pointer;

  PaintTemplate get t => widget.template;

  @override
  void initState() {
    super.initState();
    final first = widget.initial;
    e = PaintEditor(
      t.width,
      t.height,
      pixels: first?.resized(t.width, t.height, stretch: true).pixels,
    )..addListener(_edited);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    e
      ..removeListener(_edited)
      ..dispose();
    super.dispose();
  }

  void _edited() {
    if (e.revision == _sent) return;
    _debounce ??= Timer(const Duration(milliseconds: 90), () {
      _debounce = null;
      if (!mounted) return;
      _sent = e.revision;
      widget.onChanged(e.toArt());
    });
  }

  void _setMode(InputMode m) {
    if (m != mode && mounted) setState(() => mode = m);
  }

  // ---- leaving

  void _use() {
    e.strokeEnd();
    Navigator.of(context).pop(e.toArt());
  }

  Future<void> _leave() async {
    e.strokeEnd();
    if (!e.dirty) {
      Navigator.of(context).pop();
      return;
    }
    final keep = await showDialog<bool>(
      context: context,
      builder: (context) => PadFocus(
        child: AlertDialog(
          title: Text('LEAVE THE PAINTING?', style: Cc.head(20)),
          content: Text(
            'Use it, or go back without it.',
            style: Cc.label(14, color: Cc.dim),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep painting'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Leave without it'),
            ),
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Use it'),
            ),
          ],
        ),
      ),
    );
    if (keep == null || !mounted) return;
    Navigator.of(context).pop(keep ? e.toArt() : null);
  }

  // ---- the Asset Locker

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Saves a copy as a Pixel Forge sprite.
  Future<void> saveToLocker() async {
    final locker = Shell.of(context).locker;
    if (!locker.ready && !await locker.connect()) return;
    final sprite = e.toArt().toSprite();
    final longest = math.max(sprite.width, sprite.height);
    await locker.save(
      type: AssetType.sprite,
      name: widget.saveName,
      bytes: utf8.encode(jsonEncode(sprite.toJson())),
      extension: 'json',
      thumbnail: px.spriteToPng(
        sprite,
        scale: (128 / longest).floor().clamp(1, 16),
      ),
      tags: ['character creator', ...widget.tags],
      extra: {
        'kind': px.Sprite.kind,
        'width': sprite.width,
        'height': sprite.height,
        'layers': 1,
        'frames': 1,
      },
    );
    _snack('Saved "${widget.saveName}" (Asset Locker: Sprites)');
  }

  /// Puts a Locker sprite or picture on the page (fitted to it).
  Future<void> loadFromLocker() async {
    final locker = Shell.of(context).locker;
    if (!locker.ready && !await locker.connect()) return;
    if (!mounted) return;
    final info = await pickFromLocker(
      context,
      locker,
      types: const [AssetType.sprite, AssetType.picture],
    );
    if (info == null) return;
    final bytes = await locker.read(info);
    final art = bytes == null ? null : artFromBytes(bytes, info.extension);
    if (art == null) {
      _snack('"${info.name}" is not a picture');
      return;
    }
    e.place(art);
  }

  // ---- the controller

  bool _sideways = false;

  void onPad(PadButton b) {
    _setMode(InputMode.pad);
    switch (b) {
      case PadButton.up:
        _sideways ? e.moveCursor(-1, 0) : e.moveCursor(0, -1);
      case PadButton.down:
        _sideways ? e.moveCursor(1, 0) : e.moveCursor(0, 1);
      case PadButton.left:
        _sideways ? e.moveCursor(0, 1) : e.moveCursor(-1, 0);
      case PadButton.right:
        _sideways ? e.moveCursor(0, -1) : e.moveCursor(1, 0);
      case PadButton.south:
        e.strokeStart(e.cx, e.cy);
      case PadButton.east:
        _leave();
      case PadButton.north:
        openTools();
      case PadButton.west:
        e.undo();
      case PadButton.select:
        e.redo();
      case PadButton.l2:
        e.bumpSize(-1);
      case PadButton.r2:
        e.bumpSize(1);
      case PadButton.l1:
        _stepColor(-1);
      case PadButton.r1:
        _stepColor(1);
      case PadButton.r3:
        e.tool = e.tool == PaintTool.picker
            ? PaintTool.pencil
            : PaintTool.picker;
      case PadButton.start:
        _use();
      case PadButton.l3:
        break;
    }
  }

  void onPadRelease(PadButton b) {
    if (b == PadButton.south) e.strokeEnd();
  }

  void _stepColor(int d) {
    final c = e.palette.colors;
    if (c.isEmpty) return;
    final i = c.indexOf(e.color);
    e.setColor(c[((i < 0 ? 0 : i + d) % c.length + c.length) % c.length]);
  }

  /// The tools sheet: every tool, its settings, palettes, the Locker.
  Future<void> openTools() async {
    e.strokeEnd();
    final act = await showDialog<String>(
      context: context,
      builder: (context) => PadFocus(
        child: _ToolsSheet(e: e, steppers: mode == InputMode.pad),
      ),
    );
    if (!mounted) return;
    switch (act) {
      case 'save':
        await saveToLocker();
      case 'load':
        await loadFromLocker();
      case 'clear':
        e.clear();
    }
  }

  // ---- widgets

  @override
  Widget build(BuildContext context) => Theme(
    data: Cc.theme(),
    child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): e.undo,
          const SingleActivator(LogicalKeyboardKey.keyY, control: true): e.redo,
          const SingleActivator(LogicalKeyboardKey.escape): _leave,
        },
        child: Focus(
          autofocus: true,
          child: Listener(
            onPointerDown: (ev) => _setMode(
              ev.kind == PointerDeviceKind.mouse
                  ? InputMode.keys
                  : InputMode.touch,
            ),
            child: PadListener(
              onButton: onPad,
              onRelease: onPadRelease,
              child: Scaffold(
                backgroundColor: Cc.night,
                body: SafeArea(
                  child: ListenableBuilder(
                    listenable: e,
                    builder: (context, _) => LayoutBuilder(builder: _layout),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _layout(BuildContext context, BoxConstraints box) {
    final wide = box.maxWidth > box.maxHeight;
    final small = box.maxHeight < 480 || box.maxWidth < 480;
    _sideways = wide && t.sideways;
    final canvas = _canvas();
    final preview = ClipRect(child: widget.preview);
    return Column(
      children: [
        _topBar(small),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: _sideways || !wide && t.width >= t.height
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // (The page lies on its side, or is a wide page on
                      // a tall screen: as tall as it needs, the model
                      // gets the rest.)
                      SizedBox(
                        height: math.min(
                          box.maxHeight * 0.5,
                          (box.maxWidth - 28) *
                                  (_sideways
                                      ? t.width / t.height
                                      : t.height / t.width) +
                              18,
                        ),
                        child: canvas,
                      ),
                      const SizedBox(height: 6),
                      Expanded(child: BevelPanel(child: preview)),
                      if (!_sideways && t.note.isNotEmpty)
                        Text(t.note, style: Cc.label(13, color: Cc.dim)),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: canvas),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: BevelPanel(child: preview)),
                            const SizedBox(height: 6),
                            if (t.note.isNotEmpty)
                              Text(t.note, style: Cc.label(13, color: Cc.dim)),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        _toolStrip(small),
        _paletteStrip(small),
        _legend(),
      ],
    );
  }

  Widget _topBar(bool small) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Row(
      children: [
        _bar(Icons.arrow_back, 'Back', _leave),
        Expanded(
          child: Text(
            widget.title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Cc.head(small ? 16 : 22),
          ),
        ),
        _bar(Icons.undo, 'Undo', e.canUndo ? e.undo : null),
        _bar(Icons.redo, 'Redo', e.canRedo ? e.redo : null),
        if (!small) ...[
          _bar(Icons.folder_open_outlined, 'Load art', loadFromLocker),
          _bar(Icons.save_outlined, 'Save to the Asset Locker', saveToLocker),
        ],
        _bar(Icons.tune, 'Tools and settings', openTools, key: 'paintTools'),
        const SizedBox(width: 4),
        FilledButton.icon(
          key: const Key('paintUse'),
          onPressed: _use,
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Use it'),
        ),
      ],
    ),
  );

  Widget _bar(IconData icon, String tip, VoidCallback? onTap, {String? key}) =>
      IconButton(
        key: key == null ? null : Key(key),
        icon: Icon(icon),
        tooltip: tip,
        color: Cc.text,
        disabledColor: Cc.line,
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      );

  Widget _canvas() => BevelPanel(
    color: Cc.ink,
    padding: const EdgeInsets.all(6),
    child: LayoutBuilder(
      builder: (context, box) {
        final side = _sideways;
        final pw = side ? t.height : t.width, ph = side ? t.width : t.height;
        final s = math.min(box.maxWidth / pw, box.maxHeight / ph);
        final size = Size(pw * s, ph * s);
        (int, int) at(Offset p) {
          final u = p.dx / s, v = p.dy / s;
          return side
              ? (v.floor(), (t.height - u).floor())
              : (u.floor(), v.floor());
        }

        return Center(
          child: Listener(
            key: const Key('paintCanvas'),
            onPointerDown: (ev) {
              if (_pointer != null) {
                // (A second finger: not a stroke after all.)
                e.strokeCancel();
                return;
              }
              _pointer = ev.pointer;
              final (x, y) = at(ev.localPosition);
              e
                ..cx = x.clamp(0, t.width - 1)
                ..cy = y.clamp(0, t.height - 1)
                ..strokeStart(x, y);
            },
            onPointerMove: (ev) {
              if (ev.pointer != _pointer) return;
              final (x, y) = at(ev.localPosition);
              e.strokeMove(x, y);
            },
            onPointerUp: (ev) {
              if (ev.pointer != _pointer) return;
              _pointer = null;
              e.strokeEnd();
            },
            onPointerCancel: (ev) {
              if (ev.pointer != _pointer) return;
              _pointer = null;
              e.strokeCancel();
            },
            child: CustomPaint(
              size: size,
              painter: _PagePainter(
                e,
                t,
                side,
                cursor: mode == InputMode.pad,
                revision: e.revision,
                cx: e.cx,
                cy: e.cy,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _toolStrip(bool small) => SizedBox(
    height: small ? 40 : 48,
    child: Row(
      children: [
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final tool in PaintTool.values)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: _ToolButton(
                    tool: tool,
                    on: e.tool == tool,
                    size: small ? 38 : 46,
                    onTap: () => e.tool = tool,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                tooltip: 'Smaller',
                visualDensity: VisualDensity.compact,
                onPressed: () => e.bumpSize(-1),
              ),
              Text('${e.shownSize}', style: Cc.head(18, color: Cc.amber)),
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: 'Bigger',
                visualDensity: VisualDensity.compact,
                onPressed: () => e.bumpSize(1),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _paletteStrip(bool small) {
    final cell = small ? 30.0 : 36.0;
    return SizedBox(
      height: cell + 8,
      child: Row(
        children: [
          const SizedBox(width: 8),
          Tooltip(
            message: 'Swap the two colours',
            child: InkWell(
              onTap: e.swapColors,
              child: SizedBox(
                width: cell + 10,
                height: cell,
                child: Stack(
                  children: [
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: _chip(e.secondary, cell * 0.62, false),
                    ),
                    _chip(e.color, cell * 0.74, true),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in e.palette.colors)
                  Padding(
                    padding: const EdgeInsets.only(right: 4, top: 4, bottom: 4),
                    child: Semantics(
                      button: true,
                      label: px.hexOf(c),
                      child: InkWell(
                        onTap: () => e.setColor(c),
                        child: _chip(c, cell, c == e.color),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(int c, double size, bool on) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Color(c),
      border: Border.all(color: on ? Cc.amber : Cc.bevelHi, width: on ? 3 : 1),
    ),
  );

  Widget _legend() {
    if (mode != InputMode.pad) return const SizedBox.shrink();
    final kind = widget.padKind ?? PadInput.instance.kind;
    Widget item(List<PadButton> buttons, String what) => Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in buttons)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: PadGlyph(b, kind),
            ),
          const SizedBox(width: 3),
          Text(what, style: Cc.label(14, color: Cc.dim)),
        ],
      ),
    );
    final items = [
      item(const [PadButton.left, PadButton.right], 'Move'),
      item(const [PadButton.south], 'Paint'),
      item(const [PadButton.l2, PadButton.r2], 'Size'),
      item(const [PadButton.l1, PadButton.r1], 'Colour'),
      item(const [PadButton.north], 'Tools'),
      item(const [PadButton.west], 'Undo'),
      item(const [PadButton.select], 'Redo'),
      item(const [PadButton.r3], 'Eyedropper'),
      item(const [PadButton.start], 'Use it'),
      item(const [PadButton.east], 'Back'),
    ];
    // Every prompt in sight (a pad can't scroll them): two lines on a
    // narrow screen, shrunk to fit if they must be.
    Widget line(List<Widget> of) => SizedBox(
      height: 32,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: of),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => Container(
        width: double.infinity,
        color: Cc.bevelLo,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        child: box.maxWidth < 760
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [line(items.sublist(0, 5)), line(items.sublist(5))],
              )
            : line(items),
      ),
    );
  }
}

/// A Locker file as a painting: a Pixel Forge sprite (its first frame)
/// or any picture; null if it is neither.
px.PaintedArt? artFromBytes(List<int> bytes, String extension) {
  try {
    if (extension == 'json') {
      final s = px.Sprite.fromJson(jsonDecode(utf8.decode(bytes)));
      return px.PaintedArt.fromSprite(s);
    }
    final pic = px.decodePicture(Uint8List.fromList(bytes));
    if (pic == null) return null;
    return px.PaintedArt(pic.width, pic.height, pic.pixels);
  } on Object {
    return null;
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tool,
    required this.on,
    required this.onTap,
    this.size = 46,
    this.labelled = false,
  });
  final PaintTool tool;
  final bool on, labelled;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tool.label,
    child: Material(
      color: on ? Cc.orange : Cc.panelHi,
      child: InkWell(
        key: Key('tool-${tool.name}'),
        onTap: onTap,
        focusColor: Cc.cyan.withValues(alpha: 0.45),
        child: SizedBox(
          width: labelled ? 84 : size,
          height: labelled ? 58 : size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(tool.icon, size: 22, color: on ? Cc.ink : Cc.text),
              if (labelled)
                Text(
                  tool.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Cc.label(12, color: on ? Cc.ink : Cc.text),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The sheet Y (or the tune button) opens: tools, the settings of the
/// one in use, palettes, and the Locker.
class _ToolsSheet extends StatelessWidget {
  const _ToolsSheet({required this.e, required this.steppers});
  final PaintEditor e;
  final bool steppers;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Cc.panel,
    insetPadding: const EdgeInsets.all(12),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final pi = paintPalettes.indexOf(e.palette);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Tools'),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final tool in PaintTool.values)
                      _ToolButton(
                        tool: tool,
                        on: e.tool == tool,
                        labelled: true,
                        onTap: () => e.tool = tool,
                      ),
                  ],
                ),
                SectionTitle(e.tool.label),
                if (e.tool.art == null && e.tool.sized)
                  StepperRow(
                    label: 'Size',
                    value: '${e.size} px',
                    onStep: e.bumpSize,
                  ),
                PaintArtPanel(e: e, steppers: steppers),
                ToggleRow(
                  label: 'Mirror left and right',
                  value: e.mirror,
                  onChanged: e.setMirror,
                ),
                const SectionTitle('Palette'),
                StepperRow(
                  label: 'Colours',
                  value: e.palette.name,
                  position: '${pi + 1}/${paintPalettes.length}',
                  onStep: (d) => e.setPalette(
                    paintPalettes[(pi + d + paintPalettes.length) %
                        paintPalettes.length],
                  ),
                ),
                const SectionTitle('Picture'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (id, icon, label) in const [
                      ('load', Icons.folder_open_outlined, 'Load art'),
                      ('save', Icons.save_outlined, 'Save to the Locker'),
                      ('clear', Icons.delete_outline, 'Wipe the page'),
                    ])
                      TextButton.icon(
                        key: Key('paint-$id'),
                        onPressed: () => Navigator.pop(context, id),
                        icon: Icon(icon, size: 18),
                        label: Text(label),
                      ),
                    TextButton.icon(
                      autofocus: true,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Done'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Lets a controller work a dialog: the d-pad moves the cursor (or steps
/// a ◀ ▶ row), south chooses, east closes.
class PadFocus extends StatelessWidget {
  const PadFocus({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => PadListener(
    onButton: (b) {
      final focus = FocusManager.instance.primaryFocus;
      switch (b) {
        case PadButton.left || PadButton.right when focus is AdjustNode:
          focus.onAdjust?.call(b == PadButton.left ? -1 : 1);
        case PadButton.up:
          focus?.focusInDirection(TraversalDirection.up);
        case PadButton.down:
          focus?.focusInDirection(TraversalDirection.down);
        case PadButton.left:
          focus?.focusInDirection(TraversalDirection.left);
        case PadButton.right:
          focus?.focusInDirection(TraversalDirection.right);
        case PadButton.south:
          final c = focus?.context;
          if (c != null) Actions.maybeInvoke(c, const ActivateIntent());
        case PadButton.east || PadButton.north:
          Navigator.of(context).maybePop();
        default:
          break;
      }
    },
    child: child,
  );
}

/// The page as it is seen: the thing's colour where the paint will show,
/// the paint, then the template's marks and the controller's cursor.
class _PagePainter extends CustomPainter {
  _PagePainter(
    this.e,
    this.t,
    this.sideways, {
    required this.cursor,
    required this.revision,
    required this.cx,
    required this.cy,
  });
  final PaintEditor e;
  final PaintTemplate t;
  final bool sideways, cursor;
  final int revision, cx, cy;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / (sideways ? t.height : t.width);
    canvas.save();
    if (sideways) {
      // (Turned a quarter: the top of the page, the nose, to the right.)
      canvas
        ..translate(t.height * s, 0)
        ..rotate(math.pi / 2);
    }
    canvas.scale(s);
    final p = Paint()..isAntiAlias = false;
    final base = Color(t.base | 0xFF000000);
    final off = Color.lerp(Cc.ink, base, 0.16)!;
    for (var y = 0; y < t.height; y++) {
      for (var x = 0; x < t.width; x++) {
        final on = t.on(x, y);
        final c = e.pixels[y * t.width + x];
        final a = c >>> 24;
        var col = on ? base : off;
        if (a > 0) {
          final paint = Color(c | 0xFF000000);
          // (Paint off the thing is shown faint: it will be cut away.)
          col = Color.lerp(col, paint, on ? a / 255 : 0.3)!;
        }
        p.color = col;
        canvas.drawRect(Rect.fromLTWH(x + 0.0, y + 0.0, 1.02, 1.02), p);
      }
    }
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 / s
      ..color = Cc.cyan.withValues(alpha: 0.8);
    for (final (l, tp, r, b) in t.boxes) {
      final rect = Rect.fromLTRB(l, tp, r, b);
      canvas.drawRect(rect, Paint()..color = Cc.ink.withValues(alpha: 0.28));
      _dashed(canvas, rect, mark, 1.2);
    }
    for (final (x, y) in t.dots) {
      canvas.drawCircle(
        Offset(x, y),
        0.8,
        Paint()..color = Cc.ink.withValues(alpha: 0.75),
      );
      canvas.drawCircle(Offset(x, y), 0.8, mark);
    }
    // The outline: an edge wherever the thing stops.
    final edge = Paint()
      ..strokeWidth = 1.5 / s
      ..color = Cc.text.withValues(alpha: 0.85);
    for (var y = 0; y < t.height; y++) {
      for (var x = 0; x < t.width; x++) {
        if (!t.on(x, y)) continue;
        final fx = x + 0.0, fy = y + 0.0;
        if (!_on(x - 1, y)) {
          canvas.drawLine(Offset(fx, fy), Offset(fx, fy + 1), edge);
        }
        if (!_on(x + 1, y)) {
          canvas.drawLine(Offset(fx + 1, fy), Offset(fx + 1, fy + 1), edge);
        }
        if (!_on(x, y - 1)) {
          canvas.drawLine(Offset(fx, fy), Offset(fx + 1, fy), edge);
        }
        if (!_on(x, y + 1)) {
          canvas.drawLine(Offset(fx, fy + 1), Offset(fx + 1, fy + 1), edge);
        }
      }
    }
    if (cursor) {
      final r = Rect.fromLTWH(cx + 0.0, cy + 0.0, 1, 1);
      canvas.drawRect(
        r.inflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 / s
          ..color = Cc.ink,
      );
      canvas.drawRect(
        r.inflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / s
          ..color = Cc.amber,
      );
    }
    canvas.restore();
  }

  bool _on(int x, int y) =>
      x >= 0 && y >= 0 && x < t.width && y < t.height && t.on(x, y);

  void _dashed(Canvas canvas, Rect r, Paint p, double dash) {
    void run(Offset a, Offset b) {
      final len = (b - a).distance;
      for (var d = 0.0; d < len; d += dash * 2) {
        canvas.drawLine(
          a + (b - a) * (d / len),
          a + (b - a) * (math.min(d + dash, len) / len),
          p,
        );
      }
    }

    run(r.topLeft, r.topRight);
    run(r.topRight, r.bottomRight);
    run(r.bottomRight, r.bottomLeft);
    run(r.bottomLeft, r.topLeft);
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.revision != revision ||
      old.cx != cx ||
      old.cy != cy ||
      old.cursor != cursor ||
      old.sideways != sideways ||
      old.t != t;
}
