// No background between a short top's or jacket's hem and the waistband,
// without touching the outline: the waist under a crop piece is the
// body's own (slim) waist, the hem hangs out over it, and a dark shade
// under the hem ('shade', `buildHemShade`) fills what would be seen up
// into it. Drawn with the real renderer (it sorts triangles and has no
// depth buffer, so the order things are drawn in is checked too).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/body.dart' show hemFolds;
import 'package:character_kit/src/facet/layer.dart' show torsoOutlineAt;
import 'package:character_kit/src/facet/mesh.dart' show ringPoints;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 180;
const _sky = 0xFF2B44C8;

/// Juno's torso as it was first made (before anything widened her waist).
const _junoTorso = [
  TorsoRing(0.775, 0.05, 0.05, 0.05),
  TorsoRing(0.85, 0.148, 0.092, 0.104),
  TorsoRing(0.955, 0.08, 0.06, 0.062),
  TorsoRing(1.025, 0.084, 0.066, 0.062),
  TorsoRing(1.02, 0.13, 0.104, 0.096, square: 0.5),
  TorsoRing(1.12, 0.128, 0.108, 0.096),
  TorsoRing(1.185, 0.124, 0.082, 0.082),
  TorsoRing(1.235, 0.06, 0.058, 0.056),
];

/// (degrees round, camera height over the waist in metres, at 1 m).
final _below = [
  for (var a = 0.0; a < 360; a += 45) (a, -0.55),
  for (var a = 22.5; a < 360; a += 90) (a, -0.3),
];
final _level = [for (var a = 0.0; a < 360; a += 60) (a, 0.0)];
final _above = [for (var a = 0.0; a < 360; a += 90) (a, 0.45)];

Camera _orbit(Vector3 t, double deg, double lift) {
  final a = deg * math.pi / 180;
  return Camera(
    position: t + Vector3(math.sin(a), lift, math.cos(a)),
    yaw: a,
    pitch: -math.atan2(lift, 1),
    fov: 30,
  );
}

Future<Uint32List> _draw(Scene scene, Camera cam) async {
  final rec = ui.PictureRecorder();
  Renderer().paint(
    ui.Canvas(rec),
    const ui.Size(_size + 0.0, _size + 0.0),
    scene,
    cam,
    RenderOptions.clean,
  );
  final img = await rec.endRecording().toImage(_size, _size);
  final bytes = (await img.toByteData())!; // RGBA
  final out = Uint32List(_size * _size);
  for (var i = 0; i < out.length; i++) {
    out[i] =
        0xFF000000 |
        bytes.getUint8(i * 4) << 16 |
        bytes.getUint8(i * 4 + 1) << 8 |
        bytes.getUint8(i * 4 + 2);
  }
  img.dispose();
  return out;
}

/// --dart-define=WAIST_DEBUG=`dir` writes each fault's picture there.
const _debug = String.fromEnvironment('WAIST_DEBUG');

