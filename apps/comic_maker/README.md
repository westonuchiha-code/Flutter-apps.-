# Pixel Comic Maker

Windows, Android, Linux. Built on `app_shell`, `pixel_kit` and `video_kit`.

Pixel art comics, page by page, from things made in the other apps.

## Pages and panels
- Page sizes (pixels): comic page S/M/L (192×288, 256×384, 320×480),
  square (256, 384) and strips (512×144, 640×180). Export enlarges by a whole
  number (×1–×8), so pixels stay square and sharp.
- 11 layouts with 1–6 panels: 1 panel, 2 rows, 2 columns, 3 rows, 1 + 2,
  2 + 1, 2 × 2, 4-panel strip (along the long side), 2 + 3, 2 × 3,
  Classic 6. Drag the handles on the gutters to resize panels; "Even out"
  resets them. Changing layout keeps panel contents in reading order.
- Gutter width (also the page margin) and colour; panel border width and
  colour. Borders are drawn inside the panels, so gutters stay one plain
  colour.
- Pages: add, duplicate, delete, reorder.

## In a panel
- Background: a plain colour, a picture (built-in or from the Asset Locker:
  Pictures, or a sprite's first frame) or a tile map from Pixel Forge
  (Maps), with whole-number zoom, repeat, and dragging to place it.
- Sprites from the Asset Locker (Pixel Forge sprites with all their frames,
  or pictures): move, flip, whole-number size, pick the animation frame,
  bring forward / send back, duplicate, delete. Everything is clipped to
  its panel.
- Lettering: speech balloons and thought balloons (drag the dot to aim the
  tail or the trail of bubbles), caption boxes, sound effects (bold letters
  with a thick outline). Two pixel fonts at sizes ×1–×6, word wrap width,
  colours for words, paper and outline. The words are yours: new lettering
  starts with its kind's name as placeholder text.
- Built-in placeholder art drawn in code (hero, robot, cat, cloud, hills,
  night town) so it works before the Locker has anything.

## Painting (brush art)
- Paint tab: paint straight onto a panel (a per-panel layer saved with the
  comic, over the art and under the lettering; undo/redo, Clear). Tools:
  pencil, eraser, and Pixel Forge's brush-art set from `pixel_kit`: wobbly
  thick brush with a coloured echo line, echo copier, dry-brush hatching,
  crayon grain and doodle stamps (star, circled X, triangle, squiggle, loops,
  dots, dashes, zigzag, crown, C spiral, X, dotted line, freckles), plus
  splatter, drips, watercolour wash, ink scribble, palette knife and puffy
  paint, and a second echo line. Settings come from `ArtSettings` in
  `pixel_kit`, shared with Pixel Forge. With a palette lock the swatches are
  the palette and every pixel is snapped to it.
- Painted borders (Page tab = whole page, Panel tab = Page / Straight /
  Painted per panel): wobbly brush borders inside the panel edge (thickness,
  wobble, dry edge, optional echo line in a second colour, Redraw). Gutters
  stay one plain colour.
- Painted lettering (Item tab): a brush outline (width, optional echo)
  for balloons, captions and sound effects, plus doodle stamps round a
  sound effect.
- Old comics open unchanged (the new keys are only written when used).
- `tool/brush_shot_test.dart` and `tool/brush2_shot_test.dart` make the
  screenshots (BRUSH_SHOTS=<folder>).

## Looks
- Palette lock: the whole page snapped to a palette (Game Boy, PICO-8, C64,
  NES… from `pixel_kit`, or one from the Locker), optionally dithered
  inside panels. Gutters and lettering are never dithered.
- Finishes: a `video_kit` machine or signal over each panel's art (Game Boy
  Camera, handheld LCD, ZX Spectrum, C64, Atari 2600, Teletext, artifact
  colour, NTSC, VHS, bad antenna, interlace, PXL-2000, JPEG blocks) with
  its knobs. Lettering and gutters go on top, crisp. The preview and the
  exports run them off the UI thread.

## Saving and exporting
- Autosaves after every change (app storage); undo/redo for everything.
- Save to / open from the Asset Locker (Other, kind `comic`, a JSON with
  the art it uses inside, so it opens anywhere).
- Export to the Locker or share / "Save as": this page (PNG), every page
  (PNGs to Pictures), a comic book `.cbz` (pages `001.png`, `002.png`… plus
  `ComicInfo.xml` with the title and reading direction), a GIF of the pages
  in turn, or a GIF of this page's panels one by one.
- Exported books suit the XMB Frontend's comic reader: plain gutters (a test
  runs a gutter panel finder like the reader's on every layout, with art,
  finishes and palette locks) and dark words on light balloons. The Page
  tab warns when a panel's plain background is too close to the gutter
  colour for that kind of reader.

## Controls
- Touch: tap to select a panel, sprite or lettering; drag to move; drag
  gutter handles; drag a balloon's dot to aim its tail.
- Keys: Ctrl+Z / Ctrl+Y (or Ctrl+Shift+Z) undo/redo, Delete/Backspace
  delete, arrows nudge 1 px (Shift: 8 px), Ctrl+D duplicate, Ctrl+S save to
  the Locker, Page Up/Down change page, Esc deselect.
- Layouts: desktop (page + side panel), Retroid Pocket Classic / phone
  landscape (page + narrow side panel), phone portrait (page above the
  controls). Orientation is never locked.

## Fonts
Pixelify Sans and DotGothic16, both SIL Open Font License 1.1 (licences in
`assets/fonts`, copied from `packages/pokeville`). Letters are sampled on
each font's own pixel grid into bitmaps, so lettering is exactly the
designer's pixels with no blur.

## Gaps
- No halftone/print or CRT finish: `video_kit` has neither (Chip Cam's CRT
  is a screen preview, not a picture effect).
- No free rotation of sprites (pixel art stays on its grid).

## Tests
`flutter test`: layout and gutter maths, project JSON round trip, undo,
`.cbz`/GIF contents, palette lock, balloon geometry, the gutter panel
finder, widgets (tap, keys, gutter drag, typing), and screenshots at
1920×1080, 450×390 (Retroid) and 390×844 into `build/shots/`.
