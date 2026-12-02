// Approval sheets for the character_kit cast: per category, each character
// turned around (front, 3/4, side, back), a face close-up, the PS1 / N64 /
// PS2-GameCube builds, and two Puppet Stage moves mid-action.
//
//   flutter test tool/character_sheet_test.dart --dart-define=OUT=/some/dir
//   (ONLY=Mascots to draw one sheet; FACES=1 also draws faces_<category>.png:
//   every expression close up, a profile, and the N64 and PS1 faces)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/character_kit.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart' show clipsFor, moveById, restPose;

const cellW = 230.0, cellH = 330.0, headerH = 56.0;
const columns = [
  'Front',
  '3/4',
  'Side',
  'Back',
  'Face',
  'PS1',
  'N64',
  'PS2 / GC',
  'Move',
  'Move',
];

/// Moves shown per category (move id, time as a fraction of the move).
const posesFor = {
  'Street fashion': [('shimmy', 0.2), ('twoStep', 0.6)],
  'Mascots & creatures': [('cheer', 0.25), ('kick', 0.4)],
  'Action heroes': [('swordStance', 0.5), ('punch', 0.35)],
  'Hip hop crew': [('rapMic', 0.3), ('stance', 0.5)],
};

Future<void> _fonts() async {
  final l = FontLoader('Inter');
  for (final w in ['Regular', 'Bold']) {
    final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await l.load();
}

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 15,
  int color = 0xFF2A2E36,
  bool bold = false,
  double width = 400,
}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            fontFamily: 'Inter',
            fontSize: size,
            fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
          ),
        )
        ..pushStyle(ui.TextStyle(color: ui.Color(color)))
        ..addText(s);
  final p = pb.build()..layout(ui.ParagraphConstraints(width: width));
  c.drawParagraph(p, ui.Offset(x, y));
}

Scene _stage(Node actor, Era era, Vector3 target, double facing) {
  final scene = Scene(
    sky: 0xFFAEB6C4,
    skyHorizon: 0xFFDCDEE4,
    ambient: 0xFF787A86,
    sunDirection: Vector3(0.62, -0.7, -0.5),
    sunColor: 0xFFF4EEDF,
    fogColor: 0xFFE0E2E6,
    fogNear: 30,
    fogFar: 60,
    lights: eraLights(era, target, facing: 0),
  );
  scene.root.add(
    Node(
      mesh: planeMesh(8, 8, split: 4, tile: 8),
      material: Surface(color: 0xFFD6D8DE, lit: false),
      layer: -2,
    ),
  );
  // A soft contact shadow.
  scene.root.add(
    Node(
      mesh: _disc(0.42, 0.3),
      material: Surface(color: 0xFFA6A8B0, lit: false),
      position: Vector3(actor.position.x, 0.002, actor.position.z),
      layer: -1,
    ),
  );
  scene.root.add(actor);
  return scene;
}

Mesh _disc(double rx, double rz) {
  final b = MeshBuilder();
  final c = b.vertex(0, 0, 0, 0, 1, 0, 0, 0);
  const n = 16;
  for (var i = 0; i <= n; i++) {
    final a = 2 * math.pi * i / n;
    b.vertex(math.cos(a) * rx, 0, -math.sin(a) * rz, 0, 1, 0, 0, 0);
  }
  for (var i = 0; i < n; i++) {
    b.triangle(c, c + 1 + i, c + 2 + i);
  }
  return b.build();
}

/// Draws [scene] in the cell at (x, y), looking at [target] from
/// [distance] at [height] above it.
void _cell(
  ui.Canvas canvas,
  Renderer r,
  Scene scene,
  double x,
  double y,
  Vector3 target,
  double distance,
  double fov,
  RenderOptions o, {
  double lift = 0,
}) {
  final cam = Camera(
    position: target + Vector3(0, lift, distance),
    pitch: -math.atan2(lift, distance),
    fov: fov,
  );
  canvas.save();
  canvas.translate(x, y);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
  r.paint(canvas, const ui.Size(cellW, cellH), scene, cam, o);
  canvas.restore();
  r.clearCache();
}

