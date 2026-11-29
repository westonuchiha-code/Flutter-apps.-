/// Page layouts as a tree of splits: rows (stacked top to bottom) or
/// columns (side by side), each child with a weight. Leaves are panels, in
/// reading order (depth first). Gutters between children can be dragged.
///
/// All geometry is whole pixels. The page has a margin as wide as the
/// gutters all round, so every panel is surrounded by plain gutter colour
/// (what comic readers look for to find panels).
library;

import 'dart:math' as math;

/// Whole-pixel rectangle.
class IRect {
  const IRect(this.x, this.y, this.w, this.h);
  final int x, y, w, h;

  int get right => x + w;
  int get bottom => y + h;
  bool contains(int px, int py) =>
      px >= x && py >= y && px < right && py < bottom;

  @override
  bool operator ==(Object other) =>
      other is IRect &&
      other.x == x &&
      other.y == y &&
      other.w == w &&
      other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);

  @override
  String toString() => 'IRect($x, $y, $w×$h)';
}

/// Smallest panel side a gutter drag leaves (pixels).
const minPanel = 12;

sealed class LayoutNode {
  int get leafCount;
  Map<String, Object?> toJson();
  LayoutNode copy();

  static LayoutNode fromJson(Object? j) {
    if (j is Map && j['split'] is String) {
      final kids = [
        for (final c in _list(j['children'])) LayoutNode.fromJson(c),
      ];
      if (kids.isEmpty) return Leaf();
      final ws = [
        for (final w in _list(j['weights']))
          if (w is num) w.toDouble(),
      ];
      return Split(
        rows: j['split'] == 'rows',
        children: kids,
        weights: ws.length == kids.length ? ws : null,
      );
    }
    return Leaf();
  }
}

class Leaf extends LayoutNode {
  @override
  int get leafCount => 1;
  @override
  Map<String, Object?> toJson() => {'panel': true};
  @override
  Leaf copy() => Leaf();
}

class Split extends LayoutNode {
  Split({required this.rows, required this.children, List<double>? weights})
    : weights = weights ?? List.filled(children.length, 1.0);

  /// True: children stacked top to bottom; false: side by side.
  final bool rows;
  final List<LayoutNode> children;
  final List<double> weights;

  @override
  int get leafCount => children.fold(0, (n, c) => n + c.leafCount);

  @override
  Map<String, Object?> toJson() => {
    'split': rows ? 'rows' : 'columns',
    'weights': [for (final w in weights) double.parse(w.toStringAsFixed(5))],
    'children': [for (final c in children) c.toJson()],
  };

  @override
  Split copy() => Split(
    rows: rows,
    children: [for (final c in children) c.copy()],
    weights: List.of(weights),
  );
}

/// Sizes of [n] parts sharing [length] with [gutter] between them, by
/// [weights]; whole pixels that add up exactly.
List<int> splitSizes(int length, int gutter, List<double> weights) {
  final n = weights.length;
  final content = math.max(0, length - gutter * (n - 1));
  final total = weights.fold(0.0, (a, b) => a + math.max(0.0001, b));
  final out = <int>[];
  var acc = 0.0, prev = 0;
  for (var i = 0; i < n; i++) {
    acc += math.max(0.0001, weights[i]);
    final edge = i == n - 1 ? content : (content * acc / total).round();
    out.add(edge - prev);
    prev = edge;
  }
  return out;
}

/// A gutter between two children of a split, for dragging.
class Gutter {
  const Gutter(this.path, this.index, this.rect, this.rows, this.span);

  /// Child indexes from the root to the split.
  final List<int> path;

  /// Between child [index] and [index] + 1.
  final int index;

  /// The gutter strip on the page.
  final IRect rect;

  /// True if the split stacks rows (the gutter is horizontal, dragged up
  /// and down).
  final bool rows;

  /// The split's rectangle (its extent along the drag).
  final IRect span;
}

class PageGeometry {
  PageGeometry(this.panels, this.gutters);
  final List<IRect> panels;
  final List<Gutter> gutters;

  /// Index of the panel under a page pixel, or -1.
  int panelAt(int x, int y) {
    for (var i = 0; i < panels.length; i++) {
      if (panels[i].contains(x, y)) return i;
    }
    return -1;
  }
}

