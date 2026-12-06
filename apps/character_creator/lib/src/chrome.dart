/// The screen around the options and the preview, shared by the
/// character's and the ride's: the categories along the top, the pages
/// of the one on show, the preview with the name under it, and the
/// button prompts along the bottom.
///
/// A controller sees no buttons to click at all: everything it can do is
/// on a button of its own or in the Start menu (menu.dart). Fingers and
/// the mouse get three big ones: the menu, the next camera shot and the
/// page's shuffle (and undo for fingers).
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'pad_core.dart';
import 'theme.dart';
import 'widgets.dart';

/// How the screen is laid out.
enum Fit {
  /// A TV, a desktop or a tablet: the options left, the preview right.
  wide,

  /// The Retroid Pocket Classic and other small landscape screens.
  compact,

  /// A phone held upright: preview on top, options below.
  tall,
}

Fit fitOf(Size s) {
  if (s.height > s.width * 1.15) return Fit.tall;
  if (s.width < 760 || s.height < 520) return Fit.compact;
  return Fit.wide;
}

class CreatorFrame extends StatefulWidget {
  const CreatorFrame({
    super.key,
    required this.input,
    required this.tabs,
    required this.category,
    required this.onCategory,
    required this.pages,
    required this.page,
    required this.onPage,
    required this.panel,
    required this.stage,
    required this.name,
    required this.caption,
    required this.shot,
    required this.onMenu,
    required this.onView,
    required this.onRename,
    this.onUndo,
    this.onShuffle,
    this.shuffleTip = 'Shuffle this page',
  });

  /// The screen's input: what it is driven with, its hints and prompts.
  final CreatorInput input;

  /// The categories (icon, name) and the one on show.
  final List<(IconData, String)> tabs;
  final int category;
  final ValueChanged<int> onCategory;

  /// The pages of the category on show.
  final List<String> pages;
  final int page;
  final ValueChanged<int> onPage;

  /// The options ([compact]: on a small screen).
  final Widget Function(bool compact) panel;
  final Widget stage;

  /// What is being made, and where in the creator this is.
  final String name, caption;

  /// The camera shot's name (shown in camera mode).
  final String shot;
  final VoidCallback onMenu, onView, onRename;

  /// Null: nothing to undo, no shuffle on this page.
  final VoidCallback? onUndo, onShuffle;
  final String shuffleTip;

  @override
  State<CreatorFrame> createState() => _CreatorFrameState();
}

class _CreatorFrameState extends State<CreatorFrame> {
  double _split = 0.42;

  CreatorInput get input => widget.input;
  InputMode get mode => input.inputMode;

