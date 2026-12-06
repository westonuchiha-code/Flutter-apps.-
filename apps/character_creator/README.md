# Character Creator

Make characters with everything in `packages/character_kit` (the base set,
`package:character_kit/facet.dart`): body types and proportions, every face
part, hair, the wardrobe with its colourways, finishes, treatments and prints,
and one-tap outfits. Windows, Android and Linux. The characters go to the Asset
Locker (Presets, kind `character`, the `CharacterDesign` JSON) for the other
apps, and later for the music video maker.

## Using it

- **Top bar:** categories (Start, Body, Face, Hair, Clothes, Outfits, Extras,
  Jewels, Prints, Moves): LT/RT, Z/C or Page Up/Down flip them; under it the
  pages of the category: LB/RB or Q/E (`[` `]`). Both wrap round.
- **Pages** are console-style lists of rows (`lib/src/rows.dart`, drawn and
  driven by `lib/src/row_panel.dart`): up/down move the cursor (it stops at
  the ends and never leaves the list), left/right change the row's value on
  the spot (`Top ◀ Hoodie ▶ 4/31`, `Colour ◀ ■ Cobalt ▶`, sliders in steps,
  on/off rows), A opens a big grid of pictures of *your* character in each
  choice (or the swatches); the cursor in the grid shows each on the model,
  A picks, B goes back as it was. The swatch grid's first cell mixes a
  colour of your own with hue, colour and brightness rows (◀ ▶ again).
  Each page remembers its row and each grid its cell. Fingers tap a row's
  arrows (48 dp) and its value (the grid); a mouse and the arrow keys,
  Enter and Escape work too.
- **Height:** the whole-body shots are framed for the body type's height
  at the tallest the slider goes (`fullBodyReference` in `stage.dart`), so
  the Height slider really makes the character taller or shorter in the
  picture; slider changes don't move the camera. While the Height row has
  the cursor a ruler stands beside the character (`1.56 m · 5'1"`).
- **Body › Shape** has the five proportions (percent) and, under "Part by
  part", the ten `BodyTweaks` sliders (neck to feet, -10..+10, 0 = the
  body type's own). "Parts as measured" resets those, "As measured"
  everything. Shuffling the body (or everything) moves about half of them
  a little (at most ±3); the other tabs leave them be.
- **Each slot's own colours:** a colour row or colourway on the Top,
  Bottoms, Shoes or Socks page changes that slot alone. It is kept as
  `<slot>:<channel>` in the design's colours (`ColorScope` in character_kit;
  `withScopedColors` here), and each slot is painted from its own palette
  (`FacetSpec.inScope`), so the shorts' band no longer recolours the shoes
  and the socks no longer change the sole. Nothing is split until a row is
  used, so presets look exactly as before; outfits and randomise set the
  whole character again. `test/colour_scope_test.dart` changes every row of
  every part on Juno, Kei and Bo and checks only that slot's texture moves.
- **Triangle budget in the pickers:** every part that fits the body is
  offered. One that would go over the budget with the rest of the outfit is
  greyed out with a plain note ("Too bulky with this jacket", `blockedNote`
  in `catalog.dart`); left/right step over it, so a row never gets stuck,
  and A on it in the grid does nothing. Randomise retries until the design
  can be built (`shuffle`). `test/picker_test.dart` checks the counts, the
  round trip back to the original piece, and 500 randomise tries per kind.
  Parts most often over budget with random characters: big hats
  (`hat_slime`, `hat_squid`, `hat_drinking`, `hat_ufo`, `hat_cooking_pot`,
  `hat_horns_ram`) and layered necklaces (`neck_fine_five`,
  `neck_layered_trio`).
- **Preview:** each page moves the camera where it makes sense (eyes close up,
  the face at 3/4, the hair swinging round to show the back, the torso, the
  legs, the feet from low down). Drag to turn, pinch or scroll to zoom, right
  drag or two fingers to move up and down, A/D/W/S on the keyboard; the buttons
  on the right give full body, face, back and "reset to this page's view".
  PS1 or clean look (P, or the menu), 14 backdrops (Start, View, Backdrop: Dark, Light and twelve 90s ones).
- **Randomise** everything (the pink button, Shift+R) or the current category
  (Shuffle, R, X). Undo and redo (Ctrl+Z, Ctrl+Y).
