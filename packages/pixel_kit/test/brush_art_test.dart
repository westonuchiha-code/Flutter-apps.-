import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';
import 'package:test/test.dart';

const black = 0xFF000000, pink = 0xFFFF77A8, red = 0xFFFF004D;

Canvas blank(int w, int h, {Rect? mask}) =>
    Canvas(Uint32List(w * h), w, h, mask: mask);

int count(Canvas c, [int? colour]) =>
    c.pixels.where((v) => colour == null ? v != 0 : v == colour).length;

Rect bounds(Canvas c) {
  var l = c.w, t = c.h, r = -1, b = -1;
  for (var y = 0; y < c.h; y++) {
    for (var x = 0; x < c.w; x++) {
      if (c.pixels[y * c.w + x] == 0) continue;
      if (x < l) l = x;
      if (x > r) r = x;
      if (y < t) t = y;
      if (y > b) b = y;
    }
  }
  return Rect(l, t, r + 1, b + 1);
}

const path = <BrushPoint>[(6, 20), (14, 10), (24, 24), (36, 12), (44, 22)];

void main() {
  group('brush stroke', () {
    test('same seed gives the same pixels, another seed differs', () {
      Uint32List run(int seed) {
        final c = blank(50, 32);
        brushStroke(c, path, black, BrushStyle(width: 5, seed: seed));
        return c.pixels;
      }

      expect(run(3), run(3));
      expect(run(3), isNot(run(4)));
    });

    test('stays near its path and inside the canvas', () {
      const s = BrushStyle(width: 7, wobble: 1, dry: 0.5);
      final c = blank(50, 32);
      final b = brushStroke(c, path, black, s)!;
      // Path box 6..44 x 10..24, plus half the width and the wobble.
      const pad = 7 / 2 + 1 * (0.5 + 7 * 0.12) + 2;
      expect(b.left, greaterThanOrEqualTo(6 - pad));
      expect(b.right, lessThanOrEqualTo(45 + pad));
      expect(b.top, greaterThanOrEqualTo(10 - pad));
      expect(b.bottom, lessThanOrEqualTo(25 + pad));
      expect(bounds(c), b);
      // Off-canvas points never throw and never write outside.
      final o = blank(10, 10);
      brushStroke(o, const [(-8, -8), (5, 5), (30, 30)], black, s);
      expect(count(o), greaterThan(0));
    });

    test('a wider brush paints more; dry brush paints less', () {
      int px(BrushStyle s) {
        final c = blank(50, 32);
        brushStroke(c, path, black, s);
        return count(c);
      }

      expect(
        px(const BrushStyle(width: 8, dry: 0)),
        greaterThan(px(const BrushStyle(width: 3, dry: 0))),
      );
      expect(
        px(const BrushStyle(width: 8, dry: 1)),
        lessThan(px(const BrushStyle(width: 8, dry: 0))),
      );
    });

    test('tapered ends are thinner than the middle', () {
      final c = blank(60, 20);
      brushStroke(
        c,
        const [(4, 10), (56, 10)],
        black,
        const BrushStyle(width: 9, wobble: 0, dry: 0, taper: 1),
      );
      int colHeight(int x) =>
          [for (var y = 0; y < 20; y++) c.get(x, y) != 0 ? 1 : 0]
              .fold(0, (a, b) => a + b);
      expect(colHeight(30), greaterThan(colHeight(6)));
      expect(colHeight(30), greaterThan(colHeight(54)));
    });

    test('only draws the colour given and respects selection + mirror', () {
      final c = blank(40, 20, mask: const Rect(0, 0, 20, 20));
      brushStroke(
        c,
        const [(2, 10), (38, 10)],
        red,
        const BrushStyle(width: 4),
      );
      expect(c.pixels.toSet().difference({0, red}), isEmpty);
      expect(bounds(c).right, lessThanOrEqualTo(20));
      final m = blank(40, 20)..mirrorX = true;
      brushStroke(
        m,
        const [(2, 5), (10, 5)],
        red,
        const BrushStyle(width: 3, dry: 0),
      );
      expect(m.get(5, 5), red);
      expect(m.get(39 - 5, 5), red);
    });

    test('a single tap is a dot', () {
      final c = blank(20, 20);
      brushStroke(
        c,
        const [(10, 10)],
        black,
        const BrushStyle(width: 5, dry: 0),
      );
      expect(c.get(10, 10), black);
      expect(count(c), inInclusiveRange(12, 30));
    });
  });

  group('echo', () {
    test('the echo follows the stroke at exactly the offset, underneath', () {
      const s = BrushStyle(
        width: 4,
        dry: 0,
        echo: true,
        echoDx: 5,
        echoDy: 3,
        echoColor: pink,
        echoWidth: 1,
      );
      final plain = blank(60, 40);
      brushStroke(plain, path, black, const BrushStyle(width: 4, dry: 0));
      final c = blank(60, 40);
      brushStroke(c, path, black, s);
      for (var y = 0; y < 40; y++) {
        for (var x = 0; x < 60; x++) {
          final onMain = plain.get(x, y) != 0;
          // Main pixels stay black; the shifted copy shows wherever the main
          // stroke is not covering it.
          if (onMain) expect(c.get(x, y), black);
          if (plain.get(x - 5, y - 3) != 0 && !onMain) {
            expect(c.get(x, y), pink);
          }
          if (!onMain && plain.get(x - 5, y - 3) == 0) expect(c.get(x, y), 0);
        }
      }
    });

    test('thinner echo is narrower than the stroke', () {
      const s = BrushStyle(
        width: 8,
        dry: 0,
        echo: true,
        echoDx: 0,
        echoDy: 12,
        echoColor: pink,
      );
      final c = blank(60, 40);
      brushStroke(c, const [(5, 10), (55, 10)], black, s);
      expect(count(c, pink), greaterThan(0));
      expect(count(c, pink), lessThan(count(c, black)));
    });

    test('echoExisting copies a colour under existing art', () {
      final c = blank(20, 20);
      c.line(2, 5, 12, 5, black);
      c.line(2, 6, 12, 6, red); // sits where the echo would land
      final n = echoExisting(c, 0, 1, pink, only: black);
      expect(n, 0); // below the black line is the red one: not transparent
      final m = echoExisting(c, 3, 3, pink, only: black);
      expect(m, 11);
      expect(c.get(5, 8), pink);
      expect(c.get(2, 5), black);
      // Only the picked colour was copied, and nothing was overwritten.
      expect(count(c, red), 11);
    });

    test('echoExisting stays inside the selection and the canvas', () {
      final c = blank(12, 12, mask: const Rect(0, 0, 6, 12));
      c.pixels.fillRange(0, c.pixels.length, 0);
      c.pixels[3 * 12 + 4] = black; // inside
      c.pixels[3 * 12 + 9] = black; // outside the mask
      echoExisting(c, 1, 1, pink);
      expect(c.get(5, 4), pink);
      expect(c.get(10, 4), 0);
      echoExisting(c, 20, 0, pink);
      expect(count(c, pink), 1);
    });
  });

  group('hatch', () {
    test('deterministic per seed, denser means more pixels', () {
      Uint32List run(HatchStyle s) {
        final c = blank(40, 40);
        hatchArea(c, black, s);
        return c.pixels;
      }

      expect(run(const HatchStyle(seed: 2)), run(const HatchStyle(seed: 2)));
      expect(
        run(const HatchStyle(seed: 2)),
        isNot(run(const HatchStyle(seed: 3))),
      );
      int n(double d) =>
          run(HatchStyle(density: d, roughness: 0)).where((v) => v != 0).length;
      expect(n(0.9), greaterThan(n(0.2)));
    });

    test('ruled hatching at 0 degrees is horizontal lines', () {
      final c = blank(30, 30);
      hatchArea(
        c,
        black,
        const HatchStyle(angle: 0, roughness: 0, density: 0.5),
      );
      final rows = [
        for (var y = 0; y < 30; y++)
          c.pixels.sublist(y * 30, y * 30 + 30).every((v) => v == black),
      ];
      expect(rows.where((r) => r).length, inInclusiveRange(3, 8));
      // Every other row is untouched.
      for (var y = 0; y < 30; y++) {
        if (!rows[y]) {
          expect(
            c.pixels.sublist(y * 30, y * 30 + 30).every((v) => v == 0),
            isTrue,
          );
        }
      }
    });

    test('rough hatching breaks the lines up', () {
      int n(double r) {
        final c = blank(40, 40);
        return hatchArea(c, black, HatchStyle(angle: 20, roughness: r));
      }

      expect(n(1), lessThan(n(0)));
    });

    test('respects the selection, the stroke area and onFilled', () {
      const sel = Rect(10, 10, 20, 20);
      final c = blank(40, 40, mask: sel);
      hatchArea(c, black, const HatchStyle(density: 1, roughness: 0.2));
      final b = bounds(c);
      expect(b.left, greaterThanOrEqualTo(10));
      expect(b.top, greaterThanOrEqualTo(10));
      expect(b.right, lessThanOrEqualTo(20));
      expect(b.bottom, lessThanOrEqualTo(20));
      expect(count(c), greaterThan(0));

      // Stroke area: only where the drag went.
      final d = blank(40, 40);
      final area = dragArea(40, 40, const [(5, 5), (30, 5)], 4, 1);
      hatchArea(
        d,
        black,
        const HatchStyle(density: 1, roughness: 0),
        area: area,
      );
      expect(bounds(d).bottom, lessThanOrEqualTo(10));

      // onFilled: nothing on empty paper, something over colour.
      final f = blank(20, 20);
      expect(hatchArea(f, black, const HatchStyle(), onFilled: true), 0);
      f.rect(0, 0, 19, 19, red, filled: true);
      expect(
        hatchArea(f, black, const HatchStyle(), onFilled: true),
        greaterThan(0),
      );
    });
  });

  group('crayon', () {
    test('deterministic; density sets the coverage; grain is speckled', () {
      final a = blank(40, 40), b = blank(40, 40), c = blank(40, 40);
      crayonArea(a, black, const CrayonStyle(seed: 4));
      crayonArea(b, black, const CrayonStyle(seed: 4));
      crayonArea(c, black, const CrayonStyle(seed: 5));
      expect(a.pixels, b.pixels);
      expect(a.pixels, isNot(c.pixels));
      double cover(double d) {
        final x = blank(60, 60);
        crayonArea(x, black, CrayonStyle(density: d));
        return count(x) / 3600;
      }

      expect(cover(0.2), closeTo(0.2, 0.06));
      expect(cover(0.6), closeTo(0.6, 0.06));
      expect(cover(0.9), greaterThan(cover(0.6)));
      expect(cover(0), 0);
      // Neither solid nor empty: speckled.
      final p = cover(0.5);
      expect(p, inExclusiveRange(0.3, 0.7));
    });

    test('respects the selection', () {
      final c = blank(30, 30, mask: const Rect(5, 5, 12, 12));
      crayonArea(c, red, const CrayonStyle(density: 1));
      expect(bounds(c), const Rect(5, 5, 12, 12));
      expect(count(c), 49);
    });
  });

  group('doodle stamps', () {
    test('every kind draws in every rotation, near its centre', () {
      for (final k in DoodleKind.values) {
        for (var q = 0; q < 4; q++) {
          final c = blank(60, 60);
          final b = stampDoodle(
            c,
            k,
            30,
            30,
            black,
            scale: 3,
            rotation: q,
            seed: 2,
          )!;
          expect(count(c), greaterThan(8), reason: '$k $q');
          expect(bounds(c), b);
          expect(b.left, inInclusiveRange(4, 30));
          expect(b.right, inInclusiveRange(31, 56));
          expect(b.top, inInclusiveRange(4, 30));
          expect(b.bottom, inInclusiveRange(31, 56));
        }
      }
    });

    test(
      'rotations are exact quarter turns of each other (hand held still)',
      () {
        // jitter 0: no wander, no edge breakup, so a turn is a pure rotation.
        for (final k in DoodleKind.values) {
          final base = blank(41, 41);
          stampDoodle(base, k, 20, 20, black, scale: 2, rotation: 0, jitter: 0);
          for (var q = 1; q < 4; q++) {
            final r = blank(41, 41);
            stampDoodle(r, k, 20, 20, black, scale: 2, rotation: q, jitter: 0);
            var diff = 0;
            for (var y = 0; y < 41; y++) {
              for (var x = 0; x < 41; x++) {
                final dx = x - 20, dy = y - 20;
                final (sx, sy) = switch (q) {
                  1 => (20 + dy, 20 - dx),
                  2 => (20 - dx, 20 - dy),
                  _ => (20 - dy, 20 + dx),
                };
                if ((base.get(sx, sy) != 0) != (r.get(x, y) != 0)) diff++;
              }
            }
            expect(diff, 0, reason: '$k turned $q');
          }
        }
      },
    );

    test('a quarter turn swaps the width and height of a wide stamp', () {
      final a = blank(60, 60), b = blank(60, 60);
      final r0 = stampDoodle(
        a,
        DoodleKind.squiggle,
        30,
        30,
        black,
        scale: 3,
        jitter: 0,
      )!;
      final r1 = stampDoodle(
        b,
        DoodleKind.squiggle,
        30,
        30,
        black,
        scale: 3,
        rotation: 1,
        jitter: 0,
      )!;
      expect(r0.width, greaterThan(r0.height));
      expect(r1.height, greaterThan(r1.width));
    });

    test('same seed repeats; each new seed is a slightly different stamp', () {
      for (final k in DoodleKind.values) {
        Uint32List run(int seed) {
          final c = blank(50, 50);
          stampDoodle(c, k, 25, 25, black, scale: 3, seed: seed);
          return c.pixels;
        }

        expect(run(1), run(1));
        expect(run(1), isNot(run(2)), reason: '$k');
      }
    });

    test('scale is whole pixels: bigger scale, bigger stamp', () {
      Rect at(int s) {
        final c = blank(80, 80);
        return stampDoodle(
          c,
          DoodleKind.star,
          40,
          40,
          black,
          scale: s,
          jitter: 0,
        )!;
      }

      expect(at(2).width, greaterThan(at(1).width));
      expect(at(4).width, greaterThan(at(2).width));
      expect(at(4).width, closeTo(at(2).width * 2, 5));
    });

    test('echo sits offset beside the stamp, underneath', () {
      final plain = blank(60, 60);
      stampDoodle(
        plain,
        DoodleKind.triangle,
        30,
        30,
        black,
        scale: 3,
        jitter: 0,
      );
      final c = blank(60, 60);
      stampDoodle(
        c,
        DoodleKind.triangle,
        30,
        30,
        black,
        scale: 3,
        jitter: 0,
        echo: true,
        echoDx: 4,
        echoDy: 3,
        echoColor: pink,
        echoWidth: 1,
      );
      expect(count(c, pink), greaterThan(0));
      for (var y = 0; y < 60; y++) {
        for (var x = 0; x < 60; x++) {
          if (plain.get(x, y) != 0) expect(c.get(x, y), black);
          if (plain.get(x, y) == 0 && plain.get(x - 4, y - 3) != 0) {
            expect(c.get(x, y), pink);
          }
        }
      }
    });

    test('respects the selection and stays on canvas', () {
      final c = blank(40, 40, mask: const Rect(0, 0, 20, 40));
      stampDoodle(c, DoodleKind.crown, 20, 20, black, scale: 4);
      expect(bounds(c).right, lessThanOrEqualTo(20));
      final e = blank(20, 20);
      stampDoodle(e, DoodleKind.star, -3, 21, black, scale: 5);
      stampDoodle(e, DoodleKind.zigzag, 100, 5, black, scale: 5);
    });
  });
}
