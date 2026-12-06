// Ankle sheet: trousers over shoes, close on the feet, standing and in
// dance frames where the ankle is bent: to see where the hem and the
// shoe cut through each other (sorted triangles, no depth buffer).
//
//   flutter test tool/ankle_sheet_test.dart --dart-define=OUT=/some/dir
//       (--dart-define=NAME=before
//        --dart-define=PAIRS=Kei:jeans_baggy_wide:shoe_skate_puffy,...
//        --dart-define=FRAMES=runningMan:1.93,creep:0.13
//        --dart-define=SCAN=true: prints every trouser and shoe's
//          crossing (cm) instead, the worst first
//        --dart-define=GIF=runningMan: that move's frames of the first
//          pair, as NAME.frames (raw pictures)
//        --dart-define=JOIN=a.frames,b.frames: the two side by side as
//          NAME.gif)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_creator/src/moves/moves.dart';
import 'package:character_creator/src/moves_picker.dart';
import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/ankle_check.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_kit/pixel_kit.dart' show Frame, Sprite, spriteToGif;

const cell = 0.0 + int.fromEnvironment('CELL', defaultValue: 190);
const sky = 0xFF2B44C8; // a loud blue, so holes show.
const dist = 0.0 + int.fromEnvironment('DIST_CM', defaultValue: 100) / 100;
const gifSize = 240;

/// The trousers that reach the shoes, and the shoes.
const longBottoms = [
  'baggyPants', 'jeans_baggy_wide', 'pants_track_sidestripe', //
  'pants_cargo_baggy', 'pants_parachute_shiny', 'jeans_flared',
  'jeans_skinny', 'pants_jogger_cuffed', 'overalls_denim_baggy',
  'overalls_denim_strap_down', 'leggings_plain',
];

const _defaultPairs =
    'Kei:jeans_baggy_wide:shoe_skate_puffy,'
    'Kei:baggyPants:skate,'
    'Kei:pants_cargo_baggy:shoe_sneaker_white_chunky,'
    'Juno:jeans_baggy_wide:shoe_platform_hi_quilted,'
    'Juno:pants_parachute_shiny:shoe_runner_chunky_2k,'
    'Juno:jeans_flared:platform,'
    'Kei:overalls_denim_baggy:shoe_work_boot_timber,'
    'Kei:pants_track_sidestripe:shoe_skate_mid,'
    'Juno:pants_jogger_cuffed:shoe_skate_puffy,'
    'Juno:jeans_skinny:shoe_work_boot_timber';

const _defaultFrames =
    'runningMan:1.93,cabbagePatch:0.97,creep:0.13,bizMarkie:0.9';

Camera _orbit(Vector3 t, double deg, double lift) {
  final a = deg * math.pi / 180;
  return Camera(
    position: t + Vector3(math.sin(a) * dist, lift, math.cos(a) * dist),
    yaw: a,
    pitch: -math.atan2(lift, dist),
    fov: 30,
  );
}

CharacterDesign _design(String base, String bottom, String shoes) =>
    facetBaseDesigns
        .firstWhere((d) => d.name == base)
        .copyWith(bottom: bottom, shoes: shoes);

void _pose(FacetCharacter c, String move, double at) {
  c.restPose();
  final m = moveById(move)!;
  Animator({m.id: buildClip(m, rigOf(c))})
    ..play(m.id, fade: 0, from: at)
    ..update(0);
}

