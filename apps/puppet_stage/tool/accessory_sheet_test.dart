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
      _ => (Vector3(0, s.chinY + s.head.height * 0.5, 0), 0.95),
    };
    Future<FacetCharacter> make(CharacterDesign d, FacetLook look) async {
      expect(d.validate(), isEmpty, reason: d.name);
      return buildFacet(d.toSpec(), look: look);
    }

    // Close up on Juno.
    {
      final s = _Sheet(
        5,
        batch.items.length,
        250,
        250,
        '$name close up on Juno: ${[for (final id in batch.items) () {
            final sp = _wear(junoDesign, batch.slot, id).toSpec();
            return '${FacetParts.spent(sp)[batch.slot]}';
          }()].join(', ')} triangles',
      );
      for (final (row, id) in batch.items.indexed) {
        final d = _wear(junoDesign, batch.slot, id);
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
          final d = _wear(junoDesign, batch.slot, id, col);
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
      final cast = <(String, CharacterDesign)>[
        ('Kei', keiDesign),
        ('Bo', boDesign),
        (
          'Juno, bucket hat',
          junoDesign.copyWith(accessories: {PartSlot.head: 'hat_bucket_soft'}),
        ),
        (
          'Kei, snapback',
          keiDesign.copyWith(accessories: {PartSlot.head: 'hat_snapback_flat'}),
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
