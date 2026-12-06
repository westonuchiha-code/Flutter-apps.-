// Juno in front of every backdrop, each drawn as a 1920×1080 TV would
// show it and put on one sheet (plus each one alone, full size).
//
//   flutter test tool/backdrop_sheet_test.dart --dart-define=OUT=/some/dir
//   (--dart-define=ONLY=pomo,swirl for some; LOOK=clean for the sharp
//   look; T=12 for another moment of the moving ones)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_creator/src/backdrops/backdrop.dart';
import 'package:character_creator/src/graphics_safety.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _out = String.fromEnvironment('OUT', defaultValue: '.');
const _only = String.fromEnvironment('ONLY');
const _look = String.fromEnvironment('LOOK', defaultValue: 'ps1');
const _t = String.fromEnvironment('T', defaultValue: '7');
const _cols = int.fromEnvironment('COLS', defaultValue: 3);

const _w = 1920, _h = 1080;
const _cellW = 960, _cellH = 540, _gap = 16, _label = 54;

/// The preview's turntable (as stage.dart builds it).
Node _podium() => Node(
  name: 'turntable',
  children: [
    Node(
      mesh: cylinderMesh(0.7, 0.03, segments: 24),
      material: Surface(color: 0xFFFF7A1A, lit: false, fogged: false),
      position: Vector3(0, -0.075, 0),
    )..layer = -2,
    Node(
      mesh: cylinderMesh(0.62, 0.05, segments: 24),
      material: Surface(color: 0xFF2B2A70, lit: false, fogged: false),
      position: Vector3(0, -0.05, 0),
    )..layer = -1,
  ],
);

Future<void> _save(ui.Image img, String name) async {
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  Directory(_out).createSync(recursive: true);
  File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Juno in front of every backdrop', () async {
    for (final (fam, file) in [
      ('Inter', '/usr/share/fonts/opentype/inter/Inter-Bold.otf'),
      ('PixelifySans', 'assets/fonts/PixelifySans.ttf'),
    ]) {
      final f = File(file);
      if (!f.existsSync()) continue;
      final l = FontLoader(fam)
        ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final look = FacetLook.named(_look);
    final lines = Backdrop.linesFor(look);
    final t = double.parse(_t);
    final which = [
      for (final b in Backdrop.values)
        if (_only.isEmpty || _only.split(',').contains(b.name)) b,
    ];
    const size = ui.Size(_w + 0.0, _h + 0.0);
    final model = FacetModel.build(junoDesign.toSpec(), look);
    final juno = await instantiateFacet(model);
    relaxArms(juno);
    final scene = Scene(sky: 0x00000000, fogNear: 60, fogFar: 90)
      ..root.add(_podium())
      ..root.add(juno.root);
    final cam = frameCamera(model.spec, Framing.full);
    final renderer = Renderer();
    final shots = <ui.Image>[];
    for (final b in which) {
      await BackdropCache.instance.ensure(b, size, lines);
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      paintBackdrop(canvas, size, b, t: t, lines: lines);
      renderer.paint(canvas, size, scene, cam, GraphicsSafety.stage(look));
      renderer.clearCache();
      final pic = rec.endRecording();
      final img = await pic.toImage(_w, _h);
      pic.dispose();
      await _save(img, b.name);
      shots.add(img);
    }
    final cols = which.length < _cols ? which.length : _cols;
    final rows = (which.length / cols).ceil();
    final sw = cols * _cellW + (cols + 1) * _gap;
    final sh = rows * (_cellH + _label) + (rows + 1) * _gap;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, sw + 0.0, sh + 0.0),
        ui.Paint()..color = const ui.Color(0xFF15143A),
      );
    for (final (i, b) in which.indexed) {
      final x = _gap + (i % cols) * (_cellW + _gap) + 0.0;
      final y = _gap + (i ~/ cols) * (_cellH + _label + _gap) + 0.0;
      canvas.drawImageRect(
        shots[i],
        ui.Rect.fromLTWH(0, 0, _w + 0.0, _h + 0.0),
        ui.Rect.fromLTWH(x, y, _cellW + 0.0, _cellH + 0.0),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: b.label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 34,
            fontWeight: FontWeight.bold,
            color: Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, ui.Offset(x + 6, y + _cellH + 6));
    }
    final pic = rec.endRecording();
    final sheet = await pic.toImage(sw, sh);
    await _save(sheet, 'sheet');
    pic.dispose();
    sheet.dispose();
    for (final i in shots) {
      i.dispose();
    }
    juno.dispose();
    BackdropCache.instance.clear();
  });
}
