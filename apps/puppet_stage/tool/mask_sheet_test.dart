// Approval sheet for face masks (character_kit's faceMaskParts): the head
// close up from the front, 3/4 and the side, clean and PS1, with moods on
// (the mask must stand clear of every face).
//
//   flutter test tool/mask_sheet_test.dart --dart-define=OUT=/some/dir
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cellW = 300.0, cellH = 300.0, headerH = 44.0;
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

void main() {
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'masks');
  test('mask sheet', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    final people = [
      junoDesign,
      keiDesign,
      boDesign,
      CharacterDesign.random(3),
      CharacterDesign.random(11),
      CharacterDesign.random(29),
    ];
    const views = [
      (0.0, null, 'front'),
      (35.0, Mood.joy, '3/4, joy'),
      (90.0, Mood.laughter, 'side, laughter'),
      (-60.0, Mood.shock, 'other 3/4, shock'),
    ];
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final w = cellW * views.length * 2, h = headerH + cellH * people.length;
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(canvas, 'Pleated face mask: clean, then PS1', 12, 10, size: 18);
    for (final (row, base) in people.indexed) {
      final d = base.copyWith(
        accessories: {...base.accessories, PartSlot.face: 'mask_face_pleated'},
      );
      expect(d.validate(), isEmpty, reason: d.name);
      final spec = d.toSpec();
      final clean = await buildFacet(spec, look: FacetLook.clean);
      final ps1 = await buildFacet(spec);
      final head = Vector3(0, spec.chinY + spec.head.height * 0.42, 0);
      for (final (half, c, o) in [(0, clean, cleanO), (1, ps1, ps1O)]) {
        await c.prepareMoods(moods: [Mood.joy, Mood.laughter, Mood.shock]);
        for (final (col, (turn, mood, tag)) in views.indexed) {
          c.restPose();
          if (mood == null) {
            c.showFace(const FaceState());
          } else {
            c.setMood(mood);
          }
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
          final x = (half * views.length + col) * cellW;
          canvas.save();
          canvas.translate(x, headerH + row * cellH);
          canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
          r.paint(
            canvas,
            const ui.Size(cellW, cellH),
            scene,
            Camera(position: head + Vector3(0, 0.02, 1.0), fov: 30),
            o,
          );
          canvas.restore();
          r.clearCache();
          _text(
            canvas,
            col == 0 ? '${spec.name}: $tag' : tag,
            x + 8,
            headerH + row * cellH + cellH - 22,
          );
        }
      }
      clean.dispose();
      ps1.dispose();
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  }, timeout: const Timeout(Duration(minutes: 10)));
}
