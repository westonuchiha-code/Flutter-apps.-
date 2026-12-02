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
  String? nose,
  String? brow,
  String? mouth,
  String? lips,
  int? lipColor,
  String? blush,
  int? browColor,
  List<String>? marks,
  int? markColor,
  int? iris,
  bool? lashes,
}) => d.copyWith(
  face: FaceDesign.fromJson({
    ...d.face.toJson(),
    'eyes': ?eyes,
    'under': ?under,
    'highlight': ?highlight,
    'noseStyle': ?nose,
    'browStyle': ?brow,
    'mouthStyle': ?mouth,
    'lips': ?lips,
    'lipColor': ?lipColor,
    'blushStyle': ?blush,
    'browColor': ?browColor,
    'marks': ?marks,
    'markColor': ?markColor,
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

  test('brows', () async {
    final styles = <(String?, String)>[
      (null, 'its own'),
      for (final b in browStyles) (b.id, '${b.id}\n${b.label}'),
    ];
    final rows = <(String, CharacterDesign, FacetLook, Mood?)>[
      ('Juno', junoDesign, clean, null),
      ('Juno, PS1', junoDesign, ps1, null),
      ('Anger', junoDesign, clean, Mood.anger),
      ('PS1 anger', junoDesign, ps1, Mood.anger),
      ('Sadness', junoDesign, clean, Mood.sadness),
      ('Surprise', junoDesign, clean, Mood.surprise),
      ('PS1 worry', junoDesign, ps1, Mood.worry),
      ('Kei', keiDesign, clean, null),
      ('Kei, PS1 smug', keiDesign, ps1, Mood.smug),
      ('Bo', boDesign, clean, null),
      ('Bo, PS1 joy', boDesign, ps1, Mood.joy),
    ];
    await sheet(
      '$out/faceF2_brows.png',
      'Face parts F2: brow styles (first column: the eye family\'s own)',
      [for (final r in rows) r.$1],
      [
        for (final (_, d, look, mood) in rows)
          [
            for (final (id, label) in styles)
              (face(d, brow: id), look, mood, label),
          ],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('noses', () async {
    final styles = <(String?, String)>[
      (null, 'its own'),
      for (final b in noseStyles) (b.id, '${b.id}\n${b.label}'),
    ];
    await sheet(
      '$out/faceF2_noses.png',
      'Face parts F2: nose styles (first column: the eye family\'s own)',
      ['Juno', 'Juno, PS1', 'Kei', 'Kei, PS1', 'Bo', 'Bo, PS1'],
      [
        for (final d in facetBaseDesigns)
          for (final look in [clean, ps1])
            [
              for (final (id, label) in styles)
                (face(d, nose: id), look, null, label),
            ],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('F2 mixes across moods', () async {
    final mixes = <(String, CharacterDesign)>[
      (
        'Juno: glossy80s, thin arch, button',
        face(junoDesign, eyes: 'glossy80s', brow: 'thinArch', nose: 'button'),
      ),
      (
        'Juno: heavyLid, straight, tick, lower lashes',
        face(
          junoDesign,
          eyes: 'heavyLid',
          brow: 'straight',
          nose: 'tick',
          under: 'lowerLashes',
        ),
      ),
      (
        'Kei: narrow90s, tapered, bridge, hatch',
        face(
          keiDesign,
          eyes: 'narrow90s',
          brow: 'tapered',
          nose: 'bridge',
          under: 'hatch',
        ),
      ),
      (
        'Kei: catEye, thick, wedge, bags',
        face(
          keiDesign,
          eyes: 'catEye',
          brow: 'thick',
          nose: 'wedge',
          under: 'bags',
        ),
      ),
      (
        'Bo: chibiDot, dashes, no nose',
        face(boDesign, eyes: 'chibiDot', brow: 'dashes', nose: 'none'),
      ),
      (
        'Bo: innocent, bushy, nostrils',
        face(boDesign, eyes: 'innocent', brow: 'bushy', nose: 'nostrils'),
      ),
    ];
    const moods = <Mood?>[
      null,
      Mood.joy,
      Mood.sadness,
      Mood.anger,
      Mood.surprise,
      Mood.worry,
      Mood.smug,
      Mood.sleepiness,
      Mood.determination,
      Mood.confusion,
    ];
    await sheet(
      '$out/faceF2_mixes.png',
      'Face parts F2: mixes across moods (clean row, then PS1 row)',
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

  const mouthMoods = <Mood?>[
    null,
    Mood.contentment,
    Mood.joy,
    Mood.laughter,
    Mood.sadness,
    Mood.crying,
    Mood.anger,
    Mood.surprise,
    Mood.smug,
    Mood.pout,
    Mood.disgust,
    Mood.determination,
  ];
  List<List<Cell>> across(List<CharacterDesign> designs) => [
    for (final d in designs)
      for (final look in [clean, ps1])
        [for (final m in mouthMoods) (d, look, m, m?.name ?? 'neutral')],
  ];

  test('mouths', () async {
    final styles = <String?>[null, for (final m in mouthStyles) m.id];
    await sheet(
      '$out/faceF3_mouths.png',
      'Face parts F3: mouth styles across moods (clean row, then PS1 row)',
      [
        for (final m in styles) ...[
          'Juno: ${m ?? 'its own'}',
          '${m ?? 'its own'} · PS1',
        ],
      ],
      across([for (final m in styles) face(junoDesign, mouth: m)]),
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('lips', () async {
    final styles = <String?>[null, for (final m in lipStyles) m.id];
    await sheet(
      '$out/faceF3_lips.png',
      'Face parts F3: lip styles across moods, then lip colours (gloss)',
      [
        for (final m in styles) ...[
          'Juno: ${m ?? 'no make-up'}',
          '${m ?? 'no make-up'} · PS1',
        ],
        'Lip colours',
        'Lip colours · PS1',
      ],
      [
        ...across([for (final m in styles) face(junoDesign, lips: m)]),
        for (final look in [clean, ps1])
          [
            for (final (i, (name, col)) in lipColors.indexed) ...[
              (
                face(
                  i.isEven ? junoDesign : keiDesign,
                  lips: i < 3 ? 'gloss' : 'full',
                  lipColor: col,
                ),
                look,
                null,
                '$name, ${i < 3 ? 'gloss' : 'full'}',
              ),
              (
                face(
                  i.isEven ? junoDesign : keiDesign,
                  lips: i < 3 ? 'gloss' : 'full',
                  lipColor: col,
                ),
                look,
                Mood.joy,
                '$name, joy',
              ),
            ],
          ],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('F3 mixes', () async {
    final mixes = <(String, CharacterDesign)>[
      (
        'Juno: glossy80s, cat mouth, gloss',
        face(
          junoDesign,
          eyes: 'glossy80s',
          mouth: 'cat',
          lips: 'gloss',
          nose: 'button',
        ),
      ),
      (
        'Juno: catEye, fang, cherry full lips',
        face(
          junoDesign,
          eyes: 'catEye',
          mouth: 'fang',
          lips: 'full',
          lipColor: 0xFFC02840,
          nose: 'tick',
        ),
      ),
      (
        'Kei: narrow90s, flat mouth, lip line',
        face(
          keiDesign,
          eyes: 'narrow90s',
          mouth: 'flat',
          lips: 'line',
          nose: 'bridge',
          brow: 'tapered',
        ),
      ),
      (
        'Kei: heavyLid, fang, plum full lips',
        face(
          keiDesign,
          eyes: 'heavyLid',
          mouth: 'fang',
          lips: 'full',
          lipColor: 0xFF7E3A6C,
          brow: 'thinArch',
        ),
      ),
      (
        'Bo: chibiDot, small mouth, no nose',
        face(
          boDesign,
          eyes: 'chibiDot',
          mouth: 'small',
          nose: 'none',
          brow: 'dashes',
        ),
      ),
      (
        'Bo: innocent, cat mouth, tint',
        face(boDesign, eyes: 'innocent', mouth: 'cat', lips: 'tint'),
      ),
    ];
    await sheet(
      '$out/faceF3_mixes.png',
      'Face parts F3: mixes across moods (clean row, then PS1 row)',
      [
        for (final (name, _) in mixes) ...[name, '$name · PS1'],
      ],
      across([for (final (_, d) in mixes) d]),
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('F4 extras', () async {
    List<Cell> both(List<(CharacterDesign, String)> l, FacetLook look) => [
      for (final (d, s) in l) (d, look, null, s),
    ];
    final marks = [
      for (final m in faceMarks)
        (face(junoDesign, marks: [m.id]), '${m.id}\n${m.label}'),
    ];
    final onKei = [
      for (final m in faceMarks)
        (
          face(keiDesign, marks: [m.id], markColor: 0xFF3A6AD8),
          '${m.id} (blue paint)',
        ),
    ];
    final blush = [
      (junoDesign, 'blush: its own'),
      for (final b in blushStyles)
        (face(junoDesign, blush: b.id), 'blush: ${b.id}\n${b.label}'),
      (face(junoDesign, lashes: false), 'lashes off'),
      (
        face(junoDesign, eyes: 'glossy80s', lashes: false),
        'glossy80s, lashes off',
      ),
      for (final (name, col) in const [
        ('brows: black', 0xFF2A2430),
        ('brows: brown', 0xFF6A4630),
        ('brows: blond', 0xFFD8B050),
        ('brows: pink', 0xFFE86AA0),
        ('brows: white', 0xFFE8E8F0),
      ])
        (face(junoDesign, browColor: col, brow: 'thick'), name),
    ];
    await sheet(
      '$out/faceF4_extras.png',
      'Face parts F4: extras, blush styles, lashes, brow colours',
      [
        'Extras',
        'Extras, PS1',
        'On Kei',
        'On Kei, PS1',
        'Blush, lashes, brows',
        'PS1',
      ],
      [
        both(marks, clean),
        both(marks, ps1),
        both(onKei, clean),
        both(onKei, ps1),
        both(blush, clean),
        both(blush, ps1),
      ],
    );
    // Blush styles under an emotion's blush.
    await sheet(
      '$out/faceF4_blush.png',
      'Face parts F4: blush styles at rest and in blushing moods',
      [
        for (final b in [null, ...blushStyles.map((b) => b.id)]) ...[
          'blush: ${b ?? 'its own'}',
          '${b ?? 'its own'} · PS1',
        ],
      ],
      [
        for (final b in [null, ...blushStyles.map((b) => b.id)])
          for (final look in [clean, ps1])
            [
              for (final m in const <Mood?>[
                null,
                Mood.joy,
                Mood.shyness,
                Mood.embarrassment,
                Mood.love,
                Mood.anger,
              ])
                (face(junoDesign, blush: b), look, m, m?.name ?? 'neutral'),
            ],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('F4 overview', () async {
    // The face styles a seed's random character got, on someone else.
    CharacterDesign styled(CharacterDesign d, int seed) {
      final r = CharacterDesign.random(seed);
      const keys = [
        'eyes',
        'under',
        'highlight',
        'noseStyle',
        'browStyle',
        'mouthStyle',
        'lips',
        'blushStyle',
        'marks',
        'lashes',
        'freckles',
      ];
      final rj = r.face.toJson();
      final j = {...d.face.toJson()}..removeWhere((k, _) => keys.contains(k));
      return d.copyWith(
        face: FaceDesign.fromJson({
          ...j,
          for (final k in keys)
            if (rj.containsKey(k)) k: rj[k],
        }),
        colors: {...d.colors, 'eye': r.colors['eye']!},
      );
    }

    final people = <(String, CharacterDesign)>[
      for (final (i, d) in [junoDesign, keiDesign, boDesign].indexed)
        for (var k = 0; k < 3; k++)
          ('${d.name} ${k + 1}', styled(d, 101 + i * 10 + k * 7)),
      for (final seed in [3, 8, 21])
        ('Random $seed', CharacterDesign.random(seed)),
    ];
    String about(CharacterDesign d) {
      final f = d.face;
      return [
        f.eyes,
        if (f.under != 'none') f.under,
        if (f.highlight != null) 'light ${f.highlight}',
        if (f.noseStyle != null) 'nose ${f.noseStyle}',
        if (f.browStyle != null) 'brow ${f.browStyle}',
        if (f.mouthStyle != null) 'mouth ${f.mouthStyle}',
        if (f.lips != null) 'lips ${f.lips}',
        if (f.blushStyle != null) 'blush ${f.blushStyle}',
        ...f.marks,
      ].join(', ');
    }

    const moods = <Mood?>[null, Mood.joy, Mood.anger];
    await sheet(
      '$out/faceF4_overview.png',
      'Face parts: 12 random faces, each neutral / joy / anger, clean then PS1',
      [for (final (name, d) in people) '$name\n${about(d)}'],
      [
        for (final (_, d) in people)
          [
            for (final look in [clean, ps1])
              for (final m in moods)
                (
                  d,
                  look,
                  m,
                  '${m?.name ?? 'neutral'}${look == ps1 ? ' · PS1' : ''}',
                ),
          ],
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 20)));
}
