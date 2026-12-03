// Close-up sheet of the lash styles (lashes.dart): each style (and the
// eye shape's own) on three eye shapes, through faces that move the lids:
// at rest, half shut, blink, wink, sleepy, angry, a smile with the cheeks
// up, and the happy shut arch. The eyes are cut from the face page at its
// PS1 resolution (one texel per square) and blown up.
//
//   flutter test tool/lash_sheet_test.dart --dart-define=OUT=/some/dir
//       (--dart-define=NAME=lash_sheet --dart-define=EYES=tall,narrow90s
//        --dart-define=COLOR=0xFF2A6AF0)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/face.dart' show paintFaceState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const zoom = 6, labelW = 150.0, headH = 18.0;

List<String> _env(String v) =>
    v.isEmpty ? const [] : v.split(',').where((e) => e.isNotEmpty).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'lash_sheet');
  final eyes = _env(
    const String.fromEnvironment(
      'EYES',
      defaultValue: 'tall,narrow90s,innocent',
    ),
  );
  const colour = int.fromEnvironment('COLOR');
  test('lash sheet', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    final faces = <(String, FaceState)>[
      ('rest', faceStateOf(FacetFace.neutral)),
      ('half shut', const FaceState.both(eyes: EyeState(open: 0.55))),
      ('blink', faceStateOf(FacetFace.blink)),
      ('wink', faceStateOf(FacetFace.winkLeft)),
      ('sleepy', faceStateOf(FacetFace.sleepy)),
      ('angry', faceStateOf(FacetFace.angry)),
      ('joy (cheeks)', FaceState.mood(Mood.joy)),
      ('happy arch', FaceState.mood(Mood.contentment)),
    ];
    final styles = <String?>[null, for (final s in lashStyles) s.id];
    // The eyes' band of the face page, both eyes.
    const x0 = 6, x1 = 58, y0 = 22, y1 = 48;
    const cw = (x1 - x0) * zoom + 6.0, ch = (y1 - y0) * zoom + 6.0;
    final w = labelW + faces.length * cw;
    final h = eyes.length * (headH + styles.length * ch);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(0xFF16161C),
    );
    void text(String t, double x, double y, {double size = 13}) {
      final pb =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
            )
            ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
            ..addText(t);
      final p = pb.build()..layout(const ui.ParagraphConstraints(width: 400));
      canvas.drawParagraph(p, ui.Offset(x, y));
    }

    var y = 0.0;
    for (final eye in eyes) {
      text('Eye shape: $eye', 6, y + 2);
      for (final (j, (fl, _)) in faces.indexed) {
        text(fl, labelW + j * cw + 4, y + 2, size: 11);
      }
      y += headH;
      for (final st in styles) {
        text(st == null ? 'Eyes\' own' : lashStyle(st)!.label, 6, y + ch / 2);
        final d = junoDesign.copyWith(
          face: FaceDesign.fromJson({
            ...junoDesign.face.toJson(),
            'eyes': eye,
            'lashStyle': ?st,
            if (colour != 0) 'lashColor': colour,
          }),
        );
        final spec = d.toSpec();
        for (final (j, (_, look)) in faces.indexed) {
          final px = paintFaceState(spec, look, 1);
          final crop = Uint8List((x1 - x0) * (y1 - y0) * 4);
          for (var yy = y0; yy < y1; yy++) {
            for (var xx = x0; xx < x1; xx++) {
              final c = px[yy * 64 + xx];
              final o = ((yy - y0) * (x1 - x0) + xx - x0) * 4;
              crop[o] = (c >> 16) & 255;
              crop[o + 1] = (c >> 8) & 255;
              crop[o + 2] = c & 255;
              crop[o + 3] = 255;
            }
          }
          final buf = await ui.ImmutableBuffer.fromUint8List(crop);
          final desc = ui.ImageDescriptor.raw(
            buf,
            width: x1 - x0,
            height: y1 - y0,
            pixelFormat: ui.PixelFormat.rgba8888,
          );
          final codec = await desc.instantiateCodec();
          final img = (await codec.getNextFrame()).image;
          canvas.drawImageRect(
            img,
            ui.Rect.fromLTWH(0, 0, (x1 - x0).toDouble(), (y1 - y0).toDouble()),
            ui.Rect.fromLTWH(
              labelW + j * cw,
              y,
              (x1 - x0) * zoom.toDouble(),
              (y1 - y0) * zoom.toDouble(),
            ),
            ui.Paint()..filterQuality = ui.FilterQuality.none,
          );
        }
        y += ch;
      }
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('-> $out/$name.png');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
