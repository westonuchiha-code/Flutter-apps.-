// Self-clipping of every human move on the kid body (Bo), with the adults
// (Juno, Kei) beside it for comparison: each move is played frame by frame
// (60 a second) and checked with the self-collision body of
// self_collision.dart (upper arms included).
//
//   flutter test tool/kid_clipping_test.dart
//     --dart-define=ONLY=stance,rooftop  some moves (ids; or 'Dance 7')
//     --dart-define=REPORT=tool/KID_CLIPPING.md  writes the ranked report
//     --dart-define=OUT=/some/dir  contact sheets of the bad moves (the kid
//       at its worst frame, front/left/right, red rings where parts meet)
//       plus overview.png of the worst 12
//
// Arms: a fore arm, upper arm, elbow or hand inside the torso, the head,
// a thigh or the other arm. Legs: a foot, shin or knee inside the other
// leg. Depths are past what the body overlaps standing at rest; the parts
// are a little inside the surface, so a depth is about how far it shows.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character;
import 'package:puppet_stage/src/moves.dart';
import 'package:puppet_stage/src/moves_dance.dart';
import 'package:puppet_stage/src/moves_more.dart' show moreMoves;

import 'self_collision.dart';

const _only = String.fromEnvironment('ONLY');
const _report = String.fromEnvironment('REPORT');
const _out = String.fromEnvironment('OUT');

/// Over this (metres) on the kid: clearly visible.
const bad = 0.04;

/// Under this: clean (era-level touching, hidden by the clothes).
const clean = 0.015;

/// A frame counts towards "how much of the cycle" from this depth on.
const counts = 0.01;

/// The reactions in [moreMoves] (the rest of it are extra moves).
const _reactions = {
  'angryFists', 'sadKneel', 'joyHop', 'shyTwist', 'startled', 'taunt', //
  'bigWave',
};

/// What a move is called in the apps.
String nameOf(Move m) => danceOrder.contains(m.id) ? danceLabel(m.id) : m.label;

String groupOf(Move m) => danceOrder.contains(m.id)
    ? 'dance'
    : _reactions.contains(m.id)
    ? 'reaction'
    : moreMoves.any((x) => x.id == m.id)
    ? 'extra'
    : 'basic';

/// The worst of one kind of hit in a move.
class Worst {
  double depth = 0;
  String pair = '';
  double time = 0;
  int frames = 0;
  final pairs = <String, double>{};

  void add(Hit h, String pair, double t) {
    pairs[pair] = math.max(pairs[pair] ?? 0, h.depth);
    if (h.depth > depth) {
      depth = h.depth;
      this.pair = pair;
      time = t;
    }
  }
}

class Result {
  Result(this.n);
  final int n;
  final arms = Worst(), legs = Worst();
  double get worst => math.max(arms.depth, legs.depth);
  Worst get main => arms.depth >= legs.depth ? arms : legs;
}

/// One body ready to play moves on.
class Body {
  Body(this.spec, this.b)
    : shape = BodyShape.facet(spec, upperArms: true, restByDirection: true),
      c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      ) {
    shape.calibrate(jointWorlds(b.root));
    clips = clipsFor(c);
    for (final p in shape.parts) {
      _part[p.name] = p;
    }
  }
  final FacetSpec spec;
  final FacetCharacter b;
  final BodyShape shape;
  final Character c;
  late final Map<String, AnimationClip> clips;
  final _part = <String, Part>{};

  void pose(Move m, double t) {
    restPose(c);
    clips[m.id]!.apply(t);
  }

  /// A readable name for a part ('R fore arm', 'chest').
  String partName(String name) {
    final p = _part[name]!;
    if (p.group == 'torso') {
      return switch (p.joint) {
        'hips' => 'hips',
        'spine' => 'belly',
        _ => 'chest',
      };
    }
    if (name == 'head') return 'head';
    final side = name.substring(name.length - 1);
    final what = switch (name.substring(0, name.length - 1)) {
      'foreArm' => 'forearm',
      'upperArm' => 'upper arm',
      final s => s,
    };
    return '$side $what';
  }

  bool isLeg(Hit h) {
    final g = _part[h.a]!.group;
    return g.startsWith('leg') || g.startsWith('knee');
  }

  Result measure(Move m) {
    final n = math.max(60, (m.duration * 60).round());
    final r = Result(n);
    for (var i = 0; i < n; i++) {
      final t = m.loop ? m.duration * i / n : m.duration * i / (n - 1);
      pose(m, t);
      var arm = 0.0, leg = 0.0;
      for (final h in shape.check(jointWorlds(b.root))) {
        final pair = '${partName(h.a)} in ${partName(h.b)}';
        if (isLeg(h)) {
          r.legs.add(h, pair, t);
          leg = math.max(leg, h.depth);
        } else {
          r.arms.add(h, pair, t);
          arm = math.max(arm, h.depth);
        }
      }
      if (arm > counts) r.arms.frames++;
      if (leg > counts) r.legs.frames++;
    }
    return r;
  }
}

