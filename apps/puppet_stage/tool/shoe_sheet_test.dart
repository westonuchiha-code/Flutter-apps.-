// Approval sheets for shoes (character_kit's skateShoes): each shoe close
// up from the side, 3/4 and behind, clean and PS1, then on the cast
// (bare legs, under baggy jeans, under track pants), and a sheet of
// every colourway.
//
//   flutter test tool/shoe_sheet_test.dart --dart-define=OUT=/some/dir
//       --dart-define=NAME=P17
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show euler;

const cellW = 300.0, cellH = 260.0, headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(ui.Canvas c, String s, double x, double y, {double size = 13}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1800));
  c.drawParagraph(p, ui.Offset(x, y));
}

void _cell(
  ui.Canvas canvas,
  Renderer r,
  FacetCharacter c,
  int col,
  int row,
  double turn,
  Vector3 target,
  double distance,
  RenderOptions o, {
  double lift = 0.05,
}) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  c.root.rotation = Quaternion.axisAngle(
    Vector3(0, 1, 0),
    turn * math.pi / 180,
  );
  final scene = Scene(
    sky: grey,
    ambient: 0xFFB4B4B8,
    sunDirection: Vector3(0.45, -0.6, -0.66),
    sunColor: 0xFF5C5A54,
    fogNear: 50,
    fogFar: 90,
  )..root.add(c.root);
  canvas.save();
  canvas.translate(col * cellW, headerH + row * cellH);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
  r.paint(
    canvas,
    const ui.Size(cellW, cellH),
    scene,
    Camera(
      position: target + Vector3(0, lift, distance),
      pitch: -math.atan2(lift, distance),
      fov: 30,
    ),
    o,
  );
  canvas.restore();
  r.clearCache();
}

