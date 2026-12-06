# Punch and defence references: catalog (2026-12-06)

What the three boxing references show, where, and how well it tracked, to
pick takes from for realistic punches (the existing punch move stays for
comedy), hit reactions and a heavy knockdown. Catalog only: no moves are
made from these yet. Times are seconds into each video. Tracks are in
`videoN/tracks/` (packed, see `../MOCAP.md`); every frame was tracked.

| Video | Reference (YouTube id) | Source used | Frames | Track rows | Rows with a pose | fps | Tracks kept |
|-------|------------------------|-------------|--------|------------|------------------|-----|-------------|
| video14 | Boxing: More Power from your Punches (`meUNR0SgSXw`) | the 320x240 copy we were given (a better copy could not be fetched: YouTube is blocked from this container), tracked at `--scale 2` | 747 | 747 | 591 (the close-ups have no whole body) | 15 | `full` (2 poses) |
| video15 | Every Type Of Punch Explained (`qoKPQTpkL9w`) | 854x480 | 17442 | 17442 | `clip` 11584, `full` 11672 | 30 | `clip` (x 380-854, the example clip, `--scale 2`, 2 poses), `full` (whole picture, 3 poses) |
| video16 | 3 Beginner Tips for Reading Punches & Improving Head Movement (`QTgajjJFoqo`) | 854x480 | 6591 | 6591 | 6495 | 23.976 | `full` (3 poses) |

"Quality" below: **good** = whole body in the picture, limbs stay put,
no left/right flips; **fair** = whole body but small, or a few flips or a
lost hand at the fastest moment; **poor** = cut off, blurred, overlapping
people or a tiny inset. Hands: "lead" is the front hand of the stance,
"rear" the back one; the fighters are orthodox (left lead) unless said.

## video14: anatomy CGI of a cross (National Geographic style)

A see-through muscle figure throws a rear-hand cross. CGI, so the
bodies are clean and the motion is smooth, but the picture is only
320x240 and 15 fps: fast moments are only a few frames.

| Time | What | Hand | Camera | Quality | Use |
|------|------|------|--------|---------|-----|
| 0.0-1.0 | split screen sets up: puncher left, target right | | front | fair | skip |
| **1.0-4.5** | **cross that knocks the other figure down**: the puncher (pose x~120) throws the cross, the struck figure (x~210-260) is thrown back off its feet and lands flat on its back (on the floor 3.6-6.9) | right (rear) | side-on, both in view | puncher good (`flips 5`, steady bones), struck figure fair (13 flips while it flies, picture is small) | **knockdown reference**: the heavy fall backwards, legs leaving the floor, landing flat. Lying still 4.5-6.9 |
| 7.0-9.5 | the two figures square up | | three-quarter | good | guard/stance, short |
| 9.5-29 | close-ups of legs, hips and ribs | | close | poor | skip (explains the hip turn: the rear foot pivots, hips then shoulders turn) |
| **29.5-44.0** | **slow-motion cross landing**: the puncher (pose x~70-130) turns hips and shoulders through, the rear arm extends, fist lands on the other figure's jaw; the struck figure (x~220-300) takes it: head snaps back, chest turns away, knees soften | right (rear) | three-quarter from above, slow motion (about 1/4 speed: retime by 4) | good both (feet hidden at times 29.5-33 for the puncher; feet visible after 34) | **best cross** (slow, every phase visible) and **best hit reaction** (head snap + body turn on a jaw shot) |
| 44-46.5 | close-ups | | | poor | skip |
| 46.8-49.8 | the split screen again (the same knockdown set-up as 1-4.5, ends before the fall) | right | side-on | good puncher | second look at the cross's start |

## video15: every type of punch (fight-footage montage)

The left of the picture is a cartoon icon and title; the real example
plays in an inset on the right (x 380-854), mostly clips of real fights
(boxing, MMA, kickboxing) at a small size, often with the opponent
overlapping. Sections by the title shown:

| Section | Time |
|---------|------|
| Jab | 0-44 |
| Cross | 44-79 |
| Hook | 79-116 |
| Uppercut | 116-148 |
| Overhand | 148-188 |
| Straight body shot | 188-223 |
| Body hook | 223-264 |
| Check hook | 264-304 |
| Shovel hook | 304-344 |
| Gazelle punch | 344-376 |
| Corkscrew punch | 376-416 |
| Hammerfist | 416-456 |
| Backfist | 456-499 |
| Superman punch | 499-538 |
| Haymaker | 538-581 |

Each section has a "mechanics" clip (the punch on its own, often in
slow motion or a studio) and a "key example" from a fight. The usable
stretches (track `clip` unless said):

