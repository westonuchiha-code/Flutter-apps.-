// Close-ups of the frames where a jacket's layers clipped worst (found
// by tool/layer_clip_scan_test.dart), each with what the check counts in
// that view; run before and after a fix to compare.
//
//   flutter test tool/layer_clip_shots_test.dart --dart-define=OUT=/dir
//       --dart-define=NAME=batch2b_clips_after
import 'dart:io';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, restPose;

import 'layer_clip.dart';

const cellW = 320.0, cellH = 400.0, headerH = 44.0;

/// The grid the check runs on: a cell's picture at half size.
const gridW = 160, gridH = 180;
const grey = 0xFF8C8C90;

/// (who, move, time 0..1, degrees round, how high to look: 0 hips .. 1
/// neck).
const shots = [
  ('Juno', '', 0.0, 45.0, 0.5),
  ('Juno', 'walk', 0.0, 45.0, 0.5),
  ('Juno', 'sit', 0.75, 0.0, 0.4),
  ('Juno', 'cheer', 0.25, 20.0, 0.7),
  ('Juno', 'shimmy', 0.2, 135.0, 0.6),
  ('Kei', 'walk', 0.5, 315.0, 0.5),
  ('Kei', 'sit', 0.75, 0.0, 0.4),
  ('Bo', 'wop', 0.625, 45.0, 0.5),
  ('Bo', 'cabbagePatch', 0.875, 0.0, 0.5),
  ('Bo', 'runningMan', 0.0, 0.0, 0.5),
];

void _text(ui.Canvas c, String s, double x, double y, {double size = 12}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1500));
  c.drawParagraph(p, ui.Offset(x, y));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'layer_clips');
  const look = String.fromEnvironment('LOOK', defaultValue: 'crew_track');
  test('layer clip close-ups', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    const cols = 5;
    final rows = (shots.length / cols).ceil();
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    const w = cellW * cols;
    final h = headerH + rows * cellH;
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(
      canvas,
      '$name: $look, the frames that clipped worst (dots: what the check '
      'flags; magenta = pokes through the shell, yellow = sorted wrong)',
      12,
      12,
      size: 14,
    );
    final r = Renderer();
    final o = FacetLook.clean.render.copyWith(fog: false);
    for (final (i, (who, move, t, deg, high)) in shots.indexed) {
      final base = facetBaseDesigns.firstWhere((d) => d.name == who);
      final spec = wardrobeOutfit(look)!.on(base).toSpec();
      final c = await buildFacet(spec, look: FacetLook.clean);
      final pc = Character(
        'human',
        c.root,
        c.joints,
        c.rest,
        c.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      if (move.isEmpty) {
        c.restPose();
        c.joints['upperArmL']!.rotation = euler(0, 0, 24);
        c.joints['upperArmR']!.rotation = euler(0, 0, -24);
      } else {
        final clip = clipsFor(pc)[move]!;
        restPose(pc);
        clip.apply(clip.duration * t);
      }
      updateSkins(c.root);
      // (Where the chest is now: the pose may have moved it.)
      var chest = Vector3.zero();
      c.root.visit(Matrix4.identity(), (n, world) {
        if (n.name == 'spine') chest = world.transformed3(Vector3.zero());
      });
      final target =
          chest + Vector3(0, (spec.neckY - spec.hipsY) * (high - 0.3), 0);
      final cam = orbitCamera(target, deg, spec.height * 0.75 + 0.5, lift: 0.1);
      final report = layerClips(c, cam, w: gridW, h: gridH);
      final scene = Scene(
        sky: grey,
        ambient: 0xFFB4B4B8,
        sunDirection: Vector3(0.45, -0.6, -0.66),
        sunColor: 0xFF5C5A54,
        fogNear: 50,
        fogFar: 90,
      )..root.add(c.root);
      final x = (i % cols) * cellW, y = headerH + (i ~/ cols) * cellH;
      canvas.save();
      canvas.translate(x, y);
      canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH - 40));
      r.paint(canvas, const ui.Size(cellW, cellH - 40), scene, cam, o);
      // What the check found: pokes in magenta, sorting faults in yellow.
      if (const bool.fromEnvironment('MARKS', defaultValue: true)) {
        for (var gy = 0; gy < gridH; gy++) {
          for (var gx = 0; gx < gridW; gx++) {
            final m = report.marks![gy * gridW + gx];
            if (m == 0) continue;
            canvas.drawRect(
              ui.Rect.fromLTWH(gx * 2.0 + 0.5, gy * 2.0 + 0.5, 1, 1),
              ui.Paint()..color = ui.Color(m == 1 ? 0xFFFF20E0 : 0xFFFFF020),
            );
          }
        }
      }
      canvas.restore();
      r.clearCache();
      _text(
        canvas,
        '$who · ${move.isEmpty ? 'a-pose' : '$move $t'} · ${deg.round()}°\n'
        'poke ${report.pokes} px, shell sort ${report.shellSorts} px '
        '(of ${report.pixels})',
        x + 8,
        y + cellH - 38,
      );
      c.dispose();
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  }, timeout: const Timeout(Duration(minutes: 10)));
}
