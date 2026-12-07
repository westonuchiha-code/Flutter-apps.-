// Hair gap sheet: every hair style on a few base characters, the head seen
// from the front, a 3/4 view, the side, the back, a little below and a
// little above, in the PS1 look and the clean one: where a style's edge
// stands off the head (background or the inside of the hair showing
// between them) it shows here. A row is a style; its columns are each
// character's six views, first in one look, then the other.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/hair_gap_sheet_test.dart --dart-define=OUT=/some/dir/hair.png
//
// Options (all --dart-define=...):
//   OUT=path.png          where the sheet goes (default hair_gaps.png)
//   HAIRS=locsLong,bob    hair part ids (default: every registered style)
//   CAST=Juno,Kei,Bo      base characters (the default)
//   LOOKS=ps1,clean       FacetLook names (the default)
//   CELL=128              a picture's size on the sheet (drawn at twice it)
//   VIEWS=front,side,back views to draw (default: all six)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _outPath = String.fromEnvironment('OUT', defaultValue: 'hair_gaps.png');
const _hairs = String.fromEnvironment('HAIRS');
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei,Bo');
const _looks = String.fromEnvironment('LOOKS', defaultValue: 'ps1,clean');
const _cell = int.fromEnvironment('CELL', defaultValue: 128);
const _viewNames = String.fromEnvironment('VIEWS');

const _gap = 2, _groupGap = 8, _head = 34, _side = 130;
const _bg = 0xFF3A3F47;

// (Name, turn round the character, pitch: below looks up, above down.)
const _allViews = [
  ('front', 0.0, -0.03),
  ('3/4', 0.75, -0.03),
  ('side', math.pi / 2, -0.03),
  ('back', math.pi, -0.03),
  ('3/4 back', 2.4, -0.03),
  ('below', 0.5, 0.42),
  ('above', 0.5, -0.5),
];

final _views = _viewNames.isEmpty
    ? _allViews
    : [
        for (final n in _viewNames.split(','))
          _allViews.firstWhere((v) => v.$1 == n),
      ];

/// The head and what hangs from it to the shoulders, from [yaw]/[pitch].
Camera _headCamera(FacetSpec s, double yaw, double pitch, {double fov = 26}) {
  final hh = s.head.height;
  final target = Vector3(0, s.height - hh * 0.5, 0);
  final span = hh * 2.0;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: pitch, fov: fov);
  cam.position = target - cam.forward * dist;
  return cam;
}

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

  test('hair gap sheet', () async {
    final watch = Stopwatch()..start();
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    final hairs = _hairs.isEmpty
        ? [for (final p in FacetParts.inSlot(PartSlot.hair)) p.id]
        : _hairs.split(',');
    final cast = _cast.split(',');
    final looks = [for (final n in _looks.split(',')) FacetLook.named(n)];
    final stage = _cell * 2;
    final groupW = _views.length * (_cell + _gap) - _gap + _groupGap;
    final width = _side + looks.length * cast.length * groupW;
    final height = _head + hairs.length * (_cell + _gap);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF1C1F24),
      );
    for (final (li, look) in looks.indexed) {
      for (final (ci, who) in cast.indexed) {
        final x = _side + (li * cast.length + ci) * groupW;
        _text(
          '$who, ${look.label}: ${_views.map((v) => v.$1).join(' | ')}',
          13,
          maxWidth: groupW - 4.0,
        ).paint(canvas, ui.Offset(x.toDouble(), 4));
      }
    }
    final r = Renderer();
    final keep = <ui.Image>[];
    for (final (j, hair) in hairs.indexed) {
      final y = (_head + j * (_cell + _gap)).toDouble();
      _text(
        '${FacetParts.hair(hair)?.label ?? hair}\n$hair',
        13,
        maxWidth: _side - 8.0,
      ).paint(canvas, ui.Offset(4, y + 6));
      for (final (ci, who) in cast.indexed) {
        final d = facetBaseDesigns
            .firstWhere((d) => d.name == who)
            .copyWith(hair: hair);
        for (final (li, look) in looks.indexed) {
          final model = FacetModel.build(d.toSpec(), look);
          final c = await instantiateFacet(model);
          relaxArms(c);
          final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
            ..root.add(c.root);
          final o = look.render.copyWith(fog: false);
          for (final (k, (_, yaw, pitch)) in _views.indexed) {
            final pr = ui.PictureRecorder();
            r.paint(
              ui.Canvas(pr),
              ui.Size(stage + 0.0, stage + 0.0),
              scene,
              _headCamera(model.spec, yaw, pitch),
              o,
            );
            final pic = pr.endRecording();
            final img = await pic.toImage(stage, stage);
            pic.dispose();
            keep.add(img);
            final x = _side + (li * cast.length + ci) * groupW;
            canvas.drawImageRect(
              img,
              ui.Rect.fromLTWH(0, 0, stage + 0.0, stage + 0.0),
              ui.Rect.fromLTWH(
                x + k * (_cell + _gap) + 0.0,
                y,
                _cell + 0.0,
                _cell + 0.0,
              ),
              ui.Paint()..filterQuality = ui.FilterQuality.medium,
            );
          }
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
      '${hairs.length} styles x ${cast.length} characters x '
      '${looks.length} looks x ${_views.length} views -> ${out.path} '
      '(${watch.elapsed.inSeconds} s)',
    );
  }, timeout: const Timeout(Duration(minutes: 60)));
}
