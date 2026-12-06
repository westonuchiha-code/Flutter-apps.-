import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/rides/ride_render.dart';
import 'package:character_creator/src/rides/ride_stage.dart';
import 'package:character_creator/src/rides/ride_subject.dart';
import 'package:character_creator/src/rides/ride_tabs.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:ride_kit/ride_kit.dart';

import 'widget_test.dart' show goToRow, tooSmallToTap;

Future<CreatorHomeState> _pump(
  WidgetTester tester, {
  int cat = 0,
  int page = 0,
  SubjectKind subject = SubjectKind.rides,
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('creator_ride_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final services = (await tester.runAsync(
    () => ShellServices.create(appConfig, root: dir),
  ))!;
  final factory = ModelFactory(inline: true);
  await tester.pumpWidget(
    ShellApp(
      services: services,
      home: (_) => CreatorApp(
        factory: factory,
        thumbs: ThumbCache(factory, enabled: false),
        home: CreatorHome(
          sfx: Sfx(enabled: false),
          library: CharacterLibrary(services.storage)..loaded = true,
          rideLibrary: RideLibrary(services.storage)..loaded = true,
          startCategory: cat,
          startSub: page,
          startSubject: subject,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return tester.state<CreatorHomeState>(find.byType(CreatorHome));
}

void main() {
  final cats = rideCategories(skateboardType);

  test('every slot and colour of the skateboard is on a page', () {
    // (The pages are laid out by hand: nothing the kit offers is left out.)
    final src = File('lib/src/rides/ride_tabs.dart').readAsStringSync();
    for (final s in skateboardType.slots) {
      expect(
        src.contains("'${s.id}'"),
        isTrue,
        reason: 'slot ${s.kind.name} ${s.id}',
      );
    }
    for (final c in skateboardType.channels) {
      expect(src.contains("'${c.id}'"), isTrue, reason: 'colour ${c.id}');
    }
  });

  test('the ride subject follows the kit', () {
    final subject = RideSubject(RideFactory(inline: true));
    expect(subject.kind, 'ride');
    final d = subject.start;
    expect(subject.validate(d), isEmpty);
    final back = subject.fromJson(subject.toJson(d));
    expect(sameRide(back, d), isTrue);
    expect(subject.validate(subject.shuffle(d, 'wheels', 4)), isEmpty);
  });

  test('shuffling clears placed stickers; undo brings them back', () {
    final c = RideController();
    c.set(
      c.design.copyWith(
        decals: const [ItemDecal(part: 'deckBottom', art: 'x')],
      ),
    );
    final before = c.design;
    c.randomise(null);
    expect(c.design.decals, isEmpty);
    c.undo();
    expect(sameRide(c.design, before), isTrue);
    expect(c.design.decals, hasLength(1));
  });

  test('undo, redo, slider drags as one step, refusals', () {
    final c = RideController();
    final start = c.design;
    for (var i = 0; i < 5; i++) {
      c.set(
        c.design.copyWith(
          colors: {...c.design.colors, 'wheel': 0xFF000100 + i},
        ),
        group: 'colour wheel',
      );
    }
    expect(c.design.colors['wheel'], 0xFF000104);
    c.undo();
    expect(sameRide(c.design, start), isTrue);
    c.redo();
    expect(c.design.colors['wheel'], 0xFF000104);
    // Something the kit does not have is repaired, not kept.
    expect(c.set(c.design.copyWith(parts: {'shape': 'no such deck'})), isTrue);
    expect(RideKit.validate(c.design), isEmpty);
    // A decal on a part a skateboard does not have is dropped.
    c.set(
      c.design.copyWith(
        decals: [const ItemDecal(part: 'saddle', art: 'star')],
      ),
    );
    expect(c.design.decals, isEmpty);
    for (var i = 0; i < 20; i++) {
      c.randomise(i.isEven ? null : 'deck');
      expect(RideKit.validate(c.design), isEmpty);
    }
  });

  test('rides save and load (device list and Locker bytes)', () async {
    final dir = Directory.systemTemp.createTempSync('creator_rides');
    addTearDown(() => dir.deleteSync(recursive: true));
    final storage = AppStorage(dir);
    final lib = RideLibrary(storage);
    final a = RideKit.shuffle(
      skateboardType.start,
      null,
      7,
    ).copyWith(name: 'Ace deck');
    final b = RideKit.repair(skateboardPresets[3]);
    await lib.save(a);
    await lib.save(b);
    await lib.save(a);
    final again = RideLibrary(storage);
    await again.load();
    expect(again.items.map((d) => d.name), ['Ace deck', b.name]);
    expect(sameRide(again.items.first, a), isTrue);
    final bytes = rideBytes(b);
    expect(isRideBytes(bytes), isTrue);
    expect(sameRide(rideFromBytes(bytes), b), isTrue);
    expect(isRideBytes(characterBytes(junoDesign)), isFalse);
    expect(
      () => rideFromBytes(characterBytes(junoDesign)),
      throwsFormatException,
    );
  });

  test('the camera glides to shots and keeps the user\'s turn', () {
    final cam = RideCam();
    final small = buildRideModel(skateboardType.start);
    cam.fit(small);
    cam.go('underside');
    for (var i = 0; i < 200; i++) {
      cam.update(1 / 60);
    }
    expect(cam.pitch, closeTo(small.shots['underside']!.pitch, 0.01));
    expect(cam.camera.position.y, lessThan(0));
    cam.drag(120, 0);
    final yaw = cam.yaw;
    // A longer deck: reframed, not turned back.
    final long = buildRideModel(
      skateboardType.start.copyWith(parts: {'shape': 'longboard'}),
    );
    cam.fit(long);
    for (var i = 0; i < 200; i++) {
      cam.update(1 / 60);
    }
    expect(cam.yaw, closeTo(yaw, 1e-6));
    expect(cam.dist, greaterThan(small.shots['underside']!.span));
    cam.zoom(1000);
    cam.update(10);
    expect(cam.dist, greaterThan(0.05));
  });

  for (final (ci, c) in cats.indexed) {
    for (final (pi, p) in c.pages.indexed) {
      testWidgets('ride ${c.label} › ${p.label} builds', (tester) async {
        await _pump(tester, cat: ci, page: pi);
        expect(tester.takeException(), isNull);
        expect(find.text(p.label.toUpperCase()), findsWidgets);
      });
    }
  }

  for (final (name, size) in [
    ('Retroid', const Size(451, 393)),
    ('phone', const Size(390, 844)),
  ]) {
    testWidgets('ride mode lays out on a $name screen', (tester) async {
      for (final (ci, c) in cats.indexed) {
        final home = await _pump(tester, cat: ci, size: size);
        expect(tester.takeException(), isNull, reason: c.label);
        expect(home.subject, SubjectKind.rides);
        for (var pi = 0; pi < c.pages.length; pi++) {
          final ride = tester.state<RideHomeState>(find.byType(RideHome));
          ride.goPage(pi);
          await tester.pump(const Duration(milliseconds: 50));
          expect(
            tooSmallToTap(tester),
            isEmpty,
            reason: '${c.label} › ${c.pages[pi].label}',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('switching modes keeps both designs', (tester) async {
    final home = await _pump(tester, subject: SubjectKind.character, cat: 1);
    expect(find.text('TYPE'), findsOneWidget);
    final hair = home.ctl.design.hair;
    home.setSubject(SubjectKind.rides);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(RideHome), findsOneWidget);
    expect(find.text('BOARDS'), findsOneWidget);
    final ride = tester.state<RideHomeState>(find.byType(RideHome));
    ride.goCategory(1);
    await tester.pump();
    ride.ctl.set(
      ride.ctl.design.copyWith(
        parts: {...ride.ctl.design.parts, 'shape': 'pintail'},
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    home.setSubject(SubjectKind.character);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(RideHome), findsNothing);
    expect(find.text('TYPE'), findsOneWidget);
    expect(home.ctl.design.hair, hair);
    home.setSubject(SubjectKind.rides);
    await tester.pump(const Duration(milliseconds: 50));
    // Back on the page it was left on, with its change and its undo.
    expect(find.text('SHAPE'), findsWidgets);
    expect(home.rides.ctl.design.parts['shape'], 'pintail');
    expect(home.rides.ctl.canUndo, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keys and a controller drive ride mode', (tester) async {
    final home = await _pump(tester, cat: 1);
    final ride = tester.state<RideHomeState>(find.byType(RideHome));
    expect(find.text('SHAPE'), findsWidgets);
    // C and Z: the categories; E and Q: the pages.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    expect(find.text('ART'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.text('WORD'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.pump();
    expect(ride.page.label, 'Shape');
    final shape = home.rides.ctl.design.parts['shape'];
    // A opens the shapes; the cursor there shows each on the board.
    ride.handlePad(PadButton.south);
    await tester.pump();
    ride.handlePad(PadButton.right);
    await tester.pump();
    expect(home.rides.ctl.preview, isNotNull);
    expect(home.rides.ctl.design.parts['shape'], shape);
    ride.handlePad(PadButton.south);
    await tester.pump();
    expect(home.rides.ctl.design.parts['shape'], isNot(shape));
    // Right on the row changes it there and then.
    final picked = home.rides.ctl.design.parts['shape'];
    ride.handlePad(PadButton.right);
    await tester.pump();
    expect(home.rides.ctl.design.parts['shape'], isNot(picked));
    // LT/RT wrap round the categories, LB/RB the pages.
    for (var i = 0; i < cats.length; i++) {
      ride.handlePad(PadButton.r2);
    }
    await tester.pump();
    expect(ride.category.id, 'deck');
    for (var i = 0; i < cats[1].pages.length; i++) {
      ride.handlePad(PadButton.r1);
    }
    await tester.pump();
    expect(ride.page.label, 'Shape');
    final before = home.rides.ctl.design;
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(sameRide(home.rides.ctl.design, before), isFalse);
    // (Only the deck was shuffled.)
    expect(home.rides.ctl.design.parts['wheels'], before.parts['wheels']);
    home.rides.ctl.undo();
    await tester.pump();
    expect(sameRide(home.rides.ctl.design, before), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stickers are added, moved and removed', (tester) async {
    final home = await _pump(tester, cat: 6, page: 1);
    final ride = tester.state<RideHomeState>(find.byType(RideHome));
    final c = home.rides.ctl;
    c.set(c.design.copyWith(decals: const []));
    await tester.pump();
    expect(find.textContaining('No stickers yet'), findsOneWidget);
    await goToRow(tester, ride, 'add');
    ride.handlePad(PadButton.south);
    await tester.pump();
    await tester.ensureVisible(find.text('Heart'));
    await tester.tap(find.text('Heart'));
    await tester.pump();
    expect(c.design.decals.single.art, 'heart');
    expect(c.decal, 0);
    expect(find.text('Across'), findsOneWidget);
    // Moved with the d-pad, the cursor staying on its row.
    await goToRow(tester, ride, 'across');
    final u = c.design.decals.single.u;
    ride.handlePad(PadButton.right);
    await tester.pump();
    expect(c.design.decals.single.u, greaterThan(u));
    await goToRow(tester, ride, 'turn');
    ride.handlePad(PadButton.right);
    await tester.pump();
    expect(c.design.decals.single.turn, isNot(0));
    expect(c.decal, 0);
    // (A finger: the phone's own keyboard.)
    ride.setInputMode(InputMode.touch);
    final word = find.byKey(const Key('stickerWordButton'));
    await tester.ensureVisible(word);
    await tester.pump();
    await tester.tap(word);
    await tester.pump();
    await tester.enterText(find.byKey(const Key('askText')), 'yo!');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.design.decals.last.art, 'word:YO!');
    expect(c.decal, 1);
    final off = find.text('Take this sticker off');
    await tester.ensureVisible(off);
    await tester.pump();
    await tester.tap(off);
    await tester.pump();
    expect(c.design.decals.single.art, 'heart');
    expect(RideKit.validate(c.design), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
