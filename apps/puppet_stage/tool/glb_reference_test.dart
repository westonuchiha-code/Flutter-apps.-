// Reference pictures for the .glb export: the same poses and camera drawn
// by engine3d from the live character, to set beside the three.js renders
// of the exported files (see exports/characters/README.md).
//
//   flutter test tool/glb_reference_test.dart --dart-define=OUT=/some/dir
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/moves.dart';

import 'character_export.dart';

const _out = String.fromEnvironment('OUT', defaultValue: '/tmp/glb_reference');

/// The poses of a check sheet: move, time in seconds, mood or null.
const poses = <(String, double, Mood?)>[
  ('idle', 0.0, null),
  ('walk', 0.25, null),
  ('jumpBig', 1.05, null),
  ('runningMan', 0.6, null),
  ('idle', 0.0, Mood.joy),
];

/// The camera of the sheets (the three.js check uses the same numbers).
Camera sheetCamera(double height) {
  final rig = OrbitRig(
    target: Vector3(0, height * 0.7, 0),
    distance: height * 4.0,
    yaw: 0.5,
    pitch: -0.08,
  )..update(0);
  rig.camera.fov = 32;
  return rig.camera;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final spec in facetBaseSet) {
    for (final look in FacetLook.values) {
      test('${spec.name} ${look.name} reference sheet', () async {
        Directory(_out).createSync(recursive: true);
        final actor = await FacetActor.build(spec, look);
        final c = actor.puppet;
        final clips = clipsFor(c);
        final scene = Scene(
          sky: 0xFFB8C4DC,
          skyHorizon: 0xFFB8C4DC,
          fogColor: 0xFFB8C4DC,
          ambient: 0xFFB4B4B8,
        )..root.add(actor.facet.root);
        final height = actor.facet.model.spec.hipsY / 0.52;
        const w = 300, h = 400;
        final renderer = Renderer();
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec);
        for (final (i, (move, t, mood)) in poses.indexed) {
          restPose(c);
          clips[move]!.apply(t);
          if (mood != null) {
            await actor.facet.setFaceState(FaceState.mood(mood));
          } else {
            actor.facet.setFace(FacetFace.neutral);
          }
          final cell = ui.PictureRecorder();
          renderer.paint(
            ui.Canvas(cell),
            ui.Size(w.toDouble(), h.toDouble()),
            scene,
            sheetCamera(height),
            look.render.copyWith(fog: false),
          );
          final img = await cell.endRecording().toImage(w, h);
          canvas.drawImage(img, ui.Offset(i * w.toDouble(), 0), ui.Paint());
          renderer.clearCache();
        }
        final sheet = await rec.endRecording().toImage(w * poses.length, h);
        final data = await sheet.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/engine_${spec.name.toLowerCase()}_${look.name}.png')
            .writeAsBytesSync(Uint8List.view(data!.buffer));
        actor.dispose();
      });
    }
  }
}
