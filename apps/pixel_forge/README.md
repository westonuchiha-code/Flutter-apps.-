# Pixel Forge

Windows, Android, Linux. Built on `app_shell` and `pixel_kit`.

Pass 1 (this build): pixel editor for touch and desktop.
- One finger draws; two fingers pan and zoom (and cancel the stroke they
  interrupted). Mouse: wheel zooms, right/middle drag pans.
- Tools: pencil, eraser (1–8 px), line, rectangle, ellipse (outline or
  filled), fill (area or every pixel of a colour), colour picker, select
  (move, flip, rotate, copy, paste, delete). Mirror drawing left-right and
  up-down. Undo/redo.
- Layers: add, duplicate, merge down, delete, hide, opacity, rename, reorder.
- Palettes: classic machines, colours of this sprite, add colours, snap the
  sprite to the palette, save/load palettes in the Asset Locker.
- Sprites save to the Asset Locker (editable format plus a preview); open
  Pixel Forge sprites or any picture; export PNG ×1–×16.
- Keys: B E L U O G I M tools, X swap colours, [ ] brush size,
  Ctrl+Z/Y/C/V/A/S, Del, Esc.

Pass 2:
- Animation: frames (copy or blank), per-frame timing, move/delete, onion
  skin (previous red, next blue), looping preview.
- Tile maps: cut the sprite into 8/16/32 px tiles (duplicates merged), paint,
  erase, fill and pick on a map, resize, re-cut tiles after editing; maps
  save to the Asset Locker (Maps); export PNG.
- Palettes from a photo (camera on Android) or any picture: 2–32 colours.
- Add a picture as a layer: shrunk to fit, optionally snapped to the palette
  with ordered dithering.
- Export sprite sheets (PNG) and animated GIFs with exact colours.

Brush art (the owner's painting style: bold wobbly outlines with an offset
coloured echo line, flat colour with dry-brush hatching and crayon grain,
doodle symbols). Pixel-perfect (no anti-aliasing, palette colours only),
and every stroke gets its own seed so no two look identical. All of them
work on the current layer, inside the selection, with mirror drawing, and
undo/redo as one step per stroke. Keys: P K H C S.
- **Brush** (P): thick variable-width stroke with a hand wobble, tapered
  ends and dry-brush edges; optional **echo line** (a thinner second line
  beside it, underneath, in the second colour).
- **Echo line** (K): tap an existing line to copy it beside itself in the
  second colour (under the art); tap empty paper to echo everything on the
  layer or in the selection.
- **Dry-brush hatch** (H): drag to hatch an area (angle, density,
  roughness, line width); "Hatch the selection" fills the selection.
- **Crayon** (C): speckled crayon-rubbing grain (density, grain), drag or
  "Crayon the selection". "Only on coloured pixels" keeps hatch/crayon on
  existing colour.
- **Doodle stamps** (S): star, circled X, triangle, squiggle, loops, dots,
  dashes, zigzag, crown; whole-pixel size, turned 0/90/180/270 (or random),
  a looseness slider, optional echo. Drag to place, release to stamp.
- Second round (from the newer paintings; keys Q D W Z N F):
  - **Splatter** (Q): blob with tendrils, drops and fine specks; size,
    specks, current colour or a random mix of 2-4 palette colours you tick.
  - **Drips** (D): tap = a little pool with drips; drag along the underside
    of a stroke to hang drips (count, length, width, rounded bead). The
    Brush also has a **Drips** switch.
  - **Watercolour wash** (W): blotchy wash over a drag or "Fill the
    selection": ragged edges, darker pooled rim, blooms, mottled two-tone
    from the colour's darker/lighter palette neighbours (ordered or noise
    dither); "Paper only" or over colour (dark ink shows through).
  - **Ink scribble** (Z): thin pen lines back and forth or in loops over an
    area (direction, density); "Only on coloured pixels" shades a shape.
  - **Palette knife** (N): flat slab with scraped streaks (the colour below
    shows) and a ragged end.
  - **Puffy paint** (F): raised loopy line, highlight on top, shadow below.
  - **Second echo** for Brush and stamps (own offset and colour); new
    stamps: C spiral, X, dotted line, freckles.
- Settings: a side panel on wide windows; the Settings button opens a
  sheet on phones. On a short landscape screen (Retroid Pocket Classic,
  a phone on its side) the tools go down the left in two columns and the
  colours on the right so the canvas keeps the height.
- Screenshots: `tool/art_shot_test.dart --dart-define=OUT=<folder>`
  (desktop 1920x1080, Retroid 450x390 dp, phone 390x844) paints a sample
  face with the new tools; `tool/brush2_shot_test.dart` paints the 96x96
  piece in `tool/brush2_piece.dart` with the second round at the same sizes.
