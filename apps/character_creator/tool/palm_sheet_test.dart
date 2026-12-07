// Palm and cornrow sheets: close-ups of the hands with the arm held out
// level (seen from below: the palm; from above: the back), open and as a
// fist, on a few skin tones; and cornrows from the front, the side, the
// back and three-quarters behind, so the braids hanging at the nape can
// be checked against the rows drawn on the head.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/palm_sheet_test.dart --dart-define=OUT=/some/dir
//
// Options (all --dart-define=...):
//   OUT=dir               where hands.png and cornrows.png go (default .)
//   SKINS=fair,tan,...    skin tone ids for the hands (default four)
//   HAIRS=cornrows        hair part ids for the hair sheet
//   CAST=Juno,Kei,Bo      base characters
//   LOOK=ps1              FacetLook name
//   CELL=300              a picture's size on the sheet (drawn at twice it)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _out = String.fromEnvironment('OUT', defaultValue: '.');
const _skins = String.fromEnvironment(
  'SKINS',
  defaultValue: 'porcelain,tan,brown,deepBrown',
);
const _hairs = String.fromEnvironment('HAIRS', defaultValue: 'cornrows');
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei,Bo');
const _look = String.fromEnvironment('LOOK', defaultValue: 'ps1');
const _cell = int.fromEnvironment('CELL', defaultValue: 300);

const _gap = 4, _head = 30, _side = 120;
const _bg = 0xFF3A3F47;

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

Vector3 _jointAt(FacetCharacter c, String name) {
  final want = c.joints[name]!;
  var at = Vector3.zero();
  c.root.visit(Matrix4.identity(), (n, world) {
    if (identical(n, want)) at = world.getTranslation();
  });
  return at;
}

class _Sheet {
  _Sheet(this.columns, this.rows)
    : width = _side + columns.length * (_cell + _gap),
      height = _head + rows * (_cell + _gap) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = const ui.Color(0xFF1C1F24),
    );
    for (final (i, c) in columns.indexed) {
      _text(
        c,
        14,
      ).paint(canvas, ui.Offset(_side + i * (_cell + _gap) + 4.0, 6));
    }
  }

  final List<String> columns;
  final int rows, width, height;
  final rec = ui.PictureRecorder();
  late final canvas = ui.Canvas(rec);
  final keep = <ui.Image>[];
  final r = Renderer();

  void label(int row, String s) => _text(
    s,
    14,
    maxWidth: _side - 8.0,
  ).paint(canvas, ui.Offset(4, _head + row * (_cell + _gap) + 8.0));

  Future<void> shot(
    int row,
    int col,
    Scene scene,
    Camera cam,
    RenderOptions o,
  ) async {
    final stage = _cell * 2;
    final pr = ui.PictureRecorder();
    r.paint(ui.Canvas(pr), ui.Size(stage + 0.0, stage + 0.0), scene, cam, o);
    final pic = pr.endRecording();
    final img = await pic.toImage(stage, stage);
    pic.dispose();
    keep.add(img);
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, stage + 0.0, stage + 0.0),
      ui.Rect.fromLTWH(
        _side + col * (_cell + _gap) + 0.0,
        _head + row * (_cell + _gap) + 0.0,
        _cell + 0.0,
        _cell + 0.0,
      ),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  }

  Future<String> save(String name) async {
    final pic = rec.endRecording();
    final sheet = await pic.toImage(width, height);
    final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
    final out = File('$_out/$name');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(png!.buffer.asUint8List());
    for (final i in keep) {
      i.dispose();
    }
    sheet.dispose();
    pic.dispose();
    return out.path;
  }
}

Camera _aim(Vector3 target, double span, double yaw, double pitch) {
  const fov = 26.0;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: pitch, fov: fov, near: 0.02);
  cam.position = target - cam.forward * dist;
  return cam;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
  });

  final look = FacetLook.named(_look);
  final base = facetBaseDesigns.first;

  test('hands sheet', () async {
    final skins = _skins.split(',');
    final sheet = _Sheet([
      'open, palm (below)',
      'open, back (above)',
      'fist, palm side (below)',
      'fist, back (above)',
    ], skins.length);
    for (final (row, id) in skins.indexed) {
      final tone = skinTones.firstWhere((t) => t.id == id);
      sheet.label(row, '${tone.label}\n${base.name}, ${look.label}');
      final d = base.copyWith(
        colors: {
          for (final e in base.colors.entries)
            if (e.key != ColorChannel.skinShade) e.key: e.value,
          ColorChannel.skin: tone.color,
        },
      );
      for (final (k, fist) in [false, true].indexed) {
        final model = FacetModel.holding(d.toSpec(), look, left: fist);
        final c = await instantiateFacet(model);
        relaxArms(c);
        // The figure's left arm held out level to its side: the palm
        // faces the floor.
        c.joints['upperArmL']!.rotation = Quaternion.axisAngle(
          Vector3(0, 0, 1),
          math.pi / 2,
        );
        final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        final hand = _jointAt(c, 'handL');
        final at = hand + Vector3(model.spec.handLen * 0.45, 0, 0);
        final o = look.render.copyWith(fog: false);
        final span = model.spec.handLen * 1.6;
        await sheet.shot(row, k * 2, scene, _aim(at, span, 0.3, 1.3), o);
        await sheet.shot(row, k * 2 + 1, scene, _aim(at, span, 0.3, -1.3), o);
        sheet.r.clearCache();
        c.dispose();
      }
    }
    // ignore: avoid_print
    print(await sheet.save('hands.png'));
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('cornrows sheet', () async {
    const views = [
      ('front', 0.0, -0.05),
      ('side', math.pi / 2, -0.05),
      ('back', math.pi, -0.05),
      ('3/4 back', math.pi * 0.78, 0.0),
    ];
    final cast = _cast.split(',');
    final hairs = _hairs.split(',');
    final sheet = _Sheet([
      for (final v in views) v.$1,
    ], cast.length * hairs.length);
    var row = 0;
    for (final hair in hairs) {
      for (final who in cast) {
        final d = facetBaseDesigns
            .firstWhere((d) => d.name == who)
            .copyWith(hair: hair);
        sheet.label(row, '$who\n$hair');
        final model = FacetModel.build(d.toSpec(), look);
        final c = await instantiateFacet(model);
        relaxArms(c);
        final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        final o = look.render.copyWith(fog: false);
        final hh = model.spec.head.height;
        final target = Vector3(0, model.spec.height - hh * 0.75, 0);
        for (final (k, (_, yaw, pitch)) in views.indexed) {
          await sheet.shot(
            row,
            k,
            scene,
            _aim(target, hh * 2.3, yaw, pitch),
            o,
          );
        }
        sheet.r.clearCache();
        c.dispose();
        row++;
      }
    }
    // ignore: avoid_print
    print(await sheet.save('cornrows.png'));
  }, timeout: const Timeout(Duration(minutes: 20)));
}