Future<void> _dump(
  Uint32List img,
  Uint32List mask,
  String where,
  double deg,
  double lift,
) async {
  final px = Uint32List(_size * _size * 2);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      px[y * _size * 2 + x] = img[y * _size + x];
      px[y * _size * 2 + _size + x] = mask[y * _size + x];
    }
  }
  final i = await imageFromArgb(px, _size * 2, _size);
  final png = await i.toByteData(format: ui.ImageByteFormat.png);
  final name = where.replaceAll(RegExp('[^a-z0-9]+'), '_');
  File('$_debug/${name}_${deg.round()}_$lift.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

bool _isSky(int c) {
  int d(int s) => (((c >> s) & 255) - ((_sky >> s) & 255)).abs();
  return d(16) < 24 && d(8) < 24 && d(0) < 24;
}

/// A flat plate over [pts] (a closed outline round its middle), drawn in
/// white on black: where the hem's opening is on the picture.
Node _plate(List<Vector3> pts) {
  // (Round the axis: every outline here is seen whole from it.)
  final c = Vector3(0, pts.first.y, 0);
  final pos = <double>[c.x, c.y, c.z];
  for (final p in pts) {
    pos.addAll([p.x, p.y, p.z]);
  }
  final idx = <int>[];
  for (var k = 0; k < pts.length; k++) {
    idx.addAll([0, k + 1, (k + 1) % pts.length + 1]);
  }
  return Node(
    name: 'plate',
    mesh: Mesh(
      positions: Float32List.fromList(pos),
      normals: Float32List(pos.length),
      uvs: Float32List(pos.length ~/ 3 * 2),
      indices: Uint32List.fromList(idx),
    ),
    material: Surface(lit: false, doubleSided: true, fogged: false),
  );
}

/// The openings of the hems of [s] that stand off the body: the top's own
/// (a fold in its torso, the full ring) and an open jacket's shell (round
/// the back from one front edge to the other).
List<List<Vector3>> _openings(FacetSpec s) {
  List<Vector3> ring(TorsoRing r) => ringPoints(
    Vector3(0, r.y, r.z),
    Tex.torsoSides,
    r.w,
    r.front,
    r.back,
    square: r.square,
  );
  return [
    for (final i in hemFolds(s.torso, s)) ring(s.torso[i + 1]),
    if (s.outer.length > 1 && s.outer.first.y > s.hipsY)
      () {
        final hem = s.outer.first;
        final o = ring(hem), t = ring(torsoOutlineAt(s.torso, hem.y)!);
        // From one front edge round the back to the other, and in to the
        // front of the top (the front is open).
        return [o[4], o[5], o[6], o[7], o[0], o[1], o[2], o[3], t[3], t[4]];
      }(),
  ];
}

/// One design, drawn round: what is wrong with it, or null.
Future<String?> _check(
  CharacterDesign d, {
  required bool openings,
  required bool shadeOnlyFills,
}) async {
  final s = d.toSpec();
  final holes = _openings(s);
  if (holes.isEmpty) return null;
  final c = await buildFacet(s, look: FacetLook.clean);
  c.restPose();
  updateSkins(c.root);
  Node? shade;
  for (final n in c.root.children) {
    if (n.name == 'skin:shade') shade = n;
  }
  if (shade == null) return '${s.name}: no shade under its hem';
  final target = Vector3(0, (s.hipsY + s.chestY) / 2, 0);
  final scene = Scene(sky: _sky, fogNear: 50, fogFar: 90)..root.add(c.root);
  final where =
      '${d.top}${d.outer == null ? '' : '+${d.outer}'}'
      '${d.outerOpen ? '' : ' zipped'}/${d.bottom} on ${d.body}';
  try {
    for (final (deg, lift) in [..._below, ..._level, ..._above]) {
      final cam = _orbit(target, deg, lift);
      final img = await _draw(scene, cam);
      final masks = [
        for (final o in holes)
          await _draw(Scene(sky: 0xFF000000)..root.add(_plate(o)), cam),
      ];
      // Whether the hem's opening covers all ([all]) or any of the pixels
      // within [r] of (x, y).
      bool hem(Uint32List mask, int x, int y, int r, {required bool all}) {
        for (var dy = -r; dy <= r; dy++) {
          for (var dx = -r; dx <= r; dx++) {
            final qx = x + dx, qy = y + dy;
            final on =
                qx >= 0 &&
                qy >= 0 &&
                qx < _size &&
                qy < _size &&
                mask[qy * _size + qx] & 0xFF >= 128;
            if (all && !on) return false;
            if (!all && on) return true;
          }
        }
        return all;
      }

      if (openings) {
        for (final mask in masks) {
          var seen = 0;
          for (var y = 0; y < _size; y++) {
            for (var x = 0; x < _size; x++) {
              // (In from the opening's edge: the outline's own jaggedness.)
              if (hem(mask, x, y, 2, all: true) && _isSky(img[y * _size + x])) {
                seen++;
              }
            }
          }
          if (seen > 0) {
            if (_debug.isNotEmpty) await _dump(img, mask, where, deg, lift);
            return '$where: background inside the hem at $deg°/$lift '
                '($seen px)';
          }
        }
      }
      if (shadeOnlyFills && lift >= 0) {
        shade.visible = false;
        final without = await _draw(scene, cam);
        shade.visible = true;
        var changed = 0;
        // From above nothing changes at all. Level, only what was seen up
        // into the hem may (and the soft edge of the outline next to the
        // background).
        bool nearSky(int x, int y) {
          for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
              final qx = x + dx, qy = y + dy;
              if (qx < 0 || qy < 0 || qx >= _size || qy >= _size) continue;
              if (_isSky(without[qy * _size + qx])) return true;
            }
          }
          return false;
        }

        for (var y = 0; y < _size; y++) {
          for (var x = 0; x < _size; x++) {
            final i = y * _size + x;
            if (img[i] == without[i]) continue;
            if (lift > 0 ||
                !(nearSky(x, y) ||
                    masks.any((m) => hem(m, x, y, 1, all: false)))) {
              changed++;
            }
          }
        }
        if (changed > 0) {
          if (_debug.isNotEmpty) await _dump(img, without, where, deg, lift);
          return '$where: the shade shows at $deg°/$lift ($changed px)';
        }
      }
    }
  } finally {
    c.dispose();
  }
  return null;
}

