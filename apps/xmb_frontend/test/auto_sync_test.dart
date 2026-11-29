// The menu syncs by itself (PROTOCOL.md, 2026-11-29): when it opens, when
// it goes to the background and when it comes back. (Before and after a
// game, and the Save Manager's moments: cross_save's AutoSync tests.)
import 'dart:io';
import 'dart:typed_data';

import 'package:app_shell/app_shell.dart';
import 'package:cross_save/cross_save.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:xmb_frontend/main.dart';
import 'package:xmb_frontend/src/state.dart';
import 'package:xmb_frontend/src/ui/home.dart';

/// An empty repo that counts the syncs reading it.
class _CountingRepo implements SaveRepo {
  int heads = 0;
  final blobs = <String, Uint8List>{};
  Map<String, String> tree = {};

  @override
  Future<({String commit, String tree})> head() async {
    heads++;
    return (commit: 'c', tree: 't');
  }

  @override
  Future<Map<String, String>> files(String t) async => {...tree};
  @override
  Future<Uint8List> blob(String sha) async => blobs[sha]!;
  @override
  Future<String> putBlob(Uint8List bytes) async {
    final sha = blobSha(bytes);
    blobs[sha] = bytes;
    return sha;
  }

  @override
  Future<String> putTree(String base, Map<String, String> files) async {
    files.forEach((k, v) => v.isEmpty ? tree.remove(k) : tree[k] = v);
    return 't';
  }

  @override
  Future<String> commit(String message, String tree, String parent) async =>
      'c';
  @override
  Future<bool> moveBranch(String commit) async => true;
}

void main() {
  testWidgets('syncs on open, on going to the background and on coming back', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('xmb_auto');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    final services = (await tester.runAsync(
      () => ShellServices.create(appConfig, root: dir),
    ))!;
    final repo = _CountingRepo();
    final f = XmbFolders(p.join(dir.path, 'XMB Frontend'))..create();
    final cs = CrossSaveController(services.storage, makeRepo: (_) => repo)
      ..folders = f
      ..token = 't';
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await tester.pumpWidget(
      ShellApp(
        services: services,
        home: (_) => HomePage(
          state: MenuState()..romsDir = p.join(dir.path, 'roms'),
          crossSave: cs,
        ),
      ),
    );
    await settle();
    expect(cs.started, 1, reason: 'the menu opened');
    // A save made while away from the menu goes out when it is left...
    File(p.join(f.raSaves, 'Gambatte', 'Red.srm'))
      ..createSync(recursive: true)
      ..writeAsStringSync('red');
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await settle();
    expect(cs.started, 2, reason: 'the menu went to the background');
    expect(repo.tree.keys, ['saves/retroarch/Gambatte/Red.srm']);
    // ...and coming back to it syncs again.
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle();
    expect(cs.started, 3, reason: 'the menu came back');
    expect(cs.busy, isFalse);
    expect(crossSaveWhenLines.join(' '), contains('both ways'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
