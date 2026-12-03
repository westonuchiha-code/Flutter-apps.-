// Approval sheets for the accessories library (package:character_kit:
// glassesParts and what follows; the build list is character_kit's
// WARDROBE_CATALOG.md). Per batch:
//   <name>_close.png    each item close up on Juno: front, 3/4, side
//                       (clean) and 3/4, front (PS1)
//   <name>_ways.png     every colourway of every item, PS1
//   <name>_cast.png     the items on Kei and Bo, under hats, with other
//                       hair and eye styles
//   <name>_bodies.png   whole figures, standing and dancing, clean and PS1
//
//   flutter test tool/accessory_sheet_test.dart --dart-define=OUT=/some/dir
//       --dart-define=NAME=A1    (which batch: see [_batches])
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, restPose;

const headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(ui.Canvas c, String s, double x, double y, {double size = 12}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1600));
  c.drawParagraph(p, ui.Offset(x, y));
}

Scene _stage(Node actor) => Scene(
  sky: grey,
  ambient: 0xFFB4B4B8,
  sunDirection: Vector3(0.45, -0.6, -0.66),
  sunColor: 0xFF5C5A54,
  fogNear: 50,
  fogFar: 90,
)..root.add(actor);

class _Sheet {
  _Sheet(this.cols, this.rows, this.cw, this.ch, String title) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(canvas, title, 12, 12, size: 17);
  }
  final int cols, rows;
  final double cw, ch;
  final rec = ui.PictureRecorder();
  late final canvas = ui.Canvas(rec);
  double get w => cw * cols;
  double get h => headerH + ch * rows;

  void cell(
    Renderer r,
    Node actor,
    int col,
    int row,
    Vector3 target,
    double distance,
    RenderOptions o, {
    double lift = 0.04,
    String? label,
  }) {
    canvas.save();
    canvas.translate(col * cw, headerH + row * ch);
    canvas.clipRect(ui.Rect.fromLTWH(0, 0, cw, ch));
    r.paint(
      canvas,
      ui.Size(cw, ch),
      _stage(actor),
      Camera(
        position: target + Vector3(0, lift, distance),
        pitch: -math.atan2(lift, distance),
        fov: 30,
      ),
      o,
    );
    canvas.restore();
    r.clearCache();
    if (label != null) {
      _text(canvas, label, col * cw + 8, headerH + row * ch + ch - 20);
    }
  }

  Future<void> save(String path) async {
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  }
}

void _turn(FacetCharacter c, double degrees) => c.root.rotation =
    Quaternion.axisAngle(Vector3(0, 1, 0), degrees * math.pi / 180);

void _aPose(FacetCharacter c) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
}

void _move(FacetCharacter c, String id, double t) {
  final pc = Character(
    'human',
    c.root,
    c.joints,
    c.rest,
    c.hipsY,
    liftRef: FacetCharacter.liftRef,
  );
  final clip = clipsFor(pc)[id]!;
  restPose(pc);
  clip.apply(clip.duration * t);
}

/// A batch: the slot its items are in, their ids, and where the camera
/// looks for the close-ups.
typedef _Batch = ({PartSlot slot, List<String> items, String view});

final _batches = <String, _Batch>{
  'A1': (
    slot: PartSlot.face,
    items: [for (final p in glassesParts) p.id],
    view: 'head',
  ),
  'A2': (
    slot: PartSlot.ears,
    items: [for (final p in earringParts) p.id],
    view: 'ear',
  ),
  'A2b': (
    slot: PartSlot.ears,
    items: [for (final p in earringParts) p.id],
    view: 'ear',
  ),
  'A5': (
    slot: PartSlot.head,
    items: [for (final p in hairClipParts) p.id],
    view: 'hair',
  ),
  'A4': (
    slot: PartSlot.wrists,
    items: [for (final p in wristParts) p.id],
    view: 'wrist',
  ),
  'A4r': (
    slot: PartSlot.hands,
    items: [for (final p in ringParts) p.id],
    view: 'hand',
  ),
  'A6': (
    slot: PartSlot.back,
    items: [for (final p in bagParts) p.id],
    view: 'body',
  ),
  'A6w': (
    slot: PartSlot.waist,
    items: [for (final p in waistParts) p.id],
    view: 'waist',
  ),
  'A3': (
    slot: PartSlot.neck,
    items: [
      for (final p in necklaceParts)
        if (p.id != necklacesPartId) p.id,
    ],
    view: 'chest',
  ),
};

