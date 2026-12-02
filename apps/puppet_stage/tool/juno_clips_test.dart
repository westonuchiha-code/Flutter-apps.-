// Juno's animation clips: each rendered offscreen with engine3d (PS1 look)
// on a plain stage, written as an animated GIF plus a contact sheet PNG,
// with checks on the motion (the floor, planted feet).
//
//   flutter test tool/juno_clips_test.dart --dart-define=OUT=/some/dir
//   (--dart-define=ONLY=01,05 for some clips; SHEETS_ONLY=true skips GIFs)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves_dance.dart';
import 'package:puppet_stage/src/moves_more.dart' show jumpTimings;
import 'package:puppet_stage/src/moves.dart';

import 'gif_writer.dart';

/// One move (or part of one) in a clip. It fades in over [fade] seconds
/// while the one before keeps going.
class Seg {
  const Seg(
    this.move,
    this.length, {
    this.rate = 1,
    this.from = 0,
    this.fade = 0.3,
  });
  final String move;
  final double length, rate, from, fade;
}

class ClipSpec {
  const ClipSpec(
    this.file,
    this.segs, {
    this.delay = 3,
    this.size = 480,
    this.treadmill = false,
    this.yaw = 0.0,
    this.orbit = 0.0,
    this.sway = 0.0,
    this.target = const [0.0, 0.82, 0.0],
    this.distance = 3.7,
    this.pitch = -0.08,
    this.faces = const [(0.0, FacetFace.neutral)],
    this.loops = true,
    this.lookAt = false,
    this.follow = false,
    this.window,
    this.ref,
    this.shadow = const [0.34, 0.24],
  });
  final String file;
  final List<Seg> segs;

  /// Hundredths of a second per frame.
  final int delay;
  final int size;

  /// The floor slides back at the speed her planted foot moves.
  final bool treadmill;
  final double yaw, orbit, sway;
  final List<double> target;
  final double distance, pitch;

  /// The face from each time on (blinks come on top).
  final List<(double, FacetFace)> faces;
  final bool loops;

  /// Her head follows the camera round (a character select screen).
  final bool lookAt;

  /// The camera travels with her (jumps forward).
  final bool follow;

  /// The part of the clip the contact sheet shows (start, end).
  final List<double>? window;

  /// A reference picture (labelled frame strips, 8 fps) to compare against.
  final String? ref;
  final List<double> shadow;

  double get total {
    var end = 0.0;
    for (final (i, s) in segs.indexed) {
      final start = i == 0 ? 0.0 : end - s.fade;
      end = start + s.length;
    }
    return end;
  }
}

