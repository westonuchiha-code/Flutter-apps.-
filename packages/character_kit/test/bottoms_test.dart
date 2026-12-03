// The bottoms (pants.dart, overalls.dart, shorts.dart, skirts.dart): they
// fit every body, keep its own slim waist, paint only what they cover,
// and skirts sort right against the legs inside them with no depth
// buffer, from all round (drawn with the real renderer).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:character_kit/facet.dart';
import 'package:character_kit/src/facet/wardrobe/legwear.dart'
    show legY, skirtSides;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 160;
const _sky = 0xFF2B44C8;

const _newBottoms = [
  'pants_cargo_baggy',
  'pants_parachute_shiny',
  'jeans_flared',
  'jeans_skinny',
  'pants_jogger_cuffed',
  'pants_capri',
  'overalls_denim_baggy',
  'overalls_denim_strap_down',
  'shorts_skater_baggy',
  'shorts_short',
  'shorts_bike',
  'skirt_pleated_mini',
  'skirt_plaid_mini',
  'skirt_denim_mini',
  'skirt_long_flowy',
  'leggings_plain',
  'leggings_striped',
];

const _skirts = [
  'skirt_pleated_mini',
  'skirt_plaid_mini',
  'skirt_denim_mini',
  'skirt_long_flowy',
];

