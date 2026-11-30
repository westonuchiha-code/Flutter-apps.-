// A 96x96 piece in the style of the owner's newer paintings, made only with
// the second round of brush-art tools (splatter, watercolour wash, drips,
// ink scribble, multi-echo, puffy paint, new doodles).

import 'package:pixel_forge/src/editor.dart';
import 'package:pixel_kit/pixel_kit.dart' as px;

final ink = px.rgb(0x14110F),
    white = px.rgb(0xFFFFFF),
    paper = px.rgb(0xF4EFE6),
    yellow = px.rgb(0xF2C318),
    red = px.rgb(0xC9361E),
    redD = px.rgb(0x7A1E16),
    pinkW = px.rgb(0xE98FB5),
    pinkD = px.rgb(0xC0608E),
    pinkL = px.rgb(0xF6C4D8),
    teal = px.rgb(0x1FB5C0),
    tealD = px.rgb(0x137A86),
    tealL = px.rgb(0xA6EEF0),
    purple = px.rgb(0x8E3FC0),
    lime = px.rgb(0x8CC63F),
    ochre = px.rgb(0xC8962A),
    ochreD = px.rgb(0x8A5F14),
    green = px.rgb(0x2E7D3A),
    greenD = px.rgb(0x1B4D26),
    skin = px.rgb(0xF1B98C);

Editor brush2Piece() {
  final e = Editor(sprite: px.Sprite.blank(96, 96))
    ..name = 'Brush paintings 2'
    ..setPalette(
      px.Palette('Brush paintings 2', [
        ink, white, paper, yellow, red, redD, pinkW, pinkD, //
        pinkL, teal, tealD, tealL, purple, lime, ochre, ochreD, //
        green, greenD, skin,
      ]),
    );
  void pen(int c, [int? second]) {
    e.setPrimary(c);
    if (second != null) e.secondary = second;
  }

  void drag(List<(int, int)> pts) {
    e.strokeStart(pts.first.$1, pts.first.$2);
    for (final p in pts.skip(1)) {
      e.strokeMove(p.$1, p.$2);
    }
    e.strokeEnd();
  }

  void tap(int x, int y) => drag([(x, y)]);

  // Paper.
  e.setTool(Tool.fill);
  pen(paper);
  tap(1, 1);

  // 1. Confetti splatter background: a random mix of four colours.
  e
    ..setTool(Tool.splatter)
    ..setArt((a) {
      a.splatMix = true;
      a.mixColors = [teal, pinkW, purple, lime];
      a.splatSpecks = 0.9;
    });
  for (final (x, y, s) in [
    (16, 14, 18),
    (80, 14, 16),
    (84, 56, 20),
    (12, 66, 18),
    (30, 86, 16),
    (68, 84, 18),
    (48, 7, 10),
    (50, 90, 8),
  ]) {
    e.setArt((a) => a.splatSize = s);
    tap(x, y);
  }

  // 2. Pink watercolour wash inside the head, uneven edges and blooms.
  e
    ..setTool(Tool.wash)
    ..setArt((a) {
      a.areaSize = 30;
      a.washRough = 0.6;
      a.washBlooms = 0.8;
      a.washMottle = 0.7;
      a.washPaperOnly = false;
    });
  pen(pinkW);
  drag([(30, 40), (46, 44), (62, 40)]);
  drag([(32, 56), (48, 60), (62, 56)]);

  // 3. The head: thick black brush with a yellow and a red echo behind it.
  e
    ..setTool(Tool.brush)
    ..setArt((a) {
      a.width = 5;
      a.wobble = 0.55;
      a.dry = 0.4;
      a.taper = 0.5;
      a.echo = true;
      a.echoDx = 3;
      a.echoDy = 3;
      a.echo2 = true;
      a.echo2Dx = 6;
      a.echo2Dy = 6;
      a.echoColor2 = red;
      a.drips = false;
    });
  pen(ink, yellow);
  drag([(26, 34), (28, 62), (40, 70), (64, 68), (70, 54), (68, 34)]);
  drag([(26, 34), (46, 32), (68, 34)]);

  // 4. A hat: ochre slab with an ink-scribble shading.
  e
    ..setTool(Tool.knife)
    ..setArt((a) {
      a.knifeWidth = 9;
      a.knifeStreaks = 0.5;
      a.knifeRagged = 0.4;
    });
  pen(ochre);
  drag([(24, 26), (72, 26)]);
  drag([(30, 20), (66, 20)]);
  e
    ..setTool(Tool.scribble)
    ..setArt((a) {
      a.areaSize = 9;
      a.scribbleDensity = 0.7;
      a.scribbleAngle = 40;
      a.scribbleStyle = 0;
      a.onFilled = true;
    });
  pen(ochreD);
  drag([(26, 26), (70, 26)]);
  drag([(32, 20), (64, 20)]);
  pen(greenD);
  drag([(34, 22), (60, 22)]);

  // 5. Eyes and doodles: C spiral, X, freckles.
  e.setTool(Tool.stamp);
  pen(ink, yellow);
  e.setArt((a) {
    a.echo = true;
    a.echoDx = 2;
    a.echoDy = 1;
    a.echo2 = true;
    a.echo2Dx = 4;
    a.echo2Dy = 2;
    a.stampLoose = 0.5;
    a.stampScale = 1;
    a.stampTurn = 0;
    a.stamp = px.DoodleKind.cSpiral;
  });
  tap(38, 44);
  e.setArt((a) => a.stamp = px.DoodleKind.xMark);
  tap(58, 44);
  pen(redD);
  e.setArt((a) {
    a.echo = false;
    a.stamp = px.DoodleKind.freckles;
    a.stampScale = 1;
  });
  tap(48, 52);
  e.setArt((a) {
    a.stamp = px.DoodleKind.dottedLine;
    a.stampScale = 2;
  });
  pen(ink);
  tap(48, 62);

  // 6. Drips from the chin line and the brim.
  e
    ..setTool(Tool.drips)
    ..setArt((a) {
      a.dripCount = 3;
      a.dripLength = 16;
      a.dripThick = 3;
    });
  pen(ink);
  drag([(34, 69), (60, 68)]);
  e.setArt((a) {
    a.dripCount = 2;
    a.dripLength = 9;
  });
  tap(80, 30);

  // 7. Puffy teal loops all round the edge, a white shine.
  e
    ..setTool(Tool.puffy)
    ..setArt((a) {
      a.puffyLoop = 5;
      a.puffyTube = 3;
      a.puffyShine = 1;
    });
  pen(teal);
  // Counter-clockwise, so the loops bulge outwards.
  drag([(88, 11), (60, 11), (30, 11), (8, 11)]);
  drag([(11, 8), (11, 30), (11, 60), (11, 88)]);
  drag([(8, 85), (30, 85), (60, 85), (88, 85)]);
  drag([(85, 88), (85, 60), (85, 30), (85, 8)]);

  e
    ..art.reset()
    ..setTool(Tool.splatter)
    ..setPrimary(ink)
    ..secondary = yellow;
  return e;
}
