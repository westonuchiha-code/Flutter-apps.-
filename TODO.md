# To-do list (the owner's, kept up to date)

Last updated 2026-12-06.

## The team (owner, 2026-12-06): spend tokens where they count

- **Fable**: art and art direction only (looks, how moves feel, new
  models), plus very hard bugs in small pieces. Short exact briefs; stops
  when done. Fable is scarce: use it sparingly.
- **Opus**: most coding (features, UI, tools, mocap cleanup, merges).
- **Sonnet**: running tests and fixing simple failures, picture sheets,
  GIFs and screenshots, small edits with exact instructions.
- **Haiku**: the simplest jobs (run a command and report, resize pictures,
  clean up disk, check whether a build is ready).
- **Main session**: listens to the owner, plans, briefs agents, relays
  results; no heavy work.
Model and texture work: Opus first when it can do it well; check its
pictures against what we already have, and hand small pieces to Fable
when it doesn't look as good or gets out of hand.
Art jobs: Sonnet builds the picture tool, Fable makes the art, Sonnet runs
the tests and pushes. The owner approves a short plan before anything
starts; new notes go onto this list.

**Owner's rule: Fable does all the art** (Opus isn't good at it); details for each in
`apps/character_creator/FABLE_LIST.md`. Items marked
**[FABLE]** wait for Fable; other models do only the unmarked items.

## Character Creator

