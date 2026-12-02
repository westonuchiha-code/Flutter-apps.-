// The face part library on the base set (package:character_kit/facet.dart:
// faceEyeParts, underEyeStyles, highlightStyles): every eye style through
// a few moods, the under-eye details and highlights, and mixes of them
// on Juno, Kei and Bo; clean and PS1.
//
//   flutter test tool/face_parts_sheet_test.dart --dart-define=OUT=/some/dir
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' hide Channel;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cell = 190.0, labelH = 34.0, headerH = 44.0, sideW = 150.0;
const grey = 0xFF8C8C90;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 12,
  bool bold = false,
  double width = 186,
}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            fontFamily: 'Inter',
            fontSize: size,
            fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
          ),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(ui.ParagraphConstraints(width: width));
  c.drawParagraph(p, ui.Offset(x, y));
}

/// One head in a sheet: whose, how drawn, what it feels, its label.
typedef Cell = (CharacterDesign, FacetLook, Mood?, String);

CharacterDesign face(
  CharacterDesign d, {
  String? eyes,
  String? under,
  String? highlight,
  int? iris,
  bool? lashes,
}) => d.copyWith(
  face: FaceDesign.fromJson({
    ...d.face.toJson(),
    'eyes': ?eyes,
    'under': ?under,
    'highlight': ?highlight,
    'lashes': ?lashes,
  }),
  colors: {...d.colors, 'eye': ?iris},
);

