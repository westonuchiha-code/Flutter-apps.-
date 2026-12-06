import 'dart:convert';
import 'dart:typed_data';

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

    test('shuffle drops the stickers on what it shuffles', () {
      final d = type.start.copyWith(
        decals: const [
          ItemDecal(part: 'deckBottom', art: 'x'),
          ItemDecal(part: 'deckTop', art: 'x'),
        ],
      );
      expect(RideKit.shuffle(d, null, 3).decals, isEmpty);
      expect(RideKit.shuffle(d, 'graphic', 3).decals.map((c) => c.part), [
        'deckTop',
      ]);
      expect(RideKit.shuffle(d, 'wheels', 3).decals.length, 2);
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
              inInclusiveRange(180, 400),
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

  group('graphics, wear, decals, add-ons', () {
    final graphic = type.slot(RideSlotKind.part, 'graphic')!;
    final plain = RideKit.repair(
      const ItemDesign(
        type: 'skateboard',
        parts: {'shape': 'popsicle'},
        materials: {'deck': 'painted'},
      ),
    );
    List<int> bottom(ItemDesign d) {
      final m = buildRideModel(d);
      return [
        for (var y = 0; y < 128; y++) ...m.page.sublist(y * 128, y * 128 + 40),
      ];
    }

    test('every graphic paints the underside in each bold colourway', () {
      // (None, the 20 of ours, and "paint your own".)
      expect(graphic.options.length, 22);
      final seen = <String>{};
      for (final o in graphic.options.skip(1)) {
        if (o.id == ownArt) continue;
        expect(o.colorways.length, greaterThanOrEqualTo(3), reason: o.id);
        for (final way in o.colorways) {
          expect(
            way.colors.keys,
            containsAll(['deck', 'art1', 'art2', 'art3']),
          );
          final d = way.applyTo(graphic.setIn(plain, o.id));
          expect(RideKit.validate(d), isEmpty);
          final px = bottom(d);
          expect(px, isNot(bottom(way.applyTo(plain))), reason: o.id);
          // Its own colours are really used.
          final used = px.toSet();
          expect(used.length, greaterThan(1), reason: '${o.id} ${way.label}');
          expect(
            seen.add(px.join(',')),
            isTrue,
            reason: '${o.id} ${way.label}',
          );
        }
      }
    });

    test('the graphic goes on top only when asked', () {
      final d = graphic.setIn(
        type.slot(RideSlotKind.part, 'grip')!.setIn(plain, 'none'),
        'spiral',
      );
      final on = type.slot(RideSlotKind.style, 'graphicTop')!.setIn(d, 'on');
      List<int> top(ItemDesign d) {
        final m = buildRideModel(d);
        return [
          for (var y = 0; y < 128; y++)
            ...m.page.sublist(y * 128 + 40, y * 128 + 80),
        ];
      }

      expect(top(on), isNot(top(d)));
      expect(top(d), top(plain.copyWith(parts: d.parts..remove('graphic'))));
    });

    test('big type says one of our own words', () {
      final words = type.slot(RideSlotKind.style, 'word')!;
      expect(words.options.map((o) => o.id), graphicWords);
      final d = graphic.setIn(plain, 'type');
      final pages = {
        for (final w in graphicWords) bottom(words.setIn(d, w)).join(','),
      };
      expect(pages.length, graphicWords.length);
    });

    test('wear shows more the harder it has been ridden', () {
      final wear = type.slot(RideSlotKind.style, 'wear')!;
      final d = graphic.setIn(plain, 'flames');
      final fresh = bottom(wear.setIn(d, 'new'));
      int changed(String level) {
        final worn = bottom(wear.setIn(d, level));
        var n = 0;
        for (var i = 0; i < worn.length; i++) {
          if (worn[i] != fresh[i]) n++;
        }
        return n;
      }

      expect(changed('scuffed'), greaterThan(40));
      expect(changed('thrashed'), greaterThan(changed('scuffed') * 2));
      // Still mostly the graphic.
      expect(changed('thrashed'), lessThan(fresh.length * 0.6));
    });

    test('decals: our stickers, word labels, prints and pictures', () {
      expect(type.stickers.length, greaterThanOrEqualTo(10));
      final base = bottom(plain);
      for (final art in [
        for (final (id, _) in type.stickers) id,
        '${wordSticker}SNERK',
      ]) {
        final d = plain.copyWith(
          decals: [ItemDecal(part: 'deckBottom', art: art, size: 0.5)],
        );
        expect(RideKit.validate(d), isEmpty);
        expect(bottom(d), isNot(base), reason: art);
      }
      // Art nobody has is left off; a picture handed in is used.
      final mine = plain.copyWith(
        decals: const [ItemDecal(part: 'deckBottom', art: 'locker-123')],
      );
      expect(bottom(mine), base);
      final m = buildRideModel(mine, FacetLook.ps1, {
        'locker-123': RidePicture(
          2,
          2,
          Uint32List.fromList([0xFF00FF00, 0xFF00FF00, 0xFF00FF00, 0]),
        ),
      });
      expect(
        m.page.sublist(0, 128 * 128).where((c) => c == 0xFF00FF00),
        isNotEmpty,
      );
      // Where it is put: u across, v nose to tail; turned and mirrored.
      ItemDesign at(
        double u,
        double v, {
        double turn = 0,
        bool mirror = false,
      }) => plain.copyWith(
        decals: [
          ItemDecal(
            part: 'deckBottom',
            art: 'bolt',
            u: u,
            v: v,
            size: 0.4,
            turn: turn,
            mirror: mirror,
          ),
        ],
      );
      final pages = {
        bottom(at(0.3, 0.3)).join(','),
        bottom(at(0.7, 0.3)).join(','),
        bottom(at(0.3, 0.6)).join(','),
        bottom(at(0.3, 0.3, turn: 1)).join(','),
        bottom(at(0.3, 0.3, mirror: true)).join(','),
      };
      expect(pages.length, 5);
    });

    test('every shape with every add-on stays under 400 triangles', () {
      for (final shape in deckShapes) {
        for (final trucks in ['modern', 'vintage', 'longboard']) {
          final d = RideKit.repair(
            ItemDesign(
              type: 'skateboard',
              parts: {'shape': shape.id, 'risers': 'thick', 'trucks': trucks},
              addOns: const {
                'deck': ['rails', 'skid', 'noseGuard'],
                'trucks': ['copers'],
              },
            ),
          );
          expect(RideKit.validate(d), isEmpty);
          final m = buildRideModel(d);
          expect(m.triangleCount, lessThanOrEqualTo(400), reason: shape.id);
          expect(
            m.pieces.map((p) => p.name),
            containsAll(['deckExtras', 'noseGuard', 'copers']),
          );
          final bare = buildRideModel(d.copyWith(addOns: const {}));
          expect(m.triangleCount - bare.triangleCount, greaterThan(40));
        }
      }
    });

    test('add-ons switch on and off, and shuffles bring colourways', () {
      final extras = type.slot(RideSlotKind.addOn, 'deck')!;
      var d = extras.setIn(plain, 'rails');
      expect(extras.addOnsIn(d), ['rails']);
      d = extras.setIn(d, 'skid');
      expect(extras.addOnsIn(d), ['rails', 'skid']);
      expect(extras.addOnsIn(extras.setIn(d, 'rails')), ['skid']);
      for (var seed = 0; seed < 40; seed++) {
        final s = RideKit.shuffle(plain, 'graphic', seed);
        final ways = graphic.option(s.parts['graphic']!)!.colorways;
        if (ways.isEmpty) continue;
        expect(ways.any((w) => w.colors['art1'] == s.colors['art1']), isTrue);
        expect(s.parts['shape'], plain.parts['shape']);
      }
    });
  });
}