- **Save** (Ctrl+S, Start → menu): to this device's list (Start → My
  characters) and the Asset Locker. Load from the Locker, export `.glb` (also
  kept in the Locker's Models) and a PNG.
- **My saves** (the folder button, Start → My saves; `lib/src/saves.dart`):
  the characters and rides saved on this device with the picture each was
  saved with; pick one to load it, or delete it. Saving under a name that
  is taken asks: replace, keep both (the next free number), or cancel.
  Rides export `.glb` too (`ride_kit`'s `exportRideGlb`, built off the UI
  thread; also kept in the Locker's Models).
- **Names with a controller** (`lib/src/text_entry.dart`, `askText`): an
  on-screen keyboard (d-pad moves, A types, X rubs out, Y space, Select
  changes case, Start done, B cancel), also for a sticker's word; a
  keyboard or a phone gets a text box. Start → Name opens it anywhere.
- Controller (both modes, `lib/src/pad_core.dart`): d-pad (or left stick)
  up/down = rows, left/right = change, A = all choices / choose, B = back
  (a grid, a dialog; on the list it does nothing harmful), X = shuffle the
  page, Y = camera mode (the d-pad turns the model and the triggers zoom,
  for pads without a right stick, like the Retroid Pocket Classic), LB/RB =
  pages, LT/RT = categories, left stick = zoom (up/down) and turn
  (left/right), right stick = turn and tilt, R3 = next shot
  (the page's own, closer, full body, face, back), L3 = back to the page's
  shot, Start = menu, Select = help (every button and what it does).
  Keyboard: arrows, Enter/Space, Escape, Q/E pages, Z/C categories, R
  shuffle, V next shot, Home the page's shot, M menu, H help. Dialogs and
  pages on top (the menu, saves, the keyboard, settings) take the pad
  through `PadScope`.
- The legend along the bottom shows the controller's own symbols (Xbox
  letters, PlayStation shapes), key caps for a keyboard, and hides while
  fingers are used. On small screens and under fingers everything to tap is
  at least 48 dp (`fingerUi`; tests check every page).

## Code

- `lib/src/catalog.dart`: design helpers (colours and their shades, repair
  after a change, randomising per tab).
- `lib/src/controller.dart`: the design, undo/redo, the hover preview.
- `lib/src/render.dart`: models built off the UI thread (`runInBackground`,
  shared by thumbnails and the preview), framings, the thumbnail cache.
- `lib/src/stage.dart`: the preview (turntable, rings, camera, moves).
- `lib/src/tabs.dart` (and `tabs_face/mood/wear/prints.dart`): categories
  and their pages as rows; `lib/src/home.dart`: layout
  (wide, Retroid, phone), keyboard; `lib/src/pad_core.dart`: the controller
  layout, input mode (pad / keys / touch), stick camera, legend and button
  symbols, shared by the character and ride screens. Only the d-pad
  moves through the rows: `main()` sets pad_input's `leftStickAsDpad =
  false` (Windows: SDL3, XInput, winmm; Linux). Android sends both sticks
  and the triggers from `MainActivity` (channel `character_creator/pad`)
  and keeps the left stick from becoming d-pad keys; a pad whose d-pad is
  a "hat" gets d-pad keys from it there.
- `lib/src/moves/`: Puppet Stage's human moves, copied (the creator only
  needs the player and the keys, not Puppet Stage's whole app).
- `lib/src/sfx.dart`: menu blips from chip_synth's Game Boy pulse.
- `lib/src/subject.dart`: the editor's generic "thing being edited".
- `tool/shot_test.dart`: screenshots on a TV (1280×720), the Retroid and a
  phone, driven with the controller (`--dart-define=OUT=build/shots`), and
  every page of the character and the ride on the TV and the Retroid
  (`--dart-define=ONLY=page_`).
- `test_pad/`: every page of the character and the ride driven by the pad
  alone (rows, values, grids, cells, B); `integration_test/chaos_test.dart`:
  the real app mashed with buttons, `outfits_test.dart`: every outfit picked
  fast, by right and from the grid (all run by `chaos.yml`).

## Rides and other items

**Built: the skateboard.** The title bar's switch (the menu's "Make a ride"
on small screens) goes to ride mode: the same screen over ride_kit's
registry. Everything of it is in `lib/src/rides/`:

- `ride_home.dart` (a `part` of home.dart, so it shares the title bar's and
  panels' widgets): `RideHome` and the `RideSession` that `CreatorHomeState`
  keeps, so switching modes keeps both designs, their undo, page and camera.
- `ride_tabs.dart`: categories and pages (Start, Deck, Graphic, Grip, Trucks,
  Wheels, Extras with add-ons and stickers, Colours). Choices and colours are
  listed from `RideKit` (a new graphic or sticker in the kit shows up by
  itself); only which slot goes on which page is laid out by hand, and a ride
  type without a layout gets a page per slot.
- `ride_controller.dart` (undo/redo, preview, `RideLibrary` = rides.json,
  Locker bytes), `ride_render.dart` (models and thumbnails off the UI thread,
  sticker pictures), `ride_stage.dart` (`RideCam` gliding between the kit's
  `RideShot`s, the preview), `ride_subject.dart` (`RideSubject`).
- Saved as an Asset Locker preset with `kind: ride`; "Load" takes a character
  or a ride and switches mode to suit.
- Not yet: `.glb` export of a ride, Locker pictures as stickers, a character
  standing on the ride (`RideAttach` has the feet), bike and motor scooter.

**Built: the Weapon Creator** (Start menu: Weapon Creator, beside the
Ride Creator), in `lib/src/weapons/`, the same way as the rides:
`weapon_home.dart` (a `part` of home.dart: `WeaponHome`, `WeaponSession`),
`weapon_tabs.dart` (Start: My weapons and every ready-made one; Type;
Colours), `weapon_controller.dart` (undo/redo, preview, `WeaponLibrary` =
weapons.json, Locker bytes), `weapon_render.dart` (models off the UI
thread, `WeaponDisplay` on the turntable, thumbnails), `weapon_stage.dart`
(`WeaponCam`, the turning preview). The weapons are character_kit's
(`weapons.dart`: short and long sword, round and kite shield, their
colourways), saved as Asset Locker presets of `kind: weapon`. The
character carries them from the Gear page (`tabs_gear.dart`): a sword in
the right hand (the figure is built with a fist), a shield on the left
arm, from the built-ins, the saves or the Locker; kept in the character's
design (`rightHand`, `leftArm`: old files load unchanged), and the moves
play with them on.

The design it was built to:

- **One editor, several subjects.** `EditSubject<D>` (in
  `lib/src/subject.dart`) is what the screens need from a thing being edited:
  its JSON `kind`, a starting design, `validate`, `repair`, `shuffle(area)`,
  JSON in and out, a model built off the UI thread and shown in the scene as a
  `SubjectView` (root node, named camera shots, idle animation). Its categories
  and pages are `Category`/`SubTab` lists like the character's, typed by the
  design. The title bar's switch picks Character or Rides (later more).
- **Ride designs** are `ItemDesign` (ride_kit's, exported by `lib/src/subject.dart`; kind `ride`
  in the Asset Locker): an item `type` (skateboard, bike, scooter) and per
  slot a **part** (shape/model), a **style** within it, a **material or
  finish**, **colours** by channel, placed **decals and stickers**
  (`ItemDecal`: the character's print system or a Locker picture, with
  position, size, turn, mirror) and optional **add-ons**, any number per add-on
  slot. Every slot and add-on has its own camera shot. A character design gets
  an optional ride (or held item) by Locker id, so a skater brings their own
  board into a game.
- **Parts live in a ride kit** beside character_kit (`packages/ride_kit`,
  built with engine3d and pixel_kit-painted pages, PS1 budget, clean look),
  registered by type and slot like `FacetParts`.
- **Skateboard** (owner: "as much as you can change"): board shape (popsicle,
  old-school fishtail, cruiser, longboard); deck graphic (print system), colour
  and wood (maple, bamboo, painted); grip tape (colour, pattern, cut-outs);
  trucks (metal, colour); wheels (size, colour, hardness look); bearings,
  risers, rails, stickers. Shots: deck top, graphic (underside), trucks,
  wheels, full board, ridden.
- **Bike** (BMX, cruiser, road, fixie): whole-frame colour and finish, decals;
  wheel colour; spokes (style, colour, spoke beads); tyres; handlebar tassels;
  grip rubber; seat material; pegs, pads, basket. Shots: frame side, front,
  wheels close, cockpit (bars, grips, tassels), seat, full.
- **Motor scooter** (80s/90s): paint job (one colour, two-tone, stripes,
  pinstripes, decals); seat material; several tyre styles; rear-view mirror
  shape and colour; windscreen; little accessories (top box, rack, stickers,
  flags, charms). Shots: side, front 3/4, rear, seat and rack, mirrors, full.
- **Shared with the character:** swatch rows and custom colours, colourways,
  finishes, the print grid, the thumbnail cache (a framing name instead of
  `Framing`), hover preview, undo/redo, randomise, Locker save/load, `.glb`.
- To do first: make `TabCtx`, `Opt`, `OptionGrid` and `CreatorController`
  generic over the design type (today they take `CharacterDesign`), and key the
  thumbnail cache by subject kind and framing name.
