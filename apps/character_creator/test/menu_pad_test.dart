// The Start menu with a controller only: name, save (and the "saved
// already" question), My saves, the Asset Locker, .glb and .png exports,
// randomise, the look and the backdrop (changed on the spot), a ride,
// Settings (Graphics: Gentle) and About, each driven by d-pad, A and B
// presses alone; LB and RB flip its pages.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/exports.dart';
import 'package:character_creator/src/graphics_safety.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/saves.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/text_entry.dart';
import 'package:character_kit/facet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

/// The menu's entries: how their labels start.
const _menu = {
  'resume': 'Resume', 'undo': 'Undo', 'redo': 'Redo', 'name': 'Name:', //
  'save': 'Save', 'saves': 'My saves', 'load': 'Load from', //
  'glb': 'Export 3D', 'png': 'Export picture', 'random': 'Randomise',
  'ride': 'Ride Creator',
  'weapon': 'Weapon Creator',
  'look': 'Look',
  'backdrop': 'Backdrop', //
  'shot': 'Camera', 'settings': 'Settings', 'about': 'About',
};

/// Checks [bytes] is a well-formed binary glTF 2.0 file.
void expectValidGlb(Uint8List bytes) {
  final b = ByteData.sublistView(bytes);
  expect(bytes.length, greaterThan(20));
  expect(b.getUint32(0, Endian.little), 0x46546C67, reason: 'magic glTF');
  expect(b.getUint32(4, Endian.little), 2, reason: 'version 2');
  expect(b.getUint32(8, Endian.little), bytes.length, reason: 'length');
  var at = 12, chunks = 0;
  Map<String, Object?>? json;
  while (at < bytes.length) {
    final len = b.getUint32(at, Endian.little);
    final type = b.getUint32(at + 4, Endian.little);
    expect(len % 4, 0, reason: 'chunks are 4-byte aligned');
    expect(at + 8 + len, lessThanOrEqualTo(bytes.length));
    if (chunks == 0) {
      expect(type, 0x4E4F534A, reason: 'the JSON chunk first');
      json = jsonDecode(
        utf8.decode(bytes.sublist(at + 8, at + 8 + len)).trim(),
      ) as Map<String, Object?>;
    } else {
      expect(type, 0x004E4942, reason: 'then BIN');
    }
    at += 8 + len;
    chunks++;
  }
  expect(at, bytes.length);
  expect((json!['asset']! as Map)['version'], '2.0');
  expect((json['meshes']! as List), isNotEmpty);
  expect((json['nodes']! as List), isNotEmpty);
}

