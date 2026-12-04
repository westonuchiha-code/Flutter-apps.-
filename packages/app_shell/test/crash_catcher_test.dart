import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:app_shell/app_shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// A native report as crash_handler.cpp writes it.
String nativeReport({int frames = 8, int modules = 6, bool paths = true}) {
  final b = StringBuffer()
    ..writeln('app_shell native crash report v1')
    ..writeln('app: character_creator')
    ..writeln('time: 2026-12-03 14:05:22 (running 754 s)')
    ..writeln('kind: unhandled exception')
    ..writeln('exception: EXCEPTION_ACCESS_VIOLATION (0xC0000005)')
    ..writeln('detail: reading 0x0000000000000010')
    ..writeln('at: flutter_windows.dll+0x1A2B3C')
    ..writeln('thread: 5120 "io.flutter.raster"')
    ..writeln('memory: private 900 MB, working set 800 MB (peak 950 MB);')
    ..writeln('handles: 812, gdi 40, user 30')
    ..writeln('[stack]');
  for (var i = 0; i < frames; i++) {
    b.writeln(
      '#${i.toString().padLeft(2, '0')} flutter_windows.dll+0x${(0x1A2B3C + i * 0x111).toRadixString(16).toUpperCase()}',
    );
  }
  b.writeln('[modules]');
  for (var i = 0; i < modules; i++) {
    b.writeln(
      'module_$i.dll 0x00007FF600000000 size 0x200000 v1.2.3.$i'
      '${paths ? ' | C:\\Users\\Someone\\apps\\character_creator\\module_$i.dll' : ''}',
    );
  }
  b
    ..writeln('[dump]')
    ..writeln('native-20261203-140522-77.dmp written')
    ..writeln('[end]');
  return b.toString();
}