Character _puppet(BuiltCharacter b) => Character(
  'human',
  b.root,
  b.joints,
  b.rest,
  b.hipsY,
  liftRef: BuiltCharacter.liftRef,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const only = String.fromEnvironment('ONLY');
  const faces = bool.fromEnvironment('FACES');
  if (faces) {
    for (final entry in castCategories.entries) {
      if (only.isNotEmpty && !entry.key.contains(only)) continue;
      test('faces ${entry.key}', () async {
        await _fonts();
        final cast = entry.value;
        const cols = 9;
        final w = cellW * cols, h = cellH * cast.length;
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec);
        final r = Renderer();
        const clean = RenderOptions(
          lowRes: 0,
          wobble: false,
          smoothTextures: true,
          fog: false,
        );
        for (var i = 0; i < cast.length; i++) {
          final spec = cast[i];
          final y = i * cellH;
          void shot(BuiltCharacter b, int c, double turn, RenderOptions o) {
            b.restPose();
            b.root.rotation = Quaternion.axisAngle(
              Vector3(0, 1, 0),
              turn * math.pi / 180,
            );
            final p = b.model.proportions;
            final headC = Vector3(0, p.headY + p.headH * 0.26, 0);
            _cell(
              canvas,
              r,
              _stage(b.root, b.model.era, headC, 0),
              c * cellW,
              y,
              headC,
              p.headH * 2.7,
              30,
              o,
              lift: 0.02,
            );
          }

          final main = await buildCharacter(spec, Era.ps2);
          for (final (c, e) in Expression.values.indexed) {
            main.setExpression(e);
            shot(main, c, c.isEven ? 12 : -12, clean);
            _text(canvas, e.label, c * cellW + 8, y + cellH - 22, size: 12);
          }
          main.setExpression(spec.expression);
          shot(main, 5, 90, clean);
          shot(main, 6, 180, clean);
          main.dispose();
          for (final (c, era) in [(7, Era.n64), (8, Era.ps1)]) {
            final b = await buildCharacter(spec, era);
            final o = era.style.render;
            shot(b, c, 12, o.copyWith(lowRes: 150, fog: false));
            _text(canvas, era.label, c * cellW + 8, y + cellH - 22, size: 12);
            b.dispose();
          }
          _text(canvas, spec.name, 8, y + 6, size: 16, bold: true);
        }
        final img = await rec.endRecording().toImage(w.round(), h.round());
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        final name = entry.key.toLowerCase().replaceAll(RegExp('[^a-z]+'), '_');
        File('$out/faces_$name.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      }, timeout: const Timeout(Duration(minutes: 10)));
    }
  }
  for (final entry in castCategories.entries) {
    if (only.isNotEmpty && !entry.key.contains(only)) continue;
    test('sheet ${entry.key}', () async {
      await _fonts();
      final cast = entry.value;
      final w = cellW * columns.length, h = headerH + cellH * cast.length;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(0xFFF2F2F4),
      );
      _text(canvas, entry.key, 12, 8, size: 22, bold: true, width: 600);
      for (var c = 0; c < columns.length; c++) {
        _text(
          canvas,
          columns[c],
          c * cellW + 10,
          36,
          size: 13,
          color: 0xFF606670,
        );
      }
      final r = Renderer();
      final poses = posesFor[entry.key]!;
      for (var i = 0; i < cast.length; i++) {
        final spec = cast[i];
        final y = headerH + i * cellH;
        final built = {
          for (final e in Era.values) e: await buildCharacter(spec, e),
        };
        final main = built[Era.ps2]!;
        final hgt = spec.body.height;
        final body = Vector3(0, hgt * 0.5, 0);
        final dist = hgt * 2.05 + 0.4;
        const clean = RenderOptions(
          lowRes: 0,
          wobble: false,
          smoothTextures: true,
          fog: false,
        );
        // Turnaround.
        for (final (c, turn) in [(0, 0.0), (1, 35.0), (2, 90.0), (3, 180.0)]) {
          main.restPose();
          main.root.rotation = Quaternion.axisAngle(
            Vector3(0, 1, 0),
            turn * math.pi / 180,
          );
          _cell(
            canvas,
            r,
            _stage(main.root, Era.ps2, body, 0),
            c * cellW,
            y,
            body,
            dist,
            32,
            clean,
            lift: 0.25,
          );
        }
        // Face close-up.
        main.restPose();
        main.root.rotation = Quaternion.axisAngle(
          Vector3(0, 1, 0),
          20 * math.pi / 180,
        );
        final p = main.model.proportions;
        final headC = Vector3(0, p.headY + p.headH * 0.22, 0);
        _cell(
          canvas,
          r,
          _stage(main.root, Era.ps2, headC, 0),
          4 * cellW,
          y,
          headC,
          p.headH * 3.6,
          30,
          clean,
          lift: 0.04,
        );
        // Eras.
        for (final (c, era) in [(5, Era.ps1), (6, Era.n64), (7, Era.ps2)]) {
          final b = built[era]!;
          b.restPose();
          b.root.rotation = Quaternion.axisAngle(
            Vector3(0, 1, 0),
            25 * math.pi / 180,
          );
          final o = era.style.render;
          final low = o.lowRes == 0 ? 0 : (o.lowRes * 0.62).round();
          _cell(
            canvas,
            r,
            _stage(b.root, era, body, 0),
            c * cellW,
            y,
            body,
            dist,
            32,
            o.copyWith(lowRes: low, fog: false),
            lift: 0.25,
          );
          _text(
            canvas,
            '${b.model.triangleCount} tris',
            c * cellW + 8,
            y + cellH - 22,
            size: 12,
            color: 0xFF505660,
          );
        }
        // Moves.
        for (var k = 0; k < poses.length; k++) {
          final (id, t) = poses[k];
          final pc = _puppet(main);
          final clip = clipsFor(pc)[id]!;
          restPose(pc);
          clip.apply(clip.duration * t);
          main.root.rotation = Quaternion.axisAngle(
            Vector3(0, 1, 0),
            30 * math.pi / 180,
          );
          _cell(
            canvas,
            r,
            _stage(main.root, Era.ps2, body, 0),
            (8 + k) * cellW,
            y,
            body,
            dist * 1.05,
            32,
            clean,
            lift: 0.3,
          );
          _text(
            canvas,
            moveById(id)!.label,
            (8 + k) * cellW + 8,
            y + cellH - 22,
            size: 12,
            color: 0xFF505660,
          );
          main.restPose();
        }
        _text(canvas, spec.name, 8, y + 6, size: 16, bold: true);
        _text(
          canvas,
          '${spec.plan.label} · ${spec.top.label} · ${spec.hair.label}',
          8,
          y + 26,
          size: 11,
          color: 0xFF606670,
          width: cellW * 3,
        );
        // Grid lines.
        canvas.drawLine(
          ui.Offset(0, y),
          ui.Offset(w, y),
          ui.Paint()..color = const ui.Color(0xFFD0D2D8),
        );
        for (final b in built.values) {
          b.dispose();
        }
      }
      final img = await rec.endRecording().toImage(w.round(), h.round());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final name = entry.key.toLowerCase().replaceAll(RegExp('[^a-z]+'), '_');
      File('$out/characters_$name.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
