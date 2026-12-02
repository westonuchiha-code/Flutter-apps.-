// Approval sheets for character_kit's base set (package:character_kit/
// facet.dart): per character a turnaround (front, 3/4, side, back), the
// face close up in every expression, PS1 beside clean, the bare facets
// with their edges, Puppet Stage moves mid-action (all unlit: the paint
// and the light baked into the facets, the default), and the same model
// lit by the scene instead. A third sheet (<name>_faces.png) is every
// face: the emotions and the lip-sync mouths on the model, and the PS1
// face pictures themselves. A fourth (<name>_moods.png) is the emotion
// system: the 50 moods, blends between faces and lip sync over a mood. A second sheet (<name>_detail.png) has the head
// from the side and back, the legs close up and the deep bends.
//
//   flutter test tool/base_set_sheet_test.dart --dart-define=OUT=/some/dir
//   (ONLY=Juno for one; also writes each character's texture pages)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, moveById, restPose;

const cellW = 320.0, cellH = 440.0, headerH = 44.0;
const grey = 0xFF8C8C90;

/// The four faces the main sheet shows (the rest are on the faces sheet).
const _baseFaces = [
  FacetFace.neutral,
  FacetFace.smile,
  FacetFace.blink,
  FacetFace.talk,
];

const posesFor = {
  'Juno': [('shimmy', 0.2), ('cheer', 0.25), ('walk', 0.0)],
  'Kei': [('rapMic', 0.3), ('run', 0.1), ('stance', 0.5)],
  'Bo': [('twoStep', 0.6), ('kick', 0.4), ('crouch', 0.5)],
};

/// The deep bends every character is checked in (the detail sheet).
const bendPoses = [
  ('rapMic', 0.3, -30.0),
  ('cheer', 0.25, 30.0),
  ('crouch', 0.9, 60.0),
  ('kick', 0.4, 70.0),
  ('kneel', 0.9, 60.0),
  ('sit', 0.9, 60.0),
];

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
  double size = 14,
  int color = 0xFFF2F2F4,
  bool bold = false,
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
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 900));
  c.drawParagraph(p, ui.Offset(x, y));
}

