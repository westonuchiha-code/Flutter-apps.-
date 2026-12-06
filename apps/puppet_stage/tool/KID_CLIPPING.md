# Self-clipping of every move on the kid body (Bo)

Made by `tool/kid_clipping_test.dart` (re-run it after a fix: `flutter test tool/kid_clipping_test.dart --dart-define=REPORT=tool/KID_CLIPPING.md`, add `--dart-define=OUT=<dir>` for the pictures). Every human move is played at 60 frames a second on Bo (kid), Juno and Kei and checked with the self-collision body of `tool/self_collision.dart` (capsules a little inside the surface, upper arms included).

- **Arms**: a forearm, upper arm, elbow or hand inside the torso (hips / belly / chest), the head, a thigh or the other arm.
- **Legs**: a foot, shin or knee inside the other leg.
- Depth: how far the parts overlap past what they already do standing at rest (cm). Kid = Bo; adults = the worse of Juno and Kei.
- Cycle: the share of the move's frames where the kid's worse kind (arms or legs) is over 1.0 cm (for a move that does not loop: of the whole move).
- Bands (kid's worst): **bad** over 4.0 cm (clearly visible), **mild** 1.5-4.0 cm, **clean** under 1.5 cm.
- L / R are the character's own left and right. "at" is the time (s) of the kid's worst frame.
- The bodies are the base presets (`bo`, `juno`, `kei`), the same as the Character Creator's base designs; the Creator plays the same moves (its copies in `apps/character_creator/lib/src/moves`).
- The parts sit a little inside the surface (the torso at 88%), so the real overlap is 1-2 cm more than shown; and engine3d has no depth buffer, so an arm half inside the torso can vanish whole behind it. An arm crossing the other arm (the adults' B-boy stance, clap) reads far less badly than an arm in the body: one is simply drawn over the other.
- A chunky body touches its own sides standing: that resting overlap is forgiven only where the parts meet the same way as at rest (`restByDirection`), so a forearm pushed into the stomach still counts.

**127 moves: 29 bad, 30 mild, 68 clean.**

## Bad (29)

| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs | Kid's worst parts | Cycle | at |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Fidget (`fidget`) | extra | 11.3 | 0.0 | 6.8 | 0.0 | R forearm in hips 11.3; R forearm in belly 9.2; R hand in hips 8.9 | 51% | 6.10 |
| 2 | Dance 33 (`partyMachine`) | dance | 8.3 | 0.9 | 1.4 | 0.0 | L hand in hips 8.3; L hand in belly 6.9; L forearm in hips 6.3 | 30% | 4.05 |
| 3 | Dance 49 (`clubSpread`) | dance | 8.0 | 0.0 | 2.2 | 0.0 | R hand in hips 8.0; R forearm in hips 7.9; R forearm in belly 6.3 | 40% | 0.38 |
| 4 | Dance 50 (`clubWave`) | dance | 6.4 | 0.0 | 1.7 | 0.0 | L hand in hips 6.4; R forearm in belly 4.1; L forearm in belly 4.0 | 30% | 0.75 |
| 5 | Dance 75 (`mixSky`) | dance | 2.8 | 6.4 | 1.6 | 0.4 | L knee in R foot 6.4; L shin in R foot 1.0 | 4% | 0.78 |
| 6 | Dance 61 (`fieldStomp`) | dance | 3.2 | 6.4 | 0.7 | 0.4 | L knee in R foot 6.4; L shin in R foot 1.0 | 4% | 0.78 |
| 7 | Dance 10 (`houseParty`) | dance | 6.2 | 0.0 | 1.6 | 0.0 | R forearm in hips 6.2; R hand in hips 4.8; R forearm in belly 4.5 | 26% | 0.45 |
| 8 | Dance 2 (`rogerRabbit`) | dance | 6.1 | 0.0 | 0.8 | 0.2 | R hand in hips 6.1; R hand in belly 2.1; R forearm in hips 2.0 | 11% | 0.30 |
| 9 | Dance 63 (`breakRock`) | dance | 5.9 | 0.0 | 1.7 | 0.0 | L forearm in belly 5.9; L forearm in hips 5.8; R forearm in hips 4.6 | 25% | 0.75 |
| 10 | Dance 69 (`singSway`) | dance | 5.8 | 0.0 | 0.0 | 0.0 | R forearm in belly 5.8; R hand in belly 5.3; R forearm in chest 4.0 | 5% | 1.42 |
| 11 | Dance 7 (`rooftop`) | dance | 5.8 | 0.0 | 0.8 | 0.0 | R forearm in hips 5.8; R hand in hips 5.1; L forearm in belly 5.0 | 14% | 0.00 |
| 12 | Dance 39 (`brooklyn`) | dance | 5.8 | 0.0 | 0.8 | 0.0 | L forearm in hips 5.8; L hand in hips 5.4; L forearm in belly 4.9 | 10% | 0.82 |
| 13 | Dance 43 (`chainBlock`) | dance | 5.8 | 0.0 | 0.8 | 0.0 | L forearm in hips 5.8; L hand in hips 5.4; L forearm in belly 4.9 | 6% | 5.62 |
| 14 | Dance 65 (`breakCross`) | dance | 5.4 | 0.0 | 1.1 | 0.0 | R forearm in belly 5.4; R forearm in chest 4.9; R hand in chest 4.7 | 23% | 1.12 |
| 15 | Dance 9 (`baseballBat`) | dance | 5.3 | 0.0 | 0.5 | 0.0 | L hand in hips 5.3; L forearm in hips 4.2; L forearm in belly 2.5 | 38% | 0.12 |
| 16 | Dance 14 (`fila`) | dance | 5.2 | 0.0 | 0.6 | 0.0 | R forearm in hips 5.2; R hand in hips 4.1; R forearm in belly 1.8 | 30% | 1.65 |
| 17 | Dance 55 (`chainClub`) | dance | 5.1 | 0.0 | 1.2 | 0.0 | L forearm in hips 5.1; L hand in hips 5.0; R hand in R thigh 2.8 | 7% | 4.65 |
| 18 | Dance 66 (`gogoElbows`) | dance | 4.9 | 0.0 | 0.5 | 0.0 | L forearm in hips 4.9; L forearm in belly 4.8; L hand in hips 3.4 | 10% | 0.60 |
| 19 | Dance 26 (`alleyBounce`) | dance | 4.5 | 0.0 | 0.9 | 0.0 | L forearm in hips 4.5; L forearm in belly 3.6; L hand in hips 3.2 | 10% | 2.25 |
| 20 | Dance 41 (`chainAlley`) | dance | 4.5 | 0.0 | 0.9 | 0.0 | L forearm in hips 4.5; L forearm in belly 3.6; L hand in hips 3.2 | 5% | 7.05 |
| 21 | Dance 70 (`singReach`) | dance | 4.4 | 0.0 | 1.0 | 0.0 | R forearm in belly 4.4; R forearm in chest 2.7; R elbow in belly 1.7 | 49% | 0.53 |
| 22 | Dance 53 (`clubLow`) | dance | 4.4 | 0.0 | 2.4 | 0.0 | R forearm in belly 4.4; R elbow in belly 3.4; R upper arm in belly 3.2 | 6% | 0.75 |
| 23 | Dance 56 (`chainClubB`) | dance | 4.4 | 0.0 | 2.4 | 0.0 | R forearm in belly 4.4; R elbow in belly 3.4; R upper arm in belly 3.2 | 5% | 5.55 |
| 24 | B-boy stance (`stance`) | basic | 4.4 | 0.0 | 7.7 | 0.0 | L forearm in belly 4.4; L hand in R hand 4.0; L elbow in belly 3.5 | 100% | 0.02 |
| 25 | Dance 62 (`fieldSway`) | dance | 4.4 | 0.0 | 1.9 | 0.0 | R forearm in belly 4.4; R forearm in hips 4.3; L forearm in belly 3.5 | 24% | 0.22 |
| 26 | Character select idle (`selectIdle`) | extra | 4.3 | 0.0 | 3.2 | 0.0 | R hand in chest 4.3; L hand in chest 4.3 | 3% | 9.12 |
| 27 | Dance 4 (`flyGirls`) | dance | 4.3 | 0.0 | 0.6 | 0.0 | L forearm in hips 4.3; L forearm in belly 3.2; L hand in hips 2.3 | 13% | 0.67 |
| 28 | Dance 59 (`fieldKnees`) | dance | 4.0 | 0.0 | 2.4 | 0.0 | R forearm in belly 4.0; R elbow in belly 3.7; R upper arm in belly 3.4 | 22% | 2.25 |
| 29 | Dance 12 (`bartSimpson`) | dance | 4.0 | 0.0 | 0.0 | 0.0 | L hand in belly 4.0; L hand in chest 3.0; L forearm in belly 1.9 | 8% | 1.20 |

## Mild (30)

| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs | Kid's worst parts | Cycle | at |
|---|---|---|---|---|---|---|---|---|---|
| 30 | Dance 27 (`riverSweep`) | dance | 3.8 | 0.0 | 0.0 | 0.0 | L hand in hips 3.8; L forearm in hips 3.1; L forearm in belly 1.2 | 3% | 0.53 |
| 31 | Dance 11 (`creep`) | dance | 3.8 | 0.0 | 1.9 | 0.0 | R forearm in belly 3.8; R elbow in belly 3.4; R forearm in hips 2.9 | 13% | 0.23 |
| 32 | Dance 42 (`chainRiver`) | dance | 3.8 | 0.0 | 0.7 | 0.0 | R forearm in hips 3.8; R hand in hips 2.7; R forearm in belly 2.5 | 8% | 0.75 |
| 33 | Dance 32 (`riverKnees`) | dance | 3.8 | 0.0 | 0.7 | 0.0 | R forearm in hips 3.8; R hand in hips 2.7; R forearm in belly 2.5 | 12% | 0.75 |
| 34 | Dance 29 (`riverReach`) | dance | 3.8 | 0.0 | 1.2 | 0.0 | L forearm in hips 3.8; L forearm in belly 3.5; L elbow in hips 2.3 | 26% | 2.10 |
| 35 | Dance 30 (`riverBow`) | dance | 3.7 | 0.0 | 2.1 | 0.0 | L forearm in belly 3.7; L elbow in belly 3.1; L upper arm in belly 2.8 | 5% | 4.20 |
| 36 | Dance 72 (`mixWings`) | dance | 3.7 | 0.0 | 2.4 | 0.0 | L forearm in belly 3.7; L elbow in belly 3.5; L upper arm in belly 3.3 | 8% | 0.60 |
| 37 | Dance 54 (`clubCall`) | dance | 3.7 | 0.0 | 0.8 | 0.0 | R forearm in belly 3.7; L forearm in belly 2.7; R elbow in belly 1.4 | 19% | 1.95 |
| 38 | Dance 15 (`newSchoolShake`) | dance | 3.6 | 0.0 | 2.2 | 0.0 | R forearm in belly 3.6; R elbow in belly 3.4; R upper arm in belly 3.1 | 17% | 0.68 |
| 39 | Dance 64 (`breakPop`) | dance | 3.6 | 1.2 | 1.6 | 0.0 | R forearm in belly 3.6; R forearm in hips 3.3; L hand in hips 2.9 | 26% | 2.00 |
| 40 | Dance 25 (`alleyStrut`) | dance | 3.5 | 0.0 | 1.6 | 0.0 | R forearm in belly 3.5; R forearm in hips 2.8; R elbow in belly 2.4 | 13% | 1.05 |
| 41 | Dance 52 (`clubCheer`) | dance | 3.3 | 0.0 | 0.2 | 0.0 | R forearm in belly 3.3; R forearm in hips 3.0; R hand in hips 2.9 | 8% | 0.60 |
| 42 | Dance 67 (`gogoSwing`) | dance | 3.1 | 0.0 | 0.4 | 0.0 | L forearm in hips 3.1; L forearm in belly 2.9; R hand in hips 1.5 | 12% | 1.28 |
| 43 | Dance 60 (`fieldWings`) | dance | 3.0 | 0.0 | 0.0 | 0.0 | L hand in hips 3.0; L forearm in hips 2.0; L forearm in belly 1.0 | 3% | 1.42 |
| 44 | Sword cut (`swordCut`) | basic | 2.9 | 0.0 | 3.6 | 0.0 | L forearm in head 2.9; R forearm in head 2.9 | 15% | 0.34 |
| 45 | Dance 19 (`reebok`) | dance | 2.9 | 0.0 | 0.5 | 0.0 | L hand in hips 2.9; L forearm in belly 2.3; L forearm in hips 2.0 | 6% | 0.75 |
| 46 | Big wave (`bigWave`) | reaction | 2.9 | 0.0 | 1.0 | 0.0 | R forearm in head 2.9; R hand in head 1.5 | 4% | 0.40 |
| 47 | Dance 13 (`cabbagePatch`) | dance | 2.8 | 0.0 | 1.1 | 0.0 | L forearm in belly 2.8; L forearm in hips 2.6; R forearm in belly 2.3 | 22% | 1.73 |
| 48 | Dance 48 (`clubHips`) | dance | 2.8 | 0.0 | 1.2 | 0.0 | R hand in R thigh 2.8; L hand in hips 2.5; R forearm in hips 2.4 | 18% | 0.35 |
| 49 | Dance 16 (`oldSchoolShake`) | dance | 2.4 | 0.0 | 1.1 | 0.0 | L forearm in belly 2.4; L elbow in belly 1.7; L forearm in hips 1.6 | 8% | 0.83 |
| 50 | Dance 71 (`mixReach`) | dance | 2.4 | 0.0 | 0.0 | 0.0 | R hand in head 2.4 | 1% | 0.75 |
| 51 | Dance 31 (`riverSpell`) | dance | 0.0 | 2.3 | 0.0 | 0.0 | L foot in R foot 2.3 | 1% | 4.15 |
| 52 | Dance 36 (`bartTwo`) | dance | 2.3 | 0.0 | 0.0 | 0.0 | R forearm in hips 2.3; R forearm in belly 2.1; R hand in hips 1.4 | 6% | 1.95 |
| 53 | Dance 51 (`clubHop`) | dance | 2.0 | 0.0 | 0.0 | 0.0 | L hand in hips 2.0 | 8% | 1.05 |
| 54 | Dance 5 (`bizMarkie`) | dance | 1.9 | 0.0 | 0.3 | 0.0 | L forearm in hips 1.9; L forearm in belly 1.7; R forearm in belly 1.6 | 5% | 2.25 |
| 55 | Dance 21 (`riverWave`) | dance | 1.9 | 0.0 | 0.0 | 0.0 | R hand in hips 1.9 | 4% | 0.52 |
| 56 | Dance 24 (`alleyCombo`) | dance | 1.7 | 0.0 | 0.5 | 0.0 | R forearm in belly 1.7; L forearm in belly 1.5 | 3% | 4.20 |
| 57 | Dance 40 (`brooklynB`) | dance | 1.7 | 0.0 | 0.0 | 0.0 | L hand in hips 1.7 | 4% | 1.58 |
| 58 | Dance 28 (`riverTurn`) | dance | 1.7 | 0.0 | 0.5 | 0.0 | R forearm in belly 1.7 | 3% | 0.45 |
| 59 | Dance 68 (`gogoStep`) | dance | 1.5 | 0.0 | 0.8 | 0.0 | L hand in chest 1.5; L forearm in chest 1.5; L forearm in belly 1.2 | 4% | 0.98 |

## Clean (68)

| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs | Kid's worst parts | Cycle | at |
|---|---|---|---|---|---|---|---|---|---|
| 60 | Dance 37 (`pepperSeed`) | dance | 1.5 | 0.0 | 0.8 | 0.0 | L forearm in belly 1.5; L forearm in hips 1.1; L elbow in belly 1.1 | 3% | 1.50 |
| 61 | Dance 38 (`pepperSeedB`) | dance | 1.3 | 0.0 | 0.5 | 0.0 | R forearm in hips 1.3; R forearm in belly 1.2 | 2% | 0.23 |
| 62 | Rap with a mic (`rapMic`) | basic | 1.1 | 0.0 | 0.5 | 0.0 | R upper arm in chest 1.1 | 100% | 0.00 |
| 63 | Dance 1 (`runningMan`) | dance | 1.0 | 0.0 | 0.4 | 0.0 | R forearm in belly 1.0 | 1% | 2.35 |
| 64 | Dance 73 (`mixSlant`) | dance | 0.7 | 0.0 | 0.5 | 0.0 | - | 0% | 0.07 |
| 65 | Dance 23 (`riverTwist`) | dance | 0.6 | 0.0 | 0.5 | 0.0 | - | 0% | 2.02 |
| 66 | Dance 8 (`wop`) | dance | 0.4 | 0.0 | 0.0 | 0.0 | - | 0% | 1.58 |
| 67 | Sword stance (`swordStance`) | basic | 0.4 | 0.0 | 3.6 | 0.0 | - | 0% | 1.45 |
| 68 | Dance 22 (`riverSway`) | dance | 0.1 | 0.0 | 0.0 | 0.0 | - | 0% | 0.15 |
| 69 | Shy (`shyTwist`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.40 |
| 70 | Point (`point`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 71 | Push-ups (`pushUp`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 72 | Dance 20 (`happyFeet`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 73 | Stand (`idle`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 74 | Grief (sad kneel) (`sadKneel`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 75 | Dance (`dance`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 76 | Head bang (`headbang`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 77 | Big jump (forward) (`jumpBigForward`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 78 | Kick (`kick`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 79 | Jump for joy (`joyHop`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 80 | Robot (`robot`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 81 | Startled (`startled`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 82 | Taunt (`taunt`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 83 | Arm wave (`armWave`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 84 | Fist pump (`fistPump`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 85 | Fall over (`lie`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 86 | Dance 34 (`butterfly`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 87 | Dance 35 (`butterflyB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 88 | Hop (`jump`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 89 | Dance 3 (`tomAndJerry`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 90 | Sit down (`sit`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 91 | Think (`think`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 92 | Sway (`sway`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 93 | Talk (`talk`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 94 | Dance 74 (`mixGroove`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 95 | Shrug (`shrug`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 96 | Dance 44 (`nodPoint`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 97 | Dance 45 (`nodRoll`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 98 | Dance 46 (`nodSway`) | dance | 0.0 | 0.0 | 0.3 | 0.0 | - | 0% | 0.00 |
| 99 | Dance 47 (`clubPoint`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 100 | Dance 6 (`roboCop`) | dance | 0.0 | 0.0 | 0.1 | 0.0 | - | 0% | 0.00 |
| 101 | Nod yes (`nod`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 102 | Shake head (`shake`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 103 | Clap (`clap`) | basic | 0.0 | 0.0 | 6.4 | 0.0 | - | 0% | 0.00 |
| 104 | Stomp (`stomp`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 105 | Punch (`punch`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 106 | Angry fists (`angryFists`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 107 | Crouch (`crouch`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 108 | Rap (`rap`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 109 | Dance 57 (`maskFeet`) | dance | 0.0 | 0.0 | 0.0 | 0.1 | - | 0% | 0.00 |
| 110 | Dance 58 (`maskFeetB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 111 | Walk (`walk`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 112 | Bow (`bow`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 113 | Two-step (`twoStep`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 114 | Bounce to the beat (`bounce`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 115 | Run (`run`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 116 | Shimmy (`shimmy`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 117 | DJ scratching (`scratch`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 118 | Lean back (`lean`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 119 | Clap overhead (`clapHigh`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 120 | Cheer (`cheer`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 121 | Long idle (`idleLong`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 122 | Kneel (seiza) (`kneel`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 123 | Wave (`wave`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 124 | Dance 17 (`smurf`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 125 | Dance 18 (`prep`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 126 | Big jump (`jumpBig`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 127 | Rap (both hands) (`rap2`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |

