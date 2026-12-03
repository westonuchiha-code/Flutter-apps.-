// Every option on every page can be reached with the d-pad alone, and
// pressing A on each one never throws (the owner plays on a TV with a
// controller only).
// (Slow: run by chaos.yml, not with the other tests:
//   flutter test test_pad)
import 'dart:io';

import 'package:app_shell/app_shell.dart';
import 'package:character_creator/main.dart';
import 'package:character_creator/src/home.dart';
import 'package:character_creator/src/library.dart';
import 'package:character_creator/src/widgets.dart';
import 'package:character_creator/src/render.dart';
import 'package:character_creator/src/sfx.dart';
import 'package:character_creator/src/tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

Future<CreatorHomeState> _pump(
  WidgetTester tester, {
  required int cat,
  required int sub,
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dir = Directory.systemTemp.createTempSync('reach_test');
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
          startCategory: cat,
          startSub: sub,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return tester.state<CreatorHomeState>(find.byType(CreatorHome));
}

List<FocusNode> _options(CreatorHomeState home) => [
  for (final n in home.panelFocus.descendants)
    if (n.canRequestFocus && !n.skipTraversal && n.context != null) n,
];

String _name(FocusNode n) {
  final ctx = n.context;
  String? text;
  if (ctx is Element) {
    void look(Element e) {
      if (text != null) return;
      final w = e.widget;
      if (w is Text && (w.data ?? '').isNotEmpty) {
        text = w.data;
        return;
      }
      e.visitChildren(look);
    }

    look(ctx);
  }
  final chain = <String>[];
  ctx?.visitAncestorElements((e) {
    final w = e.widget;
    if (w.key != null || w is Tooltip || w is Semantics) {
      chain.add('${w.runtimeType}${w.key ?? ''}');
    }
    return chain.length < 3;
  });
  final box = ctx?.findRenderObject() as RenderBox?;
  final at = box == null || !box.hasSize
      ? ''
      : ' at ${box.localToGlobal(Offset.zero)} ${box.size}';
  return '${n.debugLabel ?? ''} "${text ?? '?'}" '
      '${ctx?.widget.runtimeType} ${chain.join('<')}$at';
}

void main() {
  for (final (screen, size) in [
    ('TV', const Size(1280, 720)),
    ('Retroid', const Size(451, 393)),
  ]) {
    for (final (ci, c) in categories.indexed) {
      for (final (si, s) in c.subs.indexed) {
        testWidgets('$screen: d-pad reaches every option in '
            '${c.label} › ${s.label}', (tester) async {
          final home = await _pump(tester, cat: ci, sub: si, size: size);
          home.handlePad(PadButton.down);
          await tester.pump();
          final start = FocusManager.instance.primaryFocus;
          expect(_options(home), contains(start), reason: 'down enters panel');
          final seen = <FocusNode>{start!};
          final todo = [start];
          const dirs = [
            PadButton.down,
            PadButton.right,
            PadButton.up,
            PadButton.left,
          ];
          var guard = 0;
          while (todo.isNotEmpty && guard++ < 3000) {
            final n = todo.removeLast();
            for (final d in dirs) {
              if (n.context == null) break;
              // (Left/right on a stepper changes its value, not the cursor.)
              if (n is AdjustNode &&
                  (d == PadButton.left || d == PadButton.right)) {
                continue;
              }
              n.requestFocus();
              await tester.pump();
              home.handlePad(d);
              await tester.pump();
              final now = FocusManager.instance.primaryFocus;
              if (now != null &&
                  now.context != null &&
                  _options(home).contains(now) &&
                  seen.add(now)) {
                todo.add(now);
              }
            }
          }
          final missed = [
            for (final n in _options(home))
              if (!seen.contains(n)) _name(n),
          ];
          expect(missed, isEmpty, reason: 'unreachable with the d-pad');
          // A on every option: nothing throws.
          for (final n in seen.toList()) {
            if (n.context == null) continue;
            n.requestFocus();
            await tester.pump();
            home.handlePad(PadButton.south);
            await tester.pump();
            // (A may open a page: back out of it.)
            if (home.cat != ci) home.goCategory(ci, subIndex: si);
            if (home.mounted && Navigator.of(home.context).canPop()) {
              home.handlePad(PadButton.east);
              for (var i = 0; i < 6; i++) {
                await tester.pump(const Duration(milliseconds: 60));
              }
            }
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