void main() {
  testWidgets('the Start menu, controller only', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('creator_menu');
    addTearDown(() => dir.deleteSync(recursive: true));
    final out = Directory('${dir.path}/exports');
    Exports.folderOverride = out;
    Exports.directOverride = null;
    addTearDown(() => Exports.folderOverride = null);
    final services = (await tester.runAsync(
      () => ShellServices.create(appConfig, root: dir),
    ))!;
    final locker = services.locker;
    final library = CharacterLibrary(services.storage)..loaded = true;
    final factory = ModelFactory(inline: true);
    await tester.pumpWidget(
      ShellApp(
        services: services,
        home: (_) => CreatorApp(
          factory: factory,
          thumbs: ThumbCache(factory, enabled: false),
          home: CreatorHome(sfx: Sfx(enabled: false), library: library),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));

    // Real time for files and isolates, frames in between.
    Future<void> idle([int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    Future<void> until(bool Function() done, String what) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await idle(1);
      }
      expect(done(), isTrue, reason: what);
    }

    Future<void> press(PadButton b) async {
      home.handlePad(b);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
    }

    String? focusedText() {
      final c = FocusManager.instance.primaryFocus?.context;
      if (c == null) return null;
      String? t;
      void look(Element e) {
        if (t != null) return;
        if (e.widget is Text) t = (e.widget as Text).data;
        e.visitChildren(look);
      }

      (c as Element).visitChildren(look);
      return t;
    }

    /// Start, down to [id], A. [stays]: a setting changed on the spot,
    /// the menu still open (B closes it).
    Future<void> choose(String id, {bool stays = false}) async {
      await press(PadButton.start);
      await idle(5);
      expect(find.text('MENU'), findsOneWidget);
      expect(focusedText(), 'Resume', reason: 'the cursor starts on Resume');
      bool there() => _menu[id]!
          .split('|')
          .any((l) => focusedText()?.startsWith(l) ?? false);
      for (var i = 0; i < 20 && !there(); i++) {
        await press(PadButton.down);
      }
      expect(there(), isTrue, reason: 'the d-pad reaches $id');
      await press(PadButton.south);
      await idle(5);
      if (stays) {
        expect(find.text('MENU'), findsOneWidget, reason: id);
        expect(there(), isTrue, reason: '$id: the cursor stays on it');
        await press(PadButton.east);
        await idle(5);
      }
      expect(find.text('MENU'), findsNothing, reason: id);
    }

    // LB and RB flip the menu's pages, round and round; down runs off the
    // end of a page onto the next.
    await press(PadButton.start);
    await idle(5);
    expect(focusedText(), 'Resume');
    await press(PadButton.r1);
    expect(focusedText(), startsWith('Save'));
    await press(PadButton.r1);
    expect(focusedText(), 'Look');
    await press(PadButton.r1);
    expect(focusedText(), 'Controls');
    await press(PadButton.r1);
    expect(focusedText(), 'Resume');
    await press(PadButton.l1);
    expect(focusedText(), 'Controls');
    await press(PadButton.up);
    expect(
      find.text('Backdrop'),
      findsOneWidget,
      reason: 'up: the page before',
    );
    expect(focusedText(), isNot('Controls'));
    await press(PadButton.down);
    expect(focusedText(), 'Controls');
    await press(PadButton.east);
    await idle(5);
    expect(find.text('MENU'), findsNothing);

    // B, Start and Resume close the menu.
    for (final b in [PadButton.east, PadButton.start]) {
      await press(PadButton.start);
      expect(find.text('MENU'), findsOneWidget);
      await press(b);
      await idle(5);
      expect(find.text('MENU'), findsNothing);
      expect(padScopes, isEmpty);
    }
    await choose('resume');
    expect(padScopes, isEmpty);

    // Name: the on-screen keyboard; A on DONE keeps the name.
    home.ctl.rename('Juno');
    await choose('name');
    expect(find.byType(PadKeyboard), findsOneWidget);
    expect(focusedText(), 'DONE', reason: 'A accepts the name as it is');
    await press(PadButton.south);
    await idle(5);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, 'Juno');
    // Rub out, type two letters (up from DONE is the bottom letter row),
    // Start is done.
    await choose('name');
    for (var i = 0; i < 4; i++) {
      await press(PadButton.west);
    }
    await press(PadButton.up);
    final letter = focusedText()!;
    await press(PadButton.south);
    await press(PadButton.south);
    await press(PadButton.start);
    await idle(5);
    expect(home.ctl.design.name, letter.toUpperCase() + letter.toLowerCase());
    // B cancels and changes nothing.
    await choose('name');
    await press(PadButton.west);
    await press(PadButton.east);
    await idle(5);
    expect(find.byType(PadKeyboard), findsNothing);
    expect(home.ctl.design.name, letter.toUpperCase() + letter.toLowerCase());
    home.ctl.rename('Juno');
    await tester.pump();

    // Save: on this device and in the Locker.
    await choose('save');
    await until(() => library.has('Juno'), 'saved on the device');
    Future<List<AssetInfo>> presets() async =>
        (await tester.runAsync(() => locker.list(type: AssetType.preset)))!;
    var inLocker = <AssetInfo>[];
    for (var i = 0; i < 100 && inLocker.isEmpty; i++) {
      await idle(1);
      inLocker = await presets();
    }
    expect(inLocker.map((a) => a.name), ['Juno']);
    final saved = home.ctl.design.toJson();
    final bytes = (await tester.runAsync(() => locker.read(inLocker.single)))!;
    expect(characterFromBytes(bytes).toJson(), saved);

    // A different character under the same name: asked first. B cancels.
    home.ctl.load(CharacterDesign.random(77).copyWith(name: 'Juno'));
    home.savedAs = null;
    await tester.pump();
    await choose('save');
    expect(find.text('"Juno" IS SAVED ALREADY'), findsOneWidget);
    expect(focusedText(), 'Replace it');
    await press(PadButton.east);
    await idle(5);
    expect(find.text('"Juno" IS SAVED ALREADY'), findsNothing);
    expect(library.items.single.toJson(), saved, reason: 'B saves nothing');
    // Keep both: down, A.
    await choose('save');
    await press(PadButton.down);
    expect(focusedText(), 'Keep both');
    await press(PadButton.south);
    await until(() => library.has('Juno 2'), 'kept both');
    expect(home.ctl.design.name, 'Juno 2');
    final second = home.ctl.design.toJson();
    for (var i = 0; i < 100 && inLocker.length < 2; i++) {
      await idle(1);
      inLocker = await presets();
    }
    expect(inLocker.map((a) => a.name).toSet(), {'Juno', 'Juno 2'});

    // Load from the Asset Locker: the newest has the cursor.
    home.ctl.load(CharacterDesign.random(3));
    await tester.pump();
    await choose('load');
    // (The list is read after the dialog opens; then the cursor is on
    // the newest.)
    await until(() => focusedText() == 'Juno 2', 'the Locker picker');
    expect(focusedText(), 'Juno 2');
    await press(PadButton.right);
    expect(focusedText(), 'Juno');
    await press(PadButton.south);
    await until(
      () => find.byType(LockerPickDialog).evaluate().isEmpty,
      'picked',
    );
    await idle(5);
    expect(home.ctl.design.toJson(), saved, reason: 'loaded = saved');
    // B closes it without loading.
    await choose('load');
    await until(
      () => find.byType(LockerPickDialog).evaluate().isNotEmpty,
      'the Locker picker again',
    );
    await press(PadButton.east);
    await idle(5);
    expect(find.byType(LockerPickDialog), findsNothing);
    expect(home.ctl.design.toJson(), saved);

    // My saves: the first save has the cursor, A loads it.
    home.ctl.load(CharacterDesign.random(4));
    await tester.pump();
    await choose('saves');
    expect(find.byType(SavesDialog), findsOneWidget);
    final first = library.items.first;
    expect(focusedText(), first.name);
    await press(PadButton.south);
    await idle(5);
    expect(find.byType(SavesDialog), findsNothing);
    expect(home.ctl.design.toJson(), first.toJson());
    expect(first.toJson(), anyOf(equals(saved), equals(second)));
    // The bumpers flip its tabs: rides, weapons, the Asset Locker, round
    // again.
    await choose('saves');
    final saves = tester.state<SavesDialogState>(find.byType(SavesDialog));
    expect(saves.tab, 0);
    await press(PadButton.r1);
    expect(saves.tab, 1);
    expect(find.text('No rides saved yet.'), findsOneWidget);
    await press(PadButton.r1);
    expect(saves.tab, 2);
    expect(find.text('No weapons saved yet.'), findsOneWidget);
    await press(PadButton.r1);
    expect(saves.tab, 3);
    expect(focusedText(), 'Open the Asset Locker');
    await press(PadButton.r1);
    expect(saves.tab, 0);
    await press(PadButton.l1);
    await press(PadButton.l1);
    expect(saves.tab, 2);
    await press(PadButton.l1);
    await press(PadButton.l1);
    expect(focusedText(), library.items.first.name);
    // Nothing on it but the saves: no bins, no Close button to step over.
    expect(find.text('Delete'), findsOneWidget, reason: "X's prompt only");
    expect(find.byKey(const Key('pickClose')), findsNothing);
    // Delete one: X, then the question (cursor on "Keep it"; B keeps it;
    // down, A deletes).
    await press(PadButton.west);
    await idle(5);
    expect(find.textContaining('DELETE "'), findsOneWidget);
    await press(PadButton.east);
    await idle(5);
    expect(find.textContaining('DELETE "'), findsNothing);
    expect(library.items.length, 2);
    await press(PadButton.west);
    await idle(5);
    expect(find.textContaining('DELETE "'), findsOneWidget);
    expect(focusedText(), 'Keep it');
    await press(PadButton.down);
    await press(PadButton.south);
    await until(() => library.items.length == 1, 'deleted');
    await idle(5);
    expect(focusedText(), library.items.first.name, reason: 'cursor kept');
    // The Asset Locker tab goes on to the Locker's picker.
    await press(PadButton.l1);
    await press(PadButton.south);
    await until(
      () => find.byType(LockerPickDialog).evaluate().isNotEmpty,
      'the Locker picker from My saves',
    );
    await idle(5);
    expect(find.byType(SavesDialog), findsNothing);
    await press(PadButton.east);
    await idle(5);
    expect(find.byType(LockerPickDialog), findsNothing);
    await choose('saves');
    await press(PadButton.east);
    await idle(5);
    expect(find.byType(SavesDialog), findsNothing);
    expect(padScopes, isEmpty);

    // Exports: with a controller no save dialog, straight to the folder.
    home.ctl.load(CharacterDesign.fromJson(saved));
    await tester.pump();
    await choose('glb');
    final glb = File('${out.path}/Juno.glb');
    await until(glb.existsSync, 'the .glb written');
    await idle(10);
    expectValidGlb(glb.readAsBytesSync());
    await choose('glb');
    await until(
      () => File('${out.path}/Juno 2.glb').existsSync(),
      'a second export gets a number, not written over',
    );
    await idle(10);
    await choose('png');
    final png = File('${out.path}/Juno.png');
    await until(png.existsSync, 'the .png written');
    expect(png.readAsBytesSync().sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    await idle(10);
    Future<List<String>> names(AssetType t) async => [
      for (final a in (await tester.runAsync(() => locker.list(type: t)))!)
        a.name,
    ];
    var pictures = <String>[];
    for (var i = 0; i < 100 && pictures.isEmpty; i++) {
      await idle(1);
      pictures = await names(AssetType.picture);
    }
    expect(pictures, contains('Juno'), reason: 'the picture in the Locker');
    expect(await names(AssetType.model), contains('Juno'));

    // Randomise, the looks.
    final before = home.ctl.design.toJson();
    await choose('random');
    await idle(5);
    expect(home.ctl.design.toJson(), isNot(before));
    // Undo and Redo are in the menu (a controller has no keys for them).
    final shuffled = home.ctl.design.toJson();
    await choose('undo');
    expect(home.ctl.design.toJson(), before);
    await choose('redo');
    expect(home.ctl.design.toJson(), shuffled);
    final look = home.look, backdrop = home.backdrop;
    await choose('look', stays: true);
    expect(home.look, isNot(look));
    await choose('backdrop', stays: true);
    expect(home.backdrop, backdrop.step(1));
    // Left and right change a setting too: the camera shot, there and back.
    await press(PadButton.start);
    await idle(5);
    await press(PadButton.r1);
    await press(PadButton.r1);
    await press(PadButton.down);
    await press(PadButton.down);
    expect(focusedText(), 'Camera');
    expect(find.text('This page'), findsOneWidget);
    await press(PadButton.right);
    expect(find.text('Close up'), findsOneWidget);
    await press(PadButton.left);
    expect(find.text('This page'), findsOneWidget);
    await press(PadButton.east);
    await idle(5);
    expect(find.text('MENU'), findsNothing);

    // Settings: down to Graphics, A opens its list, down, A picks Gentle,
    // B goes back.
    expect(services.settings.get(graphicsSetting), 'normal');
    await choose('settings');
    await idle(5);
    expect(find.byType(SettingsPage), findsOneWidget);
    var steps = 0;
    while (FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<DropdownButton<String>>()
                ?.value !=
            'normal' &&
        steps++ < 30) {
      await press(PadButton.down);
    }
    expect(steps, lessThan(30), reason: 'the Graphics setting reached');
    await press(PadButton.south);
    await idle(10);
    await press(PadButton.down);
    await press(PadButton.south);
    await idle(10);
    expect(services.settings.get(graphicsSetting), 'gentle');
    await press(PadButton.east);
    await idle(10);
    expect(find.byType(SettingsPage), findsNothing);
    // And back to Normal.
    await choose('settings');
    await idle(5);
    steps = 0;
    while (FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<DropdownButton<String>>()
                ?.value !=
            'gentle' &&
        steps++ < 30) {
      await press(PadButton.down);
    }
    await press(PadButton.south);
    await idle(10);
    await press(PadButton.up);
    await press(PadButton.south);
    await idle(10);
    expect(services.settings.get(graphicsSetting), 'normal');
    await press(PadButton.start);
    await idle(10);
    expect(find.byType(SettingsPage), findsNothing);

    // About opens and B closes it.
    await choose('about');
    await idle(5);
    expect(find.byType(AboutShellPage), findsOneWidget);
    await press(PadButton.east);
    await idle(10);
    expect(find.byType(AboutShellPage), findsNothing);

    // Make a ride, and back.
    await choose('ride');
    await idle(10);
    expect(home.subject, SubjectKind.rides);
    // The ride's menu: save (A on Save ride), then its .glb.
    final ride = tester.state<RideHomeState>(find.byType(RideHome));
    Future<void> ridePad(PadButton b) async {
      ride.handlePad(b);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
    }

    Future<void> rideMenu(String label) async {
      await ridePad(PadButton.start);
      await idle(5);
      expect(focusedText(), 'Resume');
      for (var i = 0; i < 20 && !focusedText()!.startsWith(label); i++) {
        await ridePad(PadButton.down);
      }
      expect(focusedText(), startsWith(label));
      await ridePad(PadButton.south);
      await idle(5);
      expect(find.text('MENU'), findsNothing);
    }

    final board = home.rides.ctl.design;
    await rideMenu('Save ride');
    await until(
      () => home.rides.library?.has(board.name) ?? false,
      'the ride saved',
    );
    await rideMenu('Export 3D');
    final rideGlb = File(
      '${out.path}/${Exports.fileName(board.name, 'ride')}.glb',
    );
    await until(rideGlb.existsSync, 'the ride .glb written');
    await idle(10);
    expectValidGlb(rideGlb.readAsBytesSync());
    home.setSubject(SubjectKind.character);
    await idle(10);
    expect(padScopes, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
