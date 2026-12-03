# Character Creator

Make characters with everything in `packages/character_kit` (the base set,
`package:character_kit/facet.dart`): body types and proportions, every face
part, hair, the wardrobe with its colourways, finishes, treatments and prints,
and one-tap outfits. Windows, Android and Linux. The characters go to the Asset
Locker (Presets, kind `character`, the `CharacterDesign` JSON) for the other
apps, and later for the music video maker.

## Using it

- **Top bar:** categories (Start, Body, Face, Hair, Clothes, Outfits). LB/RB or
  Q/E switch category; L2/R2 or `[` `]` switch page.
- **Pages:** a stepper (`‹ Hair: Bob ›`) for quick cycling, colour swatches one
  step away (plus a custom picker), then a grid of thumbnails of *your*
  character wearing each option. Pointing at an option (mouse or the
  controller's cursor) shows it on the big model before you choose it.
- **Preview:** each page moves the camera where it makes sense (eyes close up,
  the face at 3/4, the hair swinging round to show the back, the torso, the
  legs, the feet from low down). Drag to turn, pinch or scroll to zoom, right
  drag or two fingers to move up and down, A/D/W/S on the keyboard; the buttons
  on the right give full body, face, back and "reset to this page's view".
  PS1 or clean look (P / Select), dark or light backdrop.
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
- Controller (both modes, `lib/src/pad_core.dart`): d-pad or left stick moves
  the cursor (left/right adjust sliders and steppers), A chooses, B backs
  out, L1/R1 change category, Select the page, X shuffles, the right stick
  turns and tilts the model, L2/R2 zoom, R3 resets the view, L3 steps
  through the views, Start opens the menu (PS1/Clean and the backdrop are
  in it). Y is camera mode for pads without a right stick (the Retroid
  Pocket Classic): the d-pad turns the model until Y or B.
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
- `lib/src/tabs.dart`: categories and pages; `lib/src/home.dart`: layout
  (wide, Retroid, phone), keyboard; `lib/src/pad_core.dart`: the controller
  layout, input mode (pad / keys / touch), stick camera, legend and button
  symbols, shared by the character and ride screens. Android sends sticks
  and triggers from `MainActivity` (channel `character_creator/pad`).
- `lib/src/moves/`: Puppet Stage's human moves, copied (the creator only
  needs the player and the keys, not Puppet Stage's whole app).
- `lib/src/sfx.dart`: menu blips from chip_synth's Game Boy pulse.
- `lib/src/subject.dart`: the editor's generic "thing being edited".
- `tool/shot_test.dart`: screenshots at desktop, Retroid and phone sizes.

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
