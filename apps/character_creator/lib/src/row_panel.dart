/// The options panel, console style: the page's rows in a list with a
/// cursor of our own (not Flutter's focus), and on top of it, when A is
/// pressed on a row, a big grid of pictures or swatches, and the custom
/// colour mixer. [PanelNav] keeps where the cursor is on every page and
/// in every grid, and takes the controller's d-pad, A and B.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'catalog.dart' show toHsv, fromHsv;
import 'pad_core.dart';
import 'rows.dart';
import 'sfx.dart';
import 'theme.dart';
import 'widgets.dart';

/// A layer over the page's rows.
sealed class PanelLayer {
  PanelLayer(this.rowId);

  /// The row it belongs to.
  final String rowId;
}

/// The grid of a [ChoiceRow] or a [ColourRow].
class GridLayer extends PanelLayer {
  GridLayer(super.rowId, this.at);

  /// The cell under the cursor.
  int at;

  /// Cells in a line (as last drawn).
  int cols = 4;
}

/// Mixing a colour of one's own for a [ColourRow].
class PickerLayer extends PanelLayer {
  PickerLayer(super.rowId, int start) {
    final (h0, s0, v0) = toHsv(start);
    h = h0;
    s = s0;
    v = v0;
  }
  late double h, s, v;

  /// The row under the cursor (hue, colour, brightness, use, back).
  int at = 0;

  int get color => fromHsv(h, s, v);
}

/// A button of the legend: what pressing it does now.
typedef LegendItem = ({List<PadButton> buttons, String keys, String label});

/// Where the cursor is on each page and in each grid, and what the
/// d-pad, A and B do in the panel.
class PanelNav extends ChangeNotifier {
  PanelNav({this.sfx});
  final Sfx? sfx;

  /// The page on show (a key of its own: "clothes/Top").
  String page = '';

  /// The rows of the page on show, made afresh (they read the design).
  List<PageRow> Function() source = () => const [];

  List<PageRow> rows() => uniqueRows(source());

  final _rowAt = <String, (String, int)>{};
  final _cellAt = <String, int>{};

  /// The grid or mixer open over the rows (the last is on top).
  final layers = <PanelLayer>[];
  PanelLayer? get layer => layers.isEmpty ? null : layers.last;

  void _changed() => notifyListeners();

  void _play(Blip b) => sfx?.play(b);

  /// Goes to [key]'s page: any grid closes (its preview ended).
  void showPage(String key) {
    if (key == page) return;
    closeLayers();
    page = key;
  }

  /// Closes every grid, putting the model back as the design is.
  void closeLayers() {
    if (layers.isEmpty) return;
    final rows = this.rows();
    for (final l in layers.reversed) {
      _endPreview(_find(rows, l.rowId));
    }
    layers.clear();
    _changed();
  }

  // ------------------------------------------------------------ the cursor

  /// The row the cursor is on in [rows] (-1: nothing to stop on).
  int cursorIn(List<PageRow> rows) {
    int? best;
    final m = _rowAt[page];
    if (m != null) {
      final byId = rows.indexWhere((r) => rowKey(r) == m.$1);
      if (byId >= 0 && rows[byId].selectable) return byId;
      // (The row went: the nearest one to where it was.)
      var d = 1 << 30;
      for (var i = 0; i < rows.length; i++) {
        if (rows[i].selectable && (i - m.$2).abs() < d) {
          d = (i - m.$2).abs();
          best = i;
        }
      }
      return best ?? -1;
    }
    return rows.indexWhere((r) => r.selectable);
  }

  /// The row the cursor is on now (null: none).
  PageRow? get current {
    final rows = this.rows();
    final i = cursorIn(rows);
    return i < 0 ? null : rows[i];
  }

  void _put(List<PageRow> rows, int i) {
    _rowAt[page] = (rowKey(rows[i]), i);
  }

  /// Puts the cursor on row [i] (a finger on it).
  void setCursor(List<PageRow> rows, int i) {
    if (i < 0 || i >= rows.length || !rows[i].selectable) return;
    if (cursorIn(rows) == i) return;
    _put(rows, i);
    _changed();
  }

  /// Moves the cursor [dir] rows (it stops at the ends). True if moved.
  bool moveCursor(List<PageRow> rows, int dir) {
    final at = cursorIn(rows);
    if (at < 0) return false;
    for (var i = at + dir; i >= 0 && i < rows.length; i += dir) {
      if (rows[i].selectable) {
        _put(rows, i);
        _play(Blip.move);
        _changed();
        return true;
      }
    }
    return false;
  }

  /// Left or right on row [i]: its value changes there and then.
  void stepRow(List<PageRow> rows, int i, int dir) {
    if (i < 0 || i >= rows.length) return;
    final r = rows[i];
    _put(rows, i);
    if (r.step(dir)) {
      _play(Blip.move);
      if (r is ChoiceRow) {
        // (The grid opens where the value now is.)
        _cellAt['$page|${rowKey(r)}'] = r.at;
      }
    }
    _changed();
  }

