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

**130 moves: 1 bad, 2 mild, 127 clean.**

## Bad (1)

| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs | Kid's worst parts | Cycle | at |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Clap (`clap`) | basic | 5.1 | 0.0 | 7.3 | 0.0 | L forearm in R forearm 5.1; L hand in R hand 3.5; L forearm in R hand 2.7 | 33% | 0.25 |

## Mild (2)

| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs | Kid's worst parts | Cycle | at |
|---|---|---|---|---|---|---|---|---|---|
| 2 | Slav squat (`squatLow`) | basic | 3.6 | 0.0 | 3.3 | 0.0 | L forearm in L thigh 3.6; R forearm in R thigh 3.5 | 100% | 1.72 |
| 3 | Clap overhead (`clapHigh`) | basic | 2.8 | 0.0 | 4.2 | 0.0 | L forearm in R forearm 2.8; L hand in R hand 1.2; L forearm in R hand 1.0 | 14% | 0.35 |

## Clean (127)

| # | Move | Kind | Kid arms | Kid legs | Adult arms | Adult legs | Kid's worst parts | Cycle | at |
|---|---|---|---|---|---|---|---|---|---|
| 4 | Dance 64 (`breakPop`) | dance | 0.1 | 1.2 | 1.1 | 0.0 | L foot in R foot 1.2 | 1% | 1.28 |
| 5 | Sword cut (`swordCut`) | basic | 1.0 | 0.0 | 6.4 | 0.0 | L forearm in head 1.0; R forearm in head 1.0 | 2% | 0.35 |
| 6 | Fidget (`fidget`) | extra | 1.0 | 0.0 | 1.2 | 0.0 | R upper arm in belly 1.0 | 3% | 6.23 |
| 7 | B-boy stance (`stance`) | basic | 0.7 | 0.0 | 5.6 | 0.0 | - | 0% | 2.75 |
| 8 | Dance 49 (`clubSpread`) | dance | 0.6 | 0.0 | 0.0 | 0.0 | - | 0% | 1.98 |
| 9 | Dance 59 (`fieldKnees`) | dance | 0.6 | 0.0 | 1.8 | 0.0 | - | 0% | 2.18 |
| 10 | Dance 70 (`singReach`) | dance | 0.5 | 0.0 | 0.5 | 0.0 | - | 0% | 1.05 |
| 11 | Dance 51 (`clubHop`) | dance | 0.3 | 0.0 | 0.0 | 0.0 | - | 0% | 1.05 |
| 12 | Dance 25 (`alleyStrut`) | dance | 0.3 | 0.0 | 0.4 | 0.0 | - | 0% | 0.35 |
| 13 | Sword stance (`swordStance`) | basic | 0.0 | 0.0 | 3.6 | 0.0 | - | 0% | 2.72 |
| 14 | Crouch (`crouch`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 15 | Fall over (`lie`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 16 | Think (`think`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 17 | Talk (`talk`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 18 | Shrug (`shrug`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 19 | Nod yes (`nod`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 20 | Shake head (`shake`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 21 | Punch (`punch`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 22 | Run (`run`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 23 | Wave (`wave`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 24 | Rap (`rap`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 25 | Rap (both hands) (`rap2`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 26 | Rap with a mic (`rapMic`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 27 | Bounce to the beat (`bounce`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 28 | Dance (`dance`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 29 | DJ scratching (`scratch`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 30 | Hop (`jump`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 31 | Sit down (`sit`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 32 | Kneel (seiza) (`kneel`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 33 | Two-step (`twoStep`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 34 | Head bang (`headbang`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 35 | Robot (`robot`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 36 | Arm wave (`armWave`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 37 | Fist pump (`fistPump`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 38 | Sway (`sway`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 39 | Stomp (`stomp`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 40 | Shimmy (`shimmy`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 41 | Lean back (`lean`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 42 | Walk (`walk`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 43 | Long idle (`idleLong`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 44 | Stand (`idle`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 45 | Push-ups (`pushUp`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 46 | Angry fists (`angryFists`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 47 | Grief (sad kneel) (`sadKneel`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 48 | Character select idle (`selectIdle`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 49 | Big jump (`jumpBig`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 50 | Big jump (forward) (`jumpBigForward`) | extra | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 51 | Jump for joy (`joyHop`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 52 | Shy (`shyTwist`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 53 | Startled (`startled`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 54 | Taunt (`taunt`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 55 | Big wave (`bigWave`) | reaction | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 56 | Dance 1 (`runningMan`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 57 | Dance 2 (`rogerRabbit`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 58 | Dance 3 (`tomAndJerry`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 59 | Dance 4 (`flyGirls`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 60 | Dance 5 (`bizMarkie`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 61 | Dance 6 (`roboCop`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 62 | Dance 7 (`rooftop`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 63 | Dance 8 (`wop`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 64 | Dance 9 (`baseballBat`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 65 | Dance 10 (`houseParty`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 66 | Dance 11 (`creep`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 67 | Dance 12 (`bartSimpson`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 68 | Dance 13 (`cabbagePatch`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 69 | Dance 14 (`fila`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 70 | Dance 15 (`newSchoolShake`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 71 | Dance 16 (`oldSchoolShake`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 72 | Dance 17 (`smurf`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 73 | Dance 18 (`prep`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 74 | Dance 19 (`reebok`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 75 | Dance 20 (`happyFeet`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 76 | Dance 21 (`riverWave`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 77 | Dance 22 (`riverSway`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 78 | Dance 23 (`riverTwist`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 79 | Dance 24 (`alleyCombo`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 80 | Bow (`bow`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 81 | Dance 26 (`alleyBounce`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 82 | Dance 27 (`riverSweep`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 83 | Dance 28 (`riverTurn`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 84 | Dance 29 (`riverReach`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 85 | Dance 30 (`riverBow`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 86 | Dance 75 (`mixSky`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 87 | Dance 32 (`riverKnees`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 88 | Dance 33 (`partyMachine`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 89 | Dance 34 (`butterfly`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 90 | Dance 35 (`butterflyB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 91 | Dance 36 (`bartTwo`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 92 | Dance 37 (`pepperSeed`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 93 | Dance 38 (`pepperSeedB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 94 | Dance 39 (`brooklyn`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 95 | Dance 40 (`brooklynB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 96 | Dance 41 (`chainAlley`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 97 | Dance 42 (`chainRiver`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 98 | Dance 43 (`chainBlock`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 99 | Dance 44 (`nodPoint`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 100 | Dance 45 (`nodRoll`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 101 | Dance 46 (`nodSway`) | dance | 0.0 | 0.0 | 0.3 | 0.0 | - | 0% | 0.00 |
| 102 | Dance 47 (`clubPoint`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 103 | Dance 48 (`clubHips`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 104 | Small bow (`bowSmall`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 105 | Dance 50 (`clubWave`) | dance | 0.0 | 0.0 | 0.3 | 0.0 | - | 0% | 0.00 |
| 106 | Deep bow (`bowDeep`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 107 | Dance 52 (`clubCheer`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 108 | Dance 53 (`clubLow`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 109 | Dance 54 (`clubCall`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 110 | Dance 55 (`chainClub`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 111 | Dance 56 (`chainClubB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 112 | Dance 57 (`maskFeet`) | dance | 0.0 | 0.0 | 0.0 | 0.1 | - | 0% | 0.00 |
| 113 | Dance 58 (`maskFeetB`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 114 | Point (`point`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 115 | Dance 60 (`fieldWings`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 116 | Dance 61 (`fieldStomp`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 117 | Dance 62 (`fieldSway`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 118 | Dance 63 (`breakRock`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 119 | Cheer (`cheer`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 120 | Dance 65 (`breakCross`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 121 | Dance 66 (`gogoElbows`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 122 | Dance 67 (`gogoSwing`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 123 | Dance 68 (`gogoStep`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 124 | Dance 69 (`singSway`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 125 | Kick (`kick`) | basic | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 126 | Dance 71 (`mixReach`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 127 | Dance 72 (`mixWings`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 128 | Dance 73 (`mixSlant`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 129 | Dance 74 (`mixGroove`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |
| 130 | Dance 31 (`riverSpell`) | dance | 0.0 | 0.0 | 0.0 | 0.0 | - | 0% | 0.00 |

