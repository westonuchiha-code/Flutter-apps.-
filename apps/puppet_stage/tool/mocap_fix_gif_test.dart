// Before / after pictures of a fix to the measured dances: Juno and the
// kid (Bo) side by side, the old motion on the left and the new on the
// right, as one GIF per dance.
//
//   1. Before changing anything, keep the old motion (joint turns per
//      frame, a small JSON):
//        flutter test tool/mocap_fix_gif_test.dart
//          --dart-define=DUMP=/some/dir/before.json
//          --dart-define=ONLY=creep,riverBow   (ids; default: all dances)
//   2. After the fix:
//        flutter test tool/mocap_fix_gif_test.dart
//          --dart-define=BEFORE=/some/dir/before.json
//          --dart-define=OUT=/some/dir
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';

import 'gif_writer.dart';
import 'juno_clips_test.dart' show ClipSpec, Seg, Stage, measure;

const _dump = String.fromEnvironment('DUMP');
const _before = String.fromEnvironment('BEFORE');
const _out = String.fromEnvironment('OUT');
const _only = String.fromEnvironment('ONLY');

/// Frames a second in the GIFs.
const _fps = 20;

/// One frame: every joint's turn and place.
typedef _Snap = Map<String, List<double>>;

List<_Snap> _play(Character c, AnimationClip clip, Move m) {
  final loops = (4.0 / m.duration).ceil().clamp(1, 4);
  final n = (m.duration * loops * _fps).round();
  return [
    for (var k = 0; k < n; k++)
      () {
        restPose(c);
        clip.apply((k / _fps) % m.duration);
        return <String, List<double>>{
          for (final e in c.joints.entries)
            e.key: [
              e.value.rotation.x,
              e.value.rotation.y,
              e.value.rotation.z,
              e.value.rotation.w,
              e.value.position.x,
              e.value.position.y,
              e.value.position.z,
            ],
        };
      }(),
  ];
}

void _set(Character c, _Snap s) {
  for (final e in s.entries) {
    final n = c.joints[e.key];
    if (n == null) continue;
    final v = e.value;
    n.rotation = Quaternion(v[0], v[1], v[2], v[3]);
    n.position = Vector3(v[4], v[5], v[6]);
  }
}

Future<(FacetCharacter, Character)> _body(FacetSpec s) async {
  final b = await buildFacet(s);
  return (
    b,
    Character(
      'human',
      b.root,
      b.joints,
      b.rest,
      b.hipsY,
      liftRef: FacetCharacter.liftRef,
    ),
  );
}

List<String> get _ids => _only.isEmpty
    ? [for (final m in danceMoves) m.id]
    : [
        for (final o in _only.split(','))
          o.startsWith('Dance ')
              ? danceOrder[int.parse(o.substring(6)) - 1]
              : o,
      ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final figures = [juno, bo];

  if (_dump.isNotEmpty) {
    test('keep the motion as it is', () async {
      final out = <String, dynamic>{};
      for (final f in figures) {
        final (b, c) = await _body(f);
        final clips = clipsFor(c);
        out[f.name] = {
          for (final id in _ids) id: _play(c, clips[id]!, moveById(id)!),
        };
        b.dispose();
      }
      File(_dump)
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode(out));
    }, timeout: const Timeout(Duration(minutes: 20)));
    return;
  }
  if (_before.isEmpty) return;

  test('before and after', () async {
    final before = jsonDecode(File(_before).readAsStringSync()) as Map;
    Directory(_out).createSync(recursive: true);
    const cell = 220;
    final bodies = [for (final f in figures) await _body(f)];
    final clips = [for (final (_, c) in bodies) clipsFor(c)];
    final spec = ClipSpec(
      'x',
      const [Seg('idle', 1)],
      yaw: 0,
      distance: 3.3,
      target: const [0, 0.74, 0],
    );
    final r = Renderer();
    final ids = [
      for (final id in _ids)
        if ((before[juno.name] as Map).containsKey(id)) id,
    ];
    for (final id in ids) {
      final m = moveById(id)!;
      // Per figure: the old and the new frames.
      final runs = <(int, List<_Snap>)>[];
      for (final (i, f) in figures.indexed) {
        final old = [
          for (final s in (before[f.name] as Map)[id] as List)
            {
              for (final e in (s as Map).entries)
                e.key as String: [
                  for (final v in e.value as List) (v as num).toDouble(),
                ],
            },
        ];
        runs.add((i, old));
        runs.add((i, _play(bodies[i].$2, clips[i][id]!, m)));
      }
      final n = runs.map((e) => e.$2.length).reduce((a, b) => a < b ? a : b);
      final frames = <Uint8List>[];
      const w = cell * 4, h = cell;
      for (var k = 0; k < n; k++) {
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec);
        canvas.drawRect(
          const ui.Rect.fromLTWH(0, 0, w + 0.0, h + 0.0),
          ui.Paint()..color = const ui.Color(0xFFD6DAE6),
        );
        // Order: Juno before, Bo before | Juno after, Bo after.
        for (final (slot, run) in [
          (0, runs[0]),
          (1, runs[2]),
          (2, runs[1]),
          (3, runs[3]),
        ]) {
          final (b, c) = bodies[run.$1];
          _set(c, run.$2[k]);
          final dip = measure(b).minY;
          b.root.position = Vector3(0, dip < 0 && dip > -0.26 ? -dip : 0, 0);
          final stage = Stage(spec, b.root);
          canvas.save();
          canvas.translate(slot * cell.toDouble(), 0);
          canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cell + 0.0, cell + 0.0));
          r.paint(
            canvas,
            const ui.Size(cell + 0.0, cell + 0.0),
            stage.scene,
            stage.camera(0),
            const RenderOptions(),
          );
          canvas.restore();
          stage.scene.root.children.remove(b.root);
          b.root.position = Vector3.zero();
          r.clearCache();
        }
        // A line between before and after.
        canvas.drawRect(
          const ui.Rect.fromLTWH(cell * 2 - 2, 0, 4, h + 0.0),
          ui.Paint()..color = const ui.Color(0xFF30343C),
        );
        final img = await rec.endRecording().toImage(w, h);
        final d = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        img.dispose();
        frames.add(d!.buffer.asUint8List());
      }
      final samples = [
        for (var q = 0; q < 10; q++) frames[(q * n / 10).floor()],
      ];
      final pal = GifPalette(samples, w, h);
      final gif = writeGif(
        [for (final f in frames) pal.map(f, w, h)],
        w,
        h,
        pal,
        100 ~/ _fps,
      );
      final name = danceLabel(id).replaceAll(' ', '').toLowerCase();
      File('$_out/${name}_$id.gif').writeAsBytesSync(gif);
    }
    for (final (b, _) in bodies) {
      b.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 40)));
}
