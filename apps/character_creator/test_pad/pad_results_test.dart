// The controller's results, not only "nothing throws" (the owner found
// bugs the mashing tests missed: a colour changing another slot, a
// change that didn't show, a grid that didn't put things back). For
// every page of the character and the ride, on a TV and on the Retroid:
// - the d-pad reaches every row;
// - left/right on a row changes the design, the picture on the stage
//   (TV: the built model drawn from five sides), and nothing else moves:
//   the cursor stays on the same row at the same place;
// - a colour row changes one colour of the design, its own;
// - undo puts the design back exactly, redo does it again;
// - A on a grid row opens the grid on the chosen cell, B closes it and
//   the design, the model and the cursor are as they were;
// - each page remembers its row through RB/LB and RT/LT.
// And: LB/RB and LT/RT walk every page and category and wrap round; the
// Start menu's Undo and Redo work with the pad.
// (Slow: run by chaos.yml with the other d-pad walks:
//   flutter test test_pad)
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/moves_picker.dart';
import 'package:character_creator/src/pad_core.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/rides/ride_controller.dart';
import 'package:character_creator/src/rides/ride_stage.dart';
import 'package:character_creator/src/rides/ride_tabs.dart';
import 'package:character_creator/src/row_panel.dart';
import 'package:character_creator/src/rows.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/stage.dart';
import 'package:character_creator/src/subject.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:character_kit/facet.dart';
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';
import 'package:ride_kit/ride_kit.dart';