/// Panel rectangles (reading order) and gutters of [root] on a
/// [width]×[height] page.
PageGeometry pageGeometry(LayoutNode root, int width, int height, int gutter) {
  final panels = <IRect>[], gutters = <Gutter>[];
  void walk(LayoutNode n, IRect r, List<int> path) {
    switch (n) {
      case Leaf():
        panels.add(r);
      case Split():
        final sizes = splitSizes(n.rows ? r.h : r.w, gutter, n.weights);
        var at = n.rows ? r.y : r.x;
        for (var i = 0; i < n.children.length; i++) {
          final s = sizes[i];
          final child = n.rows
              ? IRect(r.x, at, r.w, s)
              : IRect(at, r.y, s, r.h);
          walk(n.children[i], child, [...path, i]);
          at += s;
          if (i < n.children.length - 1) {
            gutters.add(
              Gutter(
                path,
                i,
                n.rows
                    ? IRect(r.x, at, r.w, gutter)
                    : IRect(at, r.y, gutter, r.h),
                n.rows,
                r,
              ),
            );
            at += gutter;
          }
        }
    }
  }

  final m = gutter;
  walk(
    root,
    IRect(m, m, math.max(1, width - 2 * m), math.max(1, height - 2 * m)),
    const [],
  );
  return PageGeometry(panels, gutters);
}

Split? _splitAt(LayoutNode root, List<int> path) {
  var n = root;
  for (final i in path) {
    if (n is! Split || i >= n.children.length) return null;
    n = n.children[i];
  }
  return n is Split ? n : null;
}

/// Moves gutter [g] by [delta] pixels (down/right positive), keeping both
/// neighbours at least [minPanel] (or as they were, if already smaller).
/// Returns whether anything changed.
bool dragGutter(LayoutNode root, Gutter g, int delta, int gutter) {
  final split = _splitAt(root, g.path);
  if (split == null || g.index + 1 >= split.children.length) return false;
  final length = split.rows ? g.span.h : g.span.w;
  final sizes = splitSizes(length, gutter, split.weights);
  final a = sizes[g.index], b = sizes[g.index + 1];
  final lo = math.min(a, minPanel), hi = a + b - math.min(b, minPanel);
  final na = (a + delta).clamp(lo, math.max(lo, hi)).toInt();
  if (na == a) return false;
  sizes[g.index] = na;
  sizes[g.index + 1] = a + b - na;
  for (var i = 0; i < sizes.length; i++) {
    split.weights[i] = sizes[i].toDouble();
  }
  return true;
}

/// Evens out every split (all weights equal).
void evenOut(LayoutNode n) {
  if (n is Split) {
    n.weights.fillRange(0, n.weights.length, 1);
    n.children.forEach(evenOut);
  }
}

Leaf _l() => Leaf();
Split _rows(List<LayoutNode> c, [List<double>? w]) =>
    Split(rows: true, children: c, weights: w);
Split _cols(List<LayoutNode> c, [List<double>? w]) =>
    Split(rows: false, children: c, weights: w);

/// Layout names in the order the app offers them.
const templateNames = [
  '1 panel',
  '2 rows',
  '2 columns',
  '3 rows',
  '1 + 2',
  '2 + 1',
  '2 × 2',
  '4-panel strip',
  '2 + 3',
  '2 × 3',
  'Classic 6',
];

/// Number of panels each template makes.
int templatePanels(String name) => templateFor(name).leafCount;

/// A fresh layout. The 4-panel strip runs along the page's long side
/// (four rows on a tall page, four columns on a strip).
LayoutNode templateFor(String name, {bool landscape = false}) {
  return switch (name) {
    '1 panel' => _l(),
    '2 rows' => _rows([_l(), _l()]),
    '2 columns' => _cols([_l(), _l()]),
    '3 rows' => _rows([_l(), _l(), _l()]),
    '1 + 2' => _rows(
      [
        _l(),
        _cols([_l(), _l()]),
      ],
      [1.2, 1],
    ),
    '2 + 1' => _rows(
      [
        _cols([_l(), _l()]),
        _l(),
      ],
      [1, 1.2],
    ),
    '2 × 2' => _rows([
      _cols([_l(), _l()]),
      _cols([_l(), _l()]),
    ]),
    '4-panel strip' =>
      landscape
          ? _cols([_l(), _l(), _l(), _l()])
          : _rows([_l(), _l(), _l(), _l()]),
    '2 + 3' => _rows([
      _cols([_l(), _l()]),
      _cols([_l(), _l(), _l()]),
    ]),
    '2 × 3' => _rows([
      _cols([_l(), _l()]),
      _cols([_l(), _l()]),
      _cols([_l(), _l()]),
    ]),
    'Classic 6' => _rows([
      _cols([_l(), _l()], [1, 1.6]),
      _l(),
      _cols([_l(), _l(), _l()]),
    ]),
    _ => _l(),
  };
}

List<Object?> _list(Object? v) => v is List ? v : const [];
