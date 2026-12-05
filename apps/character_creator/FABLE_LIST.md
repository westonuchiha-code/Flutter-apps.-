# Art list for Fable (Character Creator and moves)

The owner's call: Fable does the art. This is everything waiting, in the
owner's order, with where each lives and how to check it. Read
`TODO.md` (repo root) too; numbers below match it. Send the owner a
before/after picture or GIF for each one, and wait for their OK before
building on a new look.

How to look at things:
- Creator screenshots: `cd apps/character_creator && flutter test
  tool/shot_test.dart --dart-define=OUT=<dir> --dart-define=ONLY=<shot>`
- Character approval sheets: `apps/puppet_stage/tool/character_sheet_test.dart`
  (FACES=true adds face sheets), `wardrobe_sheet_test.dart`,
  `shoe_sheet_test.dart`, `base_set_sheet_test.dart`.
- Moves as GIFs and contact sheets: `apps/puppet_stage/tool/juno_clips_test.dart`
  (add a `ClipSpec` with `cycle: 16` for one step; `yaw: 1.5708` for the side).

## 5. Clipping in the dance moves

Shirt through pants at the waist, and baggy pants through shoes at the
ankles, during the dances.
- Make a sheet of the worst clothes and moves first, then before/after.
- Code: `packages/character_kit/lib/src/facet/wardrobe/` (hems, flare,
  cuffs), `fit.dart` (seat under a top's hem), `layer.dart` (hem over the
  seat), skin weights in `body.dart`.
- Not perfect, just less jarring (owner).

## 6. Body sliders: the shapes

The body type becomes a starting shape with sliders for torso, arms,
hands, legs, feet, head, neck and hips. Fable designs what each slider
does to the shape and its limits. Opus can do the slider plumbing (the
rows, saving) once the shapes are agreed.
- Code: `packages/character_kit/lib/src/facet/body.dart`, `spec.dart`.

## 7. Colours: up to 16 per piece of clothing

Authentic PS1: at most 16 colours per piece. More and better swatches
to choose from.
- Swatches: `apps/character_creator/lib/src/catalog.dart` (`clothSwatches`),
  blush in `tabs.dart` (`_blushSwatches`).
- Be creative with colour (owner's rule): bold pairings, era palettes,
  at most one faithful colourway.

## 8. Leg shading with shorts

Shading taken from each skin tone, softer, no hard band under the shorts.
Make a sheet of every skin tone with shorts.
- Code: `packages/character_kit/lib/src/facet/paint.dart`, `_legSkin`
  (bare legs: inside shade, front light, knee, calf), and the `LegStyle`
  cases for shorts (`shortsAndSlouchSocks`, `longShorts`).

## 9. Option builder (moved to Fable by the owner)

A test that builds characters by pressing the controller like the owner
does and flags options that don't visibly change the model.
- `apps/character_creator/test/cast/cast_harness.dart`,
  `tool/built_cast_fast_test.dart` (2 characters: passes as of
  2026-12-05, every press showed), `tool/build_cast_test.dart` (the full
  cast). The older run's summary is on branch `wt-options-wip`
  (`exports/built_cast/summary.md`); many of its flags were from an older
  build.

## 11. Improve the early, basic Puppet Stage moves

Ideally from motion capture of reference videos; our own tools only
(`apps/puppet_stage/tool/MOCAP.md`). Moves: `apps/puppet_stage/lib/src/moves.dart`
(copied into `apps/character_creator/lib/src/moves/`; keep both in step).

## 12. Dance 2 (was Roger Rabbit): the step itself

The one-frame tracker slip is fixed. Left: the feet pass very close over
each other, and the planted foot slides (about 0.7 m/s in
`juno_clips_test`'s report). Re-running the mocap tool needs the
tracking data, which is on the owner's PC (not in this repo).

## 12b. New and improved dance steps

From the owner's video "Hip-Hop Middle School Dictionary" (YouTube
YKZaTupQC0w). Reference only: never commit it. Steps are named Dance 1,
Dance 2, ... (several versions of one dance are fine), and steps that
lead into each other can be chained into our own dances.

More reference videos from the owner (2026-12-05; reference only, never
committed; the uploads don't last, so find them again by YouTube id):
- **"Bad Apple!!" dance** (YouTube `_rXJjhA1bvM`, 240p): one long dance,
  not cut up and not labelled. Goal: find sections that loop well and
  turn each into a step. It doesn't have to be the whole dance exactly,
  as long as it looks good.
- **"The Melancholy of Haruhi Suzumiya" ending dance** (YouTube
  `A9yyX1bb3lw`, 360p). Mix and match its moves with our other dances
  into steps of our own that nod to the show a little. Only the moves:
  no characters, names or logos from the show.
- **"How a Mocap Actress Plays Characters in Different Styles"** (YouTube
  `G9qzPEviH5g`, 1080p): inspiration for movement. Not these exact
  moves: our own versions, reimagined for our skeleton, of the ones that
  would suit PS1 characters.
- Also the first two dance references (2026-12-02): "15 Old School Hip Hop
  Dance Steps With Names" (YouTube `82L37zmXjU4`) and "Hip-Hop Old School
  Dictionary" (YouTube `RxHj0QMXYL4`).

## Eyelashes (owner, 2026-12-05)

The owner wants all the eyelashes redone: none of them read well yet.
If they can't be made to look good at this size, remove the lash option
(style and colour). Code: `packages/character_kit/lib/src/facet/lashes.dart`
(the lash styles) and the eyes' own lashes in `face_parts.dart` / `face.dart`
(look for `ownLashes`). Lash colour now reaches both (2026-12-05).

## 17. Art to add

Gloves, elf ears, tunic, armour, vest, more bodies, scooters and bikes.
