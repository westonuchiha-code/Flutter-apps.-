import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../balloon.dart';
import '../editor.dart';
import '../fonts.dart';
import '../glyphs.dart';
import '../layout.dart';
import '../model.dart';
import '../render.dart';

/// Background job: a finished page (palette lock and finish).
Uint32List renderFinishedPage((Comic, int, Map<String, GlyphFont>) a) =>
    renderPage(a.$1, a.$2, a.$3);

/// ARGB pixels to a picture (opaque, so no premultiplying needed).
Future<ui.Image> pixelsToImage(Uint32List px, int w, int h) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    px.buffer.asUint8List(px.offsetInBytes, px.lengthInBytes),
    w,
    h,
    ui.PixelFormat.bgra8888,
    done.complete,
  );
  return done.future;
}

GlyphFont fontFor(FontBank fonts, String id) =>
    fonts.fonts[id] ?? fonts.fonts.values.first;

enum _Drag { none, item, tail, gutter, background }

/// The page being edited: tap to select panels, sprites and lettering,
/// drag to move them, drag gutters to resize panels, drag a balloon's dot
/// to aim its tail.
class PageCanvas extends StatefulWidget {
  const PageCanvas({super.key, required this.editor, required this.fonts});
  final Editor editor;
  final FontBank fonts;

  @override
  State<PageCanvas> createState() => _PageCanvasState();
}

class _PageCanvasState extends State<PageCanvas> {
  ui.Image? _image;
  int _gen = 0;
  bool _queued = false;
  Timer? _finishTimer;

  // Current fit of the page in the widget.
  double _scale = 1;
  Offset _origin = Offset.zero;

  _Drag _drag = _Drag.none;
  Gutter? _gutter;
  Offset _acc = Offset.zero;

  Editor get e => widget.editor;

  @override
  void initState() {
    super.initState();
    e.addListener(_changed);
    widget.fonts.addListener(_changed);
    _render();
  }

  @override
  void didUpdateWidget(PageCanvas old) {
    super.didUpdateWidget(old);
    if (old.editor != e) {
      old.editor.removeListener(_changed);
      e.addListener(_changed);
    }
    if (old.fonts != widget.fonts) {
      old.fonts.removeListener(_changed);
      widget.fonts.addListener(_changed);
    }
  }

  @override
  void dispose() {
    e.removeListener(_changed);
    widget.fonts.removeListener(_changed);
    _finishTimer?.cancel();
    _image?.dispose();
    super.dispose();
  }

