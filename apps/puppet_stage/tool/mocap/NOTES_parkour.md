# Parkour references: catalog (2026-12-06)

Running, jumping, vaulting and the wall run, from two parkour videos, for
game movement on our characters. Catalog only: no moves are made yet.
Times are seconds into each video; every frame was tracked (`videoN/tracks/`,
see `../MOCAP.md`).

| Video | Reference (YouTube id) | Frames | Track rows | Rows with a pose | fps | Tracks kept |
|-------|------------------------|--------|------------|------------------|-----|-------------|
| video17 | Late for work Parkour Run (`uqOWoeJ7bpo`), 1280x720 | 4549 | 4549 | 4044 | 25 | `full` (2 poses) |
| video18 | 3rd person parkour run (`YvhOTBwU3sc`), 640x360, tracked at `--scale 2` | 1529 | 1529 | 722 (32-51 s is credits and black) | 29.97 | `full` (2 poses) |

video17 is a polished short film: one runner (grey jacket, striped tee,
white trainers) shot from many angles, with story scenes and close-ups in
between. video18 is a handheld follow-cam in a playground: goofier,
scrappier moves, good for **cartoony** versions.

How to read the columns: **Quality** good = whole body, steady, no
left/right flips; fair = whole body but small or a few flips; poor = cut
off, blurred or very small. **Feet**: pitch of the foot (heel to toe)
from the tracker's 3D landmarks at touchdown / middle / lift-off, in
degrees, + = toe up; contact time per step. The tracker's foot pitch has
a bias of about -10 to -20 degrees on a flat foot seen from the front
(the 3D foot leans toes-down), so read the change through the step, not
the absolute number. **Loop/chain**: how well it would become a looping
move or chain into others.

## video17

