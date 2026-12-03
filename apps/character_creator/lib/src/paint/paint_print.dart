/// Painting a tee print of one's own (the chest or the back): the Paint
/// page at the print's own size, the character wearing it beside it.
library;

import 'package:character_kit/facet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;

import '../catalog.dart';
import '../render.dart';
import '../stage.dart';
import '../tabs.dart';
import '../theme.dart';
import 'paint_page.dart';

/// The design's field for the print on the back ([back]) or the chest.
String printField({required bool back}) => back ? 'backPrint' : 'print';

/// The key of the painting in [CharacterDesign.art].
String printArtKey({required bool back}) => back ? ownBackArt : ownChestArt;

/// [d] wearing its own painting on the chest (or the [back]), [art] if
/// given (null: the one it has).
CharacterDesign withPrintArt(
  CharacterDesign d, {
  required bool back,
  PaintedArt? art,
}) {
  final out = withField(d, printField(back: back), ownPrint);
  return art == null
      ? out
      : out.copyWith(
          art: {
            ...out.art,
            printArtKey(back: back): art,
          },
        );
}

/// The chest (or back) print's page: the whole picture shows, on the
/// top's own colour.
PaintTemplate printPaintTemplate(CharacterDesign d, {required bool back}) {
  final (w, h) = back ? backPrintSize : chestPrintSize;
  return PaintTemplate(
    width: w,
    height: h,
    on: (_, _) => true,
    base: d.colorsIn(ColorScope.top)[ColorChannel.top] ?? 0xFFF1E6CF,
    note: back
        ? 'Across the shoulders, as it reads from behind. Unpainted pixels '
              'are the shirt.'
        : 'The middle of the chest. Unpainted pixels are the shirt.',
  );
}

/// Opens the Paint page on the chest (or [back]) print. The character on
/// show follows the brush; the design only changes (one undo step) if
/// the painting is used.
Future<void> paintPrint(
  BuildContext context,
  TabCtx ctx, {
  required bool back,
}) async {
  final ctl = ctx.controller;
  // (The page is a route of its own: it takes the creator's model
  // builders along.)
  final studio = Studio.of(context);
  final start = withPrintArt(ctx.d, back: back);
  final cam = StageCam()..go(back ? Framing.backTorso : Framing.chest);
  final art = await Navigator.of(context).push<PaintedArt>(
    MaterialPageRoute(
      builder: (context) => PaintPage(
        title: back ? 'Back print' : 'Chest print',
        template: printPaintTemplate(start, back: back),
        initial: start.art[printArtKey(back: back)],
        saveName: '${start.name} ${back ? 'back' : 'chest'} print',
        tags: const ['print', 'tee'],
        onChanged: (a) =>
            ctl.startPreview(withPrintArt(start, back: back, art: a)),
        preview: Studio(
          factory: studio.factory,
          thumbs: studio.thumbs,
          child: ColoredBox(
            color: Cc.ink,
            child: CharacterStage(controller: ctl, cam: cam, look: ctx.look),
          ),
        ),
      ),
    ),
  );
  ctl.endPreview();
  if (art != null) ctl.set(withPrintArt(start, back: back, art: art));
}

/// The button under the Chest (or Back) page's choices while "Paint your
/// own" is the print.
class PaintPrintButton extends StatelessWidget {
  const PaintPrintButton(this.ctx, {super.key, required this.back});
  final TabCtx ctx;
  final bool back;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FilledButton.icon(
        key: Key(back ? 'paintBack' : 'paintChest'),
        onPressed: () => paintPrint(context, ctx, back: back),
        icon: const Icon(Icons.brush, size: 18),
        label: Text(
          ctx.d.art[printArtKey(back: back)] == null
              ? 'Paint your ${back ? 'back' : 'chest'} print'
              : 'Edit your painting',
        ),
      ),
    ),
  );
}

/// The "Paint your own" tile before anything is painted: a brush on the
/// top's colour.
class PaintOwnTile extends StatelessWidget {
  const PaintOwnTile({super.key, required this.ground});
  final int ground;

  @override
  Widget build(BuildContext context) => Container(
    color: Color(ground | 0xFF000000),
    alignment: Alignment.center,
    child: Container(
      padding: const EdgeInsets.all(6),
      color: Cc.ink.withValues(alpha: 0.72),
      child: const Icon(Icons.brush, color: Cc.amber, size: 26),
    ),
  );
}