CharacterDesign _wear(
  CharacterDesign d,
  PartSlot slot,
  String id, [
  int way = 0,
]) {
  final part = FacetParts.find(slot, id)!;
  final worn = d.copyWith(accessories: {...d.accessories, slot: id});
  return part.colorways.isEmpty ? worn : worn.withColorway(part.colorways[way]);
}

FaceDesign _eyes(FaceDesign f, String eyes) =>
    FaceDesign.fromJson({...f.toJson(), 'eyes': eyes});

/// The necklace system's own sheets: every chain at every thickness and
/// length, the metals, layering, and the pendants (with their pictures
/// as painted, for checking the kanji).
Future<void> _necklaceSheets(
  String out,
  Renderer r,
  RenderOptions cleanO,
  RenderOptions ps1Close,
) async {
  (Vector3, double) view(FacetSpec s) =>
      (Vector3(0, s.chestY + 0.02 * s.height, 0), 0.72);
  Future<void> shot(
    _Sheet s,
    int col,
    int row,
    CharacterDesign d,
    String label, {
    bool ps1 = false,
    double turn = 0,
  }) async {
    expect(d.validate(), isEmpty, reason: label);
    final c = await buildFacet(
      d.toSpec(),
      look: ps1 ? FacetLook.ps1 : FacetLook.clean,
    );
    final (target, dist) = view(d.toSpec());
    _aPose(c);
    _turn(c, turn);
    s.cell(
      r,
      c.root,
      col,
      row,
      target,
      dist,
      ps1 ? ps1Close : cleanO,
      label: label,
    );
    c.dispose();
  }

  const chains = [
    NecklaceChain.cuban,
    NecklaceChain.rope,
    NecklaceChain.ball,
    NecklaceChain.cable,
    NecklaceChain.box,
  ];
  // Chains x thickness, then x length.
  {
    const cells = <(double, NecklaceLength)>[
      (0, NecklaceLength.collarbone),
      (0.33, NecklaceLength.collarbone),
      (0.66, NecklaceLength.collarbone),
      (1, NecklaceLength.collarbone),
      (0.4, NecklaceLength.choker),
      (0.4, NecklaceLength.midChest),
      (0.4, NecklaceLength.long),
    ];
    final s = _Sheet(
      cells.length,
      chains.length * 2,
      230,
      230,
      'A3 necklace system: each chain fine to huge, then by length '
      '(clean on Kei; PS1 on Juno); a metal per column',
    );
    for (final (row, chain) in chains.indexed) {
      for (final (col, (thick, len)) in cells.indexed) {
        final metal = NecklaceMetal.values[col % NecklaceMetal.values.length];
        final n = Necklace(
          chain: chain,
          thickness: thick,
          length: len,
          metal: metal,
        );
        final label =
            '${chain.label}, ${metal.label}, ${len.label}, '
            '${(thick * 100).round()}%';
        await shot(s, col, row * 2, keiDesign.copyWith(necklaces: [n]), label);
        await shot(
          s,
          col,
          row * 2 + 1,
          junoDesign.copyWith(necklaces: [n]),
          'PS1',
          ps1: true,
          turn: col.isEven ? 25 : -25,
        );
      }
    }
    await s.save('$out/A3_system.png');
  }
  // Pendants on any chain, and layering.
  {
    final ids = necklacePendants.keys.toList();
    final s = _Sheet(
      ids.length,
      3,
      230,
      230,
      'A3 pendants: on Kei (clean), on Juno (PS1), on Bo (clean, another '
      'chain and metal)',
    );
    for (final (col, id) in ids.indexed) {
      final choker = id == 'bat_heart';
      final a = Necklace(
        chain: choker ? NecklaceChain.strap : NecklaceChain.box,
        thickness: 0.15,
        length: choker ? NecklaceLength.choker : NecklaceLength.midChest,
        pendant: id,
      );
      final bb = a.copyWith(
        chain: choker ? NecklaceChain.strap : chains[col % chains.length],
        metal: NecklaceMetal.values[(col + 5) % NecklaceMetal.values.length],
        thickness: 0.35,
        length: choker ? NecklaceLength.choker : NecklaceLength.long,
        color: necklacePendants[id]!.colored
            ? const [0xFFB01820, 0xFF2858D0, 0xFF20A060, 0xFF7A3FB0][col % 4]
            : null,
      );
      final label = necklacePendants[id]!.label;
      await shot(s, col, 0, keiDesign.copyWith(necklaces: [a]), label);
      await shot(
        s,
        col,
        1,
        junoDesign.copyWith(necklaces: [a]),
        'PS1',
        ps1: true,
      );
      await shot(
        s,
        col,
        2,
        boDesign.copyWith(necklaces: [bb]),
        label,
        turn: -20,
      );
    }
    await s.save('$out/A3_pendants.png');
  }
  // The pendants' pictures as painted (clean, then PS1 texels).
  {
    final ids = necklacePendants.keys.toList();
    const cell = 136.0;
    final s = _Sheet(
      ids.length,
      2,
      cell,
      cell,
      'A3 pendant pictures as '
      'painted: clean (64 px), PS1 (16 texels)',
    );
    for (final (col, id) in ids.indexed) {
      for (final (row, look) in [FacetLook.clean, FacetLook.ps1].indexed) {
        final m = FacetModel.build(
          keiDesign.copyWith(necklaces: [Necklace(pendant: id)]).toSpec(),
          look,
        );
        final k = look.textureScale, size = m.gearSize, n = 16 * k;
        final px = 128 / n;
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final c = m.gearPage![(16 * k + y) * size + x];
            s.canvas.drawRect(
              ui.Rect.fromLTWH(
                col * cell + 4 + x * px,
                headerH + row * cell + 4 + y * px,
                px + 0.5,
                px + 0.5,
              ),
              ui.Paint()..color = ui.Color(c),
            );
          }
        }
      }
    }
    await s.save('$out/A3_pictures.png');
  }
  // Layering.
  {
    Necklace n(
      NecklaceChain c,
      double t,
      NecklaceLength l, [
      NecklaceMetal m = NecklaceMetal.gold,
      String? pendant,
      int? color,
    ]) => Necklace(
      chain: c,
      thickness: t,
      length: l,
      metal: m,
      pendant: pendant,
      color: color,
    );
    const cb = NecklaceLength.collarbone, mid = NecklaceLength.midChest;
    const lg = NecklaceLength.long, ch = NecklaceLength.choker;
    final sets = <(String, List<Necklace>)>[
      (
        'Fine ball chain alone',
        [n(NecklaceChain.ball, 0.06, cb, NecklaceMetal.silver)],
      ),
      (
        'Five fine chains, stepped',
        [
          for (final l in [cb, cb, mid, mid, lg])
            n(NecklaceChain.cable, 0.02, l),
        ],
      ),
      (
        'Three chunky ball chains',
        [
          for (var i = 0; i < 3; i++)
            n(NecklaceChain.ball, 0.5, cb, NecklaceMetal.silver),
        ],
      ),
      (
        'Choker, cuban, dog tags',
        [
          n(NecklaceChain.tattoo, 0.3, ch),
          n(NecklaceChain.cuban, 0.5, cb, NecklaceMetal.silver),
          n(NecklaceChain.ball, 0.06, lg, NecklaceMetal.silver, 'dog_tags'),
        ],
      ),
      (
        'Rope, box with kanji, long peace',
        [
          n(NecklaceChain.rope, 0.35, cb),
          n(
            NecklaceChain.box,
            0.12,
            mid,
            NecklaceMetal.gold,
            'kanji_ryu',
            0xFFB01820,
          ),
          n(NecklaceChain.cable, 0.1, lg, NecklaceMetal.roseGold, 'peace'),
        ],
      ),
      (
        'Studded choker, heart lock, star',
        [
          n(NecklaceChain.studded, 0.4, ch, NecklaceMetal.silver),
          n(NecklaceChain.cable, 0.45, cb, NecklaceMetal.silver, 'heart_lock'),
          n(NecklaceChain.cuban, 0.3, lg, NecklaceMetal.gunmetal, 'big_star'),
        ],
      ),
    ];
    final bases = [keiDesign, junoDesign, boDesign];
    final s = _Sheet(
      sets.length,
      4,
      230,
      230,
      'A3 layering: clean front, clean 3/4, PS1, another body',
    );
    for (final (col, (label, list)) in sets.indexed) {
      final d = keiDesign.copyWith(necklaces: list);
      await shot(s, col, 0, d, label);
      await shot(s, col, 1, d, '3/4', turn: 35);
      await shot(s, col, 2, d, 'PS1', ps1: true);
      await shot(
        s,
        col,
        3,
        bases[1 + col % 2].copyWith(necklaces: list),
        col.isEven ? 'Juno' : 'Bo',
        turn: -20,
      );
    }
    await s.save('$out/A3_layers.png');
  }
}

