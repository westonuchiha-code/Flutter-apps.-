// Approval sheets for the rides (package:ride_kit), drawn with engine3d's
// renderer, PS1 and clean:
//   shapes.png            every deck shape: top, side, from under
//   boards_<n>_<look>.png the ready-made boards: top, underside, side,
//                         from above and from below
//   close_<look>.png      their trucks and wheels close up
//   decks.png, grips.png, trucks.png, wheels.png   every option of each
//   graphics_<n>_<look>.png  every graphic in each colourway, underside
//   wear.png, addons.png, decals.png, type.png
//
//   flutter test tool/ride_sheet_test.dart --dart-define=OUT=/some/dir
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_kit/ride_kit.dart';

const headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(ui.Canvas c, String s, double x, double y, {double size = 12}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1600));
  c.drawParagraph(p, ui.Offset(x, y));
}

class _Sheet {
  _Sheet(this.cols, this.rows, this.cw, this.ch, String title) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(canvas, title, 12, 12, size: 17);
  }
  final int cols, rows;
  final double cw, ch;
  final rec = ui.PictureRecorder();
  late final canvas = ui.Canvas(rec);
  final renderer = Renderer();
  double get w => cw * cols;
  double get h => headerH + ch * rows;

  /// Draws [ride] in a cell. [ps1] is the console's picture at half the
  /// cell's size, doubled.
  void cell(
    Ride ride,
    int col,
    int row,
    RideShot shot, {
    bool ps1 = false,
    String? label,
  }) {
    canvas.save();
    canvas.translate(col * cw, headerH + row * ch);
    canvas.clipRect(ui.Rect.fromLTWH(0, 0, cw, ch));
    renderer.paint(
      canvas,
      ui.Size(cw, ch),
      Scene(sky: grey, fogNear: 50, fogFar: 90)..root.add(ride.root),
      shot.camera(),
      ps1 ? RenderOptions(lowRes: ch ~/ 2) : RenderOptions.clean,
    );
    canvas.restore();
    renderer.clearCache();
    if (label != null) {
      _text(canvas, label, col * cw + 8, headerH + row * ch + ch - 20);
    }
  }

  Future<void> save(String path) async {
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  }
}

/// The views of a board lying along the cell ([aspect] wide for 1 high).
List<(String, RideShot)> _views(Ride r, double aspect) {
  final l = deckShape(r.model.design.parts['shape'] ?? '').length;
  final y = r.attach.standY;
  final span = l * 1.12 / aspect;
  const flat = math.pi / 2 - 0.001;
  return [
    ('top', RideShot(Vector3(0, y, 0), span, -flat, 0)),
    ('underside', RideShot(Vector3(0, y, 0), span, flat, 0)),
    ('side', RideShot(Vector3(0, y * 0.6, 0), span, -0.03, 0)),
    ('from above', RideShot(Vector3(0, y * 0.6, 0), span, -0.5, 0.6)),
    ('from below', RideShot(Vector3(0, y * 0.6, 0), span, 0.42, 0.6)),
    (
      'truck side',
      RideShot(r.shot('trucks').target + Vector3(0, 0.02, 0), 0.2, -0.03, 0.12),
    ),
    (
      'truck end',
      RideShot(
        r.shot('trucks').target + Vector3(0, 0.02, 0),
        0.3,
        0.12,
        math.pi / 2 - 0.25,
      ),
    ),
  ];
}