  /// A on row [i] (or a finger on it).
  void activate(BuildContext context, List<PageRow> rows, int i) {
    if (i < 0 || i >= rows.length || !rows[i].selectable) return;
    _put(rows, i);
    final r = rows[i];
    switch (r) {
      case ChoiceRow():
        if (r.opensGrid && r.choices.isNotEmpty) {
          _openGrid(r);
        } else {
          stepRow(rows, i, 1);
        }
      case ColourRow():
        _openGrid(r);
      case SwitchRow():
        stepRow(rows, i, 1);
      case ActionRow():
        if (r.enabled) {
          _play(Blip.select);
          r.run(context);
        }
      default:
        break;
    }
    _changed();
  }

  // ------------------------------------------------------------ grids

  void _openGrid(PageRow r) {
    final key = rowKey(r);
    final n = cellCount(r);
    final remembered = _cellAt['$page|$key'];
    final chosen = switch (r) {
      ChoiceRow() => r.at,
      ColourRow() => r.isCustom ? 0 : r.colourCell(r.at),
      _ => 0,
    };
    // The cursor starts on what is chosen (a cell browsed and cancelled
    // with B is not shown again); where nothing is, on the cell it was
    // left on.
    var at = chosen >= 0 && chosen < n ? chosen : (remembered ?? 0);
    if (at < 0 || at >= n) at = 0;
    layers.add(GridLayer(key, at));
    _play(Blip.select);
    _previewCell(r, at);
  }

  /// How many cells [r]'s grid has.
  static int cellCount(PageRow r) => switch (r) {
    ChoiceRow() => r.choices.length,
    ColourRow() => r.cells.length + (r.custom ? 1 : 0),
    _ => 0,
  };

  static PageRow? _find(List<PageRow> rows, String id) {
    for (final r in rows) {
      if (rowKey(r) == id) return r;
    }
    return null;
  }

  /// The row [l] belongs to, in [rows].
  PageRow? rowOf(List<PageRow> rows, PanelLayer l) => _find(rows, l.rowId);

  void _previewCell(PageRow? r, int at) {
    switch (r) {
      case ChoiceRow():
        if (at >= 0 && at < r.choices.length) {
          final p = r.choices[at].preview;
          p == null ? r.endPreview?.call() : p();
        }
      case ColourRow():
        final k = r.custom ? at - 1 : at;
        if (k >= 0 && k < r.cells.length) {
          r.onPreview?.call(r.cells[k]);
        } else {
          r.endPreview?.call();
        }
      default:
        break;
    }
  }

  void _endPreview(PageRow? r) {
    switch (r) {
      case ChoiceRow():
        r.endPreview?.call();
      case ColourRow():
        r.endPreview?.call();
      default:
        break;
    }
  }

  /// Puts the grid's cursor on cell [i] (it is shown on the model).
  void setCell(int i) {
    final l = layer;
    if (l is! GridLayer || i == l.at) return;
    final r = rowOf(rows(), l);
    if (r == null || i < 0 || i >= cellCount(r)) return;
    l.at = i;
    _cellAt['$page|${l.rowId}'] = i;
    _previewCell(r, i);
    _changed();
  }

  bool _moveCell(int d) {
    final l = layer;
    if (l is! GridLayer) return false;
    final r = rowOf(rows(), l);
    if (r == null) return false;
    final n = cellCount(r);
    var to = l.at + d;
    if (d.abs() > 1) {
      // (Down from the second last line onto a shorter last one.)
      if (to >= n && (l.at ~/ l.cols) < ((n - 1) ~/ l.cols)) to = n - 1;
    }
    if (to < 0 || to >= n) return false;
    setCell(to);
    _play(Blip.move);
    return true;
  }

  /// LB / RB in a grid: three lines up or down at once, stopping at the
  /// first and last cells (long grids, such as the hair, are many lines).
  bool _jumpCells(int dir) {
    final l = layer;
    if (l is! GridLayer) return false;
    final r = rowOf(rows(), l);
    if (r == null) return false;
    final n = cellCount(r);
    final to = (l.at + dir * l.cols * 3).clamp(0, n - 1);
    if (to == l.at) return false;
    setCell(to);
    _play(Blip.move);
    return true;
  }

  /// A on the grid's cell [i] (or a finger on it): chosen, and the grid
  /// closes (a many-choice grid stays open).
  void pickCell(int i) {
    final l = layer;
    if (l is! GridLayer) return;
    final r = rowOf(rows(), l);
    if (r == null) {
      layers.removeLast();
      _changed();
      return;
    }
    l.at = i;
    _cellAt['$page|${l.rowId}'] = i;
    switch (r) {
      case ChoiceRow():
        if (i < 0 || i >= r.choices.length) return;
        if (r.choices[i].note != null) {
          // (Greyed out: its note says why; the grid stays.)
          _play(Blip.error);
          _changed();
          return;
        }
        r.choices[i].pick();
        _play(Blip.select);
        if (r.kind != ChoiceKind.many) {
          r.endPreview?.call();
          layers.removeLast();
        }
      case ColourRow():
        if (r.custom && i == 0) {
          layers.add(PickerLayer(l.rowId, r.value ?? 0xFFFF7A1A));
          _play(Blip.select);
        } else {
          final k = r.custom ? i - 1 : i;
          if (k < 0 || k >= r.cells.length) return;
          r.onPick(r.cells[k]);
          _play(Blip.select);
          r.endPreview?.call();
          layers.removeLast();
        }
      default:
        layers.removeLast();
    }
    _changed();
  }

