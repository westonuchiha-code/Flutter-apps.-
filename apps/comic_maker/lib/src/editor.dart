/// The comic being edited: selection, every change (all undoable) and
/// drags (one undo step each).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'layout.dart';
import 'model.dart';

enum SelKind { none, panel, background, sprite, letter }

class Selection {
  const Selection(this.kind, {this.panel = -1, this.index = -1});
  static const none = Selection(SelKind.none);

  final SelKind kind;
  final int panel, index;

  @override
  bool operator ==(Object other) =>
      other is Selection &&
      other.kind == kind &&
      other.panel == panel &&
      other.index == index;

  @override
  int get hashCode => Object.hash(kind, panel, index);
}

/// The tools for painting on a panel.
enum PaintTool {
  pencil('Pencil', ArtTool.brush),
  eraser('Eraser', ArtTool.brush),
  brush('Brush', ArtTool.brush),
  echo('Echo', ArtTool.echo),
  hatch('Hatch', ArtTool.hatch),
  crayon('Crayon', ArtTool.crayon),
  stamp('Stamp', ArtTool.stamp),
  splatter('Splatter', ArtTool.splatter),
  drips('Drips', ArtTool.drips),
  wash('Wash', ArtTool.wash),
  scribble('Scribble', ArtTool.scribble),
  knife('Knife', ArtTool.knife),
  puffy('Puffy', ArtTool.puffy);

  const PaintTool(this.label, this.art);
  final String label;

  /// The shared art tool whose settings this uses.
  final ArtTool art;

  bool get isArt => index >= PaintTool.brush.index;
}

class Editor extends ChangeNotifier {
  Editor(this.comic);

  Comic comic;
  int pageIndex = 0;
  Selection selection = Selection.none;

  /// Locker asset this comic was opened from / saved to (re-saves replace it).
  String? lockerId;

  final _undo = <String>[], _redo = <String>[];
  static const maxUndo = 100;

  /// Bumped on every change (renders compare it).
  int revision = 0;

  /// Called after every change (autosave).
  VoidCallback? onChanged;

  bool _dragging = false;
  bool get dragging => _dragging;

  // ---- Painting on a panel ----

  /// Paint mode: drags on the page paint on the panel under the finger.
  bool painting = false;
  PaintTool paintTool = PaintTool.brush;
  int pencilSize = 1;
  int paintColor = 0xFF16161D, paintColor2 = 0xFFE04A4A;

  /// Settings of the brush-art tools (shared with Pixel Forge).
  final art = ArtSettings();

  int _artSeed = 1;
  int _strokeSeed = 1, _strokePanel = -1;
  Uint32List? _strokeBase;
  bool _strokeMadeLayer = false;
  final _path = <BrushPoint>[];

  void setPainting(bool on) {
    if (painting == on) return;
    painting = on;
    notifyListeners();
  }

  void setPaintTool(PaintTool t) {
    paintTool = t;
    notifyListeners();
  }

  /// Changes a paint setting (colours, sizes, art settings).
  void setPaint(void Function() change) {
    change();
    notifyListeners();
  }

  /// The locked palette's colours (empty when there is no lock).
  List<int> get paletteColors => [
    for (final c in comic.palette?.colors ?? const <int>[]) c | 0xFF000000,
  ];

  /// A colour as it will be painted: snapped to the palette lock.
  int paintInk(int c) {
    final p = comic.palette;
    final solid = c | 0xFF000000;
    return p == null || p.colors.isEmpty ? solid : p.nearest(solid);
  }

  /// Starts a stroke in panel [pi] at panel pixel ([x], [y]).
  void paintStart(int pi, int x, int y) {
    if (pi < 0 || pi >= page.panels.length) return;
    final r = geometry.panels[pi];
    selection = Selection(SelKind.panel, panel: pi);
    beginDrag();
    final panel = page.panels[pi];
    _strokeMadeLayer = panel.paint == null;
    final layer = panel.paint ??= PaintLayer(r.w, r.h);
    layer.ensure(r.w, r.h);
    _strokePanel = pi;
    _strokeBase = Uint32List.fromList(layer.pixels);
    _strokeSeed = _artSeed++;
    _path
      ..clear()
      ..add((x, y));
    dragged(_renderStroke);
  }

  void paintMove(int x, int y) {
    if (_strokePanel < 0) return;
    if (_path.isNotEmpty && _path.last == (x, y)) return;
    _path.add((x, y));
    dragged(_renderStroke);
  }

