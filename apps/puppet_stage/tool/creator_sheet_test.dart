// The character creator's plumbing at work (package:character_kit/
// facet.dart: CharacterDesign, FacetParts): the base set built from its
// designs after a trip through JSON, the proportion sliders on one of
// them, and random characters put together from the registered parts.
//
//   flutter test tool/creator_sheet_test.dart --dart-define=OUT=/some/dir
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' hide Channel;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cellW = 300.0, cellH = 420.0, headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 12,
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
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 290));
  c.drawParagraph(p, ui.Offset(x, y));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  test('creator sheet', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    // Row 1: the base set, saved and read back. Row 2: sliders on Juno.
    // Rows 3-4: random characters.
    final cells = <(String, CharacterDesign)>[
      for (final d in facetBaseDesigns)
        (
          '${d.name} (from JSON)',
          CharacterDesign.fromJson(jsonDecode(jsonEncode(d.toJson()))),
        ),
      (
        'Kei, hair: bob',
        keiDesign.copyWith(
          hair: 'bob',
          face: FaceDesign.fromJson({
            ...keiDesign.face.toJson(),
            'ears': false,
          }),
        ),
      ),
      (
        'Bo, eyes: tall',
        boDesign.copyWith(
          face: FaceDesign.fromJson({
            ...boDesign.face.toJson(),
            'eyes': 'tall',
          }),
        ),
      ),
      for (final (name, p) in const [
        ('legs 1.12', Proportions(legs: 1.12)),
        ('legs 0.88', Proportions(legs: 0.88)),
        ('head 1.12', Proportions(head: 1.12)),
        ('build 1.14', Proportions(build: 1.14)),
        (
          'shoulders 1.12, height 0.9',
          Proportions(shoulders: 1.12, height: 0.9),
        ),
      ])
        ('Juno, $name', junoDesign.copyWith(proportions: p)),
      for (var seed = 1; seed <= 10; seed++) ('', CharacterDesign.random(seed)),
    ];
    const cols = 5;
    final rows = (cells.length / cols).ceil();
    const w = cellW * cols;
    final h = headerH + cellH * rows;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    final r = Renderer();
    final o = FacetLook.clean.render.copyWith(fog: false);
    for (final (i, (label, d)) in cells.indexed) {
      expect(d.validate(), isEmpty, reason: label);
      final spec = d.toSpec();
      final c = await buildFacet(spec, look: FacetLook.clean);
      c.joints['upperArmL']!.rotation = Quaternion.axisAngle(
        Vector3(0, 0, 1),
        24 * math.pi / 180,
      );
      c.joints['upperArmR']!.rotation = Quaternion.axisAngle(
        Vector3(0, 0, 1),
        -24 * math.pi / 180,
      );
      c.root.rotation = Quaternion.axisAngle(
        Vector3(0, 1, 0),
        22 * math.pi / 180,
      );
      final scene = Scene(
        sky: grey,
        ambient: 0xFFB4B4B8,
        sunDirection: Vector3(0.45, -0.6, -0.66),
        sunColor: 0xFF5C5A54,
        fogNear: 50,
        fogFar: 90,
      )..root.add(c.root);
      final x = (i % cols) * cellW, y = headerH + (i ~/ cols) * cellH;
      canvas.save();
      canvas.translate(x, y);
      canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH - 62));
      // (Everyone at one scale, so the body types and sliders compare.)
      const dist = 4.3;
      r.paint(
        canvas,
        const ui.Size(cellW, cellH - 62),
        scene,
        Camera(
          position: Vector3(0, 1.0, dist),
          pitch: -math.atan2(0.15, dist),
          fov: 26,
        ),
        o,
      );
      canvas.restore();
      r.clearCache();
      _text(
        canvas,
        '${label.isEmpty ? d.name : label} · '
        '${c.model.triangleCount} triangles',
        x + 8,
        y + cellH - 60,
        bold: true,
      );
      _text(
        canvas,
        'body ${d.body} · eyes ${d.face.eyes} · hair ${d.hair}\n'
        '${d.top} · ${d.bottom} · ${d.shoes}',
        x + 8,
        y + cellH - 44,
        size: 11,
      );
      c.dispose();
    }
    _text(
      canvas,
      'Character creator: designs, sliders, random',
      12,
      10,
      size: 20,
      bold: true,
    );
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/creator.png').writeAsBytesSync(png!.buffer.asUint8List());
    // A design as it is saved.
    File('$out/juno.character.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(junoDesign.toJson()),
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