/// The materials of small things: each one's tile (from the owner's
/// photo textures, where it has one), its six-step shine, and a ball of
/// it at PS1 size (16 texels) and clean, in several colours.
Future<void> _materialSheet(String out) async {
  const colours = <(String, int?)>[
    ('its own', null),
    ('neon orange', 0xFFFF7A1E),
    ('UV purple', 0xFF8A3FF0),
    ('ink', 0xFF1B1B20),
    ('white', 0xFFF4F0E4),
  ];
  const cw = 330.0, ch = 150.0;
  final s = _Sheet(
    colours.length,
    JewelMaterial.values.length,
    cw,
    ch,
    'M1 materials: tile (16 texels, x6), shine ramp, a ball at PS1 size '
    '(16 texels) and clean. Plastic, rubber, acrylic and enamel are tiles '
    'from the owner\'s photos.',
  );
  void px(double x, double y, double w, int c) => s.canvas.drawRect(
    ui.Rect.fromLTWH(x, y, w + 0.5, w + 0.5),
    ui.Paint()..color = ui.Color(c),
  );
  for (final (row, m) in JewelMaterial.values.indexed) {
    for (final (col, (name, colour)) in colours.indexed) {
      if (colour != null && !m.tintable) continue;
      final c = colour ?? m.color;
      final x0 = col * cw + 6, y0 = headerH + row * ch + 6;
      // The tile.
      for (var y = 0; y < 16; y++) {
        for (var x = 0; x < 16; x++) {
          px(x0 + x * 6, y0 + y * 6, 6, materialTexel(m, c, x, y));
        }
      }
      // The ramp.
      for (var i = 0; i <= 5; i++) {
        s.canvas.drawRect(
          ui.Rect.fromLTWH(x0 + 102, y0 + (5 - i) * 16, 14, 16),
          ui.Paint()..color = ui.Color(materialShine(m, c, i / 5)),
        );
      }
      // A ball: lit from the upper left, its grain from the tile.
      void ball(double bx, int n, double size) {
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final u = (x + 0.5) / n * 2 - 1, v = (y + 0.5) / n * 2 - 1;
            final d2 = u * u + v * v;
            if (d2 > 1) continue;
            final z = math.sqrt(1 - d2);
            final lit = (-0.5 * u - 0.55 * v + 0.67 * z).clamp(0.0, 1.0);
            // (Its highlight: a small spot where the light bounces.)
            final spot = (-0.42 * u - 0.46 * v + 0.78 * z);
            final t = spot > 0.985 ? 1.0 : (0.05 + 0.8 * lit).clamp(0.0, 0.85);
            var colourAt = materialShine(m, c, t);
            if (materialHasTile(m) && t < 0.86) {
              final grain = materialTexel(
                m,
                colourAt,
                (x * 16 / n).floor(),
                (y * 16 / n).floor(),
              );
              colourAt = grain;
            }
            px(bx + x * size, y0 + y * size, size, colourAt);
          }
        }
      }

      ball(x0 + 124, 16, 6);
      ball(x0 + 226, 48, 2);
      _text(s.canvas, '${m.label}, $name', x0, y0 + 100);
    }
  }
  await s.save('$out/M1_tiles.png');
}