  /// B: the layer on top closes, and the model is put back.
  void back() {
    final l = layer;
    if (l == null) return;
    final rows = this.rows();
    final r = rowOf(rows, l);
    layers.removeLast();
    _play(Blip.back);
    final under = layer;
    if (under is GridLayer) {
      _previewCell(r, under.at);
    } else {
      _endPreview(r);
    }
    _changed();
  }

  // ------------------------------------------------------------ the mixer

  /// The mixer's rows: hue, colour, brightness, use it, back.
  List<PageRow> pickerRows(PickerLayer l, ColourRow row) {
    void set(void Function() f) {
      f();
      row.onPreview?.call(l.color);
      _changed();
    }

    return [
      NumberRow(
        'Hue',
        value: l.h,
        min: 0,
        max: 360,
        steps: 36,
        format: (x) => '${x.round() % 360}°',
        onChanged: (x) => set(() => l.h = x % 360),
      ),
      NumberRow(
        'Colour',
        value: l.s,
        min: 0,
        max: 1,
        format: (x) => '${(x * 100).round()}%',
        onChanged: (x) => set(() => l.s = x),
      ),
      NumberRow(
        'Brightness',
        value: l.v,
        min: 0,
        max: 1,
        format: (x) => '${(x * 100).round()}%',
        onChanged: (x) => set(() => l.v = x),
      ),
      ActionRow(
        'Use this colour',
        icon: Icons.check,
        key: const Key('pickerUse'),
        run: (_) => usePicked(),
      ),
      ActionRow(
        'Back to the swatches',
        icon: Icons.arrow_back,
        key: const Key('pickerBack'),
        run: (_) => back(),
      ),
    ];
  }

  /// The mixed colour is chosen; the mixer and the swatches close.
  void usePicked() {
    final l = layer;
    if (l is! PickerLayer) return;
    final r = rowOf(rows(), l);
    layers.removeLast();
    if (layer is GridLayer) layers.removeLast();
    if (r is ColourRow) {
      r.onPick(l.color);
      r.endPreview?.call();
    }
    _play(Blip.select);
    _changed();
  }

  // ------------------------------------------------------------ the pad

  /// The d-pad, A and B in the panel ([context]: for what a row opens).
  /// True if the panel used [b]; while a grid is open it takes every
  /// button but the camera's and Select.
  bool handle(PadButton b, BuildContext context) {
    final dir = switch (b) {
      PadButton.up => -1,
      PadButton.down => 1,
      _ => 0,
    };
    final side = switch (b) {
      PadButton.left => -1,
      PadButton.right => 1,
      _ => 0,
    };
    final l = layer;
    if (l is GridLayer) {
      if (dir != 0) {
        _moveCell(dir * l.cols);
      } else if (side != 0) {
        _moveCell(side);
      } else if (b == PadButton.l1 || b == PadButton.r1) {
        _jumpCells(b == PadButton.l1 ? -1 : 1);
      } else if (b == PadButton.south) {
        pickCell(l.at);
      } else if (b == PadButton.east) {
        back();
      }
      return !_passes(b);
    }
    if (l is PickerLayer) {
      final row = rowOf(this.rows(), l);
      if (row is! ColourRow) {
        layers.removeLast();
        _changed();
        return true;
      }
      final pr = pickerRows(l, row);
      if (dir != 0) {
        final to = (l.at + dir).clamp(0, pr.length - 1);
        if (to != l.at) {
          l.at = to;
          _play(Blip.move);
          _changed();
        }
      } else if (side != 0) {
        if (pr[l.at].step(side)) _play(Blip.move);
      } else if (b == PadButton.south) {
        final r = pr[l.at];
        if (r is ActionRow) r.run(context);
      } else if (b == PadButton.east) {
        back();
      }
      return !_passes(b);
    }
    final rows = this.rows();
    final at = cursorIn(rows);
    if (dir != 0) {
      moveCursor(rows, dir);
      return true;
    }
    if (side != 0) {
      stepRow(rows, at, side);
      return true;
    }
    if (b == PadButton.south) {
      activate(context, rows, at);
      return true;
    }
    return false;
  }

  // (While a grid is open, the camera and the help still work.)
  static bool _passes(PadButton b) =>
      b == PadButton.r3 || b == PadButton.l3 || b == PadButton.select;

