// Clear plastic and glass sheets: weapons with see-through parts held in
// front of a character (so they show through) and carried; glasses with
// tinted lenses on a face, close up; see-through jewellery close up. In
// the PS1 look and the clean one.
//
//   cd apps/character_creator && /opt/flutter/bin/flutter test tool/clear_sheet_test.dart --dart-define=OUT=/some/dir
//
// OUT is a folder: it gets weapons.png, glasses.png and jewellery.png.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Action;
import 'package:path/path.dart' as p;

const _out = String.fromEnvironment('OUT', defaultValue: 'clear_sheets');
const _cell = 400, _gap = 6, _head = 28, _perRow = 4;
const _bg = 0xFF3A3F47;
final _looks = [FacetLook.ps1, FacetLook.clean];

Camera _camera(Vector3 target, double span, double yaw, {double pitch = 0}) {
  const fov = 26.0;
  final dist = span / 2 / math.tan(fov / 2 * math.pi / 180);
  final cam = Camera(yaw: yaw, pitch: pitch, fov: fov, near: 0.02);
  cam.position = target - cam.forward * dist;
  return cam;
}

TextPainter _text(String s, double size) => TextPainter(
  text: TextSpan(
    text: s,
    style: TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      color: const Color(0xFFF2F2F4),
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout(maxWidth: _cell - 8.0);

/// One picture of a sheet: its title and how to draw it.
typedef _Shot = (String, Future<(Scene, Camera, void Function())> Function());

Future<void> _sheet(String name, List<_Shot> shots, FacetLook look) async {
  final rows = (shots.length / _perRow).ceil();
  final w = _perRow * (_cell + _gap), h = _head + rows * (_cell + _gap);
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec)
    ..drawRect(
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..color = const ui.Color(0xFF1C1F24),
    );
  _text('$name: ${look.label}', 16).paint(canvas, const ui.Offset(6, 4));
  final r = Renderer();
  final keep = <ui.Image>[];
  for (final (i, (title, make)) in shots.indexed) {
    final (scene, cam, done) = await make();
    final pr = ui.PictureRecorder();
    r.paint(
      ui.Canvas(pr),
      const ui.Size(_cell + 0.0, _cell + 0.0),
      scene,
      cam,
      look.render.copyWith(fog: false),
    );
    final pic = pr.endRecording();
    final img = await pic.toImage(_cell, _cell);
    pic.dispose();
    keep.add(img);
    final x = (i % _perRow) * (_cell + _gap) + 0.0,
        y = _head + (i ~/ _perRow) * (_cell + _gap) + 0.0;
    canvas.drawImage(img, ui.Offset(x, y), ui.Paint());
    _text(title, 13).paint(canvas, ui.Offset(x + 4, y + 3));
    r.clearCache();
    done();
  }
  final sheet = await rec.endRecording().toImage(w, h);
  final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
  final file = File(p.join(_out, '${name}_${look.name}.png'));
  await file.writeAsBytes(png!.buffer.asUint8List());
  for (final i in keep) {
    i.dispose();
  }
  // ignore: avoid_print
  print('wrote ${file.path}');
}

/// [d] with the first material option of the part at [slot] in [tint].
WeaponDesign _clear(WeaponDesign d, WeaponSlot slot, String tint) {
  final part = d.partAt(slot)!;
  final o = part.options.firstWhere((o) => o.material);
  return d.withOption(slot, o, o.clearIndex(clearTint(tint)!).toDouble());
}

const _swords = [
  ('longSword', WeaponSlot.blade, 'glass.clear', 'Clear glass blade'),
  ('katana', WeaponSlot.blade, 'glass.ruby', 'Ruby glass blade'),
  ('kopis', WeaponSlot.blade, 'plastic.purple', 'Atomic purple blade'),
  ('basketBlade', WeaponSlot.guard, 'plastic.green', 'Jungle green guard'),
];
const _shields = [
  ('roundShield', WeaponSlot.shape, 'plastic.blue', 'Berry blue body'),
  ('kiteShield', WeaponSlot.shape, 'glass.smoke', 'Smoked glass body'),
  ('roundShield', WeaponSlot.rim, 'glass.amber', 'Amber glass rim'),
  ('kiteShield', WeaponSlot.shape, 'plastic.orange', 'Tangerine body'),
];

Future<FacetCharacter> _juno(
  FacetLook look, {
  Map<PartSlot, String> worn = const {},
  Map<String, String> clear = const {},
  bool right = false,
  String? hair,
}) {
  final d = junoDesign.copyWith(
    hair: hair,
    accessories: {...junoDesign.accessories, ...worn},
    clear: clear,
  );
  return instantiateFacet(FacetModel.holding(d.toSpec(), look, right: right));
}

List<_Shot> _weaponShots(FacetLook look) => [
  // Held up in front of her: she shows through.
  for (final (type, slot, tint, label) in [..._swords, ..._shields])
    (
      '$label (${clearTint(tint)!.kind.label})',
      () async {
        final c = await _juno(look);
        final w = await instantiateWeapon(
          buildWeaponModel(_clear(WeaponDesign(type), slot, tint))!,
        );
        final sword = w.model.type.carry == WeaponCarry.rightHand;
        if (sword) {
          w.node
            ..rotation =
                Quaternion.axisAngle(Vector3(0, 0, 1), 0.35) *
                Quaternion.axisAngle(Vector3(0, 1, 0), math.pi / 2) *
                Quaternion.axisAngle(Vector3(1, 0, 0), -math.pi / 2)
            ..position = Vector3(0.12, 0.62, 0.32);
        } else {
          w.node
            ..rotation = Quaternion.axisAngle(Vector3(0, 1, 0), -math.pi / 2)
            ..position = Vector3(0.05, 1.05, 0.34);
        }
        final s = Scene(sky: _bg, fogNear: 50, fogFar: 90)
          ..root.add(c.root)
          ..root.add(w.node);
        return (
          s,
          _camera(Vector3(0, 1.05, 0), 1.25, 0.25),
          () {
            w.dispose();
            c.dispose();
          },
        );
      },
    ),
  // Carried: a glass sword and a clear shield.
  for (final yaw in [0.5, -0.9, 2.6])
    (
      'Carried (turned ${yaw.toStringAsFixed(1)})',
      () async {
        final c = await _juno(look, right: true);
        final ws = [
          await instantiateWeapon(
            buildWeaponModel(
              _clear(
                const WeaponDesign('longSword'),
                WeaponSlot.blade,
                'glass.cobalt',
              ),
            )!,
          ),
          await instantiateWeapon(
            buildWeaponModel(
              _clear(
                const WeaponDesign('roundShield'),
                WeaponSlot.shape,
                'plastic.pink',
              ),
            )!,
          ),
        ];
        for (final w in ws) {
          attachWeapon(c, w);
        }
        c.animate(0);
        final s = Scene(sky: _bg, fogNear: 50, fogFar: 90)..root.add(c.root);
        return (
          s,
          _camera(Vector3(0, 0.95, 0), 2.0, yaw),
          () {
            for (final w in ws) {
              w.dispose();
            }
            c.dispose();
          },
        );
      },
    ),
];

Vector3 _headMid(FacetSpec s) =>
    Vector3(0, s.chinY + s.head.height * 0.52, s.headZ);

List<_Shot> _glassesShots(FacetLook look) => [
  for (final (id, tint) in [
    ('face_round_wood', 'glass.smoke'),
    ('face_tiny_oval', 'plastic.pink'),
    ('face_chunky_gold_arm', 'glass.cobalt'),
    ('face_hex_tortoise', 'plastic.green'),
    ('face_soft_square_fade', 'glass.amber'),
    ('face_spiral_nerd', 'plastic.clear'),
  ])
    for (final yaw in [0.0, 0.7])
      (
        '${FacetParts.find(PartSlot.face, id)!.label}: '
            '${clearTint(tint)!.label}${yaw == 0 ? '' : ', 3/4'}',
        () async {
          final c = await _juno(
            look,
            worn: {PartSlot.face: id},
            clear: {'face': tint},
          );
          final s = Scene(sky: _bg, fogNear: 50, fogFar: 90)..root.add(c.root);
          return (s, _camera(_headMid(c.model.spec), 0.34, yaw), c.dispose);
        },
      ),
];

List<_Shot> _jewelleryShots(FacetLook look) => [
  for (final (slot, id, tint, framing) in [
    (PartSlot.ears, 'ear_big_hoop', 'plastic.purple', 'ear'),
    (PartSlot.ears, 'ear_drop_cube', 'glass.ruby', 'ear'),
    (PartSlot.ears, 'ear_drop_bolt', 'glass.clear', 'ear'),
    (PartSlot.neck, 'neck_big_star', 'plastic.orange', 'neck'),
    (PartSlot.neck, 'neck_ball_chain', 'glass.emerald', 'neck'),
    (PartSlot.wrists, 'wrist_beads', 'plastic.blue', 'wrist'),
    (PartSlot.wrists, 'wrist_slap', 'plastic.green', 'wrist'),
    (PartSlot.hands, 'ring_chunky', 'glass.amber', 'hand'),
  ])
    for (final see in [false, true])
      (
        '${FacetParts.find(slot, id)!.label}: '
            '${see ? clearTint(tint)!.label : 'as made'}',
        () async {
          final c = await _juno(
            look,
            worn: {slot: id},
            clear: see ? {slot.name: tint} : const {},
            // (Short hair, so the ears show.)
            hair: slot == PartSlot.ears ? 'tomboyCrop' : null,
          );
          c.animate(0);
          final s = c.model.spec;
          final joints = c.model.bindJoints;
          final (target, span, yaw) = switch (framing) {
            'ear' => (earLobe(s, 1) + Vector3(0, -0.03, 0), 0.26, 1.1),
            'neck' => (Vector3(0, s.neckY - 0.1, 0.05), 0.42, 0.25),
            'wrist' => (joints['handL']! + Vector3(0, 0.03, 0), 0.3, 0.9),
            _ => (joints['handL']! + Vector3(0, -0.05, 0), 0.24, 0.9),
          };
          final scene = Scene(sky: _bg, fogNear: 50, fogFar: 90)
            ..root.add(c.root);
          return (scene, _camera(target, span, yaw), c.dispose);
        },
      ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('clear sheets', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    Directory(_out).createSync(recursive: true);
    for (final look in _looks) {
      await _sheet('weapons', _weaponShots(look), look);
      await _sheet('glasses', _glassesShots(look), look);
      await _sheet('jewellery', _jewelleryShots(look), look);
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