const clips = <ClipSpec>[
  ClipSpec(
    '01_walk',
    [Seg('walk', 4.0)],
    treadmill: true,
    yaw: 0.55,
    faces: [(0.0, FacetFace.smile)],
  ),
  ClipSpec(
    '02_run',
    [Seg('run', 3.72)],
    treadmill: true,
    yaw: 0.6,
    distance: 4.2,
    faces: [(0.0, FacetFace.smile)],
  ),
  ClipSpec(
    '03_jump',
    [
      Seg('idle', 0.6),
      Seg('jump', 1.1),
      Seg('idle', 0.5),
      Seg('jump', 1.1),
      Seg('idle', 0.5),
      Seg('jump', 1.1),
      Seg('idle', 0.9),
    ],
    yaw: 0.4,
    distance: 4.4,
    target: [0, 0.95, 0],
    faces: [
      (0.0, FacetFace.smile),
      (0.75, FacetFace.excited),
      (1.0, FacetFace.smile),
      (2.35, FacetFace.excited),
      (2.6, FacetFace.smile),
      (3.95, FacetFace.laughing),
      (4.5, FacetFace.smile),
    ],
  ),
  ClipSpec(
    '04_idle',
    [Seg('idle', 4.8)],
    yaw: 0.35,
    distance: 3.2,
    target: [0, 0.8, 0],
  ),
  ClipSpec(
    '05_long_idle',
    [Seg('idleLong', 14.0)],
    faces: [
      (0.0, FacetFace.neutral),
      (3.0, FacetFace.thinking),
      (5.0, FacetFace.neutral),
      (8.4, FacetFace.smirk),
      (10.5, FacetFace.sleepy),
      (13.0, FacetFace.neutral),
    ],
    delay: 4,
    yaw: 0.3,
    distance: 3.2,
    target: [0, 0.8, 0],
  ),
  ClipSpec(
    '06_dance_short',
    [Seg('roboCop', 2.4), Seg('runningMan', 1.8, fade: 0.25)],
    delay: 3,
    sway: 0.7,
    distance: 3.6,
    faces: [(0.0, FacetFace.smile)],
  ),
  ClipSpec(
    '07_dance_long',
    [
      Seg('runningMan', 2.4),
      Seg('rogerRabbit', 2.4, fade: 0.3),
      Seg('flyGirls', 2.4, fade: 0.3),
      Seg('bizMarkie', 2.4, fade: 0.3),
      Seg('roboCop', 2.4, fade: 0.3),
      Seg('wop', 2.4, fade: 0.3),
      Seg('oldSchoolShake', 2.4, fade: 0.3),
    ],
    delay: 5,
    size: 400,
    orbit: 0.4189,
    distance: 3.6,
    faces: [(0.0, FacetFace.smile)],
  ),
  ClipSpec(
    '08_fidget',
    [Seg('fidget', 9.0)],
    faces: [
      (0.0, FacetFace.worried),
      (2.0, FacetFace.embarrassed),
      (4.5, FacetFace.worried),
    ],
    delay: 4,
    yaw: 0.3,
    distance: 3.2,
    target: [0, 0.8, 0],
  ),
  ClipSpec(
    '09_pushups',
    [Seg('pushUp', 12.6)],
    faces: [
      (0.0, FacetFace.neutral),
      (2.0, FacetFace.determined),
      (13.0, FacetFace.laughing),
    ],
    delay: 4,
    yaw: 1.2,
    distance: 4.4,
    target: [0, 0.5, -0.25],
    shadow: [0.9, 0.3],
    loops: false,
  ),
  ClipSpec(
    '10_angry_fists',
    [Seg('angryFists', 2.4, fade: 0.3), Seg('angryFists', 2.4)],
    yaw: 0.2,
    distance: 3.9,
    target: [0, 0.9, 0],
    faces: [(0.0, FacetFace.angry)],
  ),
  ClipSpec(
    '11_sad_kneel',
    [Seg('sadKneel', 13.55)],
    faces: [
      (0.0, FacetFace.neutral),
      (0.8, FacetFace.sad),
      (3.0, FacetFace.crying),
      (5.9, FacetFace.sad),
      (7.2, FacetFace.crying),
    ],
    delay: 4,
    yaw: 1.0,
    pitch: -0.03,
    distance: 3.6,
    target: [0, 0.72, -0.1],
    loops: false,
  ),
  ClipSpec(
    '03b_jump_big',
    [
      Seg('idle', 0.7),
      Seg('jumpBig', 2.45),
      Seg('idle', 0.4),
      Seg('jumpBig', 2.45, fade: 0.2),
      Seg('idle', 1.0),
    ],
    faces: [
      (0.0, FacetFace.determined),
      (1.15, FacetFace.excited),
      (2.5, FacetFace.smile),
      (3.2, FacetFace.determined),
      (3.8, FacetFace.excited),
      (5.2, FacetFace.smile),
    ],
    yaw: 0.5,
    distance: 5.8,
    target: [0, 1.1, 0],
    window: [0.2, 3.2],
    shadow: [0.5, 0.34],
  ),
  ClipSpec(
    '03c_jump_big_forward',
    [
      Seg('idle', 0.6),
      Seg('jumpBigForward', 2.3),
      Seg('idle', 0.2),
      Seg('jumpBigForward', 2.3, fade: 0.1),
      Seg('idle', 0.9),
    ],
    faces: [
      (0.0, FacetFace.determined),
      (1.0, FacetFace.excited),
      (2.2, FacetFace.smile),
      (3.0, FacetFace.excited),
      (4.2, FacetFace.smile),
    ],
    yaw: 1.15,
    distance: 5.2,
    target: [0, 0.95, 0.9],
    follow: true,
    window: [0.4, 3.0],
    shadow: [0.5, 0.34],
  ),
  ClipSpec(
    '12_select_idle',
    [Seg('selectIdle', 10.0)],
    faces: [
      (0.0, FacetFace.smile),
      (2.2, FacetFace.smirk),
      (3.8, FacetFace.smile),
      (4.05, FacetFace.winkLeft),
      (4.4, FacetFace.smile),
      (6.5, FacetFace.smirk),
      (8.6, FacetFace.smile),
      (8.85, FacetFace.winkRight),
      (9.2, FacetFace.smile),
    ],
    delay: 4,
    orbit: 2 * math.pi / 10,
    distance: 3.5,
    target: [0, 0.85, 0],
    lookAt: true,
  ),
];

