# Creator UI notes (owner's references, 2026-12-03)

The owner's reference screens (described only; never copy their art or names):
Mii editors (Wii, 3DS, Switch), a golf game's character menu, Hero Forge,
a PS2-era sci-fi online RPG, a PS2 sci-fi shooter and a toon face maker. What
to take from them for the Character Creator:

- **Face parts are placed, not just picked.** Eyes, brows, nose, mouth, beard,
  glasses and piercings get Types / Position / Colour sub-tabs: move up-down,
  spacing in-out, rotate, size (Mii arrow buttons or sliders), with a reset.
- **An icon row of categories** across the top (face shape, hair, brows, eyes,
  nose, mouth, beard, glasses, clothes...), switched with L/R shoulder
  buttons; sub-tabs within a category switched with L2/R2 or a second row.
- **Big part tiles in a grid**, with page counts (1/3) and arrows, a check
  mark on the chosen one, and a colour row under the tiles.
- **A button legend bar** along the bottom (Select / Back / Rotate / Zoom /
  Confirm) that matches the controller, as consoles do.
- **Camera**: right stick rotates, triggers zoom, "toggle zoom" to the face.
- **Proportions sliders** (head size, height, build), and an "Auto" / random
  button.
- **A pose picker** (a grid of the character in poses) for the saved portrait
  and thumbnails; Hero Forge-style stage with a pose and a backdrop.
- **A name step** and a final "OK" review screen.
- Keep our own PS1/Dreamcast look (see the earlier creator UI references);
  these are about layout and flow.

## Must work in both settings (owner's rule)
- **TV / console:** the whole app works with a controller alone, from across
  the room: everything reachable with d-pad/stick + A/B/X/Y, L/R and
  triggers; a clear focus highlight; text big enough on a TV; the button
  legend shows the pad's own glyphs; no hover-only or mouse-only actions.
- **Phone (Android, touch):** everything works with touch alone: big tap
  targets (≥ 48 dp), swipe/drag to rotate the model, pinch to zoom, no
  controller-only actions; portrait and landscape, and the Retroid
  (~450×390 dp). When a pad is in use, show pad hints; when touch is used,
  hide them.
