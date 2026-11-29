import 'dart:typed_data';

import 'package:comic_maker/src/balloon.dart';
import 'package:comic_maker/src/glyphs.dart';
import 'package:comic_maker/src/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart';

import 'helpers.dart';

double _lum(int c) => 0.299 * redOf(c) + 0.587 * greenOf(c) + 0.114 * blueOf(c);

void main() {
  final font = boxFont();

  group('wrapText', () {
    test('keeps lines inside the width', () {
      final lines = wrapText('one two three four five six seven', font, 1, 40);
      expect(lines.length, greaterThan(1));
      for (final l in lines) {
        expect(font.measure(l), lessThanOrEqualTo(40));
      }
      expect(lines.join(' '), 'one two three four five six seven');
    });

    test('breaks words longer than a line, keeps typed line breaks', () {
      final lines = wrapText('abcdefghijklmnop\nhi', font, 2, 40);
      expect(lines.last, 'hi');
      for (final l in lines) {
        expect(font.measure(l) * 2, lessThanOrEqualTo(40));
      }
    });
  });

  group('shapes', () {
    final cases = <Lettering>[
      for (final kind in LetterKind.values)
        for (final (text, size) in [
          ('Hi', 1),
          ('A longer line of words to wrap', 1),
          ('Big', 3),
          ('Two\nlines', 2),
        ])
          Lettering(
            kind: kind,
            text: text,
            size: size,
            cx: 60,
            cy: 40,
            tx: 20,
            ty: 110,
            wrap: 70,
          ),
    ];

    for (final l in cases) {
      test('${l.kind.name} "${l.text.replaceAll('\n', '|')}" ×${l.size}', () {
        final s = shapeBalloon(l, font);
        final b = s.bounds;
        // Fill and outline never overlap.
        for (var i = 0; i < s.fill.length; i++) {
          expect(s.fill[i] == 1 && s.edge[i] == 1, isFalse);
        }
        // Every letter pixel is on the fill (inside the outline).
        final sfx = l.kind == LetterKind.sfx;
        forEachInkPixel(
          s.lines,
          font,
          s.scale,
          s.textBox.x,
          s.textBox.y,
          s.textBox.w,
          (x, y) {
            expect(s.fillAt(x, y), isTrue, reason: 'ink at $x,$y outside');
          },
          bold: sfx,
        );
        // The outline closes the shape: no fill pixel touches the outside.
        for (var y = 0; y < b.h; y++) {
          for (var x = 0; x < b.w; x++) {
            if (s.fill[y * b.w + x] == 0) continue;
            for (final (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
              final nx = x + dx, ny = y + dy;
              final inside = nx >= 0 && ny >= 0 && nx < b.w && ny < b.h;
              expect(inside, isTrue);
              final n = ny * b.w + nx;
              expect(s.fill[n] == 1 || s.edge[n] == 1, isTrue);
            }
          }
        }
        if (l.kind == LetterKind.speech) {
          // The tail reaches the spot it points at and joins the body.
          expect(s.hasTail, isTrue);
          expect(s.hit(l.tx, l.ty), isTrue);
          expect(_connected(s.fill, b.w, b.h), isTrue);
        }
        if (l.kind == LetterKind.caption) {
          expect(s.hasTail, isFalse);
          expect(_connected(s.fill, b.w, b.h), isTrue);
        }
      });
    }

    test('bold sound effect letters stay apart', () {
      // Letters one pixel apart (like the pixel fonts' "!!") used to run
      // into one block once each was drawn a pixel wider.
      final f = GlyphFont(id: 'bar', lineHeight: 8, spaceAdvance: 3);
      f.glyphs[0x21] = Glyph(1, 6, 2, Uint8List(6)..fillRange(0, 6, 1));
      final l = Lettering(kind: LetterKind.sfx, text: '!!', cx: 20, cy: 20);
      final s = shapeBalloon(l, f);
      final cols = <int>{};
      forEachInkPixel(
        s.lines,
        f,
        1,
        s.textBox.x,
        s.textBox.y,
        s.textBox.w,
        (x, y) => cols.add(x),
        bold: true,
      );
      final xs = cols.toList()..sort();
      expect(xs.length, 4);
      expect(xs[2] - xs[1], 2, reason: 'a gap between the letters');
      for (final x in xs) {
        expect(s.fillAt(x, s.textBox.y), isTrue);
      }
    });

    test('no tail when the spot is inside the balloon', () {
      final l = Lettering(
        kind: LetterKind.speech,
        text: 'Hi',
        cx: 50,
        cy: 50,
        tx: 50,
        ty: 50,
      );
      expect(shapeBalloon(l, font).hasTail, isFalse);
    });

    test('thought balloons trail bubbles toward the spot', () {
      final l = Lettering(
        kind: LetterKind.thought,
        text: 'Hmm',
        cx: 50,
        cy: 30,
        tx: 50,
        ty: 100,
      );
      final s = shapeBalloon(l, font);
      expect(s.hasTail, isTrue);
      expect(s.bounds.bottom, greaterThan(s.body.bottom + 8));
      expect(s.bounds.bottom, lessThanOrEqualTo(102));
    });
  });

  test(
    'default balloons are dark words on light paper (comic readers find them)',
    () {
      for (final kind in [
        LetterKind.speech,
        LetterKind.thought,
        LetterKind.caption,
      ]) {
        final l = Lettering(kind: kind);
        expect(_lum(l.fill), greaterThanOrEqualTo(185));
        expect(_lum(l.textColor), lessThanOrEqualTo(125));
        expect(_lum(l.outline), lessThanOrEqualTo(125));
      }
    },
  );

  test('drawn balloon: words, paper and outline where they belong', () {
    const w = 120, h = 120;
    final px = Uint32List(w * h)..fillRange(0, w * h, 0xFF336699);
    final l = Lettering(
      kind: LetterKind.speech,
      text: 'Hello there',
      cx: 60,
      cy: 30,
      tx: 30,
      ty: 100,
    );
    drawLettering(px, w, h, l, font);
    final s = shapeBalloon(l, font);
    expect(px[l.ty * w + l.tx], anyOf(l.fill, l.outline));
    expect(px[(s.body.y + 1) * w + 60], anyOf(l.fill, l.outline));
    expect(px[0], 0xFF336699);
    expect(px.where((c) => c == l.textColor).length, greaterThan(20));
  });

  test('the shipped pixel fonts sample crisply', () async {
    final fonts = await pixelFontsForTests();
    final pix = fonts['pixelify']!, dot = fonts['dotgothic']!;
    // Capital H of Pixelify Sans: 7 rows tall, 5 wide.
    final hh = pix.glyphs['H'.codeUnitAt(0)]!;
    final rows = [
      for (var y = 0; y < hh.height; y++)
        if (List.generate(hh.width, (x) => hh.at(x, y)).any((b) => b)) y,
    ];
    expect(rows.length, 7);
    final cols = [
      for (var x = 0; x < hh.width; x++)
        if (List.generate(hh.height, (y) => hh.at(x, y)).any((b) => b)) x,
    ];
    expect(cols.length, 5);
    // DotGothic16 is drawn on a 16-pixel grid: capitals are 12–14 rows.
    final dh = dot.glyphs['H'.codeUnitAt(0)]!;
    final drows = [
      for (var y = 0; y < dh.height; y++)
        if (List.generate(dh.width, (x) => dh.at(x, y)).any((b) => b)) y,
    ];
    expect(drows.length, inInclusiveRange(12, 14));
    expect(pix.measure('Hello'), greaterThan(20));
  });
}

bool _connected(Uint8List m, int w, int h) {
  final start = m.indexOf(1);
  if (start < 0) return false;
  final seen = Uint8List(m.length);
  final stack = [start];
  seen[start] = 1;
  var count = 0;
  while (stack.isNotEmpty) {
    final i = stack.removeLast();
    count++;
    final x = i % w, y = i ~/ w;
    for (final j in [
      if (x > 0) i - 1,
      if (x < w - 1) i + 1,
      if (y > 0) i - w,
      if (y < h - 1) i + w,
    ]) {
      if (m[j] == 1 && seen[j] == 0) {
        seen[j] = 1;
        stack.add(j);
      }
    }
  }
  return count == m.where((v) => v == 1).length;
}
