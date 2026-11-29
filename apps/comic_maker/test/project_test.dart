import 'dart:convert';
import 'dart:typed_data';

import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/editor.dart';
import 'package:comic_maker/src/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart';

void main() {
  test('a comic survives JSON exactly', () {
    final c = demoComic()
      ..palette = builtInPalettes.first
      ..dither = true
      ..finish = const Finish('vhs', {'noise': 0.3})
      ..rtl = true
      ..exportScale = 4;
    final text = jsonEncode(c.toJson());
    final back = Comic.fromJson(jsonDecode(text));
    expect(jsonEncode(back.toJson()), text);
    expect(back.palette!.colors, builtInPalettes.first.colors);
    expect(back.finish!.values['noise'], 0.3);
    // Pictures and sprites come back pixel for pixel.
    for (final id in c.usedArt()) {
      expect(back.library[id]!.frames.length, c.library[id]!.frames.length);
      for (var f = 0; f < c.library[id]!.frames.length; f++) {
        expect(back.library[id]!.frames[f], c.library[id]!.frames[f]);
      }
    }
  });

  test('only used art is saved', () {
    final c = demoComic();
    final saved = (c.toJson()['library']! as Map).keys.toSet();
    expect(saved, c.usedArt());
    expect(saved.contains('demo:cloud'), isTrue);
    expect(c.library.length, greaterThan(saved.length - 1));
  });

  test('tile map backgrounds round trip', () {
    final set = TileSet(2, [
      Uint32List(4),
      Uint32List.fromList([0xFFFF0000, 0xFFFF0000, 0xFF00FF00, 0xFF00FF00]),
    ]);
    final map = TileMap(3, 2, set)..set(1, 1, 1);
    final art = Art.tileMap('Map', map);
    expect(art.width, 6);
    expect(art.height, 4);
    final back = Art.fromJson(jsonDecode(jsonEncode(art.toJson())))!;
    expect(back.kind, ArtKind.tileMap);
    expect(back.frames.first, art.frames.first);
  });

  test('broken or foreign JSON is refused politely', () {
    expect(
      () => Comic.fromJson({'kind': 'pixel_sprite'}),
      throwsFormatException,
    );
    final c = Comic.fromJson({
      'kind': 'comic',
      'pages': [
        {'layout': 'nonsense', 'panels': 7},
      ],
      'gutter': 999,
    });
    expect(c.pages.single.panels.length, 1);
    expect(c.gutter, 32);
  });

  group('editor', () {
    test('undo and redo every change', () {
      final e = Editor(demoComic());
      final start = jsonEncode(e.comic.docJson());
      e.select(const Selection(SelKind.panel, panel: 2));
      e.addLetter(LetterKind.thought);
      e.nudge(3, -2);
      e.setTemplate('2 × 3');
      e.setComic((c) => c.gutter = 8);
      final end = jsonEncode(e.comic.docJson());
      while (e.canUndo) {
        e.undo();
      }
      expect(jsonEncode(e.comic.docJson()), start);
      while (e.canRedo) {
        e.redo();
      }
      expect(jsonEncode(e.comic.docJson()), end);
    });

    test('a drag is one undo step', () {
      final e = Editor(demoComic());
      e.select(const Selection(SelKind.sprite, panel: 0, index: 1));
      final x = e.sprite!.x;
      e.beginDrag();
      for (var i = 0; i < 10; i++) {
        e.nudge(1, 0);
      }
      e.endDrag();
      expect(e.sprite!.x, x + 10);
      e.undo();
      expect(e.sprite!.x, x);
      expect(e.canUndo, isFalse);
    });

    test('templates keep panel contents in reading order', () {
      final e = Editor(demoComic());
      final first = jsonEncode(e.page.panels.first.toJson());
      e.setTemplate('2 × 3');
      expect(e.page.panels.length, 6);
      expect(jsonEncode(e.page.panels.first.toJson()), first);
      e.setTemplate('1 panel');
      expect(e.page.panels.length, 1);
    });

    test('pages: add, duplicate, move, delete', () {
      final e = Editor(demoComic());
      e.addPage(duplicate: true);
      expect(e.comic.pages.length, 2);
      expect(
        jsonEncode(e.comic.pages[1].toJson()),
        jsonEncode(e.comic.pages[0].toJson()),
      );
      e.addPage();
      expect(e.pageIndex, 2);
      e.movePage(-2);
      expect(e.pageIndex, 0);
      expect(e.page.panels.length, 4);
      e.deletePage();
      expect(e.comic.pages.length, 2);
    });

    test('restacking and deleting', () {
      final e = Editor(demoComic());
      e.select(const Selection(SelKind.sprite, panel: 2, index: 0));
      final cat = e.sprite!.asset;
      e.restack(1);
      expect(e.selection.index, 1);
      expect(e.page.panels[2].sprites.last.asset, cat);
      e.deleteSelected();
      expect(e.page.panels[2].sprites.length, 1);
      expect(e.selection.kind, SelKind.panel);
    });
  });
}
