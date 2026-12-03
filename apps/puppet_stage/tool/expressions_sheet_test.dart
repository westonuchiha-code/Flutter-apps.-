// New expressions (package:character_kit/facet.dart: Mood, FaceState) on
// Juno, Kei and Bo, clean and PS1.
//
//   flutter test tool/expressions_sheet_test.dart --dart-define=OUT=/some/dir \
//     --dart-define=NAME=X1 --dart-define=MOODS=deadpan,cheer
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' hide Channel;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cell = 190.0, labelH = 34.0, headerH = 44.0, sideW = 150.0;
const grey = 0xFF8C8C90;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 12,
  bool bold = false,
  double width = 186,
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
  final p = pb.build()..layout(ui.ParagraphConstraints(width: width));
  c.drawParagraph(p, ui.Offset(x, y));
}

/// One head in a sheet: whose, how drawn, its face, its label.
typedef Cell = (CharacterDesign, FacetLook, FaceState, String);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'X1');
  const pick = String.fromEnvironment('MOODS');
  const clean = FacetLook.clean, ps1 = FacetLook.ps1;

  test('expressions sheet', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    final moods = [
      for (final n in pick.split(','))
        if (n.isNotEmpty) Mood.named(n)!,
    ];
    final rows = <(String, CharacterDesign, FacetLook)>[
      ('Juno', junoDesign, clean),
      ('Juno, PS1', junoDesign, ps1),
      ('Kei', keiDesign, clean),
      ('Kei, PS1', keiDesign, ps1),
      ('Bo', boDesign, clean),
      ('Bo, PS1', boDesign, ps1),
    ];
    final cols = moods.length;
    final w = sideW + cell * cols, h = headerH + (cell + labelH) * rows.length;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    final r = Renderer();
    for (final (j, (rowName, d, look)) in rows.indexed) {
      final y = headerH + j * (cell + labelH);
      _text(canvas, rowName, 8, y + 70, bold: true, width: sideW - 12);
      final spec = d.toSpec();
      final c = await buildFacet(spec, look: look);
      for (final (i, mood) in moods.indexed) {
        await c.setFaceState(FaceState.mood(mood));
        c.root.rotation = Quaternion.axisAngle(
          Vector3(0, 1, 0),
          10 * math.pi / 180,
        );
        final scene = Scene(
          sky: grey,
          ambient: 0xFFB4B4B8,
          sunDirection: Vector3(0.45, -0.6, -0.66),
          sunColor: 0xFF5C5A54,
          fogNear: 50,
          fogFar: 90,
        )..root.add(c.root);
        final x = sideW + i * cell;
        canvas.save();
        canvas.translate(x, y);
        canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cell, cell));
        final hy = spec.height - spec.head.height * 0.52;
        r.paint(
          canvas,
          const ui.Size(cell, cell),
          scene,
          Camera(position: Vector3(0, hy, 2.0), fov: 11.5),
          look.render.copyWith(fog: false),
        );
        canvas.restore();
        r.clearCache();
        _text(canvas, mood.name, x + 4, y + cell + 2, size: 11);
      }
      c.dispose();
    }
    _text(
      canvas,
      'Expressions $name',
      12,
      10,
      size: 20,
      bold: true,
      width: 1200,
    );
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/faces${name}_sheet.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
  }, timeout: const Timeout(Duration(minutes: 20)));
}
