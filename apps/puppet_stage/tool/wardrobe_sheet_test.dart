// Approval sheets for the wardrobe (package:character_kit/facet.dart:
// wardrobeParts, wardrobeOutfits; the build list is character_kit's
// WARDROBE_CATALOG.md). Per batch of new garments:
//   <name>_outfit.png  the look on Juno: front, 3/4, side, back and a
//                      dance move, clean and PS1
//   <name>_items.png   each garment close up: front, side, back, and PS1
//   <name>_bodies.png  the looks on the other body types and on random
//                      characters (one cut dresses every body)
//
//   flutter test tool/wardrobe_sheet_test.dart --dart-define=OUT=/some/dir
//   (--dart-define=NAME=batch1 names the files)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, restPose;

const cellW = 320.0, cellH = 440.0, headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 13,
  bool bold = false,
}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            fontFamily: 'Inter',
            fontSize: size,
            fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
          ),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1200));
  c.drawParagraph(p, ui.Offset(x, y));
}

Mesh _disc(double rx, double rz) {
  final b = MeshBuilder();
  final c = b.vertex(0, 0, 0, 0, 1, 0, 0, 0);
  const n = 16;
  for (var i = 0; i <= n; i++) {
    final a = 2 * math.pi * i / n;
    b.vertex(math.cos(a) * rx, 0, -math.sin(a) * rz, 0, 1, 0, 0, 0);
  }
  for (var i = 0; i < n; i++) {
    b.triangle(c, c + 1 + i, c + 2 + i);
  }
  return b.build();
}

Scene _stage(Node actor) {
  final scene = Scene(
    sky: grey,
    ambient: 0xFFB4B4B8,
    sunDirection: Vector3(0.45, -0.6, -0.66),
    sunColor: 0xFF5C5A54,
    fogNear: 50,
    fogFar: 90,
  );
  scene.root.add(
    Node(
      mesh: _disc(0.36, 0.26),
      material: Surface(color: 0xFF76767A, lit: false),
      position: Vector3(0, 0.002, 0),
      layer: -1,
    ),
  );
  scene.root.add(actor);
  return scene;
}

void _cell(
  ui.Canvas canvas,
  Renderer r,
  Node actor,
  double x,
  double y,
  Vector3 target,
  double distance,
  RenderOptions o, {
  double lift = 0,
  double fov = 30,
}) {
  canvas.save();
  canvas.translate(x, y);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
  r.paint(
    canvas,
    const ui.Size(cellW, cellH),
    _stage(actor),
    Camera(
      position: target + Vector3(0, lift, distance),
      pitch: -math.atan2(lift, distance),
      fov: fov,
    ),
    o,
  );
  canvas.restore();
  r.clearCache();
}

void _turn(FacetCharacter c, double degrees) => c.root.rotation =
    Quaternion.axisAngle(Vector3(0, 1, 0), degrees * math.pi / 180);

void _aPose(FacetCharacter c) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  c.joints['lowerArmL']!.rotation = euler(-8, 0, 0);
  c.joints['lowerArmR']!.rotation = euler(-8, 0, 0);
}

void _move(FacetCharacter c, String id, double t) {
  final pc = Character(
    'human',
    c.root,
    c.joints,
    c.rest,
    c.hipsY,
    liftRef: FacetCharacter.liftRef,
  );
  final clip = clipsFor(pc)[id]!;
  restPose(pc);
  clip.apply(clip.duration * t);
}

