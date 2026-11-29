import 'package:comic_maker/src/layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('splitSizes', () {
    test('adds up exactly with gutters', () {
      for (final len in [100, 101, 257, 383]) {
        for (final ws in [
          [1.0],
          [1.0, 1.0],
          [1.0, 1.0, 1.0],
          [1.2, 1.0],
          [3.0, 1.0, 2.0, 1.0],
        ]) {
          final s = splitSizes(len, 4, ws);
          expect(s.reduce((a, b) => a + b) + 4 * (ws.length - 1), len);
        }
      }
    });

    test('follows the weights', () {
      expect(splitSizes(104, 4, [1, 1]), [50, 50]);
      expect(splitSizes(124, 4, [1, 2]), [40, 80]);
    });
  });

  group('templates', () {
    for (final name in templateNames) {
      for (final landscape in [false, true]) {
        test('$name (${landscape ? 'strip' : 'page'})', () {
          final (w, h) = landscape ? (512, 144) : (256, 384);
          const g = 4;
          final layout = templateFor(name, landscape: landscape);
          final geo = pageGeometry(layout, w, h, g);
          expect(geo.panels.length, layout.leafCount);
          expect(geo.panels.length, inInclusiveRange(1, 6));
          expect(
            geo.gutters.length,
            greaterThanOrEqualTo(geo.panels.length - 1),
          );
          // Margin all round = gutter.
          final minX = geo.panels
              .map((r) => r.x)
              .reduce((a, b) => a < b ? a : b);
          final minY = geo.panels
              .map((r) => r.y)
              .reduce((a, b) => a < b ? a : b);
          final maxR = geo.panels
              .map((r) => r.right)
              .reduce((a, b) => a > b ? a : b);
          final maxB = geo.panels
              .map((r) => r.bottom)
              .reduce((a, b) => a > b ? a : b);
          expect([minX, minY, w - maxR, h - maxB], [g, g, g, g]);
          // No overlaps; every panel pixel belongs to exactly one panel and
          // panels are at least a gutter apart.
          for (var i = 0; i < geo.panels.length; i++) {
            for (var j = i + 1; j < geo.panels.length; j++) {
              final a = geo.panels[i], b = geo.panels[j];
              final apartX = a.right + g <= b.x || b.right + g <= a.x;
              final apartY = a.bottom + g <= b.y || b.bottom + g <= a.y;
              expect(apartX || apartY, isTrue, reason: '$a vs $b');
            }
          }
          // Area: page minus margins minus gutters is fully covered by
          // panels and gutter strips.
          final cover = List.filled(w * h, 0);
          for (final r in [
            ...geo.panels,
            for (final gg in geo.gutters) gg.rect,
          ]) {
            for (var y = r.y; y < r.bottom; y++) {
              for (var x = r.x; x < r.right; x++) {
                cover[y * w + x]++;
              }
            }
          }
          for (var y = g; y < h - g; y++) {
            for (var x = g; x < w - g; x++) {
              expect(cover[y * w + x], 1, reason: 'pixel $x,$y');
            }
          }
        });
      }
    }

    test('4-panel strip runs along the long side', () {
      final tall = pageGeometry(templateFor('4-panel strip'), 256, 384, 4);
      expect(tall.panels.map((r) => r.x).toSet().length, 1);
      final wide = pageGeometry(
        templateFor('4-panel strip', landscape: true),
        512,
        144,
        4,
      );
      expect(wide.panels.map((r) => r.y).toSet().length, 1);
    });

    test('reading order: rows top to bottom, then left to right', () {
      final geo = pageGeometry(templateFor('2 + 3'), 256, 384, 4);
      for (var i = 1; i < geo.panels.length; i++) {
        final a = geo.panels[i - 1], b = geo.panels[i];
        expect(b.y > a.y || (b.y == a.y && b.x > a.x), isTrue);
      }
    });
  });

  group('dragging gutters', () {
    test('moves the gutter and resizes both neighbours', () {
      final layout = templateFor('2 columns');
      final before = pageGeometry(layout, 200, 100, 4);
      final g = before.gutters.single;
      expect(dragGutter(layout, g, 20, 4), isTrue);
      final after = pageGeometry(layout, 200, 100, 4);
      expect(after.panels[0].w, before.panels[0].w + 20);
      expect(after.panels[1].w, before.panels[1].w - 20);
      expect(after.panels[1].right, before.panels[1].right);
      expect(after.gutters.single.rect.x, g.rect.x + 20);
    });

    test('stops at the smallest panel', () {
      final layout = templateFor('2 rows');
      final g = pageGeometry(layout, 100, 200, 4).gutters.single;
      dragGutter(layout, g, -1000, 4);
      expect(pageGeometry(layout, 100, 200, 4).panels.first.h, minPanel);
      dragGutter(layout, g, 5000, 4);
      expect(pageGeometry(layout, 100, 200, 4).panels.last.h, minPanel);
    });

    test('inner gutters only change their own split', () {
      final layout = templateFor('2 × 2');
      final geo = pageGeometry(layout, 256, 384, 4);
      // The column gutter of the top row.
      final g = geo.gutters.firstWhere((g) => !g.rows);
      dragGutter(layout, g, -30, 4);
      final after = pageGeometry(layout, 256, 384, 4);
      expect(after.panels[0].w, geo.panels[0].w - 30);
      expect(after.panels[2].w, geo.panels[2].w); // bottom row untouched
      evenOut(layout);
      expect(pageGeometry(layout, 256, 384, 4).panels[0].w, geo.panels[0].w);
    });

    test('weights survive JSON', () {
      final layout = templateFor('Classic 6');
      final g = pageGeometry(layout, 256, 384, 4).gutters.first;
      dragGutter(layout, g, 17, 4);
      final back = LayoutNode.fromJson(layout.toJson());
      expect(
        pageGeometry(back, 256, 384, 4).panels,
        pageGeometry(layout, 256, 384, 4).panels,
      );
    });
  });
}