  void paintEnd() {
    if (_strokePanel < 0) return;
    final pi = _strokePanel;
    final layer = pi < page.panels.length ? page.panels[pi].paint : null;
    final unchanged =
        layer != null &&
        _strokeBase != null &&
        _sameLayer(layer.pixels, _strokeBase!);
    _strokePanel = -1;
    _strokeBase = null;
    if (unchanged) {
      // Nothing changed (an eraser over paper): no undo step, no layer.
      if (_strokeMadeLayer) page.panels[pi].paint = null;
      _dragging = false;
      if (_undo.isNotEmpty) _undo.removeLast();
      revision++;
      notifyListeners();
      return;
    }
    endDrag();
  }

  bool _sameLayer(Uint32List a, Uint32List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Redraws the live stroke over the pixels the layer had before it.
  void _renderStroke() {
    final pi = _strokePanel;
    final base = _strokeBase;
    if (pi < 0 || base == null || pi >= page.panels.length) return;
    final layer = page.panels[pi].paint;
    if (layer == null) return;
    final r = geometry.panels[pi];
    layer.pixels.setAll(0, base);
    // Only the panel itself can be painted (the layer may be bigger).
    final c = Canvas(
      layer.pixels,
      layer.w,
      layer.h,
      mask: Rect(0, 0, r.w, r.h),
    );
    final ink = paintInk(paintColor), ink2 = paintInk(paintColor2);
    final (x, y) = _path.last;
    switch (paintTool) {
      case PaintTool.pencil:
        for (var i = 0; i < _path.length; i++) {
          final (px, py) = _path[i];
          if (i == 0) {
            c.brush(px, py, ink, size: pencilSize);
          } else {
            c.line(
              _path[i - 1].$1,
              _path[i - 1].$2,
              px,
              py,
              ink,
              size: pencilSize,
            );
          }
        }
      case PaintTool.eraser:
        for (var i = 0; i < _path.length; i++) {
          final (px, py) = _path[i];
          if (i == 0) {
            c.brush(px, py, 0, size: pencilSize);
          } else {
            c.line(
              _path[i - 1].$1,
              _path[i - 1].$2,
              px,
              py,
              0,
              size: pencilSize,
            );
          }
        }
      case PaintTool.echo:
        final under = x >= 0 && y >= 0 && x < layer.w && y < layer.h
            ? layer.pixels[y * layer.w + x]
            : 0;
        echoExisting(
          c,
          art.echoDx,
          art.echoDy,
          ink2,
          only: under != 0 ? under : null,
        );
      case PaintTool.brush:
      case PaintTool.hatch:
      case PaintTool.crayon:
      case PaintTool.stamp:
      case PaintTool.splatter:
      case PaintTool.drips:
      case PaintTool.wash:
      case PaintTool.scribble:
      case PaintTool.knife:
      case PaintTool.puffy:
        art.stroke(
          c,
          paintTool.art,
          _path,
          ink,
          ink2,
          _strokeSeed,
          palette: paletteColors,
          snap: paintInk,
        );
    }
    layer.touch();
  }

  /// Removes everything painted on the selected panel.
  void clearPaint() {
    final p = panel;
    if (p == null || p.paint == null) return;
    edit(() => p.paint = null);
  }

  /// Painted borders: [BorderArt] for the page (null = straight).
  void setPageBorder(BorderArt? b) => edit(() => page.borderArt = b);

  /// A panel's own border look (null = follow the page).
  void setPanelBorder(BorderArt? b) {
    final p = panel;
    if (p != null) edit(() => p.borderArt = b);
  }

  ComicPage get page => comic.pages[pageIndex];
  PageGeometry get geometry =>
      pageGeometry(page.layout, comic.width, comic.height, comic.gutter);

  Panel? get panel {
    final i = selection.panel;
    return i >= 0 && i < page.panels.length ? page.panels[i] : null;
  }

  SpriteItem? get sprite {
    final p = panel;
    if (p == null || selection.kind != SelKind.sprite) return null;
    final i = selection.index;
    return i >= 0 && i < p.sprites.length ? p.sprites[i] : null;
  }

  Lettering? get letter {
    final p = panel;
    if (p == null || selection.kind != SelKind.letter) return null;
    final i = selection.index;
    return i >= 0 && i < p.letters.length ? p.letters[i] : null;
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  String _snapshot() => jsonEncode({
    'doc': comic.docJson(),
    'page': pageIndex,
    'sel': [selection.kind.index, selection.panel, selection.index],
  });

  void _restore(String s) {
    final j = jsonDecode(s) as Map<String, Object?>;
    comic.restoreDoc((j['doc']! as Map).cast<String, Object?>());
    pageIndex = ((j['page'] as num?)?.toInt() ?? 0).clamp(
      0,
      comic.pages.length - 1,
    );
    final sel = (j['sel'] as List?) ?? const [0, -1, -1];
    selection = Selection(
      SelKind.values[(sel[0] as num).toInt()],
      panel: (sel[1] as num).toInt(),
      index: (sel[2] as num).toInt(),
    );
    _validate();
  }

  void _changed() {
    revision++;
    notifyListeners();
    onChanged?.call();
  }

  /// One undoable change.
  void edit(void Function() change) {
    _undo.add(_snapshot());
    if (_undo.length > maxUndo) _undo.removeAt(0);
    _redo.clear();
    change();
    _validate();
    _changed();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    _restore(_undo.removeLast());
    _changed();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _restore(_redo.removeLast());
    _changed();
  }

  /// A drag is one undo step: [beginDrag], any number of [dragged], [endDrag].
  void beginDrag() {
    if (_dragging) return;
    _dragging = true;
    _undo.add(_snapshot());
    if (_undo.length > maxUndo) _undo.removeAt(0);
    _redo.clear();
  }

  void dragged(void Function() change) {
    change();
    revision++;
    notifyListeners();
  }

  void endDrag() {
    if (!_dragging) return;
    _dragging = false;
    _changed();
  }

  /// Replaces the whole comic (new / open); clears undo.
  void load(Comic c, {String? lockerId}) {
    comic = c;
    this.lockerId = lockerId;
    pageIndex = 0;
    selection = Selection.none;
    _undo.clear();
    _redo.clear();
    _changed();
  }

  void select(Selection s) {
    if (s == selection) return;
    selection = s;
    notifyListeners();
  }

  void _validate() {
    pageIndex = pageIndex.clamp(0, comic.pages.length - 1);
    final s = selection;
    if (s.kind == SelKind.none) return;
    if (s.panel < 0 || s.panel >= page.panels.length) {
      selection = Selection.none;
      return;
    }
    final p = page.panels[s.panel];
    if ((s.kind == SelKind.sprite && s.index >= p.sprites.length) ||
        (s.kind == SelKind.letter && s.index >= p.letters.length) ||
        ((s.kind == SelKind.sprite || s.kind == SelKind.letter) &&
            s.index < 0)) {
      selection = Selection(SelKind.panel, panel: s.panel);
    }
  }

  // ---- Library ----

  /// Adds [art] (or finds the same id) and returns its id.
  String addArt(Art art, {String? id}) {
    var key = id;
    if (key == null) {
      var n = comic.library.length + 1;
      while (comic.library.containsKey('art$n')) {
        n++;
      }
      key = 'art$n';
    }
    comic.library[key] = art;
    return key;
  }

  // ---- Pages ----

  void goToPage(int i) {
    if (i == pageIndex || i < 0 || i >= comic.pages.length) return;
    pageIndex = i;
    selection = Selection.none;
    revision++;
    notifyListeners();
  }

  void addPage({bool duplicate = false}) => edit(() {
    final p = duplicate
        ? ComicPage.fromJson(jsonDecode(jsonEncode(page.toJson())))
        : ComicPage(
            layout: templateFor('2 × 2', landscape: comic.size.landscape),
          );
    comic.pages.insert(pageIndex + 1, p);
    pageIndex++;
    selection = Selection.none;
  });

  void deletePage() {
    if (comic.pages.length <= 1) return;
    edit(() {
      comic.pages.removeAt(pageIndex);
      selection = Selection.none;
    });
  }

  void movePage(int by) {
    final to = pageIndex + by;
    if (to < 0 || to >= comic.pages.length) return;
    edit(() {
      final p = comic.pages.removeAt(pageIndex);
      comic.pages.insert(to, p);
      pageIndex = to;
    });
  }

  /// Applies a layout template; panels keep their content in reading order.
  void setTemplate(String name) => edit(() {
    page.layout = templateFor(name, landscape: comic.size.landscape);
    page.fitPanels();
    selection = Selection.none;
  });

  void evenPanels() => edit(() => evenOut(page.layout));

  void setComic(void Function(Comic c) change) => edit(() => change(comic));

  // ---- Panels ----

  void addSprite(String artId) {
    final i = selection.panel;
    if (i < 0) return;
    final r = geometry.panels[i];
    final art = comic.library[artId];
    if (art == null) return;
    // Biggest whole scale that fits half the panel (at least 1).
    var scale = 1;
    while (scale < 8 &&
        art.width * (scale + 1) <= r.w / 2 &&
        art.height * (scale + 1) <= r.h / 2) {
      scale++;
    }
    edit(() {
      final p = page.panels[i];
      p.sprites.add(
        SpriteItem(
          asset: artId,
          scale: scale,
          x: (r.w - art.width * scale) ~/ 2,
          y: r.h - art.height * scale - comic.border - 4,
        ),
      );
      selection = Selection(
        SelKind.sprite,
        panel: i,
        index: p.sprites.length - 1,
      );
    });
  }

  void addLetter(LetterKind kind) {
    final i = selection.panel;
    if (i < 0) return;
    final r = geometry.panels[i];
    edit(() {
      final p = page.panels[i];
      final caption = kind == LetterKind.caption;
      p.letters.add(
        Lettering(
          kind: kind,
          // Placeholder: the user types the words.
          text: kind.label,
          cx: caption ? r.w ~/ 3 : r.w ~/ 2,
          cy: caption ? 14 : (kind == LetterKind.sfx ? r.h ~/ 2 : r.h ~/ 4),
          tx: r.w ~/ 2 + 8,
          ty: r.h * 2 ~/ 3,
          size: kind == LetterKind.sfx ? 2 : 1,
          wrap: (r.w - 24).clamp(24, 200),
        ),
      );
      selection = Selection(
        SelKind.letter,
        panel: i,
        index: p.letters.length - 1,
      );
    });
  }

  void setBackground(void Function(Background b) change) {
    final p = panel;
    if (p == null) return;
    edit(() => change(p.background));
  }

  void updateSprite(void Function(SpriteItem s) change) {
    final s = sprite;
    if (s != null) edit(() => change(s));
  }

  void updateLetter(void Function(Lettering l) change) {
    final l = letter;
    if (l != null) edit(() => change(l));
  }

  /// Moves the selected sprite or lettering one step up (+1) or down (-1)
  /// in its stack.
  void restack(int by) {
    final p = panel;
    if (p == null) return;
    final List<Object> list = selection.kind == SelKind.sprite
        ? p.sprites
        : selection.kind == SelKind.letter
        ? p.letters
        : const [];
    final i = selection.index, to = i + by;
    if (i < 0 || to < 0 || to >= list.length) return;
    edit(() {
      if (selection.kind == SelKind.sprite) {
        p.sprites.insert(to, p.sprites.removeAt(i));
      } else {
        p.letters.insert(to, p.letters.removeAt(i));
      }
      selection = Selection(selection.kind, panel: selection.panel, index: to);
    });
  }

  void deleteSelected() {
    final p = panel;
    if (p == null) return;
    final s = selection;
    if (s.kind == SelKind.sprite && sprite != null) {
      edit(() {
        p.sprites.removeAt(s.index);
        selection = Selection(SelKind.panel, panel: s.panel);
      });
    } else if (s.kind == SelKind.letter && letter != null) {
      edit(() {
        p.letters.removeAt(s.index);
        selection = Selection(SelKind.panel, panel: s.panel);
      });
    }
  }

  void duplicateSelected() {
    final p = panel;
    if (p == null) return;
    final s = selection;
    if (sprite != null) {
      edit(() {
        final c = SpriteItem.fromJson(sprite!.toJson())
          ..x += 6
          ..y += 6;
        p.sprites.add(c);
        selection = Selection(
          SelKind.sprite,
          panel: s.panel,
          index: p.sprites.length - 1,
        );
      });
    } else if (letter != null) {
      edit(() {
        final c = Lettering.fromJson(letter!.toJson())
          ..cx += 6
          ..cy += 6
          ..tx += 6
          ..ty += 6;
        p.letters.add(c);
        selection = Selection(
          SelKind.letter,
          panel: s.panel,
          index: p.letters.length - 1,
        );
      });
    }
  }

  /// Moves the selection by whole pixels (keys / drags).
  void nudge(int dx, int dy, {bool tail = false}) {
    final s = sprite, l = letter;
    void move() {
      if (s != null) {
        s
          ..x += dx
          ..y += dy;
      } else if (l != null) {
        if (tail) {
          l
            ..tx += dx
            ..ty += dy;
        } else {
          l
            ..cx += dx
            ..cy += dy;
          if (!l.kind.hasTail) {
            l
              ..tx += dx
              ..ty += dy;
          }
        }
      } else if (selection.kind == SelKind.background && panel != null) {
        panel!.background
          ..dx += dx
          ..dy += dy;
      }
    }

    if (_dragging) {
      dragged(move);
    } else {
      edit(move);
    }
  }

  void dragGutterBy(Gutter g, int delta) {
    if (dragGutter(page.layout, g, delta, comic.gutter)) {
      revision++;
      notifyListeners();
    }
  }

  void setPalette(Palette? p) => edit(() => comic.palette = p);
}