Future<void> _pump(
  WidgetTester tester, {
  required int cat,
  required int sub,
  required Size size,
  SubjectKind subject = SubjectKind.character,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('results_test');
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
          startSub: sub,
          startSubject: subject,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

/// A design's JSON as path → value (lists by index), to see which
/// values a press changed.
Map<String, Object?> _flat(Object? j, [String at = '']) {
  final out = <String, Object?>{};
  if (j is Map) {
    for (final e in j.entries) {
      out.addAll(_flat(e.value, '$at/${e.key}'));
    }
  } else if (j is List) {
    for (var i = 0; i < j.length; i++) {
      out.addAll(_flat(j[i], '$at[$i]'));
    }
    if (j.isEmpty) out['$at[]'] = 0;
  } else {
    out[at] = j;
  }
  return out;
}

List<String> _changed(Map<String, Object?> a, Map<String, Object?> b) => [
  for (final k in {...a.keys, ...b.keys})
    if (a[k] != b[k]) k,
];

/// What a row shows as its value.
String _value(PageRow? r) => switch (r) {
  ChoiceRow() => '${r.value} ${r.position}',
  ColourRow() => '${r.value}',
  NumberRow() => r.text,
  SwitchRow() => '${r.value}',
  _ => '',
};

/// The five cameras the picture is checked from: front, back, side,
/// the face close up and the feet close up.
final _cams = [
  Camera(position: Vector3(0, 0.85, 3.4), fov: 45),
  Camera(position: Vector3(0, 0.85, -3.4), yaw: math.pi, fov: 45),
  Camera(position: Vector3(3.4, 0.85, 0), yaw: math.pi / 2, fov: 45),
  Camera(position: Vector3(0, 1.45, 1.1), fov: 40),
  Camera(position: Vector3(0, 0.35, 1.3), pitch: -0.2, fov: 45),
];

/// The ride's: above, below, the side and the end.
final _rideCams = [
  Camera(position: Vector3(0, 1.6, 0.01), pitch: -math.pi / 2 + 0.01, fov: 50),
  Camera(position: Vector3(0, -1.2, 0.01), pitch: math.pi / 2 - 0.01, fov: 50),
  Camera(position: Vector3(1.4, 0.3, 0), yaw: math.pi / 2, fov: 50),
  Camera(position: Vector3(0, 0.3, 1.4), pitch: -0.1, fov: 50),
];

/// A hash of [root] drawn from [cams] (the clean look, no fog).
Future<int> _picture(Node root, List<Camera> cams) async {
  const size = ui.Size(120, 160);
  var h = 0x811C9DC5;
  for (final cam in cams) {
    final scene = Scene(sky: 0xFF000000)..root.add(root);
    final rec = ui.PictureRecorder();
    Renderer().paint(
      ui.Canvas(rec),
      size,
      scene,
      cam,
      RenderOptions.clean.copyWith(fog: false),
    );
    scene.root.children.remove(root);
    final img = await rec.endRecording().toImage(120, 160);
    final data = (await img.toByteData())!;
    for (var i = 0; i < data.lengthInBytes; i += 4) {
      h = ((h ^ data.getUint32(i)) * 0x01000193) & 0xFFFFFFFF;
    }
  }
  return h;
}

/// Drives one page and checks what each press did.
class _Check {
  _Check(this.tester, this.input, this.where, {required this.pictures});
  final WidgetTester tester;
  final CreatorInput input;
  final String where;

  /// Whether the stage's picture is checked too (TV runs).
  final bool pictures;
  final problems = <String>[];

  PanelNav get nav => input.panelNav;
  List<PageRow> get rows => nav.rows();

  bool get ride => input is RideHomeState;
  CreatorHomeState get home => input as CreatorHomeState;
  RideHomeState get rideHome => input as RideHomeState;

  Object get designJson =>
      ride ? rideHome.ctl.design.toJson() : home.ctl.design.toJson();
  String get design => jsonEncode(designJson);
  Object? get preview => ride ? rideHome.ctl.preview : home.ctl.preview;

  /// Everything the controller can change on a page.
  String get state => ride
      ? '$design|${rideHome.ctl.decal}'
      : [
          design,
          home.ctl.mood,
          home.ctl.moodStrength,
          home.ctl.expression,
          stagePlay.move,
          stagePlay.pose,
        ].join('|');

  void undo() => ride ? rideHome.ctl.undo() : home.ctl.undo();
  void redo() => ride ? rideHome.ctl.redo() : home.ctl.redo();

  (int, String) get cursor {
    final r = rows;
    final i = nav.cursorIn(r);
    return (i, i < 0 ? '' : rowKey(r[i]));
  }

  PageRow? get row {
    final r = rows;
    final i = nav.cursorIn(r);
    return i < 0 ? null : r[i];
  }

  Future<void> press(PadButton b, [int frames = 2]) async {
    input.handlePad(b);
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  void fail(String what) => problems.add('$where › ${cursor.$2}: $what');

  /// The stage's model now (after the design's rebuild), drawn.
  Future<int> stagePicture() async {
    for (var i = 0; i < 600; i++) {
      final done = (await tester.runAsync(() async {
        final bool ready;
        if (ride) {
          final st = tester.state<RideStageState>(find.byType(RideStage));
          st.flushRebuild();
          await Future<void>.delayed(const Duration(milliseconds: 5));
          ready =
              !st.busy &&
              st.ride != null &&
              identical(st.built, rideHome.ctl.shown);
        } else {
          final st = tester.state<CharacterStageState>(
            find.byType(CharacterStage),
          );
          st.flushRebuild();
          await Future<void>.delayed(const Duration(milliseconds: 5));
          ready =
              !st.busy &&
              st.character != null &&
              identical(st.built, home.ctl.shown);
        }
        return ready;
      }))!;
      await tester.pump(const Duration(milliseconds: 16));
      if (done) break;
      if (i == 599) fail('the stage never built the design');
    }
    return (await tester.runAsync(() async {
      if (ride) {
        final st = tester.state<RideStageState>(find.byType(RideStage));
        // (The wheels share their meshes with the stage's, which turns
        // them: square them up.)
        final r = await instantiateRide(st.ride!.model)
          ..roll(0);
        final h = await _picture(r.root, _rideCams);
        r.dispose();
        return h;
      }
      final st = tester.state<CharacterStageState>(find.byType(CharacterStage));
      final c = await instantiateFacet(st.character!.model);
      final h = await _picture(c.root, _cams);
      c.dispose();
      return h;
    }))!;
  }

  Future<void> walk() async {
    // (A page of a part not worn yet, "No glasses": one is put on first,
    // so its colour rows are there to check too.)
    final first = rows.where((r) => r.selectable).firstOrNull;
    if (first is ChoiceRow &&
        first.kind == ChoiceKind.one &&
        first.at <= 0 &&
        rows.where((r) => r.selectable).length < 3) {
      await press(PadButton.right);
    }
    // (The picture check means something: the same model draws the same.)
    if (pictures && await stagePicture() != await stagePicture()) {
      problems.add('$where: the same model drew two different pictures');
    }
    // The rows the d-pad must reach.
    final all = [
      for (final r in rows)
        if (r.selectable) rowKey(r),
    ];
    for (var i = 0; i < all.length + 2; i++) {
      await press(PadButton.up, 1);
    }
    final seen = <String>[];
    for (var guard = 0; guard < 120; guard++) {
      final r = row;
      if (r == null) break;
      final key = cursor.$2;
      if (!seen.contains(key)) {
        seen.add(key);
        await _row(r);
      }
      final was = cursor;
      await press(PadButton.down, 1);
      if (cursor == was) break;
    }
    for (final k in all) {
      if (!seen.contains(k)) problems.add('$where › $k: never reached');
    }
    // The page keeps its row through the bumpers and the triggers.
    final at = cursor;
    for (final (a, b) in [
      (PadButton.r1, PadButton.l1),
      (PadButton.r2, PadButton.l2),
      (PadButton.l2, PadButton.r2),
    ]) {
      await press(a);
      await press(b);
      if (cursor != at) {
        problems.add(
          '$where: after ${a.name}+${b.name} the cursor went '
          'from ${at.$2} to ${cursor.$2}',
        );
      }
    }
  }

  Future<void> _row(PageRow r) async {
    final at = cursor;
    if (r.steps) {
      // (What the row shows counts too: a switch of the preview's own.)
      String now() => '$state ${_value(row)}';
      final before = now(), beforeDesign = designJson;
      final pic = pictures ? await stagePicture() : 0;
      await press(PadButton.right);
      if (now() == before) await press(PadButton.left);
      final at2 = row;
      if (now() == before) {
        fail('left/right change nothing');
      } else if (at2 == null || rowKey(at2) != at.$2) {
        // (A row may go with the change: say so, the owner sees the
        // cursor jump.)
        if (rows.any((x) => rowKey(x) == at.$2)) {
          fail('the cursor jumped to ${cursor.$2}');
        }
      } else if (cursor.$1 != at.$1) {
        fail('the row moved from line ${at.$1} to ${cursor.$1}');
      }
      final changed = _changed(_flat(beforeDesign), _flat(designJson));
      // (One colour, with what follows from it: the skin's shade.)
      final base = changed.isEmpty
          ? ''
          : changed.reduce((a, b) => a.length <= b.length ? a : b);
      if (r is ColourRow &&
          (changed.isEmpty || !changed.every((k) => k.startsWith(base)))) {
        fail('a colour row changed ${changed.length} values: $changed');
      }
      if (changed.isNotEmpty) {
        if (pictures && changed.any((k) => k != '/name')) {
          final after = await stagePicture();
          // (Unless the page says when it shows: "The lip colour shows
          // once a lip style is on.")
          final explained = rows.any(
            (r) => r is NoteRow && r.label.contains('show'),
          );
          if (after == pic && !explained) {
            fail('the picture didn\'t change ($changed)');
          }
        }
        final after = design;
        undo();
        await tester.pump();
        if (design != jsonEncode(beforeDesign)) fail('undo didn\'t restore');
        redo();
        await tester.pump();
        if (design != after) fail('redo didn\'t do it again');
        // (Back as it was, so the page keeps the rows it started with.)
        undo();
        await tester.pump();
      }
    }
    final grid =
        (r is ChoiceRow && r.opensGrid && r.choices.isNotEmpty) ||
        r is ColourRow;
    final now = row;
    if (grid && now != null && rowKey(now) == at.$2) {
      final before = state;
      final chosen = switch (now) {
        ChoiceRow() when now.kind == ChoiceKind.one => now.at,
        ColourRow() =>
          now.isCustom ? 0 : (now.at < 0 ? -1 : now.at + (now.custom ? 1 : 0)),
        _ => -1,
      };
      await press(PadButton.south);
      final l = nav.layer;
      if (l is! GridLayer) {
        fail('A didn\'t open the grid');
        return;
      }
      if (chosen >= 0 && l.at != chosen) {
        fail('the grid opened on cell ${l.at}, the chosen one is $chosen');
      }
      await press(PadButton.right);
      await press(PadButton.down);
      await press(PadButton.east);
      if (nav.layer != null) fail('B didn\'t close the grid');
      if (state != before) fail('B didn\'t put the design back');
      if (preview != null) fail('B left a preview on the stage');
      if (cursor != at) fail('after B the cursor is on ${cursor.$2}');
    }
    final e = tester.takeException();
    if (e != null) fail('threw $e');
  }
}

void main() {
  tearDown(() {
    stagePlay
      ..move = StagePlay.rest
      ..pose = null
      ..posing = false;
  });

  for (final (screen, size) in [
    ('TV', const Size(1280, 720)),
    ('Retroid', const Size(451, 393)),
  ]) {
    final tv = screen == 'TV';
    for (final (ci, c) in categories.indexed) {
      for (final (si, s) in c.subs.indexed) {
        testWidgets('$screen: results on ${c.label} › ${s.label}', (
          tester,
        ) async {
          await _pump(tester, cat: ci, sub: si, size: size);
          final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
          final check = _Check(
            tester,
            home,
            '$screen ${c.label} › ${s.label}',
            // (Moves and poses change how the character stands, not it.)
            pictures: tv && c.id != 'moves',
          );
          await check.walk();
          expect(check.problems, isEmpty, reason: check.problems.join('\n'));
          expect(home.cat, ci);
        }, timeout: const Timeout(Duration(minutes: 10)));
      }
    }

    final rideCats = rideCategories(skateboardType);
    for (final (ci, c) in rideCats.indexed) {
      for (final (pi, p) in c.pages.indexed) {
        testWidgets('$screen: results on ride ${c.label} › ${p.label}', (
          tester,
        ) async {
          await _pump(
            tester,
            cat: ci,
            sub: pi,
            size: size,
            subject: SubjectKind.rides,
          );
          final ride = tester.state<RideHomeState>(find.byType(RideHome));
          if (p.label == 'Stickers') {
            final t = skateboardType.stickers;
            ride.ctl.set(
              ride.ctl.design.copyWith(
                decals: [
                  ItemDecal(
                    part: skateboardType.surfaces.last.id,
                    art: t[0].$1,
                  ),
                ],
              ),
            );
            ride.ctl.selectDecal(0);
            await tester.pump();
          }
          final check = _Check(
            tester,
            ride,
            '$screen ride ${c.label} › ${p.label}',
            pictures: tv,
          );
          await check.walk();
          expect(check.problems, isEmpty, reason: check.problems.join('\n'));
          expect(ride.category.id, c.id);
        }, timeout: const Timeout(Duration(minutes: 10)));
      }
    }
  }

  testWidgets('LB/RB and LT/RT walk every page and category and wrap round', (
    tester,
  ) async {
    await _pump(tester, cat: 0, sub: 0, size: const Size(1280, 720));
    final home = tester.state<CreatorHomeState>(find.byType(CreatorHome));
    Future<void> press(PadButton b) async {
      home.handlePad(b);
      await tester.pump(const Duration(milliseconds: 30));
    }

    for (final (ci, c) in categories.indexed) {
      expect(home.cat, ci);
      expect(home.sub, c.subs.first, reason: c.label);
      for (var i = 1; i <= c.subs.length; i++) {
        await press(PadButton.r1);
        expect(home.sub, c.subs[i % c.subs.length], reason: c.label);
      }
      await press(PadButton.l1);
      expect(home.sub, c.subs.last, reason: '${c.label}: LB wraps');
      await press(PadButton.r1);
      await press(PadButton.r2);
    }
    expect(home.cat, 0, reason: 'RT wraps');
    await press(PadButton.l2);
    expect(home.cat, categories.length - 1, reason: 'LT wraps');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ride: LB/RB and LT/RT walk every page and wrap round', (
    tester,
  ) async {
    await _pump(
      tester,
      cat: 0,
      sub: 0,
      size: const Size(1280, 720),
      subject: SubjectKind.rides,
    );
    final ride = tester.state<RideHomeState>(find.byType(RideHome));
    final cats = rideCategories(skateboardType);
    Future<void> press(PadButton b) async {
      ride.handlePad(b);
      await tester.pump(const Duration(milliseconds: 30));
    }

    for (final c in cats) {
      expect(ride.category.id, c.id);
      expect(ride.page.label, c.pages.first.label, reason: c.label);
      for (var i = 1; i <= c.pages.length; i++) {
        await press(PadButton.r1);
        expect(ride.page.label, c.pages[i % c.pages.length].label);
      }
      await press(PadButton.l1);
      expect(ride.page.label, c.pages.last.label, reason: '${c.label} LB');
      await press(PadButton.r1);
      await press(PadButton.r2);
    }
    expect(ride.category.id, cats.first.id, reason: 'RT wraps');
    await press(PadButton.l2);
    expect(ride.category.id, cats.last.id, reason: 'LT wraps');
    expect(tester.takeException(), isNull);
  });

  for (final rideMode in [false, true]) {
    testWidgets('the Start menu\'s Undo and Redo, with the pad '
        '(${rideMode ? 'ride' : 'character'})', (tester) async {
      await _pump(
        tester,
        cat: 1,
        sub: 0,
        size: const Size(1280, 720),
        subject: rideMode ? SubjectKind.rides : SubjectKind.character,
      );
      final CreatorInput input = rideMode
          ? tester.state<RideHomeState>(find.byType(RideHome))
          : tester.state<CreatorHomeState>(find.byType(CreatorHome));
      String design() => rideMode
          ? jsonEncode((input as RideHomeState).ctl.design.toJson())
          : jsonEncode((input as CreatorHomeState).ctl.design.toJson());
      Future<void> press(PadButton b) async {
        input.handlePad(b);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 30));
        }
      }

      input.setInputMode(InputMode.pad);
      final start = design();
      await press(PadButton.start);
      expect(find.text('Undo'), findsNothing, reason: 'nothing to undo');
      await press(PadButton.east);
      // A shuffle (X), then the menu: Undo is under Resume.
      await press(PadButton.west);
      final shuffled = design();
      expect(shuffled, isNot(start));
      await press(PadButton.start);
      expect(find.text('Undo'), findsOneWidget);
      await press(PadButton.down);
      await press(PadButton.south);
      expect(find.text('MENU'), findsNothing);
      expect(design(), start, reason: 'Undo puts it back');
      await press(PadButton.start);
      expect(find.text('Redo'), findsOneWidget);
      await press(PadButton.down);
      await press(PadButton.south);
      expect(design(), shuffled, reason: 'Redo does it again');
      expect(padScopes, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
