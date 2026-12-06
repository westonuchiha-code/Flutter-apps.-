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
//   MODE=shields        instead: every shield large, flat on and at 3/4
//                       (PER_ROW=3 a row), in its first colourway
//   MODE=swords         the same for the swords (PER_ROW=4)
//   MODE=pose           Juno carrying a few of them (PAIRS=sword+shield,...)
//                       standing and in the sword stance
//   CW=2                with MODE=shields/swords: that colourway (index)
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
const _mode = String.fromEnvironment('MODE');
const _perRow = int.fromEnvironment('PER_ROW');
const _cw = int.fromEnvironment('CW');
const _pairs = String.fromEnvironment(
  'PAIRS',
  defaultValue:
      'twinFang+gunShield,katana+beastFace,glassPaddle+hideOval,'
      'sevenBranch+towerShield',
);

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

    if (_mode.isNotEmpty) {
      await _gallery();
      return;
    }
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
          final (mid, span) = _frame(model, sword);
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

/// Where a weapon alone is (its middle) and how much to show round it,
/// a sword stood on its pommel.
(Vector3, double) _frame(WeaponModel m, bool sword) {
  final b = m.mesh.bounds;
  if (sword) {
    // (Turned blade up: z becomes y.)
    final h = b[5] - b[2], w = math.max(b[3] - b[0], b[4] - b[1]);
    return (
      Vector3(0, (b[5] + b[2]) / 2, -(b[4] + b[1]) / 2),
      math.max(h, w * 2.2) * 1.08,
    );
  }
  final h = b[4] - b[1], w = math.max(b[5] - b[2], b[3] - b[0]);
  return (
    Vector3((b[0] + b[3]) / 2, (b[4] + b[1]) / 2, (b[5] + b[2]) / 2),
    math.max(h, w) * 1.12,
  );
}

/// The pictures for a phone: every shield or sword big, or Juno armed.
Future<void> _gallery() async {
  final r = Renderer();
  final keep = <ui.Image>[];
  final look = FacetLook.named(_looks.split(',').first);
  final o = look.render.copyWith(fog: false);
  final pose = _mode == 'pose';
  final kind = _mode == 'swords' ? WeaponKind.sword : WeaponKind.shield;
  final types = [
    for (final t in weaponTypesOf(kind))
      if (_only.isEmpty || _only.split(',').contains(t.id)) t,
  ];
  final pairs = [
    for (final p in _pairs.split(','))
      [for (final id in p.split('+')) WeaponDesign(id)],
  ];
  final perRow = pose
      ? 4
      : _perRow > 0
      ? _perRow
      : (kind == WeaponKind.sword ? 4 : 3);
  final cellW = pose ? 300 : (kind == WeaponKind.sword ? 220 : 330);
  final cellH = pose ? 440 : (kind == WeaponKind.sword ? 520 : 360);
  final items = pose ? pairs.length * 2 : types.length * 2;
  final cols = pose ? perRow : perRow * 2;
  final rows = (items / cols).ceil();
  const head = 40, lab = 30;
  final width = cols * (cellW + _gap) + _gap;
  final height = head + rows * (cellH + lab + _gap) + _gap;
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec)
    ..drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = const ui.Color(0xFF1C1F24),
    );
  _text(
    pose
        ? 'Juno, armed (${look.label})'
        : '${kind == WeaponKind.sword ? 'Swords' : 'Shields'}: flat on, then '
              'turned (${look.label})',
    20,
  ).paint(canvas, const ui.Offset(10, 8));

  Future<void> shot(Scene scene, Camera cam, int i, String label) async {
    final col = i % cols, row = i ~/ cols;
    final x = _gap + col * (cellW + _gap),
        y = head + row * (cellH + lab + _gap);
    final pr = ui.PictureRecorder();
    r.paint(ui.Canvas(pr), ui.Size(cellW * 2.0, cellH * 2.0), scene, cam, o);
    final pic = pr.endRecording();
    final img = await pic.toImage(cellW * 2, cellH * 2);
    pic.dispose();
    keep.add(img);
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, cellW * 2.0, cellH * 2.0),
      ui.Rect.fromLTWH(x + 0.0, y + 0.0, cellW + 0.0, cellH + 0.0),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    _text(
      label,
      17,
      maxWidth: cellW - 8.0,
    ).paint(canvas, ui.Offset(x + 4.0, y + cellH + 4.0));
    r.clearCache();
  }

  var i = 0;
  if (pose) {
    final design = facetBaseDesigns.firstWhere((d) => d.name == 'Juno');
    for (final pair in pairs) {
      for (final stance in [false, true]) {
        final c = await instantiateFacet(
          FacetModel.holding(design.toSpec(), look, right: true),
        );
        final carried = [
          for (final d in pair) await instantiateWeapon(buildWeaponModel(d)!),
        ];
        for (final w in carried) {
          attachWeapon(c, w);
        }
        final m = moveById(stance ? 'swordStance' : 'idle')!;
        final rig = Character(
          'human',
          c.root,
          c.joints,
          c.rest,
          c.hipsY,
          liftRef: FacetCharacter.liftRef,
        );
        buildClip(m, rig).apply(m.duration * 0.3);
        c.animate(0);
        final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(c.root);
        final h = c.model.spec.height;
        await shot(
          scene,
          _camera(Vector3(0, h * 0.55, 0), h * 1.32, stance ? 0.5 : 0.38),
          i++,
          '${[for (final d in pair) d.weaponTypeOf!.label].join(' + ')}'
          '${stance ? ', stance' : ''}',
        );
        for (final w in carried) {
          w.dispose();
        }
        c.dispose();
      }
    }
  } else {
    final sword = kind == WeaponKind.sword;
    for (final type in types) {
      final cw = type.colourways[_cw.clamp(0, type.colourways.length - 1)];
      final model = buildWeaponModel(WeaponDesign(type.id, cw.id))!;
      final (mid, span) = _frame(model, sword);
      for (final turned in [false, true]) {
        final w = await instantiateWeapon(model);
        if (sword) {
          w.node.rotation = Quaternion.axisAngle(
            Vector3(1, 0, 0),
            -math.pi / 2,
          );
        }
        final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(w.node);
        final yaw =
            (sword ? -1 : 1) * (turned ? math.pi / 2 - 0.75 : math.pi / 2);
        final at = sword ? Vector3(mid.x, mid.y, mid.z) : mid;
        await shot(
          scene,
          _camera(at, span, yaw),
          i++,
          turned
              ? '${model.triangleCount} tris'
              : '${type.label} (${cw.label})',
        );
        w.dispose();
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
  print('$_mode -> ${out.path}');
}