String cm(double m) => (m * 100).toStringAsFixed(1);
String pc(int f, int n) => '${(f * 100 / n).round()}%';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('self-clipping of every move, kid and adults', () async {
    final bodies = [
      Body(bo, await buildFacet(bo)),
      Body(juno, await buildFacet(juno)),
      Body(kei, await buildFacet(kei)),
    ];
    final wanted = _only.isEmpty ? null : _only.split(',');
    final list = [
      for (final m in moves)
        if (wanted == null ||
            wanted.contains(m.id) ||
            wanted.contains(nameOf(m)))
          m,
    ];
    final results = <Move, List<Result>>{
      for (final m in list) m: [for (final b in bodies) b.measure(m)],
    };
    final ranked = list.toList()
      ..sort((p, q) => results[q]![0].worst.compareTo(results[p]![0].worst));

    String band(Result r) => r.worst > bad
        ? 'bad'
        : r.worst >= clean
        ? 'mild'
        : 'clean';

    // ------------------------------------------------------------ printout
    for (final m in ranked) {
      final rs = results[m]!;
      final k = rs[0];
      // ignore: avoid_print
      print(
        '${nameOf(m).padRight(26)} kid ${cm(k.arms.depth)}/${cm(k.legs.depth)}'
        ' adults ${cm(math.max(rs[1].arms.depth, rs[2].arms.depth))}/'
        '${cm(math.max(rs[1].legs.depth, rs[2].legs.depth))}'
        '  ${k.main.pair} ${pc(k.main.frames, k.n)}'
        ' | Juno ${rs[1].main.pair} ${cm(rs[1].worst)}'
        ' | Kei ${rs[2].main.pair} ${cm(rs[2].worst)}',
      );
    }

    // ------------------------------------------------------------- report
    if (_report.isNotEmpty) {
      final w = StringBuffer()
        ..writeln('# Self-clipping of every move on the kid body (Bo)')
        ..writeln()
        ..writeln(
          'Made by `tool/kid_clipping_test.dart` (re-run it after a fix:'
          ' `flutter test tool/kid_clipping_test.dart'
          ' --dart-define=REPORT=tool/KID_CLIPPING.md`, add'
          ' `--dart-define=OUT=<dir>` for the pictures). Every human move is'
          ' played at 60 frames a second on Bo (kid), Juno and Kei and'
          ' checked with the self-collision body of `tool/self_collision.dart`'
          ' (capsules a little inside the surface, upper arms included).',
        )
        ..writeln()
        ..writeln(
          '- **Arms**: a forearm, upper arm, elbow or hand inside the torso'
          ' (hips / belly / chest), the head, a thigh or the other arm.',
        )
        ..writeln('- **Legs**: a foot, shin or knee inside the other leg.')
        ..writeln(
          '- Depth: how far the parts overlap past what they already do'
          ' standing at rest (cm). Kid = Bo; adults = the worse of Juno and'
          ' Kei.',
        )
        ..writeln(
          '- Cycle: the share of the move\'s frames where the kid\'s worse'
          ' kind (arms or legs) is over ${cm(counts)} cm (for a move that'
          ' does not loop: of the whole move).',
        )
        ..writeln(
          '- Bands (kid\'s worst): **bad** over ${cm(bad)} cm (clearly'
          ' visible), **mild** ${cm(clean)}-${cm(bad)} cm, **clean** under'
          ' ${cm(clean)} cm.',
        )
        ..writeln(
          '- L / R are the character\'s own left and right. "at" is the'
          ' time (s) of the kid\'s worst frame.',
        )
        ..writeln(
          '- The bodies are the base presets (`bo`, `juno`, `kei`), the same'
          ' as the Character Creator\'s base designs; the Creator plays the'
          ' same moves (its copies in `apps/character_creator/lib/src/moves`).',
        )
        ..writeln(
          '- The parts sit a little inside the surface (the torso at 88%),'
          ' so the real overlap is 1-2 cm more than shown; and engine3d has'
          ' no depth buffer, so an arm half inside the torso can vanish'
          ' whole behind it. An arm crossing the other arm (the adults\''
          ' B-boy stance, clap) reads far less badly than an arm in the'
          ' body: one is simply drawn over the other.',
        )
        ..writeln(
          '- A chunky body touches its own sides standing: that resting'
          ' overlap is forgiven only where the parts meet the same way as at'
          ' rest (`restByDirection`), so a forearm pushed into the stomach'
          ' still counts.',
        )
        ..writeln();
      final counts0 = {'bad': 0, 'mild': 0, 'clean': 0};
      for (final m in ranked) {
        counts0[band(results[m]![0])] = counts0[band(results[m]![0])]! + 1;
      }
      w
        ..writeln(
          '**${ranked.length} moves: ${counts0['bad']} bad,'
          ' ${counts0['mild']} mild, ${counts0['clean']} clean.**',
        )
        ..writeln();
      for (final b in ['bad', 'mild', 'clean']) {
        final ms = [
          for (final m in ranked)
            if (band(results[m]![0]) == b) m,
        ];
        w
          ..writeln('## ${b[0].toUpperCase()}${b.substring(1)} (${ms.length})')
          ..writeln()
          ..writeln(
            '| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs'
            ' | Kid\'s worst parts | Cycle | at |',
          )
          ..writeln('|---|---|---|---|---|---|---|---|---|---|');
        for (final m in ms) {
          final rs = results[m]!;
          final k = rs[0];
          final aa = math.max(rs[1].arms.depth, rs[2].arms.depth);
          final al = math.max(rs[1].legs.depth, rs[2].legs.depth);
          final main = k.main;
          // The worst part pairs (up to three) of the kid's worse kind.
          final parts =
              (main.pairs.entries.where((e) => e.value > counts).toList()
                    ..sort((p, q) => q.value.compareTo(p.value)))
                  .take(3)
                  .map((e) => '${e.key} ${cm(e.value)}')
                  .join('; ');
          w.writeln(
            '| ${ranked.indexOf(m) + 1} | ${nameOf(m)}'
            '${danceOrder.contains(m.id) ? ' (`${m.id}`)' : ' (`${m.id}`)'}'
            ' | ${groupOf(m)} | ${cm(k.arms.depth)} | ${cm(k.legs.depth)}'
            ' | ${cm(aa)} | ${cm(al)}'
            ' | ${parts.isEmpty ? '-' : parts}'
            ' | ${pc(main.frames, k.n)}'
            ' | ${main.time.toStringAsFixed(2)} |',
          );
        }
        w.writeln();
      }
      File(_report).writeAsStringSync(w.toString());
    }

    // ------------------------------------------------------------ pictures
    if (_out.isNotEmpty) {
      Directory(_out).createSync(recursive: true);
      final font = FontLoader('Inter');
      final f = File('/usr/share/fonts/opentype/inter/Inter-Bold.otf');
      if (f.existsSync()) {
        font.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
      await font.load();
      final kid = bodies[0];
      final scene = Scene(
        sky: 0xFF7C8BAE,
        skyHorizon: 0xFFD6DAE6,
        fogColor: 0xFFD6DAE6,
        fogNear: 9,
        fogFar: 24,
        ambient: 0xFFB4B4B8,
      )..root.add(kid.b.root);
      final badOnes = [
        for (final m in ranked)
          if (band(results[m]![0]) == 'bad') m,
      ];
      for (final m in badOnes) {
        final r = results[m]![0];
        final views = [0.0, math.pi / 2, -math.pi / 2];
        final img = await _sheet(
          kid,
          scene,
          [for (final y in views) (m, r, y)],
          360,
          440,
        );
        await _png(img, '$_out/${_slug(nameOf(m))}.png');
      }
      // The worst 12: front, and the side the worst hit is on.
      final top = ranked.take(12).toList();
      final cells = <(Move, Result, double)>[];
      for (final m in top) {
        final r = results[m]![0];
        cells.add((m, r, 0));
        cells.add((m, r, _sideOf(kid, m, r)));
      }
      final img = await _sheet(kid, scene, cells, 260, 320, columns: 8);
      await _png(img, '$_out/overview.png');
    }
    for (final b in bodies) {
      b.b.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}

String _slug(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');

/// The side (camera yaw) the kid's worst hit in [m] is nearer.
double _sideOf(Body kid, Move m, Result r) {
  kid.pose(m, r.main.time);
  final w = jointWorlds(kid.b.root);
  final hits = kid.shape.check(w);
  if (hits.isEmpty || hits.first.at == null) return math.pi / 2;
  final hips = w['hips']!;
  final local = Matrix4.inverted(hips).transformed3(hits.first.at!);
  // The character's left is +x: the camera at +x looks from yaw pi/2.
  final yaw = math.atan2(
    hips.getRotation().transformed(Vector3(1, 0, 0)).x,
    hips.getRotation().transformed(Vector3(1, 0, 0)).z,
  );
  return local.x >= 0 ? yaw : yaw + math.pi;
}

Future<ui.Image> _sheet(
  Body kid,
  Scene scene,
  List<(Move, Result, double)> cells,
  int cw,
  int ch, {
  int? columns,
}) async {
  final cols = columns ?? cells.length;
  final rows = (cells.length / cols).ceil();
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  final renderer = Renderer();
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, cols * cw * 1.0, rows * ch * 1.0),
    ui.Paint()..color = const ui.Color(0xFF20232C),
  );
  for (final (i, (m, r, yaw)) in cells.indexed) {
    final x = (i % cols) * cw * 1.0, y = (i ~/ cols) * ch * 1.0;
    kid.pose(m, r.main.time);
    final w = jointWorlds(kid.b.root);
    final hips = w['hips']!.getTranslation();
    final rig = OrbitRig(
      target: Vector3(hips.x, kid.spec.height * 0.52, hips.z),
      distance: 2.5,
      yaw: yaw,
      pitch: -0.08,
    )..update(0);
    final cam = rig.camera..fov = 30;
    const top = 44.0;
    final size = ui.Size(cw * 1.0, ch - top);
    canvas.save();
    canvas.translate(x, y + top);
    canvas.clipRect(ui.Offset.zero & size);
    renderer.paint(
      canvas,
      size,
      scene,
      cam,
      const RenderOptions(lowRes: 0, wobble: false),
    );
    // Rings where parts meet (more than [counts]), bigger for deeper.
    final view = cam.view;
    final t = math.tan(cam.fov * math.pi / 360);
    for (final h in kid.shape.check(w, over: counts)) {
      final at = h.at;
      if (at == null) continue;
      final p = view.transformed3(at);
      if (p.z > -0.05) continue;
      final sx = size.width / 2 + p.x / -p.z / t * size.height / 2;
      final sy = size.height / 2 - p.y / -p.z / t * size.height / 2;
      canvas.drawCircle(
        ui.Offset(sx, sy),
        4 + h.depth * 150,
        ui.Paint()
          ..color = h.depth > bad
              ? const ui.Color(0xFFFF2A2A)
              : const ui.Color(0xFFFFB020)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
    final view0 = yaw.abs() < 0.01
        ? 'front'
        : (math.sin(yaw) > 0 ? 'left side' : 'right side');
    _text(
      canvas,
      '${nameOf(m)} · ${cm(r.worst)} cm · $view0',
      x + 6,
      y + 4,
      cw - 12,
      13,
      0xFFFFFFFF,
    );
    // The deepest pairs in this frame.
    final seen = <String>{};
    final lines = <String>[];
    for (final h in kid.shape.check(w, over: counts)) {
      final p = '${kid.partName(h.a)} in ${kid.partName(h.b)}';
      if (seen.add(p) && lines.length < 3) lines.add('$p ${cm(h.depth)}');
    }
    _text(
      canvas,
      '@${r.main.time.toStringAsFixed(2)}s  ${lines.join(' · ')}',
      x + 6,
      y + 23,
      cw - 12,
      10,
      0xFFFFC870,
    );
  }
  return rec.endRecording().toImage(cols * cw, rows * ch);
}

void _text(
  ui.Canvas canvas,
  String s,
  double x,
  double y,
  double w,
  double size,
  int color,
) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size, maxLines: 1),
        )
        ..pushStyle(ui.TextStyle(color: ui.Color(color)))
        ..addText(s);
  final p = pb.build()..layout(ui.ParagraphConstraints(width: w));
  canvas.drawParagraph(p, ui.Offset(x, y));
}

Future<void> _png(ui.Image img, String path) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
  img.dispose();
}
