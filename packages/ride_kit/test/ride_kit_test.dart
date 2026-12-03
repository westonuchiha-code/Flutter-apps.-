import 'dart:convert';

import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_kit/ride_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final type = skateboardType;

  group('registry', () {
    test('the skateboard lists its slots, colours, surfaces and shots', () {
      expect(RideKit.of('skateboard'), same(type));
      expect(RideKit.of('hovercraft'), isNull);
      for (final s in type.slots) {
        expect(s.options, isNotEmpty, reason: s.id);
        expect({for (final o in s.options) o.id}.length, s.options.length);
        expect(type.areas.any((a) => a.id == s.area), isTrue, reason: s.id);
      }
      for (final c in type.channels) {
        expect(c.swatches, isNotEmpty);
        expect(type.areas.any((a) => a.id == c.area), isTrue, reason: c.id);
      }
      for (final a in type.areas) {
        expect(type.shots, contains(a.shot));
      }
      expect(type.shots, contains('full'));
      expect(
        type.slot(RideSlotKind.part, 'shape')!.options.map((o) => o.id),
        containsAll(['plank', 'pig', 'popsicle', 'longboard', 'cruiser']),
      );
    });

    test('presets are complete, valid and survive JSON', () {
      expect(type.presets.length, greaterThanOrEqualTo(8));
      for (final d in type.presets) {
        expect(RideKit.validate(d), isEmpty, reason: d.name);
        final back = ItemDesign.fromJson(jsonDecode(jsonEncode(d.toJson())));
        expect(back.toJson(), d.toJson());
        expect(RideKit.repair(d).parts, d.parts, reason: d.name);
      }
    });

    test('validate says what is wrong; repair fixes it', () {
      const bad = ItemDesign(
        type: 'skateboard',
        parts: {'shape': 'surfboard', 'sail': 'big'},
        materials: {'deck': 'cheese'},
        colors: {'deck': 0x80FF0000, 'aura': 0xFF00FF00},
        addOns: {
          'sidecar': ['left'],
        },
        decals: [
          ItemDecal(part: 'wheel', art: 'x'),
          ItemDecal(part: 'deckTop', art: 'x', u: 3),
        ],
      );
      final problems = RideKit.validate(bad);
      expect(problems.length, 8);
      expect(problems.join('\n'), contains('surfboard'));
      final fixed = RideKit.repair(bad);
      expect(RideKit.validate(fixed), isEmpty);
      expect(
        fixed.parts['shape'],
        type.slot(RideSlotKind.part, 'shape')!.start,
      );
      expect(fixed.colors['deck'], 0xFFFF0000);
      expect(fixed.decals.single.u, 1);
      expect(fixed.colors.keys, [for (final c in type.channels) c.id]);
      expect(
        RideKit.validate(const ItemDesign(type: 'hovercraft')),
        isNotEmpty,
      );
      expect(
        RideKit.repair(const ItemDesign(type: 'hovercraft')).type,
        'skateboard',
      );
      // Nothing chosen at all is fine: every slot has a start.
      expect(RideKit.validate(const ItemDesign(type: 'skateboard')), isEmpty);
    });

    test('shuffle is steady for a seed, valid, and keeps to its area', () {
      final start = type.start;
      final seen = <String>{};
      for (var seed = 0; seed < 60; seed++) {
        final a = RideKit.shuffle(start, null, seed);
        expect(RideKit.validate(a), isEmpty);
        expect(a.toJson(), RideKit.shuffle(start, null, seed).toJson());
        seen.add(a.parts['shape']!);
        expect(buildRideModel(a).triangleCount, lessThanOrEqualTo(400));
      }
      expect(seen.length, greaterThan(6));
      final w = RideKit.shuffle(start, 'wheels', 5);
      expect(w.parts['shape'], start.parts['shape']);
      expect(w.colors['deck'], start.colors['deck']);
      expect(w.materials['deck'], start.materials['deck']);
    });

    test('slots read and set their own map', () {
      final width = type.slot(RideSlotKind.style, 'trucks')!;
      final d = width.setIn(type.start, 'wide');
      expect(d.styles['trucks'], 'wide');
      expect(d.parts['trucks'], type.start.parts['trucks']);
      expect(width.valueIn(const ItemDesign(type: 'skateboard')), 'regular');
    });
  });

  group('skateboard model', () {
    test('every option of every slot builds within the PS1 budget', () {
      for (final s in type.slots) {
        for (final o in s.options) {
          for (final base in [type.presets[0], type.presets[6]]) {
            final m = buildRideModel(s.setIn(base, o.id));
            expect(
              m.triangleCount,
              inInclusiveRange(200, 400),
              reason: '${s.id} ${o.id}',
            );
            expect(m.pieces.where((p) => p.wheel).length, 4);
            for (final p in m.pieces) {
              expect(p.mesh.colors, isNotNull);
              expect(p.mesh.positions.every((v) => v.isFinite), isTrue);
              for (final uv in p.mesh.uvs) {
                expect(uv, inInclusiveRange(0, 1), reason: p.name);
              }
            }
          }
        }
      }
    });

    test('the board stands on its wheels, as long and wide as its shape', () {
      for (final d in type.presets) {
        final m = buildRideModel(d);
        final b = BoardSpec(d);
        var minY = double.infinity, minX = double.infinity, maxX = -minX;
        for (final p in m.pieces) {
          final box = p.mesh.bounds;
          minY = minY < box[1] + p.position.y ? minY : box[1] + p.position.y;
          if (p.name.startsWith('deck')) {
            minX = minX < box[0] ? minX : box[0];
            maxX = maxX > box[3] ? maxX : box[3];
          }
        }
        expect(minY, closeTo(0, 1e-6), reason: d.name);
        expect(maxX - minX, closeTo(b.shape.length, 1e-6), reason: d.name);
        // The feet go on the deck's top, the front one ahead.
        expect(m.attach.frontFoot.x, greaterThan(m.attach.backFoot.x));
        expect(m.attach.backFoot.x, greaterThan(m.attach.tailFoot.x));
        expect(m.attach.frontFoot.y, closeTo(b.deckTopY, 1e-9));
        expect(m.attach.standY, inInclusiveRange(0.08, 0.16));
        for (final shot in type.shots) {
          expect(m.shots, contains(shot));
        }
      }
    });

    test('the same design gives the same model; looks differ in size', () {
      final d = type.presets[4];
      final a = buildRideModel(d), b = buildRideModel(d);
      expect(a.page, b.page);
      expect(a.pageSize, 128);
      expect(a.pieces.first.mesh.positions, b.pieces.first.mesh.positions);
      expect(buildRideModel(d, FacetLook.clean).pageSize, 512);
    });

    test('clear decks and urethane are see-through, premultiplied', () {
      final clear = buildRideModel(type.presets[4]);
      expect(clear.seeThrough, isTrue);
      for (final c in clear.page) {
        final a = (c >> 24) & 255;
        expect((c >> 16) & 255, lessThanOrEqualTo(a));
        expect(c & 255, lessThanOrEqualTo(a));
      }
      expect(buildRideModel(type.presets[0]).seeThrough, isFalse);
    });

    test('colours and materials reach the page', () {
      final base = type.presets[0];
      Object page(ItemDesign d) => buildRideModel(d).page;
      for (final c in type.channels) {
        if (c.when != null && !c.when!(base)) continue;
        final other = base.copyWith(
          colors: {...base.colors, c.id: c.valueIn(base) ^ 0x00F0F0F0},
        );
        expect(page(other), isNot(page(base)), reason: c.id);
      }
      for (final s in type.slots) {
        if (s.kind != RideSlotKind.material) continue;
        final pages = {
          for (final o in s.options) o.id: page(s.setIn(base, o.id)),
        };
        for (final a in pages.keys) {
          for (final b in pages.keys) {
            if (a != b) expect(pages[a], isNot(pages[b]), reason: '$a $b');
          }
        }
      }
    });

    test('goes in a scene, and its wheels roll', () async {
      final ride = await buildRide(type.start);
      expect(ride.root.children.length, ride.model.pieces.length);
      expect(ride.wheels.length, 4);
      final before = ride.wheels.first.mesh!.colors!.toList();
      ride.travel(0.03);
      expect(ride.wheels.first.rotation.z, isNot(0));
      expect(ride.wheels.first.mesh!.colors, isNot(before));
      expect(ride.shot('nowhere').span, ride.shot('full').span);
      final cam = ride.shot('trucks').camera();
      expect(cam.position.x, greaterThan(ride.attach.frontFoot.x));
      Renderer(); // (drawing it is the sheet tool's job)
      ride.dispose();
    });
  });
}
