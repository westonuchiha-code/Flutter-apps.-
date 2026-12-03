// Approval sheet of the cropped jackets and crop tops (crop_jackets.dart,
// crop_tops.dart): each piece on each body type, front and 3/4 (side
// and back too with ROUND=true), the whole figure, in its colourways. Crop tops are worn with
// jeans; jackets open over a crop tank, and zipped.
//
//   flutter test tool/crop_sheet_test.dart --dart-define=OUT=/some/dir
//       (--dart-define=NAME=crop_sheet --dart-define=BODIES=Juno,Kei
//        --dart-define=ONLY=top_tube,jacket_bolero)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cellW = 150.0, cellH = 230.0, labelH = 16.0;
const sky = 0xFF8C8C96;

/// Degrees round (0: the front): front and 3/4, or all round with
/// --dart-define=ROUND=true (side and back too).
const views = bool.fromEnvironment('ROUND')
    ? [0.0, 35.0, 90.0, 180.0]
    : [0.0, 35.0];

Camera _orbit(Vector3 t, double deg, double dist, double lift) {
  final a = deg * math.pi / 180;
  return Camera(
    position: t + Vector3(math.sin(a) * dist, lift, math.cos(a) * dist),
    yaw: a,
    pitch: -math.atan2(lift, dist),
    fov: 30,
  );
}

/// [d] in [c]: its colours, the shades of them worked out again (as the
/// creator does).
CharacterDesign _in(CharacterDesign d, Colorway c) => d.copyWith(
  colors: {
    for (final e in d.colors.entries)
      if (!c.colors.keys.any((k) => e.key == '${k}Shade')) e.key: e.value,
    ...c.colors,
  },
);

List<String> _env(String v) =>
    v.isEmpty ? const [] : v.split(',').where((e) => e.isNotEmpty).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'crop_sheet');
  final bodies = _env(
    const String.fromEnvironment('BODIES', defaultValue: 'Juno,Kei'),
  );
  final only = _env(const String.fromEnvironment('ONLY'));
  test('crop sheet', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    final pieces = [
      for (final p in FacetParts.inSlot(PartSlot.top))
        if (p.id.startsWith('top_crop') ||
            p.id.startsWith('top_tube') ||
            p.id.startsWith('top_tied') ||
            p.id.startsWith('jacket_crop') ||
            p.id == 'jacket_bolero')
          if (only.isEmpty || only.contains(p.id)) p as TopPart,
    ];
    // Rows: a piece on a body, its looks across (each colourway; jackets
    // also zipped).
    final rows = <List<(String, CharacterDesign)>>[];
    for (final p in pieces) {
      for (final base in facetBaseDesigns) {
        if (!bodies.contains(base.name)) continue;
        final looks = <(String, CharacterDesign)>[];
        for (final (i, cw) in p.colorways.indexed) {
          var d = base.copyWith(bottom: 'jeans_baggy_wide');
          if (p.isOuter) {
            d = _in(
              d.copyWith(top: 'top_crop_tank', outer: p.id, outerOpen: i != 3),
              const Colorway('', {
                ColorChannel.top: 0xFFF2F0EA,
                ColorChannel.accent: 0xFFD8D4CA,
              }),
            );
          } else {
            d = d.copyWith(top: p.id);
          }
          d = _in(d, cw);
          looks.add((
            '${base.name} · ${p.label} · ${cw.name}'
                '${p.isOuter ? (i == 3 ? ' · zipped' : ' · open') : ''}',
            d,
          ));
        }
        rows.add(looks);
      }
    }
    final perRow = 8 ~/ views.length;
    final cols = perRow * views.length;
    final w = cellW * cols;
    final lines = [
      for (final r in rows)
        for (var i = 0; i < r.length; i += perRow)
          r.sublist(i, math.min(r.length, i + perRow)),
    ];
    final h = lines.length * (cellH + labelH);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(0xFF16161C),
    );
    final r = Renderer();
    final o = FacetLook.clean.render.copyWith(fog: false);
    for (final (li, line) in lines.indexed) {
      for (final (k, (label, d)) in line.indexed) {
        final spec = d.toSpec();
        final c = await buildFacet(spec, look: FacetLook.clean);
        c.restPose();
        c.joints['upperArmL']!.rotation = Quaternion.axisAngle(
          Vector3(0, 0, 1),
          14 * math.pi / 180,
        );
        c.joints['upperArmR']!.rotation = Quaternion.axisAngle(
          Vector3(0, 0, 1),
          -14 * math.pi / 180,
        );
        updateSkins(c.root);
        final scene = Scene(
          sky: sky,
          ambient: 0xFFB4B4B8,
          sunDirection: Vector3(0.45, -0.6, -0.66),
          sunColor: 0xFF5C5A54,
          fogNear: 50,
          fogFar: 90,
        )..root.add(c.root);
        final target = Vector3(0, spec.height * 0.6, 0);
        for (final (j, deg) in views.indexed) {
          final x = (k * views.length + j) * cellW;
          final y = li * (cellH + labelH) + labelH;
          canvas.save();
          canvas.translate(x, y);
          canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW - 2, cellH - 2));
          r.paint(
            canvas,
            const ui.Size(cellW - 2, cellH - 2),
            scene,
            _orbit(target, deg, spec.height * 1.6 + 0.4, 0.05),
            o,
          );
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
        canvas.drawParagraph(
          p,
          ui.Offset(k * views.length * cellW + 4, li * (cellH + labelH) + 1),
        );
        r.clearCache();
        c.dispose();
      }
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('${lines.length} rows -> $out/$name.png');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
