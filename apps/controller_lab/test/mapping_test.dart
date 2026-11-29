import 'dart:io';

import 'package:controller_lab/src/mapping/exports.dart';
import 'package:controller_lab/src/mapping/kinds.dart';
import 'package:controller_lab/src/mapping/mapping.dart';
import 'package:controller_lab/src/mapping/store.dart';
import 'package:controller_lab/src/mapping/wizard.dart';
import 'package:controller_lab/src/model/controls.dart';
import 'package:controller_lab/src/model/lab.dart';
import 'package:controller_lab/src/sdl/sdl_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_sdl.dart';

const guid = '05000000341200007856000001000000';

/// A raw joystick: 16 buttons, 6 axes (4 and 5 triggers resting at
/// -32768), 1 hat.
PadState rawPad() {
  final s = PadState(buttons: 16, axes: 6, hats: 1);
  s.setRawAxis(4, -32768);
  s.setRawAxis(5, -32768);
  return s;
}

/// Plays the whole wizard on [s]: the d-pad on the hat, buttons in
/// order, triggers on axes 4/5, the left stick on 0/1, the right stick
/// on 2/3 with its Y upside down. Returns what was pressed per step.
List<String> playThrough(MappingWizard w, PadState s) {
  final heard = <String>[];
  var nextButton = 0;
  var trigger = 4;
  const hatBits = {'dpup': 1, 'dpright': 2, 'dpdown': 4, 'dpleft': 8};
  while (!w.done) {
    final st = w.step!;
    void press() {
      if (hatBits.containsKey(st.field)) {
        s.setRawHat(0, hatBits[st.field]!);
      } else {
        switch (st.kind) {
          case StepKind.button:
            s.setRawButton(nextButton, true);
          case StepKind.trigger:
            s.setRawAxis(trigger, 32767);
          case StepKind.stickX:
            s.setRawAxis(st.field.startsWith('left') ? 0 : 2, 32767);
          case StepKind.stickY:
            final left = st.field.startsWith('left');
            s.setRawAxis(left ? 1 : 3, left ? -32768 : 32767);
        }
      }
    }

    void release() {
      if (hatBits.containsKey(st.field)) {
        s.setRawHat(0, 0);
      } else {
        switch (st.kind) {
          case StepKind.button:
            s.setRawButton(nextButton++, false);
          case StepKind.trigger:
            s.setRawAxis(trigger++, -32768);
          case StepKind.stickX || StepKind.stickY:
            for (final i in [0, 1, 2, 3]) {
              s.setRawAxis(i, 0);
            }
        }
      }
    }

    final at = w.index;
    press();
    expect(w.feed(s), isTrue, reason: st.prompt);
    expect(w.index, at + 1, reason: '${st.prompt}: ${w.message}');
    heard.add(w.captured[at]!.binding.value);
    expect(w.waitingForRelease || w.done, isTrue);
    release();
    w.feed(s);
  }
  return heard;
}

String linefor(PadKind kind) {
  final s = rawPad();
  final w = MappingWizard(
    kind: kind,
    guid: guid,
    name: 'Test, Pad',
    platform: 'Windows',
  )..begin(s);
  playThrough(w, s);
  return w.mapping().line;
}

