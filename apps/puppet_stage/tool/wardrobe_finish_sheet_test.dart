// Painted against real cloth: the wardrobe's looks with every slot's
// cloth painted (the default), from the Fabric Lab's photo tiles, and
// from its pixel redraws (FabricFinish), side by side.
//   batchT_outfits.png  two looks on Juno: front, 3/4 and back per
//                       finish, clean and PS1
//   batchT_closeups.png garments close up: the three finishes, clean
//                       and PS1
//   batchT_pages.png    the PS1 body page (128 x 128) per finish
//   batchT2_defaults.png all painted against each garment's default
//   batchT2_beanie.png  the beanie's three finishes
//   (--dart-define=DEFAULTS_ONLY=true: only the last two)
//
//   flutter test tool/wardrobe_finish_sheet_test.dart --dart-define=OUT=/dir
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puppet_stage/src/cast.dart' show euler;

const grey = 0xFF8C8C90;
const headerH = 40.0;

void _text(ui.Canvas c, String s, double x, double y, {double size = 12}) {
  final pb =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(fontFamily: 'Inter', fontSize: size),
        )
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
        ..addText(s);
  final p = pb.build()..layout(const ui.ParagraphConstraints(width: 1800));
  c.drawParagraph(p, ui.Offset(x, y));
}

void _shot(
  ui.Canvas canvas,
  Renderer r,
  FacetCharacter c,
  double x,
  double y,
  double w,
  double h,
  Vector3 target,
  double distance,
  double turn,
  RenderOptions o, {
  double lift = 0.12,
}) {
  c.restPose();
  c.joints['upperArmL']!.rotation = euler(0, 0, 24);
  c.joints['upperArmR']!.rotation = euler(0, 0, -24);
  c.root.rotation = Quaternion.axisAngle(
    Vector3(0, 1, 0),
    turn * math.pi / 180,
  );
  final scene = Scene(
    sky: grey,
    ambient: 0xFFB4B4B8,
    sunDirection: Vector3(0.45, -0.6, -0.66),
    sunColor: 0xFF5C5A54,
    fogNear: 50,
    fogFar: 90,
  )..root.add(c.root);
  canvas.save();
  canvas.translate(x, y);
  canvas.clipRect(ui.Rect.fromLTWH(0, 0, w, h));
  r.paint(
    canvas,
    ui.Size(w, h),
    scene,
    Camera(
      position: target + Vector3(0, lift, distance),
      pitch: -math.atan2(lift, distance),
      fov: 30,
    ),
    o,
  );
  canvas.restore();
  r.clearCache();
}

