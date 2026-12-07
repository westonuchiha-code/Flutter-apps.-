// Waist sheet: crop tops with nothing over them and under open jackets,
// side by side, the torso from the chin to the hips, in the character's
// own colours: whatever stands between the top's hem and the waistband
// that is not the body's own waist (a lump, a step, skin of another
// colour) shows against the first column.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/waist_sheet_test.dart --dart-define=OUT=/some/dir
//
// Writes one sheet per character and view into OUT (waist_Juno_front.png
// ...): a row is a top, a column a jacket (the first: none).
//
// Options (all --dart-define=...):
//   OUT=dir            where the sheets go (default waist_sheet)
//   TOPS=id,id         top part ids (default: the cropped jackets worn as
//                      the top)
//   JACKETS=id,id      jacket part ids (default: bolero, cropped moto,
//                      stripe track jacket)
//   CAST=Juno,Kei      base characters (the default)
//   LOOK=ps1           FacetLook name (the default)
//   VIEWS=front,3/4    views (front, 3/4, side, back; default front,3/4,side)
//   CELL=300           a picture's size on the sheet (drawn at twice it)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _outDir = String.fromEnvironment('OUT', defaultValue: 'waist_sheet');
const _tops = String.fromEnvironment(
  'TOPS',
  defaultValue:
      'jacket_crop_puffer,jacket_crop_track,jacket_crop_denim,'
      'jacket_crop_bomber',
);
const _jackets = String.fromEnvironment(
  'JACKETS',
  defaultValue: 'jacket_bolero,jacket_crop_moto,jacket_track_stripe',
);
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei');
const _look = String.fromEnvironment('LOOK', defaultValue: 'ps1');
const _viewNames = String.fromEnvironment(
  'VIEWS',
  defaultValue: 'front,3/4,side',
);
const _cell = int.fromEnvironment('CELL', defaultValue: 300);

const _gap = 2, _head = 24, _side = 150;
const _bg = 0xFF3A3F47;

const _allViews = {
  'front': 0.0,
  '3/4': 0.75,
  'side': math.pi / 2,
  'back': math.pi,
};

Camera _camera(FacetSpec s, double yaw, {double fov = 26}) {
  final target = Vector3(0, (s.neckY + s.hipsY) / 2, 0);
  final span = (s.neckY - s.hipsY) * 1.35;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: -0.12, fov: fov);
  cam.position = target - cam.forward * dist;
  return cam;
}

TextPainter _text(String s, {double? maxWidth}) => TextPainter(
  text: TextSpan(
    text: s,
    style: const TextStyle(
      fontFamily: 'Inter',
      fontSize: 13,
      color: Color(0xFFF2F2F4),
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout(maxWidth: maxWidth ?? double.infinity);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('waist sheet', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    final tops = _tops.split(',');
    final jackets = <String?>[null, ..._jackets.split(',')];
    final look = FacetLook.named(_look);
    final stage = _cell * 2;
    final r = Renderer();
    final dir = Directory(_outDir)..createSync(recursive: true);
    String label(String? id) =>
        id == null ? 'no jacket' : (FacetParts.top(id)?.label ?? id);

    for (final who in _cast.split(',')) {
      final base = facetBaseDesigns.firstWhere((d) => d.name == who);
      for (final view in _viewNames.split(',')) {
        final width = _side + jackets.length * (_cell + _gap);
        final height = _head + tops.length * (_cell + _gap);
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec)
          ..drawRect(
            ui.Rect.fromLTWH(0, 0, width + 0.0, height + 0.0),
            ui.Paint()..color = const ui.Color(0xFF1C1F24),
          );
        for (final (c, j) in jackets.indexed) {
          _text(
            c == 0 ? '$who, $view: ${label(j)}' : label(j),
            maxWidth: _cell - 4.0,
          ).paint(canvas, ui.Offset(_side + c * (_cell + _gap) + 2.0, 4));
        }
        final keep = <ui.Image>[];
        for (final (row, t) in tops.indexed) {
          final y = _head + row * (_cell + _gap) + 0.0;
          _text(
            '${label(t)}\n$t',
            maxWidth: _side - 8.0,
          ).paint(canvas, ui.Offset(4, y + 6));
          for (final (c, j) in jackets.indexed) {
            if (j == t) continue;
            final d = base.copyWith(top: t, outer: j, outerOpen: j != null);
            final x = _side + c * (_cell + _gap) + 0.0;
            if (d.validate().isNotEmpty) {
              _text(
                'does not fit',
                maxWidth: _cell - 8.0,
              ).paint(canvas, ui.Offset(x + 4, y + 6));
              continue;
            }
            final model = FacetModel.build(d.toSpec(), look);
            final ch = await instantiateFacet(model);
            relaxArms(ch);
            final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
              ..root.add(ch.root);
            final pr = ui.PictureRecorder();
            r.paint(
              ui.Canvas(pr),
              ui.Size(stage + 0.0, stage + 0.0),
              scene,
              _camera(model.spec, _allViews[view]!),
              look.render.copyWith(fog: false),
            );
            final pic = pr.endRecording();
            final img = await pic.toImage(stage, stage);
            pic.dispose();
            keep.add(img);
            canvas.drawImageRect(
              img,
              ui.Rect.fromLTWH(0, 0, stage + 0.0, stage + 0.0),
              ui.Rect.fromLTWH(x, y, _cell + 0.0, _cell + 0.0),
              ui.Paint()..filterQuality = ui.FilterQuality.medium,
            );
            r.clearCache();
            ch.dispose();
          }
        }
        final pic = rec.endRecording();
        final sheet = await pic.toImage(width, height);
        final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/waist_${who}_${view.replaceAll('/', '')}.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
        for (final i in keep) {
          i.dispose();
        }
        sheet.dispose();
        pic.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
