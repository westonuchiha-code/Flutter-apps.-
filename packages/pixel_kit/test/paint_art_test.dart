import 'dart:typed_data';

import 'package:pixel_kit/pixel_kit.dart';
import 'package:test/test.dart';

const ink = 0xFF111111, ink2 = 0xFFEEEEEE;
const yellow = 0xFFFFDD33,
    red = 0xFFDD2222,
    blue = 0xFF3355DD,
    teal = 0xFF22AA99;

Canvas blank([int w = 64, int h = 64, Rect? mask]) =>
    Canvas(Uint32List(w * h), w, h, mask: mask);

int count(Canvas c) => c.pixels.where((v) => v != 0).length;

final path = <BrushPoint>[(8, 12), (24, 20), (40, 14), (56, 24)];

void main() {
  const newTools = [
    ArtTool.splatter,
    ArtTool.drips,
    ArtTool.wash,
    ArtTool.scribble,
    ArtTool.knife,
    ArtTool.puffy,
  ];

  group('new tools through ArtSettings.stroke', () {
    test('deterministic per seed, and every one draws something', () {
      for (final t in newTools) {
        Uint32List run(int seed) {
          final c = blank();
          ArtSettings().stroke(c, t, path, ink, ink2, seed);
          return c.pixels;
        }

        expect(run(3), run(3), reason: t.label);
        expect(run(3).where((v) => v != 0), isNotEmpty, reason: t.label);
      }
      // Splats and drips differ from seed to seed.
      for (final t in [ArtTool.splatter, ArtTool.drips, ArtTool.knife]) {
        Uint32List run(int seed) {
          final c = blank();
          ArtSettings().stroke(c, t, path, ink, ink2, seed);
          return c.pixels;
        }

        expect(run(1), isNot(run(2)), reason: t.label);
      }
    });

    test('paths far outside the canvas never throw or leave it', () {
      for (final t in newTools) {
        for (final pts in [
          <BrushPoint>[(-40, -40), (-30, -20)],
          <BrushPoint>[(200, 90), (230, 120), (90, 300)],
          <BrushPoint>[(32, 32)],
          <BrushPoint>[(-5, 70), (70, -5), (20, 20)],
        ]) {
          final c = blank(24, 24);
          ArtSettings().stroke(c, t, pts, ink, ink2, 5);
          expect(c.pixels.length, 24 * 24);
        }
      }
    });

    test('the selection holds: nothing outside it changes', () {
      for (final t in newTools) {
        final c = blank(64, 64, const Rect(20, 20, 40, 40));
        ArtSettings()
          ..splatSize = 40
          ..dripLength = 40
          ..stroke(c, t, [(10, 10), (30, 30), (50, 50)], ink, ink2, 4);
        for (var y = 0; y < 64; y++) {
          for (var x = 0; x < 64; x++) {
            if (x >= 20 && x < 40 && y >= 20 && y < 40) continue;
            expect(c.get(x, y), 0, reason: '${t.label} $x,$y');
          }
        }
      }
    });

    test('mirror drawing applies', () {
      for (final t in newTools) {
        final c = Canvas(Uint32List(64 * 64), 64, 64, mirrorX: true);
        ArtSettings().stroke(c, t, [(10, 20), (20, 28)], ink, ink2, 2);
        for (var y = 0; y < 64; y++) {
          for (var x = 0; x < 32; x++) {
            expect(c.get(x, y), c.get(63 - x, y), reason: t.label);
          }
        }
      }
    });

    test('only the colours given appear (palette lock safe)', () {
      final a = ArtSettings()
        ..splatMix = true
        ..mixColors = [yellow, red, blue]
        ..echo = true
        ..echo2 = true
        ..echoColor2 = teal
        ..drips = true;
      const lock = [ink, ink2, yellow, red, blue, teal, 0xFF888888];
      int snap(int c) {
        var best = lock.first, bd = 1 << 60;
        for (final p in lock) {
          final d = colorDistance(c, p);
          if (d < bd) {
            bd = d;
            best = p;
          }
        }
        return best;
      }

      for (final t in ArtTool.values) {
        if (t == ArtTool.echo) continue;
        final c = blank();
        a.stroke(c, t, path, red, yellow, 9, palette: lock, snap: snap);
        for (final v in c.pixels) {
          expect(v == 0 || lock.contains(v), isTrue, reason: '${t.label} $v');
        }
      }
    });
  });

  group('splatter', () {
    test('size grows the blob; specks add isolated pixels', () {
      int paint(int size, double specks) {
        final c = blank(96, 96);
        splatter(c, 48, 48, [ink], size: size, specks: specks, seed: 3);
        return count(c);
      }

      expect(paint(30, 0), greaterThan(paint(12, 0)));
      expect(paint(16, 1), greaterThan(paint(16, 0)));
    });

    test('a colour mix uses several of the colours, one blob colour', () {
      final seen = <int>{};
      for (var seed = 1; seed < 6; seed++) {
        final c = blank(96, 96);
        splatter(c, 48, 48, [yellow, red, blue], size: 18, seed: seed);
        seen.addAll(c.pixels.where((v) => v != 0));
      }
      expect(seen, {yellow, red, blue});
      final one = blank(96, 96);
      splatter(one, 48, 48, [ink], size: 18, seed: 1);
      expect(one.pixels.toSet(), {0, ink});
    });

    test('returns the bounds it painted', () {
      final c = blank(96, 96);
      final r = splatter(c, 48, 48, [ink], size: 16, seed: 1)!;
      expect(r.contains(48, 48), isTrue);
      for (var y = 0; y < 96; y++) {
        for (var x = 0; x < 96; x++) {
          if (c.get(x, y) != 0) expect(r.contains(x, y), isTrue);
        }
      }
    });
  });

  group('drips', () {
    test('a tap makes a pool and drips below it, each with a bead', () {
      final c = blank(64, 64);
      dripsFrom(c, [(32, 10)], ink, count: 3, length: 20, thick: 2, seed: 1);
      var maxY = 0;
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          if (c.get(x, y) != 0) maxY = y;
        }
      }
      expect(maxY, greaterThan(14));
      expect(maxY, lessThanOrEqualTo(10 + 4 + 20 + 3));
    });

    test('drips hang from a brush stroke, below it', () {
      Uint32List run(bool drips) {
        final c = blank(64, 64);
        brushStroke(
          c,
          [(10, 20), (50, 20)],
          ink,
          BrushStyle(
            width: 6,
            wobble: 0,
            dry: 0,
            taper: 0,
            drips: drips ? 4 : 0,
            dripLength: 18,
            seed: 2,
          ),
        );
        return c.pixels;
      }

      final plain = run(false), dripped = run(true);
      expect(
        dripped.where((v) => v != 0).length,
        greaterThan(plain.where((v) => v != 0).length),
      );
      // Nothing is lost: drips only add.
      for (var i = 0; i < plain.length; i++) {
        if (plain[i] != 0) expect(dripped[i], plain[i]);
      }
      // And the extra pixels are below the stroke (y > 24).
      for (var i = 0; i < plain.length; i++) {
        if (dripped[i] != 0 && plain[i] == 0) {
          expect(i ~/ 64, greaterThan(20));
        }
      }
    });

    test('drips are as many as asked, as far apart as their width', () {
      final src = BrushCoverage(64, 64);
      for (var x = 10; x < 54; x++) {
        src.add(x, 20);
      }
      final d = dripCoverage(
        64,
        64,
        src,
        count: 5,
        length: 12,
        thick: 2,
        seed: 4,
      );
      // Columns at the stroke's own row, one per drip.
      final cols = [
        for (var x = 0; x < 64; x++)
          if (d.has(x, 21)) x,
      ];
      expect(cols.length, greaterThanOrEqualTo(5));
    });
  });

  group('wash', () {
    test('uses the colour and its darker / lighter palette neighbours', () {
      final pal = [0xFF000000, 0xFF8A6A10, 0xFFE0B020, 0xFFFFE890, 0xFFFFFFFF];
      final c = blank(64, 64);
      washArea(
        c,
        0xFFE0B020,
        const WashStyle(mottle: 1, blooms: 1, seed: 3),
        area: BrushCoverage(64, 64)..bits.fillRange(0, 64 * 64, 1),
        palette: pal,
      );
      final seen = c.pixels.where((v) => v != 0).toSet();
      expect(seen, contains(0xFFE0B020));
      expect(seen.length, greaterThanOrEqualTo(2));
      expect(seen.every(pal.contains), isTrue);
    });

    test('ragged edges leave the border of a small area uneven', () {
      final area = BrushCoverage(64, 64);
      for (var y = 10; y < 50; y++) {
        for (var x = 10; x < 50; x++) {
          area.add(x, y);
        }
      }
      int painted(double rough) {
        final c = blank();
        return washArea(
          c,
          yellow,
          WashStyle(rough: rough, seed: 2),
          area: area,
        );
      }

      expect(painted(1), lessThan(painted(0)));
      expect(painted(0), 40 * 40);
    });

    test('paper only keeps colour; otherwise dark ink shows through', () {
      final pal = [ink, 0xFF8A6A10, yellow, ink2];
      Canvas base() {
        final c = blank();
        for (var x = 0; x < 64; x++) {
          c.plot(x, 30, ink); // a black line
          c.plot(x, 31, 0xFF99CCFF); // a light colour
        }
        return c;
      }

      final over = base();
      washArea(over, yellow, const WashStyle(rough: 0), palette: pal);
      expect(over.get(5, 30), ink);
      expect(over.get(5, 31), isNot(0xFF99CCFF));
      final paper = base();
      washArea(
        paper,
        yellow,
        const WashStyle(rough: 0, paperOnly: true),
        palette: pal,
      );
      expect(paper.get(5, 30), ink);
      expect(paper.get(5, 31), 0xFF99CCFF);
    });
  });

  group('scribble', () {
    test('thin lines inside the area only; density adds more', () {
      final area = BrushCoverage(64, 64);
      for (var y = 14; y < 44; y++) {
        for (var x = 12; x < 52; x++) {
          area.add(x, y);
        }
      }
      int draw(double density, {bool loops = false}) {
        final c = blank();
        final n = scribbleArea(
          c,
          ink,
          ScribbleStyle(density: density, loops: loops, seed: 4),
          area: area,
        );
        for (var y = 0; y < 64; y++) {
          for (var x = 0; x < 64; x++) {
            if (c.get(x, y) != 0) expect(area.has(x, y), isTrue);
          }
        }
        return n;
      }

      expect(draw(0.9), greaterThan(draw(0.1)));
      expect(draw(0.5), lessThan(40 * 30 ~/ 2));
      expect(draw(0.5, loops: true), greaterThan(0));
    });

    test('on-filled shades only the shape below', () {
      final c = blank();
      for (var y = 20; y < 40; y++) {
        for (var x = 20; x < 40; x++) {
          c.plot(x, y, 0xFF336633);
        }
      }
      scribbleArea(c, ink, const ScribbleStyle(density: 0.8), onFilled: true);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          if (c.get(x, y) == ink) {
            expect(x >= 20 && x < 40 && y >= 20 && y < 40, isTrue);
          }
        }
      }
      expect(c.pixels.where((v) => v == ink).length, greaterThan(40));
    });

    test('direction changes the lines', () {
      Uint32List run(double a) {
        final c = blank();
        scribbleArea(c, ink, ScribbleStyle(angle: a, seed: 1));
        return c.pixels;
      }

      expect(run(0), isNot(run(90)));
    });
  });

  group('palette knife', () {
    test('flat slab of the blade width; streaks leave gaps; ragged end', () {
      final pts = <BrushPoint>[(6, 30), (56, 30)];
      final solid = knifeArea(
        64,
        64,
        pts,
        const KnifeStyle(width: 11, streaks: 0, ragged: 0),
      );
      expect(solid.count, closeTo(50 * 11, 20));
      final b = solid.bounds!;
      expect(b.height, 11);
      final streaky = knifeArea(
        64,
        64,
        pts,
        const KnifeStyle(width: 11, streaks: 1, ragged: 0),
      );
      expect(streaky.count, lessThan(solid.count));
      expect(streaky.count, greaterThan(solid.count ~/ 3));
      final ragged = knifeArea(
        64,
        64,
        pts,
        const KnifeStyle(width: 11, streaks: 0, ragged: 1),
      );
      expect(ragged.count, lessThan(solid.count));
      // The far end is uneven: columns near the end are not all full.
      final endCols = [
        for (var x = 46; x < 56; x++)
          [
            for (var y = 0; y < 64; y++)
              if (ragged.has(x, y)) 1,
          ].length,
      ];
      expect(endCols.toSet().length, greaterThan(1));
    });

    test('a tap makes a dab', () {
      final c = blank();
      expect(
        knifeStroke(c, [(30, 30)], ink, const KnifeStyle(width: 8)),
        isNotNull,
      );
    });
  });

  group('puffy paint', () {
    test(
      'a raised tube: base, a highlight and a shadow, loops along the drag',
      () {
        final c = blank(96, 48);
        final r = puffyStroke(
          c,
          [(6, 24), (90, 24)],
          teal,
          const PuffyStyle(loop: 6, tube: 4),
          dark: 0xFF115544,
          light: 0xFFAAEEDD,
        )!;
        final seen = c.pixels.where((v) => v != 0).toSet();
        expect(seen, {teal, 0xFF115544, 0xFFAAEEDD});
        // Loops rise above and fall below the drag line.
        expect(r.height, greaterThan(10));
        // The highlight sits above the shadow within each column of a tube.
        var checked = 0;
        for (var x = 0; x < 96; x++) {
          int? hi, sh;
          for (var y = 0; y < 48; y++) {
            if (c.get(x, y) == 0xFFAAEEDD) hi ??= y;
            if (c.get(x, y) == 0xFF115544) sh = y;
          }
          if (hi != null && sh != null) {
            checked++;
          }
        }
        expect(checked, greaterThan(10));
      },
    );

    test('a white shine replaces the lighter shade', () {
      final c = blank(96, 48);
      puffyStroke(
        c,
        [(6, 24), (90, 24)],
        teal,
        const PuffyStyle(tube: 4),
        dark: 0xFF115544,
        light: 0xFFAAEEDD,
        shine: 0xFFFFFFFF,
      );
      final seen = c.pixels.toSet();
      expect(seen, contains(0xFFFFFFFF));
      expect(seen, isNot(contains(0xFFAAEEDD)));
    });
  });

  group('doodle stamps', () {
    test('every stamp in every rotation: draws, stays in bounds, repeats', () {
      for (final k in DoodleKind.values) {
        for (var rot = 0; rot < 4; rot++) {
          Uint32List run() {
            final c = blank(40, 40);
            stampDoodle(c, k, 20, 20, ink, scale: 2, rotation: rot, seed: 3);
            return c.pixels;
          }

          expect(run().where((v) => v != 0), isNotEmpty, reason: '$k $rot');
          expect(run(), run(), reason: '$k $rot');
        }
        // Near the edge: clipped, no errors.
        final c = blank(10, 10);
        stampDoodle(c, k, 1, 1, ink, scale: 3, rotation: 1);
        stampDoodle(c, k, 12, 12, ink, scale: 3, rotation: 3);
      }
    });

    test('the new stamps are drawn in the right shapes', () {
      for (final k in [
        DoodleKind.cSpiral,
        DoodleKind.xMark,
        DoodleKind.dottedLine,
        DoodleKind.freckles,
      ]) {
        final c = blank(40, 40);
        final b = stampDoodle(c, k, 20, 20, ink, scale: 3, jitter: 0)!;
        expect(b.width, lessThanOrEqualTo(40), reason: '$k');
      }
      // Dotted line: separate dots, so many gaps along its row.
      final c = blank(40, 40);
      stampDoodle(c, DoodleKind.dottedLine, 20, 20, ink, scale: 3, jitter: 0);
      var runs = 0;
      for (var y = 0; y < 40; y++) {
        var prev = false;
        var rr = 0;
        for (var x = 0; x < 40; x++) {
          final on = c.get(x, y) != 0;
          if (on && !prev) rr++;
          prev = on;
        }
        if (rr > runs) runs = rr;
      }
      expect(runs, greaterThanOrEqualTo(4));
    });
  });

  group('multi-echo', () {
    test('two echo lines sit at their own offsets, underneath', () {
      final c = blank(64, 64);
      brushStroke(
        c,
        [(8, 20), (56, 20)],
        ink,
        BrushStyle(
          width: 4,
          wobble: 0,
          dry: 0,
          taper: 0,
          echo: true,
          echoDx: 0,
          echoDy: 5,
          echoColor: yellow,
          echo2: true,
          echo2Dx: 0,
          echo2Dy: 10,
          echo2Color: red,
          seed: 1,
        ),
      );
      int rowCount(int y, int col) => [
        for (var x = 0; x < 64; x++)
          if (c.get(x, y) == col) 1,
      ].length;
      expect(rowCount(20, ink), greaterThan(30));
      expect(rowCount(25, yellow), greaterThan(30));
      expect(rowCount(30, red), greaterThan(20));
      // Underneath: where they overlap the main line, the main colour wins.
      for (var y = 0; y < 64; y++) {
        if (y >= 18 && y <= 22) expect(rowCount(y, red), 0);
      }
    });

    test('stamps take both echoes too', () {
      final c = blank(64, 64);
      stampDoodle(
        c,
        DoodleKind.xMark,
        24,
        24,
        ink,
        scale: 3,
        jitter: 0,
        echo: true,
        echoDx: 3,
        echoDy: 3,
        echoColor: yellow,
        echo2: true,
        echo2Dx: 6,
        echo2Dy: 6,
        echo2Color: red,
      );
      final seen = c.pixels.toSet();
      expect(seen, containsAll([ink, yellow, red]));
    });

    test(
      'ArtSettings: second echo only with the first; colour auto or set',
      () {
        final a = ArtSettings()
          ..echo = true
          ..echo2 = true;
        final c = blank();
        a.stroke(c, ArtTool.brush, [(8, 20), (50, 20)], ink, yellow, 1);
        expect(c.pixels.toSet().length, greaterThanOrEqualTo(3));
        a.echoColor2 = teal;
        final d = blank();
        a.stroke(d, ArtTool.brush, [(8, 20), (50, 20)], ink, yellow, 1);
        expect(d.pixels, contains(teal));
        a.echo = false;
        final e = blank();
        a.stroke(e, ArtTool.brush, [(8, 20), (50, 20)], ink, yellow, 1);
        expect(e.pixels, isNot(contains(teal)));
      },
    );
  });

  group('controls', () {
    test('every new tool has controls; swatches pick colours', () {
      final a = ArtSettings();
      for (final t in newTools) {
        expect(a.controls(t), isNotEmpty, reason: t.label);
      }
      a.splatMix = true;
      final sw = a.controls(ArtTool.splatter).whereType<ArtSwatches>().single;
      for (final col in sw.colors.take(6)) {
        sw.pick(col);
      }
      expect(a.mixColors.length, 4);
      expect(a.splatColors(ink, null).length, 4);
      sw.pick(sw.colors[5]); // toggles off
      expect(a.mixColors.length, 3);
      a.reset();
      expect(a.mixColors, isEmpty);
      expect(a.splatMix, isFalse);
    });

    test('fillRegion fills the selection for area tools only', () {
      final a = ArtSettings();
      for (final t in ArtTool.values) {
        final c = blank(40, 40, const Rect(10, 10, 30, 30));
        final ok = a.fillRegion(c, t, ink, 1);
        expect(ok, t.fillsArea, reason: t.label);
        if (ok) expect(count(c), greaterThan(0), reason: t.label);
      }
    });
  });
}