| Time | Move | Camera | Quality | Feet / contact | Loop / chain |
|------|------|--------|---------|----------------|--------------|
| 0-18.5 | story: office, alarm, getting ready, close-ups | | | | **skipped** |
| **19.3-20.6** | **climb up (mantle)** over a roof edge: hands on the edge, chest over, one knee up, stand | front, eye level | good (whole body after 19.5) | rear foot pushes off the wall | start from a hang; ends standing: chains into a run |
| **21.0-21.9** | **side (speed) vault** over a box: one hand down, legs swept sideways and level, land running | front, slightly low | good | lands on the far leg first | chains run -> vault -> run |
| 23.4-24.0 | run up to a roof vent | side, wide | fair (240 px tall) | | |
| 24.0-25.0 | vault over the vent (tucked) | side | fair | | |
| **25.0-25.6** | **dive vault (kong)** over a red box: body flat in the air, hands push off the box | side | fair (fast, 3 flips) | rear foot pitch -4 at take-off, toes push (-39 at lift-off) | the most "game" vault in the video |
| 26.6-28.2 | step onto a ledge, jump the gap | side/behind | fair | | |
| **28.4-29.4** | **landing roll** on the roof (shoulder roll across the back, up to a run) | side, wide | fair (small, 180 px, 8 flips while rolling) | | chains jump -> roll -> run |
| 29.4-33 | run along the roof edge | behind/side | fair | | run reference only |
| 33-44 | street run, the runner small; not reviewed frame by frame (tracker: 160-500 px, 5-9 flips a second) | | fair/poor | | |
| **44.6-46.1** | **drop from scaffolding** and **precision landing** in a deep crouch, both hands to the ground | front | good | both feet together, heels down at the bottom | drop -> crouch -> stand; ends in the 46.3 run |
| 46.3-47.6 | run and leap over a low wall | front | good | | |
| 47.6-48.5 | ramp run (from behind, small) | behind | fair | | |
| 48.5-50.6 | big gap jump off a wall, backlit: tuck in the air | low, from below | fair (silhouette) | | the arc only |
| 51-58 | close-ups, train station | | | | **skipped** |
| 58.0-59.3 | run toward the camera on a platform | front | fair | | |
| 59.3-61 | hand at the camera, blur | | poor | | **skipped** |
| 61.0-63.3 | runs up stairs, jumps the railing | side, far | fair (190 px) | | |
| 63.4-66.0 | drop off a wall and roll (close, blurred) | close | poor | | |
| **66.0-67.6** | **wall run-up + back flip** off a slanted glass wall: two steps up the wall, then flip back | low, front | fair (fast; 1.6 s) | first wall step at 67.2 s: foot pitched -36 -> -20 (planted flat on the slant) | the "run up a wall" move, second look |
| 67.6-69 | feet close-up landing | close | poor | | skipped |
| 69.3-70.3 | gap jump between ramp walls | side | fair | | |
| 73.3-75 | step vault onto a planter | front | fair | | |
| 76-78.5 | walks the top of a railing and jumps off | front | good | | balance walk |
| 80.0-80.7 | climbs onto a car bonnet | front | fair | | |
| 81-83 | vault over a car | front/side | fair (280 px) | | |
| **83.7-86.0** | **speed vault over a rail** and landing | side | good (330 px, feet visibility 0.8-0.9) | | chains run -> vault -> run |
| 86.5-88 | feet close-up | | | | skipped |
| 88-90.5 | runs up the stairs | front | fair | | |
| **90.5-91.8** | **wall climb**: runs at a brick wall, one foot up the wall, grabs the top, pulls up | front | good | foot placed flat on the wall | run -> wall step -> hang -> mantle |
| **93.4-95.0** | **run along a stepped wall top and jump down** | side, far | fair (200 px) but feet visibility 0.9 | contacts every 0.24-0.35 s; pitch -2 to -18 | |
| 95.0-97 | jumps between ledges | side | fair | | |
| 97-99.4 | runs at a vent box, vaults it | front | fair | | |
| 99.5-100.5 | leap off a ledge (low camera, silhouette) | low | fair | | |
| 100.5-103 | runs up the steps toward the building, jumps off with both arms up | front/side | good | | |
| **103.3-104.6** | **WALL RUN up a slanted concrete wall**: three running steps, then two steps on the wall itself | side, wide, steady | **good** (300 px, feet visibility 0.7-1.0) | approach steps 80 ms each, pitch -55 and -9; **on the wall: one foot plants 840 ms, pitch +3 at touch rising to +30** (the foot flat on the slope, the body leaning into it) | **the key take.** Chains: sprint -> wall run -> back flip -> landing |
| **104.6-105.6** | **back flip off the wall** (tucked, full turn) | side | good (5 flips while upside down: the tracker mixes left and right while inverted) | | |
| **105.6-106.4** | **landing in a crouch, one hand down, rising** | side | good | | |
| **106.4-109.2** | **sprint** toward the camera | front, steady | **good** (feet 0.8-0.9, 1-4 flips) | contacts 160-360 ms, steps every **0.36 s**; pitch -20 to -45 (toe-first strike seen from the front: a forefoot run) | **best run cycle**: 7 clean steps, loops with a seam over 2 steps |
| 109-112 | face close-ups | | | | skipped |
| 112-113 | runs into a shop (from behind) | behind | fair | | |
| 113.3-114 | jumps through the doors | side | fair | | |
| 114-118 | store: vault over a table, crouch (close, blurred) | close | poor | | skipped |
| 118-119.5 | slides on the stair banister | above | fair | | |
| 120.0-121.2 | runs down the stairs | front | fair | | stairs |
| 121.2-124 | vault over a sofa | side, small | fair | | |
| 124-127 | runs up the stairs (behind) | behind | fair | | |
| 127-130 | close-ups | | | | skipped |
| 130-131 | jumps a counter | | fair | | |
| 132-133.5 | talking | | | | skipped |
| 134-135 | dives over a glass rail in the atrium | from above | fair | | |
| 135-136 | runs down stairs | front | fair | | |
| **136.5-139** | **run through the store** toward the camera | front, then behind | good (450 px, feet 0.9) | steps every 0.31 s; pitch -14 -> -55 through a step | second run cycle |
| 139.4-140.4 | leaps over a table, knees up | side | good | | |
| 140.5-142 | run (behind) | behind | fair | | |
| 142-149 | walks with clothes over his arm (walk) | front | fair | | walk, story |
| 149-153 | foosball, close-ups | | | | **skipped** |
| 153.5-156.5 | jumps onto a display stand, runs through the shoe store | behind/side | fair | | |
| 157.5-158.6 | vaults over a counter | side | fair | | |
| 159-163.5 | close-ups, till | | | | **skipped** |
| 163.5-175.5 | stands outside: idle, turns around, opens his jacket | front, steady | **good** (feet 0.9-1.0, almost no jitter) | | idle / turn |
| **175.5-176.6** | **standing back flip** | front | good (2 flips) | | a one-shot flourish |
| 177-182 | changing room | | | | **skipped** |

