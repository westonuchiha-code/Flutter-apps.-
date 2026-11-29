// The XMB Frontend's own folders on Android (Cross-Save keeps them in step
// with the PC, both ways, since 2026-11-29): the PC's PS2 cards, PS3 saves,
// downloaded cards and Flycast's VMUs are read and can be changed like any
// card, so a copy or move made here reaches the PC. The read-only gate
// itself still works for a host that passes folders.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:save_kit/save_kit.dart';
import 'package:save_screens/src/controller.dart';
import 'package:save_screens/src/flow.dart';
import 'package:save_screens/src/folders.dart';
import 'package:save_screens/src/host.dart';
import 'package:save_screens/src/texts.dart';

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('xmb_saves'));
  tearDown(() => temp.deleteSync(recursive: true));

  test("Android: the PC's saves are read, and none is read-only", () {
    final s = temp.path;
    final xmb = p.join(s, 'XMB Frontend');
    final saves = p.join(xmb, 'Saves');
    for (final d in ['RetroArch', 'PCSX2', 'RPCS3', 'downloaded', 'NewEmu']) {
      Directory(p.join(saves, d)).createSync(recursive: true);
    }
    Directory(p.join(xmb, 'BIOS', 'dc')).createSync(recursive: true);
    final at = Places(home: s, documents: p.join(s, 'Documents'), storage: s);
    final c = appConfigFor(at, platform: 'android');
    expect(c.cardDirs, contains(saves));
    expect(c.cardDirs, contains(p.join(xmb, 'BIOS', 'dc')));
    expect(c.readOnlyDirs, isEmpty);
    final safety = c.safety();
    for (final path in [
      p.join(saves, 'PCSX2', 'memcards', 'Mcd001.ps2'),
      p.join(saves, 'RPCS3', 'savedata', 'BLUS30968', 'PARAM.SFO'),
      p.join(saves, 'downloaded', 'PS1', 'card.mcr'),
      p.join(xmb, 'BIOS', 'dc', 'vmu_save_A1.bin'),
    ]) {
      expect(safety.refusal(path), isEmpty, reason: path);
    }
  });

  test("the PC's downloaded cards show, and change like any card", () {
    final saves = p.join(temp.path, 'XMB Frontend', 'Saves');
    final card = p.join(saves, 'downloaded', 'PS2', 'Downloaded.ps2');
    File(card)
      ..createSync(recursive: true)
      ..writeAsBytesSync(Ps2Writer.blank());
    final got = readCardsJob(
      ReadConfig(
        dirs: [saves],
        namesFile: p.join(temp.path, 'names.json'),
        favoritesFile: p.join(temp.path, 'favorites.json'),
        looksFile: p.join(temp.path, 'looks.json'),
        isApp: false,
        testRoots: [temp.path],
      ),
    );
    final pc = got.cards.singleWhere((c) => c.path == card);
    expect(pc.readOnly, isFalse);
    expect(Texts.cardTag(pc), isNot(contains(Texts.readOnlyTag)));
    final ops = CardOpsConfig(
      isApp: false,
      testRoots: [temp.path],
      backupRoot: p.join(temp.path, 'backups'),
      exportDir: p.join(temp.path, 'exports'),
      askSystem: false,
      running: const ['bash'],
    ).build();
    expect(ops.duplicateCard(pc).ok, isTrue);
    expect(Directory(p.dirname(card)).listSync().length, 2);
  });

  test('a host can still keep a folder as it is', () {
    final kept = p.join(temp.path, 'kept');
    final card = p.join(kept, 'Mcd001.ps2');
    File(card)
      ..createSync(recursive: true)
      ..writeAsBytesSync(Ps2Writer.blank());
    final got = readCardsJob(
      ReadConfig(
        dirs: [kept],
        namesFile: p.join(temp.path, 'names.json'),
        favoritesFile: p.join(temp.path, 'favorites.json'),
        looksFile: p.join(temp.path, 'looks.json'),
        isApp: false,
        testRoots: [temp.path],
        readOnlyDirs: [kept],
      ),
    );
    final c = got.cards.single;
    expect(c.readOnly, isTrue);
    expect(Texts.cardTag(c), endsWith(Texts.readOnlyTag));
    expect(
      Texts.cardRows(c, 0),
      contains(('In the console', Texts.readOnlyNote)),
    );
    final ops = CardOpsConfig(
      isApp: false,
      testRoots: [temp.path],
      readOnlyDirs: [kept],
      backupRoot: p.join(temp.path, 'backups'),
      exportDir: p.join(temp.path, 'exports'),
      askSystem: false,
      running: const ['bash'],
    ).build();
    expect(ops.deleteCard(c).text, CardSafety.readOnlyNotice);
    expect(File(card).existsSync(), isTrue);
  });
}
