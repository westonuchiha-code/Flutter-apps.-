// Close-up sheet of the earrings (wardrobe/earrings.dart) on each body,
// head shape and a few hairstyles: front, 3/4, side and from slightly
// below. With --dart-define=TURN=true each look is also shown with the
// head turned (yaw 30 degrees left and right) after the springs settle.
//
//   flutter test tool/ear_sheet_test.dart --dart-define=OUT=/some/dir
//       (--dart-define=NAME=ear_sheet --dart-define=ONLY=ear_big_hoop)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cellW = 210.0, cellH = 210.0, labelH = 16.0;
const turn = bool.fromEnvironment('TURN');

/// (degrees round from the front, camera lift in head heights).
const views = [(0.0, 0.0), (35.0, 0.0), (90.0, 0.0), (25.0, -0.9)];

List<String> _env(String v) =>
    v.isEmpty ? const [] : v.split(',').where((e) => e.isNotEmpty).toList();

/// The looks each earring is tried on: a body, a hairstyle, a head.
List<(String, CharacterDesign)> _looks() {
  FaceDesign f(CharacterDesign d, {double w = 1, double jaw = 1}) =>
      FaceDesign.fromJson({...d.face.toJson(), 'width': w, 'jaw': jaw});
  return [
    ('Juno', junoDesign),
    (
      'Kei buzz, wide',
      keiDesign.copyWith(
        hair: 'buzzCut',
        face: f(keiDesign, w: 1.15, jaw: 1.15),
      ),
    ),
    (
      'Bo slick, narrow',
      boDesign.copyWith(
        hair: 'slickedBack',
        face: f(boDesign, w: 0.85, jaw: 0.85),
      ),
    ),
    (
      'Juno tomboy, ears',
      junoDesign.copyWith(
        hair: 'tomboyCrop',
        face: FaceDesign.fromJson({...junoDesign.face.toJson(), 'ears': true}),
      ),
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'ear_sheet');
  final only = _env(const String.fromEnvironment('ONLY'));
  test('ear sheet', () async {
    final l = FontLoader('Inter');
    final fnt = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (fnt.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(fnt.readAsBytesSync())));
    }
    await l.load();
    final ears = [
      for (final p in FacetParts.inSlot(PartSlot.ears))
        if (only.isEmpty || only.contains(p.id)) p,
    ];
    final yaws = turn ? [0.0, 30.0, -30.0] : [0.0];
    final rows = <(String, CharacterDesign, double)>[
      for (final p in ears)
        for (final (n, d) in _looks())
          for (final y in yaws)
            (
              '${p.label} · $n${y == 0 ? '' : ' · head ${y.round()}°'}',
              d.copyWith(accessories: {...d.accessories, PartSlot.ears: p.id}),
              y,
            ),
    ];
    final w = cellW * views.length * 2;
    final perLine = 2;
    final lines = (rows.length / perLine).ceil();
    final h = lines * (cellH + labelH);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(0xFF16161C),
    );
    final r = Renderer();
    final o = FacetLook.clean.render.copyWith(fog: false);
    for (final (i, (label, d, yaw)) in rows.indexed) {
      final spec = d.toSpec();
      final c = await buildFacet(spec, look: FacetLook.clean);
      c.restPose();
      if (yaw != 0) {
        // Whip the head round, then let the springs settle there.
        c.animate(0);
        for (var t = 1; t <= 90; t++) {
          c.joints['head']!.rotation = Quaternion.axisAngle(
            Vector3(0, 1, 0),
            yaw * math.pi / 180 * math.min(1, t / 10),
          );
          c.animate(t / 30);
        }
      }
      updateSkins(c.root);
      final scene = Scene(
        sky: 0xFF8C8C96,
        ambient: 0xFFB4B4B8,
        sunDirection: Vector3(0.45, -0.6, -0.66),
        sunColor: 0xFF5C5A54,
        fogNear: 50,
        fogFar: 90,
      )..root.add(c.root);
      final hh = spec.head.height;
      final target = Vector3(0, spec.chinY + 0.32 * hh, spec.headZ);
      final ox = (i % perLine) * views.length * cellW;
      final oy = (i ~/ perLine) * (cellH + labelH);
      for (final (j, (deg, lift)) in views.indexed) {
        final a = deg * math.pi / 180, dist = hh * 2.9;
        final cam = Camera(
          position:
              target +
              Vector3(math.sin(a) * dist, lift * hh, math.cos(a) * dist),
          yaw: a,
          pitch: -math.atan2(lift * hh, dist),
          fov: 30,
        );
        canvas.save();
        canvas.translate(ox + j * cellW, oy + labelH);
        canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW - 2, cellH - 2));
        r.paint(canvas, const ui.Size(cellW - 2, cellH - 2), scene, cam, o);
        canvas.restore();
      }
      final pb =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(fontFamily: 'Inter', fontSize: 10),
            )
            ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
            ..addText(label);
      final p = pb.build()
        ..layout(ui.ParagraphConstraints(width: cellW * views.length - 8));
      canvas.drawParagraph(p, ui.Offset(ox + 4, oy + 1));
      r.clearCache();
      c.dispose();
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('${rows.length} looks -> $out/$name.png');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