const refDir =
    '/tmp/claude-0/-home-user/3fce3537-3e16-5f69-b391-f9530f050ea4/scratchpad/dance_ref';
const refNames = [
  '01_running_man',
  '02_roger_rabbit',
  '03_tom_and_jerry',
  '04_fly_girls',
  '05_biz_markie',
  '06_robocop',
  '07_rooftop',
  '08_wop',
  '09_baseball_bat',
  '10_house_party',
  '11_creep',
  '12_bart_simpson',
  '13_cabbage_patch',
  '14_fila',
  '15_new_school_shake',
  '16_old_school_shake',
];

/// Each hip hop step on its own: three cycles, front on, with its
/// reference strip to compare against.
final danceClips = <ClipSpec>[
  for (final (i, m) in danceMoves.indexed)
    ClipSpec(
      'd${refNames[i]}',
      [Seg(m.id, m.duration * math.max(2, (3.6 / m.duration).round()))],
      yaw: 0.12,
      distance: 3.5,
      target: const [0, 0.8, 0],
      faces: const [(0.0, FacetFace.smile)],
      ref: '$refDir/${refNames[i]}.png',
    ),
];

// ------------------------------------------------------------------ stage

Mesh _quads(List<(double, double)> cells, double size) {
  final b = MeshBuilder();
  for (final (x, z) in cells) {
    final a = b.vertex(x, 0, z, 0, 1, 0, 0, 0);
    b.vertex(x + size, 0, z, 0, 1, 0, 1, 0);
    b.vertex(x + size, 0, z + size, 0, 1, 0, 1, 1);
    b.vertex(x, 0, z + size, 0, 1, 0, 0, 1);
    b.triangle(a, a + 2, a + 1);
    b.triangle(a, a + 3, a + 2);
  }
  return b.build();
}

Mesh _disc(double rx, double rz, [int n = 20]) {
  final b = MeshBuilder();
  final c = b.vertex(0, 0, 0, 0, 1, 0, 0, 0);
  for (var i = 0; i <= n; i++) {
    final a = 2 * math.pi * i / n;
    b.vertex(math.cos(a) * rx, 0, -math.sin(a) * rz, 0, 1, 0, 0, 0);
  }
  for (var i = 0; i < n; i++) {
    b.triangle(c, c + 2 + i, c + 1 + i);
  }
  return b.build();
}