1. ✅ (2026-12-05, plan in `apps/character_creator/UI_PLAN.md`, waiting for
   the owner's go) **Research controller-only UIs first**: console character creators, console
   dashboards, TV apps (menus, focus, page switching, button prompts, text size
   for TVs). Bring the owner a short summary and a plan before changing
   anything.
2. ✅ part (2026-12-06: built, see "What was built" in
   `apps/character_creator/UI_PLAN.md`; waiting for the owner's notes from
   the TV) **UI overhaul**: every button big, legible, in a readable font and
   reachable with the controller. Move most of the many small on-screen
   buttons into menus you flip through. No hint helpers or glowing pointers:
   fix the layout itself.
3. ✅ part (2026-12-05: Select / View switches it; Help moved to the menu
   ("Controls") and the H key) **PS1 / Clean switch** easy to use with the controller, as part of the
   overhaul. The PS1 look doesn't hold up on the owner's 4K TV.
4. ✅ (2026-12-05) **Randomise**: the kid body comes up about a fifth as often as each adult
   body. Keep the kid option.
5. **Clipping in the dance moves** (not perfect, just less jarring). Sheet of
   the worst clothes and moves first, then a before/after.
   - Waist (shirt vs pants) and ankles (baggy pants vs shoes).
   - Ankles: first pass done (2026-12-06): hems lie over the shoe and follow
     the foot, drawn over it (`facet/ankle.dart`, `tool/ankle_sheet_test.dart`).
     Left: tucked-in legs (joggers, skinny jeans in boots) and flares over
     platforms in the deepest bends.
   - Not art: skin weights (hem bends with the pants or the shin), draw order
     (depth bias). [FABLE]: reshaping hems, overlap, flare, cuffs.
6. **Body sliders**: the body type becomes a starting shape, with sliders for
   every part (torso, arms, hands, legs, feet, head, neck, hips). Slider
   plumbing is not art; the body shapes are [FABLE].
7. ~~Colours: up to 16 per piece~~ dropped (owner, 2026-12-06: not needed).
8. [FABLE] **Leg shading with shorts**: shading taken from each skin tone,
   softer, no hard band under the shorts. Sheet of every skin tone.
9. [FABLE] (owner, 2026-12-05) **Option builder run**: finish the input-driven test that builds many
   different characters and flags options that don't visibly work. Its work
   is on branch `wt-options-wip`; the fixes so far are shipped.
10. **NVIDIA crash**: the PC session runs the self-test on the owner's PC to
    check the randomise fix (build ca2e14f). It needs the owner's OK to use
    the PC, and a yes/no on installing WinDbg.

9a. [FABLE] Eyelashes: redo them all, or remove the option if they can't
    look good (FABLE_LIST.md).
9b. **Undo**: the first change can't be undone until a second change is
    made (owner, 2026-12-05). Seen on the PC with a controller. Every path
    tried in tests (d-pad, grids, colours, shuffle, Undo button, Start menu)
    undoes the first change, so it's in the PC's controller input; look
    there next.
    (2026-12-06) Likely the same cause as Y shuffling: one Wii U Pro seen
    twice by SDL (by position and, through an Xbox-style driver, by its
    letters), so A also pressed B. pad_input now ignores the echo pad;
    check again on the PC.
9c. ✅ (2026-12-06) **Shirts change under a jacket**: a cropped top got
    longer under an open jacket. The crop tops' painter found its hem from
    the torso rings, which are moved to the jacket's heights under it; the
    spec now carries the top's own hem (`FacetSpec.topHemY`). Test:
    packages/character_kit/test/crop_under_jacket_test.dart.
9d. ✅ part (2026-12-05: the 3D preview is capped at 60 fps on Android,
    half the drawing on 90/120 Hz phones; Windows unchanged) **Android battery**: look for easy savings (background work, frame
    rate when idle) without losing quality. Android only: nothing that
    changes Windows. Not a big priority.

## Animations

11. [FABLE] ✅ part (2026-12-06: all basic moves re-timed, walk/run/16 leg moves rebuilt, floor test; waiting for the owner's notes) Redo all the early, basic Puppet Stage moves (ideally from motion
    capture of reference videos; our own tools only). Owner: "they're all
    very robotic and I want them to be more fluid like a real human".
12. ✅ part (2026-12-05) Dance 2's glitchy legs (the old Roger Rabbit step):
    the one-frame tracker slip (both legs jerking) is smoothed out. What's
    left is the step's motion itself: the feet pass close over each other
    and the planted foot slides (about 0.7 m/s); reworking it is [FABLE],
    together with 12b. The original tracking data isn't in this repo, so
    re-running the mocap tool needs the PC.
12a. ✅ (2026-12-05) **Rename the dance moves "Dance 1, Dance 2, …"** instead of real-world
     names (the mocap isn't exact; numbers are easier to refine and talk
     about, and allow several versions of one dance and our own chained
     dances). Not art.
12b. [FABLE] ✅ part (2026-12-06: Dances 21-75 + 5 reactions, waiting for the owner's notes) New and improved dance steps from the owner's reference video
     "Hip-Hop Middle School Dictionary" (YouTube YKZaTupQC0w). Reference
     only: never commit the video. Steps that lead into each other can be
     chained into our own dances.
     More references (2026-12-05): "Bad Apple!!" dance (YouTube
     _rXJjhA1bvM: loopable sections) and the Haruhi Suzumiya dance (YouTube
     A9yyX1bb3lw: mix its moves with ours). Details in FABLE_LIST.md.

## Creator suite (owner, 2026-12-06)

The Character Creator is the main app of a suite of creators, switched from
the Start menu, for making games in this style (JRPG, action RPG, skating,
visual novel, platformer, racing, sandbox). Each creator its own package,
all saving to the Asset Locker.
- Ride Creator (skateboards; scooters later; cars may get their own).
- Weapon Creator: done (Start menu; Gear page holds sword + shield).
  Left: in the idle pose the shield hangs edge-on behind the raised left
  arm; the long sword looks very thin on the Retroid turntable.
- Later ideas: a monster/creature creator with its own skeletons and
  animations, special item creators for a game (e.g. a yo-yo creator).

## Clear plastic and glass everywhere (owner, 2026-12-06)

The owner loves the Ride Creator's transparent plastics. Use the same idea
across the game:
- Weapons: glass / clear-plastic swords and shields, or clear parts (a
  glass blade, a clear guard, a see-through shield face).
- Clothes: e.g. a clear plastic jacket you can see the clothes through, and
  the plastic's tint changes the colour of what's under it (a trick of
  light: multiply the tint over what's behind). Not armour (you couldn't
  see under it), but most other pieces.
- Accessories: clear or tinted lenses for glasses, and glass / clear
  plastic jewellery.
- Engine side: see-through surfaces are sorted triangles with no depth
  buffer, so a clear layer has to be drawn after what's under it.

## Hair fixes after the gap fix (owner, 2026-12-06)

- [FABLE] Afro: the pattern reads like a turtle shell; find a better way
  to do that style.
- [FABLE] Leftovers from the gap fix: stepped blocks is open underneath
  (you can look up into it); pompadour shows the cap under its roll; in
  blunt bob, hime cut, mane80s, wavy mane, shaggy surfer and victory rolls
  a piece by the face starts slightly below the hairline.
- Cornrows: the braids hanging off the back don't match the cornrows
  drawn on the head.

## JRPG turn-based moves (owner, 2026-12-06; before the action/combat moves)

Mostly by mixing and matching moves we already have, new where needed.
- Battle: battle idle (a few, turn-based style), basic attack, magic
  attack, special attack, summoning, defensive magic, healing, throwing an
  item, getting hit, guard, victory pose.
- Down: knocked out / fainted, a "dead" version, getting back up (revive).
- Limit breaks: use dance moves (they already work).
- World life (3D Final Fantasy / Dragon Quest feel): talk (gestures, nod,
  shrug), look around, inspect, open a chest, pick up, sit, lean, wave,
  surprised, cheer, sad, sleep.
Moves are Fable work (Opus doesn't do them well); on hold with the dances.

## Clothes fixes (owner, 2026-12-06)

- Thumbs: in a lot of moves the thumb points the wrong way, so the arm
  looks broken. Owner's fix: remove the thumb from the hands (it's barely
  noticeable anyway). Keep the closed fist for weapons working.
- Hands: both sides are painted like the back of the hand; the palm side
  should look like a palm (lighter, softer shading, no knuckles/nails).
- Shirt + jacket: odd clipping at the neck with certain combinations.
  Find which pairs (a sheet of every top under every open jacket, neck
  close-up) and fix the collar/neckline layering.

## Dance backlog (on hold, owner 2026-12-06)

Left from the owner's notes; Fable only (Opus doesn't do moves well).
- Dance 25: retake from about 124-128 s of video3 (side-on, one shot);
  drop it if that isn't better.
- Dances 69/70: the hip sway the owner sent that video for is missing.
- Dance 44: no shoulder or upper-arm movement; check 45 and 46 too.
- Dances 57/58 (the fast hopping): cartoony versions beside the originals.
- Dance 64: slower spin, with a hop as they turn.
- Dance 68: smoother, more cartoony.
- Dance 59: exaggerates and the right arm flips; tone it down, or drop it.
- Flips the scan still finds: 44 (elbow), 59, 64, 68.
- Loop seams: cabbagePatch and breakCross still jolt in the hips.
- New moves from the tracked videos (catalogs in
  apps/puppet_stage/tool/mocap/NOTES_punches.md, NOTES_parkour.md,
  NOTES_sword.md): real punches, defence, hit reactions, the heavy
  knockdown (video14 1.0-4.5 s), wall run, vaults, sword moves.

## Other apps

13. **Waveform Painter and Ambience Machine** close on their own (while
    drawing; while using the menus). Every app now reports Android's reason
    and trace: wait for the next report, then fix the cause.
14. **Save Manager**: Switch, Switch 2 and Xbox 360 saves as folders (the PC
    session does this; the owner has a Switch 2 emulator), then the same in
    the Android save_kit / XMB, then PC game saves.

## Later

15. ✅ part (2026-12-05: written in `apps/character_creator/EXPORTS.md`,
    checked by a test; the attach points and the design inside the .glb are
    proposed there, waiting for the owner's OK) Exports for games: one written standard for what an export contains,
    plus attach points (hand grip for weapons, seats for rides).
16. Weapons and vehicle creator, plus a small test yard to try things out.
    (owner, 2026-12-06) A suite of separate creator apps sharing the Asset
    Locker: Character Creator (people + rides), an Item Creator (swords,
    shields, bats, mics, bags; slots/colourways like ride_kit), cars later.
    Start with a basic sword and shield to hold plus game-action move groups
    in the Moves page: Combat (real punches from the owner's videos, kicks,
    block, dodge, hit reactions, heavy knockdown), Sword (ready, 3-hit combo,
    block, parry), Shield (block, bash, walk guarded), Skate (push, ollie,
    kickflip, grind, bail). Each move says what it holds.
    Unique weapons with their own moves (owner, 2026-12-06): first a giant
    fork and a giant spoon (the owner's photo of big wooden wall-hanging
    ones only showed the idea: no tiki carving or wood decoration). Style
    them like a Dreamcast-era JRPG weapon to match the Character Creator:
    a proper weapon with a grip, guard and bold shapes and colours. They borrow the sword and spear moves (cuts, thrusts,
    blocks) and get some unique ones of their own (scoop, twirl, fork jab).
17. Not now (owner, 2026-12-06): gloves, tunic, armour, vest (more clothes
    aren't needed yet), scooters and bikes. No elf ears.
18. itch.io: remove the parody tees before the Character Creator goes up;
    fix Waveform Painter's crash before it goes up.
19. Triage the owner's photo-model repo for Dreamcast-style conversion.
20. Room Creator and Building Creator.
21. Clean the Claude stamps out of old commit history (planned cleanup).
22. **Movie/cutscene maker** (a separate project, last on the list; Saturday
    or Sunday at the earliest): a full program for building environments and
    cutscenes and making short movies, even stop-motion style (build a room,
    put characters in it, pose and shoot). It takes every model the Character
    Creator makes: the Creator makes the assets, this tool puts them
    together. Start from what exists: Puppet Stage (sets, camera shots,
    stop-motion posing, music → MP4, Creator people from the Locker), its
    music video pipeline, and Rat-Quest's cutscene maker (another repo:
    read-only, copy what's useful). Pitch the plan to the owner first.
