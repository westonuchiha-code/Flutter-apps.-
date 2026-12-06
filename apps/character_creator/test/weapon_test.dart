import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/saves.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/stage.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_creator/src/tabs_gear.dart';
import 'package:character_creator/src/weapons/weapon_controller.dart';
import 'package:character_creator/src/weapons/weapon_render.dart';
import 'package:character_creator/src/weapons/weapon_stage.dart';
import 'package:character_creator/src/weapons/weapon_tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'widget_test.dart' show tooSmallToTap;

Future<(CreatorHomeState, ShellServices)> _pump(
  WidgetTester tester, {
  int cat = 0,
  int page = 0,
  SubjectKind subject = SubjectKind.weapons,
  Size size = const Size(1280, 800),
  CharacterLibrary? characters,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('creator_weapon_test');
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
          library:
              characters ?? (CharacterLibrary(services.storage)..loaded = true),
          rideLibrary: RideLibrary(services.storage)..loaded = true,
          weaponLibrary: WeaponLibrary(services.storage)..loaded = true,
          startCategory: cat,
          startSub: page,
          startSubject: subject,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return (tester.state<CreatorHomeState>(find.byType(CreatorHome)), services);
}

/// Real time for files and pictures, then a frame.
Future<void> _idle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump(const Duration(milliseconds: 30));
}