Future<void> _save(
  ui.PictureRecorder rec,
  double w,
  double h,
  String path,
) async {
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  test('finish sheets', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    Directory(out).createSync(recursive: true);
    final r = Renderer();
    final cleanO = FacetLook.clean.render.copyWith(fog: false);
    final ps1O = FacetLook.ps1.render.copyWith(lowRes: 220, fog: false);
    const finishes = FabricFinish.values;
    CharacterDesign dressed(String look) => switch (look) {
      '+boots' => junoDesign.copyWith(
        shoes: 'shoe_work_boot_timber',
        socks: 'socks_crew_white',
        colors: {
          ...junoDesign.colors,
          ColorChannel.shoe: 0xFFC79A57,
          ColorChannel.sole: 0xFFD8B070,
        }..remove(ColorChannel.shoeShade),
      ),
      '+sneakers' => junoDesign.copyWith(shoes: 'shoe_sneaker_white_chunky'),
      _ => wardrobeOutfit(look)!.on(junoDesign),
    };

    // Before and after: all painted against each garment's own default
    // finish (FacetPart.defaultFinish), and the beanie's three finishes.
    {
      const looks = ['windbreaker_jeans', 'crew_track_snapback', 'beanie_tee'];
      const cw = 200.0, ch = 300.0;
      final w = cw * 6, h = headerH + looks.length * 2 * ch;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(grey),
      );
      _text(canvas, 'BEFORE: everything painted', 10, 10, size: 16);
      _text(
        canvas,
        'AFTER: each garment in its own default finish',
        3 * cw + 10,
        10,
        size: 16,
      );
      for (final (li, look) in looks.indexed) {
        for (final (fi, d) in [
          dressed(look).withFinish(FabricFinish.painted),
          dressed(look),
        ].indexed) {
          final spec = d.toSpec();
          for (final (row, lookKind, o) in [
            (0, FacetLook.clean, cleanO),
            (1, FacetLook.ps1, ps1O),
          ]) {
            final c = await buildFacet(spec, look: lookKind);
            for (final (vi, turn) in [0.0, 35.0, 180.0].indexed) {
              _shot(
                canvas,
                r,
                c,
                (fi * 3 + vi) * cw,
                headerH + (li * 2 + row) * ch,
                cw,
                ch - 16,
                Vector3(0, spec.height * 0.5, 0),
                spec.height * 2.1 + 0.4,
                turn,
                o,
              );
            }
            _text(
              canvas,
              '${wardrobeOutfit(look)!.label} · ${lookKind.name}'
              '${fi == 1 ? ' · ${spec.finishes}' : ''}',
              fi * 3 * cw + 8,
              headerH + (li * 2 + row + 1) * ch - 18,
              size: 10,
            );
            c.dispose();
          }
        }
      }
      await _save(rec, w, h, '$out/batchT2_defaults.png');
    }
    {
      const cw = 280.0, ch = 300.0;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, cw * 6, headerH + ch),
        ui.Paint()..color = const ui.Color(grey),
      );
      for (final (i, t) in [
        'painted · clean',
        'photo (A) · clean',
        'redraw (B, upright ribs) · clean',
        'painted · PS1',
        'photo (A) · PS1',
        'redraw (B, upright ribs) · PS1',
      ].indexed) {
        _text(canvas, t, i * cw + 10, 12, size: 14);
      }
      for (final (fi, fin) in finishes.indexed) {
        final spec = dressed('beanie_tee').withFinish(fin).toSpec();
        for (final (k, lookKind, o) in [
          (0, FacetLook.clean, cleanO),
          (1, FacetLook.ps1, ps1O),
        ]) {
          final c = await buildFacet(spec, look: lookKind);
          _shot(
            canvas,
            r,
            c,
            (k * 3 + fi) * cw,
            headerH,
            cw,
            ch - 4,
            Vector3(0, spec.chinY + spec.head.height * 0.62, 0),
            0.95,
            25,
            o,
            lift: 0.08,
          );
          c.dispose();
        }
      }
      await _save(rec, cw * 6, headerH + ch, '$out/batchT2_beanie.png');
    }
    if (const bool.fromEnvironment('DEFAULTS_ONLY')) return;

    // Whole looks.
    {
      const looks = ['windbreaker_jeans', 'crew_track_snapback', 'beanie_tee'];
      const cw = 200.0, ch = 300.0;
      final w = cw * 9, h = headerH + looks.length * 2 * ch;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(grey),
      );
      for (final (i, fin) in finishes.indexed) {
        _text(
          canvas,
          switch (fin) {
            FabricFinish.painted => 'PAINTED (now the default)',
            FabricFinish.photo => 'CLOTH FROM THE PHOTO (A)',
            FabricFinish.redraw => 'CLOTH FROM THE PIXEL REDRAW (B)',
          },
          i * 3 * cw + 10,
          10,
          size: 16,
        );
      }
      for (final (li, look) in looks.indexed) {
        for (final (fi, fin) in finishes.indexed) {
          final d = dressed(look).withFinish(fin);
          expect(d.validate(), isEmpty);
          final spec = d.toSpec();
          for (final (row, lookKind, o) in [
            (0, FacetLook.clean, cleanO),
            (1, FacetLook.ps1, ps1O),
          ]) {
            final c = await buildFacet(spec, look: lookKind);
            for (final (vi, turn) in [0.0, 35.0, 180.0].indexed) {
              _shot(
                canvas,
                r,
                c,
                (fi * 3 + vi) * cw,
                headerH + (li * 2 + row) * ch,
                cw,
                ch - 16,
                Vector3(0, spec.height * 0.5, 0),
                spec.height * 2.1 + 0.4,
                turn,
                o,
              );
            }
            _text(
              canvas,
              '${wardrobeOutfit(look)!.label} · ${lookKind.name}',
              fi * 3 * cw + 8,
              headerH + (li * 2 + row + 1) * ch - 18,
              size: 11,
            );
            c.dispose();
          }
        }
      }
      await _save(rec, w, h, '$out/batchT_outfits.png');
    }

    // Garments close up: three finishes clean, then the three in PS1.
    {
      final items =
          <(String, String, Vector3 Function(FacetSpec), double, double)>[
            (
              'Baggy jeans (denim)',
              'tee_and_jeans',
              (s) => Vector3(0, s.hipsY * 0.55, 0),
              1.9,
              20,
            ),
            (
              'Black jeans (black denim)',
              'tee_and_jeans_butter',
              (s) => Vector3(0, s.hipsY * 0.55, 0),
              1.9,
              20,
            ),
            (
              'Windbreaker (crinkle nylon)',
              'windbreaker_jeans',
              (s) => Vector3(0, (s.hipsY + s.neckY) / 2, 0),
              1.5,
              25,
            ),
            (
              'Track jacket (taffeta)',
              'crew_track_zipped',
              (s) => Vector3(0, (s.hipsY + s.neckY) / 2, 0),
              1.5,
              25,
            ),
            (
              'Tee (jersey) and medallion (metal)',
              'bucket_tee',
              (s) => Vector3(0, (s.hipsY + s.neckY) / 2 + 0.03, 0),
              1.3,
              0,
            ),
            (
              'Beanie (rib knit)',
              'beanie_tee',
              (s) => Vector3(0, s.chinY + s.head.height * 0.6, 0),
              1.1,
              25,
            ),
            (
              'Work boots (brushed nubuck)',
              '+boots',
              (s) => Vector3(0, 0.15, 0.03),
              1.15,
              -40,
            ),
            (
              'Sneakers (mesh, foam)',
              '+sneakers',
              (s) => Vector3(0, 0.1, 0.03),
              1.0,
              -40,
            ),
          ];
      const cw = 280.0, ch = 300.0;
      final w = cw * 6, h = headerH + items.length * ch;
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(grey),
      );
      for (final (i, t) in [
        'painted · clean',
        'photo (A) · clean',
        'redraw (B) · clean',
        'painted · PS1',
        'photo (A) · PS1',
        'redraw (B) · PS1',
      ].indexed) {
        _text(canvas, t, i * cw + 10, 12, size: 15);
      }
      for (final (row, (label, look, target, dist, turn)) in items.indexed) {
        for (final (fi, fin) in finishes.indexed) {
          final spec = dressed(look).withFinish(fin).toSpec();
          for (final (k, lookKind, o) in [
            (0, FacetLook.clean, cleanO),
            (1, FacetLook.ps1, ps1O),
          ]) {
            final c = await buildFacet(spec, look: lookKind);
            _shot(
              canvas,
              r,
              c,
              (k * 3 + fi) * cw,
              headerH + row * ch,
              cw,
              ch - 4,
              target(spec),
              dist,
              turn.toDouble(),
              o,
              lift: 0.1,
            );
            c.dispose();
          }
        }
        _text(canvas, label, 8, headerH + (row + 1) * ch - 22, size: 13);
      }
      await _save(rec, w, h, '$out/batchT_closeups.png');
    }

    // The PS1 body pages themselves, to see what the tiles cost.
    {
      const up = 4.0, gap = 16.0;
      const looks = ['windbreaker_jeans', 'crew_track_snapback'];
      final w = 3 * (128 * up + gap) + gap;
      final h = headerH + looks.length * (128 * up + gap + 18);
      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w, h),
        ui.Paint()..color = const ui.Color(0xFF2A2A2E),
      );
      _text(
        canvas,
        'PS1 body page, 128 x 128, 15-bit: painted | photo (A) | redraw (B). '
        'The tiles are laid inside each garment\'s own picture: no extra room.',
        gap,
        12,
        size: 14,
      );
      final nearest = ui.Paint()..filterQuality = ui.FilterQuality.none;
      for (final (li, look) in looks.indexed) {
        for (final (fi, fin) in finishes.indexed) {
          final m = FacetModel.build(dressed(look).withFinish(fin).toSpec());
          final img = await imageFromArgb(m.bodyPage, 128, 128);
          canvas.drawImageRect(
            img,
            const ui.Rect.fromLTWH(0, 0, 128, 128),
            ui.Rect.fromLTWH(
              gap + fi * (128 * up + gap),
              headerH + li * (128 * up + gap + 18),
              128 * up,
              128 * up,
            ),
            nearest,
          );
        }
      }
      await _save(rec, w, h, '$out/batchT_pages.png');
    }
  }, timeout: const Timeout(Duration(minutes: 15)));
}