  /// Fingers or the mouse: there are buttons to press on the screen.
  bool get pointer => mode != InputMode.pad;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => switch (fitOf(box.biggest)) {
      Fit.wide => _wide(box.biggest),
      Fit.compact => _compact(box.biggest),
      Fit.tall => _tall(box.biggest),
    },
  );

  Widget _wide(Size s) {
    // A TV's safe area: nothing to read or press near the edges.
    final sx = (s.width * 0.04).clamp(12.0, 64.0);
    final sy = (s.height * 0.03).clamp(6.0, 28.0);
    final panelW = ((s.width - 2 * sx) * 0.44).clamp(380.0, 580.0);
    return Column(
      children: [
        _categoryBar(big: true, inset: EdgeInsets.fromLTRB(sx, sy, sx, 0)),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(sx, 8, sx, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: panelW, child: _panelBox(compact: false)),
                const SizedBox(width: 12),
                Expanded(child: _stageFrame(big: true)),
              ],
            ),
          ),
        ),
        input.legendBar(big: true, inset: EdgeInsets.fromLTRB(sx, 0, sx, sy)),
      ],
    );
  }

  Widget _compact(Size s) => Column(
    children: [
      _categoryBar(big: false),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 11, child: _panelBox(compact: true)),
              const SizedBox(width: 4),
              Expanded(flex: 9, child: _stageFrame(big: false)),
            ],
          ),
        ),
      ),
      if (mode == InputMode.pad) input.legendBar(),
    ],
  );

  Widget _tall(Size s) {
    final stageH = s.height * _split;
    return Column(
      children: [
        SizedBox(height: stageH, child: _stageFrame(big: false)),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (e) => setState(
            () => _split = (_split + e.delta.dy / s.height).clamp(0.2, 0.62),
          ),
          child: SizedBox(
            height: 18,
            child: Center(
              child: Container(
                width: 56,
                height: 5,
                decoration: BoxDecoration(
                  color: Cc.bevelHi,
                  border: Border.all(color: Cc.bevelLo),
                ),
              ),
            ),
          ),
        ),
        _categoryBar(big: false),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
            child: _panelBox(compact: true),
          ),
        ),
        if (mode == InputMode.pad) input.legendBar(),
      ],
    );
  }

  Widget _categoryBar({
    required bool big,
    EdgeInsets inset = const EdgeInsets.symmetric(horizontal: 4),
  }) {
    // (Fingers tap the categories themselves: the room goes to them.)
    Widget? trigger(PadButton b, String key, int dir) => mode == InputMode.touch
        ? null
        : InkWell(
            canRequestFocus: false,
            onTap: () => widget.onCategory(widget.category + dir),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: big ? 8 : 4),
              child: input.hint(b, key, size: big ? 32 : 22),
            ),
          );
    return Container(
      height: (big ? 84 : 58) + inset.top,
      decoration: const BoxDecoration(
        color: Cc.ink,
        border: Border(bottom: BorderSide(color: Cc.line)),
      ),
      padding: EdgeInsets.fromLTRB(inset.left, inset.top + 4, inset.right, 4),
      child: Row(
        children: [
          Expanded(
            child: CategoryStrip(
              tabs: widget.tabs,
              selected: widget.category,
              big: big,
              before: trigger(PadButton.l2, 'Z', -1),
              after: trigger(PadButton.r2, 'C', 1),
              onPick: widget.onCategory,
            ),
          ),
          if (pointer)
            Padding(
              padding: EdgeInsets.only(left: big ? 10 : 4),
              child: _BarButton(
                key: const Key('menuButton'),
                icon: Icons.menu,
                label: 'Menu',
                tip: 'Menu',
                big: big,
                onTap: widget.onMenu,
              ),
            ),
        ],
      ),
    );
  }

  Widget _panelBox({required bool compact}) => BevelPanel(
    padding: EdgeInsets.all(compact ? 6 : 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTabs(
          labels: widget.pages,
          selected: widget.page,
          onPick: widget.onPage,
          big: !compact,
          mode: mode,
          hint: input.hint,
          trailing: !pointer || widget.onShuffle == null
              ? null
              : _BarButton(
                  key: const Key('shuffleButton'),
                  icon: Icons.casino_outlined,
                  label: 'Shuffle',
                  tip: widget.shuffleTip,
                  big: !compact,
                  slim: true,
                  onTap: widget.onShuffle!,
                ),
        ),
        Container(
          height: 2,
          color: Cc.orange,
          margin: const EdgeInsets.only(top: 4),
        ),
        Expanded(child: widget.panel(compact)),
      ],
    ),
  );

  Widget _stageFrame({required bool big}) => BevelPanel(
    color: Cc.night,
    glow: input.camMode ? Cc.cyan : null,
    padding: const EdgeInsets.all(4),
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.stage,
          if (pointer)
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  StageButton(
                    key: const Key('viewButton'),
                    icon: Icons.cameraswitch_outlined,
                    tip: 'Next view',
                    onTap: widget.onView,
                  ),
                  if (mode == InputMode.touch)
                    StageButton(
                      key: const Key('undoButton'),
                      icon: Icons.undo,
                      tip: 'Undo',
                      onTap: widget.onUndo,
                    ),
                ],
              ),
            ),
          if (input.camMode)
            Positioned(
              top: big ? 14 : 6,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: big ? 16 : 10,
                    vertical: big ? 8 : 4,
                  ),
                  decoration: BoxDecoration(
                    color: Cc.ink.withValues(alpha: 0.88),
                    border: Border.all(color: Cc.cyan, width: 2),
                  ),
                  child: Text(
                    'CAMERA · ${widget.shot.toUpperCase()}',
                    style: Cc.head(big ? 20 : 14, color: Cc.cyan),
                  ),
                ),
              ),
            ),
          if (big)
            Positioned(
              left: 12,
              bottom: 12,
              right: 12,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: _NamePlate(
                  name: widget.name,
                  caption: widget.caption,
                  onTap: pointer ? widget.onRename : null,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The name of what is being made, and where in the creator this is.
/// Fingers and the mouse tap it to change the name.
class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.name, required this.caption, this.onTap});
  final String name, caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final plate = BevelPanel(
      color: Cc.panel,
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Cc.title(30, color: Cc.amber),
                ),
              ),
              if (onTap != null)
                const Padding(
                  padding: EdgeInsets.only(left: 10),
                  child: Icon(Icons.edit_outlined, size: 22, color: Cc.dim),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Cc.label(17, color: Cc.dim),
          ),
        ],
      ),
    );
    if (onTap == null) return IgnorePointer(child: plate);
    return Tooltip(
      message: 'Change the name',
      child: InkWell(
        key: const Key('nameButton'),
        canRequestFocus: false,
        onTap: onTap,
        child: plate,
      ),
    );
  }
}