  /// What the panel's buttons do now, for the legend.
  List<LegendItem> legend() {
    final l = layer;
    if (l is GridLayer) {
      final r = rowOf(this.rows(), l);
      final many = r is ChoiceRow && r.kind == ChoiceKind.many;
      return [
        (
          buttons: const [PadButton.up, PadButton.down],
          keys: '↑↓←→',
          label: 'Move',
        ),
        if (r != null && cellCount(r) > l.cols * 3)
          (
            buttons: const [PadButton.l1, PadButton.r1],
            keys: 'Q E',
            label: 'Jump',
          ),
        (
          buttons: const [PadButton.south],
          keys: 'Enter',
          label: many ? 'On / off' : 'Choose',
        ),
        (
          buttons: const [PadButton.east],
          keys: 'Esc',
          label: many ? 'Done' : 'Cancel',
        ),
      ];
    }
    if (l is PickerLayer) {
      return [
        (
          buttons: const [PadButton.up, PadButton.down],
          keys: '↑↓',
          label: 'Move',
        ),
        (
          buttons: const [PadButton.left, PadButton.right],
          keys: '←→',
          label: 'Adjust',
        ),
        (buttons: const [PadButton.south], keys: 'Enter', label: 'OK'),
        (buttons: const [PadButton.east], keys: 'Esc', label: 'Back'),
      ];
    }
    final rows = this.rows();
    final at = cursorIn(rows);
    final r = at < 0 ? null : rows[at];
    final many = rows.where((r) => r.selectable).length > 1;
    return [
      if (many)
        (
          buttons: const [PadButton.up, PadButton.down],
          keys: '↑↓',
          label: 'Move',
        ),
      if (r != null && r.steps)
        (
          buttons: const [PadButton.left, PadButton.right],
          keys: '←→',
          label: r is NumberRow ? 'Adjust' : 'Change',
        ),
      if (r is ChoiceRow && r.opensGrid)
        (
          buttons: const [PadButton.south],
          keys: 'Enter',
          label: r.kind == ChoiceKind.add ? 'Add…' : 'All choices',
        )
      else if (r is ColourRow)
        (buttons: const [PadButton.south], keys: 'Enter', label: 'Swatches')
      else if (r is SwitchRow)
        (buttons: const [PadButton.south], keys: 'Enter', label: 'Switch')
      else if (r is ActionRow && r.enabled)
        (buttons: const [PadButton.south], keys: 'Enter', label: 'Select'),
    ];
  }
}

extension on ColourRow {
  /// The grid cell of colour [k] (the custom cell comes first).
  int colourCell(int k) => k < 0 ? -1 : k + (custom ? 1 : 0);
}

// ------------------------------------------------------------ drawing

/// The panel: the page's [rows] (or the grid or mixer open over them).
class RowPanel extends StatefulWidget {
  const RowPanel({
    super.key,
    required this.nav,
    required this.rows,
    required this.showCursor,
    this.compact = false,
  });
  final PanelNav nav;
  final List<PageRow> rows;

  /// Whether to draw the cursor (not while fingers are used).
  final bool showCursor;
  final bool compact;

  @override
  State<RowPanel> createState() => _RowPanelState();
}

class _RowPanelState extends State<RowPanel> {
  final _scroll = ScrollController();
  final _gridScroll = ScrollController();
  var _keys = <GlobalKey>[];
  var _cellKeys = <GlobalKey>[];
  String _shown = '';

  PanelNav get nav => widget.nav;

  @override
  void dispose() {
    _scroll.dispose();
    _gridScroll.dispose();
    super.dispose();
  }

