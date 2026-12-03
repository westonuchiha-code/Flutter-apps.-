// Waist sheet: every top (and jacket worn open) over every bottom, close
// on the torso from several angles, to see that nothing is missing
// between a short top's or jacket's hem and the waistband.
//
//   flutter test tool/waist_sheet_test.dart --dart-define=OUT=/some/dir
//       (--dart-define=NAME=waist_before, --dart-define=TOPS=a,b
//        --dart-define=BOTTOMS=c,d --dart-define=BODIES=Juno,Kei
//        --dart-define=OUTER=jacket_track_stripe
//        --dart-define=TARGET=legs: framed on the hips to the knees
//        --dart-define=COLORWAY=0: the bottom in its first colourway)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cell = 0.0 + int.fromEnvironment('CELL', defaultValue: 150);
const grey = 0xFF2B44C8; // a loud blue, so holes show.
/// (degrees round, camera height over the waist): front, 3/4, side,
/// back 3/4, back, and from below.
const _defaultViews = [
  (0.0, 0.1),
  (45.0, 0.1),
  (90.0, 0.1),
  (135.0, 0.1),
  (180.0, 0.1),
  (30.0, -0.45),
  (330.0, -0.45),
];

/// VIEWS=deg:lift,deg:lift picks the angles instead.
final views = () {
  const v = String.fromEnvironment('VIEWS');
  if (v.isEmpty) return _defaultViews;
  return [
    for (final e in v.split(','))
      (double.parse(e.split(':')[0]), double.parse(e.split(':')[1])),
  ];
}();
const dist = 0.0 + int.fromEnvironment('DIST_CM', defaultValue: 160) / 100;

Camera _orbit(Vector3 t, double deg, double dist, double lift) {
  final a = deg * math.pi / 180;
  return Camera(
    position: t + Vector3(math.sin(a) * dist, lift, math.cos(a) * dist),
    yaw: a,
    pitch: -math.atan2(lift, dist),
    fov: 30,
  );
}

List<String> _env(String v) =>
    v.isEmpty ? const [] : v.split(',').where((e) => e.isNotEmpty).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  const name = String.fromEnvironment('NAME', defaultValue: 'waist_sheet');
  final tops = _env(const String.fromEnvironment('TOPS'));
  final bottoms = _env(const String.fromEnvironment('BOTTOMS'));
  final bodies = _env(const String.fromEnvironment('BODIES'));
  final outers = _env(const String.fromEnvironment('OUTER'));
  test('waist sheet', () async {
    final l = FontLoader('Inter');
    final f = File('/usr/share/fonts/opentype/inter/Inter-Regular.otf');
    if (f.existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await l.load();
    final rows = <(String, CharacterDesign)>[];
    for (final base in facetBaseDesigns) {
      if (bodies.isNotEmpty && !bodies.contains(base.name)) continue;
      final topIds = tops.isNotEmpty
          ? tops
          : [for (final p in FacetParts.fitting(PartSlot.top, base.body)) p.id];
      final bottomIds = bottoms.isNotEmpty
          ? bottoms
          : [
              for (final p in FacetParts.fitting(PartSlot.bottom, base.body))
                p.id,
            ];
      for (final t in topIds) {
        for (final o in [null, ...outers]) {
          for (final bt in bottomIds) {
            var d = base.copyWith(top: t, bottom: bt);
            const cw = int.fromEnvironment('COLORWAY', defaultValue: -1);
            final ways = FacetParts.bottom(bt)?.colorways ?? const [];
            if (cw >= 0 && cw < ways.length) {
              // (Its shades worked out again, as the creator does.)
              final c = ways[cw].colors;
              d = d.copyWith(
                colors: {
                  for (final e in d.colors.entries)
                    if (!c.keys.any((k) => e.key == '${k}Shade'))
                      e.key: e.value,
                  ...c,
                },
              );
            }
            if (o != null) d = d.copyWith(outer: o, outerOpen: true);
            if (d.validate().isNotEmpty) continue;
            rows.add(('${base.name} $t${o == null ? '' : '+$o'} / $bt', d));
          }
        }
      }
    }
    final w = cell * views.length, h = rows.length * (cell + 14);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(0xFF101014),
    );
    final r = Renderer();
    final o = FacetLook.clean.render.copyWith(fog: false);
    for (final (i, (label, d)) in rows.indexed) {
      final spec = d.toSpec();
      final c = await buildFacet(spec, look: FacetLook.clean);
      c.restPose();
      // Arms out a little (an A pose), so the sides of the waist show.
      c.joints['upperArmL']!.rotation = Quaternion.axisAngle(
        Vector3(0, 0, 1),
        24 * math.pi / 180,
      );
      c.joints['upperArmR']!.rotation = Quaternion.axisAngle(
        Vector3(0, 0, 1),
        -24 * math.pi / 180,
      );
      updateSkins(c.root);
      final target = const String.fromEnvironment('TARGET') == 'legs'
          ? Vector3(0, (spec.hipsY * 0.6 + spec.kneeY * 0.4), 0)
          : Vector3(0, (spec.hipsY + spec.chestY) / 2, 0);
      final scene = Scene(
        sky: grey,
        ambient: 0xFFB4B4B8,
        sunDirection: Vector3(0.45, -0.6, -0.66),
        sunColor: 0xFF5C5A54,
        fogNear: 50,
        fogFar: 90,
      )..root.add(c.root);
      for (final (j, (deg, lift)) in views.indexed) {
        final x = j * cell, y = i * (cell + 14) + 14;
        canvas.save();
        canvas.translate(x, y);
        canvas.clipRect(const ui.Rect.fromLTWH(0, 0, cell - 2, cell - 2));
        r.paint(
          canvas,
          const ui.Size(cell - 2, cell - 2),
          scene,
          _orbit(target, deg, dist, lift * dist / 1.6),
          o,
        );
        canvas.restore();
      }
      final pb =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(fontFamily: 'Inter', fontSize: 10),
            )
            ..pushStyle(ui.TextStyle(color: const ui.Color(0xFFF2F2F4)))
            ..addText(label);
      final p = pb.build()..layout(const ui.ParagraphConstraints(width: 900));
      canvas.drawParagraph(p, ui.Offset(4, i * (cell + 14) + 1));
      r.clearCache();
      c.dispose();
    }
    final img = await rec.endRecording().toImage(w.round(), h.round());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('${rows.length} rows -> $out/$name.png');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
