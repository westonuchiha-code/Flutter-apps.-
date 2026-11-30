import 'dart:convert';
import 'dart:typed_data';

import 'package:comic_maker/src/balloon.dart';
import 'package:comic_maker/src/demo.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/editor.dart';
import 'package:comic_maker/src/layout.dart';
import 'package:comic_maker/src/model.dart';
import 'package:comic_maker/src/painted.dart';
import 'package:comic_maker/src/render.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart' hide Rect;

import 'helpers.dart';

Editor make({Comic? comic}) {
  final e = Editor(comic ?? demoComic())
    ..setPainting(true)
    ..paintColor = 0xFFE04A4A
    ..paintColor2 = 0xFF3A3F66;
  return e;
}

void stroke(Editor e, int pi, List<(int, int)> pts) {
  e.paintStart(pi, pts.first.$1, pts.first.$2);
  for (final p in pts.skip(1)) {
    e.paintMove(p.$1, p.$2);
  }
  e.paintEnd();
}

const line = [(8, 10), (20, 18), (34, 12), (50, 24)];

int painted(PaintLayer? l) =>
    l == null ? 0 : l.pixels.where((v) => (v >>> 24) != 0).length;

void main() {
  group('paint layer', () {
    for (final t in PaintTool.values) {
      test('${t.label} paints, is one undo step, redo restores it', () {
        final e = make()..setPaintTool(t);
        // Something to erase / echo / hatch on.
        if (t == PaintTool.eraser || t == PaintTool.echo) {
          e.setPaintTool(PaintTool.brush);
          stroke(e, 0, line);
          e.setPaintTool(t);
        }
        final before = painted(e.page.panels[0].paint);
        final undos = e.canUndo;
        stroke(e, 0, line);
        final layer = e.page.panels[0].paint!;
        if (t == PaintTool.eraser) {
          expect(painted(layer), lessThan(before));
        } else {
          expect(painted(layer), greaterThan(0));
        }
        final snapshot = Uint32List.fromList(layer.pixels);
        e.undo();
        expect(painted(e.page.panels[0].paint), before);
        e.redo();
        expect(e.page.panels[0].paint!.pixels, snapshot);
        expect(undos || e.canUndo, isTrue);
      });
    }

    test('a stroke that changes nothing leaves no undo step or layer', () {
      final e = make()..setPaintTool(PaintTool.eraser);
      stroke(e, 1, line);
      expect(e.canUndo, isFalse);
      expect(e.page.panels[1].paint, isNull);
    });

    test('the same stroke gives the same pixels; live drag = one stroke', () {
      Uint32List run(bool wiggly) {
        final e = make()..setPaintTool(PaintTool.brush);
        e.paintStart(0, 8, 10);
        if (wiggly) e.paintMove(8, 10);
        for (final p in line.skip(1)) {
          e.paintMove(p.$1, p.$2);
        }
        e.paintEnd();
        return e.page.panels[0].paint!.pixels;
      }

      expect(run(false), run(true));
    });

    test('saves, loads and exports; old comics without paint still open', () {
      final e = make()..setPaintTool(PaintTool.crayon);
      stroke(e, 0, line);
      e.setPaintTool(PaintTool.stamp);
      stroke(e, 0, [(30, 40)]);
      final text = jsonEncode(e.comic.toJson());
      final back = Comic.fromJson(jsonDecode(text));
      expect(jsonEncode(back.toJson()), text);
      expect(
        back.pages[0].panels[0].paint!.pixels,
        e.page.panels[0].paint!.pixels,
      );
      // Other panels have no paint key at all (the format is unchanged).
      final j = jsonDecode(text) as Map;
      final panels = (j['pages'] as List).first['panels'] as List;
      expect((panels[1] as Map).containsKey('paint'), isFalse);
      expect((panels[0] as Map).containsKey('paint'), isTrue);
      // A comic saved before paint existed.
      final old = demoComic().toJson();
      final oldBack = Comic.fromJson(jsonDecode(jsonEncode(old)));
      expect(oldBack.pages[0].panels[0].paint, isNull);
      expect(oldBack.pages[0].borderArt, isNull);
      expect(jsonEncode(oldBack.toJson()), jsonEncode(old));
      // A bad paint block is ignored, not fatal.
      final bad = jsonDecode(jsonEncode(old)) as Map;
      ((bad['pages'] as List).first['panels'] as List).first['paint'] = {
        'png': 'not a png',
      };
      expect(Comic.fromJson(bad).pages[0].panels[0].paint, isNull);
    });

    test(
      'painting shows in the rendered page (and a duplicated page)',
      () async {
        final fonts = await pixelFontsForTests();
        final e = make()..setPaintTool(PaintTool.brush);
        final plain = renderPage(e.comic, 0, fonts);
        stroke(e, 0, line);
        final after = renderPage(e.comic, 0, fonts);
        expect(after, isNot(plain));
        e.addPage(duplicate: true);
        expect(e.page.panels[0].paint!.pixels, isNotEmpty);
        expect(renderPage(e.comic, 1, fonts), after);
      },
    );

    test('it stays inside the panel, even when dragged outside', () {
      final e = make()..setPaintTool(PaintTool.brush);
      final r = e.geometry.panels[0];
      stroke(e, 0, [(5, 5), (-30, -30), (r.w + 40, r.h + 40), (r.w - 2, 6)]);
      final l = e.page.panels[0].paint!;
      for (var y = 0; y < l.h; y++) {
        for (var x = 0; x < l.w; x++) {
          if ((l.pixels[y * l.w + x] >>> 24) != 0) {
            expect(x < r.w && y < r.h, isTrue, reason: '$x,$y');
          }
        }
      }
    });

    test('the layer grows with its panel and keeps its pixels', () {
      final l = PaintLayer(4, 3)..pixels[1 * 4 + 2] = 0xFF112233;
      l.ensure(6, 5);
      expect((l.w, l.h), (6, 5));
      expect(l.pixels[1 * 6 + 2], 0xFF112233);
      l.ensure(2, 2);
      expect((l.w, l.h), (6, 5));
    });

    test('Clear removes the painting as one undo step', () {
      final e = make()..setPaintTool(PaintTool.brush);
      stroke(e, 0, line);
      e.clearPaint();
      expect(e.page.panels[0].paint, isNull);
      e.undo();
      expect(painted(e.page.panels[0].paint), greaterThan(0));
    });
  });

  group('palette lock', () {
    test(
      'every tool paints only palette colours, stored and rendered',
      () async {
        final fonts = await pixelFontsForTests();
        final pal = builtInPalettes.first;
        final e = make();
        e.comic.palette = pal;
        e.paintColor = 0xFFE04A4A;
        e.paintColor2 = 0xFF12AB34;
        e.art
          ..echo = true
          ..echo2 = true
          ..echoColor2 = 0xFF55FF55
          ..drips = true
          ..splatMix = true
          ..mixColors = [0xFFFF5555, 0xFF5555FF, 0xFF55FF55];
        for (final t in PaintTool.values) {
          e.setPaintTool(t);
          stroke(e, 0, line);
        }
        final allowed = {for (final c in pal.colors) c | 0xFF000000};
        final l = e.page.panels[0].paint!;
        final stored = l.pixels.where((v) => (v >>> 24) != 0).toSet();
        expect(stored, isNotEmpty);
        expect(allowed.containsAll(stored), isTrue);
        final page = renderPage(e.comic, 0, fonts);
        expect(allowed.containsAll(page.toSet()), isTrue);
      },
    );

    test('paintInk snaps to the palette and is a no-op without one', () {
      final e = make();
      expect(e.paintInk(0xFF123456), 0xFF123456);
      e.comic.palette = builtInPalettes.first;
      expect(
        e.comic.palette!.colors.map((c) => c | 0xFF000000),
        contains(e.paintInk(0xFF123456)),
      );
    });
  });

  group('painted borders', () {
    BorderArt look({bool echo = false, int width = 3}) =>
        BorderArt(width: width, echo: echo, seed: 4);

    Uint32List draw(BorderArt b, {int w = 90, int h = 120, int seed = 0}) {
      final px = Uint32List(w * h);
      paintBorder(px, w, h, b, 0xFF111111, 0xFFFF0000, seed);
      return px;
    }

    test('deterministic, and another seed draws a different hand', () {
      expect(draw(look()), draw(look()));
      expect(draw(look(), seed: 1), isNot(draw(look(), seed: 2)));
      expect(draw(look()), isNot(draw(BorderArt(width: 3, seed: 9))));
    });

    test('stays in the band along the edge, on all four sides', () {
      for (final b in [
        look(),
        look(echo: true),
        look(width: 8, echo: true),
        BorderArt(width: 1, wobble: 1, dry: 1),
      ]) {
        const w = 90, h = 120;
        final px = draw(b);
        final reach = borderReach(b);
        var top = 0, bottom = 0, left = 0, right = 0;
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            if (px[y * w + x] == 0) continue;
            final d = [
              x,
              y,
              w - 1 - x,
              h - 1 - y,
            ].reduce((a, b) => a < b ? a : b);
            expect(d, lessThan(reach), reason: '${b.width} $x,$y');
            if (y < reach) top++;
            if (y >= h - reach) bottom++;
            if (x < reach) left++;
            if (x >= w - reach) right++;
          }
        }
        expect([top, bottom, left, right].every((n) => n > 20), isTrue);
        // The middle of the panel is untouched.
        expect(px[(h ~/ 2) * w + w ~/ 2], 0);
      }
    });

    test('uses only the line colour, plus the echo colour when it is on', () {
      expect(draw(look()).toSet()..remove(0), {0xFF111111});
      expect(draw(look(echo: true)).toSet()..remove(0), {
        0xFF111111,
        0xFFFF0000,
      });
    });

    test('tiny panels do not throw', () {
      for (final s in [0, 1, 3, 5, 9]) {
        draw(look(echo: true, width: 8), w: s, h: s + 2);
      }
    });

    test('page default, panel override, and gutters left alone', () async {
      final fonts = await pixelFontsForTests();
      final c = demoComic();
      final page = c.pages[0];
      expect(effectiveBorder(page, page.panels[0]), isNull);
      page.borderArt = BorderArt();
      expect(effectiveBorder(page, page.panels[0]), isNotNull);
      page.panels[1].borderArt = BorderArt(painted: false);
      expect(effectiveBorder(page, page.panels[1]), isNull);
      page.panels[2].borderArt = BorderArt(width: 6);
      expect(effectiveBorder(page, page.panels[2])!.width, 6);

      final painted = renderPage(c, 0, fonts);
      page.borderArt = null;
      page.panels[2].borderArt = null;
      final straight = renderPage(c, 0, fonts);
      // Outside the panels (gutters, margin) every pixel is identical.
      final geo = pageGeometry(page.layout, c.width, c.height, c.gutter);
      var differs = 0;
      for (var y = 0; y < c.height; y++) {
        for (var x = 0; x < c.width; x++) {
          final i = y * c.width + x;
          if (geo.panelAt(x, y) < 0) {
            expect(painted[i], straight[i], reason: 'gutter $x,$y');
          } else if (painted[i] != straight[i]) {
            differs++;
          }
        }
      }
      expect(differs, greaterThan(100));
    });

    test('borders save, load, undo and survive palette lock', () async {
      final fonts = await pixelFontsForTests();
      final e = make();
      e.setPageBorder(BorderArt(echo: true));
      e.setPanelBorder(null); // no panel selected: nothing happens
      e.select(const Selection(SelKind.panel, panel: 1));
      e.setPanelBorder(BorderArt(painted: false));
      final text = jsonEncode(e.comic.toJson());
      expect(jsonEncode(Comic.fromJson(jsonDecode(text)).toJson()), text);
      e.undo();
      expect(e.page.panels[1].borderArt, isNull);
      e.undo();
      expect(e.page.borderArt, isNull);
      e.redo();
      e.comic.palette = builtInPalettes.first;
      final allowed = {
        for (final c in builtInPalettes.first.colors) c | 0xFF000000,
      };
      expect(
        allowed.containsAll(renderPage(e.comic, 0, fonts).toSet()),
        isTrue,
      );
    });
  });

  group('painted lettering', () {
    final font = boxFont();

    Uint32List draw(Lettering l, {int w = 140, int h = 100}) {
      final px = Uint32List(w * h)..fillRange(0, w * h, 0xFFFFFFFF);
      drawLettering(px, w, h, l, font);
      return px;
    }

    test('a painted outline is deterministic and changes the outline only', () {
      for (final k in LetterKind.values) {
        final base = Lettering(
          kind: k,
          text: 'BOOM',
          cx: 70,
          cy: 50,
          tx: 90,
          ty: 90,
        );
        final a = draw(base);
        final paintedL = Lettering(
          kind: k,
          text: 'BOOM',
          cx: 70,
          cy: 50,
          tx: 90,
          ty: 90,
          painted: true,
          paintWidth: 3,
          echo: true,
        );
        final p1 = draw(paintedL), p2 = draw(paintedL);
        expect(p1, p2, reason: k.name);
        expect(p1, isNot(a), reason: k.name);
        // Something in the echo colour shows outside the balloon.
        expect(p1.contains(paintedL.echoColor), isTrue, reason: k.name);
        expect(p1.contains(paintedL.outline), isTrue, reason: k.name);
      }
    });

    test('speech words stay on top of the painted outline', () {
      final l = Lettering(
        kind: LetterKind.speech,
        text: 'HI',
        cx: 70,
        cy: 50,
        painted: true,
        paintWidth: 4,
      );
      final px = draw(l);
      final plain = draw(
        Lettering(kind: LetterKind.speech, text: 'HI', cx: 70, cy: 50),
      );
      // Every text pixel of the plain balloon is still text colour.
      final ink = <int>[
        for (var i = 0; i < px.length; i++)
          if (plain[i] == l.textColor) i,
      ];
      expect(ink, isNotEmpty);
      expect(ink.every((i) => px[i] == l.textColor), isTrue);
    });

    test('doodles decorate a sound effect, in bounds', () {
      for (final k in DoodleKind.values) {
        final l = Lettering(
          kind: LetterKind.sfx,
          text: 'POW',
          cx: 70,
          cy: 50,
          doodle: k,
          doodleColor: 0xFF00AA00,
          doodleScale: 2,
        );
        final px = draw(l);
        expect(
          px.where((v) => v == 0xFF00AA00).length,
          greaterThan(15),
          reason: k.label,
        );
        expect(draw(l), px);
      }
      // Near the panel edge the doodles are pulled inside, not lost.
      final edge = Lettering(
        kind: LetterKind.sfx,
        text: 'POW',
        cx: 12,
        cy: 8,
        doodle: DoodleKind.star,
        doodleColor: 0xFF00AA00,
      );
      expect(draw(edge).where((v) => v == 0xFF00AA00), isNotEmpty);
    });

    test('lettering looks save, load and keep old comics unchanged', () {
      final l = Lettering(
        kind: LetterKind.sfx,
        text: 'ZAP',
        painted: true,
        paintWidth: 4,
        echo: true,
        doodle: DoodleKind.crown,
        doodleScale: 3,
      );
      final back = Lettering.fromJson(jsonDecode(jsonEncode(l.toJson())));
      expect(jsonEncode(back.toJson()), jsonEncode(l.toJson()));
      expect(back.doodle, DoodleKind.crown);
      final plain = Lettering(kind: LetterKind.speech, text: 'x').toJson();
      expect(plain.keys, isNot(contains('painted')));
      expect(Lettering.fromJson(plain).painted, isFalse);
    });

    test('painted lettering keeps to the palette lock', () async {
      final fonts = await pixelFontsForTests();
      final c = demoComic()..palette = builtInPalettes.first;
      for (final l in c.pages[0].panels[0].letters) {
        l
          ..painted = true
          ..echo = true;
      }
      c.pages[0].panels[0].letters.add(
        Lettering(
          kind: LetterKind.sfx,
          text: 'POW',
          cx: 40,
          cy: 40,
          doodle: DoodleKind.star,
        ),
      );
      final allowed = {
        for (final x in builtInPalettes.first.colors) x | 0xFF000000,
      };
      expect(allowed.containsAll(renderPage(c, 0, fonts).toSet()), isTrue);
    });
  });

  test('traceContours follows each blob once', () {
    const w = 20, h = 12;
    final m = Uint8List(w * h);
    for (var y = 2; y < 8; y++) {
      for (var x = 2; x < 9; x++) {
        m[y * w + x] = 1;
      }
    }
    m[10 * w + 15] = 1;
    final cs = traceContours(m, w, h);
    expect(cs.length, 2);
    final big = cs.firstWhere((c) => c.length > 1);
    // A 7x6 block has 2*(7+6)-4 = 22 pixels on its edge.
    expect(big.length, inInclusiveRange(22, 23));
    expect(big.toSet().length, 22);
    expect(cs.any((c) => c.length == 1), isTrue);
  });
}