void main() {
  group('mapping strings per kind', () {
    test('N64: C buttons push the right stick, Z is the left trigger', () {
      expect(
        linefor(PadKind.n64),
        '$guid,Test Pad,a:b0,x:b1,-righty:b2,+righty:b3,-rightx:b4,'
        '+rightx:b5,dpup:h0.1,dpdown:h0.4,dpleft:h0.8,dpright:h0.2,'
        'lefttrigger:a4,leftshoulder:b6,rightshoulder:b7,start:b8,'
        'leftx:a0,lefty:a1,platform:Windows,',
      );
    });

    test('Wii U Pro / Switch: A is east (b), B south (a)', () {
      expect(
        linefor(PadKind.nintendo),
        '$guid,Test Pad,b:b0,a:b1,y:b2,x:b3,dpup:h0.1,dpdown:h0.4,'
        'dpleft:h0.8,dpright:h0.2,leftshoulder:b4,rightshoulder:b5,'
        'lefttrigger:a4,righttrigger:a5,back:b6,start:b7,guide:b8,'
        'leftx:a0,lefty:a1,leftstick:b9,rightx:a2,righty:a3~,'
        'rightstick:b10,misc1:b11,platform:Windows,',
      );
    });

    test('every kind: one binding per step, in its table order', () {
      for (final k in PadKind.values) {
        final m = GamepadMapping.parse(linefor(k))!;
        expect(
          [for (final b in m.bindings) b.field],
          [for (final s in k.steps) s.field],
          reason: k.name,
        );
        expect(m.platform, 'Windows');
        expect(m.name, 'Test Pad');
      }
    });

    test('the tables', () {
      Map<String, String> table(PadKind k) => {
        for (final s in k.steps)
          s.kind == StepKind.stickY
                  ? '${s.name} ↑'
                  : s.kind == StepKind.stickX
                  ? '${s.name} →'
                  : s.name:
              s.field,
      };
      expect(table(PadKind.snes), {
        'B': 'a',
        'A': 'b',
        'Y': 'x',
        'X': 'y',
        'D-pad ↑': 'dpup',
        'D-pad ↓': 'dpdown',
        'D-pad ←': 'dpleft',
        'D-pad →': 'dpright',
        'L': 'leftshoulder',
        'R': 'rightshoulder',
        'Select': 'back',
        'Start': 'start',
      });
      expect(table(PadKind.gamecube), containsPair('B', 'x'));
      expect(table(PadKind.gamecube), containsPair('X', 'b'));
      expect(table(PadKind.gamecube), containsPair('Z', 'rightshoulder'));
      expect(table(PadKind.genesis6), containsPair('C', 'rightshoulder'));
      expect(table(PadKind.genesis6), containsPair('Z', 'leftshoulder'));
      expect(table(PadKind.genesis6), containsPair('Mode', 'back'));
      expect(table(PadKind.saturn), containsPair('L', 'lefttrigger'));
      expect(table(PadKind.playstation), containsPair('✕', 'a'));
      expect(table(PadKind.playstation), containsPair('L3', 'leftstick'));
    });

    test('guesses the kind', () {
      ControllerInfo info(String name, [GamepadType t = GamepadType.unknown]) =>
          ControllerInfo(id: 1, name: name, source: 'x', gamepadType: t);
      expect(
        PadKind.guess(info('Nintendo Wii U Pro Controller')),
        PadKind.nintendo,
      );
      expect(PadKind.guess(info('Retro-bit Sega Saturn')), PadKind.saturn);
      expect(PadKind.guess(info('Mayflash N64 Adapter')), PadKind.n64);
      expect(
        PadKind.guess(info('DualSense', GamepadType.ps5)),
        PadKind.playstation,
      );
      expect(PadKind.guess(info('USB Gamepad')), PadKind.modern);
    });
  });

  group('wizard', () {
    MappingWizard wiz(PadKind k, PadState s) =>
        MappingWizard(kind: k, guid: guid, name: 'Pad')..begin(s);

    test('skip, back, and an input used twice', () {
      final s = rawPad();
      final w = wiz(PadKind.snes, s);
      s.setRawButton(3, true);
      w.feed(s); // B = b3
      expect(w.index, 1);
      // Still held: nothing more happens until it's let go.
      expect(w.feed(s), isFalse);
      expect(w.index, 1);
      s.setRawButton(3, false);
      w.feed(s);
      s.setRawButton(3, true);
      w.feed(s);
      expect(w.index, 1);
      expect(w.message, contains('Already used for B'));
      s.setRawButton(3, false);
      w.skip(); // A skipped
      expect(w.index, 2);
      w.back();
      w.back();
      expect(w.index, 0);
      expect(w.bound, isEmpty);
    });

    test('a stick step wants an axis, and finds the stick pushed most', () {
      final s = rawPad();
      final w = wiz(PadKind.n64, s);
      while (w.step!.kind != StepKind.stickX) {
        w.skip();
      }
      w.feed(s); // at rest: ready for the next press
      s.setRawButton(0, true);
      w.feed(s);
      expect(w.message, contains('move the control stick'));
      s.setRawButton(0, false);
      s.setRawAxis(0, -30000); // pushed "right" but it reads negative
      s.setRawAxis(1, 17000); // a bit diagonal
      w.feed(s);
      expect(w.captured[w.index - 1]!.binding.toString(), 'leftx:a0~');
    });

    test('a trigger that reads 0 until touched becomes a full axis', () {
      final s = PadState(buttons: 4, axes: 6);
      final w = wiz(PadKind.playstation, s);
      while (w.step!.field != 'lefttrigger') {
        w.skip();
      }
      w.feed(s); // at rest: ready for the next press
      s.setRawAxis(4, 32767);
      w.feed(s);
      expect(w.captured[w.index - 1]!.binding.value, '+a4');
      s.setRawAxis(4, -32768); // let go: now it rests at the far end
      w.feed(s);
      expect(w.captured[w.index - 1]!.binding.value, 'a4');
      expect(w.waitingForRelease, isFalse);
    });

    test('d-pad on axes: half axes', () {
      final s = rawPad();
      final w = wiz(PadKind.snes, s);
      for (var i = 0; i < 4; i++) {
        w.skip();
      }
      w.feed(s); // at rest: ready for the next press
      s.setRawAxis(1, -32768); // up
      w.feed(s);
      expect(w.captured[4]!.binding.toString(), 'dpup:-a1');
    });
  });

  group('saved mappings', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('cl_map'));
    tearDown(() => dir.deleteSync(recursive: true));

    SavedMapping saved(String line, PadKind kind, {bool known = false}) =>
        SavedMapping(GamepadMapping.parse(line)!, kind: kind, sdlKnown: known);

    test('round trip through the file, replacing by controller', () {
      final file = File(p.join(dir.path, 'sub', MappingStore.fileName));
      final store = MappingStore(file)..load();
      expect(store.items, isEmpty);
      store.put(saved('$guid,Pad,a:b0,platform:Linux,', PadKind.snes));
      store.put(
        saved(
          '0300000000000000000000000000ab00,N64,a:b1,-righty:b4,',
          PadKind.n64,
          known: true,
        ),
      );
      store.put(saved('$guid,Pad,a:b2,b:b3,platform:Linux,', PadKind.snes));
      final again = MappingStore(file)..load();
      expect(again.items.length, 2);
      expect(
        again.items.last.mapping.line,
        '$guid,Pad,a:b2,b:b3,platform:Linux,',
      );
      expect(again.items.last.kind, PadKind.snes);
      expect(again.items.first.sdlKnown, isTrue);
      expect(again.items.first.kind, PadKind.n64);
      expect(again.forPlatform('Windows').map((m) => m.name), ['N64']);
      expect(
        file.readAsStringSync(),
        '# gamecontrollerdb.txt from Controller Lab: SDL gamepad mappings, '
        'one per line.\n'
        '# SDL, Godot (Input.add_joy_mapping), PCSX2 and DuckStation skip '
        'lines starting with #.\n'
        '\n'
        '# controller-lab kind=n64 sdl_known=1\n'
        '0300000000000000000000000000ab00,N64,a:b1,-righty:b4,\n'
        '\n'
        '# controller-lab kind=snes sdl_known=0\n'
        '$guid,Pad,a:b2,b:b3,platform:Linux,\n',
      );
      again.remove(again.items.first);
      expect((MappingStore(file)..load()).items.single.name, 'Pad');
      // A broken main file falls back to the backup.
      file.writeAsBytesSync([0xff, 0xfe, 0x00]);
      expect((MappingStore(file)..load()).items, isNotEmpty);
    });

    test('vendor and product from the GUID', () {
      expect(guidIds('050000007e0500003003000001000000'), (0x057e, 0x0330));
      expect(guidIds('nonsense'), (0, 0));
    });
  });

  group('exports', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('cl_exp'));
    tearDown(() => dir.deleteSync(recursive: true));

    final n64 = SavedMapping(
      GamepadMapping.parse(
        '03000000790000000600000000000000,Mayflash N64,a:b0,x:b1,'
        '-righty:b2,+righty:b3,-rightx:b4,+rightx:b5,dpup:h0.1,dpdown:h0.4,'
        'dpleft:-a6,dpright:+a6,lefttrigger:b6,leftshoulder:b7,'
        'rightshoulder:b8,start:b9,leftx:a0,lefty:a1~,platform:Windows,',
      )!,
      kind: PadKind.n64,
    );
    final wiiU = SavedMapping(
      GamepadMapping.parse(
        '050000007e0500003003000001000000,Nintendo Wii U Pro Controller,'
        'b:b0,a:b1,y:b2,x:b3,dpup:b11,lefttrigger:a4,righttrigger:a5,'
        'leftx:a0,lefty:a1,platform:Windows,',
      )!,
      kind: PadKind.nintendo,
      sdlKnown: true,
    );

    test('RetroArch profile from raw controls (N64)', () {
      expect(retroarchCfg(n64), '''
# Mayflash N64: made by Controller Lab (Nintendo 64 layout).
# Raw joystick numbers (SDL has no mapping of its own for it).
input_driver = "sdl2"
input_device = "Mayflash N64"
input_vendor_id = "121"
input_product_id = "6"
input_b_btn = "0"
input_b_btn_label = "A"
input_y_btn = "1"
input_y_btn_label = "B"
input_start_btn = "9"
input_start_btn_label = "Start"
input_up_btn = "h0up"
input_up_btn_label = "D-pad ↑"
input_down_btn = "h0down"
input_down_btn_label = "D-pad ↓"
input_left_axis = "-6"
input_left_axis_label = "D-pad ←"
input_right_axis = "+6"
input_right_axis_label = "D-pad →"
input_l_btn = "7"
input_l_btn_label = "L"
input_r_btn = "8"
input_r_btn_label = "R"
input_l2_btn = "6"
input_l2_btn_label = "Z"
input_l_x_plus_axis = "+0"
input_l_x_minus_axis = "-0"
input_l_y_plus_axis = "-1"
input_l_y_minus_axis = "+1"
input_r_x_plus_btn = "5"
input_r_x_minus_btn = "4"
input_r_x_plus_btn_label = "C →"
input_r_x_minus_btn_label = "C ←"
input_r_y_plus_btn = "3"
input_r_y_minus_btn = "2"
input_r_y_plus_btn_label = "C ↓"
input_r_y_minus_btn_label = "C ↑"
''');
    });

    test('RetroArch profile for a pad SDL knows (Wii U Pro)', () {
      expect(retroarchCfg(wiiU), '''
# Nintendo Wii U Pro Controller: made by Controller Lab (Wii U Pro / Switch Pro layout).
# SDL knows this pad, so these are SDL gamepad numbers.
input_driver = "sdl2"
input_device = "Nintendo Wii U Pro Controller"
input_vendor_id = "1406"
input_product_id = "816"
input_b_btn = "0"
input_b_btn_label = "B"
input_a_btn = "1"
input_a_btn_label = "A"
input_y_btn = "2"
input_y_btn_label = "Y"
input_x_btn = "3"
input_x_btn_label = "X"
input_up_btn = "11"
input_up_btn_label = "D-pad ↑"
input_l2_axis = "+4"
input_l2_axis_label = "ZL"
input_r2_axis = "+5"
input_r2_axis_label = "ZR"
input_l_x_plus_axis = "+0"
input_l_x_minus_axis = "-0"
input_l_y_plus_axis = "+1"
input_l_y_minus_axis = "-1"
''');
      expect(retroarchFileName('Pad: "A/B"?'), 'Pad_ _A_B__.cfg');
    });

    test('files go where they should', () {
      final docs = Directory(p.join(dir.path, 'Documents'));
      final f = writeXmbDb(docs, [n64, wiiU]);
      expect(
        f.path,
        p.join(docs.path, 'Controller Lab', 'gamecontrollerdb.txt'),
      );
      expect(MappingStore.parse(f.readAsStringSync()).length, 2);

      final ra = Directory(p.join(dir.path, 'autoconfig', 'sdl2'));
      final cfgs = writeRetroarch(ra, [n64, wiiU]);
      expect(cfgs.map((c) => p.basename(c.path)), [
        'Mayflash N64.cfg',
        'Nintendo Wii U Pro Controller.cfg',
      ]);

      // PCSX2's file already has the community DB: it is kept, ours
      // replaces the old line for the same pad.
      final pcsx2 = Directory(p.join(dir.path, 'PCSX2'))..createSync();
      File(p.join(pcsx2.path, 'game_controller_db.txt')).writeAsStringSync(
        '# community\n'
        '03000000790000000600000000000000,Old N64,a:b5,platform:Windows,\n'
        '030000005e0400008e02000000000000,Xbox 360,a:b0,platform:Windows,\n',
      );
      final out = writeEmulatorDb(Emulator.pcsx2, pcsx2, [n64]);
      final text = out.readAsStringSync();
      expect(text, startsWith('# community\n030000005e0400008e02'));
      expect(text, isNot(contains('Old N64')));
      expect(text, contains(n64.mapping.line));
      expect(File('${out.path}.bak').existsSync(), isTrue);
      // Again: no duplicate of ours.
      writeEmulatorDb(Emulator.pcsx2, pcsx2, [n64]);
      final twice = out.readAsStringSync();
      expect(twice.split(n64.mapping.line).length, 2);
      expect(twice.split('# gamecontrollerdb.txt from').length, 2);

      final duck = writeEmulatorDb(
        Emulator.duckstation,
        Directory(p.join(dir.path, 'DuckStation')),
        [n64],
      );
      expect(p.basename(duck.path), 'gamecontrollerdb.txt');
    });

    test("RetroArch's folder is found where it usually is", () {
      final appData = Directory(p.join(dir.path, 'AppData'));
      expect(
        findRetroarchAutoconfig(
          environment: {'APPDATA': appData.path},
          windows: true,
        ),
        anyOf(isNull, isNot(startsWith(appData.path))),
      );
      Directory(p.join(appData.path, 'RetroArch', 'autoconfig'))
          .createSync(recursive: true);
      expect(
        findRetroarchAutoconfig(
          environment: {'APPDATA': appData.path},
          windows: true,
        ),
        p.join(appData.path, 'RetroArch', 'autoconfig', 'sdl2'),
      );
      expect(xmbSnippet, contains('Input.add_joy_mapping(line, true)'));
    });
  });

  group('live in SDL', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('cl_live'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('saving gives SDL the mapping and the pad is a gamepad at once', () {
      final sdl = FakeSdl()
        ..plug(
          FakePad(
            id: 1,
            name: 'USB Gamepad',
            vendor: 0x0079,
            product: 0x0006,
            mapped: false,
            buttons: 12,
            axes: 4,
            hats: 1,
          ),
        );
      final lab = ControllerLab(SdlBackend(sdl))
        ..attachMappings(MappingStore(File(p.join(dir.path, 'db.txt'))))
        ..start();
      final d = lab.devices.single;
      expect(d.info.isGamepad, isFalse);
      final w = MappingWizard(
        kind: PadKind.snes,
        guid: d.info.guid,
        name: d.info.name,
      )..begin(d.state);
      sdl.pads[1]!.rawButtons[2] = true;
      lab.tick();
      w.feed(lab.devices.single.state);
      expect(
        lab.saveMapping(SavedMapping(w.mapping(), kind: PadKind.snes)),
        isTrue,
      );
      expect(sdl.added.single, '${d.info.guid},USB Gamepad,a:b2,');
      final now = lab.devices.single;
      expect(now.info.isGamepad, isTrue);
      expect(now.state.button(GButton.south), isTrue); // b2 still held
      expect(lab.session(now).layout.id, 'standard');

      // Next start: the saved mapping goes to SDL before anything else.
      final sdl2 = FakeSdl()
        ..plug(
          FakePad(
            id: 1,
            name: 'USB Gamepad',
            vendor: 0x0079,
            product: 0x0006,
            mapped: false,
          ),
        );
      final lab2 = ControllerLab(SdlBackend(sdl2))
        ..attachMappings(MappingStore(File(p.join(dir.path, 'db.txt'))))
        ..start();
      expect(sdl2.added.single, contains('a:b2'));
      lab2.tick();
      expect(lab2.devices.single.info.isGamepad, isTrue);
      expect(lab2.savedFor(lab2.devices.single.info)?.kind, PadKind.snes);
      lab.dispose();
      lab2.dispose();
    });
  });
}