ItemDesign _with(ItemDesign d, RideSlotKind kind, String slot, String option) =>
    skateboardType.slot(kind, slot)!.setIn(d, option);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  test('ride sheets', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    Future<Ride> make(ItemDesign d, [bool ps1 = false]) {
      expect(RideKit.validate(d), isEmpty, reason: d.name);
      return buildRide(d, look: ps1 ? FacetLook.ps1 : FacetLook.clean);
    }

    // Every shape, in bare maple.
    {
      final s = _Sheet(3, deckShapes.length, 480, 150, 'Deck shapes (clean)');
      for (final (row, shape) in deckShapes.indexed) {
        final r = await make(
          ItemDesign(
            type: 'skateboard',
            parts: {'shape': shape.id, 'grip': 'none'},
            colors: const {'wheel': 0xFFE2261C},
          ),
        );
        final v = _views(r, 480 / 150);
        s.cell(
          r,
          0,
          row,
          v[0].$2,
          label:
              '${shape.label} (${shape.era})  '
              '${(shape.length * 100).round()} x '
              '${(shape.width * 100).round()} cm  '
              '${r.model.triangleCount} tris',
        );
        s.cell(r, 1, row, v[2].$2);
        s.cell(r, 2, row, v[4].$2);
        r.dispose();
      }
      await s.save('$out/shapes.png');
    }

    // The ready-made boards, five to a sheet.
    for (final ps1 in [false, true]) {
      for (var from = 0; from < skateboardPresets.length; from += 5) {
        final boards = skateboardPresets.skip(from).take(5).toList();
        final s = _Sheet(
          5,
          boards.length,
          480,
          240,
          'Boards ${from + 1}-${from + boards.length} '
          '(${ps1 ? 'PS1' : 'clean'})',
        );
        for (final (row, d) in boards.indexed) {
          final r = await make(d, ps1);
          for (final (col, (name, shot)) in _views(r, 2).take(5).indexed) {
            s.cell(
              r,
              col,
              row,
              shot,
              ps1: ps1,
              label: col == 0
                  ? '${d.name}  ${r.model.triangleCount} tris'
                  : name,
            );
          }
          r.dispose();
        }
        await s.save(
          '$out/boards_${from ~/ 5 + 1}_${ps1 ? 'ps1' : 'clean'}.png',
        );
      }
    }

    // Trucks and wheels close up.
    for (final ps1 in [false, true]) {
      final boards = skateboardPresets;
      final s = _Sheet(
        5,
        (boards.length / 5).ceil() * 2,
        340,
        300,
        'Trucks and wheels (${ps1 ? 'PS1' : 'clean'})',
      );
      for (final (i, d) in boards.indexed) {
        final r = await make(d, ps1);
        s.cell(r, i % 5, i ~/ 5 * 2, r.shot('trucks'), ps1: ps1, label: d.name);
        s.cell(r, i % 5, i ~/ 5 * 2 + 1, r.shot('wheels'), ps1: ps1);
        r.dispose();
      }
      await s.save('$out/close_${ps1 ? 'ps1' : 'clean'}.png');
    }

    // Every option of a slot on one board.
    Future<void> options(
      String file,
      String title,
      ItemDesign base,
      RideSlotKind kind,
      String slot,
      List<String> shots, {
      double cw = 300,
      double ch = 240,
    }) async {
      final opts = skateboardType.slot(kind, slot)!.options;
      final s = _Sheet(opts.length, shots.length * 2, cw, ch, title);
      for (final (col, o) in opts.indexed) {
        for (final ps1 in [false, true]) {
          final r = await make(_with(base, kind, slot, o.id), ps1);
          final views = {for (final (n, v) in _views(r, cw / ch)) n: v};
          for (final (i, name) in shots.indexed) {
            s.cell(
              r,
              col,
              i * 2 + (ps1 ? 1 : 0),
              views[name] ?? r.shot(name),
              ps1: ps1,
              label: i == 0 && !ps1 ? o.label : (ps1 ? 'PS1' : null),
            );
          }
          r.dispose();
        }
      }
      await s.save('$out/$file');
    }

    // Every graphic in every colourway, undersides side by side.
    final plain = RideKit.repair(
      const ItemDesign(
        type: 'skateboard',
        parts: {'shape': 'popsicle', 'wheels': 'street'},
        materials: {'deck': 'painted', 'trucks': 'polished'},
        colors: {'wheel': 0xFFF5F0DE, 'core': 0xFF17171B},
      ),
    );
    final graphics = skateboardType
        .slot(RideSlotKind.part, 'graphic')!
        .options
        .where((o) => o.colorways.isNotEmpty)
        .toList();
    for (final ps1 in [false, true]) {
      for (var from = 0; from < graphics.length; from += 6) {
        final set = graphics.skip(from).take(6).toList();
        final s = _Sheet(
          3,
          set.length,
          560,
          180,
          'Graphics ${from + 1}-${from + set.length}, each colourway '
          '(${ps1 ? 'PS1' : 'clean'})',
        );
        for (final (row, g) in set.indexed) {
          for (final (col, way) in g.colorways.indexed) {
            final r = await make(
              way.applyTo(_with(plain, RideSlotKind.part, 'graphic', g.id)),
              ps1,
            );
            s.cell(
              r,
              col,
              row,
              _views(r, 560 / 180)[1].$2,
              ps1: ps1,
              label: '${g.label}: ${way.label}',
            );
            r.dispose();
          }
        }
        await s.save(
          '$out/graphics_${from ~/ 6 + 1}_${ps1 ? 'ps1' : 'clean'}.png',
        );
      }
    }

    // The words of the big type graphic, and it on other shapes/decks.
    {
      final words = skateboardType.slot(RideSlotKind.style, 'word')!.options;
      final s = _Sheet(3, 4, 560, 180, 'Big type: our words (clean, PS1)');
      final type = skateboardType
          .slot(RideSlotKind.part, 'graphic')!
          .option('type')!;
      for (final (i, w) in words.indexed) {
        for (final ps1 in [false, true]) {
          final r = await make(
            type.colorways[i % 3].applyTo(
              _with(
                _with(plain, RideSlotKind.part, 'graphic', 'type'),
                RideSlotKind.style,
                'word',
                w.id,
              ),
            ),
            ps1,
          );
          s.cell(
            r,
            i % 3,
            i ~/ 3 * 2 + (ps1 ? 1 : 0),
            _views(r, 560 / 180)[1].$2,
            ps1: ps1,
            label: ps1 ? 'PS1' : w.label,
          );
          r.dispose();
        }
      }
      await s.save('$out/type.png');
    }

    // Wear: three boards, new to thrashed, underside and top.
    {
      final boards = [
        skateboardPresets[0],
        skateboardPresets[10],
        skateboardPresets[3],
        skateboardPresets[1],
      ];
      final wears = skateboardType.slot(RideSlotKind.style, 'wear')!;
      final s = _Sheet(
        6,
        boards.length * 2,
        400,
        150,
        'Wear: new, scuffed, thrashed (underside then top; clean over PS1)',
      );
      for (final (row, d) in boards.indexed) {
        for (final (i, w) in wears.options.indexed) {
          for (final ps1 in [false, true]) {
            final r = await make(wears.setIn(d, w.id), ps1);
            final v = _views(r, 400 / 150);
            s.cell(
              r,
              i,
              row * 2 + (ps1 ? 1 : 0),
              v[1].$2,
              ps1: ps1,
              label: ps1 ? 'PS1' : '${d.name}: ${w.label}',
            );
            s.cell(r, 3 + i, row * 2 + (ps1 ? 1 : 0), v[0].$2, ps1: ps1);
            r.dispose();
          }
        }
      }
      await s.save('$out/wear.png');
    }

    // Add-ons on the two boards that have them all, and decals.
    {
      final boards = [skateboardPresets[5], skateboardPresets[11]];
      final s = _Sheet(
        4,
        4,
        480,
        300,
        'Add-ons: rails, skid plate, nose '
        'guard, copers (clean over PS1)',
      );
      for (final (i, d) in boards.indexed) {
        for (final ps1 in [false, true]) {
          final r = await make(d, ps1);
          final v = _views(r, 480 / 300);
          final row = i * 2 + (ps1 ? 1 : 0);
          s.cell(
            r,
            0,
            row,
            v[1].$2,
            ps1: ps1,
            label:
                '${d.name}  '
                '${r.model.triangleCount} tris${ps1 ? '  PS1' : ''}',
          );
          s.cell(r, 1, row, v[4].$2, ps1: ps1);
          s.cell(r, 2, row, r.shot('trucks'), ps1: ps1);
          final l = deckShape(d.parts['shape']!).length;
          s.cell(
            r,
            3,
            row,
            RideShot(
              Vector3(l * 0.36, r.attach.standY * 0.8, 0),
              l * 0.36,
              0.5,
              math.pi / 2 - 0.7,
            ),
            ps1: ps1,
          );
          r.dispose();
        }
      }
      await s.save('$out/addons.png');
    }
    {
      // Every sticker of ours, a word label, a character print and a
      // picture handed in, on the underside; then turned and mirrored.
      final picture = RidePicture(
        4,
        4,
        Uint32List.fromList([
          for (var i = 0; i < 16; i++)
            (i ~/ 4 + i % 4).isEven ? 0xFFFF3B6B : 0xFF19B5C8,
        ]),
      );
      final ids = [for (final (id, _) in skateboardType.stickers) id];
      final base = plain.copyWith(
        colors: {...plain.colors, 'deck': 0xFF2447D6},
      );
      final designs = [
        base.copyWith(
          decals: [
            for (final (i, id) in ids.indexed)
              ItemDecal(
                part: 'deckBottom',
                art: id,
                u: i.isEven ? 0.3 : 0.7,
                v: 0.12 + (i ~/ 2) * 0.15,
                size: 0.42,
              ),
          ],
        ),
        base.copyWith(
          decals: const [
            ItemDecal(
              part: 'deckBottom',
              art: 'word:KWAZI',
              v: 0.16,
              size: 0.9,
            ),
            ItemDecal(
              part: 'deckBottom',
              art: 'word:SNERK!',
              v: 0.5,
              size: 1.6,
              turn: math.pi / 2,
            ),
            ItemDecal(
              part: 'deckBottom',
              art: 'mine',
              u: 0.3,
              v: 0.8,
              size: 0.4,
            ),
            ItemDecal(
              part: 'deckBottom',
              art: 'bolt',
              u: 0.72,
              v: 0.8,
              size: 0.5,
              turn: 0.5,
              mirror: true,
            ),
            ItemDecal(
              part: 'deckBottom',
              art: 'eye',
              u: 0.5,
              v: 0.31,
              size: 0.5,
            ),
            ItemDecal(part: 'deckTop', art: 'heart', u: 0.5, v: 0.5, size: 0.6),
            ItemDecal(part: 'deckTop', art: 'word:FLUMP', v: 0.12, size: 0.8),
          ],
        ),
      ];
      final s = _Sheet(
        2,
        4,
        700,
        220,
        'Decals and stickers (clean over PS1; '
        'second column: the top)',
      );
      for (final (i, d) in designs.indexed) {
        for (final ps1 in [false, true]) {
          final r = await buildRide(
            d,
            look: ps1 ? FacetLook.ps1 : FacetLook.clean,
            pictures: {'mine': picture},
          );
          final v = _views(r, 700 / 220);
          s.cell(r, 0, i * 2 + (ps1 ? 1 : 0), v[1].$2, ps1: ps1);
          s.cell(r, 1, i * 2 + (ps1 ? 1 : 0), v[0].$2, ps1: ps1);
          r.dispose();
        }
      }
      await s.save('$out/decals.png');
    }

    final pop = skateboardPresets.first;
    await options(
      'decks.png',
      'Deck materials (dyed plies), clean over PS1',
      _with(pop, RideSlotKind.part, 'grip', 'none'),
      RideSlotKind.material,
      'deck',
      ['underside', 'top', 'wheels'],
      cw: 260,
      ch: 200,
    );
    await options(
      'grips.png',
      'Grip tape, clean over PS1',
      pop.copyWith(
        colors: {
          ...pop.colors,
          'griptape': 0xFFFF7A1A,
          'griptape2': 0xFFFF7ACB,
        },
      ),
      RideSlotKind.part,
      'grip',
      ['top'],
      cw: 220,
      ch: 110,
    );
    await options(
      'trucks.png',
      'Truck finishes, clean over PS1',
      skateboardPresets[5],
      RideSlotKind.material,
      'trucks',
      ['trucks'],
    );
    await options(
      'truck_kinds.png',
      'Truck kinds, clean over PS1',
      plain.copyWith(
        colors: {...plain.colors, 'deck': 0xFF2447D6, 'bushing': 0xFFFF7A1A},
      ),
      RideSlotKind.part,
      'trucks',
      ['trucks', 'truck side', 'truck end'],
      cw: 420,
    );
    await options(
      'wheels.png',
      'Wheels, clean over PS1',
      skateboardPresets[5],
      RideSlotKind.part,
      'wheels',
      ['wheels'],
    );
    await options(
      'compounds.png',
      'Wheel compounds, clean over PS1',
      skateboardPresets[2],
      RideSlotKind.material,
      'wheels',
      ['wheels'],
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
