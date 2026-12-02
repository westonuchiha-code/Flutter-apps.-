# Tee prints

Our own graphic tee prints and jersey crests, drawn as pixel art with
`packages/pixel_kit` (Pixel Forge's engine) for the low-poly characters'
tees and jerseys (see `packages/character_kit/WARDROBE_CATALOG.md`, "Print
styles"). Originals only: invented words, our own characters, no brands.

    dart run tool/prints/bin/make_prints.dart --out <dir>      # everything
    dart run tool/prints/bin/make_prints.dart --out <dir> oops  # one print
    cd tool/prints && dart test
    dart run tool/prints/bin/make_print_data.dart              # into the wardrobe

Per print `<id>` it writes `<id>.pixel_sprite.json` + `<id>.png` (PS1 size:
32x32 chest, 40x24 back) and `<id>_clean.*` (4x, the same design with more
detail), `prints.json` (palette, per-colour role, best cloth, notes) and
`prints_sheet.png` (every print at 1:1 and 4x, the clean version, mock tees
in white / washed black / cream). Open the `.pixel_sprite.json` files in
Pixel Forge to edit them.

* PS1 versions use at most 16 colours (a 4-bit CLUT); the tests check it,
  and that every pixel is in the declared palette. Clean versions stay under
  64 colours.
* Palette roles: `ink` fixed colour; `contrast` its own colour on dark cloth and a dark ink on pale cloth; `cloth` the garment colour shows through
  (knock-out); `cloth_dark` / `cloth_light` the garment colour darker /
  lighter. `sheet.dart`'s `clothMapper` applies them.
* A design is a `PrintDesign` (`lib/src/designs/*.dart`): a palette plus one
  `draw(Pen)` used at both resolutions (1 design unit = 1 PS1 texel; the
  clean version has 4 pixels per unit and branches on `p.hi` for extra
  detail). `Pen` (`lib/src/pen.dart`) has shapes (ellipse, poly, capsule...),
  dither / hard-ramp shading, real halftone dots, hatching, outline, drop
  shadow, distress, 3x5, 4x7 and 5x7 pixel text (`font.dart`; the 4x7 `font4` is the one
  that still reads at PS1 size, and the characters' jersey names use the
  same letters).

`make_print_data.dart` writes
`packages/character_kit/lib/src/facet/wardrobe/print_data.g.dart`: every
print at both sizes as palette indices with each colour's role. Run it after
changing or adding a design; the characters' tees wear them as print panels
(`print_panel.dart`: `CharacterDesign.print` / `.backPrint`).
