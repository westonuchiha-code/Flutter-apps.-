// Lash sheet: a close-up of the eyes (the Eyes page's camera, Framing.eyes)
// for every lash style, plus "none" and the eye shape's own lashes, on a
// few base characters (one with deep brown skin), in the PS1 look and a
// sharper one. Each picture is drawn as the preview draws it on a stage
// 1280x960 device pixels (a 1080p TV); the band round both eyes is cut
// out and shown at half size (the PS1 look's 240 lines stay 2 px a line).
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/lash_sheet_test.dart --dart-define=OUT=/some/dir/lashes.png
//
// Options (all --dart-define=...):
//   OUT=path.png            where the sheet goes (default lashes.png)
//   STYLES=own,none,doll    the columns: lash style ids, 'own' for the
//                           eye shape's own lashes (default: all of them)
//   CAST=Juno,Kei:deep      the rows: a base character, ':' a skin tone id
//                           (default Juno, Kei, Kei:deep)
//   LOOKS=ps1,clean         FacetLook names (default ps1,clean)
//   EYES=glossy             an eye shape id for everyone (default: their own)
//   COLOR=FF2A6AF0          a lash colour (default: the line colour)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _outPath = String.fromEnvironment('OUT', defaultValue: 'lashes.png');
const _styles = String.fromEnvironment('STYLES');
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei,Kei:deep');
const _looks = String.fromEnvironment('LOOKS', defaultValue: 'ps1,clean');
const _eyes = String.fromEnvironment('EYES');
const _color = String.fromEnvironment('COLOR');

// The stage the picture is drawn on, and the eye band cut from it.
const _stageW = 1280, _stageH = 960;
const _cropW = 1040, _cropH = 440;
const _cellW = _cropW ~/ 2, _cellH = _cropH ~/ 2;
const _gap = 6, _head = 30, _side = 150;
const _bg = 0xFF3A3F47;

CharacterDesign _design(String entry, String? style) {
  final parts = entry.split(':');
  var d = facetBaseDesigns.firstWhere((d) => d.name == parts[0]);
  if (parts.length > 1) {
    final tone = skinTones.firstWhere((t) => t.id == parts[1]);
    d = d.copyWith(
      colors: {...d.colors, ColorChannel.skin: tone.color}
        ..remove(ColorChannel.skinShade),
    );
  }
  final face = {...d.face.toJson(), 'lashes': style != 'none'}
    ..remove('lashStyle');
  if (style != null && style != 'none') face['lashStyle'] = style;
  if (_eyes.isNotEmpty) face['eyes'] = _eyes;
  if (_color.isNotEmpty) face['lashColor'] = int.parse(_color, radix: 16);
  return d.copyWith(face: FaceDesign.fromJson(face));
}

TextPainter _text(String s, double size, {int color = 0xFFF2F2F4}) =>
    TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: size,
          color: Color(color),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: _side - 8.0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lash sheet', () async {
    final watch = Stopwatch()..start();
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    // Columns: (style id or null for the eye's own, label).
    final cols = <(String?, String)>[
      for (final id
          in _styles.isEmpty
              ? ['own', for (final s in lashStyles) s.id]
              : _styles.split(','))
        id == 'own' ? (null, 'Own (eye shape)') : (id, lashStyle(id)!.label),
    ];
    final rows = [
      for (final c in _cast.split(','))
        for (final look in _looks.split(',')) (c, FacetLook.named(look)),
    ];
    final width = _side + cols.length * (_cellW + _gap);
    final height = _head + rows.length * (_cellH + _gap);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF1C1F24),
      );
    for (final (i, (_, label)) in cols.indexed) {
      final t = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            color: Color(0xFFF2F2F4),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(
        canvas,
        ui.Offset(_side + i * (_cellW + _gap) + (_cellW - t.width) / 2, 5),
      );
    }
    final r = Renderer();
    final keep = <ui.Image>[];
    for (final (j, (who, look)) in rows.indexed) {
      final y = (_head + j * (_cellH + _gap)).toDouble();
      final o = look.render.copyWith(fog: false);
      final base = _design(who, null);
      _text(
        '$who\n${look.label}\neyes: ${base.face.eyes}',
        16,
      ).paint(canvas, ui.Offset(6, y + 8));
      for (final (i, (style, _)) in cols.indexed) {
        final d = _design(who, style);
        final model = FacetModel.build(d.toSpec(), look);
        final c = await instantiateFacet(model);
        relaxArms(c);
        final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        final pr = ui.PictureRecorder();
        r.paint(
          ui.Canvas(pr),
          const ui.Size(_stageW + 0.0, _stageH + 0.0),
          scene,
          frameCamera(model.spec, Framing.eyes),
          o,
        );
        final pic = pr.endRecording();
        final img = await pic.toImage(_stageW, _stageH);
        pic.dispose();
        r.clearCache();
        c.dispose();
        keep.add(img);
        canvas.drawImageRect(
          img,
          ui.Rect.fromLTWH(
            (_stageW - _cropW) / 2,
            (_stageH - _cropH) / 2,
            _cropW + 0.0,
            _cropH + 0.0,
          ),
          ui.Rect.fromLTWH(
            _side + i * (_cellW + _gap) + 0.0,
            y,
            _cellW + 0.0,
            _cellH + 0.0,
          ),
          ui.Paint()..filterQuality = ui.FilterQuality.none,
        );
      }
    }
    final pic = rec.endRecording();
    final sheet = await pic.toImage(width, height);
    final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
    final out = File(_outPath);
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(png!.buffer.asUint8List());
    for (final i in keep) {
      i.dispose();
    }
    sheet.dispose();
    pic.dispose();
    // ignore: avoid_print
    print(
      '${rows.length} rows x ${cols.length} styles -> ${out.path} '
      '(${watch.elapsed.inSeconds} s)',
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
