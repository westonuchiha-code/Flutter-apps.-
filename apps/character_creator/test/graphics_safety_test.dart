import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/src/graphics_safety.dart';
import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    GraphicsSafety.loadEnvironment(const {});
    GraphicsSafety.disableGentle();
  });

  test('toggles come from CREATOR_* variables', () {
    final t = GpuToggles.fromEnvironment(const {
      'CREATOR_LOWRES': '0',
      'CREATOR_THUMBS': 'off',
      'CREATOR_SERIAL': '1',
      'CREATOR_LOWRES_MODE': 'image',
    });
    expect(t.lowRes, isFalse);
    expect(t.thumbs, isFalse);
    expect(t.serial, isTrue);
    expect(t.lowResImage, isTrue);
    expect(t.merge, isTrue);
    expect(GpuToggles.fromEnvironment(const {}).lowRes, isTrue);
  });

  test('the switches reach the engine and the options', () {
    GraphicsSafety.loadEnvironment(const {
      'CREATOR_LOWRES': '0',
      'CREATOR_LOWRES_MODE': 'image',
      'CREATOR_MERGE': '0',
      'CREATOR_TEXCACHE': '0',
    });
    expect(GraphicsSafety.stage(FacetLook.ps1).lowRes, 0);
    expect(GraphicsSafety.thumbLowRes(FacetLook.ps1, 120), 0);
    expect(Renderer.lowResMode, LowResMode.image);
    expect(Renderer.mergeBatches, isFalse);
    expect(TextureCache.instance.enabled, isFalse);
    GraphicsSafety.loadEnvironment(const {});
    expect(GraphicsSafety.stage(FacetLook.ps1).lowRes, greaterThan(0));
    expect(Renderer.lowResMode, LowResMode.layer);
    expect(Renderer.mergeBatches, isTrue);
  });

  test('option pictures scale their low resolution with the look', () {
    GraphicsSafety.loadEnvironment(const {});
    expect(GraphicsSafety.thumbLowRes(FacetLook.ps1, 120), 120);
    expect(GraphicsSafety.thumbLowRes(FacetLook.r360, 120), 180);
    expect(GraphicsSafety.thumbLowRes(FacetLook.r480, 120), 240);
    expect(GraphicsSafety.thumbLowRes(FacetLook.r1080, 120), 540);
    expect(GraphicsSafety.thumbLowRes(FacetLook.clean, 120), 0);
  });

  test('enableGentle: before the settings exist, and after', () async {
    final dir = await Directory.systemTemp.createTemp('gfx');
    addTearDown(() => dir.delete(recursive: true));
    GraphicsSafety.enableGentle('driver crash (test)');
    expect(GraphicsSafety.gentle, isTrue);
    expect(GraphicsSafety.serial, isTrue);
    expect(TextureCache.instance.maxUploads, 1);
    final settings = SettingsStore(AppStorage(dir), [graphicsSetting]);
    GraphicsSafety.bind(settings);
    // (Saved: the next start is gentle too.)
    expect(settings.get(graphicsSetting), 'gentle');
    settings.set(graphicsSetting, 'normal');
    expect(GraphicsSafety.gentle, isFalse);
    expect(TextureCache.instance.maxUploads, 0);
    GraphicsSafety.enableGentle('again');
    expect(settings.get(graphicsSetting), 'gentle');
    expect(GraphicsSafety.reason, 'again');
  });

  test('gpuWork takes turns when serial', () async {
    GraphicsSafety.loadEnvironment(const {'CREATOR_SERIAL': '1'});
    final order = <String>[];
    Future<void> job(String name) => GraphicsSafety.gpuWork(() async {
      order.add('$name start');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      order.add('$name end');
    });
    await Future.wait([job('a'), job('b')]);
    expect(order, ['a start', 'a end', 'b start', 'b end']);
  });

  test('a crash inside a graphics driver switches Gentle on', () async {
    final dir = await Directory.systemTemp.createTemp('gfx');
    addTearDown(() => dir.delete(recursive: true));
    CrashReport report(String at) => CrashReport(
      appName: 'Character Creator',
      version: '0.1.0',
      platform: 'windows',
      foundAt: DateTime(2026, 12, 3),
      nativeReports: ['exception: EXCEPTION_ACCESS_VIOLATION\nat: $at\n'],
    );
    final services = await ShellServices.create(
      const AppShellConfig(
        id: 'gfx_test',
        name: 'Gfx',
        version: '0',
        description: '',
        accent: Color(0xFF000000),
        settings: [graphicsSetting],
      ),
      root: dir,
    );
    // Not a driver: nothing changes.
    final app = report('character_creator.exe+0x1234');
    expect(GraphicsSafety.afterCrash(app, services), isFalse);
    expect(GraphicsSafety.gentle, isFalse);
    expect(app.notes, isEmpty);
    // NVIDIA's D3D11 driver (the owner's crash).
    final nv = report('nvwgf2umx.dll+0x6FE7E5');
    expect(GraphicsSafety.afterCrash(nv, services), isTrue);
    expect(GraphicsSafety.gentle, isTrue);
    expect(services.settings.get(graphicsSetting), 'gentle');
    expect(GraphicsSafety.reason, contains('nvwgf2umx.dll'));
    expect(nv.notes, [GraphicsSafety.switchedNote]);
    expect(nv.summary().first, GraphicsSafety.switchedNote);
    for (final m in [
      'nvoglv64.dll',
      'atidxx64.dll',
      'amdxx64.dll',
      'igd10iumd64.dll',
      'igdumdim64.dll',
      'd3d11.dll',
      'dxgi.dll',
      'NVWGF2UMX.DLL',
    ]) {
      expect(GraphicsSafety.isDriverModule(m), isTrue, reason: m);
    }
    expect(GraphicsSafety.isDriverModule('kernelbase.dll'), isFalse);
    expect(GraphicsSafety.isDriverModule(null), isFalse);
  });

  test('a picture frozen inside the driver switches Gentle on too', () {
    CrashReport frozen(String busyTop) => CrashReport(
      appName: 'Character Creator',
      version: '0.1.0',
      platform: 'windows',
      foundAt: DateTime(2026, 12, 3),
      unclean: false,
      frozen:
          'frames asked for but none started (the raster thread looks '
          'stuck)',
      hangReports: [
        'app_shell hang report v1 (the picture stopped updating)\n'
            '[threads]\n'
            'thread 100 (main thread)\n'
            '  #00 kernelbase.dll+0xF6B30D\n'
            '  #01 flutter_windows.dll+0x1234\n'
            'thread 200\n'
            '  #00 $busyTop\n'
            '  #01 nvwgf2umx.dll+0x6A319D\n'
            'thread 300\n'
            '  #00 ntdll.dll+0x9D0C4\n'
            '  #01 KERNELBASE.dll+0x3F1E\n'
            '  #02 nvwgf2umx.dll+0xB9F19A\n',
      ],
    );
    // Driver workers only idling (waits on top): not the driver's fault.
    final idle = frozen('ntdll.dll+0x9D0C4');
    expect(GraphicsSafety.afterCrash(idle), isFalse);
    expect(GraphicsSafety.gentle, isFalse);
    // One busy inside nvwgf2umx (the owner's freeze).
    final busy = frozen('nvwgf2umx.dll+0x6AE5E7');
    expect(busy.hangTopModules, contains('nvwgf2umx.dll'));
    expect(GraphicsSafety.afterCrash(busy), isTrue);
    expect(GraphicsSafety.gentle, isTrue);
    expect(busy.notes, [GraphicsSafety.frozeNote]);
  });

  test('option pictures wait until randomising stops', () async {
    final watch = Stopwatch()..start();
    // A burst of new characters, 300 ms apart.
    var done = false;
    GraphicsSafety.stageBusy(true);
    GraphicsSafety.stageBusy(false);
    final waiting = GraphicsSafety.beforeThumb().then((_) => done = true);
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(done, isFalse, reason: 'press $i');
      GraphicsSafety.stageBusy(true);
      GraphicsSafety.stageBusy(false);
    }
    await waiting;
    expect(
      watch.elapsed,
      greaterThanOrEqualTo(
        const Duration(milliseconds: 900) + GraphicsSafety.quietBeforeThumbs,
      ),
    );
  });
}