  /// Keeps the cursor's row (or cell) in view after it moves.
  void _follow(String what, GlobalKey? key, ScrollController sc, bool top) {
    if (what == _shown) return;
    final first = _shown.split('|').first != what.split('|').first;
    _shown = what;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (top) {
        if (sc.hasClients) sc.jumpTo(0);
        return;
      }
      final c = key?.currentContext;
      if (c == null) return;
      final d = first ? Duration.zero : const Duration(milliseconds: 90);
      Scrollable.ensureVisible(
        c,
        duration: d,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        c,
        duration: d,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final l = nav.layer;
    if (l != null) {
      final r = nav.rowOf(rows, l);
      if (l is GridLayer && r != null) return _grid(l, r);
      if (l is PickerLayer && r is ColourRow) return _picker(l, r);
    }
    final at = nav.cursorIn(rows);
    if (_keys.length != rows.length) {
      _keys = [for (final _ in rows) GlobalKey()];
    }
    final firstSel = rows.indexWhere((r) => r.selectable);
    _follow(
      'list:${nav.page}|$at',
      at < 0 ? null : _keys[at],
      _scroll,
      at <= firstSel,
    );
    final help = at < 0 ? null : rows[at].help;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(2, 6, 8, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, r) in rows.indexed)
                    KeyedSubtree(
                      key: _keys[i],
                      child: RowTile(
                        row: r,
                        cursor: widget.showCursor && i == at,
                        compact: widget.compact,
                        onTap: () => nav.activate(context, rows, i),
                        onStep: (d) => nav.stepRow(rows, i, d),
                        onPoint: () => nav.setCursor(rows, i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (help != null && !widget.compact && widget.showCursor)
          Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Cc.line)),
            ),
            child: Text(
              help,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Cc.small(16, color: Cc.dim),
            ),
          ),
      ],
    );
  }

  Widget _header(
    String title,
    String? position, {
    Widget? trailing,
    String? under,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        InkWell(
          key: const Key('gridBack'),
          canRequestFocus: false,
          onTap: nav.back,
          child: Container(
            width: fingerSize,
            height: fingerSize,
            decoration: BoxDecoration(
              color: Cc.night,
              border: Border.all(color: Cc.line, width: 1.5),
            ),
            child: const Icon(Icons.arrow_back, color: Cc.amber),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Cc.head(widget.compact ? 16 : 22, color: Cc.amber),
              ),
              if (under != null)
                Text(under, maxLines: 1, style: Cc.small(13, color: Cc.text)),
            ],
          ),
        ),
        if (position != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              position,
              style: Cc.small(widget.compact ? 14 : 18, color: Cc.text),
            ),
          ),
        ?trailing,
      ],
    ),
  );

  Widget _grid(GridLayer l, PageRow r) {
    final n = PanelNav.cellCount(r);
    if (_cellKeys.length != n) {
      _cellKeys = [for (var i = 0; i < n; i++) GlobalKey()];
    }
    final at = l.at.clamp(0, math.max(0, n - 1)).toInt();
    _follow(
      'grid:${nav.page}/${l.rowId}|$at',
      n == 0 ? null : _cellKeys[at],
      _gridScroll,
      false,
    );
    final title = r is ChoiceRow ? (r.gridTitle ?? r.label) : r.label;
    final colour = r is ColourRow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(title, '${at + 1}/$n'),
        Container(height: 2, color: Cc.cyan),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth - 10;
              final tile = colour
                  ? (widget.compact ? 52.0 : 72.0)
                  : (widget.compact ? 100.0 : 150.0) *
                        (r is ChoiceRow ? r.tile : 1);
              final pictures =
                  r is ChoiceRow && r.choices.any((c) => c.picture != null);
              final cols = (w / tile).floor().clamp(
                colour ? 3 : (pictures ? 2 : 1),
                12,
              );
              l.cols = cols;
              final size = (w - (cols - 1) * 6) / cols;
              return Scrollbar(
                controller: _gridScroll,
                child: SingleChildScrollView(
                  controller: _gridScroll,
                  padding: const EdgeInsets.fromLTRB(2, 2, 8, 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < n; i++)
                        KeyedSubtree(
                          key: _cellKeys[i],
                          child: switch (r) {
                            ChoiceRow() => _ChoiceTile(
                              choice: r.choices[i],
                              width: size,
                              picture: pictures,
                              cursor: i == at,
                              onTap: () => nav.pickCell(i),
                              onHover: () => nav.setCell(i),
                            ),
                            ColourRow() => _SwatchTile(
                              row: r,
                              cell: i,
                              size: size,
                              cursor: i == at,
                              onTap: () => nav.pickCell(i),
                              onHover: () => nav.setCell(i),
                            ),
                            _ => const SizedBox(),
                          },
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _picker(PickerLayer l, ColourRow r) {
    final rows = nav.pickerRows(l, r);
    final c = l.color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // (The colour being mixed sits in the heading, so the three
        // sliders and both buttons fit under it without scrolling.)
        _header(
          widget.compact ? r.label : '${r.label}: your own',
          null,
          under: widget.compact ? hexOf(c) : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 8),
              Container(
                width: widget.compact ? 56 : 72,
                height: widget.compact ? 40 : 44,
                decoration: BoxDecoration(
                  color: Color(c),
                  border: Border.all(color: Cc.text, width: 2),
                ),
              ),
              if (!widget.compact) ...[
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(hexOf(c), style: Cc.head(19)),
                    Text(
                      'R ${(c >> 16) & 255}  G ${(c >> 8) & 255}  B ${c & 255}',
                      style: Cc.small(14, color: Cc.dim),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Container(height: 2, color: Cc.cyan),
        const SizedBox(height: 6),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(2, 2, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, pr) in rows.indexed)
                  RowTile(
                    row: pr,
                    cursor: widget.showCursor && i == l.at,
                    compact: widget.compact,
                    onPoint: () {
                      l.at = i;
                      setState(() {});
                    },
                    onTap: () {
                      l.at = i;
                      if (pr is ActionRow) pr.run(context);
                      setState(() {});
                    },
                    onStep: (d) {
                      l.at = i;
                      pr.step(d);
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One row as drawn: its name, then "◀ value ▶" (or a button, a
/// heading, a note). [cursor]: the controller's cursor is on it.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.row,
    required this.cursor,
    required this.onTap,
    required this.onStep,
    required this.onPoint,
    this.compact = false,
  });
  final PageRow row;
  final bool cursor, compact;
  final VoidCallback onTap, onPoint;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final r = row;
    if (r is HeadingRow) return SectionTitle(r.label);
    if (r is NoteRow) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
        child: Text(
          r.label,
          style: Cc.small(compact ? 13 : 17, color: r.warn ? Cc.amber : Cc.dim),
        ),
      );
    }
    final pad = padUi(context);
    final big = !compact;
    final edge = cursor ? Cc.cyan : Cc.line;
    final body = r is ActionRow ? _action(r, pad) : _valued(context, r, pad);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: cursor
                ? const [Color(0xFF34338C), Color(0xFF232262)]
                : const [Cc.night, Cc.night],
          ),
          border: Border.all(color: edge, width: cursor ? 3 : 1.5),
          boxShadow: [
            if (cursor)
              BoxShadow(color: Cc.cyan.withValues(alpha: 0.45), blurRadius: 12),
          ],
        ),
        child: Stack(
          children: [
            body,
            if (cursor)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(width: big ? 6 : 4, color: Cc.cyan),
              ),
          ],
        ),
      ),
    );
  }

  Widget _action(ActionRow r, PadKind? pad) {
    final ink = r.enabled ? (cursor ? Cc.text : Cc.amber) : Cc.line;
    return InkWell(
      key: r.key,
      canRequestFocus: false,
      onTap: r.enabled ? onTap : null,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? fingerSize : 62),
        padding: EdgeInsets.fromLTRB(compact ? 12 : 16, 4, 10, 4),
        child: Row(
          children: [
            Icon(
              r.icon ?? Icons.chevron_right,
              color: ink,
              size: compact ? 22 : 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                r.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Cc.head(compact ? 15 : 20, color: ink),
              ),
            ),
            if (r.value != null)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    r.value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Cc.small(compact ? 13 : 17, color: Cc.dim),
                  ),
                ),
              ),
            if (cursor && pad != null && r.enabled)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: PadGlyph(PadButton.south, pad, size: compact ? 22 : 28),
              ),
          ],
        ),
      ),
    );
  }

  Widget _valued(BuildContext context, PageRow r, PadKind? pad) {
    final finger = fingerUi(context);
    final labelStyle = Cc.label(
      compact ? 14 : 19,
      color: cursor ? Cc.amber : Cc.dim,
    );
    final opens =
        (r is ChoiceRow && r.opensGrid && r.choices.isNotEmpty) ||
        r is ColourRow;
    final value = _ValueBox(
      key: ValueKey('value:${rowKey(r)}'),
      row: r,
      cursor: cursor,
      compact: compact,
      onTap: onTap,
      opens: opens,
      pad: cursor ? pad : null,
    );
    final arrows = r.steps;
    final controls = Row(
      children: [
        if (arrows)
          _Arrow(
            key: ValueKey('prev:${rowKey(r)}'),
            left: true,
            cursor: cursor,
            onTap: () => onStep(-1),
          ),
        Expanded(child: value),
        if (arrows)
          _Arrow(
            key: ValueKey('next:${rowKey(r)}'),
            left: false,
            cursor: cursor,
            onTap: () => onStep(1),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        // A narrow panel (the Retroid's): the name over the controls.
        final stacked = box.maxWidth < 330;
        final label = Text(
          r.label,
          maxLines: stacked ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: labelStyle,
        );
        if (stacked) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 3, 2, 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(onTap: onPoint, child: label),
                const SizedBox(height: 1),
                // (Finger sized for fingers; with a controller the rows
                // are shorter, so more of them show.)
                SizedBox(
                  height: pad == null ? fingerSize : 38,
                  child: controls,
                ),
              ],
            ),
          );
        }
        return SizedBox(
          height: compact ? 56 : (finger ? 64 : 66),
          child: Row(
            children: [
              SizedBox(
                width: (box.maxWidth * 0.36).clamp(90.0, 200.0),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onPoint,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 6),
                    child: Align(alignment: Alignment.centerLeft, child: label),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: controls,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        );
      },
    );
  }
}

