// Body slider sheet: every BodyTweaks slider (the rows) at -1, 0 and +1
// on the base characters (the columns), dressed, whole body from the
// front, in the PS1 look. The last rows put every slider at once at -1 /
// 0 / +1, standing and in the middle of the dance (a 3/4 view): the
// clothes must follow the body and the moves must still play. Drawn as
// the preview draws it on a stage 1280x960 and shown at half size.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/body_slider_sheet_test.dart --dart-define=OUT=/some/dir/sliders.png
//
// Options (all --dart-define=...):
//   OUT=path.png        where the sheet goes (default sliders.png)
//   CAST=Juno,Kei,Bo    base characters (the default)
//   LOOK=ps1            a FacetLook name
//   ONLY=hips,feet      just these sliders' rows
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/moves/moves.dart';
import 'package:character_creator/src/moves_picker.dart' show rigOf;
import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _outPath = String.fromEnvironment('OUT', defaultValue: 'sliders.png');
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei,Bo');
const _look = String.fromEnvironment('LOOK', defaultValue: 'ps1');
const _only = String.fromEnvironment('ONLY');

const _stageW = 1280, _stageH = 960;
const _cropW = 400, _cropH = 960;
const _cellW = _cropW ~/ 2, _cellH = _cropH ~/ 2;
const _gap = 4, _castGap = 12, _head = 30, _side = 150;
const _bg = 0xFF3A3F47;

/// The whole body of the untouched character [s] (so a slider's change
/// of size shows), from the front (yaw 0) or a 3/4 view.
Camera _camera(FacetSpec s, double yaw, {double fov = 26}) {
  final span = s.height * 1.22;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: -0.05, fov: fov);
  cam.position = Vector3(0, s.height * 0.52, 0) - cam.forward * dist;
  return cam;
}

BodyTweaks _all(double v) =>
    BodyTweaks.fromJson({for (final id in BodyTweaks.ids) id: v});

TextPainter _text(String s, double size, {double? maxWidth}) => TextPainter(
  text: TextSpan(
    text: s,
    style: TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      color: const Color(0xFFF2F2F4),
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout(maxWidth: maxWidth ?? double.infinity);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('body slider sheet', () async {
    final watch = Stopwatch()..start();
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    final look = FacetLook.named(_look);
    final cast = [
      for (final who in _cast.split(','))
        facetBaseDesigns.firstWhere((d) => d.name == who),
    ];
    final only = _only.isEmpty ? null : _only.split(',');
    // A row: its label, the tweaks at a step (-1, 0, 1), a move or none.
    final rows = <(String, BodyTweaks Function(double), String?)>[
      for (final id in BodyTweaks.ids)
        if (only == null || only.contains(id))
          (
            BodyTweaks.labels[id]!,
            (v) => const BodyTweaks().withValue(id, v),
            null,
          ),
      if (only == null) ...[
        ('Every slider', _all, null),
        ('Every slider,\ndance (3/4)', _all, 'dance'),
      ],
    ];
    const steps = [-1.0, 0.0, 1.0];
    final castW = steps.length * (_cellW + _gap) - _gap + _castGap;
    final width = _side + cast.length * castW;
    final height = _head + rows.length * (_cellH + _gap);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF1C1F24),
      );
    for (final (i, d) in cast.indexed) {
      final t = _text('${d.name}  (-1 | 0 | +1)', 15);
      t.paint(
        canvas,
        ui.Offset(_side + i * castW + (castW - _castGap - t.width) / 2, 5),
      );
    }
    final r = Renderer();
    final keep = <ui.Image>[];
    final o = look.render.copyWith(fog: false);
    for (final (j, (label, tweaks, move)) in rows.indexed) {
      final y = (_head + j * (_cellH + _gap)).toDouble();
      _text(
        label,
        16,
        maxWidth: _side - 10.0,
      ).paint(canvas, ui.Offset(6, y + 8));
      for (final (i, d) in cast.indexed) {
        final cam = _camera(d.toSpec(), move == null ? 0 : 0.7);
        for (final (k, v) in steps.indexed) {
          final design = d.copyWith(tweaks: tweaks(v));
          expect(design.validate(), isEmpty);
          final model = FacetModel.build(design.toSpec(), look);
          final c = await instantiateFacet(model);
          if (move == null) {
            relaxArms(c);
          } else {
            final m = moveById(move)!;
            final clip = buildClip(m, rigOf(c));
            clip.apply(clip.duration * 0.4);
          }
          final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
            ..root.add(c.root);
          final pr = ui.PictureRecorder();
          r.paint(
            ui.Canvas(pr),
            const ui.Size(_stageW + 0.0, _stageH + 0.0),
            scene,
            cam,
            o,
          );
          final pic = pr.endRecording();
          final img = await pic.toImage(_stageW, _stageH);
          pic.dispose();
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
              _side + i * castW + k * (_cellW + _gap) + 0.0,
              y,
              _cellW + 0.0,
              _cellH + 0.0,
            ),
            ui.Paint()..filterQuality = ui.FilterQuality.none,
          );
          r.clearCache();
          c.dispose();
        }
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
      '${rows.length} rows x ${cast.length} characters -> ${out.path} '
      '(${watch.elapsed.inSeconds} s)',
    );
  }, timeout: const Timeout(Duration(minutes: 15)));
}
