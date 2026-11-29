// The pattern grid: rows × channels of "C-4 01 F 037" cells, the cursor row
// fixed in the middle (classic tracker scrolling), highlights every beat
// and bar, the play row, the selection, and per-channel headers with mute,
// solo and a scope.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../model/song.dart';

/// Fixed tracker colours (the grid stays dark in light mode too).
class GridColors {
  static const bg = Color(0xFF14161C);
  static const beat = Color(0xFF1C2030);
  static const bar = Color(0xFF262C42);
  static const cursorRow = Color(0xFF2E3A66);
  static const playRow = Color(0xFF5A2E46);
  static const select = Color(0x553A8CFF);
  static const cursor = Color(0xFF8FB4FF);
  static const rowNum = Color(0xFF6C7488);
  static const rowNumBar = Color(0xFFB8C0D4);
  static const note = Color(0xFFE8ECF4);
  static const inst = Color(0xFF7FC8FF);
  static const vol = Color(0xFF8EE08A);
  static const fx = Color(0xFFFFB45A);
  static const dim = Color(0xFF3A4052);
  static const header = Color(0xFF1E222C);
  static const scope = Color(0xFF5AE0B0);
  static const muted = Color(0xFF59606E);
}

const monoFamily = 'monospace';
const monoFallback = ['Consolas', 'Courier New', 'DejaVu Sans Mono'];

/// Character positions of the fields inside a channel ("C-4 01 F 037 ").
const _fieldX = [0, 4, 5, 7, 9, 10, 11];
const _fieldW = [3, 1, 1, 1, 1, 1, 1];
const channelChars = 13;
const rowNumChars = 3;

class Metrics {
  Metrics(this.fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: 'MMMMMMMMMM',
        style: TextStyle(
          fontFamily: monoFamily,
          fontFamilyFallback: monoFallback,
          fontSize: fontSize,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    charW = tp.width / 10;
    rowH = (fontSize * 1.45).roundToDouble();
    channelW = channelChars * charW;
  }

  Metrics._spread(Metrics m, this.channelW)
    : fontSize = m.fontSize,
      charW = m.charW,
      rowH = m.rowH;

  final double fontSize;
  late final double charW;
  late final double rowH;

  /// Width of one channel column (at least [channelChars] characters).
  late final double channelW;

  double get rowNumW => rowNumChars * charW;

  /// The same font with wider channel columns.
  Metrics spread(double width) =>
      width <= channelW ? this : Metrics._spread(this, width);

  /// Font size that fits [channels] channels into [width] (10.5 to [max]).
  static Metrics fit(double width, int channels, {double max = 15}) {
    for (var f = max; f > 10; f -= 0.5) {
      final m = _known[f] ??= Metrics(f);
      if (m.rowNumW + m.channelW * channels <= width) return m;
    }
    return _known[10.5] ??= Metrics(10.5);
  }

  static final _known = <double, Metrics>{};
}

class PatternView extends StatefulWidget {
  const PatternView({super.key, required this.c, this.compact = false});

  final TrackerController c;
  final bool compact;

  @override
  State<PatternView> createState() => _PatternViewState();
}

class _PatternViewState extends State<PatternView> {
  int _first = 0;
  double _dragRows = 0;

  TrackerController get c => widget.c;