/// A row's ◀ or ▶: one step (finger sized).
class _Arrow extends StatelessWidget {
  const _Arrow({
    super.key,
    required this.left,
    required this.cursor,
    required this.onTap,
  });
  final bool left, cursor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    canRequestFocus: false,
    onTap: onTap,
    child: Container(
      width: fingerSize,
      constraints: const BoxConstraints(minHeight: fingerSize),
      alignment: Alignment.center,
      child: CustomPaint(
        size: compactUi(context) ? const Size(16, 20) : const Size(18, 26),
        painter: _TrianglePainter(
          left: left,
          color: cursor ? Cc.amber : Cc.dim,
        ),
      ),
    ),
  );
}

class _TrianglePainter extends CustomPainter {
  _TrianglePainter({required this.left, required this.color});
  final bool left;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = left
        ? (Path()
            ..moveTo(s.width, 0)
            ..lineTo(0, s.height / 2)
            ..lineTo(s.width, s.height)
            ..close())
        : (Path()
            ..moveTo(0, 0)
            ..lineTo(s.width, s.height / 2)
            ..lineTo(0, s.height)
            ..close());
    canvas.drawPath(p.shift(const Offset(2, 2)), Paint()..color = Cc.bevelLo);
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) =>
      old.color != color || old.left != left;
}