class Stage {
  Stage(this.spec, this.actor) {
    scene = Scene(
      sky: 0xFF7C8BAE,
      skyHorizon: 0xFFD6DAE6,
      fogColor: 0xFFD6DAE6,
      fogNear: 9,
      fogFar: 24,
      ambient: 0xFFB4B4B8,
    );
    scene.root.add(
      Node(
        mesh: _disc(60, 60, 24),
        material: Surface(color: 0xFFC4CAD8, lit: false),
        position: Vector3(0, -0.002, 0),
        layer: -2,
      ),
    );
    final dark = <(double, double)>[];
    for (var i = -14; i < 14; i++) {
      for (var j = -14; j < 14; j++) {
        if ((i + j).isEven) dark.add((i.toDouble(), j.toDouble()));
      }
    }
    tiles = scene.root.add(
      Node(
        mesh: _quads(dark, 1),
        material: Surface(color: 0xFFAEB6C8, lit: false),
        layer: -1,
      ),
    );
    shadow = scene.root.add(
      Node(
        mesh: _disc(spec.shadow[0], spec.shadow[1]),
        material: Surface(color: 0xFF8A93A8, lit: false),
        position: Vector3(0, 0.004, 0),
        depthBias: -3,
      ),
    );
    scene.root.add(actor);
  }
  final ClipSpec spec;
  final Node actor;
  late final Scene scene;
  late final Node tiles, shadow;

  double yawAt(double t) =>
      spec.yaw +
      spec.orbit * t +
      spec.sway * math.sin(2 * math.pi * t / spec.total);

  Camera camera(double t, [double followZ = 0]) {
    final rig = OrbitRig(
      target: Vector3(
        spec.target[0],
        spec.target[1],
        spec.target[2] + (spec.follow ? followZ : 0),
      ),
      distance: spec.distance,
      yaw: yawAt(t),
      pitch: spec.pitch,
    )..update(0);
    rig.camera.fov = 32;
    return rig.camera;
  }
}

// ----------------------------------------------------------------- poses

typedef Snap = Map<String, (Quaternion, Vector3)>;

Snap _snap(Character c, AnimationClip clip, double t) {
  restPose(c);
  clip.apply(t);
  return {
    for (final e in c.joints.entries)
      e.key: (Quaternion.copy(e.value.rotation), e.value.position.clone()),
  };
}

void _setSnap(Character c, Snap a, [Snap? b, double w = 0]) {
  for (final e in a.entries) {
    final n = c.joints[e.key]!;
    final o = b?[e.key];
    if (o == null || w <= 0) {
      n.rotation = Quaternion.copy(e.value.$1);
      n.position = e.value.$2.clone();
    } else {
      n.rotation = slerp(e.value.$1, o.$1, w);
      n.position = e.value.$2 + (o.$2 - e.value.$2) * w;
    }
  }
}

double _smooth(double x) => x * x * (3 - 2 * x);

/// Poses [c] for the clip at [t] seconds.
void poseAt(Character c, Map<String, AnimationClip> cl, ClipSpec s, double t) {
  var start = 0.0;
  final starts = <double>[];
  var end = 0.0;
  for (final (i, g) in s.segs.indexed) {
    start = i == 0 ? 0.0 : end - g.fade;
    starts.add(start);
    end = start + g.length;
  }
  var i = 0;
  for (var k = 0; k < s.segs.length; k++) {
    if (t >= starts[k]) i = k;
  }
  Snap sample(int k) {
    final g = s.segs[k];
    return _snap(c, cl[g.move]!, g.from + (t - starts[k]) * g.rate);
  }

  final cur = sample(i);
  if (i > 0) {
    final f = s.segs[i].fade;
    final local = t - starts[i];
    if (local < f) {
      _setSnap(c, sample(i - 1), cur, _smooth(local / f));
      return;
    }
  }
  _setSnap(c, cur);
}

/// How far forward a game would have moved her by [t]: each jump with a
/// travel distance carries her along between its take-off and landing.
double rootZ(ClipSpec s, double t) {
  var z = 0.0;
  var end = 0.0;
  for (final (i, g) in s.segs.indexed) {
    final start = i == 0 ? 0.0 : end - g.fade;
    end = start + g.length;
    final jt = jumpTimings[g.move];
    if (jt == null || jt.distance == 0) continue;
    z += jt.distance * jt.travelAt((t - start) * g.rate);
  }
  return z;
}

