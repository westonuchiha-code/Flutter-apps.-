// Screenshots of Character Creator people and a ride on Puppet Stage, on
// a desktop window, the Retroid Pocket Classic and a phone (look check):
//   flutter test tool/creator_shot_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_shell/app_shell.dart';
import 'package:character_kit/facet.dart' as ck;
import 'package:engine3d/engine3d.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Action;
import 'package:puppet_stage/main.dart';
import 'package:puppet_stage/src/cast.dart';
import 'package:puppet_stage/src/creator.dart';
import 'package:puppet_stage/src/movie.dart';
import 'package:puppet_stage/src/sets.dart';
import 'package:puppet_stage/src/staging.dart';
import 'package:puppet_stage/src/ui/home.dart';
import 'package:ride_kit/ride_kit.dart' as rk;

void main() {
  const out = String.fromEnvironment('OUT', defaultValue: '.');
  final boards = rk.skateboardPresets;
  Movie movie() => Movie(
    set: StageSet.street,
    actors: [
      creatorActor(CreatorKind.character, ck.junoDesign.toJson(), x: -0.9)
        ..facing = 20
        ..mood = 'joy'
        ..actions.add(Action(ActionType.move, move: 'talk', seconds: 3)),
      creatorActor(CreatorKind.character, ck.keiDesign.toJson(), x: 0.6)
        ..board = boards.first.toJson()
        ..facing = 90 - 25,
      creatorActor(CreatorKind.character, ck.boDesign.toJson(), x: 2, z: -0.6)
        ..facing = -30
        ..board = boards[1 % boards.length].toJson()
        ..boardHeld = true
        ..mood = 'surprise'
        ..actions.add(Action(ActionType.move, move: 'wave', seconds: 3)),
      creatorActor(
        CreatorKind.ride,
        boards[2 % boards.length].toJson(),
        x: -2.2,
        z: 0.8,
      ),
      Actor(kind: Kind.man, name: 'Ben', x: -2.4, z: -1.2, facing: 30),
    ],
  );
  testWidgets('creator_closeup', (tester) async {
    await tester.runAsync(() async {
      final m = movie();
      final s = await Staging.build(m);
      for (final (i, (t, x, yaw)) in [
        (0.6, -0.2, 0.0),
        (1.2, 1.0, 0.0),
        (1.5, 1.0, 1.2),
      ].indexed) {
        s.pose(t);
        final cam = Camera(yaw: yaw, pitch: -0.12, fov: 40);
        cam.position = Vector3(x, 1.0, 0) - cam.forward * 3.6;
        final rec = ui.PictureRecorder();
        Renderer().paint(
          ui.Canvas(rec),
          const Size(640, 480),
          s.places.first.scene,
          cam,
          const RenderOptions(),
        );
        final img = await rec.endRecording().toImage(640, 480);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$out/creator_closeup_$i.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      }
    });
  });
  for (final (name, size, dpr) in [
    ('creator_desk', const Size(1400, 860), 1.0),
    ('creator_retroid', const Size(1240, 1080), 2.75),
    ('creator_phone', const Size(1080, 2340), 2.625),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('puppet_shot');
      final services = (await tester.runAsync(() async {
        for (final (fam, files) in [
          (
            'Roboto',
            [
              'Regular',
              'Medium',
              'SemiBold',
            ].map((w) => '/usr/share/fonts/opentype/inter/Inter-$w.otf'),
          ),
          (
            'MaterialIcons',
            [
              '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ],
          ),
        ]) {
          final l = FontLoader(fam);
          for (final f in files) {
            l.addFont(
              Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
            );
          }
          await l.load();
        }
        final s = await ShellServices.create(appConfig, root: dir);
        s.settings.set(themeModeSetting, 'dark');
        return s;
      }))!;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('s'),
          child: ShellApp(
            services: services,
            home: (_) => HomePage(movie: movie()),
          ),
        ),
      );
      // (The Creator models build in the background.)
      for (var i = 0; i < 120; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(find.byType(Viewport3D), findsOneWidget);
      final b = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('s')),
      );
      Future<void> shoot(String file) => tester.runAsync(() async {
        final img = await b.toImage(pixelRatio: 1);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$file.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      await shoot(name);
      // The selected person's controls (mood, board), further down.
      await tester.drag(find.byType(ListView).first, const Offset(0, -360));
      await tester.pump(const Duration(milliseconds: 300));
      await shoot('${name}_controls');
      // An action's face and lip sync (Juno's Talk).
      await tester.tap(find.text('Actions'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.textContaining('Talk ').first);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shoot('${name}_action');
      await tester.pumpWidget(const SizedBox());
    });
  }
}