Future<void> sheet(
  String path,
  String title,
  List<String> rowNames,
  List<List<Cell>> rows,
) async {
  final cols = rows.map((r) => r.length).reduce(math.max);
  final w = sideW + cell * cols, h = headerH + (cell + labelH) * rows.length;
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()..color = const ui.Color(grey),
  );
  final r = Renderer();
  for (final (j, row) in rows.indexed) {
    final y = headerH + j * (cell + labelH);
    _text(canvas, rowNames[j], 8, y + 70, bold: true, width: sideW - 12);
    for (final (i, (d, look, mood, label)) in row.indexed) {
      expect(d.validate(), isEmpty, reason: label);
      final spec = d.toSpec();
      final c = await buildFacet(spec, look: look);
      if (mood != null) await c.setFaceState(FaceState.mood(mood));
      c.root.rotation = Quaternion.axisAngle(
        Vector3(0, 1, 0),
        10 * math.pi / 180,
      );
      final scene = Scene(
        sky: grey,
        ambient: 0xFFB4B4B8,
        sunDirection: Vector3(0.45, -0.6, -0.66),
        sunColor: 0xFF5C5A54,
        fogNear: 50,
        fogFar: 90,
      )..root.add(c.root);
      final x = sideW + i * cell;
      canvas.save();
      canvas.translate(x, y);
      canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cell, cell));
      final hy = spec.height - spec.head.height * 0.52;
      r.paint(
        canvas,
        const ui.Size(cell, cell),
        scene,
        Camera(position: Vector3(0, hy, 2.0), fov: 11.5),
        look.render.copyWith(fog: false),
      );
      canvas.restore();
      r.clearCache();
      _text(canvas, label, x + 4, y + cell + 2, size: 11);
      c.dispose();
    }
  }
  _text(canvas, title, 12, 10, size: 20, bold: true, width: 1200);
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const clean = FacetLook.clean, ps1 = FacetLook.ps1;
  setUpAll(() async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
  });

  test('eye styles', () async {
    final eyes = FacetParts.inSlot(PartSlot.eyes);
    final rows = <(String, FacetLook, Mood?)>[
      ('Clean', clean, null),
      ('PS1', ps1, null),
      ('Joy', clean, Mood.joy),
      ('PS1 joy', ps1, Mood.joy),
      ('Anger', clean, Mood.anger),
      ('Sadness', clean, Mood.sadness),
      ('Surprise', clean, Mood.surprise),
      ('Sleepiness', clean, Mood.sleepiness),
      ('PS1 smug', ps1, Mood.smug),
    ];
    await sheet(
      '$out/faceF1_eyes.png',
      'Face parts F1: eye styles on Juno (first three are the base set\'s)',
      [for (final r in rows) r.$1],
      [
        for (final (_, look, mood) in rows)
          [
            for (final e in eyes)
              (face(junoDesign, eyes: e.id), look, mood, '${e.id}\n${e.label}'),
          ],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('under-eye details, highlights, iris colours', () async {
    List<Cell> both(List<(CharacterDesign, String)> l, FacetLook look) => [
      for (final (d, s) in l) (d, look, null, s),
    ];
    final under = [
      for (final u in underEyeStyles)
        (face(junoDesign, under: u.id), '${u.id}\n${u.label}'),
      for (final u in underEyeStyles.skip(1))
        (
          face(junoDesign, eyes: 'narrow90s', under: u.id),
          'narrow90s + ${u.id}',
        ),
    ];
    final lights = [
      (junoDesign, 'tall: its own'),
      for (final u in highlightStyles)
        (face(junoDesign, highlight: u.id), 'tall + ${u.id}\n${u.label}'),
      (face(junoDesign, eyes: 'glossy80s'), 'glossy80s: its own'),
      for (final u in highlightStyles)
        (
          face(junoDesign, eyes: 'glossy80s', highlight: u.id),
          'glossy80s + ${u.id}',
        ),
    ];
    final iris = [
      for (final (i, (name, col)) in irisColors.indexed)
        (
          face(
            junoDesign,
            eyes: const ['glossy80s', 'innocent', 'catEye', 'heavyLid'][i % 4],
            iris: col,
          ),
          '$name\n${const ['glossy80s', 'innocent', 'catEye', 'heavyLid'][i % 4]}',
        ),
    ];
    await sheet(
      '$out/faceF1_details.png',
      'Face parts F1: under-eye details, highlight styles, iris colours',
      [
        'Under the eyes',
        'Under the eyes, PS1',
        'Highlights',
        'Highlights, PS1',
        'Iris colours',
        'Iris colours, PS1',
      ],
      [
        both(under, clean),
        both(under, ps1),
        both(lights, clean),
        both(lights, ps1),
        both(iris, clean),
        both(iris, ps1),
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('mixes across moods', () async {
    final mixes = <(String, CharacterDesign)>[
      (
        'Juno: glossy80s, blush hatching, amber',
        face(
          junoDesign,
          eyes: 'glossy80s',
          under: 'blushHatch',
          iris: 0xFFF09A1E,
        ),
      ),
      (
        'Juno: catEye, lower lashes, leaf',
        face(
          junoDesign,
          eyes: 'catEye',
          under: 'lowerLashes',
          iris: 0xFF3CA86C,
        ),
      ),
      (
        'Kei: narrow90s, hatch lines, ruby',
        face(keiDesign, eyes: 'narrow90s', under: 'hatch', iris: 0xFFC8283C),
      ),
      (
        'Kei: heavyLid, eye bags, slate',
        face(keiDesign, eyes: 'heavyLid', under: 'bags', iris: 0xFF6B7890),
      ),
      (
        'Bo: innocent, star highlight, sky',
        face(boDesign, eyes: 'innocent', highlight: 'star', iris: 0xFF4A9CF0),
      ),
      (
        'Bo: chibiDot, soft lid line',
        face(boDesign, eyes: 'chibiDot', under: 'softLid'),
      ),
    ];
    const moods = <Mood?>[
      null,
      Mood.joy,
      Mood.laughter,
      Mood.sadness,
      Mood.crying,
      Mood.anger,
      Mood.surprise,
      Mood.fear,
      Mood.smug,
      Mood.sleepiness,
      Mood.love,
    ];
    await sheet(
      '$out/faceF1_mixes.png',
      'Face parts F1: mixes across moods (clean row, then PS1 row)',
      [
        for (final (name, _) in mixes) ...[name, '$name · PS1'],
      ],
      [
        for (final (_, d) in mixes)
          for (final look in [clean, ps1])
            [for (final m in moods) (d, look, m, m?.name ?? 'neutral')],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));
}
