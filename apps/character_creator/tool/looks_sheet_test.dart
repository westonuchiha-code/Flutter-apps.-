// Juno and a skateboard in every look (PS1, 360, 480, 720, 1080, Clean),
// side by side at the same size: each picture is drawn as the preview
// would draw it on a stage 960 device pixels tall (a 1080p screen), so
// the low resolutions are what the owner would see there.
//
//   flutter test tool/looks_sheet_test.dart --dart-define=OUT=/some/dir
//
// (A still: the wobble shows as bent edges, not as motion.)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_creator/src/graphics_safety.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart';

const _out = String.fromEnvironment('OUT', defaultValue: '.');

const _w = 540, _h = 960, _gap = 12, _top = 64;
const _bg = 0xFF3A3F47;

Future<ui.Image> _draw(Node root, Camera cam, RenderOptions o) async {
  final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)..root.add(root);
  final rec = ui.PictureRecorder();
  final r = Renderer();
  r.paint(ui.Canvas(rec), ui.Size(_w.toDouble(), _h.toDouble()), scene, cam, o);
  scene.root.children.remove(root);
  final pic = rec.endRecording();
  final img = await pic.toImage(_w, _h);
  pic.dispose();
  r.clearCache();
  return img;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every look side by side', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Bold.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    const looks = FacetLook.values;
    // Rows: whole body, head (the middle square of a head shot), board.
    const rows = [_h, _w, _w];
    final width = looks.length * _w + (looks.length + 1) * _gap;
    final height =
        _top + rows.fold<int>(0, (a, b) => a + b) + (rows.length + 1) * _gap;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF1C1F24),
      );
    final keep = <ui.Image>[];
    final board = skateboardPresets.first;
    for (final (col, look) in looks.indexed) {
      final x = (_gap + col * (_w + _gap)).toDouble();
      final tp = TextPainter(
        text: TextSpan(
          text: look.label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 40,
            fontWeight: FontWeight.bold,
            color: Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, ui.Offset(x + (_w - tp.width) / 2, 10));
      final o = GraphicsSafety.stage(look);
      final model = FacetModel.build(junoDesign.toSpec(), look);
      final c = await instantiateFacet(model);
      relaxArms(c);
      final body = await _draw(
        c.root,
        frameCamera(model.spec, Framing.full),
        o,
      );
      final face = await _draw(
        c.root,
        frameCamera(model.spec, Framing.head),
        o,
      );
      c.dispose();
      final ride = await buildRide(board, look: look);
      final deck = await _draw(ride.root, ride.shot('full').camera(), o);
      ride.dispose();
      var y = (_top + _gap).toDouble();
      canvas.drawImage(body, ui.Offset(x, y), ui.Paint());
      y += _h + _gap;
      for (final img in [face, deck]) {
        canvas.drawImageRect(
          img,
          ui.Rect.fromLTWH(0, (_h - _w) / 2, _w.toDouble(), _w.toDouble()),
          ui.Rect.fromLTWH(x, y, _w.toDouble(), _w.toDouble()),
          ui.Paint(),
        );
        y += _w + _gap;
      }
      keep.addAll([body, face, deck]);
    }
    final pic = rec.endRecording();
    final sheet = await pic.toImage(width, height);
    final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
    Directory(_out).createSync(recursive: true);
    File('$_out/looks_sheet.png').writeAsBytesSync(png!.buffer.asUint8List());
    for (final i in keep) {
      i.dispose();
    }
    sheet.dispose();
    pic.dispose();
  });
}