void main() {
  late Directory dir;
  var now = DateTime(2026, 12, 3, 14);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('crash_catcher_test');
    Breadcrumbs.reset();
    now = DateTime(2026, 12, 3, 14);
    Breadcrumbs.clock = () => now;
  });
  void newProcess() {
    Breadcrumbs.reset();
    Breadcrumbs.clock = () => now;
  }

  tearDown(() {
    Breadcrumbs.reset();
    dir.deleteSync(recursive: true);
  });

  CrashCatcher catcher({
    Future<List<Map<String, Object?>>> Function()? exitInfo,
    Future<String?> Function(DateTime since)? eventLog,
  }) => CrashCatcher(
    dir: dir,
    appName: 'Character Creator',
    version: '0.1.0',
    build: 'abc1234',
    platform: 'windows 10',
    exitInfo: exitInfo,
    eventLog: eventLog,
    clock: () => now,
  );

  group('Breadcrumbs', () {
    test('keeps the last 60, counts repeats, trims long notes', () {
      for (var i = 0; i < 70; i++) {
        Breadcrumbs.note('step $i');
      }
      expect(Breadcrumbs.lines, hasLength(Breadcrumbs.capacity));
      expect(Breadcrumbs.lines.first, endsWith('step 10'));
      expect(Breadcrumbs.lines.last, '14:00:00.000 step 69');

      Breadcrumbs.note('random');
      Breadcrumbs.note('random');
      Breadcrumbs.note('random');
      expect(Breadcrumbs.lines.last, endsWith('random (x3)'));
      expect(Breadcrumbs.lines, hasLength(Breadcrumbs.capacity));

      Breadcrumbs.note('x' * 500);
      expect(Breadcrumbs.lines.last.length, lessThan(160));
      Breadcrumbs.note('two\nlines');
      expect(Breadcrumbs.lines.last, endsWith('two lines'));
    });

    test('describeChange names what changed in a design', () {
      final before = {
        'name': 'Juno',
        'hat': {'id': 'cap', 'texture': 'plain'},
        'colours': [1, 2],
      };
      final after = {
        'name': 'Juno',
        'hat': {'id': 'cap', 'texture': 'denim'},
        'colours': [1, 3, 4],
      };
      expect(
        Breadcrumbs.describeChange(before, after),
        'hat.texture=denim, colours.1=3, colours.2=4',
      );
      expect(Breadcrumbs.describeChange(after, after), isEmpty);
      expect(
        Breadcrumbs.describeChange(before, after, max: 1),
        'hat.texture=denim +2 more',
      );
      expect(
        Breadcrumbs.describeChange({'a': 1, 'b': 2}, {'a': 1}),
        'b removed',
      );
    });

    test('are written to the file on every note', () {
      final f = File(p.join(dir.path, 'crumbs.txt'))
        ..writeAsStringSync('old run, much longer than the new one ' * 20);
      Breadcrumbs.attach(f);
      Breadcrumbs.note('pad south');
      now = now.add(const Duration(milliseconds: 1234));
      Breadcrumbs.noteInput('picked hat texture: denim');
      expect(Breadcrumbs.lastInputAt, now);
      final lines = Breadcrumbs.parse(f.readAsStringSync());
      expect(lines, [
        '14:00:00.000 pad south',
        '14:00:01.234 picked hat texture: denim',
      ]);
      Breadcrumbs.detach();
    });
  });

  group('CrashCatcher', () {
    test('a clean first start finds nothing and marks the run', () async {
      final c = catcher();
      expect(await c.start(), isNull);
      expect(File(p.join(dir.path, 'running')).existsSync(), isTrue);
      c.markClean();
      expect(File(p.join(dir.path, 'running')).existsSync(), isFalse);
      expect(await catcher().start(), isNull);
    });

    test('an unclean exit becomes a fatal report with breadcrumbs', () async {
      await catcher().start();
      Breadcrumbs.noteInput('pad west');
      Breadcrumbs.note('design: outfit=denim_jacket');
      // The process dies here: no markClean. A new process starts with
      // no notes in memory.
      newProcess();
      now = now.add(const Duration(minutes: 5));
      DateTime? askedSince;
      final c = catcher(
        eventLog: (since) async {
          askedSince = since;
          return 'Faulting application name: character_creator.exe, version: 1.0.0.1\n'
              'Faulting module name: soloud.dll, version: 1.0.0.0\n'
              'Exception code: 0xc0000409\n'
              'Fault offset: 0x0000000000012345';
        },
      );
      final r = (await c.start())!;
      expect(r.unclean, isTrue);
      expect(r.crashed, isTrue);
      expect(askedSince, DateTime(2026, 12, 3, 14));
      expect(
        r.headline,
        'Windows: exception 0xc0000409 in soloud.dll+0x0000000000012345',
      );
      expect(r.breadcrumbs.last, endsWith('design: outfit=denim_jacket'));
      expect(r.breadcrumbs, contains(endsWith('pad west')));
      final entry = r.toEntry();
      expect(entry.fatal, isTrue);
      expect(entry.error, contains('closed unexpectedly'));
      expect(entry.stack, contains('== windows event log'));
      expect(entry.stack, contains('abc1234'));
      // This run has its own marker and breadcrumbs again.
      expect(File(p.join(dir.path, 'running')).existsSync(), isTrue);
      expect(Breadcrumbs.lines.single, contains('start Character Creator'));
    });

    test('native reports are read, then removed (newest dump kept)', () async {
      await catcher().start();
      Breadcrumbs.detach();
      File(p.join(dir.path, 'native-20261203-140000-1.txt'))
          .writeAsStringSync(nativeReport());
      File(p.join(dir.path, 'native-20261203-140000-1.dmp'))
          .writeAsStringSync('dump1');
      File(p.join(dir.path, 'native-20261203-150000-2.dmp'))
          .writeAsStringSync('dump2');
      var asked = false;
      final c = catcher(
        eventLog: (_) async {
          asked = true;
          return null;
        },
      );
      final r = (await c.start())!;
      expect(asked, isFalse, reason: 'a native report says more');
      expect(
        r.headline,
        'EXCEPTION_ACCESS_VIOLATION (0xC0000005) at flutter_windows.dll+0x1A2B3C',
      );
      expect(r.summary(), contains('detail: reading 0x0000000000000010'));
      await c.consume();
      final left = dir.listSync().map((e) => p.basename(e.path)).toSet();
      expect(left, isNot(contains('native-20261203-140000-1.txt')));
      expect(left, isNot(contains('native-20261203-140000-1.dmp')));
      expect(left, contains('native-20261203-150000-2.dmp'));
      Breadcrumbs.detach();
      catcherDone(c);
      expect(await catcher().start(), isNotNull, reason: 'still unclean');
    });

    test('a frozen picture after a clean exit is reported too', () async {
      final c = catcher();
      await c.start();
      Breadcrumbs.noteInput('pad right');
      File(p.join(dir.path, 'frozen.txt'))
          .writeAsStringSync('2026-12-03T14:01:00 no frame drawn for 4.2 s\n');
      c.markClean();
      Breadcrumbs.detach();
      final c2 = catcher();
      final r = (await c2.start())!;
      expect(r.crashed, isFalse);
      expect(r.title, 'The picture froze last time');
      expect(r.toEntry().fatal, isFalse);
      expect(r.fullText(), contains('== picture froze'));
      await c2.consume();
      expect(File(p.join(dir.path, 'frozen.txt')).existsSync(), isFalse);
    });

    test('Android: exit reasons, each reported once', () async {
      var exits = <Map<String, Object?>>[
        {'timestamp': 1000, 'reason': 5, 'reasonName': 'CRASH_NATIVE'},
      ];
      CrashCatcher make() => catcher(exitInfo: () async => exits);
      // First start ever: an old exit is not this app's news.
      var c = make();
      expect(await c.start(), isNull);
      c.markClean(); // Went to the background.
      Breadcrumbs.detach();
      // Crashed in the background (no marker): still reported.
      exits = [
        {
          'timestamp': 2000,
          'reason': 5,
          'reasonName': 'CRASH_NATIVE',
          'status': 11,
          'description': 'crash',
          'trace': 'libflutter.so',
        },
        ...exits,
      ];
      c = make();
      final r = (await c.start())!;
      expect(r.headline, startsWith('Android: CRASH_NATIVE'));
      expect(r.exitInfo, contains('libflutter.so'));
      c.markClean();
      Breadcrumbs.detach();
      // The same exit is not reported twice.
      c = make();
      expect(await c.start(), isNull);
      c.markClean();
      Breadcrumbs.detach();
      // Low memory in the background is no crash ...
      exits = [
        {'timestamp': 3000, 'reason': 3, 'reasonName': 'LOW_MEMORY'},
      ];
      c = make();
      expect(await c.start(), isNull);
      Breadcrumbs.detach();
      // (No markClean: the process dies in front.)
      // ... but it explains an unclean exit (the marker stayed).
      exits = [
        {'timestamp': 4000, 'reason': 3, 'reasonName': 'LOW_MEMORY'},
      ];
      final r2 = (await make().start())!;
      expect(r2.headline, startsWith('Android: LOW_MEMORY'));
      Breadcrumbs.detach();
      // Swiped away while in front (the marker stayed): no report at all.
      exits = [
        {'timestamp': 5000, 'reason': 10, 'reasonName': 'USER_REQUESTED'},
      ];
      expect(await make().start(), isNull);
    });
  });

  group('CrashReport', () {
    CrashReport report({int frames = 8, int modules = 6, int crumbs = 20}) =>
        CrashReport(
          appName: 'Character Creator',
          version: '0.1.0',
          build: 'abc1234',
          platform: 'windows 10.0 (Build 19045)',
          foundAt: DateTime(2026, 12, 3, 15),
          lastStart: DateTime(2026, 12, 3, 14),
          nativeReports: [nativeReport(frames: frames, modules: modules)],
          breadcrumbs: [
            for (var i = 0; i < crumbs; i++)
              '14:0${i % 10}:00.000 pad ${i.isEven ? 'west' : 'south'} $i',
          ],
        );

    test('summary: what happened and the last 10 actions', () {
      final s = report().summary();
      expect(s.first, contains('flutter_windows.dll+0x1A2B3C'));
      expect(s, contains('Last actions:'));
      expect(s.last, endsWith('pad south 19'));
      expect(s.where((l) => l.contains(' pad ')), hasLength(10));
    });

    test('a small report goes in the QR code as plain text', () {
      final r = report();
      final payload = r.qrPayload();
      expect(payload, isNot(startsWith('GZ1:')));
      expect(payload, r.fullText().replaceAll('\u2026', '?'));
      expect(QrBox.encode(payload), isNotNull);
    });

    test('a big report is trimmed and packed to fit', () {
      final r = report(frames: 64, modules: 300, crumbs: 60);
      expect(r.fullText().length, greaterThan(20000));
      final payload = r.qrPayload();
      expect(payload.length, lessThanOrEqualTo(CrashReport.qrBytes));
      expect(QrBox.encode(payload), isNotNull);
      final text = CrashReport.unpack(payload);
      expect(text, contains('EXCEPTION_ACCESS_VIOLATION'));
      expect(text, contains('#00 flutter_windows.dll+0x1A2B3C'));
      expect(text, contains('pad south 59'), reason: 'the last action stays');
      expect(text, isNot(contains(r'C:\Users')), reason: 'paths go first');
    });

    test('trimNative keeps the first lines of each section', () {
      final t = CrashReport.trimNative(
        nativeReport(frames: 10, modules: 5),
        stack: 3,
        modules: 1,
        paths: false,
      );
      expect(t, contains('#02 '));
      expect(t, isNot(contains('#03 ')));
      expect(t, contains('... 7 more'));
      expect(t, contains('module_0.dll'));
      expect(t, isNot(contains('module_1.dll')));
      expect(t, isNot(contains(' | ')));
      expect(t, contains('[end]'));
    });

    test('pack and unpack', () {
      const s = 'hello\nworld';
      expect(CrashReport.unpack(CrashReport.pack(s)), s);
      expect(CrashReport.unpack(s), s);
      expect(CrashReport.ascii('caf\u00e9\tx'), 'caf??x');
    });
  });

  group('FrameWatchdog', () {
    final t0 = DateTime(2026, 12, 3, 14);
    DateTime at(double s) => t0.add(Duration(milliseconds: (s * 1000).round()));
    FrameTiming timing() => FrameTiming(
      vsyncStart: 0,
      buildStart: 1000,
      buildFinish: 4000,
      rasterStart: 5000,
      rasterFinish: 17000,
      rasterFinishWallTime: 17000,
    );

    test('frames asked for, none started, input coming: frozen', () {
      final dog = FrameWatchdog(now: t0);
      dog.frameBuilt(at(0.1));
      dog.framesDrawn([timing()], at(0.2));
      for (var s = 1.0; s < 5; s++) {
        expect(
          dog.check(at(s), scheduled: true, visible: true, lastInput: at(s)),
          isNull,
        );
      }
      final msg = dog.check(
        at(6),
        scheduled: true,
        visible: true,
        lastInput: at(5.5),
      );
      expect(msg, contains('none started'));
      expect(msg, contains('raster 12.0 ms'));
      expect(dog.frozen, isTrue);
      Duration? thawed;
      dog.frameBuilt(at(7));
      dog.framesDrawn([timing()], at(7.1));
      dog.check(
        at(8),
        scheduled: false,
        visible: true,
        lastInput: at(7),
        onThawed: (d) => thawed = d,
      );
      expect(thawed, const Duration(seconds: 2));
      expect(dog.frozen, isFalse);
    });

    test('frames built but never drawn: frozen', () {
      final dog = FrameWatchdog(now: t0);
      for (var s = 0.5; s < 6; s += 0.5) {
        dog.frameBuilt(at(s));
      }
      expect(
        dog.check(at(6), scheduled: false, visible: true, lastInput: at(5.9)),
        contains('none drawn'),
      );
    });

    test('nobody busy, hidden, or frames drawn: not frozen', () {
      final idle = FrameWatchdog(now: t0);
      // A frame asked for long ago but no input since: nobody looking.
      expect(
        idle.check(at(1), scheduled: true, visible: true, lastInput: null),
        isNull,
      );
      expect(
        idle.check(at(9), scheduled: true, visible: true, lastInput: null),
        isNull,
      );
      final hidden = FrameWatchdog(now: t0);
      hidden.check(at(1), scheduled: true, visible: false, lastInput: at(1));
      expect(
        hidden.check(at(9), scheduled: true, visible: false, lastInput: at(9)),
        isNull,
      );
      final busy = FrameWatchdog(now: t0);
      for (var s = 0.0; s < 10; s += 0.25) {
        busy.frameBuilt(at(s));
        if ((s * 4).round() % 4 == 0) busy.framesDrawn([timing()], at(s));
        expect(
          busy.check(at(s), scheduled: true, visible: true, lastInput: at(s)),
          isNull,
        );
      }
    });
  });

  testWidgets('the dialog fits a Retroid and a TV, and A closes it', (
    tester,
  ) async {
    final report = CrashReport(
      appName: 'Character Creator',
      version: '0.1.0',
      platform: 'windows',
      foundAt: DateTime(2026, 12, 3),
      nativeReports: [nativeReport(frames: 40, modules: 60)],
      breadcrumbs: [for (var i = 0; i < 60; i++) '14:00:00.000 pad south $i'],
    );
    for (final size in [const Size(450, 390), const Size(1280, 720)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCrashReportDialog(context, report),
              child: const Text('show'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('show'));
      await tester.pumpAndSettle();
      expect(
        find.text('The app closed unexpectedly last time'),
        findsOneWidget,
      );
      expect(find.byType(QrBox), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (size.width < 500) {
        await tester.tap(find.text('OK (A)'));
      } else {
        // A controller's A (Android sends it as a key).
        await tester.sendKeyEvent(LogicalKeyboardKey.gameButtonA);
      }
      await tester.pumpAndSettle();
      expect(find.byType(CrashReportDialog), findsNothing);
    }
    tester.view.reset();
  });

  test('faultingModule: the native report, else the Event Log', () {
    CrashReport r({List<String> native = const [], String? events}) =>
        CrashReport(
          appName: 'a',
          version: '1',
          platform: 'windows',
          foundAt: DateTime(2026, 12, 3),
          nativeReports: native,
          eventLog: events,
        );
    expect(
      r(
        native: [
          'exception: EXCEPTION_ACCESS_VIOLATION\nat: nvwgf2umx.dll+0x6FE7E5\n',
        ],
      ).faultingModule,
      'nvwgf2umx.dll',
    );
    expect(
      r(events: 'Faulting module name: nvwgf2umx.dll, version: 32.0\n')
          .faultingModule,
      'nvwgf2umx.dll',
    );
    expect(r(native: ['at: 0x1234 (no module)\n']).faultingModule, isNull);
    expect(r().faultingModule, isNull);
    final noted = r(native: ['at: x.dll+0x1\n'])..notes.add('Switched.');
    expect(noted.summary().first, 'Switched.');
  });
}

void catcherDone(CrashCatcher c) => c.dispose();