Scene _scene(FacetCharacter c) => Scene(
  sky: sky,
  ambient: 0xFFB4B4B8,
  sunDirection: Vector3(0.45, -0.6, -0.66),
  sunColor: 0xFF5C5A54,
  fogNear: 50,
  fogFar: 90,
)..root.add(c.root);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'ankles');
  const gif = String.fromEnvironment('GIF');
  const join = String.fromEnvironment('JOIN');
  const scan = bool.fromEnvironment('SCAN');
  final pairs = [
    for (final e in const String.fromEnvironment(
      'PAIRS',
      defaultValue: _defaultPairs,
    ).split(','))
      e.split(':'),
  ];
  final frames = [
    for (final e in const String.fromEnvironment(
      'FRAMES',
      defaultValue: _defaultFrames,
    ).split(','))
      (e.split(':')[0], double.parse(e.split(':')[1])),
  ];
  final o = FacetLook.clean.render.copyWith(fog: false);

  test('ankle sheet', () async {
    if (scan || gif.isNotEmpty || join.isNotEmpty) return;
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    // Each pose from the side and the front quarter.
    const views = [(90.0, 0.12), (20.0, 0.3)];
    final cols = (1 + frames.length) * views.length;
    final w = cell * cols, h = pairs.length * (cell + 14);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(0xFF101014),
    );
    final r = Renderer();
    for (final (i, p) in pairs.indexed) {
      final d = _design(p[0], p[1], p[2]);
      expect(d.validate(), isEmpty, reason: p.join(' '));
      final c = await buildFacet(d.toSpec(), look: FacetLook.clean);
      final scene = _scene(c);
      final cm = <String>[];
      for (final (k, (move, at)) in [('', 0.0), ...frames].indexed) {
        if (move.isEmpty) {
          c.restPose();
        } else {
          _pose(c, move, at);
        }
        cm.add((hemShoeCrossing(c) * 100).toStringAsFixed(0));
        final target = shoesCentre(c, side: 1) + Vector3(0, 0.07, 0);
        for (final (j, (deg, lift)) in views.indexed) {
          canvas.save();
          canvas.translate((k * views.length + j) * cell, i * (cell + 14) + 14);
          canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cell - 2, cell - 2));
          r.paint(
            canvas,
            const ui.Size(cell - 2, cell - 2),
            scene,
            _orbit(target, deg, lift),
            o,
          );
          canvas.restore();
        }
      }
      final pb =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(fontFamily: 'Inter', fontSize: 10),
            )
            ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
            ..addText(
              '${p.join(' / ')}    standing, '
              '${[for (final (m, t) in frames) '$m $t'].join(', ')}'
              '    (crossing, cm: ${cm.join(', ')})',
            );
      final para = pb.build()
        ..layout(const ui.ParagraphConstraints(width: 1800));
      canvas.drawParagraph(para, ui.Offset(4, i * (cell + 14) + 1));
      r.clearCache();
      scene.root.children.remove(c.root);
      c.dispose();
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('${pairs.length} rows -> $out/$name.png');
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('scan', () async {
    if (!scan) return;
    final rows = <(double, String)>[];
    for (final base in facetBaseDesigns) {
      for (final b in longBottoms) {
        for (final s in FacetParts.fitting(PartSlot.shoes, base.body)) {
          final d = base.copyWith(bottom: b, shoes: s.id);
          if (d.validate().isNotEmpty) continue;
          final c = await buildFacet(d.toSpec(), look: FacetLook.clean);
          c.restPose();
          final stand = hemShoeCrossing(c) * 100;
          var sum = 0.0;
          for (final (move, at) in frames) {
            _pose(c, move, at);
            sum += hemShoeCrossing(c) * 100 / frames.length;
          }
          rows.add((
            sum,
            '${base.name}:$b:${s.id}  standing ${stand.toStringAsFixed(1)}'
                '  dancing ${sum.toStringAsFixed(1)}',
          ));
          c.dispose();
        }
      }
    }
    rows.sort((a, b) => b.$1.compareTo(a.$1));
    final total = rows.fold(0.0, (n, r) => n + r.$1) / rows.length;
    // ignore: avoid_print
    print(
      '${rows.map((r) => r.$2).join('\n')}\nmean dancing '
      '${total.toStringAsFixed(2)} cm over ${rows.length}',
    );
  }, timeout: const Timeout(Duration(minutes: 30)));

  test('gif frames', () async {
    if (gif.isEmpty) return;
    final p = pairs.first;
    final c = await buildFacet(
      _design(p[0], p[1], p[2]).toSpec(),
      look: FacetLook.clean,
    );
    final scene = _scene(c);
    final m = moveById(gif)!;
    final r = Renderer();
    final bytes = BytesBuilder();
    // (The camera stays where the feet stand, and follows nothing.)
    c.restPose();
    final target = shoesCentre(c) + Vector3(0, 0.1, 0);
    for (var t = 0.0; t < m.duration - 1e-6; t += 0.05) {
      _pose(c, m.id, t);
      final rec = ui.PictureRecorder();
      r.paint(
        ui.Canvas(rec),
        const ui.Size(gifSize + 0.0, gifSize + 0.0),
        scene,
        _orbit(target, 55, 0.3),
        o,
      );
      final img = await rec.endRecording().toImage(gifSize, gifSize);
      bytes.add((await img.toByteData())!.buffer.asUint8List());
      img.dispose();
    }
    Directory(out).createSync(recursive: true);
    File('$out/$name.frames').writeAsBytesSync(bytes.takeBytes());
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('gif', () async {
    if (join.isEmpty) return;
    final sides = [for (final f in join.split(',')) File(f).readAsBytesSync()];
    const n = gifSize * gifSize * 4;
    final count = sides.first.length ~/ n;
    final sprite = Sprite.blank(gifSize * sides.length, gifSize);
    sprite.frames.clear();
    for (var f = 0; f < count; f++) {
      final px = Uint32List(gifSize * sides.length * gifSize);
      for (final (k, s) in sides.indexed) {
        for (var y = 0; y < gifSize; y++) {
          for (var x = 0; x < gifSize; x++) {
            final i = f * n + (y * gifSize + x) * 4;
            // (5 bits a channel: a GIF frame holds 256 colours.)
            px[y * gifSize * sides.length + k * gifSize + x] =
                0xFF000000 |
                (s[i] & 0xF0) << 16 |
                (s[i + 1] & 0xF0) << 8 |
                (s[i + 2] & 0xF0);
          }
        }
      }
      sprite.frames.add(Frame([px], durationMs: 50));
    }
    File('$out/$name.gif').writeAsBytesSync(spriteToGif(sprite));
  }, timeout: const Timeout(Duration(minutes: 20)));
}
