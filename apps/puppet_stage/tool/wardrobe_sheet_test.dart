// Approval sheets for the wardrobe (package:character_kit/facet.dart:
// wardrobeParts, wardrobeOutfits; the build list is character_kit's
// WARDROBE_CATALOG.md). Per batch of new garments:
//   <name>_outfit.png  the look on Juno: front, 3/4, side, back and a
//                      dance move, clean and PS1
//   <name>_items.png   each garment close up: front, side, back, and PS1
//   <name>_bodies.png  the looks on the other body types and on random
//                      characters (one cut dresses every body)
//
//   flutter test tool/wardrobe_sheet_test.dart --dart-define=OUT=/some/dir
//       --dart-define=NAME=batch2   (which batch: see [_batches])
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show Character, euler;
import 'package:puppet_stage/src/moves.dart' show clipsFor, restPose;

const cellW = 320.0, cellH = 440.0, headerH = 44.0;
const grey = 0xFF8C8C90;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 13,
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
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1200));
  c.drawParagraph(p, ui.Offset(x, y));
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
}) {
  canvas.save();
  canvas.translate(x, y);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cellW, cellH));
  r.paint(
    canvas,
    const ui.Size(cellW, cellH),
    _stage(actor),
    Camera(
      position: target + Vector3(0, lift, distance),
      pitch: -math.atan2(lift, distance),
      fov: fov,
    ),
    o,
  );
  canvas.restore();
  r.clearCache();
}

void _turn(FacetCharacter c, double degrees) => c.root.rotation =
    Quaternion.axisAngle(Vector3(0, 1, 0), degrees * math.pi / 180);

void _aPose(FacetCharacter c) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  c.joints['lowerArmL']!.rotation = euler(-8, 0, 0);
  c.joints['lowerArmR']!.rotation = euler(-8, 0, 0);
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

class _Sheet {
  _Sheet(this.cols, this.rows, this.title) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    _text(canvas, title, 12, 10, size: title.length > 90 ? 12 : 20, bold: true);
  }
  final int cols, rows;
  final String title;
  final rec = ui.PictureRecorder();
  late final canvas = ui.Canvas(rec);
  double get w => cellW * cols;
  double get h => headerH + cellH * rows;

  void label(String s, int col, int row, {double up = 24}) =>
      _text(canvas, s, col * cellW + 10, headerH + row * cellH + cellH - up);

  Future<void> save(String path) async {
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  }
}

/// What a batch's sheets show: the looks on Juno (the first is the main
/// one), the garments close up (what, the look it is shown in, and
/// whether the camera is on the torso, the legs or the feet), and the
/// looks the other bodies wear.
typedef _Batch = ({
  List<String> looks,
  List<(String, String, String)> items,
  List<String> bodies,
});

