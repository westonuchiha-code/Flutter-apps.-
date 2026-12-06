/// The Start menu: everything that used to be a small button on the
/// screen (save, load, export, the name, undo, the looks, the camera
/// shots, settings), as a few pages of big rows.
///
/// A controller: LB and RB flip the pages, up and down move (off the end
/// of a page onto the next), A chooses, left and right change a setting
/// on the spot, B or Start closes. Fingers and the mouse tap the page
/// names and the rows.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'chrome.dart';
import 'pad_core.dart';
import 'sfx.dart';
import 'theme.dart';
import 'widgets.dart';

/// A row of the menu.
class MenuEntry {
  const MenuEntry(this.id, this.icon, this.label, {this.value, this.onStep});

  /// What [showCreatorMenu] answers when it is chosen.
  final String id;
  final IconData icon;
  final String label;

  /// A setting changed on the spot (the menu stays open): what it is
  /// set to now, and the step to the next or the one before.
  final String Function()? value;
  final void Function(int direction)? onStep;
}

/// A page of the menu.
class MenuPage {
  const MenuPage(this.label, this.entries);
  final String label;
  final List<MenuEntry> entries;
}

/// Shows the menu; answers the id of the row chosen (null: closed).
/// [pages] is asked again after each change, so rows can come and go.
Future<String?> showCreatorMenu(
  BuildContext context, {
  required List<MenuPage> Function() pages,
  required CreatorInput input,
}) => showGeneralDialog<String>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Menu',
  barrierColor: Cc.ink.withValues(alpha: 0.5),
  transitionDuration: const Duration(milliseconds: 90),
  pageBuilder: (context, _, _) => Theme(
    data: Cc.theme(),
    child: CreatorMenu(pages: pages, input: input),
  ),
);

class CreatorMenu extends StatefulWidget {
  const CreatorMenu({super.key, required this.pages, required this.input});
  final List<MenuPage> Function() pages;
  final CreatorInput input;

  @override
  State<CreatorMenu> createState() => _CreatorMenuState();
}

class _CreatorMenuState extends State<CreatorMenu> {
  int _page = 0, _at = 0;
  final _nodes = <String, FocusNode>{};
  late bool _cursor = widget.input.inputMode != InputMode.touch;