## video18 (cartoony candidates)

Everything here is a candidate for **cartoony** versions: scrappy,
off-balance and a bit clumsy, which reads well when exaggerated. The
camera is handheld and follows the runners, so it shakes and tilts.

| Time | Move | Camera | Quality | Feet / contact | Loop / chain |
|------|------|--------|---------|----------------|--------------|
| 0-1.9 | red-shirt guy runs at the slide frame and hops up | front, far | fair (120-170 px) | | |
| 1.9-3.0 | red-shirt guy charges the camera, arms flung out | front, close | fair | | cartoony charge |
| **3.2-4.2** | **tumble**: the black-shirt guy goes head over heels on the turf | behind | fair (flips while rolling) | | **cartoony fall / roll** |
| 4.4-5.4 | climbs over the railing | close, behind | poor | | |
| **5.4-6.6** | **scramble over the slide tube**: belly on the tube, legs kicking | behind/side | fair | | cartoony climb-over |
| 6.6-7.4 | runs off | behind | fair | | |
| **7.4-9.8** | **run along the deck and jump onto a bench, then off** | side | **good** (feet 0.6-0.8) | steps every 0.55 s (a loping, bouncy run); pitch -25 to +2 | bouncy run, step-up |
| **9.8-11.6** | **vault over the bench, catch a foot and sprawl on the floor** | side, then close | fair | | **cartoony trip and fall** (the best gag take) |
| 11.6-12.6 | face close-up | | | | skipped |
| 12.6-14.4 | runs to the tile wall | behind | fair | contacts 230-270 ms, steps 0.35 s | |
| **14.4-15.4** | **jumps up onto the wall** | behind | fair | | |
| **15.4-18.4** | **step-vaults the gazebo railing, in and back out**: leg swung high over, hands on the rail, hop down | side | good (16-17.5 s) | | chain of vaults |
| 18.4-23.8 | camera dropped (ground, sky) | | | | **skipped** |
| 23.8-24.5 | people sitting on the wall | | | | skipped |
| **24.5-27.6** | **runs along the top of the tile wall**, arms out for balance | side, tilted | fair (150-250 px) | | cartoony balance run |
| 28-32 | walks the wall far away | | poor (tiny) | | skipped |
| 32-51 | credits, black | | | | **skipped** |

## Best takes per movement

| Movement | Best | Also |
|----------|------|------|
| Run cycle | video17 106.4-109.2 (sprint, front, 0.36 s steps) | video17 136.5-139; cartoony: video18 7.4-9.8 (bouncy, 0.55 s steps) |
| Sprint into a move | video17 103.3-103.8 | |
| Jump take-off / landing | video17 44.6-46.1 (drop, precision landing) | video17 105.6-106.4 (crouch landing) |
| Vault over a rail or wall | video17 21.0-21.9 (side vault), 83.7-86.0 (speed vault) | video17 25.0-25.6 (dive/kong); cartoony: video18 15.4-18.4 |
| **Wall run / run up a wall** | **video17 103.3-106.4** (run up, flip, land) | video17 66.0-67.6 (glass wall), 90.5-91.8 (wall climb) |
| Climb up | video17 19.3-20.6 (mantle) | video17 90.5-91.8 |
| Drop down | video17 44.6-46.1 | |
| Roll | video17 28.4-29.4 | cartoony: video18 3.2-4.2 |
| Flourish | video17 175.5-176.6 (standing back flip) | |
| Cartoony fall | video18 9.8-11.6 (trip and sprawl) | video18 3.2-4.2 |

The wall run is the one to make first: the approach, the two steps on
the slope (the planted foot pitched up to match the wall, about +30
degrees by mid-step), the back flip and the crouch landing are all in one
steady shot. Upside down the tracker swaps left and right (5 flips in
104.6-105.6): a move from it needs the flips fixed (keep each side on the
side it was on before the turn) or the flip authored by hand between the
tracked take-off and landing.