| Time | What | Hand | Camera | Quality | Use |
|------|------|------|--------|---------|-----|
| 20-29 | jab, fight example (boxer in white/red trunks) | left (lead) | side-on | fair (small, 140-180 px, wrists lost in the fast part) | jab timing only |
| 29.5-41 | jab, old black-and-white fight | left | side | poor (90 px, 14-18 flips) | skip |
| **48-58** | **cross on pads, gym studio**: coach holds mitts, fighter throws repeated crosses; two camera angles (side 48-51, 53-58; front-ish 51-53) | right (rear) | side | good (h 160-200 px, wrists visible 0.5-0.7, few flips) | **cleanest cross** of video15, several repeats to average |
| 60-67 | cross, slow replay of a fight | right | side | fair | |
| 86-93 | hook, studio close (upper body only) | left | front | fair, feet out of picture | arm path of a lead hook |
| **121.5-127** | **uppercut, shadow boxing in a grey studio** (one person, silhouette, whole body) | both: left then right uppercuts | side-on | **good** (feet visibility 1.0, steady) | **best uppercut**; also a clean guard/bounce between punches |
| 130-134 | uppercut freeze frame | | | static | skip |
| 152-166 | overhand, MMA fight (fighter in white trunks lunges in with an overhand right; the other ducks away) | right (rear) | three-quarter | fair (h 125-150, feet 0.5) | overhand path; the duck is a slip reference |
| 196-201 | straight body shot, studio diagram figure | right | side | fair (feet off the bottom) | level change into a body shot |
| 224-228 | body hook, close-up of the boxer's torso | left | front | poor (legs cut off) | skip |
| 230-236 | body hook, kickboxing ring: the hook lands and the opponent folds and goes down to a knee by the ropes (233-235) | left (lead) | side, ring | fair (overlap) | **body-shot reaction**: folding at the waist, dropping to a knee |
| 252-262 | body hook "delayed effect": the man hit in the body drops to his knees seconds later (255-260) | left | front/side, ring | fair | **delayed collapse to the knees** (a second knockdown style) |
| **270-282** | **check hook, MMA cage**: fighter pivots off the line while hooking as the other rushes in; repeated in slow motion | left (lead) | side, wide | fair (h 115-130, feet 0.7-0.8, 6-12 flips: two people cross) | pivot + hook footwork |
| 312-321 | shovel hook, MMA (fighter on the right) | right | side | fair | |
| 342-347 | gazelle punch, black studio (one figure, whole body, springs up from a crouch) | left | side | good (feet 1.0) but only ~1.5 s | jumping punch from a crouch |
| 392-400 | corkscrew: freeze frame | | | static | skip |
| 450-457 | hammerfist, studio | right | front | fair | |
| **464-471** | **spinning backfist, UFC**: the fighter spins and lands a backfist; the opponent drops and lies flat (467-470) | right (spinning) | three-quarter | fair (h 150-160) | spin footwork; **the opponent's collapse** is a knockdown reference |
| 476-482 | backfist, second knockout (falls face first onto the canvas) | right | wide | fair | **knockdown** (face first) |
| 486-498 | backfist, outdoor clip | | wide | poor (small) | skip |
| 506-511 | superman punch, mechanics (jumping off one foot, punching down) | right | side | fair (h 100-125, 11-15 flips) | |
| 518-537 | superman punch, UFC slow replays (leap from the rear leg, opponent hit clean) | right | side | fair (h 150-185, 11-19 flips: two bodies overlap) | the leap; the hit fighter's head snap |
| **538-547** | **haymaker, boxing**: the big looping right lands, opponent turns and sags against the ropes (541-546) | right (rear) | side, ring | fair (overlap) | wide looping arm; **hit reaction into the ropes** |
| **548-552** | **haymaker, street fight**: one man is hit and falls flat to the ground (549-551) | right | wide, outdoors | fair (small, but whole bodies) | **knockdown** (falls flat, arms out) |
| 556-581 | haymaker "extreme telegraph": boxing slow replays | right | close | fair/poor | the wind-up that gives it away |

The rest of video15 is the icon/title, freeze frames and close-ups:
skipped. The `full` track has the cartoon icon too (the tracker finds
the stick figure in the icon at times); use `clip` for the examples.

## video16: reading punches and head movement (defence)

Real sparring from many gyms, two fighters side by side, with labels
over freeze frames (the picture dims, the label names the move, then the
clip plays on). The tracker follows both fighters in the wide shots;
when they overlap at contact it can swap them or merge them for a few
frames, and labelled freeze frames repeat the same picture (a flat
stretch in the track). Three tips: tip 1 (number "1" in the corner)
0-140, tip 2 140-200, tip 3 200-276.

