// The hair library (package:character_kit/facet.dart: the hair slot's
// parts beyond the base set's): each style all round on Juno, in the PS1
// look, on the other bodies, and under hats.
//
//   flutter test tool/hair_sheet_test.dart --dart-define=OUT=/some/dir \
//     --dart-define=NAME=H1 --dart-define=HAIR=mane80s,bluntBob
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart' hide Channel;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cell = 230.0, cellH = 270.0, labelH = 20.0, headerH = 44.0, sideW = 130.0;
const grey = 0xFF8C8C90;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y, {
  double size = 12,
  bool bold = false,
  double width = 226,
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

/// Who, how drawn, turned how far (degrees), head tipped (degrees), label.
typedef Cell = (CharacterDesign, FacetLook, double, double, String);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'H1');
  const pick = String.fromEnvironment(
    'HAIR',
    defaultValue: 'mane80s,bluntBob,himeCut,heroSpikes',
  );
  const beards = bool.fromEnvironment('BEARDS');
  const colours = bool.fromEnvironment('COLOURS');
  const jewels = bool.fromEnvironment('JEWELS');
  const hatId = String.fromEnvironment('HAT');
  const clean = FacetLook.clean, ps1 = FacetLook.ps1;

  test('hair sheet', () async {
    final l = FontLoader('Inter');
    for (final w in ['Regular', 'Bold']) {
      final f = File('/usr/share/fonts/opentype/inter/Inter-$w.otf');
      if (f.existsSync()) {
        l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await l.load();
    final ids = pick.split(',');
    CharacterDesign on(CharacterDesign d, String hair, [String? hat]) {
      // (Ears show or not as the style says; no hat of the hair's own.)
      final part = FacetParts.hair(hair)!;
      return d.copyWith(
        hair: hair,
        face: FaceDesign.fromJson({
          ...d.face.toJson(), // (Cut to the scalp, the ears show whatever the sides are.)
          'ears': part.sidePaint || part.sideHair > 1,
        }),
        accessories: {PartSlot.head: ?hat},
      );
    }

    const deep = 0xFF5E3A24, brown = 0xFF8A5438, darkest = 0xFF46291A;
    const black = 0xFF2A2226, darkBrown = 0xFF40281C, honey = 0xFFD9A441;
    // Deep and dark-brown skin, natural and dyed hair: who wears the
    // textured styles most.
    CharacterDesign skin(CharacterDesign d, String id, int skin, int hair) {
      final v = on(d, id);
      return v.copyWith(
        colors: {
          for (final e in v.colors.entries)
            if (!const {
              ColorChannel.skinShade,
              ColorChannel.blush,
              ColorChannel.hairShade,
              ColorChannel.hairLight,
            }.contains(e.key))
              e.key: e.value,
          ColorChannel.skin: skin,
          ColorChannel.hair: hair,
          // (A style with a colouring of its own is shown in it.)
          ...?FacetParts.hair(id)!.colorways.firstOrNull?.colors,
          if (hair == honey) ColorChannel.hairRoots: black,
        },
      );
    }

    final rows = <List<Cell>>[
      for (final id in ids) ...[
        [
          (on(junoDesign, id), clean, 0, 0, 'front'),
          (on(junoDesign, id), clean, 35, 0, 'three-quarter'),
          (on(junoDesign, id), clean, 90, 0, 'side'),
          (on(junoDesign, id), clean, 180, 0, 'back'),
          (on(junoDesign, id), clean, -35, 22, 'head tipped'),
          (on(junoDesign, id), ps1, 25, 0, 'PS1'),
          (on(junoDesign, id), ps1, 150, 0, 'PS1, from behind'),
        ],
        [
          (on(keiDesign, id), clean, 25, 0, 'on Kei'),
          (on(keiDesign, id), ps1, -40, 0, 'on Kei, PS1'),
          (on(boDesign, id), clean, 25, 0, 'on Bo'),
          (on(boDesign, id), ps1, 140, 0, 'on Bo, PS1'),
          (on(junoDesign, id, 'hat_snapback_flat'), clean, 30, 0, 'snapback'),
          (on(junoDesign, id, 'hat_beanie_cuff'), clean, -30, 0, 'beanie'),
          (on(keiDesign, id, 'hat_bucket_soft'), clean, 150, 0, 'bucket hat'),
        ],
        [
          (skin(junoDesign, id, deep, black), clean, 0, 0, 'deep skin'),
          (skin(junoDesign, id, deep, black), clean, 35, 0, 'three-quarter'),
          (skin(junoDesign, id, deep, black), clean, 180, 0, 'back'),
          (skin(keiDesign, id, brown, darkBrown), clean, 25, 0, 'brown skin'),
          (skin(keiDesign, id, brown, darkBrown), ps1, 150, 0, 'PS1, behind'),
          (skin(boDesign, id, darkest, black), clean, -25, 12, 'dark skin'),
          (skin(junoDesign, id, deep, honey), ps1, 25, 0, 'dyed, PS1'),
        ],
      ],
    ];
    final styled = rows.length;
    // Facial hair (BEARDS=true): each kind on Kei, Bo and deeper skin.
    if (beards) {
      CharacterDesign bearded(CharacterDesign d, String kind) => d.copyWith(
        face: FaceDesign.fromJson({...d.face.toJson(), 'beard': kind}),
      );
      for (final f in beardStyles) {
        final kei = bearded(keiDesign, f.id), bo = bearded(boDesign, f.id);
        final dk = bearded(skin(keiDesign, 'buzzCut', deep, black), f.id);
        final db = bearded(skin(boDesign, 'locsHighTop', brown, black), f.id);
        final dy = bearded(skin(keiDesign, 'spongeHighTop', deep, honey), f.id);
        rows.add([
          (kei, clean, 0, 0, '${f.label}: Kei'),
          (kei, clean, 40, 0, 'three-quarter'),
          (kei, ps1, 80, 0, 'side, PS1'),
          (bo, clean, 0, 0, 'Bo'),
          (dk, clean, 0, 0, 'deep skin, buzz cut'),
          (db, ps1, -35, 0, 'brown skin, PS1'),
          (dy, clean, 60, 0, 'dyed top: beard in its roots'),
        ]);
      }
    }
    // Hair colours (COLOURS=true): every colourway in the first style,
    // on skins from across the range; then the beard tints.
    final dyed = rows.length;
    if (colours) {
      const tones = [1, 7, 3, 9, 5, 0, 8, 12, 4, 6, 15];
      CharacterDesign coloured(int i, Colorway w) {
        final v = on(i.isEven ? junoDesign : keiDesign, ids[i % ids.length]);
        return v.copyWith(
          colors: {
            for (final e in v.colors.entries)
              if (!const {
                ColorChannel.skinShade,
                ColorChannel.hairShade,
                ColorChannel.hairLight,
                ColorChannel.blush,
              }.contains(e.key))
                e.key: e.value,
            ColorChannel.skin: skinTones[tones[i % tones.length]].color,
            ...w.colors,
          },
        );
      }

      for (var i = 0; i < hairColorways.length; i += 7) {
        rows.add([
          for (final (k, w) in hairColorways.skip(i).take(7).indexed)
            (
              coloured(i + k, w),
              (i + k) % 4 == 3 ? ps1 : clean,
              const [0.0, 30.0, -30.0, 150.0][(i + k) % 4],
              0.0,
              w.name,
            ),
        ]);
      }
      for (var i = 0; i < beardColors.length; i += 7) {
        rows.add([
          for (final (k, (label, tint)) in beardColors.skip(i).take(7).indexed)
            () {
              final n = i + k;
              final d = skin(
                n.isEven ? boDesign : keiDesign,
                n.isEven ? 'buzzCut' : 'slickedBack',
                skinTones[tones[(n + 3) % tones.length]].color,
                hairColorways[(n * 5) % 8].colors[ColorChannel.hair]!,
              );
              return (
                d.copyWith(
                  face: FaceDesign.fromJson({
                    ...d.face.toJson(),
                    'beard': const ['fullBeard', 'goatee', 'moustache'][n % 3],
                    'beardColor': tint,
                  }),
                ),
                n % 4 == 3 ? ps1 : clean,
                n.isEven ? 0.0 : 30.0,
                0.0,
                'Beard: $label',
              );
            }(),
        ]);
      }
    }
    // Hair jewellery (JEWELS=true): each kind on the roped styles asked
    // for, in its colourways.
    final jewelled = rows.length;
    if (jewels) {
      for (final part in FacetParts.inSlot(PartSlot.locks)) {
        CharacterDesign worn(int i, double turn) {
          final id = ids[i % ids.length];
          final base = i.isEven
              ? skin(junoDesign, id, i % 4 == 0 ? deep : brown, black)
              : skin(keiDesign, id, darkest, i % 3 == 0 ? honey : darkBrown);
          return base.copyWith(
            accessories: {PartSlot.locks: part.id},
            colors: {
              ...base.colors,
              ...part.colorways[i % part.colorways.length].colors,
            },
          );
        }

        rows.add([
          for (final (i, turn) in const [
            0.0,
            35.0,
            180.0,
            20.0,
            150.0,
            -30.0,
            160.0,
          ].indexed)
            (
              worn(i, turn),
              i == 4 || i == 6 ? ps1 : clean,
              turn,
              0.0,
              '${i == 0 ? '${part.label}: ' : ''}'
                  '${part.colorways[i % part.colorways.length].name}',
            ),
        ]);
      }
    }
    // A head item (HAT=its id): over several hair styles, in its
    // colourways, from all round.
    final hatted = rows.length;
    if (hatId != '') {
      final part = FacetParts.find(PartSlot.head, hatId)!;
      const under = ['waves360', 'cornrows', 'buzzCut', 'locsLong', 'afro'];
      CharacterDesign worn(int i) {
        final base = skin(
          [keiDesign, boDesign, junoDesign][i % 3],
          under[i % under.length],
          const [deep, brown, darkest, 0xFFD49A6C][i % 4],
          black,
        );
        return base.copyWith(
          accessories: {PartSlot.head: hatId},
          colors: {
            ...base.colors,
            ...part.colorways[i % part.colorways.length].colors,
          },
        );
      }

      for (var r = 0; r < 2; r++) {
        rows.add([
          for (final (k, turn) in const [
            0.0,
            35.0,
            90.0,
            180.0,
            150.0,
            -30.0,
            200.0,
          ].indexed)
            (
              worn(r * 7 + k),
              k == 4 ? ps1 : clean,
              turn,
              k == 5 ? 12.0 : 0.0,
              '${r == 0 && k == 0 ? '${part.label}: ' : ''}'
                  '${part.colorways[(r * 7 + k) % part.colorways.length].name}',
            ),
        ]);
      }
    }
    final toned = rows.length;
    // The skin tones (natural, then the others), in the first style.
    for (var i = 0; i < skinTones.length; i += 7) {
      rows.add([
        for (final t in skinTones.skip(i).take(7))
          (
            skin(
              junoDesign,
              ids.first,
              t.color,
              t.human ? black : shadeColor(t.color, 0.45),
            ),
            (skinTones.indexOf(t) % 3 == 2) ? ps1 : clean,
            skinTones.indexOf(t).isEven ? 0.0 : 25.0,
            0.0,
            t.label,
          ),
      ]);
    }
    final cols = rows.map((r) => r.length).reduce(math.max);
    final w = sideW + cell * cols, h = headerH + (cellH + labelH) * rows.length;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(grey),
    );
    final r = Renderer();
    for (final (j, row) in rows.indexed) {
      final y = headerH + j * (cellH + labelH);
      if (beards && j == styled) {
        _text(canvas, 'Facial hair', 8, y + 90, bold: true, width: sideW - 12);
      }
      if (colours && j == dyed) {
        _text(
          canvas,
          'Hair colours\nand beard tints',
          8,
          y + 90,
          bold: true,
          width: sideW - 12,
        );
      }
      if (jewels && j == jewelled) {
        _text(
          canvas,
          'Hair jewellery',
          8,
          y + 90,
          bold: true,
          width: sideW - 12,
        );
      }
      if (hatId != '' && j == hatted) {
        _text(canvas, hatId, 8, y + 90, bold: true, width: sideW - 12);
      }
      if (j == toned) {
        _text(canvas, 'Skin tones', 8, y + 90, bold: true, width: sideW - 12);
      }
      if (j < styled && j % 3 == 0) {
        final part = FacetParts.hair(ids[j ~/ 3])!;
        final tris = FacetModel.build(on(junoDesign, part.id).toSpec())
            .parts['hair']
            ?.mesh
            .triangleCount;
        _text(
          canvas,
          '${part.id}\n${part.label}\n$tris triangles',
          8,
          y + 90,
          bold: true,
          width: sideW - 12,
        );
      }
      for (final (i, (d, look, turn, tip, label)) in row.indexed) {
        expect(d.validate(), isEmpty, reason: label);
        final spec = d.toSpec();
        final c = await buildFacet(spec, look: look);
        c.root.rotation = Quaternion.axisAngle(
          Vector3(0, 1, 0),
          turn * math.pi / 180,
        );
        if (tip != 0) {
          c.joints['head']!.rotation =
              Quaternion.axisAngle(Vector3(1, 0, 0), tip * math.pi / 180) *
              Quaternion.axisAngle(Vector3(0, 0, 1), 12 * math.pi / 180);
        }
        // (What hangs loose settles where the pose leaves it.)
        for (var t = 0.0; t < 2.5; t += 1 / 30) {
          c.animate(t);
        }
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
        canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cell, cellH));
        final hy = spec.height - spec.head.height * 0.78;
        r.paint(
          canvas,
          const ui.Size(cell, cellH),
          scene,
          Camera(position: Vector3(0, hy + 0.1, 3.2), pitch: -0.03, fov: 15),
          look.render.copyWith(fog: false),
        );
        canvas.restore();
        r.clearCache();
        _text(canvas, label, x + 4, y + cellH + 2, size: 11);
        c.dispose();
      }
    }
    _text(canvas, 'Hair $name', 12, 10, size: 20, bold: true, width: 1200);
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/hair${name}_sheet.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
  }, timeout: const Timeout(Duration(minutes: 20)));
}