/// The crop pieces: tops whose hem stops above the waist and the
/// cropped jackets (their hems all stand off the body).
List<TopPart> _crops(String body) => [
  for (final p in FacetParts.fitting(PartSlot.top, body))
    if (p is TopPart &&
        (p.id.startsWith('top_crop') ||
            p.id.startsWith('jacket_crop') ||
            p.id == 'jacket_bolero' ||
            p.id == 'cropJacket'))
      p,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("Juno's torso is her own, slim waist and all", () {
    expect(juno.torso.length, _junoTorso.length);
    final s = junoDesign.toSpec();
    for (final t in [juno.torso, s.torso]) {
      for (var i = 0; i < _junoTorso.length; i++) {
        final a = t[i], b = _junoTorso[i];
        expect(
          [a.y, a.w, a.front, a.back, a.square, a.z],
          [b.y, b.w, b.front, b.back, b.square, b.z],
          reason: 'ring $i',
        );
      }
    }
  });

  test('under any crop piece the waist is the body\'s own', () {
    var checked = 0;
    for (final base in facetBaseDesigns) {
      final form = FacetParts.body(base.body)!.form;
      for (final t in _crops(base.body)) {
        final cut = t.fit;
        if (cut == null) continue;
        final hem = cut(form).torso.first;
        for (final b in FacetParts.fitting(PartSlot.bottom, base.body)) {
          final bottom = b as BottomPart;
          final d = base.copyWith(top: t.id, bottom: b.id);
          if (d.validate().isNotEmpty) continue;
          // The seat and the bare waist up to the hem, as the body and
          // the bottom make them: nothing let out.
          final want = seatRings(
            form,
            hem.y + 0.005,
            hem,
            within: 0.92,
            ease: bottom.seatEase,
          );
          final got = d.toSpec().torso;
          for (var i = 0; i < want.length; i++) {
            expect(
              [got[i].y, got[i].w, got[i].front, got[i].back],
              [want[i].y, want[i].w, want[i].front, want[i].back],
              reason: '${t.id}/${b.id} on ${base.body} ring $i',
            );
          }
          // Worn open over any top, the jacket leaves the waist as the top
          // alone has it.
          for (final top in FacetParts.fitting(PartSlot.top, base.body)) {
            if (!t.isOuter || top.id == t.id) continue;
            final alone = base.copyWith(top: top.id, bottom: b.id);
            final open = alone.copyWith(outer: t.id, outerOpen: true);
            if (open.validate().isNotEmpty) continue;
            final s = open.toSpec(), a = alone.toSpec();
            for (var i = 0; i < a.torso.length; i++) {
              if (a.torso[i].y >= s.outer.first.y - 0.016) break;
              expect(s.torso[i].w, a.torso[i].w);
              expect(s.torso[i].front, a.torso[i].front);
              expect(s.torso[i].back, a.torso[i].back);
            }
          }
          checked++;
        }
      }
    }
    expect(checked, greaterThan(30));
  });

  test(
    'every crop piece: nothing seen up into the hem, from all round',
    () async {
      final faults = <String>[];
      var checked = 0;
      for (final base in facetBaseDesigns) {
        final crops = _crops(base.body);
        final bottoms = [
          base.bottom,
          if (FacetParts.fitting(
            PartSlot.bottom,
            base.body,
          ).any((p) => p.id == 'jeans_baggy_wide'))
            'jeans_baggy_wide',
          // (A skirt, overalls and leggings: the new bottoms' seats.)
          for (final b in [
            'skirt_pleated_mini',
            'overalls_denim_baggy',
            'leggings_plain',
          ])
            if (FacetParts.fitting(
              PartSlot.bottom,
              base.body,
            ).any((p) => p.id == b))
              b,
        ];
        final designs = <CharacterDesign>[
          for (final b in bottoms) ...[
            for (final t in crops) base.copyWith(top: t.id, bottom: b),
            // Every cropped jacket worn open over every crop top and the
            // body's own top.
            for (final j in crops)
              if (j.isOuter)
                for (final t in [base.top, ...crops.map((c) => c.id)])
                  if (t != j.id)
                    base.copyWith(
                      top: t,
                      bottom: b,
                      outer: j.id,
                      outerOpen: true,
                    ),
          ],
        ];
        for (final d in designs) {
          if (d.validate().isNotEmpty) continue;
          checked++;
          final f = await _check(d, openings: true, shadeOnlyFills: false);
          if (f != null) faults.add(f);
        }
      }
      expect(checked, greaterThan(40));
      expect(faults, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );

  test('from level and above the shade is never seen', () async {
    final faults = <String>[];
    for (final base in facetBaseDesigns) {
      final crops = _crops(base.body);
      for (final t in crops) {
        for (final d in [
          base.copyWith(top: t.id),
          if (t.isOuter) base.copyWith(outer: t.id, outerOpen: true),
        ]) {
          if (d.validate().isNotEmpty) continue;
          final f = await _check(d, openings: false, shadeOnlyFills: true);
          if (f != null) faults.add(f);
        }
      }
    }
    expect(faults, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 10)));
}