  void _tap(Offset p, Metrics m, double height, int visible) {
    final center = (height / 2 / m.rowH).floor();
    final dy = (p.dy / m.rowH).floor() - center;
    final x = p.dx - m.rowNumW;
    if (x < 0) {
      c.setCursor(row: c.row + dy);
      return;
    }
    final chOff = (x / m.channelW).floor();
    final ch = _first + chOff;
    if (ch >= c.channels || chOff >= visible) return;
    final cx = (x - chOff * m.channelW) / m.charW;
    var col = Col.note;
    for (var i = 0; i < _fieldX.length; i++) {
      if (cx >= _fieldX[i] - 0.5) col = Col.values[i];
    }
    c.clearSelection();
    c.setCursor(row: c.row + dy, ch: ch, col: col);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final channels = c.channels;
          final wide = box.maxWidth > 900;
          final base = Metrics.fit(
            box.maxWidth,
            wide ? channels : math.min(channels, 4),
            max: wide ? 20 : 15,
          );
          final visible = math.max(
            1,
            math.min(
              channels,
              ((box.maxWidth - base.rowNumW) / base.channelW).floor(),
            ),
          );
          // Room to spare: wider columns (up to 1.6×), cells stay aligned.
          final m = base.spread(
            math.min(
              base.channelW * 1.6,
              (box.maxWidth - base.rowNumW - 8) / visible,
            ),
          );
          if (c.ch < _first) _first = c.ch;
          if (c.ch >= _first + visible) _first = c.ch - visible + 1;
          _first = _first.clamp(0, math.max(0, channels - visible));
          final headerH = widget.compact ? 26.0 : 44.0;
          return Container(
            color: GridColors.bg,
            child: Column(
              children: [
                SizedBox(
                  height: headerH,
                  child: _Header(
                    c: c,
                    m: m,
                    first: _first,
                    visible: visible,
                    compact: widget.compact,
                    onScroll: (d) => setState(
                      () => _first = (_first + d).clamp(
                        0,
                        math.max(0, channels - visible),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, inner) => Listener(
                      onPointerSignal: (e) {
                        if (e is PointerScrollEvent) {
                          c.moveRow(e.scrollDelta.dy > 0 ? 1 : -1);
                        }
                      },
                      child: GestureDetector(
                        onTapDown: (d) =>
                            _tap(d.localPosition, m, inner.maxHeight, visible),
                        onVerticalDragStart: (_) => _dragRows = 0,
                        onVerticalDragUpdate: (d) {
                          _dragRows -= d.delta.dy / m.rowH;
                          final whole = _dragRows.truncate();
                          if (whole != 0) {
                            _dragRows -= whole;
                            c.moveRow(whole);
                          }
                        },
                        child: CustomPaint(
                          size: Size(inner.maxWidth, inner.maxHeight),
                          painter: _GridPainter(c, m, _first, visible),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.c,
    required this.m,
    required this.first,
    required this.visible,
    required this.compact,
    required this.onScroll,
  });

  final TrackerController c;
  final Metrics m;
  final int first, visible;
  final bool compact;
  final void Function(int d) onScroll;

  @override
  Widget build(BuildContext context) {
    final channels = c.machine.channels;
    final small = TextStyle(
      fontSize: compact ? 10 : 11,
      color: GridColors.rowNumBar,
      fontWeight: FontWeight.w600,
    );
    return Container(
      color: GridColors.header,
      // The columns are sized to the grid below; on a narrower screen (or
      // with wider fonts) the last one is clipped, as the grid is.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            SizedBox(
              width: m.rowNumW,
              child: first > 0
                  ? InkWell(
                      onTap: () => onScroll(-1),
                      child: const Icon(
                        Icons.chevron_left,
                        size: 18,
                        color: GridColors.rowNumBar,
                      ),
                    )
                  : null,
            ),
            for (var i = first; i < first + visible && i < channels.length; i++)
              SizedBox(
                width: m.channelW,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _ScopePainter(
                          c.scopes != null && i < c.scopes!.length
                              ? c.scopes![i]
                              : null,
                          c.isMuted(i),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            channels[i].name,
                            style: small.copyWith(
                              color: c.isMuted(i)
                                  ? GridColors.muted
                                  : (i == c.ch ? GridColors.cursor : null),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _Toggle(
                          label: 'M',
                          on: c.muted.contains(i) && c.solo == null,
                          tooltip: 'Mute ${channels[i].name}',
                          onTap: () => c.toggleMute(i),
                          size: compact ? 20 : 24,
                        ),
                        _Toggle(
                          label: 'S',
                          on: c.solo == i,
                          tooltip: 'Solo ${channels[i].name}',
                          onTap: () => c.toggleSolo(i),
                          size: compact ? 20 : 24,
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ],
                ),
              ),
            if (first + visible < channels.length)
              InkWell(
                onTap: () => onScroll(1),
                child: const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: GridColors.rowNumBar,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.on,
    required this.tooltip,
    required this.onTap,
    required this.size,
  });

  final String label, tooltip;
  final bool on;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        margin: const EdgeInsets.only(left: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? GridColors.fx : const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: size * 0.5,
            fontWeight: FontWeight.bold,
            color: on ? Colors.black : GridColors.rowNumBar,
          ),
        ),
      ),
    ),
  );
}

class _ScopePainter extends CustomPainter {
  _ScopePainter(this.data, this.muted);
  final Float32List? data;
  final bool muted;

  @override
  void paint(Canvas canvas, Size size) {
    final d = data;
    if (d == null || d.isEmpty) return;
    // Volume register over the last frames, newest on the right.
    final w = size.width / d.length;
    final paint = Paint()
      ..color = (muted ? GridColors.muted : GridColors.scope).withValues(
        alpha: 0.35,
      );
    for (var i = 0; i < d.length; i++) {
      final h = d[i].clamp(0.0, 1.0) * size.height;
      if (h <= 0) continue;
      canvas.drawRect(Rect.fromLTWH(i * w, size.height - h, w + 0.5, h), paint);
    }
  }

  @override
  bool shouldRepaint(_ScopePainter old) =>
      old.data != data || old.muted != muted;
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.c, this.m, this.first, this.visible)
    : _order = c.viewOrder,
      _row = c.viewRow;

  final TrackerController c;
  final Metrics m;
  final int first, visible;
  final int _order, _row;

  static final _cache = <String, TextPainter>{};

  TextPainter _text(String s, Color color) {
    final key = '$s|${color.toARGB32()}|${m.fontSize}';
    return _cache[key] ??= () {
      if (_cache.length > 6000) _cache.clear();
      return TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: monoFamily,
            fontFamilyFallback: monoFallback,
            fontSize: m.fontSize,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final song = c.song;
    final pat = song.patternAt(_order);
    final rowH = m.rowH;
    final center = (size.height / 2 / rowH).floor();
    final rowsOnScreen = (size.height / rowH).ceil() + 1;
    final paint = Paint();
    final cw = m.charW;
    final sel = c.selection;
    final showPlay =
        c.playing && c.playOrder == _order && !(c.follow && c.playRow == _row);
    canvas.clipRect(Offset.zero & size);

    for (var i = 0; i < rowsOnScreen; i++) {
      final r = _row + i - center;
      if (r < 0 || r >= pat.length) continue;
      final y = i * rowH;
      Color? band;
      if (r % song.highlightBar == 0) {
        band = GridColors.bar;
      } else if (r % song.highlight == 0) {
        band = GridColors.beat;
      }
      if (showPlay && r == c.playRow) band = GridColors.playRow;
      if (r == _row) {
        band = c.playing && c.follow
            ? GridColors.playRow
            : GridColors.cursorRow;
      }
      if (band != null) {
        canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, rowH),
          paint..color = band,
        );
      }
      final num = _text(
        hex(r, 2),
        r % song.highlight == 0 ? GridColors.rowNumBar : GridColors.rowNum,
      );
      num.paint(canvas, Offset(cw * 0.3, y + (rowH - num.height) / 2));

      for (var k = 0; k < visible; k++) {
        final ch = first + k;
        if (ch >= pat.channels) break;
        final x0 = m.rowNumW + k * m.channelW;
        if (sel != null && sel.contains(r, ch) && _order == c.orderPos) {
          canvas.drawRect(
            Rect.fromLTWH(x0, y, m.channelW - cw * 0.5, rowH),
            paint..color = GridColors.select,
          );
        }
        final cell = pat.at(ch, r);
        final muted = c.isMuted(ch);
        void field(String s, double xChars, Color color, bool empty) {
          final t = _text(
            s,
            empty ? GridColors.dim : (muted ? GridColors.muted : color),
          );
          t.paint(canvas, Offset(x0 + xChars * cw, y + (rowH - t.height) / 2));
        }

        field(cell.noteText, 0, GridColors.note, cell.note == noteNone);
        field(cell.instText, 4, GridColors.inst, cell.inst < 0);
        field(cell.volText, 7, GridColors.vol, cell.vol < 0);
        field(cell.fxText, 9, GridColors.fx, cell.fx.isEmpty);
      }
    }
    // Channel separators.
    for (var k = 0; k <= visible; k++) {
      final x = m.rowNumW + k * m.channelW - cw * 0.5;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint
          ..color = const Color(0xFF2A3040)
          ..strokeWidth = 1,
      );
    }
    // Cursor box around the field being edited.
    final k = c.ch - first;
    if (k >= 0 && k < visible && !(c.playing && c.follow)) {
      final y = center * rowH;
      final x = m.rowNumW + k * m.channelW + _fieldX[c.col.index] * cw;
      canvas.drawRect(
        Rect.fromLTWH(x - 1, y, _fieldW[c.col.index] * cw + 2, rowH),
        Paint()
          ..color = GridColors.cursor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  // Cells change without the cursor moving: always repaint (cheap, the
  // text is cached).
  @override
  bool shouldRepaint(_GridPainter old) => true;
}