const _batches = <String, _Batch>{
  'batch1': (
    looks: ['tee_and_jeans'],
    items: [
      ('Oversized tee', 'tee_and_jeans', 'torso'),
      ('Baggy jeans', 'tee_and_jeans', 'legs'),
      ('Chunky sneakers', '', 'feet'),
    ],
    bodies: ['tee_and_jeans_night', 'tee_and_jeans_butter', 'tee_and_jeans'],
  ),
  'batch2': (
    looks: ['crew_track', 'crew_track_zipped'],
    items: [
      ('Track jacket, open', 'crew_track', 'torso'),
      ('Track jacket, zipped', 'crew_track_zipped', 'torso'),
      ('Track pants', 'crew_track', 'legs'),
    ],
    bodies: ['crew_track_tangerine', 'crew_track_night', 'crew_track'],
  ),
  'batch3': (
    looks: ['bucket_tee', 'crew_track_snapback'],
    items: [
      ('Bucket hat', 'bucket_tee', 'head'),
      ('Snapback', 'crew_track_snapback', 'head'),
      ('Snapback, backwards', 'crew_track_snapback_back', 'head'),
      ('Beanie', 'beanie_tee', 'head'),
      ('Medallion chain', 'bucket_tee', 'torso'),
    ],
    bodies: [
      'crew_track_snapback',
      'beanie_tee',
      'bucket_tee',
      'crew_track_snapback_back',
    ],
  ),
  'batch4': (
    looks: ['windbreaker_jeans', 'windbreaker_track'],
    items: [
      ('Windbreaker, open', 'windbreaker_jeans', 'torso'),
      ('Windbreaker, zipped', 'windbreaker_track', 'torso'),
      ('Work boots, crew socks', '+boots', 'ankles'),
      ('Boots under track pants', 'windbreaker_track', 'ankles'),
      ('Boots under baggy jeans', 'windbreaker_jeans', 'ankles'),
      ('Snapback: thicker peak', 'windbreaker_track', 'head'),
      ('Bucket hat: under side', 'windbreaker_rain', 'head'),
    ],
    bodies: [
      'windbreaker_rwb',
      'windbreaker_rain',
      'windbreaker_jeans',
      'windbreaker_track',
    ],
  ),
  // Fun hats: over a plain look ('<look>+<hat id>': the hat in its first
  // colourway).
  'fun1': (
    looks: ['tee_and_jeans+hat_propeller_beanie', 'crew_track+hat_antennae'],
    items: [
      ('Propeller beanie', 'tee_and_jeans+hat_propeller_beanie', 'tallhead'),
      ('Alien antennae', 'crew_track+hat_antennae', 'tallhead'),
      ('Top hat', 'tee_and_jeans_night+hat_top', 'tallhead'),
      ('Dunce cone', 'tee_and_jeans_butter+hat_dunce_cone', 'tallhead'),
    ],
    bodies: [
      'tee_and_jeans+hat_propeller_beanie',
      'crew_track+hat_antennae',
      'tee_and_jeans_night+hat_top',
      'tee_and_jeans_butter+hat_dunce_cone',
    ],
  ),
  'fun2': (
    looks: ['tee_and_jeans+hat_wizard', 'crew_track+hat_hatter'],
    items: [
      ("Hatter's hat", 'crew_track+hat_hatter', 'tallhead'),
      ('Fedora', 'tee_and_jeans_night+hat_fedora_band', 'tallhead'),
      ("Wizard's hat", 'tee_and_jeans+hat_wizard', 'tallhead'),
      ('UFO', 'tee_and_jeans_butter+hat_ufo', 'tallhead'),
      ('Halo', 'tee_and_jeans+hat_halo', 'tallhead'),
      ('Antennae (band over the hair)', 'crew_track+hat_antennae', 'tallhead'),
    ],
    bodies: [
      'crew_track+hat_hatter',
      'tee_and_jeans_night+hat_fedora_band',
      'tee_and_jeans+hat_wizard',
      'tee_and_jeans_butter+hat_ufo',
      'tee_and_jeans+hat_halo',
      'crew_track+hat_antennae',
    ],
  ),
  'fun3': (
    looks: ['tee_and_jeans+hat_rat_ears', 'crew_track+hat_crown_king'],
    items: [
      ('Skull cap', 'tee_and_jeans_night+hat_skull_cap', 'head'),
      ('Tied bandana', 'tee_and_jeans+hat_bandana_tied', 'head'),
      (
        'Cat-ear beanie',
        'tee_and_jeans_butter+hat_beanie_cat_ears',
        'tallhead',
      ),
      ('Rat ears', 'tee_and_jeans+hat_rat_ears', 'tallhead'),
      ("King's crown", 'crew_track+hat_crown_king', 'tallhead'),
      ("Queen's tiara", 'tee_and_jeans_night+hat_tiara_queen', 'tallhead'),
      ('UFO (lights on the rim)', 'tee_and_jeans_butter+hat_ufo', 'tallhead'),
    ],
    bodies: [
      'tee_and_jeans_night+hat_skull_cap',
      'tee_and_jeans+hat_bandana_tied',
      'tee_and_jeans_butter+hat_beanie_cat_ears',
      'tee_and_jeans+hat_rat_ears',
      'crew_track+hat_crown_king',
      'tee_and_jeans_night+hat_tiara_queen',
    ],
  ),
  'fun4': (
    looks: ['tee_and_jeans+hat_drinking', 'crew_track+hat_horns_ram'],
    items: [
      ('Cooking pot', 'tee_and_jeans_night+hat_cooking_pot', 'tallhead'),
      ('Conical straw hat', 'tee_and_jeans+hat_rice_cone', 'tallhead'),
      ('Big bow', 'tee_and_jeans_butter+hat_bow_big', 'tallhead'),
      ("Devil's horns", 'tee_and_jeans_night+hat_horns', 'tallhead'),
      ("Ram's horns", 'crew_track+hat_horns_ram', 'tallhead'),
      ('Drinking hat', 'tee_and_jeans+hat_drinking', 'tallhead'),
      (
        'Tiara (across the hairline)',
        'tee_and_jeans_night+hat_tiara_queen',
        'head',
      ),
      ('Rat ears (band shows)', 'tee_and_jeans+hat_rat_ears', 'tallhead'),
      ('Antennae (band shows)', 'crew_track+hat_antennae', 'tallhead'),
    ],
    bodies: [
      'tee_and_jeans_night+hat_cooking_pot',
      'tee_and_jeans+hat_rice_cone',
      'tee_and_jeans_butter+hat_bow_big',
      'tee_and_jeans_night+hat_horns',
      'crew_track+hat_horns_ram',
      'tee_and_jeans+hat_drinking',
    ],
  ),
  'fun5': (
    looks: ['tee_and_jeans+hat_squid', 'tee_and_jeans_night+hat_slime'],
    items: [
      ('Slime monster', 'tee_and_jeans_night+hat_slime', 'tallhead'),
      ('Squid', 'tee_and_jeans+hat_squid', 'tallhead'),
      ('Brain', 'tee_and_jeans_butter+hat_brain', 'tallhead'),
    ],
    bodies: [
      'tee_and_jeans_night+hat_slime',
      'tee_and_jeans+hat_squid',
      'tee_and_jeans_butter+hat_brain',
      'crew_track+hat_squid',
      'tee_and_jeans+hat_brain',
    ],
  ),
};