/// The value between a row's arrows: a name with its place in the list,
/// a swatch and its name, a bar, or ON / OFF. A finger on it does what A
/// does (opens the grid, switches).
class _ValueBox extends StatelessWidget {
  const _ValueBox({
    super.key,
    required this.row,
    required this.cursor,
    required this.compact,
    required this.onTap,
    required this.opens,
    this.pad,
  });
  final PageRow row;
  final bool cursor, compact, opens;
  final VoidCallback onTap;
  final PadKind? pad;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final size = compact ? 16.0 : 22.0;
    final ink = cursor ? Cc.text : const Color(0xFFD8D6FF);
    // A value too long for one line ("Cropped track jacket" on a
    // Retroid) goes on two in a smaller size rather than losing its end.
    Widget text(String s) => LayoutBuilder(
      builder: (context, box) {
        final style = Cc.head(size, color: ink);
        final fits =
            !box.hasBoundedWidth ||
            !(TextPainter(
              text: TextSpan(text: s, style: style),
              maxLines: 1,
              textDirection: TextDirection.ltr,
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: box.maxWidth)).didExceedMaxLines;
        return Text(
          s,
          maxLines: fits ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: fits
              ? style
              : Cc.head(size * 0.74, color: ink).copyWith(height: 1.05),
        );
      },
    );
    Widget? sub;
    late Widget main;
    switch (r) {
      case ChoiceRow():
        final at = r.at;
        final sw = at >= 0 ? r.choices[at].swatch : null;
        main = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sw != null) ...[_chip(sw), const SizedBox(width: 6)],
            Flexible(child: text(r.value)),
          ],
        );
        final p = r.position;
        if (p != null) sub = _small(p);
      case ColourRow():
        main = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _chip(r.value),
            const SizedBox(width: 8),
            Flexible(child: text(r.valueName)),
          ],
        );
        final p = r.position;
        if (p != null) sub = _small(p);
      case NumberRow():
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (e) => _drag(context, e.localPosition.dx, r),
          onTapDown: (e) => _drag(context, e.localPosition.dx, r),
          child: _Bar(
            fraction: r.fraction,
            text: r.text,
            cursor: cursor,
            compact: compact,
          ),
        );
      case SwitchRow():
        main = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: r.value ? Cc.amber : Cc.bevelLo,
                border: Border.all(color: r.value ? Cc.orange : Cc.line),
                boxShadow: [
                  if (r.value)
                    BoxShadow(
                      color: Cc.amber.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            text(r.value ? 'ON' : 'OFF'),
          ],
        );
      default:
        main = const SizedBox();
    }
    return InkWell(
      canRequestFocus: false,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: fingerSize),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            Expanded(
              // (Shrunk to fit when a long value wraps in a narrow panel.)
              child: LayoutBuilder(
                builder: (context, box) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: box.maxWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [main, ?sub],
                    ),
                  ),
                ),
              ),
            ),
            if (opens)
              pad != null
                  ? PadGlyph(PadButton.south, pad!, size: compact ? 20 : 28)
                  : Icon(
                      Icons.apps,
                      size: compact ? 18 : 24,
                      color: cursor ? Cc.cyan : Cc.line,
                    ),
          ],
        ),
      ),
    );
  }

  Widget _small(String s) => Text(
    s,
    style: Cc.small(compact ? 12 : 15, color: cursor ? Cc.cyan : Cc.dim),
  );

  Widget _chip(int? c) => Container(
    width: compact ? 16 : 24,
    height: compact ? 16 : 24,
    decoration: BoxDecoration(
      color: c == null ? Cc.ink : Color(c),
      border: Border.all(color: Cc.text, width: 1.5),
    ),
    child: c == null
        ? const Icon(Icons.auto_awesome, size: 11, color: Cc.dim)
        : null,
  );

  void _drag(BuildContext context, double x, NumberRow r) {
    final w = (context.findRenderObject() as RenderBox?)?.size.width ?? 1;
    r.setFraction((x - 8) / math.max(1, w - 16));
  }
}

/// A number as a bar with its value over it.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.text,
    required this.cursor,
    required this.compact,
  });
  final double fraction;
  final String text;
  final bool cursor, compact;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: fingerSize),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    alignment: Alignment.center,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          text,
          style: Cc.head(compact ? 15 : 19, color: cursor ? Cc.text : Cc.dim),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: compact ? 8 : 12,
          child: CustomPaint(
            size: Size.infinite,
            painter: _BarPainter(fraction, cursor),
          ),
        ),
      ],
    ),
  );
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.t, this.cursor);
  final double t;
  final bool cursor;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(r, Paint()..color = Cc.bevelLo);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, s.width * t.clamp(0, 1), s.height),
      Paint()..color = cursor ? Cc.orange : const Color(0xFFB05A1A),
    );
    final x = s.width * t.clamp(0, 1);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(x.clamp(3, s.width - 3), s.height / 2),
        width: 6,
        height: s.height + 6,
      ),
      Paint()..color = cursor ? Cc.amber : Cc.dim,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.t != t || old.cursor != cursor;
}