class _Sheet {
  _Sheet(this.cols, this.rows, this.title) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(canvas, title, 12, 10, size: 20, bold: true);
  }
  final int cols, rows;
  final String title;
  final rec = ui.PictureRecorder();
  late final canvas = ui.Canvas(rec);
  double get w => cellW * cols;
  double get h => headerH + cellH * rows;

  void label(String s, int col, int row, {double up = 24}) =>
      _text(canvas, s, col * cellW + 10, headerH + row * cellH + cellH - up);

  Future<void> save(String path) async {
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'wardrobe');
  test('wardrobe sheets', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    final look = wardrobeOutfits.first;
    final design = look.on(junoDesign);
    expect(design.validate(), isEmpty);
    final spec = design.toSpec();
    final clean = await buildFacet(spec, look: FacetLook.clean);
    final ps1 = await buildFacet(spec);
    final spent = FacetParts.spent(spec);
    final mid = Vector3(0, spec.height * 0.5, 0);
    final dist = spec.height * 2.1 + 0.5;

    // The look on Juno.
    {
      final s = _Sheet(
        5,
        2,
        '${look.label} on Juno · ${clean.model.triangleCount} triangles '
        '(top ${spent[PartSlot.top]}, bottom ${spent[PartSlot.bottom]}, '
        'shoes ${spent[PartSlot.shoes]})',
      );
      for (final (row, c, o, tag) in [
        (0, clean, cleanO, 'clean'),
        (1, ps1, ps1O, 'PS1'),
      ]) {
        for (final (col, turn, what) in [
          (0, 0.0, 'Front'),
          (1, 35.0, '3/4'),
          (2, 90.0, 'Side'),
          (3, 180.0, 'Back'),
        ]) {
          _aPose(c);
          _turn(c, turn);
          _cell(
            s.canvas,
            r,
            c.root,
            col * cellW,
            headerH + row * cellH,
            mid,
            dist,
            o,
            lift: 0.15,
          );
          s.label('$what ($tag)', col, row);
        }
        _move(c, 'shimmy', 0.2);
        _turn(c, 20);
        _cell(
          s.canvas,
          r,
          c.root,
          4 * cellW,
          headerH + row * cellH,
          mid,
          dist,
          o,
          lift: 0.15,
        );
        s.label('Move: shimmy ($tag)', 4, row);
      }
      await s.save('$out/${name}_outfit.png');
    }

    // Each garment close up, and in motion.
    {
      final s = _Sheet(5, 4, 'Garments close up (on Juno)');
      // The sneakers are shown under Juno's own shorts (under the jeans
      // only their toes show).
      final shoeSpec = junoDesign
          .copyWith(
            shoes: look.shoes,
            colors: {...junoDesign.colors}
              ..[ColorChannel.sole] = look.colors[ColorChannel.sole]!,
          )
          .toSpec();
      final shoeClean = await buildFacet(shoeSpec, look: FacetLook.clean);
      final shoePs1 = await buildFacet(shoeSpec);
      final views = [
        (
          'Oversized tee',
          Vector3(0, (spec.hipsY + spec.neckY) / 2 - 0.03, 0),
          1.75,
          0.05,
        ),
        ('Baggy jeans', Vector3(0, spec.hipsY * 0.5, 0), 2.6, 0.1),
        ('Chunky sneakers', Vector3(0, 0.1, 0.03), 1.05, 0.22),
      ];
      for (final (row, (what, target, d, lift)) in views.indexed) {
        final cc = row == 2 ? shoeClean : clean, pp = row == 2 ? shoePs1 : ps1;
        for (final (col, turn, c, o, tag) in [
          (0, 0.0, cc, cleanO, 'front'),
          (1, 90.0, cc, cleanO, 'side'),
          (2, 180.0, cc, cleanO, 'back'),
          (3, -40.0, cc, cleanO, '3/4'),
          (4, 35.0, pp, ps1O, '3/4, PS1'),
        ]) {
          _aPose(c);
          _turn(c, turn);
          _cell(
            s.canvas,
            r,
            c.root,
            col * cellW,
            headerH + row * cellH,
            target,
            d,
            o,
            lift: lift,
          );
          s.label('$what: $tag', col, row);
        }
      }
      for (final (col, (id, t, turn)) in const [
        ('walk', 0.0, 60.0),
        ('cheer', 0.25, 20.0),
        ('crouch', 0.9, 50.0),
        ('kick', 0.4, 70.0),
        ('sit', 0.9, 60.0),
      ].indexed) {
        _move(clean, id, t);
        _turn(clean, turn);
        _cell(
          s.canvas,
          r,
          clean.root,
          col * cellW,
          headerH + 3 * cellH,
          mid - Vector3(0, 0.1, 0),
          dist,
          cleanO,
          lift: 0.15,
        );
        s.label('Move: $id', col, 3);
      }
      shoeClean.dispose();
      shoePs1.dispose();
      await s.save('$out/${name}_items.png');
    }
    clean.dispose();
    ps1.dispose();

    // One cut, every body: the looks on the base set and random bodies.
    {
      final people = <(String, CharacterDesign)>[
        ('Juno', wardrobeOutfits[1].on(junoDesign)),
        ('Juno', wardrobeOutfits[2].on(junoDesign)),
        ('Kei', wardrobeOutfits[0].on(keiDesign)),
        ('Kei', wardrobeOutfits[1].on(keiDesign)),
        ('Bo', wardrobeOutfits[2].on(boDesign)),
        ('Bo', wardrobeOutfits[0].on(boDesign)),
        for (final (i, seed) in [3, 8, 12, 21].indexed)
          (
            'Random $seed',
            wardrobeOutfits[i % wardrobeOutfits.length].on(
              CharacterDesign.random(seed),
            ),
          ),
      ];
      final s = _Sheet(5, 2, 'One cut on every body (clean)');
      for (final (i, (who, d)) in people.indexed) {
        expect(d.validate(), isEmpty, reason: who);
        final c = await buildFacet(d.toSpec(), look: FacetLook.clean);
        _aPose(c);
        _turn(c, i.isEven ? 25 : -25);
        // (Everyone at one scale.)
        _cell(
          s.canvas,
          r,
          c.root,
          (i % 5) * cellW,
          headerH + (i ~/ 5) * cellH,
          Vector3(0, 0.86, 0),
          4.3,
          cleanO,
          lift: 0.15,
        );
        s.label(
          '$who (${d.body}) · ${c.model.triangleCount} triangles',
          i % 5,
          i ~/ 5,
        );
        c.dispose();
      }
      await s.save('$out/${name}_bodies.png');
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