Scene _stage(Node actor) {
  final scene = Scene(
    sky: grey,
    ambient: 0xFFB4B4B8,
    sunDirection: Vector3(0.45, -0.6, -0.66),
    sunColor: 0xFF5C5A54,
    fogNear: 50,
    fogFar: 90,
  );
  scene.root.add(
    Node(
      mesh: _disc(0.36, 0.26),
      material: Surface(color: 0xFF76767A, lit: false),
      position: Vector3(0, 0.002, 0),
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

Camera _camera(Vector3 target, double distance, double fov, double lift) =>
    Camera(
      position: target + Vector3(0, lift, distance),
      pitch: -math.atan2(lift, distance),
      fov: fov,
    );

void _cell(
  ui.Canvas canvas,
  Renderer r,
  Node actor,
  double x,
  double y,
  Vector3 target,
  double distance,
  RenderOptions o, {
  double lift = 0,
  double fov = 30,
  double w = cellW,
  double h = cellH,
}) {
  canvas.save();
  canvas.translate(x, y);
  canvas.clipRect(ui.Rect.fromLTWH(0, 0, w, h));
  r.paint(
    canvas,
    ui.Size(w, h),
    _stage(actor),
    _camera(target, distance, fov, lift),
    o,
  );
  canvas.restore();
  r.clearCache();
}

/// The bare model: every facet in flat grey with its edges drawn, far to
/// near (like the renderer).
void _wire(
  ui.Canvas canvas,
  Node actor,
  double x,
  double y,
  Vector3 target,
  double distance, {
  double lift = 0,
  double fov = 30,
}) {
  updateSkins(actor);
  final cam = _camera(target, distance, fov, lift);
  final f = 1 / math.tan(fov * math.pi / 360);
  final tris = <(double, List<ui.Offset>, double)>[];
  actor.visit(Matrix4.identity(), (n, world) {
    final m = n.mesh;
    if (m == null) return;
    final mv = cam.view * world;
    for (var t = 0; t < m.triangleCount; t++) {
      final pts = <Vector3>[];
      for (var k = 0; k < 3; k++) {
        final i = m.indices[t * 3 + k];
        pts.add(
          mv.transformed3(
            Vector3(
              m.positions[i * 3],
              m.positions[i * 3 + 1],
              m.positions[i * 3 + 2],
            ),
          ),
        );
      }
      final nrm = (pts[1] - pts[0]).cross(pts[2] - pts[0])..normalize();
      final hair = n.name == 'skin:hair';
      if (nrm.z <= 0 && !hair) continue;
      final shade =
          0.5 + 0.5 * nrm.dot(Vector3(0.3, 0.5, 0.8).normalized()).abs();
      tris.add((
        (pts[0].z + pts[1].z + pts[2].z) / 3 + n.depthBias,
        [
          for (final p in pts)
            ui.Offset(
              cellW / 2 + p.x * f / -p.z * cellH / 2,
              cellH / 2 - p.y * f / -p.z * cellH / 2,
            ),
        ],
        shade,
      ));
    }
  });
  tris.sort((a, b) => a.$1.compareTo(b.$1));
  canvas.save();
  canvas.translate(x, y);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, cellW, cellH),
    ui.Paint()..color = const ui.Color(0xFF2A2A2E),
  );
  for (final (_, p, shade) in tris) {
    final path = ui.Path()..addPolygon(p, true);
    final g = (60 + 150 * shade).round();
    canvas.drawPath(
      path,
      ui.Paint()..color = ui.Color.fromARGB(255, g, g, g + 6),
    );
    canvas.drawPath(
      path,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const ui.Color(0xFF16161A),
    );
  }
  canvas.restore();
}

Character _puppet(FacetCharacter b) => Character(
  'human',
  b.root,
  b.joints,
  b.rest,
  b.hipsY,
  liftRef: FacetCharacter.liftRef,
);

void _turn(FacetCharacter c, double degrees) => c.root.rotation =
    Quaternion.axisAngle(Vector3(0, 1, 0), degrees * math.pi / 180);

/// The stance models are shown in: arms out a little, feet apart.
void _aPose(FacetCharacter c) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  c.joints['lowerArmL']!.rotation = euler(-8, 0, 0);
  c.joints['lowerArmR']!.rotation = euler(-8, 0, 0);
}