/// The piercings: face styles that come with one (mouth, nose, brow),
/// through the moods, and in every material.
Future<void> _piercingSheets(
  String out,
  Renderer r,
  RenderOptions cleanO,
  RenderOptions ps1Close, {
  String? only,
}) async {
  final prefix = only == null ? 'P1' : 'M1';
  CharacterDesign face(CharacterDesign d, Map<String, Object?> f) =>
      d.copyWith(face: FaceDesign.fromJson({...d.face.toJson(), ...f}));
  Future<void> shot(
    _Sheet s,
    int col,
    int row,
    CharacterDesign d,
    String? label, {
    bool ps1 = false,
    double turn = 0,
    Mood? mood,
    double dist = 0.52,
  }) async {
    expect(d.validate(), isEmpty, reason: label);
    final sp = d.toSpec();
    final c = await buildFacet(sp, look: ps1 ? FacetLook.ps1 : FacetLook.clean);
    if (mood != null) await c.setFaceState(FaceState.mood(mood));
    _aPose(c);
    _turn(c, turn);
    s.cell(
      r,
      c.root,
      col,
      row,
      Vector3(0, sp.chinY + sp.head.height * (dist > 0.6 ? 0.45 : 0.3), 0),
      dist,
      ps1 ? ps1Close : cleanO,
      label: label,
    );
    c.dispose();
  }

  final kinds = <(String, List<FaceFeature>)>[
    (
      'mouthStyle',
      [
        for (final f in mouthStyles)
          if (f.piercing != null) f,
      ],
    ),
    (
      'noseStyle',
      [
        for (final f in noseStyles)
          if (f.piercing != null) f,
      ],
    ),
    (
      'browStyle',
      [
        for (final f in browStyles)
          if (f.piercing != null) f,
      ],
    ),
  ];
  // Every pierced style: clean, 3/4, PS1.
  if (only == null) {
    final all = [
      for (final (key, list) in kinds)
        for (final f in list) (key, f),
    ];
    const perRow = 9;
    final bands = (all.length / perRow).ceil();
    final s = _Sheet(
      perRow,
      bands * 3,
      210,
      210,
      'P1 face styles with a piercing (surgical steel): clean, 3/4, PS1',
    );
    for (final (i, (key, f)) in all.indexed) {
      final col = i % perRow, row = (i ~/ perRow) * 3;
      final d = face(junoDesign, {key: f.id});
      await shot(s, col, row, d, f.label);
      await shot(s, col, row + 1, d, f.id, turn: -30);
      await shot(s, col, row + 2, d, 'PS1', ps1: true);
    }
    await s.save('$out/P1_styles.png');
  }
  // Through the moods.
  if (only == null) {
    const moods = <Mood?>[
      null,
      Mood.joy,
      Mood.laughter,
      Mood.sadness,
      Mood.anger,
      Mood.surprise,
      Mood.fear,
      Mood.smug,
    ];
    final rows = [
      for (final (key, list) in kinds)
        for (final f in list)
          if (f.base == null) (key, f),
    ];
    final s = _Sheet(
      moods.length,
      rows.length,
      190,
      190,
      'P1 through the moods (clean): at rest, joy, laughter, sadness, '
      'anger, surprise, fear, smug',
    );
    final bases = [junoDesign, keiDesign, boDesign];
    for (final (row, (key, f)) in rows.indexed) {
      final d = face(bases[row % 3], {
        key: f.id,
        '${key.replaceAll('Style', '')}Jewel': const Jewel(JewelMaterial.gold)
            .toJson(),
      });
      for (final (col, m) in moods.indexed) {
        await shot(s, col, row, d, col == 0 ? f.label : null, mood: m);
      }
    }
    await s.save('$out/P1_moods.png');
  }
  // Every material, and colours.
  {
    final jewels = <(String, Jewel)>[
      for (final m in JewelMaterial.values) (m.label, Jewel(m)),
      ('Anodised, teal', const Jewel(JewelMaterial.anodized, 0xFF18A8A0)),
      ('Plastic, lemon', const Jewel(JewelMaterial.plastic, 0xFFF5E050)),
      ('Rubber, neon orange', const Jewel(JewelMaterial.rubber, 0xFFFF7A1E)),
      ('Acrylic, UV purple', const Jewel(JewelMaterial.acrylic, 0xFF8A3FF0)),
      ('Enamel, red', const Jewel(JewelMaterial.enamel, 0xFFD0202A)),
    ];
    final s = _Sheet(
      jewels.length ~/ 2,
      4,
      230,
      230,
      'P1 materials (snake bites, septum horseshoe, two brow barbells): '
      'clean over PS1',
    );
    for (final (i, (label, j)) in jewels.indexed) {
      final col = i % (jewels.length ~/ 2),
          row = (i ~/ (jewels.length ~/ 2)) * 2;
      final d = face(i.isEven ? junoDesign : keiDesign, {
        'mouthStyle': 'snakeBites',
        'noseStyle': 'septumHorseshoe',
        'browStyle': 'browDouble',
        'mouthJewel': j.toJson(),
        'noseJewel': j.toJson(),
        'browJewel': j.toJson(),
      });
      await shot(s, col, row, d, label, dist: 0.5);
      await shot(s, col, row + 1, d, 'PS1', ps1: true, dist: 0.5);
    }
    await s.save('$out/${prefix}_materials.png');
  }
  // On the cast, with glasses and earrings, whole heads.
  if (only == null) {
    final looks = <(String, CharacterDesign)>[
      (
        'Kei: spider bites, bridge bar',
        face(keiDesign, {
          'mouthStyle': 'spiderBites',
          'noseStyle': 'bridgeBar',
        }),
      ),
      (
        'Bo: labret, nostril stud',
        face(boDesign, {'mouthStyle': 'labret', 'noseStyle': 'nostrilStud'}),
      ),
      (
        'Juno: fang + lip ring, clicker, brow ring',
        face(junoDesign, {
          'mouthStyle': 'fang+lipRing',
          'noseStyle': 'septumClicker',
          'browStyle': 'browRing',
          'mouthJewel': const Jewel(JewelMaterial.blackSteel).toJson(),
          'noseJewel': const Jewel(JewelMaterial.blackSteel).toJson(),
          'browJewel': const Jewel(JewelMaterial.blackSteel).toJson(),
        }),
      ),
      (
        'Kei: cat + angel bites, glasses',
        face(keiDesign, {
          'mouthStyle': 'cat+angelBites',
          'browStyle': 'thick+browBarbell',
          'mouthJewel': const Jewel(JewelMaterial.gold).toJson(),
          'browJewel': const Jewel(JewelMaterial.gold).toJson(),
        }).copyWith(accessories: {PartSlot.face: 'face_hex_tortoise'}),
      ),
      (
        'Juno, deep skin: medusa, nostril hoop',
        face(
          junoDesign.copyWith(
            colors: {
              ...junoDesign.colors,
              ColorChannel.skin: 0xFF5E3A24,
              ColorChannel.skinShade: 0xFF452818,
            },
          ),
          {
            'mouthStyle': 'medusa',
            'noseStyle': 'nostrilHoop',
            'mouthJewel': const Jewel(JewelMaterial.gold).toJson(),
            'noseJewel': const Jewel(JewelMaterial.gold).toJson(),
          },
        ),
      ),
      (
        'Bo: side spikes in neon rubber',
        face(boDesign, {
          'mouthStyle': 'sideSpikes',
          'browStyle': 'browSpikes',
          'mouthJewel': const Jewel(JewelMaterial.rubber).toJson(),
          'browJewel': const Jewel(JewelMaterial.rubber).toJson(),
        }),
      ),
    ];
    final s = _Sheet(
      looks.length,
      3,
      240,
      240,
      'P1 on the cast: clean, laughing (clean), PS1',
    );
    for (final (col, (label, d)) in looks.indexed) {
      await shot(s, col, 0, d, label, dist: 0.85);
      await shot(
        s,
        col,
        1,
        d,
        'laughing',
        dist: 0.85,
        mood: Mood.laughter,
        turn: 25,
      );
      await shot(s, col, 2, d, 'PS1', dist: 0.85, ps1: true);
    }
    await s.save('$out/P1_cast.png');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'A1');
  test('accessory sheets', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    final batch = _batches[name] ?? _batches['A1']!;
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    // (A close-up at the size the PS1 look would show a head in a
    // waist-up shot.)
    final ps1Close = FacetLook.ps1.render.copyWith(lowRes: 110, fog: false);

    (Vector3, double) view(FacetSpec s) => switch (batch.view) {
      'ear' => (Vector3(0, s.chinY + s.head.height * 0.42, 0), 0.8),
      'hair' => (Vector3(0, s.chinY + s.head.height * 0.62, 0), 0.82),
      'chest' => (Vector3(0, s.chestY + 0.02 * s.height, 0), 0.72),
      'body' => (Vector3(0, s.spineY, 0), 1.25),
      'waist' => (Vector3(0, s.hipsY - 0.06 * s.height, 0), 1.0),
      _ => (Vector3(0, s.chinY + s.head.height * 0.5, 0), 0.95),
    };
    final backToo = const {'ear', 'hair', 'body', 'waist'}.contains(batch.view);
    final limb = batch.view == 'wrist' || batch.view == 'hand';
    // (A wrist's or a hand's thing: which side it is on.)
    double sideOf(FacetSpec s, String id) {
      final b = FacetBuilder(Tex.gearPage.toDouble());
      (FacetParts.find(batch.slot, id)! as AccessoryPart).build?.call(b, s);
      return b.triangleCount > 0 && b.pos(0).x < 0 ? -1 : 1;
    }

    // Where to look with the figure in the A pose, turned [turn] degrees.
    (Vector3, double) viewAt(FacetSpec s, String id, double turn) {
      if (!limb) return view(s);
      final side = sideOf(s, id);
      final len =
          s.upperArm +
          s.foreArm +
          (batch.view == 'hand' ? s.handLen * 0.6 : -0.02);
      const a = 24 * math.pi / 180;
      final x = side * (s.shoulderX + len * math.sin(a));
      final y = s.shoulderY - len * math.cos(a);
      final t = turn * math.pi / 180;
      return (
        Vector3(x * math.cos(t), y, -x * math.sin(t)),
        batch.view == 'hand' ? 0.3 : 0.42,
      );
    }

    // (Turned so that the side it is on comes to the camera.)
    double turnFor(FacetSpec s, String id, double turn) =>
        limb ? -sideOf(s, id) * turn.abs() : turn;

    Future<FacetCharacter> make(CharacterDesign d, FacetLook look) async {
      expect(d.validate(), isEmpty, reason: d.name);
      return buildFacet(d.toSpec(), look: look);
    }

    if (name == 'A3') await _necklaceSheets(out, r, cleanO, ps1Close);
    if (name == 'M1') {
      await _materialSheet(out);
      await _piercingSheets(out, r, cleanO, ps1Close, only: 'materials');
      return;
    }
    if (name == 'P1') {
      await _piercingSheets(out, r, cleanO, ps1Close);
      return;
    }
    // (Earrings: on a Juno whose hair shows her ears.)
    final closeBase = batch.view == 'ear'
        ? junoDesign.copyWith(
            hair: 'highPonytail',
            face: FaceDesign.fromJson({
              ...junoDesign.face.toJson(),
              'ears': true,
            }),
          )
        : junoDesign;
    if (batch.view == 'ear') {
      // The drops on their springs: the head shakes, a frame a column.
      const frames = 8;
      final ids = [
        for (final p in earringParts)
          if (p.movers != null) p.id,
      ];
      final s = _Sheet(
        frames,
        ids.length,
        200,
        200,
        'A2 on their springs: the head turns and tips, every 1/8 s (clean)',
      );
      for (final (row, id) in ids.indexed) {
        final d = _wear(closeBase, batch.slot, id, row % 3);
        final c = await make(d, FacetLook.clean);
        final (target, dist) = view(d.toSpec());
        _aPose(c);
        var t = 0.0;
        for (var f = 0; f < frames; f++) {
          for (var k = 0; k < 15; k++) {
            t += 1 / 120;
            c.joints['head']!.rotation = euler(
              0,
              28 * math.sin(2 * math.pi * 1.1 * t),
              10 * math.sin(2 * math.pi * 0.8 * t),
            );
            c.animate(t);
          }
          s.cell(
            r,
            c.root,
            f,
            row,
            target,
            dist,
            cleanO,
            label: f == 0 ? FacetParts.find(batch.slot, id)!.label : null,
          );
        }
        c.dispose();
      }
      await s.save('$out/${name}_swing.png');
    }

    // Close up on Juno.
    {
      final s = _Sheet(
        backToo ? 7 : 5,
        batch.items.length,
        250,
        250,
        '$name close up on Juno: ${[for (final id in batch.items) () {
            final sp = _wear(closeBase, batch.slot, id).toSpec();
            return '${FacetParts.spent(sp)[batch.slot]}';
          }()].join(', ')} triangles',
      );
      for (final (row, id) in batch.items.indexed) {
        final d = _wear(closeBase, batch.slot, id);
        final clean = await make(d, FacetLook.clean);
        final ps1 = await make(d, FacetLook.ps1);
        final label = FacetParts.find(batch.slot, id)!.label;
        for (final (col, turn, c, o, tag) in [
          (0, 0.0, clean, cleanO, label),
          (1, -35.0, clean, cleanO, '3/4'),
          (2, 90.0, clean, cleanO, 'side'),
          (3, 35.0, ps1, ps1Close, '3/4, PS1'),
          (4, 0.0, ps1, ps1Close, 'front, PS1'),
          if (backToo) ...[
            (5, 180.0, clean, cleanO, 'back'),
            (6, 140.0, clean, cleanO, 'from behind'),
          ],
        ]) {
          _aPose(c);
          final sp = d.toSpec();
          final at = turnFor(sp, id, turn);
          final (target, dist) = viewAt(sp, id, at);
          _turn(c, at);
          s.cell(r, c.root, col, row, target, dist, o, label: tag);
        }
        clean.dispose();
        ps1.dispose();
      }
      await s.save('$out/${name}_close.png');
    }

    // Colourways.
    {
      final most = [
        for (final id in batch.items)
          FacetParts.find(batch.slot, id)!.colorways.length,
      ].reduce(math.max);
      final s = _Sheet(
        most,
        batch.items.length,
        200,
        200,
        '$name colourways (PS1 textures, drawn steady)',
      );
      for (final (row, id) in batch.items.indexed) {
        final part = FacetParts.find(batch.slot, id)!;
        for (final (col, way) in part.colorways.indexed) {
          final d = _wear(closeBase, batch.slot, id, col);
          final c = await make(d, FacetLook.ps1);
          final at = turnFor(d.toSpec(), id, col.isEven ? 30 : 60);
          final (target, dist) = viewAt(
            d.toSpec(),
            id,
            limb ? at : (col.isEven ? 20 : -20),
          );
          _aPose(c);
          _turn(c, limb ? at : (col.isEven ? 20 : -20));
          s.cell(r, c.root, col, row, target, dist, cleanO, label: way.name);
          c.dispose();
        }
      }
      await s.save('$out/${name}_ways.png');
    }

    // On the others; under hats; with other hair and eyes.
    {
      FaceDesign eared(CharacterDesign d) =>
          FaceDesign.fromJson({...d.face.toJson(), 'ears': true});
      final deep = junoDesign.copyWith(
        hair: 'buzzCut',
        face: eared(junoDesign),
        colors: {
          ...junoDesign.colors,
          ColorChannel.skin: 0xFF5E3A24,
          ColorChannel.skinShade: 0xFF452818,
        },
      );
      final cast = batch.view == 'ear'
          ? <(String, CharacterDesign)>[
              ('Juno, her bob over the ears', junoDesign),
              ('Kei', keiDesign),
              ('Bo', boDesign),
              ('Deep skin, buzz cut', deep),
              ('Kei, slicked back', keiDesign.copyWith(hair: 'slickedBack')),
              ('Juno, hime cut', junoDesign.copyWith(hair: 'himeCut')),
              ('Bo, mullet', boDesign.copyWith(hair: 'mullet')),
              ('Random 3', CharacterDesign.random(3)),
              ('Random 8', CharacterDesign.random(8)),
            ]
          : <(String, CharacterDesign)>[
              ('Kei', keiDesign),
              ('Bo', boDesign),
              (
                'Juno, bucket hat',
                junoDesign.copyWith(
                  accessories: {PartSlot.head: 'hat_bucket_soft'},
                ),
              ),
              (
                'Kei, snapback',
                keiDesign.copyWith(
                  accessories: {PartSlot.head: 'hat_snapback_flat'},
                ),
              ),
              ('Juno, afro', junoDesign.copyWith(hair: 'afro')),
              ('Juno, hime cut', junoDesign.copyWith(hair: 'himeCut')),
              ('Kei, 80s mane', keiDesign.copyWith(hair: 'mane80s')),
              (
                'Juno, sharp eyes',
                junoDesign.copyWith(face: _eyes(junoDesign.face, 'sharp')),
              ),
              (
                'Bo, round eyes',
                boDesign.copyWith(face: _eyes(boDesign.face, 'round')),
              ),
            ];
      final s = _Sheet(
        cast.length,
        batch.items.length,
        200,
        200,
        '$name on the cast (clean; every body, hats, hair and eye styles)',
      );
      for (final (row, id) in batch.items.indexed) {
        for (final (col, (who, base)) in cast.indexed) {
          final d = _wear(base, batch.slot, id, (row + col) % 2);
          if (d.validate().isNotEmpty) continue;
          final c = await make(d, FacetLook.clean);
          final at = limb
              ? turnFor(d.toSpec(), id, col.isEven ? 30 : 70)
              : (col.isEven ? 25.0 : -25.0);
          final (target, dist) = viewAt(d.toSpec(), id, at);
          _aPose(c);
          _turn(c, at);
          s.cell(r, c.root, col, row, target, dist * 1.08, cleanO, label: who);
          c.dispose();
        }
      }
      await s.save('$out/${name}_cast.png');
    }

    // Whole figures.
    {
      final picks = [
        for (var i = 0; i < batch.items.length; i += 2) batch.items[i],
      ];
      final s = _Sheet(
        picks.length,
        4,
        230,
        400,
        '$name on whole figures: standing (clean, PS1), '
        'dancing (clean, PS1)',
      );
      final bases = [junoDesign, keiDesign, boDesign];
      for (final (col, id) in picks.indexed) {
        final d = _wear(bases[col % 3], batch.slot, id);
        final sp = d.toSpec();
        final mid = Vector3(0, sp.height * 0.5, 0);
        final dist = sp.height * 2.1 + 0.5;
        final clean = await make(d, FacetLook.clean);
        final ps1 = await make(d, FacetLook.ps1);
        final label = FacetParts.find(batch.slot, id)!.label;
        for (final (row, c, o, dance) in [
          (0, clean, cleanO, false),
          (1, ps1, ps1O, false),
          (2, clean, cleanO, true),
          (3, ps1, ps1O, true),
        ]) {
          if (dance) {
            _move(c, 'shimmy', 0.2 + col * 0.11);
            _turn(c, 25);
          } else {
            _aPose(c);
            _turn(c, col.isEven ? 15 : -30);
          }
          s.cell(r, c.root, col, row, mid, dist, o, lift: 0.15, label: label);
        }
        clean.dispose();
        ps1.dispose();
      }
      await s.save('$out/${name}_bodies.png');
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