/// A big button of the screen itself (the menu, the page's shuffle): an
/// icon, and its name where there is room.
class _BarButton extends StatelessWidget {
  const _BarButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tip,
    required this.big,
    required this.onTap,
    this.slim = false,
  });
  final IconData icon;
  final String label, tip;
  final bool big;

  /// In a row of tabs: no taller than they are.
  final bool slim;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tip,
    child: InkWell(
      canRequestFocus: false,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(
          minWidth: fingerSize,
          minHeight: big && !slim ? 64 : fingerSize,
        ),
        padding: EdgeInsets.symmetric(horizontal: big ? 14 : 0),
        decoration: BoxDecoration(
          color: Cc.panelHi,
          border: Border.all(color: Cc.bevelHi, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Cc.text, size: big ? 26 : 24),
            if (big) ...[
              const SizedBox(width: 8),
              Text(label, style: Cc.head(18)),
            ],
          ],
        ),
      ),
    ),
  );
}

/// A button on the preview, for fingers and the mouse.
class StageButton extends StatelessWidget {
  const StageButton({
    super.key,
    required this.icon,
    required this.tip,
    required this.onTap,
  });
  final IconData icon;
  final String tip;

  /// Null: nothing to do now (greyed).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final big = !compactUi(context);
    final size = big ? 56.0 : fingerSize;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tooltip(
        message: tip,
        child: InkWell(
          canRequestFocus: false,
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Cc.ink.withValues(alpha: 0.85),
              border: Border.all(color: Cc.bevelHi, width: 2),
            ),
            child: Icon(
              icon,
              size: big ? 30 : 26,
              color: onTap == null ? Cc.line : Cc.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// The pages of a category: their tabs, with the bumpers that flip
/// them at the ends (LB/RB, or Q/E).
class PageTabs extends StatelessWidget {
  const PageTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onPick,
    required this.mode,
    required this.hint,
    this.big = false,
    this.trailing,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;
  final InputMode mode;
  final Widget Function(PadButton b, String key, {double size}) hint;
  final bool big;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final many = labels.length > 1;
    Widget bumper(PadButton b, String key, int dir) => InkWell(
      canRequestFocus: false,
      onTap: () => onPick(selected + dir),
      child: Container(
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: big ? 6 : 4),
        child: hint(b, key, size: big ? 30 : 22),
      ),
    );
    final glyphs = many && mode != InputMode.touch;
    return Row(
      children: [
        if (glyphs) bumper(PadButton.l1, 'Q', -1),
        Expanded(
          child: _SubTabStrip(
            labels: labels,
            selected: selected,
            onPick: onPick,
            big: big,
          ),
        ),
        if (glyphs) bumper(PadButton.r1, 'E', 1),
        if (trailing != null) ...[const SizedBox(width: 4), trailing!],
      ],
    );
  }
}

/// The categories in a row. On a big screen each has its name under its
/// icon; on a small one only the chosen one does, and the row scrolls,
/// keeping it in view.
class CategoryStrip extends StatefulWidget {
  const CategoryStrip({
    super.key,
    required this.tabs,
    required this.selected,
    required this.big,
    required this.onPick,
    this.before,
    this.after,
  });
  final List<(IconData, String)> tabs;
  final int selected;
  final bool big;
  final ValueChanged<int> onPick;
  final Widget? before, after;