Future<void> _savePage(Uint32List argb, int size, String path, int up) async {
  final img = await imageFromArgb(argb, size, size);
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawImageRect(
    img,
    ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    ui.Rect.fromLTWH(0, 0, size * up.toDouble(), size * up.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.none,
  );
  final out = await rec.endRecording().toImage(size * up, size * up);
  final png = await out.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// Every face: on the clean model close up, with the PS1 pictures (as
/// painted, 64 texels square) along the bottom.
Future<void> _faces(
  FacetSpec spec,
  FacetCharacter clean,
  FacetCharacter ps1,
  Renderer r,
  RenderOptions cleanO,
  String path,
) async {
  const cols = 7, cw = 228.0, ch = 236.0, tex = 96.0;
  final all = FacetFace.values;
  final rows = (all.length / cols).ceil();
  final texRows = (all.length / 14).ceil();
  const w = cols * cw;
  final h = headerH + rows * ch + 30 + texRows * (tex + 16) + 10;
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()..color = const ui.Color(grey),
  );
  final hh = spec.head.height;
  final headC = Vector3(0, spec.chinY + hh * 0.5, 0);
  clean.restPose();
  for (final (i, f) in all.indexed) {
    final x = (i % cols) * cw, y = headerH + (i ~/ cols) * ch;
    clean.setFace(f);
    _turn(clean, i.isEven ? 10 : -10);
    _cell(
      canvas,
      r,
      clean.root,
      x,
      y,
      headC,
      hh * 4.3,
      cleanO,
      lift: 0.02,
      fov: 24,
      w: cw,
      h: ch,
    );
    final kind = FacetFace.visemes.contains(f) && f != FacetFace.talk
        ? ' (lip sync)'
        : '';
    _text(canvas, '${f.name}$kind', x + 8, y + ch - 20, size: 12);
  }
  clean.setFace(FacetFace.neutral);
  final ty = headerH + rows * ch + 30;
  _text(canvas, 'PS1 face pictures (64², 15-bit)', 8, ty - 22, size: 12);
  final nearest = ui.Paint()..filterQuality = ui.FilterQuality.none;
  for (final (i, f) in all.indexed) {
    final img = await imageFromArgb(ps1.model.faces[f]!, 64, 64);
    canvas.drawImageRect(
      img,
      const ui.Rect.fromLTWH(0, 0, 64, 64),
      ui.Rect.fromLTWH(
        8 + (i % 14) * (tex + 16),
        ty + (i ~/ 14) * (tex + 16),
        tex,
        tex,
      ),
      nearest,
    );
  }
  _text(
    canvas,
    '${spec.name}: ${all.length} faces',
    12,
    10,
    size: 22,
    bold: true,
  );
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// The emotion system: every mood in the order of the wheel, the lip-sync
/// mouths over a mood, and blends (one face moving into another).
Future<void> _moods(
  FacetSpec spec,
  FacetCharacter clean,
  Renderer r,
  RenderOptions cleanO,
  String path,
) async {
  const cols = 10, cw = 176.0, ch = 190.0;
  final moods = Mood.values;
  final rows = (moods.length / cols).ceil();
  const w = cols * cw;
  final h = headerH + (rows + 3) * ch + 3 * 26;
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()..color = const ui.Color(grey),
  );
  final hh = spec.head.height;
  final headC = Vector3(0, spec.chinY + hh * 0.5, 0);
  clean.restPose();
  _turn(clean, 0);
  Future<void> cell(FaceState f, double x, double y, String name) async {
    await clean.setFaceState(f);
    _cell(
      canvas,
      r,
      clean.root,
      x,
      y,
      headC,
      hh * 4.1,
      cleanO,
      lift: 0.02,
      fov: 24,
      w: cw,
      h: ch,
    );
    canvas.drawRect(
      ui.Rect.fromLTWH(x, y + ch - 20, cw, 20),
      ui.Paint()..color = const ui.Color(0xB0303034),
    );
    _text(canvas, name, x + 6, y + ch - 18, size: 12);
  }

  for (final (i, m) in moods.indexed) {
    await cell(
      m.face,
      (i % cols) * cw,
      headerH + (i ~/ cols) * ch,
      '$i ${m.name}',
    );
  }
  var y = headerH + rows * ch + 4;
  void title(String t) {
    _text(canvas, t, 8, y, size: 13, bold: true);
    y += 22;
  }

  title('Blend: neutral into rage, 8 steps (FaceState.mood(Mood.rage, t))');
  for (var i = 0; i < 8; i++) {
    final t = i / 7;
    await cell(
      FaceState.mood(Mood.rage, t),
      i * cw,
      y,
      'rage ${(t * 100).round()}%',
    );
  }
  y += ch + 4;
  title(
    'Along the wheel (FaceState.onWheel): sadness to grief to crying; '
    'annoyance to anger to rage',
  );
  for (final (i, pos) in [
    for (final (a, n) in [(Mood.sadness, 5), (Mood.annoyance, 5)])
      for (var k = 0; k < n; k++)
        a.index + k * (a == Mood.sadness ? 0.5 : 0.75),
  ].indexed) {
    await cell(
      FaceState.onWheel(pos),
      i * cw,
      y,
      'wheel ${pos.toStringAsFixed(2)}',
    );
  }
  y += ch + 4;
  title(
    'Lip sync over a mood (state.withMouthOf): the five mouths on neutral, '
    'then on anger',
  );
  for (final (i, (base, v)) in [
    for (final base in [FaceState.neutral, Mood.anger.face])
      for (final v in FacetFace.visemes) (base, v),
  ].indexed) {
    await cell(base.withMouthOf(faceStateOf(v)), i * cw, y, v.name);
  }
  clean.setFace(FacetFace.neutral);
  _text(
    canvas,
    '${spec.name}: ${moods.length} moods',
    12,
    10,
    size: 22,
    bold: true,
  );
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// The detail sheet: the head turned, the legs close up, the deep bends.
Future<void> _detail(
  FacetSpec spec,
  FacetCharacter clean,
  FacetCharacter ps1,
  Renderer r,
  RenderOptions cleanO,
  String path,
) async {
  const cols = 5, rows = 3;
  const w = cellW * cols, h = headerH + cellH * rows;
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()..color = const ui.Color(grey),
  );
  void label(String s, int col, int row) => _text(
    canvas,
    s,
    col * cellW + 10,
    headerH + row * cellH + cellH - 24,
    size: 13,
  );
  final hh = spec.head.height;
  final headC = Vector3(0, spec.chinY + hh * 0.52, 0);
  final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
  // Row 1: the head from the side, behind, and at PS1 resolution.
  for (final (c, turn, name, b) in [
    (0, 90.0, 'Head: side', clean),
    (1, 135.0, 'Head: 3/4 back', clean),
    (2, 180.0, 'Head: back', clean),
    (3, 90.0, 'Head: side, PS1', ps1),
    (4, 0.0, 'Head: front, PS1', ps1),
  ]) {
    b.restPose();
    b.setFace(FacetFace.neutral);
    _turn(b, turn);
    _cell(
      canvas,
      r,
      b.root,
      c * cellW,
      headerH,
      headC,
      hh * 4.4,
      b == ps1 ? ps1O : cleanO,
      lift: 0.03,
      fov: 26,
    );
    label(name, c, 0);
  }
  // Row 2: the legs close up, then bends set by hand.
  final legC = Vector3(0, spec.legTopY * 0.56, 0);
  final legD = spec.legTopY * 2.3 + 0.62;
  for (final (c, turn, name) in [
    (0, 0.0, 'Legs: front'),
    (1, 90.0, 'Legs: side'),
    (2, 145.0, 'Legs: 3/4 back'),
  ]) {
    _aPose(clean);
    _turn(clean, turn);
    _cell(
      canvas,
      r,
      clean.root,
      c * cellW,
      headerH + cellH,
      legC,
      legD,
      cleanO,
    );
    label(name, c, 1);
  }
  final top = spec.height + hh * 0.12;
  final body = Vector3(0, top * 0.5, 0);
  final dist = top * 2.02 + 0.25;
  for (final (c, turn, name) in [
    (3, 70.0, 'Elbows 125°, knee 110°'),
    (4, -40.0, 'the same, from the front'),
  ]) {
    clean.restPose();
    clean.joints['lowerArmL']!.rotation = euler(-125, 0, 0);
    clean.joints['lowerArmR']!.rotation = euler(-125, 0, 0);
    clean.joints['upperArmR']!.rotation = euler(-50, 0, 0);
    clean.joints['upperLegL']!.rotation = euler(-80, 0, 0);
    clean.joints['lowerLegL']!.rotation = euler(110, 0, 0);
    _turn(clean, turn);
    _cell(
      canvas,
      r,
      clean.root,
      c * cellW,
      headerH + cellH,
      body,
      dist,
      cleanO,
      lift: 0.15,
    );
    label(name, c, 1);
  }
  // Row 3: moves with deep bends.
  final shown = bendPoses.take(5).toList();
  for (final (k, (id, t, turn)) in shown.indexed) {
    final pc = _puppet(clean);
    final clip = clipsFor(pc)[id]!;
    restPose(pc);
    clip.apply(clip.duration * t);
    _turn(clean, turn);
    _cell(
      canvas,
      r,
      clean.root,
      k * cellW,
      headerH + cellH * 2,
      body + Vector3(0, top * 0.03, 0),
      dist * 1.1,
      cleanO,
      lift: 0.2,
    );
    label('Move: ${moveById(id)!.label}', k, 2);
  }
  _text(canvas, '${spec.name}: details', 12, 10, size: 22, bold: true);
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const only = String.fromEnvironment('ONLY');
  for (final spec in facetBaseSet) {
    if (only.isNotEmpty && spec.name != only) continue;
    test('sheet ${spec.name}', () async {
      await _fonts();
      const cols = 5, rows = 4;
      const w = cellW * cols, h = headerH + cellH * rows;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(grey),
      );
      final r = Renderer();
      // The default: unlit (paint and baked facet light). The last row
      // shows the same models taking the scene's light instead.
      final clean = await buildFacet(spec, look: FacetLook.clean);
      final ps1 = await buildFacet(spec);
      final cleanLit = await buildFacet(spec, look: FacetLook.clean, lit: true);
      final ps1Lit = await buildFacet(spec, lit: true);
      final cleanO = FacetLook.clean.render.copyWith(fog: false);
      final top = spec.height + spec.head.height * 0.12;
      final body = Vector3(0, top * 0.5, 0);
      final dist = top * 2.02 + 0.25;
      void label(String s, int col, int row) => _text(
        canvas,
        s,
        col * cellW + 10,
        headerH + row * cellH + cellH - 24,
        size: 13,
      );
      // Row 1: turnaround.
      for (final (c, turn, name) in [
        (0, 0.0, 'Front'),
        (1, 35.0, '3/4'),
        (2, 90.0, 'Side'),
        (3, 180.0, 'Back'),
      ]) {
        _aPose(clean);
        _turn(clean, turn);
        _cell(
          canvas,
          r,
          clean.root,
          c * cellW,
          headerH,
          body,
          dist,
          cleanO,
          lift: 0.15,
        );
        label(name, c, 0);
      }
      // Row 2: the face, every expression.
      final hh = spec.head.height;
      final headC = Vector3(0, spec.chinY + hh * 0.52, 0);
      for (final (c, f) in _baseFaces.indexed) {
        clean.restPose();
        clean.setFace(f);
        _turn(clean, const [0.0, 22.0, -22.0, 12.0][c]);
        _cell(
          canvas,
          r,
          clean.root,
          c * cellW,
          headerH + cellH,
          headC,
          hh * 5.2,
          cleanO,
          lift: 0.03,
        );
        label('Face: ${f.name}', c, 1);
      }
      clean.setFace(FacetFace.neutral);
      _aPose(clean);
      _turn(clean, 35);
      _wire(canvas, clean.root, 4 * cellW, headerH, body, dist, lift: 0.15);
      label('Facets · ${clean.model.triangleCount} triangles', 4, 0);
      // The texture pages (PS1): the body page and the four faces.
      {
        final page = await imageFromArgb(ps1.model.bodyPage, 128, 128);
        final x = 4 * cellW, y = headerH + cellH;
        canvas.drawRect(
          ui.Rect.fromLTWH(x, y, cellW, cellH),
          ui.Paint()..color = const ui.Color(0xFF2A2A2E),
        );
        final nearest = ui.Paint()..filterQuality = ui.FilterQuality.none;
        canvas.drawImageRect(
          page,
          const ui.Rect.fromLTWH(0, 0, 128, 128),
          ui.Rect.fromLTWH(x + 32, y + 24, 256, 256),
          nearest,
        );
        for (final (i, f) in _baseFaces.indexed) {
          final img = await imageFromArgb(ps1.model.faces[f]!, 64, 64);
          canvas.drawImageRect(
            img,
            const ui.Rect.fromLTWH(0, 0, 64, 64),
            ui.Rect.fromLTWH(x + 32 + i * 64, y + 296, 64, 64),
            nearest,
          );
        }
        label('PS1 pages: body 128², faces 64²', 4, 1);
      }
      // Row 3: PS1 beside clean, three moves.
      for (final (i, b) in [ps1, clean].indexed) {
        _aPose(b);
        _turn(b, 25);
        _cell(
          canvas,
          r,
          b.root,
          i * cellW,
          headerH + cellH * 2,
          body,
          dist,
          i == 0
              ? FacetLook.ps1.render.copyWith(lowRes: 220, fog: false)
              : cleanO,
          lift: 0.15,
        );
        label(
          i == 0 ? 'PS1 (wobble, 15-bit pages)' : 'Clean (same model)',
          i,
          2,
        );
      }
      final poses = posesFor[spec.name]!;
      for (var k = 0; k < poses.length; k++) {
        final (id, t) = poses[k];
        final pc = _puppet(clean);
        final clip = clipsFor(pc)[id]!;
        restPose(pc);
        clip.apply(clip.duration * t);
        clean.setFace(
          const [FacetFace.smile, FacetFace.talk, FacetFace.neutral][k],
        );
        _turn(clean, const [20.0, -25.0, 40.0][k]);
        _cell(
          canvas,
          r,
          clean.root,
          (2 + k) * cellW,
          headerH + cellH * 2,
          body + Vector3(0, top * 0.04, 0),
          dist * 1.12,
          cleanO,
          lift: 0.2,
        );
        label('Move: ${moveById(id)!.label}', 2 + k, 2);
      }
      // Row 4: lit by the scene instead.
      for (final (c, turn, name) in [
        (0, 0.0, 'front'),
        (1, 35.0, '3/4'),
        (2, 90.0, 'side'),
        (3, 180.0, 'back'),
        (4, 25.0, 'PS1'),
      ]) {
        final b = c == 4 ? ps1Lit : cleanLit;
        _aPose(b);
        _turn(b, turn);
        _cell(
          canvas,
          r,
          b.root,
          c * cellW,
          headerH + cellH * 3,
          body,
          dist,
          c == 4
              ? FacetLook.ps1.render.copyWith(lowRes: 220, fog: false)
              : cleanO,
          lift: 0.15,
        );
        label('Scene-lit instead (lit: true): $name', c, 3);
      }
      _text(canvas, spec.name, 12, 10, size: 22, bold: true);
      _text(
        canvas,
        'base set · ${clean.model.triangleCount} triangles · PS1 pages '
        '128² + 64² face, clean ×4',
        110,
        17,
        size: 13,
      );
      final img = await rec.endRecording().toImage(w.round(), h.round());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final name = spec.name.toLowerCase();
      File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      await _savePage(ps1.model.bodyPage, 128, '$out/${name}_page_ps1.png', 4);
      await _savePage(
        clean.model.bodyPage,
        512,
        '$out/${name}_page_clean.png',
        1,
      );
      await _detail(spec, clean, ps1, r, cleanO, '$out/${name}_detail.png');
      await _faces(spec, clean, ps1, r, cleanO, '$out/${name}_faces.png');
      await _moods(spec, clean, r, cleanO, '$out/${name}_moods.png');
      cleanLit.dispose();
      ps1Lit.dispose();
      final faces = Uint32List(256 * 64);
      for (final (i, f) in _baseFaces.indexed) {
        for (var y = 0; y < 64; y++) {
          faces.setRange(
            y * 256 + i * 64,
            y * 256 + i * 64 + 64,
            ps1.model.faces[f]!,
            y * 64,
          );
        }
      }
      // (The four PS1 faces side by side.)
      final strip = Uint32List(256 * 256);
      strip.setRange(0, faces.length, faces);
      await _savePage(strip, 256, '$out/${name}_faces_ps1.png', 4);
      clean.dispose();
      ps1.dispose();
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
