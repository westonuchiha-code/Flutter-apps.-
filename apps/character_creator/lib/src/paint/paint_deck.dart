/// Painting a skateboard's own deck graphic: the Paint page over the
/// deck's template, the ride's preview beside it.
library;

import 'package:material_ui/material_ui.dart';
import 'package:pixel_kit/pixel_kit.dart' show PaintedArt;
import 'package:ride_kit/ride_kit.dart';

import '../rides/ride_stage.dart';
import '../rides/ride_tabs.dart';
import '../theme.dart';
import 'paint_page.dart';

/// [d] with its graphic set to the owner's painting ([art]; null: as it
/// is).
ItemDesign withDeckArt(ItemDesign d, [PaintedArt? art]) => d.copyWith(
  parts: {...d.parts, 'graphic': ownArt},
  art: art == null ? null : {...d.art, deckArt: art},
);

/// The deck of [d] as a page to paint on.
PaintTemplate deckPaintTemplate(ItemDesign d) {
  final t = DeckTemplate.of(d);
  final deck = RideKit.of(d.type)?.channel('deck')?.valueIn(d) ?? 0xFFD8B078;
  return PaintTemplate(
    width: DeckTemplate.width,
    height: DeckTemplate.height,
    on: t.on,
    base: deck,
    dots: t.bolts,
    boxes: t.trucks,
    boxLabel: 'Trucks',
    note:
        'Nose at the top. The dashed boxes are the trucks, the dots '
        'their bolts.',
    sideways: true,
  );
}

/// Opens the Paint page on the ride's deck. The ride on show follows the
/// brush; the design only changes (one undo step) if the painting is
/// used.
Future<void> paintDeck(BuildContext context, RideCtx ctx) async {
  final ctl = ctx.controller;
  final start = withDeckArt(ctx.d);
  final cam = RideCam()..shot = 'underside';
  final art = await Navigator.of(context).push<PaintedArt>(
    MaterialPageRoute(
      builder: (context) => PaintPage(
        title: 'Paint your deck',
        template: deckPaintTemplate(start),
        initial: start.art[deckArt],
        saveName: '${start.name} deck',
        tags: const ['deck', 'ride'],
        onChanged: (a) => ctl.startPreview(withDeckArt(start, a)),
        preview: ColoredBox(
          color: Cc.ink,
          child: RideStage(
            controller: ctl,
            factory: ctx.thumbs.factory,
            cam: cam,
            look: ctx.look,
          ),
        ),
      ),
    ),
  );
  ctl.endPreview();
  if (art != null) ctl.set(withDeckArt(start, art));
}

/// The button under the Graphic page's choices while "Paint your own"
/// is the graphic.
class PaintDeckButton extends StatelessWidget {
  const PaintDeckButton(this.ctx, {super.key});
  final RideCtx ctx;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FilledButton.icon(
        key: const Key('paintDeck'),
        onPressed: () => paintDeck(context, ctx),
        icon: const Icon(Icons.brush, size: 18),
        label: Text(
          ctx.d.art[deckArt] == null ? 'Paint your deck' : 'Edit your painting',
        ),
      ),
    ),
  );
}