  void _changed() {
    if (_queued) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      if (mounted) _render();
    });
  }

  void _setImage(ui.Image img, int gen) {
    if (!mounted || gen != _gen) {
      img.dispose();
      return;
    }
    setState(() {
      _image?.dispose();
      _image = img;
    });
  }

  Future<void> _render() async {
    final gen = ++_gen;
    final c = e.comic, index = e.pageIndex;
    widget.fonts.need([
      for (final p in e.page.panels)
        for (final l in p.letters) (l.font, l.text),
    ]);
    final fonts = Map.of(widget.fonts.fonts);
    final px = renderPage(c, index, fonts, finished: false);
    _setImage(await pixelsToImage(px, c.width, c.height), gen);
    _finishTimer?.cancel();
    if ((c.palette != null || c.finish != null) && !e.dragging) {
      _finishTimer = Timer(const Duration(milliseconds: 200), () async {
        if (gen != _gen) return;
        try {
          final done = await runInBackground(renderFinishedPage, (
            c,
            index,
            fonts,
          ));
          if (gen != _gen) return;
          _setImage(await pixelsToImage(done, c.width, c.height), gen);
        } catch (_) {
          // Keep the plain preview.
        }
      });
    }
  }

  // ---- Coordinates ----

  void _fit(Size size) {
    final c = e.comic;
    var s = math.min(size.width / c.width, size.height / c.height) * 0.97;
    if (s >= 2) s = s.floorToDouble();
    _scale = s;
    _origin = Offset(
      (size.width - c.width * s) / 2,
      (size.height - c.height * s) / 2,
    );
  }

  Offset _toPage(Offset local) => (local - _origin) / _scale;

  IRect? _panelRect(int i) {
    final g = e.geometry;
    return i >= 0 && i < g.panels.length ? g.panels[i] : null;
  }

  /// Picks what is under [local]; returns the drag that would follow.
  _Drag _pick(Offset local, {required bool forDrag}) {
    final p = _toPage(local);
    final tol = 14 / _scale;
    final geo = e.geometry;
    // 1. The selected balloon's tail dot.
    final l = e.letter, lr = _panelRect(e.selection.panel);
    if (l != null && lr != null && l.kind.hasTail) {
      if ((p - Offset(lr.x + l.tx + 0.5, lr.y + l.ty + 0.5)).distance <= tol) {
        return _Drag.tail;
      }
    }
    // 2. A gutter.
    if (forDrag) {
      for (final g in geo.gutters) {
        final r = g.rect;
        final pad = math.max(0.0, tol - (g.rows ? r.h : r.w) / 2);
        final hit = g.rows
            ? p.dx >= r.x &&
                  p.dx < r.right &&
                  p.dy >= r.y - pad &&
                  p.dy < r.bottom + pad
            : p.dy >= r.y &&
                  p.dy < r.bottom &&
                  p.dx >= r.x - pad &&
                  p.dx < r.right + pad;
        if (hit) {
          _gutter = g;
          return _Drag.gutter;
        }
      }
    }
    // 3. Something in the panel under the finger.
    final pi = geo.panelAt(p.dx.floor(), p.dy.floor());
    if (pi < 0) {
      e.select(Selection.none);
      return _Drag.none;
    }
    final r = geo.panels[pi], panel = e.page.panels[pi];
    final lx = p.dx.floor() - r.x, ly = p.dy.floor() - r.y;
    for (var i = panel.letters.length - 1; i >= 0; i--) {
      final shape = shapeBalloon(
        panel.letters[i],
        fontFor(widget.fonts, panel.letters[i].font),
      );
      final grow = (6 / _scale).ceil();
      final b = shape.body;
      final nearBody =
          lx >= b.x - grow &&
          lx < b.right + grow &&
          ly >= b.y - grow &&
          ly < b.bottom + grow;
      if (shape.hit(lx, ly) || nearBody) {
        e.select(Selection(SelKind.letter, panel: pi, index: i));
        return _Drag.item;
      }
    }
    for (var i = panel.sprites.length - 1; i >= 0; i--) {
      final s = panel.sprites[i];
      final art = e.comic.library[s.asset];
      if (art == null) continue;
      if (lx >= s.x &&
          ly >= s.y &&
          lx < s.x + art.width * s.scale &&
          ly < s.y + art.height * s.scale) {
        e.select(Selection(SelKind.sprite, panel: pi, index: i));
        return _Drag.item;
      }
    }
    final keepBg =
        e.selection.kind == SelKind.background && e.selection.panel == pi;
    e.select(Selection(keepBg ? SelKind.background : SelKind.panel, panel: pi));
    return keepBg && panel.background.kind != BackgroundKind.color
        ? _Drag.background
        : _Drag.none;
  }

  void _panStart(DragStartDetails d) {
    _acc = Offset.zero;
    _drag = _pick(_downAt, forDrag: true);
    if (_drag != _Drag.none) e.beginDrag();
  }

  Offset _downAt = Offset.zero;

  // Painting (paint tab): raw pointers, so a tap paints at once.
  int _paintPointer = -1;
  int _paintPanel = -1;

  (int, int)? _panelPixel(Offset local, int pi) {
    final r = _panelRect(pi);
    if (r == null) return null;
    final p = _toPage(local);
    return (p.dx.floor() - r.x, p.dy.floor() - r.y);
  }

  void _paintDown(PointerDownEvent d) {
    if (_paintPointer != -1) return;
    final p = _toPage(d.localPosition);
    final pi = e.geometry.panelAt(p.dx.floor(), p.dy.floor());
    if (pi < 0) return;
    final px = _panelPixel(d.localPosition, pi)!;
    _paintPointer = d.pointer;
    _paintPanel = pi;
    e.paintStart(pi, px.$1, px.$2);
  }

  void _paintMove(PointerMoveEvent d) {
    if (d.pointer != _paintPointer) return;
    final px = _panelPixel(d.localPosition, _paintPanel);
    if (px != null) e.paintMove(px.$1, px.$2);
  }

  void _paintUp(PointerEvent d) {
    if (d.pointer != _paintPointer) return;
    _paintPointer = -1;
    _paintPanel = -1;
    e.paintEnd();
  }

  void _panUpdate(DragUpdateDetails d) {
    if (_drag == _Drag.none) return;
    _acc += d.delta / _scale;
    final dx = _acc.dx.truncate(), dy = _acc.dy.truncate();
    if (dx == 0 && dy == 0) return;
    _acc -= Offset(dx.toDouble(), dy.toDouble());
    switch (_drag) {
      case _Drag.gutter:
        final g = _gutter!;
        e.dragGutterBy(g, g.rows ? dy : dx);
      case _Drag.tail:
        e.nudge(dx, dy, tail: true);
      case _Drag.item:
      case _Drag.background:
        e.nudge(dx, dy);
      case _Drag.none:
        break;
    }
  }

  void _panEnd() {
    if (_drag != _Drag.none) e.endDrag();
    _drag = _Drag.none;
    _gutter = null;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        _fit(box.biggest);
        final painter = CustomPaint(
          size: box.biggest,
          painter: _PagePainter(
            image: _image,
            editor: e,
            fonts: widget.fonts,
            scale: _scale,
            origin: _origin,
            accent: cs.primary,
            revision: e.revision,
            selection: e.selection,
            backdrop: cs.surfaceContainerHighest,
          ),
        );
        if (e.painting) {
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _paintDown,
            onPointerMove: _paintMove,
            onPointerUp: _paintUp,
            onPointerCancel: _paintUp,
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              child: painter,
            ),
          );
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Moves count from where the finger went down (pixel-exact).
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (d) => _pick(d.localPosition, forDrag: false),
          onPanDown: (d) => _downAt = d.localPosition,
          onPanStart: _panStart,
          onPanUpdate: _panUpdate,
          onPanEnd: (_) => _panEnd(),
          onPanCancel: _panEnd,
          child: MouseRegion(
            cursor: SystemMouseCursors.precise,
            child: painter,
          ),
        );
      },
    );
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter({
    required this.image,
    required this.editor,
    required this.fonts,
    required this.scale,
    required this.origin,
    required this.accent,
    required this.revision,
    required this.selection,
    required this.backdrop,
  });

  final ui.Image? image;
  final Editor editor;
  final FontBank fonts;
  final double scale;
  final Offset origin;
  final Color accent, backdrop;
  final int revision;
  final Selection selection;

  Rect _r(num x, num y, num w, num h) => Rect.fromLTWH(
    origin.dx + x * scale,
    origin.dy + y * scale,
    w * scale,
    h * scale,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = backdrop);
    final c = editor.comic;
    final pageRect = _r(0, 0, c.width, c.height);
    canvas.drawRect(
      pageRect.shift(const Offset(2, 3)),
      Paint()..color = const Color(0x40000000),
    );
    final img = image;
    if (img != null) {
      paintImage(
        canvas: canvas,
        rect: pageRect,
        image: img,
        filterQuality: FilterQuality.none,
        fit: BoxFit.fill,
      );
    }
    final geo = editor.geometry;
    final line = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // Gutter handles.
    final handle = Paint()..color = accent.withValues(alpha: 0.85);
    for (final g in geo.gutters) {
      final r = _r(g.rect.x, g.rect.y, g.rect.w, g.rect.h);
      final centre = r.center;
      final along = 22.0, across = 7.0;
      final pill = Rect.fromCenter(
        center: centre,
        width: g.rows ? along : across,
        height: g.rows ? across : along,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pill, const Radius.circular(4)),
        handle,
      );
    }
    final sel = selection;
    final pr = sel.panel >= 0 && sel.panel < geo.panels.length
        ? geo.panels[sel.panel]
        : null;
    if (pr == null) return;
    canvas.drawRect(_r(pr.x, pr.y, pr.w, pr.h).deflate(1), line);
    final panel = editor.page.panels[sel.panel];
    final dash = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (sel.kind == SelKind.sprite && sel.index < panel.sprites.length) {
      final s = panel.sprites[sel.index];
      final art = c.library[s.asset];
      if (art != null) {
        canvas.drawRect(
          _r(
            pr.x + s.x,
            pr.y + s.y,
            art.width * s.scale,
            art.height * s.scale,
          ).inflate(1),
          dash,
        );
      }
    }
    if (sel.kind == SelKind.letter && sel.index < panel.letters.length) {
      final l = panel.letters[sel.index];
      final shape = shapeBalloon(l, fontFor(fonts, l.font));
      final b = shape.body;
      canvas.drawRect(_r(pr.x + b.x, pr.y + b.y, b.w, b.h).inflate(2), dash);
      if (l.kind.hasTail) {
        final tip = Offset(
          origin.dx + (pr.x + l.tx + 0.5) * scale,
          origin.dy + (pr.y + l.ty + 0.5) * scale,
        );
        canvas.drawCircle(tip, 7, Paint()..color = Colors.white);
        canvas.drawCircle(tip, 7, line);
        canvas.drawCircle(tip, 3, Paint()..color = accent);
      }
    }
    if (sel.kind == SelKind.background) {
      final bg = panel.background;
      final art = bg.asset == null ? null : c.library[bg.asset];
      if (art != null && bg.kind != BackgroundKind.color) {
        canvas.save();
        canvas.clipRect(_r(pr.x, pr.y, pr.w, pr.h));
        canvas.drawRect(
          _r(
            pr.x + bg.dx,
            pr.y + bg.dy,
            art.width * bg.scale,
            art.height * bg.scale,
          ),
          dash,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.image != image ||
      old.revision != revision ||
      old.selection != selection ||
      old.scale != scale ||
      old.origin != origin ||
      old.accent != accent;
}
