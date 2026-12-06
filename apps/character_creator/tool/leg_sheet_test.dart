// Leg sheet: bare legs below shorts, hips to feet, for every skin tone
// (the columns, each a front view and a 3/4 view), with rows for a few
// shorts styles on a few base characters, in the PS1 look and a sharper
// one. Each picture is drawn as the preview draws it (the app's light) on
// a stage 1280x960 device pixels (a 1080p TV); the band round the legs is
// cut out and shown at half size (the PS1 look's 240 lines stay 2 px a
// line).
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/leg_sheet_test.dart --dart-define=OUT=/some/dir/legs.png
//
// Options (all --dart-define=...):
//   OUT=path.png              where the sheet goes (default legs.png)
//   SKINS=fair,deep           skin tone ids; 'all' adds the non-human ones
//                             (default: every human tone)
//   STYLES=shortsAndSlouchSocks,longShorts,shorts_skater_baggy
//                             bottom part ids (the default: the base set's
//                             two shorts, painted by paint.dart's _legSkin,
//                             and a wardrobe pair, through paintLegSkin)
//   CAST=Juno,Kei,Bo          base characters (the default)
// A row is a character in a style that fits its body: the base set's
// shorts fit one body each (shortsAndSlouchSocks: Juno's 'slim',
// longShorts: Bo's 'kid'), so Kei shows the wardrobe shorts only.
//   LOOKS=ps1,clean           FacetLook names (the default)
//   VIEWS=front,34            front and/or 3/4 (the default: both)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _outPath = String.fromEnvironment('OUT', defaultValue: 'legs.png');
const _skins = String.fromEnvironment('SKINS');
const _styles = String.fromEnvironment(
  'STYLES',
  defaultValue: 'shortsAndSlouchSocks,longShorts,shorts_skater_baggy',
);
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei,Bo');
const _looks = String.fromEnvironment('LOOKS', defaultValue: 'ps1,clean');
const _views = String.fromEnvironment('VIEWS', defaultValue: 'front,34');

// The stage the picture is drawn on, and the leg band cut from it.
const _stageW = 1280, _stageH = 960;
const _cropW = 440, _cropH = 960;
const _cellW = _cropW ~/ 2, _cellH = _cropH ~/ 2;
const _gap = 4, _toneGap = 10, _head = 30, _side = 170;
const _bg = 0xFF3A3F47;

CharacterDesign _design(String who, String style, SkinTone tone) {
  final d = facetBaseDesigns.firstWhere((d) => d.name == who);
  return d.copyWith(
    bottom: style,
    colors: {...d.colors, ColorChannel.skin: tone.color}
      ..remove(ColorChannel.skinShade),
  );
}

String _body(String who) =>
    facetBaseDesigns.firstWhere((d) => d.name == who).body;

/// Hips to feet, from the front (yaw 0) or a 3/4 view.
Camera _legCamera(FacetSpec s, double yaw, {double fov = 26}) {
  final top = math.max(s.hipsY, s.legTopY) * 1.12;
  final y = top / 2 - 0.03;
  final span = (top + 0.06) * 1.04;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: -0.05, fov: fov);
  cam.position = Vector3(0, y, 0) - cam.forward * dist;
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

  test('leg sheet', () async {
    final watch = Stopwatch()..start();
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    final tones = [
      if (_skins.isEmpty)
        ...skinTones.where((t) => t.human)
      else if (_skins == 'all')
        ...skinTones
      else
        for (final id in _skins.split(','))
          skinTones.firstWhere((t) => t.id == id),
    ];
    final views = [
      for (final v in _views.split(','))
        v == 'front' ? ('front', 0.0) : ('3/4', 0.7),
    ];
    final rows = [
      for (final who in _cast.split(','))
        for (final style in _styles.split(','))
          if (FacetParts.bottom(style)!.fitsBody(_body(who)))
            for (final look in _looks.split(','))
              (who, style, FacetLook.named(look)),
    ];
    final toneW = views.length * (_cellW + _gap) - _gap + _toneGap;
    final width = _side + tones.length * toneW;
    final height = _head + rows.length * (_cellH + _gap);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF1C1F24),
      );
    for (final (i, tone) in tones.indexed) {
      final views0 = views.map((v) => v.$1).join(' | ');
      final t = _text('${tone.label}  ($views0)', 15);
      t.paint(
        canvas,
        ui.Offset(_side + i * toneW + (toneW - _toneGap - t.width) / 2, 5),
      );
    }
    final r = Renderer();
    final keep = <ui.Image>[];
    for (final (j, (who, style, look)) in rows.indexed) {
      final y = (_head + j * (_cellH + _gap)).toDouble();
      final o = look.render.copyWith(fog: false);
      _text(
        '$who\n$style\n${look.label}',
        16,
        maxWidth: _side - 10.0,
      ).paint(canvas, ui.Offset(6, y + 8));
      for (final (i, tone) in tones.indexed) {
        final model = FacetModel.build(
          _design(who, style, tone).toSpec(),
          look,
        );
        final c = await instantiateFacet(model);
        relaxArms(c);
        final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        for (final (k, (_, yaw)) in views.indexed) {
          final pr = ui.PictureRecorder();
          r.paint(
            ui.Canvas(pr),
            const ui.Size(_stageW + 0.0, _stageH + 0.0),
            scene,
            _legCamera(model.spec, yaw),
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
              _side + i * toneW + k * (_cellW + _gap) + 0.0,
              y,
              _cellW + 0.0,
              _cellH + 0.0,
            ),
            ui.Paint()..filterQuality = ui.FilterQuality.none,
          );
        }
        r.clearCache();
        c.dispose();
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
      '${rows.length} rows x ${tones.length} skin tones x ${views.length} '
      'views -> ${out.path} (${watch.elapsed.inSeconds} s)',
    );
  }, timeout: const Timeout(Duration(minutes: 15)));
}
