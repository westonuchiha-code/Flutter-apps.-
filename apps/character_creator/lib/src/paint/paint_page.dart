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
import '../saves.dart' show PickFrame, QuestionOption, questionTitle;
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
        child: SimpleDialog(
          title: questionTitle(context, 'LEAVE THE PAINTING?'),
          children: [
            for (final (v, icon, label) in [
              (true, Icons.check, 'Use it'),
              (false, Icons.logout, 'Leave without it'),
              (null, Icons.brush_outlined, 'Keep painting'),
            ])
              QuestionOption(
                icon: icon,
                label: label,
                autofocus: v == true,
                onPressed: () => Navigator.pop(context, v),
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

  /// The tools menu (Y, or the Tools button): pages the bumpers flip
  /// through. Every tool, the settings of the one in use, the palettes,
  /// and what to do with the picture.
  Future<void> openTools() async {
    e.strokeEnd();
    final pad = mode == InputMode.pad;
    final act = await showDialog<String>(
      context: context,
      builder: (context) => Theme(
        data: Cc.theme(),
        child: ToolsMenu(
          e: e,
          pad: pad ? widget.padKind ?? PadInput.instance.kind : null,
        ),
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
      case 'use':
        _use();
      case 'leave':
        await _leave();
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
    final small = box.maxHeight < 520 || box.maxWidth < 760;
    final pad = mode == InputMode.pad;
    _sideways = wide && t.sideways;
    final canvas = _canvas();
    final preview = ClipRect(child: widget.preview);
    final note = t.note.isEmpty
        ? null
        : Text(t.note, style: Cc.label(small ? 13 : 17, color: Cc.dim));
    // (A TV cuts its edges off: everything stays inside them.)
    final sx = small ? 0.0 : (box.maxWidth * 0.04).clamp(12.0, 64.0);
    final sy = small ? 0.0 : (box.maxHeight * 0.03).clamp(6.0, 28.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(sx, sy, sx, sy),
      child: Column(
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
                            (box.maxWidth - 2 * sx - 28) *
                                    (_sideways
                                        ? t.width / t.height
                                        : t.height / t.width) +
                                18,
                          ),
                          child: canvas,
                        ),
                        const SizedBox(height: 6),
                        Expanded(child: BevelPanel(child: preview)),
                        if (!_sideways) ?note,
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
                              ?note,
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          // (A controller picks its tool in the Tools menu: the strip of
          // them is for fingers and the mouse.)
          if (!pad) _toolStrip(small),
          _paletteStrip(small),
          _legend(small),
        ],
      ),
    );
  }

  Widget _topBar(bool small) {
    final pad = mode == InputMode.pad;
    final title = Expanded(
      child: Text(
        widget.title.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Cc.head(small ? 17 : 26, color: pad ? Cc.amber : Cc.text),
      ),
    );
    if (pad) {
      // Nothing to press up here: what is in hand, to read.
      return Padding(
        padding: EdgeInsets.fromLTRB(12, small ? 4 : 2, 8, small ? 4 : 8),
        child: Row(children: [title, _inHand(small)]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          _bar(Icons.arrow_back, 'Back', _leave, small),
          title,
          _bar(Icons.undo, 'Undo', e.canUndo ? e.undo : null, small),
          _bar(Icons.redo, 'Redo', e.canRedo ? e.redo : null, small),
          if (small)
            _bar(Icons.tune, 'Tools', openTools, small, key: 'paintTools')
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: OutlinedButton.icon(
                key: const Key('paintTools'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(fingerSize, fingerSize),
                  foregroundColor: Cc.text,
                  side: const BorderSide(color: Cc.bevelHi, width: 1.5),
                ),
                onPressed: openTools,
                icon: const Icon(Icons.tune, size: 24),
                label: Text('Tools', style: Cc.head(19)),
              ),
            ),
          const SizedBox(width: 4),
          FilledButton.icon(
            key: const Key('paintUse'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(fingerSize, fingerSize),
            ),
            onPressed: _use,
            icon: Icon(Icons.check, size: small ? 20 : 24),
            label: Text(
              'Use it',
              style: Cc.head(
                small ? 15 : 19,
                color: Cc.ink,
              ).copyWith(shadows: const []),
            ),
          ),
        ],
      ),
    );
  }

  /// The tool in hand and its size, to read (a controller's top bar).
  Widget _inHand(bool small) => Container(
    padding: EdgeInsets.symmetric(horizontal: small ? 8 : 12, vertical: 4),
    decoration: BoxDecoration(
      color: Cc.ink,
      border: Border.all(color: Cc.line, width: 1.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(e.tool.icon, color: Cc.amber, size: small ? 20 : 26),
        SizedBox(width: small ? 6 : 8),
        Text(e.tool.label, style: Cc.head(small ? 15 : 20)),
        if (e.tool.sized) ...[
          SizedBox(width: small ? 8 : 12),
          Text(
            'Size ${e.shownSize}',
            style: Cc.label(small ? 14 : 19, color: Cc.dim),
          ),
        ],
      ],
    ),
  );

  Widget _bar(
    IconData icon,
    String tip,
    VoidCallback? onTap,
    bool small, {
    String? key,
  }) => IconButton(
    key: key == null ? null : Key(key),
    icon: Icon(icon),
    iconSize: small ? 24 : 30,
    constraints: const BoxConstraints(
      minWidth: fingerSize,
      minHeight: fingerSize,
    ),
    tooltip: tip,
    color: Cc.text,
    disabledColor: Cc.line,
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
    height: small ? fingerSize + 2 : 58,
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
                    size: small ? fingerSize : 56,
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
              _bar(Icons.remove, 'Smaller', () => e.bumpSize(-1), small),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(
                  '${e.shownSize}',
                  textAlign: TextAlign.center,
                  style: Cc.head(small ? 18 : 24, color: Cc.amber),
                ),
              ),
              _bar(Icons.add, 'Bigger', () => e.bumpSize(1), small),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _paletteStrip(bool small) {
    // (Finger sized where fingers pick them.)
    final cell = mode == InputMode.pad
        ? (small ? 30.0 : 44.0)
        : (small ? 44.0 : 50.0);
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

  Widget _legend(bool small) {
    if (mode != InputMode.pad) return const SizedBox.shrink();
    final kind = widget.padKind ?? PadInput.instance.kind;
    Widget item(List<PadButton> buttons, String what) => Padding(
      padding: EdgeInsets.only(right: small ? 16 : 26),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in buttons)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: PadGlyph(b, kind, size: small ? 22 : 30),
            ),
          SizedBox(width: small ? 3 : 6),
          Text(what, style: Cc.label(small ? 14 : 19, color: Cc.text)),
        ],
      ),
    );
    final items = [
      item(const [PadButton.left, PadButton.right], 'Move'),
      item(const [PadButton.south], 'Paint'),
      item(const [PadButton.north], 'Tools'),
      item(const [PadButton.l1, PadButton.r1], 'Colour'),
      item(const [PadButton.l2, PadButton.r2], 'Size'),
      item(const [PadButton.west], 'Undo'),
      item(const [PadButton.select], 'Redo'),
      item(const [PadButton.r3], 'Eyedropper'),
      item(const [PadButton.start], 'Use it'),
      item(const [PadButton.east], 'Back'),
    ];
    // Every prompt in sight (a pad can't scroll them), at the size the
    // rest of the creator's are: two lines, shrunk to fit only if they
    // must be.
    Widget line(List<Widget> of) => SizedBox(
      height: small ? 32 : 42,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: of),
      ),
    );
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Cc.line)),
      ),
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [line(items.sublist(0, 5)), line(items.sublist(5))],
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

