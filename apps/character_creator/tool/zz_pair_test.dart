import 'dart:convert';
import 'dart:io';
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

int _diff(List<int>? x, List<int>? y) {
  if (x == null || y == null) return x == y ? 0 : -1;
  var n = 0;
  for (var i = 0; i < x.length && i < y.length; i++) {
    if (x[i] != y[i]) n++;
  }
  return n;
}

void main() {
  testWidgets('pair', (tester) async {
    await tester.runAsync(() async {
      final env = Platform.environment;
      final j = jsonDecode(File(env['PAIR']!).readAsStringSync()) as Map;
      final a = CharacterDesign.fromJson(j['before']);
      final b = CharacterDesign.fromJson(j['after']);
      final ma = FacetModel.build(a.toSpec()),
          mb = FacetModel.build(b.toSpec());
      // ignore: avoid_print
      print(
        'PAGES body ${_diff(ma.bodyPage, mb.bodyPage)} face ${_diff(ma.faces.values.first, mb.faces.values.first)} gear ${_diff(ma.gearPage, mb.gearPage)}',
      );
      final fs = (env['F'] ?? 'full')
          .split(',')
          .map(Framing.values.byName)
          .toList();
      final rec = ui.PictureRecorder();
      final cv = ui.Canvas(rec);
      for (var i = 0; i < fs.length; i++) {
        cv.drawImage(
          await shot(a, fs[i], 300),
          ui.Offset(0, i * 304.0),
          ui.Paint(),
        );
        cv.drawImage(
          await shot(b, fs[i], 300),
          ui.Offset(304, i * 304.0),
          ui.Paint(),
        );
      }
      final img = await rec.endRecording().toImage(604, fs.length * 304);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File(env['OUTP']!).writeAsBytesSync(bd!.buffer.asUint8List());
    });
  });
}
