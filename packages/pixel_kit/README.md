# pixel_kit

Pure-Dart pixel art core (no Flutter) shared by the visual apps.

- `Sprite`: width × height, layers (name, visible, opacity) × frames (one
  ARGB cel per layer, duration). Flatten, merge, resize, JSON format
  (kind `pixel_sprite`).
- `Palette`: built-in machine palettes (Game Boy, PICO-8 style, C64, ZX
  Spectrum, CGA, NES, greys), nearest colour, JSON (kind `palette`) and GIMP
  `.gpl`.
- `Canvas`: brush, Bresenham lines, rectangles, pixel-centre ellipses, span
  flood fill (contiguous or global), mirror drawing, selection masks.
- Brush art (`brush_art.dart`; deterministic per seed, pixel-perfect, draws
  through `Canvas` so selection and mirror apply): `brushStroke` (variable
  width, wobble, tapered ends, dry-brush edges, optional echo line),
  `echoExisting`, `hatchArea` (`HatchStyle`), `crayonArea` (`CrayonStyle`),
  `dragArea`, `stampDoodle` (`DoodleKind`: star, circled X, triangle,
  squiggle, loops, dots, dashes, zigzag, crown; whole-pixel scale, quarter
  turns; also C spiral, X, dotted line, freckles). Ported from the album
  cover tool's brush helpers. Brush strokes and stamps take up to **two echo
  lines** (`echo2`), and brush strokes optional **drips** (`dripCoverage`).
- More brush art (`paint_art.dart`, the second round from the owner's newer
  paintings): `splatter` (blob + tendrils + drops + fine specks, one colour
  or a random mix), `dripsFrom`, `washArea` (`WashStyle`: ragged watercolour
  wash with pooled rims, blooms, two-tone mottling from palette neighbours,
  `paintTones`), `scribbleArea` (`ScribbleStyle`: pen scribble shading),
  `knifeStroke` (`KnifeStyle`: palette-knife slab, streaks, ragged end) and
  `puffyStroke` (`PuffyStyle`: raised loopy paint, highlight + shadow).
  `ArtSettings.stroke(..., palette:, snap:)` runs all of them (snap = a
  palette lock) and `controls(tool, palette:)` describes the panel
  (sliders, switches, chips, `ArtSwatches` colour pickers).
- `PixelPatch`: copy/flip/rotate/stamp selections. `Rect`.
- `spriteToPng`, `decodePicture` (via `package:image`).
- `medianCut` / `paletteFromPixels` (palettes from pictures),
  `reduceToPalette` (optional 4×4 ordered dither), `fitPicture`.
- `TileSet.cut` (de-duplicated tiles; tile 0 is empty), `TileMap` (paint,
  fill, render, JSON kind `tile_map` with the tiles embedded).
- `spriteSheet` / `spriteSheetPng`, `spriteToGif` (exact colours, per-frame
  timing, transparency).