class _ToolButton extends StatefulWidget {
  const _ToolButton({
    required this.tool,
    required this.on,
    required this.onTap,
    this.size = 48,
    this.labelled = false,
    this.autofocus = false,
  });
  final PaintTool tool;
  final bool on, labelled, autofocus;
  final double size;
  final VoidCallback onTap;

  @override
  State<_ToolButton> createState() => _ToolButtonState();
}

class _ToolButtonState extends State<_ToolButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tool = widget.tool, on = widget.on;
    final big = !compactUi(context);
    final ink = on ? Cc.ink : Cc.text;
    return Tooltip(
      message: tool.label,
      child: Material(
        color: on ? Cc.orange : Cc.night,
        child: InkWell(
          key: Key('tool-${tool.name}'),
          autofocus: widget.autofocus,
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _focused = f),
          focusColor: Colors.transparent,
          child: Container(
            width: widget.labelled ? (big ? 150 : 96) : widget.size,
            height: widget.labelled ? (big ? 92 : 62) : widget.size,
            decoration: BoxDecoration(
              border: Border.all(
                color: _focused ? Cc.cyan : Cc.line,
                width: _focused ? 4 : 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  tool.icon,
                  size: widget.labelled && big ? 34 : 24,
                  color: ink,
                ),
                if (widget.labelled)
                  Text(
                    tool.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Cc.label(big ? 19 : 13, color: ink),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The menu Y (or the Tools button) opens, in pages the bumpers flip
/// through: Tools, the settings of the one in hand, Colours (the
/// palettes) and Picture (the Locker, wiping, using it, leaving).
/// Pops with what to do next: load, save, clear, use, leave, or null.
class ToolsMenu extends StatefulWidget {
  const ToolsMenu({super.key, required this.e, this.pad});
  final PaintEditor e;

  /// The controller in use (null: fingers, the mouse).
  final PadKind? pad;

  @override
  State<ToolsMenu> createState() => ToolsMenuState();
}

class ToolsMenuState extends State<ToolsMenu> {
  /// 0 tools, 1 the tool's settings, 2 colours, 3 the picture.
  int page = 0;
  final _body = FocusNode(debugLabel: 'tools menu', skipTraversal: true);

  PaintEditor get e => widget.e;

  @override
  void initState() {
    super.initState();
    _enter();
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  /// Puts the cursor on the page's first thing (or the one in use).
  void _enter() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    // (The Tools page puts it on the tool in hand itself.)
    if (page == 0) return;
    FocusNode? first;
    for (final n in _body.descendants) {
      if (!n.canRequestFocus || n.skipTraversal || n.context == null) continue;
      // (Rows nest things of their own: the topmost, then the widest.)
      final a = n.rect, b = first?.rect;
      if (b == null ||
          a.top < b.top - 1 ||
          (a.top - b.top).abs() <= 1 && a.width > b.width) {
        first = n;
      }
    }
    first?.requestFocus();
  });

  void goPage(int p) {
    setState(() => page = (p + 4) % 4);
    _enter();
  }

  /// A controller's button (also what tests press).
  void onPad(PadButton b) {
    switch (b) {
      case PadButton.l1:
        goPage(page - 1);
      case PadButton.r1:
        goPage(page + 1);
      default:
        PadFocus.press(context, b);
    }
  }

  void _pick(PaintTool tool) {
    e.tool = tool;
    // (A controller goes straight back to painting with it.)
    if (widget.pad != null) Navigator.pop(context);
  }

  List<Widget> _page(BuildContext context, bool big) {
    switch (page) {
      case 0:
        return [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tool in PaintTool.values)
                _ToolButton(
                  tool: tool,
                  on: e.tool == tool,
                  labelled: true,
                  autofocus: e.tool == tool,
                  onTap: () => _pick(tool),
                ),
            ],
          ),
        ];
      case 1:
        return [
          if (e.tool.art == null && e.tool.sized)
            StepperRow(
              label: 'Size',
              value: '${e.size} px',
              onStep: e.bumpSize,
            ),
          PaintArtPanel(e: e, steppers: widget.pad != null),
          ToggleRow(
            label: 'Mirror left and right',
            value: e.mirror,
            onChanged: e.setMirror,
          ),
        ];
      case 2:
        final pi = paintPalettes.indexOf(e.palette);
        final cell = big ? 64.0 : fingerSize;
        return [
          StepperRow(
            label: 'Palette',
            value: e.palette.name,
            position: '${pi + 1}/${paintPalettes.length}',
            onStep: (d) => e.setPalette(
              paintPalettes[(pi + d + paintPalettes.length) %
                  paintPalettes.length],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in e.palette.colors)
                _ColourCell(
                  color: c,
                  size: cell,
                  on: c == e.color,
                  onTap: () => e.setColor(c),
                ),
            ],
          ),
        ];
      default:
        return [
          for (final (id, icon, label) in const [
            ('load', Icons.folder_open_outlined, 'Load art from the Locker'),
            ('save', Icons.save_outlined, 'Save a copy to the Locker'),
            ('clear', Icons.delete_outline, 'Wipe the page'),
            ('use', Icons.check, 'Use it'),
            ('leave', Icons.logout, 'Leave'),
          ])
            QuestionOption(
              key: Key('paint-$id'),
              icon: icon,
              label: label,
              onPressed: () => Navigator.pop(context, id),
            ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final big = !compactUi(context);
    return PadListener(
      onButton: onPad,
      child: ListenableBuilder(
        listenable: e,
        builder: (context, _) => PickFrame(
          title: 'TOOLS',
          maxWidth: big ? 860 : 760,
          pad: widget.pad,
          tabs: ['Tools', e.tool.label, 'Colours', 'Picture'],
          tab: page,
          onTab: goPage,
          prompts: [
            (PadButton.south, page == 1 ? 'Switch' : 'Choose'),
            if (page == 1 || page == 2) (PadButton.left, 'Change'),
            (PadButton.east, 'Done'),
          ],
          child: Focus(
            focusNode: _body,
            canRequestFocus: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _page(context, big),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A colour of the palette, to pick (the cursor's edge round it).
class _ColourCell extends StatefulWidget {
  const _ColourCell({
    required this.color,
    required this.size,
    required this.on,
    required this.onTap,
  });
  final int color;
  final double size;
  final bool on;
  final VoidCallback onTap;

  @override
  State<_ColourCell> createState() => _ColourCellState();
}

class _ColourCellState extends State<_ColourCell> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.on,
    label: px.hexOf(widget.color),
    child: InkWell(
      onTap: widget.onTap,
      onFocusChange: (f) => setState(() => _focused = f),
      focusColor: Colors.transparent,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: Color(widget.color),
          border: Border.all(
            color: _focused
                ? Cc.cyan
                : widget.on
                ? Cc.amber
                : Cc.bevelHi,
            width: _focused || widget.on ? 4 : 1,
          ),
        ),
        child: widget.on
            ? Icon(
                Icons.check,
                size: widget.size * 0.5,
                color: Color(widget.color).computeLuminance() > 0.5
                    ? Cc.ink
                    : Cc.text,
              )
            : null,
      ),
    ),
  );
}

/// Lets a controller work a dialog: the d-pad moves the cursor (or steps
/// a ◀ ▶ row), south chooses, east closes.
class PadFocus extends StatelessWidget {
  const PadFocus({super.key, required this.child});
  final Widget child;

  /// What [b] does to the thing with the cursor in the dialog on top.
  static void press(BuildContext context, PadButton b) {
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
  }

  @override
  Widget build(BuildContext context) =>
      PadListener(onButton: (b) => press(context, b), child: child);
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