// ----------------------------------------------------------------- checks

class Frame {
  Frame(this.joints, this.minY, this.minAt);
  final Map<String, Vector3> joints;
  final double minY;
  final String minAt;
}

Frame measure(FacetCharacter b) {
  updateSkins(b.root);
  final j = <String, Vector3>{};
  b.root.visit(Matrix4.identity(), (n, w) {
    if (n.name.isNotEmpty && n.mesh == null) j[n.name] = w.getTranslation();
  });
  var minY = 9.0;
  var at = '';
  for (final n in b.root.children) {
    final m = n.mesh;
    if (m == null || n.skin == null) continue;
    for (var v = 0; v < m.vertexCount; v++) {
      final y = m.positions[v * 3 + 1];
      if (y < minY) {
        minY = y;
        at = '${n.name}@${m.positions[v * 3 + 2].toStringAsFixed(2)}';
      }
    }
  }
  return Frame(j, minY, at);
}

// ------------------------------------------------------------------- main

Future<Uint8List> _grab(ui.Picture p, int size) async {
  final img = await p.toImage(size, size);
  final d = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  img.dispose();
  return d!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment(
    'OUT',
    defaultValue: '/tmp/claude-0/-home-user/3fce3537-3e16-5f69-b391-f9530f050ea4/scratchpad/juno_clips_v2',
  );
  const only = String.fromEnvironment('ONLY');
  const sheetsOnly = bool.fromEnvironment('SHEETS_ONLY');

  const set = String.fromEnvironment('SET');
  for (final spec in set == 'dances' ? danceClips : clips) {
    if (only.isNotEmpty &&
        !only.split(',').any((o) => spec.file.startsWith(o))) {
      continue;
    }
    test(spec.file, () async {
      Directory(out).createSync(recursive: true);
      final b = await buildFacet(juno);
      final c = Character(
        'human',
        b.root,
        b.joints,
        b.rest,
        b.hipsY,
        liftRef: FacetCharacter.liftRef,
      );
      final cl = clipsFor(c);
      for (final s in spec.segs) {
        expect(cl.containsKey(s.move), isTrue, reason: s.move);
      }
      final stage = Stage(spec, b.root);
      final r = Renderer();
      const opts = RenderOptions();
      final dt = spec.delay / 100;
      final n = (spec.total / dt).round();

      // Pass 1: poses, floor and foot checks.
      final frames = <Frame>[];
      for (var k = 0; k < n; k++) {
        poseAt(c, cl, spec, k * dt);
        frames.add(measure(b));
      }
      var worst = 9.0;
      var worstK = 0;
      for (final (k, f) in frames.indexed) {
        if (f.minY < worst) {
          worst = f.minY;
          worstK = k;
        }
      }
      // Planted feet: the ankle is low; how fast does it move over the floor?
      // Where it digs into the floor.
      var runStart = -1;
      for (var k = 0; k <= n; k++) {
        final low = k < n && frames[k].minY < -0.012;
        if (low && runStart < 0) runStart = k;
        if (!low && runStart >= 0) {
          var m = 9.0;
          var mq = runStart;
          for (var q = runStart; q < k; q++) {
            if (frames[q].minY < m) {
              m = frames[q].minY;
              mq = q;
            }
          }
          final j = frames[mq].joints;
          String yz(String n) =>
              '$n(y ${j[n]!.y.toStringAsFixed(2)} z ${j[n]!.z.toStringAsFixed(2)})';
          // ignore: avoid_print
          print(
            '  below floor ${(runStart * dt).toStringAsFixed(2)}s-'
            '${(k * dt).toStringAsFixed(2)}s, down to ${m.toStringAsFixed(3)} at '
            '${frames[mq].minAt} ${yz('handL')} ${yz('footL')} ${yz('hips')}',
          );
          runStart = -1;
        }
      }
      var speed = 0.0;
      var count = 0;
      final planted = <double>[];
      final lowAnkle = {
        for (final foot in ['footL', 'footR'])
          foot: frames.map((f) => f.joints[foot]!.y).reduce(math.min),
      };
      for (final foot in ['footL', 'footR']) {
        for (var k = 1; k < n; k++) {
          final a = frames[k - 1].joints[foot]!, p = frames[k].joints[foot]!;
          if (math.max(a.y, p.y) > lowAnkle[foot]! + 0.012) continue;
          final v = (p.z - a.z) / dt;
          final h = math.sqrt(math.pow(p.x - a.x, 2) + math.pow(p.y - a.y, 2));
          planted.add(spec.treadmill ? -v : (math.sqrt(v * v) + h / dt));
        }
      }
      if (planted.isNotEmpty) {
        for (final v in planted) {
          speed += v;
          count++;
        }
        speed /= count;
      }
      var spread = 0.0;
      for (final v in planted) {
        spread = math.max(spread, (v - speed).abs());
      }
      final hips = [for (final f in frames) f.joints['hips']!.y];
      // ignore: avoid_print
      print(
        '${spec.file}: frames $n, lowest vertex ${worst.toStringAsFixed(3)}'
        ' at frame $worstK (${frames[worstK].minAt}), planted-foot speed '
        '${speed.toStringAsFixed(2)} m/s (max deviation '
        '${spread.toStringAsFixed(2)}, $count samples), hips y '
        '${hips.reduce(math.min).toStringAsFixed(2)}..'
        '${hips.reduce(math.max).toStringAsFixed(2)}',
      );
      final floorSpeed = spec.treadmill ? speed : 0.0;

      // Pass 2: render.
      final size = spec.size;
      final rgba = <Uint8List>[];
      final sheetFrames = <int>[];
      const cols = 4;
      final sheetN = spec.total > 8 || spec.window != null ? 12 : 8;
      final w0 = spec.window?[0] ?? 0.0, w1 = spec.window?[1] ?? spec.total;
      for (var q = 0; q < sheetN; q++) {
        final tt = w0 + (w1 - w0) * q / sheetN;
        sheetFrames.add((tt / dt).floor().clamp(0, n - 1));
      }
      for (var k = 0; k < n; k++) {
        final t = k * dt;
        poseAt(c, cl, spec, t);
        final h = frames[k].joints['hips']!.y;
        // Small dips (a soft knee, a toe tip) are lifted out of the floor.
        final dip = frames[k].minY;
        final rz = rootZ(spec, t);
        b.root.position = Vector3(0, dip < 0 && dip > -0.26 ? -dip : 0, rz);
        stage.shadow.position = Vector3(0, 0.004, rz);
        if (spec.lookAt) {
          // Her head turns to follow the camera round, up to a point.
          var ay = stage.yawAt(t) % (2 * math.pi);
          if (ay > math.pi) ay -= 2 * math.pi;
          final fade = 1 - _smooth(((ay.abs() - 1.1) / 1.0).clamp(0.0, 1.0));
          final d = ay * fade * 0.9;
          for (final (name, share) in [('neck', 0.45), ('head', 0.55)]) {
            final nd = c.joints[name]!;
            nd.rotation = euler(0, d * share * 180 / math.pi, 0) * nd.rotation;
          }
        }
        var base = spec.faces.first.$2;
        for (final (ft, f) in spec.faces) {
          if (t >= ft) base = f;
        }
        b.setFace(b.faceAt(t, base: base));
        if (spec.treadmill) {
          stage.tiles.position = Vector3(0, 0, -((floorSpeed * t) % 2) + 0);
        }
        final grow = math.max(0.55, 1 - (h - 0.865).clamp(0, 1) * 0.5);
        stage.shadow.scale = Vector3(grow, 1, grow);
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec);
        r.paint(
          canvas,
          ui.Size(size.toDouble(), size.toDouble()),
          stage.scene,
          stage.camera(t, rz),
          opts,
        );
        rgba.add(await _grab(rec.endRecording(), size));
        r.clearCache();
      }

      // Contact sheet.
      final cell = 240;
      final rows = (sheetN / cols).ceil();
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      for (final (q, k) in sheetFrames.indexed) {
        final img = await imageFromArgb(
          Uint32List.fromList([
            for (var i = 0; i < size * size; i++)
              0xFF000000 |
                  (rgba[k][i * 4] << 16) |
                  (rgba[k][i * 4 + 1] << 8) |
                  rgba[k][i * 4 + 2],
          ]),
          size,
          size,
        );
        canvas.drawImageRect(
          img,
          ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
          ui.Rect.fromLTWH(
            (q % cols) * cell.toDouble(),
            (q ~/ cols) * cell.toDouble(),
            cell.toDouble(),
            cell.toDouble(),
          ),
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        );
        img.dispose();
      }
      final sheet = await rec.endRecording().toImage(cols * cell, rows * cell);
      File('$out/${spec.file}_sheet.png').writeAsBytesSync(
        (await sheet.toByteData(format: ui.ImageByteFormat.png))!.buffer
            .asUint8List(),
      );

      if (spec.ref != null) {
        // Reference frames (8 fps, 16 of them) over Juno's at the same times.
        const cw = 200.0;
        final bytes = File(spec.ref!).readAsBytesSync();
        final codec = await ui.instantiateImageCodec(bytes);
        final ref = (await codec.getNextFrame()).image;
        final crec = ui.PictureRecorder();
        final cc = ui.Canvas(crec);
        cc.drawRect(
          const ui.Rect.fromLTWH(0, 0, cw * 8, cw * 4),
          ui.Paint()..color = const ui.Color(0xFF202028),
        );
        final cellRef = ref.width / 8;
        for (var q = 0; q < 16; q++) {
          cc.drawImageRect(
            ref,
            ui.Rect.fromLTWH(
              (q % 8) * cellRef,
              (q ~/ 8) * cellRef,
              cellRef,
              cellRef,
            ),
            ui.Rect.fromLTWH((q % 8) * cw, (q ~/ 8) * cw, cw, cw),
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
          final k = math.min(n - 1, (q * 0.125 / dt).round());
          final img = await imageFromArgb(
            Uint32List.fromList([
              for (var i = 0; i < size * size; i++)
                0xFF000000 |
                    (rgba[k][i * 4] << 16) |
                    (rgba[k][i * 4 + 1] << 8) |
                    rgba[k][i * 4 + 2],
            ]),
            size,
            size,
          );
          cc.drawImageRect(
            img,
            ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
            ui.Rect.fromLTWH((q % 8) * cw, (2 + q ~/ 8) * cw, cw, cw),
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
          img.dispose();
        }
        final cimg = await crec.endRecording().toImage(
          (cw * 8).round(),
          (cw * 4).round(),
        );
        File('$out/${spec.file}_compare.png').writeAsBytesSync(
          (await cimg.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
      }

      if (!sheetsOnly) {
        final samples = [
          for (var q = 0; q < 10; q++) rgba[(q * n / 10).floor()],
        ];
        final pal = GifPalette(samples, size, size);
        final idx = [for (final f in rgba) pal.map(f, size, size)];
        final gif = writeGif(
          idx,
          size,
          size,
          pal,
          spec.delay,
          lastDelay: spec.loops ? null : 150,
        );
        File('$out/${spec.file}.gif').writeAsBytesSync(gif);
        // ignore: avoid_print
        print(
          '${spec.file}.gif: ${(gif.length / 1048576).toStringAsFixed(2)} MB',
        );
      }
      b.dispose();
    }, timeout: const Timeout(Duration(minutes: 30)));
  }
}
