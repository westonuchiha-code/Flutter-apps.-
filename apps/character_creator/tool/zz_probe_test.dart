import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> shot(CharacterDesign d, Framing f, int s) async {
  final m = FacetModel.build(d.toSpec(), FacetLook.ps1);
  final c = await instantiateFacet(m);
  relaxArms(c);
  final scene = Scene(sky: 0xFF3A3F47, fogNear: 50, fogFar: 90)
    ..root.add(c.root);
  final rec = ui.PictureRecorder();
  Renderer().paint(
    ui.Canvas(rec),
    ui.Size(s + 0.0, s + 0.0),
    scene,
    frameCamera(m.spec, f),
    FacetLook.ps1.render.copyWith(fog: false),
  );
  return rec.endRecording().toImage(s, s);
}

void main() {
  testWidgets('probe', (tester) async {
    await tester.runAsync(() async {
      final env = Platform.environment;
      final a = CharacterDesign.fromJson(
        jsonDecode(env['A']!) as Map<String, Object?>,
      );
      final b = CharacterDesign.fromJson(
        jsonDecode(env['B']!) as Map<String, Object?>,
      );
      final f = Framing.values.byName(env['F'] ?? 'full');
      final rec = ui.PictureRecorder();
      final cv = ui.Canvas(rec);
      cv.drawImage(await shot(a, f, 300), ui.Offset.zero, ui.Paint());
      cv.drawImage(await shot(b, f, 300), const ui.Offset(304, 0), ui.Paint());
      final img = await rec.endRecording().toImage(604, 300);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File(env['OUTP']!).writeAsBytesSync(bd!.buffer.asUint8List());
      print(
        'body page diff: ${_diff(FacetModel.build(a.toSpec()).bodyPage, FacetModel.build(b.toSpec()).bodyPage)}',
      );
    });
  });
}

int _diff(List<int> x, List<int> y) {
  var n = 0;
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) n++;
  }
  return n;
}