void main() {
  // (A picture shared between tests could be left waiting in one that
  // ended: each test uploads its own.)
  setUp(() => TextureCache.instance.enabled = false);
  tearDown(() => TextureCache.instance.enabled = true);

  test('undo, redo, repair and shuffle', () {
    final c = WeaponController();
    expect(c.design, startWeapon);
    c.set(c.design.copyWith(type: 'kiteShield'));
    // (A colourway of another type: its own first instead.)
    expect(c.design.colourway, weaponType('kiteShield')!.colourways.first.id);
    c.rename('  Guard ');
    expect(c.design.name, 'Guard');
    c.undo();
    expect(c.design.name, startWeapon.name);
    c.redo();
    expect(c.design.name, 'Guard');
    c.set(c.design.copyWith(name: ''));
    expect(c.design.name, isNotEmpty, reason: 'never without a name');
    final before = c.design;
    c.randomise();
    expect(c.design.type, before.type, reason: 'only the colourway');
    expect(c.design.colourway, isNot(before.colourway));
    for (var i = 0; i < 20; i++) {
      c.randomise(all: true);
      expect(buildWeaponModel(c.design), isNotNull);
    }
    c.startPreview(const WeaponDesign('longSword', 'dusk'));
    expect(c.shown.type, 'longSword');
    c.endPreview();
    expect(c.shown, c.design);
  });

  test('every design is offered, old ids load whole', () {
    for (final t in weaponTypes) {
      expect(repairWeapon(WeaponDesign(t.id)).type, t.id);
    }
    // A first-save weapon (old id, old colourway) is kept as it was.
    expect(
      weaponFromBytes(
        utf8.encode(
          '{"kind":"weapon","type":"roundShield","colourway":"hornet","name":"Sting"}',
        ),
      ),
      const WeaponDesign('roundShield', 'hornet', 'Sting'),
    );
    // An unknown colourway falls back to the design's first.
    expect(
      repairWeapon(const WeaponDesign('gunShield', 'nope', 'Bang')).colourway,
      weaponType('gunShield')!.colourways.first.id,
    );
    expect(
      builtInWeapons(WeaponCarry.leftForearm).length,
      weaponTypesOf(WeaponKind.shield).length,
    );
  });

  test('weapons save and load (device list and Locker bytes)', () async {
    final dir = Directory.systemTemp.createTempSync('creator_weapons');
    addTearDown(() => dir.deleteSync(recursive: true));
    final storage = AppStorage(dir);
    final lib = WeaponLibrary(storage);
    const a = WeaponDesign('longSword', 'sunforge', 'Dawn');
    const b = WeaponDesign('roundShield', 'hornet', 'Sting');
    await lib.save(a, thumb: [1, 2]);
    await lib.save(b);
    await lib.save(a);
    final again = WeaponLibrary(storage);
    await again.load();
    expect(again.items, [a, b]);
    expect(await again.thumb('Dawn'), [1, 2]);
    await again.delete('Dawn');
    expect(again.items, [b]);
    expect(await again.thumb('Dawn'), isNull);

    final bytes = weaponBytes(a);
    expect(isWeaponBytes(bytes), isTrue);
    expect(weaponFromBytes(bytes), a);
    expect(jsonDecode(utf8.decode(bytes))['kind'], 'weapon');
    expect(isWeaponBytes(characterBytes(junoDesign)), isFalse);
    expect(
      () => weaponFromBytes(characterBytes(junoDesign)),
      throwsFormatException,
    );
  });

  test('the turntable frames every weapon', () async {
    for (final t in weaponTypes) {
      final show = WeaponDisplay(
        await instantiateWeapon(buildWeaponModel(WeaponDesign(t.id))!),
      );
      expect(show.height, greaterThan(0.2), reason: t.id);
      expect(show.span, greaterThan(show.height), reason: t.id);
      // (It stands on the floor, its middle over the turntable's.)
      final b = <double>[];
      show.root.visit(Matrix4.identity(), (n, w) {
        if (n.mesh == null) return;
        final p = n.mesh!.positions;
        for (var i = 0; i < p.length; i += 3) {
          b.add(w.transformed3(Vector3(p[i], p[i + 1], p[i + 2])).y);
        }
      });
      expect(
        b.reduce((x, y) => x < y ? x : y),
        closeTo(WeaponDisplay.lift, 1e-3),
      );
      final cam = WeaponCam()..fit(show);
      expect(
        cam.at.y,
        closeTo(show.centre.y - show.span * WeaponCam.lookBelow, 1e-6),
      );
      show.dispose();
    }
  });

  for (final (name, size) in [
    ('TV', const Size(1920, 1080)),
    ('Retroid', const Size(451, 393)),
  ]) {
    testWidgets('every weapon page lays out on a $name screen', (tester) async {
      for (final (kind, d) in const [
        (WeaponKind.sword, WeaponDesign('glassPaddle', '', 'Club')),
        (WeaponKind.shield, WeaponDesign('gunShield', '', 'Bang')),
      ]) {
        for (final (ci, c) in weaponCategoriesFor(kind).indexed) {
          for (final (pi, p) in c.pages.indexed) {
            await _pump(tester, cat: ci, page: pi, size: size);
            final w = tester.state<WeaponHomeState>(find.byType(WeaponHome));
            w.ctl.load(d);
            w.goCategory(ci, pageIndex: pi);
            await tester.pump(const Duration(milliseconds: 50));
            final why = '${kind.name} ${c.label} › ${p.label}';
            expect(w.category.id, c.id, reason: why);
            expect(w.page.label, p.label, reason: why);
            expect(find.text(p.label.toUpperCase()), findsWidgets, reason: why);
            expect(tooSmallToTap(tester), isEmpty, reason: why);
            expect(tester.takeException(), isNull, reason: why);
            await tester.pumpWidget(const SizedBox());
          }
        }
      }
    });
  }

  testWidgets('the Start menu reaches the Weapon Creator and back', (
    tester,
  ) async {
    final (home, _) = await _pump(tester, subject: SubjectKind.character);
    home.setInputMode(InputMode.pad);
    Future<void> menu(CreatorInput input, String label) async {
      input.handlePad(PadButton.start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      for (
        var i = 0;
        i < 20 && find.text(label).hitTestable().evaluate().isEmpty;
        i++
      ) {
        input.handlePad(PadButton.r1);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.tap(find.text(label));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    await menu(home, 'Weapon Creator');
    expect(home.subject, SubjectKind.weapons);
    final w = tester.state<WeaponHomeState>(find.byType(WeaponHome));
    // The pad: LT/RT the categories, left/right a row's value.
    w.stepCategory(1);
    await tester.pump();
    expect(w.category.id, 'parts');
    expect(w.page.label, 'Blade');
    final was = w.ctl.design.partAt(WeaponSlot.blade);
    w.setInputMode(InputMode.pad);
    for (final b in [PadButton.up, PadButton.right]) {
      w.handlePad(b);
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(w.ctl.design.partAt(WeaponSlot.blade), isNot(was));
    expect(w.ctl.design.type, startWeapon.type, reason: 'only the blade');
    w.stepCategory(1);
    await tester.pump();
    expect(w.category.id, 'colours');
    await menu(w, 'Ride Creator');
    expect(home.subject, SubjectKind.rides);
    home.setSubject(SubjectKind.weapons);
    await tester.pump(const Duration(milliseconds: 50));
    // Its design and page were kept.
    expect(home.weapons.ctl.design.partAt(WeaponSlot.blade), isNot(was));
    final again = tester.state<WeaponHomeState>(find.byType(WeaponHome));
    expect(again.category.id, 'colours');
    await menu(again, 'Character Creator');
    expect(home.subject, SubjectKind.character);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a weapon saves to the device and the Asset Locker, and loads', (
    tester,
  ) async {
    final (home, services) = await _pump(tester);
    final w = tester.state<WeaponHomeState>(find.byType(WeaponHome));
    Future<void> idle([int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    w.ctl.set(const WeaponDesign('kiteShield', 'wildfire', 'Blaze wall'));
    await tester.pump();
    unawaited(w.save());
    for (var i = 0; i < 200 && !home.weapons.library!.has('Blaze wall'); i++) {
      await idle(1);
    }
    expect(home.weapons.library!.items.single.name, 'Blaze wall');
    List<AssetInfo> presets = const [];
    for (var i = 0; i < 100 && presets.isEmpty; i++) {
      await idle(1);
      presets = (await tester.runAsync(
        () => services.locker.list(type: AssetType.preset),
      ))!;
    }
    expect(presets.map((a) => a.name), ['Blaze wall']);
    expect(presets.single.extra['kind'], WeaponDesign.kind);
    expect(isCreation(presets.single), isTrue);
    final bytes = (await tester.runAsync(
      () => services.locker.read(presets.single),
    ))!;
    expect(weaponFromBytes(bytes), w.ctl.design);

    // Loaded back (as the Locker's picker or My saves would).
    w.ctl.load(startWeapon);
    w.ctl.load(weaponFromBytes(bytes));
    expect(w.ctl.design.name, 'Blaze wall');
    expect(w.ctl.canUndo, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the character carries a sword and a shield, moves and all', (
    tester,
  ) async {
    final gear = categories.indexWhere((c) => c.id == 'gear');
    final (home, services) = await _pump(
      tester,
      subject: SubjectKind.character,
      cat: gear,
    );
    // A saved weapon is offered beside the built-ins.
    const mine = WeaponDesign('longSword', 'glacier', 'Frost');
    home.weapons.library!.items.add(mine);
    home.goCategory(gear);
    await tester.pump();
    final rows = home.nav.rows();
    expect(rows.map((r) => r.label), containsAll(['Right hand', 'Left arm']));
    final right = rows.firstWhere((r) => r.label == 'Right hand') as ChoiceRow;
    final labels = [for (final c in right.choices) c.label];
    expect(labels.first, 'Nothing');
    expect(labels, contains('Frost'));
    expect(labels.length, 1 + 1 + builtInWeapons(WeaponCarry.rightHand).length);

    // The pad: down to the row, right picks the next (Frost).
    home.setInputMode(InputMode.pad);
    for (final b in [PadButton.up, PadButton.right]) {
      home.handlePad(b);
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(home.ctl.design.rightHand, mine);
    home.ctl.set(
      home.ctl.design.withWeapon(
        WeaponCarry.leftForearm,
        const WeaponDesign('kiteShield', 'royal'),
      ),
    );
    // A built-in in another colourway: still chosen on its row, its
    // colours beside it.
    home.ctl.set(
      home.ctl.design.withWeapon(
        WeaponCarry.leftForearm,
        const WeaponDesign('kiteShield', 'moss'),
      ),
    );
    await tester.pump();
    final gearRows = home.nav.rows();
    final left = gearRows.firstWhere((r) => r.label == 'Left arm') as ChoiceRow;
    expect(left.at, greaterThan(0));
    final colours =
        gearRows.firstWhere((r) => r.label == 'Shield colours') as ChoiceRow;
    expect(colours.choices[colours.at].label, 'Moss');
    expect([
      for (final c in left.choices) c.label,
    ], containsAll(['Pavise', 'Gun shield', 'Beast face']));
    home.ctl.set(
      home.ctl.design.withWeapon(
        WeaponCarry.leftForearm,
        const WeaponDesign('kiteShield', 'royal'),
      ),
    );
    final stage = tester.state<CharacterStageState>(
      find.byType(CharacterStage),
    );
    stage.flushRebuild();
    for (var i = 0; i < 200 && stage.weapons.length < 2; i++) {
      await _idle(tester);
    }
    expect(stage.weapons.map((w) => w.model.type.id), [
      'longSword',
      'kiteShield',
    ]);
    final c = stage.character!;
    expect(c.joints['handR']!.children, contains(stage.weapons[0].node));
    expect(c.joints['lowerArmL']!.children, contains(stage.weapons[1].node));
    // (The kite shield settles to each pose.)
    expect(c.posed, isNotEmpty);
    // A move plays with them on.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(tester.takeException(), isNull);

    // Saved with the character, and read back.
    final lib = CharacterLibrary(services.storage);
    await tester.runAsync(() => lib.save(home.ctl.design));
    final back = CharacterLibrary(services.storage);
    await tester.runAsync(back.load);
    expect(back.items.single.rightHand, mine);
    expect(back.items.single.leftArm?.type, 'kiteShield');
    final fromLocker = characterFromBytes(characterBytes(home.ctl.design));
    expect(fromLocker.toJson(), home.ctl.design.toJson());

    // Taken off: the figure is built again without them.
    home.ctl.set(
      home.ctl.design
          .withWeapon(WeaponCarry.rightHand, null)
          .withWeapon(WeaponCarry.leftForearm, null),
    );
    stage.flushRebuild();
    for (var i = 0; i < 200 && stage.weapons.isNotEmpty; i++) {
      await _idle(tester);
    }
    expect(stage.weapons, isEmpty);
    expect(home.ctl.design.toJson().containsKey('weapons'), isFalse);
    expect(tester.takeException(), isNull);
  });

  test('an old character file loads unchanged', () {
    final old = junoDesign.toJson();
    expect(old.containsKey('weapons'), isFalse);
    final d = CharacterDesign.fromJson(jsonDecode(jsonEncode(old)));
    expect(d.rightHand, isNull);
    expect(d.leftArm, isNull);
    expect(jsonEncode(d.toJson()), jsonEncode(old));
  });
}