/// The look called [look] on [base]: an outfit's id, or one with a hat
/// added (`outfit+hat_id`).
CharacterDesign wear(String look, CharacterDesign base) {
  final at = look.indexOf('+hat_');
  if (at < 0) return wardrobeOutfit(look)!.on(base);
  final d = wardrobeOutfit(look.substring(0, at))!.on(base);
  final hat = FacetParts.find(PartSlot.head, look.substring(at + 1))!;
  return d
      .copyWith(accessories: {...d.accessories, PartSlot.head: hat.id})
      .withColorway(hat.colorways.first);
}

String labelOf(String look) {
  final at = look.indexOf('+hat_');
  if (at < 0) return wardrobeOutfit(look)!.label;
  return '${FacetParts.find(PartSlot.head, look.substring(at + 1))!.label} '
      '(${wardrobeOutfit(look.substring(0, at))!.label})';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'batch1');
  test('wardrobe sheets', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    // (batch2b: batch 2 again, after the clipping fixes.)
    final batch = _batches[name] ?? _batches[name.substring(0, 6)]!;
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    // (Shoes and socks on their own are shown under Juno's shorts.)
    CharacterDesign dressed(String look) => switch (look) {
      '' => junoDesign.copyWith(shoes: 'shoe_sneaker_white_chunky'),
      '+boots' => junoDesign.copyWith(
        shoes: 'shoe_work_boot_timber',
        socks: 'socks_crew_white',
        colors: {
          ...junoDesign.colors,
          ColorChannel.shoe: 0xFFC79A57,
          ColorChannel.sole: 0xFFD8B070,
        }..remove(ColorChannel.shoeShade),
      ),
      _ => wear(look, junoDesign),
    };
    final built = <String, (FacetCharacter, FacetCharacter)>{};
    Future<(FacetCharacter, FacetCharacter)> juno(String look) async {
      final d = dressed(look);
      expect(d.validate(), isEmpty, reason: look);
      final spec = d.toSpec();
      return built[look] ??= (
        await buildFacet(spec, look: FacetLook.clean),
        await buildFacet(spec),
      );
    }

    final spec0 = dressed(batch.looks.first).toSpec();
    final mid = Vector3(0, spec0.height * 0.5, 0);
    final dist = spec0.height * 2.1 + 0.5;

    // The looks on Juno.
    {
      final s = _Sheet(
        5,
        batch.looks.length * 2,
        [
          for (final id in batch.looks)
            () {
              final sp = dressed(id).toSpec();
              final n = FacetParts.spent(sp);
              return '${labelOf(id)}: '
                  '${FacetParts.triangleCount(sp)} triangles (top '
                  '${n[PartSlot.top]}, bottom ${n[PartSlot.bottom]}, shoes '
                  '${n[PartSlot.shoes]})';
            }(),
        ].join('\n'),
      );
      var row = 0;
      for (final id in batch.looks) {
        final (clean, ps1) = await juno(id);
        for (final (c, o, tag) in [
          (clean, cleanO, 'clean'),
          (ps1, ps1O, 'PS1'),
        ]) {
          for (final (col, turn, what) in [
            (0, 0.0, 'Front'),
            (1, 35.0, '3/4'),
            (2, 90.0, 'Side'),
            (3, 180.0, 'Back'),
          ]) {
            _aPose(c);
            _turn(c, turn);
            _cell(
              s.canvas,
              r,
              c.root,
              col * cellW,
              headerH + row * cellH,
              mid,
              dist,
              o,
              lift: 0.15,
            );
            s.label('$what ($tag)', col, row);
          }
          _move(c, 'shimmy', 0.2);
          _turn(c, 20);
          _cell(
            s.canvas,
            r,
            c.root,
            4 * cellW,
            headerH + row * cellH,
            mid,
            dist,
            o,
            lift: 0.15,
          );
          s.label('Move: shimmy ($tag)', 4, row);
          row++;
        }
      }
      await s.save('$out/${name}_outfit.png');
    }

    // Each garment close up, and the main look in motion.
    {
      final s = _Sheet(
        5,
        batch.items.length + 1,
        'Garments close up (on Juno)',
      );
      final views = {
        'torso': (
          Vector3(0, (spec0.hipsY + spec0.neckY) / 2 - 0.03, 0),
          1.75,
          0.05,
        ),
        'legs': (Vector3(0, spec0.hipsY * 0.5, 0), 2.6, 0.1),
        'feet': (Vector3(0, 0.1, 0.03), 1.05, 0.22),
        'ankles': (Vector3(0, 0.17, 0.03), 1.3, 0.2),
        'tallhead': (
          Vector3(0, spec0.chinY + spec0.head.height * 0.95, 0),
          1.9,
          0.06,
        ),
        'head': (
          Vector3(0, spec0.chinY + spec0.head.height * 0.55, 0),
          1.25,
          0.06,
        ),
      };
      for (final (row, (what, look, view)) in batch.items.indexed) {
        final (cc, pp) = await juno(look);
        final (target, d, lift) = views[view]!;
        for (final (col, turn, c, o, tag) in [
          (0, 0.0, cc, cleanO, 'front'),
          (1, 90.0, cc, cleanO, 'side'),
          (2, 180.0, cc, cleanO, 'back'),
          (3, -40.0, cc, cleanO, '3/4'),
          (4, 35.0, pp, ps1O, '3/4, PS1'),
        ]) {
          _aPose(c);
          _turn(c, turn);
          _cell(
            s.canvas,
            r,
            c.root,
            col * cellW,
            headerH + row * cellH,
            target,
            d,
            o,
            lift: lift,
          );
          s.label('$what: $tag', col, row);
        }
      }
      final (clean, _) = await juno(batch.looks.first);
      final last = batch.items.length;
      for (final (col, (id, t, turn)) in const [
        ('walk', 0.0, 60.0),
        ('cheer', 0.25, 20.0),
        ('crouch', 0.9, 50.0),
        ('kick', 0.4, 70.0),
        ('sit', 0.9, 60.0),
      ].indexed) {
        _move(clean, id, t);
        _turn(clean, turn);
        _cell(
          s.canvas,
          r,
          clean.root,
          col * cellW,
          headerH + last * cellH,
          mid - Vector3(0, 0.1, 0),
          dist,
          cleanO,
          lift: 0.15,
        );
        s.label('Move: $id', col, last);
      }
      await s.save('$out/${name}_items.png');
    }
    for (final (a, b) in built.values) {
      a.dispose();
      b.dispose();
    }

    // Moving parts through a dance: the same step, frame after frame
    // (the propeller turns, the antennae lag and swing back).
    final movingLooks = [
      for (final id in {...batch.looks, for (final i in batch.items) i.$2})
        if (id.isNotEmpty &&
            id != '+boots' &&
            FacetParts.moversOf(dressed(id).toSpec()).isNotEmpty)
          id,
    ];
    if (movingLooks.isNotEmpty) {
      const frames = 8, fps = 30.0, every = 4;
      final sheet = _Sheet(
        frames,
        movingLooks.length * 2,
        'Moving parts through a dance (running man, every ${every}th frame '
        'at ${fps.round()} a second); below it, standing still',
      );
      for (final (row, id) in movingLooks.indexed) {
        final c = await buildFacet(dressed(id).toSpec(), look: FacetLook.clean);
        final pc = Character(
          'human',
          c.root,
          c.joints,
          c.rest,
          c.hipsY,
          liftRef: FacetCharacter.liftRef,
        );
        final clip = clipsFor(pc)['runningMan']!;
        final sp = c.model.spec;
        for (final still in [false, true]) {
          c.animate(-10);
          for (var f = 0; f < frames * every; f++) {
            final t = f / fps;
            restPose(pc);
            if (!still) clip.apply(t % clip.duration);
            _turn(c, 20);
            c.animate(t);
            if (f % every != 0) continue;
            _cell(
              sheet.canvas,
              r,
              c.root,
              (f ~/ every) * cellW,
              headerH + (row * 2 + (still ? 1 : 0)) * cellH,
              Vector3(0, sp.chinY + sp.head.height * 0.8, 0),
              2.3,
              cleanO,
              lift: 0.06,
            );
            sheet.label(
              '${labelOf(id)} · ${t.toStringAsFixed(2)} s',
              f ~/ every,
              row * 2 + (still ? 1 : 0),
            );
          }
        }
        c.dispose();
      }
      await sheet.save('$out/${name}_motion.png');
    }

    // One cut, every body: the looks on the base set and random bodies.
    {
      final looks = batch.bodies;
      final people = <(String, CharacterDesign)>[
        for (final (i, (who, d)) in [
          ('Juno', junoDesign),
          ('Juno', junoDesign),
          ('Kei', keiDesign),
          ('Kei', keiDesign),
          ('Bo', boDesign),
          ('Bo', boDesign),
          for (final seed in [
            3,
            8,
            12,
            21,
            if (looks.length > 4) ...[5, 14],
          ])
            ('Random $seed', CharacterDesign.random(seed)),
          if (looks.length > 4) ...[
            ('Kei', keiDesign),
            ('Bo', boDesign),
            ('Juno', junoDesign),
          ],
        ].indexed)
          (who, wear(looks[i % looks.length], d)),
      ];
      final s = _Sheet(
        5,
        (people.length / 5).ceil(),
        'One cut on every body (clean)',
      );
      for (final (i, (who, d)) in people.indexed) {
        expect(d.validate(), isEmpty, reason: who);
        final c = await buildFacet(d.toSpec(), look: FacetLook.clean);
        _aPose(c);
        _turn(c, i.isEven ? 25 : -25);
        // (Everyone at one scale.)
        _cell(
          s.canvas,
          r,
          c.root,
          (i % 5) * cellW,
          headerH + (i ~/ 5) * cellH,
          Vector3(0, 0.86, 0),
          4.3,
          cleanO,
          lift: 0.15,
        );
        s.label(
          '$who (${d.body}, hair ${d.hair}) · '
          '${c.model.triangleCount} triangles',
          i % 5,
          i ~/ 5,
        );
        c.dispose();
      }
      await s.save('$out/${name}_bodies.png');
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