| Time | Defence (label in the video) | Who | Camera | Quality | Use |
|------|-----------------------------|-----|--------|---------|-----|
| 29-31 | guard and jab exchange (gym, black floor) | both | three-quarter | good | **guard / stance** |
| 30.7-32.0 | PARRY of a straight (lead hand slaps it across) | fighter on the right | three-quarter | good | parry |
| 34.3-35.3 | LEAN BACK (pull) away from a straight | fighter on the left | three-quarter | good | **pull** |
| 40.1-40.6 | PARRY | fighter on the left | front, long gym | fair (small) | |
| 42.8-43.3 | LEFT HAND (catches the jab) | right fighter | front | fair | block |
| 44.4 | DUCK under a hook | left | front | fair (one frame label) | duck |
| 45-52 | outdoor sparring on grass: SHELL (48.2, both forearms up, chin down), PARRY (49.8-50.4) | fighter in black | side | good (clear bodies) | **shell / high guard**, parry |
| **53.0-56.0** | UFC gym: PARRY (54.0-54.7) then SLIP outside a cross (55.3-56.0) | fighter on the right (black) | side | **good** | **best slip** and parry |
| 58.7, 59.7 | PARRY, SLIP (red mats, back to camera) | right | front | fair (one is turned away) | |
| 63.6 | PARRY (orange floor gym) | right fighter | side | good | |
| 65.8 | SHOULDER ROLL under a straight | right fighter | side | good | **shoulder roll** |
| 69.0, 70.7 | PARRY, SHOULDER ROLL (UFC Japan, pink shorts) | fighter in pink | side | good | second shoulder roll |
| 72.8 | cross-arm block (forearms crossed) | left fighter | three-quarter | fair (crowded gym) | block |
| 74.4 | SLIP | left fighter | three-quarter | fair | |
| 78.7-80.8 | PARRY x2 (UFC Japan, pink shorts) | | side | good | |
| 82.2 | SHOULDER ROLL (leans back and turns the shoulder into the punch) | fighter in pink | side | good | |
| **83.7-84.4** | SLIP (head moves off the line, knees bend) | fighter in pink | side | **good** | slip |
| 89.3, 91.5-92.2, 94.3 | PARRY, LEAN BACK, SHOULDER ROLL (cage gym, red floor) | grey shirt fighter | side/three-quarter | good | second pull and roll |
| 120-124 | blocks with the gloves (labelled list) | right | side | fair | block |
| 125.6-126.3, 134.4 | SLIP | right | close | poor (close to the camera, overlaps) | skip |
| 160-160.5, 163.5-164 | LEFT / RIGHT (which hand the punch comes from) | | ring | fair | footwork cues |
| 166.5-167 | BACK (steps back out of range) | | side | fair | step back |
| **168.5-169.5** | **ROLL UNDER (bob and weave)** under a hook | fighter on the left | front | good | **bob and weave** |
| 217.5-218.8 | hook pulled short | | side | fair | |
| 224.4-225 | SLIP, then COUNTER (226.3) | fighter on the right (cage) | side | fair | slip into counter |

Being hit: no clean "taking a punch" take in video16 (the labels are on
the defender who avoids it). For hits, use video14 29.5-44 and the
video15 knockdowns.

## Best candidate takes per punch type

| Punch / move | Best take | Second |
|--------------|-----------|--------|
| Guard / stance | video16 29-31 (gym, both fighters) | video15 121.5-127 (shadow boxing between punches) |
| Jab | video15 20-29 (fair, small) | none clean: a jab is easiest authored from the cross take, mirrored to the lead hand |
| Cross | video14 29.5-44 (slow motion, every phase) | video15 48-58 (pads, repeated) |
| Hook | video15 270-282 (check hook, pivot) | video15 86-93 (arm path, no legs) |
| Uppercut | video15 121.5-127 (clean silhouette, both hands) | |
| Overhand | video15 152-166 | video15 538-547 (haymaker: the same arc, bigger) |
| Body shots | video15 196-201 (straight), 230-236 (body hook) | |
| Combos | video15 121.5-127 (left/right uppercut flow) | |
| Footwork | video15 270-282 (pivot), 342-347 (spring up) | video16 166.5-167 (step back) |
| Slip | video16 53.0-56.0 | video16 83.7-84.4 |
| Pull / lean back | video16 34.3-35.3 | video16 91.5-92.2 |
| Shoulder roll | video16 65.8 | video16 82.2 |
| Bob and weave | video16 168.5-169.5 | video15 152-166 (the duck under the overhand) |
| Parry / block | video16 53.0-54.7 | video16 48.2 (shell) |
| Hit reaction (head) | video14 29.5-44 (jaw shot, head snaps back) | video15 538-547 (into the ropes) |
| Hit reaction (body) | video15 230-236 (folds, drops to a knee) | video15 252-262 (delayed drop to the knees) |
| Knockdown | video14 1.0-4.5 (thrown back, flat on the back) | video15 548-552 (falls flat), 464-470 / 476-482 (collapse, face first) |

For a heavy, visceral knockdown: video14 1.0-4.5 gives the big shape
(feet leave the floor, lands flat) but is CGI and small; the real falls
in video15 (548-552, 464-470, 476-482) show the limp collapse (knees go
first, no arms out to break the fall). A move would take the timing and
the fall from the real ones and the clean pose path from video14.