  @override
  State<CategoryStrip> createState() => _CategoryStripState();
}

class _CategoryStripState extends State<CategoryStrip> {
  final _scroll = ScrollController();
  double _each = 0, _chosen = 0, _room = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(jump: true));
  }

  @override
  void didUpdateWidget(CategoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show({bool jump = false}) {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final to = (widget.selected * _each + _chosen / 2 - _room / 2).clamp(
      0.0,
      p.maxScrollExtent,
    );
    if (jump) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ?widget.before,
      Flexible(
        child: LayoutBuilder(
          builder: (context, box) {
            final n = widget.tabs.length, big = widget.big;
            _room = box.maxWidth;
            if (big) {
              _each = math.max(92.0, math.min(132.0, _room / n));
              _chosen = _each;
            } else {
              // The chosen one carries its name; the rest are icons.
              _each = fingerSize;
              _chosen = 112;
            }
            final row = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, (icon, label)) in widget.tabs.indexed)
                  SizedBox(
                    width: i == widget.selected ? _chosen : _each,
                    child: _CategoryButton(
                      icon: icon,
                      label: label,
                      selected: i == widget.selected,
                      big: big,
                      onTap: () => widget.onPick(i),
                    ),
                  ),
              ],
            );
            if (_each * (n - 1) + _chosen <= _room + 0.5) return row;
            return EdgeFade(
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: row,
              ),
            );
          },
        ),
      ),
      ?widget.after,
    ],
  );
}

class _CategoryButton extends StatefulWidget {
  const _CategoryButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.big,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected, big;
  final VoidCallback onTap;

  @override
  State<_CategoryButton> createState() => _CategoryButtonState();
}

class _CategoryButtonState extends State<_CategoryButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected, big = widget.big;
    final icon = Icon(
      widget.icon,
      size: big ? 30 : 22,
      color: sel ? Cc.ink : Cc.text,
    );
    final name = Text(
      widget.label.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.clip,
      softWrap: false,
      style: Cc.head(
        big ? 17 : 14,
        color: sel ? Cc.ink : Cc.text,
      ).copyWith(shadows: const []),
    );
    return Tooltip(
      message: widget.label,
      child: InkWell(
        canRequestFocus: false,
        onTap: widget.onTap,
        onHover: (h) => setState(() => _hover = h),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: big ? 3 : 2),
          child: BevelPanel(
            color: sel ? Cc.orange : (_hover ? Cc.panelHi : Cc.panel),
            cut: big ? 8 : 5,
            depth: big ? 3 : 2,
            glow: sel ? Cc.orange : null,
            child: Center(
              child: big
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [icon, const SizedBox(height: 3), name],
                    )
                  : sel
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(width: 5),
                        Flexible(child: name),
                      ],
                    )
                  : icon,
            ),
          ),
        ),
      ),
    );
  }
}

/// The pages of a category in a row that scrolls, keeping the chosen
/// one in view.
class _SubTabStrip extends StatefulWidget {
  const _SubTabStrip({
    required this.labels,
    required this.selected,
    required this.onPick,
    required this.big,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;
  final bool big;

  @override
  State<_SubTabStrip> createState() => _SubTabStripState();
}

class _SubTabStripState extends State<_SubTabStrip> {
  final _scroll = ScrollController();
  var _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(jump: true));
  }

  @override
  void didUpdateWidget(_SubTabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        !listEquals(oldWidget.labels, widget.labels)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show({bool jump = false}) {
    if (!mounted || widget.selected >= _keys.length) return;
    final c = _keys[widget.selected].currentContext;
    if (c == null) return;
    Scrollable.ensureVisible(
      c,
      alignment: 0.5,
      duration: jump ? Duration.zero : const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_keys.length != widget.labels.length) {
      _keys = [for (final _ in widget.labels) GlobalKey()];
    }
    final strip = SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, label) in widget.labels.indexed)
            _SubTabButton(
              key: _keys[i],
              label: label,
              selected: i == widget.selected,
              big: widget.big,
              onTap: () => widget.onPick(i),
            ),
        ],
      ),
    );
    return EdgeFade(child: strip);
  }
}

class _SubTabButton extends StatelessWidget {
  const _SubTabButton({
    super.key,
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