/// A cell of a choice grid: the picture (or the name), the name under
/// it, orange if chosen, cyan under the cursor.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.choice,
    required this.width,
    required this.picture,
    required this.cursor,
    required this.onTap,
    required this.onHover,
  });
  final Choice choice;
  final double width;
  final bool picture, cursor;
  final VoidCallback onTap, onHover;

  @override
  Widget build(BuildContext context) {
    final sel = choice.selected;
    final edge = cursor
        ? Cc.cyan
        : sel
        ? Cc.orange
        : Cc.line;
    final small = width < 110;
    final note = choice.note;
    final label = Text(
      note == null ? choice.label : '${choice.label}\n$note',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: Cc.label(
        small ? 13 : 16,
        color: sel
            ? Cc.ink
            : note != null
            ? Cc.dim
            : Cc.text,
      ).copyWith(height: 1.05),
    );
    final tile = SizedBox(
      width: width,
      child: InkWell(
        canRequestFocus: false,
        onTap: onTap,
        onHover: (h) {
          if (h) onHover();
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sel
                  ? const [Color(0xFF3A3990), Cc.panelHi]
                  : const [Color(0xFF232262), Cc.night],
            ),
            border: Border.all(color: edge, width: cursor || sel ? 3 : 1.5),
            boxShadow: [
              if (cursor)
                BoxShadow(
                  color: Cc.cyan.withValues(alpha: 0.6),
                  blurRadius: 12,
                ),
            ],
          ),
          child: picture
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: ClipRect(
                        child: Opacity(
                          opacity: note == null ? 1 : 0.35,
                          child: choice.picture?.call() ?? _nameArt(choice),
                        ),
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      height: small ? 32 : 40,
                      color: sel ? Cc.orange : Colors.transparent,
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      child: label,
                    ),
                  ],
                )
              : Container(
                  constraints: const BoxConstraints(minHeight: fingerSize),
                  color: sel ? Cc.orange : null,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (choice.swatch != null)
                        Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: Color(choice.swatch!),
                            border: Border.all(color: Cc.bevelLo),
                          ),
                        ),
                      Expanded(child: label),
                    ],
                  ),
                ),
        ),
      ),
    );
    final tip = note ?? choice.tip;
    return tip == null ? tile : Tooltip(message: tip, child: tile);
  }

  static Widget _nameArt(Choice c) => Container(
    color: c.swatch == null ? Cc.night : Color(c.swatch!),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(6),
    child: Text(
      c.label,
      textAlign: TextAlign.center,
      style: Cc.head(16, color: Cc.dim),
    ),
  );
}

/// A cell of a colour grid: the custom mixer first, "none", then the
/// palette.
class _SwatchTile extends StatelessWidget {
  const _SwatchTile({
    required this.row,
    required this.cell,
    required this.size,
    required this.cursor,
    required this.onTap,
    required this.onHover,
  });
  final ColourRow row;
  final int cell;
  final double size;
  final bool cursor;
  final VoidCallback onTap, onHover;

  @override
  Widget build(BuildContext context) {
    final custom = row.custom && cell == 0;
    final k = row.custom ? cell - 1 : cell;
    final c = custom
        ? (row.isCustom ? row.value : null)
        : (k >= 0 && k < row.cells.length ? row.cells[k] : null);
    final sel = custom ? row.isCustom : row.at == k;
    final none = !custom && c == null;
    final name = custom
        ? 'Your own…'
        : none
        ? row.noneLabel
        : row.palette.firstWhere((p) => p.$2 == c, orElse: () => ('', 0)).$1;
    final dark = c == null || Color(c).computeLuminance() < 0.5;
    final tile = InkWell(
      canRequestFocus: false,
      onTap: onTap,
      onHover: (h) {
        if (h) onHover();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c == null ? Cc.night : Color(c),
          border: Border.all(
            color: cursor
                ? Cc.cyan
                : sel
                ? Cc.amber
                : Cc.bevelLo,
            width: cursor || sel ? 3.5 : 1.5,
          ),
          boxShadow: [
            if (cursor)
              BoxShadow(color: Cc.cyan.withValues(alpha: 0.7), blurRadius: 12),
          ],
        ),
        child: custom
            ? Icon(Icons.colorize, color: dark ? Cc.amber : Cc.ink, size: 24)
            : none
            ? const Icon(Icons.auto_awesome, color: Cc.dim, size: 22)
            : sel
            ? Icon(Icons.check, color: dark ? Cc.text : Cc.ink, size: 26)
            : null,
      ),
    );
    return Tooltip(message: name.isEmpty ? hexOf(c ?? 0) : name, child: tile);
  }
}

/// The help screen (Select): what every button does.
class PadHelp extends StatelessWidget {
  const PadHelp({super.key, required this.kind, required this.items});
  final PadKind? kind;
  final List<LegendItem> items;

  @override
  Widget build(BuildContext context) {
    final k = kind;
    final big = !compactUi(context);
    return Material(
      color: Cc.ink.withValues(alpha: 0.88),
      child: Center(
        child: BevelPanel(
          padding: EdgeInsets.all(big ? 24 : 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('CONTROLS', style: Cc.title(28, color: Cc.amber)),
                  const SizedBox(height: 10),
                  for (final it in items)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: big ? 4 : 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: big ? 130 : 100,
                            child: Wrap(
                              spacing: 4,
                              children: [
                                if (k != null)
                                  for (final b in it.buttons)
                                    PadGlyph(b, k, size: big ? 30 : 24)
                                else
                                  KeyGlyph(it.keys, size: big ? 26 : 22),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Text(
                              it.label,
                              style: Cc.label(big ? 19 : 15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Press any button to close.',
                    style: Cc.small(big ? 17 : 14, color: Cc.dim),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
