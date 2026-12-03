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
    final batch = _batches[name]!;
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    // (A close-up at the size the PS1 look would show a head in a
    // waist-up shot.)
    final ps1Close = FacetLook.ps1.render.copyWith(lowRes: 110, fog: false);

    (Vector3, double) view(FacetSpec s) => switch (batch.view) {
      'ear' => (Vector3(0, s.chinY + s.head.height * 0.42, 0), 0.8),
      'chest' => (Vector3(0, s.chestY + 0.02 * s.height, 0), 0.72),
      _ => (Vector3(0, s.chinY + s.head.height * 0.5, 0), 0.95),
    };
    Future<FacetCharacter> make(CharacterDesign d, FacetLook look) async {
      expect(d.validate(), isEmpty, reason: d.name);
      return buildFacet(d.toSpec(), look: look);
    }

    if (name == 'A3') await _necklaceSheets(out, r, cleanO, ps1Close);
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
        batch.view == 'ear' ? 7 : 5,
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
        final (target, dist) = view(d.toSpec());
        final label = FacetParts.find(batch.slot, id)!.label;
        for (final (col, turn, c, o, tag) in [
          (0, 0.0, clean, cleanO, label),
          (1, -35.0, clean, cleanO, '3/4'),
          (2, 90.0, clean, cleanO, 'side'),
          (3, 35.0, ps1, ps1Close, '3/4, PS1'),
          (4, 0.0, ps1, ps1Close, 'front, PS1'),
          if (batch.view == 'ear') ...[
            (5, 180.0, clean, cleanO, 'back'),
            (6, 140.0, clean, cleanO, 'from behind'),
          ],
        ]) {
          _aPose(c);
          _turn(c, turn);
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
          final (target, dist) = view(d.toSpec());
          _aPose(c);
          _turn(c, col.isEven ? 20 : -20);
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
          final (target, dist) = view(d.toSpec());
          _aPose(c);
          _turn(c, col.isEven ? 25 : -25);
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