  @override
  void initState() {
    super.initState();
    _focus();
  }

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  FocusNode _node(String id) =>
      _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'menu $id'));

  /// Gives the row under the cursor the focus (after it is built).
  void _focus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pages = widget.pages();
      final entries = pages[_page.clamp(0, pages.length - 1)].entries;
      if (entries.isEmpty) return;
      final node = _node(entries[_at.clamp(0, entries.length - 1)].id)
        ..requestFocus();
      // On a small screen a page is taller than the menu: bring the row
      // with the cursor into sight.
      final row = node.context;
      if (row != null) {
        Scrollable.ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        Scrollable.ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  void _go(int page, int at) {
    setState(() {
      _page = page;
      _at = at;
      _cursor = true;
    });
    _focus();
  }

  void _blip(Blip b) => widget.input.inputSfx.play(b);

  void _choose(MenuEntry e) {
    if (e.onStep != null) {
      e.onStep!(1);
      _blip(Blip.move);
      setState(() {});
      _focus();
      return;
    }
    _blip(Blip.select);
    Navigator.pop(context, e.id);
  }

  /// A controller's button (or the key that stands for it). True: used.
  bool _on(PadButton b) {
    final pages = widget.pages();
    final page = _page.clamp(0, pages.length - 1);
    final entries = pages[page].entries;
    final at = _at.clamp(0, entries.length - 1);
    switch (b) {
      case PadButton.up:
        if (at > 0) {
          _go(page, at - 1);
        } else if (page > 0) {
          _go(page - 1, pages[page - 1].entries.length - 1);
        } else {
          return true;
        }
        _blip(Blip.move);
      case PadButton.down:
        if (at < entries.length - 1) {
          _go(page, at + 1);
        } else if (page < pages.length - 1) {
          _go(page + 1, 0);
        } else {
          return true;
        }
        _blip(Blip.move);
      case PadButton.l1:
      case PadButton.r1:
        final n = pages.length;
        _go((page + (b == PadButton.l1 ? -1 : 1) + n) % n, 0);
        _blip(Blip.tab);
      case PadButton.left:
      case PadButton.right:
        final e = entries[at];
        if (e.onStep != null) {
          e.onStep!(b == PadButton.left ? -1 : 1);
          _blip(Blip.move);
          setState(() => _cursor = true);
          _focus();
        }
      case PadButton.south:
        _choose(entries[at]);
      default:
        return false;
    }
    return true;
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final b = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowUp => PadButton.up,
      LogicalKeyboardKey.arrowDown => PadButton.down,
      LogicalKeyboardKey.arrowLeft => PadButton.left,
      LogicalKeyboardKey.arrowRight => PadButton.right,
      LogicalKeyboardKey.keyQ || LogicalKeyboardKey.bracketLeft => PadButton.l1,
      LogicalKeyboardKey.keyE ||
      LogicalKeyboardKey.bracketRight ||
      LogicalKeyboardKey.tab => PadButton.r1,
      LogicalKeyboardKey.enter ||
      LogicalKeyboardKey.numpadEnter ||
      LogicalKeyboardKey.space => PadButton.south,
      _ => null,
    };
    if (b != null) {
      _on(b);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.keyM ||
        e.logicalKey == LogicalKeyboardKey.backspace) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages();
    final page = _page.clamp(0, pages.length - 1);
    final entries = pages[page].entries;
    final at = _at.clamp(0, entries.length - 1);
    final input = widget.input;
    final size = MediaQuery.sizeOf(context);
    final big = fitOf(size) == Fit.wide;
    // On a big screen it takes the options' place, so the preview shows
    // what a look, a backdrop or a camera shot does.
    final sx = big ? (size.width * 0.04).clamp(12.0, 64.0) : 8.0;
    final sy = big ? (size.height * 0.03).clamp(6.0, 28.0) : 8.0;
    final width = big
        ? ((size.width - 2 * sx) * 0.44).clamp(380.0, 580.0)
        : 440.0;
    final mode = input.inputMode;
    Widget bumper(PadButton b, String key, int dir) => InkWell(
      canRequestFocus: false,
      onTap: () => _on(b),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: input.hint(b, key, size: big ? 30 : 22),
      ),
    );
    final panel = BevelPanel(
      glow: Cc.bevelHi,
      padding: EdgeInsets.all(big ? 14 : 8),
      child: Column(
        mainAxisSize: big ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(6, 0, 0, big ? 8 : 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'MENU',
                    style: Cc.title(big ? 30 : 22, color: Cc.amber),
                  ),
                ),
                if (mode != InputMode.pad)
                  Tooltip(
                    message: 'Close',
                    child: InkWell(
                      key: const Key('menuClose'),
                      canRequestFocus: false,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const SizedBox(
                        width: fingerSize,
                        height: fingerSize,
                        child: Icon(Icons.close, color: Cc.text, size: 28),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              if (mode != InputMode.touch) bumper(PadButton.l1, 'Q', -1),
              Expanded(
                child: EdgeFade(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (i, p) in pages.indexed)
                          _MenuTab(
                            label: p.label,
                            selected: i == page,
                            big: big,
                            onTap: () => _go(i, 0),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (mode != InputMode.touch) bumper(PadButton.r1, 'E', 1),
            ],
          ),
          Container(
            height: 2,
            color: Cc.orange,
            margin: EdgeInsets.only(top: 4, bottom: big ? 8 : 4),
          ),
          Flexible(
            fit: big ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, e) in entries.indexed)
                    _MenuRow(
                      key: ValueKey('menu:${e.id}'),
                      entry: e,
                      node: _node(e.id),
                      cursor: _cursor && i == at,
                      big: big,
                      pad: mode == InputMode.pad ? input.padKind : null,
                      onTap: () {
                        setState(() {
                          _at = i;
                          _cursor = mode != InputMode.touch;
                        });
                        _choose(e);
                      },
                      onPoint: () {
                        if (i != _at) _go(page, i);
                      },
                      onStep: (d) {
                        e.onStep?.call(d);
                        _blip(Blip.move);
                        setState(() => _at = i);
                      },
                    ),
                ],
              ),
            ),
          ),
          if (mode != InputMode.touch)
            Container(
              height: big ? 46 : 34,
              margin: EdgeInsets.only(top: big ? 8 : 4),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Cc.line)),
              ),
              child: input.prompts(
                [
                  (
                    buttons: const [PadButton.south],
                    keys: 'Enter',
                    label: entries[at].onStep != null ? 'Change' : 'Choose',
                  ),
                  (
                    buttons: const [PadButton.east],
                    keys: 'Esc',
                    label: 'Close',
                  ),
                ],
                big: big,
                onPress: (b) => b == PadButton.east
                    ? Navigator.of(context).maybePop()
                    : _on(b),
              ),
            ),
        ],
      ),
    );
    return PadScope(
      autofocus: false,
      onButton: _on,
      child: Focus(
        skipTraversal: true,
        onKeyEvent: _key,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(sx, sy, sx, sy),
            child: Align(
              alignment: big ? Alignment.centerLeft : Alignment.center,
              child: Material(
                type: MaterialType.transparency,
                child: SizedBox(
                  width: width,
                  height: big ? double.infinity : null,
                  child: panel,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuTab extends StatelessWidget {
  const _MenuTab({
    required this.label,
    required this.selected,
    required this.big,
    required this.onTap,
  });
  final String label;
  final bool selected, big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: InkWell(
      canRequestFocus: false,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: fingerSize,
          minWidth: fingerSize,
        ),
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: big ? 14 : 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Cc.orange : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: selected ? Cc.amber : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: Cc.head(
            big ? 19 : 15,
            color: selected ? Cc.ink : Cc.text,
          ).copyWith(shadows: selected ? const [] : null),
        ),
      ),
    ),
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.entry,
    required this.node,
    required this.cursor,
    required this.big,
    required this.pad,
    required this.onTap,
    required this.onPoint,
    required this.onStep,
  });
  final MenuEntry entry;
  final FocusNode node;
  final bool cursor, big;
  final PadKind? pad;
  final VoidCallback onTap, onPoint;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final ink = cursor ? Cc.text : const Color(0xFFD8D6FF);
    final value = e.value?.call();
    Widget arrow(int dir) => InkWell(
      canRequestFocus: false,
      onTap: () => onStep(dir),
      child: SizedBox(
        width: big ? 40 : 36,
        height: fingerSize,
        child: Icon(
          dir < 0 ? Icons.arrow_left : Icons.arrow_right,
          size: big ? 34 : 30,
          color: cursor ? Cc.amber : Cc.dim,
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: big ? 4 : 2),
      child: InkWell(
        focusNode: node,
        focusColor: Colors.transparent,
        onTap: onTap,
        onHover: (h) {
          if (h) onPoint();
        },
        child: Container(
          constraints: BoxConstraints(minHeight: big ? 62 : fingerSize),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: cursor
                  ? const [Color(0xFF34338C), Color(0xFF232262)]
                  : const [Cc.night, Cc.night],
            ),
            border: Border.all(
              color: cursor ? Cc.cyan : Cc.line,
              width: cursor ? 3 : 1.5,
            ),
            boxShadow: [
              if (cursor)
                BoxShadow(
                  color: Cc.cyan.withValues(alpha: 0.45),
                  blurRadius: 12,
                ),
            ],
          ),
          padding: EdgeInsets.fromLTRB(big ? 16 : 12, 4, big ? 10 : 6, 4),
          child: Row(
            children: [
              Icon(
                e.icon,
                color: cursor ? Cc.amber : Cc.dim,
                size: big ? 28 : 22,
              ),
              SizedBox(width: big ? 14 : 10),
              Expanded(
                child: Text(
                  e.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Cc.head(big ? 21 : 16, color: ink),
                ),
              ),
              if (value != null) ...[
                arrow(-1),
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: big ? 84 : 60),
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: Cc.head(big ? 21 : 16, color: Cc.amber),
                  ),
                ),
                arrow(1),
              ] else if (cursor && pad != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PadGlyph(PadButton.south, pad!, size: big ? 28 : 22),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens one of the shell's own pages (Settings, About) for a controller,
/// its text as big as the creator's on a big screen.
Future<void> openShellPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PadScope(
          child: compactUi(context)
              ? page
              : MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.3)),
                  child: page,
                ),
        ),
      ),
    );