void main() {
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'shoes');
  const only = String.fromEnvironment('ONLY');
  final shoes = [
    for (final p in skateShoes)
      if (only.isEmpty || only.split(',').contains(p.id)) p,
  ];
  late Renderer r;
  final cleanO = FacetLook.clean.render.copyWith(fog: false);
  final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
  CharacterDesign wearing(CharacterDesign d, ShoePart p, int way) =>
      d.copyWith(shoes: p.id).withColorway(p.colorways[way]);

  setUpAll(() async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    r = Renderer();
  });

  Future<void> save(
    ui.PictureRecorder rec,
    double w,
    double h,
    String f,
  ) async {
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$f').writeAsBytesSync(png!.buffer.asUint8List());
  }

  ui.Canvas sheet(ui.PictureRecorder rec, double w, double h, String title) {
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(canvas, title, 12, 10, size: 18);
    return canvas;
  }

  test('close up', () async {
    final rec = ui.PictureRecorder();
    final w = cellW * 6, h = headerH + cellH * shoes.length;
    final canvas = sheet(rec, w, h, 'Shoes close up (on Juno, bare legs)');
    for (final (row, p) in shoes.indexed) {
      final d = wearing(junoDesign, p, 0);
      expect(d.validate(), isEmpty, reason: p.id);
      final spec = d.toSpec();
      final clean = await buildFacet(spec, look: FacetLook.clean);
      final ps1 = await buildFacet(spec);
      final feet = Vector3(0, spec.shoeH * 0.55, spec.footLen * 0.1);
      for (final (col, c, o, turn, tag) in [
        (0, clean, cleanO, 90.0, 'side, clean'),
        (1, ps1, ps1O, 90.0, 'side, PS1'),
        (2, clean, cleanO, 40.0, '3/4, clean'),
        (3, ps1, ps1O, 40.0, '3/4, PS1'),
        (4, clean, cleanO, 150.0, 'behind, clean'),
        (5, ps1, ps1O, 0.0, 'front, PS1'),
      ]) {
        _cell(canvas, r, c, col, row, turn, feet, 0.95, o, lift: 0.12);
        _text(
          canvas,
          col == 0
              ? '${p.id} (${FacetParts.spent(spec)[PartSlot.shoes]} tris)'
              : tag,
          col * cellW + 8,
          headerH + row * cellH + cellH - 22,
        );
      }
      clean.dispose();
      ps1.dispose();
    }
    await save(rec, w, h, '${name}_close.png');
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('colourways', () async {
    final rec = ui.PictureRecorder();
    final w = cellW * 8, h = headerH + cellH * shoes.length;
    final canvas = sheet(rec, w, h, 'Shoe colourways: clean, then PS1');
    for (final (row, p) in shoes.indexed) {
      for (final (way, cw) in p.colorways.indexed) {
        final spec = wearing(junoDesign, p, way).toSpec();
        final clean = await buildFacet(spec, look: FacetLook.clean);
        final ps1 = await buildFacet(spec);
        final feet = Vector3(0, spec.shoeH * 0.55, spec.footLen * 0.1);
        for (final (half, c, o) in [(0, clean, cleanO), (1, ps1, ps1O)]) {
          final col = way * 2 + half;
          _cell(canvas, r, c, col, row, 65, feet, 0.95, o, lift: 0.12);
          _text(
            canvas,
            half == 0 ? cw.name : 'PS1',
            col * cellW + 8,
            headerH + row * cellH + cellH - 22,
          );
        }
        clean.dispose();
        ps1.dispose();
      }
    }
    await save(rec, w, h, '${name}_colourways.png');
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('on the cast', () async {
    const ch = 420.0;
    final rec = ui.PictureRecorder();
    final w = cellW * 6, h = headerH + ch * shoes.length;
    final canvas = sheet(
      rec,
      w,
      h,
      'Shoes on the cast: bare legs, under baggy jeans, under track pants',
    );
    final people = [junoDesign, keiDesign, boDesign];
    for (final (row, p) in shoes.indexed) {
      final who = people[row % 3];
      final way = 1 + row % 3;
      for (final (n, d) in [
        wearing(who, p, way),
        wearing(wardrobeOutfit('tee_and_jeans')!.on(who), p, way),
        wearing(wardrobeOutfit('crew_track')!.on(who), p, way),
      ].indexed) {
        expect(d.validate(), isEmpty, reason: p.id);
        final spec = d.toSpec();
        final clean = await buildFacet(spec, look: FacetLook.clean);
        final ps1 = await buildFacet(spec);
        for (final (half, c, o) in [(0, clean, cleanO), (1, ps1, ps1O)]) {
          final col = n * 2 + half;
          c.restPose();
          c.root.rotation = Quaternion.axisAngle(
            Vector3(0, 1, 0),
            (half == 0 ? 35 : 80) * math.pi / 180,
          );
          final scene = Scene(
            sky: grey,
            ambient: 0xFFB4B4B8,
            sunDirection: Vector3(0.45, -0.6, -0.66),
            sunColor: 0xFF5C5A54,
            fogNear: 50,
            fogFar: 90,
          )..root.add(c.root);
          canvas.save();
          canvas.translate(col * cellW, headerH + row * ch);
          canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, ch));
          // (Bare legs: the whole figure; trousers: knees down.)
          final whole = n == 0;
          final target = whole
              ? Vector3(0, spec.height * 0.5, 0)
              : Vector3(0, spec.kneeY * 0.55, 0);
          final dist = whole ? spec.height * 2.2 + 0.5 : 1.6;
          r.paint(
            canvas,
            const ui.Size(cellW, ch),
            scene,
            Camera(
              position: target + Vector3(0, 0.15, dist),
              pitch: -math.atan2(0.15, dist),
              fov: 30,
            ),
            o,
          );
          canvas.restore();
          r.clearCache();
          _text(
            canvas,
            half == 0
                ? '${spec.name}: ${p.label}, ${p.colorways[way].name}'
                : 'PS1',
            col * cellW + 8,
            headerH + row * ch + ch - 22,
          );
        }
        clean.dispose();
        ps1.dispose();
      }
    }
    await save(rec, w, h, '${name}_cast.png');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