Camera _orbit(Vector3 t, double deg, double lift) {
  final a = deg * math.pi / 180;
  return Camera(
    position: t + Vector3(math.sin(a) * 1.3, lift, math.cos(a) * 1.3),
    yaw: a,
    pitch: -math.atan2(lift, 1.3),
    fov: 34,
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
  final bytes = (await img.toByteData())!;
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

bool _isSky(int c) {
  int d(int s) => (((c >> s) & 255) - ((_sky >> s) & 255)).abs();
  return d(16) < 24 && d(8) < 24 && d(0) < 24;
}

bool _far(int a, int b) {
  int d(int s) => (((a >> s) & 255) - ((b >> s) & 255)).abs();
  return d(16) + d(8) + d(0) > 60;
}

/// [d] dressed in a crop tee (nothing hangs over the skirt) with [bottom].
CharacterDesign _wearing(CharacterDesign d, String bottom) =>
    d.copyWith(top: 'top_crop_tee', bottom: bottom);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all the new bottoms are there, with four colourways each', () {
    for (final id in _newBottoms) {
      final p = FacetParts.bottom(id);
      expect(p, isNotNull, reason: id);
      expect(p!.colorways.length, 4, reason: id);
      expect(p.fits, isEmpty, reason: id);
      // Their colours are their own: never the shoe's (nor its sole),
      // nor anything else worn.
      for (final ch in p.channels) {
        expect(
          [
            ColorChannel.bottom,
            ColorChannel.bottomTrim,
            ColorChannel.bottomMetal,
          ],
          contains(ch),
          reason: '$id $ch',
        );
      }
      // Every colourway is different in the bottom's own colour.
      expect(
        {for (final c in p.colorways) c.colors[ColorChannel.bottom]}.length,
        greaterThanOrEqualTo(3),
        reason: id,
      );
    }
  });

  test('each fits every body type, within the budget', () {
    for (final base in facetBaseDesigns) {
      for (final id in _newBottoms) {
        for (final top in [base.top, 'top_crop_tee', 'tee_boxy_oversized']) {
          final d = base.copyWith(top: top, bottom: id);
          expect(d.validate(), isEmpty, reason: '$id/$top on ${base.body}');
          final s = d.toSpec();
          expect(
            FacetParts.spent(s)[PartSlot.bottom],
            lessThanOrEqualTo(FacetBudget.perSlot[PartSlot.bottom]!),
            reason: '$id on ${base.body}',
          );
          final m = FacetModel.build(s);
          expect(FacetParts.triangleCount(s), m.triangleCount, reason: id);
        }
      }
    }
  });

  test('the waist stays the body\'s own: the top is not changed', () {
    for (final base in facetBaseDesigns) {
      for (final top in ['top_crop_tee', 'tee_boxy_oversized', 'top_tube']) {
        final jeans = base.copyWith(top: top, bottom: 'jeans_baggy_wide');
        final want = jeans.toSpec().torso;
        for (final id in _newBottoms) {
          final got = jeans.copyWith(bottom: id).toSpec().torso;
          expect(got.length, want.length, reason: '$id/$top');
          for (var i = 0; i < want.length; i++) {
            // Above the hips everything is the same as with the jeans
            // (the seat's ease may differ below them).
            if (want[i].y <= base.toSpec().spineY) continue;
            expect(
              [got[i].y, got[i].w, got[i].front, got[i].back],
              [want[i].y, want[i].w, want[i].front, want[i].back],
              reason: '$id/$top on ${base.body} ring $i',
            );
          }
        }
      }
    }
  });

  test('a bottom\'s colours change only what it covers: never the shoes', () {
    for (final id in _newBottoms) {
      final p = FacetParts.bottom(id)!;
      final d = _wearing(junoDesign, id);
      final pages = [
        for (final c in p.colorways)
          FacetModel.build(d.withColorway(c).toSpec()),
      ];
      final a = pages.first.bodyPage, n = pages.first.pageSize;
      final k = n ~/ Tex.page;
      for (final m in pages.skip(1)) {
        expect(m.bodyPage, isNot(a), reason: id);
        // The shoe's picture (and the hands', the head's side) are the
        // same in every colourway.
        for (final r in [Tex.shoe, Tex.hand, Tex.side]) {
          for (var y = (r.y * k).round(); y < ((r.y + r.h) * k).round(); y++) {
            for (
              var x = (r.x * k).round();
              x < ((r.x + r.w) * k).round();
              x++
            ) {
              if (m.bodyPage[y * n + x] != a[y * n + x]) {
                fail('$id changes the picture at ($x, $y)');
              }
            }
          }
        }
      }
    }
  });

  test('overalls paint their bib over the top, not over a zipped jacket', () {
    for (final id in ['overalls_denim_baggy', 'overalls_denim_strap_down']) {
      final under = _wearing(junoDesign, 'jeans_baggy_wide');
      final over = under.copyWith(bottom: id);
      int front(CharacterDesign d) {
        final m = FacetModel.build(d.toSpec());
        final k = m.pageSize ~/ Tex.page;
        final s = d.toSpec();
        final top = s.torso.last.y, bottom = s.torso.first.y;
        final y =
            ((top - (s.spineY + s.chestY) / 2) /
                    (top - bottom) *
                    Tex.torso.h *
                    k)
                .round();
        final x = (Tex.torsoFront * Tex.torso.w * k).round();
        return m.bodyPage[y * m.pageSize + x];
      }

      expect(front(over), isNot(front(under)), reason: id);
      final zipped = junoDesign.copyWith(
        outer: 'jacket_crop_denim',
        outerOpen: false,
      );
      expect(
        front(zipped.copyWith(bottom: id)),
        front(zipped.copyWith(bottom: 'jeans_baggy_wide')),
        reason: id,
      );
    }
  });

  group('skirts sort with the legs inside them', () {
    for (final base in facetBaseDesigns) {
      for (final id in _skirts) {
        test('$id on ${base.body}', () async {
          final d = _wearing(base, id);
          final s = d.toSpec();
          final c = await buildFacet(s, look: FacetLook.clean);
          c.restPose();
          // Arms out (a T pose): nothing but the skirt and legs there.
          for (final (j, a) in [('upperArmL', 80.0), ('upperArmR', -80.0)]) {
            c.joints[j]!.rotation = Quaternion.axisAngle(
              Vector3(0, 0, 1),
              a * math.pi / 180,
            );
          }
          updateSkins(c.root);
          // Skinned once, then held still: hiding the skeleton (to draw a
          // piece alone) must not move what is drawn.
          for (final n in c.root.children) {
            n.skin = null;
          }
          final nodes = {for (final n in c.root.children) n.name: n};
          final skirt = nodes['skin:skirt'], shade = nodes['skin:shade'];
          expect(skirt, isNotNull);
          expect(shade, isNotNull);
          final target = Vector3(0, (s.hipsY + s.kneeY) / 2, 0);
          final scene = Scene(sky: _sky, fogNear: 50, fogFar: 90)
            ..root.add(c.root);
          final faults = <String>[];
          try {
            for (final (lift, step) in [(0.0, 45.0), (0.35, 60.0)]) {
              for (var deg = 0.0; deg < 360; deg += step) {
                final cam = _orbit(target, deg, lift);
                final full = await _draw(scene, cam);
                for (final n in c.root.children) {
                  n.visible = identical(n, skirt);
                }
                final alone = await _draw(scene, cam);
                for (final n in c.root.children) {
                  n.visible = true;
                }
                // Inside the skirt's outline (in from its edge), what is
                // drawn is the skirt: nothing inside it shows through (the
                // seat's top under its band is the skirt's own cloth).
                var wrong = 0;
                for (var y = 2; y < _size - 2; y++) {
                  for (var x = 2; x < _size - 2; x++) {
                    var inside = true;
                    for (var dy = -2; dy <= 2 && inside; dy++) {
                      for (var dx = -2; dx <= 2; dx++) {
                        if (_isSky(alone[(y + dy) * _size + x + dx])) {
                          inside = false;
                          break;
                        }
                      }
                    }
                    final i = y * _size + x;
                    if (inside && _far(full[i], alone[i])) wrong++;
                  }
                }
                // (A few pixels where the skirt's top meets the seat may
                // go either way: the same cloth.)
                if (wrong > 4) faults.add('$deg°/$lift: $wrong px');
              }
            }
            // From below: up into the hem there is shade (or the legs),
            // never the background.
            final hemY = legY(s, d.bottom == 'skirt_long_flowy' ? 1.72 : 0.4);
            for (var deg = 0.0; deg < 360; deg += 45) {
              for (final lift in [-0.55, -0.3]) {
                final cam = _orbit(
                  Vector3(0, hemY + (target.y - hemY) * 0.5, 0),
                  deg,
                  lift,
                );
                final full = await _draw(scene, cam);
                for (final n in c.root.children) {
                  n.visible = identical(n, shade);
                }
                final plate = await _draw(scene, cam);
                for (final n in c.root.children) {
                  n.visible = true;
                }
                var seen = 0;
                for (var y = 2; y < _size - 2; y++) {
                  for (var x = 2; x < _size - 2; x++) {
                    var inside = true;
                    for (var dy = -2; dy <= 2 && inside; dy++) {
                      for (var dx = -2; dx <= 2; dx++) {
                        if (_isSky(plate[(y + dy) * _size + x + dx])) {
                          inside = false;
                          break;
                        }
                      }
                    }
                    if (inside && _isSky(full[y * _size + x])) seen++;
                  }
                }
                if (seen > 0) faults.add('background up into it $deg°/$lift');
              }
            }
          } finally {
            c.dispose();
          }
          expect(faults, isEmpty);
          // (Sixteen sides round, a plate under the hem.)
          expect(skirtSides, 16);
        }, timeout: const Timeout(Duration(minutes: 3)));
      }
    }
  });
}
