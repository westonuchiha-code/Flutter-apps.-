// Weapon sheet: each weapon (character_kit's weapons.dart) alone in every
// colourway (its flat side, then the default from a 3/4 view), then
// carried by a few base characters, standing and in a move (the swords in
// the sword cut; the shields with the short sword, the arm raised to block),
// in the PS1 look and the clean one.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/weapon_sheet_test.dart --dart-define=OUT=/some/dir/sheet.png
//
// Options (all --dart-define=...):
//   OUT=path.png        where the sheet goes (default weapons.png)
//   CAST=Juno,Kei,Bo    base characters (the default)
//   LOOKS=ps1,clean     FacetLook names (the default)
//   BLOCK=false        the shields on the run instead of in a block pose
//   ONLY=roundShield,kiteShield   just these weapons
//   AT=0.45             how far through the move (0 to 1)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_creator/src/moves/moves.dart';
import 'package:character_creator/src/moves/rig.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Action;

const _outPath = String.fromEnvironment('OUT', defaultValue: 'weapons.png');
const _cast = String.fromEnvironment('CAST', defaultValue: 'Juno,Kei,Bo');
const _looks = String.fromEnvironment('LOOKS', defaultValue: 'ps1,clean');
const _block = bool.fromEnvironment('BLOCK', defaultValue: true);
const _only = String.fromEnvironment('ONLY');
const _at = String.fromEnvironment('AT', defaultValue: '0.45');

const _cellW = 240, _cellH = 320, _gap = 4, _head = 26, _side = 120;
const _bg = 0xFF3A3F47;

Camera _camera(Vector3 target, double span, double yaw, {double fov = 26}) {
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: -0.08, fov: fov);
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

  test('weapon sheet', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();

    final cast = _cast.split(',');
    final types = [
      for (final t in weaponTypes)
        if (_only.isEmpty || _only.split(',').contains(t.id)) t,
    ];
    final looks = [for (final n in _looks.split(',')) FacetLook.named(n)];
    final most = weaponTypes.map((t) => t.colourways.length).reduce(math.max);
    final cols = most + 1 + cast.length * 2;
    final rows = types.length * looks.length;
    final width = _side + cols * (_cellW + _gap);
    final height = _head + rows * (_cellH + _gap);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF1C1F24),
      );
    final r = Renderer();
    final keep = <ui.Image>[];

    Future<void> shot(
      Scene scene,
      Camera cam,
      RenderOptions o,
      int col,
      int row,
    ) async {
      final pr = ui.PictureRecorder();
      r.paint(
        ui.Canvas(pr),
        const ui.Size(_cellW * 2.0, _cellH * 2.0),
        scene,
        cam,
        o,
      );
      final pic = pr.endRecording();
      final img = await pic.toImage(_cellW * 2, _cellH * 2);
      pic.dispose();
      keep.add(img);
      canvas.drawImageRect(
        img,
        ui.Rect.fromLTWH(0, 0, _cellW * 2.0, _cellH * 2.0),
        ui.Rect.fromLTWH(
          _side + col * (_cellW + _gap) + 0.0,
          _head + row * (_cellH + _gap) + 0.0,
          _cellW + 0.0,
          _cellH + 0.0,
        ),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
    }

    void label(String s, int col, int row) => _text(s, 12).paint(
      canvas,
      ui.Offset(
        _side + col * (_cellW + _gap) + 4.0,
        _head + row * (_cellH + _gap) + 3.0,
      ),
    );

    final at = double.parse(_at);
    var row = 0;
    for (final type in types) {
      final sword = type.carry == WeaponCarry.rightHand;
      for (final look in looks) {
        final o = look.render.copyWith(fog: false);
        _text(
          '${type.label}\n${look.label}',
          15,
          maxWidth: _side - 8.0,
        ).paint(canvas, ui.Offset(6, _head + row * (_cellH + _gap) + 8.0));
        // Alone: every colourway flat on, then the default at 3/4.
        var col = 0;
        for (final (i, cw) in [
          ...type.colourways,
          type.colourways.first,
        ].indexed) {
          final model = buildWeaponModel(WeaponDesign(type.id, cw.id))!;
          final w = await instantiateWeapon(model);
          final turned = i == type.colourways.length;
          // A sword stands on its pommel, the blade up.
          if (sword) {
            w.node.rotation = Quaternion.axisAngle(
              Vector3(1, 0, 0),
              -math.pi / 2,
            );
          }
          final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
            ..root.add(w.node);
          final span = type.id == 'shortSword'
              ? 0.85
              : type.id == 'longSword'
              ? 1.4
              : type.id == 'roundShield'
              ? 0.6
              : 1.0;
          final mid = sword
              ? Vector3(0, span * 0.36, 0)
              : Vector3(0, type.id == 'kiteShield' ? -0.15 : -0.03, 0);
          await shot(
            scene,
            _camera(
              mid,
              span,
              (sword ? -1 : 1) * (turned ? math.pi / 2 - 0.75 : math.pi / 2),
            ),
            o,
            col,
            row,
          );
          label(
            turned
                ? '${cw.label}, turned (${model.triangleCount} tris)'
                : cw.label,
            col,
            row,
          );
          col++;
          r.clearCache();
          w.dispose();
        }
        col = most + 1;
        for (final who in cast) {
          final design = facetBaseDesigns.firstWhere((d) => d.name == who);
          for (final moving in [false, true]) {
            final armed = sword || moving;
            final c = await instantiateFacet(
              FacetModel.holding(design.toSpec(), look, right: armed),
            );
            final carried = <Weapon>[
              await instantiateWeapon(buildWeaponModel(WeaponDesign(type.id))!),
              if (!sword && moving)
                await instantiateWeapon(
                  buildWeaponModel(const WeaponDesign('shortSword'))!,
                ),
            ];
            for (final w in carried) {
              attachWeapon(c, w);
            }
            final String what;
            if (moving && !sword && _block) {
              // A block: the upper arm forward and turned in, the fore
              // arm raised across the body.
              c.joints['upperArmL']!.rotation =
                  Quaternion.axisAngle(Vector3(0, 1, 0), -1.25) *
                  Quaternion.axisAngle(Vector3(1, 0, 0), -0.4);
              c.joints['lowerArmL']!.rotation = Quaternion.axisAngle(
                Vector3(1, 0, 0),
                -1.75,
              );
              what = 'block';
            } else if (moving) {
              final m = moveById(sword ? 'swordCut' : 'run')!;
              final rig = Character(
                'human',
                c.root,
                c.joints,
                c.rest,
                c.hipsY,
                liftRef: FacetCharacter.liftRef,
              );
              buildClip(m, rig).apply(m.duration * at);
              what = m.label;
            } else {
              relaxArms(c);
              what = 'standing';
            }
            c.animate(0);
            final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
              ..root.add(c.root);
            final h = c.model.spec.height;
            await shot(
              scene,
              _camera(Vector3(0, h * 0.56, 0), h * 1.3, sword ? -0.6 : 0.6),
              o,
              col,
              row,
            );
            label('$who, $what', col, row);
            col++;
            r.clearCache();
            for (final w in carried) {
              w.dispose();
            }
            c.dispose();
          }
        }
        row++;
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
    print('$rows rows -> ${out.path}');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
