// CardGuard (owner's rule, 2026-11-29): a card that reads as having no
// saves (or fewer than its own block count says) while it holds data the
// reader can't account for is never changed: a misread must never wipe a
// card. Reading, exporting and backing up stay allowed. Every card here is
// a fixture built in the test (never one of the owner's saves).
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:save_kit/save_kit.dart';
import 'package:test/test.dart';

import 'ops_test.dart' show bytesOf, cardAt, fixtures, opsIn, put;

void main() {
  late Directory temp;
  late CardOps ops;
  final all = fixtures();

  setUp(() {
    temp = Directory.systemTemp.createTempSync('guard_test');
    ops = opsIn(
      p.join(temp.path, 'app'),
      CardSafety(isApp: false, testRoots: [temp.path]),
    );
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// [blank] with a save imported and then deleted the way a console does
  /// it: the directory forgets it, its blocks stay.
  Uint8List leftOver(String system, Uint8List blank, Uint8List save) {
    // The N64 and Neo Geo fixtures' bodies are zeros: give them data.
    final body = {'N64': 32, 'NEO GEO': 4}[system];
    if (body != null) {
      save = Uint8List.fromList(save)..fillRange(body, save.length, 0x5A);
    }
    final withSave = CardOps.importInto(system, blank, save, Uint8List(0));
    expect(withSave.ok, isTrue, reason: '$system import: ${withSave.error}');
    final card = MemoryCards.parse(
      withSave.data,
      MemoryCard()..system = system,
    );
    expect(card.saves, hasLength(1));
    final cut = CardOps.deleteFrom(system, withSave.data, card.saves.single);
    expect(cut.ok, isTrue);
    return cut.data;
  }

  for (final MapEntry(key: system, value: (name, blank, save)) in all.entries) {
    if (system == 'PS1' || system == 'PS2') continue; // below
    test('$system: a card that reads empty over leftover data is kept', () {
      final path = p.join(temp.path, 'cards', name);
      final d = leftOver(system, blank, save);
      put(path, d);
      final card = cardAt(path)!;
      expect(card.saves, isEmpty, reason: 'it reads as empty');
      expect(CardGuard.unaccounted(card, d), isTrue);

      final savePath = p.join(temp.path, 'save.${CardOps.saveExt[system]}');
      put(savePath, save);
      final other = p.join(temp.path, 'cards', 'other_$name');
      put(other, blank);
      expect(ops.importFile(cardAt(other)!, savePath).ok, isTrue);
      final full = cardAt(other)!;
      final refusals = {
        'format': ops.formatCard(card),
        'import onto it': ops.importFile(card, savePath),
        'copy onto it': ops.copySaves(full, [full.saves.single.id], card),
        'delete the card': ops.deleteCard(card),
      };
      for (final e in refusals.entries) {
        expect(e.value.ok, isFalse, reason: e.key);
        expect(e.value.text, CardGuard.notice, reason: e.key);
      }
      expect(bytesOf(path), d, reason: 'not one byte changed');
      // Looking, checking and backing up are fine.
      expect(ops.backUpCards([card]).ok, isTrue);
      expect(ops.cardHistory(card), isNotEmpty);
      expect(bytesOf(path), d);
    });

    test('$system: blank cards and cards emptied here stay changeable', () {
      final at = p.join(temp.path, 'c', name);
      put(at, blank);
      final fresh = cardAt(at)!;
      expect(CardGuard.unaccounted(fresh, blank), isFalse);
      final savePath = p.join(temp.path, 'save.${CardOps.saveExt[system]}');
      put(savePath, save);
      expect(ops.importFile(fresh, savePath).ok, isTrue);
      var card = cardAt(fresh.path)!;
      // This app deletes the last save (backed up first): the card is left
      // clean, so it can take saves again.
      expect(ops.deleteSaves(card, [card.saves.single.id]).ok, isTrue);
      card = cardAt(fresh.path)!;
      expect(card.saves, isEmpty);
      expect(CardGuard.unaccounted(card, bytesOf(card.path)), isFalse);
      expect(ops.lostSaves(card), isNotEmpty, reason: 'still offered back');
      expect(ops.importFile(card, savePath).ok, isTrue);
      expect(ops.formatCard(cardAt(card.path)!).ok, isTrue);
    });
  }

  test('PS1: deleted saves are accounted for (Undelete), junk is not', () {
    final (name, blank, save) = all['PS1']!;
    final path = p.join(temp.path, 'ps1', name);
    put(path, leftOver('PS1', blank, save));
    final card = cardAt(path)!;
    expect(card.saves, isEmpty);
    expect(CardGuard.unaccounted(card, bytesOf(path)), isFalse);
    expect(ops.lostSaves(card), isNotEmpty);
    expect(ops.undelete(card, ops.lostSaves(card).first).ok, isTrue);
    // Data in a block the directory says was never used: kept.
    final junk = Uint8List.fromList(blank)
      ..fillRange(3 * 8192, 3 * 8192 + 64, 0x5A);
    final jp = p.join(temp.path, 'ps1', 'junk.mcd');
    put(jp, junk);
    expect(ops.formatCard(cardAt(jp)!).text, CardGuard.notice);
    expect(bytesOf(jp), junk);
  });

  test('a few unexplained bytes are enough (an entry the reader skips)', () {
    final (name, blank, _) = all['SATURN']!;
    final d = Uint8List.fromList(blank);
    final area = CardGuard.dataArea('SATURN', d, 0)!;
    d.setAll(area.$1 + 4, 'Testdesu'.codeUnits);
    final path = p.join(temp.path, 'sat', name);
    put(path, d);
    final card = cardAt(path)!;
    expect(card.saves, isEmpty);
    expect(ops.formatCard(card).text, CardGuard.notice);
    expect(bytesOf(path), d);
  });

  test("Flycast's blank VMU is blank", () {
    final d = VmuWriter.blank();
    CardGuard.flycastFresh.forEach((at, b) => d[at] = b);
    final card = MemoryCards.parse(d, MemoryCard()..system = 'DC');
    expect(card.saves, isEmpty);
    expect(CardGuard.unaccounted(card, d), isFalse);
    d[6000] = 0x11; // anything else is not
    expect(CardGuard.unaccounted(card, d), isTrue);
  });

  test("more blocks in use than the saves take: kept", () {
    final card = MemoryCard()
      ..system = 'PS1'
      ..total = 15
      ..free = 10
      ..saves.add(CardSave()..blocks = 2);
    expect(CardGuard.unaccounted(card, Ps1Writer.blank()), isTrue);
    card.free = 13;
    expect(CardGuard.unaccounted(card, Ps1Writer.blank()), isFalse);
    // A PS2 card's file system takes clusters of its own: not counted.
    final ps2 = MemoryCard()
      ..system = 'PS2'
      ..total = 8000
      ..free = 7999;
    expect(CardGuard.unaccounted(ps2, Uint8List(16)), isFalse);
  });

  test('CardStore itself refuses, whoever asks', () {
    final (name, blank, save) = all['GC']!;
    final d = leftOver('GC', blank, save);
    final path = p.join(temp.path, 'store', name);
    put(path, d);
    final store = CardStore(
      safety: CardSafety(isApp: false, testRoots: [temp.path]),
      root: p.join(temp.path, 'backups'),
    )..ownerRunning = (_) => '';
    expect(
      store.change(path, d, GcWriter.blank(4), 'x', (_) => ''),
      CardGuard.notice,
    );
    expect(store.remove(path, d, 'x'), CardGuard.notice);
    expect(bytesOf(path), d);
    expect(store.backUp(path, d, 'look'), isEmpty, reason: 'backing up is ok');
  });
}
