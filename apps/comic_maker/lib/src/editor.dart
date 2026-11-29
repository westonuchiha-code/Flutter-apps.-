/// The comic being edited: selection, every change (all undoable) and
/// drags (one undo step each).
library;

import 'dart:convert';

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
